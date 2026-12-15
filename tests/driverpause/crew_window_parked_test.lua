-- (2.5.1) "Keep driving with clickers offline" on the runner's window: a crew Warlock's own Wuber window must hold
-- exactly as the runner's does. Before the fix the setting lived only in the runner's options, so with the setting on,
-- one clicker offline and a rider in the group, a crew Warlock's window whose turn it was armed the cast and whispered the
-- rider "summoning you now" (a summon nobody could complete: only two could click). The captain's setting now rides on
-- the crew config (CFG field 13), and a crew window follows it. Tests 2-4 failed before the fix (the crew window armed
-- the cast), test 1 failed on its words (the crew window said "Ana summons ... click the portal here when it opens"
-- while Ana's said whom to log in). Test 5 is the guard: with the setting off, the crew config is the 2.5.0 one byte for
-- byte and nothing on the crew window changes.
-- Tests 6-8 (round 2): a crew window that reloads must hold from its first moment, not only once the captain's CFG comes
-- in (about 1 s later; longer in the real client). The captain's setting is kept in the crew character's saved data, per
-- captain, only once it was heard on. Test 6 failed before (the reloaded window armed the cast at t = 0); tests 7 and 8
-- guard the setting off (nothing saved, nothing held, as in 2.5.0) and the captain turning it off after the reload.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local PARKED = "Clickers offline: log in Cal Brown to summon riders."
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
	eq(b.W.Drive.char().clickersOfflineFrom, nil, "on then off: nothing is left in the crew character's saved data")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

-- the crew window reloads (the harness's reload does not keep the crew-rule switch: put it back, as at creation)
local function reload(w, b)
	local b2 = w:reload(b)
	b2.crewRule = true
	return b2
end
local function heard(c) return c.W.Drive.char().clickersOfflineFrom end

test("crew window parked 6: the crew window reloads with the setting on: it holds from its first moment", function()
	local w, a, b, g = setup("WARLOCK", { caster = BEA })
	local _, pb = ride(w, a, b, g, true)
	ok(not cast(pb), "before the reload the crew window holds")
	eq(type(heard(b)), "table", "the captain's setting is in the crew character's saved data")
	eq(heard(b)[key(ANA)], true, "kept for that captain")
	local b2 = reload(w, b)
	for _, step in ipairs({ 0, 0.05, 0.1, 1, 5 }) do
		if step > 0 then w:advance(step) end
		local p = b2.W.Drive.Plan()
		ok(not cast(p), "after the reload (+" .. step .. " s) the crew window arms no summon: " .. tostring(p.macrotext))
		eq(b2.W.Drive.CrewHold(), true, "after the reload (+" .. step .. " s) the crew window holds")
	end
	eq(b2.W.Drive.Plan().sub, PARKED, "the reloaded crew window names whom to log in")
	ok(not cast(a.W.Drive.Plan()), "the runner's window still arms no summon")
	-- Cal back online: the reloaded window goes on by itself
	w:player(CAL).online = true
	w:rosterChanged(g)
	w:advance(3)
	eq(b2.W.Drive.CrewHold(), false, "back online: the reloaded crew window no longer holds")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew window parked 7: setting off (never heard on): a reload saves nothing and holds nothing, as in 2.5.0 (guard)", function()
	local w, a, b, g = setup("WARLOCK", { caster = BEA })
	ride(w, a, b, g, false)
	eq(heard(b), nil, "nothing new in the crew character's saved data")
	local b2 = reload(w, b)
	eq(heard(b2), nil, "nothing new after the reload either")
	eq(b2.W.Drive.CrewHold(), false, "after the reload (+0 s) the crew window does not hold by the setting")
	eq(b2.W.Drive.CrewParked(), false, "nor is it parked")
	w:advance(3)
	eq(b2.W.Drive.CrewHold(), false, "after the reload (+3 s) the crew window does not hold by the setting")
	eq(a.W.Drive.AutoPauseReason(), "crew", "the runner pauses for the crew as in 2.5.0")
	eq(heard(b2), nil, "still nothing saved once the captain's CFG came in")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("crew window parked 8: the captain turns the setting off after a crew reload: the hold ends once heard, and the saved key goes", function()
	local w, a, b, g = setup("WARLOCK", { caster = BEA })
	ride(w, a, b, g, true)
	local b2 = reload(w, b)
	eq(b2.W.Drive.CrewHold(), true, "after the reload the crew window holds (the saved setting)")
	w:advance(3)
	eq(b2.W.Drive.CrewHold(), true, "and still holds once the captain's CFG came in")
	a.W.Drive.SetOpt("clickersOffline", false)
	w:advance(2)
	eq(b2.W.Drive.CrewHold(), false, "off heard: the crew window no longer holds")
	eq(heard(b2), nil, "off heard: the saved key is gone (the saved data as in 2.5.0)")
	local b3 = reload(w, b2)
	eq(b3.W.Drive.CrewHold(), false, "a second reload does not bring the hold back")
	w:advance(3)
	eq(b3.W.Drive.CrewHold(), false, "nor does the captain's CFG")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
