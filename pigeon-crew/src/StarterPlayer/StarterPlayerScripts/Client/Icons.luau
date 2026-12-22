-- Icons: small candy 3D icons drawn by ViewportFrames, so the UI matches the world and needs no uploaded images.
-- Every icon is built from primitive parts in a box of about 10 x 10 studs around the origin and faces -Z.
local MB = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ModelBuilder"))

local I = {}
local rgb = Color3.fromRGB
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local FACE = ANG(0, rad(90), 0) -- cylinder seen from its round side
local UP = ANG(0, 0, rad(90))

local WHITE, GOLD, AMBER = rgb(255, 255, 255), rgb(255, 208, 40), rgb(255, 160, 20)
local PINK, RED, GREEN, BLUE, PURPLE = rgb(255, 92, 160), rgb(255, 70, 96), rgb(64, 214, 96), rgb(48, 170, 255), rgb(160, 96, 255)
local CRUST, CREAM, INK = rgb(222, 140, 62), rgb(255, 230, 168), rgb(52, 34, 96)

local function box(m, size, cf, color) return MB.part(m, "P", size, cf, color) end
local function ball(m, size, cf, color) return MB.part(m, "P", size, cf, color, { ball = true }) end
local function disc(m, d, thick, cf, color) return MB.part(m, "P", V(thick, d, d), cf * FACE, color, { shape = Enum.PartType.Cylinder }) end
local function tube(m, length, d, cf, color) return MB.part(m, "P", V(length, d, d), cf, color, { shape = Enum.PartType.Cylinder }) end
local function wedge(m, size, cf, color) return MB.part(m, "P", size, cf, color, { shape = Enum.PartType.Wedge }) end
-- flat triangle pointing up, seen from the front
local function tri(m, w, h, thick, cf, color)
	for _, x in { -1, 1 } do wedge(m, V(thick, h, w / 2), cf * CF(x * w / 4, 0, 0) * ANG(0, rad(-90 * x), 0), color) end
end
local function star(m, r, cf, color)
	for k = 0, 4 do tri(m, r * 1.15, r * 1.1, 1.6, cf * ANG(0, 0, rad(72 * k)) * CF(0, r * 0.55, 0), color) end
	disc(m, r * 1.05, 1.6, cf, color)
end
local function bolt(m, cf, k, color)
	tri(m, 3.4 * k, 6 * k, 1.4 * k, cf * CF(0.5 * k, 2 * k, 0) * ANG(0, 0, rad(-14)), color)
	tri(m, 3.4 * k, 6 * k, 1.4 * k, cf * CF(-0.5 * k, -2 * k, 0) * ANG(0, 0, rad(166)), color)
end
local function loaf(m, cf, k)
	ball(m, V(9, 5.6, 4.6) * k, cf, CRUST)
	for x = -1, 1 do ball(m, V(1, 3.6, 1) * k, cf * CF(x * 2.2 * k, 0.5 * k, -2 * k) * ANG(0, 0, rad(-24)), CREAM) end
end
local function shield(m, cf, k, color)
	for i, c in { WHITE, color } do
		local s, z = k * (if i == 1 then 1 else 0.78), (i - 1) * -0.5 * k
		box(m, V(8, 5, 1.6) * s, cf * CF(0, 1.6 * s, z), c)
		tri(m, 8 * s, 5 * s, 1.6 * s, cf * CF(0, -3.35 * s, z) * ANG(0, 0, rad(180)), c)
		for _, x in { -2, 2 } do disc(m, 4 * s, 1.6 * s, cf * CF(x * s, 3.9 * s, z), c) end
	end
end
local function crate(m, cf, k, color)
	box(m, V(8, 6, 7) * k, cf, color)
	box(m, V(8.8, 1.8, 7.8) * k, cf * CF(0, 3.4 * k, 0), color:Lerp(WHITE, 0.25))
	box(m, V(1.8, 7.9, 8) * k, cf * CF(0, 0.5 * k, 0), WHITE)
end
local function arrow(m, cf, k, color) -- curved arrow: three quarters of a ring with a head
	for a = 0, 250, 25 do ball(m, V(2.2, 2.2, 2) * k, cf * ANG(0, 0, rad(a)) * CF(0, 3.6 * k, 0), color) end
	tri(m, 5 * k, 3.6 * k, 1.8 * k, cf * CF(1.2 * k, 3.6 * k, 0) * ANG(0, 0, rad(-90)), color)
end
local function pigeon(m, cf, k, color)
	ball(m, V(8.4, 8.4, 6) * k, cf, color)
	ball(m, V(6, 3.2, 3) * k, cf * CF(0, -2.6 * k, -1.9 * k), color:Lerp(WHITE, 0.55))
	for _, x in { -1, 1 } do
		ball(m, V(2.7, 3, 1.2) * k, cf * CF(x * 1.9 * k, 0.8 * k, -2.6 * k), WHITE)
		ball(m, V(1.4, 1.8, 0.8) * k, cf * CF(x * 1.6 * k, 0.8 * k, -3.2 * k), INK)
		ball(m, V(1.5, 0.9, 0.6) * k, cf * CF(x * 3 * k, -1.2 * k, -2.5 * k), rgb(255, 150, 190))
	end
	ball(m, V(2, 1.5, 2.4) * k, cf * CF(0, -0.8 * k, -3.6 * k), AMBER)
	for x = -1, 1 do ball(m, V(1, 2.6, 1) * k, cf * CF(x * 0.8 * k, 4.6 * k, 0) * ANG(0, 0, rad(-24 * x)), color) end
end
local function clover(m, cf, k)
	for a = 45, 315, 90 do ball(m, V(4.2, 4.2, 1.8) * k, cf * ANG(0, 0, rad(a)) * CF(0, 2.7 * k, 0), GREEN) end
	ball(m, V(1.8, 1.8, 2) * k, cf, rgb(150, 245, 150))
	tube(m, 4.4 * k, 1 * k, cf * CF(1.4 * k, -4 * k, 0.4 * k) * ANG(0, 0, rad(112)), rgb(40, 170, 80))
end
local function baguette(m, cf, k, color, cut)
	ball(m, V(12, 3.4, 3) * k, cf, color)
	for x = -2, 2 do ball(m, V(0.9, 2.6, 0.8) * k, cf * CF(x * 1.9 * k, 0, -1.3 * k) * ANG(0, 0, rad(-28)), cut) end
end
local function bag(m, color, strap)
	box(m, V(8.6, 7.6, 4.4), CF(0, -1.2, 0), color)
	box(m, V(9.2, 1.6, 5), CF(0, 2.2, 0), strap)
	for _, x in { -2, 2 } do tube(m, 3, 0.9, CF(x, 3.8, 0) * UP, WHITE) end
	tube(m, 4.9, 0.9, CF(0, 5.2, 0), WHITE)
end
local function coins(m, cf, k)
	for i = 0, 2 do tube(m, 1.1 * k, 4.4 * k, cf * CF((i % 2) * 0.4 * k, i * 1.2 * k, 0) * UP, if i % 2 == 0 then GOLD else AMBER) end
end

local B = {}
function B.Shop(m)
	bag(m, PINK, rgb(255, 150, 200))
	star(m, 2.7, CF(0, -1.2, -2.8), GOLD)
	coins(m, CF(4.4, -4.4, -2.4), 0.75)
end
function B.Pigeons(m) pigeon(m, CF(), 1.12, rgb(96, 164, 255)) end
function B.Rebirth(m)
	arrow(m, CF(), 1.1, rgb(255, 255, 255))
	star(m, 2.1, CF(0, 0, -0.6), GOLD)
end
function B.Skins(m)
	ball(m, V(10.6, 9, 1.8), CF(), rgb(255, 222, 170))
	ball(m, V(2.2, 2.2, 2), CF(2.4, -2.2, -0.3), rgb(150, 100, 60))
	for i, c in { RED, GOLD, GREEN, BLUE, PURPLE } do
		local a = rad(55 + i * 42)
		ball(m, V(2.3, 2.3, 1.6), CF(math.cos(a) * 3.4, math.sin(a) * 2.8, -0.9), c)
	end
end
function B.Codes(m)
	crate(m, CF(0, -1.4, 0) * ANG(0, rad(20), 0), 0.95, PURPLE)
	for _, x in { -1, 1 } do ball(m, V(3.8, 2.6, 1.8), CF(x * 1.8, 3.6, -0.6) * ANG(0, 0, rad(x * 24)), GOLD) end
	ball(m, V(1.5, 1.5, 2), CF(0, 3.2, -0.8), AMBER)
end
function B.Host(m)
	box(m, V(9, 2.6, 2.4), CF(0, -2.8, 0), GOLD)
	for x = -1, 1 do
		tri(m, 4, 6, 2, CF(x * 3, 1, 0), GOLD)
		ball(m, V(1.8, 1.8, 1.8), CF(x * 3, 4.4, 0), if x == 0 then RED else BLUE)
	end
	for x = -1, 1 do ball(m, V(1.5, 1.5, 1), CF(x * 2.8, -2.8, -1.3), if x == 0 then BLUE else RED) end
end
function B.Home(m)
	box(m, V(7.2, 5.4, 5), CF(0, -2, 0), CREAM)
	tri(m, 11, 5, 6.4, CF(0, 3, 0), RED)
	box(m, V(2.2, 3.4, 0.6), CF(0, -3, -2.7), rgb(150, 90, 50))
	for _, x in { -2.4, 2.4 } do box(m, V(1.5, 1.6, 0.6), CF(x, -1.4, -2.7), BLUE) end
end
function B.Plaza(m)
	disc(m, 10.4, 1.4, CF(), CRUST)
	disc(m, 8.6, 1.6, CF(0, 0, -0.2), rgb(255, 214, 70))
	for k = 0, 4 do
		local a = rad(72 * k + 20)
		disc(m, 2.1, 1.8, CF(math.cos(a) * 2.6, math.sin(a) * 2.6, -0.3), RED)
	end
	for k = 0, 4 do ball(m, V(1.2, 0.6, 0.6), CF(math.cos(k * 1.3) * 1.2, math.sin(k * 1.3) * 3.4, -1.1) * ANG(0, 0, k), GREEN) end
end
function B.Shield(m) shield(m, CF(0, 0, 0), 1.05, BLUE) star(m, 2, CF(0, 0.8, -1.5), GOLD) end
function B.Sprint(m)
	box(m, V(10, 1.3, 4), CF(0, -3, 0), WHITE)
	ball(m, V(6.4, 4.4, 3.8), CF(2, -1.4, 0), RED)
	box(m, V(4.6, 5, 3.6), CF(-2.6, 0, 0), RED)
	box(m, V(4.9, 1, 3.9), CF(-2.6, 2.7, 0), WHITE)
	for k = 0, 2 do box(m, V(0.5, 1.8, 4), CF(0.6 + k * 1.1, 0.3 - k * 0.35, 0) * ANG(0, 0, rad(30)), WHITE) end
	for k = 0, 2 do ball(m, V(4.2 - k * 0.8, 1.3, 1), CF(-4.6, 1.6 - k * 1.3, -1.9) * ANG(0, 0, rad(-18)), GOLD) end
end
function B.Crumbs(m) loaf(m, CF() * ANG(0, 0, rad(14)), 1.1) end
function B.Token(m)
	tri(m, 8.4, 9.4, 1.6, CF(0, -0.8, 0) * ANG(0, 0, rad(180)), rgb(255, 214, 70))
	tube(m, 9.6, 2.2, CF(0, 4.4, 0), CRUST)
	for _, p in { { -1.6, 2 }, { 1.5, 1 }, { 0, -1.8 } } do disc(m, 1.9, 2, CF(p[1], p[2], -0.1), RED) end
end
function B.Rain(m)
	for k = -3, 3 do
		local a, s = rad(k * 24), 4.4 - math.abs(k) * 0.8
		ball(m, V(2.7, s, s * 0.8), CF(math.sin(a) * 4.6, math.cos(a) * 4.6 - 2.6, 0) * ANG(0, 0, -a), if k % 2 == 0 then AMBER else rgb(255, 190, 80))
	end
end
function B.Boss(m)
	ball(m, V(6.6, 6.6, 5.4), CF(0, -2, 0), rgb(255, 206, 170))
	tube(m, 3, 6.4, CF(0, 1.8, 0) * UP, WHITE)
	for x = -1, 1 do ball(m, V(4.4, 4.2, 4.6), CF(x * 2.3, 4.2 + (if x == 0 then 0.8 else 0), 0), WHITE) end
	for _, x in { -1, 1 } do
		ball(m, V(1.1, 1.4, 0.8), CF(x * 1.4, -1.5, -2.6), INK)
		box(m, V(2.1, 0.6, 0.6), CF(x * 1.5, -0.3, -2.7) * ANG(0, 0, rad(x * 22)), INK)
		ball(m, V(2.8, 1.1, 1), CF(x * 1.2, -3.4, -2.6) * ANG(0, 0, rad(x * -14)), INK)
	end
	ball(m, V(1.4, 1.2, 1.2), CF(0, -2.4, -2.9), rgb(255, 150, 130))
end
B.BossBaker = B.Boss
function B.BossJelly(m)
	local c = rgb(214, 84, 220)
	ball(m, V(10, 8.4, 7), CF(0, -1.6, 0), c)
	ball(m, V(1.8, 2.4, 1), CF(-3, 1, -2.6) * ANG(0, 0, rad(-30)), WHITE)
	for _, x in { -1, 1 } do
		ball(m, V(1.8, 2.2, 1), CF(x * 1.9, -1.2, -3.4), WHITE)
		ball(m, V(1, 1.4, 0.8), CF(x * 1.7, -1.3, -3.8), INK)
	end
	ball(m, V(2, 1.2, 1), CF(0, -3.4, -3.2), INK)
	box(m, V(5.6, 1.6, 3), CF(0, 2.9, 0), GOLD)
	for x = -1, 1 do tri(m, 2.2, 2.6, 1.6, CF(x * 1.8, 4.8, 0), GOLD) end
end
function B.BossRobo(m)
	box(m, V(10, 7.4, 5), CF(0, -0.8, 0), rgb(196, 210, 232))
	box(m, V(8.2, 3.6, 0.6), CF(0, 0.2, -2.7), INK)
	for _, x in { -1, 1 } do box(m, V(2.4, 1.2, 0.6), CF(x * 2, 0.5, -3) * ANG(0, 0, rad(x * 18)), RED) end
	for k = -1, 1 do box(m, V(1, 0.8, 0.5), CF(k * 1.4, -1.1, -3), WHITE) end
	box(m, V(10.2, 1.4, 5.2), CF(0, -3.6, 0), BLUE)
	box(m, V(5, 3, 1.2), CF(0, 3.6, 0), CRUST)
	ball(m, V(5.6, 2, 1.3), CF(0, 5, 0), CRUST)
end
function B.BossGull(m)
	local navy = rgb(50, 64, 150)
	ball(m, V(8.4, 8, 6.4), CF(0, -1.4, 0), WHITE)
	ball(m, V(2.6, 2, 4), CF(0, -2.6, -4), AMBER)
	ball(m, V(2, 2.4, 1), CF(1.9, -0.6, -2.9), rgb(255, 236, 120))
	ball(m, V(1, 1.3, 0.8), CF(1.7, -0.6, -3.3), INK)
	ball(m, V(2.8, 2.8, 1), CF(-1.9, -0.6, -2.9), INK)
	ball(m, V(11, 2, 5), CF(0, 2, -0.6), navy)
	ball(m, V(7, 4.6, 4), CF(0, 3.6, 0), navy)
	ball(m, V(1.8, 1.8, 0.8), CF(0, 3.6, -2.1), WHITE)
end
function B.Luck(m) clover(m, CF(0, 0.6, 0), 1.1) end
function B.Dash(m)
	bolt(m, CF(0, 0, 0), 1.15, GOLD)
end
function B.Boxes(m) crate(m, CF(0, -0.6, 0) * ANG(0, rad(24), 0), 1.05, RED) end
function B.Toaster(m)
	box(m, V(10, 6.4, 5), CF(0, -1.4, 0), PINK)
	box(m, V(10.2, 1.4, 5.2), CF(0, -3.4, 0), WHITE)
	ball(m, V(5.4, 2.4, 1.2), CF(0, 4.2, 0), CRUST)
	box(m, V(4.8, 3.6, 1.2), CF(0, 2.6, 0), CREAM)
	for _, x in { -1, 1 } do
		ball(m, V(1.7, 2.1, 0.6), CF(x * 1.8, -0.6, -2.6), WHITE)
		ball(m, V(1, 1.3, 0.5), CF(x * 1.7, -0.6, -2.9), INK)
	end
end
function B.Bath(m)
	ball(m, V(7, 7, 6), CF(0, -1.4, 0), BLUE)
	tri(m, 5.4, 6, 3, CF(0, 3, 0), BLUE)
	ball(m, V(1.6, 2.4, 0.8), CF(-1.8, -0.6, -2.9) * ANG(0, 0, rad(20)), WHITE)
end
function B.Upgrades(m)
	for k = 0, 1 do
		tri(m, 8, 4.4, 2, CF(0, 3.2 - k * 4, -k * 0.2), if k == 0 then GREEN else rgb(150, 245, 130))
	end
	box(m, V(3.4, 3, 2), CF(0, -4, 0), rgb(150, 245, 130))
end
function B.Secret(m) bag(m, PURPLE, rgb(196, 150, 255)) pigeon(m, CF(0, -1.2, -2), 0.6, rgb(110, 220, 200)) end

-- passes
function B.AutoCollect(m) -- magnet
	for a = 0, 180, 15 do ball(m, V(3, 3, 2.6), CF(math.cos(rad(a)) * 3.4, math.sin(rad(a)) * 3.4 + 0.6, 0), RED) end
	for _, x in { -3.4, 3.4 } do
		tube(m, 3, 3, CF(x, -0.8, 0) * UP, RED)
		tube(m, 1.8, 3.1, CF(x, -3, 0) * UP, WHITE)
	end
	loaf(m, CF(0, -3.6, -1), 0.5)
end
function B.TurboHatch(m) crate(m, CF(0, -1, 0) * ANG(0, rad(20), 0), 0.95, BLUE) bolt(m, CF(1.4, 1, -5), 0.8, GOLD) end
function B.VIPJetDash(m)
	local t = ANG(0, 0, rad(-40))
	tube(m, 6, 4.4, t * UP, WHITE)
	ball(m, V(4.4, 6, 4.4), t * CF(0, 3, 0), RED)
	ball(m, V(2.2, 2.2, 1), t * CF(0, 0.8, -2), BLUE)
	for _, x in { -1, 1 } do ball(m, V(2, 4, 1.6), t * CF(x * 2.6, -2.4, 0) * ANG(0, 0, rad(x * 22)), RED) end
	ball(m, V(3, 4.6, 2.6), t * CF(0, -4.6, 0.2), AMBER)
	ball(m, V(1.6, 3, 2), t * CF(0, -4.2, -0.6), rgb(255, 240, 120))
end
function B.AutoShield(m) shield(m, CF(), 1.05, GREEN) arrow(m, CF(0, 0.6, -1.6), 0.5, WHITE) end
function B.GoldenBaguette(m)
	baguette(m, ANG(0, 0, rad(42)), 0.98, GOLD, rgb(255, 246, 190))
	for _, p in { { -3.4, 3.2, 1 }, { 3.6, -3, 0.75 } } do for k = 0, 1 do ball(m, V(0.8, 3.4, 0.8) * p[3], CF(p[1], p[2], -1) * ANG(0, 0, rad(90 * k)), WHITE) end end
end
function B.DoubleCrumbs(m)
	loaf(m, CF(-0.6, 2.3, 1) * ANG(0, 0, rad(12)), 0.9)
	loaf(m, CF(0.6, -2.2, -1) * ANG(0, 0, rad(12)), 0.9)
end

-- products and upgrades
function B.CrumbsS(m) loaf(m, CF(), 0.8) end
function B.CrumbsM(m) loaf(m, CF(-1, 1.9, 1), 0.8) loaf(m, CF(1, -1.9, -1), 0.8) end
function B.CrumbsL(m) loaf(m, CF(0, 2.6, 1), 0.72) loaf(m, CF(-2, -1.6, 0), 0.72) loaf(m, CF(2.2, -2, -2.4), 0.72) end
function B.SafeToastTicket(m)
	local t = ANG(0, 0, rad(16))
	box(m, V(10.4, 6, 1), t, GOLD)
	box(m, V(8.6, 4.4, 1.2), t, rgb(255, 240, 170))
	for _, x in { -5.2, 5.2 } do disc(m, 2, 1.4, t * CF(x, 0, 0), AMBER) end
	star(m, 1.7, t * CF(0, 0, -0.5), GREEN)
end
B.InstantWash = B.Bath
function B.MutationReroll(m)
	local t = ANG(rad(-18), rad(34), 0)
	box(m, V(7, 7, 7), t, PURPLE)
	for _, p in { { -1.8, 1.8 }, { 1.8, -1.8 }, { 0, 0 } } do ball(m, V(1.6, 1.6, 0.6), t * CF(p[1], p[2], -3.5), WHITE) end
	for _, p in { { -1.8, -1.8 }, { 1.8, 1.8 } } do
		ball(m, V(0.6, 1.6, 1.6), t * CF(3.5, p[1], p[2]), WHITE)
		ball(m, V(0.6, 1.6, 1.6), t * CF(-3.5, p[1], p[2]), WHITE)
		ball(m, V(1.6, 0.6, 1.6), t * CF(p[1], 3.5, p[2]), WHITE)
	end
end
B.BossTokenPack5 = function(m) B.Token(m) end
B.ServerCroissantRain, B.ServerLuck15, B.SpawnBossNow = B.Rain, B.Luck, B.Boss
function B.ExtraPlotExpansion(m)
	box(m, V(9.4, 2, 9.4), CF(0, -3, 0) * ANG(rad(-14), rad(45), 0), GREEN)
	box(m, V(6.4, 2.2, 2), CF(0, 2, -1), WHITE)
	box(m, V(2.2, 6.4, 2), CF(0, 2, -1), WHITE)
end
B.PlotSlots = B.ExtraPlotExpansion
function B.LootCap(m)
	ball(m, V(9, 8, 7), CF(0, -1.4, 0), CRUST)
	tube(m, 2, 4.4, CF(0, 2.8, 0) * UP, rgb(176, 100, 44))
	ball(m, V(5.6, 2.6, 4.6), CF(0, 4.2, 0), CRUST)
	star(m, 2.2, CF(0, -1.4, -3.6), GOLD)
end
B.ShieldTech, B.ToasterLuck = B.Shield, B.Luck
function B.BaguettePower(m) baguette(m, ANG(0, 0, rad(42)), 0.98, CRUST, CREAM) end
B.CroissantMagnet = B.AutoCollect
function B.SneakyHands(m)
	ball(m, V(6.4, 6, 3.4), CF(0, -1.4, 0), WHITE)
	for x = -1, 1 do ball(m, V(2.2, 5, 2.4), CF(x * 2, 2.6, 0) * ANG(0, 0, rad(-10 * x)), WHITE) end
	ball(m, V(2.2, 4.4, 2.4), CF(-3.8, -0.4, 0) * ANG(0, 0, rad(48)), WHITE)
	tube(m, 1.8, 5, CF(0, -4.6, 0) * UP, PURPLE)
end

function I.has(name) return B[name] ~= nil end

-- pos / size in scale, centred on pos. Always square.
function I.view(parent, name, pos, size, z)
	local v = Instance.new("ViewportFrame")
	v.Name = "Icon"
	v.AnchorPoint = Vector2.new(0.5, 0.5)
	v.Position, v.Size = UDim2.fromScale(pos[1], pos[2]), UDim2.fromScale(size[1], size[2])
	v.BackgroundTransparency = 1
	v.ZIndex = z or 2
	v.Ambient, v.LightColor, v.LightDirection = rgb(196, 190, 214), rgb(255, 252, 240), Vector3.new(0.5, -1, 1.1)
	local a = Instance.new("UIAspectRatioConstraint")
	a.Parent = v
	local cam = Instance.new("Camera")
	cam.FieldOfView = 18
	cam.CFrame = CFrame.lookAt(Vector3.new(-9, 8, -38), Vector3.new(0, 0, 0))
	cam.Parent = v
	v.CurrentCamera = cam
	local m = Instance.new("Model")
	B[name](m)
	m.Parent = v
	v.Parent = parent
	return v
end

return I
