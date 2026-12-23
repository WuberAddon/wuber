-- Mutation run guards for Wuber/Drive/Queue.lua and Wuber/UI/Driver/Draw.lua (owing card).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA = T.ANITA or "Anita Lift"
local SPOT = "Undercity"

local function setupDriver(w)
	local d = w:addClient(ANITA, { spot = SPOT, class = "WARLOCK" })
	w:addBot("Bob Helper", { spot = SPOT })
	w:addBot("Bo Second", { spot = SPOT })
	w:group({ ANITA, "Bob Helper", "Bo Second" })
	w:advance(1)
	d.W.Drive.SetOpen(true)
	d.W.Driver.Toggle(true)
	w:advance(2)
	return d, d.W, d.W.Drive
end

local function makeLeftUnpaid(w, d, name)
	w:addBot(name, { spot = "Orgrimmar", acceptsSummon = false })
	w:botWhisper(name, d, "summon pls")
	w:advance(3)
	local b = d.env.WuberDriveButton
	ok(b and H.visible(b), "big button shown")
	d:clickOn(b)
	w:advance(2)
	ok(w:clickPortal("Bob Helper"), "Bob clicks portal")
	ok(w:clickPortal("Bo Second"), "Bo clicks portal")
	w:advance(2.5)
	local c = d.W.Drive.Find(name)
	eq(c and c.state, "waiting", name .. " is waiting")
	w:uninvite(d, name)
	w:advance(2)
	return d.W.Key(name)
end

-- guards Wuber/Drive/Queue.lua:938 (cmp ~=->==: LeftUnpaidList sort ignores at order)
-- guards Wuber/Drive/Queue.lua:939 (swap or->and: LeftUnpaidList key tiebreak fails)
-- guards Wuber/Drive/Queue.lua:941 (return -> nil: LeftUnpaidList returns nil)
test("mutation b9 owing: LeftUnpaidList returns entries sorted by at then key", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	DR.leftUnpaid["zulu"] = { key = "zulu", name = "Zulu", due = 5000, at = 100 }
	DR.leftUnpaid["alpha"] = { key = "alpha", name = "Alpha", due = 5000, at = 100 }
	DR.leftUnpaid["early"] = { key = "early", name = "Early", due = 5000, at = 50 }
	local list = DR.LeftUnpaidList()
	eq(type(list), "table", "LeftUnpaidList returns a table")
	eq(#list, 3, "all three entries returned")
	eq(list[1].key, "early", "earliest timestamp comes first")
	eq(list[2].key, "alpha", "same timestamp sorted alphabetically (alpha)")
	eq(list[3].key, "zulu", "same timestamp sorted alphabetically (zulu)")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:945 (local value -> nil: BlockLeftUnpaid ignores entry)
-- guards Wuber/Drive/Queue.lua:947 (drop statement: BlockLeftUnpaid leaves entry in leftUnpaid)
-- guards Wuber/Drive/Queue.lua:950 (drop statement: BlockLeftUnpaid skips Blacklist)
-- guards Wuber/Drive/Queue.lua:953 (return -> nil: BlockLeftUnpaid returns nil)
-- guards Wuber/Drive/Queue.lua:957 (swap or->and: DismissLeftUnpaid misses nil/missing check)
-- guards Wuber/Drive/Queue.lua:958 (drop statement: DismissLeftUnpaid leaves entry in leftUnpaid)
-- guards Wuber/Drive/Queue.lua:960 (return -> nil: DismissLeftUnpaid returns nil)
test("mutation b9 owing: BlockLeftUnpaid and DismissLeftUnpaid reject missing keys and update state", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	eq(DR.BlockLeftUnpaid(nil), false, "BlockLeftUnpaid(nil) returns false")
	eq(DR.BlockLeftUnpaid("nobody"), false, "BlockLeftUnpaid(unknown) returns false")
	eq(DR.DismissLeftUnpaid(nil), false, "DismissLeftUnpaid(nil) returns false")
	eq(DR.DismissLeftUnpaid("nobody"), false, "DismissLeftUnpaid(unknown) returns false")

	local k1 = makeLeftUnpaid(w, d, "Dan Moss")
	ok(DR.leftUnpaid[k1] ~= nil, "Dan Moss recorded in leftUnpaid")
	eq(DR.DismissLeftUnpaid(k1), true, "DismissLeftUnpaid returns true")
	eq(DR.leftUnpaid[k1], nil, "DismissLeftUnpaid clears entry")
	eq(DR.BlockEntry(k1), nil, "DismissLeftUnpaid does not blacklist")

	local k2 = makeLeftUnpaid(w, d, "Bea Lane")
	ok(DR.leftUnpaid[k2] ~= nil, "Bea Lane recorded in leftUnpaid")
	eq(DR.BlockLeftUnpaid(k2), true, "BlockLeftUnpaid returns true")
	eq(DR.leftUnpaid[k2], nil, "BlockLeftUnpaid clears entry")
	ok(DR.BlockEntry(k2) ~= nil, "BlockLeftUnpaid blacklists rider")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:966 (cmp ==->~=: Mod.heard rejects valid sender key)
-- guards Wuber/Drive/Queue.lua:968 (swap or->and: Mod.heard accepts empty rideId)
-- guards Wuber/Drive/Queue.lua:971 (drop statement: Mod.heard fails to set summonAccepted)
test("mutation b9 owing: summonAccepted Y message validates args and promotes leftUnpaid to owing", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, W, DR = setupDriver(w)
	local qMod = W.Mod("Drive.Queue")
	eq(qMod.heard(nil, "Y", "", { "ride1" }), false, "empty key rejected")
	eq(qMod.heard(nil, "Y", ANITA, { "ride1" }), false, "own key rejected")

	w:addBot("Live Rider", { spot = "Orgrimmar", acceptsSummon = false })
	w:botWhisper("Live Rider", d, "summon pls")
	w:advance(3)
	local liveC = DR.Find("Live Rider")
	ok(liveC ~= nil, "Live Rider in customers")
	eq(qMod.heard(nil, "Y", "Live Rider", { "" }), false, "empty rideId rejected even for active customer")
	eq(qMod.heard(nil, "Y", "Live Rider", { "ride1" }), true, "valid Y accepted for active customer")
	eq(liveC.summonAccepted, true, "active customer summonAccepted marked true")
	w:uninvite(d, "Live Rider")
	w:advance(1)

	local k = makeLeftUnpaid(w, d, "Dan Moss")
	ok(DR.leftUnpaid[k] ~= nil, "Dan Moss is in leftUnpaid before Y arrives")
	eq(qMod.heard(nil, "Y", "Dan Moss", { "ride99" }), true, "Mod.heard returns true for leftUnpaid promotion")
	eq(DR.leftUnpaid[k], nil, "leftUnpaid cleared on Y promotion")
	ok(DR.owing[k] ~= nil, "promoted to DR.owing")
	eq(DR.owing[k].c.summonAccepted, true, "summonAccepted marked true")
	eq(DR.owing[k].c.state, "arrived", "state promoted to arrived")
	T.clean(w)
end)

test("mutation b9 owing: PAID clears leftUnpaid entry and hides owing card", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	local k = makeLeftUnpaid(w, d, "Dan Moss")
	ok(DR.leftUnpaid[k] ~= nil, "Dan Moss in leftUnpaid")
	local due = DR.leftUnpaid[k].due or 5000
	DR.Apply("PAID", d.W.myKey, "Dan Moss", due, "m")
	w:advance(0.5)
	eq(DR.leftUnpaid[k], nil, "PAID clears leftUnpaid entry")
	local card = d.W.Driver.ui and d.W.Driver.ui.console and d.W.Driver.ui.console.owing
	ok(not (card and H.visible(card)), "owing card hidden after payment")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Draw.lua:418 (swap or->and: drawOwing crashes or shows empty card)
-- guards Wuber/UI/Driver/Draw.lua:428 (drop statement: card title not set)
-- guards Wuber/UI/Driver/Draw.lua:474 (drop statement: owing card not shown again after hiding)
test("mutation b9 owing: drawOwing renders card title and Block/Dismiss buttons work via clickOn", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	local v = d.W.Driver.ui.console
	ok(not (v.owing and H.visible(v.owing)), "owing card hidden when list is empty")

	local k1 = makeLeftUnpaid(w, d, "Dan Moss")
	local k2 = makeLeftUnpaid(w, d, "Bea Lane")
	ok(v.owing and H.visible(v.owing), "owing card shown")
	eq(v.owing.title:GetText(), "Left after the summon", "card title matches")
	ok(v.owing.rows[1]:IsShown() and v.owing.rows[2]:IsShown(), "both owing rows shown")

	d:clickOn(v.owing.rows[1].dismiss)
	w:advance(0.2)
	eq(DR.leftUnpaid[k1], nil, "first row dismissed via clickOn")
	eq(DR.BlockEntry(k1), nil, "dismiss did not block")
	ok(v.owing.rows[1]:IsShown() and not v.owing.rows[2]:IsShown(), "second row hidden after dismiss")

	d:scrollIntoView(v.owing.rows[1].block)
	d:clickOn(v.owing.rows[1].block)
	w:advance(0.2)
	eq(DR.leftUnpaid[k2], nil, "remaining row cleared by block via clickOn")
	ok(DR.BlockEntry(k2) ~= nil, "block via clickOn blacklisted rider")
	ok(not H.visible(v.owing), "owing card hides when last row is cleared")

	-- Re-appearing after having been hidden requires card:Show()
	DR.leftUnpaid["reappear"] = { key = "reappear", name = "Re Appear", due = 5000, at = 999 }
	d.W.Driver.Refresh()
	w:advance(0.5)
	ok(H.visible(v.owing), "owing card re-shows after being hidden")
	T.clean(w)
end)
