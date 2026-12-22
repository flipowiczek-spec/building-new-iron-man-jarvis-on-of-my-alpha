-- Leaderboards: two global boards (OrderedDataStore) with a live in-server fallback.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Core = require(script.Parent.Core)

local M = {}
local names = {}
local prefix = RunService:IsStudio() and "PigeonCrew_Studio_" or "PigeonCrew_"
local boards = {
	{ model = "BoardRebirths", store = "TopRebirths_v1", get = function(s) return s.data.rebirths end },
	{ model = "BoardEarned", store = "TopEarned_v1", get = function(s) return math.floor(math.min(s.data.stats.earned, 9e15)) end },
}

local function nameOf(userId)
	if not names[userId] then
		local p = Players:GetPlayerByUserId(userId)
		local ok, n = pcall(function() return p and p.Name or Players:GetNameFromUserIdAsync(userId) end)
		if not ok then return "Player" end
		names[userId] = n
	end
	return names[userId]
end

local function refresh(b, gui)
	local rows
	pcall(function()
		local store = DataStoreService:GetOrderedDataStore(prefix .. b.store)
		for player, s in table.clone(Core.sessions) do
			local v = b.get(s)
			if v > 0 and s["lb_" .. b.model] ~= v then
				store:SetAsync("User_" .. player.UserId, v, { player.UserId })
				s["lb_" .. b.model] = v
			end
		end
		local page = store:GetSortedAsync(false, 10):GetCurrentPage()
		rows = {}
		for i, e in page do rows[i] = { tonumber((e.key:gsub("User_", ""))), e.value } end
	end)
	if not rows then
		rows = {}
		for player, s in Core.sessions do table.insert(rows, { player.UserId, b.get(s) }) end
		table.sort(rows, function(x, y) return x[2] > y[2] end)
	end
	for i = 1, 10 do
		local r = rows[i]
		gui["Row" .. i].Text = i .. ". " .. (r and (nameOf(r[1]) .. "  -  " .. Config.abbrev(r[2])) or "...")
	end
end

function M.init(map)
	for i, b in boards do
		local gui = map.Plaza[b.model].Board.Gui
		task.spawn(function()
			task.wait(5 + i * 3)
			while true do
				refresh(b, gui)
				task.wait(120)
			end
		end)
	end
end

return M
