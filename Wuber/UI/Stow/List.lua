-- Module: UI.Stow.List
-- Purpose: Stowaways: the Passenger list page. The creature you chose stands in the portal: once picked up its bio, its joke, how often,
--   where and when first, the best time and the clean star; while it is missing its shadow and a hint. Under it the album: all
--   eight places, a click chooses one.
--   (3.0.0) Mod.Data says what is shown, Mod.Acts what a click does, the rest only draws.
-- API: Mod.Data, Mod.Acts, Stow.OpenList
-- Internals: WORDS, when, outNow, page, buildHero, paintHero, buildCell, paintCells, buildParts, paint, draw, buildPage
-- Uses: Stow.Core, Stow.Data, Stow.Timetable, Stow.List, UI.Stow.Card, UI.Kit
-- Later: UI.Window (UI.AddPage, UI.Show), UI.Rider.FlightMap (its scrolling page)
-- Events: listens Listen STOW; fires (none)
-- Standalone: no
-- Test: tests/ui/stow/list_test.lua
-- From: new in Wuber 2.7.0
--
local _, W = ...
local Stow = W.Mod("Stow.Core")
local Mod = W.Module("UI.Stow.List", { "Stow.Core", "Stow.Data", "Stow.Timetable", "Stow.List", "UI.Stow.Card", "UI.Kit" })
if not Stow.ENABLED then return end
local T = W.Theme
local UI = W.UI
local Art = W.Mod("UI.Stow.Card")

local WORDS = W.LWords(function() return {
	title = W.L["Passenger list"],
	missing = W.L["Not picked up yet"],
	clean = W.L["Clean pickup"],
	nobody = W.L["Nobody on board yet."],
} end)

-- [data]
local function when(at)
	local short = W.Locale.ShortDate and W.Locale.ShortDate(at)
	if short then return short end
	local ok, s = pcall(date, "%d %b", at)
	return ok and s or "?"
end

-- how many are out now and not picked up
local function outNow()
	local spots, day, now = Stow.Today()
	if not spots then return 0 end
	local n = 0
	for _, s in ipairs(Stow.Visible(spots, now)) do
		if not Stow.Got(day, s.id) then n = n + 1 end
	end
	return n
end

-- Mod.Data(chosen, out) -> { title, count, empty (words while nobody is on board), cells = { { id, creature, name, got, chosen, tip } x 8 },
-- hero = { id, creature, got, name, text (bio or hint), said (joke), times, first, best, clean } }. chosen: a creature's id; none: the
-- one picked up most lately, else the first
function Mod.Data(chosen, out)
	out = out or {}
	local got, of = Stow.Count()
	out.title, out.count = WORDS.title, W.Lf("%d of %d picked up", got, of)
	out.empty = got == 0 and WORDS.nobody .. " " .. W.Lf("%d are out today.", outNow()) or nil
	local latest
	if not Stow.BY_ID[chosen or ""] then
		chosen = nil
		for _, c in ipairs(Stow.CREATURES) do
			local e = Stow.Entry(c.id)
			local at = e and (W.Num(e.first) or 0)
			if at and (not latest or at > latest) then latest, chosen = at, c.id end
		end
		chosen = chosen or Stow.CREATURES[1].id
	end
	out.cells = out.cells or {}
	for i, c in ipairs(Stow.CREATURES) do
		local it = out.cells[i] or { id = c.id, creature = c }
		it.got = Stow.Entry(c.id) ~= nil
		it.name, it.tip = it.got and c.name or "", it.got and c.name or WORDS.missing
		it.chosen = c.id == chosen
		out.cells[i] = it
	end
	local c, e = Stow.BY_ID[chosen], Stow.Entry(chosen)
	local h = { id = chosen, creature = c, got = e ~= nil, name = e and c.name or WORDS.missing, text = e and Stow.Bio(c.id) or Stow.Hint(c.id) }
	if e then
		h.said = Stow.Joke(c.id)
		h.times = W.Lf("x%d", tonumber(e.n) or 1)
		h.first = e.first and W.Lf("First picked up: %s, %s", W.PlaceLabel(e.where), when(e.first)) or nil
		h.best = e.best and W.Lf("Best time: %s", Stow.Duration(e.best)) or nil
		h.clean = e.clean and WORDS.clean or nil
	end
	out.hero = h
	return out
end

-- [acts]
local page

Mod.Acts = {
	choose = function(id)
		page.chosen = id
		return (Stow.Safe("list", page.draw))
	end,
	back = function() return (Stow.Safe("back", Stow.OpenShelf)) end,
}

-- [draw]
local HERO = { ring = 148, creature = 88, star = 14, between = 14 }
local CELL = { slot = 50, name = 3, cols = 4, ring = 3, over = 12, under = 6 } -- (over: a long name may reach into the free room beside it; under: air between a name and the ring of the row below)

local function buildHero(parent)
	local h = CreateFrame("Frame", nil, parent)
	local c = T.Column(h, { pad = 0, gap = "gap.small" })
	h.column, h.rows = c, {}
	h.bed = CreateFrame("Frame", nil, c.body)
	h.bed:SetHeight(HERO.ring)
	c:Add(h.bed)
	h.portal = W.FX.Portal(h.bed, HERO.ring, { ring = true })
	if h.portal then h.portal:SetPoint("CENTER", h.bed, "CENTER") end
	h.over = CreateFrame("Frame", nil, h.bed)
	h.over:SetAllPoints(h.bed)
	Art.Over(h.over, h.bed)
	h.creature = Art.Creature(h.over, HERO.creature)
	h.creature:SetPoint("CENTER", h.bed, "CENTER", 0, 2)
	local function line(size, tone, weight, gap)
		local fs = T.Text(c.body, size, tone, "CENTER", weight)
		h.rows[#h.rows + 1] = c:Add(c:Row({ fs }, { fill = fs }), { gap = gap })
		return fs
	end
	h.name = line("title", "white", "bold", "gap.usual")
	h.text = line("body", "white", "regular", 6)
	h.said = line("sub", "accent", "medium", "gap.usual")
	h.first = line("sub", "quiet", "regular", "gap.usual")
	-- the best time, and beside it the clean star with its words; under it where both are too long
	h.clean = CreateFrame("Frame", nil, c.body)
	h.best = T.Text(h.clean, "sub", "quiet", "LEFT", "regular")
	h.clean.icon = T.Icon(h.clean, "star", HERO.star, "gold", "ARTWORK")
	h.clean.words = T.Text(h.clean, "sub", "fare", "LEFT", "bold")
	h.clean.words:SetPoint("LEFT", h.clean.icon, "RIGHT", 6, 0)
	function h.clean.Fit(self, width)
		local star = self.icon:IsShown() and HERO.star + 6 or 0
		local best = (h.best.wuberText or "") ~= "" and math.min(width, math.ceil(T.FitWidth(h.best, h.best.wuberText)) + 2) or 0
		local words = star > 0 and math.min(width - star, math.ceil(T.FitWidth(self.words, self.words.wuberText or "")) + 2) or 0
		local high, second = math.max(best > 0 and T.FitPart(h.best, best) or 0, HERO.star), words > 0 and T.FitPart(self.words, words) or 0
		local between = best > 0 and words > 0 and HERO.between or 0
		local two = best + between + star + words > width
		local x = math.floor((width - (two and best or best + between + star + words)) / 2)
		T.PlaceOnce(h.best, "LEFT", self, "TOPLEFT", x, -high / 2)
		T.PlaceOnce(self.icon, "LEFT", self, "TOPLEFT", two and math.floor((width - star - words) / 2) or x + best + between, two and -(high + 4 + second / 2) or -high / 2)
		high = two and high + 4 + second or math.max(high, second)
		self:SetSize(width, high)
		return high
	end
	h.rows[#h.rows + 1] = c:Add(h.clean)
	for _, part in ipairs(h.rows) do Art.Over(part, h.bed) end
	return h
end
local function paintHero(h, d)
	h.creature:Set(d.creature, d.got and "calm" or "shadow")
	h.name:SetText(d.times and d.name .. "  " .. d.times or d.name)
	h.name:SetTextColor(T.RGB(d.got and "white" or "quiet"))
	h.text:SetText(d.text)
	h.said:SetText(d.said or "")
	h.first:SetText(d.first or "")
	h.best:SetText(d.best or "")
	h.clean:SetShown(d.best ~= nil or d.clean ~= nil)
	h.clean.icon:SetShown(d.clean ~= nil)
	h.clean.words:SetText(d.clean or "")
	if h.portal then h.portal:Set({ power = d.got and 1 or 0.35, open = d.got and 1 or 0.7 }) end
end

-- One place of the album
local function buildCell(parent)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b.ring = T.Icon(b, "ring", CELL.slot + 2 * CELL.ring, "accent", "ARTWORK")
	b.slot = Art.Slot(b, CELL.slot)
	b.slot:SetPoint("TOP", b, "TOP", 0, -CELL.ring)
	b.ring:SetPoint("CENTER", b.slot, "CENTER")
	b.name = T.Text(b, "caption", "white", "CENTER", "medium")
	b.name:SetPoint("TOP", b.slot, "BOTTOM", 0, -CELL.name - CELL.ring)
	T.Press(b)
	b:SetScript("OnClick", function(self) UI.Act(Mod, "choose", self.id) end)
	T.Tip(b, function(self) return self.tip end)
	function b.Fit(self, width)
		local high = CELL.slot + 2 * CELL.ring + CELL.name + math.max(T.TextHeight(self.name, 1), T.FitPart(self.name, width + CELL.over)) + (self.last and 0 or CELL.under)
		self:SetSize(width, high)
		return high
	end
	function b.flowNeed() return CELL.slot + 2 * CELL.ring end
	function b.flowMin() return CELL.slot + 2 * CELL.ring end
	return b
end
local function paintCells(cells, list)
	for i, b in ipairs(cells) do
		local it = list[i]
		b.id, b.tip = it.id, it.tip
		b.slot:Put(it.creature, it.got)
		b.name:SetText(it.name)
		b.ring:SetShown(it.chosen)
	end
end

local function buildParts(p)
	local c = p.column
	p.hero = c:Add(buildHero(c.body))
	p.empty = T.Text(c.body, "sub", "quiet", "CENTER", "medium")
	p.emptyRow = c:Add(c:Row({ p.empty }, { fill = p.empty }), { gap = "gap.big" })
	p.cells = {}
	for i = 1, 8 do
		p.cells[i] = buildCell(c.body)
		p.cells[i].last = i > 8 - CELL.cols -- (nothing stands under the last row)
	end
	c:Add(c:Grid(p.cells, { cols = CELL.cols, gap = 0 }), { gap = 14 })
	c.sleeper = { portal = p.hero.portal, spot = p.hero.bed }
	p.soft = { p.hero.bed, p.emptyRow }
	for _, part in ipairs(p.hero.rows) do p.soft[#p.soft + 1] = part end
	for _, part in ipairs(p.cells) do p.soft[#p.soft + 1] = part end
end
local function paint(p, d)
	p.data = d
	paintHero(p.hero, d.hero)
	p.empty:SetText(d.empty or "")
	p.frame.small:SetText(d.count)
	paintCells(p.cells, d.cells)
	p.column:Redrawn(p.soft)
end

-- [end]
local function draw() paint(page, Mod.Data(page.chosen, page.data)) end

local function buildPage()
	if page then return page end
	local body = UI.GetTab and UI.GetTab("Ride")
	if not (body and UI.AddPage) then return nil end
	local f = Stow.PageFrame(body, WORDS.title, function() UI.Act(Mod, "back") end, true)
	page = { frame = f, column = W.Mod("UI.Rider.FlightMap").Scroller(f.view), draw = draw }
	buildParts(page)
	page.enter = function()
		Stow.Safe("list", draw)
		page.column.scroll:ScrollTo(0, true)
	end
	UI.AddPage("stowList", page, 3)
	return page
end

-- Stow.OpenList(id): the Passenger list page, with that creature chosen (none: the latest). False when Stowaways is off.
function Stow.OpenList(id)
	if not Stow.IsOn() then return false end
	if UI.CloseSettings and UI.state and UI.state.settingsOpen then UI.CloseSettings(true) end
	UI.Toggle(true)
	if not buildPage() then return false end
	page.chosen = id
	if page.frame:IsShown() then Stow.Safe("list", draw) end -- (open already: another one is picked)
	UI.Show("stowList")
	return true
end

W.Listen("STOW", function(what)
	if not (page and page.frame:IsShown()) then return end
	if what == "off" then
		Art.Leave(page.frame, "stowList")
	else
		Stow.Safe("list", draw)
	end
end)
