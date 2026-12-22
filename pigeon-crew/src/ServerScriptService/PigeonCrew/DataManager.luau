-- DataManager: session-locked profiles with pcall + retry everywhere, jittered auto-save and BindToClose flush.
-- Keys are "User_<id>" so Roblox's automated right-to-be-forgotten deletion can match them.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)

local M = {}
local IS_STUDIO = RunService:IsStudio()
local STORE_NAME = IS_STUDIO and "PigeonCrew_Studio_v1" or "PigeonCrew_v1"
local LOCK_TTL = 150 -- seconds; auto-save refreshes the lock every 75-105 s, so an older lock means a dead server
local SERVER_ID = game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false)

local store
local profiles = {} -- [userId] = { data, active, memoryOnly, thread }
local busy = {} -- [userId] = true while a DataStore call for that user is running
M.onLockLost = nil -- function(player)

local function template()
	return {
		version = Config.VERSION,
		crumbs = Config.START_CRUMBS, tokens = 0, rebirths = 0, loot = 0,
		pigeons = { ["1"] = { s = Config.STARTER_SPECIES, e = true } }, nextId = 2,
		boxes = { Street = 0, Golden = 0, Cyber = 0 },
		tickets = 0, rerolls = 0, washes = 0,
		upgrades = { PlotSlots = 0, LootCap = 0, ShieldTech = 0, BaguettePower = 0, CroissantMagnet = 0, SneakyHands = 0, ToasterLuck = 0 },
		expansion = false, skins = {}, skin = "", pendingSkins = {},
		found = {}, codes = {}, receipts = {}, pendingEffects = {}, streetBought = 0,
		stats = { earned = 0, stolen = 0, bossDamage = 0, hatched = 0 },
	}
end
M.template = template

local function reconcile(data, base)
	for k, v in base do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" and k ~= "pigeons" then
			reconcile(data[k], v)
		end
	end
	return data
end

local function deepCopy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in t do o[k] = deepCopy(v) end
	return o
end

local function acquire(userId)
	while busy[userId] do task.wait(0.1) end
	busy[userId] = true
end

local function getStore()
	if store then return store end
	local ok, s = pcall(function() return DataStoreService:GetDataStore(STORE_NAME) end)
	if ok then store = s end
	return store
end

-- an update may have removed a species or a mutation: drop what no longer exists, but always leave 1 pigeon
local function sanitize(data)
	for id, p in data.pigeons do
		if not Config.Species[p.s] then data.pigeons[id] = nil
		elseif p.m and not Config.Mutations[p.m] then p.m = nil end
	end
	if not next(data.pigeons) then data.pigeons["1"] = { s = Config.STARTER_SPECIES, e = true } end
end

-- returns data or nil, reason ("locked" | "error" | "left")
function M.load(player)
	local userId = player.UserId
	if profiles[userId] then M.save(userId, true) end -- the same player's old session on this server is still closing
	acquire(userId)
	local data, reason, fresh
	for attempt = 1, 8 do
		reason = "error"
		local ok, err = pcall(function()
			getStore():UpdateAsync("User_" .. userId, function(old)
				old = old or {}
				local now = os.time()
				if old.lock and old.lock.id ~= SERVER_ID and now - old.lock.t < LOCK_TTL then
					reason = "locked"
					return nil
				end
				reason = nil
				fresh = old.data == nil
				data = deepCopy(old.data) or template()
				old.data = data
				old.lock = { id = SERVER_ID, t = now }
				return old, { userId }
			end)
		end)
		if ok and not reason then break end
		data = nil
		if not ok then
			reason = "error"
			if IS_STUDIO then -- unpublished place or API access off: play with temporary data
				warn("[DataManager] Studio without DataStore access, using temporary data: " .. tostring(err))
				busy[userId] = nil
				profiles[userId] = { data = template(), active = true, memoryOnly = true }
				return profiles[userId].data, nil, true
			end
			warn("[DataManager] load failed for " .. userId .. ": " .. tostring(err))
		end
		if not player:IsDescendantOf(Players) then reason = "left" break end
		task.wait(math.min(2 * attempt, 8))
	end
	busy[userId] = nil
	if not data then return nil, reason end
	reconcile(data, template())
	sanitize(data)
	local profile = { data = data, active = true }
	profiles[userId] = profile
	profile.thread = task.spawn(function()
		local rng = Random.new()
		while profile.active do
			task.wait(rng:NextNumber(75, 105))
			if profile.active then M.save(userId) end
		end
	end)
	return data, nil, fresh
end

-- release = true also frees the session lock and forgets the profile. Pass `data` to act only on that exact session.
function M.save(userId, release, data)
	local profile = profiles[userId]
	if not profile or (data and profile.data ~= data) then return false end
	if profile.memoryOnly then
		if release then profile.active = false profiles[userId] = nil end
		return true
	end
	acquire(userId)
	if profiles[userId] ~= profile then busy[userId] = nil return true end -- already released by another caller
	local saved, lost = false, false
	for attempt = 1, 4 do
		local ok, err = pcall(function()
			getStore():UpdateAsync("User_" .. userId, function(old)
				old = old or {}
				if old.lock and old.lock.id ~= SERVER_ID then
					lost = true
					return nil -- another server owns this session now; never overwrite it
				end
				lost = false
				old.data = deepCopy(profile.data)
				old.lock = if release then nil else { id = SERVER_ID, t = os.time() }
				return old, { userId }
			end)
		end)
		if lost then break end
		if ok then saved = true break end
		warn("[DataManager] save failed for " .. userId .. ": " .. tostring(err))
		task.wait(attempt)
	end
	if release or lost then
		profile.active = false
		profiles[userId] = nil
	end
	busy[userId] = nil
	if lost and not release then
		local p = Players:GetPlayerByUserId(userId)
		if p and M.onLockLost then M.onLockLost(p) end
	end
	return saved
end

function M.isTemporary(userId) return profiles[userId] ~= nil and profiles[userId].memoryOnly == true end

function M.flushAll()
	local pending = 0
	for userId in table.clone(profiles) do
		pending += 1
		task.spawn(function()
			pcall(M.save, userId, true)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 27
	while (pending > 0 or next(busy)) and os.clock() < deadline do task.wait(0.1) end
end

return M
