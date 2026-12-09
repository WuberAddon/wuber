-- 2.6.2 step 05a: Ride ratings are kept ("4.8 from 32 rides")
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function newDriver(w)
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return a, a.W
end

test("05a: DR.LogRating logs valid ratings, rejects invalid ones, keeps 500, and DR.LogPrune trims", function()
	local w = T.newWorld()
	local _, W = newDriver(w)
	local DR = W.Drive
	eq(type(DR.LogRating), "function", "DR.LogRating exists")
	eq(type(DR.RatingSummary), "function", "DR.RatingSummary exists")

	-- valid ratings 1..5
	eq(DR.LogRating("r1", "Bob-Realm", 5), true, "logs 5 stars")
	eq(DR.LogRating("r2", "Ana-Realm", 1), true, "logs 1 star")
	eq(#W.db.drive.log.ratings, 2, "2 ratings stored")
	local ts, stars, rid, buyer = W.db.drive.log.ratings[1]:match("^([^,]+),([^,]+),([^,]+),(.*)$")
	ok(tonumber(ts) ~= nil, "line has timestamp")
	eq(stars, "5", "line has stars")
	eq(rid, "r1", "line has rideId")
	eq(buyer, "Bob-Realm", "line has buyer")

	-- invalid stars and missing args
	eq(DR.LogRating("r3", "Cal", 0), false, "rejects 0 stars")
	eq(DR.LogRating("r4", "Cal", 6), false, "rejects 6 stars")
	eq(DR.LogRating("r5", "Cal", -1), false, "rejects negative stars")
	eq(DR.LogRating("r6", "Cal", nil), false, "rejects nil stars")
	eq(DR.LogRating(nil, "Cal", 4), false, "rejects nil rideId")
	eq(DR.LogRating("", "Cal", 4), false, "rejects empty rideId")
	eq(DR.LogRating("r7", nil, 4), false, "rejects nil buyer")
	eq(DR.LogRating("r7", "", 4), false, "rejects empty buyer")
	eq(#W.db.drive.log.ratings, 2, "invalid ratings were not stored")

	-- duplicate rideId in last 50 lines is refused
	eq(DR.LogRating("r1", "Bob-Realm", 5), false, "duplicate rideId in last 50 refused")
	eq(#W.db.drive.log.ratings, 2, "duplicate not stored")

	-- cap at 500 lines
	for i = 1, 505 do
		DR.LogRating("cap-" .. i, "Rider" .. i, (i % 5) + 1)
	end
	eq(#W.db.drive.log.ratings, 500, "LogRating caps ratings at 500")

	-- DR.LogPrune trims ratings to 500
	for i = 1, 10 do
		W.db.drive.log.ratings[#W.db.drive.log.ratings + 1] = "100,5,extra-" .. i .. ",Extra"
	end
	eq(#W.db.drive.log.ratings, 510, "510 before prune")
	DR.LogPrune()
	eq(#W.db.drive.log.ratings, 500, "DR.LogPrune trims ratings to 500")

	T.clean(w)
end)

test("05a: onRating logs once per ride, survives /reload, and ignores blocked riders", function()
	local w = T.newWorld()
	local a, W = newDriver(w)
	local DR = W.Drive

	DR.ENGINE.onRating("ride-100", "Bob-Realm", 5)
	eq(#W.db.drive.log.ratings, 1, "onRating logged 1 rating")

	-- same session duplicate refused
	DR.ENGINE.onRating("ride-100", "Bob-Realm", 5)
	eq(#W.db.drive.log.ratings, 1, "duplicate in same session refused")

	-- blocked rider refused
	DR.Blacklist("Badguy-Realm", "spam")
	DR.ENGINE.onRating("ride-101", "Badguy-Realm", 5)
	eq(#W.db.drive.log.ratings, 1, "blocked rider rating refused")

	-- /reload: NET.rated is wiped, but ride-100 is still in last 50 lines of ratings
	local a2 = w:reload(a)
	w:advance(5)
	local W2 = a2.W
	W2.Drive.ENGINE.onRating("ride-100", "Bob-Realm", 5)
	eq(#W2.db.drive.log.ratings, 1, "duplicate after /reload refused")

	-- new rideId after /reload is accepted
	W2.Drive.ENGINE.onRating("ride-102", "Ana-Realm", 4)
	eq(#W2.db.drive.log.ratings, 2, "new rideId after /reload accepted")

	T.clean(w)
end)

test("05a: 2.6.1 saved data without ratings list loads untouched and DR.RatingSummary computes average and count", function()
	local w = T.newWorld()
	local _, W = newDriver(w)
	local DR = W.Drive

	-- simulate 2.6.1 saved log without ratings
	W.db.drive.log = {
		v = 1,
		rides = { "100,5000,Bob,Orgrimmar,t,5000" },
		team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {},
	}
	local l = DR.Log()
	eq(#l.rides, 1, "existing rides preserved")
	eq(type(l.ratings), "table", "ratings list initialized")
	eq(#l.ratings, 0, "ratings list starts empty")

	local avg, count = DR.RatingSummary()
	eq(avg, nil, "no ratings: avg is nil")
	eq(count, 0, "no ratings: count is 0")

	DR.LogRating("s1", "A", 5)
	DR.LogRating("s2", "B", 4)
	avg, count = DR.RatingSummary()
	eq(avg, 4.5, "2 ratings (5, 4): avg is 4.5")
	eq(count, 2, "2 ratings: count is 2")

	DR.LogRating("s3", "C", 5)
	avg, count = DR.RatingSummary()
	eq(avg, 4.7, "3 ratings (5, 4, 5): avg is 4.7 (one decimal)")
	eq(count, 3, "3 ratings: count is 3")

	T.clean(w)
end)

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

test("05a: Earnings Simple mode grows dash height when rating line is shown", function()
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
	local baseH = e.dash:GetHeight()
	ok(baseH >= 144, "Simple mode dash height is at least 144 when rating hidden (got " .. tostring(baseH) .. ")")

	DR.LogRating("s1", "A", 5)
	DR.LogRating("s2", "B", 4)
	DR.LogRating("s3", "C", 5)
	e.update()
	w:advance(1)
	eq(e.rating:IsShown(), true, "shown at 3 ratings")
	ok(e.dash:GetHeight() >= baseH + 10, "Simple mode dash height grows for bottom padding when rating shown (got " .. tostring(e.dash:GetHeight()) .. " vs " .. tostring(baseH) .. ")")

	T.clean(w)
end)
