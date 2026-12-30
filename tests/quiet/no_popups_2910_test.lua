-- 2.9.10: Wuber's own cards no longer come up by themselves, and one Christmas line a year in the player's own chat window. Version 3
-- has none of those cards nor their switches, so 2.9.10's own way (W.NO_POPUPS, UI.Gone) is not in it: this file proves that a player who
-- comes from 2.9.10 finds the same quiet, and that rides, payments, the crew and the flight map's card may come as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2910 no pop-ups"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
-- what 2.9.10 leaves in the saved data
local function from2910(more)
	local saved = { coach = true, popupsOff = true, tipsOn = false, weeklyRecap = false, newsCard = false, midFlight = false, mageTip = false, eatsOffers = false }
	for k, v in pairs(more or {}) do saved[k] = v end
	return { saved = { Wuber = saved } }
end
local LINE = "Happy Christmas from Wuber!"

local function world(o)
	o = o or {}
	o.spot = "Orgrimmar"
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o)
	return w, r, r.W, r.W.UI
end

test("2910 no pop-ups: a player from 2.9.10 keeps what they chose, and an offer at the flight map may still come", function()
	local w, r, W, UI = world(from2910({ favOnline = false, flightOffers = true }))
	eq(W.db.flightOffers, true, "the flight map's card is left alone")
	eq(W.db.favOnline, false, "and what the player chose")
	w:advance(20)
	eq(UI.OnlyWhenOpened(), false, "the switch No pop-ups is the player's own: not put on for them")
	local _, why = UI.MayOpen("bird")
	ok(why ~= "quiet", "the flight map's card may come")
	T.clean(w)
end)

test("2910 no pop-ups: a ride, a payment, the crew and the flight map's card may come", function()
	local w, r, W, UI = world(from2910())
	w:advance(20)
	if UI.IsShown() then UI.Toggle(false) end
	w:advance(1)
	for _, what in ipairs({ "toastnow", "pay", "crew", "bird", "realmAsk", "coach", "milestone" }) do
		local _, why = UI.MayOpen(what)
		ok(why ~= "quiet", what .. ": as before")
	end
	ok(UI.Toast("Accept the summon to Orgrimmar!", "summon"), "a ride note shows")
	T.clean(w)
end)

test("2910 no pop-ups: ten minutes with the window shut, open and shut again: no card of these is on screen", function()
	for _, o in ipairs({ { saved = { Wuber = { coach = true, tipsOn = true, weeklyRecap = true, newsCard = true, eatsOffers = true } } }, from2910() }) do
		local w, r, W, UI = world(o)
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
	end
end)

test("2910 no pop-ups: there is no What's new card, whatever was seen last", function()
	local w, r, W = world({ saved = { Wuber = { coach = true, newsSeen = "2.9.9" } } })
	eq(W.modules["UI.WhatsNew"], nil, "the card's code is gone")
	w:advance(60)
	eq(r.env.WuberNewsCard, nil)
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
		W.Mod("Net.Update").Christmas()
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

test("2910 Christmas line: said by itself some seconds after the login, and not again to a player 2.9.10 has said it to", function()
	local ts = os.time({ year = 2026, month = 12, day = 25, hour = 12 })
	for _, case in ipairs({ { nil, 1 }, { ts - 3600, 0 } }) do
		local w = T.newWorld()
		local said = 0
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", saved = { Wuber = { coach = true, xmasSaid = case[1] } }, prepare = function(env)
			env.GetServerTime = function() return ts end
			env.date = function(fmt, t) return os.date(fmt, t or ts) end
		end })
		local print = r.W.Print
		r.W.Print = function(...)
			if table.concat({ ... }, " "):find(LINE, 1, true) then said = said + 1 end
			return print(...)
		end
		w:advance(30)
		eq(said, case[2], case[1] and "said by 2.9.10 an hour ago" or "never said")
		T.clean(w)
	end
end)
