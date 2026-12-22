-- Cases taken out of tests/mutation/b10_ui_driver_earnings_guards_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupDriver()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.Driver
end

-- guards Wuber/UI/Driver/Earnings.lua:349 (cmp >-> <=: CutWords includes casts when > 0)
-- guards Wuber/UI/Driver/Earnings.lua:351 (cmp ==->~=: CutWords returns no clicks yet at 0/0)
-- guards Wuber/UI/Driver/Earnings.lua:361 (cmp <=-> >: CutRowWords returns full string when it fits room)
-- guards Wuber/UI/Driver/Earnings.lua:363 (CutRowWords falls back to money alone when narrow)
test("mutation b10 ui earnings: CutWords and CutRowWords format counts and narrow fallback", function()
	local w, c, W, D = setupDriver()
	eq(D.CutWords(0, 0), "no clicks yet", "0/0 returns no clicks yet")
	eq(D.CutWords(1, 2), "1 cast · 2 clicks", "pluralizes casts and clicks")

	local full = D.CutRowWords({ casts = 2, clicks = 3 }, 15000, 400)
	ok(full:find("2 casts", 1, true) ~= nil and full:find("1g 50s", 1, true) ~= nil, "wide room keeps full row text")

	local narrow = D.CutRowWords({ casts = 2, clicks = 3 }, 15000, 10)
	eq(narrow, "1g 50s", "narrow room falls back to money alone")

	T.clean(w)
end)

-- guards Wuber/UI/Driver/Earnings.lua:371 (cmp ==->~=: CutRuleText boolean first arg sets short)
-- guards Wuber/UI/Driver/Earnings.lua:380 (cmp <=-> >: CutRuleText handles 0 casts and 0 clicks)
-- guards Wuber/UI/Driver/Earnings.lua:381 (cmp <=-> >: CutRuleText handles 0 clicks)
-- guards Wuber/UI/Driver/Earnings.lua:382 (cmp <=-> >: CutRuleText handles 0 casts)
-- guards Wuber/UI/Driver/Earnings.lua:383 (cmp ==->~=: CutRuleText handles equal rule)
-- guards Wuber/UI/Driver/Earnings.lua:385 (if cond negated: CutRuleText short format)
test("mutation b10 ui earnings: CutRuleText explains all split rules and edge cases", function()
	local w, c, W, D = setupDriver()
	ok(D.CutRuleText("clicks", 40, { { casts = 0, clicks = 0 } }):find("Nobody cast or clicked", 1, true) ~= nil, "0/0 message")
	ok(D.CutRuleText("clicks", 40, { { casts = 2, clicks = 0 } }):find("Nobody clicked", 1, true) ~= nil, "no clicks message")
	ok(D.CutRuleText("clicks", 40, { { casts = 0, clicks = 2 } }):find("Nobody cast", 1, true) ~= nil, "no casts message")
	ok(D.CutRuleText("equal", 40, { { casts = 1, clicks = 1 } }):find("Everyone who cast or clicked", 1, true) ~= nil, "equal rule message")
	eq(D.CutRuleText(true), "Casters 40%, clickers 60%.", "boolean first arg produces short default")
	eq(D.CutRuleText("clicks", 35, nil, true), "Casters 35%, clickers 65%.", "short custom pct")

	T.clean(w)
end)

-- guards Wuber/UI/Driver/Earnings.lua:397 (RaincheckCounts filters by from and RaincheckGiven)
-- guards Wuber/UI/Driver/Earnings.lua:399 (cmp ==->~=: RaincheckCounts counts used rainchecks)
-- guards Wuber/UI/Driver/Earnings.lua:415 (cmp >=-> <: TopWindow requires ENOUGH*2 open minutes)
-- guards Wuber/UI/Driver/Earnings.lua:417 (cmp >-> <=: TopWindow picks highest gold per hour)
test("mutation b10 ui earnings: RaincheckCounts and TopWindow filter and rank accurately", function()
	local w, c, W, D = setupDriver()
	local DR = W.Drive
	local origList, origGiven = DR.Rainchecks, DR.RaincheckGiven
	DR.Rainchecks = function()
		return {
			{ state = "used", issued = 200 },
			{ state = "active", issued = 150 },
			{ state = "used", issued = 50 },   -- before from=100
			{ state = "lapsed", issued = 250 }, -- not given
		}
	end
	DR.RaincheckGiven = function(e) return e.state == "used" or e.state == "active" end
	local given, used = D.RaincheckCounts(100)
	eq(given, 2, "2 rainchecks given since 100")
	eq(used, 1, "1 raincheck used since 100")
	DR.Rainchecks, DR.RaincheckGiven = origList, origGiven

	local hours = {
		[2] = { copper = 50000, open = 30 }, -- total open < 60, ignored
		[3] = { copper = 0, open = 10 },
		[4] = { copper = 0, open = 10 },
		[10] = { copper = 10000, open = 60 },
		[11] = { copper = 10000, open = 30 },
		[12] = { copper = 10000, open = 30 },
		[18] = { copper = 30000, open = 20 },
		[19] = { copper = 30000, open = 20 },
		[20] = { copper = 30000, open = 20 },
	}
	local bestH = D.TopWindow(hours)
	eq(bestH, 18, "TopWindow picks 18:00-21:00 with highest gold/hour and >= 60 open min")

	T.clean(w)
end)
