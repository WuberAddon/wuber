-- Module: Theme.Flow
-- Purpose: rows that flow (text fit, group 4): the parts of a row are placed from each other's edges, never at a typed
--   offset; a row too narrow for its parts goes on to a second line and tells its parent its new height, or shares its
--   width by what each part needs. Widths are the words' own (T.FitWidth: the game's measure with the kit's margin), so
--   a longer language, or the client's own font (Russian, Korean, Chinese), moves the parts instead of cutting the words.
--   Three plans that only compute (T.FlowPlan, T.FlowShare, T.FlowSpread) and a frame that lays its parts out (T.Flow).
--   (3.0.0) The one measuring rule, part:Fit(width) -> height, for words and any other part (T.FitPart), and the rows and
--   grids of T.Column (Theme.Stack), which follow it.
-- API: T.FLOW, T.FlowNeed, T.FlowPlan, T.FlowShare, T.FlowSpread, T.FitPart, T.Flow, Flow:Add, Flow:Clear, Flow:Layout
-- Internals: Mod.Size, Mod.mark, Mod.SetOnce, Mod.WIDE, Mod.TALL, Mod.Give, Mod.TakeBack, Mod.IsWords, Mod.FitOf, Mod.Steady (3.0.0), Mod.Measure, Mod.Need,
--   Mod.Take, Mod.Row, Mod.Grid (all for Theme.Stack)
-- Uses: Theme.Tokens, Theme.Forms (T.PlaceOnce)
-- Later: (none)
-- Events: listens login, FONT_READY, TEXT_SCALE; fires (none)
-- Standalone: no
-- Test: tests/theme/flow_test.lua, tests/v3_foundation/layout_*_test.lua
-- From: (new in 2.6.0; design 4597, migration plan row 4)
--
local _, W = ...
local Mod = W.Module("Theme.Flow", { "Theme.Tokens", "Theme.Forms" })

local T = W.Theme
local Try = T.Try

local function num(v)
	v = tonumber(v)
	if v == nil or v ~= v then return nil end
	return v
end

-- Mod.Size(v[, usual]) -> a number: a size of the look table by its name ("gap.big"), a number as it is, nil: the usual name.
local function size(v, usual)
	if v == nil then v = usual end
	if type(v) ~= "string" then return num(v) or 0 end
	return num(T.Look(v)) or 0
end
Mod.Size = size

-- gap: between two parts of a line; line: between two lines (both from the look table); edge: the least room left at
-- either end of a spread row
T.FLOW = setmetatable({ edge = 3 }, { __index = function(_, k)
	if k == "gap" then return size("gap.usual") elseif k == "line" then return size("gap.small") end
end })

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
-- (3.0.0) The one measuring rule: a part takes a width and answers how tall it is with its real words
---------------------------------------------------------------------------

-- Mod.mark counts everything after which words measure differently or parts are drawn differently: another theme or look,
-- another size of the window, a font that arrived late. Whatever was measured or drawn under an older mark is done again.
Mod.mark = 0
local function turned() Mod.mark = Mod.mark + 1 end
W.Listen("FONT_READY", turned)
W.Listen("TEXT_SCALE", turned)
W.OnLogin(function() T.OnTheme(Mod, turned) end) -- (T.OnTheme: a theme, the colour-blind switch and a look)

-- a width or height is only written when it is another one -> whether it was
local function setOnce(r, set, get, v)
	local now = num(r[get](r))
	if now and math.abs(now - v) < 0.01 then return false end
	r[set](r, v)
	return true
end
Mod.SetOnce = setOnce

-- A part's own size. Whoever stretches or squeezes a part writes down on the part itself what it gave it and what it had before,
-- so that the next one that holds it (another row, the same column after a Clear) does not take the given size for its own. A
-- size somebody else sets is its own from then on.
local WIDE = { get = "GetWidth", set = "SetWidth", own = "wuberOwnW", given = "wuberGivenW" }
local TALL = { get = "GetHeight", set = "SetHeight", own = "wuberOwnH", given = "wuberGivenH" }
Mod.WIDE, Mod.TALL = WIDE, TALL

local function ownSide(part, side)
	local now, given = num(part[side.get](part)) or 0, part[side.given]
	if given and math.abs(now - given) < 0.5 then return part[side.own] end
	return now
end
local function give(part, side, v)
	part[side.own], part[side.given] = ownSide(part, side), v
	return setOnce(part, side.set, side.get, v)
end
-- v: its own size there. Only a part that had been given another is set.
local function takeBack(part, side, v)
	if not part[side.given] then return end
	part[side.own], part[side.given] = nil, nil
	setOnce(part, side.set, side.get, v)
end
Mod.Give, Mod.TakeBack = give, takeBack

-- what kind of part: words (a font string), one that measures itself (Fit is a field its maker gave it), or a plain frame
local function isWords(r)
	local words = rawget(r, "wuberWords") -- (what a part is never changes: it is asked once, not at every measure)
	if words == nil then
		words = r:GetObjectType() == "FontString"
		r.wuberWords = words
	end
	return words
end
local function fitOf(r) return rawget(r, "Fit") end
Mod.IsWords, Mod.FitOf = isWords, fitOf

local CJK = "[\227-\233\239]" -- Chinese and Japanese: written without spaces, a line may end after any character

-- a label that was drawn smaller for one long word (fitWords) gets its own size back, unless its page picked another since: then
-- the font was set once more, maybe at the very size it was drawn in (fs.wuberPicked counts)
local function ownSize(fs, m)
	if m.own then
		if fs.wuberPicked == m.picked then T.SetFont(fs, m.own, fs.wuberWeight) end
		m.own, m.base, m.width = nil, fs.wuberBase, nil
	end
end

-- (3.0.0) Mod.Steady(true) .. Mod.Steady(): a page that lays itself out more than once in one go. No label gets another parent or scale
-- in between, so each is asked for its scale once. (An error in between can't leave it on: it is over with the frame.)
local steady, steadyAt
function Mod.Steady(on) steady, steadyAt = on and {} or nil, GetTime() end
local function scaleOf(fs)
	local kept = steady and steadyAt == GetTime() and steady or nil
	local scale = kept and kept[fs]
	if not scale then
		local parent = fs:GetParent()
		scale = parent and parent:GetEffectiveScale() or 1
		if kept then kept[fs] = scale end
	end
	return scale
end

-- What a label measured is kept on the label (fs.wuberMeasure) and stands until its words, size, weight, scale or font
-- are others. T.textEpoch: every text refresh sets words again, so they are asked again too.
local function memo(fs)
	local text = fs:GetText()
	text = type(text) == "string" and text:find("%S") and text or ""
	local scale = scaleOf(fs)
	local m = fs.wuberMeasure
	if not m then
		m = {}
		fs.wuberMeasure = m
	end
	if m.text ~= text or m.base ~= fs.wuberBase or m.weight ~= fs.wuberWeight or m.own and m.picked ~= fs.wuberPicked or m.scale ~= scale or m.mark ~= Mod.mark
		or m.epoch ~= T.textEpoch then
		ownSize(fs, m)
		m.text, m.base, m.weight, m.scale, m.mark, m.epoch = text, fs.wuberBase, fs.wuberWeight, scale, Mod.mark, T.textEpoch
		m.need, m.width = nil, nil
	end
	return m
end

-- the longest word and its width (Inter's by the width table; the game's own answer in any other font)
local function longestWord(fs, text)
	local word, far = "", 0
	if text:find("|", 1, true) then -- (a picture is no word, and its path may hold spaces)
		text = text:gsub("|T.-|t", "WW"):gsub("|A.-|a", "WW"):gsub("|n", "\n")
	end
	for w in text:gmatch("%S+") do
		local n = T.MeasureText(w, fs.wuberBase or "body", fs.wuberWeight)
		if n > far then word, far = w, n end
	end
	if T.poppins == false or fs.wuberFace or not fs.wuberBase then far = T.GameWidth(fs, word) end
	return word, far
end

-- a word wider than the room: the game would end it in "...", however many lines there are. The game is only believed for
-- a word that is at least close: right after a change its answer can still be the old one.
local function wordTooWide(fs, text, width)
	if text:find(CJK) then return false end
	local _, far = longestWord(fs, text)
	return far > width or (far * 1.1 > width and Try(fs, "IsTruncated") == true)
end

-- Words wrap at the width and are as tall as the game draws them: a label gets no height of its own (and one that had been
-- given one gets that of its words), so no line can be cut.
-- One word wider than the whole room is the only thing drawn smaller, and only as far as it must (a long German word in a
-- title); at the smallest size it breaks inside the word.
local function fitWords(fs, width)
	local m = memo(fs)
	if m.text == "" then return 0 end
	if m.width == width and (fs.wuberRoom == nil or fs.wuberRoom == width) then return m.height end
	ownSize(fs, m)
	m.width = width
	if type(fs.SetPara) == "function" then -- (T.Para measures itself)
		fs.paraW = width
		fs:SetWidth(width)
		m.height = math.ceil(num(fs:SetPara(m.text)) or 0)
		return m.height
	end
	if not m.wraps then
		m.wraps = true
		m.fixed = math.abs((num(fs:GetHeight()) or 0) - (num(fs:GetStringHeight()) or 0)) > 1
		fs.wuberLines, fs.wuberShrinkFirst = nil, nil
		if (num(Try(fs, "GetMaxLines")) or 0) > 0 then fs:SetMaxLines(0) end
		fs:SetWordWrap(true)
		Try(fs, "SetJustifyV", "TOP")
	end
	if m.fixed then fs:SetHeight(2000) end
	local free = m.text:find(CJK) ~= nil
	Try(fs, "SetNonSpaceWrap", free)
	fs:SetWidth(width)
	while wordTooWide(fs, m.text, width) do
		local next
		for _, px in ipairs(T.SCALE) do
			if fs.wuberBase and px < fs.wuberBase then next = px end
		end
		if not next then
			if not free then Try(fs, "SetNonSpaceWrap", true) end
			break
		end
		m.own = m.own or fs.wuberBase
		T.SetFont(fs, next, fs.wuberWeight)
		m.base, m.weight, m.picked = fs.wuberBase, fs.wuberWeight, fs.wuberPicked
	end
	local h, lines = num(fs:GetStringHeight()) or 0, num(Try(fs, "GetNumLines")) or 1
	-- no answer from the game: its font is still loading. The font table's guess stands in until FONT_READY
	if h <= 0 then lines = T.ParaLines(m.text, fs.wuberBase or "body", fs.wuberWeight, width) end
	if fs.wuberBase then h = math.max(h, T.TextHeight(fs, lines)) end
	m.height = math.ceil(h - 0.01)
	if m.fixed then fs:SetHeight(m.height) end
	return m.height
end

-- Mod.Measure(part, width) -> the height it asks for at this width. A frame that had been stretched still stands as tall as it
-- was given: who measures it gives it a height (Mod.Give) or its own back (Mod.TakeBack).
local function measured(part, width)
	if isWords(part) then return fitWords(part, width) end
	local fit = fitOf(part)
	if not fit then
		give(part, WIDE, width)
		return ownSide(part, TALL)
	end
	local own = ownSide(part, WIDE)
	local ran, h = W.Safe("T.Column", fit, part, width)
	part[WIDE.own], part[WIDE.given] = own, num(part:GetWidth())
	h = ran and num(h)
	return h and math.max(0, h) or ownSide(part, TALL)
end
Mod.Measure = measured

-- T.FitPart(part, width) -> height: the measuring rule for any part. Words wrap; a part with Fit is asked; any other frame
-- takes the width and keeps its own height. What did not change is not measured or set again.
function T.FitPart(part, width)
	local h = measured(part, width)
	if not isWords(part) then takeBack(part, TALL, h) end
	return h
end

-- Mod.Need(part) -> the width the part asks for, and the least it can do with. Words: on one line, and their longest word. Any
-- other part: part.flowNeed (T.FlowNeed) or its own width, and part.flowMin (a number, or a function of the part; none: it is
-- never squeezed).
local function needOf(part)
	if isWords(part) then
		local m = memo(part)
		if m.text == "" then return 0, 0 end
		if not m.need then
			ownSize(part, m)
			local need = 0
			for line in m.text:gsub("|n", "\n"):gmatch("[^\n]+") do need = math.max(need, T.FitWidth(part, line)) end
			m.need = math.ceil(need)
			m.min = m.text:find(CJK) and 3 * T.DrawnSize(part.wuberBase or "body")
				or math.ceil(T.FitWidth(part, (longestWord(part, m.text))))
			m.min = math.min(m.min, m.need)
		end
		return m.need, m.min
	end
	local need = part.flowNeed ~= nil and T.FlowNeed(part) or ownSide(part, WIDE)
	local least = part.flowMin
	if type(least) == "function" then
		local _, n = W.Safe("T.Column", least, part)
		least = n
	end
	least = math.ceil((num(least) or need) - 0.01)
	return math.max(math.ceil(need - 0.01), least), least
end
Mod.Need = needOf

-- no part at all, or one the game protects: an error at the page's own line (level: how far up that is)
local function check(part, level)
	if type(part) ~= "table" or type(part.SetPoint) ~= "function" then
		error("T.Column: a part is a frame, a picture or words", level)
	end
	if Try(part, "IsProtected") == true then
		error("T.Column: a protected button never stands in a column (UI.Slot lays it over the drawn one)", level)
	end
end

-- Mod.Take(part, holder, frame): a part stands in one place. It leaves the column, row or grid it stood in and becomes a child
-- of frame; the holder places it. A single point it had in this same frame stands until then: a column that has to wait in a
-- fight keeps its parts on screen. A part whose maker gave it part:Stands() is told so (a button sets its flowNeed and
-- flowMin there).
function Mod.Take(part, holder, frame)
	check(part, 4)
	if part.wuberIn then part.wuberIn:Drop(part) end
	part.wuberIn, part.wuberAt = holder, frame
	local moved = part:GetParent() ~= frame
	if moved then part:SetParent(frame) end
	if moved or (num(part:GetNumPoints()) or 0) > 1 then part:ClearAllPoints() end
	if rawget(part, "Stands") then part:Stands() end
end

local function dropFrom(list, part)
	for i = #list, 1, -1 do
		if list[i].part == part then table.remove(list, i) end
	end
	part.wuberIn = nil
end

-- What each shown part of a row or a grid asks for, kept in its entry; self.stale when any of it changed (until the next
-- Fit). A filling part keeps its place without words too: what stands beside it must not jump.
local function askAll(self)
	for _, e in ipairs(self.parts) do
		local on, need, min = e.part:IsShown() and true or false, 0, 0
		if on then need, min = needOf(e.part) end
		if need <= 0 and not e.o.fill then on = false end
		if e.on ~= on or e.need ~= need or e.min ~= min then
			e.on, e.need, e.min, self.stale = on, need, min, true
		end
	end
end

local function widest(parts, field)
	local n = 0
	for _, e in ipairs(parts) do if e.on then n = math.max(n, e[field]) end end
	return n
end

-- the end of a Fit: the frame takes its size, and its maker is told when the height is another
local function sized(self, width, height)
	setOnce(self, "SetWidth", "GetWidth", width)
	setOnce(self, "SetHeight", "GetHeight", math.max(1, height))
	local was = self.height
	self.height = height
	if was ~= height and type(self.onHeight) == "function" then W.Safe("T.Flow onHeight", self.onHeight, self, height) end
	return height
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
-- gap (T.FLOW.gap), lineGap (T.FLOW.line), align ("LEFT" or "RIGHT"), onHeight (fn(flow, height)). (In a T.Column a row is c:Row.)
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

---------------------------------------------------------------------------
-- (3.0.0) Rows and grids of a T.Column
---------------------------------------------------------------------------

local Row = {}

-- One line of a row, parts from..to: each has the width it can't go under (e.w). What is left goes first to the parts that
-- need more, the smallest want first, and the rest to the part that fills; without one the line stands at self.align.
local function shareLine(self, on, from, to, width, gap)
	local spare, fill, wants = width - gap * (to - from), nil, {}
	for i = from, to do
		local e = on[i]
		spare = spare - e.w
		if e.o.fill then fill = e end
		wants[#wants + 1] = e.o.fill and 0 or math.max(0, math.min(e.need, width) - e.w)
	end
	spare = math.max(0, spare)
	local more, fits = T.FlowShare(wants, spare)
	for i = from, to do
		local extra = fits and wants[i - from + 1] or more[i - from + 1]
		on[i].w = on[i].w + extra
		spare = spare - extra
	end
	if fill then fill.w, spare = fill.w + spare, 0 end
	local x = (self.align == "RIGHT" and spare) or (self.align == "CENTER" and math.floor(spare / 2)) or 0
	for i = from, to do
		on[i].x = x
		x = x + on[i].w + gap
	end
end

-- the least a part gets on a line of this width. Words that fill are not squeezed into less than a third of it, and words
-- that need no more than half of it stay on one line (a price): both go on to the next line first. self.breaks: every part does.
local function leastOf(self, e, width)
	if e.o.fill then return math.max(e.min, math.min(e.need, width / 3)) end
	if self.breaks or (e.need <= width / 2 and isWords(e.part)) then return e.need end
	return e.min
end

-- which part stands on which line, and how wide. A row keeps its parts side by side for as long as every word fits: the
-- widest wrap first.
local function arrange(self, width, gap)
	local on, asks = {}, {}
	for _, e in ipairs(self.parts) do
		if e.on then
			on[#on + 1] = e
			e.w = math.floor(math.min(leastOf(self, e, width), width))
			asks[#on] = e.w
		end
	end
	local places, lines = T.FlowPlan(asks, width, { gap = gap })
	local from = 1
	while from <= #on do
		local to = from
		while on[to + 1] and places[to + 1].line == places[from].line do to = to + 1 end
		shareLine(self, on, from, to, width, gap)
		for i = from, to do on[i].line = places[from].line end
		from = to + 1
	end
	self.lines = lines
end

-- row:Fit(width) -> height: the measuring rule for a row. Every part is measured at the width it gets, so words wrap beside
-- each other; the parts keep their order whatever the align. Nothing changed: nothing is done.
function Row.Fit(self, width)
	width = math.floor((num(width) or 0) + 0.05)
	askAll(self)
	local moved = self.stale or self.fitW ~= width or self.fitMark ~= Mod.mark
	local gap = size(self.gapName, "gap.usual")
	if moved then arrange(self, width, gap) end
	for _, e in ipairs(self.parts) do
		if e.on then
			local part, words = e.part, isWords(e.part)
			local h
			if e.o.fill or words or fitOf(part) or part.flowMin ~= nil then
				h = measured(part, e.w)
			else -- (a plain frame stands at its own size)
				h = ownSide(part, TALL)
				takeBack(part, WIDE, ownSide(part, WIDE))
			end
			if not words then takeBack(part, TALL, h) end
			if e.h ~= h then e.h, moved = h, true end
		end
	end
	if not moved then return self.height end
	self.fitW, self.fitMark, self.stale = width, Mod.mark, nil
	local tall = self.tall or {}
	self.tall = tall
	for l = 1, math.max(1, self.lines) do tall[l] = 0 end
	for _, e in ipairs(self.parts) do
		if e.on then tall[e.line] = math.max(tall[e.line], math.ceil(e.h)) end
	end
	local y, line = 0, 1
	for _, e in ipairs(self.parts) do
		if e.on then
			if e.line ~= line then
				if tall[line] > 0 then y = y + tall[line] + gap end
				line = e.line
			end
			T.PlaceOnce(e.part, "TOPLEFT", self, "TOPLEFT", e.x, -(y + math.floor((tall[line] - e.h) / 2)))
		end
	end
	return sized(self, width, y + tall[line])
end

function Row.Drop(self, part)
	dropFrom(self.parts, part)
	self.stale = true
end

-- what a row asks for inside another row: all its parts on one line, and its widest word
function Row.flowNeed(self)
	askAll(self)
	local n, gap = 0, size(self.gapName, "gap.usual")
	for _, e in ipairs(self.parts) do if e.on then n = n + (n > 0 and gap or 0) + e.need end end
	return n
end
function Row.flowMin(self)
	askAll(self)
	return widest(self.parts, "min")
end

-- equal cells in lines
local Grid = {}

-- how many cells stand side by side: as many as were asked for, fewer when a word would not fit its cell. When it has to
-- be fewer, no part is left alone on the last line if one less still avoids it (four go two and two, not three and one).
local function cellsFor(self, width, gap)
	local count = 0
	for _, e in ipairs(self.parts) do if e.on then count = count + 1 end end
	local want = math.max(1, math.min(self.cols, count))
	local min, n = widest(self.parts, "min"), want
	while n > 1 and math.floor((width - gap * (n - 1)) / n) < min do n = n - 1 end
	if n < want and n > 2 and count % n == 1 and count % (n - 1) ~= 1 then n = n - 1 end
	return n
end

function Grid.Fit(self, width)
	width = math.floor((num(width) or 0) + 0.05)
	askAll(self)
	local moved = self.stale or self.fitW ~= width or self.fitMark ~= Mod.mark
	local gap = size(self.gapName, "gap.usual")
	if moved then
		self.across = cellsFor(self, width, gap)
		self.cell = math.floor((width - gap * (self.across - 1)) / self.across)
	end
	for _, e in ipairs(self.parts) do
		if e.on then
			local h = math.ceil(measured(e.part, self.cell))
			if e.h ~= h then e.h, moved = h, true end
		end
	end
	if moved then
		self.fitW, self.fitMark, self.stale = width, Mod.mark, nil
		local y, tall, at, first = 0, 0, 0, 1
		local function line(last) -- the cells of one line are as tall as its tallest
			for i = first, last do if self.parts[i].on then self.parts[i].tall = tall end end
			y, first = y + tall, last + 1
		end
		for i, e in ipairs(self.parts) do
			if e.on then
				if at == self.across then
					line(i - 1)
					y, tall, at = y + gap, 0, 0
				end
				T.PlaceOnce(e.part, "TOPLEFT", self, "TOPLEFT", at * (self.cell + gap), -y)
				tall, at = math.max(tall, e.h), at + 1
			end
		end
		line(#self.parts)
		sized(self, width, y)
	end
	for _, e in ipairs(self.parts) do
		if e.on and not isWords(e.part) then give(e.part, TALL, math.max(1, e.tall)) end
	end
	return self.height
end

Grid.Drop = Row.Drop
Grid.flowMin = Row.flowMin
function Grid.flowNeed(self)
	askAll(self)
	return widest(self.parts, "need") * self.cols + size(self.gapName, "gap.usual") * (self.cols - 1)
end

-- in use: it stands in a column (a row in a row: that one does)
local function inUse(row)
	local at = row.wuberIn
	while at and not at.main do at = at.wuberIn end
	return at ~= nil
end

-- The row (or grid) of this column that is used for these parts: the one that was made of them (row.made), else, after Clear, one
-- that was made of some of them (a row whose parts differ by state). The game never takes a frame back, so a page that is put
-- together again at every redraw must not make new ones. nil: a new one is needed.
local function standing(col, kind, parts)
	local some
	for _, row in ipairs(col.rows) do
		if row.kind == kind then
			local free, same, shares = not inUse(row), #row.made == #parts, false
			for i, part in ipairs(parts) do
				if row.made[i] ~= part then same = false end
				for _, had in ipairs(row.made) do shares = shares or had == part end
			end
			if same and (free or #parts > 0) then return row end
			if free and shares then some = some or row end
		end
	end
	return some
end

-- a row or a grid of these parts, added to the column
local function rowOf(col, kind, methods, parts)
	-- every part is looked at before one is moved: after an error all of them stand where they stood
	local n, named = 0, {}
	for _ in pairs(parts) do n = n + 1 end
	for i = 1, n do
		if parts[i] == nil then error("T.Column: the parts of a " .. kind .. " are a list without holes, and number " .. i .. " is nil", 4) end
		check(parts[i], 5)
		named[parts[i]] = true
	end
	local row = standing(col, kind, parts)
	if not row then
		row = CreateFrame("Frame", nil, col.body)
		row:SetSize(1, 1)
		for k, v in pairs(methods) do row[k] = v end
		row.kind, row.parts, row.made = kind, {}, {}
		col.rows[#col.rows + 1] = row
	end
	col:Add(row) -- (first: it may go into one that it held itself until now)
	local stand, same = #row.parts == n, #row.made == n
	for i = 1, n do
		stand, same = stand and row.parts[i].part == parts[i], same and row.made[i] == parts[i]
	end
	if not same then
		row.made = {}
		for i = 1, n do row.made[i] = parts[i] end
		row:Show() -- (its page may have hidden it when it was a row of others)
	end
	if stand then return row end
	for i = #row.parts, 1, -1 do
		local part = row.parts[i].part
		if not named[part] then
			row:Drop(part)
			col.gone[part] = true
		end
	end
	for _, part in ipairs(parts) do
		Mod.Take(part, row, row)
		row.parts[#row.parts + 1] = { part = part, o = {} }
	end
	return row
end

-- Mod.Row(col, parts, opts) -> row, the column's last part now. opts: gap, fill (the part that takes the rest of its line),
-- breaks, align ("LEFT", "CENTER", "RIGHT").
function Mod.Row(col, parts, opts)
	local row = rowOf(col, "row", Row, parts)
	row.gapName, row.align, row.breaks, row.stale = opts.gap, opts.align, opts.breaks and true or false, true
	for _, e in ipairs(row.parts) do e.o.fill = e.part == opts.fill end
	return row
end

-- Mod.Grid(col, parts, opts) -> grid, the column's last part now. opts: cols (how many side by side, 2), gap.
function Mod.Grid(col, parts, opts)
	local grid = rowOf(col, "grid", Grid, parts)
	grid.cols, grid.gapName, grid.stale = math.max(1, num(opts.cols) or 2), opts.gap, true
	return grid
end
