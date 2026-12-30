-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "customers" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function openDriverConsole(wide)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	if W.UI.WindowWide then W.UI.WindowWide(wide == true) end
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(1)
	return w, d, W
end

---------------------------------------------------------------------------
-- UI.Driver.Customers
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Customers.lua:88 (tipped % calculation in factsText)
-- guards Wuber/UI/Driver/Customers.lua:90 (no tip when lastTip == 0)
test("mutation b13 driver customers: CustomerFacts formats tip percentage and no-tip rides", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	local origFacts = DR.CustomerFacts
	DR.CustomerFacts = function(name)
		if name == "Tipper" then
			return { rides = 2, last = 1700000000, place = "Orgrimmar", lastTip = 2500, lastPrice = 10000, tipTotal = 5000 }
		end
		return { rides = 1, last = 1700000000, place = "Ratchet", lastTip = 0, lastPrice = 10000, tipTotal = 0 }
	end
	local t1 = plain(D.CustomerFacts("Tipper"))
	ok(t1:find("(25%)", 1, true), "tip percentage rounded to 25%: " .. t1)
	ok(t1:find("tipped in all", 1, true), "total tipped shown for 2 rides: " .. t1)
	local t2 = plain(D.CustomerFacts("Dry"))
	ok(t2:find("no tip", 1, true), "no tip shown when lastTip is 0: " .. t2)
	DR.CustomerFacts = origFacts
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Customers.lua:411 (empty Save over existing note asks confirmation first, then removes)
-- guards Wuber/UI/Driver/Customers.lua:424 (SetNote called on second click to remove)
test("mutation b13 driver customers: Note sheet requires second Save click to remove an existing note", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	DR.SetNote("Regular Joe", "good tipper")
	ok(D.ShowSheet("note", { name = "Regular Joe" }), "note sheet opens")
	w:advance(1)
	local s = D.ui.sheets.note
	s.field:SetText("")
	d:clickOn(s.save)
	w:advance(0.2)
	eq(plain(s.save.label:GetText()), "Remove note?", "first empty Save asks confirmation")
	ok(s.frame.open, "sheet stays open for confirmation")
	eq(DR.BookEntry("Regular Joe").note, "good tipper", "note not removed on first click")
	w:advance(0.5) -- (3.0.0: a button that just said something else waits until that can be read)
	d:clickOn(s.save)
	w:advance(0.2)
	eq(DR.BookEntry("Regular Joe") and DR.BookEntry("Regular Joe").note, nil, "note removed on second click")
	eq(s.frame.open, false, "sheet closes after removal")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Customers.lua:457 (serveLook shows hold pill only in Advanced mode when rider owes)
-- guards Wuber/UI/Driver/Customers.lua:469 (serveClick toggles SetServeHold)
test("mutation b13 driver customers: Note sheet shows Don't serve pill for owing rider and toggles hold", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	local origOwes = DR.OwesFare
	DR.OwesFare = function(name) return name == "Ower" end
	ok(D.ShowSheet("note", { name = "Ower" }), "note sheet opens for owing rider")
	w:advance(1)
	local s = D.ui.sheets.note
	ok(s.serve:IsShown(), "Don't serve pill shown for owing rider")
	eq(DR.ServeHold("Ower"), nil, "no hold initially")
	d:clickOn(s.serve)
	w:advance(0.2)
	ok(DR.ServeHold("Ower") ~= nil, "hold set after clicking Don't serve pill")
	w:advance(0.5) -- (as above)
	d:clickOn(s.serve)
	w:advance(0.2)
	eq(DR.ServeHold("Ower"), nil, "hold lifted on second click")
	DR.OwesFare = origOwes
	T.clean(w)
end)

-- guards the row menu's Gift ride (one click, one gift; then it is not offered). (3.0.0: the old "Gifted" stamp only wrote a date)
test("mutation b13 driver customers: the row menu's Gift ride gives the ride once, and is gone afterwards", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	local c = { name = "Gift Rider", key = "gift rider", state = "joined", source = "whisper", at = 0, price = 15000, paid = 0 }
	DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop them)
	DR.customers[c.key] = c
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, kind) toasts[#toasts + 1] = tostring(msg) end
	ok(D.OpenMenu(c), "the menu opens")
	w:advance(1)
	local gift = D.ui.sheets.menu.items.custnote.gift
	ok(gift:IsVisible(), "offered")
	d:clickOn(gift)
	w:advance(1)
	eq(DR.Due(c), 0, "free")
	w:advance(6)
	local day = DR.BookEntry("Gift Rider").gift
	ok(day, "dated")
	ok(D.OpenMenu(c), "the menu opens again")
	w:advance(1)
	ok(not gift:IsVisible(), "no second gift for the same ride")
	W.UI.Toast = origToast
	eq(table.concat(toasts, "|"), "Gift's ride is a gift", "one answer")
	T.clean(w)
end)
