-- Cases taken out of tests/round13_c.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

local MIA = "Mia Runner"
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

local function driverEntry(r, name, dest, state, extra)
	local key = name:lower()
	local e = { name = name, key = key, dest = dest, price = 5000, state = state or "open", team = 3,
		service = name:match("^(%S+)") .. "'s Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	for k, v in pairs(extra or {}) do e[k] = v end
	r.W.drivers[key] = e
	return e
end

-- a rider in Orgrimmar with Mia open to Undercity; folded unless wide
local function riderWorld(wide)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, wide and { screenW = 2560, screenH = 1440 } or { screenW = 1365, screenH = 768 })
	if wide then r.wide = true end
	w:advance(15)
	r.W.drivers = r.W.drivers or {}
	driverEntry(r, MIA, "Undercity")
	if wide then r.W.db.coach = true else r.W.db.fold = { v = 1, pages = {}, narrow = true } end
	return w, r
end

local function show(w, r, screen, key)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show(screen, key)
	w:advance(1.5)
	return r.W.UI.state.screens[screen]
end

---------------------------------------------------------------------------
-- I12, I25. Trips
---------------------------------------------------------------------------

-- 11 paid rides to 2 places, 1h 50m saved; nothing recorded in W.db.milestones; the tour's level
-- (TierProgress 1, 12, 3, 25: another count)
local function tripsWorld()
	local w, r = riderWorld()
	local W = r.W
	W.db.rides, W.db.milestones, W.db.tierSeen = {}, {}, nil
	local stamp = r.env.time() - 86400 * 20
	for i = 1, 11 do
		W.db.rides[i] = { dest = i % 2 == 0 and "Undercity" or "Ratchet", driver = MIA, driverKey = "mia runner",
			price = 5000, at = stamp + i * 3600 * 30, saved = 600, savedValue = 1500 }
	end
	W.RebuildTotals()
	W.db.milestones = {}
	W.TierProgress = function() return 1, 12, 3, 25 end
	local s = show(w, r, "trips")
	w:advance(3)
	return w, r, W.UI.trips
end

local function cellNamed(tr, name)
	for _, c in ipairs(tr.cells) do
		-- a medal below the folded view is hidden by Trips; its state is still the cell's
		if c.m and (c.m.name == name or c.m.id == name) then return c end
	end
end

test("r13 c: I12 - Trips counts the rides once: the line under the time and the level card agree", function()
	local w, r, tr = tripsWorld()
	eq(r.W.Stats().rides, 11, "11 paid rides")
	ok(tr.hero.line.wuberText:find("11 rides across 2 places", 1, true), "the line under the time: " .. tostring(tr.hero.line.wuberText))
	eq(tr.level.title.wuberText, "Silver Rider", "11 rides is Silver (from 10)")
	eq(tr.level.sub.wuberText, "14 more to Gold", "the level card from the same number: 11 and 14 are the 25 of Gold")
	local said = 0
	for _, text in ipairs(r:visibleTexts()) do if text:find("11 rides", 1, true) then said = said + 1 end end
	eq(said, 1, "(3.0.0) the count is said once on the page")
	ok(not has(r, "12 rides", true), "no other count: " .. texts(r))
	clean(w)
end)

test("r13 c: I12 - a milestone whose rule holds shows earned (Hour Saver with 1h 50m saved)", function()
	local w, r, tr = tripsWorld()
	local hs = cellNamed(tr, "hoursaver")
	ok(hs, "the Hour Saver cell")
	ok(hs.m.earned, "Hour Saver earned at 1h 50m")
	local c = r.W.Theme.ATLAS.ms_tile_time
	local l, rr, t, b = hs.medal.tile:GetTexCoord()
	ok(tostring(T.S[hs.medal.tile] and T.S[hs.medal.tile].texture):find("icons", 1, true)
		and math.abs(l - c[1]) < 1e-4 and math.abs(rr - c[2]) < 1e-4 and math.abs(t - c[3]) < 1e-4 and math.abs(b - c[4]) < 1e-4,
		"(2.6.0) its time-saved tile, not the grey one")
	ok(cellNamed(tr, "rides10").m.earned and not cellNamed(tr, "rides25").m.earned, "10 Rides earned, 25 not")
	-- (review) recorded by the recorder, so W.db.milestones is the one source: it stays earned when
	-- the rule stops holding (a streak that ends)
	ok(r.W.db.milestones.hoursaver, "Hour Saver recorded in W.db.milestones")
	local real = r.W.Stats
	r.W.Stats = function() local s = real() s.saved, s.savedValue = 0, 0 return s end
	r.W.UI.UpdateTrips()
	w:advance(1)
	ok(cellNamed(tr, "hoursaver").m.earned, "still earned once the rule no longer holds")
	r.W.Stats = real
	-- (re-review) the recorder's celebration: a milestone that comes true without a new trip
	-- fires MILESTONE once when Trips opens; opening it again fires nothing
	local function openAgain()
		r.W.UI.Show("home")
		w:advance(1)
		r.W.UI.Show("trips")
		w:advance(1)
	end
	r.W.db.milestones.hoursaver = nil
	local fired, fire = {}, r.W.Fire
	r.W.Fire = function(name, ...)
		if name == "MILESTONE" then fired[#fired + 1] = select(2, ...) end
		return fire(name, ...)
	end
	openAgain()
	eq(#fired, 1, "one MILESTONE")
	ok(type(fired[1]) == "table" and table.concat(fired[1], ","):find("hoursaver", 1, true), "Hour Saver in it")
	openAgain()
	eq(#fired, 1, "not again")
	r.W.Fire = fire
	clean(w)
end)

test("r13 c: I25 - TIME SAVED is a plain label (no pill); the milestones have no glow", function()
	local w, r, tr = tripsWorld()
	ok(has(r, "^Time saved$"), "the label: " .. texts(r))
	eq(tr.hero.label:GetObjectType(), "FontString", "words only, no pill behind TIME SAVED (Wrapped is the button)")
	local lit = {}
	for _, c in ipairs(tr.cells) do
		if c:IsShown() and c.m.earned then lit[#lit + 1] = c end
	end
	ok(#lit >= 3, "earned cells: " .. #lit)
	for _, c in ipairs(lit) do
		-- (design 1) no glow: the halo is an empty object, nothing drawn behind an earned cell
		ok(c.halo == nil or next(c.halo) == nil, "no glow on " .. c.m.id)
	end
	clean(w)
end)
