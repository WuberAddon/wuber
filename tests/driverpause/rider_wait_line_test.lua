-- (2.5.2) "Keep driving with clickers offline" (2.5.1, a power-user setting): a rider whose summon waits because the
-- driver's clickers are offline is told why, in one plain line on the ride screen, with no time promised:
--   "<driver> is relogging a clicker, so there is a short wait. Your summon starts when they're ready."
-- Honest: shown only while the driver really holds the summon for an offline clicker in the group (Drive.Kitchen's G
-- phase w), gone once they are back (the summon is then the next click) or when the wait is no longer a relog (a
-- clicker who left the group). Before the line existed tests 1 and 2 failed (the rider saw only "You're next · any
-- moment now"); test 3 is a guard (the line never shows with the crew complete).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local LINE = "Ana is relogging a clicker, so there is a short wait. Your summon starts when they're ready."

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

local function hasText(c, want)
	for t in pairs(H.drawnTextSet(c)) do
		if type(t) == "string" and t:find(want, 1, true) then return true end
	end
	return false
end

-- the setting switched on with a click in Settings > Driving (Advanced), then Open clicked
local function openWithSetting(w, a, DR)
	a.W.SetAdvanced(true)
	if not (a.W.UI.state and a.W.UI.state.win and a.W.UI.state.win:IsShown()) then
		a.W.UI.Toggle(true)
		w:advance(1)
	end
	a.W.UI.OpenSettings("driving")
	w:advance(1)
	local sw = a.W.UI.settings.controls["drive.clickersOffline"]
	ok(sw ~= nil, "the setting is in the Driving settings")
	if sw then
		a:scrollIntoView(sw)
		a:clickOn(sw)
		w:advance(0.6)
	end
	eq(DR.Opt("clickersOffline"), true, "the click turned the setting on")
	T.openDrive(a)
	T.clickGo(a)
	w:advance(2)
	ok(DR.IsOpen(), "the Open click opened the driver")
end

-- a rider with Wuber asks Ana for a ride and is taken into the group; the rider's window is open on the ride
local function riderJoins(w, a, DR)
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r.W.Ping()
	w:advance(8)
	local ride = r.W.RequestRide(key(ANA))
	ok(ride ~= nil, "the rider asks")
	w:advance(10)
	local rk = next(DR.customers)
	local c = rk and DR.customers[rk]
	eq(c and c.state, "joined", "the rider is taken into the group")
	r.W.UI.Toggle(true)
	w:advance(3)
	return r, c
end

local function offline(w, g, name, off)
	w:player(name).online = not off
	w:rosterChanged(g)
	w:advance(3)
end

test("rider wait line 1: a clicker is offline when the rider joins: the rider's screen says why, then it goes on", function()
	local w, a, DR, g = setup()
	openWithSetting(w, a, DR)
	offline(w, g, CAL, true)
	ok(DR.CrewParked(), "parked: Cal is offline in the group")
	local r = riderJoins(w, a, DR)
	ok(hasText(r, LINE), "the rider's screen says Ana is relogging a clicker")
	ok(not hasText(r, "any moment now"), "no 'any moment now' while the summon waits")
	w:advance(30)
	ok(hasText(r, LINE), "still said while Cal is offline")
	offline(w, g, CAL, false)
	w:advance(3)
	ok(not hasText(r, LINE), "Cal is back: the line is gone")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("rider wait line 2: a clicker logs out while the rider waits in the group: the line comes, and goes when they leave the group", function()
	local w, a, DR, g = setup()
	openWithSetting(w, a, DR)
	-- the crew is complete when the rider joins: Ana's plan holds the summon only once Cal logs out
	local r = riderJoins(w, a, DR)
	ok(not hasText(r, LINE), "nothing to wait for: no line")
	offline(w, g, CAL, true)
	w:advance(3)
	ok(hasText(r, LINE), "Cal logged out: the rider is told")
	-- Cal leaves the group: logging in would not bring them to the portal, so it is no relog wait any more
	w:leave(CAL)
	w:advance(5)
	ok(not hasText(r, LINE), "not a relog any more: the line is gone")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("rider wait line 3: setting on, the crew complete: the rider never sees the line (guard)", function()
	local w, a, DR = setup()
	openWithSetting(w, a, DR)
	local r = riderJoins(w, a, DR)
	ok(not DR.CrewParked(), "not parked")
	ok(not hasText(r, LINE), "no relog line")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
