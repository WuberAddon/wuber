-- (2.5.1) "Keep driving with clickers offline" on the runner's window: a crew Warlock's own Wuber window must hold
-- exactly as the runner's does. Before the fix the setting lived only in the runner's options, so with the setting on,
-- one clicker offline and a rider in the group, a crew Warlock's window whose turn it was armed the cast and whispered the
-- rider "summoning you now" (a summon nobody could complete: only two could click). The captain's setting now rides on
-- the crew config (CFG field 13), and a crew window follows it. Tests 2-4 failed before the fix (the crew window armed
-- the cast), test 1 failed on its words (the crew window said "Ana summons ... click the portal here when it opens"
-- while Ana's said whom to log in). Test 5 is the guard: with the setting off, the crew config is the 2.5.0 one byte for
-- byte and nothing on the crew window changes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local PARKED = "Clickers offline: log in Cal to summon riders."
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function cast(plan) return type(plan.macrotext) == "string" and plan.macrotext:find("/cast", 1, true) ~= nil end
local function says(plan, what)
	for _, s in ipairs({ plan.title, plan.sub, plan.here, plan.below, plan.macrotext }) do
		if type(s) == "string" and s:find(what, 1, true) then return true end
	end
	return false
end

-- Ana runs (runnerClass), Bea is a crew Warlock with Wuber, Cal a crew Warlock without it; extra: Ana's own settings
local function setup(runnerClass, extra)
	local w = T.newWorld()
	local ach = { captain = "", wizard = true, crew = { { name = BEA, role = "lock", app = true }, { name = CAL, role = "lock", app = false } } }
	for k, v in pairs(extra or {}) do ach[k] = v end
	local a = w:addClient(ANA, { spot = SPOT, class = runnerClass, crewRule = true, saved = { Wuber = { coach = true, chars = { [key(ANA)] = ach } } } })
	local b = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = { Wuber = { chars = {
		[key(BEA)] = { captain = ANA, wizard = true, crew = { { name = ANA, role = runnerClass == "WARLOCK" and "lock" or "helper", app = true }, { name = CAL, role = "lock", app = false } } } } } } })
	w:addBot(CAL, { spot = SPOT, class = "WARLOCK" })
	T.settle(w)
	local g = w:group({ ANA, BEA, CAL })
	w:advance(2)
	return w, a, b, g
end

-- the setting on (or off), Open, Cal logs out, a rider asks and joins; returns the two plans
local function ride(w, a, b, g, on)
	local DR = a.W.Drive
	DR.SetOpt("clickersOffline", on)
	T.openDrive(a)
	T.clickGo(a)
	w:advance(3)
	ok(DR.IsOpen(), "the runner is open")
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(3)
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r.W.Ping()
	w:advance(8)
	r.W.RequestRide(key(ANA))
	w:advance(10)
	return DR.Plan(), b.W.Drive.Plan(), r
end

test("crew window parked 1: Warlock runner is main caster: the crew window says whom to log in, not that Ana summons", function()
	local w, a, b, g = setup("WARLOCK")
	local pa, pb = ride(w, a, b, g, true)
	local rk = next(a.W.Drive.customers)
	eq(rk and a.W.Drive.customers[rk].state, "joined", "the rider is in the group")
	ok(not cast(pa), "the runner's window arms no summon")
	ok(not cast(pb), "the crew window arms no summon")
	eq(pa.sub, PARKED, "the runner's window names whom to log in")
	ok(not says(pb, "click the portal here when it opens"), "the crew window does not say the portal opens: " .. tostring(pb.title) .. " / " .. tostring(pb.sub))
	eq(pb.sub, PARKED, "the crew window names whom to log in, as the runner's does")
	eq(b.W.Drive.CrewHold(), true, "the crew window holds")
	-- Cal back online: both windows go on by themselves
	w:player(CAL).online = true
	w:rosterChanged(g)
	w:advance(3)
	eq(b.W.Drive.CrewHold(), false, "back online: the crew window no longer holds")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

local function scenario(n, name, runnerClass, extra)
	test("crew window parked " .. n .. ": " .. name .. ": the crew window arms no summon while a clicker is offline", function()
		local w, a, b, g = setup(runnerClass, extra)
		local pa, pb, r = ride(w, a, b, g, true)
		ok(not cast(pa), "the runner's window arms no summon")
		ok(not cast(pb), "the crew window arms no summon (only Ana and Bea can click; Cal is offline): " .. tostring(pb.macrotext))
		ok(not says(pb, "summoning you"), "the crew window whispers no 'summoning you now'")
		eq(b.W.Drive.CrewHold(), true, "the crew window holds")
		eq(pb.sub, PARKED, "the crew window names whom to log in")
		eq(#w.errors, 0, "no Lua errors")
		T.clean(w)
	end)
end

scenario(2, "Mage runner, Bea ticked summoner", "MAGE", { runner = true, summoners = { BEA } })
scenario(3, "Warlock runner, whoever clicks first", "WARLOCK", { caster = "-", summoners = { ANA, BEA } })
scenario(4, "Warlock runner, Bea main caster", "WARLOCK", { caster = BEA })

test("crew window parked 5: setting off: the crew config is as before and the crew window does not hold (guard)", function()
	local w, a, b, g = setup("WARLOCK", { caster = BEA })
	eq(a.W.Drive.ClickersOfflineWire(), "", "off: nothing more on the wire (the 2.5.0 CFG byte for byte)")
	local _, pb = ride(w, a, b, g, false)
	eq(a.W.Drive.AutoPauseReason(), "crew", "the runner pauses for the crew as in 2.5.0")
	eq(b.W.Drive.CrewHold(), false, "the crew window does not hold by the setting")
	eq(b.W.Drive.CrewParked(), false, "nor is it parked")
	ok(pb.sub ~= PARKED, "no offline line on the crew window")
	-- the captain turns it on, then off again: the crew window follows both ways
	a.W.Drive.SetOpt("clickersOffline", true)
	w:advance(2)
	eq(b.W.Drive.CrewHold(), true, "on: the crew window follows the captain")
	a.W.Drive.SetOpt("clickersOffline", false)
	w:advance(2)
	eq(b.W.Drive.CrewHold(), false, "off again: the crew window follows")
	eq(b.W.Drive.Opt("clickersOffline"), false, "the crew window's own setting is not changed")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
