-- Module: UI.Driver.Earnings
-- Purpose: the driver's Earnings page: gold per open hour, the period's rides, gold and hours (all time: the gold and the rides only),
--   the records, the chart by hour of the day, the best hours of the week (the map of 7 x 24 squares, which the console's side pane shows too), this shift's fair split,
--   thank-yous, the target, tonight's goal and 'Reset stats'. And the sums other pages ask for (the split).
-- API: D.CutRows, D.CutFor, D.CutWords, D.CutRuleText, D.OwnCutRows, D.TopWindow, D.HeatGrid, D.BestSquare,
--   D.BuildHeatmap, D.PaintHeatmap, D.screens.earnings, D.FOLD.earnings; Mod.Data, Mod.HeatData, Mod.BarTip, Mod.TargetWords, Mod.Acts, Mod.page
-- Internals: Mod.Follow (a choice that was set from outside), Mod.view (the page, once it was opened)
-- Uses: UI.Driver.Screens
-- Later: UI.Driver.Console (D.Refresh, D.ShowScreen), UI.Window (UI.Page)
-- Events: DRIVE_PAID, DRIVE_LOG, DRIVE_EARNINGS_RESET, SETTINGS
-- Standalone: no
-- Test: tests/v3_earnings/earnings_data_test.lua, tests/v3_earnings/page_test.lua, tests/ui/driver/earnings_test.lua
-- From: UI_Drive.lua 1458-2110 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Earnings", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local call, dr, money, opts = ScreensMod.call, ScreensMod.dr, ScreensMod.money, ScreensMod.opts
local safeScript, setShown, st, toast = ScreensMod.safeScript, ScreensMod.setShown, ScreensMod.st, ScreensMod.toast
local T, UI = W.Theme, W.UI

local DR = W.Drive
local D = W.Driver

local S, N = W.Str, W.Num

local function adv() return type(W.Advanced) == "function" and W.Advanced() == true end
local WDAY = W.LWords(function() return { [0] = W.L["Sun"], W.L["Mon"], W.L["Tue"], W.L["Wed"], W.L["Thu"], W.L["Fri"], W.L["Sat"] } end)
local function dayName(n)
	n = N(n)
	if not n then return "?" end
	local names = type(DR.WDAYS) == "table" and DR.WDAYS or WDAY
	-- (DR.WDAYS keeps the English day names: translated here, where they are drawn; the keys are WDAY's literals)
	local name = S(names[n])
	return name and W.L[name] or WDAY[n % 7] or "?"
end
-- (2.7.0) every per-hour figure names the days it averages, in these words. Each is only drawn joined into a label
-- that wraps to a second line (perSub, the chart's caption: T.Lines( room), or a tooltip (tests: "earnings clear 5")
local SPANS = W.LWords(function() return { today = W.L["average, today"], week = W.L["average, last 7 days"], month = W.L["average, last 30 days"] } end) -- Lines(

local ENOUGH = 30 -- open minutes a bar needs before it counts

-- (round 9, S2) money earned: never "free" (W.Money's word for a fare of nothing): nothing earned is "0g".
-- (design 1 H) in letters like W.Money, no coin icons
local function earned(copper)
	copper = math.max(0, math.floor((N(copper) or 0) + 0.5))
	return copper > 0 and W.Money(copper) or "0g"
end

local function gph(copper)
	copper = N(copper) or 0
	if copper >= 10000 then
		local g = copper / 10000
		return W.Locale.Decimal(g >= 10 and tostring(math.floor(g + 0.5)) or (("%.1f"):format(g):gsub("%.0$", ""))) .. "g"
	end
	if copper < 1 then return "0g" end
	return money(copper)
end

local function hoursText(minutes)
	minutes = N(minutes) or 0
	if minutes < 60 then return W.Lf("%d min", math.floor(minutes + 0.5)) end
	local h = minutes / 60
	return W.Lf("%s h", W.Locale.Decimal(h >= 10 and tostring(math.floor(h + 0.5)) or (("%.1f"):format(h):gsub("%.0$", ""))))
end

-- "3 Dec" (an epoch), or nil; localized via W.Locale.ShortDate when non-English
local function dayText(t)
	t = N(t)
	if not t or type(date) ~= "function" then return nil end
	local shownDate = W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(t)
	if shownDate then return shownDate end
	local ok, s = pcall(date, "%d %b", t)
	if not ok or type(s) ~= "string" then return nil end
	return (s:gsub("^0", ""))
end

local RANGES = W.LWords(function() return { today = { 1, W.L["Today"] }, week = { 7, W.L["7 days"] }, month = { 30, W.L["30 days"] },
	all = { 30, W.L["All time"] } } end) -- (all: the days a tapped square is remembered over; the page has no map then)

local function since(range)
	if range == "all" then return 0 end
	if range == "today" then
		local t = N(call(time)) or 0
		return N(dr("DayStart", t)) or t - 86400
	end
	return (N(call(time)) or 0) - RANGES[range][1] * 86400
end

---------------------------------------------------------------------------
-- (2.3) The clicker cut: each crew member's casts and clicks this shift
-- (Drive.Cut's DR.Cut() -> rows { name, key, casts, clicks, share }, rule)
---------------------------------------------------------------------------

-- D.CutRows() -> rows { name, key, casts, clicks, share }, rule "clicks" | "equal", caster %
function D.CutRows()
	local raw, rule = dr("Cut")
	local out = {}
	if type(raw) == "table" then
		for _, x in ipairs(raw) do
			local name = type(x) == "table" and S(x.name)
			if name then
				out[#out + 1] = { name = name, key = S(x.key) or W.Key(name), casts = math.max(0, math.floor(N(x.casts) or 0)),
					clicks = math.max(0, math.floor(N(x.clicks) or 0)), share = N(x.share) }
			end
		end
	end
	local pct
	if type(rule) == "table" then rule, pct = S(rule.rule), N(rule.pct) end
	rule = S(rule) or S(opts().cutRule) or "clicks"
	pct = pct or N(opts().cutCaster) or 40
	return out, rule, math.max(0, math.min(100, math.floor(pct + 0.5)))
end

-- one member's casts and clicks this shift (nil when the ledger has nobody by that key)
function D.CutFor(key)
	key = S(key)
	if not key then return nil end
	for _, x in ipairs((D.CutRows())) do
		if x.key == key then return x.casts, x.clicks end
	end
	return nil
end

-- "2 casts · 9 clicks" (only the parts that aren't zero; "no clicks yet" when both are)
function D.CutWords(casts, clicks)
	casts, clicks = N(casts) or 0, N(clicks) or 0
	local bits = {}
	if casts > 0 then bits[#bits + 1] = W.Plural(casts, "%d summon", "%d summons") end
	if clicks > 0 then bits[#bits + 1] = W.Plural(clicks, "%d click", "%d clicks") end
	if #bits == 0 then return W.L["no clicks yet"] end
	return table.concat(bits, " · ")
end

-- the rule in small words
-- (round 13, I11) one "rest" only: the clickers' part is named, the leftover is "any silver left"
-- `rows` (optional, DR.Cut's rows): the line then says what DR.CutSplit did when nobody clicked or cast
function D.CutRuleText(rule, pct, rows, short)
	if type(rule) == "boolean" then
		short = rule
		rule = nil
	end
	local casts, clicks
	for _, r in ipairs(type(rows) == "table" and rows or {}) do
		if type(r) == "table" then casts, clicks = (casts or 0) + (N(r.casts) or 0), (clicks or 0) + (N(r.clicks) or 0) end
	end
	if casts and casts + clicks <= 0 then return W.L["Nobody summoned or clicked: it all goes to the driver."] end
	if casts and rule ~= "equal" and clicks <= 0 then return W.L["Nobody clicked: the Warlocks share it all by summons. Silver left over goes to the driver."] end
	if casts and rule ~= "equal" and casts <= 0 then return W.L["Nobody summoned: the clickers share it all by clicks. Silver left over goes to the driver."] end
	if rule == "equal" then return W.L["Everyone who helped gets the same. Silver left over goes to the driver."] end
	pct = math.max(0, math.min(100, math.floor((N(pct) or 40) + 0.5)))
	if short then return W.Lf("Warlocks %d%%, clickers %d%%.", pct, 100 - pct) end
	return W.Lf("Warlocks share %d%% by summons, clickers %d%% by clicks. Silver left over goes to the driver.", pct, 100 - pct)
end

-- The best three hours in a row by gold per open hour (an hour of the day: s.hours), or nil.
function D.TopWindow(hours)
	if type(hours) ~= "table" then return nil end
	local best, bestH, bestPer
	for h = 0, 23 do
		local copper, open = 0, 0
		for k = 0, 2 do
			local d = hours[(h + k) % 24] or {}
			copper, open = copper + (N(d.copper) or 0), open + (N(d.open) or 0)
		end
		if open >= ENOUGH * 2 and copper > 0 then
			local per = copper / (open / 60)
			if not best or per > best then best, bestH, bestPer = per, h, per end
		end
	end
	return bestH, bestPer
end


-- (#174) Simple: a crew member who isn't the captain reads their own row of this shift's split. The whole of it is Advanced's, and the
-- captain's Simple page has none of it.
function D.OwnCutRows()
	if adv() or dr("IsCaptain") ~= false then return {} end
	for _, x in ipairs((D.CutRows())) do
		if x.key == W.myKey then return { x } end
	end
	return {}
end

---------------------------------------------------------------------------
-- The best hours: gold per open hour by weekday and hour (DR.Heatmap)
---------------------------------------------------------------------------

local HM_ORDER = { 1, 2, 3, 4, 5, 6, 0 } -- Mon .. Sun (0 = Sunday, as DR.WDAYS)
local HM_DAYS = W.LWords(function() return { [0] = W.L["Sun"], W.L["Mon"], W.L["Tue"], W.L["Wed"], W.L["Thu"], W.L["Fri"], W.L["Sat"] } end)
local HEAT_ENOUGH = 30 -- open minutes an hour needs before its rate means anything (as Drive.Log's best hours)

-- DR.Heatmap's answer as grid[wday][hour] = { copper, rides, open, asks }; it also takes a flat list of slots ({ wday, hour, ... },
-- as DR.BestHours'). nil: nothing logged. into: the grid of last time, to be filled again (a page asks at every redraw).
function D.HeatGrid(days, scope, into)
	local raw = dr("Heatmap", days, scope)
	if type(raw) ~= "table" then return nil end
	local grid = type(into) == "table" and into or {}
	local spare = into and (grid.spare or {}) or nil
	if into then grid.spare = spare end
	for w = 0, 6 do
		local row = grid[w] or {}
		grid[w] = row
		for h = 0, 23 do row[h] = nil end
	end
	local any = false
	local function put(w, h, e)
		w, h = N(w), N(h)
		if not (w and h and w >= 0 and w <= 6 and grid[w] and h >= 0 and h <= 23 and type(e) == "table") then return end
		local id = w * 24 + h
		local cell = spare and spare[id] or {}
		if spare then spare[id] = cell end
		cell.copper, cell.rides, cell.open, cell.asks = N(e.copper) or 0, N(e.rides) or 0, N(e.open) or 0, N(e.asks) or 0
		grid[w][h] = cell
		if cell.open > 0 or cell.rides > 0 or cell.asks > 0 then any = true end
	end
	for k, row in pairs(raw) do
		if type(row) == "table" and N(row.wday) and N(row.hour) then
			put(row.wday, row.hour, row)
		elseif type(row) == "table" and N(k) and N(k) <= 7 then
			for h, e in pairs(row) do put(N(k) == 7 and 0 or k, h, e) end
		end
	end
	return any and grid or nil
end

-- The best square of a grid: the most gold per open hour among hours open long enough to have a rate,
-- the first in the grid's own order (Mon..Sun, then the hour) on a tie. Returns wday, hour, copper per hour, or nil.
function D.BestSquare(grid)
	local wday, hour, best = nil, nil, 0
	for _, wd in ipairs(HM_ORDER) do
		for h = 0, 23 do
			local e = grid and grid[wd] and grid[wd][h]
			if e and e.open >= HEAT_ENOUGH and e.copper / (e.open / 60) > best then
				wday, hour, best = wd, h, e.copper / (e.open / 60)
			end
		end
	end
	if not wday then return nil end
	return wday, hour, best
end

---------------------------------------------------------------------------
-- The page (version 3)
---------------------------------------------------------------------------
-- Mod.page is what it remembers while the game runs: { range = "today" | "week" | "month" | "all", scope = "me" | "crew", picked = a square's
-- id }. The page hands it to Mod.Data; only an act changes it.

-- [data]
local TONES = { "ramp1", "ramp2", "ramp3", "ramp4" } -- the ramp by name, faint to strong
local NOTHING = {} -- never written
local scratch = { {}, {} } -- the two grids a redraw reads (a week, and the longer period), filled again each time

-- a table of last time's answer, to be filled again
local function part(out, key)
	local t = out[key]
	if not t then
		t = {}
		out[key] = t
	end
	return t
end

local function choice(list, i, value, label, tip)
	local c = UI.ItemAt(list, i, value)
	c.value, c.label, c.tip = value, label, tip
end

local function rampTone(k) return TONES[math.max(1, math.min(#TONES, math.ceil(k * #TONES - 1e-9)))] end

-- one square in words: "Tue 19:00 · 2.4g/h · 3 rides · open 1 h · 2 riders asked"
local function squareWords(e, wday, hour)
	local when = HM_DAYS[wday] .. " " .. ("%02d:00"):format(hour)
	if not e or (e.open <= 0 and e.rides <= 0 and e.asks <= 0) then return when .. " · " .. W.L["nothing yet"] end
	if e.open >= HEAT_ENOUGH then when = when .. " · " .. gph(e.copper / (e.open / 60)) .. "/h" end
	when = when .. " · " .. W.Plural(e.rides, "%d ride", "%d rides") .. " · " .. W.Lf("open %s", hoursText(e.open))
	if e.asks > 0 then when = when .. " · " .. W.Plural(e.asks, "%d rider asked", "%d riders asked") end
	return when
end

-- a square's tone, and whether it is outlined (riders asked while closed, no gold)
local function squareTone(e, best)
	if not e then return "panel", false end
	if e.copper > 0 and e.open < HEAT_ENOUGH then return TONES[1], false end -- gold in too short a time: the faintest step
	if e.copper > 0 and best > 0 then return rampTone(math.min(1, e.copper / (e.open / 60) / best)), false end
	if e.open >= 1 then return "raised", false end
	return "panel", e.asks > 0
end

-- The heatmap as data, for this page and the console's side pane. `picked`: the tapped square's id (weekday * 24 + hour,
-- 0 = Sunday); `grid`: D.HeatGrid's answer when the caller has it (false: it has none). A square holds its own numbers too.
function Mod.HeatData(days, scope, picked, out, grid)
	out = out or {}
	if grid == nil then grid = D.HeatGrid(days, scope, scratch[2]) end
	grid = grid or nil
	local bw, bh, best = D.BestSquare(grid)
	out.has = grid ~= nil
	out.title = W.Lf("Best hours, last %s days", days)
	out.tipTitle = W.L["Peak hours"]
	out.tip = W.L["Each square is one hour of one weekday: the stronger, the more you earned per hour open. Outlined squares: riders asked while you were closed. Click a square for its numbers."]
	out.empty = not grid and W.L["Open for a few hours and your best times light up here."] or nil
	out.less = grid and W.LC("heat map key", "less") or nil
	out.more = grid and W.LC("heat map key", "more") or nil
	out.act = grid and "pick" or nil -- nothing logged: nothing to tap
	out.best = bw and bw * 24 + bh or nil
	out.picked = grid and N(picked) or nil
	local rows, cells = part(out, "rows"), part(out, "cells")
	for i, wd in ipairs(HM_ORDER) do
		UI.ItemAt(rows, i, wd).day = HM_DAYS[wd]
		for h = 0, 23 do
			local id = wd * 24 + h
			local c = UI.ItemAt(cells, (i - 1) * 24 + h + 1, id)
			c.wday, c.hour, c.on = wd, h, id == out.picked
			local e = grid and grid[wd][h] or nil
			c.tone, c.outline = squareTone(e, best or 0)
			e = e or NOTHING
			c.copper, c.rides, c.open, c.asks = e.copper or 0, e.rides or 0, e.open or 0, e.asks or 0
		end
	end
	-- before a tap the words are the best square's
	local at = out.picked or out.best
	if at then
		local wd, h = math.floor(at / 24), at % 24
		out.info, out.infoTone = squareWords(grid[wd][h], wd, h), "white"
	else
		out.info, out.infoTone = grid and W.L["Click a square for its numbers."] or nil, "muted"
	end
	return out
end

-- a bar's tip, asked under the mouse: "19:00-20:00", and its numbers
function Mod.BarTip(bar)
	local rate
	if bar.kind == "full" then
		rate = W.Lf("%s per open hour", gph(bar.copper / (bar.open / 60))) .. " · " .. bar.span
	else
		rate = bar.kind == "hollow" and W.L["not enough time open yet"] or W.L["never open at this hour"]
	end
	return ("%02d:00-%02d:00"):format(bar.id, (bar.id + 1) % 24),
		rate .. " · " .. W.Plural(bar.rides, "%d ride", "%d rides") .. " · " .. W.Lf("%s open", hoursText(bar.open))
			.. " · " .. W.Plural(bar.asks, "%d rider asked", "%d riders asked")
end

-- `share`, `targetShare`: heights as a part of the chart's own (0 to 1)
local function chartData(out, hours, target, span)
	local top, any = math.max(target * 1.25, 10000), false
	local bars = part(out, "bars")
	for h = 0, 23 do
		local e, b = hours[h] or NOTHING, UI.ItemAt(bars, h + 1, h)
		b.copper, b.open, b.rides, b.asks, b.span = N(e.copper) or 0, N(e.open) or 0, N(e.rides) or 0, N(e.asks) or 0, span
		b.kind = b.open >= ENOUGH and "full" or b.open > 0 and "hollow" or "never"
		if b.kind == "full" then top = math.max(top, b.copper / (b.open / 60)) end
		any = any or b.open > 0
	end
	local left, right = 0, 0
	for _, b in ipairs(bars) do
		if b.kind == "full" then
			b.share = b.copper / (b.open / 60) / top
			b.tone = rampTone(b.share)
		else -- hollow: grows to a quarter of the chart; never open: a flat line
			b.share, b.tone = b.open / ENOUGH / 4, b.kind == "hollow" and "muted" or "line"
		end
		if b.id < 5 then left = math.max(left, b.share) elseif b.id > 18 then right = math.max(right, b.share) end
	end
	out.title = W.L["Gold an hour, by time of day"]
	out.span = span
	out.tip = W.L["Hollow: under 30 min open"]
	out.less = any and W.LC("heat map key", "less") or nil
	out.more = any and W.LC("heat map key", "more") or nil
	out.target = W.Lf("target %s", gph(target))
	out.targetShare = target / top
	out.targetSide = (right > out.targetShare and left < right) and "left" or "right" -- where no bar cuts its words
	return out
end

-- the top card: the big number, its line, the period's numbers and the records
local function topData(out, tot, scope, target, span, grid7)
	local rec = dr("EarningsRecords", scope)
	rec = type(rec) == "table" and rec or NOTHING
	local best = N(rec.bestCopper) or 0
	local day = best > 0 and dayText(rec.bestAt) or nil
	out.bestShift = day and W.Lf("Best shift: %s on %s", earned(best), day) or nil
	local avg, n = dr("RatingSummary")
	avg, n = N(avg), N(n) or 0
	out.rating = avg and n >= 3 and W.Plural(n, "%2$s from %1$d ride", "%2$s from %1$d rides", W.Locale.Decimal(("%.1f"):format(avg))) or nil
	if not tot then
		-- all time: the gold and the rides. Open hours, requests and the best hour are not saved that long, so nothing is made of them
		local all, rides = N(rec.copper) or 0, W.Plural(N(rec.rides) or 0, "%d ride", "%d rides")
		out.figure, out.tone = all >= 1000000 and earned(all - all % 10000) or earned(all), all > 0 and "gold" or "off"
		out.unit, out.line, out.aim, out.rides, out.gold, out.open, out.statsTip, out.bestHour = rides, nil, nil, nil, nil, nil, nil, nil
		out.tipTitle, out.tip = RANGES.all[2], earned(all) .. " · " .. rides
		return out
	end
	local copper, open = N(tot.copper) or 0, N(tot.open) or 0
	local per = open >= 1 and copper / (open / 60) or nil
	out.figure, out.tone = per and gph(per) or "0g", per and "gold" or "off"
	-- (what it is, what it averages, and how much of the target it is; before the first open minute: what to do)
	out.unit = per and W.L["an hour open"] or nil
	out.line = per and span .. " · " .. (per >= target and W.Lf("above your %s target", gph(target)) or W.Lf("target %s", gph(target)))
		or W.L["Open for a while to see what you make an hour."]
	out.aim = per and math.min(1, per / math.max(1, target)) or nil
	out.rides, out.gold, out.open = W.Plural(N(tot.rides) or 0, "%d ride", "%d rides"), earned(copper), W.Lf("%s open", hoursText(open))
	local tips = N(tot.tips) or 0
	out.statsTip = (tips > 0 and W.Format(W.LC("gratuity", "%s tips"), earned(tips)) .. " · " or "")
		.. W.Plural(N(tot.asks) or 0, "%d rider asked", "%d riders asked")
	out.tipTitle = W.L["Gold per open hour"]
	out.tip = W.L["Gold earned divided by the hours you were open (not paused): the number to beat.\n\n"]
		.. W.Lf("Riders seen asking: %d for your place, %d in all. Wuber requests: %d (%d declined). Most rival drivers online: %d.", N(tot.match) or 0, N(tot.asks) or 0, N(tot.wreq) or 0, N(tot.wdec) or 0, N(tot.rivals) or 0)
	local wd, h, rate = D.BestSquare(grid7)
	out.bestHour = wd and W.Lf("Best hour, last 7 days: %s · %s an hour", HM_DAYS[wd] .. " " .. ("%02d:00"):format(h), gph(rate)) or nil
	return out
end

-- this shift's split: the whole crew in Advanced, in Simple only a crew member's own row (nil: nothing to show)
local function splitData(out, advanced)
	local rows = advanced and (D.CutRows()) or not advanced and D.OwnCutRows() or NOTHING
	if #rows == 0 then return nil end
	out = out or {}
	out.title, out.sub = W.L["Fair split, this shift"], W.L["so far"]
	out.tipTitle = W.L["This shift"]
	out.tip = W.L["Who summoned and who clicked the portal since you opened. You all see the same numbers."]
	local list = part(out, "rows")
	for i, x in ipairs(rows) do
		local r = UI.ItemAt(list, i, x.key or x.name)
		r.name = x.key == W.myKey and W.L["You"] or W.ShowName(x.name, "driver", "full")
		r.words, r.gold = D.CutWords(x.casts, x.clicks), N(x.share) and earned(x.share) or nil
	end
	UI.CutAfter(list, #rows)
	return out
end

local function thanksData(out)
	local list = dr("RecentThanks", 5)
	if type(list) ~= "table" or #list == 0 then return nil end
	out = out or {}
	out.title = W.L["Thank-yous"]
	local rows = part(out, "rows")
	for i, e in ipairs(list) do
		-- (the same words twice in one second: the second one still gets an id of its own)
		local id, same = tostring(e.at) .. " " .. tostring(e.name) .. " " .. tostring(e.text), 1
		for j = 1, i - 1 do
			if list[j].at == e.at and list[j].name == e.name and list[j].text == e.text then same = same + 1 end
		end
		UI.ItemAt(rows, i, same > 1 and id .. " " .. same or id).words = W.Lf("%s: %s", W.ShowName(e.name, "rider", "as"), e.text)
	end
	UI.CutAfter(rows, #list)
	return out
end

local function goalData(out)
	if dr("IsCaptain") == false then return nil end -- the captain's to set
	out = out or {}
	local goal = N(call(D.GoalCopper)) or 0
	out.title = W.L["Tonight's goal"]
	out.words = goal > 0 and W.Lf("Tonight: %s", money(goal)) or W.L["Tonight: off"]
	local set = part(out, "set")
	set.label, set.act, set.tip = W.L["Set goal"], "goal", out.words
	if goal > 0 then -- today's right-click on 'Set goal'
		local off = part(out, "clear")
		off.label, off.act, off.tip = W.L["Remove"], "goalOff", out.words
	else
		out.clear = nil -- no goal: nothing to take away
	end
	return out
end

-- whose numbers: "crew" only with a crew; and has it one
local function scopeOf(page)
	local crew, crewed = dr("Crew"), false
	for _, m in ipairs(type(crew) == "table" and crew or NOTHING) do crewed = crewed or not m.me end
	return crewed and page.scope == "crew" and "crew" or "me", crewed
end

-- Mod.Data(page, out) -> out: every word and number of the page. A block that is nil is not on the page.
function Mod.Data(arg, out)
	arg, out = type(arg) == "table" and arg or NOTHING, out or {}
	local advanced = adv()
	local range = RANGES[arg.range] and arg.range or "today"
	local days, span = RANGES[range][1], SPANS[range]
	local scope, crewed = scopeOf(arg)
	local from, target = since(range), N(opts().target) or 100000
	local all = range == "all"
	local tot, hours = not all and dr("LogTotals", from, scope) or nil, nil
	tot = type(tot) == "table" and tot or NOTHING
	local grid7 = not all and D.HeatGrid(7, scope, scratch[1]) or false

	out.title, out.advanced = W.L["Earnings"], advanced
	out.range, out.scope = range, scope -- the lit choices are the ones the numbers use
	local ranges = part(out, "ranges")
	choice(ranges, 1, "today", RANGES.today[2], W.L["Since midnight."])
	choice(ranges, 2, "week", RANGES.week[2], W.L["The last seven days."])
	choice(ranges, 3, "month", RANGES.month[2], W.L["The last thirty days."])
	choice(ranges, 4, "all", RANGES.all[2], W.L["Every ride Wuber has saved."])
	if advanced and crewed then
		local scopes = part(out, "scopes")
		choice(scopes, 1, "me", W.L["Me"], W.L["Rides this character's window was paid for."])
		choice(scopes, 2, "crew", W.L["Crew"], W.L["Every ride your crew took, whoever was paid."])
	else
		out.scopes = nil
	end
	topData(part(out, "top"), not all and tot or nil, scope, target, span, grid7 or nil)
	out.split = splitData(out.split, advanced)
	out.thanks = thanksData(out.thanks)
	out.goal = goalData(out.goal)

	local t = advanced and part(out, "reset") or nil
	if t then
		t.label, t.sure, t.act, t.tip = W.L["Reset stats"], W.L["Click again to reset"], "reset",
			W.L["Sets the counters of /wuber drive stats and of this session back to zero (click twice). The totals here come from the hour-by-hour log, which stays."]
	else
		out.reset = nil
	end
	if all or not advanced then -- (the patterns and the target are an hour's: the log keeps those for some months only)
		out.chart, out.heat, out.best, out.try, out.target = nil, nil, nil, nil, nil
		return out
	end
	hours = dr("Hours", days, scope)
	hours = type(hours) == "table" and hours or NOTHING
	chartData(part(out, "chart"), hours, target, span)
	local heatDays = math.max(days, 7)
	Mod.HeatData(heatDays, scope, arg.picked, part(out, "heat"), heatDays == 7 and grid7 or nil)

	local first = D.TopWindow(hours)
	if first or out.heat.has then -- (nothing logged: the heatmap's own note says it)
		local b = part(out, "best")
		b.words = first and W.Lf("Top window: %02d:00–%02d:00", first, (first + 3) % 24) or W.L["Open a few hours to find your best ones"]
		b.tone = first and "white" or "muted"
		b.tipTitle = W.L["Top window"]
		b.tip = W.L["Your best three hours in a row, by gold per open hour. Open then."] .. "\n" .. span
	else
		out.best = nil
	end
	-- (a period with no ride and no open minute has nothing to try an hour against)
	local try = ((N(tot.rides) or 0) > 0 or (N(tot.open) or 0) > 0) and dr("TryHours", heatDays, 1) or nil
	try = type(try) == "table" and try[1] or nil
	if type(try) == "table" and N(try.hour) then
		local t = part(out, "try")
		t.words, t.tone = W.Lf("Try %s %s", dayName(try.wday), ("%02d:00"):format(N(try.hour))), "glow"
		t.tipTitle, t.tip = W.L["Try this hour"], W.L["Riders asked for summons at this hour while you were closed."]
	else
		out.try = nil
	end
	t = part(out, "target")
	t.title, t.sub, t.tip = W.L["My target per hour"], W.L["for the Earnings chart"], W.L["The gold per open hour you aim for: the dotted line on the Earnings chart."]
	t.value, t.min, t.max, t.step = target, 10000, 500000, 10000
	t.words, t.widest, t.act = Mod.TargetWords(target), Mod.TargetWords(500000), "target"
	return out
end

-- the slider's words while it moves: "10g / hour"
function Mod.TargetWords(copper) return W.Lf("%dg / hour", math.floor((N(copper) or 0) / 10000 + 0.5)) end

-- [acts]
Mod.page = { range = "today", scope = "me" }

-- The photo tour and older tests choose by the page's own fields: v.range, v.scope, and the map's tapped square (v.heat.picked,
-- nil: none). What was set there since the last redraw is taken over. was: { range, scope, picked } as they were drawn.
function Mod.Follow(range, scope, picked, was)
	local page = Mod.page
	if range ~= was.range then page.range = RANGES[range] and range or "today" end
	if scope ~= was.scope then page.scope = scope == "crew" and "crew" or "me" end
	if picked ~= was.picked then page.picked = picked end
end

local function redraw()
	call(D.Refresh, true)
	return true
end

-- another period or Me/Crew: with nothing logged there the tapped square is forgotten, so it is not back later (as today)
local function choose(key, value)
	local page = Mod.page
	page[key] = value
	if page.picked and not D.HeatGrid(math.max(RANGES[page.range][1], 7), (scopeOf(page))) then page.picked = nil end
	return redraw()
end

Mod.Acts = {
	back = function() return D.ShowScreen("console") end,
	range = function(v)
		if not RANGES[v] then return false, "unknown" end
		return choose("range", v)
	end,
	scope = function(v)
		if v ~= "me" and v ~= "crew" then return false, "unknown" end
		return choose("scope", v)
	end,
	pick = function(id)
		id = N(id)
		if not id or id < 0 or id > 167 or id % 1 ~= 0 then return false, "unknown" end
		Mod.page.picked = id
		return redraw()
	end,
	target = function(copper)
		if not N(copper) or dr("SetOpt", "target", N(copper)) == nil then return false, "unknown" end -- (fires SETTINGS)
		return redraw()
	end,
	goal = function()
		call(D.CycleGoalCopper) -- (redraws by itself)
		return true
	end,
	goalOff = function()
		call(D.CycleGoalCopper, true)
		return true
	end,
	-- the second click of 'Reset stats': the counts taken away are kept only in the toast's Undo
	reset = function()
		local removed = dr("ResetStats")
		local UI = W.UI
		if type(removed) == "table" and (removed.n or 0) > 0 then
			UI.UndoToast(W.L["Counts reset."], function()
				dr("RestoreStats", removed)
				redraw()
			end)
		elseif not UI.UndoPending() then -- (an empty second reset leaves the Undo up)
			toast(W.L["Counts reset"], "info")
		end
		return redraw()
	end,
}

-- [draw]
local ROOM = { section = 24, part = 16, icon = 14, beside = 8, under = 3, segment = 34, lift = 11 } -- (lift: the soft edges lie over the page, and under Settings opened over it)
local INNER = 324

local function words(parent, size, tone, side, weight) return T.Text(parent, size, tone, side or "LEFT", weight) end
local function say(fs, text) -- nil: not there
	setShown(fs, text ~= nil)
	if text then fs:SetText(text) end
end
-- a size, set only when it is another one: every redraw asks every part how tall it is
local function sized(f, width, high)
	if math.abs((N(f:GetWidth()) or 0) - width) > 0.01 or math.abs((N(f:GetHeight()) or 0) - high) > 0.01 then f:SetSize(width, high) end
end

-- Words of several parts ("Sat 20:00 · 18g/h · 6 rides") that do not fit on one line break only between two parts, and the dot there goes:
-- Mod.AtDots(fs, line, room[, cut]) -> the words, a part never torn in two; cut ". ": between sentences, and the full stop stays.
-- Mod.DotWords(parent, ...): such words as a part of a column.
local DOT = " · "
local function atDots(fs, line, room, cut)
	cut = cut or DOT
	if not line:find(cut, 1, true) or T.FitWidth(fs, line) <= room then return line end
	local lines, now, at, keep = {}, nil, 1, cut:match("^%S*")
	while at do
		local from, to = line:find(cut, at, true)
		local bit = line:sub(at, from and from - 1 + #keep)
		local both = now and now .. cut:sub(#keep + 1) .. bit or bit
		if now and T.FitWidth(fs, both) > room then lines[#lines + 1], both = now, bit end
		now, at = both, to and to + 1
	end
	lines[#lines + 1] = now
	return table.concat(lines, "\n")
end
local function dotWords(parent, ...)
	local f = CreateFrame("Frame", nil, parent)
	f.text = words(f, ...)
	f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	function f.Say(self, line) -- nil: not there
		self.line = line
		setShown(self, line ~= nil)
		say(self.text, line)
	end
	function f.Fit(self, width)
		local said = atDots(self.text, self.line or "", width, self.cut)
		if said ~= self.text.wuberText then self.text:SetText(said) end
		local high = math.ceil(T.FitPart(self.text, width))
		sized(self, width, high)
		return high
	end
	return f
end
Mod.AtDots, Mod.DotWords = atDots, dotWords -- (UI.Driver.Customers)

-- a glass card with a column in it
local function card(parent, gap)
	local f = CreateFrame("Frame", nil, parent)
	T.Surface(f, "plain")
	f.column = T.Column(f, { pad = "pad.card", gap = gap or "gap.small" })
	return f
end

-- the tooltip of a part: what its block of the data says now. block(data) -> { tipTitle, tip }
local function tip(f, block)
	f:EnableMouse(true)
	T.Tip(f, function() return (block(Mod.view.data) or NOTHING).tipTitle end, function() return (block(Mod.view.data) or NOTHING).tip end)
	return f
end

-- One quiet line with its picture before it: a record, a tip
local LINE_FIELDS = { "words", "tone" }
local function buildLine(parent, icon, tone)
	local f = CreateFrame("Frame", nil, parent)
	f.icon = T.Icon(f, icon, ROOM.icon, tone, "ARTWORK")
	f.words = words(f, "sub", "quiet")
	f.words:SetPoint("TOPLEFT", f, "TOPLEFT", ROOM.icon + ROOM.beside, 0)
	function f.Fit(self, width)
		local room = width - ROOM.icon - ROOM.beside
		local said = atDots(self.words, self.line or "", room)
		if said ~= self.words.wuberText then self.words:SetText(said) end
		local high = T.FitPart(self.words, room)
		T.PlaceOnce(self.icon, "LEFT", self, "TOPLEFT", 0, -math.ceil(T.TextHeight(self.words, 1) / 2))
		high = math.max(ROOM.icon, math.ceil(high))
		sized(self, width, high)
		return high
	end
	function f.Say(self, text)
		self.line = text
		setShown(self, text ~= nil)
		self.words:SetText(text or "")
	end
	function f.GetText(self) return self.line end
	return f
end
local function paintLine(f, d)
	f:Say(d and d.words)
	if d and T.Changed(f, d, LINE_FIELDS) then f.words:SetTextColor(T.RGB(d.tone or "quiet")) end
end

-- Segments: made with the first choices, as wide as the column
local function buildChoice(parent, act)
	local f = CreateFrame("Frame", nil, parent)
	function f.Fit(self, width)
		local high = T.FitPart(self.seg, width)
		sized(self, width, high)
		return high
	end
	function f.Paint(self, choices, value)
		setShown(self, choices ~= nil)
		if not choices then return end
		if not self.seg then
			self.seg = T.Segmented(self, choices, value, function(v) UI.Act(Mod, act, v) end, INNER, ROOM.segment, { pad = 8 }) -- (four periods stand side by side)
			self.seg:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
		end
		if self.seg.value ~= value then self.seg:SetValue(value) end
	end
	return f
end

-- The hero: gold per open hour, what it averages, and a thin bar: how much of the target it is
local HERO_FIELDS = { "figure", "tone", "unit", "line", "aim" }
local HERO_BAR = 168
local function buildHero(parent)
	local h = CreateFrame("Frame", nil, parent)
	local c = T.Column(h, { pad = 0, gap = "gap.small" })
	h.column = c
	h.figure = c:Add(words(c.body, "hero", "gold", "CENTER", "bold"))
	h.unit = c:Add(words(c.body, "body", "white", "CENTER", "medium"))
	h.bar = T.Bar(c.body, HERO_BAR, 4, "fare")
	h.barRow = c:Add(c:Row({ h.bar }, { align = "CENTER" }), { gap = "gap.big" })
	h.line = c:Add(words(c.body, "sub", "quiet", "CENTER", "regular"), { gap = "gap.usual" })
	return tip(h, function(d) return d.top end)
end
local function paintHero(h, d)
	if not T.Changed(h, d, HERO_FIELDS) then return end
	h.figure:SetText(d.figure)
	h.figure:SetTextColor(T.RGB(d.tone))
	say(h.unit, d.unit)
	setShown(h.bar, d.aim ~= nil)
	h.bar:SetValue(d.aim or 0, T.MayMove(h) ~= "off")
	say(h.line, d.line)
end

-- The period's numbers in three cells, and under them the records
local CELLS = { { "rides", "ride", "accent", "white" }, { "gold", "coin", "gold", "fare" }, { "open", "clock", "accent", "white" } }
local RECORDS = { { "rating", "star", "gold" }, { "bestShift", "trophy", "gold" }, { "bestHour", "clock", "accent" } }
-- Side by side, each as wide as its words ask and the room left over shared out. Too long for that: the gold on a line of its own below.
local function fitCell(at, wide)
	if at.wide ~= wide then
		at.wide = wide
		at:SetWidth(wide)
	end
	return T.FitPart(at, wide)
end
local function fitCells(box, width)
	local cells, needs, sum = box.cells, {}, 0
	for i, at in ipairs(cells) do
		needs[i] = math.ceil(T.FitWidth(at.words, at.words.wuberText or "")) + 1
		sum = sum + needs[i]
	end
	local free, high = width - sum - 2 * ROOM.beside, 0
	if free >= 0 then
		local x = 0
		for i, at in ipairs(cells) do
			local wide = needs[i] + free / 3
			T.PlaceOnce(at, "TOPLEFT", box, "TOPLEFT", x, 0)
			high, x = math.max(high, fitCell(at, wide)), x + wide + ROOM.beside
		end
	else
		local half = (width - ROOM.beside) / 2
		high = math.max(fitCell(cells[1], half), fitCell(cells[3], half)) + ROOM.beside
		T.PlaceOnce(cells[1], "TOPLEFT", box, "TOPLEFT", 0, 0)
		T.PlaceOnce(cells[3], "TOPLEFT", box, "TOPLEFT", half + ROOM.beside, 0)
		T.PlaceOnce(cells[2], "TOPLEFT", box, "TOPLEFT", 0, -high)
		high = high + fitCell(cells[2], width)
	end
	sized(box, width, high)
	return high
end
local function buildNumbers(parent)
	local f = card(parent, "gap.usual")
	local c, cells = f.column, {}
	f.cells, f.records = {}, {}
	local box = CreateFrame("Frame", nil, c.body)
	box.cells, box.Fit = cells, fitCells
	for i, cell in ipairs(CELLS) do
		local at = CreateFrame("Frame", nil, box)
		local col = T.Column(at, { pad = 0, gap = ROOM.under })
		local top = CreateFrame("Frame", nil, col.body)
		top:SetHeight(16)
		at.icon = T.Icon(top, cell[2], ROOM.icon, cell[3], "ARTWORK")
		at.icon:SetPoint("CENTER", top, "CENTER")
		col:Add(top)
		at.words = col:Add(words(col.body, "body", cell[4], "CENTER", "bold"))
		f.cells[cell[1]], cells[i] = at, at
	end
	f.grid = c:Add(box)
	f.hair = c:Add(CreateFrame("Frame", nil, c.body), { gap = "gap.big" })
	f.hair:SetHeight(5)
	f.hair.line = T.Line(f.hair, "hair")
	f.hair.line:SetPoint("TOPLEFT", f.hair, "TOPLEFT", 0, 0)
	f.hair.line:SetPoint("TOPRIGHT", f.hair, "TOPRIGHT", 0, 0)
	for _, r in ipairs(RECORDS) do f.records[r[1]] = c:Add(buildLine(c.body, r[2], r[3]), { gap = "gap.small" }) end
	f:EnableMouse(true)
	T.Tip(f, function()
		local d = Mod.view.data.top
		return d.rides and d.rides .. " · " .. d.gold .. " · " .. d.open
	end, function() return Mod.view.data.top.statsTip end)
	return f
end
local function paintNumbers(f, d)
	local any, sums = false, d.rides ~= nil -- (all time: the big number and its line say them)
	setShown(f.grid, sums)
	for _, cell in ipairs(CELLS) do f.cells[cell[1]].words:SetText(d[cell[1]] or "") end
	for _, r in ipairs(RECORDS) do
		f.records[r[1]]:Say(d[r[1]])
		any = any or d[r[1]] ~= nil
	end
	setShown(f.hair, any and sums)
	setShown(f, any or sums)
end

-- The key of the colours: "less" [four steps] "more"
local KEY = { square = 10, gap = 2 }
local function buildKey(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.less, f.more, f.steps = words(f, "caption", "quiet"), words(f, "caption", "quiet"), {}
	for i = 1, #T.RAMP do f.steps[i] = T.Icon(f, "rounded", KEY.square, "ramp" .. i, "ARTWORK") end
	-- (from the right: the last word ends where the chart ends)
	f.more:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	for i, t in ipairs(f.steps) do t:SetPoint("RIGHT", f.more, "LEFT", -ROOM.beside - (#f.steps - i) * (KEY.square + KEY.gap), 0) end
	f.less:SetPoint("RIGHT", f.steps[1], "LEFT", -ROOM.beside, 0)
	function f.Paint(self, d)
		setShown(self, d.less ~= nil)
		if not d.less then return end
		self.less:SetText(d.less)
		self.more:SetText(d.more)
	end
	local function wide(self)
		return math.ceil(T.FitWidth(self.less, self.less.wuberText or "")) + math.ceil(T.FitWidth(self.more, self.more.wuberText or ""))
			+ #self.steps * (KEY.square + KEY.gap) - KEY.gap + 2 * ROOM.beside
	end
	f.flowNeed = wide
	function f.Fit(self)
		local high = math.max(KEY.square, math.ceil(T.TextHeight(self.less, 1)))
		sized(self, wide(self), high)
		return high
	end
	return f
end

-- The chart: a bar for every hour of the day, as high as the gold an open hour took, against the dashed line of the target. An hour
-- with too little open time is hollow, one never open a flat line. A bar's column is under the mouse from top to bottom.
local CHART = { high = 96, bar = 9, never = 2, hollow = 6, full = 3, dash = 5, step = 9, over = 2, under = 5, corner = "circle" }
local HOURS = { 0, 6, 12, 18, 23 }
local function tintBar(b)
	if b.kind == "full" then
		b.fill:SetColorTexture(T.RGB(b.tone))
		b.cap:SetVertexColor(T.RGB(b.tone))
	else
		b.fill:SetColorTexture(T.RGB("white", 0.16))
	end
end
local function buildChart(parent)
	local f = card(parent, "gap.usual")
	local c = f.column
	f.title, f.span = c:Add(words(c.body, "body", "white", "LEFT", "bold")), c:Add(words(c.body, "sub", "quiet"), { gap = ROOM.under })
	tip(f, function(d) return d.chart and { tipTitle = d.chart.title, tip = d.chart.tip } end)
	local box = CreateFrame("Frame", nil, c.body)
	f.box, f.bars, f.dashes, f.hours = box, {}, {}, {}
	for h = 0, 23 do
		local b = CreateFrame("Frame", nil, box)
		b:SetHeight(CHART.high)
		b.fill = b:CreateTexture(nil, "ARTWORK")
		b.fill:SetWidth(CHART.bar)
		b.fill:SetPoint("BOTTOM", b, "BOTTOM", 0, 0)
		b.cap = T.Tex(b, CHART.corner, "ARTWORK")
		b.cap:SetTexCoord(0, 1, 0, 0.5)
		b.cap:SetPoint("BOTTOM", b.fill, "TOP", 0, 0)
		b:EnableMouse(true)
		T.Tip(b, function(self) return (Mod.BarTip(self.data)) end, function(self) return (select(2, Mod.BarTip(self.data))) end)
		f.bars[h] = b
	end
	f.over = CreateFrame("Frame", nil, box) -- (the line and its words lie over the bars)
	f.over:SetAllPoints(box)
	f.over:SetFrameLevel((N(box:GetFrameLevel()) or 0) + 3)
	f.target = words(f.over, "caption", "quiet", "LEFT", "medium")
	for _, h in ipairs(HOURS) do
		local l = words(box, "caption", "quiet", "CENTER", "regular")
		l:SetText(("%02d"):format(h))
		f.hours[h] = l
	end
	function box.Fit(self, width)
		if self.wide ~= width then
			self.wide = width
			local step = width / 24
			for h, b in pairs(f.bars) do
				b:SetWidth(step)
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", self, "TOPLEFT", h * step, -CHART.under)
			end
			for h, l in pairs(f.hours) do
				l:ClearAllPoints()
				l:SetPoint("TOP", self, "TOPLEFT", (h + 0.5) * step, -(2 * CHART.under + CHART.high))
			end
			local n = math.floor((width - CHART.dash) / CHART.step) + 1
			f.dashStep = (width - CHART.dash) / math.max(1, n - 1) -- (the last one ends where the bars end)
			for i = #f.dashes + 1, n do f.dashes[i] = T.Line(f.over, "white", 0.55, "OVERLAY") f.dashes[i]:SetSize(CHART.dash, 1) end
			for i, line in ipairs(f.dashes) do setShown(line, i <= n) end
			f.lineAt = nil
		end
		f.PlaceTarget()
		local high = 2 * CHART.under + CHART.high + math.ceil(T.TextHeight(f.hours[0], 1))
		sized(self, width, high)
		return high
	end
	-- the target's line, and its words over the end where no bar cuts them
	function f.PlaceTarget()
		local d = f.data
		if not (d and box.wide) then return end
		local y = CHART.under + CHART.high - math.floor(CHART.high * d.targetShare + 0.5)
		if f.lineAt ~= y then
			f.lineAt = y
			for i, line in ipairs(f.dashes) do
				line:ClearAllPoints()
				line:SetPoint("TOPLEFT", box, "TOPLEFT", (i - 1) * f.dashStep, -y)
			end
		end
		local side = d.targetSide == "left" and "LEFT" or "RIGHT"
		T.PlaceOnce(f.target, "BOTTOM" .. side, box, "TOP" .. side, 0, -(y - CHART.over))
	end
	T.OnTheme(f, function(self) for _, b in pairs(self.bars) do if b.kind then tintBar(b) end end end)
	f.key = buildKey(c.body)
	c:Add(box, { gap = "gap.big" })
	c:Add(c:Row({ f.key }, { align = "RIGHT" }))
	return f
end
local CHART_FIELDS = { "title", "span", "target", "targetShare", "targetSide" }
local function paintBar(b, d)
	b.data = d
	if b.kind == d.kind and b.share == d.share and b.tone == d.tone then return end
	b.kind, b.share, b.tone = d.kind, d.share, d.tone
	local least = d.kind == "full" and CHART.full or d.kind == "hollow" and CHART.hollow or CHART.never
	local high = d.kind == "never" and least or math.max(least, math.floor(CHART.high * d.share + 0.5))
	local cap = d.kind == "full" and math.min(high - 1, CHART.bar / 2) or 0
	setShown(b.fill, d.kind ~= "hollow")
	setShown(b.cap, cap > 0)
	if cap > 0 then b.cap:SetSize(CHART.bar, cap) end
	b.fill:SetHeight(high - cap)
	if d.kind == "hollow" and not b.ring then
		b.ring = CreateFrame("Frame", nil, b)
		b.ring:SetPoint("BOTTOM", b, "BOTTOM", 0, 0)
		T.Outline(b.ring, "quiet", 1)
	end
	if b.ring then
		setShown(b.ring, d.kind == "hollow")
		b.ring:SetSize(CHART.bar, high)
	end
	tintBar(b)
end
local function paintChart(f, d)
	setShown(f, d ~= nil)
	f.data = d
	if not d then return end
	for _, bar in ipairs(d.bars) do paintBar(f.bars[bar.id], bar) end
	f.key:Paint(d)
	if not T.Changed(f, d, CHART_FIELDS) then return end
	f.title:SetText(d.title)
	f.span:SetText(d.span)
	f.target:SetText(d.target)
	f.PlaceTarget()
end

-- The best hours: 7 x 24 squares, one for every hour of the week, the numbers of one of them, and the key. A tap picks a square.
-- hm.onPick(id, square): what a tap does (this page: an act; the console's side pane: D.BuildHeatmap's own, at the end of the file).
local MAP = { high = 14, gap = 2, day = 6, foot = 4, glide = 0.12, asked = 0.05, open = 0.14 }
local function tintSquare(b)
	local tone = b.tone
	if tone == "panel" then b.fill:SetVertexColor(T.RGB("white", MAP.asked))
	elseif tone == "raised" then b.fill:SetVertexColor(T.RGB("white", MAP.open))
	else b.fill:SetVertexColor(T.RGB(tone)) end
end
local function tintMap(hm) for _, b in ipairs(hm.cells) do if b.tone then tintSquare(b) end end end
local function pick(b)
	if b.map.has then b.map.onPick(b.id, b) end -- (nothing logged: nothing to tap)
end
-- the frame round the picked square glides to it
local function frameTo(hm, b, still)
	local sel = hm.sel
	if sel.at == b and not still then return end
	local from = sel.at
	sel.at = b
	T.GlideStop(sel)
	setShown(sel, b ~= nil)
	if not b then return end
	local x1, y1 = b.x - 1, b.y - 1
	local x0, y0 = from and sel.x or x1, from and sel.y or y1
	local function at(_, k)
		sel.x, sel.y = x0 + (x1 - x0) * k, y0 + (y1 - y0) * k
		sel:ClearAllPoints()
		sel:SetPoint("TOPLEFT", hm.board, "TOPLEFT", sel.x, -sel.y)
	end
	local moves = from and from ~= b and not still and T.MayMove(hm) ~= "off"
	T.Glide(sel, moves and MAP.glide or 0, at, function() at(nil, 1) end)
end
local function buildBoard(parent, hm)
	local f = CreateFrame("Frame", nil, parent)
	hm.cells, hm.byId, hm.days, hm.hours, hm.grid = {}, {}, {}, {}, {}
	for row = 1, 7 do
		hm.days[row] = words(f, "caption", "quiet", "LEFT", "regular")
		for h = 0, 23 do
			local b = CreateFrame("Button", nil, f)
			b:RegisterForClicks("LeftButtonUp")
			b.fill = T.Tex(b, "rounded", "ARTWORK")
			b.fill:SetAllPoints(b)
			b.row, b.hour, b.map, b.wuberNoTip = row, h, hm, true
			T.Press(b)
			safeScript(b, "OnClick", pick)
			hm.cells[#hm.cells + 1] = b
		end
	end
	for _, h in ipairs(HOURS) do
		hm.hours[h] = words(f, "caption", "quiet", "CENTER", "regular")
		hm.hours[h]:SetText(("%02d"):format(h))
	end
	hm.sel = CreateFrame("Frame", nil, f)
	hm.sel:SetFrameLevel((N(f:GetFrameLevel()) or 0) + 2)
	T.Outline(hm.sel, "white", 2)
	hm.sel:Hide()
	-- nothing logged yet: a note over the squares
	hm.empty = CreateFrame("Frame", nil, f)
	hm.empty:SetFrameLevel((N(f:GetFrameLevel()) or 0) + 3)
	T.Surface(hm.empty, "float")
	hm.empty.column = T.Column(hm.empty, { pad = "pad.card" })
	hm.empty.text = hm.empty.column:Add(words(hm.empty.column.body, "sub", "white", "CENTER", "regular"))
	function f.Fit(self, width)
		local left = 0
		for _, l in ipairs(hm.days) do left = math.max(left, math.ceil(T.FitWidth(l, l.wuberText or ""))) end
		local step = math.floor((width - left - MAP.day) / 24 * 2) / 2
		left = width - 24 * step + MAP.gap / 2
		local down = MAP.high + MAP.gap
		if self.wide ~= width or self.left ~= left then
			self.wide, self.left = width, left
			for _, b in ipairs(hm.cells) do
				b.x, b.y = left + b.hour * step, (b.row - 1) * down
				b:SetSize(step - MAP.gap / 2 - 0.5, MAP.high)
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", self, "TOPLEFT", b.x, -b.y)
			end
			hm.sel:SetSize(step - MAP.gap / 2 - 0.5 + 2, MAP.high + 2)
			for i, l in ipairs(hm.days) do T.PlaceOnce(l, "LEFT", self, "TOPLEFT", 0, -((i - 1) * down + MAP.high / 2)) end
			for h, l in pairs(hm.hours) do T.PlaceOnce(l, "TOP", self, "TOPLEFT", left + (h + 0.5) * step - 1, -(7 * down + MAP.foot)) end
			if hm.sel.at then frameTo(hm, hm.sel.at, true) end
		end
		if hm.empty:IsShown() then
			local wide = math.min(24 * step - 24, 220)
			sized(hm.empty, wide, T.FitPart(hm.empty, wide))
			T.PlaceOnce(hm.empty, "CENTER", self, "TOPLEFT", left + 12 * step, -(7 * down - MAP.gap) / 2)
		end
		local high = 7 * down + MAP.foot + math.ceil(T.TextHeight(hm.hours[0], 1))
		sized(self, width, high)
		return high
	end
	return f
end
local function buildMap(parent, w)
	local hm = card(parent, "gap.usual")
	local c = hm.column
	hm.wide = N(w) or INNER
	hm.title = c:Add(words(c.body, "body", "white", "LEFT", "bold"))
	hm.board = buildBoard(c.body, hm)
	c:Add(hm.board, { gap = "gap.big" })
	hm.said = c:Add(dotWords(c.body, "sub", "white", "LEFT", "medium"), { gap = "gap.big" })
	hm.info = hm.said.text
	hm.key = buildKey(c.body)
	c:Add(c:Row({ hm.key }, { align = "RIGHT" }))
	hm:EnableMouse(true)
	T.Tip(hm, function() return hm.data and hm.data.tipTitle end, function() return hm.data and hm.data.tip end)
	T.OnTheme(hm, tintMap)
	return hm
end
local MAP_FIELDS = { "title", "empty", "info", "infoTone", "less", "more" }
local function paintMap(hm, d)
	setShown(hm, d ~= nil)
	if not d then return end
	hm.data, hm.has = d, d.has
	local tinted = false
	for i, s in ipairs(d.cells) do
		local b = hm.cells[i]
		if b.id ~= s.id then
			b.id, b.wday = s.id, s.wday
			hm.byId[s.id] = b
			hm.grid[s.wday] = hm.grid[s.wday] or {}
			hm.grid[s.wday][s.hour] = s
		end
		if b.tone ~= s.tone then
			b.tone, tinted = s.tone, true
			tintSquare(b)
		end
		if s.outline and not b.edge then b.edge = T.Outline(b, "accent", 1) end
		if b.edge and b.edged ~= s.outline then
			b.edged = s.outline
			b.edge:SetShown(s.outline)
		end
	end
	-- (while the window fades in, the game keeps a square as strong as it was: once more when that is over)
	if tinted and T.Fades(hm) then T.AfterFade(hm, hm, tintMap) end
	hm.picked = d.picked and hm.byId[d.picked] or nil
	hm.key:Paint(d)
	if T.Changed(hm, d, MAP_FIELDS) then
		hm.title:SetText(d.title)
		for i, row in ipairs(d.rows) do hm.days[i]:SetText(row.day) end
		setShown(hm.empty, d.empty ~= nil)
		hm.empty.text:SetText(d.empty or "")
		hm.said:Say(d.info)
		hm.info:SetTextColor(T.RGB(d.infoTone == "muted" and "quiet" or d.infoTone))
	end
	if hm.picked and not hm.board.wide then hm.sel.at = hm.picked setShown(hm.sel, true) else frameTo(hm, hm.picked) end
end
-- This shift's split: who, what they did, and their gold
local SPLIT_FIELDS, THANKS_FIELDS = { "name", "words", "gold" }, { "words" }
local function buildShare(parent)
	local row = CreateFrame("Frame", nil, parent)
	row.name, row.words, row.gold = words(row, "sub", "white", "LEFT", "bold"), words(row, "caption", "quiet"), words(row, "body", "fare", "RIGHT", "bold")
	function row.Fit(self, width)
		local gold = self.gold.wuberText or ""
		local right = gold ~= "" and math.ceil(T.FitWidth(self.gold, gold)) or 0
		local room = width - right - (right > 0 and ROOM.beside or 0)
		local top = math.ceil(T.FitPart(self.name, room))
		local said = atDots(self.words, self.said or "", room)
		if said ~= self.words.wuberText then self.words:SetText(said) end
		local high = top + 1 + math.ceil(T.FitPart(self.words, room))
		T.PlaceOnce(self.name, "TOPLEFT", self, "TOPLEFT", 0, 0)
		T.PlaceOnce(self.words, "TOPLEFT", self, "TOPLEFT", 0, -(top + 1))
		T.PlaceOnce(self.gold, "RIGHT", self, "RIGHT", 0, 0)
		sized(self, width, high)
		return high
	end
	return row
end
local function buildSplit(parent)
	local f = card(parent, "gap.usual")
	local c = f.column
	f.title, f.sub = words(c.body, "body", "white", "LEFT", "bold"), words(c.body, "sub", "quiet", "RIGHT")
	c:Add(c:Row({ f.title, f.sub }, { fill = f.title }))
	f.list = c:Add(T.List(c.body, { scroll = false, gap = "gap.usual", fields = SPLIT_FIELDS, build = buildShare, paint = function(row, it)
		row.name:SetText(it.name)
		row.said = it.words
		row.words:SetText(it.words)
		row.gold:SetText(it.gold or "")
	end }), { gap = "gap.big" })
	return tip(f, function(d) return d.split end)
end
local function paintSplit(f, d)
	setShown(f, d ~= nil)
	if not d then return end
	f.title:SetText(d.title)
	f.sub:SetText(d.sub)
	f.list:Set(d.rows)
end

local function buildThanks(parent)
	local f = card(parent, "gap.usual")
	local c = f.column
	f.title = c:Add(words(c.body, "body", "white", "LEFT", "bold"))
	f.list = c:Add(T.List(c.body, { scroll = false, gap = "gap.small", fields = THANKS_FIELDS,
		build = function(host) return buildLine(host, "heart", "magenta") end,
		paint = function(row, it) row:Say(it.words) end }))
	return f
end
local function paintThanks(f, d)
	setShown(f, d ~= nil)
	if not d then return end
	f.title:SetText(d.title)
	f.list:Set(d.rows)
end

-- The target: the slider moves the chart's dashed line
local function buildTarget(parent)
	local f = card(parent)
	local c = f.column
	f.title, f.sub = c:Add(words(c.body, "body", "white", "LEFT", "bold")), c:Add(words(c.body, "sub", "quiet"), { gap = ROOM.under })
	return tip(f, function(d) return d.target and { tipTitle = d.target.title, tip = d.target.tip } end)
end
local function paintTarget(f, d)
	setShown(f, d ~= nil)
	if not d then return end
	f.title:SetText(d.title)
	f.sub:SetText(d.sub)
	local s = f.slider
	if not s then
		s = T.Slider(f.column.body, INNER - 2 * T.Look("pad.card"), { min = d.min, max = d.max, step = d.step, value = d.value, format = Mod.TargetWords,
			onChange = function(v) UI.Act(Mod, "target", v) end })
		f.slider, Mod.view.target = s, s
		tip(s, function(now) return now.target and { tipTitle = now.target.title, tip = now.target.tip } end)
		f.column:Add(s.holder, { gap = "gap.usual" })
	end
	-- (while it is dragged, or not saved yet, the hand has it)
	if not s.pending and s.value ~= d.value then s:Set(d.value) end
end

-- Tonight's goal. "Remove" comes and goes at the left of 'Set goal', which never moves.
local function buildGoal(parent)
	local f = card(parent)
	local c = f.column
	f.title, f.desc = c:Add(words(c.body, "body", "white", "LEFT", "bold")), words(c.body, "sub", "quiet")
	f.clear, f.btn = T.Pill(c.body, "", "dark", 80, 30), T.Pill(c.body, "", "dark", 92, 30)
	c:Add(c:Row({ f.desc, f.clear, f.btn }, { fill = f.desc }), { gap = ROOM.under })
	return f
end
local function paintGoal(f, d)
	setShown(f, d ~= nil)
	if not d then return end
	f.title:SetText(d.title)
	f.desc:SetText(d.words)
	f.clear:Offer(d.clear, Mod)
	f.btn:Offer(d.set, Mod)
end

-- What stands where. Narrow: one column. Wide: the numbers stay left, the patterns and the crew go right.
local function arrange(v, how)
	if v.how == how then return end
	v.how = how
	local c, side = v.column, v.side
	c:Clear()
	if side then side:Clear() end
	local part, right = { gap = ROOM.part }, how == "wide" and side or c
	c:Add(v.period)
	c:Add(v.people, { gap = "gap.usual" })
	c:Add(v.hero, { gap = ROOM.section })
	c:Add(v.numbers, { gap = ROOM.section })
	if how == "simple" then c:Add(v.goalRow, part) end
	c:Add(v.chart, part)
	if right == c then c:Add(v.heat, part) else right:Add(v.heat) end
	right:Add(v.cut, part)
	right:Add(v.thanks, part)
	c:Add(v.targetRow, part)
	if how ~= "simple" then right:Add(v.goalRow, part) end
	c:Add(v.resetRow, part)
end

local function paint(v)
	Mod.Follow(v.range, v.scope, v.heat.picked and v.heat.picked.id, v.was)
	local d = Mod.Data(Mod.page, v.data)
	v.data = d
	arrange(v, not d.advanced and "simple" or v.wide and v.side and "wide" or "narrow")
	v.period:Paint(d.ranges, d.range)
	v.people:Paint(d.scopes, d.scope)
	v.seg, v.who = v.period.seg, v.people.seg
	paintHero(v.hero, d.top)
	paintNumbers(v.numbers, d.top)
	paintChart(v.chart, d.chart)
	paintMap(v.heat, d.heat)
	paintLine(v.top, d.best)
	paintLine(v.try, d.try)
	paintSplit(v.cut, d.split)
	paintThanks(v.thanks, d.thanks)
	paintTarget(v.targetRow, d.target)
	paintGoal(v.goalRow, d.goal)
	v.reset:Offer(d.reset, Mod)
	v.range, v.scope = Mod.page.range, Mod.page.scope
	v.was.range, v.was.scope, v.was.picked = v.range, v.scope, d.heat and d.heat.picked or nil
	v.column:Layout()
	if v.how == "wide" then v.side:Layout() end
end

local function open(parent)
	local v = UI.Page(parent, { title = W.L["Earnings"], tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
	Mod.view, st.screens.earnings = v, v
	v.range, v.scope, v.was = Mod.page.range, Mod.page.scope, { range = Mod.page.range, scope = Mod.page.scope, picked = Mod.page.picked }
	local c = v.column
	c.cue, v.scroll = true, c.scroll
	c.scroll.edgeFade.lift = ROOM.lift
	v.period, v.people = buildChoice(c.body, "range"), buildChoice(c.body, "scope")
	v.hero, v.numbers, v.chart = buildHero(c.body), buildNumbers(c.body), buildChart(c.body)
	v.heat = buildMap(c.body)
	v.heat.onPick = function(id) UI.Act(Mod, "pick", id) end
	-- the two tips stand in the map's card, under it
	local hc = v.heat.column
	v.top, v.try = hc:Add(buildLine(hc.body, "trophy", "gold")), hc:Add(buildLine(hc.body, "bell", "accent"))
	tip(v.top, function(d) return d.best end)
	tip(v.try, function(d) return d.try end)
	v.cut, v.thanks, v.targetRow, v.goalRow = buildSplit(c.body), buildThanks(c.body), buildTarget(c.body), buildGoal(c.body)
	v.reset = T.Pill(c.body, "", "ghost", 120, 30)
	v.resetRow = c:Row({ v.reset }, { align = "CENTER" })
	v.per, v.perSub = v.hero.figure, v.hero.line
	v.rating, v.bestShift, v.bestHour = v.numbers.records.rating, v.numbers.records.bestShift, v.numbers.records.bestHour
	v.update = function() paint(v) end
	if Mod.holder then Mod.BuildSide(Mod.holder) end
	return v
end

-- the side pane's column, made when both the page and the unfolded window are there
function Mod.BuildSide(holder)
	Mod.holder = holder
	local v = Mod.view
	if not v or v.side then return end
	v.side = T.Column(CreateFrame("Frame", nil, holder), { scroll = true, pad = "pad.page" })
	v.side:GetParent():SetAllPoints(holder)
	v.side.cue = true
	v.side.scroll.edgeFade.lift = ROOM.lift
end
Mod.BuildMap, Mod.PaintMap = buildMap, paintMap
-- [end]

D.screens.earnings = open

-- The map on another page (the console's side pane), w wide. It keeps its own tapped square, and a tap that makes it taller tells its
-- page: hm.onResize(hm), else the console draws itself again.
function D.BuildHeatmap(parent, w)
	local hm = Mod.BuildMap(parent, w)
	function hm.onPick(_, b)
		hm.picked = b
		local was = N(hm:GetHeight()) or 0
		D.PaintHeatmap(hm, hm.span, hm.scope)
		if hm.wuberIn then hm:Fit(tonumber(hm:GetWidth()) or hm.wide) end -- (in a page's column: what the hour says may take two lines now)
		if math.abs((N(hm:GetHeight()) or 0) - was) < 0.5 then return end
		if hm.onResize then hm.onResize(hm) else D.Refresh(true) end
	end
	return hm
end
-- the last `days` days on it -> true when there is something to show
function D.PaintHeatmap(hm, days, scope)
	hm.span, hm.scope = days, scope
	Mod.PaintMap(hm, Mod.HeatData(days, scope, hm.picked and hm.picked.id, hm.data))
	if not hm.wuberIn then hm:Fit(hm.wide) end
	return hm.has
end

D.FOLD.earnings = {
	build = function(holder) Mod.BuildSide(holder) end,
	layout = function(unfolded)
		D.wide.earnings = unfolded == true
		local v = Mod.view
		if not v then return end
		v.wide = D.wide.earnings
		call(v.update)
	end,
}

-- new numbers: drawn again with the next frame, once, and only while somebody looks
local function changed()
	local v = Mod.view
	if v and v.frame:IsVisible() then D.Refresh(true) end
end
for _, ev in ipairs({ "DRIVE_PAID", "DRIVE_LOG", "DRIVE_EARNINGS_RESET" }) do W.Listen(ev, changed) end
W.Listen("SETTINGS", function(key)
	if key == nil or key == "advanced" or key == "drive.target" or key == "drive.goal" then changed() end
end)
