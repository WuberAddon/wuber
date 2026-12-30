-- Theme/Stack.lua and Theme/Forms.lua: a layout that can't settle, and one the game broke off. The game tells a frame its new size after the layout, so
-- a column that gives itself another height each time it is asked would be laid out for ever; and it stops a script that runs too long wherever
-- it is, so what a layout notes at its start may still stand when the next one comes. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Late = dofile(T.dir .. "/lib/late_sizes.lua")(H)

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Th = c.W.Theme
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -20)
	page:SetSize(340, 600)
	return w, c, Th, page
end

test("v3 layout: a column whose part asks for another height each time is laid out a few times in a frame, not for ever", function()
	local w, c, Th, page = world()
	local head = c.env.CreateFrame("Frame", nil, page)
	head:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	head:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
	head:SetHeight(10)
	local col, asked = Th.Column(head, { pad = 0 }), 0
	local part = c.env.CreateFrame("Frame", nil, col.body)
	function part.Fit(self, wide)
		asked = asked + 1
		local high = asked % 2 == 0 and 40 or 60
		self:SetSize(wide, high)
		return high
	end
	col:Add(part)
	function col.onHeight(_, full) head:SetHeight(full) end
	col:Layout()
	local n = Late.tell(c, 1000)
	ok(n < 60, n .. " sizes told")
	ok(asked < 60, asked .. " times asked")
	-- a part that settles is laid out at the next frame's change of size as ever
	function part.Fit(self, wide) self:SetSize(wide, 80) return 80 end
	w:advance(0.05)
	page:SetWidth(300)
	Late.tell(c, 1000)
	eq(head:GetHeight(), 80)
	eq(part:GetWidth(), 300)
	eq(#w.errors, 0)
	T.clean(w)
end)

-- fn as the game ends it when it runs too long: the stop goes through every W.Safe
local function brokenOff(c, fn, ...)
	local safe = c.W.Safe
	c.W.Safe = function(_, one, ...) return true, one(...) end
	eq(pcall(fn, ...), false, "it was broken off")
	c.W.Safe = safe
end

local function rows(c, Th, page, control)
	local l = Th.List(page, { scroll = false, gap = "gap.small", fields = { "high" }, build = function(host)
		local row = c.env.CreateFrame("Frame", nil, host)
		function row.Fit(self, wide)
			if control.stop and self.wuberShown.high == control.stop then error("script ran too long", 0) end
			self:SetSize(wide, self.wuberShown.high)
			return self.wuberShown.high
		end
		return row
	end, paint = function() end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(300)
	return l
end
local function items(...)
	local out = {}
	for i, high in ipairs({ ... }) do out[i] = { id = "row" .. high, high = high } end
	return out
end

test("v3 layout: a list that is asked to lay itself out while it takes in new items shows no row of the old ones", function()
	local w, c, Th, page = world()
	local during
	local l = Th.List(page, { scroll = false, gap = "gap.small", fields = { "high" }, build = function(host)
		local row = c.env.CreateFrame("Frame", nil, host)
		function row.Fit(self, wide) self:SetSize(wide, self.wuberShown.high) return self.wuberShown.high end
		return row
	end, paint = function(row) if during then during(row) end end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(300)
	l:Set(items(20, 21, 22, 23, 24, 25, 26))
	during = function() l:Again() end -- (the game tells a row's button its new width, and the row is taller now)
	for _, highs in ipairs({ { 30, 31, 22 }, { 40, 41, 42, 43, 44 }, { 20 } }) do
		eq(l:Set(items(unpack(highs))), #highs)
		local shown = {}
		for _, row in ipairs({ l.content:GetChildren() }) do if row:IsShown() then shown[#shown + 1] = row end end
		eq(#shown, #highs, "rows on the screen")
		for _, high in ipairs(highs) do ok(l:Row("row" .. high):IsShown(), "row " .. high) end
	end
	eq(#w.errors, 0)
	T.clean(w)
end)

test("v3 layout: a list whose layout was broken off lays its rows out at the next redraw, none over another", function()
	local w, c, Th, page = world()
	local control = {}
	local l = rows(c, Th, page, control)
	l:Set(items(20, 21, 22, 23, 24))
	control.stop = 32
	brokenOff(c, l.Set, l, items(30, 31, 32, 22, 24)) -- (at the third row)
	control.stop = nil
	w:advance(0.25)
	eq(l:Set(items(30, 31, 32, 22, 24)), 5)
	local gap, y = Th.Look("gap.small"), 0
	for _, high in ipairs({ 30, 31, 32, 22, 24 }) do
		local row = l:Row("row" .. high)
		ok(row and row:IsShown(), "row " .. high .. " is there")
		ok(math.abs(l:GetTop() - row:GetTop() - y) < 0.5, "row " .. high .. " stands at " .. (l:GetTop() - row:GetTop()) .. ", not at " .. y)
		y = y + high + gap
	end
	ok(math.abs(l:GetHeight() - (y - gap)) < 0.5, "the list's height")
	T.clean(w)
end)

test("v3 layout: a list broken off while its items were taken in shows every item of the next one", function()
	local w, c, Th, page = world()
	local l = rows(c, Th, page, {})
	l:Set(items(20, 21))
	local changed = Th.Changed
	Th.Changed = function() error("script ran too long", 0) end
	brokenOff(c, l.Set, l, items(30, 31, 32))
	Th.Changed = changed
	w:advance(0.25)
	eq(l:Set(items(30, 31, 32)), 3)
	eq(l:Row("row20"), nil)
	for _, high in ipairs({ 30, 31, 32 }) do ok(l:Row("row" .. high), "row " .. high) end
	T.clean(w)
end)

test("v3 layout: a column whose layout was broken off is laid out at the next one", function()
	local w, c, Th, page = world()
	local col, stop = Th.Column(page, { pad = 0 }), true
	local part = c.env.CreateFrame("Frame", nil, col.body)
	function part.Fit(self, wide)
		if stop then error("script ran too long", 0) end
		self:SetSize(wide, 50)
		return 50
	end
	col:Add(part)
	brokenOff(c, col.Layout, col)
	stop = false
	w:advance(0.25)
	local _, full = col:Layout()
	eq(full, 50)
	eq(part:GetHeight(), 50)
	T.clean(w)
end)
