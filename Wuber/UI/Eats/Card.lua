-- Module: UI.Eats.Card
-- Purpose: the Wuber Eats card on Ride home (a card, no tab of its own). The buyer's first look: the gnome courier with "Wuber Eats",
--   one line, how many Mages deliver, and Order water / Order food (the kinds a Mage brings), which open the order screen (UI.Eats.Shop) on
--   the best Mage with one stack chosen. A Mage's first look: Start delivering, then the console (UI.Eats.Console) for as long as it is
--   open. The card is there only when there is something to do: a Mage delivering, an order, orders that are not getting through, or a
--   Mage at the keyboard; never while a ride or a booking is on.
-- API: Mod.Data, Mod.Acts, Mod.Mark, Mod.Picture, Mod.Brand, Eats.HomeCard, Eats.HomeSlot, Eats.RefreshCard, Eats.OpenMage, Eats.CARD_WORDS, Eats.OpenOrder, Eats.Mark,
--   Eats.Brand, Eats.Picture, Eats.HomeReveal, Eats.HomeUp, Eats.StillAsking; the block "eats" of the page "home"
-- Internals: WORDS, cards, wantMage, wantOrder, refused, furnish, build, paint, pickMage, applyOrder, asked, draw, redraw, cardPage,
--   ASK, opening, used, endLook, calm, look, askFromHome, slot, reveal, FADE
-- Uses: Eats.Core, Eats.Switch, Eats.Probe
-- Later: UI.Rider.Home (Eats.HomeSlot, or the block), UI.Eats.Shop (Eats.ShopDraw), UI.Eats.Console (Eats.Console), Eats.Order, Eats.Mage,
--   Eats.Items, UI.Eats.Offer (it goes when this card shows), UI.Kit: looked up when used
-- Events: listens Listen EATS, Listen SETTINGS, Listen RIDE; fires (none)
-- Standalone: no
-- Test: tests/v3_eats/data_test.lua
-- Also tested in: tests/v3_eats/card_test.lua, tests/eats/v4_test.lua, tests/eats/order_fold_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
-- What a card remembers, for the order screen, the Lab and tests: isOpen (the buyer opened the order screen), mageOpen (the Mage opened the
-- console), shop (UI.Eats.Shop's own), open(on). Its parts are made when it first shows: most logins never see it.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Card", { "Eats.Core", "Eats.Switch", "Eats.Probe" })
if not Eats.ENABLED then return end
local T, UI = W.Theme, W.UI

local PIC = 48 -- the gnome on the first look: as tall as the words beside it, so that more drivers show under the card

local WORDS = W.LWords(function() return {
	broken = W.L["Wuber Eats is unavailable on this client (it hit an error)"], -- (the console's: a T.Para line)
	title = W.L["A Mage can bring you food and water."], -- (wraps in its T.Column, as a T.Para does)
	mageLine = W.L["Deliver it with Wuber Eats: riders order from you, and you set your own fee."], -- (wraps in its T.Column, as a T.Para does)
	mage = W.L["Deliver as a Mage"], -- (the console's Delivering pill: its T.Tip)
	start = W.L["Start delivering"],
	orderWater = W.L["Order water"],
	orderFood = W.L["Order food"],
	all = W.L["See all"],
	back = W.L["Back"],
	combat = W.L["After combat"], -- (on the pressed button: T.Pill:Say)
	noSpell = W.L["Learn Conjure Water or Conjure Food to deliver."], -- (wraps in its T.Column, as a T.Para does)
} end)
Eats.CARD_WORDS = WORDS

local cards = {} -- every card made (one per holder), redrawn on EATS and SETTINGS
local wantMage = false -- set by Eats.OpenMage() so the console opens even before conjuring or signing up
local wantOrder = nil -- (2.7.7) set by Eats.OpenOrder() for a card drawn after it: { kinds = { water, food } | false }

-- the Mages who have something to bring (Eats.OpenCouriers only looks, whatever tools/marks.lua makes of its name)
local function delivering() return Eats.OpenCouriers() end
-- "Miarosalind \194\183 In your zone \194\183 15s", as a row of the order screen's list says it (UI.Eats.Shop loads after this file)
local function mageLine(c)
	local shop = W.modules["UI.Eats.Shop"] and W.Mod("UI.Eats.Shop")
	return shop and shop.rowLabel and shop.rowLabel(c) or nil
end

-- [data]
-- What the card shows, from the engine and from what the card itself remembers: arg = { card (which one), open (the buyer opened the
-- order screen), mage (the Mage opened the console), dismissed (the ended order that was put away), refused (a button) }.
-- out.view: nil no card at all | "first" the first look | "order" the order screen | "console" the Mage's console
--   picture, line, count         the first look: which picture, and the words beside it (count: the one Mage by name, or how many)
--   all, water, food, start, back     its buttons, as offers
--   trouble, troubleTip          orders are not getting through, and what the login check found
--   note                         a quiet line under everything
--   refused, refusedWords        the button (its name on the card) a click could not use just now, and what it says until it can
local FIELDS = { "refused", "refusedWords", "view", "picture", "line", "count", "all", "water", "food", "start", "back", "trouble", "troubleTip", "note" }
local NOBODY = {}

-- the login check's answers (names of game calls: never translated), for whoever is asked what is wrong
local function probeWords()
	local p = Eats.probe
	if type(p) ~= "table" or type(p.results) ~= "table" then return nil end
	local parts = {}
	for _, r in ipairs(p.results) do parts[#parts + 1] = tostring(r[1]) .. " " .. tostring(r[2]) end
	return parts[1] and table.concat(parts, " \194\183 ") or nil
end

local function isLive(o) return o ~= nil and (o.state == "waiting" or o.state == "accepted") end

-- a ride or a booking on: the card gives way, as the other cards on Ride home do
local function rideOrBooking()
	local K = W.Mod("UI.Kit")
	if K.rideActive(K.rideView()) then return true end
	local bs = type(W.Booking) == "table" and type(W.Booking.State) == "function" and W.Booking.State() or nil
	return type(bs) == "table" and bs.active and true or false
end

-- a Mage gets the Mage's side once signed up, with conjured food or water in the bags, with a Conjure spell, or sent here by Settings
local function mageSide(arg)
	if not Eats.IsMage() then return false end
	return Eats.SignedUp() or not Eats.Stock().byHand or arg.mage or (tonumber((Eats.CanMake("water"))) or 0) > 0
		or (tonumber((Eats.CanMake("food"))) or 0) > 0
end

function Mod.Data(arg, out)
	arg, out = arg or NOBODY, out or {}
	for _, k in ipairs(FIELDS) do out[k] = nil end
	if Eats.CardState() ~= "on" or rideOrBooking() then return out end
	local mages, order, mage = delivering(), Eats.MyOrder(), mageSide(arg)
	local live = isLive(order)
	local ordered = live or order ~= nil and order.id ~= arg.dismissed
	out.trouble = Eats.SilentText()
	if #mages == 0 and not ordered and not out.trouble and not mage then return out end -- (nothing to do: no card)
	local card = arg.card or 1
	if arg.refused then out.refused, out.refusedWords = arg.refused, WORDS.combat end
	if out.trouble then out.troubleTip = probeWords() end
	if mage then
		if arg.mage or Eats.Delivering() then
			out.view = "console"
			return out
		end
		local can = Eats.CanDeliver()
		out.view, out.picture, out.line = "first", "mage", WORDS.mageLine
		out.start = { label = WORDS.start, act = "start", arg = { card = card }, off = not can and WORDS.noSpell or nil }
		out.note = not can and WORDS.noSpell or nil
		return out
	end
	if arg.open or ordered then
		out.view = "order"
		-- (an order on its way has nothing to go back to)
		if not live then out.back = { label = WORDS.back, act = "back", arg = { card = card } } end
		return out
	end
	local water, food = false, false
	for _, c in ipairs(mages) do
		water = water or Eats.CourierOffers(c, "water")
		food = food or Eats.CourierOffers(c, "food")
	end
	out.view, out.line = "first", WORDS.title
	-- (the one Mage there is by name; several: how many, and the way to all their names)
	out.count = #mages == 1 and mageLine(mages[1]) or #mages > 0 and W.Plural(#mages, "%d Mage delivering", "%d Mages delivering") or nil -- (it wraps)
	out.all = #mages > 1 and { label = WORDS.all, act = "all", arg = { card = card } } or nil
	out.water = water and { label = WORDS.orderWater, act = "order", arg = { card = card, water = true } } or nil
	out.food = food and { label = WORDS.orderFood, act = "order", arg = { card = card, food = true } } or nil
	return out
end
-- [acts]
-- What a click on a card's button does: its card is redrawn after it, and an error counts for Wuber Eats' own switch-off (Eats.Safe).
-- In a fight nothing is done, and the button says so until it is over.
local function act(tag, button, fn)
	return function(arg)
		local card = cards[arg.card]
		if W.InCombat() then
			card.refused = button(arg)
			Eats.RefreshCard()
			return false, "combat"
		end
		local ran, ok, why = Eats.Safe(tag, fn, card, arg)
		Eats.RefreshCard()
		if not ran then return false, "error" end
		return ok ~= false, why
	end
end
Mod.Acts = {
	-- every Mage by name
	all = act("card-all", function() return "seeAll" end, function(card) card.wantOrder = { kinds = false } end),
	-- the order screen: the Mage's own page, or the list of names when there are several
	order = act("card-order", function(arg) return arg.water and "orderWater" or "orderFood" end, function(card, arg)
		card.wantOrder = { kinds = { water = arg.water, food = arg.food } }
	end),
	-- back to the first look; an order that ended is put away
	back = act("card-back", function() return "back" end, function(card)
		card.isOpen = card.shop ~= nil and card.shop.goBack() == true
	end),
	-- a Mage opens for orders (and signs up the first time)
	start = act("card-mage", function() return "mageBtn" end, function(card)
		if not Eats.Delivering() then
			if not Eats.CanDeliver() then return false, "spell" end
			if not (Eats.SignedUp() or Eats.SignUp()) then return false, "signup" end
			if not Eats.SetDelivering(true) then return false, "refused" end
		end
		card.mageOpen = true
	end),
}

-- [draw]
-- The Wuber Eats mark: the gnome courier's head, drawn flat up to 24 px (Media/eats_head_flat, readable that small), painted in a gold ring
-- above (Media/eats_head). size: its width and height.
local function mark(parent, size)
	size = tonumber(size) or 18
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.face = f:CreateTexture(nil, "ARTWORK", nil, 2)
	f.face:SetTexture(T.MEDIA .. (size <= 24 and "eats_head_flat" or "eats_head"))
	f.face:SetAllPoints(f)
	return f
end

-- Eats.Picture(parent, size, kind) -> t: the gnome courier with the flask and the bread (Media/eats_gnome, rounded corners), or
-- another picture of the courier: kind "hungry", "thirsty", "here", "magetip", "mage" (Media/eats_pic_<kind>); t:SetKind(kind) changes it.
local PICS = { hungry = true, thirsty = true, here = true, magetip = true, mage = true }
local function picture(parent, size, kind)
	size = tonumber(size) or 64
	local t = parent:CreateTexture(nil, "ARTWORK", nil, 1)
	t.SetKind = function(self, k)
		self:SetTexture(T.MEDIA .. (PICS[k] and ("eats_pic_" .. k) or "eats_gnome"))
	end
	t:SetKind(kind)
	t:SetSize(size, size)
	return t
end

-- "Wuber Eats", the name players learn: never translated, "Eats" in the gold of a fare, which each theme and look keeps readable
local function nameIt(fs)
	local function paint() fs:SetText("Wuber " .. T.Code("fare") .. "Eats|r") end
	paint()
	T.OnTheme(fs, paint)
end

-- Eats.Brand(parent, h) -> row (.mark, .text), h (18) high and as wide as its words: the line at the top of every Eats card
local function brand(parent, h)
	h = tonumber(h) or 18
	local row = CreateFrame("Frame", nil, parent)
	row.mark = mark(row, h)
	row.mark:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.text = T.Text(row, "caption", "white", "LEFT", "bold")
	row.text:SetPoint("LEFT", row.mark, "RIGHT", 6, 0)
	if type(row.text.SetWordWrap) == "function" then row.text:SetWordWrap(false) end -- (the name stays on one line)
	nameIt(row.text)
	row:SetSize(h + 6 + math.ceil(tonumber((row.text:GetStringWidth())) or 64) + 2, h)
	return row
end

-- the card itself, empty: made with Ride home. Its parts are made when it first has something to show.
local function build(holder, width)
	local card = T.Card(holder, width, 60, { kind = "raised" })
	card.width, card.inner = width, width - 2 * T.Look("pad.card")
	card:Hide()
	return card
end

local function furnish(card)
	if card.column then return end
	local c = T.Column(card, { pad = "pad.card", gap = "gap.big" })
	card.column = c
	-- the order screen's head: the name, and the way back
	card.brand = brand(c.body, 18)
	card.back = T.Pill(c.body, WORDS.back, "dark", 64, 24)
	c:Row({ card.brand, card.back }, { fill = card.brand })
	-- the first look: the gnome, and three lines beside him
	card.picBox = CreateFrame("Frame", nil, c.body)
	card.picBox:SetSize(PIC, PIC)
	card.pic = picture(card.picBox, PIC)
	card.pic:SetPoint("CENTER", card.picBox, "CENTER", 0, 0)
	card.hero = T.Column(c.body, { gap = "gap.small" })
	card.heroName = card.hero:Add(T.Text(card.hero.body, "body", "white", "LEFT", "bold"))
	nameIt(card.heroName)
	card.heroLine = card.hero:Add(T.Text(card.hero.body, "sub", "quiet", "LEFT", "regular"))
	card.heroCount = T.Text(card.hero.body, "caption", "white", "LEFT", "medium")
	card.seeAll = T.Pill(card.hero.body, WORDS.all, "ghost", 20, 20)
	card.seeAll.label:ClearAllPoints() -- (a link: as wide as its words, which end where the buttons under it end)
	card.seeAll.label:SetPoint("LEFT", card.seeAll, "LEFT", 0, 0)
	card.seeAll.label:SetPoint("RIGHT", card.seeAll, "RIGHT", 0, 0)
	card.hero:Row({ card.heroCount, card.seeAll }, { fill = card.heroCount })
	c:Row({ card.picBox, card.hero }, { fill = card.hero, gap = "gap.big" })
	-- orders are not getting through: said in one line, what the login check found in its tooltip
	card.trouble = c:Add(T.Text(c.body, "sub", "warn", "LEFT", "medium"))
	card.troubleTip = T.TipArea(c.body, function() return card.trouble:GetText() end, function() return card.troubleWords end, card.trouble)
	-- the one thing to do: gold
	card.orderWater = T.Pill(c.body, WORDS.orderWater, "primary", 100, 36)
	card.orderFood = T.Pill(c.body, WORDS.orderFood, "primary", 100, 36)
	c:Grid({ card.orderWater, card.orderFood }, { cols = 2 })
	card.mageBtn = c:Add(T.Pill(c.body, WORDS.start, "primary", 100, 36))
	card.noteLine = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"), { gap = "gap.usual" })
	-- what the order screen and the console are drawn in
	for _, k in ipairs({ "shopHolder", "conHolder" }) do
		card[k] = CreateFrame("Frame", nil, c.body)
		card[k]:SetSize(card.inner, 1)
		c:Add(card[k], { gap = "gap.small" }) -- (close under its head: Order must stay in Ride home's view)
	end
end

local OFFERS = { seeAll = "all", orderWater = "water", orderFood = "food", mageBtn = "start", back = "back" }
local LINES = { heroLine = "line", heroCount = "count", trouble = "trouble", noteLine = "note" }
-- the card as d says. shopH, conH: how tall the order screen and the console were drawn in it
local function paint(card, d, shopH, conH)
	local first = d.view == "first"
	if first then card.pic:SetKind(d.picture) end
	card.picBox:SetShown(first)
	card.hero:SetShown(first)
	card.brand:SetShown(d.view == "order")
	for part, field in pairs(LINES) do
		card[part]:SetText(d[field] or "")
		card[part]:SetShown(d[field] ~= nil)
	end
	card.troubleWords = d.troubleTip
	card.troubleTip:SetShown(d.trouble ~= nil)
	for part, field in pairs(OFFERS) do card[part]:Offer(d[field], Mod) end
	if d.refused then card[d.refused]:Say(d.refusedWords, "fight") end
	for holder, h in pairs({ [card.shopHolder] = shopH, [card.conHolder] = conH }) do
		if h > 0 then holder:SetHeight(h) end
		holder:SetShown(h > 0)
	end
	card:SetAlpha(1)
	card:Fit(card.width)
	card:Show()
end
-- [end]

Eats.Mark, Eats.Picture, Eats.Brand = mark, picture, brand
Mod.Mark, Mod.Picture, Mod.Brand = mark, picture, brand -- (for the drawing of the other Eats screens)

-- (2.7.7) true while an Eats home card is on screen (the player is already looking at Wuber Eats: no offer card on top)
function Eats.HomeUp()
	for _, card in ipairs(cards) do
		if card.IsVisible and card:IsVisible() then return true end
	end
	return false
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

-- (2.7.7) the order screen open on this card, one stack of each of the kinds chosen: the page of the one Mage there is, or (3.0.0) the
-- list of every Mage's name to choose from; without kinds always the list
local function applyOrder(card, kinds)
	card.isOpen = true
	if not card.shop and type(Eats.ShopDraw) == "function" then Eats.ShopDraw(card, card.shopHolder, card.inner) end
	local st = card.shop and card.shop.st
	if not st then return end
	st.note, st.more, st.changing, card.shop.names = nil, false, nil, nil -- (names: the list is sorted anew)
	st.reveal, st.fromList = true, nil -- (2.8.0) Ride home's list brings the order screen's Order button into view once (Eats.HomeReveal)
	local c = type(kinds) == "table" and pickMage(kinds) or nil
	if c and #delivering() > 1 then
		st.mode, st.mage, st.waterId, st.foodId, st.reveal, st.changing = "list", nil, nil, nil, nil, true
		st.water, st.food = kinds.water and 1 or 0, kinds.food and 1 or 0
	elseif c then
		st.mode, st.mage, st.waterId, st.foodId = "sheet", c.key, nil, nil
		st.water = (kinds.water and Eats.CourierOffers(c, "water")) and 1 or 0
		st.food = (kinds.food and Eats.CourierOffers(c, "food")) and 1 or 0
	else
		st.mode, st.mage = "list", nil
	end
end

-- what a card remembers, as Mod.Data asks for it
local function asked(card)
	local a, st = card.asks, card.shop and card.shop.st
	a.card, a.open, a.mage, a.refused, a.dismissed = card.nth, card.isOpen, card.mageOpen, card.refused, st and st.dismissed
	return a
end

-- the card for the state now
local function draw(card)
	local d = Mod.Data(asked(card), card.data)
	card.data = d
	if d.view and card.block and not card:IsShown() then -- (its page took it off, or it has just got something to show: the page decides)
		if UI.IsShown() then UI.Refresh(true) end
		return
	end
	if d.view and (card.wantOrder or wantOrder) then
		furnish(card)
		local want = card.wantOrder or wantOrder
		card.wantOrder, wantOrder = nil, nil
		applyOrder(card, want.kinds)
		Mod.Data(asked(card), d)
	end
	card.refused = nil
	if not d.view then
		card.isOpen, card.wantOrder = false, nil
		if card.shop then card.shop.st.mode, card.shop.st.mage = "list", nil end
		card:Hide()
		return
	end
	furnish(card)
	local shopH, conH = 0, 0
	if d.view == "order" then
		shopH = Eats.ShopDraw(card, card.shopHolder, card.inner) or 0
	elseif d.view == "console" then
		card.mageOpen = true -- (it stays when the Mage stops delivering)
		local con = Eats.Console(card.conHolder, card.inner)
		if con then
			con:ClearAllPoints()
			con:SetPoint("TOPLEFT", card.conHolder, "TOPLEFT", 0, 0)
			conH = con:GetHeight()
		end
	end
	paint(card, d, shopH, conH)
	-- (the player looks at Wuber Eats now: an offer still up goes)
	if card:IsVisible() then Eats.Safe("card-offer", W.Mod("UI.Eats.Offer").Hide, true) end
end

-- drawn under Eats.Safe; once Eats is off for the session (the error budget spent) Eats.Safe runs nothing, so the card
-- that says so is drawn under W.Safe
local function redraw(card)
	local wasShown, wasH = card:IsShown(), tonumber((card:GetHeight())) or 0
	if Eats.broken then W.Safe("eats card", draw, card) else Eats.Safe("card", draw, card) end
	-- on Ride home: a card that came, went or changed height places the page again (UI.Refresh draws it once more; the
	-- same height the second time, so no loop)
	if card.onHome and (card:IsShown() ~= wasShown or (card:IsShown() and math.abs((tonumber((card:GetHeight())) or 0) - wasH) > 0.5)) then
		if type(UI) == "table" and type(UI.Refresh) == "function" then W.Safe("eats-card-home", UI.Refresh, true) end
	end
end

local function made(holder, width)
	local card = build(holder, width)
	card.nth, card.asks, card.mageOpen = #cards + 1, {}, wantMage or nil
	cards[card.nth] = card
	card.open = function(on) -- (tests) the order screen, open or shut
		card.isOpen = on and true or false
		Eats.RefreshCard()
	end
	return card
end

-- Eats.HomeCard(holder, width) -> the card for that holder (made once), drawn for the state now; the caller places it
function Eats.HomeCard(holder, width)
	if type(holder) ~= "table" then return nil end
	local card = holder.wuberEatsCard
	if not card then
		card = made(holder, tonumber(width) or 320)
		holder.wuberEatsCard = card
	end
	redraw(card)
	return card
end

function Eats.RefreshCard()
	for _, card in ipairs(cards) do redraw(card) end
end

-- (2.8.2) Simple mode, where every player starts: Ride home opens on the "Where to?" tiles, and the cards (this one too)
-- are on the page behind "See all drivers". Whoever asks for Wuber Eats (the mark beside the minimap button, Order on a
-- food or water card, Settings' Show, the Mage tip's Set it up) and whoever has an order to answer or one just accepted
-- gets that page, exactly as "See all drivers" gives it; its Back leads to the tiles as before. Before this the window
-- opened on the tiles with no Eats card: a buyer found no Order, a Mage no Start delivering and no Accept.
-- Returns true when the page was turned (the caller draws Ride home again). Nothing changes in Advanced.
local function cardPage()
	local ui = W.Mod("UI.Kit").ui
	if ui.homeList == true then return false end
	ui.homeList = true
	return true
end

-- open the Mage console on Ride home (called from Settings > Riding > Deliver as a Mage)
function Eats.OpenMage()
	if not (type(Eats.IsMage) == "function" and Eats.IsMage() and Eats.IsOn()) then return false end
	wantMage = true
	for _, card in ipairs(cards) do card.mageOpen = true end
	local ui = UI
	local turned = cardPage()
	if type(ui) == "table" then
		if type(ui.CloseSettings) == "function" then ui.CloseSettings(true) end
		if type(ui.Show) == "function" then ui.Show("home") end
		if turned and type(ui.Refresh) == "function" then W.Safe("eats-card-page", ui.Refresh, true) end
	end
	Eats.RefreshCard()
	return true
end

local pressedAsk -- (below, with Ride home's own ask)
-- (2.7.7) Eats.OpenOrder(kinds) -> true: the Wuber window on Ride home with the Eats card's order screen open. kinds
-- ({ water = true, food = true }, either or both): one stack of each chosen, on the order sheet of the one Mage there is or (several)
-- in the list of their names; nil: the list of Mages. Refused (false) in a fight or with Eats not on. Nothing is sent: the player orders on the sheet.
function Eats.OpenOrder(kinds)
	if not Eats.IsOn() or W.InCombat() then return false end
	local ui = UI
	if type(ui) ~= "table" then return false end
	wantOrder = { kinds = type(kinds) == "table" and kinds or false }
	-- (2.8.3) one "any Mages?" on the channel (once a minute at most): Mages answer with their beacon at once
	-- (3.0.0) at once: the player asked for Wuber Eats. Never during a ride or a booking (the card is not there then)
	if type(Eats.AskMages) == "function" and not rideOrBooking() then Eats.Safe("eats-ask", pressedAsk) end
	local turned = cardPage()
	if type(ui.CloseSettings) == "function" then ui.CloseSettings(true) end
	if type(ui.Show) == "function" then ui.Show("home") end
	if turned and type(ui.Refresh) == "function" then W.Safe("eats-card-page", ui.Refresh, true) end
	-- (a card already made and drawn by Show took the wish; any other card gets it now)
	if wantOrder and #cards > 0 then
		for _, card in ipairs(cards) do card.wantOrder = wantOrder end
		wantOrder = nil
	end
	Eats.RefreshCard()
	return true
end

-- (2.8.3) whether one of the copy sheets (the bug report, /wuber improve, /wuber netreport, Send feedback) covers the window:
-- those open the window themselves, and that is not the player opening Wuber Eats
local SHEETS = { "Shown", "ImproveShown", "NetReportShown", "FeedbackShown" }
local function sheetUp()
	local Bug = W.UI and W.UI.Bug
	if type(Bug) ~= "table" then return false end
	for _, k in ipairs(SHEETS) do
		if type(Bug[k]) == "function" then
			local ok, on = pcall(Bug[k])
			if ok and on == true then return true end
		end
	end
	return false
end

-- (3.0.0) "Any Mages?" from Ride home, once per opening of the window (UI.Opens; a beacon draws the page again and is no opening). Nearly
-- every opening finds it needless, so it waits ASK.from to ASK.to seconds, and then goes only when no Mage is listed, nobody else has asked
-- meanwhile (every Mage answers on the channel, for all to hear), no ride or booking is on, no copy sheet (the bug report and its like
-- open the window themselves) covers the window, and it takes nobody's turn: see calm. Whoever presses something of Wuber Eats does not
-- wait (Eats.OpenOrder).
local ASK = {
	from = 3, to = 10, -- s after the page is first drawn
	calm = 3,          -- s without a message of ours before it: four may go at once and one a second comes back, so whatever the
	                   -- player sends right after it (a ride above all) still goes at once
	places = 3,        -- of the six messages a minute the channel takes from one player, so many at most may be gone
	tries = 30,        -- s after the page is first drawn: no calm moment until then, and it goes as soon as the channel has room
	most = 60,         -- s: no room on the channel until then either, no ask
	answer = 5,        -- s the Mages' answers take
}
-- this opening: n (UI.Opens), at, ask (Eats.AskMages when the page was drawn: a stand-in of the Lab or a test is not outlived), looking (a
-- Mage's answer may still come), asked (by us or by somebody else), over; sent: all our messages at the last look
local opening = {}
local function clock() return W.Num(GetTime()) or 0 end

-- the channel takes a message now (a player who updated and only typed /reload has no Net/Channels.lua until the next start of the game)
local function roomNow()
	local room = W.Mod("Net.Channels").room
	return room == nil or room() == true
end

-- how many messages of ours the channel took in the last minute, as far as looks here can tell; first: a look at a new opening
local looks = {} -- { { at, all until then }, ... }, the first of them a minute old
local function used(first)
	local t, sent = clock(), W.ChannelStatus and W.ChannelStatus().sent or 0
	if first and looks[1] and t - looks[#looks][1] >= 60 then looks = {} end
	looks[#looks + 1] = { t, sent }
	while looks[2] and t - looks[2][1] >= 60 do table.remove(looks, 1) end
	return sent - looks[1][2]
end

-- no answer comes any more: whoever says so on the page (Eats.StillAsking) is drawn again
local function endLook(o)
	if o.over then return end
	local was = o.looking
	o.over, o.looking = true, false
	if was and o == opening and UI.IsShown() then W.Safe("eats-asked", UI.Refresh, true) end
end
local function answers(o)
	if o.asked or o.over then return end
	o.asked = true
	W.After(ASK.answer, function() endLook(o) end)
end

-- no message of ours waits or has just gone, and the channel has room for the ask, a bounty and a question more
local function calm(o)
	local sent, was = W.net.sent, o.sent
	o.sent = sent
	if sent ~= was or W.QueueLength() > 0 or not W.OnNetwork() then return false end
	return roomNow() and used() <= ASK.places
end

local function look(o)
	if o ~= opening or o.over or o.asked then return end
	if not UI.IsShown() or UI.Closing() or UI.Opens() ~= o.n or Eats.AskMages ~= o.ask then return endLook(o) end
	if rideOrBooking() or Eats.OpenCourierCount() > 0 or W.Mod("Eats.Mage").askWhy() then return endLook(o) end
	if sheetUp() then
		o.at = clock() -- (the time for it begins when the sheet goes)
	else
		local waited = clock() - o.at
		if calm(o) or waited >= ASK.tries and W.OnNetwork() and roomNow() then
			o.ask()
			return answers(o)
		end
		if waited >= (W.OnNetwork() and ASK.most or ASK.tries) then return endLook(o) end
	end
	W.After(ASK.calm, function() Eats.Safe("eats-ask", look, o) end)
end

-- the player's own press has asked, or Eats.AskMages goes on trying while the channel is still being joined
local function follow(o)
	if o ~= opening or o.over or o.asked then return end
	local why = W.Mod("Eats.Mage").askWhy()
	if why == "minute" then return answers(o) end -- (it went)
	if why or clock() - o.at >= Eats.EATS.ASK_TRY then return endLook(o) end
	W.After(1, function() Eats.Safe("eats-ask", follow, o) end)
end

local pressedAt -- the player's press, for a window that opens after it
local function askFromHome()
	local n = UI.Opens()
	if opening.n == n or UI.Closing() or type(Eats.AskMages) ~= "function" then return end -- (a window on its way out is shut)
	local why, at = W.Mod("Eats.Mage").askWhy(), clock()
	local o = { n = n, at = at, ask = Eats.AskMages, looking = false }
	opening = o
	used(true)
	if pressedAt and at - pressedAt < 1 then
		pressedAt, o.looking = nil, true
		return follow(o)
	end
	if why and why ~= "minute" then
		o.over = true
		return
	end
	o.looking = why == nil and not rideOrBooking() and Eats.OpenCourierCount() == 0
	local wait = ASK.from + math.random() * (ASK.to - ASK.from)
	W.After(wait - ASK.calm, function() o.sent = W.net.sent end)
	W.After(wait, function() Eats.Safe("eats-ask", look, o) end)
end

-- the player pressed something of Wuber Eats
pressedAsk = function()
	if W.Mod("Eats.Mage").askWhy() then return end
	Eats.AskMages()
	pressedAt, opening = clock(), {}
	if UI.IsShown() then askFromHome() end -- (else it begins when the window is drawn, in a moment)
end

-- somebody else asked: the Mages answer them, and this player hears it
Eats.On("ask", function(a, sender)
	if a.faction == W.Faction() and sender and sender.key ~= W.Key(W.Me()) then answers(opening) end
end)

-- Eats.StillAsking() -> true while a Mage's answer may still come after the window opened: it is too early to say that none delivers.
-- It always ends, answered or not, asked or not, and Ride home is drawn again when it does.
function Eats.StillAsking()
	if Eats.CardState() ~= "on" or Eats.OpenCourierCount() > 0 or rideOrBooking() then return false end
	if UI.IsShown() then askFromHome() end -- (Ride home may ask before it draws the block "eats", which begins it too)
	return opening.n == UI.Opens() and opening.looking == true
end

-- the card placed on Ride home at (x, y) in content; returns the room it takes (its height and a gap; 0 when there is
-- no card) and the card when it shows
local function slot(content, width, x, y)
	local card = Eats.HomeCard(content, width)
	-- (2.8.2) Ride home's card from its first placing on, shown or not. A card with nothing to show when the page was drawn
	-- (no Mage heard yet: the usual case, a rider hears the Mages only once the window is open) shows on the first beacon,
	-- and redraw then asks Ride home to place it. Before, onHome was set only once the card showed, so that card was shown
	-- without a place on the page (not drawn at all) until something else drew Ride home again.
	if card then card.onHome = true end
	if card and UI.IsShown() then askFromHome() end
	if not (card and card:IsShown()) then return 0, nil end
	card.homeY = y
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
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

-- (2.8.0 release fix) Eats.HomeReveal(viewH, scroll) -> the scroll Ride home's list takes so the order screen just opened
-- shows its gold Order button whole (and the card's top, Wuber Eats with Back and the Mage's name and fee, when both fit in
-- viewH), or nil: nothing to bring into view. Once per opening (st.reveal, set when the order screen opens; it holds for
-- the second after the first layout that uses it): a player who scrolls away afterwards is never pulled back. Ride home calls it while it lays the list out (viewH: the list's height,
-- scroll: the scroll it keeps); never throws. Before it the order screen could open with Order below the list's edge at the
-- window's normal size, and the player saw no way to send the order.
local FADE = 24 -- the list fades this much at an edge with more beyond it (T.EdgeFade): Order stands clear of it
-- where the order screen's Order button stands in the card, and every line and control of it, from the card's top; nil without one
local function orderSpan(card)
	local sh, at = card.shop, card:GetTop()
	if not (at and sh and card.shopHolder and card.shopHolder:IsShown() and tonumber(sh.orderTop) and tonumber(sh.orderBottom)) then return nil end
	local y, head, foot = card.shopHolder:GetTop(), card.back:IsShown() and card.back:GetTop() or card.brand:GetTop(), card.brand:GetBottom()
	if not (y and head and foot) then return nil end
	y = at - y
	local parts = { { at - head, at - foot + 3 } }
	for _, m in ipairs(sh.marks or {}) do parts[#parts + 1] = { y + m[1], y + m[2] } end
	return y + sh.orderTop, y + sh.orderBottom, parts
end
local function reveal(viewH, scroll)
	viewH, scroll = tonumber(viewH) or 0, tonumber(scroll) or 0
	if viewH <= 0 then return nil end
	for _, card in ipairs(cards) do
		local st = card.shop and card.shop.st
		local nowT = type(GetTime) == "function" and (tonumber(GetTime()) or 0) or 0
		if st and type(st.reveal) == "number" and nowT > st.reveal then st.reveal = nil end -- (its second is over)
		local top, bottom, parts = orderSpan(card)
		if st and st.reveal and top and card.onHome and card:IsShown() and card.homeY then
			-- (it holds for one second from the first layout that uses it: the page can lay itself out again at once, the
			-- window folding or a card above changing; after that the list is the player's)
			if st.reveal == true then st.reveal = nowT + 1 end
			local y0, h = card.homeY, tonumber((card:GetHeight())) or 0
			local oT, oB = y0 + top, y0 + bottom
			if scroll <= y0 + 0.5 and oT >= scroll + (scroll > 0 and FADE or 0) - 0.5 and oB <= scroll + viewH - FADE + 0.5 then
				return math.max(0, math.floor(scroll + 0.5))
			end
			for _, p in ipairs(parts) do p[1], p[2] = y0 + p[1], y0 + p[2] end
			-- an edge at y cuts a line or a control in two (the card's own; above and under the card is the gap between cards)
			local function cuts(y)
				for _, p in ipairs(parts) do
					if y > p[1] + 0.5 and y < p[2] - 0.5 then return 1 end
				end
				return 0
			end
			-- the list's top at t: Order whole and clear of the fades, scored by lines cut at the two edges, then by how far it moves
			local topFits = (oB - y0) <= viewH - FADE + 0.5
			local best, bestScore
			local function try(t)
				t = math.max(0, math.floor(t + 0.5))
				local b = t + viewH
				if oT < t + (t > 0 and FADE or 0) - 0.5 or oB > b - FADE + 0.5 then return end
				-- an edge past the card (above it but under the list's top, or under the gap after it) may cut the list's other rows
				local away = ((t > 0 and t < y0 - 4) and 2 or 0) + ((b > y0 + h + 8) and 1 or 0)
				local hideTop = (topFits and t > y0 + 0.5) and 2 or 0
				local score = (hideTop + cuts(t) + cuts(b) + away) * 100000 + math.abs(t - scroll)
				if not bestScore or score < bestScore then best, bestScore = t, score end
			end
			try(scroll)
			try(y0)
			try(y0 - 4)
			for _, p in ipairs(parts) do
				try(p[1] - 2) try(p[2] + 2)
				try(p[1] - 2 - viewH) try(p[2] + 2 - viewH)
			end
			if not best then best = oB + FADE + 4 - viewH end -- (a list too short for Order and both fades: Order at the foot)
			return math.max(0, math.floor(best + 0.5))
		end
	end
	return nil
end
function Eats.HomeReveal(viewH, scroll)
	local ok, want = pcall(reveal, viewH, scroll)
	return ok and want or nil
end

W.Listen("EATS", function(what)
	-- (2.8.2) an order for this Mage to answer, or the buyer's order just accepted: Ride home is on the card's page
	if (what == "offer" or what == "accepted") and Eats.IsOn() and not Eats.HomeUp() and cardPage() then
		if type(UI) == "table" and type(UI.Refresh) == "function" then W.Safe("eats-card-page", UI.Refresh, true) end
	end
	Eats.RefreshCard()
end)
W.Listen("SETTINGS", function() Eats.RefreshCard() end)
W.Listen("RIDE", function() if Eats.IsOn() then Eats.Safe("card-ride", Eats.RefreshCard) end end) -- (2.8.0) a ride or booking starting or ending

-- The block "eats" of Ride home (UI.Block): the same card, in the page's own column. The page says when it is drawn and where it stands.
if UI and UI.Block then
	local block -- its card
	UI.Block("home", "eats", {
		Data = function()
			if UI.IsShown() then askFromHome() end
			local d = Mod.Data(block and asked(block))
			if d.view then return d end
			if block then draw(block) end -- (it forgets the open order screen)
			return nil
		end,
		Build = function(parent)
			local K = W.Mod("UI.Kit")
			block = made(parent, K.WIN_W - 2 * T.Look("pad.page"))
			block.onHome, block.block = true, true
			return block
		end,
		Paint = function(card)
			draw(card)
			local st = card.shop and card.shop.st
			if not (st and st.reveal == true) then return end
			st.reveal = nil
			W.After(0, function() -- (once the page has given the card its place)
				if card.wuberIn and card:IsVisible() and card.shop.order:IsVisible() then card.wuberIn:Reveal(card.shop.order) end
			end)
		end,
	})
end
