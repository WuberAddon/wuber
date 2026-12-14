-- The Stowaways shelf (UI.Stow.Card): rows with the reason line, the best open driver (never a Mage or a portal), the
-- order of the rows, the shelf hidden with the switch off, the one toast, and nothing sent.
-- lua tests/run.lua "stow card"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

local SLOTS = {
	{ id = "c1", place = "Booty Bay", kind = "town" },
	{ id = "r", creature = "s8", rarity = "rare", place = "Gadgetzan", kind = "town" },
	{ id = "c2", creature = "s2", place = "The Barrens" },
}

test("stow card: the rows: here first, then the rare one, the driver and price, no Mage and no portal", function()
	local w, c, S = L.load()
	L.spots(S, SLOTS)
	c.W.DriverList.OpenFor = function(place)
		if place == "Gadgetzan" then return { { name = "Zedwarlock", price = 50000 } } end
		return {}
	end
	local sent = #w.addonLog
	ok(S.OpenShelf(), "the page")
	w:advance(1.5)
	local all = L.text(c)
	ok(L.sees(c, "STOWAWAYS"), "the label")
	ok(L.sees(c, "3 Stowaways out today"), "the big line")
	ok(L.sees(c, "Rare: Gadgetzan, "), "the rare line")
	ok(L.sees(c, "A Stowaway is here!"), "here")
	ok(L.sees(c, "Pick it up"), "its button")
	ok(L.sees(c, "Find a summon"), "the others")
	ok(L.sees(c, "Other continent"), "why not, across the sea")
	ok(L.sees(c, "Zedwarlock"), "the open driver")
	ok(not all:find("Mage") and not all:lower():find("portal"), "no Mage, no portal: " .. all)
	local order = {}
	for _, t in ipairs(c:visibleTexts()) do
		if t == "Hitch" or t == "Jetlag" or t == "Fizzle" then order[#order + 1] = t end
	end
	eq(table.concat(order, ","), "Hitch,Jetlag,Fizzle", "here, rare, the rest")
	eq(S.RowReason().kind, "here", "the reason the Explore row rises")
	c:clickText("Pick it up")
	w:advance(1)
	ok(L.sees(c, "Give it a lift"), "the stage")
	eq(#w.addonLog, sent, "nothing sent")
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
	c.env.UnitOnTaxi = function() return true end
	w:advance(2.5)
	ok(L.sees(c, "Land first"), "on a flight")
	c.env.UnitOnTaxi = function() return false end
	w:advance(2.5)
	ok(L.sees(c, "A Stowaway is here!"), "and back")
	L.spots(S, { { id = "c1", place = "Booty Bay", kind = "town" } })
	w:advance(2.5)
	c:clickText("Find a summon")
	w:advance(1)
	ok(L.sees(c, "Booty Bay"), "the place page")
	T.clean(w)
end)

test("stow card: a town the place table does not have yet: its name, and Find a summon without an error", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "Darkshire", kind = "town" } })
	S.OpenShelf()
	w:advance(1.5)
	ok(L.sees(c, "Darkshire"), "its name")
	c:clickText("Find a summon")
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
	ok(L.sees(c, "Already picked up here today"), "the row")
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
	ok(not L.sees(c, "STOWAWAYS"), "gone")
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
	ok(L.sees(c, "STOWAWAYS"), "the shelf")
	c.W.UI.Toggle(false)
	w:advance(6)
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1.5)
	ok(not L.sees(c, "A Stowaway is hiding"), "never again")
	ok(#w.addonLog >= sent, "log")
	T.clean(w)
end)
