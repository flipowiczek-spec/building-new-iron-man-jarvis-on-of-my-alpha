-- Main: boot order and player lifecycle.
local Players = game:GetService("Players")
local folder = script.Parent
local Core = require(folder.Core)
local Data = require(folder.DataManager)
local MapBuilder = require(folder.MapBuilder)
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)

Core.init()
local map = workspace:FindFirstChild("PigeonCrewMap") or MapBuilder.build()
map.Dynamic:ClearAllChildren()

local Plot = require(folder.PlotSystem)
local Pigeon = require(folder.PigeonSystem)
local Boss = require(folder.BossSystem)
local Combat = require(folder.CombatSystem)
local Rain = require(folder.RainSystem)
local Secret = require(folder.SecretSystem)
local Codes = require(folder.CodeSystem)
local Monet = require(folder.MonetizationServer)
local Boards = require(folder.Leaderboards)

Core.Global:SetAttribute("Private", Core.isPrivate())
Plot.init(map)
Pigeon.init(map)
Boss.init(map)
Rain.init(map)
Secret.init(map)
Codes.init()
Monet.init()
Boards.init(map)

Core.actions.Ready = function(s) -- the client asks for its first snapshot
	Core.touch(s)
	return true
end

local joining = {}

local function setupCharacter(s, character)
	local hum = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root or Core.sessions[s.player] ~= s then return end
	hum.WalkSpeed = Config.WALK_SPEED
	Plot.returnCarry(s)
	Combat.giveTool(s)
	if not s.plot then return end
	task.wait() -- after the default spawn placement
	local home = Plot.homeCFrame(s)
	pcall(function() s.player:RequestStreamAroundAsync(home.Position, 5) end) -- the plot must exist on the client before the landing
	if character.Parent and hum.Health > 0 and s.plot and Core.sessions[s.player] == s then
		character:PivotTo(home)
		Core.Remotes.Fx:FireClient(s.player, "Face", home.LookVector)
	end
end

local function onJoin(player)
	if joining[player] or Core.sessions[player] then return end
	joining[player] = true
	local data, reason = Data.load(player)
	joining[player] = nil
	if not data then
		if reason ~= "left" then player:Kick("Your save is still busy on another server. Please rejoin in a minute, nothing was lost.") end
		return
	end
	if not player:IsDescendantOf(Players) then -- left while loading: free the session lock
		Data.save(player.UserId, true, data)
		return
	end
	local s = Core.newSession(player, data)
	if not Plot.assign(s) then Core.notify(player, "All 50 plots are taken. One will be yours as soon as it is free!", "bad") end
	Pigeon.updateStats(s)
	Monet.onJoin(s)
	s.charConn = player.CharacterAdded:Connect(function(c) setupCharacter(s, c) end)
	if player.Character then task.spawn(setupCharacter, s, player.Character) end
	if Data.isTemporary(player.UserId) then Core.notify(player, "Studio: temporary data (DataStore access is off)", "info") end
	Core.touch(s)
end

local function onLeave(player)
	local s = Core.sessions[player]
	if not s then return end
	if s.charConn then s.charConn:Disconnect() end
	Plot.onLeave(s)
	Boss.onLeave(s)
	Core.sessions[player] = nil
	Plot.updateWanted()
	for _, other in Core.sessions do -- hand the free plot to someone who is waiting for one
		if not other.plot then
			if Plot.assign(other) then Core.notify(other.player, "A plot is free and it is yours! Tap HOME", "good") end
			break
		end
	end
	Data.save(player.UserId, true, s.data)
end

Data.onLockLost = function(player) player:Kick("Your save was opened on another server.") end
Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(onLeave)
for _, p in Players:GetPlayers() do task.spawn(onJoin, p) end

task.spawn(function() -- cheap leaderstats refresh
	while true do
		task.wait(5)
		for _, s in Core.sessions do Pigeon.updateStats(s) end
	end
end)

game:BindToClose(function()
	for _, s in Core.sessions do Plot.returnCarry(s) end
	Data.flushAll()
end)
