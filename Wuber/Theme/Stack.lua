-- Module: Theme.Stack
-- Purpose: T.Stack, a column whose items follow each other's real heights (text fit design 4597, group 5): a title may take
--   two lines and what lies below it starts at its real bottom, never at a typed offset that assumes one line. T.TextHeight
--   (the drawn height of a label's lines) and T.LineExtra (how much taller than one line it is now) are the measures it uses.
--   (3.0.0) T.Column, what every screen is laid out with: it gets parts in order and places them, with rows and grids, words
--   that wrap, a body that scrolls and a foot that is pinned. T.Changed, the redraw rule: has anything a part shows changed.
-- API: T.TextHeight, T.LineExtra, T.Stack, Stack:Add, Stack:Layout, Stack:Bottom, T.Changed, T.Forget, T.Column,
--   Column:Add, Column:Row, Column:Grid, Column:Blocks, Column:Foot, Column:Reveal, Column:InView, Column:Clear,
--   Column:Layout, Column:Fit
-- Internals: lineStep, isText, itemHeight, kindOf, differs, keep, flatten, putAway, measure, cueWords, lay, run
-- Uses: Theme.Tokens (T.DrawnSize, T.Spacing, T.Try), Theme.Forms (T.PlaceOnce, T.Scroll), Theme.Flow (measuring, rows, grids)
-- Later: UI.Kit (UI.BlockParts, run time: the blocks of other files on a page)
-- Events: listens login, FONT_READY, TEXT_SCALE, On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/look260/f5_stack_test.lua, tests/v3_foundation/layout_*_test.lua
--
-- A stack is anchored to ONE edge of one region: the parent's top, or the bottom edge of a picture (plan 3.1: text anchors to
-- art by its edges). Every item is placed from that edge by the sum of the real heights above it, so a title that wraps
-- moves everything under it down by exactly its second line, in every language, and English (one line) stays where it was.

local _, W = ...
local Mod = W.Module("Theme.Stack", { "Theme.Tokens", "Theme.Forms", "Theme.Flow" })
local FlowMod = W.Mod("Theme.Flow")

local T = W.Theme
local Try = T.Try

-- one more line of a label: its drawn size and the spacing between lines
local function lineStep(px) return T.DrawnSize(px) + T.Spacing(px) end

local function isText(r) return type(r) == "table" and (r.wuberBase ~= nil or type(r.GetNumLines) == "function") end

-- T.TextHeight(fs[, lines]): the drawn height of a label at lines lines (default: the lines it has now, the larger of the
-- game's answer and what T.Fit wrapped it to). A paragraph (T.Para) keeps its own measured height; on one line it is T.Para's
-- one-line height, so T.LineExtra of a paragraph is all it measured beyond its first line.
function T.TextHeight(fs, lines)
	if type(fs) ~= "table" then return 0 end
	local px = fs.wuberPx or fs.wuberBase or "body"
	local paraN, paraH = tonumber(fs.paraLines), tonumber(fs.paraH)
	if not lines then
		if paraH then return paraH end -- a paragraph's own measured height (T.Para, or a screen's paragraph that sets only paraH)
		local n = tonumber(Try(fs, "GetNumLines")) or 1
		if fs.wuberWrapped then n = math.max(n, tonumber(fs.wuberLines) or 2) end
		lines = math.max(1, n)
	end
	lines = math.max(1, math.floor(tonumber(lines) or 1))
	if paraH then
		if paraN and lines >= paraN then return paraH + (lines - paraN) * lineStep(px) end
		-- fewer lines than it has: T.Para's own one-line height and step (its measured height may hold more than the steps)
		return math.ceil((tonumber(fs.wuberBase) or T.SIZE.body) * 1.32 + 1) + 2 + (lines - 1) * lineStep(px)
	end
	return T.DrawnSize(px) + (lines - 1) * lineStep(px)
end

-- T.LineExtra(fs): how much taller the label is now than on one line (0 on one line)
function T.LineExtra(fs)
	return math.max(0, T.TextHeight(fs) - T.TextHeight(fs, 1))
end

local Stack = {}
Stack.__index = Stack

-- an item's height: its own number or function, else a label's drawn lines (a label laid out on one line keeps the room
-- its maker gave it, item.line), else the region's height
local function itemHeight(item)
	local r, h = item.region, item.h
	if type(h) == "function" then h = h(r) end
	if tonumber(h) then return tonumber(h) end
	if isText(r) then
		local one = tonumber(item.line)
		if one then return one + T.LineExtra(r) end
		return T.TextHeight(r)
	end
	return tonumber(Try(r, "GetHeight")) or 0
end

-- T.Stack(anchor, opts) -> stack. opts: edge ("TOP" of the anchor, or "BOTTOM": under a picture), point ("TOPLEFT" or
-- "TOP": how each item is held), x (the items' left offset, or 0 for "TOP"), top (the first item's distance from the edge),
-- up (built up from the edge: the last item lies at it and each one before stands on top of the next, so nothing above can
-- move it), tight (an item with h = 0 takes no gap either).
function T.Stack(anchor, opts)
	opts = opts or {}
	local edge = opts.edge or "TOP"
	local point = opts.point or "TOPLEFT"
	local rel = point == "TOP" and edge or (edge .. "LEFT")
	return setmetatable({ anchor = anchor, point = point, rel = rel, x = tonumber(opts.x) or 0, top = tonumber(opts.top) or 0,
		up = opts.up, tight = opts.tight, items = {}, bottom = 0 }, Stack)
end

-- stack:Add(region, o) -> region. o: gap (above it, 0), x (its own left offset), h (a number or function(region): its height),
-- line (a label's room on one line, for a label whose box is taller than its words: it grows by its extra lines only).
function Stack.Add(self, region, o)
	o = o or {}
	self.items[#self.items + 1] = { region = region, gap = tonumber(o.gap) or 0, x = o.x, h = o.h, line = o.line }
	return region
end

-- stack:Layout() -> the distance from the edge to the far side of the last shown item. A hidden item takes no room.
function Stack.Layout(self)
	local y, n = self.top, #self.items
	local before -- the item placed before this one: the gap between two is the lower one's
	for i = 1, n do
		local item = self.items[self.up and n + 1 - i or i]
		local r = item.region
		if Try(r, "IsShown") ~= false and not (self.tight and item.h == 0) then
			if before then y = y + (self.up and before or item).gap end
			local x, down = tonumber(item.x) or self.x, self.up and y or -y
			if T.PlaceOnce then
				T.PlaceOnce(r, self.point, self.anchor, self.rel, x, down)
			else
				r:ClearAllPoints()
				r:SetPoint(self.point, self.anchor, self.rel, x, down)
			end
			y = y + itemHeight(item)
			before = item
		end
	end
	self.bottom = math.ceil(y)
	return self.bottom
end

function Stack.Bottom(self) return self.bottom end

Mod.Stack = Stack

---------------------------------------------------------------------------
-- (3.0.0) The redraw rule: T.Changed
---------------------------------------------------------------------------

-- An offer (one button as data) and a chip hold these fields and no others.
local OFFER = { "label", "foot", "act", "off", "tip", "sure", "on", "style", "icon", "tipTitle", "title" } -- and arg (what b:Offer reads)
local CHIP = { "id", "text", "icon", "tone", "tip" }
local isOffer, isChip = { arg = true }, {}
for _, k in ipairs(OFFER) do isOffer[k] = true end
for _, k in ipairs(CHIP) do isChip[k] = true end

local function refuse(field, why) error("T.Changed: " .. tostring(field) .. " " .. why, 0) end

local function plain(field, t, known)
	for k, v in pairs(t) do
		if known and not known[k] then refuse(field, "has a field " .. tostring(k) .. " that no offer or chip has") end
		if type(v) == "table" and not (known == isOffer and k == "arg") then refuse(field, "holds a table inside a table") end
	end
end

-- "offer" or "chips"; any other table is an error: a list goes to a part of its own
local function kindOf(field, t)
	if t.label ~= nil or t.act ~= nil then
		plain(field, t, isOffer)
		if type(t.arg) == "table" then plain(field, t.arg) end
		return "offer"
	end
	local n = 0
	for k, chip in pairs(t) do
		if type(k) ~= "number" or type(chip) ~= "table" then refuse(field, "is a table, but no offer and no list of chips") end
		plain(field, chip, isChip)
		n = n + 1
	end
	if n ~= #t then refuse(field, "is a list with holes") end
	return "chips"
end

local function other(a, b) return a ~= b and (a == a or b == b) end -- (not a number equals not a number here)

local function otherIn(a, b, names)
	for i = 1, #names do if other(a[names[i]], b[names[i]]) then return true end end
	return false
end

local function otherFlat(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return other(a, b) end
	for k, v in pairs(a) do if other(v, b[k]) then return true end end
	for k in pairs(b) do if a[k] == nil then return true end end
	return false
end

-- was: the copy of last time (part.wuberShown[field]); now: what the data holds
local function differs(field, was, now, kind)
	if type(now) ~= "table" then return other(was, now) end
	kind = kindOf(field, now)
	if type(was) ~= "table" then return true end
	if kind == "offer" then return otherIn(was, now, OFFER) or otherFlat(was.arg, now.arg) end
	if #was ~= #now then return true end
	for i = 1, #now do if otherIn(was[i], now[i], CHIP) then return true end end
	return false
end

local function copyInto(to, from, names)
	for i = 1, #names do to[names[i]] = from[names[i]] end
	return to
end

-- The copy of one value. spare: this field's tables from before, so that a second copy makes no new one. now may be one of them
-- (a part drawn again from what it shows). Only an offer's arg is never filled again: a click hands it on, and the page it opened
-- goes on using it, a driver and a price. Another arg gets a table of its own, the same one keeps the one it has.
local function keep(spare, now)
	if now.label ~= nil or now.act ~= nil then
		local o, arg = spare.offer or {}, now.arg
		spare.offer = o
		if type(arg) == "table" then
			if otherFlat(o.arg, arg) then
				arg = {}
				for k, v in pairs(now.arg) do arg[k] = v end
			else
				arg = o.arg
			end
		end
		copyInto(o, now, OFFER).arg = arg
		return o
	end
	local list, all = spare.chips or {}, spare.each or {}
	spare.chips, spare.each = list, all
	for i = 1, #now do
		all[i] = copyInto(all[i] or {}, now[i], CHIP)
		list[i] = all[i]
	end
	for i = #list, #now + 1, -1 do list[i] = nil end
	return list
end

-- T.Changed(part, data, fields) -> true when any of these fields of data is not what part.wuberShown holds, and keeps the
-- new values there. fields: one constant list for each kind of part, with every shown field and the key, price and place its
-- clicks carry. Also true once after another theme, look, size or font, and after T.Forget. A value is plain, an offer or a
-- list of chips; the last two are compared by what is in them and copied, so a click never sees a table that was filled
-- again. data may be part.wuberShown itself (a theme: paint what is shown once more). The offers and chips in part.wuberShown
-- are filled again at the next change, an offer's arg never: a click may hand it on, and who keeps more than that copies it.
-- A function is only the same when it is the same one: make a tip's function once, not at each Data.
-- On an error nothing was kept: what is drawn and what a click carries stay together.
function T.Changed(part, data, fields)
	local shown, state = part.wuberShown, part.wuberKept
	if not state then
		shown, state = {}, { marks = {}, spare = {} }
		part.wuberShown, part.wuberKept = shown, state
	end
	local changed = state.marks[fields] ~= FlowMod.mark
	for i = 1, #fields do
		local k = fields[i]
		if differs(k, shown[k], data[k]) then changed = true end
	end
	if not changed then return false end
	for i = 1, #fields do
		local k = fields[i]
		local v = data[k]
		if type(v) == "table" then
			local spare = state.spare[k] or {}
			state.spare[k] = spare
			v = keep(spare, v)
		end
		shown[k] = v
	end
	state.marks[fields] = FlowMod.mark
	return true
end

-- T.Forget(part): the next T.Changed answers true (a row that is used again for another item).
function T.Forget(part)
	local state = part.wuberKept
	if state then for fields in pairs(state.marks) do state.marks[fields] = nil end end
end

---------------------------------------------------------------------------
-- (3.0.0) T.Column
---------------------------------------------------------------------------

local Column = {}
local columns = {} -- every one that was made (the game never takes a frame back)
local SetOnce, Size, IsWords = FlowMod.SetOnce, FlowMod.Size, FlowMod.IsWords
local Give, TakeBack, TALL = FlowMod.Give, FlowMod.TakeBack, FlowMod.TALL

-- In a fight the game lets nobody move a protected frame, or one that holds one. Such a column waits for the fight's end.
local function stuck(r)
	return type(InCombatLockdown) == "function" and InCombatLockdown() and Try(r, "IsProtected") == true
end

-- a width a column can be laid out at, or nil: a page that has no size yet answers 0
local function real(width)
	width = tonumber(width)
	return width and width >= 1 and width or nil
end

-- the column this one stands in, through rows, grids and the card it fills; nil: it stands by itself
local function outerOf(self)
	local at = (self.holder or self:GetParent() or self).wuberIn
	while at and not at.main do at = at.wuberIn end
	return at
end

local function footFrame(self)
	if not self.foot then
		local f = CreateFrame("Frame", nil, self)
		f:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 0, 0)
		f:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
		f:SetHeight(1)
		f.wuberFrameOf = self
		self.foot = f
		self.low = T.Stack(f, { edge = "BOTTOM", point = "BOTTOMLEFT", up = true, tight = true })
	end
	return self.foot
end

-- the parts in their order, blocks among them, as the two stacks place them
local function flatten(self)
	local n = 0
	local items = self.main.items
	local function push(e) n = n + 1 items[n] = e end
	for _, e in ipairs(self.order) do
		if e.blocks then for _, b in ipairs(e.blocks) do push(b) end else push(e) end
	end
	for i = #items, n + 1, -1 do items[i] = nil end
	if self.low then
		n, items = 0, self.low.items
		for _, e in ipairs(self.feet) do push(e) end
		if self.blockFoot then push(self.blockFoot) end
		for i = #items, n + 1, -1 do items[i] = nil end
	end
end

-- What was taken out and put nowhere goes into a frame that never shows. The part itself is not hidden: whether it is shown stays
-- its page's word alone, which may change while it is out. One its page gave another parent meanwhile is the page's.
local function putAway(self)
	while true do
		local part = next(self.gone)
		if not part then return end
		self.gone[part] = nil
		if not part.wuberIn and part:GetParent() == part.wuberAt then
			if not self.away then
				self.away = CreateFrame("Frame", nil, self)
				self.away:Hide()
			end
			part:SetParent(self.away)
		end
	end
end

-- how tall each part is at this width -> whether one is not what it was. rest: this column has a height of its own and is not made
-- to scroll, so a part that fills gets what the others leave, however tall it would like to be.
local function measure(stack, room, rest)
	local moved = false
	for _, e in ipairs(stack.items) do
		local part, h = e.region, 0
		if part:IsShown() then
			local words, least = IsWords(part), e.ask ~= nil and Size(e.ask) or nil
			local typed = least and not words and not FlowMod.FitOf(part)
			h = FlowMod.Measure(part, room)
			if typed then h = least end
			if e.fill then -- (lay gives it its height)
				h = math.max(1, least or 0, rest and 0 or h)
				if math.abs((tonumber(part:GetHeight()) or 0) - e.h) > 0.5 then moved = true end
			elseif typed then
				Give(part, TALL, h)
			elseif not words then
				TakeBack(part, TALL, h)
			end
			h = math.ceil(h - 0.01)
		end
		if e.got ~= h then e.got, moved = h, true end
	end
	return moved
end

-- what the parts of a stack take together, their gaps too
local function together(stack)
	local y, before = 0, false
	for _, e in ipairs(stack and stack.items or {}) do
		if e.got > 0 then
			y, before = y + (before and e.gap or 0) + e.got, true
		end
	end
	return y
end

local function gaps(stack, usual)
	for _, e in ipairs(stack and stack.items or {}) do e.gap, e.h = Size(e.gapName, usual), e.got end
end

-- The height left over in a column that is taller than its parts goes to the parts that fill.
local function spread(stack, left)
	local n = 0
	for _, e in ipairs(stack.items) do if e.fill and e.got > 0 then n = n + 1 end end
	if n == 0 then return 0 end
	local each, k = math.floor(left / n), 0
	for _, e in ipairs(stack.items) do
		if e.fill and e.got > 0 then
			k = k + 1
			e.h = e.got + (k == n and left - each * (n - 1) or each)
		end
	end
	return left
end

-- (opts.cue) The words under a body with more in it than fits. They stand in a strip of their own between the body and the foot, so
-- they lie over nothing. The strip is there as long as the body is too tall, or the body would jump when its end is reached.
local TAIL, CUE = 4, 24 -- the end of a scrolling body: room for the tails of its last words (of the gap to the foot); the strip's height
local function cueWords(self)
	local s, l = self.scroll, self.cueLabel
	local on = (self.cueH or 0) > 0 and (s.target or s.offset or 0) < s.max - 1
	if on and not l then
		l = T.Text(self, "caption", "quiet", "CENTER", "medium")
		self.cueLabel = l
	end
	if not l then return end
	if on then
		local words = type(self.cue) == "string" and self.cue or W.L["Scroll for more"]
		if l.wuberText ~= words then l:SetText(words) end
		if self.cueAt ~= self.under then
			self.cueAt = self.under
			l:ClearAllPoints()
			l:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 8, self.under - 6)
			l:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", -8, self.under - 6)
		end
	end
	if l:IsShown() ~= on then l:SetShown(on) end
end

local function endsInWords(stack)
	for i = #stack.items, 1, -1 do
		local e = stack.items[i]
		if e.got > 0 then return IsWords(e.region) end
	end
	return false
end

local function lay(self, width)
	-- the usual room at the sides: a page's; in a card a card's; directly in another column none, that one has it already
	local usual = "pad.page"
	if self.fitted then usual = self.holder == self and 0 or "pad.card" end
	local pad = Size(self.pad, usual)
	local moved = self.changed or self.mark ~= FlowMod.mark or self.laidW ~= width or self.laidPad ~= pad
	if self.changed then
		flatten(self)
		putAway(self)
	end
	local room = math.max(1, width - 2 * pad)
	local most
	if self.own then most = tonumber(self.maxHeight) else most = tonumber(self:GetHeight()) end
	most = most and most > 0 and most or math.huge
	if measure(self.main, room, not self.own and not self.long and most < math.huge) then moved = true end
	if self.low and measure(self.low, room) then moved = true end
	if not moved and self.most == most and not self.owed then return end

	local usualGap = self.gap or "gap.usual"
	gaps(self.main, usualGap)
	gaps(self.low, usualGap)
	local inner, low = together(self.main), together(self.low)
	local over = self.over or pad -- (the room over the first part)
	local bodyH = inner > 0 and over + inner + (low > 0 and 0 or pad) or 0
	local footH = low > 0 and (inner > 0 and Size(usualGap) or pad) + low + pad or 0
	if low > 0 and inner > 0 and self.scroll and endsInWords(self.main) then
		local tail = math.min(TAIL, Size(usualGap))
		bodyH, footH = bodyH + tail, footH - tail
	end
	local full = bodyH + footH
	if not self.own and most < math.huge and full < most then
		local more = spread(self.main, most - full)
		bodyH, full = bodyH + more, full + more
	end
	local shown = math.min(full, most)
	for _, e in ipairs(self.main.items) do
		if e.fill and e.got > 0 then Give(e.region, TALL, e.h) end
	end
	if self.own then
		self.sizing = true
		if self.fitted then SetOnce(self.holder, "SetWidth", "GetWidth", width) end
		SetOnce(self.holder, "SetHeight", "GetHeight", math.max(1, shown))
		self.sizing = nil
	end
	-- the foot first: it is pinned, and the body ends where it starts
	if self.low then
		self.low.x, self.low.top = pad, pad
		self.low:Layout()
		SetOnce(self.foot, "SetHeight", "GetHeight", math.max(1, footH))
	end
	self.main.x, self.main.top = pad, over
	self.main:Layout()
	if self.scroll then
		local view = (self.own and shown or most) - footH
		self.cueH = self.cue and view > 3 * CUE and bodyH > view + 0.5 and CUE or 0
		local under = math.min(footH + self.cueH, math.max(0, (self.own and shown or math.min(most, 1e6)) - 1))
		if self.under ~= under then
			self.under = under
			self.scroll:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, under)
		end
		self.scroll:SetContentHeight(math.max(1, bodyH))
		if self.cue then cueWords(self) end
		-- one that stands in another, or was not made to scroll, takes the wheel only while there is something to scroll
		local wheel = self.long and outerOf(self) == nil or self.scroll.max > 0
		if self.wheel ~= wheel then
			self.wheel = wheel
			self.scroll:EnableMouseWheel(wheel)
		end
	else
		SetOnce(self.body, "SetHeight", "GetHeight", math.max(1, bodyH))
		if low > 0 and full > most and not self.told and self:IsVisible() then
			self.told = true
			W.Error("T.Column", "its parts lie over its foot: a column with a foot is made with foot = true, then its body can scroll")
		end
	end
	self.mark, self.laidW, self.laidPad, self.most = FlowMod.mark, width, pad, most
	self.changed, self.owed = nil, nil
	self.shown, self.full = shown, full
end

-- where a part stands: self.body, self.foot, or neither (another column, or taken out); and whether it is hidden there
local function placeOf(self, part)
	local at, hidden = part, false
	while at and at ~= self and at ~= self.body and at ~= self.foot do
		hidden = hidden or not at:IsShown()
		at = at:GetParent()
	end
	return at, hidden
end

-- where a part is in the scrolled content: its top and bottom, down from the content's top (nil: not placed yet)
local function spanOf(self, part)
	local body, e = self.body, self.body:GetEffectiveScale()
	local top, t, b = body:GetTop(), part:GetTop(), part:GetBottom()
	if not (top and t and b) then return nil end
	local p = IsWords(part) and part:GetParent() or part
	local k = p:GetEffectiveScale() / e
	return top - t * k, top - b * k
end

local function reveal(self)
	local part, view = self.want, tonumber(self.scroll:GetHeight()) or 0
	if view <= 1 or not self.body:GetTop() then return end -- (the page stands nowhere yet: at the next Layout)
	self.want = nil -- (once: a part that can't be seen now must not move the player's scroll much later)
	local stands, hidden = placeOf(self, part)
	local top, bottom = spanOf(self, part)
	if stands ~= self.body or hidden or not top then return end
	local air, at = Size(nil, "gap.usual"), self.scroll.target or 0
	local to = at
	if bottom + air > at + view then to = bottom + air - view end
	if top - air < to then to = top - air end -- (its top wins when it is taller than the view)
	if to ~= at then self.scroll:ScrollTo(to, not self:IsVisible() or T.ReduceMotion()) end
	local outer = outerOf(self)
	if outer then outer:Reveal(self.holder or self) end
end

-- self.busy: the time (GetTime, one for a whole frame) its layout began. One of an earlier frame was broken off: the game stops a script that
-- runs too long wherever it is, and the column has to lay itself out again all the same.
local function laying(self) return self.busy ~= nil and self.busy == GetTime() end

local function run(self, width)
	if laying(self) then
		self.again = true
		return self.shown or 0, self.full or 0
	end
	if not real(width) or stuck(self) or stuck(self.holder) then
		self.owed = true
		return self.shown or 0, self.full or 0
	end
	local before = self.shown
	self.busy, self.sizing = GetTime(), nil
	for _ = 1, 3 do -- (again when onHeight gave its frame another size)
		self.again = nil
		local shown, full = self.shown, self.full
		if not W.Safe("T.Column", lay, self, math.floor(width + 0.05)) then
			self.mark = nil -- (all of it at the next Layout)
			break
		end
		if (shown ~= self.shown or full ~= self.full) and type(self.onHeight) == "function" then
			W.Safe("T.Column onHeight", self.onHeight, self.shown, self.full)
			self.again = true
		end
		if not self.again then break end
	end
	self.busy = nil
	if self.want and self.scroll then reveal(self) end
	if before ~= self.shown then
		local outer = outerOf(self)
		if outer and outer.laidW and not laying(outer) then outer:Layout() end
	end
	return self.shown or 0, self.full or 0
end

-- Whether the column may answer one more change of its size in this frame. The game tells a new size later, not inside SetHeight, so self.sizing and
-- self.busy do not see a layout whose own result changes the size again: two heights that ask for each other would go on until the game stops
-- the script, and the window stands still for seconds. The same size for the third time in one frame is such a circle, and so are MOST
-- changes: it stays as it is until it is next asked (self.owed).
local SAME, MOST = 2, 40
local function mayAnswer(self)
	local at, told = GetTime(), self.answers
	if not told then
		told = { n = 0, of = {} }
		self.answers = told
	end
	if told.at ~= at then
		told.at, told.n = at, 0
		for k in pairs(told.of) do told.of[k] = nil end
	end
	local size = math.floor((tonumber(self:GetWidth()) or 0) + 0.5) * 10000 + math.floor((tonumber(self:GetHeight()) or 0) + 0.5)
	told.n, told.of[size] = told.n + 1, (told.of[size] or 0) + 1
	return told.n <= MOST and told.of[size] <= SAME
end

-- c:Layout([width]) -> the height on screen, the whole height. width: the column's own, its room at the sides too; it is kept,
-- and without one (none, or 0) the frame's own width is used. Nothing changed: nothing is done.
function Column.Layout(self, width)
	if width ~= nil and (real(width) or not self.fitted) then self.given = real(width) end
	width = self.given
	if not width and not self.fitted then width = tonumber(self:GetWidth()) end
	return run(self, width)
end

-- c:Fit(width) -> height: the measuring rule. Who asks places the column, and it is as tall as its parts (up to maxHeight).
function Column.Fit(self, width)
	if not self.fitted then self:Stands() end
	self.given = real(width)
	return (run(self, self.given))
end

-- (Theme.Flow Mod.Take: the column stands in a row, a grid or another column now)
function Column.Stands(self)
	self.holder, self.own, self.fitted, self.changed = self, true, true, true
end

local function entry(part, opts)
	opts = opts or {}
	local fill = opts.fill and not IsWords(part) or nil -- (words are as tall as they are)
	return { region = part, gapName = opts.gap, ask = opts.h, fill = fill, gap = 0, got = 0, h = 0 }
end

-- c:Add(part, { gap =, h =, fill = }) -> part: next in line, as wide as the column (a part that keeps its own width goes in a
-- Row). gap: the room above it, h: the height of a plain frame, both names of the look table. fill: it takes the height the
-- others leave. A part that stands somewhere already moves here.
function Column.Add(self, part, opts)
	FlowMod.Take(part, self, self.body)
	local at = #self.order + 1
	for i = self.ahead and 1 or at, #self.order do
		if self.order[i].region == self.ahead then at = i break end
	end
	table.insert(self.order, at, entry(part, opts))
	self.changed = true
	return part
end

-- c:Before(part): what is added from now on (a row or a grid too) stands above this part, for parts that a page makes only when they
-- are first wanted. c:Before(): at the end again.
function Column.Before(self, part) self.ahead = part end

-- c:Foot(part, { gap =, h = }) -> part: in the pinned foot, under the ones before it. The last one is the lowest and nothing
-- above moves it.
function Column.Foot(self, part, opts)
	FlowMod.Take(part, self, footFrame(self))
	self.feet[#self.feet + 1] = entry(part, opts)
	self.changed = true
	return part
end

-- c:Row(parts, { gap =, fill = part, breaks =, align = }) -> row: side by side, words wrapping, and on to a next line when a
-- word would not fit. fill: this part takes the rest of its line. breaks: a part goes on to the next line as soon as it is
-- not whole on this one. align: "LEFT", "CENTER", "RIGHT". gap: between the parts (the room above: c:Add(row, { gap = })).
-- The same parts give the same row again. For others c:Clear() comes first: without it each call is one more row in the column.
function Column.Row(self, parts, opts) return FlowMod.Row(self, parts, opts or {}) end

-- c:Grid(parts, { cols =, gap = }) -> grid: equal cells, cols (2) of them side by side, fewer when a word would not fit.
function Column.Grid(self, parts, opts) return FlowMod.Grid(self, parts, opts or {}) end

-- c:Blocks(page, ids, { gap = }): the blocks of this page (UI.Block) in this order, where it was first called. Asked again at
-- each redraw: that is what brings them up to date. The foot of the first block that has one lies lowest of all.
function Column.Blocks(self, page, ids, opts)
	if not (W.UI and W.UI.BlockParts) then return end -- (after an update without a restart UI.Kit is not there yet)
	local g = self.pages[page]
	if not g then
		g = { blocks = {}, by = {}, gapName = opts and opts.gap }
		self.pages[page] = g
		self.order[#self.order + 1] = g
	end
	local function own(part, frame)
		local e = g.by[part]
		if not e then
			e = entry(part, { gap = g.gapName })
			g.by[part] = e
		end
		if part.wuberIn ~= self then
			FlowMod.Take(part, self, frame)
			self.changed = true
		end
		return e
	end
	local parts, foot = W.UI.BlockParts(page, ids, self.body, footFrame(self))
	for i, part in ipairs(parts) do
		local e = own(part, self.body)
		if g.blocks[i] ~= e then g.blocks[i], self.changed = e, true end
	end
	for i = #g.blocks, #parts + 1, -1 do g.blocks[i], self.changed = nil, true end
	local e = foot and own(foot, self.foot) or nil
	if self.blockFoot ~= e then self.blockFoot, self.changed = e, true end
end

-- (Theme.Flow Mod.Take: this part goes somewhere else)
function Column.Drop(self, part)
	for _, list in ipairs({ self.order, self.feet }) do
		for i = #list, 1, -1 do
			local e = list[i]
			if e.region == part then table.remove(list, i) end
			for k = #(e.blocks or {}), 1, -1 do
				if e.blocks[k].region == part then table.remove(e.blocks, k) end
			end
		end
	end
	if self.blockFoot and self.blockFoot.region == part then self.blockFoot = nil end
	part.wuberIn, self.changed = nil, true
end

-- c:Clear(): takes all parts out and keeps the frames. Put them back in any order with c:Add; what is in no column at the next
-- Layout is off the screen until it is, whatever its page shows or hides meanwhile.
function Column.Clear(self)
	flatten(self)
	for _, stack in ipairs({ self.main, self.low }) do
		for _, e in ipairs(stack.items) do
			e.region.wuberIn = nil
			self.gone[e.region] = true
		end
	end
	self.order, self.feet, self.pages, self.blockFoot, self.changed = {}, {}, {}, nil, true
end

-- c:Reveal(part): scrolls until the part is in view, once; it lays the column out first. A part that is hidden or stands
-- nowhere is let be. The foot is always in view: for a part of it only a column around this one scrolls.
function Column.Reveal(self, part)
	if self.scroll and placeOf(self, part) == self.body then
		self.want = part
		self:Layout()
		return
	end
	local outer = outerOf(self)
	if outer then outer:Reveal(part) end
end

-- c:InView(part) -> is any of it on screen: shown, and not scrolled away.
function Column.InView(self, part)
	if not part:IsVisible() then return false end
	local at = part
	while at and at ~= self and at ~= self.body do at = at:GetParent() end
	if at == self.body and self.scroll then
		local top, bottom = spanOf(self, part)
		local off = self.scroll.offset or 0
		if not top or bottom <= off or top >= off + (tonumber(self.scroll:GetHeight()) or 0) then return false end
	end
	local outer = outerOf(self)
	return outer == nil or outer:InView(part)
end

local function widest(self, which)
	local n = 0
	if self.changed then flatten(self) end
	for _, e in ipairs(self.main.items) do
		if e.region:IsShown() then n = math.max(n, (select(which, FlowMod.Need(e.region)))) end
	end
	return n > 0 and n + 2 * Size(self.pad, self.fitted and self.holder == self and 0 or "pad.card") or 0
end
function Column.flowNeed(self) return widest(self, 1) end
function Column.flowMin(self) return widest(self, 2) end

-- A frame that is filled by a column is as tall as its parts: a card made with T.Card gets the measuring rule this way, and
-- goes into another column like any part.
local function lend(self, card)
	if FlowMod.FitOf(card) or card.wuberFrameOf or card == UIParent then return end
	function card.Fit(_, width)
		self.holder, self.own, self.fitted, self.given = card, true, true, real(width)
		return (run(self, self.given))
	end
	if card.flowNeed == nil then
		function card.flowNeed() return self:flowNeed() end
		function card.flowMin() return self:flowMin() end
	end
end

-- T.Column(parent, opts) -> c, a frame. opts: width, pad (room at all four sides), over (another room over the first part), gap, scroll, foot, maxHeight, colour (the
-- surface behind a scrolling body, for its soft edges), lift (how many frame levels its soft edges and its bar lie above it: 40; a page
-- that something opens over takes fewer). With any of scroll, foot and maxHeight a body that is too tall scrolls;
-- without scroll a part that fills gives way first. It fills its parent; with maxHeight (c.maxHeight, may be changed) it is
-- as tall as its parts, up to that, and hangs from the parent's top, or stands on its lower edge when it has a foot.
--   c.body, c.foot   the frames to make children in (a part made elsewhere is moved there)
--   c.onHeight(shown, full), c.onScroll(top, max)
-- opts.cue (c.cue, may be changed before a Layout): true, or the words: a quiet "Scroll for more" under a body that is too tall, until its
-- end is in sight. It has a strip of its own and lies over nothing.
-- Hidden parts, words without a word and parts of no height take no room, nor does their gap.
function T.Column(parent, opts)
	opts = opts or {}
	local c = CreateFrame("Frame", nil, parent)
	for k, v in pairs(Column) do c[k] = v end
	c.over, c.pad, c.gap, c.given, c.maxHeight = opts.over, opts.pad, opts.gap, real(opts.width), tonumber(opts.maxHeight)
	c.order, c.feet, c.gone, c.pages, c.rows, c.changed = {}, {}, {}, {}, {}, true
	c.long, c.cue = opts.scroll or c.maxHeight, opts.cue or nil
	if c.maxHeight then
		local edge = opts.foot and "BOTTOM" or "TOP"
		c:SetPoint(edge .. "LEFT", parent, edge .. "LEFT", 0, 0)
		c:SetPoint(edge .. "RIGHT", parent, edge .. "RIGHT", 0, 0)
		c:SetHeight(1)
		c.holder, c.own = c, true
	else
		c:SetAllPoints(parent)
		lend(c, parent)
	end
	if c.long or opts.foot then -- (too tall: the body scrolls, never over the foot)
		local s = T.Scroll(c, { colour = opts.colour, lift = opts.lift, sleeps = true })
		s:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		s:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
		c.scroll, c.body = s, s.content
		-- every move of a T.Scroll ends in its fades being brought up to date
		local fade, top, max = s.edgeFade, 0, 0
		local update = fade.Update
		function fade.Update(self)
			update(self)
			if s.offset == top and s.max == max then return end
			top, max = s.offset, s.max
			if c.cue then cueWords(c) end
			if type(c.onScroll) == "function" then W.Safe("T.Column onScroll", c.onScroll, top, max) end
		end
	else
		c.body = CreateFrame("Frame", nil, c)
		c.body:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		c.body:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, 0)
		c.body:SetHeight(1)
	end
	c.body.wuberFrameOf = c
	c.main = T.Stack(c.body, { tight = true })
	if opts.foot then footFrame(c) end
	c:HookScript("OnSizeChanged", function(self)
		if self.sizing or not (self.laidW or self.owed) then return end
		if (laying(self) or self:IsVisible()) and mayAnswer(self) then self:Layout() else self.owed = true end
	end)
	c:HookScript("OnShow", function(self)
		if not outerOf(self) and (self.owed or self.laidW and self.mark ~= FlowMod.mark) then self:Layout() end
	end)
	columns[#columns + 1] = c
	return c
end

-- Words are measured again by themselves when what they are drawn with changed: only in columns on screen (a hidden one when it
-- shows). One inside another is asked by that one. After a fight: those that had to wait.
local function layShown()
	for i = 1, #columns do
		local c = columns[i]
		if c.laidW and c:IsVisible() and not outerOf(c) then c:Layout() end
	end
end
local function layOwed()
	for i = 1, #columns do
		local c = columns[i]
		if c.owed and c:IsVisible() then c:Layout() end
	end
end
W.Listen("FONT_READY", function()
	layShown()
	W.After(((T.FONT_WAIT or {}).again or 1) + 0.1, layShown) -- (T.WatchFont sets the shown words once more a moment later)
end)
W.Listen("TEXT_SCALE", layShown)
W.OnLogin(function() T.OnTheme(Mod, function() W.After(0, layShown) end) end) -- (once all has been painted again)
W.On("PLAYER_REGEN_ENABLED", layOwed)

Mod.Column = Column
