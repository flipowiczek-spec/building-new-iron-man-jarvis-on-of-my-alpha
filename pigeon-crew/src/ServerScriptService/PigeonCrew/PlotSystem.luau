-- PlotSystem: plot assignment, pigeon models, batched income, loot, stealing, shield, bounty, teleports.
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local MB = require(game:GetService("ReplicatedStorage").Shared.ModelBuilder)
local Core = require(script.Parent.Core)

local M = { plots = {} }
local holds = {} -- [player] = { plot, at }
local templates = {}

local function getPigeonModel(species, opts)
	local key = species .. "|" .. (opts.mutation or "") .. "|" .. tostring(opts.burnt == true) .. "|" .. (opts.skin or "")
	if not templates[key] then templates[key] = MB.PigeonBase(species, opts) end
	return templates[key]:Clone(), key
end

------------------------------------------------------------------- visuals
local PERCH = { Color3.fromRGB(255, 112, 150), Color3.fromRGB(255, 190, 40), Color3.fromRGB(84, 220, 120), Color3.fromRGB(70, 180, 255) }
local LOCKED = Color3.fromRGB(196, 190, 226)
function M.refresh(s)
	local plot = s.plot
	if not plot then return end
	local want = {}
	local skin = s.data.skin ~= "" and s.data.skin or nil
	local slots = Core.slots(s)
	for i, id in Core.equipped(s) do
		if i > slots then break end
		local p = s.data.pigeons[id]
		want[id] = { slot = i, p = p, sig = table.concat({ i, p.s, p.m or "", tostring(p.b == true), skin or "" }, "|") }
	end
	for id, rec in plot.models do
		if not want[id] or want[id].sig ~= rec.sig then
			rec.model:Destroy()
			plot.models[id] = nil
		end
	end
	for id, w in want do
		if not plot.models[id] then
			local model = getPigeonModel(w.p.s, { mutation = w.p.m, burnt = w.p.b, skin = skin })
			local slot = plot.slots[w.slot]
			model:PivotTo(CFrame.new(slot.Position + Vector3.new(0, 0.3, 0)) * plot.rotation)
			model:SetAttribute("Seed", tonumber(id) % 97)
			model:AddTag("Pigeon")
			model.Parent = plot.folder
			plot.models[id] = { model = model, sig = w.sig }
		end
	end
	for i, slot in plot.slots do
		slot.Color = if i <= slots then PERCH[(i - 1) % 4 + 1] else LOCKED
	end
	Core.touch(s)
end

local function setLootLabel(plot, text)
	if plot.lootText.Text ~= text then plot.lootText.Text = text end
end

local function updatePlot(s)
	local plot = s.plot
	if not plot then return end
	setLootLabel(plot, Config.abbrev(s.data.loot) .. " / " .. Config.abbrev(Core.lootCap(s)))
	plot.steal.Enabled = s.data.loot >= Config.STEAL_MIN_LOOT and Core.now() >= s.shieldUntil and not Core.Global:GetAttribute("StealingOff")
end
M.updatePlot = updatePlot

------------------------------------------------------------------- assignment
function M.assign(s)
	for _, plot in M.plots do
		if not plot.owner then
			plot.owner = s
			s.plot = plot
			plot.model:SetAttribute("OwnerId", s.player.UserId)
			plot.ownerText.Text = s.player.DisplayName
			M.refresh(s)
			updatePlot(s)
			return true
		end
	end
	return false
end

function M.release(s)
	local plot = s.plot
	if not plot then return end
	for _, rec in plot.models do rec.model:Destroy() end
	plot.models = {}
	plot.owner = nil
	plot.model:SetAttribute("OwnerId", 0)
	plot.ownerText.Text = "Plot " .. plot.index
	plot.dome.Transparency = 1
	plot.steal.Enabled = false
	setLootLabel(plot, "0")
	for _, slot in plot.slots do slot.Color = LOCKED end
	s.plot = nil
end

------------------------------------------------------------------- loot
function M.collect(s)
	local amount = math.floor(s.data.loot)
	if amount < 1 then return 0 end
	s.data.loot -= amount
	Core.addCrumbs(s, amount)
	updatePlot(s)
	return amount
end

local function returnCarry(s, reason)
	local c = s.carry
	if not c then return end
	s.carry = nil
	s.player:SetAttribute("Carrying", nil)
	local v = Core.sessions[c.victim]
	if v then
		v.data.loot += c.amount
		Core.notify(c.victim, "Your stolen " .. Config.abbrev(c.amount) .. " crumbs came back!", "good")
		if v.plot then updatePlot(v) end
		Core.touch(v)
	end
	if reason then Core.notify(s.player, reason, "bad") end
	Core.touch(s)
end
M.returnCarry = returnCarry

function M.updateWanted()
	local best, amount = nil, 0
	for player, s in Core.sessions do
		if s.bounty > amount then best, amount = player, s.bounty end
	end
	Core.Global:SetAttribute("WantedUserId", best and best.UserId or 0)
	Core.Global:SetAttribute("WantedBounty", math.floor(amount))
end

local function bankCarry(s)
	local c = s.carry
	-- one dash (60 studs) plus launch pad speed is the fastest honest way home; anything quicker is a teleport exploit
	if (c.from - s.plot.pad.Position).Magnitude > 60 + (os.clock() - c.at) * 100 then
		return returnCarry(s, "The loot slipped away!")
	end
	s.carry = nil
	s.player:SetAttribute("Carrying", nil)
	Core.addCrumbs(s, c.amount)
	s.data.stats.stolen += c.amount
	s.bounty += math.floor(c.amount * Config.BOUNTY_RATE)
	M.updateWanted()
	Core.notify(s.player, "Heist complete! +" .. Config.abbrev(c.amount) .. " crumbs", "good")
end

local function visitPad(s)
	if s.carry then bankCarry(s) end
	if s.data.loot >= 1 and os.clock() - (s.padAt or 0) > 0.5 then
		s.padAt = os.clock()
		local n = M.collect(s)
		if n > 0 then Core.Remotes.Fx:FireClient(s.player, "Collect", n) end
	end
end

local function onPad(plot, hit)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	local s = player and Core.sessions[player]
	if s and s.plot == plot and Core.near(s, plot.pad.Position, 14) then visitPad(s) end
end

local function trySteal(player, plot)
	local s, v = Core.sessions[player], plot.owner
	local hold = holds[player]
	holds[player] = nil
	if not s or not v or v == s then return end
	if not s.plot then return Core.notify(player, "You need your own plot first", "bad") end
	local need = Config.stealTime(s.data.upgrades.SneakyHands)
	if not hold or hold.plot ~= plot or os.clock() - hold.at < need - 0.3 then return end -- server-side timing check
	if not Core.near(s, plot.pile.Position, 16) then return end
	if Core.Global:GetAttribute("StealingOff") then return Core.notify(player, "The host turned stealing off", "bad") end
	if Core.now() < v.shieldUntil then return Core.notify(player, "This plot is shielded!", "bad") end
	if s.carry then return Core.notify(player, "Bring your stolen loot home first!", "bad") end
	local victimId = v.player.UserId
	if os.clock() < (s.stealCd[victimId] or 0) then return Core.notify(player, "You just robbed this plot", "bad") end
	if v.data.loot < Config.STEAL_MIN_LOOT then return end
	local amount = math.floor(v.data.loot * Config.STEAL_FRACTION)
	v.data.loot -= amount
	s.stealCd[victimId] = os.clock() + Config.STEAL_COOLDOWN
	s.carry = { amount = amount, victim = v.player, from = plot.pile.Position, at = os.clock() }
	player:SetAttribute("Carrying", amount)
	updatePlot(v)
	Core.touch(s)
	Core.touch(v)
	Core.notify(player, "Stole " .. Config.abbrev(amount) .. "! Run to your own pad", "good")
	Core.notify(v.player, player.DisplayName .. " stole " .. Config.abbrev(amount) .. " crumbs! Slap them!", "bad")
end

------------------------------------------------------------------- shield
function M.startShield(s)
	local now = Core.now()
	if not s.plot or now < s.shieldReady then return false, "Shield is on cooldown" end
	local lvl = s.data.upgrades.ShieldTech
	s.shieldUntil = now + Config.shieldDuration(lvl)
	s.shieldReady = s.shieldUntil + Config.shieldCooldown(lvl)
	s.plot.dome.Transparency = 0
	updatePlot(s)
	Core.touch(s)
	return true, "Shield up for " .. Config.shieldDuration(lvl) .. "s"
end

------------------------------------------------------------------- teleports
local function teleport(s, cf)
	local root = Core.root(s.player)
	if not root then return false, "Respawning..." end
	if os.clock() < s.tpAt then return false, "Teleport is recharging" end
	if s.carry then return false, "You can't teleport with stolen loot!" end
	s.tpAt = os.clock() + Config.TP_COOLDOWN
	pcall(function() s.player:RequestStreamAroundAsync(cf.Position, 3) end)
	if not root.Parent or s.carry then return false, "Teleport cancelled" end
	s.player.Character:PivotTo(cf)
	Core.Remotes.Fx:FireClient(s.player, "Face", cf.LookVector)
	return true
end

M.teleport = teleport

function M.homeCFrame(s)
	local p, middle = s.plot.model.SpawnPoint.Position, s.plot.model.Base.Position
	return CFrame.lookAt(p + Vector3.new(0, 4, 0), Vector3.new(middle.X, p.Y + 4, middle.Z))
end

------------------------------------------------------------------- init
function M.init(map)
	for i = 1, Config.MAX_PLAYERS do
		local model = map.Plots:FindFirstChild("Plot_" .. i)
		local base = model.Base
		local plot = {
			index = i, model = model, pad = model.LootPad, pile = model.LootPile, steal = model.LootPile.StealPrompt, dome = model.ShieldDome,
			folder = model.Pigeons, lootText = model.LootPile.LootLabel.Text, ownerText = model.Sign.OwnerLabel.Text,
			rotation = base.CFrame.Rotation, slots = {}, models = {},
		}
		for k = 1, Config.HARD_SLOT_LIMIT do plot.slots[k] = model["Slot_" .. k] end
		M.plots[i] = plot
		plot.pad.Touched:Connect(function(hit) onPad(plot, hit) end)
		plot.steal.PromptButtonHoldBegan:Connect(function(player) holds[player] = { plot = plot, at = os.clock() } end)
		plot.steal.Triggered:Connect(function(player) trySteal(player, plot) end)
	end

	Core.actions.Shield = function(s) return M.startShield(s) end
	Core.actions.Home = function(s)
		if not s.plot then return false, "No plot" end
		return teleport(s, M.homeCFrame(s))
	end
	local stage = map.Plaza.BoxShop.Stage.Position
	local toShop = Vector3.new(stage.X, 0, stage.Z).Unit
	Core.actions.Plaza = function(s) -- lands in front of the box shop, facing it
		local pos = toShop * 58 + Vector3.new(toShop.Z, 0, -toShop.X) * math.random(-12, 12) + Vector3.new(0, 4, 0)
		return teleport(s, CFrame.lookAt(pos, pos + toShop))
	end

	local function tick(s, now)
		local cap = Core.lootCap(s)
		if s.data.loot < cap then s.data.loot = math.min(cap, s.data.loot + Core.income(s) * Config.INCOME_TICK) end
		if Core.near(s, s.plot.pad.Position, 7) then visitPad(s) elseif s.passes.AutoCollect then M.collect(s) end
		if s.plot.dome.Transparency == 0 and now >= s.shieldUntil then s.plot.dome.Transparency = 1 end
		if s.passes.AutoShield and now >= s.shieldReady then M.startShield(s) end
		updatePlot(s)
		Core.touch(s)
	end
	-- one batched economy tick for the whole server
	task.spawn(function()
		while true do
			task.wait(Config.INCOME_TICK)
			local now = Core.now()
			for player, s in Core.sessions do
				if s.plot then
					local ok, err = pcall(tick, s, now) -- one broken profile must never stop the income of 49 others
					if not ok then warn("[Income] " .. player.Name .. ": " .. tostring(err)) end
				end
			end
		end
	end)
end

function M.onLeave(s)
	returnCarry(s)
	holds[s.player] = nil
	for _, other in Core.sessions do other.stealCd[s.player.UserId] = nil end
	M.release(s)
end

return M
