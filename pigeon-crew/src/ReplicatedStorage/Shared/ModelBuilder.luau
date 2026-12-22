-- ModelBuilder: every 3D model, made only from primitive parts. All parts are Anchored and non-colliding
-- unless stated otherwise. Models face -Z.
local Config = require(script.Parent.GameConfig)
local Monet = require(script.Parent.MonetizationConfig)

local MB = {}
local rgb = Color3.fromRGB
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

local function part(parent, name, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = opts.mat or Enum.Material.SmoothPlastic
	p.Transparency = opts.tr or 0
	p.Reflectance = opts.refl or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = opts.collide or false
	p.CanTouch = opts.touch or false
	p.CanQuery = opts.collide or false
	p.CastShadow = opts.shadow or false
	if opts.shape then p.Shape = opts.shape end
	if opts.ball then -- ellipsoid
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = parent
	return p
end
MB.part = part

local CYL = Enum.PartType.Cylinder
local WEDGE = Enum.PartType.Wedge
local NEON, METAL = Enum.Material.Neon, Enum.Material.Metal
local UP = ANG(0, 0, rad(90)) -- cylinder axis to vertical

local function model(name)
	local m = Instance.new("Model")
	m.Name = name
	return m
end

-- Pivot = world origin of the build, whatever way the primary part is rotated.
local function finish(m, primary)
	primary.PivotOffset = primary.CFrame:Inverse()
	m.PrimaryPart = primary
end

local function emitter(parent, color, rate, size)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(size or 0.35, 0)
	e.LightEmission = 0.7
	e:AddTag("LODParticles")
	e.Parent = parent
	return e
end
MB.emitter = emitter

-- Client animation (ClientAnimatorLOD, models tagged "Prop"): the part moves around `pivot`, a CFrame in model space.
-- kinds: pop, lever, wave, lid, spin (around the pivot's Z axis), bob, hover, flap. `speed` also sets direction or side.
local function anim(p, kind, pivot, speed)
	p:SetAttribute("Anim", kind)
	p:SetAttribute("Pivot", pivot or p.CFrame)
	p:SetAttribute("Speed", speed or 1)
	p.CanCollide, p.CanQuery = false, false
	return p
end
MB.anim = anim

-- cute face on the -Z side: eyes that blink, cheeks and a smile. `cf` = middle of the face, `k` = scale
local function face(m, cf, k, skin)
	for _, x in { -1, 1 } do
		part(m, "Eye", V(2.1, 2.7, 0.7) * k, cf * CF(x * 2.6 * k, 0, 0), rgb(255, 255, 255), { ball = true })
		part(m, "Pupil", V(1.3, 1.8, 0.5) * k, cf * CF(x * 2.4 * k, -0.1 * k, -0.22 * k), rgb(44, 24, 70), { ball = true })
		part(m, "Shine", V(0.5, 0.6, 0.3) * k, cf * CF((x * 2.4 + 0.3) * k, 0.45 * k, -0.4 * k), rgb(255, 255, 255), { ball = true })
		anim(part(m, "Lid", V(2.3, 2.9, 0.8) * k, cf * CF(x * 2.6 * k, 0, 0.9 * k), skin, { ball = true }), "lid", cf, k)
		part(m, "Cheek", V(1.6, 0.9, 0.4) * k, cf * CF(x * 4.5 * k, -1.8 * k, 0), rgb(255, 150, 190), { ball = true })
	end
	part(m, "Mouth", V(2.2, 1.7, 0.5) * k, cf * CF(0, -2 * k, 0), rgb(110, 20, 60), { ball = true })
	part(m, "Tongue", V(1.3, 0.8, 0.4) * k, cf * CF(0, -2.4 * k, -0.12 * k), rgb(255, 110, 140), { ball = true })
end
MB.face = face

------------------------------------------------------------------- PigeonBase (14-22 parts)
-- opts: mutation, burnt, skin. Origin = ground point between the feet.
function MB.PigeonBase(speciesId, opts)
	opts = opts or {}
	local s = Config.Species[speciesId]
	local skin = opts.skin and Monet.SkinByKey[opts.skin]
	local body = skin and skin.body or s.body
	local wing = skin and skin.wing or s.wing
	local neck = s.neck
	local mat = Enum.Material.SmoothPlastic
	local mut = opts.mutation and Config.Mutations[opts.mutation]
	if mut then neck = mut.color end
	if opts.burnt then body, wing, neck, mat = rgb(45, 40, 38), rgb(28, 25, 24), rgb(70, 58, 50), Enum.Material.Slate end

	local m = model("Pigeon_" .. speciesId)
	local orange = rgb(242, 130, 75)
	-- 16 base parts
	local b = part(m, "Body", V(2.9, 2.5, 3.4), CF(0, 1.95, 0.25) * ANG(rad(12), 0, 0), body, { ball = true, mat = mat, shadow = true })
	part(m, "Belly", V(2.5, 2.1, 2.4), CF(0, 1.75, -0.45), body:Lerp(rgb(255, 255, 255), 0.22), { ball = true, mat = mat })
	part(m, "Neck", V(1.45, 1.5, 1.45), CF(0, 2.95, -0.95), neck, { ball = true, refl = 0.08 })
	part(m, "Head", V(1.4, 1.35, 1.4), CF(0, 3.95, -1.15), body, { ball = true, mat = mat })
	part(m, "Beak", V(0.34, 0.6, 0.36), CF(0, 3.85, -1.98) * ANG(rad(-90), 0, 0), orange, { shape = WEDGE })
	part(m, "EyeL", V(0.4, 0.4, 0.2), CF(-0.55, 4.12, -1.6) * ANG(0, rad(38), 0), rgb(255, 140, 40), { ball = true })
	part(m, "EyeR", V(0.4, 0.4, 0.2), CF(0.55, 4.12, -1.6) * ANG(0, rad(-38), 0), rgb(255, 140, 40), { ball = true })
	part(m, "PupilL", V(0.2, 0.2, 0.16), CF(-0.6, 4.12, -1.7), rgb(15, 15, 18), { ball = true })
	part(m, "PupilR", V(0.2, 0.2, 0.16), CF(0.6, 4.12, -1.7), rgb(15, 15, 18), { ball = true })
	part(m, "WingL", V(0.5, 1.6, 2.7), CF(-1.35, 2.1, 0.5) * ANG(rad(14), 0, rad(-8)), wing, { ball = true, mat = mat })
	part(m, "WingR", V(0.5, 1.6, 2.7), CF(1.35, 2.1, 0.5) * ANG(rad(14), 0, rad(8)), wing, { ball = true, mat = mat })
	part(m, "Tail", V(1.2, 0.28, 1.7), CF(0, 2.05, 2.3) * ANG(rad(14), 0, 0), wing, { mat = mat })
	part(m, "FootL", V(0.5, 0.9, 0.75), CF(-0.6, 0.45, -0.1), orange, { shape = WEDGE })
	part(m, "FootR", V(0.5, 0.9, 0.75), CF(0.6, 0.45, -0.1), orange, { shape = WEDGE })
	-- bread slice worn around the head, framing the face
	local collar = CF(0, 3.75, -0.95) * ANG(rad(-10), 0, 0)
	part(m, "BreadCrust", V(2.7, 2.7, 0.34), collar, rgb(176, 108, 52))
	part(m, "BreadSlice", V(2.35, 2.35, 0.4), collar, rgb(250, 226, 176))

	-- rarity accessories, at most 6 more parts
	local r = s.rarity
	if r == "Uncommon" then
		part(m, "CapTop", V(1.35, 0.7, 1.35), CF(0, 4.6, -1.05), wing, { ball = true })
		part(m, "CapBrim", V(1.1, 0.12, 0.9), CF(0, 4.5, -1.95), wing:Lerp(rgb(0, 0, 0), 0.3))
	elseif r == "Rare" then
		part(m, "LensL", V(0.62, 0.42, 0.14), CF(-0.38, 4.14, -1.86), rgb(12, 12, 16), { refl = 0.25 })
		part(m, "LensR", V(0.62, 0.42, 0.14), CF(0.38, 4.14, -1.86), rgb(12, 12, 16), { refl = 0.25 })
		part(m, "Bridge", V(1.5, 0.12, 0.12), CF(0, 4.32, -1.82), rgb(12, 12, 16))
	elseif r == "Epic" then
		part(m, "HatBrim", V(0.14, 2, 2), CF(0, 4.6, -1.05) * UP, wing, { shape = CYL })
		part(m, "HatMid", V(0.8, 1.2, 1.2), CF(0, 5, -1.05) * UP, body, { shape = CYL })
		part(m, "HatTip", V(0.8, 0.6, 0.6), CF(0, 5.75, -0.95) * ANG(rad(-12), 0, 0) * UP, body, { shape = CYL })
		part(m, "HatStar", V(0.42, 0.42, 0.42), CF(0, 6.3, -0.85), rgb(255, 230, 90), { ball = true, mat = NEON })
	elseif r == "Legendary" then
		part(m, "CrownBand", V(0.4, 1.25, 1.25), CF(0, 4.7, -1.1) * UP, rgb(255, 196, 30), { shape = CYL, mat = METAL, refl = 0.2 })
		for i = 0, 3 do
			part(m, "CrownTip" .. i, V(0.3, 0.55, 0.3), CF(0, 5.1, -1.1) * ANG(0, rad(45 + 90 * i), 0) * CF(0, 0, -0.45), rgb(255, 220, 80), { mat = METAL, refl = 0.2 })
		end
		part(m, "CrownGem", V(0.34, 0.34, 0.2), CF(0, 4.72, -1.75), rgb(255, 40, 80), { ball = true, mat = NEON })
	elseif r == "Secret" then
		part(m, "Visor", V(1.45, 0.42, 0.5), CF(0, 4.14, -1.65), rgb(0, 255, 225), { mat = NEON })
		part(m, "Antenna", V(0.1, 1.1, 0.1), CF(0, 5, -0.95), rgb(120, 130, 150), { mat = METAL })
		part(m, "ArmBar", V(5.6, 0.2, 0.35), CF(0, 3.25, 0.6), rgb(70, 78, 96), { mat = METAL })
		part(m, "RotorL", V(0.1, 2, 2), CF(-2.7, 3.5, 0.6) * UP, rgb(0, 255, 225), { shape = CYL, mat = NEON, tr = 0.45 })
		part(m, "RotorR", V(0.1, 2, 2), CF(2.7, 3.5, 0.6) * UP, rgb(0, 255, 225), { shape = CYL, mat = NEON, tr = 0.45 })
		part(m, "Core", V(0.7, 0.7, 0.7), CF(0, 3.25, 0.85), rgb(255, 60, 200), { ball = true, mat = NEON })
	end

	if opts.burnt then
		emitter(b, rgb(60, 60, 60), 4, 0.8)
	elseif mut then
		emitter(b, mut.color, 5)
	elseif r == "Legendary" or r == "Secret" then
		emitter(b, Config.Rarities[r].color, 5)
	end
	finish(m, b)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

------------------------------------------------------------------- MysteryPizzaBox
function MB.MysteryPizzaBox(tier)
	local pal = ({
		Street = { rgb(205, 160, 105), rgb(200, 55, 45), Enum.Material.Cardboard },
		Golden = { rgb(255, 196, 45), rgb(255, 245, 200), METAL },
		Cyber = { rgb(32, 36, 52), rgb(0, 255, 225), METAL },
	})[tier]
	local m = model("MysteryPizzaBox_" .. tier)
	local b = part(m, "Box", V(5, 1, 5), CF(0, 0.5, 0), pal[1], { mat = pal[3], shadow = true })
	local lid = CF(0, 1, 2.5) * ANG(rad(106), 0, 0) -- wide open, the inside faces the customer
	part(m, "Lid", V(5, 0.3, 5), lid * CF(0, 0.15, -2.5), pal[1], { mat = pal[3], shadow = true })
	part(m, "LidLogo", V(3.2, 0.1, 3.2), lid * CF(0, -0.03, -2.5), pal[2], { mat = tier == "Cyber" and NEON or nil })
	part(m, "Pizza", V(0.2, 4.3, 4.3), CF(0, 1.1, 0) * UP, rgb(222, 160, 80), { shape = CYL })
	part(m, "Cheese", V(0.2, 3.7, 3.7), CF(0, 1.18, 0) * UP, tier == "Cyber" and rgb(0, 220, 200) or rgb(255, 214, 92), { shape = CYL, mat = tier == "Cyber" and NEON or nil })
	for i = 1, 5 do
		local a = rad(72 * i)
		part(m, "Pepperoni" .. i, V(0.2, 0.75, 0.75), CF(math.cos(a) * 1.15, 1.26, math.sin(a) * 1.15) * UP, tier == "Cyber" and rgb(255, 60, 200) or rgb(196, 52, 40), { shape = CYL })
	end
	part(m, "Band", V(5.1, 0.25, 5.1), CF(0, 0.35, 0), pal[2], { mat = tier == "Cyber" and NEON or nil })
	if tier ~= "Street" then emitter(b, pal[2], 6) end
	finish(m, b)
	return m
end

------------------------------------------------------------------- BaguetteSlap (Tool)
function MB.BaguetteSlap(golden)
	local t = Instance.new("Tool")
	t.Name = "BaguetteSlap"
	t.ToolTip = golden and "Golden Baguette" or "Baguette"
	t.CanBeDropped = false
	t.RequiresHandle = true
	local crust = golden and rgb(255, 196, 40) or rgb(206, 140, 70)
	local mat = golden and METAL or Enum.Material.SmoothPlastic
	local h = part(t, "Handle", V(5, 0.95, 0.95), CF(), crust, { mat = mat, shape = CYL })
	h.Anchored = false
	h.Massless = true
	local function add(name, size, cf, color, o)
		local p = part(t, name, size, cf, color, o)
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = h, p
		w.Parent = p
	end
	add("TipA", V(1.4, 0.95, 0.95), CF(-2.5, 0, 0), crust, { ball = true, mat = mat })
	add("TipB", V(1.4, 0.95, 0.95), CF(2.5, 0, 0), crust, { ball = true, mat = mat })
	for i = -1, 1 do
		add("Score" .. i, V(0.25, 0.12, 0.75), CF(i * 1.3, 0.44, 0) * ANG(0, rad(30), 0), rgb(250, 226, 170))
	end
	t.Grip = CF(-1.7, 0, 0) * ANG(0, rad(-90), 0)
	return t
end

------------------------------------------------------------------- MegaToaster: a living toaster that waves and pops toast
function MB.MegaToaster()
	local m = model("MegaToaster")
	local pink, hot, cream, gold = rgb(255, 78, 112), rgb(226, 40, 90), rgb(255, 244, 214), rgb(255, 206, 40)
	local b = part(m, "Shell", V(19, 9, 11), CF(0, 7.5, 0), pink, { collide = true, shadow = true })
	part(m, "ShellTop", V(13, 4, 11), CF(0, 13, 0), pink, { collide = true, shadow = true })
	for _, x in { -6.5, 6.5 } do part(m, "Round", V(11, 6, 6), CF(x, 12, 0) * ANG(0, rad(90), 0), pink, { shape = CYL, shadow = true }) end
	part(m, "Band", V(19.4, 2.4, 11.4), CF(0, 4, 0), cream)
	for k = -3, 3 do part(m, "Dot", V(1.3, 1.3, 0.5), CF(k * 2.7, 4, -5.7), if k % 2 == 0 then rgb(50, 190, 255) else gold, { ball = true }) end
	for _, x in { -5.4, 5.4 } do -- sneakers
		part(m, "Shoe", V(5.4, 2.8, 8), CF(x, 1.5, -1.6), rgb(50, 170, 255), { ball = true, collide = true, shadow = true })
		part(m, "Sole", V(5.2, 0.8, 7.6), CF(x, 0.5, -1.6), rgb(255, 255, 255))
	end
	face(m, CF(0, 9.6, -5.6), 1.25, pink)
	-- two happy slices that jump out of the glowing slots
	for i, z in { -2.4, 2.4 } do
		part(m, "Slot" .. i, V(12.4, 0.3, 2.4), CF(0, 15.05, z), rgb(255, 130, 30), { mat = NEON })
		local pv, side = CF(0, 16.2, z), if i == 1 then 1 else -1
		local function slice(name, size, cf, color, o) return anim(part(m, name, size, cf, color, o), "pop", pv, side) end
		slice("Toast", V(8.4, 6, 1.3), pv * CF(0, 0, 0), rgb(214, 132, 56), { shadow = true })
		slice("ToastTop", V(9.8, 3.4, 1.3), pv * CF(0, 3.2, 0), rgb(214, 132, 56), { ball = true })
		slice("Crumb", V(7.2, 5.4, 1.5), pv * CF(0, 0.2, 0), rgb(255, 224, 150))
		for _, x in { -1.6, 1.6 } do slice("ToastEye", V(0.9, 1.2, 0.4), pv * CF(x, 1.4, -0.8), rgb(60, 30, 40), { ball = true }) end
		slice("Butter", V(2.4, 1.6, 0.5), pv * CF(0, -0.5, -0.8) * ANG(0, 0, rad(12)), rgb(255, 240, 90))
	end
	-- arms: one waves, the other rests on the hip
	local sh = CF(-9.4, 9, -1)
	anim(part(m, "ArmL", V(5.4, 1.5, 1.5), sh * ANG(0, 0, rad(-35)) * CF(-2.6, 0, 0), hot, { shape = CYL }), "wave", sh, -1)
	anim(part(m, "GloveL", V(3.4, 3.4, 3), sh * ANG(0, 0, rad(-35)) * CF(-6, 0, 0), rgb(255, 255, 255), { ball = true }), "wave", sh, -1)
	anim(part(m, "ThumbL", V(1.2, 2, 1.2), sh * ANG(0, 0, rad(-35)) * CF(-5.4, 2, 0), rgb(255, 255, 255), { ball = true }), "wave", sh, -1)
	part(m, "ArmR", V(5, 1.5, 1.5), CF(11, 7.4, -1) * ANG(0, 0, rad(-42)), hot, { shape = CYL })
	part(m, "GloveR", V(3.2, 3.2, 3), CF(12.4, 5.4, -1.4), rgb(255, 255, 255), { ball = true })
	-- lever goes down while the toast is inside
	part(m, "LeverRail", V(0.5, 7, 1), CF(9.6, 9.6, 2.6), rgb(90, 30, 80))
	anim(part(m, "Lever", V(2.6, 1.4, 2.6), CF(10.6, 12, 2.6), gold, { ball = true }), "lever")
	-- butterfly tie
	for _, x in { -1, 1 } do part(m, "Tie", V(2.4, 2.2, 0.9), CF(x * 1.5, 5.6, -5.9) * ANG(0, 0, rad(x * 14)), rgb(120, 70, 255), { ball = true }) end
	part(m, "TieKnot", V(1.1, 1.1, 1.1), CF(0, 5.6, -6.1), gold, { ball = true })
	emitter(b, rgb(255, 190, 90), 8, 0.8)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Poke", "toaster")
	m:AddTag("Prop")
	finish(m, b)
	return m
end

------------------------------------------------------------------- bosses. Every one has a Bubble (protected) and Stars (dizzy, can be hurt)
local function bossExtras(m, mid, size, top)
	if size > 0 then part(m, "Bubble", V(size, size, size), mid, rgb(120, 220, 255), { ball = true, tr = 0.72 }) end
	for k = 0, 4 do
		part(m, "Star", V(1.6, 1.6, 1.6), CF(math.sin(k * rad(72)) * 5, top, math.cos(k * rad(72)) * 5), rgb(255, 226, 60), { ball = true, mat = NEON, tr = 1 })
	end
end
function MB.bossOpen(m, open)
	for _, p in m:GetChildren() do
		if p.Name == "Bubble" then p.Transparency = if open then 1 else 0.72
		elseif p.Name == "Star" then p.Transparency = if open then 0 else 1 end
	end
end

------------------------------------------------------------------- AngryBakerBoss (about 18 studs tall)
function MB.AngryBakerBoss()
	local m = model("AngryBakerBoss")
	local white, skin, dark = rgb(245, 245, 240), rgb(242, 190, 155), rgb(45, 38, 40)
	local b = part(m, "Torso", V(9, 8, 7), CF(0, 8, 0), white, { ball = true, shadow = true })
	part(m, "Apron", V(7, 6.4, 1.4), CF(0, 7.4, -3), rgb(206, 64, 58), { ball = true })
	part(m, "LegL", V(2.6, 4.6, 2.8), CF(-2.2, 2.3, 0), dark)
	part(m, "LegR", V(2.6, 4.6, 2.8), CF(2.2, 2.3, 0), dark)
	part(m, "Head", V(5.4, 5, 5), CF(0, 13.6, -0.3), skin, { ball = true, shadow = true })
	part(m, "Nose", V(1.3, 1.2, 1.3), CF(0, 13.4, -2.9), rgb(232, 120, 100), { ball = true })
	part(m, "Moustache", V(3.4, 0.8, 0.8), CF(0, 12.5, -2.6), dark, { ball = true })
	part(m, "EyeL", V(1, 1, 0.5), CF(-1.1, 14.4, -2.5), rgb(255, 255, 255), { ball = true })
	part(m, "EyeR", V(1, 1, 0.5), CF(1.1, 14.4, -2.5), rgb(255, 255, 255), { ball = true })
	part(m, "PupilL", V(0.45, 0.45, 0.3), CF(-0.95, 14.3, -2.75), rgb(200, 20, 20), { ball = true, mat = NEON })
	part(m, "PupilR", V(0.45, 0.45, 0.3), CF(0.95, 14.3, -2.75), rgb(200, 20, 20), { ball = true, mat = NEON })
	part(m, "BrowL", V(1.7, 0.4, 0.5), CF(-1.15, 15.2, -2.5) * ANG(0, 0, rad(-24)), dark)
	part(m, "BrowR", V(1.7, 0.4, 0.5), CF(1.15, 15.2, -2.5) * ANG(0, 0, rad(24)), dark)
	part(m, "HatBand", V(1.6, 4.6, 4.6), CF(0, 16.2, -0.2) * UP, white, { shape = CYL })
	part(m, "HatPuff", V(6.2, 3.4, 6.2), CF(0, 18, -0.2), white, { ball = true })
	part(m, "ArmL", V(2.2, 6.4, 2.4), CF(-5.2, 8.6, -0.8) * ANG(rad(24), 0, rad(-24)), white)
	part(m, "HandL", V(2.4, 2.4, 2.4), CF(-6.6, 5.4, -2.2), skin, { ball = true })
	part(m, "ArmR", V(2.2, 6.4, 2.4), CF(5.2, 10.4, -1) * ANG(rad(-40), 0, rad(28)), white)
	part(m, "HandR", V(2.4, 2.4, 2.4), CF(6.8, 12.6, -2.8), skin, { ball = true })
	part(m, "RollingPin", V(8, 1.7, 1.7), CF(6.8, 13.4, -3.6) * ANG(0, rad(20), 0), rgb(196, 142, 88), { shape = CYL, mat = Enum.Material.Wood })
	emitter(b, rgb(255, 255, 255), 10, 1)
	bossExtras(m, CF(0, 9, 0), 22, 21)
	finish(m, b)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

------------------------------------------------------------------- GoldenCroissant
function MB.GoldenCroissant()
	local m = model("GoldenCroissant")
	local gold = rgb(255, 190, 50)
	local b
	for i = -2, 2 do
		local a = rad(i * 32)
		local k = 1.5 - math.abs(i) * 0.32
		local p = part(m, "Seg" .. i, V(1.1, k, k), CF(math.sin(a) * 1.5, 1.2, 1.2 - math.cos(a) * 1.5) * ANG(0, -a, 0), i % 2 == 0 and gold or rgb(240, 160, 40), { ball = true, refl = 0.1 })
		if i == 0 then b = p end
	end
	emitter(b, gold, 4)
	finish(m, b)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

------------------------------------------------------------------- LaunchPad
function MB.LaunchPad()
	local m = model("LaunchPad")
	part(m, "Rim", V(0.8, 11, 11), CF(0, 0.4, 0) * UP, rgb(255, 84, 150), { shape = CYL, collide = true })
	local p = part(m, "Pad", V(0.5, 9, 9), CF(0, 0.75, 0) * UP, rgb(30, 180, 255), { shape = CYL })
	for i = 0, 2 do
		part(m, "ArrowL" .. i, V(2.6, 0.15, 0.7), CF(-0.9, 1.05, -1.8 + i * 1.9) * ANG(0, rad(35), 0), rgb(255, 255, 255), { mat = NEON })
		part(m, "ArrowR" .. i, V(2.6, 0.15, 0.7), CF(0.9, 1.05, -1.8 + i * 1.9) * ANG(0, rad(-35), 0), rgb(255, 255, 255), { mat = NEON })
	end
	finish(m, p)
	return m
end

------------------------------------------------------------------- BirdBath
function MB.BirdBath()
	local m = model("BirdBath")
	local stone = rgb(255, 170, 214)
	local st = { shape = CYL, collide = true, shadow = true }
	local b = part(m, "Foot", V(1.4, 10, 10), CF(0, 0.7, 0) * UP, stone, st)
	part(m, "Stem", V(5, 3.4, 3.4), CF(0, 3.6, 0) * UP, stone, st)
	part(m, "Bowl", V(1.8, 15, 15), CF(0, 6.4, 0) * UP, stone, st)
	local w = part(m, "Water", V(0.3, 13.4, 13.4), CF(0, 7.3, 0) * UP, rgb(70, 190, 255), { shape = CYL, tr = 0.25, mat = Enum.Material.Glass })
	part(m, "Spout", V(3.4, 1.8, 1.8), CF(0, 8.6, 0) * UP, stone, st)
	part(m, "SpoutTop", V(2.6, 1.6, 2.6), CF(0, 10.6, 0), rgb(120, 214, 255), { ball = true })
	for i = 1, 5 do
		part(m, "Bubble" .. i, V(1, 1, 1) * (0.7 + i * 0.15), CF(math.cos(i * 1.26) * 4.6, 7.7, math.sin(i * 1.26) * 4.6), rgb(225, 245, 255), { ball = true, tr = 0.35 })
	end
	emitter(w, rgb(150, 225, 255), 8, 0.6)
	-- a rubber duck swims laps: tap the bath and it quacks
	local pv = CF(0, 7.4, 0)
	local function duck(name, size, cf, color) return anim(part(m, name, size, pv * CF(0, 0, -4.8) * cf, color, { ball = true }), "swim", pv, 0.5) end
	duck("DuckBody", V(2.4, 1.6, 1.8), CF(0, 0.6, 0), rgb(255, 224, 40))
	duck("DuckHead", V(1.4, 1.4, 1.4), CF(-0.8, 1.8, 0), rgb(255, 224, 40))
	duck("DuckBeak", V(0.8, 0.4, 0.7), CF(-1.6, 1.7, 0), rgb(255, 140, 30))
	duck("DuckEye", V(0.3, 0.3, 1.3), CF(-1.1, 2.1, 0), rgb(30, 20, 40))
	m:SetAttribute("Poke", "duck")
	m:AddTag("Prop")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	finish(m, b)
	return m
end

------------------------------------------------------------------- UpgradeStation: a pigeon rocket workshop
local function gear(m, cf, r, color, speed)
	local function tooth(name, size, c, col, o) return anim(part(m, name, size, c, col, o), "spin", cf, speed) end
	tooth("Gear", V(0.8, r * 2, r * 2), cf * ANG(0, rad(90), 0), color, { shape = CYL, shadow = true })
	for k = 0, 5 do tooth("Tooth", V(r * 0.5, r * 0.5, 0.8), cf * ANG(0, 0, rad(60 * k)) * CF(0, r * 1.12, 0), color) end
	tooth("Hub", V(1, r * 0.8, r * 0.8), cf * ANG(0, rad(90), 0), rgb(255, 255, 255), { shape = CYL })
end

function MB.UpgradeStation()
	local m = model("UpgradeStation")
	local purple, gold, white, red = rgb(146, 84, 255), rgb(255, 206, 40), rgb(255, 255, 255), rgb(255, 72, 104)
	local b = part(m, "Counter", V(15, 3.6, 4), CF(0, 1.8, -5), purple, { collide = true, shadow = true })
	part(m, "Top", V(16, 0.7, 5), CF(0, 3.9, -5), gold, { collide = true })
	for k = -3, 3 do part(m, "Stripe", V(1.1, 3.4, 0.3), CF(k * 2.1, 1.8, -7.1), if k % 2 == 0 then white else rgb(50, 190, 255)) end
	for k = 0, 3 do part(m, "Button", V(0.7, 1.5, 1.5), CF(-5.6 + k * 2, 4.4, -5) * UP, ({ red, rgb(60, 220, 110), rgb(50, 180, 255), rgb(255, 150, 40) })[k + 1], { shape = CYL }) end
	part(m, "Stick", V(2, 0.4, 0.4), CF(2.4, 5.1, -5) * ANG(0, 0, rad(70)), white, { shape = CYL })
	part(m, "Knob", V(1.2, 1.2, 1.2), CF(2.8, 6.2, -5), red, { ball = true })
	-- launch table and tower
	part(m, "Table", V(1.2, 12, 12), CF(0, 0.6, 3.5) * UP, rgb(60, 200, 255), { shape = CYL, collide = true, shadow = true })
	part(m, "TableRim", V(0.5, 12.8, 12.8), CF(0, 0.5, 3.5) * UP, white, { shape = CYL })
	for y = 0, 4 do
		part(m, "Tower", V(2.2, 3.6, 2.2), CF(8.4, 1.8 + y * 3.6, 4), if y % 2 == 0 then red else white, { collide = true, shadow = true })
	end
	part(m, "TowerArm", V(4, 0.8, 0.8), CF(5.8, 13.4, 4), gold)
	part(m, "TowerLamp", V(1.8, 1.8, 1.8), CF(8.4, 18.8, 4), rgb(255, 230, 90), { ball = true, mat = NEON })
	-- the hovering rocket with its pigeon pilot
	local pv = CF(0, 9, 3.5)
	local function rocket(name, size, cf, color, o) return anim(part(m, name, size, pv * cf, color, o), "hover", pv, 1) end
	rocket("Hull", V(8, 7, 7), CF(0, 0, 0) * UP, white, { shape = CYL, shadow = true })
	rocket("HullLow", V(7, 6, 7), CF(0, -4, 0), white, { ball = true })
	rocket("Belt", V(1.2, 7.3, 7.3), CF(0, -2.6, 0) * UP, rgb(50, 180, 255), { shape = CYL })
	rocket("Belt2", V(0.8, 7.2, 7.2), CF(0, 3.4, 0) * UP, gold, { shape = CYL })
	rocket("Nose", V(7, 10, 7), CF(0, 4, 0), red, { ball = true, shadow = true })
	rocket("Tip", V(1.3, 1.3, 1.3), CF(0, 9.2, 0), gold, { ball = true })
	rocket("Ring", V(1, 5.2, 5.2), CF(0, 0.6, -3.2) * ANG(0, rad(90), 0), gold, { shape = CYL })
	rocket("Glass", V(1.1, 4.2, 4.2), CF(0, 0.6, -3.3) * ANG(0, rad(90), 0), rgb(120, 226, 255), { shape = CYL })
	rocket("PilotHead", V(2.8, 2.8, 1.4), CF(0, 0.2, -3.7), rgb(110, 150, 214), { ball = true })
	for _, x in { -0.6, 0.6 } do
		rocket("PilotEye", V(0.8, 0.9, 0.4), CF(x, 0.7, -4.3), white, { ball = true })
		rocket("PilotPupil", V(0.4, 0.5, 0.3), CF(x, 0.7, -4.5), rgb(30, 20, 50), { ball = true })
	end
	rocket("PilotBeak", V(0.7, 0.6, 0.9), CF(0, 0, -4.5), rgb(255, 150, 40), { ball = true })
	for k = 0, 2 do
		local a = ANG(0, rad(120 * k), 0)
		rocket("Fin", V(0.9, 5, 3.4), a * CF(0, -4, 4.3) * ANG(0, rad(180), 0), red, { shape = WEDGE })
	end
	rocket("Nozzle", V(1.4, 3.4, 3.4), CF(0, -6.6, 0) * UP, purple, { shape = CYL })
	emitter(rocket("Flame", V(2.6, 2.4, 2.6), CF(0, -7.4, 0), rgb(255, 170, 30), { ball = true, mat = NEON }), rgb(255, 200, 60), 10, 1)
	-- gears and the sign
	gear(m, CF(-9.4, 9.5, 2), 3.2, gold, 1)
	gear(m, CF(-6.2, 14.4, 2.2), 2.1, rgb(60, 220, 120), -1.5)
	gear(m, CF(-10.6, 4, 2.2), 2, rgb(255, 130, 180), -1.5)
	part(m, "GearPole", V(1, 14.6, 1), CF(-9.4, 7.3, 3), purple, { collide = true })
	for k, y in { 8, 10.6 } do -- "level up" arrows
		for _, x in { -1, 1 } do anim(part(m, "Arrow", V(2.6, 0.9, 0.6), CF(12.4 + x * 0.8, y, 0) * ANG(0, 0, rad(-45 * x)), rgb(60, 255, 130), { mat = NEON }), "bob", nil, 1 + k * 0.15) end
	end
	-- the mechanic
	local chief = MB.PigeonBase("cap")
	chief.Name = "Mechanic"
	chief:PivotTo(CF(5.6, 4.2, -4.2) * ANG(0, rad(15), 0))
	chief:ScaleTo(0.9)
	chief.Parent = m
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Poke", "rocket")
	m:AddTag("Prop")
	finish(m, b)
	return m
end

------------------------------------------------------------------- Hot air balloon. variant 1 is a flying pigeon face
function MB.Balloon(c1, c2, variant)
	local m = model("Balloon")
	local b = part(m, "Envelope", V(27, 29, 27), CF(), c1, { ball = true })
	for k = 0, 3 do part(m, "Stripe", V(27.5, 29.4, 7.4), CF() * ANG(0, rad(45 * k), 0), if k % 2 == 0 then c2 else rgb(255, 255, 255), { ball = true }) end
	part(m, "Taper", V(17, 16, 17), CF(0, -9.5, 0), c1, { ball = true })
	part(m, "Skirt", V(2.4, 8, 8), CF(0, -17, 0) * UP, c2, { shape = CYL })
	part(m, "Crown", V(1.2, 8, 8), CF(0, 14.2, 0) * UP, rgb(255, 214, 40), { shape = CYL })
	part(m, "CrownBall", V(2.6, 2.6, 2.6), CF(0, 15.6, 0), c2, { ball = true })
	for k = 0, 9 do -- scalloped garland
		local a = rad(36 * k)
		part(m, "Garland", V(5, 4.4, 5), CF(math.sin(a) * 11.9, -4.5, math.cos(a) * 11.9), if k % 2 == 0 then rgb(255, 214, 40) else rgb(255, 255, 255), { ball = true })
	end
	if variant == 1 then
		face(m, CF(0, 4, -13.2), 1.7, c1)
		part(m, "Beak", V(3.4, 2.4, 4), CF(0, 1.8, -14.6), rgb(255, 150, 30), { ball = true })
		for _, x in { -1, 1 } do part(m, "BalloonWing", V(3, 12, 14), CF(x * 14, -1, 1) * ANG(0, 0, rad(x * 14)), c2, { ball = true }) end
	end
	for _, x in { -2.6, 2.6 } do for _, z in { -2.6, 2.6 } do part(m, "Rope", V(0.3, 7, 0.3), CF(x, -21, z), rgb(255, 255, 255)) end end
	part(m, "Burner", V(1.8, 2, 1.8), CF(0, -20, 0), rgb(255, 180, 40), { ball = true, mat = NEON })
	part(m, "Basket", V(7, 4.4, 7), CF(0, -26.4, 0), rgb(236, 160, 80))
	part(m, "BasketRim", V(7.8, 0.9, 7.8), CF(0, -24.2, 0), rgb(176, 100, 50))
	for _, x in { -4, 4 } do part(m, "Sandbag", V(1.7, 2.4, 1.7), CF(x, -26, 0), c2, { ball = true }) end
	part(m, "RiderBody", V(3, 3, 3), CF(0, -23.6, 0), c2, { ball = true })
	part(m, "RiderHead", V(2.2, 2.2, 2.2), CF(0, -21.6, -0.5), c2:Lerp(rgb(255, 255, 255), 0.3), { ball = true })
	part(m, "RiderBeak", V(0.7, 0.6, 1), CF(0, -21.7, -1.8), rgb(255, 150, 30), { ball = true })
	for _, x in { -0.6, 0.6 } do part(m, "RiderEye", V(0.5, 0.6, 0.3), CF(x, -21.2, -1.5), rgb(40, 20, 60), { ball = true }) end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	finish(m, b)
	return m
end

------------------------------------------------------------------- SecretPortal. Closed by default; the client opens it for players who found every pigeon
function MB.SecretPortal()
	local m = model("SecretPortal")
	local b = part(m, "Base", V(1, 13, 13), CF(0, 0.5, 0) * UP, rgb(124, 70, 240), { shape = CYL, collide = true, shadow = true })
	part(m, "Step", V(0.6, 10, 10), CF(0, 1.2, 0) * UP, rgb(255, 206, 40), { shape = CYL, collide = true })
	local mid = CF(0, 8, 0)
	local colors = { rgb(255, 92, 138), rgb(255, 196, 30), rgb(60, 214, 120), rgb(50, 170, 255), rgb(176, 96, 255), rgb(255, 136, 40) }
	for k = 0, 17 do
		part(m, "Frame", V(2.2, 2.2, 2.2), mid * ANG(0, 0, rad(20 * k)) * CF(0, 6.4, 0), colors[k % 6 + 1], { ball = true, shadow = true })
	end
	part(m, "Swirl", V(0.4, 11.6, 11.6), mid * ANG(0, rad(90), 0), rgb(70, 60, 110), { shape = CYL })
	for k = 0, 5 do
		local star = part(m, "Star", V(1, 4.6, 0.5), mid * ANG(0, 0, rad(60 * k)) * CF(0, 2.9, -0.1) * ANG(0, 0, rad(32)), rgb(255, 255, 255), { ball = true, mat = NEON, tr = 1 })
		anim(star, "spin", mid, 2)
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Prop")
	finish(m, b)
	return m
end

------------------------------------------------------------------- Town houses with faces: 0 = cottage, 1 = cupcake, 2 = toast
local function door(m, z, color)
	part(m, "Door", V(4.4, 5.4, 0.5), CF(0, 2.7, z), color)
	part(m, "DoorTop", V(0.5, 4.4, 4.4), CF(0, 5.4, z) * ANG(0, rad(90), 0), color, { shape = CYL })
	part(m, "DoorKnob", V(0.6, 0.6, 0.6), CF(1.4, 3, z - 0.4), rgb(255, 214, 40), { ball = true })
	part(m, "Mat", V(5, 0.3, 2.4), CF(0, 0.6, z - 1.6), rgb(255, 130, 180))
	for _, x in { -1, 1 } do
		part(m, "Pot", V(1.8, 1.8, 1.8), CF(x * 3.9, 1.2, z - 1.2) * UP, rgb(236, 130, 70), { shape = CYL })
		part(m, "PotBush", V(2.4, 2.6, 2.4), CF(x * 3.9, 3, z - 1.2), rgb(50, 200, 90), { ball = true })
		part(m, "PotFlower", V(1, 1, 1), CF(x * 3.9, 4.2, z - 1.6), rgb(255, 110, 160), { ball = true })
	end
end

function MB.House(variant, c, trim)
	local m = model("House")
	local white = rgb(255, 255, 255)
	local b
	if variant == 0 then
		b = part(m, "Body", V(20, 18, 14), CF(0, 9, 0), c, { collide = true, shadow = true })
		for _, x in { -1, 1 } do
			part(m, "Roof", V(17, 9, 12.4), CF(x * 6.2, 22, 0) * ANG(0, rad(-90 * x), 0), trim, { shape = WEDGE, shadow = true })
			part(m, "Frame", V(4.6, 4.6, 0.4), CF(x * 7, 4.6, -7.1), white)
			part(m, "Window", V(3.6, 3.6, 0.5), CF(x * 7, 4.6, -7.2), rgb(120, 226, 255))
			part(m, "FlowerBox", V(4.8, 1, 1.2), CF(x * 7, 2.1, -7.5), trim)
			part(m, "BackWindow", V(4.4, 4.4, 0.4), CF(x * 5, 11, 7.1), rgb(150, 234, 255))
			part(m, "SideWindow", V(0.4, 4.4, 4.4), CF(x * 10.1, 11, 0), rgb(150, 234, 255))
		end
		part(m, "Gable", V(0.6, 4, 4), CF(0, 21, -8.5) * ANG(0, rad(90), 0), rgb(255, 224, 90), { shape = CYL })
		part(m, "Chimney", V(2.6, 7, 2.6), CF(5.6, 25, 3), white)
		emitter(part(m, "ChimneyTop", V(3.2, 1, 3.2), CF(5.6, 28.6, 3), trim), white, 3, 1.6)
		face(m, CF(0, 13.2, -7.2), 1.05, c)
		door(m, -7.2, trim)
	elseif variant == 1 then
		b = part(m, "Body", V(14, 19, 19), CF(0, 7, 0) * UP, c, { shape = CYL, collide = true, shadow = true })
		for k = 1, 11 do
			local a = ANG(0, rad(30 * k), 0)
			part(m, "Wrapper", V(2, 13.6, 0.8), a * CF(0, 7, -9.4), c:Lerp(white, 0.55))
		end
		for k, f in { { 23, 10, 15.5 }, { 17.5, 9, 20 }, { 11.5, 8, 24.5 } } do
			part(m, "Frosting" .. k, V(f[1], f[2], f[1]), CF(0, f[3], 0), trim:Lerp(white, 0.25 + k * 0.1), { ball = true, shadow = true })
		end
		part(m, "Cherry", V(4, 4, 4), CF(0, 29.6, 0), rgb(255, 40, 80), { ball = true })
		part(m, "Stem", V(0.4, 3, 0.4), CF(0.5, 32, 0) * ANG(0, 0, rad(-18)), rgb(40, 170, 70))
		local sprinkle = { rgb(255, 214, 40), rgb(60, 220, 120), rgb(50, 180, 255), white }
		for k = 1, 10 do
			local a = ANG(0, rad(k * 36), 0)
			part(m, "Sprinkle", V(0.8, 2, 0.8), a * CF(0, if k % 2 == 0 then 18 else 22, if k % 2 == 0 then -10.4 else -7.8) * ANG(rad(40), 0, rad(k * 50)), sprinkle[k % 4 + 1])
		end
		face(m, CF(0, 10.4, -9.9), 0.85, c)
		door(m, -9.5, trim)
	else
		local crust = rgb(214, 132, 60)
		b = part(m, "Body", V(18, 16, 11), CF(0, 8, 0), crust, { collide = true, shadow = true })
		for _, x in { -5, 5 } do part(m, "Loaf", V(11, 10, 10), CF(x, 16.6, 0) * ANG(0, rad(90), 0), crust, { shape = CYL, shadow = true }) end
		part(m, "Slice", V(15.4, 15.4, 0.6), CF(0, 8.3, -5.5), rgb(255, 226, 150))
		for _, x in { -4.4, 4.4 } do part(m, "SliceTop", V(0.6, 8.2, 8.2), CF(x, 16.4, -5.5) * ANG(0, rad(90), 0), rgb(255, 226, 150), { shape = CYL }) end
		part(m, "SliceMid", V(8, 5, 0.6), CF(0, 17, -5.5), rgb(255, 226, 150))
		part(m, "Butter", V(6, 2, 6), CF(0, 20.4, 0) * ANG(0, rad(20), rad(5)), rgb(255, 238, 80), { shadow = true })
		part(m, "Jam", V(13, 3.4, 0.7), CF(0, 18.6, -5.7), c, { ball = true })
		for k, x in { -4, 0, 4.2 } do part(m, "JamDrip", V(2, 4, 0.7), CF(x, 17.2 - k * 0.4, -5.7), c, { ball = true }) end
		for _, x in { -1, 1 } do
			part(m, "SideWindow", V(0.4, 4.4, 4.4), CF(x * 9.1, 9, 0), rgb(150, 234, 255))
			part(m, "BackWindow", V(4.4, 4.4, 0.4), CF(x * 4.6, 10, 5.6), rgb(150, 234, 255))
		end
		face(m, CF(0, 12.2, -5.9), 1, rgb(255, 226, 150))
		door(m, -5.8, trim)
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Prop")
	finish(m, b)
	return m
end

function MB.Butterfly(color)
	local m = model("Butterfly")
	local pv = CF(0, 4.5, 0)
	local b = anim(part(m, "Bug", V(0.35, 0.35, 1.6), pv, rgb(70, 40, 110), { ball = true }), "flap", pv, 0)
	for _, x in { -1, 1 } do
		anim(part(m, "Wing", V(1.8, 0.15, 1.5), pv * CF(x * 0.95, 0, -0.3), color, { ball = true }), "flap", pv, x)
		anim(part(m, "WingBack", V(1.3, 0.15, 1.1), pv * CF(x * 0.75, 0, 0.7), color:Lerp(rgb(255, 255, 255), 0.45), { ball = true }), "flap", pv, x)
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Prop")
	finish(m, b)
	return m
end

function MB.Pinwheel(c1, c2)
	local m = model("Pinwheel")
	local b = part(m, "Stick", V(6, 0.5, 0.5), CF(0, 3, 0) * UP, rgb(255, 255, 255), { shape = CYL })
	local pv = CF(0, 6, -0.6)
	for k = 0, 3 do anim(part(m, "Blade", V(0.25, 2.1, 2.1), pv * ANG(0, 0, rad(90 * k)) * CF(0.55, 1.1, 0) * ANG(0, rad(90), 0), if k % 2 == 0 then c1 else c2, { shape = WEDGE }), "spin", pv, 2.2) end
	part(m, "Pin", V(0.7, 0.7, 0.7), CF(0, 6, -0.8), rgb(255, 214, 40), { ball = true })
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Prop")
	finish(m, b)
	return m
end

------------------------------------------------------------------- JellyQueenBoss
function MB.JellyQueenBoss()
	local m = model("JellyQueenBoss")
	local c, light, gold = rgb(214, 84, 220), rgb(255, 170, 246), rgb(255, 208, 40)
	part(m, "Skirt", V(17, 6, 17), CF(0, 2.6, 0), c, { ball = true, shadow = true })
	local b = part(m, "Torso", V(14, 14, 13), CF(0, 8, 0), c, { ball = true, shadow = true })
	for k = 0, 7 do
		local a = rad(45 * k)
		part(m, "Frill", V(4.6, 3, 4.6), CF(math.sin(a) * 7.4, 1.5, math.cos(a) * 7.4), light, { ball = true })
	end
	for _, p in { { -3.6, 12.6, -4, 1.8 }, { -4.8, 10.6, -3.8, 1 }, { 4.4, 5, -5, 1.4 } } do part(m, "Gloss", V(p[4], p[4], 0.8), CF(p[1], p[2], p[3]), rgb(255, 255, 255), { ball = true }) end
	face(m, CF(0, 9.2, -6), 1.15, c)
	for _, x in { -1, 1 } do
		part(m, "Brow", V(3, 0.7, 0.7), CF(x * 3, 12.2, -5.9) * ANG(0, 0, rad(x * 18)), rgb(110, 20, 120))
		part(m, if x < 0 then "ArmL" else "ArmR", V(2.6, 6, 2.6), CF(x * 7.6, 8.4, -1) * ANG(0, 0, rad(x * 50)), c, { ball = true })
	end
	part(m, "RollingPin", V(0.8, 10, 0.8), CF(9.8, 9.6, -2), gold)
	part(m, "HandR", V(2.8, 2.8, 2.8), CF(9.8, 15, -2), light, { ball = true })
	part(m, "Crown", V(2, 6.4, 6.4), CF(0, 15.4, 0) * UP, gold, { shape = CYL })
	for k = 0, 4 do
		local a = rad(72 * k)
		part(m, "CrownTip", V(1.5, 3.2, 1.5), CF(math.sin(a) * 2.6, 17.4, math.cos(a) * 2.6), gold, { ball = true })
		part(m, "Gem", V(1, 1, 1), CF(math.sin(a) * 3.2, 15.4, math.cos(a) * 3.2), rgb(255, 70, 110), { ball = true })
	end
	emitter(b, light, 10, 1)
	bossExtras(m, CF(0, 8.6, 0), 23, 21)
	finish(m, b)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

------------------------------------------------------------------- RoboToasterBoss
function MB.RoboToasterBoss()
	local m = model("RoboToasterBoss")
	local steel, blue, dark, red = rgb(196, 210, 232), rgb(40, 150, 255), rgb(46, 50, 96), rgb(255, 60, 90)
	local b = part(m, "Torso", V(14, 9, 9), CF(0, 8.4, 0), steel, { shadow = true })
	part(m, "Band", V(14.4, 2, 9.4), CF(0, 5, 0), blue)
	for k = -2, 2 do part(m, "Light", V(1.2, 1.2, 0.5), CF(k * 2.5, 5, -4.8), if k % 2 == 0 then rgb(255, 214, 40) else red, { ball = true, mat = NEON }) end
	part(m, "Screen", V(11, 5, 0.5), CF(0, 9.6, -4.5), dark)
	for _, x in { -1, 1 } do
		part(m, "Eye", V(2.8, 1.5, 0.4), CF(x * 2.7, 10.3, -4.8) * ANG(0, 0, rad(x * 18)), red, { mat = NEON })
		part(m, "Track", V(4, 4, 11), CF(x * 4.6, 2, 0), dark, { shadow = true })
		for k = -1, 1 do part(m, "Wheel", V(4.4, 2.8, 2.8), CF(x * 4.6, 2, k * 3.4), blue, { shape = CYL }) end
		part(m, "Slot", V(11, 0.4, 2), CF(0, 13, x * 2), rgb(255, 120, 30), { mat = NEON })
		part(m, "Toast", V(8, 4.6, 1.2), CF(0, 14.6, x * 2), rgb(214, 132, 56))
		part(m, "ToastTop", V(9, 3, 1.3), CF(0, 16.8, x * 2), rgb(214, 132, 56), { ball = true })
		part(m, "Shoulder", V(3.6, 3.6, 3.6), CF(x * 8.2, 10.6, 0), blue, { ball = true })
	end
	for k = -2, 2 do part(m, "Tooth", V(1, 1, 0.4), CF(k * 1.4, 8.1, -4.8), rgb(255, 255, 255)) end
	part(m, "ArmL", V(2, 5.6, 2), CF(-9, 7.6, -1) * ANG(rad(20), 0, rad(-10)), steel)
	part(m, "ClawL", V(3.4, 2.6, 3.4), CF(-9.5, 4.4, -2), blue, { ball = true })
	part(m, "ArmR", V(2, 6, 2), CF(9, 12.4, -1.4) * ANG(rad(-20), 0, rad(10)), steel)
	part(m, "HandR", V(3.6, 3.6, 3.6), CF(9.6, 16, -2.4), red, { ball = true })
	part(m, "Antenna", V(0.5, 3.6, 0.5), CF(5.4, 14.6, 0), dark)
	part(m, "AntennaTip", V(1.5, 1.5, 1.5), CF(5.4, 16.8, 0), red, { ball = true, mat = NEON })
	emitter(b, rgb(255, 200, 80), 10, 0.9)
	bossExtras(m, CF(0, 8.8, 0), 24, 21)
	finish(m, b)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

------------------------------------------------------------------- CaptainGullBoss: flies until the cannon shoots it down (ClientAnimatorLOD lifts it)
function MB.CaptainGullBoss()
	local m = model("CaptainGullBoss")
	local white, grey, orange, navy = rgb(250, 250, 255), rgb(150, 166, 200), rgb(255, 150, 30), rgb(40, 50, 120)
	local b = part(m, "Torso", V(10, 10, 12), CF(0, 8, 0), white, { ball = true, shadow = true })
	part(m, "Coat", V(10.4, 6, 12.4), CF(0, 6.4, 0.4), navy, { ball = true })
	for k = 0, 2 do part(m, "Button", V(0.9, 0.9, 0.6), CF(0, 8 - k * 1.5, -5.9 + k * 0.1), rgb(255, 208, 40), { ball = true }) end
	part(m, "Head", V(7, 7, 7), CF(0, 14.6, -2.4), white, { ball = true, shadow = true })
	part(m, "Beak", V(2.4, 1.8, 4.6), CF(0, 13.8, -7), orange, { ball = true })
	part(m, "BeakTip", V(1.4, 1.2, 1.4), CF(0, 13.2, -8.8), rgb(255, 70, 70), { ball = true })
	part(m, "Eye", V(1.8, 2, 0.8), CF(1.8, 15.6, -5.4), rgb(255, 240, 120), { ball = true })
	part(m, "Pupil", V(0.9, 1, 0.6), CF(1.7, 15.5, -5.9), rgb(30, 20, 50), { ball = true })
	part(m, "Brow", V(2.4, 0.6, 0.7), CF(1.8, 16.8, -5.4) * ANG(0, 0, rad(20)), navy)
	part(m, "Patch", V(2.4, 2.4, 0.8), CF(-1.8, 15.6, -5.4), rgb(30, 24, 50), { ball = true })
	part(m, "Strap", V(7.2, 0.5, 7.2), CF(0, 16.6, -2.4) * ANG(0, 0, rad(-14)), rgb(30, 24, 50), { ball = true })
	part(m, "HatBrim", V(11, 1.6, 8), CF(0, 18, -2.2), navy, { ball = true })
	part(m, "HatTop", V(6.6, 4.6, 6), CF(0, 19.2, -2), navy, { ball = true })
	part(m, "Skull", V(1.9, 1.9, 0.6), CF(0, 19.6, -4.9), white, { ball = true })
	for _, x in { -1, 1 } do
		local side = if x < 0 then "WingL" else "WingR"
		part(m, side, V(11, 1.4, 7), CF(x * 9.4, 10, 0.6), white, { ball = true, shadow = true })
		part(m, side, V(7, 1.2, 5.4), CF(x * 15, 10, 1.4), grey, { ball = true })
		part(m, "Leg", V(0.8, 3.4, 0.8), CF(x * 2, 2.4, 0), orange)
		part(m, "Foot", V(2.8, 0.7, 3.4), CF(x * 2, 0.6, -0.8), orange, { ball = true })
	end
	part(m, "Tail", V(6, 1.6, 6), CF(0, 8, 7.4), grey, { ball = true })
	emitter(b, rgb(255, 255, 255), 8, 0.9)
	bossExtras(m, CF(), 0, 22)
	finish(m, b)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

------------------------------------------------------------------- things to use in a boss fight
local function goal(m, primary, word)
	m:SetAttribute("Word", word) -- shown above it by the HUD
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Prop")
	finish(m, primary)
	return m
end

function MB.BossOven()
	local m = model("BossOven")
	local b = part(m, "Body", V(7, 7, 6), CF(0, 3.5, 0), rgb(255, 92, 92), { collide = true, shadow = true })
	part(m, "Top", V(7.6, 0.8, 6.6), CF(0, 7.2, 0), rgb(255, 240, 220))
	part(m, "Window", V(5, 3.4, 0.4), CF(0, 2.9, -3.1), rgb(255, 150, 30), { mat = NEON })
	for k = -1, 1 do anim(part(m, "Knob", V(1.1, 1.1, 0.6), CF(k * 2, 5.8, -3.1), rgb(255, 255, 255), { ball = true }), "bob", nil, 0.2) end
	part(m, "Pipe", V(3, 1.8, 1.8), CF(2, 8.8, 1.4) * UP, rgb(90, 80, 130), { shape = CYL })
	emitter(b, rgb(255, 150, 40), 16, 1.4)
	return goal(m, b, "SLAP!")
end

function MB.JellyBlob(i)
	local m = model("JellyBlob")
	local c = ({ rgb(255, 110, 190), rgb(120, 220, 90), rgb(90, 190, 255), rgb(255, 180, 50) })[(i or 1) % 4 + 1]
	local b = part(m, "Base", V(7, 0.3, 7), CF(0, 0.2, 0), c, { ball = true, tr = 0.4 })
	local function up(name, size, cf, color) return anim(part(m, name, size, cf, color, { ball = true }), "bob", nil, 1 + (i or 1) % 3 * 0.2) end
	up("Jelly", V(5.4, 4.6, 5.4), CF(0, 2.8, 0), c)
	up("Gloss", V(1.2, 1.2, 0.6), CF(-1.2, 4.2, -2), rgb(255, 255, 255))
	for _, x in { -0.9, 0.9 } do
		up("Eye", V(1.3, 1.6, 0.6), CF(x, 3, -2.5), rgb(255, 255, 255))
		up("Pupil", V(0.7, 0.9, 0.4), CF(x, 2.9, -2.8), rgb(40, 20, 60))
	end
	return goal(m, b, "SQUASH")
end

function MB.BossPad(number)
	local m = model("BossPad")
	part(m, "Rim", V(0.5, 11, 11), CF(0, 0.2, 0) * UP, rgb(255, 255, 255), { shape = CYL })
	local b = part(m, "Pad", V(0.6, 9.4, 9.4), CF(0, 0.3, 0) * UP, rgb(90, 80, 150), { shape = CYL, mat = NEON })
	return goal(m, b, tostring(number))
end

local function bomb(m, cf, o)
	local b = part(m, "Bomb", V(3, 3, 3), cf, rgb(206, 124, 52), { ball = true, shadow = o })
	part(m, "Cut", V(1.8, 0.6, 1), cf * CF(0, 0.9, -1) * ANG(rad(-40), 0, 0), rgb(255, 230, 168), { ball = true })
	part(m, "Fuse", V(0.4, 1.2, 0.4), cf * CF(0, 1.9, 0), rgb(255, 255, 255))
	part(m, "Spark", V(0.9, 0.9, 0.9), cf * CF(0, 2.7, 0), rgb(255, 210, 40), { ball = true, mat = NEON })
	return b
end

function MB.BombCrate()
	local m = model("BombCrate")
	local b = part(m, "Crate", V(7, 3, 7), CF(0, 1.5, 0), rgb(196, 134, 70), { collide = true, shadow = true })
	part(m, "Trim", V(7.5, 0.8, 7.5), CF(0, 2.8, 0), rgb(146, 92, 44))
	for _, p in { { -1.7, -1.4 }, { 1.7, -1.2 }, { 0, 1.6 } } do bomb(m, CF(p[1], 4.2, p[2])) end
	return goal(m, b, "GRAB")
end

function MB.BossCannon()
	local m = model("BossCannon")
	local navy, gold = rgb(60, 72, 160), rgb(255, 208, 40)
	local b = part(m, "Base", V(1.2, 12, 12), CF(0, 0.6, 0) * UP, gold, { shape = CYL, collide = true, shadow = true })
	local tilt = CF(0, 5, 0) * ANG(rad(38), 0, 0) * ANG(0, rad(90), 0)
	part(m, "Barrel", V(10, 5, 5), tilt, navy, { shape = CYL, shadow = true })
	part(m, "Mouth", V(1.4, 6.2, 6.2), tilt * CF(5, 0, 0), gold, { shape = CYL })
	part(m, "Hole", V(1.6, 4, 4), tilt * CF(5, 0, 0), rgb(24, 20, 44), { shape = CYL })
	for _, x in { -3.2, 3.2 } do
		part(m, "Wheel", V(1.2, 5.6, 5.6), CF(x, 3.4, 0.6), rgb(255, 92, 120), { shape = CYL })
		part(m, "Hub", V(1.4, 2, 2), CF(x, 3.4, 0.6), gold, { shape = CYL })
	end
	return goal(m, b, "LOAD")
end

-- a bread bomb above the head of the player who carries it
function MB.carryBomb(head)
	local m = model("BreadBomb")
	local b = bomb(m, head.CFrame * CF(0, 3, 0))
	for _, p in m:GetChildren() do
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = if p == b then head else b, p
		w.Parent = p
		p.Anchored = false
	end
	m.Parent = head.Parent
	return m
end

return MB
