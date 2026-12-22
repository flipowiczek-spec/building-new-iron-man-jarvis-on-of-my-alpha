-- MonetizationServer: game passes, developer products, idempotent ProcessReceipt, regional policy.
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.GameConfig)
local Monet = require(RS.Shared.MonetizationConfig)
local Core = require(script.Parent.Core)
local Data = require(script.Parent.DataManager)
local Plot = require(script.Parent.PlotSystem)
local Boss = require(script.Parent.BossSystem)
local Rain = require(script.Parent.RainSystem)
local Combat = require(script.Parent.CombatSystem)
local Secret = require(script.Parent.SecretSystem)

local M = {}
local SIMULATE = RunService:IsStudio() and Monet.STUDIO_SIMULATE_PURCHASES
local productById, passById = {}, {}

------------------------------------------------------------------- grants
local function duplicateCompensation(s) s.data.tokens += 10 end -- a one-time item bought twice is never worth nothing

local persistent = {
	InstantWash = function(s) -- cleans the pigeon it was bought for; without one it becomes a credit
		local p = s.washTarget and s.data.pigeons[s.washTarget]
		s.washTarget = nil
		if p and p.b then p.b = nil else s.data.washes += 1 end
	end,
	SafeToastTicket = function(s) s.data.tickets += 1 end,
	MutationReroll = function(s) s.data.rerolls += 1 end,
	BossTokenPack5 = function(s) s.data.tokens += 5 end,
	ExtraPlotExpansion = function(s)
		if s.data.expansion then return duplicateCompensation(s) end
		s.data.expansion = true
	end,
}
for _, key in { "CrumbsS", "CrumbsM", "CrumbsL" } do
	local p = Monet.Products[key]
	persistent[key] = function(s) s.data.crumbs += math.floor(math.max(p.crumbs, Core.income(s) * p.seconds)) end
end
for slot = 1, 5 do
	persistent["DailySkin" .. slot] = function(s)
		local a, b = Monet.Skins[slot].key, Monet.Skins[slot + 5].key
		local want = s.data.pendingSkins[tostring(slot)] or Monet.skinForSlot(slot).key -- what the shop showed at prompt time
		if s.data.skins[want] then want = if want == a then b else a end
		if s.data.skins[want] then return duplicateCompensation(s) end
		s.data.skins[want] = true
		s.data.skin = want
		s.data.pendingSkins[tostring(slot)] = nil
	end
end

local serverEffects = {
	ServerCroissantRain = function(name)
		Rain.paidRain()
		Core.notifyAll(name .. " bought a Croissant Rain for everyone!", "event")
	end,
	SpawnBossNow = function(name)
		Core.notifyAll(name .. " summoned a boss!", "event")
		Boss.spawn()
	end,
	ServerLuck15 = function(name)
		local now = Core.now()
		Core.Global:SetAttribute("LuckUntil", math.max(now, Core.Global:GetAttribute("LuckUntil") or 0) + Config.LUCK_DURATION)
		Core.notifyAll(name .. " turned on 2x Luck for the whole server!", "event")
	end,
}

-- Grants once per PurchaseId, and reports success only after the profile (with the receipt) is saved.
local function process(s, key, purchaseId)
	if not table.find(s.data.receipts, purchaseId) then
		if persistent[key] then persistent[key](s) else s.data.pendingEffects[purchaseId] = key end -- kept in the save until it really ran
		table.insert(s.data.receipts, purchaseId) -- only after the grant, so an error can never eat a purchase
		while #s.data.receipts > 100 do table.remove(s.data.receipts, 1) end
		Plot.refresh(s)
		Core.touch(s)
	end
	if not Data.save(s.player.UserId) then return false end
	local effect = serverEffects[s.data.pendingEffects[purchaseId]]
	s.data.pendingEffects[purchaseId] = nil
	if effect then effect(s.player.DisplayName) end
	Core.notify(s.player, "Thank you! " .. Monet.Products[key].name .. " delivered", "good")
	return true
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local s = player and Core.sessions[player]
	local since = os.clock()
	while player and not s and player.Parent and os.clock() - since < 60 do -- older receipts arrive while the profile still loads
		task.wait(0.25)
		s = Core.sessions[player]
	end
	local key = productById[info.ProductId]
	if not s or not key then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local ok, granted = pcall(process, s, key, info.PurchaseId)
	if not ok then warn("[ProcessReceipt] " .. tostring(granted)) end
	return if ok and granted then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

------------------------------------------------------------------- passes
local function setPass(s, key)
	if s.passes[key] then return end
	s.passes[key] = true
	if key == "GoldenBaguette" then Combat.giveTool(s) end
	Core.touch(s)
end

local function ownsPass(player, id)
	for attempt = 1, 3 do
		local ok, owned = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id) end)
		if ok and owned then -- also true during a free trial, and this game gives no trial passes
			local known, pass = pcall(function() return MarketplaceService:GetPassOwnershipAsync(player, id) end)
			if known and type(pass) == "table" and pass.Owned == false then return false end
		end
		if ok then return owned end
		task.wait(attempt)
	end
	return false
end

function M.onJoin(s)
	for key, pass in Monet.GamePasses do
		for _, id in { pass.id, pass.saleId } do -- the normal pass and the cheaper one from the secret shop
			if id ~= 0 then
				task.spawn(function()
					if ownsPass(s.player, id) and Core.sessions[s.player] == s then setPass(s, key) end
				end)
			end
		end
	end
	task.spawn(function() -- unknown policy counts as restricted
		local ok, info = pcall(function() return PolicyService:GetPolicyInfoForPlayerAsync(s.player) end)
		s.restricted = not ok or info.ArePaidRandomItemsRestricted == true
		Core.touch(s)
	end)
end

------------------------------------------------------------------- prompts (all limits are re-checked here)
local function productBlocked(s, key, p)
	if p.random and s.restricted then return "Not available in your region" end
	if key == "ExtraPlotExpansion" and s.data.expansion then return "You already own the expansion" end
	if key == "ServerCroissantRain" and Core.now() < (Core.Global:GetAttribute("PaidRainReady") or 0) then return "Rain is on cooldown (90s)" end
	if key == "SpawnBossNow" and (Core.Global:GetAttribute("BossMax") or 0) > 0 then return "A boss is already here" end
	if p.skinSlot and s.data.skins[Monet.skinForSlot(p.skinSlot).key] then return "You already own this skin" end
	return nil
end

function M.init()
	for key, p in Monet.Products do if p.id ~= 0 then productById[p.id] = key end end
	for key, p in Monet.GamePasses do 
		if p.id ~= 0 then passById[p.id] = key end
		if p.saleId ~= 0 then passById[p.saleId] = key end
	end
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local s, key = Core.sessions[player], passById[passId]
		if not s or not key or not purchased then return end
		for i = 1, 8 do -- never trust the event alone: confirm ownership (the answer can be cached for a while)
			if Core.sessions[player] ~= s then return end
			if ownsPass(player, passId) then return setPass(s, key) end
			task.wait(1 + i)
		end
		Core.notify(player, "Roblox is still confirming " .. Monet.GamePasses[key].name .. ". Rejoin if it is not active soon", "info")
	end)

	Core.actions.BuyProduct = function(s, key, target)
		local p = type(key) == "string" and Monet.Products[key]
		if not p then return false, "Unknown product" end
		local why = productBlocked(s, key, p)
		if why then return false, why end
		if key == "InstantWash" then s.washTarget = if type(target) == "string" then target else nil end
		if p.skinSlot then s.data.pendingSkins[tostring(p.skinSlot)] = Monet.skinForSlot(p.skinSlot).key end
		if p.id == 0 then
			if not SIMULATE then return false, "Coming soon" end
			return process(s, key, "studio-" .. HttpService:GenerateGUID(false)), "[Studio test] purchase simulated"
		end
		MarketplaceService:PromptProductPurchase(s.player, p.id)
		return true
	end

	Core.actions.BuyPass = function(s, key, sale)
		local p = type(key) == "string" and Monet.GamePasses[key]
		if not p then return false, "Unknown pass" end
		if s.passes[key] then return false, "You already own it" end
		if sale ~= nil then
			if not Config.secretOpen(s.data.found) or not Secret.nearShop(s) then return false, "This price is a secret..." end
		end
		local id = if sale ~= nil then p.saleId else p.id
		if id == 0 then
			if not SIMULATE then return false, "Coming soon" end
			setPass(s, key)
			return true, "[Studio test] pass active for this session"
		end
		MarketplaceService:PromptGamePassPurchase(s.player, id)
		return true
	end
end

return M
