-- Drivers can only list when their crew is ready (2.4.8, the maintainer's decision): a rider is summoned to the
-- driver's place and brings nobody, so in sell mode a driver opens only with at least 3 people in their own group
-- who can click the ritual portal (the caster and 2 crew members in the group). Raid mode is unchanged. Old tests
-- drive solo (the harness keeps the rule off); these tests switch it on with client.crewRule = true.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local LINE = "Open needs 2 others in your group to click the portal: invite them from Crew."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

-- a driver (Warlock by default) with crew entries for the given names (no Wuber there: plain helpers or
-- Warlocks), the crew bots in the world; grouped with the names in o.group
local function setup(o)
	o = o or {}
	local crew = {}
	for _, m in ipairs(o.crew or {}) do crew[#crew + 1] = { name = m[1], role = m[2] or "helper", app = false } end
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew, runner = o.runner or nil,
		summoners = o.summoners or nil, mode = o.mode } }
	local a = w:addClient(ANA, { spot = SPOT, class = o.class or "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	for _, m in ipairs(o.crew or {}) do w:addBot(m[1], { spot = SPOT, class = m[2] == "lock" and "WARLOCK" or "MAGE" }) end
	T.settle(w)
	if o.group then w:group(o.group) end
	w:advance(2)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	return w, a, DR
end

local function say(w, faction, text, name, accepts)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = accepts == true, faction = faction }) end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
	return name
end

local function faction(a) return (a.player and a.player.faction) or "Horde" end

local function hasLine(DR, text, want)
	for _, l in ipairs(DR.Readiness()) do
		if l.text == text and l.ok == want then return true end
	end
	return false
end

test("crew ready 1: a solo driver cannot open; the reason is crew and the screens say what to do", function()
	local w, a, DR = setup({})
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "solo: Open refused")
	eq(why, "crew", "the reason is crew")
	eq(DR.IsOpen(), false, "still closed")
	eq(DR.CREW_LINE, LINE, "the one plain line")
	eq(a.W.Driver.OPEN_WHY.crew, LINE, "a refused Open click says it")
	ok(hasLine(DR, "2 clickers to go", false), "the Ready checklist has it as a not-ready line")
	eq(DR.Ready(), false, "not ready")
	local plan = DR.Plan()
	eq(plan.title, "Closed", "the Drive screen: closed")
	eq(plan.sub, LINE, "and why Open is disabled, with what to do")
	eq(plan.here or LINE, LINE, "in the Drive tab too")
	eq(DR.NetBeacon(), nil, "not listed")
	eq(DR.AdvertDue(), false, "no advert")
	T.clean(w)
end)

test("crew ready 2: a driver with 2 crew members in the group opens and takes riders", function()
	local w, a, DR = setup({ crew = { { BEA }, { CAL } }, group = { ANA, BEA, CAL } })
	eq(DR.CrewShort(), false, "3 in the group who can click")
	ok(DR.SetOpen(true), "crew of 3: Open")
	ok(DR.IsOpen(), "open")
	eq(DR.AutoPauseReason(), nil, "no pause")
	ok(DR.NetBeacon() ~= nil, "listed")
	eq(invitesTo(w, say(w, faction(a), "lf port uc", "Pat One")), 1, "a public asker is invited")
	T.clean(w)
end)

test("crew ready 3: crew in the list but only one in the group: still refused", function()
	local w, a, DR = setup({ crew = { { BEA }, { CAL } }, group = { ANA, BEA } })
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "2 of 3 in the group: refused")
	eq(why, "crew")
	ok(hasLine(DR, "1 clicker to go", false), "the checklist says why")
	T.clean(w)
end)

test("crew ready 4: a crew member leaves while open: listing and new riders stop, the ride going on finishes; back: open again by itself", function()
	local w, a, DR = setup({ crew = { { BEA }, { CAL } }, group = { ANA, BEA, CAL } })
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	-- a rider who is taken now (joins the group)
	say(w, faction(a), "lf port uc", "Rae Going", true)
	w:advance(3)
	local rider = DR.customers[key("Rae Going")]
	ok(rider ~= nil, "the rider is taken")
	local state = rider and rider.state
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	eq(DR.AutoPauseLine(), "Paused: crew not complete", "the Drive screen says so")
	ok(DR.IsOpen(), "still open (no click needed later)")
	ok(DR.Selling(), "the ride going on carries on")
	ok(DR.customers[key("Rae Going")] ~= nil, "the rider already taken stays")
	eq(DR.customers[key("Rae Going")] and DR.customers[key("Rae Going")].state, state, "and keeps their place in the ride")
	local b = DR.NetBeacon()
	ok(b == nil or b.state == "paused", "not listed as open to new riders")
	eq(DR.AdvertDue(), false, "no advert")
	eq(invitesTo(w, say(w, faction(a), "lf port uc", "Pat Late")), 0, "a new public asker is not invited")
	eq(#w:whispersTo("Pat Late", "reply"), 0, "nor whispered")
	local plan = DR.Plan()
	ok(tostring(plan.title):find("Rae", 1, true), "the ride going on is still the next step: " .. tostring(plan.title))
	-- the crew is back
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "crew back: no pause")
	ok(DR.IsOpen(), "open again, no click")
	eq(invitesTo(w, say(w, faction(a), "lf port uc", "Pat Back")), 1, "a new asker is invited again")
	T.clean(w)
end)

test("crew ready 5: raid mode is unchanged (the raid, not the crew)", function()
	local w, a, DR = setup({ mode = "raid" })
	eq(DR.Mode(), "raid", "raid mode")
	eq(DR.CrewShort(), false, "no crew rule in raid mode")
	local _, why = DR.SetOpen(true)
	ok(why ~= "crew", "Start is never refused for the crew")
	T.clean(w)
end)

test("crew ready 6: a non-Warlock runner with a Warlock crew opens as today", function()
	local w, a, DR = setup({ class = "MAGE", runner = true, summoners = { BEA },
		crew = { { BEA, "lock" }, { CAL } }, group = { ANA, BEA, CAL } })
	eq(DR.Role(), "driver", "the runner")
	ok(DR.SetOpen(true), "runner + Warlock + helper in the group: Open")
	DR.SetOpen(false)
	w:leave(CAL)
	w:advance(1.5)
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "runner + Warlock only: refused")
	eq(why, "crew")
	T.clean(w)
end)

test("crew ready 7: a driver with team = 1 saved keeps the setting and cannot open until the crew is there", function()
	local w, a, DR = setup({})
	a.W.db.team = 1
	local _, why = DR.SetOpen(true)
	eq(why, "crew", "refused")
	eq(a.W.db.team, 1, "nothing wiped")
	T.clean(w)
end)

test("crew ready 9: the always-a-way-out promise: Open disabled says why and what to do", function()
	local Hunt = dofile(T.dir .. "/hunt/lib.lua")
	Hunt.init({})
	local res = Hunt.runPromise("nowayout.open_disabled_says_why", { role = "warlock", ride = "none" }, 1, { always = false })
	eq(res.status, "pass", tostring(res.seen or res.detail or res.status))
end)

test("crew ready 8: the solo texts changed", function()
	local function src(p)
		local f = assert(io.open(p, "r"))
		local s = f:read("*a")
		f:close()
		return s
	end
	local NEW = "You need two others in your group to click the portal before you can open."
	local ready, wiz, crew = src("Wuber/Drive/Ready.lua"), src("Wuber/UI/Driver/Wizard.lua"), src("Wuber/UI/Driver/Crew.lua")
	ok(not ready:find("Driving alone: riders bring 2 clickers.", 1, true), "Ready: the old solo line is gone")
	ok(not wiz:find("Riders bring two friends to click", 1, true), "Wizard: the old solo tip is gone")
	ok(wiz:find('"You need %d clicker", "You need %d clickers"', 1, true), "Wizard: how many are missing (3.0.0: the one page says it)")
	ok(not wiz:find("Riders bring two to click.", 1, true), "Wizard: the old Just me card line is gone")
	ok(wiz:find("Invite friends or your own characters to your group.", 1, true), "Wizard: and how to get them")
	ok(not crew:find("Riders bring two friends to click", 1, true), "Crew: the old solo line is gone")
	ok(crew:find(NEW, 1, true), "Crew: the new sentence")
end)

test("crew ready 10: automatic pause sets plan.titleSize = heading (queued and idle) and keeps exact title", function()
	local w, a, DR = setup({ crew = { { BEA }, { CAL } }, group = { ANA, BEA, CAL } })
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	local openPlan = DR.Plan()
	eq(openPlan.titleSize, nil, "open normally: no titleSize override")

	-- crew leaves while nobody is queued
	w:leave(CAL)
	w:advance(1.5)
	local idlePausePlan = DR.Plan()
	eq(idlePausePlan.title, "Paused: crew not complete", "idle pause title unchanged")
	eq(idlePausePlan.titleSize, "heading", "idle pause uses heading size")
	eq(idlePausePlan.sub, LINE, "idle pause sub unchanged")

	-- crew leaves while a rider is queued (not yet invited)
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	eq(DR.Plan().titleSize, nil, "crew back: titleSize returns to nil")
	DR.opts().autoInvite = false
	say(w, faction(a), "lf port uc", "Pat Queued", true)
	w:advance(1)
	w:leave(CAL)
	w:advance(1.5)
	local queuedPausePlan = DR.Plan()
	eq(queuedPausePlan.title, "Paused: crew not complete", "queued pause title unchanged")
	eq(queuedPausePlan.titleSize, "heading", "queued pause uses heading size")
	T.clean(w)
end)

test("crew ready 11: reword guard for Paused: crew not complete in all 10 languages", function()
	local WANT = {
		enGB = "Paused: crew not complete",
		deDE = "Pausiert: Crew nicht vollständig",
		esES = "En pausa: equipo incompleto",
		esMX = "En pausa: equipo incompleto",
		frFR = "En pause : équipe incomplète",
		koKR = "일시 중지: 크루가 다 모이지 않음",
		ptBR = "Em pausa: equipe incompleta",
		ruRU = "Пауза: команда неполная",
		zhCN = "已暂停：车队不完整",
		zhTW = "已暫停：車隊不完整",
	}
	for loc, want in pairs(WANT) do
		local w = T.newWorld()
		if loc ~= "enGB" then w:setLocale(loc) end
		local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", locale = loc })
		T.settle(w)
		eq(a.W.L["Paused: crew not complete"], want, loc .. ": crew pause wording unchanged")
		T.clean(w)
	end
end)

test("crew ready: the Lab's crew waiver opens a solo driver only in a marked test build", function()
	local w, a, DR = setup({})
	a.W.LabCrewWaiver = true
	eq(a.W.IsTestBuild(), false, "no marker: a published build")
	eq(DR.CrewShort(), true, "without the marker the waiver does nothing")
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "still refused")
	eq(why, "crew", "for the crew")
	a.testBuild = true
	eq(DR.CrewShort(), false, "a test build with the waiver on")
	eq(DR.CrewStops(), false, "nothing stops for the crew")
	eq(DR.AutoPauseReason(), nil, "not paused for the crew")
	eq(DR.SetOpen(true), true, "opens with no crew")
	a.W.LabCrewWaiver = nil
	eq(DR.CrewShort(), true, "a test build without the waiver keeps the rule")
	eq(DR.AutoPauseReason(), "crew", "and pauses for it")
	T.clean(w)
end)

-- the Lab's two-account test is on the live network: while the waiver is on, the driver is private to her partner
local function privacy(marked)
	local w, a, DR = setup({})
	local b, c = T.rider(w, BEA), T.rider(w, CAL)
	a.testBuild, b.testBuild = marked, marked
	a.crewRule = marked -- (unmarked: the old solo harness, so that she can open at all)
	a.W.LabCrewWaiver, a.W.LabCrewPartner = true, BEA
	T.settle(w)
	eq(DR.SetOpen(true), true, "open")
	w:advance(10)
	return w, a, DR, b, c
end

local function whisperedTo(w, from, to)
	local n = 0
	for _, x in ipairs(w.whispers) do
		if x.from == from and x.to == to then n = n + 1 end
	end
	return n
end

test("crew ready: with the Lab's waiver on, only the partner hears the driver or gets a booking", function()
	local w, a, DR, b, c = privacy(true)
	ok(b.W.drivers[key(ANA)], "the partner lists the driver")
	eq(c.W.drivers[key(ANA)], nil, "a third rider never lists her")
	-- everything a stranger could try: a ride request, a chat request, a whisper and a line in public chat
	c.W.SendTo(ANA, "R", c.W.NewRideId(), SPOT, "5000", "0", "")
	w:botWhisper(CAL, a, "WTB summon to " .. SPOT .. " for 50s")
	w:advance(5)
	w:botWhisper(CAL, a, "inv")
	say(w, faction(a), "WTB summon to " .. SPOT, "Dan Dyer", true)
	w:advance(30)
	eq(invitesTo(w, CAL), 0, "no invite for the stranger")
	eq(invitesTo(w, "Dan Dyer"), 0, "nor for public chat")
	eq(DR.customers[key(CAL)], nil, "not on the list")
	eq(#a.W.incoming, 0, "no request taken")
	eq(whisperedTo(w, ANA, CAL), 0, "no whisper back")
	eq(a.W.Invite(CAL), false, "nothing invites a stranger")
	-- a stranger already on the list from before the waiver is never picked
	a.W.LabCrewWaiver = nil
	w:botWhisper(CAL, a, "inv")
	a.W.LabCrewWaiver = true
	eq(DR.NextWaiting(), nil, "no stranger is next")
	ok(b.W.RequestRide(key(ANA)), "the partner books")
	w:advance(10)
	ok(DR.customers[key(BEA)], "and is taken")
	DR.SetOpen(false)
	w:advance(10)
	eq(b.W.drivers[key(ANA)], nil, "her closing reaches the partner")
	T.clean(w)
end)

test("crew ready: without the test-build marker the waiver makes nobody private", function()
	local w, a, _, b, c = privacy(false)
	eq(a.W.LabPrivate(), false, "a published build")
	ok(b.W.drivers[key(ANA)], "the partner lists her")
	ok(c.W.drivers[key(ANA)], "and so does anyone else")
	T.clean(w)
end)
