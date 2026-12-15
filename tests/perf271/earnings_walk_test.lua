-- Wuber 2.7.1: the Earnings page's first-open walk and its 5 Hz "Scroll for more" poll do less work and give the same picture.
-- The old walk read every text's edges up to four times in each of two helpers, through the 168 heatmap squares each time; the old poll ran
-- moreCue five times a second even when the page fits and no cue can show. Each test counts the calls (they fail on the code before this
-- change) and compares the answers with the old algorithm, copied below.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function N(v) return type(v) == "number" and v == v and v or nil end

-- the walks as they were before 2.7.1 (the 2.7.0 lift, the bottom pad): the reference the new answers must equal
local function oldLift(content, view)
	local top = N(content:GetTop())
	if not top or view <= 0 then return 0 end
	local edge = view
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			local tx = r:GetObjectType() == "FontString" and r:IsShown() and r:GetText()
			local t, b = N(r:GetTop()), N(r:GetBottom())
			if type(tx) == "string" and tx:match("%S") and t and b and top - t < edge + 0.5 and top - b > edge + 0.5 then
				edge = top - t - 2
			end
		end
		for _, ch in ipairs({ f:GetChildren() }) do if ch:IsShown() then walk(ch) end end
	end
	for _ = 1, 4 do
		local was = edge
		walk(content)
		if edge == was then break end
	end
	return math.max(0, math.min(80, math.floor(view - edge + 0.5)))
end
local function oldPad(content, edge)
	local top = N(content:GetTop())
	if not top or edge <= 0 then return 0 end
	local cur = edge
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			local tx = r:GetObjectType() == "FontString" and r:IsShown() and r:GetText()
			local t, b = N(r:GetTop()), N(r:GetBottom())
			if type(tx) == "string" and tx:match("%S") and t and b and top - t < cur - 0.5 and top - b > cur + 0.5 then
				cur = top - b + 1
			end
		end
		for _, ch in ipairs({ f:GetChildren() }) do if ch:IsShown() then walk(ch) end end
	end
	for _ = 1, 4 do
		local was = cur
		walk(content)
		if cur == was then break end
	end
	return math.max(0, math.min(80, math.floor(cur - edge + 0.5)))
end

local function earn(scope, wide, size, simple)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = size and size[1] or 1365, screenH = size and size[2] or 768 })
	T.settle(w)
	local W = a.W
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = false }
	W.SetAdvanced(simple ~= true)
	if not wide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console") w:advance(1)
	for i = 1, 3 do
		W.Drive.LogRide(123456 * i, "Newcomer" .. i, "t", 100000)
		w:advance(1)
	end
	W.Driver.ShowScreen("earnings") w:advance(2)
	local s = W.UI.drive.screens.earnings
	s.scope = scope s.update() w:advance(1)
	s.scroll:ScrollTo(0, true) w:advance(0.6)
	return w, W, s
end

-- a call counter on one method of one frame
local function count(obj, name, tally, key)
	local was = obj[name]
	obj[name] = function(self, ...)
		tally[key] = (tally[key] or 0) + 1
		return was(self, ...)
	end
end

for _, scope in ipairs({ "me", "crew" }) do
	test("perf271 earnings (" .. scope .. "): the lift reads the page's texts once, never the heatmap squares, and gives the old answers", function()
		local w, W, s = earn(scope, false)
		ok(s.heat and #s.heat.cells == 168, "the heatmap has its 168 squares")
		ok((s.strip or 0) > 0, "control: the folded page is taller than its view, a strip is kept")
		local tally, contentH = {}, nil
		for _, b in ipairs(s.heat.cells) do
			count(b, "GetRegions", tally, "cell")
			count(b, "GetChildren", tally, "cell")
		end
		count(s.dash, "GetRegions", tally, "dash")
		local setH = s.scroll.SetContentHeight
		-- stub: records the content height the page sets and passes the call on unchanged
		s.scroll.SetContentHeight = function(self, h, ...) contentH = h return setH(self, h, ...) end
		local strip = s.strip
		s.range = "week" -- a new stamp: the lift is asked again
		s.update()
		eq(s.strip, strip, "the strip is the same")
		eq(tally.cell or 0, 0, "the heatmap's squares are not walked")
		eq(tally.dash, 1, "the dashboard card's texts are read once (not once per pass of each helper)")
		-- the old walks, on the same page, give the same two numbers
		local full = (N(s.scroll:GetHeight()) or 0) + (s.strip or 0)
		local lift = oldLift(s.content, full - 28)
		eq(s.liftValue, lift, "the lift is what the old walk answers")
		local y = (contentH or 0) - (s.bottomPad or 0)
		local view = full - 28 - lift
		eq(s.bottomPad, y > view and oldPad(s.content, y - view) or 0, "the bottom pad is what the old walk answers")
		T.clean(w)
	end)
end

test("perf271 earnings: the heatmap's squares hold no word and no frame (what the lift's walk passes by)", function()
	for _, wide in ipairs({ false, true }) do
		local w, W, s = earn("me", wide)
		local heat = wide and s.heatW or s.heat
		ok(heat and #heat.cells == 168, "the " .. (wide and "unfolded" or "folded") .. " heatmap has 168 squares")
		local pick = heat.cells[30]:GetScript("OnClick")
		pick(heat.cells[30]) w:advance(1) -- direct-click: the square's own script; this test looks at what the squares hold, not at the hit test
		s.update() w:advance(1)
		for _, b in ipairs(heat.cells) do
			ok(b.wuberNoText == true, "a square is marked as holding no words")
			eq(#({ b:GetChildren() }), 0, "a square has no child frame")
			for _, r in ipairs({ b:GetRegions() }) do
				ok(r:GetObjectType() ~= "FontString", "a square has no text")
			end
		end
		T.clean(w)
	end
end)

test("perf271 earnings: a page that fits does not poll the cue five times a second; one taller than its view still does", function()
	local w, W, s = earn("me", false, nil, true) -- the simple page (Advanced off) is short
	local D = W.Driver
	ok((s.strip or 0) == 0, "control: the simple page fits its view, no strip: " .. tostring(s.strip))
	local tally = {}
	-- the poll's own script (the page's updates call the cue too, and still do): count what the timer runs
	local tick = s.cueTick:GetScript("OnUpdate")
	ok(type(tick) == "function", "the poll has its script")
	s.cueTick:SetScript("OnUpdate", function(...)
		tally.ticks = (tally.ticks or 0) + 1
		return tick(...)
	end)
	w:advance(5)
	eq(tally.ticks or 0, 0, "the poll's script does not run in five idle seconds (it ran every frame)")
	ok(not s.cue:IsShown(), "and no cue shows")
	-- the page gets taller than its view (Advanced on): the poll is back and the cue follows the scroll as it did
	W.SetAdvanced(true)
	w:advance(1)
	s.update() w:advance(1)
	if (s.strip or 0) > 0 then
		ok(s.cueTick:IsShown(), "a strip is kept: the poll runs")
		s.scroll:ScrollTo(0, true) w:advance(0.6)
		ok(s.cue:IsShown(), "at the top the cue shows")
		tally.ticks = 0
		s.scroll:ScrollTo(s.scroll.max, true) w:advance(0.6)
		ok(not s.cue:IsShown(), "at the bottom the poll hides the cue")
		ok((tally.ticks or 0) > 0, "the poll ran while the strip was kept")
		s.scroll:ScrollTo(0, true) w:advance(0.6)
		ok(s.cue:IsShown(), "scrolled back up the poll shows the cue again")
	else
		ok(false, "control: the same page with Advanced on is taller than its view (strip " .. tostring(s.strip) .. ")")
	end
	T.clean(w)
end)
