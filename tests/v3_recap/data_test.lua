-- Version 3, UI.Rider.Wrapped and UI.Weekly: what the month's story and the week's card say, as data, and that its numbers are those the
-- 2.9 pages gave for the same saved rides. No page is built here. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, mi) return os.time({ year = y, month = m, day = d, hour = h or 12, min = mi or 0, sec = 0 }) end

-- a rider (loc: the client's language) with these rides and payments; the clock stands on Tuesday 17 November 2026
local function rider(rides, log, loc)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, loc and { locale = loc, languageOn = true } or nil)
	T.settle(w)
	local W = r.W
	W.db.rides, W.db.milestones, W.db.wrapped = rides or {}, {}, nil
	W.db.drive = W.db.drive or {}
	W.db.drive.log = { rides = log or {} }
	W.RebuildTotals()
	return w, r, W
end

local function october()
	local list = {}
	for i = 1, 14 do
		list[i] = { at = at(2026, 10, i), dest = ({ "Ratchet", "Undercity", "Gadgetzan" })[i % 3 + 1], driver = i % 7 == 0 and "Bea Jones" or "Mia Runner",
			driverKey = i % 7 == 0 and "bea jones" or "mia runner", price = 5000, saved = 600, savedHow = i > 1 and "own" or nil }
	end
	return list
end
local PAID = { at(2026, 10, 5, 20) .. ",5000,Kim Lee,Ratchet,t,5000", at(2026, 10, 6, 20) .. ",40000,Ola Berg,Ratchet,t,5000" }

local function facts(s)
	local out = {}
	for i, f in ipairs(s.facts) do out[i] = f.id .. "=" .. f.value .. "/" .. tostring(f.label) end
	return table.concat(out, " ")
end
local function ids(list)
	local out = {}
	for i, it in ipairs(list) do out[i] = it.id end
	return table.concat(out, " ")
end

test("v3 recap data: a month of rides and driving: one large number on each slide, the same numbers as in the words", function()
	local w, _, W = rider(october(), PAID)
	local Mod = W.Mod("UI.Rider.Wrapped")
	local d = Mod.Data({ year = 2026, month = 10 })
	eq(d.key, "2026-10")
	eq(d.listTitle, "Your October in short")
	eq(ids(d.slides), "month saved driver new drove summary")
	local want = {
		month = { "14", "summons", "14 summons" }, saved = { "about 2 h 20 min", nil, "about 2 h 20 min" }, driver = { "Mia", nil, "Mia" },
		new = { "3", "new places", "3 new places" }, drove = { "2", "rides given", "2 rides given" }, summary = { "14", "summons", "That's a wrap" },
	}
	for _, s in ipairs(d.slides) do
		eq(s.hero, want[s.id][1], s.id .. ": the large words")
		eq(s.unit, want[s.id][2], s.id .. ": what they count")
		eq(s.big, want[s.id][3], s.id .. ": in one line")
	end
	eq(facts(d.slides[6]), "places=3/Places saved=about 2 h 20 min/Time saved driver=Mia/Favourite driver drove=2/Rides given")
	eq(table.concat(d.slides[6].lines, " | "), "14 summons · 3 places | About 2 h 20 min saved | Favourite driver: Mia", "the summary as 2.9 had it")
	eq(d.slides[5].lines[1], "4g 50s taken")
	eq(Mod.LineNow(d), "My October on Wuber: 14 summons, about 2 h 20 min saved, favourite driver Mia.")
	eq(Mod.Story(), nil, "no page was needed")
	T.clean(w)
end)

test("v3 recap data: one line a minute for each month, told by the click's own act", function()
	local w, _, W = rider(october())
	local Mod, arg = W.Mod("UI.Rider.Wrapped"), { year = 2026, month = 10 }
	ok(Mod.LineNow(Mod.Data(arg)))
	eq(Mod.Acts.shared("2026-10"), true)
	eq(Mod.LineNow(Mod.Data(arg)), nil, "just shared")
	w:advance(61)
	ok(Mod.LineNow(Mod.Data(arg)), "a minute later again")
	T.clean(w)
end)

test("v3 recap data: a month of only driving opens with the rides given, never with a large 0, and shares nothing", function()
	local w, _, W = rider({}, PAID)
	local Mod = W.Mod("UI.Rider.Wrapped")
	local d = Mod.Data({ year = 2026, month = 10 })
	eq(ids(d.slides), "month drove summary")
	eq(d.slides[1].hero .. " " .. d.slides[1].unit, "2 rides given")
	eq(d.slides[1].lines[1], "Riders served: 2")
	eq(d.slides[2].hero .. " " .. d.slides[2].unit, "4g 50s taken", "not the same number twice")
	eq(d.slides[3].hero .. " " .. d.slides[3].unit, "2 rides given")
	eq(facts(d.slides[3]), "gold=4g 50s/Gold earned riders=2/Riders served")
	eq(Mod.LineNow(d), nil, "no line about rides as a rider")
	T.clean(w)
end)

test("v3 recap data: the number stands alone in every language, whichever side of the words it is on", function()
	local w, _, W = rider()
	local split = W.Mod("UI.Rider.Wrapped").Split
	local function is(words, n, hero, unit)
		local h, u = split(words, n)
		eq(h, hero, words)
		eq(u, unit, words .. ": the words")
	end
	is("14 summons", 14, "14", "summons")
	is("Beschwörungen: 14", 14, "14", "Beschwörungen")
	is("Trajets : 14", 14, "14", "Trajets")
	is("Trajets\194\160: 14", 14, "14", "Trajets")
	is("乘坐次数：14", 14, "14", "乘坐次数")
	is("3个地点", 3, "3", "个地点")
	is("소환 1회", 1, "소환 1회", nil)
	is("14 summons", 1, "14 summons", nil)
	is("about 1.5 h", 1, "about 1.5 h", nil)
	T.clean(w)
	for _, loc in ipairs({ "deDE", "frFR", "ruRU", "koKR", "zhCN" }) do
		local w2, _, W2 = rider(october(), PAID, loc)
		local d = W2.Mod("UI.Rider.Wrapped").Data({ year = 2026, month = 10 })
		eq(d.slides[1].hero, "14", loc)
		ok(d.slides[1].unit and d.slides[1].unit ~= "" and not d.slides[1].unit:find("[%d:]"), loc .. ": " .. tostring(d.slides[1].unit))
		local wk = W2.Mod("UI.Weekly").Data({ which = "this", demo = { week = { rides = 3, summons = 5, riders = 4, gold = 10000, topDriver = "Mia" } } })
		eq(wk.hero.value, "5", loc)
		ok(not wk.hero.label:find("[%d:]"), loc .. ": " .. wk.hero.label)
		T.clean(w2)
	end
end)

test("v3 recap data: a month nothing is saved about; the tag only with a month to open, without the card, and in Advanced", function()
	local w, _, W = rider(october())
	local Mod = W.Mod("UI.Rider.Wrapped")
	eq(Mod.Data({ year = 2026, month = 13 }), nil)
	ok(Mod.ChipData({}))
	eq(Mod.ChipData({ recap = {} }), nil, "the card is there")
	eq(Mod.ChipData({ simple = true }), nil)
	W.db.rides, W.db.drive.log = {}, { rides = {} }
	W.RebuildTotals()
	eq(Mod.ChipData({}), nil, "no month")
	T.clean(w)
end)

-- the words of the 2.9 card, from the data the new one draws: every number of its lines is there, once
local function numbers(d)
	local out = {}
	local function add(label, value) out[#out + 1] = label .. ": " .. value end
	add(d.hero.label, d.hero.value)
	for _, g in ipairs(d.groups) do
		for _, t in ipairs(g.tiles) do add(t.label, t.value) end
		if g.rank then out[#out + 1] = g.rank.line end
	end
	if d.medalsTitle then
		local names = {}
		for i, m in ipairs(d.medals) do names[i] = m.name end
		add(d.medalsTitle, table.concat(names, ", "))
	end
	table.sort(out)
	return table.concat(out, "\n")
end
local function lines(d)
	local out = {}
	for _, l in ipairs(d.lines) do if not l.heading then out[#out + 1] = l.text end end
	table.sort(out)
	return table.concat(out, "\n")
end

local FULL = { week = { rides = 12, saved = 5400, about = true, topDriver = "Mia", medals = { "5 Rides", "Explorer", "Weekend Warrior" }, summons = 23,
	riders = 17, gold = 240000 }, rank = { label = "Cabbie", n = 41, nextAt = 50, nextLabel = "Black Cab", gained = 9 } }

test("v3 recap data: a full week: the largest number leads, and every number of the 2.9 card is there once", function()
	local w, _, W = rider()
	local Mod = W.Mod("UI.Weekly")
	local d = Mod.Data({ which = "last", demo = FULL })
	eq(d.title, "Your week on Wuber")
	eq(d.opened, false, "it comes with two buttons first")
	eq(d.range, nil)
	eq(d.hero.value .. " " .. d.hero.label, "23 Summons done")
	eq(ids(d.groups), "rider driver")
	eq(ids(d.groups[1].tiles), "rides saved driver")
	eq(ids(d.groups[2].tiles), "riders gold gained")
	ok(math.abs(d.groups[2].rank.share - 0.82) < 0.001)
	eq(ids(d.medals), "rides5 explorer weekend")
	eq(numbers(d), lines(d))
	-- more rides than summons: the rides lead
	local d2 = Mod.Data({ which = "this", demo = { week = { rides = 9, saved = 700, medals = {}, summons = 2, riders = 2, gold = 0 } } }, d)
	eq(d2, d, "the same table, filled again")
	eq(d.opened, true)
	eq(d.hero.value .. " " .. d.hero.label, "9 Rides taken")
	eq(#d.medals, 0, "nothing of the week before stays")
	eq(numbers(d), lines(d))
	T.clean(w)
end)

test("v3 recap data: the week from what is saved, with its days; a medal alone; nothing yet", function()
	local w, _, W = rider({
		{ at = at(2026, 11, 10), dest = "Undercity", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600, savedHow = "own" },
		{ at = at(2026, 11, 15, 23, 30), dest = "Gadgetzan", driver = "Mia Runner", driverKey = "mia runner", price = 6000, saved = 1200, savedHow = "own" },
	}, { at(2026, 11, 14, 20) .. ",5000,Ola Berg,Ratchet,m,5000" })
	local Mod = W.Mod("UI.Weekly")
	local d = Mod.Data({ which = "last" })
	eq(d.range, "9 Nov - 15 Nov")
	eq(d.hero.value .. " " .. d.hero.label, "2 Rides taken")
	eq(numbers(d), lines(d))
	d = Mod.Data({ which = "this" })
	eq(d.range, "16 Nov - 22 Nov")
	eq(d.empty, "Nothing yet this week. Your rides, summons and medals show up here.")
	eq(d.hero, nil)
	W.db.milestones = { rides5 = at(2026, 11, 16, 9), tier1 = at(2026, 11, 16, 10) }
	d = Mod.Data({ which = "this" })
	eq(d.empty, nil)
	eq(d.hero.value .. " " .. d.hero.label, "2 Medals earned")
	eq(ids(d.medals), "rides5 tier1", "a level is a medal too")
	T.clean(w)
end)

test("v3 recap data: the acts: the pop-up's week is seen by its key", function()
	local w, _, W = rider()
	local Mod = W.Mod("UI.Weekly")
	eq(Mod.Acts.seen("2026-11-16"), true)
	eq(W.db.weekly.seen, "2026-11-16")
	T.clean(w)
end)
