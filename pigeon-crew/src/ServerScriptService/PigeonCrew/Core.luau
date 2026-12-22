-- Core: player sessions, currency, state replication and the single validated client -> server entry point.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.GameConfig)
local Monet = require(RS.Shared.MonetizationConfig)

local Core = { sessions = {}, actions = {} }
Core.Remotes = nil
Core.Global = nil -- Configuration instance; its attributes replicate event timers to every client

function Core.init()
	local f = RS:FindFirstChild("Remotes") or Instance.new("Folder")
	f.Name = "Remotes"
	local function mk(cls, name)
		local r = f:FindFirstChild(name) or Instance.new(cls)
		r.Name = name
		r.Parent = f
		return r
	end
	Core.Remotes = { Action = mk("RemoteFunction", "Action"), State = mk("RemoteEvent", "State"), Notify = mk("RemoteEvent", "Notify"), Fx = mk("RemoteEvent", "Fx") }
	Core.Global = mk("Configuration", "Global")
	f.Parent = RS

	Core.Remotes.Action.OnServerInvoke = function(player, name, ...)
		local s = Core.sessions[player]
		if not s or type(name) ~= "string" then return false, "Loading..." end
		local now = os.clock() -- token bucket: 10 calls / s, burst 20
		s.bucket = math.min(20, s.bucket + (now - s.bucketAt) * 10)
		s.bucketAt = now
		if s.bucket < 1 then return false, "Slow down!" end
		s.bucket -= 1
		local fn = Core.actions[name]
		if not fn then return false, "Unknown action" end
		local ok, res, msg = pcall(fn, s, ...)
		if not ok then
			warn("[Action " .. name .. "] " .. tostring(res))
			return false, "Something went wrong"
		end
		return res, msg
	end
end

function Core.now() return workspace:GetServerTimeNow() end

function Core.newSession(player, data)
	local s = {
		player = player, data = data, plot = nil, passes = {}, restricted = true,
		carry = nil, bounty = 0, shieldUntil = 0, shieldReady = 0, slapAt = 0, hatchAt = 0, toastAt = 0, tpAt = 0, knockAt = 0,
		stealCd = {}, bucket = 20, bucketAt = os.clock(), dirty = false,
	}
	Core.sessions[player] = s
	return s
end

------------------------------------------------------------------- helpers
function Core.root(player)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return nil end
	return c:FindFirstChild("HumanoidRootPart")
end

function Core.near(s, pos, dist)
	local r = Core.root(s.player)
	return r ~= nil and (r.Position - pos).Magnitude <= dist
end

function Core.notify(player, text, kind) Core.Remotes.Notify:FireClient(player, text, kind or "info") end
function Core.notifyAll(text, kind) Core.Remotes.Notify:FireAllClients(text, kind or "event") end

function Core.mult(s)
	return Config.rebirthMult(s.data.rebirths) * (if s.passes.DoubleCrumbs then 2 else 1)
end

function Core.pigeonIncome(s, p)
	local v = Config.Species[p.s].income
	if p.m then v *= Config.Mutations[p.m].mult end
	if p.b then v *= Config.BURNT_MULT end
	return v * Core.mult(s)
end

function Core.slots(s) return Config.slotCount(s.data.upgrades.PlotSlots, s.data.expansion) end

function Core.equipped(s)
	local ids = {}
	for id, p in s.data.pigeons do if p.e then table.insert(ids, id) end end
	table.sort(ids, function(a, b) return tonumber(a) < tonumber(b) end)
	return ids
end

function Core.income(s)
	local t = 0
	for _, p in s.data.pigeons do if p.e then t += Core.pigeonIncome(s, p) end end
	return t
end

function Core.lootCap(s) return Config.lootCap(s.data.upgrades.LootCap, Config.rebirthMult(s.data.rebirths)) end

function Core.countPigeons(s)
	local n = 0
	for _ in s.data.pigeons do n += 1 end
	return n
end

function Core.addCrumbs(s, amount)
	amount = math.floor(amount)
	if amount ~= amount or amount <= 0 then return 0 end
	s.data.crumbs += amount
	s.data.stats.earned += amount
	Core.touch(s)
	return amount
end

function Core.spend(s, currency, amount)
	if type(amount) ~= "number" or amount < 0 or s.data[currency] < amount then return false end
	s.data[currency] -= amount
	Core.touch(s)
	return true
end

function Core.addPigeon(s, species)
	if Core.countPigeons(s) >= Config.MAX_PIGEONS then return nil end
	local id = tostring(s.data.nextId)
	s.data.nextId += 1
	s.data.pigeons[id] = { s = species, e = #Core.equipped(s) < Core.slots(s) }
	return id
end

------------------------------------------------------------------- state push (coalesced, at most 5 / s per player)
function Core.snapshot(s)
	local d = s.data
	local list = {}
	for id, p in d.pigeons do
		table.insert(list, { id = id, s = p.s, m = p.m, b = p.b, e = p.e, inc = Core.pigeonIncome(s, p) })
	end
	local daily = {}
	for i = 1, 5 do daily[i] = Monet.skinForSlot(i).key end
	return {
		crumbs = d.crumbs, tokens = d.tokens, rebirths = d.rebirths, rebirthCost = Config.rebirthCost(d.rebirths), mult = Core.mult(s),
		pigeons = list, boxes = d.boxes, tickets = d.tickets, rerolls = d.rerolls, washes = d.washes, upgrades = d.upgrades,
		slots = Core.slots(s), expansion = d.expansion, skins = d.skins, skin = d.skin, daily = daily, streetBought = d.streetBought,
		passes = s.passes, restricted = s.restricted, shieldUntil = s.shieldUntil, shieldReady = s.shieldReady,
		loot = math.floor(d.loot), lootCap = Core.lootCap(s), income = Core.income(s), carrying = s.carry and s.carry.amount or 0,
		plot = s.plot and s.plot.index or 0, isHost = Core.isHost(s.player), hatched = d.stats.hatched, found = d.found,
	}
end

function Core.touch(s)
	if s.dirty then return end
	s.dirty = true
	task.delay(0.2, function()
		s.dirty = false
		if Core.sessions[s.player] == s then Core.Remotes.State:FireClient(s.player, Core.snapshot(s)) end
	end)
end

function Core.isPrivate() return game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0 end
function Core.isHost(player) return Core.isPrivate() and player.UserId == game.PrivateServerOwnerId end
function Core.playerCount() return #Players:GetPlayers() end

return Core
