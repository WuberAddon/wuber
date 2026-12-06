-- Module: Theme.Flow
-- Purpose: rows that flow (text fit, group 4): the parts of a row are placed from each other's edges, never at a typed
--   offset; a row too narrow for its parts goes on to a second line and tells its parent its new height, or shares its
--   width by what each part needs. Widths are the words' own (T.FitWidth: the game's measure with the kit's margin), so
--   a longer language, or the client's own font (Russian, Korean, Chinese), moves the parts instead of cutting the words.
--   Three plans that only compute (T.FlowPlan, T.FlowShare, T.FlowSpread) and a frame that lays its parts out (T.Flow).
-- API: T.FLOW, T.FlowNeed, T.FlowPlan, T.FlowShare, T.FlowSpread, T.Flow, Flow:Add, Flow:Clear, Flow:Layout
-- Internals: (none)
-- Uses: Theme.Tokens
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/theme/flow_test.lua
-- From: (new in 2.6.0; design 4597, migration plan row 4)
--
local _, W = ...
local Mod = W.Module("Theme.Flow", { "Theme.Tokens" })

local T = W.Theme
local Try = T.Try

-- gap: between two parts of a line; line: between two lines; edge: the least room left at either end of a spread row
T.FLOW = { gap = 8, line = 4, edge = 3 }

local function num(v)
	v = tonumber(v)
	if v == nil or v ~= v then return nil end
	return v
end

-- T.FlowNeed(part) -> the width a part asks for: a number as it is; part.flowNeed (a number, or a function of the part);
-- a label (a font string) its words' own width (T.FitWidth, the game's measure); any other frame its width now.
function T.FlowNeed(part)
	if type(part) == "number" then return part end
	if type(part) ~= "table" then return 0 end
	local own = part.flowNeed
	if type(own) == "function" then
		local ok, n = pcall(own, part)
		return ok and num(n) or 0
	end
	if num(own) then return num(own) end
	if type(part.GetStringWidth) == "function" then
		local text = part.wuberText or Try(part, "GetText") or ""
		if text == "" then return 0 end
		if type(T.FitWidth) == "function" and part.wuberBase then
			local ok, n = pcall(T.FitWidth, part, text)
			if ok and num(n) then return math.ceil(n) end
		end
		return math.ceil((num(Try(part, "GetStringWidth")) or 0) * ((T.FIT and T.FIT.margin) or 1.08))
	end
	return num(Try(part, "GetWidth")) or 0
end

-- T.FlowPlan(widths, room, opts) -> places, lines: each part goes after the one before it (opts.gap between), and onto a
-- new line when it would pass room (or when opts.breaks[i] says so). A part wider than the whole room gets the room
-- (its label wraps or takes a smaller size inside it). places[i] = { x, line, w }; lines = how many lines it took.
function T.FlowPlan(widths, room, opts)
	opts = opts or {}
	local gap = num(opts.gap) or T.FLOW.gap
	local breaks = opts.breaks or {}
	room = num(room) or 0
	local places, x, line = {}, 0, 1
	for i, w in ipairs(widths) do
		w = math.max(0, math.min(num(w) or 0, room))
		if x > 0 and (x + w > room or breaks[i]) then
			line, x = line + 1, 0
		end
		places[i] = { x = x, line = line, w = w }
		x = x + w + gap
	end
	return places, (#widths > 0) and line or 0
end

-- T.FlowShare(needs, total, opts) -> widths, fits: the parts of one line share total (less opts.gap between them) by
-- what each needs: each gets its need and the rest is shared evenly. When the line is too narrow for all of them, the
-- smaller needs are met first and the widest share what is left (fits = false: the caller lays them on two lines).
function T.FlowShare(needs, total, opts)
	opts = opts or {}
	local n = #needs
	local gap = num(opts.gap) or 0
	local room = (num(total) or 0) - gap * math.max(0, n - 1)
	local sum = 0
	for i = 1, n do sum = sum + (num(needs[i]) or 0) end
	local widths = {}
	if n == 0 then return widths, true end
	if sum <= room then
		for i = 1, n do widths[i] = math.floor((num(needs[i]) or 0) + (room - sum) / n) end
		return widths, true
	end
	local order, left = {}, room
	for i = 1, n do order[i] = i end
	table.sort(order, function(a, b) return (num(needs[a]) or 0) < (num(needs[b]) or 0) end)
	for k, i in ipairs(order) do
		local w = math.floor(math.min(num(needs[i]) or 0, left / (n - k + 1)))
		widths[i] = w
		left = left - w
	end
	return widths, false
end

-- T.FlowSpread(widths, centres, opts) -> moves, fits: words that stand under fixed points (a stepper's nodes) move apart
-- until each keeps opts.gap from the next and opts.edge from the ends of opts.lo .. opts.hi; a left pass pushes words
-- right, a right pass pulls them back. moves[i] is how far word i moves from its point (0 when it already has room);
-- fits = false when the words together are wider than the row (the caller gives them two lines).
function T.FlowSpread(widths, centres, opts)
	opts = opts or {}
	local gap = num(opts.gap) or T.FLOW.gap
	local edge = num(opts.edge) or T.FLOW.edge
	local lo, hi = (num(opts.lo) or 0) + edge, (num(opts.hi) or math.huge) - edge
	local n, half, c = #widths, {}, {}
	local sum = 0
	for i = 1, n do
		half[i] = math.ceil((num(widths[i]) or 0) / 2)
		c[i] = num(centres[i]) or 0
		sum = sum + 2 * half[i]
	end
	for i = 1, n do
		local low = i == 1 and (lo + half[i]) or (c[i - 1] + half[i - 1] + gap + half[i])
		if c[i] < low then c[i] = low end
	end
	for i = n, 1, -1 do
		local high = i == n and (hi - half[i]) or (c[i + 1] - half[i + 1] - gap - half[i])
		if c[i] > high then c[i] = high end
	end
	local moves = {}
	for i = 1, n do moves[i] = c[i] - (num(centres[i]) or 0) end
	local fits = sum + gap * math.max(0, n - 1) <= hi - lo
	return moves, fits
end

---------------------------------------------------------------------------
-- T.Flow: a frame that lays its parts out in lines
---------------------------------------------------------------------------

local Flow = {}

-- flow:Add(part, opts) -> part: opts.need (a number or function: the width it asks for; default T.FlowNeed), opts.fill
-- (the part takes the rest of its line), opts.newline (it starts a line), opts.h (its height; default its own).
function Flow.Add(self, part, opts)
	self.parts[#self.parts + 1] = { part = part, o = opts or {} }
	return part
end

function Flow.Clear(self)
	self.parts = {}
end

local function shown(part)
	if type(part.IsShown) ~= "function" then return true end
	return Try(part, "IsShown") ~= false
end

-- flow:Layout(width) -> height, lines: places every shown part from the flow's top left (opts.align "RIGHT": each line
-- ends at the right edge, the first part rightmost), each line as tall as its tallest part and its parts centred on it.
-- The flow takes the height, and opts.onHeight(flow, height) runs when that height changed.
function Flow.Layout(self, width)
	width = num(width) or self.width or num(Try(self, "GetWidth")) or 0
	self.width = width
	local list, widths, breaks = {}, {}, {}
	for _, e in ipairs(self.parts) do
		if shown(e.part) then
			list[#list + 1] = e
			local need = e.o.need
			if type(need) == "function" then
				local ok, v = pcall(need, e.part)
				need = ok and num(v) or 0
			end
			widths[#list] = num(need) or T.FlowNeed(e.part)
			breaks[#list] = e.o.newline and true or nil
		end
	end
	local places, lines = T.FlowPlan(widths, width, { gap = self.gap, breaks = breaks })
	-- a filling part takes what its line leaves
	for i, e in ipairs(list) do
		if e.o.fill then
			local last = places[i].x + places[i].w
			for j = i + 1, #list do
				if places[j].line == places[i].line then last = places[j].x + places[j].w end
			end
			places[i].w = places[i].w + math.max(0, width - last)
			for j = i + 1, #list do
				if places[j].line == places[i].line then places[j].x = places[j].x + (width - last) end
			end
		end
	end
	local tall, ends = {}, {}
	for i, e in ipairs(list) do
		local h = num(e.o.h) or num(Try(e.part, "GetHeight")) or 0
		local l = places[i].line
		tall[l] = math.max(tall[l] or 0, h)
		ends[l] = places[i].x + places[i].w
	end
	local top, y = {}, 0
	for l = 1, lines do
		top[l] = y
		y = y + (tall[l] or 0) + (l < lines and self.lineGap or 0)
	end
	for i, e in ipairs(list) do
		local p, part = places[i], e.part
		local h = num(e.o.h) or num(Try(part, "GetHeight")) or 0
		local x = p.x
		if self.align == "RIGHT" then x = width - p.x - p.w end
		if e.o.fill or e.o.size then Try(part, "SetWidth", p.w) end
		Try(part, "ClearAllPoints")
		Try(part, "SetPoint", "TOPLEFT", self, "TOPLEFT", x, -(top[p.line] + ((tall[p.line] or 0) - h) / 2))
	end
	self.lines = lines
	local was = self.height
	self.height = y
	Try(self, "SetHeight", math.max(1, y))
	if was ~= y and type(self.onHeight) == "function" then pcall(self.onHeight, self, y) end
	return y, lines
end

-- T.Flow(parent, opts) -> a frame whose parts (flow:Add) are laid out in lines by flow:Layout(width). opts: width,
-- gap (T.FLOW.gap), lineGap (T.FLOW.line), align ("LEFT" or "RIGHT"), onHeight (fn(flow, height)).
function T.Flow(parent, opts)
	opts = opts or {}
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(num(opts.width) or 1, 1)
	for k, v in pairs(Flow) do f[k] = v end
	f.parts, f.width = {}, num(opts.width)
	f.gap = num(opts.gap) or T.FLOW.gap
	f.lineGap = num(opts.lineGap) or T.FLOW.line
	f.align = opts.align or "LEFT"
	f.onHeight = opts.onHeight
	return f
end

Mod.Flow = Flow
