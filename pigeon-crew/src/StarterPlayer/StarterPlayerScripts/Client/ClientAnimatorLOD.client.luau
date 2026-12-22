-- ClientAnimatorLOD: the only animation loop in the game. Animates pigeons, croissants and the boss near the camera,
-- leaves everything farther than ANIM_RANGE (hot air balloons: SKY_RANGE) in its rest pose and turns particles off beyond PARTICLE_RANGE.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Remotes = RS:WaitForChild("Remotes")
local K = require(script.Parent:WaitForChild("UIKit"))

local ANG, CF = CFrame.Angles, CFrame.new
local sin, abs, rad = math.sin, math.abs, math.rad
local records = {} -- [model] = record
local near = {} -- records inside ANIM_RANGE, rebuilt 4 times a second
local slamAt = -10
local SKY_RANGE = 450 -- a dozen big balloons, one BulkMoveTo each

local HEAD = { Head = true, Beak = true, EyeL = true, EyeR = true, PupilL = true, PupilR = true, BreadCrust = true, BreadSlice = true,
	CapTop = true, CapBrim = true, LensL = true, LensR = true, Bridge = true, HatBrim = true, HatMid = true, HatTip = true, HatStar = true,
	CrownBand = true, CrownTip0 = true, CrownTip1 = true, CrownTip2 = true, CrownTip3 = true, CrownGem = true, Visor = true, Antenna = true }
local ARM = { ArmR = true, HandR = true, RollingPin = true }
local NECK = CF(0, 3, -0.9)
local SHOULDER = CF(5, 11.5, -0.5)

local function groupOf(kind, name)
	if kind == "Pigeon" then
		if HEAD[name] then return "head" end
		if name == "WingL" then return "wingL" elseif name == "WingR" then return "wingR" end
		if name == "RotorL" or name == "RotorR" then return "rotor" end
	elseif kind == "Boss" then
		if ARM[name] then return "arm" end
		if name == "WingL" then return "wingL" elseif name == "WingR" then return "wingR" end
		if name == "Star" or name == "Bubble" then return name end
	end
	return "body"
end

local function add(kind, model)
	if records[model] or not model:IsDescendantOf(workspace) then return end
	local base = model:GetPivot()
	local r = { kind = kind, model = model, base = base, seed = model:GetAttribute("Seed") or math.random(0, 96), born = os.clock(), parts = {}, offsets = {}, groups = {}, frames = {}, pivots = {}, rel = {}, speeds = {}, poked = -10, moving = false }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and (kind ~= "Prop" or p:GetAttribute("Anim")) then
			local i = #r.parts + 1
			r.parts[i] = p
			r.offsets[i] = base:ToObjectSpace(p.CFrame)
			r.groups[i] = if kind == "Prop" then p:GetAttribute("Anim") else groupOf(kind, p.Name)
			if kind == "Prop" then
				local pivot = p:GetAttribute("Pivot")
				r.pivots[i], r.rel[i], r.speeds[i] = pivot, pivot:Inverse() * r.offsets[i], p:GetAttribute("Speed")
			end
			r.frames[i] = p.CFrame
		end
	end
	if #r.parts > 0 then records[model] = r end
end

local function remove(model) records[model] = nil end

for _, kind in { "Pigeon", "Croissant", "Boss", "Decor", "Prop" } do
	CollectionService:GetInstanceAddedSignal(kind):Connect(function(m) add(kind, m) end)
	CollectionService:GetInstanceRemovedSignal(kind):Connect(remove)
	for _, m in CollectionService:GetTagged(kind) do add(kind, m) end
end

Remotes:WaitForChild("Fx").OnClientEvent:Connect(function(name) if name == "BossZones" then slamAt = os.clock() end end)

local function rest(r)
	if not r.moving then return end
	r.moving = false
	for i, off in r.offsets do r.frames[i] = r.base * off end
	workspace:BulkMoveTo(r.parts, r.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function pose(r, t, dt)
	local frames, offsets, groups = r.frames, r.offsets, r.groups
	if r.kind == "Pigeon" then
		local s = r.seed
		local body = r.base * CF(0, abs(sin(t * 3 + s)) * 0.22, 0) * ANG(0, sin(t * 0.6 + s) * 0.35, sin(t * 3 + s) * 0.05)
		local cycle = (t * 0.35 + s * 0.37) % 1 -- one peck per cycle
		local peck = if cycle > 0.86 then sin((cycle - 0.86) / 0.14 * math.pi) else 0
		local head = body * NECK * ANG(-peck * 0.75, sin(t * 1.3 + s) * 0.25, 0) * NECK:Inverse()
		local flap = if cycle < 0.12 then abs(sin(cycle * 80)) * 0.9 else 0
		for i, off in offsets do
			local g = groups[i]
			if g == "head" then frames[i] = head * off
			elseif g == "wingL" then frames[i] = body * off * ANG(0, 0, -flap)
			elseif g == "wingR" then frames[i] = body * off * ANG(0, 0, flap)
			elseif g == "rotor" then frames[i] = body * off * ANG(sin(t * 40) * 0.12, 0, 0)
			else frames[i] = body * off end
		end
	elseif r.kind == "Croissant" then
		local age = t - r.born
		local drop = if age < 0.9 then 45 * (1 - age / 0.9) ^ 2 else 0
		local c = r.base * CF(0, drop + 0.6 + sin(t * 2.5 + r.seed) * 0.35, 0) * ANG(0, t * 2 + r.seed, 0)
		for i, off in offsets do frames[i] = c * off end
	elseif r.kind == "Prop" then -- machines, butterflies: every part moves around its own pivot
		local s = r.seed
		local cycle = (t * 0.2 + s * 0.37) % 1 -- toast: one jump per 5 s, or right away when poked
		local since = t - r.poked
		local up = if since < 1.4 then since / 1.4 elseif cycle < 0.28 then cycle / 0.28 else 0
		local blink = (t * 0.35 + s * 0.61) % 1 < 0.045 or since < 0.25
		for i, g in groups do
			local v = r.speeds[i]
			local a
			if g == "pop" then
				a = CF(0, sin(up * math.pi) * (if v > 0 then 9 else 7), 0) * ANG(up * math.pi * 2 * v, 0, 0)
			elseif g == "lever" then a = CF(0, if up > 0 then 0 else -3.4, 0)
			elseif g == "wave" then a = ANG(0, 0, sin(t * (if since < 1.4 then 14 else 4.5)) * 0.32 * v - 0.2 * v)
			elseif g == "lid" then a = if blink then CF(0, 0, -1.15 * v) else CF()
			elseif g == "spin" then a = ANG(0, 0, t * v)
			elseif g == "swim" then a = CF(0, sin(t * 3) * 0.12 + (if since < 1 then sin(since * math.pi) * 2.5 else 0), 0) * ANG(0, t * v, 0)
			elseif g == "bob" then a = CF(0, sin(t * 3 * v) * 0.6, 0)
			elseif g == "hover" then
				local lift = if since < 2.4 then sin(since / 2.4 * math.pi) * 22 else 0
				a = CF(0, 1 + sin(t * 1.6) * 0.7 + lift, 0) * ANG(sin(t * 1.1) * 0.04, sin(t * 0.5) * 0.35, sin(t * 1.3) * 0.04)
			elseif g == "flap" then -- butterfly: flies a small loop, wings beat
				local path = CF(sin(t * 0.7 + s) * 5, sin(t * 1.9 + s) * 1.2, sin(t * 1.1 + s * 2) * 4) * ANG(0, t * 0.6 + s, 0)
				a = path * ANG(0, 0, v * (0.5 + sin(t * 16 + s) * 0.7))
			else a = CF() end
			frames[i] = r.base * r.pivots[i] * a * r.rel[i]
		end
	elseif r.kind == "Decor" then -- hot air balloons
		local c = r.base * CF(sin(t * 0.3 + r.seed) * 3, sin(t * 0.7 + r.seed) * 2.5, 0) * ANG(0, t * 0.15 + r.seed, sin(t * 0.5 + r.seed) * 0.04)
		for i, off in offsets do frames[i] = c * off end
	else -- Boss: turns to the local camera, wobbles and slams on the flour blast
		local cam = workspace.CurrentCamera.CFrame.Position
		local look = math.atan2(-(cam.X - r.base.X), -(cam.Z - r.base.Z))
		r.yaw = r.yaw or look
		r.yaw += math.atan2(sin(look - r.yaw), math.cos(look - r.yaw)) * math.min(1, dt * 3)
		local since = t - slamAt
		local open = r.model:GetAttribute("Open") == true
		local jump = if since < 1.2 and not open then sin(since / 1.2 * math.pi) * 5 else 0
		if r.model.Name == "CaptainGullBoss" then -- in the air until it is shot down
			r.lift = r.lift or 15
			r.lift += ((if open then -1 else 15) - r.lift) * math.min(1, dt * 4)
			jump += r.lift
		end
		local lean = if open then 0.16 else 0.05 -- dizzy
		local body = CF(r.base.Position) * ANG(0, r.yaw, 0) * CF(0, jump + abs(sin(t * 2.4)) * 0.35, 0) * ANG(0, 0, sin(t * 2.4) * lean)
		local swing = if since < 1.2 then -1.6 * sin(since / 1.2 * math.pi) else sin(t * 3) * 0.3
		local arm = body * SHOULDER * ANG(swing, 0, 0) * SHOULDER:Inverse()
		local flap = sin(t * (if open then 2 else 7)) * (if open then 0.15 else 0.5)
		local stars = CF(r.base.Position) * ANG(0, t * 3, 0) * CF(0, jump, 0)
		for i, off in offsets do
			local g = groups[i]
			if g == "arm" then frames[i] = arm * off
			elseif g == "wingL" then frames[i] = body * CF(-4, 2, 0) * ANG(0, 0, flap) * CF(4, -2, 0) * off
			elseif g == "wingR" then frames[i] = body * CF(4, 2, 0) * ANG(0, 0, -flap) * CF(-4, -2, 0) * off
			elseif g == "Star" then frames[i] = stars * off
			else frames[i] = body * off end
		end
	end
	r.moving = true
	workspace:BulkMoveTo(r.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- easter egg: some machines react to a tap
local SOUNDS = { toaster = { "action_get_up.mp3", 1.5 }, rocket = { "impact_explosion_03.mp3", 1.6 }, duck = { "volume_slider.ogg", 2.4 } }
local function hookPoke(detector)
	detector.MouseClick:Connect(function()
		local model = detector.Parent
		local r = model and records[model]
		if not r or os.clock() - r.poked < 2.4 then return end
		r.poked = os.clock()
		local sound = SOUNDS[model:GetAttribute("Poke")]
		if sound then K.sound(sound[1], 0.4, sound[2]) end
	end)
end
CollectionService:GetInstanceAddedSignal("Poke"):Connect(hookPoke)
for _, d in CollectionService:GetTagged("Poke") do hookPoke(d) end

local scanIn, particleIn, frame = 0, 0, 0
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye, look, t = cam.CFrame.Position, cam.CFrame.LookVector, os.clock()
	frame += 1

	scanIn -= dt
	if scanIn <= 0 then
		scanIn = 0.25
		table.clear(near)
		for model, r in records do
			r.dist = (r.base.Position - eye).Magnitude
			if r.dist < (if r.kind == "Decor" then SKY_RANGE else Config.ANIM_RANGE) then table.insert(near, r) else rest(r) end
		end
	end

	particleIn -= dt
	if particleIn <= 0 then
		particleIn = 0.5
		for _, e in CollectionService:GetTagged("LODParticles") do
			local p = e.Parent
			if p and p:IsA("BasePart") then
				local on = (p.Position - eye).Magnitude < Config.PARTICLE_RANGE
				if e.Enabled ~= on then e.Enabled = on end
			end
		end
	end

	for _, r in near do
		-- close models move every frame, mid-range ones every third frame
		if records[r.model] == r and (r.dist < 60 or (frame + r.seed) % 3 == 0) and (r.base.Position - eye):Dot(look) > -10 then
			pose(r, t, if r.dist < 60 then dt else dt * 3)
		end
	end
end)
