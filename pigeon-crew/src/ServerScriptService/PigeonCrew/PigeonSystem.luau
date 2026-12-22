-- PigeonSystem: boxes, inventory, rebirth, toaster, bird bath, upgrades.
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Core = require(script.Parent.Core)
local Plot = require(script.Parent.PlotSystem)

local M = {}
local rng = Random.new()
local stations = {}

local function luck() return if Core.now() < (Core.Global:GetAttribute("LuckUntil") or 0) then 2 else 1 end

local function rollSpecies(tier)
	local odds, x = Config.getOdds(tier, luck()), rng:NextNumber()
	local pick = "Common"
	for _, r in Config.RarityOrder do
		if odds[r] > 0 then
			pick = r
			if x < odds[r] then break end
			x -= odds[r]
		end
	end
	local list = Config.SpeciesByRarity[pick]
	return list[rng:NextInteger(1, #list)]
end

local function rollMutation(odds) -- odds in percent
	local x, pick = rng:NextNumber() * 100, nil
	for _, k in Config.MutationOrder do
		if odds[k] then
			pick = k
			x -= odds[k]
			if x < 0 then break end
		end
	end
	return pick
end

local function getPigeon(s, id) return type(id) == "string" and s.data.pigeons[id] or nil end
local function atStation(s, name) return Core.near(s, stations[name], 32) end

local function open(s, tier)
	local species = rollSpecies(tier)
	local id = Core.addPigeon(s, species)
	s.data.stats.hatched += 1
	if species == "cyber" or species == "royal" then
		Core.notifyAll(s.player.DisplayName .. " hatched a " .. Config.Species[species].name .. "!", "event")
	end
	return { id = id, s = species }
end

local function hatchReady(s, count)
	if count ~= 1 and count ~= 3 then return false, "Bad amount" end
	if count == 3 and not s.passes.TurboHatch then return false, "Turbo Hatch needed" end
	if os.clock() < s.hatchAt then return false, "Still opening..." end
	if Core.countPigeons(s) + count > Config.MAX_PIGEONS then return false, "Inventory full. Sell some pigeons!" end
	return true
end

local function finishHatch(s, results)
	s.hatchAt = os.clock() + (if s.passes.TurboHatch then Config.HATCH_COOLDOWN_TURBO else Config.HATCH_COOLDOWN)
	Plot.refresh(s)
	return true, results
end

function M.init(map)
	stations.Boxes = map.Plaza.BoxShop.Stage.Position
	stations.Toaster = map.Plaza.MegaToaster:GetPivot().Position
	stations.Bath = map.Plaza.BirdBath:GetPivot().Position
	stations.Upgrades = map.Plaza.UpgradeStation:GetPivot().Position

	local A = Core.actions

	A.BuyBox = function(s, tier, count)
		if type(tier) ~= "string" or not Config.Boxes[tier] then return false, "Unknown box" end
		count = count or 1
		local ok, err = hatchReady(s, count)
		if not ok then return false, err end
		if not Core.near(s, stations.Boxes, 45) then return false, "Go to the box shop" end
		local price = 0
		for i = 0, count - 1 do price += Config.boxPrice(tier, s.data.streetBought + i) end
		if not Core.spend(s, "crumbs", price) then return false, "Not enough crumbs" end
		if tier == "Street" then s.data.streetBought += count end
		local results = {}
		for i = 1, count do results[i] = open(s, tier) end
		return finishHatch(s, results)
	end

	A.OpenBox = function(s, tier) -- boxes already owned (promo codes)
		if type(tier) ~= "string" or not Config.Boxes[tier] then return false, "Unknown box" end
		local ok, err = hatchReady(s, 1)
		if not ok then return false, err end
		if (s.data.boxes[tier] or 0) < 1 then return false, "No box to open" end
		s.data.boxes[tier] -= 1
		return finishHatch(s, { open(s, tier) })
	end

	A.Equip = function(s, id, on)
		local p = getPigeon(s, id)
		if not p then return false, "Unknown pigeon" end
		local count = #Core.equipped(s)
		if on == true and not p.e then
			if count >= Core.slots(s) then return false, "All perches are full" end
			p.e = true
		elseif on == false and p.e then
			p.e = false
		end
		Plot.refresh(s)
		return true
	end

	A.EquipBest = function(s)
		local ids = {}
		for id, p in s.data.pigeons do p.e = false table.insert(ids, id) end
		table.sort(ids, function(a, b)
			local x, y = Core.pigeonIncome(s, s.data.pigeons[a]), Core.pigeonIncome(s, s.data.pigeons[b])
			if x == y then return tonumber(a) < tonumber(b) end
			return x > y
		end)
		for i = 1, math.min(#ids, Core.slots(s)) do s.data.pigeons[ids[i]].e = true end
		Plot.refresh(s)
		return true, "Best pigeons on duty!"
	end

	A.Sell = function(s, id)
		local p = getPigeon(s, id)
		if not p then return false, "Unknown pigeon" end
		if Core.countPigeons(s) <= 1 then return false, "You need at least 1 pigeon" end
		s.data.pigeons[id] = nil
		Core.addCrumbs(s, Config.sellPrice(p.s))
		Plot.refresh(s)
		return true
	end

	A.Rebirth = function(s)
		if s.carry then return false, "Bank your stolen loot first" end
		local cost = Config.rebirthCost(s.data.rebirths)
		if s.data.crumbs < cost then return false, "You need " .. Config.abbrev(cost) .. " crumbs" end
		local bestId, best = nil, -1
		for id, p in s.data.pigeons do
			local v = Core.pigeonIncome(s, p)
			if v > best then bestId, best = id, v end
		end
		local keep = s.data.pigeons[bestId] or { s = Config.STARTER_SPECIES }
		keep.e = true
		s.data.pigeons = { [bestId or "1"] = keep } -- the best pigeon always stays
		s.data.crumbs = Config.START_CRUMBS
		s.data.loot = 0
		s.data.rebirths += 1
		Plot.refresh(s)
		Plot.updatePlot(s)
		M.updateStats(s)
		Core.notifyAll(s.player.DisplayName .. " reached Rebirth " .. s.data.rebirths .. "!", "event")
		return true, "Rebirth! x" .. Config.rebirthMult(s.data.rebirths) .. " income"
	end

	A.Toast = function(s, id, useTicket)
		local p = getPigeon(s, id)
		if not p then return false, "Unknown pigeon" end
		if not atStation(s, "Toaster") then return false, "Go to the Mega Toaster" end
		if p.b then return false, "Burnt! Wash it first" end
		if os.clock() < s.toastAt then return false, "The toaster is hot" end
		useTicket = useTicket == true
		if useTicket and s.data.tickets < 1 then return false, "No Safe Toast Tickets" end
		if not Core.spend(s, "crumbs", Config.toastPrice(p.s, p.m)) then return false, "Not enough crumbs" end
		s.toastAt = os.clock() + Config.TOAST_COOLDOWN
		if useTicket then s.data.tickets -= 1 end
		if useTicket or rng:NextNumber() < Config.toastChance(s.data.upgrades.ToasterLuck) then
			local rolled = rollMutation(Config.ToastOdds)
			local better = not p.m or Config.Mutations[rolled].mult > Config.Mutations[p.m].mult
			if better then p.m = rolled end -- a toast never makes a mutation worse
			Plot.refresh(s)
			return true, { m = rolled, kept = not better }
		end
		p.b = true
		Plot.refresh(s)
		return true, { burnt = true }
	end

	A.Wash = function(s, id)
		local p = getPigeon(s, id)
		if not p or not p.b then return false, "This pigeon is clean" end
		if not atStation(s, "Bath") then return false, "Go to the Bird Bath" end
		if not Core.spend(s, "crumbs", Config.washPrice(p.s)) then return false, "Not enough crumbs" end
		p.b = nil
		Plot.refresh(s)
		return true, "Squeaky clean!"
	end

	A.InstantWash = function(s, id) -- paid credit, works anywhere
		local p = getPigeon(s, id)
		if not p or not p.b then return false, "This pigeon is clean" end
		if s.data.washes < 1 then return false, "No Instant Wash left" end
		s.data.washes -= 1
		p.b = nil
		Plot.refresh(s)
		return true, "Squeaky clean!"
	end

	A.Reroll = function(s, id)
		local p = getPigeon(s, id)
		if not p or not p.m then return false, "This pigeon has no mutation" end
		local odds = Config.RerollOdds[p.m]
		if not odds then return false, "Cosmic is already the best mutation!" end
		if s.data.rerolls < 1 then return false, "No Mutation Rerolls left" end
		s.data.rerolls -= 1
		p.m = rollMutation(odds)
		Plot.refresh(s)
		return true, { m = p.m }
	end

	A.Upgrade = function(s, key)
		local u = type(key) == "string" and Config.Upgrades[key]
		if not u then return false, "Unknown upgrade" end
		if not atStation(s, "Upgrades") then return false, "Go to the Upgrade Station" end
		local level = s.data.upgrades[key]
		local cost = Config.upgradeCost(key, level)
		if not cost then return false, "Already maxed" end
		if not Core.spend(s, u.currency, cost) then return false, "Not enough " .. (u.currency == "tokens" and "Boss Pizza Tokens" or "crumbs") end
		s.data.upgrades[key] = level + 1
		Plot.refresh(s)
		return true, u.name .. " is now level " .. (level + 1)
	end

	A.WearSkin = function(s, key)
		if key ~= "" and not (type(key) == "string" and s.data.skins[key]) then return false, "You don't own this skin" end
		if os.clock() < (s.skinAt or 0) then return false, "Wait a moment" end -- every change rebuilds up to 12 models for everyone
		s.skinAt = os.clock() + 1
		s.data.skin = key
		Plot.refresh(s)
		return true
	end
end

function M.updateStats(s)
	local ls = s.player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		for _, n in { "Rebirths", "Pigeons" } do
			local v = Instance.new("IntValue")
			v.Name = n
			v.Parent = ls
		end
		ls.Parent = s.player
	end
	ls.Rebirths.Value = s.data.rebirths
	ls.Pigeons.Value = Core.countPigeons(s)
end

return M
