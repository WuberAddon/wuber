-- Module: Theme.Stack
-- Purpose: T.Stack, a column whose items follow each other's real heights (text fit design 4597, group 5): a title may take
--   two lines and what lies below it starts at its real bottom, never at a typed offset that assumes one line. T.TextHeight
--   (the drawn height of a label's lines) and T.LineExtra (how much taller than one line it is now) are the measures it uses.
-- API: T.TextHeight, T.LineExtra, T.Stack, Stack:Add, Stack:Layout, Stack:Bottom
-- Internals: lineStep, isText, itemHeight
-- Uses: Theme.Tokens (T.DrawnSize, T.Spacing, T.Try)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/look260/f5_stack_test.lua
--
-- A stack is anchored to ONE edge of one region: the parent's top, or the bottom edge of a picture (plan 3.1: text anchors to
-- art by its edges). Every item is placed from that edge by the sum of the real heights above it, so a title that wraps
-- moves everything under it down by exactly its second line, in every language, and English (one line) stays where it was.

local _, W = ...
local Mod = W.Module("Theme.Stack", {})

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
-- "TOP": how each item is held), x (the items' left offset, or 0 for "TOP"), top (the first item's distance from the edge).
function T.Stack(anchor, opts)
	opts = opts or {}
	local edge = opts.edge or "TOP"
	local point = opts.point or "TOPLEFT"
	local rel = point == "TOP" and edge or (edge .. "LEFT")
	return setmetatable({ anchor = anchor, point = point, rel = rel, x = tonumber(opts.x) or 0, top = tonumber(opts.top) or 0,
		items = {}, bottom = 0 }, Stack)
end

-- stack:Add(region, o) -> region. o: gap (above it, 0), x (its own left offset), h (a number or function(region): its height),
-- line (a label's room on one line, for a label whose box is taller than its words: it grows by its extra lines only).
function Stack.Add(self, region, o)
	o = o or {}
	self.items[#self.items + 1] = { region = region, gap = tonumber(o.gap) or 0, x = o.x, h = o.h, line = o.line }
	return region
end

-- stack:Layout() -> the distance from the edge to the last shown item's bottom. A hidden item takes no room.
function Stack.Layout(self)
	local y = self.top
	local first = true
	for _, item in ipairs(self.items) do
		local r = item.region
		if Try(r, "IsShown") ~= false then
			if not first then y = y + item.gap end
			local x = tonumber(item.x) or self.x
			if T.PlaceOnce then
				T.PlaceOnce(r, self.point, self.anchor, self.rel, x, -y)
			else
				r:ClearAllPoints()
				r:SetPoint(self.point, self.anchor, self.rel, x, -y)
			end
			y = y + itemHeight(item)
			first = false
		end
	end
	self.bottom = math.ceil(y)
	return self.bottom
end

function Stack.Bottom(self) return self.bottom end

Mod.Stack = Stack
