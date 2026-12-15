-- Tests for 2.7.0 "Earnings says what it averages": the "Best hour, last 7 days" line, the span named beside every
-- per-hour figure, and the heat map's box showing the best square before a tap. All from the driver's own log.
-- Loaded by tests/run.lua with its helper table T (tests/earnings_records/ is auto-discovered).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAY = 86400
local NAMES = { [0] = "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }

local function world(seed, advanced, loc, wide)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = loc, languageOn = loc ~= nil })
	w:advance(15)
	local W = a.W
	local time, date = a.env.time, a.env.date or os.date
	W.db.advanced = advanced ~= false
	W.Fire("SETTINGS", "advanced")
	local l = W.Drive.Log()
	l.rides, l.team, l.asks, l.open = {}, {}, {}, {}
	-- one hour of the log, `ago` days back at the same clock time: rides (copper each) and open minutes
	local function hour(ago, rides, minutes)
		local at = time() - ago * DAY
		for i, copper in ipairs(rides) do l.rides[#l.rides + 1] = at .. "," .. copper .. ",Rider " .. i .. ",Undercity,t," .. copper end
		l.open[date("%Y%m%d%H", at)] = minutes
		return NAMES[tonumber(date("%w", at))] .. " " .. date("%H", at) .. ":00"
	end
	local when = seed(hour, date)
	W.UI.WindowWide(wide == true)
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	if w.errors[1] then print(w.errors[1]) end
	e.update()
	w:advance(1)
	return w, a, e, when
end

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " · ")) end

-- best of the week: two days ago, 23g in an hour open; a lesser hour three days ago; a better one ten days ago
local function week(hour)
	local best = hour(2, { 130000, 100000 }, 60)
	hour(3, { 100000 }, 60)
	local old = hour(11, { 500000 }, 60) -- (not 10: the same weekday as three days ago)
	return { best = best, old = old }
end

local function tap(a, w, e, i)
	a:clickOn(e.seg.buttons[i])
	w:advance(1)
end

test("earnings clear 1: the best hour of the last 7 days is a gold line under All time and Best shift", function()
	for _, advanced in ipairs({ true, false }) do
		local w, a, e, when = world(week, advanced)
		ok(e.bestHour and e.bestHour:IsShown(), "the line shows")
		eq(plain(e.bestHour:GetText()), "Best hour, last 7 days: " .. when.best .. " · 23g an hour", "weekday, hour and rate")
		local r, g, b = e.bestHour:GetTextColor()
		local gr, gg, gb = a.W.Theme.RGB("gold")
		ok(math.abs(r - gr) + math.abs(g - gg) + math.abs(b - gb) < 0.01, "gold")
		ok(e.bestHour:GetTop() <= e.bestShift:GetBottom() + 0.5, "under Best shift")
		ok(not e.bestHour:IsTruncated(), "not cut")
		if advanced then ok(e.chart.chartBox:GetTop() <= e.bestHour:GetBottom() + 0.5, "the chart starts under it") end
		-- the line keeps its 7 days whatever the period
		tap(a, w, e, 3)
		eq(plain(e.bestHour:GetText()), "Best hour, last 7 days: " .. when.best .. " · 23g an hour", "30 days chosen: still 7 days")
		T.clean(w)
	end
end)

test("earnings clear 2: every per-hour figure names the span it averages", function()
	local w, a, e = world(function(hour)
		hour(0, { 100000 }, 60)
		return week(hour)
	end)
	local spans = { "average, today", "average, last 7 days", "average, last 30 days" }
	for i, span in ipairs(spans) do
		tap(a, w, e, i)
		local sub = plain(e.perSub:GetText())
		ok(sub:find("^an hour open · " .. span .. " · "), "under the big figure: " .. sub)
		ok(sub:find("10g", 1, true) and sub:find("target", 1, true), "the target stays: " .. sub)
		eq(plain(e.chart.legend:GetText()), "Gold an hour, by time of day · " .. span, "the chart's legend")
		ok(not e.chart.legend:IsTruncated(), "the legend is not cut")
		local bar = e.chart.bars[tonumber(a.env.date and a.env.date("%H") or os.date("%H", a.env.time()))].hit
		local tip = bar.wuberTip.text
		if type(tip) == "function" then tip = tip(bar) end
		ok(plain(tip):find("per open hour · " .. span, 1, true), "a bar's tooltip: " .. plain(tip))
	end
	T.clean(w)
end)

test("earnings clear 3: the best square's numbers show before any tap", function()
	local w, a, e, when = world(week)
	local function box() return plain(e.heat.info:GetText()) end
	ok(box():find(when.best, 1, true) == 1 and box():find("23g/h · 2 rides", 1, true), "7 days: " .. box())
	tap(a, w, e, 3)
	ok(box():find(when.old, 1, true) == 1 and box():find("50g/h", 1, true), "30 days: that grid's best: " .. box())
	-- a tap still wins, and stays
	local other
	for _, c in ipairs(e.heat.cells) do
		if c ~= e.heat.bestCell then other = c break end
	end
	a:clickOn(other)
	w:advance(1)
	e.update()
	ok(box():find("nothing yet", 1, true), "the tapped square: " .. box())
	T.clean(w)
end)

test("earnings clear 4: a week with no hour with a ride hides the line", function()
	for _, seed in ipairs({
		function() return {} end,
		function(hour) hour(10, { 500000 }, 60) end, -- only older than a week
		function(hour) hour(2, {}, 60) end, -- open, no ride
		function(hour) hour(2, { 90000 }, 10) end, -- under 30 min open: no rate to show
	}) do
		local w, _, e = world(seed)
		ok(e.bestHour and not e.bestHour:IsShown(), "hidden")
		eq(e.bestHour:GetText() or "", "", "and empty")
		T.clean(w)
	end
end)

-- the three periods' words are only ever drawn joined into two labels that wrap (the line under the big figure and the
-- chart's caption), so the sweep's text fit coverage cannot see them: every language, period and width here instead
test("earnings clear 5: the labels that name the span are whole in all nine languages", function()
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w, a, e = world(function(hour)
			hour(0, { 100000 }, 60)
			return week(hour)
		end, true, loc)
		eq(a.W.Locale.Code(), loc, "a client in that language")
		for i = 1, 3 do
			tap(a, w, e, i)
			local spans = { a.W.L["average, today"], a.W.L["average, last 7 days"], a.W.L["average, last 30 days"] }
			for name, fs in pairs({ sub = e.perSub, legend = e.chart.legend, best = e.bestHour }) do
				if name ~= "best" then ok(plain(fs:GetText()):find(spans[i], 1, true), loc .. " " .. name .. ": " .. plain(fs:GetText())) end
				ok(not fs:IsTruncated(), tostring(fs:GetWidth()) .. " lines=" .. tostring(fs.wuberLines) .. " wrapped=" .. tostring(fs.wuberWrapped) .. " font=" .. tostring(select(2, fs:GetFont())) .. " sw=" .. tostring(fs:GetStringWidth()) .. " h=" .. tostring(fs:GetStringHeight()) .. " chartshown=" .. tostring(e.chart.chartBox:IsShown()) .. " " .. loc .. " " .. name .. " is cut: " .. plain(fs:GetText()))
			end
		end
		T.clean(w)
	end
end)

-- the added line and the taller box push the heat map down the page: every square is still the player's to tap, after
-- at most a turn of the wheel, in every language, folded and unfolded, before any tap and after one
test("earnings clear 6: every square of the heat map can be scrolled to and tapped", function()
	for _, loc in ipairs({ false, "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		for _, wide in ipairs({ false, true }) do
			local w, a, e = world(week, true, loc or nil, wide)
			local hm = (e.heatW and e.heatW:IsVisible()) and e.heatW or e.heat
			local where = (loc or "enGB") .. (wide and " unfolded" or " folded")
			local lost = {}
			for _, cell in ipairs(hm.cells) do
				a:scrollIntoView(cell)
				if a:topAt(cell) ~= cell then lost[#lost + 1] = cell.wday .. "/" .. cell.hour end
			end
			eq(#hm.cells, 168, where)
			eq(table.concat(lost, " "), "", where .. ": squares a player cannot tap")
			T.clean(w)
		end
	end
end)
