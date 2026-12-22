-- MonetizationConfig: paste the real IDs from Creator Hub here. id = 0 means "not configured yet".
-- Prices are display fallbacks; the real price is whatever is set in Creator Hub.
local M = {}

-- Only ever works inside Roblox Studio (RunService:IsStudio()); lets you test every grant before IDs exist.
M.STUDIO_SIMULATE_PURCHASES = true

M.PassOrder = { "AutoCollect", "TurboHatch", "VIPJetDash", "AutoShield", "GoldenBaguette", "DoubleCrumbs" }
-- One Roblox pass has one price, so the secret shop sells a second, cheaper pass with the same effect.
-- Create it in Creator Hub, paste its ID as saleId and keep it NOT "Listed", so it is only offered inside the game.
M.GamePasses = {
	AutoCollect = { id = 0, price = 99, saleId = 0, salePrice = 69, name = "Auto-Collect", desc = "Loot goes straight to your wallet" },
	TurboHatch = { id = 0, price = 149, saleId = 0, salePrice = 99, name = "Turbo Hatch", desc = "Open boxes instantly, up to 3 at once" },
	VIPJetDash = { id = 0, price = 149, saleId = 0, salePrice = 99, name = "VIP Jet Dash", desc = "Longer dash, much shorter cooldown" },
	AutoShield = { id = 0, price = 199, saleId = 0, salePrice = 139, name = "Auto-Shield", desc = "Shield turns on again after every cooldown" },
	GoldenBaguette = { id = 0, price = 249, saleId = 0, salePrice = 179, name = "Golden Baguette", desc = "+50% knockback and boss damage" },
	DoubleCrumbs = { id = 0, price = 399, saleId = 0, salePrice = 279, name = "2x Crumbs", desc = "Your pigeons earn double, forever" },
}

-- random = true: feeds a random mechanic, so it is not sold where PolicyService restricts paid random items.
M.ProductOrder = {
	"CrumbsS", "CrumbsM", "CrumbsL", "SafeToastTicket", "InstantWash", "MutationReroll", "BossTokenPack5",
	"ExtraPlotExpansion", "ServerCroissantRain", "ServerLuck15", "SpawnBossNow",
}
M.Products = {
	InstantWash = { id = 0, price = 19, name = "Instant Wash", desc = "Cleans 1 Burnt pigeon anywhere" },
	SafeToastTicket = { id = 0, price = 39, name = "Safe Toast Ticket", desc = "Next toast: 0% chance to burn", random = true },
	MutationReroll = { id = 0, price = 49, name = "Mutation Reroll", desc = "Turns a mutation into a better one", random = true },
	DailySkin1 = { id = 0, price = 49, name = "Daily Skin 1", skinSlot = 1 },
	DailySkin2 = { id = 0, price = 49, name = "Daily Skin 2", skinSlot = 2 },
	DailySkin3 = { id = 0, price = 49, name = "Daily Skin 3", skinSlot = 3 },
	DailySkin4 = { id = 0, price = 49, name = "Daily Skin 4", skinSlot = 4 },
	DailySkin5 = { id = 0, price = 49, name = "Daily Skin 5", skinSlot = 5 },
	CrumbsS = { id = 0, price = 49, name = "Crumbs Pack S", desc = "2.5K or 10 min of income", crumbs = 2500, seconds = 600, random = true },
	CrumbsM = { id = 0, price = 149, name = "Crumbs Pack M", desc = "10K or 40 min of income", crumbs = 10000, seconds = 2400, random = true },
	CrumbsL = { id = 0, price = 399, name = "Crumbs Pack L", desc = "40K or 2.5 h of income", crumbs = 40000, seconds = 9000, random = true },
	BossTokenPack5 = { id = 0, price = 79, name = "5 Boss Pizza Tokens", desc = "For Toaster Luck: +2% good toasts per level", random = true },
	ServerCroissantRain = { id = 0, price = 99, name = "Server Croissant Rain", desc = "A golden rain for everyone" },
	ExtraPlotExpansion = { id = 0, price = 129, name = "Extra Plot Expansion", desc = "+2 pigeon slots, one time only" },
	ServerLuck15 = { id = 0, price = 149, name = "Server 2x Luck (15 min)", desc = "Epic, Legendary and Secret odds x2 for everyone", random = true },
	SpawnBossNow = { id = 0, price = 199, name = "Spawn Boss Now", desc = "The next boss comes right away" },
}

-- Cosmetic flock skins. Slot i alternates between skin i (even days) and skin i + 5 (odd days), UTC.
M.Skins = {
	{ key = "bubblegum", name = "Bubblegum", body = Color3.fromRGB(255, 140, 200), wing = Color3.fromRGB(226, 84, 160) },
	{ key = "lava", name = "Lava", body = Color3.fromRGB(70, 30, 30), wing = Color3.fromRGB(255, 96, 30) },
	{ key = "arctic", name = "Arctic", body = Color3.fromRGB(235, 246, 255), wing = Color3.fromRGB(120, 196, 255) },
	{ key = "toxic", name = "Toxic", body = Color3.fromRGB(130, 230, 50), wing = Color3.fromRGB(50, 110, 30) },
	{ key = "midnight", name = "Midnight", body = Color3.fromRGB(28, 28, 60), wing = Color3.fromRGB(90, 80, 200) },
	{ key = "sunset", name = "Sunset", body = Color3.fromRGB(255, 150, 90), wing = Color3.fromRGB(190, 70, 130) },
	{ key = "zebra", name = "Zebra", body = Color3.fromRGB(245, 245, 245), wing = Color3.fromRGB(25, 25, 25) },
	{ key = "ocean", name = "Ocean", body = Color3.fromRGB(30, 130, 170), wing = Color3.fromRGB(20, 220, 200) },
	{ key = "cocoa", name = "Cocoa", body = Color3.fromRGB(110, 70, 45), wing = Color3.fromRGB(245, 225, 200) },
	{ key = "cherry", name = "Cherry", body = Color3.fromRGB(200, 25, 50), wing = Color3.fromRGB(255, 230, 235) },
}
M.SkinByKey = {}
for _, s in M.Skins do M.SkinByKey[s.key] = s end

function M.skinForSlot(slot, unixTime)
	local day = math.floor((unixTime or os.time()) / 86400)
	return M.Skins[slot + (if day % 2 == 0 then 0 else 5)]
end

return M
