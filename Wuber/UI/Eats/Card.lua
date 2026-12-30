-- Module: UI.Eats.Card
-- Purpose: (3.0.0) The Eats tab, and the one row of Wuber Eats on Ride home. The tab is one page (UI.Page): ordering (UI.Eats.Shop), or a
--   Mage's console (UI.Eats.Console), with their buttons pinned at its foot. During a ride or a booking nothing new is ordered there. On Ride
--   home a row says how an order stands, or that this Mage delivers, and opens the tab; else nothing of Eats is there (the ride's own pages
--   have the live line too: the block "eatslive", UI.Eats.Handover). A card in a frame of its own (Eats.HomeCard) has a first look as well:
--   the courier, how many Mages deliver, Order water / Order food, or a Mage's Start delivering.
-- API: Mod.Data, Mod.Acts, Mod.Mark, Mod.Picture, Mod.Courier, Mod.Brand, Mod.Open, Mod.Page, Eats.HomeCard, Eats.RefreshCard, Eats.OpenMage, Eats.CARD_WORDS, Eats.OpenOrder, Eats.Mark,
--   Eats.Brand, Eats.Picture, Eats.HomeUp, Eats.StillAsking; the tab "Eats"; the block "eats" of the page "home"
-- Internals: WORDS, cards, wantMage, wantOrder, refused, furnish, build, paint, pickMage, applyOrder, asked, draw, redraw, tabBody,
--   pageOf, drawPage, STEPS, STAGE, standIn, openFor, ASK, opening, used, endLook, calm, look, askByItself
-- Uses: Eats.Core, Eats.Switch, Eats.Probe
-- Later: UI.Eats.Shop (Eats.ShopDraw), UI.Eats.Console (Eats.Console), Eats.Order, Eats.Mage,
--   Eats.Items, UI.Kit: looked up when used
-- Events: listens Listen EATS, Listen SETTINGS, Listen RIDE; fires (none)
-- Standalone: no
-- Test: tests/v3_eats/data_test.lua
-- Also tested in: tests/v3_eats/card_test.lua, tests/eats/v4_test.lua, tests/eats/order_fold_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
-- What a card remembers, for the order screen and tests: isOpen (the buyer opened the order screen), mageOpen (the Mage opened the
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
	mageShort = W.L["Riders order from you, and you set your own fee."], -- (with no spell to conjure there is no "it" yet)
	mage = W.L["Deliver as a Mage"], -- (the console's Delivering pill: its T.Tip)
	start = W.L["Start delivering"],
	orderWater = W.L["Order water"],
	orderFood = W.L["Order food"],
	all = W.L["See all"],
	back = W.L["Back"],
	combat = W.L["After combat"], -- (on the pressed button: T.Pill:Say)
	silent = W.L["Your orders aren't getting through. Try again soon."], -- (UI.Eats.Shop says the same when an order did not go out; it wraps in its T.Column)
	noSpell = W.L["Learn Conjure Water or Conjure Food to deliver."], -- (wraps in its T.Column, as a T.Para does)
	ride = W.L["Not during a ride"], -- (the tab's only line then: it wraps in its T.Column)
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
-- order screen), mage (the Mage opened the console), dismissed (the ended order that was put away), refused (a button), home (the row on Ride
-- home: only what is under way), page (the Eats tab: always something, while Wuber Eats is on) }.
-- out.view: nil no card at all | "first" the first look | "order" the order screen | "console" the Mage's console | "row" one row to the page |
--   "wait" the tab during a ride: nothing is ordered now, and line says so
--   live                         that row, as an offer: its words, foot (the line under them), and the act that opens the page
--   ride                         a ride or a booking is on
--   picture, line, count         the first look: which picture, and the words beside it (count: the one Mage by name, or how many)
--   all, water, food, start, back     its buttons, as offers
--   trouble, troubleTip          orders are not getting through, and what the login check found
--   note                         a quiet line under everything
--   refused, refusedWords        the button (its name on the card) a click could not use just now, and what it says until it can
local FIELDS = { "live", "ride", "refused", "refusedWords", "view", "picture", "line", "count", "all", "water", "food", "start", "back", "trouble", "troubleTip", "note" }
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

-- an order this Mage has to answer or to bring
local function toBring()
	for _, o in ipairs(Eats.Offers()) do if isLive(o) then return true end end
	return false
end

-- the row on Ride home. How the order stands; a Mage without one: delivering, or why not just now
local function rowOffer(card, ended)
	local way = { act = "open", arg = { card = card } }
	local live = W.Mod("UI.Eats.Handover").Live(ended)
	if live then
		way.label, way.foot = live.text, live.sub
		return way
	end
	local words, why = Eats.CONSOLE_WORDS, Eats.PauseReason()
	way.label, way.foot = "Wuber Eats", why == "instance" and words.inside or why and words.paused or words.on
	return way
end

function Mod.Data(arg, out)
	arg, out = arg or NOBODY, out or {}
	for _, k in ipairs(FIELDS) do out[k] = nil end
	if Eats.CardState() ~= "on" then return out end
	local order, ride = Eats.MyOrder(), rideOrBooking()
	local live, bring = isLive(order), toBring()
	local ordered = live or order ~= nil and order.id ~= arg.dismissed
	local mages, mage = delivering(), mageSide(arg)
	-- (a ride comes first: an order on its way is all that stays, and in the tab also one that has just ended, and a Mage's console)
	if ride and not (live or bring or arg.page and (ordered or mage)) then
		if arg.page then out.view, out.line = "wait", WORDS.ride end
		return out
	end
	out.ride = ride or nil
	out.trouble = Eats.SilentText() and WORDS.silent or nil
	if #mages == 0 and not ordered and not out.trouble and not mage and not arg.page then return out end -- (nothing to do: no card)
	local card = arg.card or 1
	if arg.refused then out.refused, out.refusedWords = arg.refused, WORDS.combat end
	if out.trouble then out.troubleTip = probeWords() end
	if mage then
		local works = Eats.Delivering() or bring
		if arg.home then
			if works then out.view, out.live = "row", rowOffer(card, false) end
			return out
		elseif arg.page or works or arg.mage then
			out.view = "console"
			-- (the tab is the first thing a Mage sees of it: what the button does stands over it, until they have once said yes)
			if arg.page and not works and not Eats.SignedUp() then out.line = Eats.CanDeliver() and WORDS.mageLine or WORDS.mageShort end
			return out
		end
		local can = Eats.CanDeliver()
		out.view, out.picture, out.line = "first", "mage", can and WORDS.mageLine or WORDS.mageShort
		out.start = { label = WORDS.start, act = "start", arg = { card = card }, off = not can and WORDS.noSpell or nil }
		out.note = not can and WORDS.noSpell or nil
		return out
	end
	if arg.home then
		if ordered then out.view, out.live = "row", rowOffer(card, true) end
		return out
	elseif ordered or arg.page or arg.open then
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
	out.view, out.line = "first", not out.trouble and WORDS.title or nil -- (not that a Mage can bring it while no order gets through)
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
local openFor, pressedAsk -- (below: the tab, for the row on Ride home; "any Mages?" with a press)
Mod.Acts = {
	-- every Mage by name
	all = act("card-all", function() return "seeAll" end, function(card) return openFor(card, { kinds = false }) end),
	-- the order screen: the Mage's own page, or the list of names when there are several
	order = act("card-order", function(arg) return arg.water and "orderWater" or "orderFood" end, function(card, arg)
		return openFor(card, { kinds = { water = arg.water, food = arg.food } })
	end),
	-- the row: how the order stands, or the Mage's console. It sends nothing, so it opens in a fight too
	open = function(arg)
		local card = cards[arg.card]
		if not card then return false, "gone" end
		return openFor(card)
	end,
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
		return openFor(card)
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

-- Mod.Courier(parent, size) -> f: the courier on the order's own page. f:Be("wait") stands and waits, "way" is on the way (steps up and
-- down), "here" has arrived with the Mage (two hops for joy), nil: not there. Nothing moves with effects off, Reduce motion or in a fight.
local STEPS = { way = { times = 1e6, high = 3, secs = 0.7 }, here = { times = 2, high = 9, secs = 0.16 } }
local function courier(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.pic = picture(f, size)
	f.pic:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.left = 0
	local ag = f:CreateAnimationGroup()
	f.steps = ag
	local up, down = ag:CreateAnimation("Translation"), ag:CreateAnimation("Translation")
	up:SetOrder(1)
	down:SetOrder(2)
	up:SetSmoothing("OUT")
	down:SetSmoothing("IN")
	local function go()
		if f.left > 0 and not ag:IsPlaying() and T.MayMove(f) == "full" then ag:Play() end
	end
	ag:SetScript("OnFinished", function() -- (asked anew before each step, so it stands still soon after a fight begins)
		f.left = f.left - 1
		go()
	end)
	f:HookScript("OnShow", go)
	f:HookScript("OnHide", function() ag:Stop() end)
	function f.Be(self, kind)
		if kind ~= self.kind then
			ag:Stop()
			self.kind = kind
			local s = STEPS[kind]
			self.left = s and s.times or 0
			if kind then self.pic:SetKind(kind) end
			if s then
				up:SetOffset(0, s.high)
				down:SetOffset(0, -s.high)
				up:SetDuration(s.secs)
				down:SetDuration(s.secs)
			end
		end
		self:SetShown(kind ~= nil)
		go()
	end
	return f
end
Mod.Courier = courier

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
	card.headRow = c:Row({ card.brand, card.back }, { fill = card.brand })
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
	-- an order, or a Mage who delivers: one row, and the way to the page
	card.live = c:Add(W.Mod("UI.Eats.Handover").LiveRow(c.body))
	card.live.surface:SetShown(false) -- (it stands on the card: one ground, not a card in a card)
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
		c:Add(card[k], { gap = "gap.usual" })
	end
end

local OFFERS = { seeAll = "all", orderWater = "water", orderFood = "food", mageBtn = "start", back = "back" }
local LINES = { heroLine = "line", heroCount = "count", trouble = "trouble", noteLine = "note" }
-- the card as d says (the order screen and the console are drawn already)
local function paint(card, d)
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
	card.live:SetShown(d.live ~= nil)
	if d.live then
		card.live.item.title, card.live.item.sub = d.live.label, d.live.foot
		card.live:Set(card.live.item)
		local act, arg = d.live.act, d.live.arg
		function card.live.onClick() UI.Act(Mod, act, arg) end
	end
	card.shopHolder:SetShown(d.view == "order")
	card.conHolder:SetShown(d.view == "console")
	card:SetAlpha(1)
	card.column.pad = d.view == "row" and not d.trouble and 0 or "pad.card" -- (the row brings its own room: its picture stands where every other row's does)
	card:Fit(card.width)
	card:Show()
end

local STAGE = { least = 72, most = 128, air = 10 }
local function standIn(card)
	local size = math.min(STAGE.most, math.floor((tonumber((card.room:GetHeight())) or 0) - 2 * STAGE.air))
	local kind = size >= STAGE.least and card.art or nil
	if kind then
		card.stage:SetSize(size, size)
		card.stage.pic:SetSize(size, size)
	end
	card.stage:Be(kind)
end

-- The page: the order screen or the console in the part that scrolls, their buttons pinned at the foot (a slot's button never moves with a list)
local function furnishPage(card)
	local c = card.column
	card.trouble = c:Add(T.Text(c.body, "sub", "warn", "LEFT", "medium"))
	card.troubleTip = T.TipArea(c.body, function() return card.trouble:GetText() end, function() return card.troubleWords end, card.trouble)
	card.wait = c:Add(T.Text(c.body, "body", "quiet", "CENTER", "medium"))
	for _, k in ipairs({ "shopHolder", "conHolder" }) do
		card[k] = c:Add(CreateFrame("Frame", nil, c.body))
		card[k]:SetSize(card.inner, 1)
		card[k]:Hide()
	end
	-- the courier, in the room that is left over the buttons: as big as it lets him be, and gone where there is too little
	local room = c:Add(CreateFrame("Frame", nil, c.body), { fill = true, gap = 0 })
	room:SetSize(1, 1)
	card.room, card.stage = room, courier(room, STAGE.most)
	card.stage:SetPoint("CENTER", room, "CENTER", 0, 0)
	room:SetScript("OnSizeChanged", function() standIn(card) end)
end
-- (once each: what the order screen and the console have for the foot)
local function footOf(card, part)
	if not part or part.wuberFoot then return end
	part.wuberFoot = true
	for _, low in ipairs(part.low) do card.column:Foot(low) end
end
local function paintPage(card, d)
	card.trouble:SetText(d.trouble or "")
	card.trouble:SetShown(d.trouble ~= nil)
	card.troubleWords = d.troubleTip
	card.troubleTip:SetShown(d.trouble ~= nil)
	card.shopHolder:SetShown(d.view == "order")
	card.conHolder:SetShown(d.view == "console")
	card.wait:SetText(d.line or "")
	card.wait:SetShown(d.line ~= nil)
	local art = d.line and "wait" or d.view == "order" and card.shop.data.view ~= "list" and card.shop.data.art or nil -- (the list has him over its names)
	card.art = art ~= "way" and art or nil -- (on the way he stands beside the words)
	standIn(card)
	-- (the foot is one: what the other one had there goes)
	for view, other in pairs({ order = card.shop or nil, console = card.conHolder.wuberEatsConsole or nil }) do
		if view ~= d.view then for _, low in ipairs(other.low) do low:Hide() end end
	end
	-- (a step back: from a Mage's page to the list, from an order that ended to the next. Never away from one on its way)
	card.page:Way(d.back ~= nil and card.shop.data.view ~= "list")
	card.column:Layout()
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
	st.fromList = nil
	card.shop.mine = true
	card.shop.fees.order.Pick()
	local c = type(kinds) == "table" and pickMage(kinds) or nil
	if c and #delivering() > 1 then
		st.mode, st.mage, st.waterId, st.foodId, st.changing = "list", nil, nil, nil, true
		st.water, st.food = kinds.water and 1 or 0, kinds.food and 1 or 0
	elseif c then
		st.fromList = "chosen" -- (Back: the list of the Mages, as from "Change Mage")
		W.Mod("UI.Eats.Shop").SheetOf(card.shop, c, kinds.water and 1 or 0, kinds.food and 1 or 0)
	else
		st.mode, st.mage = "list", nil
	end
end

-- what a card remembers, as Mod.Data asks for it
local function asked(card)
	local a, st = card.asks, card.shop and card.shop.st
	a.card, a.open, a.mage, a.refused, a.dismissed = card.nth, card.isOpen, card.mageOpen, card.refused, st and st.dismissed
	a.home, a.page = card.block, card.page ~= nil
	if card.block and Mod.page then -- (what was put away on the page)
		local ps = Mod.page.frame.shop
		a.dismissed = ps and ps.st.dismissed
	end
	return a
end

local function drawPage(card)
	local page = card.page
	if not page.frame:IsVisible() then return end -- (another tab, or the window is shut: drawn when it comes back)
	local d = Mod.Data(asked(card), card.data)
	card.data = d
	card.refused = nil
	if d.view == "order" then
		Eats.ShopDraw(card, card.shopHolder, card.inner, d.ride)
		footOf(card, card.shop)
	elseif d.view == "console" then
		card.mageOpen = true -- (it stays when the Mage stops delivering)
		local con = Eats.Console(card.conHolder, card.inner, card.column)
		footOf(card, con)
	end
	paintPage(card, d)
end

-- the card for the state now
local function draw(card)
	local d = Mod.Data(asked(card), card.data)
	card.data = d
	if d.view and card.block and not card:IsShown() then -- (its page took it off, or it has just got something to show: the page decides)
		if UI.IsShown() then UI.Refresh(true) end
		return
	end
	if d.view and not card.block and (card.wantOrder or wantOrder) then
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
	if d.view == "order" then
		Eats.ShopDraw(card, card.shopHolder, card.inner, d.ride)
	elseif d.view == "console" then
		card.mageOpen = true -- (it stays when the Mage stops delivering)
		local con = Eats.Console(card.conHolder, card.inner)
		if con then
			con:ClearAllPoints()
			con:SetPoint("TOPLEFT", card.conHolder, "TOPLEFT", 0, 0)
			card.conHolder:SetHeight(con:GetHeight())
		end
	end
	paint(card, d)
end

-- drawn under Eats.Safe; once Eats is off for the session (the error budget spent) Eats.Safe runs nothing, so the card
-- that says so is drawn under W.Safe
local function redraw(card)
	if card.page then
		if Eats.broken then W.Safe("eats page", drawPage, card) else Eats.Safe("page", drawPage, card) end
		return
	end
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

---------------------------------------------------------------------------
-- The Eats tab: one page that stays (UI.Page, root)
---------------------------------------------------------------------------
local function tabBody(name)
	for _, tab in ipairs(UI and UI.state and UI.state.tabs or {}) do if tab.name == name then return tab.body end end
	return nil
end

-- the page (made when the tab is first shown), or nil: the window is not built
local function pageOf()
	if not Mod.page and tabBody("Eats") then UI.EnsureTab("Eats") end
	return Mod.page
end
Mod.Page = pageOf

local function buildTab(body)
	local page = UI.Page(body, { title = "Wuber Eats", foot = true, root = true, onBack = function(self)
		self.frame.shop.goBack()
		Eats.RefreshCard()
		return true
	end })
	local card = page.frame
	card.page, card.column, card.back, card.wuberEatsCard = page, page.column, page.back, card
	card.inner = W.Mod("UI.Kit").WIN_W - 2 * T.Look("pad.page")
	card.width, card.nth, card.asks = card.inner, #cards + 1, {}
	cards[card.nth] = card
	card.open = function(on) card.isOpen = on and true or false Eats.RefreshCard() end
	furnishPage(card)
	page.update = function() redraw(card) end
	page.home = function() if page.back:IsShown() then page:Back() end end
	-- (one "any Mages?" as the player comes here, once a minute at most: whoever is listed and has gone is found out by it too)
	page.chosen = function()
		if not rideOrBooking() then Eats.Safe("eats-ask", pressedAsk) end
	end
	card:HookScript("OnShow", page.update)
	card:HookScript("OnHide", function() if card.shop then card.shop.st.note = nil end end)
	Mod.page = page
	page:Open()
end
if UI and UI.AddTab then
	W.OnLogin(function()
		W.db.eatsCard = nil -- (2.9: "false" hid the card on Ride home, which is no more; it must not leave the tab empty)
		UI.AddTab("Eats", buildTab)
	end)
end

-- Mod.Open([want]) -> true: the window is open on the Eats tab, with the order screen for want ({ kinds }), or with what there is: the list
-- of the Mages, the order, or the Mage's console
function Mod.Open(want)
	if type(UI) ~= "table" or type(UI.Show) ~= "function" or UI.Show("Eats") ~= true then return false, "window" end
	local card = pageOf().frame
	if wantMage then card.mageOpen, wantMage = true, false end
	if want then applyOrder(card, want.kinds) end
	redraw(card)
	return true
end

-- a card's button: the row on Ride home opens the tab; a card in a frame of its own shows the order screen itself
openFor = function(card, want)
	if card.block then return Mod.Open() end
	if want then card.wantOrder = want end
	return true
end

-- Eats.OpenMage() -> true: the Mage's console (Settings, a new delivery title)
function Eats.OpenMage()
	if not (type(Eats.IsMage) == "function" and Eats.IsMage() and Eats.IsOn()) then return false end
	wantMage = true
	for _, card in ipairs(cards) do card.mageOpen = not card.block and true or nil end -- (Ride home's row only leads to the tab)
	Mod.Open()
	Eats.RefreshCard()
	return true
end

-- Eats.OpenOrder(kinds) -> true: the Eats tab with the order screen. kinds ({ water = true, food = true }, either or both): one
-- stack of each chosen, on the order screen of the one Mage there is or (several) in the list of their names; nil: the list of Mages.
-- Refused (false) in a fight or with Eats not on. Nothing is sent: the player orders there.
function Eats.OpenOrder(kinds)
	if not Eats.IsOn() or W.InCombat() or type(UI) ~= "table" then return false end
	-- one "any Mages?" on the channel (once a minute at most), at once: the player asked for Wuber Eats. Never during a ride or a booking
	if type(Eats.AskMages) == "function" and not rideOrBooking() then Eats.Safe("eats-ask", pressedAsk) end
	local want = { kinds = type(kinds) == "table" and kinds or false }
	wantOrder = want -- (for a card in a frame of its own that is drawn after this)
	if Mod.Open(want) then wantOrder = nil end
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

-- (3.0.0) "Any Mages?" by itself: only for the Eats tab, when the window opens on it, once per opening (UI.Opens; a beacon draws the page
-- again and is no opening). It goes at a moment of its own within ASK.within seconds, when no Mage is listed, no ride or booking is on,
-- no copy sheet (the bug report and its like open the window themselves) covers the window, and it takes nobody's turn: see calm. That
-- somebody else has just asked is no reason to stay quiet: a Mage may have answered that player alone (Eats.Mage, answerOne). Whoever
-- presses something of Wuber Eats does not wait at all (Eats.OpenOrder, page.chosen).
local ASK = {
	within = 1,        -- s after the page is first drawn
	calm = 1,          -- s without a message of ours before it: four may go at once and one a second comes back, so whatever the
	                   -- player sends right after it (a ride above all) still goes at once
	places = 3,        -- of the six messages a minute the channel takes from one player, so many at most may be gone
	tries = 30,        -- s after the page is first drawn: no calm moment until then, and it goes as soon as the channel has room
	most = 60,         -- s: no room on the channel until then either, no ask
	answer = 8,        -- s until the page says that nobody delivers. Mages answer within a second or two; the ask to those this player
	                   -- knows, by whisper, goes only now (EATS.DIRECT_AFTER)
}
-- this opening: n (UI.Opens), at, ask (Eats.AskMages when the page was drawn: a test's stand-in is not outlived), looking (a
-- Mage's answer may still come), asked, over; sent: all our messages at the last look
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
	if not UI.IsShown() or UI.Closing() or UI.Opens() ~= o.n or UI.state.tab ~= "Eats" or Eats.AskMages ~= o.ask then return endLook(o) end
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
local function askByItself()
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
	o.sent = W.net.sent
	W.After(math.random() * ASK.within, function() Eats.Safe("eats-ask", look, o) end)
end

-- the player pressed something of Wuber Eats
pressedAsk = function()
	local why = W.Mod("Eats.Mage").askWhy()
	if why and why ~= "minute" then return end
	Eats.AskMages() -- (within a minute of the last one nothing goes on the channel; the direct ask runs on)
	if why then return end
	pressedAt, opening = clock(), {}
	if UI.IsShown() then askByItself() end -- (else it begins when the window is drawn, in a moment)
end

-- Eats.StillAsking() -> true while a Mage's answer may still come after the window opened: it is too early to say that none delivers.
-- It always ends, answered or not, asked or not, and the tab is drawn again when it does. (The list asks this, and so begins it)
function Eats.StillAsking()
	if Eats.CardState() ~= "on" or Eats.OpenCourierCount() > 0 or rideOrBooking() then return false end
	if UI.IsShown() then askByItself() end
	return opening.n == UI.Opens() and opening.looking == true
end

W.Listen("EATS", function() Eats.RefreshCard() end)
W.Listen("SETTINGS", function() Eats.RefreshCard() end)
-- The summon is up: from the Eats tab back to the ride, so that "Accept summon" is there (once: who comes here again meant to).
-- For a moment a clear frame lies there: a click that was on its way to the order must not meet the ride's own Cancel.
local summonUp, still = false, nil
local function uncover()
	UI.SelectTab("Ride")
	if not still then
		local ride = tabBody("Ride")
		still = CreateFrame("Frame", nil, ride)
		still:SetAllPoints(ride)
		still:SetFrameLevel(math.min(10000, (tonumber((ride:GetFrameLevel())) or 0) + 70))
		still:EnableMouse(true)
		UI.Cover(still, true)
	end
	still:Show()
	W.After(0.6, function() still:Hide() end)
end
W.Listen("RIDE", function()
	local K = W.Mod("UI.Kit")
	local rv = K.rideView()
	local up = rv ~= nil and K.rideActive(rv) and rv.portalUp and true or false
	if up and not summonUp and UI.state.tab == "Eats" then W.Safe("eats page", uncover) end
	summonUp = up
end)
W.Listen("RIDE", function() if Eats.IsOn() then Eats.Safe("card-ride", Eats.RefreshCard) end end) -- (2.8.0) a ride or booking starting or ending

-- The block "eats" of Ride home (UI.Block): the row, in the page's own column. The page says when it is drawn and where it stands.
if UI and UI.Block then
	local block -- its card
	UI.Block("home", "eats", {
		Data = function()
			local d = Mod.Data(block and asked(block))
			if d.view then return d end
			return nil
		end,
		Build = function(parent)
			local K = W.Mod("UI.Kit")
			block = made(parent, K.WIN_W - 2 * T.Look("pad.page"))
			block.onHome, block.block, block.mageOpen = true, true, nil
			-- (at the page's edge its parts pale, not the card as a whole: it stands low on the page, and is to be found there)
			local soft
			function block.softParts(card)
				if card.column and not soft then
					soft = { card.picBox, card.hero, card.live, card.trouble, card.orderWater, card.orderFood, card.mageBtn, card.noteLine }
				end
				return soft
			end
			return block
		end,
		Paint = function(card)
			draw(card)
		end,
	})
end
