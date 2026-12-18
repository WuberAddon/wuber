-- Module: UI.Eats.Card
-- Purpose: The Wuber Eats card on Ride home (the Eats design, "Answer 1" A and B; Q2 A: a card, no fourth tab): three
--   states that do not take orders: unavailable (greyed: "Wuber Eats is unavailable on this client" or "... (it hit an
--   error)", one plain reason, a Details line with the login probe's answers), off ("Wuber Eats is off (Settings)") and
--   hidden (the card setting WuberDB.eatsCard = false: no card); and the working card (on). (2.8.0, the V4 design: one
--   gold main action per screen, the gnome courier) The buyer's first look: the gnome picture with "Wuber Eats", "A Mage
--   can bring you food and water." and how many Mages deliver, then "Order water" / "Order food" (the kinds a Mage
--   brings), which open the order screen (UI.Eats.Shop) on the best Mage with one stack chosen; the order screen has
--   "Wuber Eats" and a small Back at the top. A Mage: the gnome with "Deliver it with Wuber Eats: ..." and Start
--   delivering, then the Mage console (UI.Eats.Console) straight away while delivering. With Eats on the
--   card shows only when there is something to do: Mages delivering, an order, the "Orders aren't getting through"
--   line (design U2, with Details), or the player is a Mage. Every line wraps (T.Para) and the card grows to hold it:
--   no typed width on a translated label. Ride home places it through Eats.HomeSlot (one guarded line).
-- API: Eats.HomeCard, Eats.HomeSlot, Eats.RefreshCard, Eats.OpenMage, Eats.CARD_WORDS, Eats.CourierOffers, Eats.OpenCouriers,
--   Eats.OpenOrder, Eats.Mark, Eats.Brand, Eats.Picture
-- Internals: WORDS, REASON, PAD, GAP, PIC, cards, wantMage, applyOrder, buildOn, build, line, detailsText, hero, orderButtons, draw,
--   drawOn, redraw, relayout, slot
-- Uses: Eats.Core, Eats.Switch, Eats.Probe
-- Later: UI.Rider.Home (Eats.HomeSlot through W.Eats, guarded), UI.Eats.Shop (Eats.ShopDraw), UI.Eats.Console
--   (Eats.Console), Eats.Order (Eats.MyOrder, Eats.Silent), Eats.Mage (Eats.Couriers, Eats.IsMage): all looked up at
--   draw time
-- Events: listens Listen EATS, Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/eats/card_states_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Card", { "Eats.Core", "Eats.Switch", "Eats.Probe" })
if not Eats.ENABLED then return end
local T = W.Theme

local PAD, GAP = 14, 6
local PIC = 64 -- (2.8.0) the gnome picture on the first look
-- (2.8.0) one point, the old ones cleared first
local function anchor(f, ...)
	f:ClearAllPoints()
	f:SetPoint(...)
end

local WORDS = W.LWords(function() return {
	unavailable = W.L["Wuber Eats is unavailable on this client"], -- drawn by a T.Para line (wraps; the card grows)
	broken = W.L["Wuber Eats is unavailable on this client (it hit an error)"], -- drawn by a T.Para line (wraps; the card grows)
	off = W.L["Wuber Eats is off (Settings)"], -- drawn by a T.Para line (wraps; the card grows)
	details = W.L["Details"], -- drawn by a T.Para line (wraps; the card grows)
	title = W.L["A Mage can bring you food and water."], -- (2.8.0) drawn by a T.Para line beside the gnome (wraps; the card grows)
	mageLine = W.L["Deliver it with Wuber Eats: riders order from you, and you set your own fee."], -- (2.8.0) the Mage's first look, a T.Para line (wraps)
	mage = W.L["Deliver as a Mage"], -- (2.8.0) only the T.Tip of the console's Delivering pill now
	start = W.L["Start delivering"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	orderWater = W.L["Order water"], -- (2.8.0) drawn on a half-width T.Pill (T.Box: grows, then wraps)
	orderFood = W.L["Order food"], -- (2.8.0) drawn on a half-width T.Pill (T.Box: grows, then wraps)
	back = W.L["Back"], -- (2.8.0) the small Back at the top of the order screen (T.Pill, grows)
	combat = W.L["After combat"], -- drawn by a T.Para line (wraps; the card grows)
} end)
-- the plain reason for each core probe item (Eats.probe.reason)
local REASON = W.LWords(function() return {
	addon = W.L["The game didn't answer an addon message check."], -- drawn by a T.Para line (wraps; the card grows)
	item = W.L["The game didn't answer an item check."], -- drawn by a T.Para line (wraps; the card grows)
	class = W.L["The game didn't answer a class check."], -- drawn by a T.Para line (wraps; the card grows)
} end)
Eats.CARD_WORDS = WORDS

local cards = {} -- every card made (one per holder), redrawn on EATS and SETTINGS
local wantMage = false -- set by Eats.OpenMage() so the console opens even before conjuring or signing up
local applyOrder -- (2.8.0) the order screen opened on a card (defined below; the card's Order buttons call it)
local wantOrder = nil -- (2.7.7) set by Eats.OpenOrder() for a card drawn after it: { kinds = { water, food } | false }

-- (2.7.7) Eats.CourierOffers(c, kind) -> true when one Mage heard (an Eats.Couriers row) offers that kind ("water" | "food"):
-- ready by the stack, or (2.6.1 Mages) made to order. The one rule for "a Mage can bring it": the card's count, the order
-- screen's list and the offer cards (UI.Eats.Offer) all ask it.
function Eats.CourierOffers(c, kind)
	if type(c) ~= "table" then return false end
	local v = kind == "water" and c.water or c.food
	if v == "r" or (tonumber(v) or 0) >= (Eats.TUNE.stackSize or 20) then return true end
	local mx = kind == "water" and c.maxWater or c.maxFood
	return Eats.RANKS and (tonumber(mx) or 0) > 0 or false
end

-- Eats.OpenCouriers() -> the Mages open for Wuber Eats who can bring this player something (the "%d Mages delivering" count)
-- (2.7.7) true while an Eats home card is on screen (the player is already looking at Wuber Eats: no offer card on top)
function Eats.HomeUp()
	for _, card in ipairs(cards) do
		if card.IsVisible and card:IsVisible() then return true end
	end
	return false
end

function Eats.OpenCouriers()
	local out = {}
	local list = type(Eats.Couriers) == "function" and Eats.Couriers() or {}
	for _, c in ipairs(list) do
		if Eats.CourierOffers(c, "water") or Eats.CourierOffers(c, "food") then out[#out + 1] = c end
	end
	return out
end

-- (2.7.7) the Wuber Eats mark: Wuber's own round face in a gold ring (the Wuber colours). A stand-in drawn from what the addon
-- has: when a Wuber Eats logo is chosen it goes here, and every card and the minimap mark show it. size: its width and height.
-- (2.8.0) the gnome courier's head: Media/eats_head_flat (the head drawn flat, readable at 16-24 px) up to 24 px, the
-- painted head (Media/eats_head, in a gold ring) above
function Eats.Mark(parent, size)
	size = tonumber(size) or 18
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.face = f:CreateTexture(nil, "ARTWORK", nil, 2)
	f.face:SetTexture(T.MEDIA .. (size <= 24 and "eats_head_flat" or "eats_head"))
	f.face:SetAllPoints(f)
	return f
end

-- (2.8.0) Eats.Picture(parent, size) -> the gnome courier with the flask and the bread (Media/eats_gnome, rounded corners):
-- the picture of the Ride home card, the Mage's first look and the "Wuber Eats is here" card
-- (2.8.0) kind (optional): "hungry", "thirsty", "here", "magetip", "mage" -> Media/eats_pic_<kind>; nil = the gnome.
-- t:SetKind(kind) changes the picture of a card per show.
local PICS = { hungry = true, thirsty = true, here = true, magetip = true, mage = true }
function Eats.Picture(parent, size, kind)
	size = tonumber(size) or 64
	local t = parent:CreateTexture(nil, "ARTWORK", nil, 1)
	t.SetKind = function(self, k)
		self:SetTexture(T.MEDIA .. (PICS[k] and ("eats_pic_" .. k) or "eats_gnome"))
	end
	t:SetKind(kind)
	t:SetSize(size, size)
	return t
end

-- (2.7.7) "Wuber Eats" with the mark, the line at the top of every Eats card: the name players learn. Never translated (a
-- name); "Eats" in Wuber's gold. Returns the row (mark, text; its width fits them) of the given height (18).
function Eats.Brand(parent, h)
	h = tonumber(h) or 18
	local row = CreateFrame("Frame", nil, parent)
	row.mark = Eats.Mark(row, h)
	row.mark:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.text = T.Text(row, "caption", "white", "LEFT", "bold")
	row.text:SetPoint("LEFT", row.mark, "RIGHT", 6, 0)
	if type(row.text.SetWordWrap) == "function" then row.text:SetWordWrap(false) end -- (2.8.0) the name stays on one line
	local r, g, b = T.RGB("gold")
	row.text:SetText(("Wuber |cff%02x%02x%02xEats|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)))
	local tw = tonumber((row.text:GetStringWidth())) or 64
	row:SetSize(h + 6 + math.ceil(tw) + 2, h)
	return row
end

-- the probe's answers for Details (names of game calls: never translated), or the error count after the budget
local function detailsText(why)
	if why == "error" then return "errors: " .. tostring(Eats.errors) end
	local p = Eats.probe
	if type(p) ~= "table" or type(p.results) ~= "table" then return "" end
	local parts = {}
	for _, r in ipairs(p.results) do parts[#parts + 1] = tostring(r[1]) .. " " .. tostring(r[2]) end
	return table.concat(parts, " \194\183 ")
end

-- the working card's own parts (the tap over the title, "Deliver as a Mage", the holders the buyer's screens and the
-- console fill, the note line): made the first time the working card shows, not at login (most logins never show it)
local function buildOn(card)
	if card.tap then return end
	local inner = card.inner
	-- the working card: a tap on the title opens the buyer's screens; the holders UI.Eats.Shop and the console fill
	card.tap = CreateFrame("Button", nil, card)
	card.tap:RegisterForClicks("LeftButtonUp")
	card.brand = Eats.Brand(card) -- (2.7.7) "Wuber Eats" with the mark, at the top
	card.brand:Hide()
	card.tap:SetScript("OnClick", function() Eats.Safe("card-tap", function()
		if W.InCombat() then card.note = WORDS.combat else card.note, card.isOpen = nil, not card.isOpen end
		Eats.RefreshCard()
	end) end)
	card.tap:Hide()
	T.Tip(card.tap, WORDS.title)
	-- (2.8.0) the first look: the gnome, "Wuber Eats", the line and the count beside it; the gold main buttons under
	card.pic = Eats.Picture(card, PIC)
	card.pic:Hide()
	card.heroName = T.Para(card, "body", "white", inner - PIC - 12, "bold")
	card.heroLine = T.Para(card, "sub", "white", inner - PIC - 12)
	card.heroCount = T.Para(card, "caption", "muted", inner - PIC - 12)
	local function order(kinds)
		return function() Eats.Safe("card-order", function()
			if W.InCombat() then card.note = WORDS.combat else applyOrder(card, kinds) end
			Eats.RefreshCard()
		end) end
	end
	card.orderWater = T.Pill(card, WORDS.orderWater, "primary", inner, 36)
	card.orderWater:SetScript("OnClick", order({ water = true }))
	T.Tip(card.orderWater, WORDS.orderWater)
	card.orderWater:Hide()
	card.orderFood = T.Pill(card, WORDS.orderFood, "primary", inner, 36)
	card.orderFood:SetScript("OnClick", order({ food = true }))
	T.Tip(card.orderFood, WORDS.orderFood)
	card.orderFood:Hide()
	-- (2.8.0) Back at the top right of the order screen: to the card (an order that ended is put away)
	card.back = T.Pill(card, WORDS.back, "dark", 64, 24)
	card.back:SetScript("OnClick", function() Eats.Safe("card-back", function()
		if W.InCombat() then card.note = WORDS.combat
		else
			card.note = nil
			local sh = card.shop
			if sh and type(sh.goBack) == "function" then sh.goBack() end
			card.isOpen = false
		end
		Eats.RefreshCard()
	end) end)
	T.Tip(card.back, WORDS.back)
	card.back:Hide()
	card.mageBtn = T.Pill(card, WORDS.start, "primary", inner, 36)
	card.mageBtn:SetScript("OnClick", function() Eats.Safe("card-mage", function()
		if W.InCombat() then
			card.note = WORDS.combat
		elseif not (type(Eats.Delivering) == "function" and Eats.Delivering()) and not card.mageOpen then
			card.note = nil
			local signed = (type(Eats.SignedUp) == "function" and Eats.SignedUp()) or (type(Eats.SignUp) == "function" and Eats.SignUp())
			if signed and type(Eats.SetDelivering) == "function" and Eats.SetDelivering(true) then
				card.mageOpen = true
			end
		else
			card.note, card.mageOpen = nil, not card.mageOpen
			if not card.mageOpen then wantMage = false end
		end
		Eats.RefreshCard()
	end) end)
	card.mageBtn:Hide()
	T.Tip(card.mageBtn, WORDS.start)
	card.shopHolder = CreateFrame("Frame", nil, card)
	card.shopHolder:SetSize(inner, 1)
	card.shopHolder:Hide()
	card.conHolder = CreateFrame("Frame", nil, card)
	card.conHolder:SetSize(inner, 1)
	card.conHolder:Hide()
	card.noteLine = T.Para(card, "sub", "muted", inner)
end

local function build(holder, width)
	local card = T.Card(holder, width, 60, { colour = "card" })
	local inner = width - 2 * PAD
	card.width = width
	card.title = T.Para(card, "body", "white", inner, "medium")
	card.reason = T.Para(card, "sub", "muted", inner)
	card.detailsLabel = T.Para(card, "caption", "muted", inner, "medium")
	card.details = T.Para(card, "caption", "muted", inner)
	card.inner = inner
	-- (tests and the tap) open or close the buyer's screens
	card.open = function(on)
		card.isOpen = on and true or false
		Eats.RefreshCard()
	end
	if wantMage then card.mageOpen = true end
	card:Hide()
	return card
end

-- one line under the last: shown with its text, or hidden; returns the y below it
local function line(card, fs, text, y)
	if not text or text == "" then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
	fs:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y) -- (both sides: the line wraps inside the card, never past it)
	local h = fs:SetPara(text)
	fs:Show()
	return y + h + GAP
end

-- a frame under the last line (x PAD), or hidden; returns the y below it
local function place(card, f, h, y)
	if not h or h <= 0 then
		f:Hide()
		return y
	end
	anchor(f, "TOPLEFT", card, "TOPLEFT", PAD, -y)
	f:SetHeight(h)
	f:Show()
	return y + h + GAP
end

local function hideOn(card)
	for _, k in ipairs({ "tap", "offTap", "mageBtn", "shopHolder", "conHolder", "noteLine", "brand", "pic", "heroName", "heroLine",
		"heroCount", "orderWater", "orderFood", "back" }) do
		if card[k] then card[k]:Hide() end
	end
end

-- (2.7.7) the first Mage of the order screen's list who offers every kind asked for (else the first who offers one of them)
local function pickMage(kinds)
	local shopMod = W.modules["UI.Eats.Shop"] and W.Mod("UI.Eats.Shop") or nil
	local list = type(shopMod) == "table" and type(shopMod.listed) == "function" and shopMod.listed() or Eats.OpenCouriers()
	local any
	for _, c in ipairs(list) do
		local w = not kinds.water or Eats.CourierOffers(c, "water")
		local f = not kinds.food or Eats.CourierOffers(c, "food")
		if w and f then return c end
		if not any and ((kinds.water and Eats.CourierOffers(c, "water")) or (kinds.food and Eats.CourierOffers(c, "food"))) then any = c end
	end
	return any
end

-- (2.7.7) the order screen open on this card: with kinds, the sheet of the Mage who has them with one stack of each chosen;
-- without, the list of Mages
function applyOrder(card, kinds)
	card.isOpen, card.note = true, nil
	if not card.shop and type(Eats.ShopDraw) == "function" then Eats.ShopDraw(card, card.shopHolder, card.inner) end
	local st = card.shop and card.shop.st
	if not st then return end
	st.note, st.more, st.changing = nil, false, nil
	local c = type(kinds) == "table" and pickMage(kinds) or nil
	if c then
		st.mode, st.mage, st.waterId, st.foodId = "sheet", c.key, nil, nil
		st.water = (kinds.water and Eats.CourierOffers(c, "water")) and 1 or 0
		st.food = (kinds.food and Eats.CourierOffers(c, "food")) and 1 or 0
	else
		st.mode, st.mage = "list", nil
	end
end

-- (2.8.0) the first look: the gnome picture with "Wuber Eats", the line and the count beside it; returns the y below it
local function hero(card, text, count, y, kind)
	if card.pic.SetKind then card.pic:SetKind(kind) end
	anchor(card.pic, "TOPLEFT", card, "TOPLEFT", PAD, -y)
	card.pic:Show()
	local x, ty = PAD + PIC + 12, y
	local r, g, b = T.RGB("gold")
	local parts = { { card.heroName, ("Wuber |cff%02x%02x%02xEats|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)), 2 },
		{ card.heroLine, text, 2 }, { card.heroCount, count, 0 } }
	for _, p in ipairs(parts) do
		local fs, t = p[1], p[2]
		if t and t ~= "" then
			fs:ClearAllPoints()
			fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, -ty)
			fs:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -ty)
			ty = ty + (tonumber(fs:SetPara(t)) or 14) + p[3]
			fs:Show()
		else
			fs:Hide()
		end
	end
	return math.max(y + PIC, ty) + GAP + 2
end

-- (2.8.0) the gold main buttons under the first look: Order water and Order food side by side (only the kinds a Mage brings;
-- one alone is full width; side by side they share the row, a long word wraps in its own pill)
local function orderButtons(card, water, food, y)
	local inner = card.inner
	local both = water and food
	local hw = both and math.floor((inner - GAP) / 2) or inner
	local x = PAD
	local h = 0
	for _, it in ipairs({ { card.orderWater, water }, { card.orderFood, food } }) do
		local b, on = it[1], it[2]
		if on then
			b:SetWidth(hw)
			b:SetLabel(b == card.orderWater and WORDS.orderWater or WORDS.orderFood)
			anchor(b, "TOPLEFT", card, "TOPLEFT", x, -y)
			b:Show()
			h = math.max(h, tonumber((b:GetHeight())) or 36)
			x = x + hw + GAP
		else
			b:Hide()
		end
	end
	return h > 0 and (y + h + GAP) or y
end

-- the working card (Eats on): nothing to do = no card
local function drawOn(card)
	local open = Eats.OpenCouriers()
	local n = #open
	local order = type(Eats.MyOrder) == "function" and Eats.MyOrder() or nil
	local dismissed = card.shop and card.shop.st and card.shop.st.dismissed
	local showOrder = order and (order.state == "waiting" or order.state == "accepted" or order.id ~= dismissed)
	local live = order and (order.state == "waiting" or order.state == "accepted")
	local silentText = type(Eats.SilentText) == "function" and Eats.SilentText() or nil
	-- (a Mage gets the Mage side once signed up, carrying conjured food/water, knowing a Conjure spell, or opened from Settings)
	local canConjure = type(Eats.CanMake) == "function" and ((tonumber((Eats.CanMake("water"))) or 0) > 0 or (tonumber((Eats.CanMake("food"))) or 0) > 0)
	local isMage = type(Eats.IsMage) == "function" and Eats.IsMage() and (Eats.SignedUp() or not Eats.Stock().byHand or canConjure or card.mageOpen)
	if n == 0 and not showOrder and not silentText and not isMage then
		card.isOpen = false
		if card.shop and card.shop.st then
			card.shop.st.mode, card.shop.st.mage = "list", nil
		end
		hideOn(card)
		card:Hide()
		return
	end
	buildOn(card)
	if wantOrder then
		local want = wantOrder
		wantOrder = nil
		Eats.Safe("card-order", applyOrder, card, want.kinds)
	end
	if card.offTap then card.offTap:Hide() end
	card.tap:Hide() -- (2.8.0) no hidden tap: the card's buttons say what they do
	local delivering = type(Eats.Delivering) == "function" and Eats.Delivering()
	if isMage and delivering then card.mageOpen = true end
	local mageConsole = isMage and card.mageOpen and type(Eats.Console) == "function"
	local screen = not isMage and (card.isOpen or showOrder)
	local y = PAD
	-- the top: the first look (the gnome) or, on the order screen, "Wuber Eats" with Back at the right
	if screen then
		card.pic:Hide()
		card.heroName:Hide()
		card.heroLine:Hide()
		card.heroCount:Hide()
		anchor(card.brand, "TOPLEFT", card, "TOPLEFT", PAD, -y)
		card.brand:Show()
		local bh = tonumber((card.brand:GetHeight())) or 18
		if not live then
			T.GrowPill(card.back)
			anchor(card.back, "TOPRIGHT", card, "TOPRIGHT", -PAD, -y + 3)
			card.back:Show()
			bh = math.max(bh, (tonumber((card.back:GetHeight())) or 24) - 3)
		else
			card.back:Hide()
		end
		y = y + bh + GAP
	elseif mageConsole then
		card.brand:Hide()
		card.back:Hide()
		card.pic:Hide()
		card.heroName:Hide()
		card.heroLine:Hide()
		card.heroCount:Hide()
	else
		card.brand:Hide()
		card.back:Hide()
		local count = (not isMage and n > 0) and W.Plural(n, "%d Mage delivering", "%d Mages delivering") or nil -- drawn by a T.Para line (wraps; the card grows)
		y = hero(card, isMage and WORDS.mageLine or WORDS.title, count, y, isMage and "mage" or nil)
	end
	card.title:Hide()
	card.reason:Hide()
	y = line(card, card.detailsLabel, silentText, y)
	y = line(card, card.details, silentText and detailsText(nil) or nil, y)
	local shopH = 0
	if screen and type(Eats.ShopDraw) == "function" then
		shopH = Eats.ShopDraw(card, card.shopHolder, card.inner) or 0
	end
	y = place(card, card.shopHolder, shopH, y)
	-- the buyer's gold main buttons on the first look
	if not isMage and not screen then
		local water, food = false, false
		for _, c in ipairs(open) do
			water = water or Eats.CourierOffers(c, "water")
			food = food or Eats.CourierOffers(c, "food")
		end
		y = orderButtons(card, water, food, y)
	else
		card.orderWater:Hide()
		card.orderFood:Hide()
	end
	-- the Mage: Start delivering in gold on the first look, else the console straight away
	if isMage and not mageConsole then
		card.mageBtn:SetLabel(WORDS.start)
		card.mageBtn:SetStyle("primary")
		T.Tip(card.mageBtn, WORDS.start)
		y = place(card, card.mageBtn, tonumber((card.mageBtn:GetHeight())) or 36, y)
	else
		card.mageBtn:Hide()
	end
	local conH = 0
	if mageConsole then
		local con = Eats.Console(card.conHolder, card.inner)
		if con then
			anchor(con, "TOPLEFT", card.conHolder, "TOPLEFT", 0, 0)
			conH = tonumber((con:GetHeight())) or 0
		end
	end
	y = place(card, card.conHolder, conH, y)
	y = line(card, card.noteLine, card.note, y)
	card:SetAlpha(1)
	card:SetHeight(y - GAP + PAD)
	card:Show()
	-- (2.7.7) the player is looking at Wuber Eats now: an offer card still up goes (UI.Eats.Offer)
	local offer = W.modules["UI.Eats.Offer"] and W.Mod("UI.Eats.Offer") or nil
	if card:IsVisible() and type(offer) == "table" and type(offer.Hide) == "function" then Eats.Safe("card-offer", offer.Hide, true) end
end

-- (2.8.0) a ride or a booking on: the card gives way, as the other cards on Ride home do. Its order sheet closes with it
-- (nothing is lost: the order and the Mages stay in Eats; the card comes back, closed, when the ride or booking is over)
local function rideOrBooking()
	local K = W.modules["UI.Kit"] and W.Mod("UI.Kit") or nil
	if type(K) == "table" and type(K.rideActive) == "function" and type(K.rideView) == "function" then
		local okR, on = pcall(function() return K.rideActive(K.rideView()) end)
		if okR and on then return true end
	end
	local B = W.Booking
	if type(B) == "table" and type(B.State) == "function" then
		local okB, bs = pcall(B.State)
		if okB and type(bs) == "table" and bs.active then return true end
	end
	return false
end

local function draw(card)
	if Eats.CardState() == "on" and rideOrBooking() then
		card.isOpen = false
		if card.shop and card.shop.st then
			card.shop.st.mode, card.shop.st.mage = "list", nil
		end
		hideOn(card)
		card:Hide()
		return
	end
	if Eats.CardState() == "on" then
		drawOn(card)
		return
	end
	hideOn(card)
	card:Hide()
end

-- drawn under Eats.Safe; once Eats is off for the session (the error budget spent) Eats.Safe runs nothing, so the card
-- that says so is drawn under W.Safe
local function redraw(card)
	local wasShown, wasH = card:IsShown(), tonumber((card:GetHeight())) or 0
	if Eats.broken then W.Safe("eats card", draw, card) else Eats.Safe("card", draw, card) end
	-- on Ride home: a card that came, went or changed height places the page again (UI.Refresh draws it once more; the
	-- same height the second time, so no loop)
	if card.onHome and (card:IsShown() ~= wasShown or (card:IsShown() and math.abs((tonumber((card:GetHeight())) or 0) - wasH) > 0.5)) then
		local UI = W.UI
		if type(UI) == "table" and type(UI.Refresh) == "function" then W.Safe("eats-card-home", UI.Refresh, true) end
	end
end

-- Eats.HomeCard(holder, width) -> the card for that holder (made once), drawn for the state now; the caller places it
function Eats.HomeCard(holder, width)
	if type(holder) ~= "table" then return nil end
	local card = holder.wuberEatsCard
	if not card then
		card = build(holder, tonumber(width) or 320)
		holder.wuberEatsCard = card
		cards[#cards + 1] = card
	end
	redraw(card)
	return card
end

function Eats.RefreshCard()
	for _, card in ipairs(cards) do redraw(card) end
end

-- open the Mage console on Ride home (called from Settings > Riding > Deliver as a Mage)
function Eats.OpenMage()
	if not (type(Eats.IsMage) == "function" and Eats.IsMage() and Eats.IsOn()) then return false end
	wantMage = true
	for _, card in ipairs(cards) do card.mageOpen = true end
	local ui = W.UI
	if type(ui) == "table" then
		if type(ui.CloseSettings) == "function" then ui.CloseSettings(true) end
		if type(ui.Show) == "function" then ui.Show("home") end
	end
	Eats.RefreshCard()
	return true
end

-- (2.7.7) Eats.OpenOrder(kinds) -> true: the Wuber window on Ride home with the Eats card's order screen open. kinds
-- ({ water = true, food = true }, either or both): the order sheet of the first Mage listed who offers them, one stack of each
-- chosen; nil: the list of Mages. Refused (false) in a fight or with Eats not on. Nothing is sent: the player orders on the sheet.
function Eats.OpenOrder(kinds)
	if not Eats.IsOn() or W.InCombat() then return false end
	local ui = W.UI
	if type(ui) ~= "table" then return false end
	wantOrder = { kinds = type(kinds) == "table" and kinds or false }
	if type(ui.CloseSettings) == "function" then ui.CloseSettings(true) end
	if type(ui.Show) == "function" then ui.Show("home") end
	-- (a card already made and drawn by Show took the wish; any other card gets it now)
	if wantOrder then
		local want = wantOrder
		for _, card in ipairs(cards) do
			buildOn(card)
			applyOrder(card, want.kinds)
		end
		if #cards > 0 then wantOrder = nil end
	end
	Eats.RefreshCard()
	return true
end

-- the card placed on Ride home at (x, y) in content; returns the room it takes (its height and a gap; 0 when there is
-- no card) and the card when it shows
local function slot(content, width, x, y)
	local card = Eats.HomeCard(content, width)
	if not (card and card:IsShown()) then return 0, nil end
	card.onHome = true
	anchor(card, "TOPLEFT", content, "TOPLEFT", x, -y)
	return (tonumber((card:GetHeight())) or 0) + 8, card
end

-- Eats.HomeSlot(content, width, x, y) -> room, card (Ride home's one guarded line; never throws: 0 on any error)
function Eats.HomeSlot(content, width, x, y)
	local ok, room, card = pcall(slot, content, width, tonumber(x) or 0, tonumber(y) or 0)
	if not ok then
		W.Safe("eats-home-slot", error, room)
		return 0, nil
	end
	return room or 0, card
end

W.Listen("EATS", function() Eats.RefreshCard() end)
W.Listen("SETTINGS", function() Eats.RefreshCard() end)
W.Listen("RIDE", function() if Eats.IsOn() then Eats.Safe("card-ride", Eats.RefreshCard) end end) -- (2.8.0) a ride or booking starting or ending
W.On("PLAYER_REGEN_ENABLED", function()
	local any = false
	for _, card in ipairs(cards) do
		if card.note == WORDS.combat then card.note, any = nil, true end
	end
	if any and Eats.IsOn() then Eats.Safe("card-combat", Eats.RefreshCard) end
end)
