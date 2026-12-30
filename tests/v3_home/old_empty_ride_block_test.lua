-- Cases taken out of tests/r56/empty_ride_block_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TESTCHAR = T.TESTCHAR
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H)

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function rider(w, opts)
	opts = opts or {}
	local saved = opts.saved or { Wuber = { coach = false, advanced = opts.advanced ~= false } }
	local r = T.rider(w, TESTCHAR, { screenW = 1365, screenH = 768, saved = saved })
	w:advance(15)
	if opts.advanced ~= false then r.W.SetAdvanced(true) end
	return r
end

local function showHome(w, r)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	w:advance(1)
	r.W.UI.Show("home")
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(2)
end

local function has(r, text) return #r:findText(text, false, true) > 0 end
local function texts(r) return T.list(r:visibleTexts()):sub(1, 500) end

test("10a empty ride: block shows with no driver open, greyed, no price or Book, bell works, gone when driver opens", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Org One", { dest = "Orgrimmar", price = 5000 })
	beacon(w, "Org Two", { dest = "Orgrimmar", price = 7500 })
	beacon(w, "Bb One", { dest = "Booty Bay", price = 10000 })
	w:advance(200) -- expire all open drivers
	r.W.db.seenDrivers["org one"].at = r.env.time() - 3600
	r.W.db.seenDrivers["org two"].at = r.env.time() - 2400
	r.W.db.seenDrivers["bb one"].at = r.env.time() - 600
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local sb = parts(r.env)(s).seenBlock
	ok(sb and H.visible(sb), "seenBlock is visible: " .. texts(r))
	ok(has(r, "No driver is open right now."), "block heading says no driver is open right now: " .. texts(r))
	ok(has(r, "Seen earlier today"), "Seen earlier today header shows: " .. texts(r))
	ok(has(r, "Orgrimmar, 2 drivers, 40 min ago"), "Orgrimmar row shows count and age: " .. texts(r))
	ok(has(r, "Booty Bay, 1 driver, 10 min ago"), "Booty Bay row shows 1 driver and age: " .. texts(r))
	ok(not has(r, "Seen in the last 48 hours:"), "old 48h chips do not duplicate the block")
	ok(not has(r, "50s") and not has(r, "75s") and not has(r, "1g"), "no price shown in block: " .. texts(r))
	ok(not has(r, "Book"), "no Book button in block")
	ok(sb.strip and H.visible(sb.strip), "24-hour strip is visible")

	-- Bell on row toggles watch both ways
	local row = sb.rows[1]
	ok(row and H.visible(row) and row.bell and H.visible(row.bell), "row 1 and its bell are visible")
	eq(r.W.UI.IsWatching("Booty Bay"), false, "not watching Booty Bay yet")
	r:clickOn(row.bell)
	w:advance(1)
	eq(r.W.UI.IsWatching("Booty Bay"), true, "bell click turns watch on")
	r:clickOn(row.bell)
	w:advance(1)
	eq(r.W.UI.IsWatching("Booty Bay"), false, "second bell click turns watch off")

	-- Gone as soon as a driver opens
	beacon(w, "Live One", { dest = "Ratchet", price = 5000 })
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(sb), "seenBlock hidden as soon as a driver opens")
	ok(not has(r, "No driver is open right now."), "empty heading gone when driver opens")
	T.clean(w)
end)

test("10a empty ride: Watch again shows when watch ended (both ways)", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Org One", { dest = "Orgrimmar", price = 5000 })
	w:advance(200)
	r.W.db.seenDrivers["org one"].at = r.env.time() - 600
	showHome(w, r)

	local sb = parts(r.env)(r.W.UI.state.screens.home).seenBlock
	ok(sb and H.visible(sb), "seenBlock visible")
	eq(r.W.WatchEnded("Orgrimmar"), false, "watch not ended yet")
	ok(not has(r, "Watch again"), "no Watch again before watch ended")

	-- Mark watch ended via 24h expiry (real 10d flow)
	local clockNow = r.env.time()
	r.env.time = function() return clockNow end
	r.W.ToggleWatch("Orgrimmar")
	clockNow = clockNow + 86401
	r.W.db.seenDrivers["org one"].at = clockNow - 600
	eq(r.W.WatchEnded("Orgrimmar"), true, "watch ended after 24h")
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(has(r, "Watch again"), "Watch again shows when watch ended: " .. texts(r))

	-- Clicking Watch again starts watching again and clears Watch again
	r:clickOn(sb.rows[1].bell)
	w:advance(1)
	eq(r.W.IsWatched("Orgrimmar"), true, "clicking Watch again re-enables watch")
	eq(r.W.WatchEnded("Orgrimmar"), false, "WatchEnded cleared")
	ok(not has(r, "Watch again"), "Watch again text gone once watching again")
	T.clean(w)
end)

test("10a empty ride: search matching nobody while driver is open elsewhere shows no block and no 'No driver is open right now.'", function()
	local w = T.newWorld()
	local r = rider(w)
	beacon(w, "Org One", { dest = "Orgrimmar", price = 5000 })
	w:advance(200)
	r.W.db.seenDrivers["org one"].at = r.env.time() - 600
	beacon(w, "Live One", { dest = "Ratchet", price = 5000 })
	showHome(w, r)

	r.W.UI.SetSearch("Booty Bay")
	w:advance(2)
	local s = r.W.UI.state.screens.home
	local sb = parts(r.env)(s).seenBlock
	ok(not (sb and H.visible(sb)), "no seenBlock during unmatched search")
	ok(not has(r, "No driver is open right now."), "no 'No driver is open right now.' during search: " .. texts(r))
	ok(not has(r, "Seen earlier today"), "no 'Seen earlier today' during search")
	ok(has(r, "Booty Bay"), "empty search state for Booty Bay shows")
	T.clean(w)
end)

test("10a empty ride: with Group Finder on and 3 seen places, the button and the first place are in sight", function()
	local w = T.newWorld()
	local r = rider(w)
	r.env.C_LFGList = { HasActiveEntryInfo = function() return false end }
	dofile(T.dir .. "/lib/group_finder_on.lua")(r.W)
	r.W.db.groupFinder = true
	beacon(w, "Fms One", { dest = "Feathermoon Stronghold", price = 5000 })
	beacon(w, "Fms Two", { dest = "Feathermoon Stronghold", price = 5000 })
	beacon(w, "Org One", { dest = "Orgrimmar", price = 5000 })
	beacon(w, "Bb One", { dest = "Booty Bay", price = 5000 })
	w:advance(200)
	r.W.db.seenDrivers["fms one"].at = r.env.time() - 2400
	r.W.db.seenDrivers["fms two"].at = r.env.time() - 2400
	r.W.db.seenDrivers["org one"].at = r.env.time() - 3600
	r.W.db.seenDrivers["bb one"].at = r.env.time() - 7200
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	local sb = e.seenBlock
	ok(sb and H.visible(sb), "seenBlock visible with Group Finder on")
	ok(H.visible(e.watch), "Tell me when a driver opens visible")
	-- (3.0.0) the big portal gives its room to them, the button lies in the pinned foot, and the places stand right under the title
	ok(s.main:GetBottom() >= s.view:GetBottom(), "the main button is whole")
	local row = sb.rows[1]
	ok(row:GetBottom() >= s.main:GetTop() and row:GetTop() <= s.clip:GetTop(), "the first place is in sight without scrolling")
	ok(e.title:GetTop() <= s.clip:GetTop() and e.title:GetBottom() > row:GetTop(), "under the title")
	T.clean(w)
end)

test("10a empty ride: SeenToday and minimap hover ignore drivers from another ruleset (EU-RP skips EU-PvP)", function()
	local w = T.newWorld({ realm = "CAMWOW EU1 Realm 3 RP" })
	local r = rider(w)
	eq(r.W.Ruleset(), "EU-RP", "rider is on EU-RP")

	-- Account-wide seenDrivers has a PvP driver seen 10 min ago (place distinct from rider's own zone)
	r.W.db.seenDrivers["pvp lock"] = {
		name = "Pvp Lock", addr = "Pvp Lock", place = "Gadgetzan",
		at = r.env.time() - 600, ruleset = "EU-PvP",
	}
	eq(#r.W.DriverList.SeenToday(r.env.time()), 0, "EU-PvP driver excluded from EU-RP SeenToday")

	showHome(w, r)
	local s = r.W.UI.state.screens.home
	local sb = parts(r.env)(s).seenBlock
	ok(not (sb and H.visible(sb)), "seenBlock hidden when only another ruleset's driver was seen")
	ok(not has(r, "Seen earlier today"), "Seen earlier today hidden for other ruleset")
	ok(not has(r, "Gadgetzan"), "other ruleset place not shown on empty Ride screen")

	local mm = r.env.WuberMinimapButton
	ok(mm and H.visible(mm), "minimap button visible")
	r:hoverOn(mm)
	local card = r.env.WuberTip
	local line1 = card and card.lines and card.lines[1] and card.lines[1]:GetText() or ""
	ok(line1:find("0 drivers open now", 1, true), "minimap hover ignores other ruleset: " .. tostring(line1))
	r:moveMouse(0, 0)

	-- Positive side: a driver from this same ruleset (EU-RP) IS shown in both places
	r.W.db.seenDrivers["rp lock"] = {
		name = "Rp Lock", addr = "Rp Lock", place = "Booty Bay",
		at = r.env.time() - 600, ruleset = "EU-RP",
	}
	local list = r.W.DriverList.SeenToday(r.env.time())
	eq(#list, 1, "same-ruleset driver included in SeenToday")
	eq(list[1].place, "Booty Bay", "only EU-RP place returned")

	r.W.UI.Refresh(true)
	w:advance(1)
	sb = parts(r.env)(s).seenBlock
	ok(sb and H.visible(sb), "seenBlock visible for same-ruleset driver")
	ok(has(r, "Booty Bay, 1 driver, 10 min ago"), "same-ruleset place shown in Seen earlier today: " .. texts(r))
	ok(not has(r, "Gadgetzan"), "other ruleset place still absent")

	r:hoverOn(mm)
	card = r.env.WuberTip
	line1 = card and card.lines and card.lines[1] and card.lines[1]:GetText() or ""
	eq(line1, "No driver open. Seen earlier: Booty Bay.", "minimap hover names only same-ruleset place")
	r:moveMouse(0, 0)
	T.clean(w)
end)

test("12t empty ride: Watch again button fits without truncation in all nine locales", function()
	local locales = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
	for _, loc in ipairs(locales) do
		local w = T.newWorld()
		local r = T.rider(w, TESTCHAR, {
			screenW = 1365, screenH = 768, locale = loc, languageOn = true,
			saved = { Wuber = { coach = false, advanced = true } },
		})
		w:advance(15)
		r.W.SetAdvanced(true)
		beacon(w, "Org One", { dest = "Orgrimmar", price = 5000 })
		w:advance(200)
		local clockNow = r.env.time()
		r.env.time = function() return clockNow end
		r.W.ToggleWatch("Orgrimmar")
		clockNow = clockNow + 86401
		r.W.db.seenDrivers["org one"].at = clockNow - 600
		showHome(w, r)
		local sb = parts(r.env)(r.W.UI.state.screens.home).seenBlock
		ok(sb and H.visible(sb), loc .. ": seenBlock visible")
		local row = sb.rows[1]
		local bell = row and row.bell
		ok(bell and bell.label and bell.label:IsShown(), loc .. ": Watch again label shown")
		local word = r.W.L["Watch again"]
		ok(type(word) == "string" and word ~= "" and word ~= "Watch again", loc .. ": Watch again translated (" .. tostring(word) .. ")")
		eq(bell.label:GetText(), word, loc .. ": label displays translated Watch again")
		ok(not bell.label:IsTruncated(), loc .. ": Watch again not truncated (" .. tostring(word) .. ", bellW=" .. tostring(bell:GetWidth()) .. ")")
		local room = bell:GetWidth() - 30
		local strW = bell.label:GetStringWidth() or 0
		ok(room >= strW, loc .. ": bell inner room (" .. tostring(room) .. ") >= text width (" .. tostring(strW) .. ") for " .. tostring(word))
		ok((row.text:GetWidth() or 0) >= 100, loc .. ": row text keeps >= 100px width")
		T.clean(w)
	end
end)
