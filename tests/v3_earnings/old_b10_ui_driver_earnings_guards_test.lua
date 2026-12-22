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
-- (3.0.0) the money of a row never gives way to its words, and neither is left out: the words take another line
test("mutation b10 ui earnings: CutWords formats counts, and a row of the split says all of them beside its gold, however long", function()
	local w, c, W, D = setupDriver()
	eq(D.CutWords(0, 0), "no clicks yet", "0/0 returns no clicks yet")
	eq(D.CutWords(1, 2), "1 cast · 2 clicks", "pluralizes casts and clicks")

	W.db.coach, W.db.advanced = true, true
	W.Char().wizard = true
	W.Drive.Cut = function()
		return { { name = "Ana Smith", key = W.myKey, casts = 2, clicks = 3, share = 15000 },
			{ name = "Wilhelmina Featherstonehaugh-Netherstorm", key = "w f", casts = 114, clicks = 1288, share = 1234567890 } }, "clicks", 40
	end
	T.openDrive(c)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local s = W.UI.drive.screens.earnings
	for key, said in pairs({ [W.myKey] = { "2 casts · 3 clicks", "1g 50s" }, ["w f"] = { "114 casts · 1288 clicks", "123456g 78s 90c" } }) do
		local row = s.cut.list:Row(key)
		eq(row.words:GetText(), said[1], "what they did")
		eq(row.gold:GetText(), said[2], "their gold, to the copper")
		for _, name in ipairs({ "name", "words", "gold" }) do ok(row[name]:IsVisible() and not T.H.truncation(row[name]), key .. ": " .. name .. " is whole") end
		ok(row.words:GetLeft() + row.words:GetStringWidth() <= row.gold:GetLeft() + 0.5 and row.name:GetLeft() + row.name:GetWidth() <= row.gold:GetLeft() + 0.5, key .. ": and nothing runs into the gold")
	end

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
