-- Cases taken out of tests/mutation/b9_owing_card_guards_test.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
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

	w:advance(0.6) -- (the row that moved up takes no click for a moment: clicks_test)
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
