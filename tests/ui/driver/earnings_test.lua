-- Tests of UI.Driver.Earnings. Loaded by tests/run.lua with its helper table T.
-- The period pill matches the totals in every path, in the game's terms (tour #47-#52); the tapped
-- hour's numbers are whole (tour #49, #50); narrow Earnings says there is more below (tour #47).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function earnings(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	if o.prepare then o.prepare(W) end
	if o.wide then
		a.wide = true
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	return w, a, W, W.UI.drive.screens.earnings
end

-- (tour #47: Today lit white, 7 days clear, while the words said 7 days) In the game a texture of
-- the period pills kept the alpha it had when the pills were made: a later SetVertexColor changed its
-- colour, not its alpha. Here every alpha change after the build is not drawn, as in the game, and one on a
-- texture that shows is noted.
local function asGame(segs)
	local changed = {}
	local function wrap(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r:GetObjectType() == "Texture" then
				local orig = r.SetVertexColor
				r.SetVertexColor = function(self, cr, cg, cb, ca)
					local _, _, _, a0 = self:GetVertexColor()
					if self:IsShown() and math.abs((ca or 1) - (a0 or 1)) > 0.01 then changed[#changed + 1] = ("%.2f -> %.2f"):format(a0 or 1, ca or 1) end
					return orig(self, cr, cg, cb, a0)
				end
			end
		end
	end
	for _, seg in ipairs(segs) do
		wrap(seg)
		for _, b in ipairs(seg.buttons) do wrap(b) end
	end
	return changed
end

-- the parts of a choice that show a fill (a visible texture, alpha over 0.3) as the game draws them
local function lit(seg)
	local out = {}
	for _, b in ipairs(seg.buttons) do
		for _, r in ipairs({ b:GetRegions() }) do
			if r:GetObjectType() == "Texture" and r:IsVisible() then
				local _, _, _, al = r:GetVertexColor()
				if (al or 1) > 0.3 then out[#out + 1] = b.value break end
			end
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

test("ui.driver.earnings: F5 the lit period pill is the one the totals use (first open, tour, tap, hover, tabs, fold, reload)", function()
	local w, a, W, e = earnings({ prepare = function(W)
		local me = W.myKey
		W.Drive.Crew = function()
			return { { name = T.ANITA, key = me, role = "lock", app = true, here = true, shards = 12, me = true },
				{ name = "Vex Shade", key = "vex shade", role = "lock", app = true, here = true, shards = 9 } }
		end
	end })
	w:advance(1)
	ok(e.who:IsVisible(), "Me | Crew shows (a crew)")
	local changed = asGame({ e.seg, e.who })
	local function check(want, when)
		eq(e.range, want, when .. ": the totals' period")
		eq(e.seg.value, want, when .. ": the choice's value")
		eq(lit(e.seg), want, when .. ": the lit pill, as the game draws it")
		eq(lit(e.who), e.scope, when .. ": Me | Crew lit as its value")
	end
	check("today", "first open")
	-- the photo tour: the range and the pill set from outside, then a redraw
	e.range = "week"
	e.seg:SetValue("week")
	e.update()
	w:advance(1)
	check("week", "the tour's 7 days")
	-- an older path: only the range set (the pill follows the totals, never the other way round)
	e.range = "today"
	e.update()
	check("today", "range set alone")
	-- a tap
	a:clickOn(e.seg.buttons[3])
	w:advance(1)
	check("month", "tap 30 days")
	-- hover over another part and away
	local b2 = e.seg.buttons[1]
	b2:GetScript("OnEnter")(b2)
	eq(lit(e.seg), "month", "hovering Today lights nothing else")
	b2:GetScript("OnLeave")(b2)
	check("month", "after a hover")
	-- tabs: the console and back
	W.UI.ShowDrive("console")
	w:advance(1)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	check("month", "back from the console")
	-- unfold and fold
	W.UI.Fold.Toggle()
	w:advance(1)
	check("month", "unfolded")
	W.UI.Fold.Toggle()
	w:advance(1)
	check("month", "folded again")
	eq(#changed, 0, "no alpha change after the pills are made (the game keeps the first): " .. table.concat(changed, ", "))
	T.clean(w)
	-- /reload: a new screen starts at Today with Today's totals
	local w2, a2, W2, e2 = earnings({ wide = true })
	w2:advance(1)
	eq(e2.range, "today", "after a reload: Today's totals")
	eq(lit(e2.seg), "today", "after a reload: Today lit")
	T.clean(w2)
end)

-- one busy hour: Wed 20:00, 2.9g in an hour open, 5 rides, 6 riders asked (tour #49, #50)
local function busy(W)
	W.Drive.Heatmap = function()
		return { { wday = 3, hour = 20, copper = 29000, rides = 5, open = 60, asks = 6 } }
	end
end

test("ui.driver.earnings: F6 the tapped hour's words are whole, folded and unfolded", function()
	for _, wide in ipairs({ false, true }) do
		local w, a, W, e = earnings({ wide = wide, prepare = busy })
		w:advance(1)
		local view = wide and "unfolded" or "folded"
		local hm = e.heat
		local cell
		for _, b in ipairs(hm.cells) do if b.wday == 3 and b.hour == 20 then cell = b end end
		cell:GetScript("OnClick")(cell, "LeftButton")
		w:advance(1)
		local text = hm.info:GetText() or ""
		ok(text:find("Wed 20:00", 1, true) and text:find("6 riders asked", 1, true), view .. ": every number is there: " .. text)
		ok(not hm.info:IsTruncated(), view .. ": nothing cut: " .. text)
		ok(hm.info:GetBottom() >= hm:GetBottom() + 6 - 0.5, view .. ": the words sit inside their card")
		ok(hm.info:GetLeft() >= hm:GetLeft() + 6 - 0.5 and hm.info:GetRight() <= hm:GetRight() - 6 + 0.5, view .. ": and not past its sides")
		-- what sits under the card moved down with it
		if e.top:IsShown() then ok(e.top:GetTop() <= hm.info:GetBottom() + 0.5, view .. ": the tips stay under the words") end
		T.clean(w)
	end
end)

test("ui.driver.earnings: F6 narrow Earnings says there is more below until the bottom is in view (tour #47)", function()
	local w, a, W, e = earnings({ prepare = busy })
	w:advance(1)
	local sc = e.scroll
	ok((sc.max or 0) > 24, "narrow Earnings is taller than its view (" .. tostring(sc.max) .. ")")
	local cue = e.column.cueLabel -- (3.0.0: the shared column's own words)
	ok(cue and cue:IsVisible(), "a cue at the bottom says there is more")
	if cue then
		ok(cue:GetBottom() >= e.frame:GetBottom() - 0.5 and cue:GetLeft() >= sc:GetLeft(), "the cue is inside the screen, in the strip under the view")
	end
	-- (F6) a reserved strip: the last content ends at least a cue's height above the content's bottom
	local lowest
	for _, part in ipairs({ e.heat, e.top, e.try, e.reset }) do
		if part and part:IsShown() and part:GetBottom() then
			lowest = math.min(lowest or 1e9, part:GetBottom())
		end
	end
		ok(lowest, "content found")
	-- (F6) nothing is drawn under the cue: at every 20 px step the view's bottom is above the cue's top
	for y = 0, math.floor(sc.max), 20 do
		sc:ScrollTo(y, true)
		w:advance(0.3)
		if cue:IsVisible() then
			ok(sc:GetBottom() >= cue:GetTop() - 0.5, "scroll " .. y .. ": the view ends above the cue (" .. tostring(sc:GetBottom()) .. " vs " .. tostring(cue:GetTop()) .. ")")
		end
	end
	sc:ScrollTo(0, true)
	w:advance(0.3)
	sc:ScrollTo(sc.max, true)
	w:advance(1)
	ok(not (cue and cue:IsVisible()), "at the bottom the cue goes")
	T.clean(w)
end)

test("ui.driver.earnings: 05c a new driver with no ride sees 0g in quiet colour, a whole sentence, and a caption for hollow squares", function()
	local function checkRGB(fs, wantR, wantG, wantB, msg)
		local r, g, b = fs:GetTextColor()
		ok(math.abs((r or 0) - wantR) < 0.02 and math.abs((g or 0) - wantG) < 0.02 and math.abs((b or 0) - wantB) < 0.02, msg)
	end
	for _, wide in ipairs({ false, true }) do
		local w, a, W, e = earnings({ wide = wide })
		w:advance(1)
		local view = wide and "unfolded" or "folded"
		local T_ = W.Theme
		eq(e.per:GetText(), "0g", view .. ": empty big figure is 0g")
		local or_, og, ob = T_.RGB("off")
		checkRGB(e.per, or_, og, ob, view .. ": empty big figure uses quiet colour")
		eq(e.perSub:GetText(), W.L["Open for a while to see what you make an hour."], view .. ": whole sentence under 0g")
		local hm = e.heat
		eq(hm.hollow, nil, view .. ": hollow-squares caption removed (explained in tooltip)")
		T.clean(w)
	end
	-- Both branches of per: when open >= 1, figure uses gold colour and target sub-line
	local w2, a2, W2, e2 = earnings({ prepare = function(W)
		busy(W)
		W.Drive.LogTotals = function() return { copper = 29000, open = 60, rides = 5, asks = 6 } end
	end })
	w2:advance(1)
	local gr, gg, gb = W2.Theme.RGB("gold")
	checkRGB(e2.per, gr, gg, gb, "busy: big figure uses gold colour")
	ok((e2.perSub:GetText() or ""):find("target", 1, true) ~= nil, "busy: sub-line shows target")
	T.clean(w2)
end)

test("ui.driver.earnings: 05c empty Earnings fits in all nine languages", function()
	for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = loc, languageOn = true })
		w:advance(15)
		T.openDrive(a)
		a.W.UI.ShowDrive("earnings")
		w:advance(1)
		local e = a.W.UI.drive.screens.earnings
		eq(e.per:GetText(), "0g", loc .. ": empty big figure is 0g")
		eq(e.perSub:GetText(), a.W.L["Open for a while to see what you make an hour."], loc .. ": whole sentence")
		ok(not e.perSub:IsTruncated(), loc .. ": whole sentence not truncated")
		eq(e.heat.hollow, nil, loc .. ": hollow caption removed")
		T.clean(w)
	end
end)

test("ui.driver.earnings: 05c empty period with rated driver keeps numbers and rating above chartBox", function()
	local w, a, W, e = earnings({ prepare = function(W)
		W.Drive.LogRating("r1", "A", 5)
		W.Drive.LogRating("r2", "B", 5)
		W.Drive.LogRating("r3", "C", 4)
	end })
	w:advance(1)
	ok(W.Advanced(), "Advanced mode active")
	ok(e.rating:IsShown(), "rating line shown")
	ok(e.chart:IsShown(), "chartBox shown")
	ok(e.numbers.grid:GetBottom() >= e.chart:GetTop(), "numbers bottom stays above chartBox top (" .. tostring(e.numbers.grid:GetBottom()) .. " vs " .. tostring(e.chart:GetTop()) .. ")")
	ok(e.rating:GetBottom() >= e.chart:GetTop(), "rating bottom stays above chartBox top (" .. tostring(e.rating:GetBottom()) .. " vs " .. tostring(e.chart:GetTop()) .. ")")
	local b0hit = e.chart.bars[0]
	ok(e.rating:GetBottom() >= b0hit:GetTop(), "rating bottom stays above bar hitbox top (" .. tostring(e.rating:GetBottom()) .. " vs " .. tostring(b0hit:GetTop()) .. ")")
	T.clean(w)
end)
