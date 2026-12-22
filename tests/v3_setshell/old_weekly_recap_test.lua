-- Cases taken out of tests/look260/weekly_recap_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, mi) return os.time({ year = y, month = m, day = d, hour = h or 12, min = mi or 0, sec = 0 }) end
local LABEL = "Weekly recap"

-- saved data with two paid rides and a medal last week, one ride this week, an unpaid one last week
local function saved(extra)
	local db = {
		coach = true, newsSeen = "9.9.9",
		rides = {
			{ at = at(2026, 11, 3), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000 },
			{ at = at(2026, 11, 10), dest = "Undercity", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600, savedHow = "own" },
			{ at = at(2026, 11, 11), dest = "Ratchet", driver = "Bea Jones", driverKey = "bea jones", price = 5000, unpaid = true },
			{ at = at(2026, 11, 15, 23, 30), dest = "Gadgetzan", driver = "Mia Runner", driverKey = "mia runner", price = 6000, saved = 1200 },
			{ at = at(2026, 11, 16, 9), dest = "Moonglade", driver = "Bea Jones", driverKey = "bea jones", price = 9000, saved = 300, savedHow = "own" },
		},
		-- (the Bronze level was reached on the 3rd: saved, so the first load's backfill adds nothing this week)
		-- (2.6.0, the trophy shelf) the places medals the early rides earned (Ratchet a town, Undercity a capital), saved too
		milestones = { first = at(2026, 11, 3), tier1 = at(2026, 11, 3), rides5 = at(2026, 11, 12), explorer = at(2026, 11, 16, 9),
			town = at(2026, 11, 3), city = at(2026, 11, 3) },
		tierSeen = 1,
	}
	for k, v in pairs(extra or {}) do db[k] = v end
	return { Wuber = db }
end

local function world(extra, opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = saved(extra) })
	if opts and opts.before then opts.before(w, r) end
	T.settle(w)
	return w, r
end

local function mod(r) return r.W.Mod("UI.Weekly") end

test("weekly recap 5: the setting is on by default, sits in Settings > Riding after Favourite drivers online, search finds it, and off means no pop-up", function()
	local w, r = world()
	ok(r.W.db.weeklyRecap ~= false, "on by default")
	w:advance(8)
	mod(r).Hide()
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.OpenSettings("riding")
	w:advance(1)
	local st = r.W.UI.settings
	local sw = st.controls.weeklyRecap
	ok(sw ~= nil, "the switch is in Settings")
	if not sw then T.clean(w) return end
	local row = sw.row or sw:GetParent()
	eq(row.label and row.label:GetText(), LABEL, "the row's words")
	eq(sw.on, true, "the switch shows on")
	local atI, fav
	for i, rec in ipairs(st.index) do
		if rec.label == LABEL then atI = i end
		if rec.label == "Favourite drivers online" then fav = i end
	end
	ok(atI and fav and atI == fav + 1, "after Favourite drivers online: " .. tostring(fav) .. " / " .. tostring(atI))
	local Find = r.W.Mod("UI.Settings.Find")
	for _, words in ipairs({ "weekly", "recap", "monday" }) do
		local hit = false
		for _, m in ipairs(Find.match(words)) do if m.label == LABEL then hit = true end end
		ok(hit, "search finds it by " .. words)
	end
	-- the probe: a real click turns it off, a second on
	r:scrollIntoView(sw)
	r:clickOn(sw)
	w:advance(0.6)
	eq(r.W.db.weeklyRecap, false, "the click turned it off (saved)")
	eq(mod(r).Due(), nil, "off: nothing is due")
	r:clickOn(sw)
	w:advance(0.6)
	eq(r.W.db.weeklyRecap, true, "a second click turns it on")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
