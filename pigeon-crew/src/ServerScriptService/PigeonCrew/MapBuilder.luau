-- MapBuilder: builds Workspace.PigeonCrewMap (Grand Pigeon Plaza + 5 districts x 10 plots).
-- The map is built once in Edit mode and saved with the place; Main only rebuilds it if it is missing.
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared.GameConfig)
local MB = require(Shared.ModelBuilder)

local M = {}
local rgb, V, CF, ANG, rad = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles, math.rad
local part = MB.part
local CYL = Enum.PartType.Cylinder
local UP = ANG(0, 0, rad(90))
local Mat = Enum.Material

M.PLAZA_RADIUS = 140
M.DISTRICT_RADIUS = 252
local PLOT = 44

local DISTRICTS = {
	{ name = "Old Town", ground = rgb(255, 150, 132), accent = rgb(255, 62, 84), pigeon = "dusty" },
	{ name = "Bakery Row", ground = rgb(255, 206, 92), accent = rgb(255, 140, 20), pigeon = "royal" },
	{ name = "Neon Alley", ground = rgb(188, 136, 255), accent = rgb(170, 60, 255), pigeon = "wizard" },
	{ name = "Harbor Docks", ground = rgb(104, 194, 255), accent = rgb(0, 140, 255), pigeon = "cool" },
	{ name = "Rooftop Park", ground = rgb(136, 224, 116), accent = rgb(20, 200, 90), pigeon = "mint" },
}
local WHITE, ROAD = rgb(255, 255, 255), rgb(124, 122, 214)
local CANDY = { rgb(255, 92, 138), rgb(255, 196, 30), rgb(60, 214, 120), rgb(50, 170, 255), rgb(176, 96, 255), rgb(255, 136, 40) }
local function candy(i) return CANDY[(i - 1) % #CANDY + 1] end

local function label(parent, text, color, size, studsOffset, name)
	local g = Instance.new("BillboardGui")
	g.Name = name or "Label"
	g.Size = UDim2.fromScale(size.X, size.Y)
	-- the offset follows the part's own rotation, so undo it (cylinders are rotated 90 degrees)
	g.StudsOffsetWorldSpace = parent.CFrame:VectorToObjectSpace(studsOffset or V(0, 0, 0))
	g.MaxDistance = 220
	g.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.Parent = g
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = rgb(46, 22, 100)
	s.Parent = t
	g.Parent = parent
	return g
end
M.label = label

local function prompt(parent, action, object, panel, hold)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	if panel then
		p:SetAttribute("Panel", panel)
		p:AddTag("PanelPrompt")
	end
	p.Parent = parent
	return p
end

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function tree(parent, pos, color)
	local m = Instance.new("Model")
	m.Name = "Tree"
	part(m, "Trunk", V(8, 2, 2), CF(pos + V(0, 4, 0)) * UP, rgb(176, 104, 62), { shape = CYL, collide = true })
	part(m, "Leaves", V(11, 9, 11), CF(pos + V(0, 10.5, 0)), color, { ball = true, shadow = true })
	part(m, "Leaves2", V(8, 7, 8), CF(pos + V(1, 14.6, 0.5)), color:Lerp(WHITE, 0.22), { ball = true })
	part(m, "Leaves3", V(4.5, 4, 4.5), CF(pos + V(0.4, 18, 0.2)), color:Lerp(WHITE, 0.42), { ball = true })
	m.Parent = parent
end

local function lamp(parent, pos, color)
	local m = Instance.new("Model")
	m.Name = "Lamp"
	part(m, "Post", V(11, 0.7, 0.7), CF(pos + V(0, 5.5, 0)) * UP, WHITE, { shape = CYL, collide = true })
	part(m, "Foot", V(1.4, 2, 2), CF(pos + V(0, 0.7, 0)) * UP, color, { shape = CYL })
	part(m, "Collar", V(0.7, 2, 2), CF(pos + V(0, 10.4, 0)) * UP, color, { shape = CYL })
	part(m, "Bulb", V(2.2, 2.2, 2.2), CF(pos + V(0, 11.6, 0)), color, { ball = true, mat = Mat.Neon })
	m.Parent = parent
end

-- a bed of three flowers
local function flowers(parent, pos, i)
	local m = Instance.new("Model")
	m.Name = "Flowers"
	part(m, "Bush", V(4.5, 1.8, 3.6), CF(pos + V(0, 0.5, 0)), rgb(40, 190, 84), { ball = true })
	for k = 0, 2 do
		part(m, "Flower" .. k, V(1.3, 1.3, 1.3), CF(pos + V(math.cos(k * 2.1 + i) * 1.3, 1.5 + k * 0.2, math.sin(k * 2.1 + i) * 1)), candy(i + k), { ball = true })
	end
	m.Parent = parent
end

-- colourful flags hanging between two points
local function bunting(parent, a, b)
	local n = 11
	for k = 1, n do
		local t = k / (n + 1)
		local pos = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * 2.2, 0)
		local flat = V(b.X - a.X, 0, b.Z - a.Z).Unit
		if (pos - V(0, 10, -115)).Magnitude < 12 then continue end -- keeps the portal clear
		part(parent, "Flag", V(2.4, 2.4, 0.2), CFrame.lookAt(pos, pos + flat:Cross(V(0, 1, 0))) * ANG(0, 0, rad(45)), candy(k))
	end
end

local function balloon(parent, pos, i)
	local m = MB.Balloon(candy(i), candy(i + 2), i % 3)
	m:PivotTo(CFrame.lookAt(pos, V(0, pos.Y, 0)))
	m:AddTag("Decor") -- floats on the client (ClientAnimatorLOD)
	m.Parent = parent
end

local function poke(m) -- easter egg: the client animates the model when it is tapped
	local d = Instance.new("ClickDetector")
	d.MaxActivationDistance = 60
	d:AddTag("Poke")
	d.Parent = m
	for _, o in m:GetChildren() do if o:IsA("BasePart") then o.CanQuery = true end end -- taps only land on queryable parts
end

local function put(m, parent, cf)
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local function mushroom(parent, pos, color, k)
	local m = Instance.new("Model")
	m.Name = "Mushroom"
	part(m, "Stalk", V(2.4, 1.3, 1.3) * k, CF(pos + V(0, 1.1 * k, 0)) * UP, rgb(255, 240, 214), { shape = CYL })
	part(m, "Cap", V(4, 2.6, 4) * k, CF(pos + V(0, 2.5 * k, 0)), color, { ball = true })
	for a = 0, 2 do part(m, "Spot", V(0.9, 0.5, 0.9) * k, CF(pos + V(math.cos(a * 2.1) * 1.1 * k, 3.4 * k, math.sin(a * 2.1) * 1.1 * k)), WHITE, { ball = true }) end
	m.Parent = parent
end

local function bench(parent, cf, color)
	local m = Instance.new("Model")
	m.Name = "Bench"
	part(m, "Seat", V(9, 0.7, 2.8), cf * CF(0, 1.8, 0), color, { collide = true, shadow = true })
	part(m, "Back", V(9, 2.4, 0.6), cf * CF(0, 3.6, 1.3), color)
	for _, x in { -3.6, 3.6 } do part(m, "Leg", V(0.8, 1.6, 2.4), cf * CF(x, 0.8, 0), WHITE) end
	m.Parent = parent
end

-- the secret shop on top of the biggest balloon; only players who found every hidden pigeon get a portal to it
local function skyShop(map)
	local f = folder(map, "SkyShop")
	local deck = CFrame.lookAt(V(0, 139, -215), V(0, 139, 0)) -- top of the floor
	local big = MB.Balloon(rgb(110, 60, 240), rgb(255, 92, 170), 1)
	big.Crown:Destroy()
	big.CrownBall:Destroy()
	big:ScaleTo(2.4)
	put(big, f, deck * CF(0, -37, 0))
	part(f, "Deck", V(2, 54, 54), deck * CF(0, -1, 0) * UP, rgb(255, 206, 60), { shape = CYL, collide = true })
	part(f, "DeckRim", V(1.6, 57, 57), deck * CF(0, -1.35, 0) * UP, WHITE, { shape = CYL, collide = true })
	part(f, "Carpet", V(2, 40, 40), deck * CF(0, -0.9, 0) * UP, rgb(146, 84, 255), { shape = CYL, collide = true })
	part(f, "CarpetIn", V(2, 34, 34), deck * CF(0, -0.82, 0) * UP, rgb(196, 140, 255), { shape = CYL, collide = true })
	for k = 0, 15 do
		local a = ANG(0, rad(22.5 * k), 0)
		part(f, "Rail", V(1.2, 5, 1.2), deck * a * CF(0, 2.5, -26), WHITE, { collide = true })
		part(f, "RailBall", V(2, 2, 2), deck * a * CF(0, 5.4, -26), candy(k + 1), { ball = true })
		part(f, "RailBar", V(10.4, 0.8, 0.8), deck * ANG(0, rad(22.5 * k + 11.25), 0) * CF(0, 3.8, -25.5), candy(k + 2), { collide = true })
	end
	local stall = deck * CF(0, 0, 13)
	local counter = part(f, "Counter", V(18, 4, 4), stall * CF(0, 2, 0), rgb(50, 170, 255), { collide = true })
	part(f, "CounterTop", V(19, 0.7, 5), stall * CF(0, 4.3, 0), rgb(255, 206, 40), { collide = true })
	for _, x in { -9, 9 } do part(f, "Pole", V(1, 14, 1), stall * CF(x, 7, 3), WHITE, { collide = true }) end
	for k = -2, 2 do
		part(f, "Awning", V(4, 0.8, 9), stall * CF(k * 4, 14, 0.5) * ANG(rad(-12), 0, 0), if k % 2 == 0 then rgb(255, 92, 170) else WHITE)
		part(f, "Fringe", V(0.7, 4, 4), stall * CF(k * 4, 12.4, -4) * ANG(0, rad(90), 0), if k % 2 == 0 then rgb(255, 92, 170) else WHITE, { shape = CYL })
	end
	local keeper = MB.PigeonBase("wizard")
	keeper:ScaleTo(1.7)
	put(keeper, f, stall * CF(0, 3, 4.4)).Name = "Shopkeeper"
	part(f, "Stool", V(3, 7, 7), stall * CF(0, 1.5, 4.8) * UP, rgb(255, 206, 60), { shape = CYL, collide = true })
	for k, x in { -6.5, 6.5 } do -- presents on the counter
		local g = stall * CF(x, 6, 0) * ANG(0, rad(k * 20), 0)
		part(f, "Gift", V(2.8, 2.6, 2.8), g, candy(k), {})
		part(f, "Ribbon", V(0.6, 2.7, 2.9), g, WHITE)
		part(f, "Bow", V(1.8, 1, 1), g * CF(0, 1.6, 0), rgb(255, 214, 40), { ball = true })
	end
	label(counter, "SECRET SHOP", rgb(255, 236, 90), Vector2.new(24, 5), V(0, 18, 0))
	prompt(counter, "Psst... look", "Secret Shop", "Secret").MaxActivationDistance = 16
	local back = MB.SecretPortal()
	back.Name = "SkyPortal"
	back.Swirl.Color, back.Swirl.Material = rgb(80, 230, 255), Mat.Neon
	for _, o in back:GetChildren() do if o.Name == "Star" then o.Transparency = 0 end end
	put(back, f, deck * CF(0, 0, -19) * ANG(0, rad(180), 0))
	local p = prompt(back.PrimaryPart, "Fly back", "Plaza")
	p.Name = "PortalPrompt"
	p:AddTag("PortalPrompt")
	part(f, "Arrive", V(4, 0.2, 4), deck * CF(0, 0.1, 1) * ANG(0, rad(180), 0), WHITE, { tr = 1 })
	return f
end

-- hidden pigeons: the server checks the distance, the client hides the ones a player already has
local function hidePigeon(parent, i, cf, species)
	local m = MB.PigeonBase(species)
	m.Name = "Hidden_" .. i
	m:SetAttribute("Hidden", i)
	local p = prompt(m.Body, "Found you!", "???")
	p.MaxActivationDistance = 9
	p:SetAttribute("Hidden", i)
	p:AddTag("HiddenPrompt")
	MB.emitter(m.Body, rgb(255, 230, 90), 5, 0.5)
	m:AddTag("Pigeon")
	put(m, parent, cf)
end

local function cloud(parent, pos, k)
	for j = -1, 1 do
		part(parent, "Cloud", V(44, 22, 30) * (if j == 0 then k else k * 0.7), CF(pos + V(j * 22 * k, j == 0 and 3 or 0, j * 5)), WHITE, { ball = true })
	end
end

local function buildPlot(parent, index, cf, d)
	local m = Instance.new("Model")
	m.Name = "Plot_" .. index
	local base = part(m, "Base", V(PLOT, 1, PLOT), cf * CF(0, 0.5, 0), d.ground, { collide = true })
	m.PrimaryPart = base
	local h = PLOT / 2
	for i, s in { { V(PLOT, 1.6, 1), CF(0, 1.4, h - 0.5) }, { V(1, 1.6, PLOT), CF(h - 0.5, 1.4, 0) }, { V(1, 1.6, PLOT), CF(0.5 - h, 1.4, 0) } } do
		part(m, "Fence" .. i, s[1], cf * s[2], WHITE, { collide = true })
	end
	for _, x in { -h + 0.5, h - 0.5 } do
		for _, z in { -h + 0.5, h - 0.5 } do
			part(m, "Corner", V(2, 4, 2), cf * CF(x, 2.6, z), d.accent, { collide = true })
			part(m, "CornerBall", V(2.6, 2.6, 2.6), cf * CF(x, 5.4, z), rgb(255, 214, 40), { ball = true })
		end
	end
	-- 12 pigeon perches, 3 rows x 4; the front of the plot is -Z
	for i = 1, Config.HARD_SLOT_LIMIT do
		local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
		local s = part(m, "Slot_" .. i, V(0.6, 7, 7), cf * CF(-14.4 + col * 9.6, 1.2, -1 + row * 8.6) * UP, rgb(196, 190, 226), { shape = CYL, collide = true })
		s:SetAttribute("Slot", i)
	end
	local pad = part(m, "LootPad", V(0.5, 10, 10), cf * CF(0, 1.1, -14) * UP, rgb(255, 206, 20), { shape = CYL, touch = true })
	part(m, "LootRing", V(0.4, 11.6, 11.6), cf * CF(0, 1.05, -14) * UP, WHITE, { shape = CYL })
	local pile = part(m, "LootPile", V(5, 3, 5), cf * CF(0, 1.8, -14), rgb(255, 160, 50), { ball = true })
	label(pile, "0", rgb(255, 235, 150), Vector2.new(12, 3), V(0, 4, 0), "LootLabel")
	local steal = prompt(pile, "Steal 20%", "Crumb Pile", nil, Config.stealTime(0))
	steal.Name = "StealPrompt"
	steal.MaxActivationDistance = 11
	steal.Enabled = false
	steal:AddTag("StealPrompt")
	local dome = part(m, "ShieldDome", V(PLOT + 8, 34, PLOT + 8), cf * CF(0, 4, 0), rgb(90, 200, 255), { ball = true, mat = Mat.ForceField, tr = 1 })
	dome.CastShadow = false
	local sign = part(m, "Sign", V(12, 3.5, 0.6), cf * CF(-14, 5, 1 - h), d.accent, { shadow = true })
	part(m, "SignPost", V(0.7, 5, 0.7), cf * CF(-14, 2.5, 1.4 - h), WHITE, { collide = true })
	label(sign, "Plot " .. index, rgb(255, 255, 255), Vector2.new(14, 3.4), V(0, 4, 0), "OwnerLabel")
	part(m, "SpawnPoint", V(4, 0.2, 4), cf * CF(4, 1.1, -21), rgb(255, 255, 255), { tr = 1 })
	folder(m, "Pigeons")
	m.Parent = parent
	return m
end

local function leaderboard(parent, name, title, cf, color)
	local m = Instance.new("Model")
	m.Name = name
	local b = part(m, "Board", V(13, 15, 1), cf * CF(0, 9.5, 0), rgb(84, 52, 190), { collide = true, shadow = true })
	part(m, "Frame", V(14, 16, 0.7), cf * CF(0, 9.5, 0.3), color)
	part(m, "LegL", V(1, 3, 1), cf * CF(-5, 1.5, 0), color, { collide = true })
	part(m, "LegR", V(1, 3, 1), cf * CF(5, 1.5, 0), color, { collide = true })
	local g = Instance.new("SurfaceGui")
	g.Name = "Gui"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.MaxDistance = 160
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = UDim2.fromScale(1, 0.13)
	t.BackgroundTransparency = 1
	t.Text = title
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = color
	t.Parent = g
	for i = 1, 10 do
		local r = Instance.new("TextLabel")
		r.Name = "Row" .. i
		r.Size = UDim2.fromScale(0.92, 0.078)
		r.Position = UDim2.fromScale(0.04, 0.14 + (i - 1) * 0.085)
		r.BackgroundTransparency = 1
		r.Text = i .. ". ..."
		r.TextScaled = true
		r.TextXAlignment = Enum.TextXAlignment.Left
		r.Font = Enum.Font.GothamBold
		r.TextColor3 = i <= 3 and rgb(255, 214, 90) or rgb(230, 234, 245)
		r.Parent = g
	end
	g.Parent = b
	m.PrimaryPart = b
	m.Parent = parent
end

local function launchPad(parent, pos, target)
	local m = MB.LaunchPad()
	local flat = V(target.X, pos.Y, target.Z)
	m:PivotTo(CFrame.lookAt(pos, flat))
	local pad = m.PrimaryPart -- the part carries the tag, so the client hooks it whenever it streams in
	pad.CanTouch = true
	pad:SetAttribute("Target", target)
	pad:AddTag("LaunchPad")
	m.Parent = parent
end

function M.applyWorldSettings()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2
	Lighting.ExposureCompensation = 0
	Lighting.Ambient = rgb(120, 110, 150)
	Lighting.OutdoorAmbient = rgb(146, 146, 184)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	local function fx(class)
		local o = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
		o.Parent = Lighting
		return o
	end
	local a = fx("Atmosphere")
	a.Density, a.Offset, a.Haze, a.Glare, a.Color, a.Decay = 0.22, 0, 0, 0, rgb(150, 214, 255), rgb(120, 190, 255)
	local c = fx("ColorCorrectionEffect")
	c.Saturation, c.Contrast, c.Brightness, c.TintColor = 0.22, 0.08, 0.02, rgb(255, 253, 248)
	local b = fx("BloomEffect")
	b.Intensity, b.Size, b.Threshold = 0.35, 24, 1.6
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if blur then blur.Enabled = false end -- keeps far colours crisp, and is cheaper on phones
end

function M.build()
	local old = workspace:FindFirstChild("PigeonCrewMap")
	if old then old:Destroy() end
	local map = Instance.new("Folder")
	map.Name = "PigeonCrewMap"
	map:SetAttribute("Version", Config.VERSION)
	local plaza, plots, districts = folder(map, "Plaza"), folder(map, "Plots"), folder(map, "Districts")
	folder(map, "Dynamic") -- croissants, boss

	part(map, "Ground", V(1100, 4, 1100), CF(0, -2.6, 0), rgb(84, 200, 72), { collide = true })
	part(plaza, "Border", V(1, 290, 290), CF(0, -0.56, 0) * UP, rgb(255, 92, 138), { shape = CYL, collide = true })
	part(plaza, "Floor", V(1, 280, 280), CF(0, -0.5, 0) * UP, rgb(255, 222, 160), { shape = CYL, collide = true })
	for i = 0, 19 do -- sun rays around the pizza
		part(plaza, "Ray", V(13, 0.2, 88), CF(0, -0.02, 0) * ANG(0, rad(18 * i + 9), 0) * CF(0, 0, -91), candy(i + 1):Lerp(WHITE, 0.25))
	end
	-- the boss arena is a giant pizza
	part(plaza, "Ring", V(1, 100, 100), CF(0, -0.3, 0) * UP, rgb(236, 150, 60), { shape = CYL, collide = true })
	part(plaza, "Sauce", V(1, 90, 90), CF(0, -0.24, 0) * UP, rgb(240, 62, 44), { shape = CYL, collide = true })
	part(plaza, "BossArena", V(1, 85, 85), CF(0, -0.18, 0) * UP, rgb(255, 212, 64), { shape = CYL, collide = true })
	for i = 1, 14 do
		local r = if i <= 9 then 33 else 15
		local t = if i <= 9 then rad(40 * i) else rad(72 * i + 20)
		part(plaza, "Pepperoni", V(0.2, 10, 10), CF(math.sin(t) * r, 0.34, math.cos(t) * r) * UP, rgb(226, 56, 50), { shape = CYL })
		t += rad(20)
		part(plaza, "Basil", V(5, 0.2, 2.4), CF(math.sin(t) * (r - 6), 0.4, math.cos(t) * (r - 6)) * ANG(0, i, 0), rgb(40, 180, 70), { ball = true })
	end

	-- stations sit between the roads, facing the centre
	local function station(i, dist)
		local a = rad(72 * i + 36)
		local pos = V(math.sin(a) * dist, 0, math.cos(a) * dist)
		return CFrame.lookAt(pos, V(0, 0, 0))
	end

	local shop = folder(plaza, "BoxShop")
	local scf = station(0, 88)
	part(shop, "Stage", V(44, 1, 14), scf * CF(0, 0.5, 0), rgb(255, 72, 104), { collide = true })
	for k = -5, 5 do
		part(shop, "Awning", V(4.2, 1, 12), scf * CF(k * 4.2, 15, 2) * ANG(rad(10), 0, 0), if k % 2 == 0 then rgb(255, 72, 104) else WHITE, { shadow = true })
		part(shop, "Fringe", V(0.8, 4.2, 4.2), scf * CF(k * 4.2, 13.8, -3.8) * ANG(0, rad(90), 0), if k % 2 == 0 then rgb(255, 72, 104) else WHITE, { shape = CYL })
	end
	for _, x in { -22, 22 } do part(shop, "Post", V(1, 15, 1), scf * CF(x, 7.5, 5), WHITE, { collide = true }) end
	label(part(shop, "Title", V(1, 1, 1), scf * CF(0, 22, 0), rgb(0, 0, 0), { tr = 1 }), "MYSTERY PIZZA BOXES", rgb(255, 220, 90), Vector2.new(32, 4))
	for i, tier in Config.BoxOrder do
		local b = MB.MysteryPizzaBox(tier)
		b:PivotTo(scf * CF(-28 + i * 14, 2.2, 0))
		part(b, "Stand", V(7, 1.4, 7), scf * CF(-28 + i * 14, 1.6, 0), candy(i + 2), { collide = true })
		label(b.PrimaryPart, Config.Boxes[tier].name, rgb(255, 255, 255), Vector2.new(12, 2.6), V(0, 7, 0))
		prompt(b.PrimaryPart, "Open shop", Config.Boxes[tier].name, "Boxes")
		b.Parent = shop
	end

	local function place(m, i, dist, title, action, panel, height)
		m:PivotTo(station(i, dist))
		part(plaza, "Platform", V(0.6, 32, 32), station(i, dist) * CF(0, 0.1, 0) * UP, candy(i + 1), { shape = CYL, collide = true })
		part(plaza, "PlatformTop", V(0.6, 28, 28), station(i, dist) * CF(0, 0.2, 0) * UP, WHITE, { shape = CYL, collide = true })
		label(m.PrimaryPart, title, rgb(255, 220, 90), Vector2.new(24, 4), V(0, height, 0))
		prompt(m.PrimaryPart, action, title, panel).MaxActivationDistance = 18
		if m:GetAttribute("Poke") then poke(m) end
		m.Parent = plaza
	end
	place(MB.MegaToaster(), 1, 88, "MEGA TOASTER", "Toast a pigeon", "Toaster", 17)
	place(MB.BirdBath(), 2, 88, "BIRD BATH", "Wash pigeons", "Bath", 14)
	place(MB.UpgradeStation(), 3, 88, "UPGRADE STATION", "Upgrade", "Upgrades", 25)
	leaderboard(plaza, "BoardRebirths", "TOP REBIRTHS", station(4, 92) * CF(-9, 0, 0), rgb(255, 190, 60))
	leaderboard(plaza, "BoardEarned", "TOP CRUMBS EARNED", station(4, 92) * CF(9, 0, 0), rgb(90, 220, 150))

	label(part(plaza, "PlazaTitle", V(1, 1, 1), CF(0, 30, 0), rgb(0, 0, 0), { tr = 1 }), "GRAND PIGEON PLAZA", rgb(255, 236, 190), Vector2.new(46, 6)).MaxDistance = 450

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "PlazaSpawn"
	spawnLoc.Size = V(14, 0.4, 14)
	spawnLoc.CFrame = CF(0, 0.2, 56)
	spawnLoc.Anchored = true
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Duration = 0
	for _, dcl in spawnLoc:GetChildren() do dcl:Destroy() end
	spawnLoc.Parent = plaza

	for i = 0, 19 do
		if i % 4 ~= 0 then
			local a = rad(18 * i)
			local pos = V(math.sin(a), 0, math.cos(a))
			if i == 10 then continue end -- the secret portal stands here
			if i % 2 == 0 then tree(plaza, pos * 128, CANDY[(i // 2) % 3 + 1]) else lamp(plaza, pos * 120, candy(i)) end
		end
	end

	for i = 1, 19, 2 do
		local a, b = rad(18 * i), rad(18 * (i + 2))
		bunting(plaza, V(math.sin(a) * 120, 11, math.cos(a) * 120), V(math.sin(b) * 120, 11, math.cos(b) * 120))
	end
	for i = 0, 39 do
		if i % 8 ~= 0 and i ~= 20 then -- not on the roads or at the portal
			local a = rad(9 * i)
			flowers(plaza, V(math.sin(a) * 136, 0, math.cos(a) * 136), i)
		end
	end
	local town = folder(map, "Town")
	for g = 0, 4 do
		for k = -1, 2 do
			local a = rad(72 * g + 36 + (k - 0.5) * 10)
			local pos = V(math.sin(a) * 166, -0.6, math.cos(a) * 166)
			local n = g * 4 + k + 2
			put(MB.House(n % 3, candy(n), candy(n + 2)), town, CFrame.lookAt(pos, V(0, -0.6, 0)))
			local side = CFrame.lookAt(pos, V(0, -0.6, 0))
			mushroom(town, (side * CF(13.6, 0, -6)).Position, candy(n + 1), 0.8 + n % 3 * 0.25)
		end
		local a = rad(72 * g + 36)
		if g ~= 2 then balloon(town, V(math.sin(a) * 215, 74 + g % 2 * 22, math.cos(a) * 215), g + 1) end
		for k, o in { { -0.42, 205, 104 }, { 0.42, 285, 88 } } do -- two more, farther and higher
			balloon(town, V(math.sin(a + o[1]) * o[2], o[3] + g * 5, math.cos(a + o[1]) * o[2]), g * 2 + k + 6)
		end
		for k = -1, 1, 2 do
			local b = a + k * 0.2
			put(MB.Pinwheel(candy(g + 1), WHITE), town, CFrame.lookAt(V(math.sin(b) * 147, -0.6, math.cos(b) * 147), V(0, -0.6, 0)))
			put(MB.Butterfly(candy(g + k + 3)), town, CF(math.sin(b) * 138, 0, math.cos(b) * 138))
			bench(plaza, CFrame.lookAt(V(math.sin(b) * 112, 0, math.cos(b) * 112), V(0, 0, 0)), candy(g + 4))
		end
		for k = 0, 1 do
			local c = a + k * 0.62
			cloud(town, V(math.sin(c) * (300 + k * 60), 125 + (g * 2 + k) % 3 * 14, math.cos(c) * (300 + k * 60)), 1 + (g + k) % 3 * 0.25)
			part(town, "Hill", V(190, 90, 150), CF(math.sin(c) * 440, -8, math.cos(c) * 440), if k == 0 then rgb(70, 206, 96) else rgb(130, 236, 92), { ball = true })
		end
	end

	local frames = {}
	local n = 0
	for di, d in DISTRICTS do
		local a = rad(72 * (di - 1))
		local dir = V(math.sin(a), 0, math.cos(a))
		local cf = CFrame.lookAt(dir * M.DISTRICT_RADIUS, V(0, 0, 0)) -- -Z points at the plaza
		frames[di] = cf
		local f = folder(districts, "District_" .. di)
		f:SetAttribute("DisplayName", d.name)
		part(f, "Street", V(290, 1, 30), cf * CF(0, -0.45, 0), ROAD, { collide = true })
		part(f, "Road", V(30, 1, 110), cf * CF(0, -0.47, -62), ROAD, { collide = true })
		for k = -6, 6 do if k ~= 0 then part(f, "Dash", V(9, 0.2, 1.4), cf * CF(k * 21, 0.02, 0), WHITE) end end
		for k = 0, 3 do part(f, "Dash", V(1.4, 0.2, 9), cf * CF(0, 0.02, -28 - k * 19), WHITE) end
		for k = -2, 2 do part(f, "Crossing", V(3, 0.2, 8), cf * CF(k * 5.6, 0.12, -111), WHITE) end
		-- gate
		for _, x in { -17, 17 } do
			for y = 0, 4 do part(f, "GatePost", V(3, 4, 3), cf * CF(x, 2 + y * 4, -70), if y % 2 == 0 then d.accent else WHITE, { collide = true, shadow = true }) end
		end
		local statue = MB.PigeonBase(d.pigeon)
		statue.Name = "GatePigeon"
		statue:ScaleTo(2.6)
		statue:PivotTo(cf * CF(0, 23, -70))
		statue.Parent = f
		local arch = part(f, "GateArch", V(40, 4, 3), cf * CF(0, 21, -70), d.accent, { shadow = true })
		label(arch, string.upper(d.name), rgb(255, 255, 255), Vector2.new(34, 6), V(0, -5.5, -2)).MaxDistance = 400
		for _, x in { -110, -60, 60, 110 } do
			n += 1
			buildPlot(plots, n, cf * CF(x, 0, -37) * ANG(0, rad(180), 0), d)
		end
		for _, x in { -125, -75, -25, 25, 75, 125 } do
			n += 1
			buildPlot(plots, n, cf * CF(x, 0, 37), d)
		end
		for _, x in { -135, -35, 35, 135 } do lamp(f, (cf * CF(x, 0, -14)).Position, d.accent:Lerp(rgb(255, 255, 255), 0.25)) end
		for k = -2, 2 do
			local pos = (cf * CF(k * 60, 0, 74)).Position
			tree(f, V(pos.X, -0.6, pos.Z), if k % 2 == 0 then d.accent:Lerp(WHITE, 0.15) else candy(di + k + 2))
		end
		-- pads: plaza edge -> district street, and back (offset so they do not block the road)
		local side = cf.RightVector * 10
		launchPad(f, dir * 108 + side, dir * 246 + side)
		launchPad(f, (cf * CF(-10, 0.05, -4)).Position, dir * 104 - side)
		task.wait()
	end

	skyShop(map)
	local portal = put(MB.SecretPortal(), plaza, CFrame.lookAt(V(0, 0, -119), V(0, 0, 0)))
	portal:AddTag("SecretPortal")
	label(portal.PrimaryPart, "? ? ?", rgb(255, 236, 90), Vector2.new(20, 4), V(0, 18, 0), "PortalLabel")
	local p = prompt(portal.PrimaryPart, "Enter", "Mysterious portal")
	p.Name = "PortalPrompt"
	p:AddTag("PortalPrompt")

	local secrets = folder(map, "Secrets")
	local function around(deg, r) return CFrame.lookAt(V(math.sin(rad(deg)) * r, -0.6, math.cos(rad(deg)) * r), V(0, -0.6, 0)) end
	for i, h in {
		{ scf * CF(13, 0, 12), "street" }, -- behind the pizza box shop
		{ station(1, 88) * CF(4, 0, 19), "dusty" }, -- behind the Mega Toaster
		{ around(252, 181), "mint" }, -- in the back yards of the town houses
		{ frames[4] * CF(-92, -0.6, 64), "cool" }, -- behind the Harbor Docks plots
		{ frames[3] * CF(124, -0.6, 81), "berry" }, -- behind the last tree of Neon Alley
		{ frames[1] * CF(151, -0.6, -10), "cap" }, -- where the Old Town street ends
		{ around(324, 345), "royal" }, -- at the foot of the far hill
	} do
		hidePigeon(secrets, i, h[1], h[2])
	end
	assert(#secrets:GetChildren() == Config.SECRET_PIGEONS)

	map.Parent = workspace
	M.applyWorldSettings()
	return map
end

return M
