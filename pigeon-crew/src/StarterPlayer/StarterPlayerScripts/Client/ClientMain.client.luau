-- ClientMain: wires remotes, UI, movement and proximity prompts together.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Remotes = RS:WaitForChild("Remotes")
local Panels = require(script.Parent:WaitForChild("Panels"))
local HUD = require(script.Parent:WaitForChild("HUD"))
local Movement = require(script.Parent:WaitForChild("Movement"))
local player = Players.LocalPlayer

local state
Panels.toast = HUD.toast
Panels.onHatch = HUD.hatch
local gui = HUD.init(Panels.act)
Panels.init(gui)
Movement.init(function() Panels.act("Shield") end)

------------------------------------------------------------------- prompts
local hooked = setmetatable({}, { __mode = "k" })
local function hookPanel(prompt)
	if hooked[prompt] then return end
	hooked[prompt] = true
	prompt.Triggered:Connect(function()
		local name = prompt:GetAttribute("Panel")
		if Panels.current ~= name then Panels.open(name) end
	end)
end
CollectionService:GetInstanceAddedSignal("PanelPrompt"):Connect(hookPanel)
for _, p in CollectionService:GetTagged("PanelPrompt") do hookPanel(p) end

-- Local view of steal prompts: own hold time, and none on the player's own pile. The server re-checks all of it.
local function tuneSteal(prompt)
	if not state then return end
	local plot = prompt:FindFirstAncestorOfClass("Model")
	prompt.HoldDuration = Config.stealTime(state.upgrades.SneakyHands)
	prompt.MaxActivationDistance = if plot and plot.Name == "Plot_" .. state.plot then 0 else 11
end
CollectionService:GetInstanceAddedSignal("StealPrompt"):Connect(tuneSteal)

-- Hidden pigeons and the portal look different for every player
local function tuneHidden(prompt)
	if state then prompt.Enabled = not state.found[tostring(prompt:GetAttribute("Hidden"))] end
	local e = prompt.Parent and prompt.Parent:FindFirstChildOfClass("ParticleEmitter")
	if e then e.Rate = if prompt.Enabled then 5 else 0 end
end
local function tunePortal(portal)
	if not state then return end
	local open = Config.secretOpen(state.found)
	for _, o in portal:GetChildren() do
		if o.Name == "Swirl" then
			o.Color = if open then Color3.fromRGB(190, 90, 255) else Color3.fromRGB(70, 60, 110)
			o.Material = if open then Enum.Material.Neon else Enum.Material.SmoothPlastic
		elseif o.Name == "Star" then
			o.Transparency = if open then 0 else 1
		elseif o.Name == "Base" and o:FindFirstChild("PortalLabel") then
			o.PortalLabel.Text.Text = if open then "SECRET PORTAL" else Config.foundCount(state.found) .. " / " .. Config.SECRET_PIGEONS .. " pigeons"
		end
	end
end
local function hookTagged(tag, fn)
	local done = setmetatable({}, { __mode = "k" })
	local function add(o) if not done[o] then done[o] = true fn(o) end end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	for _, o in CollectionService:GetTagged(tag) do add(o) end
end
hookTagged("HiddenPrompt", function(p)
	p.Triggered:Connect(function() Panels.act("FindPigeon", p:GetAttribute("Hidden")) end)
end)
hookTagged("PortalPrompt", function(p) p.Triggered:Connect(function() Panels.act("Portal") end) end)
CollectionService:GetInstanceAddedSignal("HiddenPrompt"):Connect(tuneHidden)
CollectionService:GetInstanceAddedSignal("SecretPortal"):Connect(tunePortal)

------------------------------------------------------------------- remotes
local lastTune = ""
Remotes:WaitForChild("State").OnClientEvent:Connect(function(S)
	state = S
	Movement.vip = S.passes.VIPJetDash == true
	HUD.update(S)
	Panels.update(S)
	local tune = S.plot .. "|" .. S.upgrades.SneakyHands .. "|" .. Config.foundCount(S.found)
	if tune ~= lastTune then
		lastTune = tune
		for _, p in CollectionService:GetTagged("StealPrompt") do tuneSteal(p) end
		for _, p in CollectionService:GetTagged("HiddenPrompt") do tuneHidden(p) end
		for _, p in CollectionService:GetTagged("SecretPortal") do tunePortal(p) end
	end
end)
Remotes:WaitForChild("Notify").OnClientEvent:Connect(HUD.toast)

local function swing()
	local tool = player.Character and player.Character:FindFirstChild("BaguetteSlap")
	if not tool then return end
	local v = Instance.new("StringValue") -- picked up by Roblox's default Animate script
	v.Name = "toolanim"
	v.Value = "Slash"
	v.Parent = tool
end

Remotes:WaitForChild("Fx").OnClientEvent:Connect(function(name, arg)
	if name == "Collect" then HUD.collected(arg)
	elseif name == "Knock" then Movement.knock(arg)
	elseif name == "Face" then Movement.face(arg)
	elseif name == "Swing" then swing()
	elseif name == "BossZones" then HUD.bossZones(arg)
	elseif name == "BossPop" then HUD.bossPop(arg)
	elseif name == "BossShot" then HUD.bossShot(arg)
	elseif name == "BossResult" then HUD.bossResult(arg) end
end)

task.spawn(function() -- ask for the first snapshot until the profile is loaded
	while not state do
		Remotes.Action:InvokeServer("Ready")
		task.wait(0.5)
	end
end)
