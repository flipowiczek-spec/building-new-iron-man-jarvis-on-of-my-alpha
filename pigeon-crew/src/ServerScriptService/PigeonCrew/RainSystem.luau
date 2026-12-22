-- RainSystem: golden croissant rain on the plaza + the VIP Host panel actions for private servers.
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local MB = require(game:GetService("ReplicatedStorage").Shared.ModelBuilder)
local Core = require(script.Parent.Core)

local M = {}
local rng = Random.new()
local active = {} -- [model] = position
local queued, paidReadyAt, collecting = 0, 0, false
local template, dynamic

local function interval() return if Core.isPrivate() then Config.RAIN_INTERVAL_PRIVATE else Config.RAIN_INTERVAL_PUBLIC end

local function collectLoop(endsAt)
	collecting = true
	while next(active) and os.clock() < endsAt() do
		for _, s in Core.sessions do
			local root = Core.root(s.player)
			if root then
				local radius, got = Config.magnetRadius(s.data.upgrades.CroissantMagnet), 0
				for model, pos in active do
					if (root.Position - pos).Magnitude <= radius then
						active[model] = nil
						model:Destroy()
						got += 1
					end
				end
				if got > 0 then
					local n = Core.addCrumbs(s, got * math.max(20, Core.income(s) * 5))
					Core.Remotes.Fx:FireClient(s.player, "Collect", n)
				end
			end
		end
		task.wait(0.2)
	end
	for model in active do model:Destroy() end
	table.clear(active)
	collecting = false
end

local rainEnd = 0
function M.start()
	local count = Config.RAIN_COUNT
	if Core.isPrivate() then count = math.floor(count * Config.RAIN_PRIVATE_BONUS + 0.5) end
	for _ = 1, count do
		local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber(0.07, 1)) * 125
		local pos = Vector3.new(math.cos(a) * r, 1.2, math.sin(a) * r)
		local m = template:Clone()
		m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, a, 0))
		m:AddTag("Croissant")
		m.Parent = dynamic
		active[m] = pos
	end
	rainEnd = os.clock() + Config.RAIN_DURATION
	Core.Global:SetAttribute("RainUntil", Core.now() + Config.RAIN_DURATION)
	Core.notifyAll("CROISSANT RAIN at the Plaza! " .. count .. " golden croissants", "event")
	if not collecting then task.spawn(collectLoop, function() return rainEnd end) end
end

-- Paid rain: global 90 s cooldown. A purchase made during the cooldown waits in a queue, it is never lost.
function M.paidRain() queued += 1 end

function M.init(map)
	dynamic = map.Dynamic
	template = MB.GoldenCroissant()
	Core.Global:SetAttribute("NextRain", Core.now() + interval())
	task.spawn(function()
		while true do
			task.wait(1)
			if queued > 0 and os.clock() >= paidReadyAt then
				queued -= 1
				paidReadyAt = os.clock() + Config.RAIN_PAID_COOLDOWN
				Core.Global:SetAttribute("PaidRainReady", Core.now() + Config.RAIN_PAID_COOLDOWN)
				M.start()
			elseif Core.now() >= Core.Global:GetAttribute("NextRain") then
				Core.Global:SetAttribute("NextRain", Core.now() + interval())
				M.start()
			end
		end
	end)

	-- VIP Host: server rules only, no free premium. Checked against PrivateServerOwnerId on every call.
	Core.actions.Host = function(s, what)
		if not Core.isHost(s.player) then return false, "Private server owner only" end
		local G = Core.Global
		if what == "Stealing" then G:SetAttribute("StealingOff", not G:GetAttribute("StealingOff"))
		elseif what == "Slapping" then G:SetAttribute("SlapOff", not G:GetAttribute("SlapOff"))
		elseif what == "Night" then
			local L = game:GetService("Lighting")
			L.ClockTime = if L.ClockTime > 12 and L.ClockTime < 18 then 0 else 14.5
		else return false, "Unknown setting" end
		Core.notifyAll("The host changed the server rules", "info")
		return true
	end
end

return M
