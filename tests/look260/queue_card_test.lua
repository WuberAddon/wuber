-- (2.6.0 look) The console's Riders list: the shown rows sit in ONE rounded card (one fill behind them all), touching,
-- with a 1 px divider between two rows, and a row has no card of its own at rest (only the hover fill). A click at a
-- row's centre still reaches that row (the frame a real mouse hits there).
-- Before this change: each row drew its own card with an 8 px gap between rows, and there was no queue card or divider.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = assert(loadfile("tests/v3_consolebody/page.lua"))(T)

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

-- a driver with the console up (folded); queue: the stubbed DR.Sorted; crew: stubbed DR.Crew after me
local function console(queue, crew)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.Shards = function() return 12 end
	local cs = queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	-- (2.5.3, left before the summon) the stubbed riders are in no real group, so the roster sync files the "joined" one as
	-- left before the summon while DR.Sorted above still lists him; the game never shows a rider in both, so that card stays empty
	DR.LeftEarlyList = function() return {} end
	if crew then
		DR.Crew = function()
			local out = { { name = T.ANITA, key = W.myKey, role = "lock", app = true, here = true, shards = 12, me = true } }
			for _, m in ipairs(crew) do out[#out + 1] = m end
			return out
		end
	end
	if W.UI and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W, DR
end

local function near(a, b) return math.abs((a or -1e9) - (b or 1e9)) < 0.6 end

local function threeRiders()
	return { rider("Dan Rider", { state = "joined" }), rider("Eve Night", { state = "arrived" }), rider("Gus Hill", { wantsPrice = true }) }
end

local function shownRows(v)
	local out = {}
	for _, r in ipairs(v.rows) do if r:IsShown() and r.c then out[#out + 1] = r end end
	table.sort(out, function(x, y) return x:GetTop() > y:GetTop() end)
	return out
end

local function sliceShown(s)
	for _, t in pairs(s.parts) do if t:IsShown() then return true end end
	return false
end

test("look260.queue card: three riders sit in one card, touching, with two dividers and no card of their own", function()
	local w, a, W = console(threeRiders())
	local v = W.Driver.ui.console
	local rows = shownRows(v)
	eq(#rows, 3, "three rows")
	local cards = {}
	for _, cd in ipairs(v.qcards or {}) do if cd:IsVisible() then cards[#cards + 1] = cd end end
	eq(#cards, 1, "one queue card")
	local card = cards[1]
	ok(card and near(card:GetTop(), rows[1]:GetTop()) and near(card:GetBottom(), rows[3]:GetBottom()), "the card spans the three rows")
	ok(card and near(card:GetLeft(), rows[1]:GetLeft()) and near(card:GetRight(), rows[1]:GetRight()), "and their width")
	ok(card and sliceShown(card.bg), "the card's fill is drawn")
	for i = 1, 2 do ok(near(rows[i]:GetBottom(), rows[i + 1]:GetTop()), "row " .. i .. " touches row " .. (i + 1) .. ": no gap") end
	local lines = 0
	for _, ln in ipairs(card and card.lines or {}) do
		if ln:IsVisible() then
			lines = lines + 1
			ok(near(ln:GetHeight(), 1), "a divider is 1 px high")
		end
	end
	eq(lines, 2, "two dividers between three rows")
	for i, r in ipairs(rows) do
		ok(not (r.bg and sliceShown(r.bg)) and not (r.surface and sliceShown(r.surface.fill)), "row " .. i .. " draws no card of its own at rest") -- (3.0.0: made when it is first needed)
		ok(r:GetFrameLevel() > card:GetFrameLevel(), "row " .. i .. " lies over the card")
	end
	T.clean(w)
end)

test("look260.queue card: a click at a row's centre hits that row; the hover fill still shows", function()
	local w, a, W = console(threeRiders())
	local v = W.Driver.ui.console
	local rows = shownRows(v)
	for i, r in ipairs(rows) do
		if not a:onScreen(r) then a:scrollIntoView(r) end
		eq(a:topAt(r), r, "row " .. i .. " is the topmost frame at its centre")
	end
	local r = rows[3]
	eq(a:hoverOn(r), r, "the mouse over row 3 is on row 3")
	ok(sliceShown(r.bg), "hovered: the row's hover fill shows")
	a:moveMouse(0, 0)
	ok(not sliceShown(r.bg), "left: gone again")
	local clicked
	local was = W.Driver.RowClick
	W.Driver.RowClick = function(c) clicked = c end
	eq(a:clickOn(r), r, "the click lands on the row")
	W.Driver.RowClick = was
	eq(clicked and clicked.name, "Gus Hill", "the row's own rider was clicked")
	T.clean(w)
end)

-- the console redrawn with its page's view this high (the scroll's own height, as the drawing reads it). most: how much may stay empty
-- under the last whole row
local function withView(W, v, h, most)
	v.scroll.GetHeight = function() return h end
	W.Driver.RefreshNow()
	return P.ends(v, h, most, "view " .. h) -- what is drawn of it: the list ends on a whole row (Theme.Forms, Snap)
end

-- a region's top and bottom as offsets down the scrolled page (content units)
local function span(v, r)
	local top = v.scroll.content:GetTop()
	return top - r:GetTop(), top - r:GetBottom()
end

test("look260.queue card: the Your business heading is never cut by the page's bottom edge (rows touch now, it moved up)", function()
	local w, a, W = console(threeRiders())
	local v = W.Driver.ui.console
	local head = v.businessHead
	ok(head and head:IsShown(), "the heading shows")
	local t0 = span(v, head)
	local real = v.scroll.GetHeight
	for h = math.floor(t0) - 30, math.floor(t0) + 40 do
		h = withView(W, v, h, h / 2) -- (the card under the heading goes over whole while it is no taller than half the view)
		local top, bottom = span(v, head)
		ok(not (top < h - 0.5 and bottom > h + 0.5), ("view %d: the heading (%.1f to %.1f) is not cut by the bottom edge"):format(h, top, bottom))
	end
	v.scroll.GetHeight = real
	T.clean(w)
end)

test("look260.queue card: a rider row is never cut by the page's bottom edge, with or without the demand line", function()
	local w, a, W = console(threeRiders())
	local v = W.Driver.ui.console
	local rows = shownRows(v)
	local t0 = span(v, rows[2])
	local real = v.scroll.GetHeight
	for h = math.floor(t0) - 10, math.floor(t0) + 120, 2 do
		h = withView(W, v, h, 90)
		for i, r in ipairs(shownRows(v)) do
			if i > 1 then -- (the first row is always where it falls)
				local top, bottom = span(v, r)
				ok(not (top < h - 2.5 and bottom > h + 0.5), ("view %d: row %d (%.1f to %.1f) is not cut by the bottom edge"):format(h, i, top, bottom))
			end
		end
	end
	v.scroll.GetHeight = real
	T.clean(w)
end)
