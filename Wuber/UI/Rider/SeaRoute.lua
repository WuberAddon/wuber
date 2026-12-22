-- Module: UI.Rider.SeaRoute
-- Purpose: routes across the sea on the world map. Splits a route's legs into your side, the crossing (boat or
--   zeppelin) and the other side, and draws the arrow "continues by zeppelin" / "continues by boat" at the cut edge.
-- API: SeaRoute.Split(legs, cont) -> { mine, cross, other, word }; SeaRoute.Arrow(split, edge) -> spec or nil;
--   SeaRoute.Draw(parent, spec, colour, reuse) -> { home, line, head1, head2, tag, label }; SeaRoute.PlaceWords(o, parent, x, y);
--   SeaRoute.Hide(o)
-- Internals: none
-- Uses: (none)
-- Later: (none)
-- Events: none
-- Standalone: yes
-- Test: tests/r25_e_searoute.lua
-- Also tested in: tests/v3_world/screen_test.lua
-- From: new in Wuber 2.3.3 (round 25, M2)
--
-- A leg is { cont = continent of its start, to = continent of its end, kind = "flight" | "boat" | "zeppelin",
--   pts = { x1, y1, x2, y2, ... } in pane pixels }. The crossing is the first boat or zeppelin leg whose two ends
-- are on different continents. edge is the inner cut edge of your continent: a number (its x) or { x = n }. With along = true in it
-- the arrow lies on the crossing itself, pointing where it goes, and has no line of its own (the crossing's is there).
local _, W = ...
local Mod = W.Module("UI.Rider.SeaRoute", {})

Mod.GAP = 14 -- least arrow length, px
Mod.HEAD = 7 -- arrow head arm, px

-- Legs before the crossing go to mine (those on cont), the crossing is cross, the rest are other.
function Mod.Split(legs, cont)
	local out = { mine = {}, other = {}, cross = nil, word = nil }
	if type(legs) ~= "table" then return out end
	local crossed = false
	for _, leg in ipairs(legs) do
		if type(leg) == "table" then
			local sea = (leg.kind == "boat" or leg.kind == "zeppelin") and leg.cont ~= nil and leg.to ~= nil and leg.cont ~= leg.to
			if not crossed and sea and (cont == nil or leg.cont == cont) then
				crossed = true
				out.cross = leg
				out.word = leg.kind == "zeppelin" and "zeppelin" or "boat"
			elseif crossed or (cont ~= nil and leg.cont ~= cont) then
				out.other[#out.other + 1] = leg
			else
				out.mine[#out.mine + 1] = leg
			end
		end
	end
	return out
end

local function lastPoint(leg)
	local p = leg and leg.pts
	if type(p) == "table" and #p >= 2 then return p[#p - 1], p[#p] end
end

local function firstPoint(leg)
	local p = leg and leg.pts
	if type(p) == "table" and #p >= 2 then return p[1], p[2] end
end

-- The arrow: from the last point on your side to the cut edge, pointing at the other continent.
function Mod.Arrow(split, edge)
	if type(split) ~= "table" or not split.cross then return nil end
	local ex = type(edge) == "table" and edge.x or edge
	if type(ex) ~= "number" then return nil end
	local x, y
	local m = split.mine
	if m and #m > 0 then x, y = lastPoint(m[#m]) end
	if not x then x, y = firstPoint(split.cross) end
	if not x then return nil end
	local dir = ex >= x and 1 or -1
	local x2, y2, along = ex, y, false
	-- which way it points: a step along it is (ux, uy)
	local ux, uy = dir, 0
	if type(edge) == "table" and edge.along then
		local ax, ay = firstPoint(split.cross)
		local bx, by = lastPoint(split.cross)
		local long = ax and bx and math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) or 0
		if long > 0 then
			ux, uy, along = (bx - ax) / long, (by - ay) / long, true
			-- where it meets the cut, but never closer than GAP to either end
			local at = math.abs(ux) > 0.01 and (ex - ax) / ux or long / 2
			at = long < 2 * Mod.GAP and long / 2 or math.max(Mod.GAP, math.min(long - Mod.GAP, at))
			x, y, x2, y2, dir = ax, ay, ax + ux * at, ay + uy * at, ux >= 0 and 1 or -1
		end
	end
	if not along and math.abs(x2 - x) < Mod.GAP then x2 = x + dir * Mod.GAP end
	local h, side = Mod.HEAD, Mod.HEAD * (along and 0.7 or 0.5)
	return { x1 = x, y1 = y, x2 = x2, y2 = y2, dir = dir, along = along, kind = split.word,
		label = split.word == "zeppelin" and W.L["continues by zeppelin"] or W.L["continues by boat"],
		head = { x2 - ux * h + uy * side, y2 - uy * h - ux * side, x2, y2, x2 - ux * h - uy * side, y2 - uy * h + ux * side } }
end

local function line(parent, x1, y1, x2, y2, c, thick, old, home)
	if not parent.CreateLine then return nil end
	local l = old or home:CreateLine(nil, "OVERLAY")
	l:Show()
	l:SetStartPoint("TOPLEFT", parent, x1, -y1)
	l:SetEndPoint("TOPLEFT", parent, x2, -y2)
	if l.SetThickness then l:SetThickness(thick) end
	l:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	return l
end

function Mod.Hide(o)
	if type(o) == "table" and o.home then o.home:Hide() end
end

-- The words' upper left corner in parent, y down.
function Mod.PlaceWords(o, parent, x, y)
	W.Theme.PlaceOnce(o.tag, "TOPLEFT", parent, "TOPLEFT", x, -y)
end

-- Draw it on parent: plain lines, and the words on a small solid tag, so that they read over any map. The words stand over the
-- arrow's point until PlaceWords says better.
-- reuse: an earlier result for the same parent: its pieces are used again.
function Mod.Draw(parent, spec, colour, reuse)
	if not (parent and type(spec) == "table") then return nil end
	local T = W.Theme
	local c, h, o = colour or T.C.accent, spec.head, reuse or {}
	if not o.home then
		-- a plain frame over the map's lines and dots; the pins (parent + 6) stay above it
		o.home = CreateFrame("Frame", nil, parent)
		o.home:SetAllPoints(parent)
		o.home:SetFrameLevel(parent:GetFrameLevel() + 5)
		o.tag = T.Tag(o.home, "", { h = 20, size = "caption", pad = 8, fill = "card", text = "white" })
		o.label = o.tag.label
	end
	if not spec.along then o.line = line(parent, spec.x1, spec.y1, spec.x2, spec.y2, c, 2, o.line, o.home) elseif o.line then o.line:Hide() end
	o.head1 = line(parent, h[1], h[2], h[3], h[4], c, 2.5, o.head1, o.home)
	o.head2 = line(parent, h[5], h[6], h[3], h[4], c, 2.5, o.head2, o.home)
	o.tag:SetTag(spec.label)
	Mod.PlaceWords(o, parent, spec.x2 - o.tag:GetWidth() / 2, spec.y2 - 28)
	o.home:Show()
	return o
end
