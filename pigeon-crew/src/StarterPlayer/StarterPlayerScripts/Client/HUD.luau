-- HUD: currencies, navigation, event timers, boss bar, notifications, hatch reveal and world markers.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local MB = require(Shared:WaitForChild("ModelBuilder"))
local K = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Movement = require(script.Parent.Movement)
local Global = RS:WaitForChild("Remotes"):WaitForChild("Global")

local H = {}
local C = K.Colors
local CENTER = Enum.TextXAlignment.Center
local player = Players.LocalPlayer
local gui, ui = nil, {}
local state

local function now() return workspace:GetServerTimeNow() end
local function clock(sec)
	sec = math.max(0, math.ceil(sec))
	return ("%d:%02d"):format(sec // 60, sec % 60)
end

------------------------------------------------------------------- notifications
local toasts = {}
local toastColor = { good = C.green, bad = C.red, info = C.blue, event = C.purple }
function H.toast(str, kind)
	local color = toastColor[kind] or C.blue
	local f = K.frame(ui.toasts, { 0, 0 }, { 1, 0.2 }, C.dark, 0.4, { BackgroundTransparency = 0.1 })
	K.stroke(color, 3).Parent = f
	K.text(f, str, { 0.5, 0.5 }, { 0.92, 0.76 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 22, color = color:Lerp(C.text, 0.55) })
	local scale = K.new("UIScale", { Scale = 0.7, Parent = f })
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	table.insert(toasts, f)
	f.LayoutOrder = math.floor(os.clock() * 100) % 1000000
	if #toasts > 3 then table.remove(toasts, 1):Destroy() end
	task.delay(3.5, function()
		local i = table.find(toasts, f)
		if i then
			table.remove(toasts, i)
			f:Destroy()
		end
	end)
end

function H.collected(amount)
	local t = K.text(gui, "+" .. Config.abbrev(amount) .. " crumbs", { 0.5, 0.66 }, { 0.3, 0.08 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 44, color = C.yellow, outline = true, z = 3 })
	TweenService:Create(t, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.52), TextTransparency = 1 }):Play()
	task.delay(0.9, function() t:Destroy() end)
	K.sound("volume_slider.ogg", 0.4, 1.7)
end

------------------------------------------------------------------- hatch reveal
local reveal
function H.hatch(tier, results)
	if reveal then reveal:Destroy() end
	local turbo = state and state.passes.TurboHatch
	local r = K.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dark, BackgroundTransparency = 0.35, Text = "", AutoButtonColor = false, ZIndex = 20, Parent = gui })
	reveal = r
	r.Activated:Connect(function() r:Destroy() end)
	task.spawn(function()
		if not turbo then
			local v = K.viewport(r, { 0.5, 0.5 }, { 0.5, 0.6 }, MB.MysteryPizzaBox(tier), 1, 2)
			v.AnchorPoint = Vector2.new(0.5, 0.5)
			v.ZIndex = 21
			for i = 1, 8 do
				if not r.Parent then return end
				v.Rotation = if i % 2 == 0 then 7 else -7
				task.wait(0.08)
			end
			v:Destroy()
		end
		if not r.Parent then return end
		local n = #results
		for i, res in results do
			local s = Config.Species[res.s]
			local color = Config.Rarities[s.rarity].color
			local box = K.frame(r, { 0.5 + (i - (n + 1) / 2) * 0.3, 0.48 }, { 0.3, 0.8 }, nil, nil, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 21 })
			local glow = K.frame(box, { 0.5, 0.44 }, { 0.85, 0.85 }, color, 0.5, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0.55, ZIndex = 21 })
			K.aspect(1).Parent = glow
			local v = K.pigeonView(box, { 0.5, 0.42 }, { 1, 0.75 }, { s = res.s }, "", true)
			v.AnchorPoint = Vector2.new(0.5, 0.5)
			v.ZIndex = 22
			local scale = K.new("UIScale", { Scale = 0.4, Parent = box })
			TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			K.text(box, s.name, { 0.5, 0.84 }, { 1.1, 0.1 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 40, outline = true, z = 23 })
			K.text(box, s.rarity:upper() .. "   +" .. Config.abbrev(s.income * (state and state.mult or 1)) .. " / s", { 0.5, 0.94 }, { 1.1, 0.08 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 30, outline = true, color = color, z = 23 })
		end
		K.sound("action_get_up.mp3", 0.5, 1.4)
		task.wait(if turbo then 0.7 else 1.5)
		r:Destroy()
	end)
end

------------------------------------------------------------------- world markers: wanted + carrying
local markers = {}
local function marker(p, str, color)
	local head = p.Character and p.Character:FindFirstChild("Head")
	local g = markers[p]
	if not str or not head then
		if g then g:Destroy() markers[p] = nil end
		return
	end
	if not g or not g.Parent then
		g = K.new("BillboardGui", { Size = UDim2.fromScale(9, 2.2), StudsOffset = Vector3.new(0, 3.6, 0), AlwaysOnTop = true, MaxDistance = 250, ResetOnSpawn = false, Parent = gui.Parent })
		K.text(g, "", { 0, 0 }, { 1, 1 }, { align = CENTER, max = 60, outline = true }).Name = "Text"
		markers[p] = g
	end
	g.Adornee = head
	g:FindFirstChildOfClass("TextLabel").Text = str
	g:FindFirstChildOfClass("TextLabel").TextColor3 = color
end

------------------------------------------------------------------- boss fight: red circles, shots, goal signs, result
local function disc(pos, r, color, tr)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, color, tr
	p.Size = Vector3.new(0.3, r * 2, r * 2)
	p.CFrame = CFrame.new(pos.X, 0.6, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = workspace
	return p
end

local function bossNear()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude < 130
end

function H.bossZones(zones)
	if not bossNear() then return end
	for _, z in zones do
		local rim, fill = disc(z[1], z[2], Color3.fromRGB(255, 40, 120), 0.45), disc(z[1], 0.5, Color3.fromRGB(200, 0, 90), 0.2)
		fill.CFrame += Vector3.new(0, 0.1, 0)
		TweenService:Create(fill, TweenInfo.new(Config.BOSS_WARN, Enum.EasingStyle.Linear), { Size = Vector3.new(0.3, z[2] * 2, z[2] * 2) }):Play()
		task.delay(Config.BOSS_WARN, function()
			rim:Destroy()
			fill.Color = C.yellow
			TweenService:Create(fill, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			task.wait(0.3)
			fill:Destroy()
		end)
	end
	task.delay(Config.BOSS_WARN, function() K.sound("impact_explosion_03.mp3", 0.35) end)
end

function H.bossPop(pos)
	if not bossNear() then return end
	local p = disc(pos, 2, C.yellow, 0.3)
	TweenService:Create(p, TweenInfo.new(0.4), { Size = Vector3.new(0.3, 18, 18), Transparency = 1 }):Play()
	task.delay(0.4, function() p:Destroy() end)
	K.sound("action_get_up.mp3", 0.5, 1.7)
end

function H.bossShot(pos)
	if not bossNear() then return end
	local p = disc(pos, 2, Color3.fromRGB(206, 124, 52), 0)
	p.Shape, p.Size, p.Position = Enum.PartType.Ball, Vector3.new(4, 4, 4), pos + Vector3.new(0, 8, 0)
	TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Position = Vector3.new(0, 22, 0) }):Play()
	K.sound("impact_explosion_03.mp3", 0.5, 1.5)
	task.delay(0.5, function()
		p:Destroy()
		H.bossPop(Vector3.new(0, 0, 0))
	end)
end

local function sign(m) -- what to do with this thing: SLAP!, SQUASH, 1, GRAB, LOAD
	local anchor = m.PrimaryPart
	if not anchor then return end
	local g = K.new("BillboardGui", { Name = "BossSign", Adornee = anchor, Size = UDim2.fromScale(9, 3.4), StudsOffsetWorldSpace = Vector3.new(0, if m.Name == "BossCannon" then 17 else 10, 0), LightInfluence = 0, MaxDistance = 160, ResetOnSpawn = false, Parent = gui.Parent })
	local bubble = K.frame(g, { 0, 0 }, { 1, 0.78 }, C.yellow, 0.4)
	K.stroke(C.dark, 3).Parent = bubble
	local t = K.text(bubble, "", { 0.06, 0.1 }, { 0.88, 0.8 }, { align = CENTER, color = C.dark, max = 60 })
	local function draw()
		local hits = m:GetAttribute("Hits")
		t.Text = (m:GetAttribute("Word") or "") .. (if hits then " x" .. hits else "")
		if m.Name == "BossPad" then g.Enabled = m:GetAttribute("Active") == true end
		if m.Name == "BombCrate" then g.Enabled = not player:GetAttribute("BossBomb") end
		if m.Name == "BossCannon" then bubble.BackgroundColor3 = if player:GetAttribute("BossBomb") then C.green else C.grey end
	end
	draw()
	m.AttributeChanged:Connect(draw)
	local mine = player:GetAttributeChangedSignal("BossBomb"):Connect(draw)
	m.AncestryChanged:Connect(function()
		if m:IsDescendantOf(workspace) then return end
		mine:Disconnect()
		g:Destroy()
	end)
end

local result
function H.bossResult(r)
	if result then result:Destroy() end
	ui.toasts.Visible = false -- the card says it all
	local def = Config.Bosses[r.kind]
	local f = K.frame(gui, { 0.5, 0.2 }, { 0.46, 0.5 }, C.dark, 0.08, { AnchorPoint = Vector2.new(0.5, 0), ZIndex = 25, BackgroundTransparency = 0.05 })
	result = f
	K.aspect(1.5).Parent = f
	K.stroke(C.yellow, 4).Parent = f
	Icons.view(f, "Boss" .. r.kind, { 0.5, 0.02 }, { 0.34, 0.34 }, 26)
	K.text(f, def.name:upper() .. " DEFEATED!", { 0.5, 0.26 }, { 0.92, 0.13 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 36, color = C.yellow, z = 26 })
	for i, who in r.top do
		local row = K.frame(f, { 0.07, 0.24 + i * 0.11 }, { 0.86, 0.1 }, ({ C.yellow, Color3.fromRGB(206, 214, 236), Color3.fromRGB(226, 150, 90) })[i], 0.4, { ZIndex = 26 })
		K.text(row, i .. ".  " .. who[1], { 0.04, 0.1 }, { 0.6, 0.8 }, { max = 24, color = C.dark, z = 27 })
		K.text(row, Config.abbrev(who[2]) .. " dmg", { 0.64, 0.1 }, { 0.32, 0.8 }, { max = 24, color = C.dark, align = Enum.TextXAlignment.Right, z = 27 })
	end
	local pay = K.frame(f, { 0.07, 0.72 }, { 0.86, 0.2 }, C.panel, 0.3, { ZIndex = 26 })
	Icons.view(pay, "Token", { 0.12, 0.5 }, { 0.9, 0.9 }, 27)
	K.text(pay, "+" .. r.tokens, { 0.2, 0.15 }, { 0.2, 0.7 }, { max = 34, outline = true, z = 27 })
	Icons.view(pay, "Crumbs", { 0.52, 0.5 }, { 0.9, 0.9 }, 27)
	K.text(pay, "+" .. Config.abbrev(r.crumbs), { 0.6, 0.15 }, { 0.36, 0.7 }, { max = 34, outline = true, z = 27 })
	local scale = K.new("UIScale", { Scale = 0.5, Parent = f })
	TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	K.sound("action_get_up.mp3", 0.6, 1.2)
	task.delay(6, function()
		f:Destroy()
		if result == f then ui.toasts.Visible = true end
	end)
end

------------------------------------------------------------------- state
local function hint(S)
	if S.plot == 0 then return "All plots are taken right now. You get one as soon as it is free." end
	if S.carrying > 0 then return "Run to YOUR yellow pad to bank " .. Config.abbrev(S.carrying) .. " stolen crumbs!" end
	if (S.boxes.Street or 0) > 0 then return "You have a free Street Box! Open it in Pigeons" end
	if S.hatched == 0 then return "Tap PLAZA and open your first Street Box! Only 25 crumbs" end
	local worst, best, onDuty = math.huge, 0, 0
	for _, p in S.pigeons do
		if p.e then
			onDuty += 1
			worst = math.min(worst, p.inc)
		else
			best = math.max(best, p.inc)
		end
	end
	if best > 0 and (onDuty < S.slots or best > worst) then return "More income is waiting! Open Pigeons and tap EQUIP BEST" end
	if S.crumbs >= S.rebirthCost then return "You can REBIRTH for more income!" end
	if S.loot >= S.lootCap then return "Your crumb pile is full! Step on your yellow pad" end
	if S.hatched < 4 then return "Step on your yellow pad to collect, then open more boxes" end
	return ""
end

function H.update(S)
	state = S
	ui.crumbs.Text = Config.abbrev(S.crumbs)
	ui.tokens.Text = Config.abbrev(S.tokens)
	ui.rebirths.Text = S.rebirths .. "   x" .. S.mult
	ui.loot.Text = ("%s / %s    +%s / s"):format(Config.abbrev(S.loot), Config.abbrev(S.lootCap), Config.abbrev(S.income))
	ui.lootFill.Size = UDim2.fromScale(math.clamp(S.loot / math.max(S.lootCap, 1), 0.02, 1), 1)
	ui.lootFill.BackgroundColor3 = if S.loot >= S.lootCap then C.red else C.orange
	ui.hint.Text = hint(S)
	ui.host.Visible = S.isHost
	ui.rebirthBadge.Visible = S.crumbs >= S.rebirthCost
	local free = S.boxes.Street or 0
	ui.boxBadge.Visible = free > 0
	ui.boxBadge.Text.Text = tostring(free)
end

local function tick()
	local t = now()
	local rain = (Global:GetAttribute("RainUntil") or 0) - t
	ui.rain.Text = if rain > 0 then "RAIN " .. clock(rain) else clock((Global:GetAttribute("NextRain") or t) - t)
	ui.rain.TextColor3 = if rain > 0 then C.yellow else C.text
	ui.nextBoss.Text = clock((Global:GetAttribute("NextBoss") or t) - t)
	local luck = (Global:GetAttribute("LuckUntil") or 0) - t
	ui.luckChip.Visible = luck > 0
	ui.luck.Text = "2x " .. clock(luck)
	local bossMax = Global:GetAttribute("BossMax") or 0
	ui.boss.Visible, ui.chips.Visible = bossMax > 0, bossMax == 0
	local kind = Global:GetAttribute(if bossMax > 0 then "BossKind" else "NextBossKind")
	if kind and kind ~= ui.kind then
		ui.kind = kind
		for _, holder in { ui.bossFace, ui.nextFace } do
			K.clear(holder)
			Icons.view(holder, "Boss" .. kind, { 0.5, 0.5 }, { 1, 1 }, 4)
		end
		ui.bossFill.BackgroundColor3 = Config.Bosses[kind].color
		ui.bossRing.Color = Config.Bosses[kind].color
		ui.bossName.Text = Config.Bosses[kind].name:upper()
	end
	if bossMax > 0 and kind then
		local hp, def = Global:GetAttribute("BossHp") or 0, Config.Bosses[kind]
		local share = math.clamp(hp / bossMax, 0, 1)
		if share ~= ui.share then
			ui.share = share
			ui.bossFill.Size = UDim2.fromScale(math.max(share, 0.001), 1)
			TweenService:Create(ui.bossTrail, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(math.max(share, 0.001), 1) }):Play()
		end
		ui.bossHp.Text = Config.abbrev(hp) .. " / " .. Config.abbrev(bossMax)
		local left = (Global:GetAttribute("BossEnds") or t) - t
		ui.bossTime.Text = clock(left)
		ui.bossTime.TextColor3 = if left < 30 then C.red else C.text
		local open = Global:GetAttribute("BossOpen") == true
		local need, done = Global:GetAttribute("BossNeed") or 1, Global:GetAttribute("BossDone") or 0
		local openLeft = math.max(0, (Global:GetAttribute("BossOpenUntil") or t) - t)
		ui.job.BackgroundColor3 = if open then C.green else C.dark
		ui.jobText.Text = if open then "NOW! SLAP THE BOSS!   " .. math.ceil(openLeft) .. "s"
			elseif player:GetAttribute("BossBomb") then "CARRY THE BOMB TO THE CANNON!   " .. done .. " / " .. need
			else def.job .. "   " .. done .. " / " .. need
		ui.jobFill.Size = UDim2.fromScale(if open then math.clamp(openLeft / Config.BOSS_OPEN, 0.001, 1) else math.max(done / need, 0.001), 1)
		ui.jobFill.BackgroundColor3 = if open then C.orange else C.blue
	end

	if state then
		local left = state.shieldUntil - t
		if left > 0 then K.setButton(ui.shield, math.ceil(left) .. "s", C.blue)
		elseif t < state.shieldReady then K.setButton(ui.shield, math.ceil(state.shieldReady - t) .. "s", C.grey)
		else K.setButton(ui.shield, "Shield", C.green) end
	end
	local dash = Movement.dashReadyAt - os.clock()
	K.setButton(ui.dash, if dash > 0 then ("%.1f"):format(dash) else ui.dashName, if dash > 0 then C.grey else C.orange)

	local wantedId, bounty = Global:GetAttribute("WantedUserId") or 0, Global:GetAttribute("WantedBounty") or 0
	ui.wanted.Visible = wantedId ~= 0 and bounty > 0
	for _, p in Players:GetPlayers() do
		local carrying = p:GetAttribute("Carrying")
		if carrying then
			marker(p, "THIEF  " .. Config.abbrev(carrying) .. " crumbs", C.red)
		elseif p.UserId == wantedId and bounty > 0 then
			ui.wanted.Text = "MOST WANTED: " .. p.DisplayName .. "   bounty " .. Config.abbrev(bounty)
			marker(p, "WANTED  " .. Config.abbrev(bounty), C.yellow)
		else
			marker(p, nil)
		end
	end
end

------------------------------------------------------------------- build
function H.init(act)
	gui = K.new("ScreenGui", { Name = "PigeonCrew", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5, Parent = player:WaitForChild("PlayerGui") })

	-- currencies: dark pills with the icon popping out on the left
	local wallet = K.frame(gui, { 0.012, 0.02 }, { 0.2, 0.25 }, nil)
	K.aspect(1.5).Parent = wallet
	local function pill(i, icon, color)
		local f = K.frame(wallet, { 0.08, (i - 1) * 0.345 }, { 0.92, 0.27 }, C.dark, 0.5, { BackgroundTransparency = 0.12 })
		K.stroke(color, 2.5).Parent = f
		Icons.view(f, icon, { 0.02, 0.48 }, { 1, 1.5 }, 3)
		return K.text(f, "...", { 0.2, 0.12 }, { 0.75, 0.76 }, { max = 34, color = color:Lerp(C.text, 0.35) })
	end
	ui.crumbs, ui.tokens, ui.rebirths = pill(1, "Crumbs", C.yellow), pill(2, "Token", C.orange), pill(3, "Rebirth", C.purple)

	-- navigation tiles: the icon is bigger than its tile and the word sits on the lower edge
	local function tile(parent, icon, str, color, order, fn, size)
		local b = K.button(parent, str, { 0, 0 }, size or { 1, 1 }, color, fn, { max = 24, radius = 0.26 })
		b.LayoutOrder = order
		b.Label.Position, b.Label.Size, b.Label.ZIndex = UDim2.fromScale(0.5, 0.8), UDim2.fromScale(1, 0.34), 4
		Icons.view(b, icon, { 0.5, 0.34 }, { 1, 0.94 }, 3)
		return b
	end
	local function badge(b, str)
		local f = K.frame(b, { 0.96, 0.04 }, { 0.4, 0.4 }, C.red, 0.5, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Visible = false })
		K.aspect(1).Parent = f
		K.stroke(C.text, 2).Parent = f
		K.text(f, str, { 0.1, 0.08 }, { 0.8, 0.84 }, { align = CENTER, max = 22, z = 7 }).Name = "Text"
		return f
	end
	local function grid(parent, pos, size, anchor, ratio)
		local g = K.frame(parent, pos, size, nil, nil, { AnchorPoint = Vector2.new(anchor, 0) })
		K.aspect(ratio).Parent = g
		K.new("UIGridLayout", { CellSize = UDim2.fromScale(0.465, 0.465), CellPadding = UDim2.fromScale(0.07, 0.07), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = if anchor == 1 then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left, Parent = g })
		return g
	end
	local left = K.frame(gui, { 0.012, 0.3 }, { 0.17, 0.45 }, nil)
	K.aspect(0.72).Parent = left

	-- the shop: the one golden tile, wide, with a light that runs across it and a bag that hops
	local shop = K.button(left, "SHOP", { 0, 0 }, { 1, 0.31 }, C.yellow, function() Panels.open("Shop") end, { max = 40, radius = 0.26 })
	shop.Label.Position, shop.Label.Size = UDim2.fromScale(0.67, 0.36), UDim2.fromScale(0.58, 0.5)
	K.text(shop, "Passes and boosts", { 0.67, 0.68 }, { 0.58, 0.24 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 16, color = C.dark, z = 3 })
	local shopIcon = Icons.view(shop, "Shop", { 0.18, 0.4 }, { 0.6, 1.25 }, 4)
	local glint = K.frame(shop, { 0, 0 }, { 1, 1 }, C.text, 0.26, { ZIndex = 2 })
	local beam = K.new("UIGradient", { Rotation = 20, Offset = Vector2.new(-1, 0), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) }), Parent = glint })
	task.spawn(function()
		while true do
			task.wait(4)
			beam.Offset = Vector2.new(-1, 0)
			TweenService:Create(beam, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Offset = Vector2.new(1, 0) }):Play()
			for _, a in { 12, -10, 6, 0 } do
				TweenService:Create(shopIcon, TweenInfo.new(0.12, Enum.EasingStyle.Sine), { Rotation = a, Position = UDim2.fromScale(0.18, if a == 0 then 0.4 else 0.3) }):Play()
				task.wait(0.12)
			end
		end
	end)

	local nav = grid(left, { 0, 0.37 }, { 1, 0.63 }, 0, 1.143)
	ui.boxBadge = badge(tile(nav, "Pigeons", "Pigeons", C.blue, 1, function() Panels.open("Pigeons") end), "1")
	ui.rebirthBadge = badge(tile(nav, "Rebirth", "Rebirth", C.purple, 2, function() Panels.open("Rebirth") end), "!")
	tile(nav, "Skins", "Skins", C.pink, 3, function() Panels.open("Skins") end)
	tile(nav, "Codes", "Codes", C.robux, 4, function() Panels.open("Codes") end)
	ui.host = tile(gui, "Host", "Host", C.orange, 5, function() Panels.open("Host") end, { 0.1, 0.1 })
	ui.host.Position = UDim2.fromScale(0.22, 0.025)
	K.aspect(1).Parent = ui.host
	ui.host.Visible = false

	-- right actions (kept above the mobile jump button)
	local right = grid(gui, { 0.988, 0.3 }, { 0.17, 0.29 }, 1, 1.12)
	tile(right, "Home", "Home", C.green, 1, function() act("Home") end)
	tile(right, "Plaza", "Plaza", C.orange, 2, function() act("Plaza") end)
	ui.shield = tile(right, "Shield", "Shield", C.green, 3, function() act("Shield") end)
	local sprint
	sprint = tile(right, "Sprint", "Sprint", C.grey, 4, function() K.setButton(sprint, nil, if Movement.toggleSprint() then C.green else C.grey) end)
	ui.dash = K.button(gui, "DASH", { 0.79, 0.97 }, { 0.1, 0.17 }, C.orange, Movement.dash, { anchor = { 0.5, 1 }, ratio = 1, radius = 0.5 })
	ui.dash.Label.Position, ui.dash.Label.Size, ui.dash.Label.ZIndex = UDim2.fromScale(0.5, 0.74), UDim2.fromScale(0.8, 0.28), 4
	Icons.view(ui.dash, "Dash", { 0.5, 0.34 }, { 0.62, 0.62 }, 3)
	local function labels()
		ui.dashName = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then "DASH [Q]" else "DASH"
	end
	labels()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(labels)

	-- top centre: one chip per event
	ui.chips = K.frame(gui, { 0.5, 0.02 }, { 0.46, 0.07 }, nil, nil, { AnchorPoint = Vector2.new(0.5, 0) })
	K.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.07, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = ui.chips })
	local function chip(order, icon, color)
		local f = K.frame(ui.chips, { 0, 0 }, { 0.27, 0.9 }, C.dark, 0.5, { LayoutOrder = order, BackgroundTransparency = 0.12 })
		K.stroke(color, 2.5).Parent = f
		local hold = K.frame(f, { 0.06, 0.46 }, { 1, 1.45 }, nil, nil, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3 })
		K.aspect(1).Parent = hold
		if icon then Icons.view(hold, icon, { 0.5, 0.5 }, { 1, 1 }, 4) end
		return K.text(f, "", { 0.26, 0.12 }, { 0.68, 0.76 }, { align = CENTER, max = 28 }), f, hold
	end
	ui.rain = chip(1, "Rain", C.yellow)
	local _
	ui.nextBoss, _, ui.nextFace = chip(2, nil, C.red)
	ui.luck, ui.luckChip = chip(3, "Luck", C.green)

	-- boss bar: portrait, name, HP with a trail, time left and the current job
	ui.boss = K.frame(gui, { 0.5, 0.02 }, { 0.44, 0.15 }, nil, nil, { AnchorPoint = Vector2.new(0.5, 0), Visible = false })
	local body = K.frame(ui.boss, { 0.08, 0.04 }, { 0.92, 0.56 }, C.dark, 0.3, { BackgroundTransparency = 0.08 })
	ui.bossRing = K.stroke(C.red, 3)
	ui.bossRing.Parent = body
	ui.bossFace = K.frame(ui.boss, { 0.065, 0.32 }, { 1, 0.98 }, nil, nil, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4 })
	K.aspect(1).Parent = ui.bossFace
	ui.bossName = K.text(body, "", { 0.135, 0.06 }, { 0.58, 0.42 }, { max = 28, outline = true })
	ui.bossTime = K.text(body, "", { 0.78, 0.06 }, { 0.19, 0.42 }, { max = 28, align = Enum.TextXAlignment.Right, outline = true })
	local bar = K.frame(body, { 0.135, 0.52 }, { 0.835, 0.36 }, Color3.fromRGB(26, 18, 66), 0.5)
	ui.bossTrail = K.frame(bar, { 0, 0 }, { 1, 1 }, C.text, 0.5)
	ui.bossFill = K.frame(bar, { 0, 0 }, { 1, 1 }, C.red, 0.5, { ZIndex = 2 })
	K.shine(ui.bossFill, 60)
	for k = 1, 3 do K.frame(bar, { k * 0.25, 0.1 }, { 0.004, 0.8 }, C.dark, nil, { ZIndex = 3, BackgroundTransparency = 0.5 }) end
	ui.bossHp = K.text(bar, "", { 0, 0.04 }, { 1, 0.92 }, { align = CENTER, max = 22, outline = true, z = 4 })
	ui.job = K.frame(ui.boss, { 0.17, 0.64 }, { 0.74, 0.32 }, C.dark, 0.5, { ClipsDescendants = true })
	K.stroke(C.text, 2).Parent = ui.job
	ui.jobFill = K.frame(ui.job, { 0, 0 }, { 0.001, 1 }, C.blue, 0.5, { BackgroundTransparency = 0.25 })
	ui.jobText = K.text(ui.job, "", { 0.04, 0.1 }, { 0.92, 0.8 }, { align = CENTER, max = 22, outline = true, z = 3 })
	CollectionService:GetInstanceAddedSignal("BossGoal"):Connect(sign)
	for _, m in CollectionService:GetTagged("BossGoal") do task.spawn(sign, m) end
	ui.wanted = K.text(gui, "", { 0.5, 0.17 }, { 0.42, 0.05 }, { anchor = { 0.5, 0 }, align = CENTER, max = 24, color = C.yellow, outline = true })
	ui.wanted.Visible = false
	ui.toasts = K.frame(gui, { 0.5, 0.23 }, { 0.4, 0.3 }, nil, nil, { AnchorPoint = Vector2.new(0.5, 0), ZIndex = 30 })
	K.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0.02, 0), Parent = ui.toasts })

	-- bottom centre, above the hotbar
	local pile = K.frame(gui, { 0.5, 0.82 }, { 0.3, 0.055 }, C.dark, 0.5, { AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 0.12 })
	K.stroke(C.yellow, 2.5).Parent = pile
	Icons.view(pile, "LootCap", { 0, 0.4 }, { 1, 1.7 }, 4)
	ui.lootFill = K.frame(pile, { 0, 0 }, { 0.02, 1 }, C.orange, 0.5)
	K.shine(ui.lootFill, 50)
	ui.loot = K.text(pile, "", { 0.5, 0.5 }, { 0.94, 0.8 }, { anchor = { 0.5, 0.5 }, align = CENTER, max = 24, outline = true, z = 3 })
	ui.hint = K.text(gui, "Loading your flock...", { 0.5, 0.745 }, { 0.5, 0.06 }, { anchor = { 0.5, 1 }, align = CENTER, max = 28, outline = true })

	Players.PlayerRemoving:Connect(function(p) marker(p, nil) end)
	task.spawn(function()
		while true do
			tick()
			task.wait(0.2)
		end
	end)
	return gui
end

return H
