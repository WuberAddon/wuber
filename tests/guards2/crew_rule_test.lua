-- Guard and mutation tests for the 2.4.8-2.4.9 crew rule across Drive and UI.Driver.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, BOB, TESTCHAR = T.ANA, T.BEA, T.CAL, T.BOB, T.TESTCHAR
local SPOT = "Undercity"
local CREW_LINE = "Open needs 2 others in your group to click the portal: invite them from Crew."
local NO_AD_LINE = "No adverts while your crew is not complete."

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

local function makeCrewDriver(grouped, extraSaved)
	local crew = {
		{ name = BEA, role = "helper", app = false },
		{ name = CAL, role = "helper", app = false },
	}
	local w = T.newWorld()
	local saved = { chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } } }
	if type(extraSaved) == "table" then
		for k, v in pairs(extraSaved) do saved[k] = v end
	end
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = saved } })
	a.crewRule = true
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	w:addBot(CAL, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	local g = grouped and w:group(grouped) or nil
	w:advance(2)
	return w, a, a.W.Drive, g
end

local function tipText(b)
	local tip = b and b.wuberTip
	if not tip then return nil end
	if type(tip.text) == "function" then return tip.text(b) end
	return tip.text
end

-- guards Wuber/Drive/Service.lua:105, Wuber/Drive/Service.lua:114, Wuber/Drive/Service.lua:120, Wuber/Drive/Service.lua:121
test("guards2 b20 crew 1: CrewHere and CrewOffline distinguish online, disconnected and ungrouped crew", function()
	local w, a, DR, g = makeCrewDriver({ ANA, BEA })
	-- CAL is not in the group (unit is nil): not offline, just not here
	eq(DR.CrewOffline(key(CAL)), false, "ungrouped member is not reported as disconnected")
	eq(DR.CrewOffline(key(BEA)), false, "online party member is not offline")
	eq(DR.CrewHere(), 2, "captain + 1 online helper = 2")
	eq(DR.CrewShort(), true, "2 < 3 in sell mode is short")

	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	g = w:player(ANA).group
	eq(DR.CrewHere(), 3, "captain + 2 online helpers = 3")
	eq(DR.CrewShort(), false, "3 >= 3 is complete")

	-- CAL disconnects while still in the party
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(1.5)
	eq(DR.CrewOffline(key(CAL)), true, "disconnected member in party is offline")
	eq(DR.CrewHere(), 2, "disconnected member does not count in CrewHere")
	eq(DR.CrewShort(), true, "crew is short when 1 of 2 helpers is offline")

	-- raid mode never applies the sell crew rule
	ok(DR.SetMode("raid"), "switch to raid mode")
	eq(DR.CrewShort(), false, "raid mode is never CrewShort")
	T.clean(w)
end)

-- guards Wuber/Drive/Service.lua:88, Wuber/Drive/Service.lua:129, Wuber/Drive/Service.lua:130, Wuber/Drive/Service.lua:167
test("guards2 b20 crew 2: AutoPauseReason returns crew even when autoPause setting is false", function()
	local w, a, DR, g = makeCrewDriver({ ANA, BEA, CAL })
	DR.opts().autoPause = false
	ok(DR.SetOpen(true), "open with full crew")
	w:advance(1)
	local afk = true
	a.env.UnitIsAFK = function() return afk end
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), nil, "with autoPause=false, AFK does not pause")

	-- leaving the group triggers GROUP_ROSTER_UPDATE -> 0.1s AutoPauseCheck -> crew pause despite autoPause=false
	local checks = 0
	local origCheck = DR.AutoPauseCheck
	DR.AutoPauseCheck = function(...)
		checks = checks + 1
		return origCheck(...)
	end
	w:leave(CAL)
	w:advance(0.2)
	DR.AutoPauseCheck = origCheck
	ok(checks > 0, "GROUP_ROSTER_UPDATE fires AutoPauseCheck within 0.2s")
	eq(DR.AutoPauseReason(), "crew", "crew pause applies even when autoPause setting is false")
	eq(DR.AutoPauseLine(), "Paused: crew not complete", "crew auto-pause line")

	w:join(w:player(ANA), w:player(CAL))
	w:advance(0.5)
	eq(DR.AutoPauseReason(), nil, "crew back clears crew pause")
	T.clean(w)
end)

-- guards Wuber/Drive/Service.lua:184, Wuber/Drive/Service.lua:186, Wuber/Drive/Service.lua:700
test("guards2 b20 crew 3: SetOpen refuses captain when CrewShort and AdvertDue is false when CrewShort", function()
	local w, a, DR = makeCrewDriver({ ANA, BEA })
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "captain cannot open with only 1 helper")
	eq(why, "crew", "refusal reason is crew")

	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	DR.opts().adEvery = 15
	DR.opts().adChannels = "Trade"
	ok(DR.SetOpen(true), "captain opens with 2 helpers")
	w:advance(1)
	a.W.db.advertAt = nil
	DR.adPosted = {}
	eq(DR.AdvertDue(), true, "control: advert is due when open with complete crew")

	w:leave(CAL)
	w:advance(1.5)
	eq(DR.CrewShort(), true, "crew short after CAL leaves")
	eq(DR.AdvertDue(), false, "no advert is due while crew is short")
	T.clean(w)
end)

-- guards Wuber/Drive/Net.lua:211, Wuber/Drive/Net.lua:228, Wuber/Drive/Net.lua:234, Wuber/Drive/Net.lua:531
test("guards2 b20 crew 4: NetBeacon nil without active ride, paused with active ride, and onRequest declines closed", function()
	local w, a, DR = makeCrewDriver({ ANA, BEA, CAL })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	w:advance(2)
	ok(DR.SetOpen(true), "driver open")
	w:advance(2)
	local b0 = DR.NetBeacon()
	eq(b0 and b0.state, "open", "control: open beacon with full crew")

	w:leave(CAL)
	w:advance(1.5)
	eq(DR.NetBeacon(), nil, "no customers: beacon is nil when crew short")

	for _, inactiveState in ipairs({ "lead", "queued", "done" }) do
		DR.customers = { [key(BOB)] = { name = BOB, key = key(BOB), state = inactiveState } }
		eq(DR.NetBeacon(), nil, inactiveState .. " customer does not count as rideGoing")
	end

	for _, activeState in ipairs({ "invited", "joined", "waiting", "arrived" }) do
		DR.customers = { [key(BOB)] = { name = BOB, key = key(BOB), state = activeState } }
		local b = DR.NetBeacon()
		ok(b ~= nil, activeState .. " customer keeps beacon alive")
		eq(b and b.state, "paused", activeState .. " beacon state is paused while crew short")
	end
	-- keep an active ride so NetBeacon() stays non-nil ("paused") and Request reaches Drive/Net.lua:531 onRequest
	DR.customers = { [key(BOB)] = { name = BOB, key = key(BOB), state = "joined" } }
	DR.SetDest(SPOT)
	eq(DR.IsOpen(), true, "driver is still open")
	eq(DR.IsPaused(), false, "driver is not manually paused")
	r.W.drivers[key(ANA)] = { name = ANA, key = key(ANA), dest = DR.Dest(), price = DR.char().price or 5000, state = "open", seen = r.env.GetTime() }
	r.W.RequestRide(key(ANA))
	w:advance(2)
	eq(DR.customers[key(TESTCHAR)], nil, "request while crew-short is not accepted")
	local declined = false
	for _, e in ipairs(T.msgs(w, "N", ANA)) do
		if tostring(e.text):find("closed", 1, true) then declined = true end
	end
	ok(declined, "driver declines ride request with closed when CrewShort")
	T.clean(w)
end)

-- guards Wuber/Drive/Plan.lua:48, Wuber/Drive/Plan.lua:69, Wuber/Drive/Plan.lua:83, Wuber/Drive/Plan.lua:542, Wuber/Drive/Plan.lua:543
test("guards2 b20 crew 5: Plan shows CREW_LINE when closed or crew-paused and keeps away wording for AFK", function()
	local w, a, DR = makeCrewDriver({ ANA, BEA })
	local pClosed = DR.Plan()
	eq(pClosed.title, "Closed", "closed title")
	eq(pClosed.sub, CREW_LINE, "closed sub shows CREW_LINE")
	eq(pClosed.here, CREW_LINE, "closed here shows CREW_LINE")
	eq(pClosed.below, CREW_LINE, "closed below shows CREW_LINE")

	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	ok(DR.SetOpen(true), "open with full crew")
	w:advance(1)

	-- crew pause idle vs queued
	w:leave(CAL)
	w:advance(1.5)
	local pIdleCrew = DR.Plan()
	eq(pIdleCrew.title, "Paused: crew not complete", "idle crew-pause title")
	eq(pIdleCrew.sub, CREW_LINE, "idle crew-pause sub is CREW_LINE")

	DR.customers[key(BOB)] = { name = BOB, key = key(BOB), state = "queued", at = 1 }
	local pQueuedCrew = DR.Plan()
	eq(pQueuedCrew.title, "Paused: crew not complete", "queued crew-pause title")
	eq(pQueuedCrew.sub, CREW_LINE, "queued crew-pause sub is CREW_LINE")

	-- AFK pause with full crew uses "until you are back", NOT CREW_LINE
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	a.env.UnitIsAFK = function() return true end
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	local pQueuedAfk = DR.Plan()
	eq(pQueuedAfk.title, "Paused: away", "AFK pause title")
	ok(tostring(pQueuedAfk.sub):find("until you are back", 1, true) ~= nil, "AFK queued sub says until you are back")
	DR.customers = {}
	local pIdleAfk = DR.Plan()
	eq(pIdleAfk.sub, "nobody new is invited until you are back", "AFK idle sub says until you are back")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:213, Wuber/Drive/Ready.lua:238, Wuber/Drive/Ready.lua:241
test("guards2 b20 crew 6: Readiness excludes offline crew and offers Crew action opening crew screen", function()
	local w, a, DR, g = makeCrewDriver({ ANA, BEA, CAL }, { coach = true })
	w:player(BEA).online = false
	w:rosterChanged(g)
	w:advance(1.5)

	local crewItem, openItem
	for _, item in ipairs(DR.Readiness()) do
		if tostring(item.text):find("^Crew: ") then crewItem = item end
		if item.text == "2 clickers to go" then openItem = item end
	end
	ok(crewItem and crewItem.ok == false, "Crew line is not ready when 1 member is offline")
	eq(crewItem and crewItem.text, "Crew: 1 of 2 in your group - invite them.", "offline member excluded from count")
	ok(openItem and openItem.ok == false, "2 clickers to go item added as not-ready")
	eq(openItem and openItem.fix and openItem.fix.label, "Invite my crew", "fix button label is Invite my crew")

	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(0.5)
	openItem.fixes[2].run()
	w:advance(0.5)
	eq(a.W.UI.state.tab, "Clickers", "Find clickers navigates to Clickers tab")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:23, Wuber/Drive/Commands.lua:223
test("guards2 b20 crew 7: LineTest WouldDo and /wuber drive ad report crew pause", function()
	local w, a, DR = makeCrewDriver({ ANA, BEA, CAL })
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "open")
	w:advance(1)
	w:leave(CAL)
	w:advance(1.5)

	local res = DR.WouldDo("lf summon to uc", "public")
	eq(res.action, "ignore", "public line ignored while crew-paused")
	eq(res.reason, "paused: your crew is not complete", "PAUSE_WORDS.crew used in LineTest")

	a.chatBox = nil
	a:slash("/wuber drive ad")
	w:advance(0.5)
	eq(a.chatBox, nil, "no advert placed in chatBox while crew-paused")
	ok(a:said(NO_AD_LINE), "/wuber drive ad prints NO_AD_LINE")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:437, Wuber/UI/Driver/State.lua:482, Wuber/UI/Driver/State.lua:548,
-- Wuber/UI/Driver/Build.lua:463, Wuber/UI/Driver/Build.lua:503, Wuber/UI/Driver/Build.lua:800, Wuber/UI/Driver/Build.lua:848,
-- Wuber/UI/Driver/Draw.lua:297, Wuber/UI/Driver/Draw.lua:312,
-- Wuber/UI/Driver/Mini.lua:259, Wuber/UI/Driver/Mini.lua:466, Wuber/UI/Driver/Mini.lua:468,
-- Wuber/UI/Driver/Wizard.lua:39, Wuber/UI/Driver/Wizard.lua:40
test("guards2 b20 crew 8: console Open, Advertise, Mini Open, Welcome and Wizard follow the crew rule", function()
	-- 1. Unwelcomed Warlock sees updated Welcome point and Skip tooltip, plus Wizard Just me card
	local w0 = T.newWorld()
	local u = T.driver(w0, ANA, { spot = SPOT })
	u.crewRule = true
	w0:advance(15)
	u.W.UI.Toggle(true)
	w0:advance(1)
	u.W.UI.SelectTab("Drive")
	w0:advance(2)
	local wel = u.W.Driver.ui.welcome
	ok(wel and wel:IsShown(), "welcome screen shown")
	ok(#u:findText("Drive with friends or multibox") > 0, "welcome point says Drive with friends or multibox")
	eq(tipText(wel.skip), "Skip the setup. Open needs two others in your group: set up your crew any time from Crew.", "welcome skip tooltip")

	u.W.UI.ShowDrive("wizard")
	w0:advance(1)
	local soloCard
	for _, fr in ipairs(u.frames or {}) do
		local tip = type(fr) == "table" and rawget(fr, "wuberTip")
		local title = tip and (type(tip.title) == "function" and tip.title(fr) or tip.title)
		if title == "Just me" then soloCard = fr break end
	end
	ok(soloCard ~= nil, "wizard Just me choice exists")
	ok(#u:findText("You need two others in your group to click.") > 0, "wizard solo card text")
	eq(tipText(soloCard), "You need two others in your group to click the portal before you can open.", "wizard solo card tip")
	T.clean(w0)

	-- 2. Console Open/Advertise, AdvertTarget("open"), Raid Start active, and Mini Open
	local w, a, DR = makeCrewDriver({ ANA, BEA })
	DR.opts().adOnOpen = true
	DR.opts().adChannels = "Trade"
	DR.Button.Floating = function() return true end
	DR.Button.KeepClosed(true)
	T.openDrive(a)
	local D = a.W.Driver
	D.ShowScreen("console")
	D.RefreshNow()
	w:advance(1)
	local v = D.ui.console
	eq(v.open.inactive, true, "sell mode closed + CrewShort: console Open is inactive")
	eq(tipText(v.open), CREW_LINE, "console Open tip is CREW_LINE")
	ok(D.AdvertPlan() ~= nil, "control: AdvertPlan is ready while closed")
	eq(D.AdvertTarget("go"), nil, "AdvertTarget('go') is nil when CrewShort even with advertOnline")

	D.UpdateMini()
	local m = a.W.UI.drive.mini
	eq(m.close.inactive, true, "mini Open is inactive when CrewShort")
	eq(tipText(m.close), CREW_LINE, "mini Open tip is CREW_LINE")

	-- Raid mode makes console Start active even without crew
	ok(DR.SetMode("raid"), "switch to raid mode")
	D.RefreshNow()
	eq(v.open.inactive, false, "raid mode Start pill is active")
	ok(DR.SetMode("sell"), "switch back to sell mode")

	-- Complete crew -> Open and AdvertTarget("go") live, then drop 1 crew -> Advertise greyed with NO_AD_LINE
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	D.RefreshNow()
	D.UpdateMini()
	eq(v.open.inactive, false, "console Open active with full crew")
	eq(D.AdvertTarget("go"), v.open, "AdvertTarget('go') targets v.open once crew is complete")
	eq(m.close.inactive, false, "mini Open active again with full crew")
	ok(DR.SetOpen(true), "open")
	w:leave(CAL)
	w:advance(1.5)
	D.RefreshNow()
	local plan, pwhy = D.AdvertPlan()
	eq(plan, nil, "AdvertPlan nil when crew-paused")
	eq(pwhy, "crew", "AdvertPlan why is crew")
	eq(v.advert.inactive, true, "Advertise pill inactive when crew-paused")
	eq(tipText(v.advert), NO_AD_LINE, "Advertise pill tip when crew-paused")
	T.clean(w)
end)
