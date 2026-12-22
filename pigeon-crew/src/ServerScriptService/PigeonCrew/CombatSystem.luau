-- CombatSystem: BaguetteSlap tool (players and boss) and bounty payout. Hit detection is server-side.
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local MB = require(game:GetService("ReplicatedStorage").Shared.ModelBuilder)
local Core = require(script.Parent.Core)
local Plot = require(script.Parent.PlotSystem)
local Boss = require(script.Parent.BossSystem)

local M = {}

local function slap(s)
	local root = Core.root(s.player)
	if not root or os.clock() < s.slapAt then return end
	s.slapAt = os.clock() + Config.SLAP_COOLDOWN
	Core.Remotes.Fx:FireClient(s.player, "Swing")
	local lvl = s.data.upgrades.BaguettePower
	local mult = if s.passes.GoldenBaguette then Config.GOLDEN_BAGUETTE_MULT else 1
	Boss.hit(s, root.Position, Config.baguetteDamage(lvl) * mult)
	if Core.Global:GetAttribute("SlapOff") then return end
	for player, v in Core.sessions do
		local r = v ~= s and Core.root(player)
		if r then
			local off = r.Position - root.Position
			local dir = off.Magnitude > 0.1 and off.Unit or root.CFrame.LookVector
			if off.Magnitude <= Config.SLAP_RANGE and dir:Dot(root.CFrame.LookVector) > 0.2 then
				local flat = Vector3.new(dir.X, 0, dir.Z)
				flat = flat.Magnitude > 0.01 and flat.Unit or root.CFrame.LookVector
				if os.clock() >= v.knockAt then -- short immunity, so nobody can be kept on the floor
					v.knockAt = os.clock() + Config.KNOCK_IMMUNITY
					Core.Remotes.Fx:FireClient(player, "Knock", flat * Config.baguetteKnockback(lvl) * mult + Vector3.new(0, 28, 0))
				end
				Plot.returnCarry(v, "You dropped the stolen loot!")
				if v.bounty > 0 and Core.Global:GetAttribute("WantedUserId") == player.UserId then
					local prize = v.bounty
					v.bounty = 0
					Core.addCrumbs(s, prize)
					Plot.updateWanted()
					Core.notifyAll(s.player.DisplayName .. " claimed the " .. Config.abbrev(prize) .. " bounty on " .. player.DisplayName .. "!", "event")
				end
			end
		end
	end
end

function M.giveTool(s)
	local backpack = s.player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	for _, where in { backpack, s.player.Character } do
		local old = where and where:FindFirstChild("BaguetteSlap")
		if old then old:Destroy() end
	end
	local tool = MB.BaguetteSlap(s.passes.GoldenBaguette == true)
	tool.Activated:Connect(function() -- the connection dies with the tool
		if tool.Parent == s.player.Character and Core.sessions[s.player] == s then slap(s) end
	end)
	tool.Parent = backpack
end

return M
