-- SecretSystem: hidden pigeons and the portal to the secret shop on top of the big balloon.
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Core = require(script.Parent.Core)
local Plot = require(script.Parent.PlotSystem)

local M = {}
local hidden = {} -- [i] = position
local portal, skyPortal, arrive, shop

function M.nearShop(s) return Core.near(s, shop, 45) end

function M.init(map)
	for _, m in map.Secrets:GetChildren() do hidden[m:GetAttribute("Hidden")] = m:GetPivot().Position end
	portal = map.Plaza.SecretPortal:GetPivot()
	skyPortal, arrive, shop = map.SkyShop.SkyPortal:GetPivot(), map.SkyShop.Arrive.CFrame, map.SkyShop.Counter.Position

	Core.actions.FindPigeon = function(s, i)
		local pos = type(i) == "number" and hidden[i]
		if not pos then return false, "No such pigeon" end
		if s.data.found[tostring(i)] then return false, "You already found this one" end
		if not Core.near(s, pos, 16) then return false, "Get closer" end
		s.data.found[tostring(i)] = true
		Core.addCrumbs(s, Config.SECRET_REWARD)
		Core.touch(s)
		local n = Config.foundCount(s.data.found)
		if n < Config.SECRET_PIGEONS then
			return true, ("Hidden pigeon %d / %d!  +%d crumbs"):format(n, Config.SECRET_PIGEONS, Config.SECRET_REWARD)
		end
		Core.notifyAll(s.player.DisplayName .. " found every hidden pigeon!", "event")
		return true, "All pigeons found! A portal opened behind the Bird Bath"
	end

	Core.actions.Portal = function(s)
		if Core.near(s, skyPortal.Position, 24) then return Plot.teleport(s, portal * CFrame.new(0, 4, -12)) end
		if not Core.near(s, portal.Position, 24) then return false, "Get closer to the portal" end
		if not Config.secretOpen(s.data.found) then
			return false, ("The portal sleeps. Hidden pigeons found: %d / %d"):format(Config.foundCount(s.data.found), Config.SECRET_PIGEONS)
		end
		return Plot.teleport(s, arrive + Vector3.new(0, 4, 0))
	end
end

return M
