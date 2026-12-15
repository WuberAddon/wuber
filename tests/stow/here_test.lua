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
	local pos = env.C_Map.GetPlayerMapPosition
	env.C_Map.GetPlayerMapPosition = function() return nil end
	eq(at(S, "The Barrens").reason, "finding", "no position yet")
	eq(at(S, "The Barrens").here, false, "cannot tell is never there")
	env.C_Map.GetPlayerMapPosition = pos
	eq(at(S, "Booty Bay").reason, "continent", "across the sea")
	p.combat = true
	eq(at(S, "Booty Bay").reason, "busy", "a fight comes before the continent")
	p.combat = false
	p.dead = true
	eq(at(S, "Ratchet").reason, "busy", "a ghost")
	p.dead = false
	p.onTaxi, p.combat = true, true
	eq(at(S, "Ratchet").reason, "taxi", "land first, before the fight")
	p.instance = true
	eq(at(S, "Ratchet").reason, "instance", "step outside, first of all")
	eq(at(S, "Ratchet").here, false, "never there")
	p.instance, p.combat, p.onTaxi = nil, false, false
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

-- the player at a world position (yards), on the continent's own map, in a zone that is not itself a town
local function standAt(w, p, cont, wx, wy, zone)
	local mapID = cont == 1 and 1414 or 1415
	local x, y = T.H.fromWorld(cont, wx, wy, mapID)
	w:placePlayer(p, { mapID = mapID, x = x, y = y, zone = zone, sub = "" })
end

test("stow here: a flight master's town, and Light's Hope, count from their own positions", function()
	local w, _, S, p = load()
	standAt(w, p, 0, -10515.5, -1261.7 + 200, "Duskwood")
	eq(at(S, "Darkshire").here, true, "200 yards from its flight master")
	standAt(w, p, 0, -10515.5, -1261.7 + 900, "Duskwood")
	local h = at(S, "Darkshire")
	eq(h.here, false, "900 yards off")
	eq(h.bars, 4, "it still tells how near")
	standAt(w, p, 0, 2299.3, -5313.9 + 100, "Eastern Plaguelands")
	eq(at(S, "Light's Hope Chapel").here, true, "at the flight masters, whatever the table's pin says")
	standAt(w, p, 1, 7793.6, -2403.5, "Moonglade")
	eq(at(S, "Nighthaven").here, true, "Nighthaven")
	T.clean(w)
end)

test("stow here: a pinned town the place table also has is measured from the table, Light's Hope from its pin", function()
	local w, c, S, p = load()
	local W = c.W
	local checked = 0
	for name, pin in pairs(S.PINS) do
		local place = W.ExactPlace(name)
		if place and not S.ALWAYS[name] then
			local cont, wx, wy = W.PlaceWorld(place)
			standAt(w, p, cont, wx, wy, "Nowhere")
			local h = at(S, name)
			eq(h.here, true, name .. ": at the table's spot")
			ok(h.yards and h.yards < 1, name .. ": yards from the table's spot: " .. tostring(h.yards))
			checked = checked + 1
		end
	end
	ok(checked > 0, "some town has both")
	-- Light's Hope is the other way round: the table's map pin is not where its flight masters stand
	local cont, wx, wy = W.PlaceWorld(W.ExactPlace("Light's Hope Chapel"))
	standAt(w, p, cont, wx, wy, "Eastern Plaguelands")
	local h = at(S, "Light's Hope Chapel")
	eq(h.here, false, "not at the table's pin")
	ok(h.yards and h.yards > 1000, "measured from the flight masters: " .. tostring(h.yards))
	T.clean(w)
end)

-- The developer Lab's "pretend this spot is here" switch (Stow.LabSpotOverride): nothing a player has can turn it on.
local function addonLoaded(c, name, on)
	local C = c.env.C_AddOns
	local real = C.IsAddOnLoaded
	C.IsAddOnLoaded = function(n)
		if n == name then return on, on end
		return real(n)
	end
end

test("stow here: the Lab's pretend switch is ignored without the Lab addon", function()
	local w, c, S = load("Ratchet")
	eq(S.LabSpotOverride, nil, "off to begin with")
	S.LabSpotOverride = "Booty Bay"
	local h = at(S, "Booty Bay")
	eq(h.here, false, "no Lab, no pretending")
	eq(h.reason, "continent", "the real answer")
	addonLoaded(c, "WuberLab", false)
	eq(at(S, "Booty Bay").here, false, "installed but not loaded is not loaded")
	T.clean(w)
end)

test("stow here: with the Lab loaded the pretend switch moves one spot only, and a fight still stops it", function()
	local w, c, S, p = load("Ratchet")
	addonLoaded(c, "WuberLab", true)
	eq(at(S, "Booty Bay").here, false, "the Lab alone changes nothing")
	S.LabSpotOverride = "Booty Bay"
	local h = at(S, "Booty Bay")
	eq(h.here, true, "pretended")
	eq(h.bars, 5)
	eq(at(S, "Tanaris").here, false, "another spot is not")
	eq(at(S, "Ratchet").here, true, "where you really are still counts")
	p.combat = true
	eq(at(S, "Booty Bay").reason, "busy", "not in a fight")
	p.combat = false
	S.LabSpotOverride = nil
	eq(at(S, "Booty Bay").here, false, "switched off again")
	T.clean(w)
end)

test("stow here: the pretend switch is never saved, is gone after a reload, and nothing else in Wuber writes it", function()
	local w, c, S = load("Ratchet")
	S.LabSpotOverride = "Booty Bay"
	local function holds(t, seen)
		if type(t) ~= "table" or seen[t] then return false end
		seen[t] = true
		for k, v in pairs(t) do
			if k == "LabSpotOverride" or v == "Booty Bay" and k == "override" or holds(v, seen) then return true end
		end
		return false
	end
	ok(not holds(c.W.db, {}), "not in the account's saved values")
	ok(not holds(c.W.Char(), {}), "nor the character's")
	c = w:reload(c)
	T.settle(w)
	eq(c.W.Stow.LabSpotOverride, nil, "a reload clears it")
	-- no Settings row and no slash command can set it: no Wuber file but Stow/Here.lua names it at all
	local named = {}
	for line in (T.readFile(T.dir .. "/../Wuber/Wuber.toc") or ""):gmatch("[^\r\n]+") do
		if line:match("%.lua%s*$") and line:sub(1, 1) ~= "#" then
			local path = line:gsub("%s+$", ""):gsub("\\", "/")
			local src = T.readFile(T.dir .. "/../Wuber/" .. path)
			ok(src, path)
			if src and src:find("LabSpotOverride", 1, true) then named[#named + 1] = path end
		end
	end
	eq(table.concat(named, " "), "Stow/Here.lua", "only the reader")
	local here = T.readFile(T.dir .. "/../Wuber/Stow/Here.lua"):gsub("%-%-[^\n]*", "")
	ok(not here:find("LabSpotOverride%s*=[^=]"), "and it never sets it")
	T.clean(w)
end)