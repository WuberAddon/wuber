-- Design round 3, group F2: the driver's pages make room for Inter's sizes (body 14, caption 11, floor 11).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a, a.W, a.W.Driver, a.W.Theme
end

test("d3 f2: Earnings' Today / 7 days / 30 days / All time choice sizes its segments by their words, so '30 days' shows whole", function()
	local _, a, _, D, Th = world()
	local s = D.screens.earnings(a.env.UIParent)
	s.update()
	eq(#s.seg.buttons, 4, "four segments")
	local sum = 0
	for _, b in ipairs(s.seg.buttons) do
		local label = b.label:GetText()
		local need = Th.MeasureText(label, "sub", "bold")
		ok(b:GetWidth() >= need + 18, label .. ": " .. b:GetWidth() .. " wide, needs " .. need .. " and its padding")
		sum = sum + b:GetWidth()
	end
	ok(sum <= s.seg:GetWidth(), "and together they fit the choice")
end)

test("d3 f2: a place's name in the price and place sheet's results is never cut at 150", function()
	local w, a, W, D, Th = world()
	local s = D.screens.sheet(a.env.UIParent)
	s.enter() s.frame:Open()
	w:advance(0.2) -- (the place is made one frame after the first opening)
	W.SearchPlaces = function() return { "Feathermoon Stronghold" } end
	s.mode = "choose" -- (only then a place is looked for)
	s.results("fea")
	local h = s.hits[1]
	ok(h:IsShown(), "the result shows")
	local need = Th.MeasureText("Feathermoon Stronghold", "caption", "bold")
	ok(h:GetWidth() - 10 >= need, "the pill is " .. h:GetWidth() .. " wide for a name that needs " .. need)
end)

test("d3 f2: a Demand row keeps its detail line the row's full width, under the place and beside nothing", function()
	local _, a, _, D, Th = world()
	local card = D.DemandCard(a.env.UIParent, 320)
	local t0 = os.time()
	a.W.Bounty.Demand = function() return { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = t0 - 120 } } end
	card:Update()
	local row = card.rows[1]
	ok(row, "a row")
	local text = row.rest.wuberText
	ok(text ~= "" and row.rest:GetWidth() >= Th.MeasureText(text, "caption", "regular"), text .. " fits " .. row.rest:GetWidth())
	local _, _, _, _, sy = row.rest:GetPoint(1)
	local _, _, _, _, by = row.serve:GetPoint(1)
	ok(by - row.serve:GetHeight() >= sy, "the button ends (" .. by - row.serve:GetHeight() .. ") above where the detail line starts (" .. sy .. ")")
end)

test("d3 f2: the Crew 'my window' words have room beside their switch", function()
	local w, a, W, D, Th = world()
	W.Drive.BookShareOn = function() return true end
	W.Drive.char().crew = { { name = "Bea Jones", role = "lock", app = true } }
	T.openDrive(a)
	ok(D.ShowScreen("crew"), "the Crew page")
	w:advance(2)
	local row -- (3.0.0: the words have a line of their own under the member's row)
	for _, r in ipairs(W.UI.drive.screens.crew.members.list) do if r.own and r.own:IsVisible() then row = r end end
	ok(row and row.ownLabel:IsVisible() and row.ownLabel:GetText() == "This is my own character", "the label is there")
	ok(row.ownLabel:GetWidth() >= Th.MeasureText("This is my own character", "sub", "regular"), "it is " .. row.ownLabel:GetWidth() .. " wide")
	ok(row.ownLabel:GetRight() <= row.own:GetLeft(), "and clear of its switch")
	T.clean(w)
end)

test("d3 f2: the Shift complete tiles keep their small label clear of the number, normal and squeezed", function()
	local w, a, W, D = world()
	T.openDrive(a)
	-- (3.0.0: the number stands over its label. Alone there is room for two and two; a long split squeezes them into one line)
	for _, n in ipairs({ 0, 8 }) do
		local rows = {}
		for i = 1, n do rows[i] = { key = "vex" .. i, name = "Vex" .. i, casts = 1, clicks = i, share = 1000 } end
		D.lastShift = { rides = 9, copper = 48000, tips = 3000, open = 7200, bestHour = 21, bestCopper = 18000, at = n, cut = n > 0 and { rows = rows, rule = "clicks", pct = 40 } or nil }
		D.ShowSheet("shift")
		w:advance(1)
		local s = W.UI.drive.screens.shift
		eq(s.stats.small, n > 0, "control: " .. (n > 0 and "squeezed" or "normal"))
		for _, t in ipairs(s.tiles) do
			ok(t:IsShown() and t.value:GetBottom() >= t.label:GetTop() - 0.5, t.label:GetText() .. " stands clear under its number")
		end
		s.frame:Close(true)
	end
end)
