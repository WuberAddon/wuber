-- Version 3, the Earnings page as a driver sees and uses it: every word of the data stands on it in every state, its bars and squares are
-- the data's, every click is a click on the drawn control. How it looks: tests/gallery/screens/earnings.lua. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function driver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = o.locale, languageOn = o.locale and true or nil })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.db.coach, W.db.sizeAsked = true, true
	W.db.advanced = o.simple ~= true
	if o.wide then
		a.wide = true -- (the test helpers give a window room to unfold only when asked)
		H.state[a.env.UIParent].w = 1920
		a:fire("DISPLAY_SIZE_CHANGED")
	end
	if o.crew then
		DR.Crew = function() return { { name = T.ANITA, key = W.myKey, me = true }, { name = "Vex Shade", key = "vex shade" } } end
		DR.Cut = function() return { { name = "Vex Shade", key = "vex shade", casts = 1, clicks = 9, share = 15400 }, { name = T.ANITA, key = W.myKey, casts = 7, clicks = 0, share = 18207 } } end
	end
	if o.log then
		local t, l = a.env.time(), DR.Log()
		for i = 1, 40 do
			local at = t - i * i * 1500 -- today to 28 days ago
			l.rides[i] = ("%d,%d,Rider,Undercity,t,%d"):format(at, 9000 + i * 703, 8000)
			if i % 3 ~= 0 then l.open[a.env.date("%Y%m%d%H", at)] = 10 + (i * 13) % 50 end
			if i % 4 == 0 then l.team[#l.team + 1] = ("%d,%d,Other,Undercity,vex shade,vex shade"):format(at + 60, 20000) end
		end
		for i = 1, 25 do l.asks[i] = ("%d,%s,x"):format(t - (26 - i) * 50000, i % 2 == 0 and "match" or "other") end
		for i = 1, 4 do DR.LogRating("r" .. i, "R" .. i, 5) end
		DR.LogThankYou("Dan", "thanks")
		DR.TryHours = function() return { { wday = 3, hour = 15 } } end
	end
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	return w, a, W, DR, W.Mod("UI.Driver.Earnings"), W.Driver.ui.subs.earnings
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function go(w, W, v, range, scope)
	v.range, v.scope = range, scope or "me"
	W.Driver.RefreshNow()
	w:advance(0.5)
end

-- not words of the page: tooltips, keys, names of colours and acts, and what is drawn as a bar or a square
local HIDDEN = { id = true, tip = true, tipTitle = true, statsTip = true, tone = true, infoTone = true, act = true, sure = true, range = true, scope = true, value = true,
	bars = true, cells = true, targetSide = true, widest = true }
local function words(t, out, at)
	for k, x in pairs(t) do
		if not HIDDEN[k] then
			if type(x) == "table" then words(x, out, at .. "." .. tostring(k)) elseif type(x) == "string" then out[#out + 1] = { x, at .. "." .. tostring(k) } end
		end
	end
	return out
end
-- every word of d on the page, shown or scrolled away
local function compare(v, d, state, least)
	local seen, n = {}, 0
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do if r:GetObjectType() == "FontString" and r:IsVisible() then seen[((r:GetText() or ""):gsub("\n", " · "))] = true end end -- (a line of several parts may break at a dot)
		for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
	end
	walk(v.frame)
	if v.how == "wide" then walk(v.side) end
	for _, s in ipairs(words(d, {}, "data")) do
		n = n + 1
		ok(seen[s[1]], state .. ": the page does not say " .. s[2] .. ": " .. s[1])
	end
	ok(n >= least, state .. ": only " .. n .. " words were compared")
end

test("v3 earnings page: a real log: every word, bar and square of the data is drawn (every period, me and crew, Advanced and Simple)", function()
	local w, a, W, DR, M, v = driver({ log = true, crew = true })
	W.Driver.SetGoalCopper(50000)
	local th, seen = W.Theme, 0
	for _, advanced in ipairs({ true, false }) do
		for _, scope in ipairs({ "me", "crew" }) do
			for _, range in ipairs({ "today", "week", "month", "all" }) do
				local all = range == "all"
				local when = (advanced and "Advanced " or "Simple ") .. scope .. " " .. range
				W.db.advanced = advanced
				go(w, W, v, range, scope)
				local d = v.data
				eq(d.range .. d.scope, range .. scope, when .. ": what was chosen")
				compare(v, d, when, all and 10 or advanced and 40 or 15)
				eq(v.chart:IsShown(), advanced and not all, when .. ": the chart")
				eq(v.heat:IsShown(), advanced and not all, when .. ": the map")
				eq(v.targetRow:IsShown(), advanced and not all, when .. ": the target")
				eq(v.numbers.grid:IsShown(), not all, when .. ": rides, gold and open time")
				if advanced and not all then
					seen = seen + 1
					for _, b in ipairs(d.chart.bars) do
						local bar = v.chart.bars[b.id]
						local high = bar.fill:GetHeight() + (bar.cap:IsShown() and bar.cap:GetHeight() or 0)
						if b.kind == "full" then
							eq(math.floor(high + 0.5), math.max(3, math.floor(96 * b.share + 0.5)), when .. ": bar " .. b.id)
							local r, g, bl = th.RGB(b.tone)
							local c = H.state[bar.fill].color -- (a plain fill carries its own colour: a vertex colour over a white one is not enough)
							local x, y, z = c[1], c[2], c[3]
							ok(math.abs(x - r) + math.abs(y - g) + math.abs(z - bl) < 0.001, when .. ": the colour of bar " .. b.id)
						else
							eq(bar.ring ~= nil and bar.ring:IsShown() or false, b.kind == "hollow", when .. ": bar " .. b.id .. " is hollow or flat")
						end
						local title, text = M.BarTip(b)
						eq(bar.wuberTip.title(bar) .. bar.wuberTip.text(bar), title .. text, when .. ": the tip of bar " .. b.id)
					end
					for _, s in ipairs(d.heat.cells) do
						local b = v.heat.byId[s.id]
						eq(b.wday * 24 + b.hour, s.id, "a square stands for its own hour")
						if s.tone:find("^ramp") then
							local r, g, bl = th.RGB(s.tone)
							local x, y, z = b.fill:GetVertexColor()
							ok(math.abs(x - r) + math.abs(y - g) + math.abs(z - bl) < 0.001, when .. ": square " .. s.id .. " is " .. s.tone)
						end
						eq(b.edge ~= nil and b.edged or false, s.outline, when .. ": square " .. s.id .. " outlined")
					end
				end
			end
		end
	end
	eq(seen, 6, "all six Advanced states were compared")
	done(w)
end)

test("v3 earnings page: nothing logged: the note over the squares, no key, no numbers, nothing to tap", function()
	local w, a, W, _, M, v = driver()
	compare(v, v.data, "empty", 15)
	ok(v.heat.empty:IsShown(), "the note")
	ok(not v.heat.key:IsShown() and not v.chart.key:IsShown() and not v.heat.info:IsShown(), "no key and no numbers")
	ok(not v.hero.unit:IsShown() and not v.hero.bar:IsShown(), "no rate: no unit and no bar")
	v.column:Reveal(v.heat) w:advance(1)
	a:clickOn(v.heat.cells[1]) w:advance(1)
	eq(M.page.picked, nil, "a tap picks nothing")
	ok(not v.heat.sel:IsShown(), "no frame")
	done(w)
end)

test("v3 earnings page: the clicks: period, Me and Crew, a square, the goal and Remove, reset asks twice", function()
	local w, a, W, DR, M, v = driver({ log = true, crew = true })
	a:clickOn(v.seg.buttons[2]) w:advance(1)
	eq(M.page.range .. v.range .. v.data.range .. v.seg.value, "weekweekweekweek", "7 days, everywhere")
	a:clickOn(v.who.buttons[2]) w:advance(1)
	eq(M.page.scope .. v.data.scope .. v.who.value, "crewcrewcrew", "the crew's")
	v.column:Reveal(v.heat) w:advance(1)
	local b = v.heat.byId[3 * 24 + 15]
	a:clickOn(b) w:advance(1)
	eq(M.page.picked, 3 * 24 + 15, "the square under the mouse")
	eq(v.heat.picked, b)
	ok(v.heat.sel:IsShown() and math.abs(v.heat.sel.x - (b.x - 1)) < 0.01 and math.abs(v.heat.sel.y - (b.y - 1)) < 0.01, "its frame stands round it")
	eq(v.heat.info:GetText(), v.data.heat.info, "and its numbers are read")
	local seg = H.rect(v.goalRow.btn)
	v.column:Reveal(v.goalRow) w:advance(1)
	seg = H.rect(v.goalRow.btn)
	ok(not v.goalRow.clear:IsShown(), "no goal: nothing to remove")
	a:clickOn(v.goalRow.btn) w:advance(1)
	ok(W.Driver.GoalCopper() > 0, "a goal")
	eq(v.goalRow.desc:GetText(), v.data.goal.words)
	ok(v.goalRow.clear:IsShown(), "Remove is there")
	local now = H.rect(v.goalRow.btn)
	ok(math.abs(seg.l - now.l) < 0.5 and math.abs(seg.b - now.b) < 0.5 and math.abs(seg.w - now.w) < 0.5, "Set goal stays under the mouse")
	a:clickOn(v.goalRow.clear) w:advance(1)
	eq(W.Driver.GoalCopper(), 0, "removed")
	local resets, real = 0, DR.ResetStats
	DR.ResetStats = function(...) resets = resets + 1 return real(...) end
	v.column:Reveal(v.reset) w:advance(1)
	a:clickOn(v.reset) w:advance(0.5)
	eq(resets, 0, "the first click asks")
	eq(v.reset.label:GetText(), "Click again to reset")
	w:advance(5)
	eq(v.reset.label:GetText(), "Reset stats", "and forgets it")
	a:clickOn(v.reset) w:advance(1) a:clickOn(v.reset) w:advance(1)
	eq(resets, 1, "the second one resets")
	a:clickOn(v.reset) w:advance(2.8)
	eq(v.reset.label:GetText(), "Click again to reset", "asked again: the first question's four seconds do not end it")
	w:advance(2)
	eq(v.reset.label:GetText(), "Reset stats", "its own do")
	eq(resets, 1)
	a:clickOn(v.back) w:advance(1)
	eq(W.Driver.CurrentScreen(), "console", "back to the console")
	done(w)
end)

test("v3 earnings page: the slider sets the target, the line on the chart follows, and a redraw under the hand leaves it alone", function()
	local w, a, W, DR, M, v = driver({ log = true })
	local s = v.target
	s:SetValue(10000) w:advance(1)
	local y = v.chart.lineAt
	s:SetValue(300000)
	ok(s.pending, "not saved yet")
	W.Driver.RefreshNow()
	eq(s.value, 300000, "a redraw in between does not take it back")
	w:advance(1)
	eq(v.data.target.value, 300000, "saved")
	eq(v.chart.target:GetText(), "target 30g", "said on the chart")
	eq(s.label:GetText(), "30g / hour", "and by the slider")
	ok(v.chart.lineAt ~= y, "the line moved")
	W.Driver.RefreshNow()
	DR.SetOpt("target", 120000)
	w:advance(1)
	eq(s.value, 120000, "set elsewhere: the slider shows it")
	done(w)
end)

test("v3 earnings page: new gold shows by itself while the page is open, and nothing is worked out while it is not", function()
	local w, a, W, DR, M, v = driver({ log = true })
	local n, data = 0, M.Data
	M.Data = function(...) n = n + 1 return data(...) end
	for _, ev in ipairs({ "DRIVE_PAID", "DRIVE_LOG", "DRIVE_EARNINGS_RESET" }) do
		n = 0
		W.Fire(ev)
		w:advance(0.5)
		ok(n >= 1, ev .. " draws the page again")
	end
	W.UI.ShowDrive("console")
	w:advance(1)
	n = 0
	W.Fire("DRIVE_LOG") W.Fire("SETTINGS", "drive.target")
	w:advance(0.5)
	eq(n, 0, "closed: nothing")
	done(w)
end)

test("v3 earnings page: a redraw that brings nothing new writes nothing on the page", function()
	local w, a, W, DR, M, v = driver({ log = true, crew = true })
	W.Driver.RefreshNow() w:advance(1)
	local writes = {}
	local function watch(o)
		for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetWidth", "SetHeight", "SetSize", "SetVertexColor", "SetTextColor", "SetTexture", "SetColorTexture" }) do
			local real = o[name]
			if type(real) == "function" then o[name] = function(...) writes[#writes + 1] = name return real(...) end end
		end
	end
	-- (T.List sets its own height to what it is, at every Set: the shared part's, not looked at here)
	local shared = { [v.cut.list] = true, [v.cut.list.content] = true, [v.thanks.list] = true, [v.thanks.list.content] = true }
	local function walk(f)
		if not shared[f] then watch(f) end
		for _, r in ipairs({ f:GetRegions() }) do watch(r) end
		for _, c in ipairs({ f:GetChildren() }) do walk(c) end
	end
	walk(v.column.body)
	v.update()
	eq(table.concat(writes, " "), "", "no part is placed, sized or coloured again")
	done(w)
end)

test("v3 earnings page: wide: the map, the split, thank-yous and the goal go to the side; the tapped square is kept both ways", function()
	local w, a, W, DR, M, v = driver({ log = true, crew = true, wide = true })
	go(w, W, v, "week")
	eq(v.how, "wide", "unfolded")
	a:clickOn(v.heat.byId[40]) w:advance(1)
	for _, name in ipairs({ "heat", "cut", "thanks", "goalRow" }) do
		eq(v[name].wuberIn, v.side, name .. " stands in the side pane")
		ok(v[name]:IsVisible(), name .. " is seen")
	end
	for _, name in ipairs({ "hero", "numbers", "chart", "targetRow" }) do eq(v[name].wuberIn, v.column, name .. " stays with the numbers") end
	compare(v, v.data, "wide", 40)
	eq(v.heat.picked and v.heat.picked.id, 40, "the square is still tapped")
	W.UI.Fold.Toggle() w:advance(2)
	eq(v.how, "narrow")
	eq(v.heat.wuberIn, v.column, "and back in one column")
	eq(v.heat.picked and v.heat.picked.id, 40)
	v.column:Reveal(v.heat) w:advance(1)
	a:clickOn(v.heat.byId[41]) w:advance(1)
	W.UI.Fold.Toggle() w:advance(2)
	eq(v.how .. v.heat.picked.id, "wide41", "and the other way")
	done(w)
end)

test("v3 earnings page: another theme colours the bars, the squares and the key again at once", function()
	local w, a, W, DR, M, v = driver({ log = true })
	go(w, W, v, "month")
	local th = W.Theme
	for _, id in ipairs({ "daylight", "classic" }) do
		th.SetTheme(id) w:advance(1)
		local n = 0
		for _, s in ipairs(v.data.heat.cells) do
			local b = v.heat.byId[s.id]
			local r, g, bl = th.RGB(s.tone == "panel" and "white" or s.tone == "raised" and "white" or s.tone)
			local x, y, z = b.fill:GetVertexColor()
			ok(math.abs(x - r) + math.abs(y - g) + math.abs(z - bl) < 0.001, id .. ": square " .. s.id)
			if s.tone:find("^ramp") then n = n + 1 end
		end
		ok(n > 5, id .. ": coloured squares were looked at")
		n = 0
		for _, d in ipairs(v.data.chart.bars) do
			if d.kind == "full" then
				local r, g, bl = th.RGB(d.tone)
				local c = H.state[v.chart.bars[d.id].fill].color
				ok(math.abs(c[1] - r) + math.abs(c[2] - g) + math.abs(c[3] - bl) < 0.001, id .. ": bar " .. d.id)
				n = n + 1
			end
		end
		ok(n > 0, id .. ": coloured bars were looked at")
		for i, t in ipairs(v.heat.key.steps) do
			local r, g, bl = th.RampRGB(i)
			local x, y, z = t:GetVertexColor()
			ok(math.abs(x - r) + math.abs(y - g) + math.abs(z - bl) < 0.001, id .. ": the key's step " .. i)
		end
	end
	done(w)
end)

test("v3 earnings page: the map on the console's side pane keeps its own square and says its numbers", function()
	local w, a, W, DR, M = driver({ log = true })
	local hm = W.Driver.BuildHeatmap(a.env.WuberFrame, 324)
	hm:SetPoint("TOPRIGHT", a.env.WuberFrame, "TOPLEFT", -8, -40)
	eq(W.Driver.PaintHeatmap(hm, 7, "me"), true, "there is something on it")
	ok(hm:GetHeight() > 180, "it has its height: " .. hm:GetHeight())
	local b = hm.byId[50]
	eq(a:clickOn(b), b, "the click lands on the square")
	eq(hm.picked, b)
	eq(M.page.picked, nil, "the page's own square is another")
	eq(hm.info:GetText(), M.HeatData(7, "me", 50).info, "its numbers")
	W.Driver.PaintHeatmap(hm, 7, "me")
	eq(hm.picked, b, "kept")
	done(w)
end)

test("v3 earnings page: opened with the window, while it fades in: the empty squares are as faint as they are asked to be", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.coach, W.db.sizeAsked, W.db.advanced = true, true, true
	W.UI.Toggle(true)
	w:frame(0.02)
	W.UI.ShowDrive("earnings")
	w:advance(3)
	local v = W.Driver.ui.subs.earnings
	for _, b in ipairs(v.heat.cells) do
		local _, _, _, al = b.fill:GetVertexColor()
		ok(al < 0.2, "square " .. b.id .. " has nothing in it, and is drawn at " .. al)
	end
	done(w)
end)

test("v3 earnings page: an hour open for minutes is the faintest step, asked while closed is outlined with nothing in it, open without gold is grey", function()
	local w, a, W, DR, M, v = driver()
	DR.Heatmap = function() return { { wday = 2, hour = 19, copper = 10000, rides = 2, open = 2, asks = 0 }, { wday = 2, hour = 20, copper = 15000, rides = 2, open = 30, asks = 4 },
		{ wday = 3, hour = 8, copper = 0, rides = 0, open = 0, asks = 2 }, { wday = 3, hour = 9, copper = 0, rides = 0, open = 60, asks = 1 } } end
	W.Driver.RefreshNow() w:advance(1)
	local th = W.Theme
	local function is(id, tone, alpha, outlined)
		local b = v.heat.byId[id]
		local r, g, bl = th.RGB(tone)
		local x, y, z, al = b.fill:GetVertexColor()
		ok(math.abs(x - r) + math.abs(y - g) + math.abs(z - bl) < 0.001, id .. " is " .. tone)
		if alpha then ok(al < alpha, id .. " is faint: " .. al) else eq(al, 1, id .. " is full") end
		eq(b.edge ~= nil and b.edge.parts[1]:IsShown(), outlined, id .. ": outline")
	end
	is(2 * 24 + 19, "ramp1", nil, false)
	is(2 * 24 + 20, "ramp4", nil, false)
	is(3 * 24 + 8, "white", 0.1, true)
	is(3 * 24 + 9, "white", 0.2, false)
	eq(v.data.heat.best, 2 * 24 + 20, "the half hour is the best square, the two minutes are not")
	v.column:Reveal(v.heat) w:advance(1)
	a:clickOn(v.heat.byId[2 * 24 + 19]) w:advance(1)
	ok(not v.heat.info:GetText():find("g/h", 1, true) and v.heat.info:GetText():find("open 2 min", 1, true), "two minutes give no rate: " .. v.heat.info:GetText())
	done(w)
end)

test("v3 earnings page: in German and Russian, narrow and wide, no word is cut and the corner squares can be tapped", function()
	for _, loc in ipairs({ "deDE", "ruRU" }) do -- (all nine, and every square: earnings_records/earnings_clear_test.lua)
		for _, wide in ipairs({ false, true }) do
			local w, a, W, DR, M, v = driver({ locale = loc, log = true, crew = true, wide = wide })
			W.Driver.SetGoalCopper(50000)
			local where = loc .. (wide and " wide" or " narrow")
			for _, range in ipairs({ "today", "week", "month" }) do
				go(w, W, v, range)
				eq(v.how, wide and "wide" or "narrow", where)
				local n = 0
				local function walk(f)
					for _, r in ipairs({ f:GetRegions() }) do
						if r:GetObjectType() == "FontString" and r:IsVisible() and (r:GetText() or "") ~= "" then
							n = n + 1
							ok(not r:IsTruncated(), where .. " " .. range .. ": cut: " .. r:GetText())
						end
					end
					for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
				end
				walk(v.column.body)
				if wide then walk(v.side.body) end
				ok(n > 40, where .. ": words were looked at: " .. n)
			end
			local lost = {}
			for i, b in ipairs(v.heat.cells) do
				if i == 1 or i == 24 or i == 100 or i == 145 or i == 168 then
					a:scrollIntoView(b)
					if a:topAt(b) ~= b then lost[#lost + 1] = b.id end
				end
			end
			eq(table.concat(lost, " "), "", where .. ": squares nobody can tap")
			done(w)
		end
	end
end)

test("v3 earnings page: words of several parts break only between two parts, and fit as they did when there is room", function()
	local w, _, W, _, _, v = driver({ log = true })
	local fs, line = v.heat.info, "Sat 20:00 · 18g/h · 6 rides · open 1 h · 2 riders asked"
	local full = W.Theme.FitWidth(fs, line)
	eq(W.Mod("UI.Driver.Earnings").AtDots(fs, line, full + 1), line)
	eq(W.Mod("UI.Driver.Earnings").AtDots(fs, line, full - 1), "Sat 20:00 · 18g/h · 6 rides · open 1 h\n2 riders asked")
	eq(W.Mod("UI.Driver.Earnings").AtDots(fs, line, 1), (line:gsub(" · ", "\n")), "one part a line at the least")
	eq(W.Mod("UI.Driver.Earnings").AtDots(fs, "Only you see it. Never the rider.", W.Theme.FitWidth(fs, "Only you see it. Never"), ". "), "Only you see it.\nNever the rider.")
	eq(W.Mod("UI.Driver.Earnings").AtDots(fs, "nothing to break here", 1), "nothing to break here")
	done(w)
end)

test("v3 earnings page: the target's line and the key of the colours end where the chart ends", function()
	for _, wide in ipairs({ false, true }) do
		local w, _, W, _, _, v = driver({ log = true, wide = wide })
		go(w, W, v, "month")
		local box, last = H.rect(v.chart.box), nil
		for _, d in ipairs(v.chart.dashes) do if d:IsShown() then last = d end end
		local dash, more = H.rect(last), H.rect(v.chart.key.more)
		ok(math.abs(dash.l + dash.w - box.l - box.w) < 0.6, ("the line ends %.1f from the edge"):format(box.l + box.w - dash.l - dash.w))
		ok(math.abs(more.l + more.w - box.l - box.w) < 0.6, ("the key ends %.1f from the edge"):format(box.l + box.w - more.l - more.w))
		done(w)
	end
end)
