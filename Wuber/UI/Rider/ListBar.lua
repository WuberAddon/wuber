-- Module: UI.Rider.ListBar
-- Purpose: the thin sort and filter row of Home's driver list (Sort chip, Free only chip; it stands right above the
--   driver rows), and under the list: "N busy drivers hidden · Show", "Seen in the last 48 hours", and the grey line
--   that says listings cannot be checked. Also the one place that decides whether a driver's note may be
--   shown (NoteOf). Reads the roster rules from W.DriverList (Net.DriverList, Build A).
-- API: UI.Rider.ListBar.Order, SetOrder, NextOrder, FreeOnly, SetFreeOnly, NoteOf, Apply, Build, LayoutBar, LayoutFoot
-- Internals: chip, setChip, placeChips; module state freeOnly (session only, never saved)
-- Uses: UI.Kit
-- Later: UI.Rider.Cards (the note on the row and in its tip), UI.Rider.Confirm (the note under the name),
--   UI.Rider.Home (places the bar and the foot, filters and orders the list)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/driverlist/b_ui_test.lua
-- From: new in Wuber 2.4.4
--
-- Sort is kept in W.db.ui.driverSort ("price" = Home's order as it always was, "ready" = open first, then busy by
-- the shortest queue, then paused; "best" (2.6.0) = W.DriverList's overall order: ready now, a complete crew, the
-- shorter queue and usual summon, the lower price, more confirmed summons). The chip goes Price, Ready now, Best. Free only is the rider's choice for this session only: a rider who left it on
-- and sees an empty list next week would think Wuber is dead. Nothing here sends anything: the chips only change
-- what the rider's own list shows; a tap on a recent place is the existing bell (UI.ToggleWatch).

local _, W = ...
local Mod = W.Module("UI.Rider.ListBar", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local T = W.Theme
local UI = W.UI
local INNER = KitMod.INNER
local N = KitMod.N
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown

local SHORT_LIST = 3 -- "Seen in the last 48 hours" shows under a list this short (or an empty one)
local CHIP_H = 30
local GAP = 8

Mod.SHORT_LIST = SHORT_LIST
Mod.freeOnly = false

-- The words (drafts for the maintainer; every one is listed in the pull request).
local WORDS = W.LWords(function() return {
	sortPrice = W.L["Sort: Price"],
	sortReady = W.L["Sort: Ready now"],
	sortBest = W.L["Sort: Best"],
	free = W.L["Free only"],
	line = W.L["Drivers set their own price and note. Wuber can't check them."],
	recent = W.L["Seen in the last 48 hours:"],
	sortTipTitle = W.L["Sort the list"],
	sortTipBody = W.L["Price: open drivers first, then busy, then paused; the cheapest first within each. Ready now: the same, but among busy drivers the shortest queue comes first."] .. " " .. W.L["Best: drivers who can summon you now come first, then the quickest and cheapest."],
	freeTipTitle = W.L["Free only"],
	freeTipBody = W.L["Show only drivers who are open, with nobody waiting and room in their group. Wuber does not keep this switch for next time."],
	lineTipTitle = W.L["Listings are not checked"],
	lineTipBody = W.L["Each driver sets their own price and note. Wuber shows what they send and cannot check it. You pay in the trade window, after the summon."],
	showTipTitle = W.L["Show every driver"],
	showTipBody = W.L["Turn Free only off."],
	recentTipBody = W.L["Places where two or more drivers were seen in the last 48 hours. Tap one to be told when a driver to that place comes online."],
} end)
Mod.WORDS = WORDS

function Mod.hiddenText(n)
	return n .. (n == 1 and W.L[" busy driver hidden · Show"] or W.L[" busy drivers hidden · Show"])
end

local ORDERS = { price = true, ready = true, best = true }
local NEXT = { price = "ready", ready = "best", best = "price" }

-- "price", "ready" or "best" (the saved choice; anything else is price)
function Mod.Order()
	local u = W.db and W.db.ui
	local o = type(u) == "table" and u.driverSort or nil
	return (o ~= "price" and ORDERS[o]) and o or "price"
end

function Mod.SetOrder(order)
	if not W.db then return end
	if type(W.db.ui) ~= "table" then W.db.ui = {} end
	W.db.ui.driverSort = (order ~= "price" and ORDERS[order]) and order or nil
end

-- The order the Sort chip goes to next: Price, Ready now, Best, Price.
function Mod.NextOrder(order) return NEXT[order] or "price" end

function Mod.FreeOnly() return Mod.freeOnly == true end
function Mod.SetFreeOnly(on) Mod.freeOnly = on and true or false end

-- The driver's note as the rider may see it, or nil: none sent, notes turned off (W.db.showDriverNotes == false), or a
-- driver the rider hid. d: a driver view (UI.Drivers / UI.Driver) or a raw driver.
function Mod.NoteOf(d)
	if type(d) ~= "table" then return nil end
	if W.db and W.db.showDriverNotes == false then return nil end
	local key = d.key
	if key and type(W.IsHidden) == "function" and W.IsHidden(key) then return nil end
	local raw = type(d.raw) == "table" and d.raw or d
	local n = raw.note
	if type(n) ~= "string" or n == "" then return nil end
	return n
end

-- The rows Home shows: list (already matched to the search) kept to free drivers while Free only is on, in the
-- chosen order. Returns the new list and how many drivers Free only left out.
function Mod.Apply(list)
	local out, hidden = {}, 0
	local DL = W.DriverList
	for _, d in ipairs(list) do
		if Mod.freeOnly and DL and not DL.FreeOnly(d) then
			hidden = hidden + 1
		else
			out[#out + 1] = d
		end
	end
	local order = Mod.Order()
	if order ~= "price" and DL and #out > 1 then
		local rank, pos = {}, {}
		for i, d in ipairs(DL.Sorted(order)) do rank[d.key] = i end
		for i, d in ipairs(out) do pos[d] = i end
		table.sort(out, function(a, b)
			local ra, rb = rank[a.key] or (100000 + pos[a]), rank[b.key] or (100000 + pos[b])
			if ra ~= rb then return ra < rb end
			return pos[a] < pos[b]
		end)
	end
	return out, hidden
end

-- a chip: the shape of Home's place chips (a button holding a T.Tag)
local function chip(parent, h, onClick, tipTitle, tipBody)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(60, h)
	c.tag = T.Tag(c, "", { h = h, size = "sub", pad = 16 })
	c.tag:SetPoint("LEFT", c, "LEFT", 0, 0)
	c.tag:EnableMouse(false)
	c:RegisterForClicks("LeftButtonUp")
	T.Press(c, { fill = c.tag.fill })
	safeScript(c, "OnClick", onClick)
	if tipTitle then T.Tip(c, tipTitle, tipBody) end
	return c
end

local function setChip(c, label, on)
	local tag = c.tag
	tag.pad, tag.lead = 16, 16
	T.PlaceOnce(tag.label, "LEFT", tag, "LEFT", 16, 0)
	tag:SetTag(label, on and "accent" or "card", on and "white" or "muted")
	c:SetWidth(N(tag:GetWidth()) or 60)
	c:Show()
end

-- Builds the bar and the foot as children of Home's scrolling content. Returns bar, foot.
function Mod.Build(s, content)
	local bar = CreateFrame("Frame", nil, content)
	bar:SetSize(INNER, CHIP_H)
	bar.sort = chip(bar, CHIP_H, function()
		Mod.SetOrder(Mod.NextOrder(Mod.Order()))
		UI.Refresh(true)
	end, WORDS.sortTipTitle, WORDS.sortTipBody)
	bar.sort:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.free = chip(bar, CHIP_H, function()
		Mod.SetFreeOnly(not Mod.freeOnly)
		UI.Refresh(true)
	end, WORDS.freeTipTitle, WORDS.freeTipBody)
	bar:Hide()

	local foot = CreateFrame("Frame", nil, content)
	foot:SetSize(INNER, 24)
	foot.show = CreateFrame("Button", nil, foot)
	foot.show:RegisterForClicks("LeftButtonUp")
	foot.show.label = T.Text(foot.show, "sub", "muted", "LEFT", "regular")
	foot.show.label:SetPoint("LEFT", foot.show, "LEFT", 0, 0)
	foot.show:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, 0)
	T.Press(foot.show)
	safeScript(foot.show, "OnClick", function()
		Mod.SetFreeOnly(false)
		UI.Refresh(true)
	end)
	T.Tip(foot.show, WORDS.showTipTitle, WORDS.showTipBody)
	foot.recent = T.Text(foot, "sub", "muted", "LEFT", "regular")
	T.FitOrWrap(foot.recent)
	foot.recent:SetText(WORDS.recent)
	foot.places = {}
	foot.line = T.Text(foot, "caption", "muted", "LEFT", "regular")
	foot.line:SetWidth(INNER)
	T.FitOrWrap(foot.line)
	foot.line:SetText(WORDS.line)
	foot.hit = CreateFrame("Frame", nil, foot)
	foot.hit:EnableMouse(true)
	foot.hit:SetPoint("TOPLEFT", foot.line, "TOPLEFT", 0, 0)
	foot.hit:SetPoint("BOTTOMRIGHT", foot.line, "BOTTOMRIGHT", 0, 0)
	T.Tip(foot.hit, WORDS.lineTipTitle, WORDS.lineTipBody)
	foot:Hide()
	return bar, foot
end

-- Places the bar at y (content coordinates, down from the top); returns its height (0: hidden).
function Mod.LayoutBar(s, on, y)
	local bar = s.listBar
	if not bar then return 0 end
	if not on then
		bar:Hide()
		return 0
	end
	local order = Mod.Order()
	setChip(bar.sort, order == "ready" and WORDS.sortReady or order == "best" and WORDS.sortBest or WORDS.sortPrice, false)
	setChip(bar.free, WORDS.free, Mod.freeOnly)
	bar.free:ClearAllPoints()
	bar.free:SetPoint("LEFT", bar.sort, "RIGHT", GAP, 0)
	bar:SetSize(INNER, CHIP_H)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", s.content, "TOPLEFT", KitMod.PAD, -y)
	bar:Show()
	return CHIP_H + 14 -- the list's own top gap (UI.LIST_PAD) under the bar, as above it
end

-- Under the list: the hidden count, the recent places, and the listings note. Places the foot at y; returns its height
-- with the gap under it (0: hidden). hidden: how many drivers Free only left out; shown: rows on the list.
function Mod.LayoutFoot(s, hidden, shown, y)
	local foot = s.listFoot
	if not foot then return 0 end
	local DL = W.DriverList
	local recent = {}
	if DL and shown <= SHORT_LIST and type(DL.RecentPlaces) == "function" then recent = DL.RecentPlaces() or {} end
	local showHidden = Mod.freeOnly and hidden > 0
	local showNote = (hidden > 0) or (shown > 0 and shown < math.huge)
	if not showHidden and #recent == 0 and not showNote then
		foot.line:Hide()
		foot.hit:Hide()
		foot:Hide()
		return 0
	end
	local h = 0
	setShown(foot.show, showHidden)
	if showHidden then
		foot.show.label:SetText(Mod.hiddenText(hidden))
		local w = math.ceil(N(T.TextWidth(foot.show.label)) or 160)
		local lh = math.max(T.DrawnSize("sub"), math.ceil(N(foot.show.label:GetStringHeight()) or 0))
		foot.show:SetSize(w + 4, lh + 6)
		h = lh + 6
	end
	local list = foot.places
	for i = 1, #recent do
		local c = list[i]
		if not c then
			c = chip(foot, 24, function(self)
				if self.place then UI.ToggleWatch(self.place) end
			end, nil)
			T.Tip(c, function(self) return self.place end, WORDS.recentTipBody)
			list[i] = c
		end
		c.place = recent[i].place
		setChip(c, recent[i].place .. " (" .. recent[i].count .. ")", UI.IsWatching(recent[i].place))
	end
	for i = #recent + 1, #list do list[i]:Hide() end
	setShown(foot.recent, #recent > 0)
	if #recent > 0 then
		local top = h > 0 and (h + 8) or 0
		foot.recent:ClearAllPoints()
		foot.recent:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, -top)
		foot.recent:SetWidth(INNER)
		local rh = math.max(T.DrawnSize("sub"), math.ceil(N(foot.recent:GetStringHeight()) or 0))
		local x, row = 0, 0
		local chipTop = top + rh + 4
		for i = 1, #recent do
			local c = list[i]
			local cw = N(c:GetWidth()) or 60
			if x > 0 and x + cw > INNER then
				x, row = 0, row + 1
			end
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", foot, "TOPLEFT", x, -(chipTop + row * (24 + 6)))
			x = x + cw + GAP
		end
		h = chipTop + (row + 1) * 24 + row * 6
	end
	setShown(foot.line, showNote)
	setShown(foot.hit, showNote)
	if showNote then
		local top = h > 0 and (h + 8) or 0
		foot.line:ClearAllPoints()
		foot.line:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, -top)
		local lineH = math.max(T.DrawnSize("caption"), math.ceil(N(foot.line:GetStringHeight()) or 0))
		h = top + lineH
	end
	foot:SetSize(INNER, h)
	foot:ClearAllPoints()
	foot:SetPoint("TOPLEFT", s.content, "TOPLEFT", KitMod.PAD, -y)
	foot:Show()
	return h + 6
end
