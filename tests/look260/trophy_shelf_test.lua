-- (2.6.0) The Trophy shelf and the new milestones.
-- Milestones (Core/Stats.lua W.MILESTONES): ride streaks (rides on 3 and on 7 local days in a row, the longest run so
-- far), the first ride to a capital city, a town and a dungeon or raid (the place table's kind for every place the
-- lifetime totals hold), and the Clicker medals: 1, 10 and 50 portal clicks for Warlocks this player offered to click for
-- through the Clickers board (Net.Clickers: only this character's own HELP during a summon, DRIVE_RITUAL "h" with it
-- as the helper, for a crew whose caster or captain it offered to). Saved stats from before load unchanged; the first
-- load marks what old trips already earned silently (W.InitDB, db.milestonesFor), so an update fires no MILESTONE.
-- The shelf (UI/Rider/Shelf.lua): the trophy button on the Milestones card of the Trips tab opens one page with every
-- milestone, driver title and rider level, grouped, earned in colour, the rest grey with a how-to line under each.
-- Before this change every test here failed (no such milestones, no shelf, no button); 8 is a guard.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = T.S or H.state -- a fake texture's state (its file, desaturated)
local ANA, DAN, BEA, CAL = "Ana Smith", "Dan Clicker", "Bea Jones", "Cal Brown"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- noon (local) on day n after 1 Nov 2026
local function dayAt(n, hour) return os.time({ year = 2026, month = 11, day = 1 + n, hour = hour or 12 }) end

local function trip(at, dest) return { at = at, driver = "Mia Runner", driverKey = "mia runner", dest = dest or "Ratchet", price = 5000, stars = 5 } end

local function riderWorld()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	r.W.db.rides, r.W.db.milestones, r.W.db.tierSeen, r.W.db.totals = {}, {}, nil, nil
	r.W.RebuildTotals()
	r.events = 0
	r.W.Listen("MILESTONE", function() r.events = r.events + 1 end)
	return w, r
end

local function earned(r, id) return r.W.db.milestones[id] ~= nil end

test("trophy shelf 1: streaks count local days in a row; the longest run stays earned after a gap", function()
	local w, r = riderWorld()
	local W = r.W
	W.AddTrip(trip(dayAt(0)))
	W.AddTrip(trip(dayAt(1, 23)))
	W.CheckMilestones()
	ok(not earned(r, "streak3"), "2 days: not yet")
	-- 00:30 local on the third day is a new local day (not the same one as 23:00 the evening before)
	W.AddTrip(trip(dayAt(2, 0) + 1800))
	W.CheckMilestones()
	ok(earned(r, "streak3"), "3 local days in a row: Three in a Row (best " .. tostring(W.Stats().bestStreak) .. ")")
	ok(not earned(r, "streak7"), "not a week yet")
	-- a gap, then 4 days: still not 7; then 7 in a row
	for d = 5, 8 do W.AddTrip(trip(dayAt(d))) end
	W.CheckMilestones()
	ok(not earned(r, "streak7"), "4 days after a gap is not 7")
	eq(W.Stats().bestStreak, 4, "the longest run so far")
	for d = 9, 11 do W.AddTrip(trip(dayAt(d))) end
	W.CheckMilestones()
	ok(earned(r, "streak7"), "7 days in a row: Week Streak")
	-- two rides on one day count one day
	local before = W.Stats().bestStreak
	W.AddTrip(trip(dayAt(11, 18)))
	eq(W.Stats().bestStreak, before, "a second ride the same day adds no day")
	eq(W.MilestoneInfo("streak3").icon, "ms_flame", "the flame glyph")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("trophy shelf 2: the first ride to a capital city, a town and a dungeon; a whole zone is none of them", function()
	local w, r = riderWorld()
	local W = r.W
	eq(W.PlaceFamily("Undercity"), "city", "Undercity is a city")
	eq(W.PlaceFamily("booty"), "town", "Booty Bay (as typed) is a town")
	eq(W.PlaceFamily("sm"), "dungeon", "Scarlet Monastery is a dungeon")
	eq(W.PlaceFamily("The Barrens"), nil, "a whole zone is no family")
	eq(W.PlaceFamily("somewhere odd"), nil, "a place Wuber does not know")
	W.AddTrip(trip(dayAt(0), "The Barrens"))
	W.CheckMilestones()
	ok(not (earned(r, "city") or earned(r, "town") or earned(r, "dungeon")), "a whole zone earns none")
	W.AddTrip(trip(dayAt(0, 13), "Undercity"))
	W.CheckMilestones()
	ok(earned(r, "city") and not earned(r, "town"), "First City only")
	W.AddTrip(trip(dayAt(0, 14), "Ratchet"))
	W.AddTrip(trip(dayAt(0, 15), "Scarlet Monastery"))
	W.CheckMilestones()
	ok(earned(r, "town") and earned(r, "dungeon"), "First Town and First Dungeon")
	-- the lifetime totals keep the places past the 100 saved trips
	for i = 1, 100 do W.AddTrip(trip(dayAt(1) + i, "Ratchet")) end
	local s = W.Stats()
	ok(s.city and s.dungeon, "still known after the trips were trimmed")
	T.clean(w)
end)

-- A Warlock ANA whose crew is short asks for clickers; DAN (a Mage with Wuber) sees her on the board.
local function boardWorld()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } } } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

-- what Drive.Queue fires in a crew window when a helper's HELP is believed during a rider's summon
local function help(c, helper, caster)
	c.W.Fire("DRIVE_RITUAL", "Rider One", "h", { mine = helper == key(DAN), helper = helper, caster = caster, key = "rider one" })
end

test("trophy shelf 3: Clicker medals count only this player's own portal clicks for a Warlock offered to on the board", function()
	local w, a, d = boardWorld()
	local W = d.W
	W.db.milestones = {}
	-- before any offer: a click counts nothing (no board, no medal)
	help(d, key(DAN), key(ANA))
	eq(W.Stats().clicks, 0, "no offer yet: not a board click")
	eq(a.W.Clickers.Ask(true), true, "Ana asks for clickers")
	w:advance(2)
	eq(#W.Clickers.List(), 1, "Dan sees her on the board")
	local sentBefore = #w:messages(nil, DAN)
	eq(W.Clickers.Offer(key(ANA)), true, "Dan offers (one whisper, as before)")
	w:advance(1)
	eq(#w:messages(nil, DAN) - sentBefore, 1, "the offer is the only message")
	ok(W.Clickers.Via(key(ANA)), "the offer is remembered")
	ok(type(W.db.clicker) == "table" and type(W.db.clicker.via[key(ANA)]) == "number", "saved (a /reload keeps it)")
	-- another helper's click, a cast, and a click for a Warlock never offered to: nothing
	help(d, key(BEA), key(ANA))
	W.Fire("DRIVE_RITUAL", "Rider One", "s", { helper = key(DAN), caster = key(ANA) })
	help(d, key(DAN), "zed caster")
	eq(W.Stats().clicks, 0, "only Dan's own click for Ana's crew counts")
	-- Dan's own click on Ana's portal: one
	help(d, key(DAN), key(ANA))
	eq(W.Stats().clicks, 1, "one real click")
	ok(earned(d, "click1"), "First Click")
	for _ = 2, 10 do help(d, key(DAN), key(ANA)) end
	ok(earned(d, "click10") and not earned(d, "click50"), "10 Clicks, not yet 50")
	-- an offer older than W.CLICK_VIA_DAYS no longer counts
	W.db.clicker.via[key(ANA)] = W.db.clicker.via[key(ANA)] - (W.CLICK_VIA_DAYS + 1) * 86400
	help(d, key(DAN), key(ANA))
	eq(W.Stats().clicks, 10, "an old offer: not a board click any more")
	eq(#w:messages(nil, DAN) - sentBefore, 1, "counting the clicks sent nothing")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("trophy shelf 4: saved stats from before load unchanged; what old trips earned is marked silently, once", function()
	local w = T.newWorld()
	-- a 2.5 player: three days in a row and a ride to Undercity, totals saved without bestStreak, older milestones
	local rides = {}
	for i = 0, 2 do rides[#rides + 1] = trip(dayAt(i), i == 1 and "Undercity" or "Ratchet") end
	local totals = { paidOnly = true, rides = 3, spent = 15000, saved = 0, savedValue = 0, placeCount = 2,
		places = { ratchet = true, undercity = true }, drivers = { ["mia runner"] = { name = "Mia Runner", n = 3 } },
		firstAt = rides[1].at, lastAt = rides[3].at, lastDay = 99999, streak = 1 }
	local saved = { Wuber = { rides = rides, totals = totals, progressReady = true, tierSeen = 1,
		milestones = { first = rides[1].at, tier1 = rides[3].at } } }
	local r = T.rider(w, T.TESTCHAR, { saved = saved })
	r.events = 0
	r.W.Listen("MILESTONE", function() r.events = r.events + 1 end)
	T.settle(w)
	local db = r.W.db
	eq(db.totals.rides, 3, "rides unchanged")
	eq(db.totals.placeCount, 2, "places unchanged")
	eq(db.totals.streak, 1, "the saved streak unchanged")
	eq(db.totals.bestStreak, nil, "nothing new written into the saved totals")
	eq(db.milestones.first, rides[1].at, "an old milestone keeps its day")
	ok(db.milestones.streak3 ~= nil, "Three in a Row from the old trips (the longest run they show)")
	ok(db.milestones.city ~= nil and db.milestones.town ~= nil, "First City and First Town from the saved places")
	eq(db.milestonesFor, "2.6.0", "marked once")
	r.W.UI.Toggle(true)
	w:advance(4)
	r.W.UI.Show("trips")
	w:advance(3)
	eq(r.events, 0, "no MILESTONE: no flood of cards or toasts after the update")
	local Moments = r.W.Mod("UI.Moments")
	eq(Moments and Moments.popCount and Moments.popCount() or 0, 0, "no milestone card waiting")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

-- the Trips tab in Advanced (the Milestones card shows there) with a few rides
local function tripsOpen()
	local w, r = riderWorld()
	local W = r.W
	W.db.advanced = true
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	for i = 0, 2 do W.AddTrip(trip(dayAt(i), i == 0 and "Undercity" or "Ratchet")) end
	W.CheckMilestones(true)
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("trips")
	w:advance(2)
	return w, r, W.UI.trips
end

local function texName(tex) return tostring(S[tex] and S[tex].texture or "") end

test("trophy shelf 5 (probe): the trophy button on the Milestones card opens the shelf; its x closes it", function()
	local w, r, tr = tripsOpen()
	local b = tr.shelfBtn
	ok(b ~= nil, "the button")
	if not b then T.clean(w) return end
	-- the card scrolled up to the top of the view (the button hides with the Milestones heading while the heading
	-- lies in the "Scroll for more" band at the bottom, the heading's own rule)
	tr.scrollTarget = math.max(0, math.min(tr.scrollMax or 0, (tr.gridTop or 0) - 70))
	w:advance(1)
	ok(H.visible(b), "shown on the Milestones card (heading shown: " .. tostring(tr.mHead:IsShown()) .. ", scroll " .. tostring(tr.scroll) .. "/" .. tostring(tr.scrollMax) .. ")")
	local tl, tr2, tt, tb = b.glyph:GetTexCoord()
	local tc = r.W.Theme.ATLAS.trophy
	ok(texName(b.glyph):find("icons", 1, true)
		and math.abs(tl - tc[1]) < 1e-4 and math.abs(tr2 - tc[2]) < 1e-4 and math.abs(tt - tc[3]) < 1e-4 and math.abs(tb - tc[4]) < 1e-4,
		"a trophy glyph: " .. texName(b.glyph))
	eq(r.W.UI.ShelfShown(), false, "closed before the click")
	r:clickOn(b)
	w:advance(1)
	eq(r.W.UI.ShelfShown(), true, "the click opened the Trophy shelf")
	local sh = r.W.UI.ShelfFrame()
	eq(sh.title.wuberText, "Trophy shelf", "its title")
	ok(tostring(sh.sub.wuberText):find("of %d+ earned") ~= nil, "the count: " .. tostring(sh.sub.wuberText))
	ok(r:topAt(sh.close) == sh.close, "the shelf's x is on top (not under the window's buttons): " .. tostring(r:topAt(sh.close) and r:topAt(sh.close):GetDebugName()))
	r:clickOn(sh.close)
	w:advance(1)
	eq(r.W.UI.ShelfShown(), false, "the x closed it")
	eq(r.W.UI.IsShown(), true, "the window stays open")
	-- hiding the Trips page (here: closing the window) puts it away too: no open sheet left that nobody can see
	r.W.UI.OpenShelf()
	w:advance(1)
	eq(r.W.UI.ShelfShown(), true, "open again (open " .. tostring(sh.open) .. ", shown " .. tostring(sh:IsShown()) .. ", host visible " .. tostring(r.W.UI.trips.body:IsVisible()) .. ", host shown " .. tostring(r.W.UI.trips.body:IsShown()) .. ", window " .. tostring(r.W.UI.IsShown()) .. ")")
	r.W.UI.Toggle(false)
	w:advance(1)
	eq(sh.open, false, "the Trips page hidden: the shelf closed")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("trophy shelf 6: every milestone, driver title and rider level, grouped; earned in colour, the rest grey with a how-to line", function()
	local w, r, tr = tripsOpen()
	local W = r.W
	local groups = W.UI.ShelfGroups()
	local ids = {}
	for _, g in ipairs(groups) do ids[#ids + 1] = g.id end
	eq(table.concat(ids, ","), "rides,places,time,extras,driving,titles,levels", "the groups, in order")
	local n = 0
	for _, g in ipairs(groups) do n = n + #g.items end
	eq(n, #W.MILESTONES + #W.RANKS + #W.TIERS, "every milestone, title and level once")
	W.UI.OpenShelf()
	w:advance(1)
	local sh, rows, heads = W.UI.ShelfFrame()
	local heads2 = {}
	for _, h in ipairs(heads) do if H.visible(h) or h:IsShown() then heads2[#heads2 + 1] = h.wuberText end end
	eq(table.concat(heads2, "|"), "Rides|Places|Time saved|Extras|Driving|Driver titles|Rider levels", "the group headings")
	local byId = {}
	for _, row in ipairs(rows) do if row:IsShown() and row.item then byId[row.item.id] = row end end
	-- earned: First Ride (its ride tile), First City (place tile), Three in a Row (extras), Bronze rider (3 rides)
	for id, tile in pairs({ first = "ms_tile_ride", city = "ms_tile_place", streak3 = "ms_tile_extra" }) do
		local row = byId[id]
		ok(row and row.earned, id .. " earned")
		if row then
			local l, rr, t, b = row.tile:GetTexCoord()
			local cc = r.W.Theme.ATLAS[tile]
			ok(texName(row.tile):find("icons", 1, true)
				and math.abs(l - cc[1]) < 1e-4 and math.abs(rr - cc[2]) < 1e-4 and math.abs(t - cc[3]) < 1e-4 and math.abs(b - cc[4]) < 1e-4,
				id .. ": its family's colour " .. texName(row.tile))
			eq(row.name.wuberColor, "white", id .. ": the name in white")
		end
	end
	ok(byId.tier1 and byId.tier1.earned and texName(byId.tier1.tile):find("tier_bronze", 1, true), "Bronze rider: its medal, earned")
	eq(S[byId.tier1.tile].desaturated or false, false, "Bronze in colour")
	-- not earned: grey, and how to earn it under the name
	for _, id in ipairs({ "rides100", "worldwalker", "daysaver", "click50", "streak7", "tier3", "title2" }) do
		local row = byId[id]
		ok(row and not row.earned, id .. " not earned")
		if row then
			eq(row.name.wuberColor, "muted", id .. ": the name grey")
			ok((row.how.wuberText or "") ~= "", id .. ": a how-to line")
			ok(H.visible(row.how) or row.how:IsShown(), id .. ": the how-to line shows")
			if row.item.kind == "milestone" then
				local l, rr, t, b = row.tile:GetTexCoord()
				local lc = r.W.Theme.ATLAS.ms_tile_lock
				ok(texName(row.tile):find("icons", 1, true)
					and math.abs(l - lc[1]) < 1e-4 and math.abs(rr - lc[2]) < 1e-4 and math.abs(t - lc[3]) < 1e-4 and math.abs(b - lc[4]) < 1e-4,
					id .. ": the grey tile " .. texName(row.tile))
			else
				eq(S[row.tile].desaturated, true, id .. ": the medal drawn grey")
			end
		end
	end
	eq(byId.click50.how.wuberText, "Click 50 portals for Warlocks you found on the Clickers board.", "the Clicker how-to")
	eq(byId.title2.how.wuberText, "Reach 10 verified summons as a driver.", "a driver title's how-to")
	eq(byId.title1.how.wuberText, "Get your first verified summon as a driver.", "Learner's how-to")
	ok(texName(byId.title2.tile):find("title_emblems", 1, true), "a title is its medal from the title sheet")
	eq(byId.tier3.how.wuberText, "Take 25 rides.", "Gold's how-to")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("trophy shelf 7: a driver title counts from this character's verified summons", function()
	local w, r = tripsOpen()
	local W = r.W
	W.Char().rank = { n = 12, seen = {} }
	local got = {}
	for _, g in ipairs(W.UI.ShelfGroups()) do
		if g.id == "titles" then for _, it in ipairs(g.items) do got[it.id] = it.earned end end
	end
	ok(got.title1 and got.title2, "12 verified summons: Learner and Cabbie")
	ok(not got.title3, "not Black Cab (50)")
	T.clean(w)
end)

test("trophy shelf 8: the shelf writes nothing and sends nothing (guard)", function()
	local w, r = tripsOpen()
	local W = r.W
	local before = #w:messages(nil, T.TESTCHAR)
	local stamps = {}
	for k, v in pairs(W.db.milestones) do stamps[k] = v end
	W.UI.OpenShelf()
	w:advance(5)
	W.UI.CloseShelf()
	w:advance(1)
	eq(#w:messages(nil, T.TESTCHAR) - before, 0, "no message")
	local same = true
	for k, v in pairs(W.db.milestones) do if stamps[k] ~= v then same = false end end
	for k, v in pairs(stamps) do if W.db.milestones[k] ~= v then same = false end end
	ok(same, "the milestones are as they were")
	eq(r.events, 0, "no MILESTONE")
	T.clean(w)
end)
