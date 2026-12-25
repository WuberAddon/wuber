-- Module: UI.Rider.Shelf
-- Purpose: (2.6.0) the Trophy shelf: every milestone, driver title and rider level on one page in the flat phone
--   look, earned ones in colour, the rest grey with one line on how to earn them, in groups (Rides, Places, Time
--   saved, Extras, Driver titles, Rider levels). Opened from the Milestones card on the Trips tab (its trophy button).
-- API: UI.OpenShelf, UI.CloseShelf, UI.ShelfShown, UI.ShelfGroups, UI.ShelfFrame
-- Internals: GROUPS, sheet, rows, heads, groups, build, fill, medal, heightOf, place
-- Uses: UI.Kit
-- Later: Core.Stats (W.MILESTONES, W.TIERS, W.RANKS, W.Tier), Drive.Rank (DR.RankCount), FX.Effects (FX.SheetInfo,
--   FX.TitleFirst, FX.TITLE_IDS), UI.Moments (UI.MilestoneTile, UI.MilestoneIcon), UI.Rider.Trips (UI.trips), all at
--   run time
-- Events: listens MILESTONE, DRIVE_RANK; fires (none)
-- Standalone: no
-- Test: tests/look260/trophy_shelf_test.lua
-- From: new in Wuber 2.6.0
--
-- The page is a sheet (T.Sheet) over the Trips tab, the height of the tab, with the window's header left free. A
-- milestone is its family's round tile under its white glyph (UI.MilestoneTile, UI.MilestoneIcon), ms_tile_lock
-- before it is earned; a driver title is its medal from Media/fx/title_emblems (the first frame, still); a rider
-- level its metal medal (Media/tier_*). A title or a level not earned yet is drawn grey (desaturated, dimmed).
-- Under each name, one line on how to earn it (it wraps whole in a longer language, never cut). Read only: opening
-- the shelf writes nothing (milestones are recorded by W.CheckMilestones as before), sends nothing.

local _, W = ...
local Mod = W.Module("UI.Rider.Shelf", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local T = W.Theme
local Try = T.Try
local UI = W.UI

local PAD, ICON, GAP = 16, 40, 12
local TEXT_X = PAD + ICON + GAP
local HEAD_H, ROW_PAD = 30, 8
local TIER_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }

-- The groups, in order: the milestone groups (W.MILESTONES[i].group), then the driver titles and the rider levels.
local GROUPS = W.LWords(function() return {
	{ id = "rides", title = W.L["Rides"] },
	{ id = "places", title = W.L["Places"] },
	{ id = "time", title = W.L["Time saved"] },
	{ id = "extras", title = W.L["Extras"] },
	{ id = "driving", title = W.L["Driving"] },
	{ id = "titles", title = W.L["Driver titles"] },
	{ id = "levels", title = W.L["Rider levels"] },
} end)

local sheet -- the T.Sheet (built on the first open, on the Trips tab's body)
local rows, heads = {}, {}

-- an earned day as the Trips tab writes it (the language's short date, else "5 Dec")
local function day(at)
	at = N(at)
	if not at or at <= 0 or type(date) ~= "function" then return nil end
	local shown = W.Locale and type(W.Locale.ShortDate) == "function" and call(W.Locale.ShortDate, at)
	if shown then return shown end
	local ok, text = pcall(date, "%d %b", at)
	if ok and type(text) == "string" then return (text:gsub("^0", "")) end
	return nil
end

local function earnedMap()
	local db = W.db
	return (type(db) == "table" and type(db.milestones) == "table") and db.milestones or {}
end

local function rankCount()
	local DR = W.Drive
	if type(DR) ~= "table" then return 0 end
	return N(call(DR.RankCount)) or 0
end

-- The shelf's content: { { id, title, items = { { id, kind ("milestone" | "title" | "level"), name, how, earned,
-- tile, icon, titleId, at } } } }, every group in GROUPS order (an empty one left out). Read only.
function UI.ShelfGroups()
	local byId, out = {}, {}
	for _, g in ipairs(GROUPS) do
		local e = { id = g.id, title = g.title, items = {} }
		byId[g.id] = e
		out[#out + 1] = e
	end
	local got = earnedMap()
	for _, m in ipairs(type(W.MILESTONES) == "table" and W.MILESTONES or {}) do
		if type(m) == "table" and S(m.id) then
			local g = byId[m.group or "extras"] or byId.extras
			local at = got[m.id]
			local earned = at ~= nil and at ~= false
			g.items[#g.items + 1] = { id = m.id, kind = "milestone", name = S(m.name) or m.id, how = S(m.desc) or "",
				earned = earned, at = N(at), tile = UI.MilestoneTile and UI.MilestoneTile(m.id, earned) or "ms_tile_lock",
				icon = UI.MilestoneIcon and UI.MilestoneIcon(m.id, m) or "star" }
		end
	end
	-- driver titles: W.RANKS rung by rung, earned from this character's verified summons (a Learner from the first)
	local n = rankCount()
	local FX = W.FX
	for i, r in ipairs(type(W.RANKS) == "table" and W.RANKS or {}) do
		local at = N(r.at) or 0
		local need = math.max(1, at)
		byId.titles.items[#byId.titles.items + 1] = { id = "title" .. i, kind = "title", name = S(r.label) or S(r.title) or "",
			how = need <= 1 and W.L["Get your first verified summon as a driver."] or W.Lf("Reach %s verified summons as a driver.", need),
			earned = n >= need, topRank = i >= (W.TOP_RANK_RUNG or 9),
			titleId = type(FX) == "table" and type(FX.TITLE_IDS) == "table" and FX.TITLE_IDS[i] or nil }
	end
	-- rider levels: Bronze, Silver, Gold (W.TIERS), from the lifetime rides
	local tier = N(call(W.Tier)) or 0
	for i, t in ipairs(type(W.TIERS) == "table" and W.TIERS or {}) do
		byId.levels.items[#byId.levels.items + 1] = { id = "tier" .. i, kind = "level", name = W.Lf("%s rider", t.name),
			how = W.Lf("Take %s rides.", t.at), earned = tier >= i, icon = TIER_MEDAL[i] or "trophy" }
	end
	local kept = {}
	for _, g in ipairs(out) do if #g.items > 0 then kept[#kept + 1] = g end end
	return kept
end

-- n wrapped lines of a size: the text's own height and the spacing between them
local function heightOf(n, size) return n * T.DrawnSize(size) + (n - 1) * T.Spacing(size) end

-- a title's medal: the first (still) frame of its run in its title sheet (title_emblems or title_emblems_top)
local function medal(tex, id)
	local FX = W.FX
	local info0 = type(FX) == "table" and type(FX.BookInfo) == "function" and id and FX.BookInfo or nil
	local gold = info0 and type(W.VigGold) == "function" and type(W.Me) == "function" and call(W.VigGold, W.Me()) == true
	local book = info0 and (gold and call(info0, "title_" .. id .. "_gold") or call(info0, "title_" .. id)) or nil
	local sheetName = (type(book) == "table" and S(book.sheet)) or "title_emblems"
	local info = type(FX) == "table" and type(FX.SheetInfo) == "function" and call(FX.SheetInfo, sheetName) or nil
	local first = (type(book) == "table" and N(book.first)) or (type(FX) == "table" and type(FX.TitleFirst) == "function" and call(FX.TitleFirst, id)) or nil
	if type(info) ~= "table" or not first or not (N(info.cell) and N(info.w) and N(info.h)) then return false end
	local cols = N(info.cols) or math.floor(info.w / info.cell)
	local col, row = first % cols, math.floor(first / cols)
	tex:SetTexture(T.MEDIA .. "fx\\" .. info.file)
	tex:SetTexCoord(col * info.cell / info.w, (col + 1) * info.cell / info.w, row * info.cell / info.h, (row + 1) * info.cell / info.h)
	return true
end

local function buildRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r.tile = T.Icon(r, "ms_tile_lock", ICON, "white", "ARTWORK")
	r.tile:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -ROW_PAD)
	r.glyph = T.Icon(r, "ms_car", ICON, "white", "OVERLAY")
	r.glyph:SetPoint("CENTER", r.tile, "CENTER")
	r.name = T.Text(r, "sub", "white", "LEFT", "bold")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", TEXT_X, -ROW_PAD)
	Try(r.name, "SetWordWrap", true)
	Try(r.name, "SetJustifyV", "TOP")
	r.how = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.how:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	Try(r.how, "SetWordWrap", true)
	Try(r.how, "SetJustifyV", "TOP")
	r:EnableMouse(true)
	T.Tip(r, function(self) return self.item and self.item.name end, function(self)
		local it = self.item
		if not it then return nil end
		if it.earned then
			local when = day(it.at)
			return (when and W.Lf("Earned on %s. ", when) or W.L["Earned. "]) .. (it.how or "")
		end
		return W.Lf("How to earn: %s", it.how or "")
	end)
	return r
end

-- one item on its row; returns the row's height
local function fillRow(r, it, width)
	r.item = it
	local room = math.max(60, width - TEXT_X - PAD)
	r.name:SetWidth(room)
	r.how:SetWidth(room)
	r.name:SetText(it.name or "")
	r.how:SetText(it.how or "")
	local nl = math.max(1, N(T.ParaLines(it.name or "", "sub", "bold", room)) or 1)
	local hl = math.max(1, N(T.ParaLines(it.how or "", "caption", "regular", room)) or 1)
	nl = T.ParaFit(r.name, nl, function(k) return heightOf(k, "sub") end)
	hl = T.ParaFit(r.how, hl, function(k) return heightOf(k, "caption") end)
	r.name:SetTextColor(T.RGB(it.earned and (it.topRank and "gold" or "white") or "muted"))
	-- the picture: a milestone's tile and glyph; a title's or a level's medal, grey until it is earned
	Try(r.tile, "SetTexCoord", 0, 1, 0, 1)
	Try(r.tile, "SetDesaturated", false)
	r.tile:SetVertexColor(1, 1, 1, 1)
	if it.kind == "milestone" then
		T.SetIcon(r.tile, it.tile or "ms_tile_lock")
		T.SetIcon(r.glyph, it.icon or "star")
		r.glyph:Show()
	else
		if not (it.kind == "title" and medal(r.tile, it.titleId)) then
			T.SetIcon(r.tile, it.icon or "trophy")
		end
		r.glyph:Hide()
		if not it.earned then
			Try(r.tile, "SetDesaturated", true)
			r.tile:SetVertexColor(0.62, 0.6, 0.7, 0.75)
		end
	end
	r.earned = it.earned
	local textH = heightOf(nl, "sub") + 2 + heightOf(hl, "caption")
	local h = math.max(ICON, textH) + ROW_PAD * 2
	r:SetHeight(h)
	return h
end

local function headFor(i, parent)
	local h = heads[i]
	if not h then
		h = T.Text(parent, "body", "white", "LEFT", "bold")
		heads[i] = h
		h.count = T.Text(parent, "caption", "muted", "RIGHT", "regular")
	end
	return h
end

local function fill()
	if not sheet then return end
	local content = sheet.scroll.content
	local width = N(sheet.scroll:GetWidth()) or 0
	if width < 100 then width = N(sheet.card:GetWidth()) or 360 end
	local groups = UI.ShelfGroups()
	local y, n, got, total = 6, 0, 0, 0
	for gi, g in ipairs(groups) do
		local head = headFor(gi, content)
		local gGot = 0
		for _, it in ipairs(g.items) do if it.earned then gGot = gGot + 1 end end
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(y + 6))
		head:SetWidth(width - PAD * 2 - 60)
		head:SetText(g.title)
		head.count:ClearAllPoints()
		head.count:SetPoint("TOPRIGHT", content, "TOPRIGHT", -PAD, -(y + 8))
		head.count:SetText(W.Lf("%s of %s", gGot, #g.items))
		head:Show()
		head.count:Show()
		head.group = g.id
		y = y + HEAD_H
		for _, it in ipairs(g.items) do
			n = n + 1
			local r = rows[n]
			if not r then
				r = buildRow(content)
				rows[n] = r
			end
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			r:SetWidth(width)
			r.group = g.id
			y = y + fillRow(r, it, width)
			r:Show()
			total = total + 1
			if it.earned then got = got + 1 end
		end
		y = y + 6
	end
	for i = n + 1, #rows do rows[i]:Hide() end
	for i = #groups + 1, #heads do heads[i]:Hide() heads[i].count:Hide() end
	sheet:SetTitle(W.L["Trophy shelf"], W.Lf("%s of %s earned", got, total))
	sheet.got, sheet.total = got, total
	sheet.scroll:SetContentHeight(y + 10)
end

-- the sheet the height of the Trips tab (its body), the window's header row left free
local function place()
	local tr = UI.trips
	local host = type(tr) == "table" and tr.body or nil
	if not (sheet and host) then return end
	-- (the tab's body reaches up under the window's buttons: the card's title row and x stay below them)
	local h = (N(host:GetHeight()) or 500) - (N(UI.HEAD_ROW) or 44) - 4
	sheet:SetSheetHeight(math.max(240, h))
end

local function build()
	local tr = UI.trips
	local host = type(tr) == "table" and tr.body or nil
	if not host then return nil end
	if sheet and sheet.host == host then return sheet end
	sheet = T.Sheet(host, 480, W.L["Trophy shelf"])
	sheet.host = host
	-- leaving the Trips tab (or closing the window) puts the shelf away at once: never an open sheet nobody can see
	host:HookScript("OnHide", function() if sheet and sheet.open then sheet:Close(true) end end)
	sheet.scroll = T.Scroll(sheet.body, { colour = "panel" })
	sheet.scroll:SetPoint("TOPLEFT", sheet.body, "TOPLEFT", 0, -4)
	sheet.scroll:SetPoint("BOTTOMRIGHT", sheet.body, "BOTTOMRIGHT", 0, 8)
	rows, heads = {}, {}
	return sheet
end

-- Opens the Trophy shelf over the Trips tab (the tab must have been built). Returns the sheet, or nil.
function UI.OpenShelf()
	local sh = build()
	if not sh then return nil end
	place()
	sh.scroll:ScrollTo(0, true)
	sh:Open()
	fill()
	return sh
end

function UI.CloseShelf()
	if sheet and sheet.open then sheet:Close() end
end

function UI.ShelfShown()
	return sheet ~= nil and sheet.open == true and sheet:IsVisible() == true
end

-- (tests) the sheet, its rows and its group headings
function UI.ShelfFrame()
	return sheet, rows, heads
end

local function refresh()
	if UI.ShelfShown() then fill() end
end
W.Listen("MILESTONE", refresh)
W.Listen("DRIVE_RANK", refresh)

Mod.fill = fill
