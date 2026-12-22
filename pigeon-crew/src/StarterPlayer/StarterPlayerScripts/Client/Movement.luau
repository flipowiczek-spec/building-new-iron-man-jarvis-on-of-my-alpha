-- Movement: sprint, dash, launch pads and knockback. Characters are owned by their client, so it all runs here.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("GameConfig"))
local K = require(script.Parent.UIKit)

local M = { vip = false, dashReadyAt = 0, sprintToggled = false }
local player = Players.LocalPlayer
local held, launchAt = false, 0

local function body()
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then return hum, root end
	return nil
end

function M.applySpeed()
	local hum = body()
	if not hum then return end
	local speed = if held or M.sprintToggled then Config.SPRINT_SPEED else Config.WALK_SPEED
	if player:GetAttribute("Carrying") then speed = math.min(speed, 22) end -- thieves can be caught
	hum.WalkSpeed = speed
end

function M.setHeld(on) held = on M.applySpeed() end
function M.toggleSprint()
	M.sprintToggled = not M.sprintToggled
	M.applySpeed()
	return M.sprintToggled
end

-- Drives the root part for `duration` seconds. horizontal = leave gravity alone.
local function push(root, velocity, duration, horizontal)
	local att = root:FindFirstChild("PushAttachment")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "PushAttachment"
		att.Parent = root
	end
	local old = root:FindFirstChild("Push")
	if old then old:Destroy() end
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Push"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitsEnabled = false
	if horizontal then
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	else
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.VectorVelocity = velocity
	end
	lv.Parent = root
	task.delay(duration, function() lv:Destroy() end)
end

function M.dash()
	local hum, root = body()
	if not hum or os.clock() < M.dashReadyAt then return end
	M.dashReadyAt = os.clock() + (if M.vip then Config.DASH_COOLDOWN_VIP else Config.DASH_COOLDOWN)
	local dir = hum.MoveDirection.Magnitude > 0.1 and hum.MoveDirection or root.CFrame.LookVector
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	push(root, dir * (if M.vip then 125 else 90), if M.vip then 0.28 else 0.18, true)
	K.sound("action_jump.mp3", 0.5, if M.vip then 1.2 else 1.6)
end

function M.knock(velocity)
	local hum, root = body()
	if not hum then return end
	hum:ChangeState(Enum.HumanoidStateType.FallingDown)
	push(root, velocity, 0.2, false)
	K.sound("ouch.ogg", 0.5)
end

-- Turns the camera the way the character looks after a teleport.
function M.face(look)
	task.wait(0.1) -- the new position arrives first
	local cam = workspace.CurrentCamera
	local eye = cam.CFrame.Position
	cam.CFrame = CFrame.lookAt(eye, eye + look - Vector3.new(0, 0.3, 0))
end

local function launch(target)
	local hum, root = body()
	if not hum or os.clock() < launchAt then return end
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	local t = math.clamp(flat.Magnitude / 92, 0.9, 1.8)
	launchAt = os.clock() + t + 0.6
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	push(root, flat / t, t * 0.97, true)
	root.AssemblyLinearVelocity = Vector3.new(flat.X / t, workspace.Gravity * t / 2, flat.Z / t)
	K.sound("action_jump_land.mp3", 0.6, 0.8)
end

local hooked = setmetatable({}, { __mode = "k" })
local function hookPad(pad)
	if hooked[pad] then return end
	hooked[pad] = true
	pad.Touched:Connect(function(hit)
		local target = pad:GetAttribute("Target")
		if not target or not player.Character or not hit:IsDescendantOf(player.Character) then return end
		local wait = launchAt - os.clock()
		if wait <= 0 then return launch(target) end
		-- stepped on a pad right after a landing: Touched will not fire again, so launch when the pause is over
		task.delay(wait + 0.05, function()
			local _, root = body()
			if root and ((root.Position - pad.Position) * Vector3.new(1, 0, 1)).Magnitude < 5 then launch(target) end
		end)
	end)
end

function M.init(onShield)
	CollectionService:GetInstanceAddedSignal("LaunchPad"):Connect(hookPad)
	for _, pad in CollectionService:GetTagged("LaunchPad") do hookPad(pad) end

	-- Input Action System: one action, one binding per device (touch uses the on-screen buttons)
	local ctx = Instance.new("InputContext")
	ctx.Name = "PigeonCrewPlay"
	local function action(name, key, pad)
		local a = Instance.new("InputAction")
		a.Name = name
		for _, code in { key, pad } do
			local b = Instance.new("InputBinding")
			b.KeyCode = code
			b.Parent = a
		end
		a.Parent = ctx
		return a
	end
	local sprint = action("Sprint", Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	local dash = action("Dash", Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
	local shield = action("Shield", Enum.KeyCode.F, Enum.KeyCode.DPadUp)
	ctx.Parent = RS
	sprint.Pressed:Connect(function() M.setHeld(true) end)
	sprint.Released:Connect(function() M.setHeld(false) end)
	dash.Pressed:Connect(M.dash)
	shield.Pressed:Connect(onShield)

	player:GetAttributeChangedSignal("Carrying"):Connect(M.applySpeed)
	player.CharacterAdded:Connect(function(c)
		c:WaitForChild("Humanoid", 10)
		task.wait(0.3)
		M.applySpeed()
	end)
end

return M
