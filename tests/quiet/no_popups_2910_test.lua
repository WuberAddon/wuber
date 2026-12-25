-- 2.9.10: Wuber's own cards no longer come up by themselves (W.NO_POPUPS, Core.Base; UI.Gone, UI.Kit), and one Christmas line a year in
-- the player's own chat window. Rides, payments, the crew and the flight map's card come as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2910 no pop-ups"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local SWITCHES = { "tipsOn", "weeklyRecap", "newsCard", "midFlight", "mageTip", "eatsOffers" }
local LINE = "Happy Christmas from Wuber!"

local function world(o)
	o = o or {}
	o.spot = "Orgrimmar"
	if o.noPopups == nil then o.noPopups = true end
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o)
	return w, r, r.W, r.W.UI
end

test("2910 no pop-ups: the switches go off once for a player who updates; one put on again stays on", function()
	local w, r, W = world({ saved = { Wuber = { coach = true, tipsOn = true, weeklyRecap = true, newsCard = true, eatsOffers = true, favOnline = false, flightOffers = true } } })
	eq(W.NO_POPUPS, true, "as in the game")
	for _, k in ipairs(SWITCHES) do eq(W.db[k], false, k) end
	eq(W.db.flightOffers, true, "the flight map's card is left alone")
	eq(W.db.favOnline, false, "and what the player chose")
	W.db.weeklyRecap, W.db.tipsOn = true, true
	W.InitDB()
	eq(W.db.weeklyRecap, true, "the player's own choice stays")
	eq(W.db.tipsOn, true)
	eq(W.db.newsCard, false)
	T.clean(w)
end)

test("2910 no pop-ups: the cards without a switch never come; a ride, a payment, the crew and the flight map's card may", function()
	local w, r, W, UI = world()
	w:advance(20)
	if UI.IsShown() then UI.Toggle(false) end
	w:advance(1)
	for _, what in ipairs({ "wuberHour", "helperNudge", "getHelper", "frontDoor", "size", "dock", "nextStop" }) do
		local may, why = UI.MayOpen(what)
		eq(may, false, what) eq(why, "quiet", what)
	end
	for _, what in ipairs({ "toastnow", "pay", "crew", "raincheck", "bird", "realmAsk", "coach", "milestone" }) do
		local _, why = UI.MayOpen(what)
		ok(why ~= "quiet", what .. ": as before")
	end
	ok(UI.Toast("Accept the summon to Orgrimmar!", "summon"), "a ride note shows")
	T.clean(w)
end)

test("2910 no pop-ups: ten minutes with the window shut, open and shut again: no card of these is on screen", function()
	local w, r, W, UI = world({ saved = { Wuber = { coach = true } } })
	local function none(when)
		for _, name in ipairs({ "WuberNextStopCard", "WuberHelperNudgeCard", "WuberGetHelperCard", "WuberNewsCard", "WuberWeeklyCard", "WuberHourCard",
			"WuberInFlight", "WuberTipCard", "WuberMageTipCard", "WuberEatsOfferCard", "WuberSizeCard", "WuberFrontDoorCard" }) do
			local f = r.env[name]
			ok(not (f and f:IsShown()), name .. " " .. when)
		end
	end
	for _ = 1, 30 do w:advance(10) none("shut") end
	UI.Toggle(true)
	for _ = 1, 20 do w:advance(3) none("open") end
	UI.Toggle(false)
	for _ = 1, 24 do w:advance(10) none("shut again") end
	T.clean(w)
end)

test("2910 no pop-ups: this version has no What's new card", function()
	local w, r, W = world({ version = "2.9.10", saved = { Wuber = { coach = true, newsSeen = "2.9.9" } } })
	local News = W.Mod("UI.WhatsNew")
	eq(News.NOTES["2.9.10"], nil)
	w:advance(60)
	eq(News.Pending(), nil)
	T.clean(w)
end)

-- (2.9.19) a version with news for the card, on a player's own Wuber: the card only comes when the switch is on
local function withNews(db, version)
	local w, r, W, UI = world({ version = version, saved = { Wuber = db } })
	local News = W.Mod("UI.WhatsNew")
	News.NOTES[version] = News.NOTES["2.9.9"]
	return w, r, W, UI, News
end

test("2919 update card: off by default, for a new choice and a missing one; on only when the switch says so", function()
	for _, c in ipairs({ { "never chosen", nil, false }, { "off", false, false }, { "a damaged value", "yes", false }, { "on", true, true } }) do
		local w, r, W, UI, News = withNews({ coach = true, popupsOff = true, newsCard = c[2], newsSeen = "2.9.8" }, "2.9.9")
		w:advance(60)
		local card = r.env.WuberNewsCard
		eq(card and card:IsShown() and true or false, c[3], c[1] .. ": the card")
		if not c[3] then
			eq(News.Pending(), nil, c[1] .. ": nothing waits")
			eq(W.db.newsSeen, "2.9.9", c[1] .. ": the version counts as seen")
			-- switched on now, and the next login: the old one does not come
			W.db.newsCard = true
			local w2, r2 = withNews({ coach = true, popupsOff = true, newsCard = true, newsSeen = W.db.newsSeen }, "2.9.9")
			w2:advance(60)
			local late = r2.env.WuberNewsCard
			ok(not (late and late:IsShown()), c[1] .. ": switched on later, the old news stays away")
			T.clean(w2)
		end
		T.clean(w)
	end
end)

test("2919 update card: the switch in Settings is there and shows off; one click has the card back", function()
	local w, r, W, UI = world({ saved = { Wuber = { coach = true, newsSeen = "9.9.9" } } })
	w:advance(8)
	UI.Toggle(true)
	w:advance(3)
	UI.OpenSettings("riding")
	w:advance(1)
	local sw = UI.settings.controls.newsCard
	ok(sw, "the switch is in Settings")
	eq(sw.on and true or false, false, "it shows off")
	r:scrollIntoView(sw)
	r:clickOn(sw)
	w:advance(0.6)
	eq(W.db.newsCard, true, "a click puts it on")
	T.clean(w)
end)

test("2910 Christmas line: once on 24 or 25 December, in the player's own chat window, and nothing is sent for it", function()
	local w, r, W = world()
	w:advance(20)
	local lines = {}
	W.Print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
	local function login(y, m, d)
		local ts = os.time({ year = y, month = m, day = d, hour = 12 })
		r.env.GetServerTime = function() return ts end
		r.env.date = function(fmt, t) return os.date(fmt, t or ts) end
		local before = #lines
		W.Mod("UI.WhatsNew").Christmas()
		local n = 0
		for i = before + 1, #lines do if lines[i]:find(LINE, 1, true) then n = n + 1 end end
		return n
	end
	eq(login(2026, 12, 23), 0, "the 23rd")
	eq(login(2026, 12, 24), 1, "the 24th")
	eq(login(2026, 12, 24), 0, "a second login")
	eq(login(2026, 12, 25), 0, "the day after")
	eq(login(2026, 12, 26), 0, "the 26th")
	eq(login(2027, 12, 25), 1, "next year")
	T.clean(w)
end)
