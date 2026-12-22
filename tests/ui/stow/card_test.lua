-- The Stowaways shelf (UI.Stow.Card): rows with the reason line, the best open driver (never a Mage or a portal), the
-- order of the rows, the shelf hidden with the switch off, the one toast, and nothing sent.
-- lua tests/run.lua "stow card"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)
local H = T.H

local SLOTS = {
	{ id = "c1", place = "Booty Bay", kind = "town" },
	{ id = "r", creature = "s8", rarity = "rare", place = "Gadgetzan", kind = "town" },
	{ id = "c2", creature = "s2", place = "The Barrens" },
}

test("stow card: the rows: here first, then the rare one, the driver and price, no Mage and no portal", function()
	local w, c, S = L.load()
	L.spots(S, SLOTS)
	local d = T.driver(w, T.ANA, { spot = "Gadgetzan" })
	T.goOnline(d, { price = 50000 })
	w:advance(10)
	-- Wuber's window opened once first: the rider's own question to a driver it has just heard is not the shelf's
	c.W.UI.Toggle(true)
	w:advance(10)
	local function mine()
		local n = 0
		for _, e in ipairs(w.addonLog) do
			if e.from == T.TESTCHAR then n = n + 1 end
		end
		return n
	end
	local sent = mine()
	ok(S.OpenShelf(), "the page")
	w:advance(1.5)
	local all = L.text(c)
	ok(L.sees(c, "Stowaways"), "the label")
	ok(L.sees(c, "3 Stowaways out today"), "the big line")
	ok(L.sees(c, "Rare: Gadgetzan, "), "the rare line")
	ok(L.sees(c, "A Stowaway is here!"), "here")
	ok(L.sees(c, "Pick it up"), "its button")
	ok(L.sees(c, "Booty Bay \194\183 Other continent"), "why not, across the sea")
	ok(L.sees(c, "5g"), "the open driver's price")
	local tip = L.tip(w, c, "Jetlag")
	ok(tip:find("Find a summon", 1, true), "what a click on a row does: " .. tip)
	ok(tip:find("Go to Gadgetzan", 1, true), "same continent, not there yet: " .. tip)
	ok(tip:find("Ana Smith \194\183 5g", 1, true), "the open driver: " .. tip)
	all = all .. "\n" .. tip
	ok(not all:find("Mage") and not all:lower():find("portal"), "no Mage, no portal: " .. all)
	local order = {}
	for _, t in ipairs(c:visibleTexts()) do
		-- (the one that is here stands in the portal, its place beside its name)
		local name = t:match("^Hitch") or t == "Jetlag" and t or t == "Fizzle" and t
		if name then order[#order + 1] = name end
	end
	eq(table.concat(order, ","), "Hitch,Jetlag,Fizzle", "here, rare, the rest")
	eq(S.RowReason().kind, "here", "the reason the Explore row rises")
	c:clickText("Pick it up")
	w:advance(1)
	ok(L.sees(c, "Give it a lift"), "the stage")
	eq(mine(), sent, "the rider sends nothing")
	T.clean(w)
end)

test("stow card: the reasons on the rows, and Find a summon opens the place page", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "The Barrens" } })
	local p = w:player(T.TESTCHAR)
	S.OpenShelf()
	w:advance(1.5)
	p.instance = true
	w:advance(2.5)
	ok(L.sees(c, "Step outside to look"), "in a dungeon")
	p.instance = nil
	p.onTaxi = true
	w:advance(2.5)
	ok(L.sees(c, "Land first"), "on a flight")
	p.onTaxi = false
	w:advance(2.5)
	ok(L.sees(c, "A Stowaway is here!"), "and back")
	L.spots(S, { { id = "c1", place = "Booty Bay", kind = "town" } })
	w:advance(2.5)
	c:clickText("Fizzle")
	w:advance(1)
	eq(c.W.UI.state.placeName, "Booty Bay", "the place page")
	ok(L.sees(c, "Booty Bay"), "the place page")
	T.clean(w)
end)

test("stow card: a town the place table does not have yet: its name, and Find a summon without an error", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "Darkshire", kind = "town" } })
	S.OpenShelf()
	w:advance(1.5)
	ok(L.sees(c, "Darkshire"), "its name")
	c:clickText("Fizzle")
	w:advance(1)
	eq(S.errors, 0, "no error")
	T.clean(w)
end)

test("stow card: all picked up says so and when the next spot is", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "The Barrens" } })
	local t = S.Spots(S.Day(S.Now()), S.Side())
	S.PickUp(t.slots[1], t.day, { seconds = 5, clean = true })
	S.OpenShelf()
	w:advance(1.5)
	ok(L.sees(c, "All of today's Stowaways picked up."), "all done")
	ok(L.sees(c, "Next spot at "), "and when")
	ok(L.tip(w, c, "Fizzle"):find("Already picked up here today", 1, true), "the row")
	ok(not L.sees(c, "Pick it up"), "no button")
	T.clean(w)
end)

test("stow card: with the switch off there is no shelf, no page and no toast", function()
	local w, c, S = L.load()
	L.spots(S, SLOTS)
	S.OpenShelf()
	w:advance(1.5)
	S.SetOn(false)
	w:advance(1)
	ok(not L.sees(c, "Stowaways"), "gone")
	local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	eq(S.ExploreShelf(holder, 320, 0, 0), 0, "no room")
	eq(S.OpenShelf(), false, "no page")
	eq(S.RowReason(), nil, "no reason")
	c.W.UI.Toggle(false)
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	ok(not L.sees(c, "A Stowaway is hiding"), "no toast")
	T.clean(w)
end)

test("stow card: one toast in a Stowaway's zone with Wuber shut, once per account, and it opens the shelf", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "The Barrens" } })
	local db = c.env.WuberDB
	db.coach = true
	c.W.UI.Toggle(false)
	w:advance(3)
	db.tipsOn = false
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(c, "A Stowaway is hiding"), "quiet with the tips off")
	db.tipsOn = nil
	w:player(T.TESTCHAR).combat = true
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(c, "A Stowaway is hiding"), "quiet in a fight")
	w:player(T.TESTCHAR).combat = false
	w:advance(3)
	ok(not L.sees(c, "A Stowaway is hiding"), "and dropped, not queued")
	local sent = #w.addonLog
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(L.sees(c, "A Stowaway is hiding somewhere in The Barrens. Open Wuber to find it."), "the toast")
	eq(db.stow.toast, true, "remembered")
	c:clickText("A Stowaway is hiding", { pattern = true })
	w:advance(1.5)
	ok(L.sees(c, "Stowaways"), "the shelf")
	c.W.UI.Toggle(false)
	w:advance(6)
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(c, "A Stowaway is hiding"), "never again")
	ok(#w.addonLog >= sent, "log")
	T.clean(w)
end)

-- The tests from here on use the real timetable, the game's own faction and real clients.

-- a map position for a place of the place table: its own world position, on the continent's map
local function atPlace(c, name)
	local cont, wx, wy = c.W.PlaceWorld(c.W.ExactPlace(name))
	local mapID = cont == 1 and 1414 or 1415
	local x, y = H.fromWorld(cont, wx, wy, mapID)
	return { mapID = mapID, x = x, y = y, zone = name, sub = name }
end

-- the first spot of that kind out right now for the character's side
local function outNow(S, kind)
	local spots, _, now = S.Today()
	for _, s in ipairs(S.Visible(spots, now)) do
		if s.kind == kind then return s end
	end
	error("no " .. kind .. " spot is out")
end

test("stow card: an Alliance character's shelf lists the Alliance places and no Horde-only one", function()
	local w = T.newWorld({ frameStep = 0.02 })
	local c = T.rider(w, T.TESTCHAR, { faction = "Alliance", spot = "Stormwind" })
	T.settle(w)
	local S = c.W.Stow
	eq(S.Side(), "A", "the addon's own side, from the game's Alliance")
	local now = S.Now()
	local day = S.Day(now)
	local mine = {}
	for _, s in ipairs(S.Spots(day, "A").slots) do mine[s.place] = true end
	ok(S.OpenShelf(), "the page")
	w:advance(1.5)
	local text = L.text(c)
	for _, s in ipairs(S.Visible(S.Spots(day, "A"), now)) do
		ok(text:find(s.place, 1, true), "its place is listed: " .. s.place)
	end
	local others = 0
	for _, s in ipairs(S.Visible(S.Spots(day, "H"), now)) do
		if not mine[s.place] then
			others = others + 1
			ok(not text:find(s.place, 1, true), "no Horde-only place: " .. s.place)
		end
	end
	ok(others > 0, "today has places only the Horde gets")
	T.clean(w)
end)

test("stow card: a character with no side yet: an empty shelf, no reason, no toast, no error, nothing sent", function()
	local w = T.newWorld({ frameStep = 0.02 })
	local c = T.rider(w, T.TESTCHAR, { faction = "Neutral", spot = "Ratchet" })
	T.settle(w)
	local S = c.W.Stow
	local sent = #w.addonLog
	eq(S.Side(), nil, "no side")
	eq(S.Today(), nil, "no timetable")
	ok(S.OpenShelf(), "the page")
	w:advance(3)
	ok(L.sees(c, "Stowaways"), "the label")
	for _, part in ipairs({ "out today", "All of today", "Already picked up", "Find a summon", "Pick it up", "Rare: " }) do
		ok(not L.sees(c, part), "nothing about today: " .. part)
	end
	eq(S.RowReason(), nil, "no reason")
	c.W.UI.Toggle(false)
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(c, "A Stowaway is hiding"), "no toast")
	eq(S.errors, 0, "no error")
	eq(#w.addonLog, sent, "nothing sent")
	T.clean(w)
end)

test("stow card: the toast is once per account, also after a reload, saved as stow.toast", function()
	local w = T.newWorld({ frameStep = 0.02 })
	local c = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	-- the first-open tips, skipped as a player does: no toast before that
	c.W.UI.Toggle(true)
	w:advance(10)
	c:clickText("Skip tips")
	w:advance(2)
	c.W.UI.Toggle(false)
	w:advance(5)
	local S = c.W.Stow
	local p = w:player(T.TESTCHAR)
	local spot = outNow(S, "zone")
	w:placePlayer(p, { mapID = 1415, x = 0.5, y = 0.5, zone = spot.place, sub = "" })
	-- dead: dropped
	p.dead = true
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(c, "A Stowaway is hiding"), "quiet while dead")
	p.dead = false
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(L.sees(c, "A Stowaway is hiding somewhere in " .. spot.place .. "."), "the toast")
	eq(c.env.WuberDB.stow.toast, true, "saved")
	w:advance(30)
	ok(not L.sees(c, "A Stowaway is hiding"), "gone by itself")

	local again = w:reload(c)
	T.settle(w)
	S = again.W.Stow
	eq(again.env.WuberDB.stow.toast, true, "the reload read it back")
	ok(S.InZone(spot) and not S.Blocked() and not again.W.UI.IsShown(), "everything else still calls for a toast")
	again:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(again, "A Stowaway is hiding"), "not after a reload either")
	eq(S.MaybeToast(), false, "and asked straight out: no")
	w:advance(1.5)
	ok(not L.sees(again, "A Stowaway is hiding"), "no toast")
	T.clean(w)
end)

test("stow card: the row's driver is a real open one; a paused one is not shown", function()
	local w = T.newWorld({ frameStep = 0.02 })
	local c = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	local S = c.W.Stow
	local spot = outNow(S, "city") -- (a town is out only in some blocks now; the first stop, a capital, all day)
	local d = T.driver(w, T.ANA, { spot = spot.place })
	T.goOnline(d, { price = 50000 })
	w:advance(10)
	ok(S.OpenShelf(), "the page")
	w:advance(3)
	local name, price = S.BY_ID[spot.creature].name, c.W.Money(50000)
	local line = "Ana Smith \194\183 " .. price
	ok(L.sees(c, price), "the price at " .. spot.place .. ": " .. L.text(c))
	ok(L.tip(w, c, name):find(line, 1, true), "the driver: " .. L.tip(w, c, name))
	d.W.Drive.SetPaused(true)
	w:advance(30)
	ok(not L.sees(c, price), "paused: not shown")
	local tip = L.tip(w, c, name)
	ok(not tip:find("Ana Smith", 1, true), "paused: not named")
	ok(tip:find("Find a summon", 1, true), "the way there is still open")
	d.W.Drive.SetPaused(false)
	w:advance(30)
	ok(L.sees(c, price) and L.tip(w, c, name):find(line, 1, true), "back when the driver resumes")
	T.clean(w)
end)
