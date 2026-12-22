-- Module: UI.Rider.ListBar
-- Purpose: Ride home's driver list: the place chips above it (UI.FillPlaceChips), its rows (UI.LayoutCards) and
--   the thin sort and filter row (Sort chip, Open now chip; it stands right above the
--   driver rows), and under the list: "N busy drivers hidden · Show", "Seen in the last 48 hours", and the grey line
--   that says listings cannot be checked. Also the one place that decides whether a driver's note may be
--   shown (NoteOf). Reads the roster rules from W.DriverList (Net.DriverList, Build A).
-- API: UI.Rider.ListBar.Order, SetOrder, NextOrder, FreeOnly, SetFreeOnly, NoteOf, Apply, Build, LayoutBar, LayoutFoot, BuildSeenBlock, LayoutSeenBlock,
--   UI.FillPlaceChips, UI.LayoutCards
-- Internals: chip, setChip, placeChips; module state freeOnly (session only, never saved)
-- Uses: UI.Kit, UI.Rider.Cards (buildCard, fillCard, applySearch)
-- Later: UI.Rider.Cards (the note on the row and in its tip), UI.Rider.Confirm (the note under the name),
--   UI.Rider.Home (places the bar and the foot, filters and orders the list; layoutGroupFinder), UI.Rider.HeardRows (UI.HeardBlock.Layout)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/driverlist/b_ui_test.lua
-- From: new in Wuber 2.4.4
--
-- Sort is kept in W.db.ui.driverSort ("price" = Home's order as it always was, "ready" = open first, then busy by
-- the shortest queue, then paused; "best" (2.6.0) = W.DriverList's overall order: ready now, a complete crew, the
-- shorter queue and usual summon, the lower price, more confirmed summons). The chip goes Price, Ready now, Best. Open now is the rider's choice for this session only: a rider who left it on
-- and sees an empty list next week would think Wuber is dead. Nothing here sends anything: the chips only change
-- what the rider's own list shows; a tap on a recent place is the existing bell (UI.ToggleWatch).

local _, W = ...
local Mod = W.Module("UI.Rider.ListBar", { "UI.Kit", "UI.Rider.Cards" })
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
	free = W.L["Open now"],
	line = W.L["Drivers set their own price and note. Wuber can't check them."],
	recent = W.L["Seen in the last 48 hours:"],
	sortTipTitle = W.L["Sort the list"],
	sortTipBody = W.L["Price: open drivers first, then busy, then paused; the cheapest first within each. Ready now: the same, but among busy drivers the shortest queue comes first."] .. " " .. W.L["Best: drivers who can summon you now come first, then the quickest and cheapest."],
	freeTipTitle = W.L["Open now"],
	freeTipBody = W.L["Show only drivers who are open, with nobody waiting and room in their group. Wuber does not keep this switch for next time."],
	lineTipTitle = W.L["Listings are not checked"],
	lineTipBody = W.L["Each driver sets their own price and note. Wuber shows what they send and cannot check it. You pay in the trade window, after the summon."],
	showTipTitle = W.L["Show every driver"],
	showTipBody = W.L["Turn Open now off."],
	recentTipBody = W.L["Places where two or more drivers were seen in the last 48 hours. Tap one to be told when a driver to that place comes online."],
} end)
Mod.WORDS = WORDS

function Mod.hiddenText(n)
	return n .. (n == 1 and W.L[" busy driver hidden · Show"] or W.L[" busy drivers hidden · Show"])
end

local ORDERS = { price = true, ready = true, best = true }
local NEXT = { price = "ready", ready = "best", best = "price" }

-- "price", "ready" or "best" (the saved choice; anything else is price; price while the chips are off)
function Mod.Order()
	if not Mod.BarOn() then return "price" end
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

-- (2.8.1) the Sort and Open now chips are OFF by default for everyone (W.db.listButtons == true brings them back: Settings,
-- Riding). While they are off the list keeps its usual order (Price) and shows every driver: a choice the player can't
-- see is never applied. The saved order stays for when they come back.
function Mod.BarOn() return W.db ~= nil and W.db.listButtons == true end

function Mod.FreeOnly() return Mod.freeOnly == true and Mod.BarOn() end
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

-- The rows Home shows: list (already matched to the search) kept to open drivers while Open now is on, in the
-- chosen order. Returns the new list and how many drivers Open now left out.
function Mod.Apply(list)
	local out, hidden = {}, 0
	local DL = W.DriverList
	for _, d in ipairs(list) do
		if Mod.FreeOnly() and DL and not DL.FreeOnly(d) then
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
	if c.chipLabel == label and c.chipOn == on then return end -- the same words and colours: the chip is as it was
	c.chipLabel, c.chipOn = label, on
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
	if not on or not Mod.BarOn() then
		if bar.barUp ~= false then
			bar.barUp = false
			bar:Hide()
		end
		return 0
	end
	local order = Mod.Order()
	setChip(bar.sort, order == "ready" and WORDS.sortReady or order == "best" and WORDS.sortBest or WORDS.sortPrice, false)
	setChip(bar.free, WORDS.free, Mod.FreeOnly())
	if not bar.freePlaced then -- (the Open now chip always sits right of the Sort chip)
		bar.freePlaced = true
		bar.free:ClearAllPoints()
		bar.free:SetPoint("LEFT", bar.sort, "RIGHT", GAP, 0)
	end
	if s.barY ~= y or s.barIn ~= s.content then -- (only this function moves or shows the bar; Build sized it)
		s.barY, s.barIn = y, s.content
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", s.content, "TOPLEFT", KitMod.PAD, -y)
	end
	if not bar.barUp then
		bar.barUp = true
		bar:Show()
	end
	return CHIP_H + 14 -- the list's own top gap (UI.LIST_PAD) under the bar, as above it
end

-- Under the list: the hidden count, the recent places, and the listings note. Places the foot at y; returns its height
-- with the gap under it (0: hidden). hidden: how many drivers Open now left out; shown: rows on the list.
function Mod.LayoutFoot(s, hidden, shown, y)
	local foot = s.listFoot
	if not foot then return 0 end
	local DL = W.DriverList
	local recent = {}
	local hasSeenToday = shown == 0 and DL and type(DL.SeenToday) == "function" and #(DL.SeenToday() or {}) > 0
	if DL and not hasSeenToday and shown <= SHORT_LIST and type(DL.RecentPlaces) == "function" then recent = DL.RecentPlaces() or {} end
	local showHidden = Mod.FreeOnly() and hidden > 0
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
	for i = #recent + 1, #list do
		list[i].chipLabel = nil
		list[i]:Hide()
	end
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

local SEEN_BAR_W, SEEN_BAR_GAP, SEEN_STRIP_H = 10, 2, 10

local function populateSeenBlock(sb)
	if sb.built then return end
	sb.built = true
	local onToggle, tipFn = sb._onToggle, sb._tipFn
	sb.bg = T.Rounded(sb, "card", 12, "BACKGROUND", 0)
	sb.bg:SetColor("card", 0.55)
	sb.edge = T.Rounded(sb, "line", 13, "BACKGROUND", -1, 1)
	sb.heading = T.Text(sb, "caption", "muted", "LEFT", "bold")
	sb.heading:SetPoint("TOPLEFT", sb, "TOPLEFT", 12, -6)
	sb.heading:SetWidth(INNER - 24)
	T.FitOrWrap(sb.heading)
	sb.heading:SetText(W.L["Seen earlier today"])
	sb.rows = {}
	for i = 1, 3 do
		local row = CreateFrame("Frame", nil, sb)
		row:SetSize(INNER - 24, 26)
		row.text = T.Text(row, "sub", "muted", "LEFT", "regular")
		row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
		T.FitOrWrap(row.text)
		local bell = CreateFrame("Button", nil, row)
		bell:SetSize(28, 24)
		bell:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		bell:RegisterForClicks("LeftButtonUp")
		bell.fill = T.PillFill(bell, "card", 24, "BACKGROUND", 0)
		bell.icon = T.Icon(bell, "bell", 13, "muted", "OVERLAY")
		bell.icon:SetPoint("CENTER", bell, "CENTER", 0, 0)
		bell.tick = T.Icon(bell, "check", 13, "ink", "OVERLAY")
		bell.tick:SetPoint("CENTER", bell, "CENTER", 0, 0)
		bell.tick:Hide()
		bell.label = T.Text(bell, "caption", "glow", "LEFT", "medium")
		bell.label:Hide()
		T.Press(bell, { fill = bell.fill })
		safeScript(bell, "OnClick", function(self)
			if self.place and type(onToggle) == "function" then onToggle(self.place) end
		end)
		T.Tip(bell, W.L["Tell me when a driver comes online"], tipFn)
		row.bell = bell
		row:Hide()
		sb.rows[i] = row
	end
	local strip = CreateFrame("Frame", nil, sb)
	strip:SetSize(INNER - 24, SEEN_STRIP_H)
	strip:EnableMouse(true)
	T.Tip(strip, W.L["Drivers seen by hour"], W.L["Each bar is an hour of the day (local time) when drivers were seen recently."])
	strip.bars = {}
	local totalW = 24 * SEEN_BAR_W + 23 * SEEN_BAR_GAP
	local x0 = math.max(0, math.floor((INNER - 24 - totalW) / 2))
	for h = 0, 23 do
		local bar = strip:CreateTexture(nil, "ARTWORK")
		bar:SetSize(SEEN_BAR_W, 2)
		bar:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x0 + h * (SEEN_BAR_W + SEEN_BAR_GAP), 0)
		bar:SetColorTexture(T.RGB("line", 0.6))
		strip.bars[h] = bar
	end
	sb.strip = strip
end

-- Builds the "Seen earlier today" block container; rows and 24-hour strip are populated lazily on first show.
function Mod.BuildSeenBlock(parent, onToggle, tipFn)
	local sb = CreateFrame("Frame", nil, parent)
	sb:SetSize(INNER, 60)
	sb.rows = {}
	sb._onToggle = onToggle
	sb._tipFn = tipFn
	sb:Hide()
	return sb
end

-- Populates and lays out the "Seen earlier today" block; returns its height (0: hidden).
function Mod.LayoutSeenBlock(sb, seen, isWatchingFn)
	if type(seen) ~= "table" or #seen == 0 then
		sb:Hide()
		return 0
	end
	if not sb.built then populateSeenBlock(sb) end
	local count = math.min(#seen, #sb.rows)
	if count == 0 then
		sb:Hide()
		return 0
	end
	local call = KitMod.call
	sb.heading:SetText(W.L["Seen earlier today"])
	local y = 6 + math.max(T.DrawnSize("caption"), math.ceil(N(sb.heading:GetStringHeight()) or 12)) + 2
	local watchAgainWord = W.L["Watch again"]
	for i = 1, #sb.rows do
		local row = sb.rows[i]
		local item = seen[i]
		if item then
			local place = item.place
			local bell = row.bell
			bell.place = place
			local watching = type(isWatchingFn) == "function" and isWatchingFn(place) == true
			local ended = (not watching) and type(W.WatchEnded) == "function" and call(W.WatchEnded, place) == true
			local bellW = 28
			bell.icon:ClearAllPoints()
			if ended then
				bell.label:SetText(watchAgainWord)
				local lw = math.ceil(math.max(T.MeasureText(watchAgainWord, "caption", "medium") * 1.08, N(T.FitWidth(bell.label, watchAgainWord)) or 0))
				bellW = math.max(82, math.min(180, lw + 32))
				bell:SetSize(bellW, 20)
				bell.fill:SetColor("card")
				bell.icon:SetPoint("LEFT", bell, "LEFT", 7, 0)
				bell.icon:SetVertexColor(T.RGB("glow"))
				bell.icon:Show()
				bell.tick:Hide()
				bell.label:ClearAllPoints()
				bell.label:SetPoint("LEFT", bell.icon, "RIGHT", 4, 0)
				bell.label:SetPoint("RIGHT", bell, "RIGHT", -6, 0)
				bell.label:Show()
			elseif watching then
				bell:SetSize(28, 20)
				bell.fill:SetColor("accent")
				bell.icon:Hide()
				bell.tick:Show()
				bell.label:Hide()
			else
				bell:SetSize(28, 20)
				bell.fill:SetColor("card")
				bell.icon:SetPoint("CENTER", bell, "CENTER", 0, 0)
				bell.icon:SetVertexColor(T.RGB("muted"))
				bell.icon:Show()
				bell.tick:Hide()
				bell.label:Hide()
			end
			row.text:SetWidth(math.max(100, INNER - 24 - bellW - 8))
			row.text:SetText(W.PlaceLabel(place) .. ", " .. W.Plural(item.count or 1, "%d driver", "%d drivers") .. ", " .. W.Ago(item.ago or 0))
			local rowH = math.max(20, math.ceil(N(row.text:GetStringHeight()) or 14) + 2)
			row:SetSize(INNER - 24, rowH)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", sb, "TOPLEFT", 12, -y)
			row:Show()
			y = y + rowH + 2
		else
			row.bell.place = nil
			row:Hide()
		end
	end
	local hours = W.HourLog and type(W.HourLog.Hours) == "function" and call(W.HourLog.Hours) or nil
	local maxD = 0
	if type(hours) == "table" then
		for h = 0, 23 do
			local d = type(hours[h]) == "table" and (N(hours[h].drivers) or 0) or 0
			if d > maxD then maxD = d end
		end
	end
	local curHour = type(date) == "function" and call(date, "*t") or nil
	curHour = type(curHour) == "table" and N(curHour.hour) or nil
	for h = 0, 23 do
		local bar = sb.strip.bars[h]
		local d = (type(hours) == "table" and type(hours[h]) == "table") and (N(hours[h].drivers) or 0) or 0
		if maxD > 0 and d > 0 then
			bar:SetHeight(math.max(4, math.floor((SEEN_STRIP_H - 2) * (d / maxD) + 0.5)))
			if curHour == h then
				bar:SetColorTexture(T.RGB("accent", 0.7))
			else
				bar:SetColorTexture(T.RGB("muted", 0.7))
			end
		else
			bar:SetHeight(2)
			bar:SetColorTexture(T.RGB("line", curHour == h and 0.95 or 0.6))
		end
	end
	sb.strip:ClearAllPoints()
	sb.strip:SetPoint("TOPLEFT", sb, "TOPLEFT", 12, -(y + 2))
	local totalH = y + 2 + SEEN_STRIP_H + 4
	sb:SetSize(INNER, totalH)
	sb:Show()
	return totalH
end

---------------------------------------------------------------------------
-- Ride home's list: the place chips above it and the drivers' rows in it (s: Home's screen table, built by UI.Rider.Home)
-- (a block of its own: these chips are Kit's 26 high, the Sort chips above 30)
---------------------------------------------------------------------------
do
local CardsMod = W.Mod("UI.Rider.Cards")
local LIST_TOP = KitMod.LIST_TOP
local PAD = KitMod.PAD
local S = KitMod.S
local SHEET_TOP = KitMod.SHEET_TOP
local CHIP_ROW_H, CHIP_H = KitMod.CHIP_ROW_H or 30, KitMod.CHIP_H or 30
local call = KitMod.call
local clamp = KitMod.clamp
local prominence = KitMod.prominence
local ui = KitMod.ui
local applySearch = CardsMod.applySearch
local buildCard = CardsMod.buildCard
local fillCard = CardsMod.fillCard
local A = T.Animate
-- the Group Finder card under the rows is Home's, loaded after this file: called by name
local function layoutGroupFinder(s) return W.Mod("UI.Rider.Home").layoutGroupFinder(s) end

-- The destination chips: "All" and the places online drivers go (most drivers first), as
-- many as fit. A chip filters the list like a search; "All" clears it. (Round 13, I22: every
-- driver the list shows counts, your own advert too; when the chips don't all fit they get
-- tighter before any place is left out.)
function UI.FillPlaceChips(s, all)
	local row = s.chips
	if not row then return end
	local count, order = {}, {}
	for _, d in ipairs(all or {}) do
		local k = d.dest -- (2.7.0: no chip for another faction's own town, W.PlaceUsable; her row still shows under "All")
		if k and k ~= "" and k ~= "Unknown" and call(W.PlaceUsable, k) ~= false then
			if not count[k] then order[#order + 1] = k count[k] = 0 end
			count[k] = count[k] + (d.state == "paused" and 0.5 or 1)
		end
	end
	table.sort(order, function(a, b)
		if count[a] ~= count[b] then return count[a] > count[b] end
		return a < b
	end)
	local f = ui.filter
	local current = f and (f.place or f.text) or nil
	local function same(a, b) return a and b and a:lower() == b:lower() end
	local want = { { label = W.L["All"], place = nil, on = f == nil } }
	local matched = false
	for _, p in ipairs(order) do
		local on = same(current, p)
		if on then matched = true end
		want[#want + 1] = { label = p, place = p, on = on }
	end
	-- a searched place with nobody going there yet still shows, selected
	if f and f.place and not matched then table.insert(want, 2, { label = f.place, place = f.place, on = true }) end
	local chips = {}
	for i, it in ipairs(want) do
		local c = row.list[i]
		if not c then
			c = CreateFrame("Button", nil, row)
			c:SetSize(60, CHIP_ROW_H) -- (2.8.1) the chip is drawn CHIP_H high; the click takes the whole row (32)
			c.tag = T.Tag(c, "", { h = CHIP_H, size = "sub", pad = 16 })
			c.tag:SetPoint("LEFT", c, "LEFT", 0, 0)
			c.tag:EnableMouse(false)
			c:RegisterForClicks("LeftButtonUp")
			T.Press(c, { fill = c.tag.fill })
			safeScript(c, "OnClick", function(self)
				local e = s.search and s.search.edit
				if e and (S(e:GetText()) or "") ~= "" then e:SetText("") e:ClearFocus() end
				applySearch(self.place or "", self.place ~= nil)
			end)
			T.Tip(c, function(self) return self.place or W.L["All drivers"] end, function(self)
				if not self.place then return W.L["Show every driver online."] end
				return W.Lf("Only drivers going to %s.", W.PlaceLabel(self.place))
			end)
			row.list[i] = c
		end
		c.place = it.place
		chips[i] = { c = c, label = it.label, on = it.on }
	end
	-- the roomy look (16 px inside, 8 between) while everything fits, else tighter (10 and 5)
	-- (a chip whose words, colours and padding are as the last time is not measured again: its width is kept, and the
	-- first pass's widths serve the second)
	local function lay(pad, gap, place)
		local x = 0
		for i, ch in ipairs(chips) do
			local c = ch.c
			local tag = c.tag
			-- (2.8.2) a width is kept for each padding: a row too long for the roomy look measures the roomy chips up to the one
			-- that does not fit and then all of the tight ones, and with one kept width each refresh measured them all again.
			-- c.tagPad/Label/On say how the tag stands now; it is set again only when the chip is placed (or asked a width it
			-- has not kept) in a look it is not in.
			local kept = c.laid
			if not kept or kept.label ~= ch.label or kept.on ~= ch.on or kept.poppins ~= T.poppins then
				kept = { label = ch.label, on = ch.on, poppins = T.poppins }
				c.laid = kept
			end
			local w = kept[pad]
			if (place or not w) and (c.tagPad ~= pad or c.tagLabel ~= ch.label or c.tagOn ~= ch.on or not w) then
				tag.pad, tag.lead = pad, pad
				T.PlaceOnce(tag.label, "LEFT", tag, "LEFT", pad, 0)
				tag:SetTag(ch.label, ch.on and "accent" or "card", ch.on and "white" or "muted")
				w = N(tag:GetWidth()) or 60
				kept[pad] = w
				c.tagPad, c.tagLabel, c.tagOn = pad, ch.label, ch.on
			end
			local fits = x + w <= INNER or i == 1
			if place then
				if fits then
					if c.chipW ~= w then
						c.chipW = w
						c:SetWidth(w)
					end
					T.PlaceOnce(c, "LEFT", row, "LEFT", x, 0)
					if not c.chipUp then
						c.chipUp = true
						c:Show()
					end
				elseif c.chipUp ~= false then
					c.chipUp = false
					c:Hide()
				end
			elseif not fits then
				return false
			end
			if fits then x = x + w + gap end
		end
		return true
	end
	if lay(16, 8, false) then lay(16, 8, true) else lay(10, 5, true) end
	for i = #want + 1, #row.list do
		local c = row.list[i]
		if c.chipUp ~= false then
			c.chipUp = false
			c:Hide()
		end
	end
	setShown(row, #want > 1)
end

function UI.LayoutCards(s, list)
	local group = s.rows
	if not group then
		group = T.FlatCard(T.RowGroup(s.content, INNER))
		s.rows = group
	end
	local want = {}
	for i, d in ipairs(list) do want[d.key] = i end
	-- gone (sorted so cardPool order does not depend on Lua pairs() hash order)
	local gone = {}
	for key in pairs(ui.cards) do
		if not want[key] then gone[#gone + 1] = key end
	end
	table.sort(gone)
	for _, key in ipairs(gone) do
		local c = ui.cards[key]
		ui.cards[key] = nil
		c.key = nil
		c.off = true
		c:Hide()
		ui.cardPool[#ui.cardPool + 1] = c
	end
	local fresh, order = {}, {}
	local top = s.listTop or 0
	for _, d in ipairs(list) do
		local c = ui.cards[d.key]
		if not c then
			c = table.remove(ui.cardPool)
			if not c or c.group ~= group then c = buildCard(group) end
			ui.cards[d.key] = c
			c.off = false
			c:Show()
			fresh[#fresh + 1] = c
		end
		fillCard(c, d, (prominence(d, list)), true)
		order[#order + 1] = c
	end
	-- the OpenMap line: the last row, only under drivers (Advanced only)
	local hint = s.mapHint
	if hint and hint.group == group then
		hint.off = not (W.Advanced() and s.hintOn == true and #list > 0)
		setShown(hint, not hint.off)
		order[#order + 1] = hint
	end
	local shownRows = #order
	for _, c in ipairs(group.rows) do
		if c.off and c ~= hint then order[#order + 1] = c end
	end
	group.rows = order
	group:ClearAllPoints()
	group:SetPoint("TOPLEFT", s.content, "TOPLEFT", PAD, -top)
	local rowsH = group:Layout()
	setShown(group, rowsH > 0)
	local y = 0
	for i = 1, shownRows do
		local c = order[i]
		if not c.off then
			c.targetY = -(top + y)
			c.curY = c.targetY
			y = y + (N(c:GetHeight()) or 0)
		end
	end
	-- (Group Finder) under the drivers; with no driver it stands at the top and the empty state starts under it
	local gfH = layoutGroupFinder(s)
	-- (Heard in chat, setting heardSellers) the block of sellers heard in public chat stands under the Group Finder card, or alone:
	-- the same place and the same rule for an empty list; it is never a driver's row
	local hdH = UI.HeardBlock and UI.HeardBlock.Layout(s) or 0
	s.gfPushed, s.gfFirst, s.gfBlockH, s.rowsTop = false, nil, 0, top
	if gfH > 0 or hdH > 0 then
		local first = gfH > 0 and s.gfRows or s.heardRows
		local blockH = gfH + hdH + ((gfH > 0 and hdH > 0) and 8 or 0)
		local gy = rowsH > 0 and (top + rowsH + 8) or top
		first:ClearAllPoints()
		first:SetPoint("TOPLEFT", s.content, "TOPLEFT", PAD, -gy)
		if gfH > 0 and hdH > 0 then
			s.heardRows:ClearAllPoints()
			s.heardRows:SetPoint("TOPLEFT", s.gfRows, "BOTTOMLEFT", 0, -8)
		end
		rowsH = (rowsH > 0 and (rowsH + 8) or 0) + blockH
		s.gfFirst, s.gfBlockH = first, blockH
		if #list == 0 then
			-- (#317, run 5) on top of an empty list it stands under your bounty's card by anchors, and the empty
			-- state under it (s.update)
			local above = s.emptyUnder
			if above and above:IsShown() then
				first:ClearAllPoints()
				first:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
			end
			s.emptyUnder = hdH > 0 and s.heardRows or s.gfRows
			s.listTop = top + blockH + 8
			s.gfPushed = true
			rowsH = 0
			top = s.listTop
		end
	end
	local height = top + rowsH + UI.LIST_PAD
	s.content:SetHeight(math.max(10, height))
	local clipH = N(s.clip:GetHeight()) or (KitMod.BodyH() - SHEET_TOP - LIST_TOP - 8)
	ui.scrollMax = math.max(0, height - clipH)
	ui.scrollTarget = clamp(ui.scrollTarget, 0, ui.scrollMax)
	local moved
	if s.staggerNext then
		-- the first look at Home: the first rows rise in turn
		s.staggerNext = false
		local rows = {}
		for _, d in ipairs(list) do rows[#rows + 1] = ui.cards[d.key] end
		local shown = {}
		for i = 1, math.min(#rows, 6) do shown[i] = rows[i] end
		for i = 7, #rows do
			local a = rows[i].disabled and 0.55 or 1
			rows[i]:Show() rows[i]:SetAlpha(a)
			rows[i].alphaSet = a -- (what fillCard keeps of the alpha it wrote)
		end
		A.Stagger(shown, 0.05, "SlideUp")
		moved = shown
	else
		for _, c in ipairs(fresh) do A.FadeIn(c, 0.2) end
		moved = fresh
	end
	-- the faded look of paused rows survives the animations: only the rows an animation moved just now (the others keep the
	-- alpha fillCard wrote, which it writes again when it changes), by one timer for all of them
	if #moved > 0 then
		W.After(0.4, function()
			for _, c in ipairs(moved) do
				if c.disabled then c:SetAlpha(0.55) c.alphaSet = 0.55 end
			end
		end)
	end
end
end
