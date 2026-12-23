-- Module: UI.Rider.ListBar
-- Purpose: the rider's driver list, as blocks of the page "home" (UI.Block): "search" (the box and the place chips), "sort" (the Sort
--   and Open now chips), "rows" (every driver), "foot" (the hidden drivers, the recent places, the line about listings). ("foryou" is
--   UI.Rider.Cards'.) Also the one place that decides whether a driver's note may be shown (NoteOf).
-- API: UI.Rider.ListBar.Data (the whole list as data: items, open, online, hidden), Held, Asked, Order, SetOrder, NextOrder, BarOn, FreeOnly,
--   SetFreeOnly, NoteOf, Apply, Chips, Foot, Acts; for UI.Rider.Home until its page is made of blocks: Build, LayoutBar, LayoutFoot,
--   BuildSeenBlock, LayoutSeenBlock, UI.FillPlaceChips, UI.LayoutCards
-- Internals: sorted, itemsInto, buildChips, buildSort, buildRows, buildFoot; module state freeOnly (session only, never saved)
-- Uses: UI.Kit, UI.Rider.Cards
-- Later: UI.Rider.Home (layoutGroupFinder), UI.Rider.HeardRows (UI.HeardBlock.Layout), UI.Rider.Booking (UI.ToggleWatch, UI.IsWatching)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/v3_drivers/data_test.lua
-- Also tested in: tests/v3_drivers/screen_test.lua, tests/driverlist/b_ui_test.lua
-- From: new in Wuber 2.4.4; drawn anew in 3.0.0
--
-- The order is "best" (W.DriverList: who can summon now, then the quickest and cheapest; very low fares last) until the rider picks
-- another with the Sort chip: "ready" (open first, then busy by the shortest queue) or "price". It is kept in W.db.ui.driverSort. Open now
-- is the rider's choice for this session only: a rider who left it on and sees an empty list next week would think Wuber is dead.
-- Both chips are off until Settings, Riding brings them (W.db.listButtons). Nothing here sends anything: a tap on a recent place is
-- the bell (UI.ToggleWatch).
-- ui.cards[key] is the row of a driver (UI.Rider.Cards says what is on it).

local _, W = ...
local Mod = W.Module("UI.Rider.ListBar", { "UI.Kit", "UI.Rider.Cards" })
local KitMod = W.Mod("UI.Kit")
local FlowMod = W.Mod("Theme.Flow")
local CardsMod = W.Mod("UI.Rider.Cards")
local T = W.Theme
local UI = W.UI
local INNER, PAD = KitMod.INNER, KitMod.PAD
local N, call = KitMod.N, KitMod.call
local safeScript, setShown, ui = KitMod.safeScript, KitMod.setShown, KitMod.ui

local SHORT_LIST = 3 -- "Seen in the last 48 hours" shows under a list this short (or an empty one)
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

-- the rider's choices, asked by Settings and by the data below
local ORDERS = { price = true, ready = true, best = true }
local NEXT = { price = "ready", ready = "best", best = "price" }
-- The chips are off by default for everyone (W.db.listButtons == true brings them back: Settings, Riding). While they are off the list
-- is in the usual order and shows every driver: a choice the player can't see is never applied. The saved order stays for later.
function Mod.BarOn() return W.db ~= nil and W.db.listButtons == true end
function Mod.Order()
	local u = Mod.BarOn() and W.db.ui
	local order = type(u) == "table" and u.driverSort or nil
	return ORDERS[order] and order or "best"
end
function Mod.NextOrder(order) return NEXT[order] or "best" end
function Mod.SetOrder(order)
	if not W.db then return end
	if type(W.db.ui) ~= "table" then W.db.ui = {} end
	W.db.ui.driverSort = (order ~= "best" and ORDERS[order]) and order or nil
end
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

-- [data]
function Mod.hiddenText(n)
	return n .. (n == 1 and W.L[" busy driver hidden · Show"] or W.L[" busy drivers hidden · Show"])
end

-- The drivers the list shows: list (already matched to the search) kept to open drivers while Open now is on, in the chosen order.
-- ordered: list is what UI.Drivers() has just given, so "best" is its order already and it is not sorted again.
-- Returns the new list and how many drivers Open now left out.
function Mod.Apply(list, ordered)
	local out, hidden, DL, free = {}, 0, W.DriverList, Mod.FreeOnly()
	for _, d in ipairs(list) do
		if free and DL and not DL.FreeOnly(d) then hidden = hidden + 1 else out[#out + 1] = d end
	end
	local order = Mod.Order()
	if order ~= "price" and not (ordered and order == "best") and DL and #out > 1 then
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

-- the rows' items, in the list's order. The thin line stands between two plain rows only.
local function thinLines(items)
	local was
	for _, it in ipairs(items) do
		it.line = was ~= nil and not was.kind and not it.kind
		was = it
	end
	return items
end
local function itemsInto(items, list, place)
	for i, d in ipairs(list) do CardsMod.RowInto(UI.ItemAt(items, i, d.key), d, place) end
	return thinLines(UI.CutAfter(items, #list))
end

-- While the mouse is on the list nobody changes places under it: items (in the order they should have) in the order of ids, those who
-- stand there now; who is new comes after them. -> the items to show, late (true: that is not the order they should have)
function Mod.Held(items, ids)
	local place, kept, late = {}, {}, false
	for i, id in ipairs(ids) do place[id] = i end
	for i, it in ipairs(items) do
		kept[i] = it
		place[it.id] = place[it.id] or #ids + i
	end
	table.sort(kept, function(a, b) return place[a.id] < place[b.id] end)
	for i, it in ipairs(kept) do late = late or it ~= items[i] end
	return late and thinLines(kept) or items, late
end
-- what the rider asked the list for: with another search, order or switch it is a new list
function Mod.Asked()
	local f = ui.filter
	return table.concat({ f and f.place or "", f and f.text or "", Mod.Order(), Mod.FreeOnly() and "open" or "" }, "\n")
end

-- Mod.Data(arg, out) -> out: the list now. arg: { place =, text = } as Home hands it (UI.BlockArg), nil for every driver.
--   items (the rows), open and online (how many of them), hidden (left out by Open now)
function Mod.Data(arg, out)
	out = out or {}
	local filter = arg and (arg.place or arg.text) and arg or nil
	local list = UI.Drivers()
	if filter then
		local kept = {}
		for _, d in ipairs(list) do
			if CardsMod.matches(d, filter) then kept[#kept + 1] = d end
		end
		list = kept
	end
	list, out.hidden = Mod.Apply(list, true)
	out.items = itemsInto(out.items or {}, list, filter and filter.place)
	out.online, out.open = #list, 0
	for _, d in ipairs(list) do
		if d.state == "open" then out.open = out.open + 1 end
	end
	return out
end

-- The place chips: "All" and the places drivers go to, most drivers first; the place searched for stands before them, also when nobody goes.
-- (every driver counts, your own advert too; no chip for a town of the other faction: her row still shows under "All")
function Mod.Chips(filter, drivers, out)
	out = out or {}
	local count, order = {}, {}
	for _, d in ipairs(drivers) do
		local k = d.dest
		if k and k ~= "" and k ~= "Unknown" and call(W.PlaceUsable, k) ~= false then
			if not count[k] then order[#order + 1] = k count[k] = 0 end
			count[k] = count[k] + (d.state == "paused" and 0.5 or 1)
		end
	end
	table.sort(order, function(a, b)
		if count[a] ~= count[b] then return count[a] > count[b] end
		return a < b
	end)
	local current = filter and (filter.place or filter.text) or nil
	local n, lit = 1, nil
	local all = UI.ItemAt(out, 1, "all")
	all.label, all.place, all.on = W.L["All"], nil, current == nil
	local function add(place, on)
		n = n + 1
		local it = UI.ItemAt(out, n, "to " .. place)
		it.label, it.place, it.on = place, place, on
	end
	for _, p in ipairs(order) do
		if current and current:lower() == p:lower() then lit = p end
	end
	lit = lit or filter and filter.place or nil
	if lit then add(lit, true) end -- (first, or a narrow row has no room left for the one that is on)
	for _, p in ipairs(order) do
		if p ~= lit then add(p, false) end
	end
	return UI.CutAfter(out, n)
end

-- Under the list: hidden (how many drivers Open now left out), shown (rows in the list; math.huge: no foot at all) -> out, or nil:
-- nothing to say. out: hidden (words) or nil, places (the bells of the recent places), line (true: listings are not checked)
function Mod.Foot(hidden, shown, out)
	out = out or {}
	local DL = W.DriverList
	local seen = shown == 0 and DL and #(DL.SeenToday() or {}) > 0 -- (Home says those itself, by the hour)
	local recent = DL and not seen and shown <= SHORT_LIST and DL.RecentPlaces() or {}
	local places = out.places or {}
	for i, r in ipairs(recent) do
		local it = UI.ItemAt(places, i, r.place)
		it.place, it.label, it.on = r.place, W.PlaceLabel(r.place) .. " (" .. r.count .. ")", UI.IsWatching(r.place) == true
	end
	out.places = UI.CutAfter(places, #recent)
	out.hidden = Mod.FreeOnly() and hidden > 0 and Mod.hiddenText(hidden) or nil
	out.line = hidden > 0 or (shown > 0 and shown < math.huge)
	if not out.hidden and #recent == 0 and not out.line then return nil end
	return out
end

-- the same for the search block, which counts every driver heard
local function searchData(arg, out)
	out = out or {}
	out.chips = Mod.Chips(arg and (arg.place or arg.text) and arg or nil, W.DriversSorted(), out.chips)
	return out
end

-- "Seen earlier today", for a list with nobody in it. seen: W.DriverList.SeenToday(); watching(place): the bell of that place is on.
-- out.rows (place, text, bell = "on", "ended" or "off"), out.hours (0 to 23, how busy each was, 0 to 1), out.hour (now)
local function seenData(seen, watching, out)
	local rows = out.rows or {}
	local n = math.min(#seen, 3)
	for i = 1, n do
		local it, one = seen[i], UI.ItemAt(rows, i, seen[i].place)
		one.place = it.place
		one.text = W.PlaceLabel(it.place) .. ", " .. W.Plural(it.count or 1, "%d driver", "%d drivers") .. ", " .. W.Ago(it.ago or 0)
		one.bell = watching(it.place) == true and "on" or call(W.WatchEnded, it.place) == true and "ended" or "off"
	end
	out.rows = UI.CutAfter(rows, n)
	local log, most, hours = W.HourLog and call(W.HourLog.Hours) or {}, 0, out.hours or {}
	for h = 0, 23 do
		hours[h] = type(log[h]) == "table" and N(log[h].drivers) or 0
		most = math.max(most, hours[h])
	end
	for h = 0, 23 do hours[h] = most > 0 and hours[h] / most or 0 end
	local t = type(date) == "function" and call(date, "*t") or nil
	out.hours, out.hour = hours, type(t) == "table" and N(t.hour) or nil
	return out
end

-- Home's line about OpenMap ends the list (Advanced only)
local function hintFor(s) return s.hintOn == true and W.Advanced() end

-- the Sort and Open now chips
local function sortData(out)
	local order = Mod.Order()
	out.sort = order == "ready" and WORDS.sortReady or order == "price" and WORDS.sortPrice or WORDS.sortBest
	out.free = Mod.FreeOnly()
	return out
end

-- [acts]
Mod.Acts = {
	order = function()
		Mod.SetOrder(Mod.NextOrder(Mod.Order()))
		UI.Refresh(true)
		return true
	end,
	free = function(on)
		Mod.SetFreeOnly(on)
		UI.Refresh(true)
		return true
	end,
	-- a chip: its place, or every driver again
	place = function(place)
		UI.SetSearch("")
		if place then CardsMod.applySearch(place, true) end
		return true
	end,
	watch = function(place)
		UI.ToggleWatch(place)
		return true
	end,
}

-- [draw]
local CHIP = { h = 26, row = 32, gap = 8, pad = 14, tight = 10, tightGap = 5 }
local SEP = 8

-- A chip: a button that holds a T.Tag. on: the chosen one.
-- A click counts only for what the chip said when the mouse went down on it (the places move along as drivers come and go).
local function chip(parent, h, onClick, tipTitle, tipBody)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(60, h)
	c.tag = T.Tag(c, "", { h = CHIP.h, size = "sub", pad = CHIP.pad })
	c.tag:SetPoint("LEFT", c, "LEFT", 0, 0)
	c.tag:EnableMouse(false)
	c:RegisterForClicks("LeftButtonUp")
	T.Press(c, { fill = c.tag.fill })
	local down, still = CardsMod.PressOf(function() return c.place or c.more or c.label end)
	safeScript(c, "OnClick", function(self) if still() then onClick(self) end end)
	c:HookScript("OnMouseDown", down)
	if tipTitle then T.Tip(c, tipTitle, tipBody) end
	return c
end
-- turns when a chip's words measure differently: a theme, another size, a font that arrived late, a second look
local looks, new = 0, {}
local function wordsMark() return FlowMod.mark + T.textEpoch + looks + (T.poppins and 0.5 or 0) end -- (three counts that only grow)
local function lookAgain()
	looks = looks + 1
	UI.Refresh(true)
end
-- its words, or the same again -> its width (kept for each padding: a row of chips is tried with two)
local function setChip(c, label, on, pad)
	pad, on = pad or CHIP.pad, on and true or false
	local at = wordsMark()
	if not c.seen then
		c.seen = true
		T.LookAgain(new, lookAgain)
	end
	if c.label ~= label or c.on ~= on or c.mark ~= at then c.label, c.on, c.mark, c.widths = label, on, at, {} end
	if c.widths[pad] == nil or c.padNow ~= pad then
		local tag = c.tag
		tag.pad, tag.lead, c.padNow = pad, pad, pad
		T.PlaceOnce(tag.label, "LEFT", tag, "LEFT", pad, 0)
		tag:SetTag(label, on and "accent" or "card", on and "ink" or "muted")
		c.widths[pad] = N(tag:GetWidth()) or 60
	end
	if c.wide ~= c.widths[pad] then
		c.wide = c.widths[pad]
		c:SetWidth(c.wide)
	end
	return c.wide
end

-- The place chips, on one line. When they don't all fit they stand closer; when they still don't, the last one says how many more there
-- are, and a click on it shows all of them on as many lines as they take, and then a last one that closes them again. So does a place
-- that is picked, and leaving the page. f.oneLine: a page that has room for one line only.
local function buildChips(f)
	f.list = f.list or {}
	local function tipText(self)
		if self.more then return nil end
		if not self.place then return W.L["Show every driver online."] end
		return W.Lf("Only drivers going to %s.", W.PlaceLabel(self.place))
	end
	local function make()
		return chip(f, CHIP.row, function(self)
			f.open = self.more and not f.open
			if self.more then f:Again() else UI.Act(Mod, "place", self.place) end
		end, function(self)
			if self.more then return self.label end
			return self.place and W.PlaceLabel(self.place) or W.L["All drivers"]
		end, tipText)
	end
	f.moreChip = make()
	f.moreChip.more = true
	f.moreChip:Hide()
	f:HookScript("OnHide", function(self) self.open = false end)
	function f.Again() UI.Refresh(true) end
	function f.Fit(self, wide)
		local items, list, open = self.items or {}, self.list, self.open and not self.oneLine
		-- (the same chips at the same width: they stand already)
		local mark = { wide, open and 1 or 0, wordsMark() }
		for _, it in ipairs(items) do mark[#mark + 1] = (it.on and "+" or "-") .. it.label end
		mark = table.concat(mark, "\n")
		if self.laid == mark then return self.laidHigh end
		self.laid = mark
		local function total(pad, gap)
			local x = 0
			for i, it in ipairs(items) do x = x + setChip(list[i], it.label, it.on, pad) + (i > 1 and gap or 0) end
			return x
		end
		local pad, gap = CHIP.pad, CHIP.gap
		if total(pad, gap) > wide then pad, gap = CHIP.tight, CHIP.tightGap end
		local all = total(pad, gap) <= wide
		local x, y, shown = 0, 0, 0
		for i in ipairs(items) do
			local c = list[i]
			local w = c.widths[pad]
			local fits
			if all or open then
				fits = true
				if x > 0 and x + w > wide then x, y = 0, y + CHIP.row end
			else -- (room for the last chip, unless this is the last place)
				local rest = #items - i
				local more = rest > 0 and not self.oneLine and gap + setChip(self.moreChip, W.Lf("+%d more", rest), false, pad) or 0
				fits = shown == i - 1 and (x + w + more <= wide or i == 1)
			end
			c:SetShown(fits)
			if fits then
				T.PlaceOnce(c, "TOPLEFT", self, "TOPLEFT", x, -y)
				x, shown = x + w + gap, i
			end
		end
		local last = not all and not self.oneLine
		self.moreChip:SetShown(last)
		if last then
			local w = setChip(self.moreChip, open and W.L["Close"] or W.Lf("+%d more", #items - shown), false, pad)
			if open and x > 0 and x + w > wide then x, y = 0, y + CHIP.row end
			T.PlaceOnce(self.moreChip, "TOPLEFT", self, "TOPLEFT", x, -y)
		end
		self.laidHigh = y + CHIP.row
		self:SetSize(wide, self.laidHigh)
		return self.laidHigh
	end
	function f.Set(self, items)
		self.items = items
		for i, it in ipairs(items) do
			self.list[i] = self.list[i] or make()
			self.list[i].place = it.place
		end
		for i = #items + 1, #self.list do self.list[i]:Hide() end
	end
	return f
end

UI.Block("home", "search", {
	Data = searchData,
	Build = function(parent)
		local f = CreateFrame("Frame", nil, parent)
		f:SetSize(INNER, 72)
		f.search = CardsMod.buildSearch(f)
		T.PlaceOnce(f.search, "TOPLEFT", f, "TOPLEFT", 0, 0)
		f.chips = buildChips(CreateFrame("Frame", nil, f))
		function f.Fit(self, wide)
			local h = self.search:Fit(wide)
			self.chips:SetShown(#self.chips.items > 1)
			if #self.chips.items > 1 then
				T.PlaceOnce(self.chips, "TOPLEFT", self, "TOPLEFT", 0, -(h + 4))
				h = h + 4 + self.chips:Fit(wide)
			end
			self:SetSize(wide, h)
			return h
		end
		return f
	end,
	Paint = function(f, d)
		f.chips:Set(d.chips)
		f.search.Hint()
	end,
})

local function buildSort(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(INNER, CHIP.row)
	bar.sort = chip(bar, CHIP.row, function() UI.Act(Mod, "order") end, WORDS.sortTipTitle, WORDS.sortTipBody)
	bar.free = chip(bar, CHIP.row, function(self) UI.Act(Mod, "free", not self.on) end, WORDS.freeTipTitle, WORDS.freeTipBody)
	function bar.Fit(self, wide)
		local first, second = self.sort.wide or 60, self.free.wide or 60
		if self.laidWide ~= wide or self.laidFirst ~= first or self.laidSecond ~= second then
			self.laidWide, self.laidFirst, self.laidSecond = wide, first, second
			local under = first + CHIP.gap + second > wide
			self.laidHigh = under and 2 * CHIP.row or CHIP.row
			T.PlaceOnce(self.sort, "TOPLEFT", self, "TOPLEFT", 0, 0)
			T.PlaceOnce(self.free, "TOPLEFT", self, "TOPLEFT", under and 0 or first + CHIP.gap, under and -CHIP.row or 0)
			self:SetSize(wide, self.laidHigh)
		end
		return self.laidHigh
	end
	return bar
end
local function paintSort(bar, d)
	setChip(bar.sort, d.sort, false)
	setChip(bar.free, WORDS.free, d.free)
end

-- the mouse is on the part of the list that can be seen
local function mouseOn(l)
	if not l:IsVisible() then return false end
	local at = l
	while at and at ~= UIParent do
		local clips = at == l or at:GetObjectType() == "ScrollFrame" or type(at.DoesClipChildren) == "function" and call(at.DoesClipChildren, at) == true
		if clips and not at:IsMouseOver() then return false end
		at = at:GetParent()
	end
	return true
end
-- the order the list should have comes as soon as the mouse has left it
local function whenLeft(l)
	if l.waiting then return end
	l.waiting = true
	W.After(0.25, function()
		l.waiting = nil
		if not l.late or not l:IsVisible() then return end
		if mouseOn(l) then return whenLeft(l) end
		UI.Refresh(true)
	end)
end

-- The rows: a list that stands in the page and scrolls with it. l:Fill(items)
local function buildRows(parent)
	local l = T.List(parent, { scroll = false, gap = "gap.small", fields = CardsMod.ROW_FIELDS, build = CardsMod.BuildRow, paint = CardsMod.PaintRow })
	CardsMod.Watch(l)
	l:HookScript("OnHide", function(self) self.asked = nil end) -- (a page that opens has the right order)
	function l.Fill(self, items)
		local asked = Mod.Asked()
		local hold = self.asked == asked and mouseOn(self)
		self.asked, self.late = asked, false
		if hold then
			items, self.late = Mod.Held(items, self.ids)
			if self.late then whenLeft(self) end
		end
		self:Set(items)
		for _, it in ipairs(items) do
			local row = self:Row(it.id)
			if row then -- (what changes with every beacon and is not drawn: the tooltip asks for it)
				row.view, row.tip, row.short, row.dangerSecs, row.heard, row.quiet = it.view, it.tip, it.short, it.dangerSecs, it.view.heard, it.stale
				ui.cards[it.id] = row
			end
		end
	end
	return l
end

local function buildFoot(parent)
	local foot = CreateFrame("Frame", nil, parent)
	foot:SetSize(INNER, 24)
	foot.show = CreateFrame("Button", nil, foot)
	foot.show:RegisterForClicks("LeftButtonUp")
	foot.show.label = T.Text(foot.show, "sub", "link", "LEFT", "medium")
	foot.show.label:SetPoint("LEFT", foot.show, "LEFT", 0, 0)
	T.Press(foot.show)
	safeScript(foot.show, "OnClick", function() UI.Act(Mod, "free", false) end)
	T.Tip(foot.show, WORDS.showTipTitle, WORDS.showTipBody)
	foot.recent = T.Text(foot, "sub", "quiet", "LEFT", "regular")
	foot.recent:SetText(WORDS.recent)
	foot.places = {}
	foot.line = T.Text(foot, "caption", "quiet", "LEFT", "regular")
	foot.line:SetText(WORDS.line)
	foot.hit = CreateFrame("Frame", nil, foot)
	foot.hit:EnableMouse(true)
	foot.hit:SetAllPoints(foot.line)
	T.Tip(foot.hit, WORDS.lineTipTitle, WORDS.lineTipBody)
	function foot.Fit(self, wide)
		local y = 0
		local function put(part, h)
			T.PlaceOnce(part, "TOPLEFT", self, "TOPLEFT", 0, -y)
			y = y + h
		end
		if self.show:IsShown() then
			local w = math.ceil(T.FitWidth(self.show.label, self.show.label.wuberText)) + 4
			local h = T.FitPart(self.show.label, math.min(w, wide)) + 8
			self.show:SetSize(math.min(w, wide), h)
			put(self.show, h)
		end
		if self.recent:IsShown() then
			y = y + (y > 0 and SEP or 0)
			put(self.recent, T.FitPart(self.recent, wide) + 4)
			local x = 0
			for _, c in ipairs(self.places) do
				if c:IsShown() then
					local w = N(c:GetWidth()) or 60
					if x > 0 and x + w > wide then x, y = 0, y + CHIP.row end
					T.PlaceOnce(c, "TOPLEFT", self, "TOPLEFT", x, -y)
					x = x + w + CHIP.gap
				end
			end
			y = y + CHIP.row
		end
		if self.line:IsShown() then
			y = y + (y > 0 and SEP or 0)
			put(self.line, T.FitPart(self.line, wide))
		end
		self:SetSize(wide, math.max(1, y))
		return y
	end
	return foot
end
local function paintFoot(foot, d)
	setShown(foot.show, d.hidden ~= nil)
	if d.hidden then foot.show.label:SetText(d.hidden) end
	for i, it in ipairs(d.places) do
		local c = foot.places[i]
		if not c then
			c = chip(foot, CHIP.row, function(self) if self.place then UI.Act(Mod, "watch", self.place) end end,
				function(self) return self.place and W.PlaceLabel(self.place) end, WORDS.recentTipBody)
			foot.places[i] = c
		end
		c.place = it.place
		setChip(c, it.label, it.on)
		c:Show()
	end
	for i = #d.places + 1, #foot.places do foot.places[i]:Hide() end
	setShown(foot.recent, #d.places > 0)
	setShown(foot.line, d.line)
	setShown(foot.hit, d.line)
end

-- The blocks. One redraw asks for the list once: "sort", the first of them, keeps it for the two under it (each takes it once, so
-- that a page which asks for one of them alone always gets the list of that moment).
local look = {}
local function listNow(arg, taker)
	if taker and look[taker] then
		look[taker] = nil
		return look.list
	end
	look.list = Mod.Data(arg, look.list)
	look.rows, look.foot = taker ~= "rows" and taker ~= "foot" or nil, taker ~= "foot" or nil
	return look.list
end
UI.Block("home", "sort", { Data = function(arg, out)
	local d = listNow(arg)
	return Mod.BarOn() and d.online + d.hidden > 0 and sortData(out or {}) or nil
end, Build = buildSort, Paint = paintSort })
UI.Block("home", "rows", { Data = function(arg)
	local d = listNow(arg, "rows")
	return d.online > 0 and d or nil
end, Build = buildRows, Paint = function(l, d) l:Fill(d.items) end })
UI.Block("home", "foot", { Data = function(arg, out)
	local d = listNow(arg, "foot")
	return Mod.Foot(d.hidden, d.online, out)
end, Build = buildFoot, Paint = paintFoot })

---------------------------------------------------------------------------
-- For UI.Rider.Home until its page is made of the blocks above: the same parts, placed by hand in its content (s: Home's table).
-- They go with the last page that asks for them.
---------------------------------------------------------------------------
function Mod.Build(_, content)
	local bar, foot = buildSort(content), buildFoot(content)
	bar:Hide()
	foot:Hide()
	return bar, foot
end
-- Places the bar at y (down from the content's top) -> its height with the gap under it (0: hidden).
function Mod.LayoutBar(s, on, y)
	local bar = s.listBar
	if not bar then return 0 end
	on = on and Mod.BarOn() or false
	if bar.up ~= on then
		bar.up = on
		setShown(bar, on)
	end
	if not on then return 0 end
	paintSort(bar, sortData(bar.data or {}))
	if bar.top ~= y then
		bar.top = y
		T.PlaceOnce(bar, "TOPLEFT", s.content, "TOPLEFT", PAD, -y)
	end
	return bar:Fit(INNER) + 6
end
-- The same for the foot. hidden: how many drivers Open now left out; shown: rows on the list.
function Mod.LayoutFoot(s, hidden, shown, y)
	local foot = s.listFoot
	if not foot then return 0 end
	local d = Mod.Foot(hidden, shown, foot.data)
	setShown(foot, d ~= nil)
	if not d then
		setShown(foot.line, false)
		setShown(foot.hit, false)
		return 0
	end
	foot.data = d
	paintFoot(foot, d)
	T.PlaceOnce(foot, "TOPLEFT", s.content, "TOPLEFT", PAD, -y)
	return foot:Fit(INNER) + 6
end

function UI.FillPlaceChips(s, all)
	local row = s.chips
	if not row then return end
	if not row.Set then
		buildChips(row)
		row.oneLine = true
	end
	row:Set(Mod.Chips(ui.filter, all or {}, row.items))
	row:Fit(INNER)
	setShown(row, #row.items > 1)
end

-- s.rows: a frame that holds the rows and, under them, the group Home made for its one line about OpenMap
local function rowsOf(s)
	local f = s.rows
	if f and f.rowsList then return f end
	local group = f
	f = CreateFrame("Frame", nil, s.content)
	f:SetSize(INNER, 1)
	f:SetFrameLevel((N(s.content:GetFrameLevel()) or 0) + 3)
	CardsMod.Watch(f)
	f.rowsList, f.hints = buildRows(f), group
	f.rowsList:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	if group then
		group:SetParent(f)
		group:SetFrameLevel(f:GetFrameLevel() + 1)
	end
	s.rows = f
	function f.Lay(self)
		local h, hint = self.rowsList:Fit(INNER), s.mapHint
		if self.count == 0 then h = 0 end
		if self.hints then
			local on = hint ~= nil and not hint.off
			setShown(self.hints, on)
			if on then
				T.PlaceOnce(self.hints, "TOPLEFT", self, "TOPLEFT", 0, -(h + SEP))
				h = h + SEP + self.hints:Layout()
			end
		end
		self.height = h
		self:SetHeight(math.max(1, h))
		return h
	end
	-- (a font or a text size that came late: the list lays itself out again, and Home what is under it)
	f.rowsList:HookScript("OnSizeChanged", function(l, _, h)
		if f.laying or f.count == 0 or math.abs((f.listH or 0) - h) < 0.5 then return end
		f.laying = true
		f.listH = h
		f:Lay()
		if f.onLayout and f:IsShown() then W.Safe("the driver list", f.onLayout, f, f.height) end
		f.laying = nil
	end)
	return f
end

function UI.LayoutCards(s, list)
	local f = rowsOf(s)
	local top, hint = s.listTop or 0, s.mapHint
	if hint then
		hint.off = not (#list > 0 and hintFor(s))
		setShown(hint, not hint.off)
	end
	f.laying, f.count = true, #list
	f.data = itemsInto(f.data or {}, list, ui.filter and ui.filter.place)
	f.rowsList:Fill(f.data)
	f.rows = f.rows or {}
	for i = 1, math.max(#f.rows, #f.data) do
		local row = f.rowsList.order[i] -- (as they stand)
		if row then row.group = f end
		f.rows[i] = row
	end
	local rowsH = f:Lay()
	f.listH, f.laying = N(f.rowsList:GetHeight()), nil
	T.PlaceOnce(f, "TOPLEFT", s.content, "TOPLEFT", PAD, -top)
	setShown(f, rowsH > 0)
	-- (Group Finder, Heard in chat) under the drivers; with no driver they stand at the top and the empty state starts under them
	local gfH, hdH = W.Mod("UI.Rider.Home").layoutGroupFinder(s), UI.HeardBlock and UI.HeardBlock.Layout(s) or 0
	s.gfPushed, s.gfFirst, s.gfBlockH, s.rowsTop = false, nil, 0, top
	if gfH > 0 or hdH > 0 then
		local first = gfH > 0 and s.gfRows or s.heardRows
		local blockH = gfH + hdH + ((gfH > 0 and hdH > 0) and 8 or 0)
		first:ClearAllPoints()
		first:SetPoint("TOPLEFT", s.content, "TOPLEFT", PAD, -(rowsH > 0 and top + rowsH + 8 or top))
		if gfH > 0 and hdH > 0 then
			s.heardRows:ClearAllPoints()
			s.heardRows:SetPoint("TOPLEFT", s.gfRows, "BOTTOMLEFT", 0, -8)
		end
		rowsH = (rowsH > 0 and (rowsH + 8) or 0) + blockH
		s.gfFirst, s.gfBlockH = first, blockH
		if #list == 0 then
			-- (on top of an empty list it stands under your bounty's card, and the empty state under it)
			local above = s.emptyUnder
			if above and above:IsShown() then
				first:ClearAllPoints()
				first:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
			end
			s.emptyUnder = hdH > 0 and s.heardRows or s.gfRows
			s.listTop, s.gfPushed = top + blockH + 8, true
			rowsH, top = 0, s.listTop
		end
	end
	local height = top + rowsH + UI.LIST_PAD
	s.content:SetHeight(math.max(10, height))
	local clipH = N(s.clip:GetHeight()) or (KitMod.BodyH() - KitMod.SHEET_TOP - KitMod.LIST_TOP - 8)
	ui.scrollMax = math.max(0, height - clipH)
	ui.scrollTarget = KitMod.clamp(ui.scrollTarget, 0, ui.scrollMax)
	s.staggerNext = false
end

-- "Seen earlier today": up to three places with a bell each, and the day as 24 small bars.
local SEEN = { bar = 10, gap = 2, strip = 10, air = 8, bell = 28, bellH = 22 }
local function buildSeen(sb)
	sb.built = true
	T.Surface(sb, "plain")
	sb.heading = T.Text(sb, "caption", "quiet", "LEFT", "bold")
	sb.heading:SetText(W.L["Seen earlier today"])
	for i = 1, 3 do
		local row = CreateFrame("Frame", nil, sb)
		row.text = T.Text(row, "sub", "white", "LEFT", "regular")
		local bell = CreateFrame("Button", nil, row)
		bell:RegisterForClicks("LeftButtonUp")
		bell.fill = T.PillFill(bell, "card", SEEN.bellH, "BACKGROUND", 0)
		bell.icon, bell.tick = T.Icon(bell, "bell", 13, "quiet", "OVERLAY"), T.Icon(bell, "check", 13, "ink", "OVERLAY")
		bell.tick:SetPoint("CENTER", bell, "CENTER")
		bell.label = T.Text(bell, "caption", "link", "LEFT", "medium")
		bell.label:SetText(W.L["Watch again"])
		bell.label:SetPoint("LEFT", bell, "LEFT", 24, 0)
		T.Press(bell, { fill = bell.fill })
		safeScript(bell, "OnClick", function(self) if self.place then sb.onBell(self.place) end end)
		T.Tip(bell, W.L["Tell me when a driver comes online"], sb.bellTip)
		row.bell, sb.rows[i] = bell, row
	end
	local strip = CreateFrame("Frame", nil, sb)
	strip:EnableMouse(true)
	T.Tip(strip, W.L["Drivers seen by hour"], W.L["Each bar is an hour of the day (local time) when drivers were seen recently."])
	strip.bars = {}
	for h = 0, 23 do strip.bars[h] = strip:CreateTexture(nil, "ARTWORK") end
	sb.strip = strip
end
function Mod.BuildSeenBlock(parent, onBell, bellTip)
	local sb = CreateFrame("Frame", nil, parent)
	sb:SetSize(INNER, 60)
	sb.rows, sb.onBell, sb.bellTip = {}, onBell, bellTip
	sb:Hide()
	return sb
end
-- fills it and shows it -> its height (0: hidden)
function Mod.LayoutSeenBlock(sb, seen, watching)
	if type(seen) ~= "table" or #seen == 0 then
		sb:Hide()
		return 0
	end
	if not sb.built then buildSeen(sb) end
	local d = seenData(seen, watching, sb.data or {})
	sb.data = d
	local wide = INNER - 2 * T.Look("pad.card")
	local left, y = T.Look("pad.card"), SEEN.air
	T.PlaceOnce(sb.heading, "TOPLEFT", sb, "TOPLEFT", left, -y)
	y = y + T.FitPart(sb.heading, wide) + 2
	for i, row in ipairs(sb.rows) do
		local it, bell = d.rows[i], row.bell
		row:SetShown(it ~= nil)
		bell.place = it and it.place or nil
		if it then
			bell.fill:SetColor(it.bell == "on" and "accent" or "card")
			bell.icon:SetShown(it.bell ~= "on")
			bell.tick:SetShown(it.bell == "on")
			bell.label:SetShown(it.bell == "ended")
			T.PlaceOnce(bell.icon, it.bell == "ended" and "LEFT" or "CENTER", bell, it.bell == "ended" and "LEFT" or "CENTER", it.bell == "ended" and 7 or 0, 0)
			local bellW = it.bell == "ended" and math.ceil(T.FitWidth(bell.label, W.L["Watch again"])) + 30 or SEEN.bell
			bell:SetSize(bellW, SEEN.bellH)
			T.PlaceOnce(bell, "RIGHT", row, "RIGHT", 0, 0)
			row.text:SetText(it.text)
			local h = math.max(SEEN.bellH, T.FitPart(row.text, wide - bellW - 8))
			row:SetSize(wide, h)
			T.PlaceOnce(row.text, "LEFT", row, "LEFT", 0, 0)
			T.PlaceOnce(row, "TOPLEFT", sb, "TOPLEFT", left, -y)
			y = y + h + 2
		end
	end
	local x = math.max(0, math.floor((wide - 24 * SEEN.bar - 23 * SEEN.gap) / 2))
	for h, bar in pairs(sb.strip.bars) do
		local much, here = d.hours[h], d.hour == h
		bar:SetSize(SEEN.bar, much > 0 and math.max(4, math.floor((SEEN.strip - 2) * much + 0.5)) or 2)
		T.PlaceOnce(bar, "BOTTOMLEFT", sb.strip, "BOTTOMLEFT", x + h * (SEEN.bar + SEEN.gap), 0)
		bar:SetColorTexture(T.RGB(here and "accent" or much > 0 and "quiet" or "line", (here or much > 0) and 0.7 or 0.6))
	end
	sb.strip:SetSize(wide, SEEN.strip)
	T.PlaceOnce(sb.strip, "TOPLEFT", sb, "TOPLEFT", left, -(y + 2))
	y = y + 2 + SEEN.strip + SEEN.air
	sb:SetSize(INNER, y)
	sb:Show()
	return y
end
-- [end]
