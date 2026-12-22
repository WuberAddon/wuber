-- Module: UI.Rider.Shelf
-- Purpose: the Trophy shelf: every milestone, driver title and rider level in groups, each with one line on how to earn it.
-- API: UI.OpenShelf, UI.CloseShelf, UI.ShelfShown, UI.ShelfGroups, UI.ShelfFrame, Mod.Data, Mod.fill
-- Internals: GROUPS, rankCount, titlesInto, levelsInto, titlePicture, buildRow, buildGroup, build
-- Uses: UI.Kit
-- Later: UI.Rider.Trips (UI.trips.body it opens over; Items, Item, MedalItem, Medal), Drive.Rank (RankCount), FX.Effects
--   (TITLE_IDS, TitleSheet, TitleFirst, SheetInfo, FrameCoords), all at run time
-- Events: listens Listen MILESTONE, Listen DRIVE_RANK; fires (none)
-- Standalone: no
-- Test: tests/v3_trips/shelf_test.lua
-- Also tested in: tests/look260/trophy_shelf_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
-- A sheet (T.Sheet) over the Trips page, opened by the trophy beside its milestones (Acts.shelf there); it closes with the page.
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
		it.tile, it.titleId = "trophy", W.FX.TITLE_IDS and W.FX.TITLE_IDS[i]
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
		got, total = got + mine, total + #list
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
local function titlePicture(id)
	local FX = W.FX
	local name = id and FX.TitleSheet and FX.TitleSheet(id)
	local info = name and FX.SheetInfo(name)
	if not info then return nil end
	return function(tex)
		tex:SetTexture(T.MEDIA .. "fx\\" .. info.file)
		tex:SetTexCoord(FX.FrameCoords(name, FX.TitleFirst(id)))
		return true
	end
end

local FIELDS = { "title", "how", "earned", "tile", "icon", "top", "titleId", "tip" }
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
	r.medal.paint = titlePicture(it.titleId)
	r.medal:SetMedal(it.tile, it.icon, it.earned)
end

local function buildGroup(column, i, id)
	local head = T.Text(column.body, "heading", "white", "LEFT", "bold")
	head.count, head.group = T.Text(column.body, "sub", "quiet", "RIGHT", "regular"), id
	head.list = T.List(column.body, { scroll = false, gap = "gap.big", fields = FIELDS, build = buildRow, paint = paintRow })
	column:Add(column:Row({ head, head.count }, { fill = head.count }), { gap = i > 1 and ROOM.section or 0 })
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
	sheet.column:Layout()
end

local function build()
	local host = UI.trips and UI.trips.body
	if sheet or not host then return sheet end
	sheet = T.Sheet(host, 480, W.L["Trophy shelf"])
	-- (a column of its own: a sheet as tall as its column would reach up to the window's buttons)
	sheet.column = T.Column(sheet.body, { pad = 16, scroll = true, colour = "panel" })
	sheet.scroll = sheet.column.scroll
	-- (never an open sheet nobody can see)
	host:HookScript("OnHide", function() if sheet.open then sheet:Close(true) end end)
	return sheet
end

-- over the Trips page, which must have been made -> the sheet, or nil
function UI.OpenShelf()
	if not build() then return nil end
	-- as tall as the page, the window's header row left free
	sheet:SetSheetHeight(math.max(240, (N(sheet:GetParent():GetHeight()) or 0) - UI.HEAD_ROW - 4))
	Mod.fill()
	sheet.scroll:ScrollTo(0, true)
	sheet:Open()
	return sheet
end

function UI.CloseShelf()
	if sheet and sheet.open then sheet:Close() end
end

function UI.ShelfShown() return sheet ~= nil and sheet.open == true and sheet:IsVisible() == true end

-- (tests, the Lab) the sheet, its rows and its headings
function UI.ShelfFrame() return sheet, rows, heads end

-- [end]
local function again()
	if UI.ShelfShown() then Mod.fill() end
end
W.Listen("MILESTONE", again)
W.Listen("DRIVE_RANK", again)
