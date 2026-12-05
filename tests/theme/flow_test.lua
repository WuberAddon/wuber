-- Tests of the rows that flow (Theme.Flow: T.FlowNeed, T.FlowPlan, T.FlowShare, T.FlowSpread, T.Flow; text fit group 4)
-- and of the screens that use them: parts placed from each other's edges, a row that goes on to a second line and tells
-- its parent its height, a row that shares its width by what each part needs. English keeps its one-line rows.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function client(locale, class)
	local w = T.newWorld()
	if locale then w:setLocale(locale) end
	local c = w:addClient("Flowa", { spot = "Orgrimmar", class = class or "MAGE", money = 100000, locale = locale,
		languageOn = locale ~= nil, allowMissing = not T.HAVE_UI })
	T.settle(w)
	return w, c
end
local function host(c, width, height)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	f:SetSize(width, height or 120)
	return f
end

test("Theme flow: the planners exist (T.FlowPlan, T.FlowShare, T.FlowSpread, T.FlowNeed, T.Flow, T.FLOW)", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	for _, name in ipairs({ "FlowPlan", "FlowShare", "FlowSpread", "FlowNeed", "Flow" }) do
		eq(type(Th[name]), "function", "T." .. name)
	end
	eq(type(Th.FLOW), "table", "T.FLOW")
	T.clean(w)
end)

test("Theme flow: FlowPlan places parts from each other's edges and starts a new line when the next would pass the room", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	local p, lines = Th.FlowPlan({ 40, 50, 60 }, 200, { gap = 8 })
	eq(lines, 1, "all three on one line")
	eq(p[2].x, 48, "the second starts 8 after the first's edge")
	eq(p[3].x, 106, "the third 8 after the second's")
	p, lines = Th.FlowPlan({ 90, 80, 60 }, 200, { gap = 8 })
	eq(lines, 2, "the third would pass 200: a second line")
	eq(p[3].line, 2, "the third is on line 2")
	eq(p[3].x, 0, "and starts at the line's left edge")
	p = Th.FlowPlan({ 300 }, 200)
	eq(p[1].w, 200, "a part wider than the room gets the room (its words wrap inside it)")
	p, lines = Th.FlowPlan({ 10, 10 }, 200, { breaks = { [2] = true } })
	eq(lines, 2, "a break starts a line")
	T.clean(w)
end)

test("Theme flow: FlowShare gives each part its need and shares the rest; too narrow: small needs first, fits = false", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	local wd, fits = Th.FlowShare({ 50, 70, 90 }, 300)
	ok(fits, "210 of 300: fits")
	eq(wd[1], 80, "50 + 30")
	eq(wd[3], 120, "90 + 30")
	wd, fits = Th.FlowShare({ 50, 150, 160 }, 300)
	ok(not fits, "360 of 300: does not fit")
	eq(wd[1], 50, "the smallest need is met")
	eq(wd[2] + wd[3], 250, "the two widest share what is left")
	wd = Th.FlowShare({ 50, 50 }, 108, { gap = 8 })
	eq(wd[1] + wd[2], 100, "the gap between them is kept")
	T.clean(w)
end)

test("Theme flow: FlowSpread moves words under fixed points apart, keeps them inside, and says when they cannot fit", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	local mv, fits = Th.FlowSpread({ 40, 40, 40 }, { 50, 120, 190 }, { gap = 10, lo = 0, hi = 300 })
	ok(fits, "short words fit")
	eq(mv[1] + mv[2] + mv[3], 0, "short words do not move")
	mv, fits = Th.FlowSpread({ 100, 100 }, { 60, 100 }, { gap = 10, lo = 0, hi = 300, edge = 3 })
	ok(fits, "two long words fit in 300")
	ok((100 + mv[2]) - (60 + mv[1]) >= 110, "they are moved apart by their half widths and the gap")
	ok(60 + mv[1] - 50 >= 3, "the first stays 3 inside the left end")
	mv, fits = Th.FlowSpread({ 200, 200 }, { 60, 100 }, { gap = 10, lo = 0, hi = 300 })
	ok(not fits, "two words of 200 in 300: they cannot fit")
	T.clean(w)
end)

test("Theme flow: a T.Flow frame wraps its parts to a second line and tells its parent the new height", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	local heights = {}
	local fl = Th.Flow(host(c, 400), { width = 200, gap = 8, lineGap = 4, onHeight = function(_, h) heights[#heights + 1] = h end })
	fl:SetPoint("TOPLEFT", fl:GetParent(), "TOPLEFT", 0, 0)
	local parts = {}
	for i = 1, 3 do
		local p = c.env.CreateFrame("Frame", nil, fl)
		p:SetSize(80, 20)
		parts[i] = fl:Add(p)
	end
	local h, lines = fl:Layout()
	eq(lines, 2, "80 + 8 + 80 + 8 + 80 passes 200: two lines")
	eq(h, 44, "two lines of 20 and the gap of 4")
	eq(heights[#heights], 44, "the parent is told the height")
	local a, b3 = H.rect(parts[1]), H.rect(parts[3])
	ok(math.abs(b3.b - (a.b - 24)) < 0.5, "the third part is on the second line, 24 under the first (20 and the gap)")
	parts[3]:Hide()
	h, lines = fl:Layout()
	eq(lines, 1, "with the third hidden: one line")
	eq(heights[#heights], 20, "the parent is told the smaller height")
	T.clean(w)
end)

test("Theme flow: a part's need is its words' own width (the game's measure), so a German label moves its neighbour", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local fl = Th.Flow(host(c, 400), { width = 360 })
	fl:SetPoint("TOPLEFT", fl:GetParent(), "TOPLEFT", 0, 0)
	local word = Th.Text(fl, "body", "white", "LEFT", "regular")
	word:SetText("Beschwörungen verkaufen")
	fl:Add(word)
	local after = c.env.CreateFrame("Frame", nil, fl)
	after:SetSize(20, 20)
	fl:Add(after)
	fl:Layout()
	local need = Th.FlowNeed(word)
	ok(need >= (word:GetStringWidth() or 0), "the need covers the drawn words: " .. tostring(need))
	ok(H.rect(after).l >= H.rect(word).l + (word:GetStringWidth() or 0), "the neighbour starts after the words' end")
	T.clean(w)
end)

test("Theme flow: a filling part takes the rest of its line; align RIGHT ends each line at the right edge", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	local fl = Th.Flow(host(c, 400), { width = 300, align = "RIGHT" })
	fl:SetPoint("TOPLEFT", fl:GetParent(), "TOPLEFT", 0, 0)
	local a = c.env.CreateFrame("Frame", nil, fl)
	a:SetSize(50, 20)
	fl:Add(a)
	fl:Layout()
	local r, f = H.rect(a), H.rect(fl)
	ok(math.abs((r.l + r.w) - (f.l + f.w)) < 0.5, "the part ends at the right edge")
	local fl2 = Th.Flow(host(c, 400), { width = 300 })
	fl2:SetPoint("TOPLEFT", fl2:GetParent(), "TOPLEFT", 0, 0)
	local x = c.env.CreateFrame("Frame", nil, fl2)
	x:SetSize(50, 20)
	fl2:Add(x)
	local y = c.env.CreateFrame("Frame", nil, fl2)
	y:SetSize(40, 20)
	fl2:Add(y, { fill = true })
	fl2:Layout()
	eq(math.floor(y:GetWidth() + 0.5), 242, "the filler takes 300 - 50 - 8")
	T.clean(w)
end)

-- the Drive console's status strip in Russian (the client's own font): the fare, the take and its ride count are whole
local function stripIn(locale, spot, today)
	local w = T.newWorld()
	w:setLocale(locale)
	local c = w:addClient("Flowlock", { spot = spot, class = "WARLOCK", money = 100000, locale = locale, languageOn = true,
		allowMissing = not T.HAVE_UI })
	T.settle(w)
	local W = c.W
	W.Drive.Shards = function() return 10 end
	W.Drive.Today = function() return today[1], today[2] end
	W.Driver.Today = W.Drive.Today
	T.openDrive(c)
	W.UI.ShowDrive("console")
	w:advance(3)
	return w, W, W.Driver.ui.console
end
local function whole(fs)
	return ("%q w=%s sw=%s px=%s base=%s cut=%s"):format(tostring(fs:GetText()), tostring(fs:GetWidth()), tostring(fs:GetStringWidth()),
		tostring(fs.wuberPx), tostring(fs.wuberBase), tostring(fs:IsTruncated()))
end

test("Theme flow: the Drive strip in Russian: the fare, the take and the ride count are whole (measured as the game draws them)", function()
	local w, W, v = stripIn("ruRU", "Orgrimmar", { 7, 35000 })
	local s = v.status
	ok(not v.fare.text:IsTruncated(), "the fare is whole: " .. whole(v.fare.text))
	ok(not s.gold:IsTruncated(), "the take is whole: " .. whole(s.gold))
	ok(not s.rides:IsTruncated(), "the ride count is whole: " .. whole(s.rides))
	T.clean(w)
end)
