-- Tests of UI.Driver.Earnings' data half (version 3): Mod.Data and Mod.Acts, one test per state of the page, with the
-- window never built; the last tests hold the answers against the page that is drawn today.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a driver in Advanced with nothing logged; opts.advanced = false for Simple
local function driver(opts)
	opts = opts or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = opts.locale, languageOn = opts.locale and true or nil })
	w:advance(15)
	local W = a.W
	W.db.advanced = opts.advanced ~= false
	return w, W, W.Mod("UI.Driver.Earnings"), W.Drive, a
end

local function totals(DR, t) DR.LogTotals = function() return t end end
local function crewOf(DR, W) DR.Crew = function() return { { name = T.ANITA, key = W.myKey, me = true }, { name = "Vex Shade", key = "vex shade" } } end end
local function byHour(list) -- { [hour] = { copper, open, rides, asks } }
	return function()
		local out = {}
		for h = 0, 23 do
			local e = list[h] or {}
			out[h] = { copper = e[1] or 0, open = e[2] or 0, rides = e[3] or 0, asks = e[4] or 0 }
		end
		return out
	end
end
local function square(heat, id)
	for _, c in ipairs(heat.cells) do if c.id == id then return c end end
end
local function has(text, part, msg) ok(tostring(text):find(part, 1, true) ~= nil, msg .. ": " .. tostring(text)) end

-- everything in the answer is a word, a number, true or false, or a list of such tables
local function plain(t, path)
	for k, v in pairs(t) do
		local ty = type(v)
		if ty == "table" then
			ok(not v.GetObjectType, path .. "." .. tostring(k) .. " is no frame")
			plain(v, path .. "." .. tostring(k))
		else
			ok(ty == "string" or ty == "number" or ty == "boolean", path .. "." .. tostring(k) .. " is plain, not a " .. ty)
		end
	end
end

local function frozen(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	local out = {}
	for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. frozen(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

test("v3 earnings: a new driver in Advanced: every block that has something to say, in words", function()
	local w, W, M = driver()
	local d = M.Data(nil)
	plain(d, "data")
	eq(d.title, "Earnings", "title")
	eq(d.range, "today", "starts on Today")
	eq(d.ranges[1].label .. "|" .. d.ranges[2].label .. "|" .. d.ranges[3].label, "Today|7 days|30 days", "periods")
	eq(d.ranges[1].tip .. d.ranges[2].tip .. d.ranges[3].tip, "Since midnight.The last seven days.The last thirty days.", "their tips")
	eq(d.scopes, nil, "no crew: no Me | Crew")
	eq(d.top.figure, "0g", "nothing earned is 0g")
	eq(d.top.tone, "off", "in the quiet tone")
	eq(d.top.line, "Open for a while to see what you make an hour.", "the line")
	eq(d.top.stats, "0 rides · 0g · 0 min open", "the period's numbers")
	eq(d.top.rating or d.top.allTime or d.top.bestShift or d.top.bestHour, nil, "no records yet")
	eq(d.heat.has, false, "nothing logged")
	eq(d.heat.empty, "Open for a few hours and your best times light up here.", "the note over the squares")
	eq(d.heat.act or d.heat.info or d.heat.less, nil, "no tap, no numbers, no key")
	eq(d.chart.less, nil, "no colour key without data")
	eq(d.chart.target, "target 10g", "the target line")
	eq(d.best or d.try or d.split or d.rainchecks or d.thanks, nil, "no tips, split, rainchecks or thank-yous")
	eq(d.target.words, "10g / hour", "the target")
	eq(d.goal.words, "Tonight: off", "the goal")
	eq(d.reset.label .. "|" .. d.reset.sure, "Reset stats|Click again to reset", "reset asks twice")
	T.clean(w)
end)

test("v3 earnings: the big number, its line and the numbers of the period", function()
	local w, W, M, DR = driver()
	totals(DR, { copper = 240000, open = 120, rides = 3, asks = 1, tips = 5000, match = 1, wreq = 4, wdec = 2, rivals = 6 })
	local d = M.Data({ range = "week" })
	eq(d.top.figure, "12g", "gold per open hour")
	eq(d.top.tone, "gold", "in gold")
	eq(d.top.line, "an hour open · average, last 7 days · above your 10g target", "over the target")
	eq(d.top.stats, "3 rides · 24g · 2 h open", "rides, gold, open")
	eq(d.top.statsTip, W.Money(5000) .. " tips · 1 rider asked", "its tip")
	eq(d.top.tipTitle, "Gold per open hour", "card tip title")
	has(d.top.tip, "Riders seen asking: 1 for your place, 1 in all. Wuber requests: 4 (2 declined). Most rival drivers online: 6.", "card tip")
	eq(d.range, "week", "the lit period is the one asked for")
	totals(DR, { copper = 29000, open = 60, rides = 1 })
	d = M.Data({ range = "today" }, d)
	eq(d.top.figure, "2.9g", "under 10g with a tenth")
	eq(d.top.line, "an hour open · average, today · target 10g", "under the target")
	eq(d.top.stats, "1 ride · " .. W.Money(29000) .. " · 1 h open", "one ride")
	eq(d.top.statsTip, "0 riders asked", "no tips: no tips words")
	totals(DR, { copper = 12340000, open = 60, rides = 90 })
	eq(M.Data({ range = "month" }).top.figure, "1234g", "a long number stays whole")
	totals(DR, { copper = 5000, open = 0, rides = 1 })
	eq(M.Data().top.figure, "0g", "no open minute: no rate")
	eq(M.Data({ range = "nonsense" }).range, "today", "an unknown period is Today")
	T.clean(w)
end)

test("v3 earnings: rating from three on, all time, best shift, best hour", function()
	local w, W, M, DR, a = driver()
	DR.LogRating("r1", "A", 5)
	DR.LogRating("r2", "B", 5)
	eq(M.Data().top.rating, nil, "two ratings: not yet")
	DR.LogRating("r3", "C", 4)
	eq(M.Data().top.rating, "4.7 from 3 rides", "three")
	local asked
	DR.EarningsRecords = function(scope) asked = scope return { copper = 1500000, rides = 21, bestCopper = 120000, bestAt = a.env.time() } end
	DR.Heatmap = function() return { { wday = 0, hour = 9, copper = 50000, rides = 2, open = 60, asks = 0 }, { wday = 3, hour = 20, copper = 90000, rides = 4, open = 90, asks = 0 },
		{ wday = 4, hour = 1, copper = 90000, rides = 1, open = 29, asks = 0 } } end
	local d = M.Data({ range = "month" })
	eq(asked, "me", "my records")
	eq(d.top.allTime, "All time: " .. W.Money(1500000) .. " · 21 rides", "all time")
	has(d.top.bestShift, "Best shift: 12g on ", "best shift with its day")
	eq(d.top.bestHour, "Best hour, last 7 days: Wed 20:00 · " .. W.Money(60000) .. " an hour", "best hour: half an hour open or more")
	eq(d.heat.title, "Best hours, last 30 days", "the squares follow the longer period")
	DR.EarningsRecords = function() return { copper = 0, rides = 2, bestCopper = 0 } end
	d = M.Data(nil, d)
	eq(d.top.allTime, "All time: 0g · 2 rides", "rides without gold still count")
	eq(d.top.bestShift, nil, "and set no best shift")
	T.clean(w)
end)

test("v3 earnings: Me | Crew only in Advanced and with a crew; the lit one is the one the numbers use", function()
	local w, W, M, DR = driver()
	local asked
	DR.LogTotals = function(_, scope) asked = scope return { copper = 0, open = 0, rides = 0 } end
	local page = { range = "today", scope = "crew" }
	local d = M.Data(page)
	eq(tostring(d.scopes) .. d.scope .. asked, "nilmeme", "no crew: my numbers, whatever was chosen")
	crewOf(DR, W)
	d = M.Data(page, d)
	eq(d.scopes[1].label .. "|" .. d.scopes[2].label, "Me|Crew", "with a crew")
	eq(d.scopes[1].tip, "Rides this character's window was paid for.", "Me's tip")
	eq(d.scopes[2].tip, "Every ride your crew took, whoever was paid.", "Crew's tip")
	eq(d.scope .. asked, "crewcrew", "the crew's numbers")
	W.db.advanced = false
	eq(M.Data(page, d).scopes, nil, "Simple has no such choice")
	T.clean(w)
end)

test("v3 earnings: the chart's bars, target line, key and tips", function()
	local w, W, M, DR = driver()
	DR.Hours = byHour({ [1] = { 0, 60, 0, 2 }, [6] = { 9000, 20, 1, 0 }, [19] = { 400000, 120, 5, 6 }, [20] = { 100000, 60, 2, 1 } })
	local d = M.Data({ range = "week" })
	local c = d.chart
	eq(#c.bars, 24, "24 bars")
	eq(c.bars[1].kind .. "|" .. c.bars[2].kind .. "|" .. c.bars[7].kind .. "|" .. c.bars[20].kind, "never|full|hollow|full", "kinds")
	eq(c.bars[20].share, 1, "the best hour is the whole height")
	eq(c.bars[20].tone .. "|" .. c.bars[21].tone .. "|" .. c.bars[2].tone, "ramp4|ramp2|ramp1", "steps by gold per open hour")
	ok(c.bars[7].share > 0 and c.bars[7].share < 0.25, "a hollow bar stays low")
	eq(c.targetShare, 0.5, "10g of 20g")
	eq(c.targetSide, "left", "high bars at the right end: the words go left")
	eq(c.caption, "Gold an hour, by time of day · average, last 7 days", "caption")
	eq(c.tip, "Hollow: under 30 min open", "its tip")
	eq(c.less .. "|" .. c.more, "less|more", "the key")
	local title, words = M.BarTip(c.bars[20])
	eq(title, "19:00-20:00", "the hour")
	eq(words, "20g per open hour · average, last 7 days · 5 rides · 2 h open · 6 riders asked", "a full bar")
	title, words = M.BarTip(c.bars[7])
	eq(words, "not enough time open yet · 1 ride · 20 min open · 0 riders asked", "a hollow bar")
	title, words = M.BarTip(c.bars[24])
	eq(title .. " " .. words, "23:00-00:00 never open at this hour · 0 rides · 0 min open · 0 riders asked", "never open")
	DR.Hours = byHour({ [3] = { 400000, 60 }, [22] = { 390000, 60 } })
	eq(M.Data(nil, d).chart.targetSide, "right", "both ends high, the left one higher: right")
	T.clean(w)
end)

test("v3 earnings: the heatmap: tones, outline, best square, a tapped square, and the hint", function()
	local w, W, M, DR = driver()
	eq(#W.Theme.RAMP, 4, "the ramp has the four steps the tones name")
	DR.Heatmap = function() return {
		{ wday = 2, hour = 19, copper = 24000, rides = 3, open = 60, asks = 2 },
		{ wday = 2, hour = 20, copper = 6000, rides = 1, open = 60, asks = 0 },
		{ wday = 0, hour = 0, copper = 900, rides = 1, open = 10, asks = 0 },
		{ wday = 6, hour = 23, copper = 0, rides = 0, open = 0, asks = 4 },
		{ wday = 5, hour = 5, copper = 0, rides = 0, open = 45, asks = 0 },
	} end
	local d = M.Data({ range = "week" })
	local h = d.heat
	eq(#h.cells, 168, "7 x 24 squares")
	eq(h.rows[1].day .. " " .. h.rows[7].day, "Mon Sun", "Monday first")
	eq(square(h, 67).tone .. "|" .. square(h, 68).tone .. "|" .. square(h, 0).tone, "ramp4|ramp1|ramp1", "gold per open hour; too short: the faintest")
	eq(square(h, 167).tone .. tostring(square(h, 167).outline), "paneltrue", "asked while closed: outlined")
	eq(square(h, 125).tone .. tostring(square(h, 125).outline), "raisedfalse", "open, no gold")
	eq(square(h, 30).tone, "panel", "nothing happened")
	eq(h.best, 67, "the best square")
	eq(h.picked, nil, "none tapped")
	eq(h.info, "Tue 19:00 · 2.4g/h · 3 rides · open 1 h · 2 riders asked", "its numbers before a tap")
	eq(h.act, "pick", "a square can be tapped")
	eq(h.tipTitle, "Peak hours", "the card's tip")
	h = M.Data({ range = "month", picked = 30 }, d).heat
	eq(h.info, "Mon 06:00 · nothing yet", "an empty square tapped")
	eq(square(h, 30).on, true, "it is the lit one")
	eq(square(h, 67).on, false, "and no other")
	eq(M.Data({ picked = 0 }).heat.info, "Sun 00:00 · 1 ride · open 10 min", "too short for a rate: none said")
	DR.Heatmap = function() return { { wday = 6, hour = 23, copper = 0, rides = 0, open = 0, asks = 4 } } end
	h = M.Data().heat
	eq(h.info .. "|" .. h.infoTone, "Tap a square for its numbers.|muted", "no best square: the hint")
	DR.Heatmap = function() return nil end
	eq(M.Data({ picked = 30 }).heat.picked, nil, "nothing logged: nothing tapped")
	-- the console's side pane asks for its own
	eq(M.HeatData(7, "me", nil, nil).has, false, "on its own")
	T.clean(w)
end)

test("v3 earnings: Top window and Try this hour", function()
	local w, W, M, DR = driver()
	totals(DR, { copper = 90000, open = 180, rides = 3 })
	DR.Hours = byHour({ [22] = { 0, 60 }, [2] = { 0, 60 }, [23] = { 40000, 60 }, [0] = { 40000, 60 }, [1] = { 40000, 60 } })
	DR.TryHours = function(days, n) return { { wday = 5, hour = 18, asks = 3 } } end
	local d = M.Data({ range = "month" })
	eq(d.best.words .. "|" .. d.best.tone, "Top window: 23:00–02:00|white", "three hours in a row, over midnight")
	eq(d.best.tip, "Your best three hours in a row, by gold per open hour. Open then. · average, last 30 days", "its tip")
	eq(d.try.words .. "|" .. d.try.tone, "Try Fri 18:00|glow", "an hour you missed")
	eq(d.try.tip, "Riders asked for summons at this hour while you were closed.", "its tip")
	DR.Hours = byHour({})
	eq(M.Data(nil, d).best, nil, "nothing logged: the heatmap's note says it")
	DR.Heatmap = function() return { { wday = 1, hour = 1, copper = 0, rides = 0, open = 5, asks = 0 } } end
	eq(M.Data(nil, d).best.words, "Open a few hours to find your best ones", "too little yet")
	eq(d.best.tone, "muted", "said quietly")
	totals(DR, { copper = 0, open = 0, rides = 0 })
	eq(M.Data(nil, d).try, nil, "an empty period: nothing to try an hour against")
	T.clean(w)
end)

test("v3 earnings: the fair split: all in Advanced, only a clicker's own row in Simple, nothing for a captain there", function()
	local w, W, M, DR = driver()
	DR.Cut = function() return { { name = "Vex Shade", key = "vex shade", casts = 1, clicks = 9, share = 15400 }, { name = T.ANITA, key = W.myKey, casts = 7, clicks = 0, share = 18200 },
		{ name = "Nyla Dusk", key = "nyla dusk", casts = 0, clicks = 0, share = 0 } }, "clicks", { pct = 40 } end
	local d = M.Data()
	eq(d.split.title .. "|" .. d.split.sub, "Fair split, this shift|so far", "its title")
	eq(d.split.tipTitle, "This shift", "its tip")
	eq(d.split.rows[1].name .. "|" .. d.split.rows[1].words .. "|" .. d.split.rows[1].gold, "Vex Shade|1 cast · 9 clicks|" .. W.Money(15400), "a helper")
	eq(d.split.rows[2].name .. "|" .. d.split.rows[2].words, "You|7 casts", "me")
	eq(d.split.rows[3].words .. "|" .. d.split.rows[3].gold, "no clicks yet|0g", "nothing done yet")
	W.db.advanced = false
	DR.IsCaptain = function() return true end
	eq(M.Data(nil, d).split, nil, "Simple, captain: none")
	DR.IsCaptain = function() return false end
	d = M.Data(nil, d)
	eq(#d.split.rows .. d.split.rows[1].name, "1You", "Simple, crew member: my own row")
	local many = {}
	for i = 1, 11 do many[i] = { name = "Helper" .. string.char(64 + i), key = "helper" .. i, casts = 0, clicks = i, share = 100 } end
	DR.Cut = function() return many end
	W.db.advanced = true
	eq(#M.Data(nil, d).split.rows, 11, "a big crew: nobody is left out")
	T.clean(w)
end)

test("v3 earnings: rainchecks, thank-yous, hidden names", function()
	local w, W, M, DR, a = driver()
	local t = a.env.time()
	DR.Rainchecks = function() return { { id = "1", issued = t, state = "used" }, { id = "2", issued = t, state = "active" }, { id = "3", issued = t, state = "offered" },
		{ id = "4", issued = t - 20 * 86400, state = "active" } } end
	eq(M.Data().rainchecks.words, "Rainchecks: given 2 · used 1", "today's; an offer not taken is not given")
	eq(M.Data({ range = "month" }).rainchecks.words, "Rainchecks: given 3 · used 1", "30 days")
	eq(M.Data().rainchecks.tipTitle, "Rainchecks", "its tip")
	DR.LogThankYou("Dan", "thanks, you saved my raid.")
	DR.LogThankYou("Bea", "fast summon!")
	DR.LogThankYou("Bea", "fast summon!")
	local d = M.Data()
	eq(d.thanks.title, "Thank-yous", "title")
	eq(#d.thanks.rows .. d.thanks.rows[1].words, "3Bea: fast summon!", "newest first")
	eq(d.thanks.rows[3].words, "Dan: thanks, you saved my raid.", "the oldest last")
	ok(d.thanks.rows[1].id ~= d.thanks.rows[2].id, "the same words twice have an id each")
	W.db.streamHide = true
	ok(not M.Data(nil, d).thanks.rows[3].words:find("Dan", 1, true), "names hidden while streaming: " .. d.thanks.rows[3].words)
	W.db.advanced = false
	d = M.Data(nil, d)
	eq(d.rainchecks, nil, "no rainchecks line in Simple")
	eq(#d.thanks.rows, 3, "thank-yous in Simple too")
	T.clean(w)
end)

test("v3 earnings: Simple has the top card, goal and thank-yous only", function()
	local w, W, M, DR = driver({ advanced = false })
	DR.Heatmap = function() return { { wday = 2, hour = 19, copper = 24000, rides = 3, open = 60, asks = 2 } } end
	local d = M.Data()
	plain(d, "simple")
	eq(d.advanced, false, "Simple")
	eq(d.chart or d.heat or d.best or d.try or d.rainchecks or d.target or d.reset, nil, "nothing of Advanced")
	eq(#d.ranges, 3, "the periods stay")
	has(d.top.bestHour, "Tue 19:00", "the best hour stays")
	eq(d.goal.title, "Tonight's goal", "the goal")
	-- Advanced and back with the same table
	W.db.advanced = true
	ok(M.Data(nil, d).chart and d.heat and d.target and d.reset, "Advanced has them")
	W.db.advanced = false
	eq(M.Data(nil, d).chart or d.heat or d.target or d.reset, nil, "and Simple loses them again")
	T.clean(w)
end)

test("v3 earnings: same state, same answer, same tables by id, nothing written, no window", function()
	local w, W, M, DR = driver()
	DR.LogThankYou("Dan", "one")
	local rows = { { name = "Vex Shade", key = "vex shade", casts = 1, clicks = 0, share = 200 }, { name = "Nyla Dusk", key = "nyla dusk", casts = 0, clicks = 1, share = 100 } }
	DR.Cut = function() return rows end -- (stubbed: the real one may log a finished shift, see the next test)
	M.Data() -- (the log's own empty lists are made at the first look, as today)
	local before = frozen(W.db)
	local d = M.Data({ range = "week", picked = 5 })
	local first, vex, sq = frozen(d), d.split.rows[1], square(d.heat, 5)
	eq(frozen(M.Data({ range = "week", picked = 5 }, d)), first, "asked again: the same")
	eq(frozen(M.Data({ range = "week", picked = 5 })), first, "a new table: the same")
	rows[1], rows[2] = rows[2], rows[1]
	M.Data({ range = "week" }, d)
	eq(d.split.rows[2], vex, "a helper keeps the row's table when the order changes")
	eq(d.split.rows[2].name, "Vex Shade", "with the right words")
	eq(square(d.heat, 5), sq, "a square keeps its table")
	table.remove(rows, 1)
	eq(#M.Data(nil, d).split.rows, 1, "who is gone is gone")
	eq(frozen(W.db), before, "saved data untouched")
	eq(W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.earnings, nil, "the page was never built")
	T.clean(w)
end)

test("v3 earnings: the one write a look can set off is the engine's own: DR.Cut logs a shift that ended, once", function()
	local w, W, M, DR = driver()
	W.VERSION = "2.3.0" -- (the cut log sleeps before that version)
	local l, t = DR.Log(), W.Now()
	l.shift = { start = t - 600, cut = { since = t - 600, gold = 5000, casts = { [W.myKey] = 2 }, clicks = {}, names = {} } }
	DR.CutTick() -- the shift is running
	local fired = 0
	W.Listen("DRIVE_CUT", function() fired = fired + 1 end)
	M.Data()
	eq(#DR.CutLog() .. "|" .. fired, "0|0", "a running shift: a look writes and says nothing")
	l.shift.stop = t
	local d = M.Data()
	eq(#DR.CutLog() .. "|" .. fired, "1|1", "the first look after it ended: logged, and said")
	eq(d.split.rows[1].words, "2 casts", "the split is still there")
	local before = frozen(W.db)
	M.Data(nil, d)
	eq(frozen(W.db) .. fired, before .. 1, "the next look does neither, so a page that redraws on DRIVE_CUT stops")
	T.clean(w)
end)

test("v3 earnings: a tapped square is forgotten where nothing is logged, and kept everywhere else", function()
	local w, W, M, DR = driver()
	local A, page = M.Acts, M.page
	local full, asked = {}, nil
	DR.Heatmap = function(days, scope)
		asked = days .. scope
		return (days == 30 or full.week) and (scope == "me" or not full.noCrew) and { { wday = 2, hour = 19, copper = 24000, rides = 3, open = 60, asks = 2 }, { wday = 3, hour = 8, copper = 40, rides = 1, open = 60, asks = 0 } } or nil
	end
	A.range("month")
	A.pick(80)
	eq(M.Data(page).heat.info:sub(1, 9), "Wed 08:00", "the tapped one")
	A.scope("crew")
	eq(page.picked .. "|" .. asked, "80|30me", "no crew: still my squares, still tapped")
	A.range("week")
	eq(tostring(page.picked) .. "|" .. asked, "nil|7me", "nothing in the last 7 days")
	A.range("month")
	local h = M.Data(page).heat
	eq(tostring(h.picked) .. h.info:sub(1, 9), "nilTue 19:00", "back on 30 days: the best square, as today's page")
	-- a period that has squares keeps the tap
	full.week = true
	A.pick(80)
	A.range("week")
	A.range("today")
	A.range("month")
	eq(page.picked, 80, "kept")
	-- and so does Me | Crew, unless the crew has none
	crewOf(DR, W)
	A.scope("me")
	A.scope("crew")
	eq(page.picked .. "|" .. asked, "80|30crew", "the crew has squares: kept")
	full.noCrew = true
	A.scope("me")
	A.scope("crew")
	eq(page.picked, nil, "the crew has none: forgotten")
	T.clean(w)
end)

test("v3 earnings: acts: period, crew, square, target, goal", function()
	local w, W, M, DR = driver()
	local A, page = M.Acts, M.page
	eq(page.range .. page.scope, "todayme", "a new session starts on Today and Me")
	DR.Heatmap = function() return { { wday = 2, hour = 19, copper = 24000, rides = 3, open = 60, asks = 2 } } end
	eq(A.range("month"), true, "30 days")
	eq(A.scope("crew"), true, "Crew")
	eq(A.pick(67), true, "a square")
	eq(page.range .. page.scope .. page.picked, "monthcrew67", "the page remembers")
	eq(M.Data(page).range, "month", "and Data follows")
	for _, bad in ipairs({ { "range", "year" }, { "range" }, { "scope", "all" }, { "pick", 168 }, { "pick", 1.5 }, { "pick" }, { "target", "x" } }) do
		local did, why = A[bad[1]](bad[2])
		eq(tostring(did) .. tostring(why), "falseunknown", bad[1] .. " with " .. tostring(bad[2]) .. " is refused")
	end
	eq(page.range .. page.scope .. page.picked, "monthcrew67", "and changes nothing")
	eq(A.target(250000), true, "a target")
	eq(M.Data().target.words .. "|" .. M.Data().chart.target, "25g / hour|target 25g", "said in both places")
	eq(M.Data().target.widest, "50g / hour", "the widest words")
	local g = M.Data().goal
	eq(g.words .. tostring(g.clear), "Tonight: offnil", "no goal: nothing to take away")
	eq(A.goal(), true, "Set goal")
	M.Data(nil, { goal = g })
	eq(g.words, "Tonight: " .. W.Money(20000), "first step 2g")
	eq(g.set.label .. "|" .. g.set.act .. "|" .. g.set.tip, "Set goal|goal|" .. g.words, "its button")
	eq(g.clear.label .. "|" .. g.clear.act .. "|" .. g.clear.tip, "Remove|goalOff|" .. g.words, "and one that takes it away, named for what it does")
	A[g.set.act]()
	eq(M.Data().goal.words, "Tonight: " .. W.Money(50000), "then 5g")
	A[g.clear.act]()
	g = M.Data(nil, { goal = g }).goal
	eq(g.words .. tostring(g.clear), "Tonight: offnil", "cleared, and its button is gone")
	DR.IsCaptain = function() return false end
	eq(M.Data().goal, nil, "a crew member has no goal of their own")
	T.clean(w)
end)

test("v3 earnings: Reset stats, its Undo, and a reset with nothing to take away", function()
	local w, W, M, DR = driver()
	local said, undo, up = {}, nil, false
	W.UI.Toast = function(text) said[#said + 1] = text end
	W.UI.UndoToast = function(text, fn) said[#said + 1] = text undo = fn up = true end
	W.UI.UndoPending = function() return up end
	local st = W.db.drive.stats
	st.rides, st.copper, st.tips = 4, 90000, 100
	eq(M.Acts.reset(), true, "reset")
	eq(st.rides .. "|" .. st.copper, "0|0", "the counts are zero")
	eq(said[1], "Counts reset.", "said, with Undo")
	M.Acts.reset()
	eq(#said, 1, "a second, empty one leaves the Undo alone")
	undo()
	eq(st.rides .. "|" .. st.copper .. "|" .. st.tips, "4|90000|100", "Undo brings them back")
	up = false
	st.rides, st.copper, st.tips = 0, 0, 0
	M.Acts.reset()
	eq(said[2], "Counts reset", "nothing to take away: said without Undo")
	T.clean(w)
end)

test("v3 earnings: in German every word is German", function()
	local w, W, M, DR = driver({ locale = "deDE" })
	totals(DR, { copper = 90000, open = 90, rides = 3, asks = 2, tips = 100 })
	DR.Heatmap = function() return { { wday = 2, hour = 19, copper = 24000, rides = 3, open = 60, asks = 2 } } end
	local d = M.Data({ range = "week" })
	eq(d.reset.label, W.L["Reset stats"], "from the word list")
	ok(d.reset.label ~= "Reset stats" and d.chart.less ~= "less" and d.goal.words ~= "Tonight: off", "translated")
	has(d.heat.info, W.L["Tue"], "the weekday")
	has(d.top.stats, "1,5", "a decimal comma")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Against today's page
---------------------------------------------------------------------------

local function bare(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " · ")) end
local function shown(f, text) return f and f:IsShown() and bare(text) or nil end

test("v3 earnings: a real log: every word, square and bar equals today's page (three periods, me and crew, Advanced and Simple)", function()
	local w, W, M, DR, a = driver()
	crewOf(DR, W)
	local t, l = a.env.time(), DR.Log()
	for i = 1, 40 do
		local at = t - i * i * 1500 -- today to 28 days ago
		l.rides[i] = ("%d,%d,Rider,Undercity,t,%d"):format(at, 9000 + i * 700, 8000)
		if i % 3 ~= 0 then l.open[a.env.date("%Y%m%d%H", at)] = 10 + (i * 13) % 50 end
		if i % 4 == 0 then l.team[#l.team + 1] = ("%d,%d,Other,Undercity,vex shade,vex shade"):format(at + 60, 20000) end
	end
	for i = 1, 25 do l.asks[i] = ("%d,%s,x"):format(t - (26 - i) * 50000, i % 2 == 0 and "match" or "other") end
	for i = 1, 4 do DR.LogRating("r" .. i, "R" .. i, 5) end
	DR.LogThankYou("Dan", "thanks")
	DR.Cut = function() return { { name = "Vex Shade", key = "vex shade", casts = 1, clicks = 9, share = 15400 }, { name = T.ANITA, key = W.myKey, casts = 7, clicks = 0, share = 18200 } } end
	W.Driver.SetGoalCopper(50000)
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	local drawn = {}
	for _, b in ipairs(e.heat.cells) do
		local set = b.fill.SetColorTexture
		b.fill.SetColorTexture = function(self, r, g, bl, al) drawn[b.wday * 24 + b.hour] = { r, g, bl } return set(self, r, g, bl, al) end
	end
	local th, out, seen = W.Theme, nil, 0
	for _, advanced in ipairs({ true, false }) do
		for _, scope in ipairs({ "me", "crew" }) do
			for _, range in ipairs({ "today", "week", "month" }) do
				local when = (advanced and "Advanced " or "Simple ") .. scope .. " " .. range .. ": "
				W.db.advanced = advanced
				e.range, e.scope = range, scope
				e.update()
				local d = M.Data({ range = range, scope = scope }, out)
				out = d
				eq(d.top.figure, bare(e.per:GetText()), when .. "figure")
				eq(d.top.line, bare(e.perSub:GetText()), when .. "line")
				eq(d.top.stats, bare(e.stats:GetText()), when .. "stats")
				eq(d.top.statsTip, e.statsHit.wuberTip.text(), when .. "stats tip")
				eq(d.top.tip, e.dash.wuberTip.text(), when .. "card tip")
				eq(d.top.rating, shown(e.rating, e.rating:GetText()), when .. "rating")
				eq(d.top.allTime, shown(e.allTime, e.allTime:GetText()), when .. "all time")
				eq(d.top.bestShift, shown(e.bestShift, e.bestShift:GetText()), when .. "best shift")
				eq(d.top.bestHour, shown(e.bestHour, e.bestHour:GetText()), when .. "best hour")
				eq(d.thanks.rows[1].words, bare(e.thanks.rows[1]:GetText()), when .. "thank-you")
				eq(d.goal.words, bare(e.goalRow.desc:GetText()), when .. "goal")
				eq(d.split ~= nil, (e.cut and e.cut:IsShown()) == true, when .. "split")
				if advanced then
					seen = seen + 1
					eq(d.split.rows[1].words .. " · " .. d.split.rows[1].gold, bare(W.Driver.CutRowWords({ casts = 1, clicks = 9 }, 15400)), when .. "a helper's row")
					eq(d.best and d.best.words, shown(e.top, e.topText), when .. "top window")
					eq(d.try and d.try.words, shown(e.try, e.tryText), when .. "try")
					eq(d.chart.caption, bare(e.dash.legend:GetText()), when .. "caption")
					eq(d.chart.target, bare(e.dash.targetText:GetText()), when .. "target")
					eq(d.chart.targetSide:upper(), e.dash.targetText:GetJustifyH(), when .. "target's side")
					for _, b in ipairs(d.chart.bars) do
						if b.kind == "full" then eq(math.max(3, math.floor(96 * b.share + 0.5)), e.dash.hgts[b.id], when .. "bar " .. b.id) end
						local title, words = M.BarTip(b)
						local hit = e.dash.bars[b.id].hit
						eq(title .. " " .. words, hit.wuberTip.title(hit) .. " " .. hit.wuberTip.text(hit), when .. "a bar's tip")
					end
					eq(d.heat.title, bare(e.heat.title:GetText()), when .. "heat title")
					eq(d.heat.info, bare(e.heat.info:GetText()), when .. "heat numbers")
					for _, c in ipairs(d.heat.cells) do
						local step = tonumber(c.tone:match("^ramp(%d)$"))
						local r, g, b = (step and th.RampRGB or th.RGB)(step or c.tone)
						local was = drawn[c.id]
						ok(math.abs(was[1] - r) + math.abs(was[2] - g) + math.abs(was[3] - b) < 0.001, when .. "square " .. c.id .. " is " .. c.tone)
					end
				end
			end
		end
	end
	eq(seen, 6, "all six Advanced states were compared")
	T.clean(w)
end)
