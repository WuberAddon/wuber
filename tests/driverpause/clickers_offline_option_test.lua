-- (2.5.1) A power-user setting, off by default: "Keep driving with clickers offline". A player with several Warlocks
-- logs the clickers out (or keeps them offline) while the runner keeps driving, and logs them in when a rider is
-- waiting. With the setting on and every missing clicker a crew member who is in the group but offline, the 2.4.8 crew
-- pause does not stop the service: riders still find the driver (shown busy, never open, so no instant summon is
-- promised) and can ask, but nothing is summoned until enough of the crew can click the portal, and the Drive screen
-- names whom to log in. Off: exactly the old behaviour. Before the setting existed only test 2 passed (the old pause
-- with the setting off, a guard); 6 (a clicker who left the group still stops the service) is a guard that needs the
-- setting's switch to exist.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local LABEL = "Keep driving with clickers offline"
local PARKED = "Clickers offline: log in Cal Brown to summon riders."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function setup()
	local crew = { { name = BEA, role = "lock", app = false }, { name = CAL, role = "lock", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = { Wuber = { coach = true, chars = chars } } })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "WARLOCK" }) end
	T.settle(w)
	local g = w:group({ ANA, BEA, CAL })
	w:advance(2)
	return w, a, a.W.Drive, g
end

local function hasText(a, want)
	for t in pairs(H.drawnTextSet(a)) do
		if type(t) == "string" and t:find(want, 1, true) then return true end
	end
	return false
end

local function redraw(a)
	a.W.UI.ShowDrive("crew")
	a.world:advance(0.5)
	a.W.UI.ShowDrive("console")
	a.world:advance(1)
end

-- the choice made in the setup ("Your clickers log off for dinner."): since 3.0.0 that is where it is made, and the switch in Settings > Driving
-- (Advanced) stands for who has it on. Returns the switch
local function clickSetting(w, a)
	a.W.Drive.SetOpt("clickersOffline", true)
	a.W.SetAdvanced(true)
	if not (a.W.UI.state and a.W.UI.state.win and a.W.UI.state.win:IsShown()) then
		a.W.UI.Toggle(true)
		w:advance(1)
	end
	a.W.UI.OpenSettings("driving")
	w:advance(1)
	local sw = a.W.UI.settings.controls["drive.clickersOffline"]
	ok(sw ~= nil, "the setting is in the Driving settings")
	if not sw then return nil end
	a:scrollIntoView(sw)
	return sw
end

local function openByClick(w, a, DR)
	T.openDrive(a)
	T.clickGo(a)
	w:advance(2)
	ok(DR.IsOpen(), "the Open click opened the driver")
end

local function cast(plan)
	return type(plan.macrotext) == "string" and plan.macrotext:find("/cast", 1, true) ~= nil
end

test("clickers offline 1: the setting is off by default, named plainly, and a click turns it off and on", function()
	local w, a, DR = setup()
	eq(DR.Opt("clickersOffline"), false, "off by default")
	for _, g in ipairs(a.W.Mod("UI.Settings.Pages").Data("drivingAdv").groups) do
		for _, r in ipairs(g.rows) do
			if r.id == "drive.clickersOffline" then eq(r.hidden, true, "and no row for who never turned it on") end
		end
	end
	local sw = clickSetting(w, a)
	if sw then
		local row = sw.row or sw:GetParent()
		eq(row.label:GetText(), LABEL, "the row's words")
		eq(sw.on, true, "the switch shows on")
		a:clickOn(sw)
		w:advance(0.6)
		eq(DR.Opt("clickersOffline"), false, "the click turned it off")
		ok(H.visible(sw), "the row stays while Settings is open, so that it can be taken back")
		a:clickOn(sw)
		w:advance(0.6)
		eq(DR.Opt("clickersOffline"), true, "a second click turns it on again")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("clickers offline 2: setting off, a clicker logs out: the old crew pause, off the list (guard)", function()
	local w, a, DR, g = setup()
	openByClick(w, a, DR)
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(2)
	eq(DR.AutoPauseReason(), "crew", "paused for the crew (2.4.8)")
	eq(DR.NetBeacon(), nil, "not listed")
	eq(DR.Plan().sub, "Waiting for Cal Brown to come back online: driving goes on by itself.", "the 2.5.1 waiting line")
	T.clean(w)
end)

test("clickers offline 3: setting on, a clicker logs out: still driving, shown busy, the screen names whom to log in", function()
	local w, a, DR, g = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "no crew pause")
	ok(DR.IsOpen(), "still open")
	local b = DR.NetBeacon()
	eq(b and b.state, "busy", "listed, but busy: riders are not promised an instant summon")
	eq(DR.Plan().sub, PARKED, "the plan names whom to log in")
	redraw(a)
	ok(hasText(a, PARKED), "the Drive screen says so")
	ok(not hasText(a, "invite them from Crew"), "no invite line")
	local ready = false
	for _, l in ipairs(DR.Readiness()) do if l.text == PARKED then ready = true end end
	ok(ready, "the Ready checklist says the same")
	local can, why = DR.CanReply("Dan Rider")
	ok(not can, "no automatic public reply (its words promise a summon right away): " .. tostring(why))
	-- back online: everything as before, by itself
	w:player(CAL).online = true
	w:advance(2)
	b = DR.NetBeacon()
	eq(b and b.state, "open", "back online: open again")
	eq(DR.Plan().title, "Open · waiting for riders", "the Drive screen is back to open")
	T.clean(w)
end)

test("clickers offline 4: setting on, the clickers are offline before Open: the Open click still opens", function()
	local w, a, DR, g = setup()
	clickSetting(w, a)
	w:player(BEA).online = false
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(2)
	openByClick(w, a, DR)
	eq(DR.AutoPauseReason(), nil, "not paused")
	eq(DR.Plan().sub, "Clickers offline: log in Bea Jones, Cal Brown to summon riders.", "names both")
	T.clean(w)
end)

test("clickers offline 5: setting on, a rider asks while a clicker is offline: no summon until they are back, then it goes on", function()
	local w, a, DR, g = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(2)
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r.W.Ping()
	w:advance(8)
	local d = r.W.drivers[key(ANA)]
	eq(d and d.state, "busy", "the rider sees the driver busy")
	local ride = r.W.RequestRide(key(ANA))
	ok(ride ~= nil, "the rider asks")
	w:advance(10)
	local rk = next(DR.customers)
	local c = rk and DR.customers[rk]
	eq(c and c.state, "joined", "the rider is taken into the group")
	local plan = DR.Plan()
	ok(not cast(plan), "no summon is cast with only two who can click")
	eq(plan.summon, nil, "nobody to summon in the plan")
	eq(plan.sub, PARKED, "the button says whom to log in")
	w:advance(30)
	ok(not cast(DR.Plan()), "still no summon while they are offline")
	w:player(CAL).online = true
	w:advance(2)
	plan = DR.Plan()
	ok(plan.summon ~= nil and cast(plan), "back online: the summon is the next click")
	T.clean(w)
end)

test("clickers offline 6: setting on, a clicker who left the group still stops the service (guard)", function()
	local w, a, DR = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	w:leave(CAL)
	w:advance(2)
	eq(DR.AutoPauseReason(), "crew", "paused: logging in would not bring them to the portal")
	eq(DR.NetBeacon(), nil, "not listed")
	T.clean(w)
end)

test("clickers offline 7: setting on, the crew complete: nothing changes from the default", function()
	local w, a, DR = setup()
	clickSetting(w, a)
	openByClick(w, a, DR)
	eq(DR.AutoPauseReason(), nil, "not paused")
	local b = DR.NetBeacon()
	eq(b and b.state, "open", "open")
	eq(DR.Plan().title, "Open · waiting for riders", "the usual screen")
	ok(DR.CrewParkedLine() == nil, "no offline line")
	T.clean(w)
end)
