-- Panels: every window in the game. A panel only describes its rows; sync() rebuilds just the rows that changed.
local MarketplaceService = game:GetService("MarketplaceService")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Monet = require(Shared:WaitForChild("MonetizationConfig"))
local MB = require(Shared:WaitForChild("ModelBuilder"))
local K = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Remotes = RS:WaitForChild("Remotes")
local Global = Remotes:WaitForChild("Global")

local P = { state = nil, current = nil, toast = nil, onHatch = nil }
local C = K.Colors
local CENTER = Enum.TextXAlignment.Center
local gui
local frames = {} -- [name] = { root, scroll, rows = { [key] = { sig, holder } } }
local defs = {}
local useTicket = false
local prices = {}

function P.act(name, ...)
	local ok, msg = Remotes.Action:InvokeServer(name, ...)
	if not ok then
		P.toast(tostring(msg or "Something went wrong"), "bad")
	elseif type(msg) == "string" then
		P.toast(msg, "good")
	end
	return ok, msg
end
local act = P.act

local function hex(c) return "#" .. c:ToHex() end
local function pct(x)
	local s = string.format("%.2f", x * 100):gsub("0+$", ""):gsub("%.$", "")
	return s .. "%"
end
local function luck() return if workspace:GetServerTimeNow() < (Global:GetAttribute("LuckUntil") or 0) then 2 else 1 end

local function pigeonTitle(p)
	local s = Config.Species[p.s]
	local title = ('<font color="%s">%s</font>'):format(hex(Config.Rarities[s.rarity].color), s.name)
	if p.m then title = ('<font color="%s">%s</font> '):format(hex(Config.Mutations[p.m].color), p.m) .. title end
	return title
end

local function sorted(S, filter)
	local list = {}
	for _, p in S.pigeons do if not filter or filter(p) then table.insert(list, p) end end
	table.sort(list, function(a, b)
		if (a.e == true) ~= (b.e == true) then return a.e == true end
		if a.inc ~= b.inc then return a.inc > b.inc end
		return tonumber(a.id) < tonumber(b.id)
	end)
	return list
end

-- Asks for a second tap before something that cannot be undone
local function confirmButton(b, again, fn)
	local armed = 0
	local original = b.Label.Text
	return function()
		if os.clock() < armed then return fn() end
		armed = os.clock() + 2.5
		b.Label.Text = again
		task.delay(2.5, function() if b.Parent then b.Label.Text = original end end)
	end
end

local function message(key, str, ratio, color)
	return { key = key, sig = str, ratio = ratio or 9, build = function(card)
		card.BackgroundColor3 = color or C.dark
		K.text(card, str, { 0.5, 0.5 }, { 0.95, 0.84 }, { anchor = { 0.5, 0.5 }, align = CENTER, color = C.dim, max = 24, rich = true })
	end }
end

local function price(kind, key)
	local def = (if kind == "pass" then Monet.GamePasses else Monet.Products)[key]
	return prices[kind .. key] or def.price
end

local function buyLabel(kind, key) return "R$ " .. price(kind, key) end

-- Two entries per line, so a name never splits from its number
local function inPairs(parts)
	local lines = {}
	for i = 1, #parts, 2 do table.insert(lines, table.concat(parts, "   ", i, math.min(i + 1, #parts))) end
	return table.concat(lines, "\n")
end

------------------------------------------------------------------- panel contents
defs.Boxes = { title = "Mystery Pizza Boxes", color = C.red, items = function(S)
	local items, l = {}, luck()
	for _, tier in Config.BoxOrder do
		local one = Config.boxPrice(tier, S.streetBought)
		local three = 0
		for i = 0, 2 do three += Config.boxPrice(tier, S.streetBought + i) end
		local owned = S.boxes[tier] or 0
		table.insert(items, { key = tier, ratio = 3.5, sig = table.concat({ one, three, owned, l, tostring(S.crumbs >= one), tostring(S.crumbs >= three), tostring(S.passes.TurboHatch) }, "|"), build = function(card)
			K.viewport(card, { 0.005, 0.05 }, { 0.2, 0.9 }, MB.MysteryPizzaBox(tier), 1.05, 2)
			K.text(card, Config.Boxes[tier].name .. (if l > 1 then "  (2x LUCK)" else ""), { 0.21, 0.06 }, { 0.28, 0.24 }, { max = 32, color = C.yellow })
			K.button(card, "ODDS DETAILS", { 0.5, 0.06 }, { 0.17, 0.24 }, C.purple, function() P.open("Odds") end, { max = 18 })
			local odds, parts = Config.getOdds(tier, l), {}
			for _, r in Config.RarityOrder do
				if odds[r] > 0 then table.insert(parts, ('<font color="%s">%s %s</font>'):format(hex(Config.Rarities[r].color), r, pct(odds[r]))) end
			end
			K.text(card, inPairs(parts), { 0.21, 0.34 }, { 0.46, 0.54 }, { max = 22, rich = true, font = Enum.Font.GothamBold })
			local function open(action, n) return function()
				local ok, res = Remotes.Action:InvokeServer(action, tier, n)
				if ok then P.onHatch(tier, res) else P.toast(tostring(res), "bad") end
			end end
			K.button(card, "OPEN  " .. Config.abbrev(one), { 0.69, 0.08 }, { 0.29, 0.4 }, S.crumbs >= one and C.green or C.grey, open("BuyBox", 1))
			if owned > 0 then
				K.button(card, "FREE BOX x" .. owned, { 0.69, 0.53 }, { 0.29, 0.4 }, C.blue, open("OpenBox"))
			else
				K.button(card, if S.passes.TurboHatch then "x3  " .. Config.abbrev(three) else "x3 TURBO", { 0.69, 0.53 }, { 0.29, 0.4 }, if not S.passes.TurboHatch then C.purple elseif S.crumbs >= three then C.green else C.grey, function()
					if S.passes.TurboHatch then open("BuyBox", 3)() else act("BuyPass", "TurboHatch") end
				end)
			end
		end })
	end
	return items
end }

-- Every single outcome with its exact chance (required for random items that Robux can speed up)
defs.Odds = { icon = "Boxes", title = "Box Odds", color = C.red, parent = "Boxes", items = function()
	local l = luck()
	local items = { { key = "head", ratio = 11, sig = l, build = function(card)
		card.BackgroundColor3 = C.dark
		K.text(card, if l > 1 then "2x LUCK IS ON" else "Chance per box", { 0.03, 0.15 }, { 0.38, 0.7 }, { max = 24, color = if l > 1 then C.green else C.dim })
		for i, tier in Config.BoxOrder do K.text(card, tier, { 0.27 + i * 0.175, 0.15 }, { 0.17, 0.7 }, { max = 24, align = CENTER, color = C.yellow }) end
	end } }
	for _, rarity in Config.RarityOrder do
		for _, id in Config.SpeciesByRarity[rarity] do
			table.insert(items, { key = id, ratio = 7, sig = l, build = function(card)
				K.pigeonView(card, { 0.005, 0 }, { 0.13, 1 }, { s = id }, "")
				K.text(card, pigeonTitle({ s = id }), { 0.14, 0.1 }, { 0.3, 0.46 }, { max = 26, rich = true })
				K.text(card, rarity .. "   +" .. Config.Species[id].income .. " / s", { 0.14, 0.58 }, { 0.3, 0.32 }, { max = 18, color = C.dim })
				for i, tier in Config.BoxOrder do
					K.text(card, pct(Config.getOdds(tier, l)[rarity] / #Config.SpeciesByRarity[rarity]), { 0.27 + i * 0.175, 0.24 }, { 0.17, 0.52 }, { max = 26, align = CENTER })
				end
			end })
		end
	end
	return items
end }

defs.Reroll = { icon = "MutationReroll", title = "Mutation Reroll", color = C.purple, parent = "Pigeons", items = function(S)
	local items = { { key = "top", ratio = 8, sig = S.rerolls, build = function(card)
		card.BackgroundColor3 = C.dark
		K.text(card, "Always a better mutation. Never burns.", { 0.02, 0.15 }, { 0.62, 0.7 }, { max = 26 })
		K.text(card, "Rerolls: " .. S.rerolls, { 0.68, 0.15 }, { 0.3, 0.7 }, { max = 28, align = CENTER, color = C.yellow })
	end } }
	for _, p in sorted(S, function(x) return x.m ~= nil and not x.b and Config.RerollOdds[x.m] ~= nil end) do
		table.insert(items, { key = p.id, ratio = 5, sig = table.concat({ p.m, S.skin, tostring(S.rerolls > 0), tostring(S.restricted) }, "|"), build = function(card)
			K.pigeonView(card, { 0.005, 0 }, { 0.16, 1 }, p, S.skin)
			K.text(card, pigeonTitle(p), { 0.17, 0.06 }, { 0.5, 0.36 }, { rich = true, max = 28 })
			local parts = {}
			for _, k in Config.MutationOrder do
				local chance, m = Config.RerollOdds[p.m][k], Config.Mutations[k]
				if chance then table.insert(parts, ('<font color="%s">%s x%s  %d%%</font>'):format(hex(m.color), k, tostring(m.mult), chance)) end
			end
			K.text(card, inPairs(parts), { 0.17, 0.46 }, { 0.5, 0.46 }, { rich = true, max = 22, font = Enum.Font.GothamBold })
			if S.rerolls < 1 and S.restricted then
				return K.text(card, "Not available in your region", { 0.7, 0.14 }, { 0.28, 0.72 }, { align = CENTER, color = C.dim, max = 18 })
			end
			K.button(card, if S.rerolls > 0 then "REROLL" else "REROLL\n" .. buyLabel("product", "MutationReroll"), { 0.7, 0.14 }, { 0.28, 0.72 }, C.purple, function()
				if S.rerolls < 1 then return act("BuyProduct", "MutationReroll") end
				local ok, res = Remotes.Action:InvokeServer("Reroll", p.id)
				P.toast(if ok then "New mutation: " .. res.m .. "!" else tostring(res), if ok then "good" else "bad")
			end)
		end })
	end
	if #items == 1 then table.insert(items, message("none", "No pigeon to reroll yet.\nGet a mutation in the Mega Toaster first.", 5)) end
	return items
end }

defs.Pigeons = { title = "My Pigeons", color = C.blue, items = function(S)
	local onDuty = 0
	for _, p in S.pigeons do if p.e then onDuty += 1 end end
	local free = S.boxes.Street or 0
	local items = { { key = "top", ratio = 8, sig = table.concat({ onDuty, S.slots, #S.pigeons, free }, "|"), build = function(card)
		card.BackgroundColor3 = C.dark
		K.text(card, ("On duty %d / %d\nBag %d / %d"):format(onDuty, S.slots, #S.pigeons, Config.MAX_PIGEONS), { 0.02, 0.1 }, { 0.3, 0.8 }, { max = 26 })
		if free > 0 then
			K.button(card, "OPEN STREET BOX x" .. free, { 0.33, 0.12 }, { 0.36, 0.76 }, C.orange, function()
				local ok, res = Remotes.Action:InvokeServer("OpenBox", "Street")
				if ok then P.onHatch("Street", res) else P.toast(tostring(res), "bad") end
			end)
		end
		K.button(card, "EQUIP BEST", { 0.71, 0.12 }, { 0.27, 0.76 }, C.green, function() act("EquipBest") end)
	end } }
	for _, p in sorted(S) do
		table.insert(items, { key = p.id, ratio = 5.6, sig = table.concat({ p.s, p.m or "", tostring(p.b), tostring(p.e), p.inc, S.skin, tostring(S.washes > 0), tostring(S.rerolls > 0), tostring(S.restricted) }, "|"), build = function(card)
			if p.e then card.BackgroundColor3 = Color3.fromRGB(36, 24, 96) end
			K.pigeonView(card, { 0.005, 0 }, { 0.17, 1 }, p, S.skin)
			K.text(card, pigeonTitle(p), { 0.18, 0.08 }, { 0.4, 0.36 }, { rich = true, max = 28 })
			K.text(card, (if p.b then "BURNT  " else "") .. "+" .. Config.abbrev(p.inc) .. " / s", { 0.18, 0.52 }, { 0.4, 0.34 }, { max = 24, color = if p.b then C.red else C.yellow })
			K.button(card, if p.e then "REST" else "EQUIP", { 0.79, 0.08 }, { 0.2, 0.4 }, if p.e then C.grey else C.green, function() act("Equip", p.id, not p.e) end)
			local rarity = Config.Species[p.s].rarity
			local sell = K.button(card, "SELL " .. Config.abbrev(Config.sellPrice(p.s)), { 0.79, 0.53 }, { 0.2, 0.4 }, C.red)
			local doSell = function() act("Sell", p.id) end
			if p.m or rarity == "Epic" or rarity == "Legendary" or rarity == "Secret" then doSell = confirmButton(sell, "SURE?", doSell) end
			sell.Activated:Connect(doSell)
			if p.b then
				K.button(card, if S.washes > 0 then "INSTANT WASH x" .. S.washes else "WASH NOW " .. buyLabel("product", "InstantWash"), { 0.58, 0.08 }, { 0.2, 0.85 }, C.blue, function()
					if S.washes > 0 then act("InstantWash", p.id) else act("BuyProduct", "InstantWash", p.id) end
				end)
			elseif p.m and Config.RerollOdds[p.m] and (S.rerolls > 0 or not S.restricted) then
				K.button(card, if S.rerolls > 0 then "REROLL x" .. S.rerolls else "REROLL", { 0.58, 0.08 }, { 0.2, 0.85 }, C.purple, function() P.open("Reroll") end)
			end
		end })
	end
	return items
end }

defs.Toaster = { title = "Mega Toaster", color = C.orange, items = function(S)
	local chance = Config.toastChance(S.upgrades.ToasterLuck)
	if S.tickets < 1 then useTicket = false end
	local good = if useTicket then 1 else chance
	local items = { { key = "top", ratio = 4.2, sig = table.concat({ chance, S.tickets, tostring(useTicket), tostring(S.restricted) }, "|"), build = function(card)
		card.BackgroundColor3 = C.dark
		K.text(card, ('<font color="%s">%s good mutation</font>   <font color="%s">%s Burnt</font>'):format(hex(C.green), pct(good), hex(C.red), pct(1 - good)), { 0.02, 0.05 }, { 0.62, 0.3 }, { rich = true, max = 30 })
		local total, parts = 0, {}
		for _, m in Config.Mutations do total += m.weight end
		for _, k in Config.MutationOrder do
			local m = Config.Mutations[k]
			table.insert(parts, ('<font color="%s">%s x%s  %s</font>'):format(hex(m.color), k, tostring(m.mult), pct(good * m.weight / total)))
		end
		table.insert(parts, ('<font color="%s">Burnt  %s</font>'):format(hex(C.red), pct(1 - good)))
		K.text(card, inPairs(parts), { 0.02, 0.42 }, { 0.62, 0.5 }, { rich = true, max = 20, font = Enum.Font.GothamBold })
		K.button(card, if useTicket then "SAFE TICKET: ON" else "SAFE TICKET: OFF", { 0.66, 0.08 }, { 0.32, 0.4 }, if useTicket then C.green else C.grey, function()
			if S.tickets < 1 then return P.toast("You have no Safe Toast Tickets", "bad") end
			useTicket = not useTicket
			P.refresh()
		end)
		if S.restricted then
			K.text(card, "Tickets: " .. S.tickets, { 0.66, 0.55 }, { 0.32, 0.36 }, { align = CENTER, max = 24, color = C.dim })
		else
			K.button(card, ("TICKETS: %d\nBUY +1  %s"):format(S.tickets, buyLabel("product", "SafeToastTicket")), { 0.66, 0.54 }, { 0.32, 0.4 }, C.robux, function() act("BuyProduct", "SafeToastTicket") end)
		end
	end } }
	for _, p in sorted(S, function(x) return not x.b end) do
		local cost = Config.toastPrice(p.s, p.m)
		table.insert(items, { key = p.id, ratio = 6.5, sig = table.concat({ p.s, p.m or "", S.skin, tostring(S.crumbs >= cost), p.inc }, "|"), build = function(card)
			K.pigeonView(card, { 0.005, 0 }, { 0.15, 1 }, p, S.skin)
			K.text(card, pigeonTitle(p), { 0.17, 0.1 }, { 0.5, 0.4 }, { rich = true, max = 28 })
			K.text(card, "+" .. Config.abbrev(p.inc) .. " / s" .. (if p.m then "   (you keep the better mutation)" else ""), { 0.17, 0.54 }, { 0.5, 0.32 }, { max = 20, color = C.dim })
			K.button(card, "TOAST  " .. Config.abbrev(cost), { 0.7, 0.14 }, { 0.28, 0.72 }, if S.crumbs >= cost then C.orange else C.grey, function()
				local ok, res = Remotes.Action:InvokeServer("Toast", p.id, useTicket)
				if not ok then return P.toast(tostring(res), "bad") end
				if res.burnt then
					K.sound("impact_explosion_03.mp3", 0.3, 1.4)
					P.toast("BURNT! Wash it in the Bird Bath", "bad")
				elseif res.kept then
					P.toast(res.m .. " rolled. You keep " .. p.m, "info")
				else
					P.toast(res.m .. "! x" .. Config.Mutations[res.m].mult .. " income", "good")
				end
			end)
		end })
	end
	return items
end }

defs.Bath = { title = "Bird Bath", color = C.blue, items = function(S)
	local items = {}
	for _, p in sorted(S, function(x) return x.b == true end) do
		local cost = Config.washPrice(p.s)
		table.insert(items, { key = p.id, ratio = 6, sig = table.concat({ p.s, p.m or "", tostring(S.crumbs >= cost), S.washes }, "|"), build = function(card)
			K.pigeonView(card, { 0.005, 0 }, { 0.16, 1 }, p, "")
			K.text(card, pigeonTitle(p), { 0.18, 0.1 }, { 0.34, 0.4 }, { rich = true, max = 28 })
			K.text(card, "Burnt: earns only 25%", { 0.18, 0.54 }, { 0.34, 0.32 }, { max = 20, color = C.red })
			K.button(card, "WASH  " .. Config.abbrev(cost), { 0.53, 0.14 }, { 0.22, 0.72 }, if S.crumbs >= cost then C.blue else C.grey, function()
				if act("Wash", p.id) then K.sound("impact_water.mp3", 0.4) end
			end)
			K.button(card, if S.washes > 0 then "INSTANT x" .. S.washes else "INSTANT " .. buyLabel("product", "InstantWash"), { 0.765, 0.14 }, { 0.22, 0.72 }, C.robux, function()
				if S.washes > 0 then act("InstantWash", p.id) else act("BuyProduct", "InstantWash", p.id) end
			end)
		end })
	end
	if #items == 0 then table.insert(items, message("none", "All your pigeons are squeaky clean!\nBurnt ones show up here.", 5)) end
	return items
end }

defs.Upgrades = { title = "Upgrade Station", color = C.green, items = function(S)
	local items = {}
	for _, key in Config.UpgradeOrder do
		local u, level = Config.Upgrades[key], S.upgrades[key]
		local cost = Config.upgradeCost(key, level)
		local have = S[u.currency]
		table.insert(items, { key = key, ratio = 6.5, sig = level .. "|" .. S.rebirths .. "|" .. tostring(cost ~= nil and have >= cost), build = function(card)
			Icons.view(card, key, { 0.08, 0.5 }, { 0.2, 0.94 })
			K.text(card, u.name, { 0.16, 0.08 }, { 0.28, 0.42 }, { max = 30 })
			K.text(card, ("Level %d / %d"):format(level, u.max), { 0.16, 0.54 }, { 0.25, 0.34 }, { max = 22, color = C.dim })
			local mult = Config.rebirthMult(S.rebirths)
			local now = Config.upgradeEffect(key, level, mult)
			K.text(card, if cost then now .. "\n> " .. Config.upgradeEffect(key, level + 1, mult) else now, { 0.43, 0.1 }, { 0.26, 0.8 }, { max = 24, align = CENTER, color = C.yellow })
			if cost then
				K.button(card, Config.abbrev(cost) .. (if u.currency == "tokens" then " tokens" else ""), { 0.7, 0.14 }, { 0.28, 0.72 }, if have >= cost then C.green else C.grey, function() act("Upgrade", key) end)
			else
				K.text(card, "MAX", { 0.7, 0.14 }, { 0.28, 0.72 }, { align = CENTER, color = C.green, max = 32 })
			end
		end })
	end
	return items
end }

-- What a pass changes for this player, in their own numbers
local function benefit(S, key)
	if key == "DoubleCrumbs" then return ("You: +%s / s  >  +%s / s"):format(Config.abbrev(S.income), Config.abbrev(S.income * 2)) end
	if key == "VIPJetDash" then return ("Dash every %ss, not %ss"):format(Config.DASH_COOLDOWN_VIP, Config.DASH_COOLDOWN) end
	if key == "AutoCollect" then return "No more trips to the yellow pad" end
	if key == "TurboHatch" then return "3 boxes with one tap" end
	if key == "AutoShield" then return Config.shieldDuration(S.upgrades.ShieldTech) .. "s shields, all by themselves" end
	if key == "GoldenBaguette" then
		local d = Config.baguetteDamage(S.upgrades.BaguettePower)
		return ("Boss hits: %d  >  %d"):format(d, d * Config.GOLDEN_BAGUETTE_MULT)
	end
	return nil
end

-- Two shop cards per row. card = { kind, key, def, owned, blocked, sale }
local function shopRows(S, items, cards, prefix)
	for i = 1, #cards, 2 do
		local pair, sig = { cards[i], cards[i + 1] }, {}
		for _, c in pair do table.insert(sig, table.concat({ c.key, tostring(c.owned), tostring(c.blocked), price(c.kind, c.key), c.sale or "", benefit(S, c.key) or "" }, "|")) end
		table.insert(items, { key = prefix .. i, ratio = 3.5, sig = table.concat(sig, "||"), build = function(row)
			row.BackgroundTransparency = 1
			for k, c in pair do
				local card = K.frame(row, { (k - 1) * 0.505, 0 }, { 0.495, 1 }, C.card, 0.1)
				K.shine(card, 30)
				local spot = K.frame(card, { 0.17, 0.5 }, { 0.3, 0.84 }, C.panel, 0.2, { AnchorPoint = Vector2.new(0.5, 0.5) })
				Icons.view(spot, c.key, { 0.5, 0.5 }, { 1.08, 1.08 })
				K.text(card, c.def.name, { 0.35, 0.06 }, { 0.62, 0.22 }, { max = 28, color = C.yellow })
				K.text(card, c.def.desc, { 0.35, 0.28 }, { 0.62, 0.2 }, { max = 17, color = C.dim, font = Enum.Font.GothamBold })
				local more = not c.owned and benefit(S, c.key)
				if more then K.text(card, more, { 0.35, 0.48 }, { 0.62, 0.14 }, { max = 17, color = Color3.fromRGB(150, 255, 170), font = Enum.Font.GothamBold }) end
				if c.owned then
					K.text(card, "OWNED", { 0.35, 0.66 }, { 0.62, 0.26 }, { align = CENTER, color = C.green, max = 30 })
				elseif c.blocked then
					K.text(card, "Not available in your region", { 0.35, 0.66 }, { 0.62, 0.26 }, { align = CENTER, color = C.dim, max = 18 })
				else
					local x, w = 0.35, 0.62
					if c.sale then
						K.text(card, "<s>R$ " .. price(c.kind, c.key) .. "</s>", { 0.35, 0.68 }, { 0.2, 0.22 }, { align = CENTER, rich = true, color = C.dim, max = 24 })
						x, w = 0.56, 0.41
					end
					K.button(card, "R$ " .. (c.sale or price(c.kind, c.key)), { x, 0.65 }, { w, 0.28 }, if c.sale then C.pink else C.robux, function()
						if c.key == "MutationReroll" then return P.open("Reroll") end -- the odds are shown there, before the purchase
						if c.kind == "pass" then act("BuyPass", c.key, if c.sale then true else nil) else act("BuyProduct", c.key) end
					end)
				end
			end
		end })
	end
end

defs.Shop = { title = "Shop", color = C.yellow, items = function(S)
	local items = {}
	if not S.passes.DoubleCrumbs then -- the big card on top
		local def = Monet.GamePasses.DoubleCrumbs
		table.insert(items, { key = "star", ratio = 3.3, sig = S.income .. "|" .. price("pass", "DoubleCrumbs"), build = function(card)
			card.BackgroundColor3 = C.orange
			Icons.view(card, "DoubleCrumbs", { 0.15, 0.5 }, { 0.4, 1.02 })
			K.text(card, def.name, { 0.3, 0.07 }, { 0.4, 0.34 }, { max = 50, outline = true })
			K.text(card, def.desc, { 0.3, 0.42 }, { 0.38, 0.2 }, { max = 22, outline = true })
			local box = K.frame(card, { 0.3, 0.68 }, { 0.38, 0.22 }, C.dark, 0.4)
			K.text(box, benefit(S, "DoubleCrumbs"), { 0.04, 0.12 }, { 0.92, 0.76 }, { align = CENTER, max = 22, color = C.yellow })
			K.button(card, "R$ " .. price("pass", "DoubleCrumbs"), { 0.72, 0.22 }, { 0.25, 0.56 }, C.robux, function() act("BuyPass", "DoubleCrumbs") end, { max = 38 })
		end })
	end
	table.insert(items, message("passes", "GAME PASSES  -  yours forever", 16))
	local cards = {}
	for _, key in Monet.PassOrder do
		if key ~= "DoubleCrumbs" or S.passes[key] then table.insert(cards, { kind = "pass", key = key, def = Monet.GamePasses[key], owned = S.passes[key] == true }) end
	end
	shopRows(S, items, cards, "pass")
	table.insert(items, message("rumour", ("Rumour: %d shy pigeons hide around the map...  %d / %d found"):format(Config.SECRET_PIGEONS, Config.foundCount(S.found), Config.SECRET_PIGEONS), 14))
	table.insert(items, message("products", "BOOSTS AND PACKS", 16))
	cards = {}
	for _, key in Monet.ProductOrder do
		local def = Monet.Products[key]
		table.insert(cards, { kind = "product", key = key, def = def, owned = key == "ExtraPlotExpansion" and S.expansion, blocked = def.random and S.restricted })
	end
	shopRows(S, items, cards, "product")
	return items
end }

defs.Secret = { title = "Secret Shop", color = C.purple, items = function(S)
	local items, cards = { message("top", "Psst! Same passes, friendlier prices. Only for pigeon finders.", 12) }, {}
	for _, key in Monet.PassOrder do
		table.insert(cards, { kind = "pass", key = key, def = Monet.GamePasses[key], owned = S.passes[key] == true, sale = prices["sale" .. key] or Monet.GamePasses[key].salePrice })
	end
	shopRows(S, items, cards, "sale")
	return items
end }

defs.Skins = { title = "Daily Skins", color = C.purple, items = function(S)
	local left = 86400 - os.time() % 86400
	local items = { message("time", ("New skins in %dh %dm. A skin recolours your whole flock."):format(left // 3600, left % 3600 // 60), 12) }
	local shown = {}
	local function row(skin, slot)
		shown[skin.key] = true
		local owned = S.skins[skin.key] == true
		table.insert(items, { key = skin.key, ratio = 6, sig = tostring(owned) .. tostring(S.skin == skin.key) .. (slot or 0), build = function(card)
			K.pigeonView(card, { 0.005, 0 }, { 0.16, 1 }, { s = "street" }, skin.key)
			K.text(card, skin.name, { 0.19, 0.2 }, { 0.46, 0.6 }, { max = 32 })
			if not owned then
				K.button(card, buyLabel("product", "DailySkin" .. slot), { 0.7, 0.14 }, { 0.28, 0.72 }, C.robux, function() act("BuyProduct", "DailySkin" .. slot) end)
			elseif S.skin == skin.key then
				K.button(card, "TAKE OFF", { 0.7, 0.14 }, { 0.28, 0.72 }, C.grey, function() act("WearSkin", "") end)
			else
				K.button(card, "WEAR", { 0.7, 0.14 }, { 0.28, 0.72 }, C.green, function() act("WearSkin", skin.key) end)
			end
		end })
	end
	for slot, key in S.daily do row(Monet.SkinByKey[key], slot) end
	for _, skin in Monet.Skins do if S.skins[skin.key] and not shown[skin.key] then row(skin) end end
	return items
end }

defs.Codes = { title = "Codes", color = C.yellow, items = function()
	return { { key = "box", ratio = 3, sig = "static", build = function(card)
		K.text(card, "Type a promo code", { 0.05, 0.08 }, { 0.9, 0.2 }, { align = CENTER, max = 28, color = C.dim })
		local field = K.frame(card, { 0.08, 0.32 }, { 0.84, 0.26 }, C.dark, 0.25)
		local box = K.new("TextBox", {
			Position = UDim2.fromScale(0.04, 0.1), Size = UDim2.fromScale(0.92, 0.8), BackgroundTransparency = 1, Text = "", PlaceholderText = "CODE",
			TextColor3 = C.text, PlaceholderColor3 = C.grey, Font = Enum.Font.FredokaOne, TextScaled = true, ClearTextOnFocus = false, Parent = field,
		}, { K.new("UITextSizeConstraint", { MaxTextSize = 34 }) })
		K.button(card, "REDEEM", { 0.3, 0.66 }, { 0.4, 0.26 }, C.green, function()
			if act("Redeem", box.Text) then box.Text = "" end
		end)
	end } }
end }

defs.Rebirth = { title = "Rebirth", color = C.purple, items = function(S)
	local ready = S.crumbs >= S.rebirthCost
	local progress = math.clamp(S.crumbs / S.rebirthCost, 0, 1)
	return { { key = "main", ratio = 1.9, sig = table.concat({ S.rebirths, math.floor(progress * 50), tostring(ready) }, "|"), build = function(card)
		K.text(card, ("Income x%s  >  x%s"):format(tostring(Config.rebirthMult(S.rebirths)), tostring(Config.rebirthMult(S.rebirths + 1))), { 0.05, 0.05 }, { 0.9, 0.17 }, { align = CENTER, max = 44, color = C.yellow })
		K.text(card, ('<font color="%s">You keep:</font> your best pigeon, upgrades, tokens, boxes, skins and passes\n<font color="%s">You reset:</font> crumbs and all other pigeons'):format(hex(C.green), hex(C.red)), { 0.05, 0.24 }, { 0.9, 0.28 }, { align = CENTER, rich = true, max = 24, font = Enum.Font.GothamBold })
		local bar = K.frame(card, { 0.08, 0.56 }, { 0.84, 0.12 }, C.dark, 0.4)
		K.frame(bar, { 0, 0 }, { math.max(progress, 0.02), 1 }, C.purple, 0.4)
		K.text(bar, Config.abbrev(S.crumbs) .. " / " .. Config.abbrev(S.rebirthCost), { 0, 0.08 }, { 1, 0.84 }, { align = CENTER, outline = true, z = 2 })
		local b
		b = K.button(card, "REBIRTH", { 0.28, 0.74 }, { 0.44, 0.2 }, if ready then C.purple else C.grey)
		b.Activated:Connect(confirmButton(b, "TAP AGAIN", function()
			if act("Rebirth") then K.sound("impact_explosion_03.mp3", 0.3, 0.8) P.close() end
		end))
	end } }
end }

defs.Host = { title = "VIP Host", color = C.yellow, items = function(S)
	if not S.isHost then return { message("no", "Only the owner of this private server can use this panel.", 6) } end
	local items = { message("info", "Your private server: Croissant Rain every 4 minutes, with 35% more croissants.", 10) }
	local function toggle(key, name, on, what)
		table.insert(items, { key = key, ratio = 7, sig = tostring(on), build = function(card)
			K.text(card, name, { 0.03, 0.2 }, { 0.6, 0.6 }, { max = 30 })
			K.button(card, if on then "ON" else "OFF", { 0.7, 0.14 }, { 0.28, 0.72 }, if on then C.green else C.red, function() act("Host", what) end)
		end })
	end
	toggle("steal", "Stealing", not Global:GetAttribute("StealingOff"), "Stealing")
	toggle("slap", "Player slapping", not Global:GetAttribute("SlapOff"), "Slapping")
	table.insert(items, { key = "night", ratio = 7, sig = "x", build = function(card)
		K.text(card, "Day / night", { 0.03, 0.2 }, { 0.6, 0.6 }, { max = 30 })
		K.button(card, "SWITCH", { 0.7, 0.14 }, { 0.28, 0.72 }, C.blue, function() act("Host", "Night") end)
	end })
	return items
end }

------------------------------------------------------------------- framework
local function sync(name)
	local f, S = frames[name], P.state
	if not f or not S then return end
	local items, seen = defs[name].items(S), {}
	for order, item in items do
		seen[item.key] = true
		local row = f.rows[item.key]
		if not row or row.sig ~= item.sig then
			if row then row.holder:Destroy() end
			local card, holder = K.row(f.scroll, item.ratio, order)
			item.build(card)
			f.rows[item.key] = { sig = item.sig, holder = holder }
		else
			row.holder.LayoutOrder = order
		end
	end
	for key, row in f.rows do
		if not seen[key] then
			row.holder:Destroy()
			f.rows[key] = nil
		end
	end
end

local function create(name)
	local def = defs[name]
	local root = K.frame(gui, { 0.5, 0.49 }, { 0.8, 0.84 }, C.panel, 0.05, { AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 5, Active = true })
	local shape = K.aspect(1.5)
	local function fit() -- wide phones get a wider window, so rows and text stay big
		local s = gui.AbsoluteSize
		shape.AspectRatio = math.clamp(s.X / math.max(s.Y, 1) * 0.86, 1.25, 1.95)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	shape.Parent = root
	K.stroke(C.dark, 4).Parent = root
	K.shine(root, 50)
	local head = K.frame(root, { 0, 0 }, { 1, 0.12 }, def.color, 0.3)
	K.shine(head, 45)
	if Icons.has(def.icon or name) then Icons.view(head, def.icon or name, { 0.055, 0.4 }, { 0.3, 1.5 }, 7) end
	K.text(head, def.title, { 0.12, 0.12 }, { 0.72, 0.76 }, { max = 40, outline = true })
	K.button(head, "X", { 0.985, 0.5 }, { 0.12, 0.8 }, C.red, function()
		P.close()
		if def.parent then P.open(def.parent) end
	end, { anchor = { 1, 0.5 }, ratio = 1 })
	local scroll = K.scroll(root, { 0.015, 0.135 }, { 0.97, 0.85 })
	frames[name] = { root = root, scroll = scroll, rows = {} }
	return frames[name]
end

function P.refresh() if P.current then sync(P.current) end end

function P.close()
	if P.current then frames[P.current].root.Visible = false end
	P.current = nil
end

function P.open(name)
	if not defs[name] or not P.state then return end
	if P.current == name then return P.close() end
	P.close()
	local f = frames[name] or create(name)
	P.current = name
	sync(name)
	f.root.Visible = true
end

function P.update(S)
	P.state = S
	P.refresh()
end

function P.init(screenGui)
	gui = screenGui
	for _, attr in { "StealingOff", "SlapOff", "LuckUntil" } do Global:GetAttributeChangedSignal(attr):Connect(P.refresh) end
	-- show the real Creator Hub price once IDs are filled in
	task.spawn(function()
		for kind, list in { pass = Monet.GamePasses, product = Monet.Products } do
			for key, def in list do
				for slot, id in { [kind .. key] = def.id, ["sale" .. key] = def.saleId or 0 } do
					if id ~= 0 then
						local ok, info = pcall(function() return MarketplaceService:GetProductInfoAsync(id, if kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product) end)
						if ok and info and info.PriceInRobux then prices[slot] = info.PriceInRobux end
					end
				end
			end
		end
		P.refresh()
	end)
end

return P
