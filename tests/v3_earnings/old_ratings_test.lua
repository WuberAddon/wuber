-- Cases taken out of tests/r56/ratings_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function newDriver(w)
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return a, a.W
end

test("05a: Earnings shows rating line only when >= 3 ratings", function()
	local w = T.newWorld()
	local a, W = newDriver(w)
	local DR = W.Drive

	DR.LogRating("e1", "A", 5)
	DR.LogRating("e2", "B", 4)

	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	ok(e.rating ~= nil, "e.rating widget exists")
	eq(e.rating:IsShown(), false, "under 3 ratings: rating line hidden")

	DR.LogRating("e3", "C", 5)
	e.update()
	w:advance(1)
	eq(e.rating:IsShown(), true, "at 3 ratings: rating line shown")
	eq(e.rating:GetText(), W.Plural(3, "%2$s from %1$d ride", "%2$s from %1$d rides", W.Locale.Decimal("4.7")), "rating line shows formatted average and count")

	T.clean(w)
end)

test("05a: Earnings rating uses W.Locale.Decimal and W.Plural (one/few/many)", function()
	local w = T.newWorld()
	local a, W = newDriver(w)
	local DR = W.Drive

	DR.LogRating("d1", "A", 5)
	DR.LogRating("d2", "B", 4)
	DR.LogRating("d3", "C", 5) -- avg 4.7, count 3

	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings

	-- Comma-decimal locale (deDE)
	W.Locale.Use("deDE", function(L)
		L["%2$s from %1$d ride"] = "%2$s aus %1$d Fahrt"
		L["%2$s from %1$d rides"] = "%2$s aus %1$d Fahrten"
	end)
	e.update()
	eq(e.rating:GetText(), "4,7 aus 3 Fahrten", "deDE uses comma decimal and plural")

	-- Russian plural forms: 3 = few, 5 = many, 21 = one
	W.Locale.Use("ruRU", function(L)
		L["%2$s from %1$d ride"] = "%2$s за %1$d поездку"
		L["plural few: %2$s from %1$d rides"] = "%2$s за %1$d поездки"
		L["%2$s from %1$d rides"] = "%2$s за %1$d поездок"
	end)
	e.update()
	eq(e.rating:GetText(), "4,7 за 3 поездки", "ruRU count 3 uses plural few and comma decimal")

	DR.LogRating("d4", "D", 5)
	DR.LogRating("d5", "E", 5) -- 5,4,5,5,5 -> 24/5 = 4.8, count 5 (many)
	e.update()
	eq(e.rating:GetText(), "4,8 за 5 поездок", "ruRU count 5 uses plural many")

	for i = 6, 21 do
		DR.LogRating("d" .. i, "R" .. i, 5)
	end -- count 21 (one)
	e.update()
	local avg21 = DR.RatingSummary()
	eq(e.rating:GetText(), W.Locale.Decimal(("%.1f"):format(avg21)) .. " за 21 поездку", "ruRU count 21 uses plural one")

	W.Locale.Use("enUS")
	T.clean(w)
end)

test("05a: Earnings Simple mode grows the numbers' card when rating line is shown", function()
	local w = T.newWorld()
	local a, W = newDriver(w)
	local DR = W.Drive

	W.SetAdvanced(false)
	eq(W.Advanced(), false, "Simple mode active")

	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	eq(e.rating:IsShown(), false, "hidden under 3 ratings")
	local baseH = e.numbers:GetHeight()
	ok(baseH >= e.numbers.grid:GetHeight() + 20, "the card holds its cells with room round them (got " .. tostring(baseH) .. ")")

	DR.LogRating("s1", "A", 5)
	DR.LogRating("s2", "B", 4)
	DR.LogRating("s3", "C", 5)
	e.update()
	w:advance(1)
	eq(e.rating:IsShown(), true, "shown at 3 ratings")
	ok(e.numbers:GetHeight() >= baseH + 10, "Simple mode: the card grows when rating shown (got " .. tostring(e.numbers:GetHeight()) .. " vs " .. tostring(baseH) .. ")")

	T.clean(w)
end)
