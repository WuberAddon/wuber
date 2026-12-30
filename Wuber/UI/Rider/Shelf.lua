-- Module: UI.Rider.Shelf
-- Purpose: the Trophy shelf: every milestone, driver title and rider level in groups, each with one line on how to earn it.
-- API: UI.OpenShelf, UI.CloseShelf, UI.ShelfShown, UI.ShelfGroups, UI.ShelfFrame, Mod.Data, Mod.fill
-- Internals: GROUPS, rankCount, titlesInto, levelsInto, titlePicture, buildRow, buildGroup, home, build
-- Uses: UI.Kit
-- Later: UI.Rider.Trips (UI.trips, which it opens over; Items, Item, MedalItem, Medal, Scrolling, Cover), Drive.Rank (RankCount), FX.Effects
--   (TITLE_IDS, TitleSheet, TitleFirst, SheetInfo, FrameCoords), all at run time
-- Events: listens Listen MILESTONE, Listen DRIVE_RANK; fires (none)
-- Standalone: no
-- Test: tests/v3_trips/shelf_test.lua
-- Also tested in: tests/look260/trophy_shelf_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
-- A sheet (T.Sheet) on the Trips page, opened by the trophy beside its milestones (Acts.shelf there); it closes with the page. Narrow,
-- it takes the page's place under the header; wide, that of the milestones' card, and the trips beside it stay as they are.
-- What is not earned yet is grey. It only reads: opening it writes nothing and sends nothing.

local _, W = ...
local Mod = W.Module("UI.Rider.Shelf", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")

local T, UI = W.Theme, W.UI
local S, N, call = KitMod.S, KitMod.N, KitMod.call

local function trips() return W.Mod("UI.Rider.Trips") end

-- [data]
local TIER_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }
-- the milestones' groups (W.MILESTONES[i].group), then the driver titles and the rider levels
local GROUPS = W.LWords(function() return {
	{ id = "rides", title = W.L["Rides"] },
	{ id = "places", title = W.L["Places"] },
	{ id = "time", title = W.L["Time saved"] },
	{ id = "extras", title = W.L["Extras"] },
	{ id = "driving", title = W.L["Driving"] },
	{ id = "titles", title = W.L["Driver titles"] },
	{ id = "levels", title = W.L["Rider levels"] },
} end)

local function howTip(it) return it.earned and W.L["Earned. "] .. it.how or W.Lf("How to earn: %s", it.how) end

-- driver titles: earned by this character's verified summons, the first title by the first of them
local function titlesInto(list)
	local n = type(W.Drive) == "table" and N(call(W.Drive.RankCount)) or 0
	for i, rank in ipairs(W.RANKS) do
		local need = math.max(1, N(rank.at) or 0)
		local it = trips().Item(list, "title" .. i, howTip)
		it.title = S(rank.label) or S(rank.title) or ""
		it.how = need == 1 and W.L["Get your first verified summon as a driver."] or W.Lf("Reach %s verified summons as a driver.", need)
		it.earned, it.top = n >= need, i >= (W.TOP_RANK_RUNG or 9)
		it.tile, it.rung = "trophy", i
	end
end

-- rider levels, from the lifetime rides
local function levelsInto(list)
	local tier = N(call(W.Tier)) or 0
	for i, level in ipairs(W.TIERS) do
		local it = trips().Item(list, "tier" .. i, howTip)
		it.title, it.how = W.Lf("%s rider", level.name), W.Lf("Take %s rides.", level.at)
		it.earned, it.tile = tier >= i, TIER_MEDAL[i] or "trophy"
	end
end

function Mod.Data(_, out)
	out = out or {}
	out.groups = out.groups or {}
	local got, total = 0, 0
	for i, group in ipairs(GROUPS) do
		local g = out.groups[i] or { id = group.id }
		out.groups[i] = g
		local list, mine = trips().Items(g, "items"), 0
		if group.id == "titles" then
			titlesInto(list)
		elseif group.id == "levels" then
			levelsInto(list)
		else
			for _, m in ipairs(W.MILESTONES) do
				if (m.group or "extras") == group.id then trips().MedalItem(list, m) end
			end
		end
		trips().Items()
		for _, it in ipairs(list) do if it.earned then mine = mine + 1 end end
		g.title, g.count = group.title, W.Lf("%s of %s", mine, #list)
		-- (the count at the top is the milestones', the same as on the page the shelf opens from: titles and levels have their own beside their names)
		if group.id ~= "titles" and group.id ~= "levels" then got, total = got + mine, total + #list end
	end
	out.title, out.count, out.got, out.total = W.L["Trophy shelf"], W.Lf("%s of %s earned", got, total), got, total
	return out
end

function UI.ShelfGroups() return Mod.Data().groups end

-- [draw]
local MEDAL, ROOM = 44, { text = 12, section = 24, row = 14 }
local sheet -- the T.Sheet, made at the first open
local shown -- what it shows (Mod.Data)
local rows, heads = {}, {} -- as they stand, from the top

-- a driver title's own medal: the first picture of its run
local function titlePicture(rung)
	local FX = W.FX
	local id = rung and FX.TITLE_IDS and FX.TITLE_IDS[rung]
	local name = id and FX.TitleSheet and FX.TitleSheet(id)
	local info = name and FX.SheetInfo(name)
	if not info then return nil end
	return function(tex)
		tex:SetTexture(T.MEDIA .. "fx\\" .. info.file)
		tex:SetTexCoord(FX.FrameCoords(name, FX.TitleFirst(id)))
		return true
	end
end

local FIELDS = { "title", "how", "earned", "tile", "icon", "top", "rung", "tip" }
local function buildRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r.medal = trips().Medal(r, MEDAL)
	r.medal:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.tile = r.medal.tile
	r.name, r.how = T.Text(r, "body", "white", "LEFT", "bold"), T.Text(r, "sub", "quiet", "LEFT", "regular")
	r.how:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	function r.Fit(self, width)
		local room = width - MEDAL - ROOM.text
		local words = T.FitPart(self.name, room) + 2 + T.FitPart(self.how, room)
		local h = math.max(MEDAL, words)
		self.name:SetPoint("TOPLEFT", self, "TOPLEFT", MEDAL + ROOM.text, -math.floor((h - words) / 2))
		self:SetSize(width, h)
		return h
	end
	r:EnableMouse(true)
	T.Tip(r, function(self) return self.item and self.item.title end, function(self) return self.item.tip() end)
	return r
end
local function paintRow(r, it)
	r.item, r.earned = it, it.earned
	r.name:SetText(it.title)
	r.name:SetTextColor(T.RGB(not it.earned and "quiet" or it.top and "fare" or "white"))
	r.how:SetText(it.how)
	r.medal.paint = titlePicture(it.rung)
	r.medal:SetMedal(it.tile, it.icon, it.earned)
end

local function buildGroup(column, i, id)
	local head = T.Text(column.body, "heading", "white", "LEFT", "bold")
	head.count, head.group = T.Text(column.body, "sub", "quiet", "RIGHT", "regular"), id
	head.list = T.List(column.body, { scroll = false, gap = "gap.big", fields = FIELDS, build = buildRow, paint = paintRow })
	head.line = column:Row({ head, head.count }, { fill = head.count })
	column:Add(head.line, { gap = i > 1 and ROOM.section or 0 })
	column:Add(head.list, { gap = ROOM.row })
	return head
end

function Mod.fill()
	if not sheet then return end
	shown = Mod.Data(nil, shown)
	sheet:SetTitle(shown.title, shown.count)
	sheet.got, sheet.total = shown.got, shown.total
	for i = #rows, 1, -1 do rows[i] = nil end
	for i, g in ipairs(shown.groups) do
		local head = heads[i] or buildGroup(sheet.column, i, g.id)
		heads[i] = head
		head:SetText(g.title)
		head.count:SetText(g.count)
		head.list:Set(g.items)
		for _, it in ipairs(g.items) do
			local row = head.list:Row(it.id)
			row.group, rows[#rows + 1] = g.id, row
		end
	end
	local c, n = sheet.column, #heads
	c:Layout()
	for i, head in ipairs(heads) do c.soft[i] = head.line end
	for i, row in ipairs(rows) do c.soft[n + i] = row end
	c:Soften()
end

-- its place, a frame as large as the sheet: made once for the narrow page and once for the wide one
local homes = {}
local function home()
	local tr = UI.trips
	local wide = tr.wide and tr.side ~= nil or false
	local f = homes[wide]
	if not f then
		f = CreateFrame("Frame", nil, wide and tr.side.holder or tr.body)
		if wide then
			f:SetAllPoints(tr.side.card)
		else
			f:SetPoint("TOPLEFT", tr.body, "TOPLEFT", 0, -UI.HEAD_ROW - 4)
			f:SetPoint("BOTTOMRIGHT", tr.body, "BOTTOMRIGHT", 0, 0)
		end
		-- (never an open sheet nobody can see)
		f:HookScript("OnHide", function() if sheet and sheet.open and sheet:GetParent() == f then sheet:Close(true) end end)
		homes[wide] = f
	end
	return f
end
local function build(at)
	if sheet then return sheet end
	sheet = T.Sheet(at, 480, W.L["Trophy shelf"])
	sheet.dim:Hide() -- (what is under it is put away, there is nothing to dim)
	-- (a column of its own: it is as tall as its place, whatever is in it)
	sheet.column = trips().Scrolling(sheet.body, { pad = 16, scroll = true })
	sheet.scroll = sheet.column.scroll
	sheet.onClose = function() trips().Cover("shelf", false) end
	return sheet
end

-- on the Trips page, which must have been made -> the sheet, or nil. Open already: it goes to its place in the window of now.
function UI.OpenShelf()
	if not (UI.trips and UI.trips.body) then return nil end
	local at = home()
	build(at)
	if sheet:GetParent() ~= at then
		if sheet.open then sheet:Close(true) end
		sheet:SetParent(at)
		sheet:SetAllPoints(at)
		sheet:SetFrameLevel((N(at:GetFrameLevel()) or 1) + 50)
	end
	sheet:SetSheetHeight(math.max(240, N(at:GetHeight()) or 0))
	sheet.column:SetPoint("BOTTOMRIGHT", sheet.body, "BOTTOMRIGHT", 0, math.floor(T.Look("sheet.radius") * 0.7)) -- (its bar ends over the round corner)
	Mod.fill()
	sheet.scroll:ScrollTo(0, true)
	sheet:Open()
	-- (wide it is a card with page all round: the tab strip's colour, for a sheet that rests on it, would be two square corners)
	if UI.trips.wide then
		sheet.card.rests = false
		if sheet.card.corners then sheet.card.corners:Hide() end
	end
	sheet.column:Soften() -- (now that it stands somewhere)
	trips().Cover("shelf", true)
	return sheet
end

function UI.CloseShelf(instant)
	if sheet and sheet.open then sheet:Close(instant) end
end

function UI.ShelfShown() return sheet ~= nil and sheet.open == true and sheet:IsVisible() == true end

-- (for tests) the sheet, its rows and its headings
function UI.ShelfFrame() return sheet, rows, heads end

-- [end]
local function again()
	if UI.ShelfShown() then Mod.fill() end
end
W.Listen("MILESTONE", again)
W.Listen("DRIVE_RANK", again)
