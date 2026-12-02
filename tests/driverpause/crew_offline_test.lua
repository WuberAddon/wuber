-- The crew rule (2.4.8) counts the people in the driver's group who can click the portal. A crew member who
-- disconnects stays in the group (the game keeps an offline member in the party) but cannot click anything: they do
-- not count, so Open is refused and an open driver pauses ("Paused: crew not complete") until they are back online.
-- Found by the long soak (tests/soak): with both helpers disconnected the driver stayed open and listed for an hour.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock driver with BEA and CAL on the crew list (plain helpers), all three in one group, the crew rule on
local function setup()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	local g = w:group({ ANA, BEA, CAL })
	w:advance(2)
	return w, a, a.W.Drive, g
end

-- the member's game goes away; the game keeps them in the party, offline, and tells the group
local function disconnect(w, g, name)
	w:player(name).online = false
	w:rosterChanged(g)
	w:advance(2)
end

test("crew offline 1: a disconnected crew member in the group does not count: Open is refused with the crew reason", function()
	local w, a, DR, g = setup()
	eq(DR.CrewShort(), false, "control: 3 in the group, all online")
	disconnect(w, g, CAL)
	ok(w:player(CAL).group == g, "the game keeps the offline member in the group")
	eq(DR.CrewHere(), 2, "only the two who are online can click the portal")
	eq(DR.CrewShort(), true, "the crew is short")
	local okOpen, why = DR.SetOpen(true)
	eq(okOpen, false, "Open refused")
	eq(why, "crew", "the reason is crew")
	T.clean(w)
end)

test("crew offline 2: an open driver pauses for the crew when a member disconnects, and opens again when they are back", function()
	local w, a, DR, g = setup()
	ok(DR.SetOpen(true), "open with the crew")
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "control: not paused")
	disconnect(w, g, BEA)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	eq(DR.AutoPauseLine(), "Paused: crew not complete", "the Drive screen says so")
	local b = DR.NetBeacon()
	ok(b == nil or b.state == "paused", "not listed as open to new riders")
	w:player(BEA).online = true
	w:rosterChanged(g)
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "back online: no pause")
	ok(DR.IsOpen(), "still open, no click needed")
	T.clean(w)
end)
