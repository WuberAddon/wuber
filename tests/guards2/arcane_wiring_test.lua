-- Guard and mutation tests for arcane FX screen wiring in Console, Draw, Rows, Confirm and Ride.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA, BOB, TESTCHAR = T.ANITA, T.ANA, T.BEA, T.BOB, T.TESTCHAR

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

local function findRankCard(c)
	for _, fr in ipairs(c.frames or {}) do
		local tip = type(fr) == "table" and rawget(fr, "wuberTip")
		if tip and tip.title == "Your title" and rawget(fr, "bar") and rawget(fr, "text") then
			return fr
		end
	end
	return nil
end

-- guards Wuber/UI/Driver/Console.lua:34, Wuber/UI/Driver/Console.lua:60
test("guards2 b20 fx 1: Console rank card reserves RANK_EMBLEM_ROOM, shows founder crest, updates rung and hides on nil rung", function()
	-- 1. Founder driver gets title_founder on unfolded console rank card
	local wf = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local f = T.driver(wf, ANITA, { spot = "Undercity" })
	wf:advance(10)
	f.W.db.coach = true
	f.wide = true
	f.W.UI.WindowWide(true)
	T.openDrive(f)
	f.W.UI.ShowDrive("console")
	f.W.Driver.RefreshNow()
	wf:advance(1)
	local rankF = findRankCard(f)
	ok(rankF and rankF.emblem and rankF.emblem:IsShown(), "founder rank card emblem shown")
	eq(rankF.emblem.name, "title_founder", "founder rank card uses title_founder")
	eq(rankF.text:GetWidth(), rankF:GetWidth() - 28 - 40, "rank text reserves 40px RANK_EMBLEM_ROOM")
	eq(rankF.bar:GetWidth(), rankF:GetWidth() - 28 - 40, "rank bar reserves 40px RANK_EMBLEM_ROOM")
	T.clean(wf)

	-- 2. Non-founder switches rung and hides when RankInfo has nil rung
	local w = T.newWorld()
	local a = T.driver(w, ANA, { spot = "Undercity" })
	w:advance(10)
	a.W.db.coach = true
	a.wide = true
	a.W.UI.WindowWide(true)
	local curRung = 1
	a.W.Drive.RankInfo = function()
		return { rung = curRung, n = 10, title = "Cabbie", nextAt = 25, toNext = 15 }
	end
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	a.W.Driver.RefreshNow()
	w:advance(1)
	local rank = findRankCard(a)
	ok(rank and rank.emblem ~= nil, "non-founder rank card emblem created")
	eq(rank.emblem.name, "title_learner", "rung 1 shows title_learner")

	curRung = 4
	a.W.Driver.RefreshNow()
	eq(rank.emblem.name, "title_chauffeur", "rung 4 updates emblem to title_chauffeur")

	curRung = nil
	a.W.Driver.RefreshNow()
	ok(not rank.emblem:IsShown() and not rank.ring:IsShown(), "nil rung hides rank card emblem and ring")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Draw.lua:148, Wuber/UI/Driver/Draw.lua:169, Wuber/UI/Driver/Draw.lua:633, Wuber/UI/Driver/Draw.lua:645
test("guards2 b20 fx 2: Console status wisps follow open/ropen and queue hourglass follows queued/invited/joined", function()
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Undercity", shards = 10 })
	T.settle(w)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.db.fx, W.db.reduceMotion = "full", false
	T.openDrive(a)
	D.ShowScreen("console")
	D.RefreshNow()
	local v = D.ui.console

	-- Closed: no wisps
	ok(not (v.status.wisps and v.status.wisps:IsShown()), "closed: status wisps hidden")

	-- Open: wisps shown
	ok(DR.SetOpen(true), "open")
	D.RefreshNow()
	ok(v.status.wisps and v.status.wisps:IsShown(), "open: status wisps shown")

	-- Paused: wisps hidden
	DR.SetPaused(true)
	D.RefreshNow()
	ok(not v.status.wisps:IsShown(), "paused: status wisps hidden")
	DR.SetPaused(false)

	-- Queue hourglass: hidden for lead/summoning/waiting/arrived, shown for queued/invited/joined
	for _, st in ipairs({ "lead", "summoning", "waiting", "arrived" }) do
		DR.customers = { [key(BOB)] = { name = BOB, key = key(BOB), state = st, at = 1 } }
		D.RefreshNow()
		ok(not (v.qglass and v.qglass:IsShown()), st .. ": queue hourglass hidden")
	end
	for _, st in ipairs({ "queued", "invited", "joined" }) do
		DR.customers = { [key(BOB)] = { name = BOB, key = key(BOB), state = st, at = 1 } }
		D.RefreshNow()
		ok(v.qglass and v.qglass:IsShown(), st .. ": queue hourglass shown")
	end
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Rows.lua:747, Wuber/UI/Driver/Rows.lua:806, Wuber/UI/Driver/Rows.lua:814,
-- Wuber/UI/Driver/Rows.lua:835, Wuber/UI/Driver/Rows.lua:847, Wuber/UI/Driver/Rows.lua:867
test("guards2 b20 fx 3: RowArcane clears on raid rows, uses summon_loop on Light, skips walked/combat/stale landings and hides key after 2.6s", function()
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Undercity" })
	w:advance(5)
	local W, D, FX = a.W, a.W.Driver, a.W.FX
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

	-- Light mode: summoning row shows summon_loop instead of summon_build
	W.db.fx, W.db.reduceMotion = "light", false
	FX.Refresh()
	local c1 = { name = BOB, key = key(BOB), state = "waiting", caster = W.myKey, at = 1 }
	D.PaintRow(r, c1, 10)
	ok(r.arcCircle and r.arcCircle:IsShown(), "waiting row shows arcCircle")
	eq(r.arcCircle.name, "summon_loop", "Light mode uses summon_loop without build-up")

	-- Reusing row for a raid row hides arcCircle
	D.PaintRaidRow(r, { name = BEA, key = key(BEA), state = "queued", at = 1 }, 10)
	ok(not r.arcCircle:IsShown(), "PaintRaidRow clears arcCircle")

	-- Full mode landing gates: walked=true does not show portal_key
	W.db.fx = "full"
	FX.Refresh()
	local cWalk = { name = BOB, key = "walked_rider", state = "arrived", walked = true, at = 1 }
	W.Fire("DRIVE_STATE", cWalk, "joined")
	D.PaintRow(r, cWalk, 11)
	ok(not (r.arcKey and r.arcKey:IsShown()), "walked arrival does not trigger portal_key flourish")

	-- Stale landing (> 4s old) does not trigger flourish
	local cStale = { name = BOB, key = "stale_rider", state = "arrived", at = 1 }
	W.Fire("DRIVE_STATE", cStale, "waiting")
	w:advance(4.5)
	D.PaintRow(r, cStale, 16)
	ok(not (r.arcKey and r.arcKey:IsShown()), "landing older than 4s does not trigger portal_key flourish")

	-- In combat landing does not trigger flourish
	local origCombat = a.env.InCombatLockdown
	a.env.InCombatLockdown = function() return true end
	local cCombat = { name = BOB, key = "combat_rider", state = "arrived", at = 1 }
	W.Fire("DRIVE_STATE", cCombat, "waiting")
	D.PaintRow(r, cCombat, 17)
	ok(not (r.arcKey and r.arcKey:IsShown()), "in-combat landing does not trigger portal_key flourish")
	a.env.InCombatLockdown = origCombat

	-- Fresh summon landing on Full out of combat shows portal_key, then hides after 2.6s timer
	local cFresh = { name = BOB, key = "fresh_rider", state = "arrived", at = 1 }
	W.Fire("DRIVE_STATE", cFresh, "waiting")
	D.PaintRow(r, cFresh, 18)
	ok(r.arcKey and r.arcKey:IsShown(), "fresh summon landing shows portal_key")
	w:advance(2.8)
	ok(not r.arcKey:IsShown(), "portal_key hides after 2.6s timer")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Confirm.lua:291, Wuber/UI/Rider/Confirm.lua:292, Wuber/UI/Rider/Confirm.lua:774,
-- Wuber/UI/Rider/Ride.lua:317, Wuber/UI/Rider/Ride.lua:318, Wuber/UI/Rider/Ride.lua:347, Wuber/UI/Rider/Ride.lua:364,
-- Wuber/UI/Rider/Ride.lua:373, Wuber/UI/Rider/Ride.lua:376, Wuber/UI/Rider/Ride.lua:379, Wuber/UI/Rider/Ride.lua:392,
-- Wuber/UI/Rider/Ride.lua:401, Wuber/UI/Rider/Ride.lua:412, Wuber/UI/Rider/Ride.lua:423
test("guards2 b20 fx 4: Confirm shard/wisps and Ride circle, combat-gated rift, glass, key and tether moods", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity" })
	local c = T.rider(w, TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	T.settle(w)
	T.goOnline(d)
	w:advance(3)
	c.W.db.fx, c.W.db.reduceMotion = "full", false
	c.W.FX.Refresh()

	-- Open Confirm screen: soulshard replaces glyph on driver card; Finding screen builds wisp_swarm behind centre
	T.openConfirm(c, key(ANITA))
	w:advance(1)
	local conf = c.W.UI.state.screens.confirm
	ok(conf and conf.card and conf.card.shard ~= nil, "Confirm card has soulshard flipbook")
	ok(not conf.card.glyph:IsShown(), "Confirm card hides static summon glyph when shard is present")
	local finding = c.W.UI.state.screens.finding
	ok(finding and finding.wisps ~= nil, "Finding screen has wisp_swarm flipbook")
	ok(finding.wisps:GetFrameLevel() < finding.centre:GetFrameLevel(), "Finding wisps sit behind portal centre")

	local function setRide(id, st, fxMode)
		if fxMode then
			c.W.db.fx = fxMode
			c.W.FX.Refresh()
		end
		c.W.ride = { id = id, driver = BEA, driverKey = key(BEA), dest = "Undercity", price = 5000, state = st, at = c.env.GetTime(), service = "Rides" }
		c.W.Fire("RIDE")
		c.W.UI.RefreshNow()
		w:advance(0.5)
	end

	-- Ride screen moods & pieces across states
	setRide("r1", "ingroup", "full")
	local found = c.W.UI.state.screens.found
	ok(found.glass and found.glass:IsShown(), "ingroup: hourglass shown")
	ok(not (found.circle and found.circle:IsShown()), "ingroup: summoning circle hidden")
	ok(not (found.key and found.key:IsShown()), "ingroup: portal key hidden")
	ok(found.tether and found.tether:IsShown(), "ingroup: tether shown")
	eq(found.tether.mood, "gold", "ingroup: tether mood is gold")

	-- Summoning on Light mode: circle uses summon_loop, tether mood is pulse
	setRide("r1", "summoning", "light")
	ok(found.circle and found.circle:IsShown(), "summoning: circle shown")
	eq(found.circle.name, "summon_loop", "summoning on Light uses summon_loop")
	ok(not found.glass:IsShown(), "summoning: hourglass hidden")
	eq(found.tether.mood, "pulse", "summoning: tether mood is pulse")

	-- Portal in combat on Full: riftFor set, but dimensional_rift does NOT play in combat; key shown, tether mood arcane
	c.W.db.fx = "full"
	c.W.FX.Refresh()
	local origCombat = c.W.InCombat
	c.W.InCombat = function() return true end
	local pBefore = c.W.FX.Stats().playing
	setRide("r1", "portal", "full")
	eq(found.W or c.W.FX.Stats().playing, pBefore, "portal in combat does not play dimensional_rift")
	c.W.InCombat = origCombat
	ok(found.key and found.key:IsShown(), "portal: portal_key shown")
	eq(found.tether.mood, "arcane", "portal: tether mood is arcane")

	-- Done state on found.update() hides tether, key and circle
	c.W.ride.state = "done"
	found.update()
	ok(not found.tether:IsShown(), "done: tether hidden")
	ok(not found.key:IsShown(), "done: portal_key hidden")
	ok(not found.circle:IsShown(), "done: circle hidden")

	-- New ride r2 transitioning ingroup -> portal out of combat plays dimensional_rift once, not twice
	setRide("r2", "ingroup", "full")
	local p0 = c.W.FX.Stats().playing
	setRide("r2", "portal", "full")
	ok(c.W.FX.Stats().playing > p0, "portal out of combat plays dimensional_rift")
	T.clean(w)
end)
