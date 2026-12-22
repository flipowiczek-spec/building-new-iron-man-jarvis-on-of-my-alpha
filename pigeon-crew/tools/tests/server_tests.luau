-- Server unit tests. Run with: python tools/test.py   (Edit mode, works on throw-away copies, never touches real data)
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local out, failed = {}, 0
local function check(name, ok, info)
	if not ok then failed += 1 end
	table.insert(out, (if ok then "PASS  " else "FAIL  ") .. name .. (if info ~= nil then "   [" .. tostring(info) .. "]" else ""))
end

-------------------------------------------------------------------- fake DataStore: JSON round trip, latency, failures
local db, failRate, calls = {}, 0, 0
_G.PigeonMockStore = {
	GetDataStore = function()
		return { UpdateAsync = function(_, key, fn)
			calls += 1
			task.wait()
			if math.random() < failRate then error("mock: DataStore is down") end
			local old = db[key] and HttpService:JSONDecode(db[key]) or nil
			local new = fn(old)
			if new ~= nil then db[key] = HttpService:JSONEncode(new) end
			return new
		end }
	end,
}
local folder = Instance.new("Folder")
folder.Name = "PigeonTests"
local oldShared = RS.Shared
local shared = oldShared:Clone() -- fresh copy: require() caches old sources in Edit mode
local testPlayers = {}
_G.PigeonTestPlayers = testPlayers
local function patch(module, swaps) -- every swap must match exactly once, so a changed source cannot silently skip the mock
	local src = module.Source
	for from, to in swaps do
		local a, b = src:find(from, 1, true)
		assert(a and not src:find(from, b + 1, true), module.Name .. ": cannot patch " .. from)
		src = src:sub(1, a - 1) .. to .. src:sub(b + 1)
	end
	module.Source = src
end
local function server(id) -- an independent copy of all server modules, like a separate game server
	local f = SSS.PigeonCrew:Clone()
	f.Name = "Server" .. id
	f.Main:Destroy()
	patch(f.DataManager, {
		['game:GetService("DataStoreService")'] = "_G.PigeonMockStore",
		["RunService:IsStudio()"] = "false",
		['game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false)'] = '"server-' .. id .. '"',
		["task.wait(math.min(2 * attempt, 8))"] = "task.wait(math.min(2 * attempt, 8) * 0.1)", -- same retry steps, ten times faster
		["\t\ttask.wait(attempt)\n"] = "\t\ttask.wait(attempt * 0.1)\n",
	})
	patch(f.MonetizationServer, {
		["MarketplaceService.ProcessReceipt = processReceipt"] = "M.processReceipt = processReceipt",
		["Players:GetPlayerByUserId(info.PlayerId)"] = "_G.PigeonTestPlayers[info.PlayerId]",
		["MarketplaceService:PromptProductPurchase(s.player, p.id)"] = "M.prompted = p.id",
	})
	f.Parent = folder
	return f
end

local function player(id)
	local p = { UserId = id, Name = "P" .. id, DisplayName = "P" .. id, online = true, Parent = true, kicked = nil }
	function p.IsDescendantOf() return p.online end
	function p.Kick(_, why) p.kicked = why end
	function p.SetAttribute() end
	function p.FindFirstChild() return nil end
	function p.FindFirstChildOfClass() return nil end
	return p
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end

local ok, err = xpcall(function()
	oldShared.Parent = nil
	shared.Parent = RS
	folder.Parent = game:GetService("ServerStorage")
	local Config = require(shared.GameConfig)
	local Monet = require(shared.MonetizationConfig)

	---------------------------------------------------------------- saving and session locks
	local A, B = server("A"), server("B")
	local DA, DB = require(A.DataManager), require(B.DataManager)
	local p1 = player(1)
	local data = DA.load(p1)
	check("new player gets 1 Common pigeon and no premium", data and count(data.pigeons) == 1 and Config.Species[data.pigeons["1"].s].rarity == "Common"
		and data.tickets == 0 and data.washes == 0 and data.rerolls == 0 and data.expansion == false and count(data.skins) == 0)
	data.crumbs = 12345
	data.pigeons["2"] = { s = "cyber", m = "Cosmic", e = true, b = true }
	data.codes.PIGEON1 = 5
	check("save works", DA.save(1) == true)
	local blocked, reason
	task.spawn(function() blocked, reason = DB.load(p1) blocked = blocked or false end)
	task.wait(0.4)
	check("second server has to wait while the session is open", blocked == nil)
	data.crumbs = 20000
	DA.save(1, true)
	local t = os.clock()
	repeat task.wait(0.1) until blocked ~= nil or os.clock() - t > 9
	check("second server loads right after the release, newest data", blocked and blocked.crumbs == 20000, reason)
	check("nested data survives the round trip", blocked and blocked.pigeons["2"].m == "Cosmic" and blocked.pigeons["2"].b == true and blocked.codes.PIGEON1 == 5)
	check("released profile cannot be saved again", DA.save(1) == false)

	-- a dead server: its lock expires, the new server takes over, the old one must never overwrite
	local p2 = player(2)
	local dead = DA.load(p2)
	dead.crumbs = 777
	DA.save(2)
	local raw = HttpService:JSONDecode(db.User_2)
	raw.lock.t -= 151
	db.User_2 = HttpService:JSONEncode(raw)
	local taken = DB.load(p2)
	check("an expired lock is taken over with the last save", taken and taken.crumbs == 777)
	dead.crumbs = 1
	check("the old server can no longer write", DA.save(2) == false and HttpService:JSONDecode(db.User_2).data.crumbs == 777)

	-- unreliable DataStore
	failRate = 0.5
	local good, written = 0, 0
	local jobs = 0
	for id = 10, 21 do
		jobs += 1
		task.spawn(function()
			local d = DA.load(player(id))
			if d then
				local before = d.crumbs
				d.crumbs = 1000 + id
				local saved = DA.save(id, true)
				local stored = HttpService:JSONDecode(db["User_" .. id]).data.crumbs
				-- 4 tries at 50% all miss for 1 player in 16: then save must say false and the old data must still be there
				if saved then written += 1 end
				if stored == (if saved then 1000 + id else before) then good += 1 end
			else
				good += 1 -- refused to load (the player is kicked, nothing is overwritten)
			end
			jobs -= 1
		end)
	end
	t = os.clock()
	repeat task.wait(0.1) until jobs == 0 or os.clock() - t > 60
	check("12 players with 50% DataStore failures: saved or refused, never broken", good == 12 and written >= 6, good .. "/12 correct, " .. written .. " saved, in " .. math.floor(os.clock() - t) .. "s")
	failRate = 0

	for id = 30, 39 do DA.load(player(id)).crumbs = id end
	t = os.clock()
	DA.flushAll()
	local flushed = 0
	for id = 30, 39 do
		local r = HttpService:JSONDecode(db["User_" .. id])
		if r.data.crumbs == id and r.lock == nil then flushed += 1 end
	end
	check("shutdown saves everyone and frees the locks", flushed == 10, ("%.1fs"):format(os.clock() - t))

	local oldSave = { data = { crumbs = 5, pigeons = { ["4"] = { s = "mint" } }, upgrades = { PlotSlots = 3 } } }
	db.User_50 = HttpService:JSONEncode(oldSave)
	local up = DA.load(player(50))
	check("an older save gets the missing fields, keeps its own", up.crumbs == 5 and up.upgrades.PlotSlots == 3 and up.upgrades.ToasterLuck == 0 and up.pendingEffects ~= nil and count(up.pigeons) == 1)

	---------------------------------------------------------------- economy rules on a session without a real player
	local Core, Pigeon, Plot = require(A.Core), require(A.PigeonSystem), require(A.PlotSystem)
	local notes, live = {}, workspace.PigeonCrewMap
	local sink = { FireClient = function(_, _, ...) table.insert(notes, { ... }) end, FireAllClients = function(_, ...) table.insert(notes, { ... }) end }
	Core.Remotes = { State = sink, Notify = sink, Fx = sink }
	Core.Global = Instance.new("Configuration")
	Core.near = function(_, pos) return Core.farAway ~= true end
	Pigeon.init(live)
	Pigeon.updateStats = function() end
	local function session(id)
		local s = Core.newSession(player(id), DA.template())
		s.restricted = false
		return s
	end
	local s = session(100)
	s.data.crumbs = 1e12
	local N, A_ = 20000, Core.actions
	local success = 0
	for _ = 1, N do
		s.toastAt = 0
		local _, r = A_.Toast(s, "1", false)
		if r.burnt then s.data.pigeons["1"].b = nil else success += 1 end
	end
	check("toaster: 65% good", math.abs(success / N - 0.65) < 0.015, ("%.1f%%"):format(success / N * 100))
	s.data.tickets = 2000
	local burnt = 0
	for _ = 1, 2000 do
		s.toastAt = 0
		local _, r = A_.Toast(s, "1", true)
		if r.burnt then burnt += 1 end
	end
	check("Safe Toast Ticket: never burns, 1 ticket each", burnt == 0 and s.data.tickets == 0)
	check("no ticket left: refused", A_.Toast(s, "1", true) == false)
	for _, tier in Config.BoxOrder do
		local got, worst = {}, 0
		for _ = 1, N do
			s.hatchAt = 0
			local _, r = A_.BuyBox(s, tier, 1)
			local rarity = Config.Species[r[1].s].rarity
			got[rarity] = (got[rarity] or 0) + 1
			s.data.pigeons[r[1].id] = nil
		end
		for rarity, p in Config.getOdds(tier, 1) do worst = math.max(worst, math.abs((got[rarity] or 0) / N - p)) end
		check(tier .. " box matches the displayed odds", worst < 0.015, ("largest difference %.2f%%"):format(worst * 100))
	end
	-- mutations
	local exact, climbs, worstR = true, true, 0
	local M = Config.Mutations
	for from, odds in Config.RerollOdds do
		local sum, got = 0, {}
		for to, pc in odds do sum += pc climbs = climbs and M[to].mult > M[from].mult end
		exact = exact and sum == 100
		s.data.rerolls = 4000
		for _ = 1, 4000 do
			s.data.pigeons["1"].m, s.data.pigeons["1"].b = from, nil
			local _, r = A_.Reroll(s, "1")
			got[r.m] = (got[r.m] or 0) + 1
		end
		for to, c in got do worstR = math.max(worstR, math.abs(c / 4000 - (odds[to] or -9) / 100)) end
	end
	check("reroll: always better, odds add up to 100% and match", exact and climbs and worstR < 0.035 and s.data.rerolls == 0, worstR)
	s.data.pigeons["1"].m, s.data.rerolls = "Cosmic", 1
	check("reroll: a Cosmic pigeon never uses up a credit", A_.Reroll(s, "1") == false and s.data.rerolls == 1)
	local downgraded = false
	s.data.pigeons["1"].m, s.data.tickets = "Golden", 300
	for _ = 1, 300 do
		s.toastAt = 0
		local was = M[s.data.pigeons["1"].m].mult
		A_.Toast(s, "1", true)
		downgraded = downgraded or M[s.data.pigeons["1"].m].mult < was
	end
	check("toasting again never makes a mutation worse", not downgraded)
	s.data.pigeons["1"].m = nil
	local oddsOk = true
	for _, tier in Config.BoxOrder do
		local o1, o2, sum = Config.getOdds(tier, 1), Config.getOdds(tier, 2), 0
		for r, x in o2 do
			sum += x
			oddsOk = oddsOk and x >= 0 and (not Config.LuckyRarities[r] or math.abs(x - o1[r] * 2) < 1e-9)
		end
		oddsOk = oddsOk and math.abs(sum - 1) < 1e-9
	end
	check("2x luck doubles Epic+ exactly and still adds up to 100%", oddsOk)
	for _, key in Config.UpgradeOrder do
		s.data.tokens, s.data.crumbs = 1000, 1e15
		local n = 0
		while A_.Upgrade(s, key) do n += 1 end
		check("upgrade " .. key .. " stops at its maximum", n == Config.Upgrades[key].max and s.data.upgrades[key] == n, n)
	end
	s.data.expansion = true
	check("slots: 4 at start, 10 upgraded, 12 with the expansion", Config.slotCount(0, false) == 4 and Config.slotCount(6, false) == 10 and Core.slots(s) == 12 and Config.slotCount(99, true) == 12)
	check("shield 45/90 to 60/60, steal 2.5 to 1.7, toaster 65 to 75%", Config.shieldDuration(0) == 45 and Config.shieldCooldown(0) == 90 and Config.shieldDuration(5) == 60 and Config.shieldCooldown(5) == 60
		and Config.stealTime(0) == 2.5 and math.abs(Config.stealTime(5) - 1.7) < 1e-6 and math.abs(Config.toastChance(5) - 0.75) < 1e-6)

	local poor = session(101)
	poor.data.crumbs = 24
	check("a box costs what the server says", A_.BuyBox(poor, "Street", 1) == false and poor.data.crumbs == 24)
	poor.data.crumbs = 1e6
	for _, bad in { 0, -1, 2, 1.5, 1e9, 0 / 0, math.huge, "1", true } do if A_.BuyBox(poor, "Street", bad) then check("bad box count refused", false, tostring(bad)) end end
	check("bad counts and types refused", poor.data.crumbs == 1e6 and A_.BuyBox(poor, {}, 1) == false and A_.Equip(poor, {}, true) == false and A_.Upgrade(poor, {}) == false
		and A_.Sell(poor, nil) == false and A_.Wash(poor, 5) == false and A_.WearSkin(poor, {}) == false and A_.WearSkin(poor, nil) == false)
	Core.farAway = true
	check("distance checks: boxes, toaster, upgrades", A_.BuyBox(poor, "Street", 1) == false and A_.Toast(poor, "1") == false and A_.Upgrade(poor, "PlotSlots") == false and poor.data.crumbs == 1e6)
	Core.farAway = false
	for _ = 1, 30 do poor.hatchAt = 0 A_.BuyBox(poor, "Street", 1) end
	poor.data.crumbs = 1e6
	check("rebirth works without a plot and keeps exactly 1 pigeon", A_.Rebirth(poor) == true and count(poor.data.pigeons) == 1 and poor.data.rebirths == 1 and poor.data.crumbs == Config.START_CRUMBS)
	check("the last pigeon cannot be sold", A_.Sell(poor, (next(poor.data.pigeons))) == false)

	---------------------------------------------------------------- purchases
	local Mon, Rain, Boss = require(A.MonetizationServer), require(A.RainSystem), require(A.BossSystem)
	local nextId, G, NY = 1000, Enum.ProductPurchaseDecision.PurchaseGranted, Enum.ProductPurchaseDecision.NotProcessedYet
	for _, p in Monet.Products do nextId += 1 p.id = nextId end -- pretend the real IDs are filled in
	-- boss fights: fake players with positions, time moved by hand
	do
		local arena = Instance.new("Folder")
		arena.Parent = folder
		local spots, oldRoot, oldCount, oldFx, oldAll = {}, Core.root, Core.playerCount, Core.Remotes.Fx, Core.notifyAll
		local results = 0
		Core.root = function(pl) return spots[pl] and { Position = spots[pl] } or nil end
		Core.playerCount = function() return 2 end
		Core.notifyAll = function() end
		Core.Remotes.Fx = { FireClient = function(_, _, n) if n == "BossResult" then results += 1 end end, FireAllClients = function() end }
		local oldSessions = {}
		for k, v in Core.sessions do oldSessions[k] = v end
		table.clear(Core.sessions)
		Boss.init({ Dynamic = arena })
		local fighter, watcher = Core.newSession(player(71), DA.template()), Core.newSession(player(72), DA.template())
		spots[fighter.player], spots[watcher.player] = Vector3.new(0, 3, 58), Vector3.new(0, 3, 59)
		local function stand(p) spots[fighter.player] = Vector3.new(p.X, 3, p.Z) end
		for _, kind in Config.BossOrder do
			local tokens = fighter.data.tokens
			Boss.spawn(kind)
			local st = Boss.state()
			st.attackAt = math.huge -- no knocks in this test
			Boss.hit(fighter, Vector3.new(0, 3, 10), 50)
			local immune = st.hp == st.max
			local rounds, early = 0, false
			while Boss.state() == st and rounds < 400 do
				rounds += 1
				if st.open then
					if rounds % 7 == 0 then st.openUntil = 0 Boss.tick() else Boss.hit(fighter, Vector3.new(0, 3, 10), st.max * 0.04) end
				else
					local g
					for _, x in st.goals do
						if x.kind == "pad" and x.order == st.done + 1 or x.kind == "oven" or x.kind == "blob" or x.kind == "ammo" and not fighter.bomb or x.kind == "cannon" and fighter.bomb then g = x break end
					end
					if #st.goals > 0 and st.kind == "Robo" then -- a pad out of turn gives nothing
						for _, x in st.goals do if x.order == st.done + 2 then local d = st.done stand(x.pos) Boss.tick() early = early or st.done ~= d end end
					end
					if g then stand(g.pos) if g.kind == "oven" then Boss.hit(fighter, g.pos, 10) else Boss.tick() end end
				end
			end
			check("boss " .. kind .. ": protected, job opens it, can be beaten, pays helpers only", immune and not early and Boss.state() == nil and fighter.data.tokens == tokens + 3 and watcher.data.tokens == 0 and #arena:GetChildren() == 0 and fighter.bomb == nil, rounds)
		end
		check("every winner gets a result card", results == #Config.BossOrder, results)
		Boss.spawn("Baker")
		check("a boss brings its ovens", #arena:GetChildren() == 1 + Config.bossGoals("Baker", 2))
		Boss.state().endsAt = 0
		Boss.tick()
		check("time is up: boss and ovens disappear", Boss.state() == nil and #arena:GetChildren() == 0)
		Core.root, Core.playerCount, Core.Remotes.Fx, Core.notifyAll = oldRoot, oldCount, oldFx, oldAll
		table.clear(Core.sessions)
		for k, v in oldSessions do Core.sessions[k] = v end
	end
	local rains, bosses = 0, 0
	Rain.paidRain = function() rains += 1 end
	Boss.spawn = function() bosses += 1 end
	Plot.refresh = function() end
	Mon.init()
	local buyer = player(60)
	local b = Core.newSession(buyer, (DA.load(buyer)))
	b.restricted = false
	Core.sessions[buyer] = b
	local function receipt(key, pid) return Mon.processReceipt({ PlayerId = 60, ProductId = Monet.Products[key].id, PurchaseId = pid }) end
	local function saved() return HttpService:JSONDecode(db.User_60).data end
	check("receipt for an absent player waits", receipt("BossTokenPack5", "p0") == NY)
	testPlayers[60] = buyer
	check("unknown product id waits", Mon.processReceipt({ PlayerId = 60, ProductId = 5, PurchaseId = "p0" }) == NY)
	check("a purchase is granted and saved", receipt("BossTokenPack5", "p1") == G and b.data.tokens == 5 and saved().tokens == 5 and table.find(saved().receipts, "p1") ~= nil)
	check("the same receipt again is confirmed, not granted twice", receipt("BossTokenPack5", "p1") == G and b.data.tokens == 5)
	failRate = 1
	local first = receipt("SafeToastTicket", "p2")
	local rainFirst = receipt("ServerCroissantRain", "p3")
	check("DataStore down: not confirmed, no server effect yet", first == NY and rainFirst == NY and rains == 0)
	failRate = 0
	check("the retry confirms and grants once", receipt("SafeToastTicket", "p2") == G and b.data.tickets == 1 and receipt("SafeToastTicket", "p2") == G and b.data.tickets == 1)
	check("the server effect runs once, on the retry", receipt("ServerCroissantRain", "p3") == G and receipt("ServerCroissantRain", "p3") == G and rains == 1 and next(b.data.pendingEffects) == nil)
	-- the player leaves before a confirmation and comes back on another server
	failRate = 1
	check("leaving in the middle: not confirmed", receipt("SpawnBossNow", "p4") == NY)
	failRate = 0
	DA.save(60, true)
	b = Core.newSession(buyer, (DA.load(buyer)))
	b.restricted = false
	Core.sessions[buyer] = b
	check("after the rejoin the boss is delivered once", receipt("SpawnBossNow", "p4") == G and receipt("SpawnBossNow", "p4") == G and bosses == 1)
	local busyOnes = 0
	for _ = 1, 5 do task.spawn(function() if receipt("CrumbsS", "p5") == G then busyOnes += 1 end end) end
	local wait0 = os.clock()
	repeat task.wait() until busyOnes == 5 or os.clock() - wait0 > 5
	check("five calls at once for one receipt: one pack", busyOnes == 5 and b.data.crumbs == Config.START_CRUMBS + Monet.Products.CrumbsS.crumbs, b.data.crumbs)
	check("expansion: first one unlocks 12 slots", receipt("ExtraPlotExpansion", "p6") == G and b.data.expansion == true)
	local tokens = b.data.tokens
	check("expansion: the prompt is refused when owned", Core.actions.BuyProduct(b, "ExtraPlotExpansion") == false and Mon.prompted == nil)
	check("expansion: a forced second receipt pays 10 tokens instead", receipt("ExtraPlotExpansion", "p7") == G and b.data.tokens == tokens + 10)
	local before = count(b.data.skins)
	receipt("DailySkin1", "p8") receipt("DailySkin1", "p9")
	tokens = b.data.tokens
	check("daily skin: two receipts give two different skins", count(b.data.skins) == before + 2)
	check("daily skin: a third one pays tokens", receipt("DailySkin1", "p10") == G and count(b.data.skins) == before + 2 and b.data.tokens == tokens + 10)
	b.restricted = true
	check("regional policy blocks paid random items", Core.actions.BuyProduct(b, "MutationReroll") == false and Mon.prompted == nil)
	b.restricted = false
	check("a normal product opens the Roblox prompt", Core.actions.BuyProduct(b, "InstantWash") == true and Mon.prompted == Monet.Products.InstantWash.id)
	-- hidden pigeons and the secret shop
	local Secret = require(A.SecretSystem)
	Secret.init(live)
	Plot.teleport = function() return true end
	check("secret price is refused before every pigeon is found", Core.actions.BuyPass(b, "DoubleCrumbs", true) == false and not b.passes.DoubleCrumbs)
	local crumbs = b.data.crumbs
	Core.farAway = true
	check("a hidden pigeon cannot be taken from far away", Core.actions.FindPigeon(b, 1) == false)
	Core.farAway = false
	for i = 1, Config.SECRET_PIGEONS do Core.actions.FindPigeon(b, i) end
	check("each hidden pigeon pays once, bad numbers refused", Core.actions.FindPigeon(b, 1) == false and Core.actions.FindPigeon(b, 99) == false and Core.actions.FindPigeon(b, "1") == false
		and Config.secretOpen(b.data.found) and b.data.crumbs == crumbs + Config.SECRET_PIGEONS * Config.SECRET_REWARD)
	Core.farAway = true
	check("secret price needs the player at the secret shop", Core.actions.BuyPass(b, "DoubleCrumbs", true) == false and not b.passes.DoubleCrumbs)
	Core.farAway = false
	check("secret shop sells the pass once", Core.actions.BuyPass(b, "DoubleCrumbs", true) == true and b.passes.DoubleCrumbs and Core.actions.BuyPass(b, "DoubleCrumbs") == false)
	b.passes.DoubleCrumbs = nil
	b.data.pigeons.w = { s = "cool", e = false, b = true }
	Core.actions.BuyProduct(b, "InstantWash", "w")
	local washes = b.data.washes
	check("Instant Wash cleans the pigeon it was bought for", receipt("InstantWash", "p11") == G and not b.data.pigeons.w.b and b.data.washes == washes)
	check("Instant Wash without a burnt pigeon becomes a credit", receipt("InstantWash", "p12") == G and b.data.washes == washes + 1)
	Mon.prompted = nil
	Core.Global:SetAttribute("BossMax", 900)
	check("Spawn Boss is not sold while the boss is here", Core.actions.BuyProduct(b, "SpawnBossNow") ~= true and Mon.prompted == nil)
	Core.Global:SetAttribute("BossMax", 0)
	Core.sessions[buyer] = nil
	local late
	task.spawn(function() late = receipt("BossTokenPack5", "p13") end)
	task.wait(0.3)
	local early = late
	Core.sessions[buyer] = b
	local since = os.clock()
	repeat task.wait() until late or os.clock() - since > 5
	check("a receipt at join waits for the profile", early == nil and late == G)
	b.data.pigeons = { x = { s = "deleted_species" }, y = { s = "cool", m = "deleted_mutation" } }
	DA.save(60)
	local again = DA.load(buyer)
	check("same-server rejoin: unknown pigeons and mutations are dropped", again and not again.pigeons.x and again.pigeons.y and not again.pigeons.y.m)
	check("the old session cannot save over the new one", DA.save(60, true, b.data) == false)
end, debug.traceback)
if not ok then check("test run", false, err) end

shared.Parent = nil
oldShared.Parent = RS
folder:Destroy()
_G.PigeonMockStore, _G.PigeonTestPlayers = nil, nil
return table.concat(out, "\n") .. ("\n%d checks, %d failed"):format(#out, failed)
