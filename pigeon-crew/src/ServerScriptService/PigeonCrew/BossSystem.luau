-- BossSystem: four bosses that take turns. Each one is protected until the players finish its own job
-- (smash, squash, pads in order, carry), then it is open to the baguette for a while, then the job starts again.
-- HP and the size of the job scale with 1-50 players. All positions and progress are checked here; clients only draw.
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local MB = require(game:GetService("ReplicatedStorage").Shared.ModelBuilder)
local Core = require(script.Parent.Core)

local M = {}
local boss -- { kind, def, model, hp, max, damage = { [player] = n }, endsAt, open, openUntil, goals, done, need, attackAt, zones }
local queued, spawnAt = 0, 0
local turn = 0
local dynamic
local V = Vector3.new

local function set(name, value) Core.Global:SetAttribute(name, value) end
local function flat(p) return V(p.X, 0, p.Z) end
local function nextKind() return Config.BossOrder[turn % #Config.BossOrder + 1] end
local function root(player)
	local r = Core.root(player)
	return if r and flat(r.Position).Magnitude < Config.BOSS_ARENA and r.Position.Y < 30 then r else nil
end

local function dropBomb(s)
	if not s.bomb then return end
	if typeof(s.bomb) == "Instance" then s.bomb:Destroy() end
	s.bomb = nil
	s.player:SetAttribute("BossBomb", nil)
end

local function clearGoals()
	for _, g in boss.goals do g.model:Destroy() end
	boss.goals = {}
	for _, s in Core.sessions do dropBomb(s) end
end

local function clear()
	if not boss then return end
	clearGoals()
	boss.model:Destroy()
	boss = nil
	set("BossMax", 0)
end

local function finish(killed)
	local b = boss
	if not b then return end
	clear()
	turn += 1
	set("NextBossKind", nextKind())
	set("NextBoss", Core.now() + Config.BOSS_INTERVAL)
	spawnAt = os.clock() + 5
	if not killed then
		Core.notifyAll(b.def.name .. " got away!", "bad")
		return
	end
	local ranking = {}
	for player, dmg in b.damage do
		if Core.sessions[player] and dmg >= b.max * 0.005 then table.insert(ranking, { player = player, dmg = dmg }) end
	end
	table.sort(ranking, function(x, y) return x.dmg > y.dmg end)
	local top = {}
	for i = 1, math.min(3, #ranking) do top[i] = { ranking[i].player.DisplayName, math.floor(ranking[i].dmg) } end
	for i, r in ranking do
		local s = Core.sessions[r.player]
		local tokens = if i <= 3 then 3 else 2
		s.data.tokens += tokens
		s.data.stats.bossDamage += math.floor(r.dmg)
		local crumbs = Core.addCrumbs(s, math.max(400, Core.income(s) * 60))
		Core.Remotes.Fx:FireClient(r.player, "BossResult", { kind = b.kind, top = top, place = i, tokens = tokens, crumbs = crumbs })
		Core.touch(s)
	end
	Core.notifyAll(b.def.name .. " is defeated!", "event")
end

local function damage(s, n)
	boss.hp -= n
	boss.damage[s.player] = (boss.damage[s.player] or 0) + n
	set("BossHp", math.max(0, math.ceil(boss.hp)))
	if boss.hp <= 0 then finish(true) end
end

------------------------------------------------------------------- the job
local function addGoal(kind, model, angle, radius, extra)
	model:PivotTo(CFrame.lookAt(V(math.sin(angle) * radius, 0.35, math.cos(angle) * radius), V(0, 0.35, 0)))
	model:AddTag("BossGoal")
	model.Parent = dynamic
	local g = extra or {}
	g.kind, g.model, g.pos = kind, model, model:GetPivot().Position
	table.insert(boss.goals, g)
	return g
end

local function showNextPad()
	for _, g in boss.goals do
		local active = g.order == boss.done + 1
		g.model:SetAttribute("Active", active)
		g.model.Pad.Color = if g.order <= boss.done then Color3.fromRGB(64, 214, 96) elseif active then Color3.fromRGB(255, 214, 40) else Color3.fromRGB(90, 80, 150)
	end
end

local function guard()
	clearGoals()
	local def, n = boss.def, Config.bossGoals(boss.kind, Core.playerCount())
	boss.open, boss.done, boss.need = false, 0, n
	boss.model:SetAttribute("Open", false)
	MB.bossOpen(boss.model, false)
	set("BossOpen", false)
	set("BossDone", 0)
	set("BossNeed", n)
	local a0 = math.random() * math.pi * 2
	if def.goal == "carry" then
		addGoal("cannon", MB.BossCannon(), a0, 33)
		for i = 1, 3 do addGoal("ammo", MB.BombCrate(), a0 + math.pi * 0.5 * i, 37) end
		return
	end
	local order = {}
	for i = 1, n do order[i] = i end
	for i = n, 2, -1 do -- shuffled, so the pad after next is somewhere else in the arena
		local k = math.random(i)
		order[i], order[k] = order[k], order[i]
	end
	for i = 1, n do
		local a, r = a0 + i / n * math.pi * 2, 28 + i % 2 * 8
		if def.goal == "smash" then addGoal("oven", MB.BossOven(), a, r, { hits = Config.BOSS_OVEN_HITS })
		elseif def.goal == "squash" then addGoal("blob", MB.JellyBlob(i), a, r)
		else addGoal("pad", MB.BossPad(order[i]), a, r, { order = order[i] }) end
	end
	if def.goal == "order" then showNextPad() end
end

local function progress(s)
	boss.done += 1
	set("BossDone", boss.done)
	local this = boss
	damage(s, boss.max * Config.BOSS_JOB_DAMAGE / boss.need) -- helping counts like hitting
	if boss ~= this then return end
	if boss.done < boss.need then
		if boss.def.goal == "order" then showNextPad() end
		return
	end
	clearGoals()
	boss.open, boss.openUntil = true, os.clock() + Config.BOSS_OPEN
	boss.model:SetAttribute("Open", true)
	MB.bossOpen(boss.model, true)
	set("BossOpenUntil", Core.now() + Config.BOSS_OPEN)
	set("BossOpen", true)
end

local function removeGoal(g)
	table.remove(boss.goals, table.find(boss.goals, g))
	Core.Remotes.Fx:FireAllClients("BossPop", g.pos)
	g.model:Destroy()
end

local function checkPlayer(s)
	local r = root(s.player)
	if not r then return dropBomb(s) end
	local pos = flat(r.Position)
	for _, g in boss.goals do
		local d = (pos - flat(g.pos)).Magnitude
		if g.kind == "blob" and d < 5 and r.Position.Y < 9 then
			removeGoal(g)
			return progress(s)
		elseif g.kind == "pad" and d < 5.5 and g.order == boss.done + 1 then
			Core.Remotes.Fx:FireAllClients("BossPop", g.pos)
			return progress(s)
		elseif g.kind == "ammo" and d < 7 and not s.bomb then
			local head = s.player.Character and s.player.Character:FindFirstChild("Head")
			s.bomb = if head then MB.carryBomb(head) else true
			s.player:SetAttribute("BossBomb", true)
			return
		elseif g.kind == "cannon" and d < 8.5 and s.bomb then
			dropBomb(s)
			Core.Remotes.Fx:FireAllClients("BossShot", g.pos)
			return progress(s)
		end
	end
end

------------------------------------------------------------------- attacks: circles on the ground that can be dodged
local function around(r)
	local a = math.random() * math.pi * 2
	return V(math.sin(a) * r, 0, math.cos(a) * r)
end

local function makeZones()
	if boss.open then return { { V(0, 0, 0), 20 } } end
	local zones, targets = {}, {}
	for player in Core.sessions do
		local r = root(player)
		if r then table.insert(targets, flat(r.Position)) end
	end
	local style = boss.def.attack
	if style == "ring" then
		table.insert(zones, { V(0, 0, 0), 20 })
		for i = 1, math.min(5, #targets) do table.insert(zones, { targets[math.random(#targets)], 7 }) end
	elseif style == "puddles" then
		for _ = 1, 7 do table.insert(zones, { around(math.random(20, 40)), 7 }) end
	elseif style == "line" then
		local dir, side = around(1), around(math.random(0, 14))
		for k = -3, 3 do table.insert(zones, { dir * k * 12 + side, 6.5 }) end
	else -- aimed
		for i = 1, math.min(10, #targets) do table.insert(zones, { targets[math.random(#targets)], 7 }) end
		for _ = 1, 2 do table.insert(zones, { around(30), 7 }) end
	end
	return zones
end

local function land(zones)
	for player, s in Core.sessions do
		local r = root(player)
		if r and r.Position.Y < 12 then
			for _, z in zones do
				local off = flat(r.Position) - z[1]
				if off.Magnitude < z[2] then
					dropBomb(s)
					local dir = if flat(r.Position).Magnitude > 1 then flat(r.Position).Unit else Vector3.zAxis
					Core.Remotes.Fx:FireClient(player, "Knock", dir * 60 + V(0, 34, 0))
					break
				end
			end
		end
	end
end

------------------------------------------------------------------- life cycle
function M.spawn(kind)
	if boss then queued += 1 return end
	kind = kind or nextKind()
	local def = Config.Bosses[kind]
	local hp = Config.bossHealth(Core.playerCount())
	local model = MB[def.model]()
	model:PivotTo(CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.pi, 0))
	model:AddTag("Boss")
	model.Parent = dynamic
	boss = { kind = kind, def = def, model = model, hp = hp, max = hp, damage = {}, goals = {}, endsAt = os.clock() + Config.BOSS_DURATION, attackAt = os.clock() + 6 }
	set("BossKind", kind)
	set("BossHp", hp)
	set("BossEnds", Core.now() + Config.BOSS_DURATION)
	guard()
	set("BossMax", hp)
	Core.notifyAll(def.name .. " is at the Plaza! " .. def.tip, "event")
end

function M.tick()
	if not boss then
		if queued > 0 and os.clock() >= spawnAt then
			queued -= 1
			M.spawn()
		end
		return
	end
	local t = os.clock()
	if t > boss.endsAt then return finish(false) end
	if boss.open and t > boss.openUntil then guard() end
	if not boss.open then
		for _, s in Core.sessions do
			checkPlayer(s)
			if not boss or boss.open then break end
		end
	end
	if not boss then return end
	if boss.zones and t >= boss.landAt then
		land(boss.zones)
		boss.zones = nil
	elseif not boss.zones and t >= boss.attackAt then
		boss.zones, boss.landAt = makeZones(), t + Config.BOSS_WARN
		boss.attackAt = t + (if boss.open then 7 else 5)
		Core.Remotes.Fx:FireAllClients("BossZones", boss.zones)
	end
end

function M.hit(s, pos, dmg)
	if not boss then return end
	if not boss.open then
		for _, g in boss.goals do
			if g.kind == "oven" and (flat(pos) - flat(g.pos)).Magnitude < 10 then
				g.hits -= 1
				g.model:SetAttribute("Hits", g.hits)
				if g.hits <= 0 then
					removeGoal(g)
					progress(s)
				end
				return
			end
		end
	end
	if flat(pos).Magnitude > 17 or pos.Y > 30 then return end
	if boss.open then return damage(s, dmg) end
	if os.clock() > (s.blockedAt or 0) then -- say why nothing happens, but not on every slap
		s.blockedAt = os.clock() + 4
		Core.notify(s.player, "Protected! " .. boss.def.tip, "info")
	end
end

function M.state() return boss end

function M.init(map)
	dynamic = map.Dynamic
	turn = math.random(0, #Config.BossOrder - 1)
	set("NextBossKind", nextKind())
	set("NextBoss", Core.now() + Config.BOSS_INTERVAL)
	set("BossMax", 0)
	task.spawn(function()
		while dynamic.Parent do
			task.wait(0.15)
			local ok, err = pcall(M.tick)
			if not ok then
				warn("[Boss] " .. tostring(err))
				pcall(clear)
				set("NextBoss", Core.now() + Config.BOSS_INTERVAL)
			end
			if not boss and queued == 0 and Core.now() >= Core.Global:GetAttribute("NextBoss") then M.spawn() end
		end
	end)
end

function M.onLeave(s)
	dropBomb(s)
	if boss then boss.damage[s.player] = nil end
end

return M
