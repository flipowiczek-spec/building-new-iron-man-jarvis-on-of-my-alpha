-- GameConfig: every balance number in one place. Shared by server and client (client only displays).
local C = {}

C.VERSION = 1
C.MAX_PLAYERS = 50
C.START_CRUMBS = 50
C.INCOME_TICK = 2 -- seconds, batched
C.MAX_PIGEONS = 80

----------------------------------------------------------------- rarities / species
C.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Secret" }
C.Rarities = {
	Common = { color = Color3.fromRGB(226, 230, 242) },
	Uncommon = { color = Color3.fromRGB(96, 240, 110) },
	Rare = { color = Color3.fromRGB(84, 196, 255) },
	Epic = { color = Color3.fromRGB(230, 140, 255) },
	Legendary = { color = Color3.fromRGB(255, 190, 45) },
	Secret = { color = Color3.fromRGB(0, 255, 225) },
}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
C.Species = {
	street = { name = "Street Pigeon", rarity = "Common", income = 2, body = rgb(110, 150, 214), wing = rgb(70, 100, 176), neck = rgb(40, 214, 170) },
	dusty = { name = "Dusty Pigeon", rarity = "Common", income = 3, body = rgb(244, 176, 120), wing = rgb(206, 120, 72), neck = rgb(255, 120, 150) },
	cap = { name = "Delivery Pigeon", rarity = "Uncommon", income = 5, body = rgb(88, 206, 96), wing = rgb(40, 150, 66), neck = rgb(255, 240, 120) },
	mint = { name = "Mint Pigeon", rarity = "Uncommon", income = 7, body = rgb(120, 244, 206), wing = rgb(40, 204, 170), neck = rgb(255, 255, 255) },
	cool = { name = "Cool Pigeon", rarity = "Rare", income = 15, body = rgb(40, 140, 255), wing = rgb(20, 84, 220), neck = rgb(150, 225, 255) },
	berry = { name = "Blueberry Pigeon", rarity = "Rare", income = 19, body = rgb(104, 92, 240), wing = rgb(66, 48, 190), neck = rgb(255, 160, 200) },
	wizard = { name = "Wizard Pigeon", rarity = "Epic", income = 45, body = rgb(176, 76, 250), wing = rgb(116, 30, 200), neck = rgb(255, 220, 90) },
	royal = { name = "Royal Pigeon", rarity = "Legendary", income = 150, body = rgb(255, 200, 70), wing = rgb(222, 150, 30), neck = rgb(255, 250, 225) },
	cyber = { name = "Cyber Drone Pigeon", rarity = "Secret", income = 600, body = rgb(38, 44, 58), wing = rgb(20, 24, 34), neck = rgb(0, 255, 225) },
}
C.SpeciesByRarity = {}
for id, s in C.Species do
	C.SpeciesByRarity[s.rarity] = C.SpeciesByRarity[s.rarity] or {}
	table.insert(C.SpeciesByRarity[s.rarity], id)
end
for _, list in C.SpeciesByRarity do table.sort(list) end
C.STARTER_SPECIES = "street"

----------------------------------------------------------------- boxes (odds are per 10 000)
C.BoxOrder = { "Street", "Golden", "Cyber" }
C.Boxes = {
	Street = { name = "Street Box", price = 100, odds = { Common = 6000, Uncommon = 2700, Rare = 1000, Epic = 250, Legendary = 40, Secret = 10 } },
	Golden = { name = "Golden Box", price = 3000, odds = { Common = 2000, Uncommon = 3800, Rare = 2800, Epic = 1150, Legendary = 230, Secret = 20 } },
	Cyber = { name = "Cyber Box", price = 30000, odds = { Common = 0, Uncommon = 2000, Rare = 4300, Epic = 2800, Legendary = 850, Secret = 50 } },
}
C.STREET_INTRO_PRICES = { 25, 40, 60, 80 } -- the first Street Boxes a player ever buys
C.HATCH_COOLDOWN = 1.2
C.HATCH_COOLDOWN_TURBO = 0.35

function C.boxPrice(tier, streetBought)
	if tier == "Street" then return C.STREET_INTRO_PRICES[(streetBought or 0) + 1] or C.Boxes.Street.price end
	return C.Boxes[tier].price
end

-- Real odds as fractions that sum to 1. Server luck doubles Epic / Legendary / Secret and takes the difference from
-- the lowest rarities first, so every percentage on screen stays exact (Roblox rules for paid random items).
C.LuckyRarities = { Epic = true, Legendary = true, Secret = true }
function C.getOdds(tier, luck)
	local out, extra = {}, 0
	for _, r in C.RarityOrder do
		local n = C.Boxes[tier].odds[r]
		out[r] = n
		if C.LuckyRarities[r] then
			out[r] = n * (luck or 1)
			extra += out[r] - n
		end
	end
	for _, r in C.RarityOrder do
		if not C.LuckyRarities[r] then
			local taken = math.min(out[r], extra)
			out[r] -= taken
			extra -= taken
		end
		out[r] /= 10000
	end
	return out
end

----------------------------------------------------------------- mutations / toaster
C.MutationOrder = { "Toasted", "Buttered", "Jammy", "Golden", "Cosmic" }
C.Mutations = {
	Toasted = { weight = 50, mult = 1.5, color = rgb(214, 140, 70) },
	Buttered = { weight = 28, mult = 2, color = rgb(255, 232, 120) },
	Jammy = { weight = 15, mult = 3, color = rgb(255, 104, 150) },
	Golden = { weight = 6, mult = 5, color = rgb(255, 200, 30) },
	Cosmic = { weight = 1, mult = 10, color = rgb(206, 140, 255) },
}
C.ToastOdds = {} -- percent, once a toast succeeds
for k, m in C.Mutations do C.ToastOdds[k] = m.weight end
-- Mutation Reroll (paid): always a better mutation than the current one. Percent.
C.RerollOdds = {
	Toasted = { Buttered = 56, Jammy = 30, Golden = 12, Cosmic = 2 },
	Buttered = { Jammy = 68, Golden = 27, Cosmic = 5 },
	Jammy = { Golden = 86, Cosmic = 14 },
	Golden = { Cosmic = 100 },
}
C.BURNT_MULT = 0.25
C.TOAST_COOLDOWN = 2
function C.toastChance(level) return 0.65 + 0.02 * math.clamp(level or 0, 0, 5) end
function C.toastPrice(species, mutation) return C.Species[species].income * 20 * (if mutation then C.Mutations[mutation].mult else 1) end
function C.washPrice(species) return C.Species[species].income * 40 end
function C.sellPrice(species) return C.Species[species].income * 8 end

----------------------------------------------------------------- plots
C.BASE_SLOTS = 4
C.HARD_SLOT_LIMIT = 12
C.EXPANSION_SLOTS = 2
function C.slotCount(plotSlotsLevel, expansion)
	return math.min(C.HARD_SLOT_LIMIT, C.BASE_SLOTS + math.clamp(plotSlotsLevel or 0, 0, 6) + (if expansion then C.EXPANSION_SLOTS else 0))
end

----------------------------------------------------------------- upgrades (index = level being bought)
C.UpgradeOrder = { "PlotSlots", "LootCap", "ShieldTech", "BaguettePower", "CroissantMagnet", "SneakyHands", "ToasterLuck" }
C.Upgrades = {
	PlotSlots = { name = "Plot Slots", max = 6, currency = "crumbs", base = 600, growth = 3.4 },
	LootCap = { name = "Loot Cap", max = 10, currency = "crumbs", base = 250, growth = 2.5 },
	ShieldTech = { name = "Shield Tech", max = 5, currency = "crumbs", base = 500, growth = 3 },
	BaguettePower = { name = "Baguette Power", max = 8, currency = "crumbs", base = 400, growth = 2.6 },
	CroissantMagnet = { name = "Croissant Magnet", max = 5, currency = "crumbs", base = 400, growth = 2.8 },
	SneakyHands = { name = "Sneaky Hands", max = 5, currency = "crumbs", base = 500, growth = 3 },
	ToasterLuck = { name = "Toaster Luck", max = 5, currency = "tokens", costs = { 2, 4, 7, 11, 16 } },
}
function C.upgradeCost(key, level) -- cost of going from `level` to `level + 1`; nil when maxed
	local u = C.Upgrades[key]
	if not u or level >= u.max then return nil end
	if u.costs then return u.costs[level + 1] end
	return math.floor(u.base * u.growth ^ level / 10 + 0.5) * 10
end
function C.lootCap(level, mult) return math.floor(600 * 2 ^ (level or 0) * (mult or 1)) end
function C.shieldDuration(level) return 45 + 3 * (level or 0) end
function C.shieldCooldown(level) return 90 - 6 * (level or 0) end
function C.baguetteKnockback(level) return 55 + 7 * (level or 0) end
function C.baguetteDamage(level) return 10 + 4 * (level or 0) end
function C.magnetRadius(level) return 7 + 2.5 * (level or 0) end
function C.stealTime(level) return 2.5 - 0.16 * (level or 0) end
function C.upgradeEffect(key, l, mult)
	if key == "PlotSlots" then return (C.BASE_SLOTS + l) .. " slots"
	elseif key == "LootCap" then return C.abbrev(C.lootCap(l, mult)) .. " loot"
	elseif key == "ShieldTech" then return C.shieldDuration(l) .. "s / " .. C.shieldCooldown(l) .. "s CD"
	elseif key == "BaguettePower" then return C.baguetteDamage(l) .. " dmg"
	elseif key == "CroissantMagnet" then return C.magnetRadius(l) .. " studs"
	elseif key == "SneakyHands" then return string.format("%.2fs", C.stealTime(l))
	else return math.floor(C.toastChance(l) * 100 + 0.5) .. "%" end
end

----------------------------------------------------------------- rebirth
function C.rebirthCost(n) return math.floor(8000 * 2.6 ^ n / 100 + 0.5) * 100 end
function C.rebirthMult(n) return 1 + 0.5 * n end

----------------------------------------------------------------- stealing / combat
C.STEAL_FRACTION = 0.2 -- of uncollected loot only; pigeons can never be stolen
C.STEAL_MIN_LOOT = 25
C.STEAL_COOLDOWN = 25 -- per thief + plot
C.BOUNTY_RATE = 0.25
C.SLAP_COOLDOWN = 0.7
C.SLAP_RANGE = 10
C.KNOCK_IMMUNITY = 2.5
C.GOLDEN_BAGUETTE_MULT = 1.5

----------------------------------------------------------------- events
C.RAIN_INTERVAL_PUBLIC = 360
C.RAIN_INTERVAL_PRIVATE = 240
C.RAIN_COUNT = 40
C.RAIN_PRIVATE_BONUS = 1.35
C.RAIN_DURATION = 60
C.RAIN_PAID_COOLDOWN = 90
C.BOSS_INTERVAL = 600
C.BOSS_DURATION = 240
C.BOSS_ARENA = 60 -- players farther from the middle do not take part
C.BOSS_OPEN = 20 -- seconds the boss can be hurt after a finished job
C.BOSS_WARN = 1.4 -- seconds between the red circles and the blow
C.BOSS_JOB_DAMAGE = 0.1 -- a finished job takes this share of the boss's HP
C.BOSS_OVEN_HITS = 4
-- goal = the job that breaks the protection; attack = how the red circles are placed
C.BossOrder = { "Baker", "Jelly", "Robo", "Gull" }
C.Bosses = {
	Baker = { name = "Angry Baker", model = "AngryBakerBoss", goal = "smash", need = 3, attack = "ring", color = Color3.fromRGB(255, 92, 92), job = "SMASH THE OVENS", tip = "Smash the hot ovens with your baguette!" },
	Jelly = { name = "Jelly Queen", model = "JellyQueenBoss", goal = "squash", need = 6, attack = "puddles", color = Color3.fromRGB(214, 84, 220), job = "SQUASH THE JELLIES", tip = "Run over every little jelly!" },
	Robo = { name = "Robo Toaster", model = "RoboToasterBoss", goal = "order", need = 5, attack = "aimed", color = Color3.fromRGB(40, 170, 255), job = "STEP ON THE GLOWING PADS", tip = "Step on the glowing pads, one after another!" },
	Gull = { name = "Captain Seagull", model = "CaptainGullBoss", goal = "carry", need = 3, attack = "line", color = Color3.fromRGB(255, 150, 40), job = "LOAD THE CANNON", tip = "Grab a bread bomb and carry it to the cannon!" },
}
function C.bossGoals(kind, players) return C.Bosses[kind].need + math.min(5, players // 8) end
function C.bossHealth(players) return math.floor(900 * math.clamp(players, 1, 50) ^ 0.9) end
C.LUCK_DURATION = 15 * 60

----------------------------------------------------------------- codes
-- The GitHub Raw URL and the fallback codes live in CodeSystem (server only), because players can read this module.
C.PROMO_REWARD = { streetBoxes = 1, crumbs = 250 } -- fixed on purpose: remote JSON can never grant more

----------------------------------------------------------------- easter egg: hidden pigeons open the secret shop
C.SECRET_PIGEONS = 7
C.SECRET_REWARD = 100 -- crumbs for each one
function C.foundCount(found)
	local n = 0
	for i = 1, C.SECRET_PIGEONS do if found[tostring(i)] then n += 1 end end
	return n
end
function C.secretOpen(found) return C.foundCount(found) == C.SECRET_PIGEONS end

----------------------------------------------------------------- movement
C.WALK_SPEED = 18
C.SPRINT_SPEED = 28
C.DASH_COOLDOWN = 3
C.DASH_COOLDOWN_VIP = 1.2
C.TP_COOLDOWN = 4

----------------------------------------------------------------- LOD
C.ANIM_RANGE = 130
C.PARTICLE_RANGE = 100

function C.abbrev(n)
	n = math.floor(n or 0)
	if n < 1000 then return tostring(n) end
	local units = { "K", "M", "B", "T", "Qa", "Qi" }
	local i = 0
	while n >= 1000 and i < #units do n /= 1000; i += 1 end
	return (string.format(if n >= 100 then "%.0f" else "%.1f", n):gsub("%.0$", "")) .. units[i]
end

return C
