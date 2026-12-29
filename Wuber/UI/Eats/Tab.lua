-- Module: UI.Eats.Tab
-- Purpose: The Eats tab (#1282): Wuber Eats in one place. At the top the working card (UI.Eats.Card, the same card Ride
--   home shows: order, or the Mage's console), or one line when no Mage delivers (a Mage with no Conjure spell: that); under it the money (a Mage: earned, a
--   buyer: spent) as the last 7 days with a bar a day, Today, All time and the Mage's rating; then the deliveries one by
--   one, as Trips shows rides. A player with both sides in the book (an alt) switches between Delivered and Ordered.
--   The tab shows while Wuber Eats is on and its card is not hidden (Eats.TabOn, read by UI.Window's tab rule).
-- API: Eats.TabOn, Eats.UpdateTab, Eats.Tab
-- Internals: WORDS, DAYS, tab, money, wdayName, dayText, figures, buildMoney, drawMoney, drawPicture, buildRow, drawRow, drawLog,
--   build, whose, under
-- Uses: UI.Kit, Eats.Core, Eats.Switch, Eats.Portals, Eats.Book, UI.Eats.Card
-- Later: UI.Window (UI.AddTab, the tab rule, UI.RefreshNow calls Eats.UpdateTab)
-- Events: listens Listen EATS, Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/eats/tab_test.lua
-- From: new (#1282)
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Tab", { "UI.Kit", "Eats.Core", "Eats.Switch", "Eats.Portals", "Eats.Book", "UI.Eats.Card" })
if not Eats.ENABLED then return end
local T = W.Theme
local UI = W.UI
local KitMod = W.Mod("UI.Kit")

local PAD = KitMod.PAD
local INNER = KitMod.WIN_W - PAD * 2
local IN = 16         -- a card's inside edge
local GAP = 12        -- between the cards
local BAR_W, BAR_H = 28, 56
local PIC = 38        -- a delivery's picture
local PRICE_W = 84    -- the room of a delivery's fee and stars, at its right
local PAGE = 20       -- the deliveries drawn at first, and by each "Show more"
local DOT = " \194\183 "

local WORDS = W.LWords(function() return {
	none = W.L["No Mages are delivering right now. When one is, you order here."], -- drawn by a T.Para line (wraps; the card grows)
	today = W.L["Today"], -- drawn by a T.Para line (wraps; the card grows)
	all = W.L["All time"], -- drawn by a T.Para line (wraps; the card grows)
	rating = W.L["Rating"], -- drawn by a T.Para line (wraps; the card grows)
	mage = {
		week = W.L["Earned in 7 days"], -- drawn by a T.Para line (wraps; the card grows)
		tip = W.L["The fee of every order you delivered. Wuber can't see tips."], -- drawn by T.Tip (wraps)
		head = W.L["Your deliveries"], -- drawn by a T.Para line (wraps)
		empty = W.L["No deliveries yet. Your first one shows up here."], -- drawn by a T.Para line (wraps)
	},
	buyer = {
		week = W.L["Spent in 7 days"], -- drawn by a T.Para line (wraps; the card grows)
		tip = W.L["The fee of every order you got. Wuber can't see tips."], -- drawn by T.Tip (wraps)
		head = W.L["Your orders"], -- drawn by a T.Para line (wraps)
		empty = W.L["No orders yet. Your first one shows up here."], -- drawn by a T.Para line (wraps)
	},
} end)
local DAYS = W.LWords(function() return { W.L["Sun"], W.L["Mon"], W.L["Tue"], W.L["Wed"], W.L["Thu"], W.L["Fri"], W.L["Sat"] } end)

local tab = nil -- the tab's parts, made the first time it shows (nothing at login)

local function count(who, n)
	if who == "mage" then return W.Plural(n, "%d delivery", "%d deliveries") end -- drawn by a T.Para line or a tip (both wrap)
	return W.Plural(n, "%d order", "%d orders") -- drawn by a T.Para line or a tip (both wrap)
end

-- money earned or spent: nothing is "0g", never W.Money's word for a fare of nothing
local function money(copper)
	copper = W.Num(copper) or 0
	return copper > 0 and W.Money(copper) or "0g"
end

local function dayText(at)
	at = W.Num(at)
	if not at or at <= 0 or type(date) ~= "function" then return nil end
	local shown = W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(at)
	if shown then return shown end
	local ok, s = pcall(date, "%d %b", at)
	return ok and type(s) == "string" and (s:gsub("^0", "")) or nil
end

-- the Mage's own rating: "4.8" and how many gave it, or nil
local function rating()
	local t = Eats.Tally()
	if t.rated <= 0 then return nil end
	return W.Locale.Decimal(("%.1f"):format(t.stars / t.rated)), t.rated
end

-- f at (x, y) down from the content's top left
local function at(f, parent, x, y)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	f:Show()
end

-- a paragraph at (x, y); returns the y under it
local function under(fs, parent, x, y, text)
	at(fs, parent, x, y)
	return y + (tonumber(fs:SetPara(text)) or 14)
end

---------------------------------------------------------------------------
-- The money
---------------------------------------------------------------------------

local function buildMoney(c)
	local m = T.Card(c, INNER, 200, { colour = "card", radius = 22 })
	m.week = T.Para(m, "sub", "muted", INNER - IN * 2, "medium")
	m.big = T.Text(m, "hero", "gold", "LEFT", "bold")
	m.big:SetWidth(INNER - IN * 2)
	m.sub = T.Para(m, "sub", "white", INNER - IN * 2)
	m:EnableMouse(true)
	T.Tip(m, function() return tab and WORDS[tab.who].week end, function() return tab and WORDS[tab.who].tip end)
	-- a bar a day, today's in gold
	m.bars = {}
	local step = (INNER - IN * 2) / 7
	for i = 1, 7 do
		local hit = CreateFrame("Frame", nil, m)
		hit:SetSize(step, BAR_H + 20)
		hit:EnableMouse(true)
		hit.bar = CreateFrame("Frame", nil, hit)
		hit.bar:SetPoint("BOTTOM", hit, "BOTTOM", 0, 20)
		hit.bar:SetSize(BAR_W, 4)
		hit.fill = hit.bar:CreateTexture(nil, "ARTWORK")
		hit.fill:SetTexture(T.MEDIA .. "rounded")
		hit.fill:SetTexCoord(0.25, 0.75, 0, 0.5)
		hit.fill:SetAllPoints(hit.bar)
		hit.day = T.Text(hit, "caption", "muted", "CENTER", "medium")
		hit.day:SetPoint("BOTTOM", hit, "BOTTOM", 0, 0)
		hit.day:SetWidth(step)
		T.Tip(hit, function(self) return self.d and (i == 7 and WORDS.today or DAYS[self.d.wday or 0]) end, function(self)
			return self.d and (count(tab.who, self.d.n) .. DOT .. money(self.d.fee))
		end)
		m.bars[i] = hit
	end
	m.rule = T.Line(m, "line", 0.8)
	m.rule:SetHeight(1)
	-- Today, All time, Rating
	m.cells = {}
	for i = 1, 3 do
		local cell = CreateFrame("Frame", nil, m)
		cell.label = T.Para(cell, "caption", "muted", 90)
		cell.value = T.Para(cell, "body", "white", 90, "bold")
		cell.star = T.Icon(cell, "star", 12, "glow", "ARTWORK")
		cell.star:Hide()
		m.cells[i] = cell
	end
	m.cells[3]:EnableMouse(true)
	T.Tip(m.cells[3], WORDS.rating, function()
		local _, n = rating()
		return n and W.Plural(n, "From %d rating.", "From %d ratings.") or nil -- drawn by T.Tip (wraps)
	end)
	return m
end

local function drawMoney(m, who, y0)
	local s = Eats.BookSum(who)
	local y = under(m.week, m, IN, IN - 2, WORDS[who].week) + 2
	at(m.big, m, IN, y)
	m.big:SetText(money(s.week.fee))
	y = y + T.TextHeight(m.big, 1) + 8
	y = under(m.sub, m, IN, y, count(who, s.week.n)) + 12
	local top = 0
	for _, d in ipairs(s.days) do top = math.max(top, d.fee) end
	local step = (INNER - IN * 2) / 7
	-- (a week with nothing in it has no bars: the card is just that much lower)
	local any = s.week.n > 0
	for i, hit in ipairs(m.bars) do
		local d = s.days[i]
		hit.d = d
		at(hit, m, IN + (i - 1) * step, y)
		-- (a delivery at no fee still shows: a low bar, never the empty day's line)
		local h = d.n == 0 and 3 or math.max(8, top > 0 and math.floor(BAR_H * d.fee / top + 0.5) or 0)
		hit.bar:SetHeight(h)
		hit.fill:SetVertexColor(T.RGB(d.n == 0 and "line" or i == 7 and "gold" or "accent"))
		hit.day:SetText(d.wday and DAYS[d.wday] or "")
		hit.day:SetTextColor(T.RGB(i == 7 and "white" or "muted"))
		if not any then hit:Hide() end
	end
	if any then y = y + BAR_H + 20 + 12 end
	m.rule:ClearAllPoints()
	m.rule:SetPoint("TOPLEFT", m, "TOPLEFT", IN, -y)
	m.rule:SetPoint("TOPRIGHT", m, "TOPRIGHT", -IN, -y)
	y = y + 12
	local stars = who == "mage" and rating() or nil
	local list = { { WORDS.today, money(s.today.fee) }, { WORDS.all, money(s.fee) }, stars and { WORDS.rating, stars } or nil }
	local w = math.floor((INNER - IN * 2) / #list)
	local low, ly = 0, 0
	-- the labels first: one that wraps moves every figure down, so the figures stay on one line
	for i, v in ipairs(list) do
		local cell = m.cells[i]
		cell.label.paraW = w - 8
		cell.label:SetWidth(w - 8)
		ly = math.max(ly, under(cell.label, cell, 0, 0, v[1]) + 2)
	end
	for i, cell in ipairs(m.cells) do
		local v = list[i]
		if v then
			cell.value.paraW = w - 8 - (i == 3 and 16 or 0)
			cell.value:SetWidth(cell.value.paraW)
			local h = under(cell.value, cell, i == 3 and 16 or 0, ly, v[2])
			cell.star:ClearAllPoints()
			cell.star:SetPoint("RIGHT", cell.value, "LEFT", -4, 0)
			if i == 3 then cell.star:Show() end
			cell:SetSize(w, h)
			at(cell, m, IN + (i - 1) * w, y)
			low = math.max(low, h)
		else
			cell:Hide()
		end
	end
	m:SetHeight(y + low + IN - 2)
	at(m, tab.c, PAD, y0)
	return y0 + m:GetHeight()
end

---------------------------------------------------------------------------
-- The deliveries one by one
---------------------------------------------------------------------------

-- the picture of what was brought: the water, the food, or the gnome with both; the portal for a portal (its own art, not
-- one of the card's pictures)
local function drawPicture(pic, rows)
	if Eats.PortalRow(type(rows) == "table" and rows or {}) then
		pic:SetTexture(T.MEDIA .. "portal_still")
		return
	end
	local water, food
	for _, r in ipairs(type(rows) == "table" and rows or {}) do
		local kind = r.item == "w" and "water" or r.item == "f" and "food" or Eats.IsConjured(r.item)
		if kind == "water" then water = true elseif kind == "food" then food = true end
	end
	pic:SetKind(water and not food and "thirsty" or food and not water and "hungry" or nil)
end

local function buildRow(c)
	local r = CreateFrame("Frame", nil, c)
	r.bg = T.Rounded(r, "card", 14, "BACKGROUND", 0)
	r.pic = Eats.Picture(r, PIC)
	r.pic:SetPoint("LEFT", r, "LEFT", 10, 0)
	local room = INNER - 10 - PIC - 12 - PRICE_W - 12
	r.name = T.Para(r, "body", "white", room, "bold")
	r.sub = T.Para(r, "caption", "muted", room)
	r.fee = T.Text(r, "body", "gold", "RIGHT", "bold")
	r.fee:SetPoint("TOPRIGHT", r, "TOPRIGHT", -12, -10)
	r.fee:SetWidth(PRICE_W)
	r.stars = {}
	for i = 1, 5 do
		local st = T.Icon(r, "star", 10, "glow", "ARTWORK")
		st:SetPoint("TOPRIGHT", r.fee, "BOTTOMRIGHT", -(5 - i) * 11, -5)
		r.stars[i] = st
	end
	r:EnableMouse(true)
	T.Tip(r, function(self) return self.words and self.words.title end, function(self) return self.words and self.words.text end)
	return r
end

local function drawRow(r, line, who, y)
	local name = W.ShowName(W.Str(line.who) or "?", who == "mage" and "rider" or "mage")
	local what = Eats.RowsText(type(line.rows) == "table" and line.rows or {})
	local when = dayText(line.at)
	local x = 10 + PIC + 12
	local h = under(r.name, r, x, 9, name) + 2
	h = under(r.sub, r, x, h, what .. (when and what ~= "" and DOT or "") .. (when or "")) + 9
	h = math.max(h, PIC + 16)
	r:SetSize(INNER, h)
	drawPicture(r.pic, line.rows)
	r.fee:SetText(money(line.fee))
	local stars = math.min(5, math.floor(W.Num(line.stars) or 0))
	for i, st in ipairs(r.stars) do
		st:SetVertexColor(T.RGB(i <= stars and "glow" or "line"))
		if stars > 0 then st:Show() else st:Hide() end
	end
	local rated
	if stars < 1 then rated = W.L["Not rated."]
	elseif who == "mage" then rated = W.Plural(stars, "You got %s star.", "You got %s stars.") -- drawn by T.Tip (wraps)
	else rated = W.Plural(stars, "You gave %s star.", "You gave %s stars.") end
	r.words = { title = name, text = what .. DOT .. money(line.fee) .. ". " .. rated }
	at(r, tab.c, PAD, y)
	return y + h + 6
end

local function drawLog(who, y)
	local log = Eats.BookLog(who)
	y = under(tab.head, tab.c, PAD, y, WORDS[who].head) + 8
	local n = math.min(#log, tab.max)
	for i = 1, n do
		if not tab.rows[i] then tab.rows[i] = buildRow(tab.c) end
		y = drawRow(tab.rows[i], log[i], who, y)
	end
	for i = n + 1, #tab.rows do tab.rows[i]:Hide() end
	if #log == 0 then
		-- a Mage who delivered before the book: the count is known, the fees are not
		local early = who == "mage" and Eats.Tally().delivered or 0
		local text = early > 0 and W.Plural(early, "Your history starts now. %d delivery before it had no fee saved.", "Your history starts now. %d deliveries before it had no fee saved.") or WORDS[who].empty -- drawn by a T.Para line (wraps)
		y = under(tab.empty, tab.c, PAD, y, text) + 8
	else
		tab.empty:Hide()
	end
	if #log > n then
		at(tab.more, tab.c, PAD, y + 2)
		y = y + 2 + tab.more:GetHeight() + 6
	else
		tab.more:Hide()
	end
	return y
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------

-- whose book shows: the player's own pick while both sides have something, else the side that has (a Mage's: delivered)
local function whose()
	local mage, buyer = Eats.BookHas("mage"), Eats.BookHas("buyer")
	if mage and buyer then return tab.pick or (Eats.IsMage() and "mage" or "buyer"), true end
	if mage or buyer then return mage and "mage" or "buyer", false end
	return Eats.IsMage() and "mage" or "buyer", false
end

local function build(body)
	local t = { body = body, rows = {}, max = PAGE, who = "buyer" }
	t.scroll = T.Scroll(body)
	-- (the page scrolls under the window's round buttons' row, as Trips)
	t.scroll:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(UI.HEAD_ROW or 44))
	t.scroll:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
	t.c = t.scroll.content
	t.title = T.Para(t.c, "display", "white", INNER, "bold")
	under(t.title, t.c, PAD, 4, W.L["Eats"]) -- drawn by a T.Para line (wraps)
	t.none = T.Card(t.c, INNER, 60, { colour = "card", radius = 22 })
	t.none.pic = Eats.Picture(t.none, 48, "here")
	t.none.pic:SetPoint("LEFT", t.none, "LEFT", IN, 0)
	t.none.text = T.Para(t.none, "sub", "muted", INNER - IN * 2 - 48 - 12)
	t.money = buildMoney(t.c)
	t.head = T.Para(t.c, "heading", "white", INNER, "bold")
	t.empty = T.Para(t.c, "sub", "muted", INNER)
	t.more = T.Pill(t.c, W.L["Show more"], "dark", INNER, 34)
	t.more:SetScript("OnClick", function()
		t.max = t.max + PAGE
		Eats.UpdateTab()
	end)
	T.Tip(t.more, W.L["Show more"])
	return t
end

local drawing = false
local function draw()
	local c = tab.c
	local y = 4 + T.TextHeight(tab.title, 1) + 10
	-- the working card: a second one beside Ride home's, drawn from the same orders
	local card = Eats.HomeCard(c, INNER)
	card.onSize = Eats.UpdateTab
	if card:IsShown() then
		at(card, c, PAD, y)
		y = y + card:GetHeight() + GAP
	end
	-- (a card put away for a ride or a booking says nothing here: only "no Mage", or a Mage who can't conjure yet, has its line)
	local mage = Eats.IsMage()
	local line = (mage and not Eats.CanDeliver() and Eats.CARD_WORDS.noSpell) or (not mage and #Eats.OpenCouriers() == 0 and WORDS.none) or nil
	if line and not card:IsShown() then
		tab.none.pic:SetKind(mage and "mage" or "here")
		local h = math.max(48, tonumber(tab.none.text:SetPara(line)) or 14)
		tab.none.text:ClearAllPoints()
		tab.none.text:SetPoint("LEFT", tab.none.pic, "RIGHT", 12, 0)
		tab.none:SetHeight(h + 24)
		at(tab.none, c, PAD, y)
		y = y + h + 24 + GAP
	else
		tab.none:Hide()
	end
	local who, both = whose()
	tab.who = who
	if both then
		if not tab.seg then
			tab.seg = T.Segmented(c, { { value = "mage", label = W.L["Delivered"], tip = WORDS.mage.tip },
				{ value = "buyer", label = W.L["Ordered"], tip = WORDS.buyer.tip } }, who, function(v)
				tab.pick, tab.max = v, PAGE
				Eats.UpdateTab()
			end, INNER, 34, { byLabel = true })
		end
		if tab.seg.value ~= who then tab.seg:SetValue(who) end
		at(tab.seg, c, PAD, y)
		y = y + tab.seg:GetHeight() + GAP
	elseif tab.seg then
		tab.seg:Hide()
	end
	y = drawMoney(tab.money, who, y) + 18
	-- (the page opens with its heading whole: one the view's edge would cut starts under it)
	local view = tonumber((tab.scroll:GetHeight())) or 0
	if view > y - 4 and view < y + T.TextHeight(tab.head, 1) + 4 then y = view + 4 end
	y = drawLog(who, y)
	tab.scroll:SetContentHeight(y + 12)
end

-- Eats.UpdateTab(): the tab drawn again while it is on screen
function Eats.UpdateTab()
	if drawing or not (tab and tab.body:IsVisible()) then return end
	drawing = true
	Eats.Safe("tab", draw)
	drawing = false
end

-- Eats.TabOn() -> the tab shows: Wuber Eats works here, is on, and its card is not hidden
function Eats.TabOn() return Eats.CardState() == "on" end

function Eats.Tab() return tab end -- (tests)

W.OnLogin(function()
	if type(UI) ~= "table" or type(UI.AddTab) ~= "function" then return end
	UI.AddTab("Eats", function(body)
		body:HookScript("OnShow", function()
			if not tab then
				local ok, made = Eats.Safe("tab-build", build, body)
				if not ok then return end
				tab = made
			end
			tab.max = PAGE
			-- opening the tab is opening Wuber Eats: one "any Mages?" (once per opening of the window, as Ride home)
			if type(Mod.ask) == "function" then Mod.ask() end
			Eats.UpdateTab()
		end)
	end)
end)

local function sync()
	local win = W.modules["UI.Window"] and W.Mod("UI.Window") or nil
	if type(win) == "table" and type(win.syncTabs) == "function" then W.Safe("eats-tabs", win.syncTabs) end
end
W.Listen("EATS", function(what)
	if what == "off" then sync() end
	Eats.UpdateTab()
end)
W.Listen("SETTINGS", function()
	sync()
	Eats.UpdateTab()
end)
Mod.ask = W.Mod("UI.Eats.Card").askFromHome
