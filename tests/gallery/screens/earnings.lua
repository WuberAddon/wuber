-- Driver: Earnings (UI/Driver/Earnings.lua), one state for each thing it can say, on a made-up log.
-- g.data: rides, copper, open, asks, tips (the period's sums), busy (gold by hour and the squares of the week), records, rating, crew (names),
-- split (rows), member (in somebody else's crew), thanks, goal, target, try, simple, range, scope
local HOUR = 60
-- a driver's usual week: evenings are good, mornings thin, one hour with riders and nobody open
local function gold(wday, hour)
	local evening = hour >= 17 and hour <= 22 and (hour == 20 and 1 or 0.72 - 0.09 * math.abs(hour - 20)) or hour >= 10 and hour <= 13 and 0.24 or 0
	return evening * ((wday == 0 or wday == 6) and 1 or wday == 3 and 0.75 or 0.5)
end
local function squares()
	local out = {}
	for wday = 0, 6 do
		for hour = 0, 23 do
			local k = gold(wday, hour)
			local e = { wday = wday, hour = hour, copper = math.floor(k * 180000), rides = math.ceil(k * 6), open = k > 0 and 60 or 0, asks = k > 0 and 2 or 0 }
			if hour == 15 and wday % 2 == 1 then e.asks = 3 elseif hour == 14 and wday > 3 then e.open = 40 end
			out[#out + 1] = e
		end
	end
	return out
end
local function hours(busy)
	local out = {}
	for h = 0, 23 do out[h] = { copper = 0, rides = 0, open = 0, asks = 0 } end
	if not busy then return out end
	for h = 10, 23 do
		local k = gold(6, h)
		out[h] = { copper = math.floor(k * 150000 * busy), rides = math.ceil(k * 6), open = 60, asks = 1 }
	end
	out[9], out[23] = { copper = 4000, rides = 1, open = 12, asks = 0 }, { copper = 9000, rides = 1, open = 22, asks = 2 }
	return out
end

local function data(g)
	local W, DR, d = g.W, g.W.Drive, g.data or {}
	local now = g.env.time()
	W.SetAdvanced(d.simple ~= true)
	DR.LogTotals = function() return { rides = d.rides or 0, copper = d.copper or 0, open = d.open or 0, asks = d.asks or 0, tips = d.tips or 0, match = 4, wreq = 6, wdec = 1, rivals = 5 } end
	DR.Hours = function() return hours(d.busy) end
	DR.Heatmap = function() return d.few or d.busy and squares() or {} end
	DR.EarningsRecords = function() return d.records or {} end
	DR.RatingSummary = function() if d.rating then return d.rating, 31 end end
	DR.TryHours = function() return d.try and { d.try } or {} end
	for _, x in ipairs(d.split or {}) do if x.key == "ME" then x.key = W.myKey end end
	DR.Cut = function() return d.split or {}, "clicks" end
	DR.RecentThanks = function() return d.thanks or {} end
	DR.IsCaptain = function() return d.member ~= true end
	if d.crew or d.member then DR.Crew = function() return { { name = W.Me(), key = W.myKey, me = true, app = true, here = true, role = "lock" }, { name = "Bea Jones", key = "bea jones", app = true, here = true, role = "lock" } } end end
	if d.target then DR.SetOpt("target", d.target) end
	W.Driver.SetGoalCopper(d.goal or 0)
	W.Mod("UI.Driver.Earnings").page.range = d.range or "today"
	W.Mod("UI.Driver.Earnings").page.scope = d.scope or "me"
end

local function view(g) return g.W.Driver.ui.subs.earnings end
-- scrolls to a part, to the nearest place where the edge of the page goes through no word
local function cut(region, top, bottom)
	for _, r in ipairs({ region:GetRegions() }) do
		if r:GetObjectType() == "FontString" and r:IsVisible() and (r:GetText() or "") ~= "" and r:GetTop() then
			local t, b = r:GetTop(), r:GetTop() - r:GetStringHeight()
			if (t > top and b < top) or (t > bottom and b < bottom) then return true end
		end
	end
	for _, c in ipairs({ region:GetChildren() }) do if c:IsVisible() and cut(c, top, bottom) then return true end end
	return false
end
local function to(...)
	local names = { ... }
	return function(g)
		local v = view(g)
		for _, c in ipairs({ v.column, v.wide and v.side or nil }) do
			local s, part = c.scroll, nil
			for _, name in ipairs(names) do
				if not part and v[name] and v[name]:IsVisible() and v[name].wuberIn == c then part = v[name] end
			end
			if part then
				c:Reveal(part)
				g.wait(1)
			elseif names[1] == "end" then
				s:ScrollTo(s.max, true)
			end
			local from = s.target or s.offset or 0
			for i = 0, 60 do
				local done = false
				for _, y in ipairs({ from + 3 * i, from - 3 * i }) do
					if y >= 0 and y <= s.max and not done then
						s:ScrollTo(y, true)
						done = not cut(s.content, s:GetTop(), s:GetBottom())
					end
				end
				if done then break end
			end
		end
		g.wait(1)
	end
end
local function tap(id, ...)
	local go = to(...)
	return function(g)
		go(g) -- (the square has to be on the page to be tapped)
		g.click(view(g).heat.byId[id])
		g.wait(1)
		go(g)
	end
end

-- the mouse stands on something (what(view) -> the region), scrolled to its card
local function over(card, what)
	local go = to(card)
	return function(g)
		go(g)
		g.c:hoverOn(what(view(g)))
		g.wait(1)
	end
end

local WEEK = { range = "week", rides = 38, copper = 1184550, open = 14 * HOUR + 30, asks = 61, tips = 21500, busy = 1, rating = 4.9,
	records = { copper = 8421375, rides = 412, bestCopper = 412050, bestAt = 1764700000 } }
local function week(more)
	local out = {}
	for k, v in pairs(WEEK) do out[k] = v end
	for k, v in pairs(more or {}) do out[k] = v end
	return out
end
local SPLIT = { { name = "Mia Runner", key = "mia runner", casts = 7, clicks = 2, share = 182050 }, { name = "Bea Jones", key = "bea jones", casts = 0, clicks = 9, share = 74300 } }
local LONG = { SPLIT[1], SPLIT[2], { name = "Wilhelmina Featherstonehaugh", key = "w f", casts = 114, clicks = 128, share = 12345678 }, { name = "Cal Brown", key = "cal brown", casts = 0, clicks = 0, share = 0 },
	{ name = "Hal Birch", key = "hal birch", casts = 1, clicks = 1, share = 99 }, { name = "Nia Walker", key = "nia walker", casts = 3, clicks = 4, share = 65000 } }
local THANKS = { { name = "Dan Pike", text = "Thank you!", at = 3 }, { name = "Eve Moss", text = "Best driver on the server, see you tomorrow evening", at = 2 }, { name = "Gus", text = "Cheers", at = 1 } }
local HEAD = { "Earnings", "Today", "7 days", "30 days" }
local function with(...)
	local out = { unpack(HEAD) }
	for _, s in ipairs({ ... }) do out[#out + 1] = s end
	return out
end
local NARROW, WIDE = { "folded" }, { "unfolded" }

return {
	id = "earnings",
	title = "Earnings",
	side = "driver",
	class = "WARLOCK",
	files = { "UI/Driver/Earnings.lua" },
	parent = "window",
	words = { folded = 110, unfolded = 170 },
	data = data,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("earnings")
	end,
	frame = function(g) return view(g).frame end,
	states = {
		{ id = "empty", title = "a new driver, nothing logged", shows = with("0g", "Open for a while to see what you make an hour.") },
		{ id = "empty_map", title = "nothing logged: the chart and the squares", after = to("heat"), views = NARROW, shows = { "Earnings", "Open for a few hours and your best times light up here." } },
		{ id = "today", title = "today, under the target", data = { rides = 5, copper = 145050, open = 125, asks = 7, busy = 0.5, rating = 4.7 }, shows = with("7g", "an hour open") },
		{ id = "week", title = "seven days, over the target, with records", data = week({ target = 80000 }), shows = with("an hour open") },
		{ id = "crew", title = "the crew's numbers", data = week({ crew = true, scope = "crew", split = SPLIT }), shows = with("Me", "Crew") },
		{ id = "chart", title = "the chart", data = week(), after = to("chart"), views = NARROW, shows = { "Earnings", "Gold an hour, by time of day" } },
		{ id = "chart_low", title = "a target far over every bar", data = week({ target = 500000 }), after = to("chart"), views = NARROW, shows = { "Earnings", "Gold an hour, by time of day" } },
		{ id = "month", title = "thirty days", data = week({ range = "month", try = { wday = 3, hour = 15 } }), after = to("heat"), shows = { "Earnings" } },
		{ id = "all", title = "all time", data = week({ range = "all", thanks = THANKS }), shows = { "Earnings", "All time" } },
		{ id = "all_new", title = "all time, nothing logged", data = { range = "all", simple = true }, views = NARROW, shows = { "Earnings", "0g", "All time" } },
		{ id = "tapped", title = "a square tapped", data = week({ try = { wday = 3, hour = 15 } }), after = tap(6 * 24 + 19, "heat"), shows = { "Earnings" } },
		{ id = "tapped_empty", title = "a square with nothing in it, tapped", data = week(), after = tap(24, "heat"), views = NARROW, shows = { "Earnings", { "nothing yet", part = true } } },
		{ id = "bar_closed", title = "the mouse on an hour that was never open", data = week(), after = over("chart", function(v) return v.chart.bars[3] end), views = NARROW,
			shows = { "Earnings", { "never open at this hour", part = true, anywhere = true } } },
		{ id = "bar_short", title = "the mouse on an hour open too short", data = week(), after = over("chart", function(v) return v.chart.bars[9] end), views = NARROW, shows = { "Earnings" } },
		{ id = "tip_map", title = "the mouse on the squares' title", data = week(), after = over("heat", function(v) return v.heat.title end), views = NARROW, shows = { "Earnings", { "Peak hours", anywhere = true } } },
		{ id = "tip_top", title = "the mouse on the best window", data = week(), after = over("heat", function(v) return v.top end), views = NARROW, shows = { "Earnings", { "Top window", anywhere = true } } },
		{ id = "tip_try", title = "the mouse on an hour to try", data = week({ try = { wday = 3, hour = 15 } }), after = over("heat", function(v) return v.try end), views = NARROW, shows = { "Earnings", { "Try this hour", anywhere = true } } },
		{ id = "tips", title = "too little open time for a best window", data = { rides = 1, copper = 9000, open = 25, asks = 2, few = { { wday = 2, hour = 19, copper = 9000, rides = 1, open = 25, asks = 2 }, { wday = 4, hour = 9, copper = 0, rides = 0, open = 0, asks = 3 } },
			try = { wday = 4, hour = 9 } }, after = to("heat"), shows = { "Earnings", { "Open a few hours to find your best ones", anywhere = true } } },
		{ id = "split", title = "the split and thank-yous", data = week({ crew = true, split = SPLIT, thanks = THANKS }), after = to("cut"), shows = { "Earnings", { "Fair split, this shift", anywhere = true } } },
		{ id = "split_long", title = "many in the split, a long name", data = week({ crew = true, split = LONG, thanks = THANKS }), after = function(g)
			to("cut")(g)
			local v = view(g)
			if v.wide then -- (the last squares would lie under the minimap's button; a taller font has none on the page then)
				local s = v.side.scroll
				local before = s.target or s.offset or 0
				s:ScrollTo(s.max, true)
				g.wait(1)
				if (v.cut.title:GetTop() or 0) > (s:GetTop() or 0) then s:ScrollTo(before, true) end
			end
			g.wait(1)
		end, shows = { "Earnings", { "Fair split, this shift", anywhere = true } } },
		{ id = "thanks", title = "thank-yous", data = week({ thanks = THANKS }), after = to("thanks"), shows = { "Earnings", { "Thank-yous", anywhere = true } } },
		{ id = "end", title = "the target, the goal and the reset", data = week({ goal = 100000 }), after = to("end"), shows = { "Earnings", "My target per hour", { "Tonight's goal", anywhere = true }, { "Set goal", anywhere = true }, { "Remove", anywhere = true }, "Reset stats" } },
		{ id = "sure", title = "reset asks once more", data = week(), after = function(g)
			to("end")(g)
			-- (the question stands four seconds; the looks one after another take longer)
			local after = g.W.After
			g.W.After = function(secs, ...) if secs ~= 4 then return after(secs, ...) end end
			g.click(view(g).reset)
			g.W.After = after
			g.wait(1)
		end, shows = { "Earnings", "Click again to reset", { "Set goal", anywhere = true } } },
		{ id = "member", title = "in somebody else's crew: no goal to set", data = week({ member = true, split = SPLIT }), after = to("end"), shows = { "Earnings", "Reset stats" } },
		{ id = "simple", title = "Simple", data = week({ simple = true, goal = 50000, thanks = THANKS }), views = NARROW, shows = with("Tonight's goal") },
		{ id = "simple_member", title = "Simple, a clicker's own share", data = week({ simple = true, member = true, split = { { name = "Me", key = "ME", casts = 0, clicks = 9, share = 74300 } } }), views = NARROW, shows = with("Fair split, this shift") },
		{ id = "simple_empty", title = "Simple, nothing logged", data = { simple = true }, views = NARROW, shows = with("Open for a while to see what you make an hour.", "Tonight's goal") },
	},
	allow = {
		{ kind = "covered", state = "split_long", locale = "zhCN", key = "^Earnings%.lua:%d+ Button covered by WuberMinimapButton", reason = "the largest window reaches the minimap: one square of the week lies under the minimap's button at this place of the page, which scrolls" },
	},
}
