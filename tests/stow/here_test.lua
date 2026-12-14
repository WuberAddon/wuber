-- "Am I at this spot?" (Stow.Here): a zone by the zone, a town or door by its name or pin, the reasons in their order,
-- "cannot tell" is never "there", the signal bars, and a watch that only runs while someone watches.
-- lua tests/run.lua "stow here"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function load(spot)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = spot or "Ratchet" })
	T.settle(w)
	return w, c, c.W.Stow, w:player(T.TESTCHAR)
end

local function at(S, place) return S.Here({ place = place }) end

test("stow here: a zone spot counts anywhere in the zone, a town by name or pin", function()
	local w, _, S = load("Ratchet")
	local h = at(S, "The Barrens")
	eq(h.here, true, "in the Barrens")
	eq(h.bars, 5, "full bars")
	eq(at(S, "Ratchet").here, true, "at Ratchet")
	local far = at(S, "Crossroads")
	eq(far.here, false, "not at the Crossroads")
	eq(far.reason, nil, "it can tell")
	ok(far.yards and far.yards > 300, "the yards: " .. tostring(far.yards))
	ok(far.bars >= 1 and far.bars < 5, "bars: " .. far.bars)
	eq(at(S, "Tanaris").here, false, "not in Tanaris")
	T.clean(w)
end)

test("stow here: the signal bars fill as the yards fall", function()
	local w, _, S = load()
	for _, row in ipairs({ { 9000, 1 }, { 3000, 2 }, { 1500, 3 }, { 600, 4 }, { 100, 5 } }) do
		eq(S.Bars(row[1]), row[2], row[1] .. " yd")
	end
	eq(S.Bars(nil), 1, "unknown")
	T.clean(w)
end)

test("stow here: the reasons in order: instance, taxi, dead or fighting, other continent, finding", function()
	local w, c, S, p = load("Ratchet")
	local env = c.env
	local onTaxi, pos = env.UnitOnTaxi, env.C_Map.GetPlayerMapPosition
	env.C_Map.GetPlayerMapPosition = function() return nil end
	eq(at(S, "The Barrens").reason, "finding", "no position yet")
	eq(at(S, "The Barrens").here, false, "cannot tell is never there")
	env.C_Map.GetPlayerMapPosition = pos
	eq(at(S, "Booty Bay").reason, "continent", "across the sea")
	p.combat = true
	eq(at(S, "Booty Bay").reason, "busy", "a fight comes before the continent")
	p.combat = false
	env.UnitIsDeadOrGhost = function() return true end
	eq(at(S, "Ratchet").reason, "busy", "a ghost")
	env.UnitIsDeadOrGhost = function() return false end
	env.UnitOnTaxi = function() return true end
	p.combat = true
	eq(at(S, "Ratchet").reason, "taxi", "land first, before the fight")
	p.instance = true
	eq(at(S, "Ratchet").reason, "instance", "step outside, first of all")
	eq(at(S, "Ratchet").here, false, "never there")
	p.instance, p.combat, env.UnitOnTaxi = nil, false, onTaxi
	eq(at(S, "Ratchet").here, true, "and back")
	eq(at(S, "Nowhere At All").here, false, "no such place")
	eq(S.Here(nil).here, false, "no spot")
	T.clean(w)
end)

test("stow here: a watch looks on a zone change and every two seconds, until it is stopped", function()
	local w, c, S = load()
	local n = 0
	local stop = S.Watch(function() n = n + 1 end)
	eq(n, 1, "at once")
	w:advance(4.5)
	eq(n, 3, "every two seconds")
	c:fire("ZONE_CHANGED")
	eq(n, 4, "a zone change")
	stop()
	w:advance(10)
	c:fire("ZONE_CHANGED_NEW_AREA")
	eq(n, 4, "stopped")
	T.clean(w)
end)

test("stow here: a flight master's town the place table lacks, and Light's Hope, count from their own positions", function()
	local w, c, S = load()
	local W = c.W
	local spotAt
	W.WorldPos = function() return spotAt[1], spotAt[2], spotAt[3] end
	W.ExactPlace = (function(real) return function(n) if n == "Darkshire" then return nil end return real(n) end end)(W.ExactPlace)
	spotAt = { 0, -10515.5, -1261.7 + 200 }
	eq(at(S, "Darkshire").here, true, "200 yards from its flight master")
	spotAt = { 0, -10515.5, -1261.7 + 900 }
	local h = at(S, "Darkshire")
	eq(h.here, false, "900 yards off")
	eq(h.bars, 4, "it still tells how near")
	spotAt = { 0, 2299.3, -5313.9 + 100 }
	eq(at(S, "Light's Hope Chapel").here, true, "at the flight masters, whatever the table's pin says")
	spotAt = { 1, 7793.6, -2403.5 }
	eq(at(S, "Nighthaven").here, true, "Nighthaven")
	T.clean(w)
end)
