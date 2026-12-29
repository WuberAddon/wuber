-- Module: UI.Eats.Portal
-- Purpose: Mage portals on screen, apart from food and water (Wuber Eats): a portal is a way to get somewhere, so the
--   buyer orders one on Ride and the Mage offers them on Drive. The orders themselves are Wuber Eats' (Eats.Order).
--   Ride: the Portals card on Ride home while a Mage nearby offers one: a pill per capital with the cheapest Mage's fee,
--   the chosen one's Mage and Order, then the order's status, the Mage on the map, the hand-over and the stars. With a
--   place searched only that capital's portal shows (nothing for any other place). In Simple mode a row on "Where to?"
--   leads to it. Drive: a Mage who has learned a portal gets the Portals card: the switch, the capitals, the fee, what the
--   last 7 days brought, and her portal orders (UI.Eats.Shop, Handover and Tracker draw them); before driving is set up it
--   takes the welcome's place above Set up driving.
-- API: Eats.PortalSlot, Eats.PortalWhereSlot, Eats.RefreshPortalCard, Eats.PortalPanel, Eats.RefreshPortalPanel,
--   Eats.ShowsPortalPanel, Eats.DrivePortals, Eats.DriveWelcome, Eats.PORTAL_WORDS
-- Internals: WORDS, PAD, GAP, PIC, ROW_H, cards, panels, where, put, pill, act, best, wanted, buildCard, hideCard,
--   drawPicks, drawOrder, drawCard, redrawCard, refused, click, commitFee, buildPanel, feeRow, drawPanel, redrawPanel,
--   showsPanel, whereRow
-- Uses: UI.Kit, Eats.Core, Eats.Switch, Eats.Portals, Eats.Mage, Eats.Order, Eats.Book, UI.Eats.Card, UI.Eats.Shop, UI.Eats.Handover, UI.Eats.Tracker
-- Later: UI.Rider.Home (PortalSlot, PortalWhereSlot), UI.Driver.Draw (DrivePortals), UI.Driver.Build (DriveWelcome): guarded
-- Events: (none: UI.Eats.Card and UI.Eats.Console redraw these with their own)
-- Standalone: no
-- Test: tests/eats/portals_test.lua
-- From: new
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Portal", { "UI.Kit", "Eats.Core", "Eats.Switch", "Eats.Portals", "Eats.Mage", "Eats.Order", "Eats.Book",
	"UI.Eats.Card", "UI.Eats.Shop", "UI.Eats.Handover", "UI.Eats.Tracker" })
if not Eats.ENABLED then return end
local T = W.Theme
local KitMod, CardMod, ShopMod = W.Mod("UI.Kit"), W.Mod("UI.Eats.Card"), W.Mod("UI.Eats.Shop")

local PAD, GAP, PIC, ROW_H = 14, 6, 28, 36
local FEE_HOLD = 1 -- seconds Order rests after "Their price has just changed." (as UI.Eats.Shop)

local WORDS = W.LWords(function() return {
	title = W.L["Portals"], -- drawn by a T.Para heading (wraps; the card grows)
	order = W.L["Order a portal"], -- drawn by a T.Para line (wraps; the row grows)
	on = W.L["Portals: on"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	off = W.L["Portals: off"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	fee = W.L["Fee per portal"], -- drawn by a T.Para line (wraps; the card grows)
	rune = W.L["You need a Rune of Portals."], -- drawn by a T.Para line (wraps; the card grows)
	earned = W.L["Earned in 7 days"], -- drawn by a T.Para line (wraps; the card grows)
} end)
Eats.PORTAL_WORDS = WORDS

local cards, panels = {}, {} -- every buyer's card and Mage's panel made (one per holder)
local where = nil -- { btn, n }: the row on "Where to?" and the number of capitals it was last drawn for

-- a line (text: a string) or a frame (text: true) under the last one in f, or hidden; returns the y below it
local function put(f, x, text, y)
	if not text or text == "" then
		x:Hide()
		return y
	end
	x:ClearAllPoints()
	x:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
	local h
	if type(text) == "string" then
		x:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y) -- (both sides: the line wraps inside the card)
		h = tonumber(x:SetPara(text)) or 14
	else
		h = tonumber((x:GetHeight())) or 0
	end
	x:Show()
	return y + h + GAP
end

local function pill(f, inner, text, style, fn)
	local b = T.Pill(f, text, style or "dark", inner, 36)
	b:SetScript("OnClick", function() Eats.Safe("portal-click", fn) end)
	if text ~= "" then T.Tip(b, text) end
	b:Hide()
	return b
end

-- the card both sides start from: the portal and "Portals" at the top, everything else in card.body
local function base(holder, width)
	local card = T.Card(holder, width, 60, { colour = "card" })
	card.inner = width - 2 * PAD
	card.pic = card:CreateTexture(nil, "ARTWORK", nil, 1)
	card.pic:SetTexture(T.MEDIA .. "portal_still")
	card.pic:SetSize(PIC, PIC)
	card.pic:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -PAD)
	card.title = T.Para(card, "body", "white", card.inner - PIC - 10, "bold")
	card.title:SetPoint("LEFT", card.pic, "RIGHT", 10, 0)
	card.body = CreateFrame("Frame", nil, card)
	card.body:SetSize(card.inner, 1)
	card.body:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(PAD + PIC + GAP + 2))
	card:Hide()
	return card
end

local function finish(card, y)
	card.body:SetHeight(math.max(1, y - GAP))
	card:SetHeight(PAD + PIC + GAP + 2 + math.max(0, y - GAP) + PAD)
	card:Show()
end

---------------------------------------------------------------------------
-- The buyer (Ride)
---------------------------------------------------------------------------

-- best(p) -> the Mage heard who opens that portal for the least (then one in this zone, then by name), or nil
local function best(p)
	local out
	for _, c in ipairs(Eats.Couriers()) do
		if Eats.CourierHasPortal(c, p) then
			local a, b = tonumber(c.portalFee), out and tonumber(out.portalFee)
			if not out or a < b or a == b and (c.sameZone and not out.sameZone or c.sameZone == out.sameZone and c.key < out.key) then out = c end
		end
	end
	return out
end

-- wanted(place) -> the portals to show: { { p, c } }. place: nil (no search: every capital but the one the player is in),
-- a place's name (only that capital), false (a search that is no place: none)
local function wanted(place)
	local out = {}
	if place == false or Eats.IsMage() then return out end
	local ok, here = pcall(W.MyPosition)
	here = ok and W.Num(here) or nil
	for _, p in ipairs(Eats.PORTALS) do
		local fits = place == nil or place:lower() == p.name:lower() or (type(W.SamePlace) == "function" and W.SamePlace(place, p.name) == true)
		if fits and p.map ~= here then
			local c = best(p)
			if c then out[#out + 1] = { p = p, c = c } end
		end
	end
	return out
end
Mod.wanted = wanted

local function buildCard(holder, width)
	local card = base(holder, width)
	local f, inner = card.body, card.inner
	local function act(fn)
		return function()
			card.note = nil
			if W.InCombat() then card.note = Eats.CARD_WORDS.combat else fn() end
			Eats.RefreshCard()
		end
	end
	card.fee = KitMod.ReadPrice()
	card.picks = {}
	for i = 1, 3 do
		card.picks[i] = pill(f, inner, "", "dark", act(function()
			local x = card.shown and card.shown[i]
			if not x then return end
			card.chosen = card.chosen ~= x.p.key and x.p.key or nil
			card.fee.Pick()
		end))
	end
	card.mage = T.Para(f, "sub", "white", inner)
	card.order = pill(f, inner, Eats.SHOP_WORDS.order, "primary", act(function()
		local x = card.pick
		if not x then return end
		if card.feeTill and KitMod.now() < card.feeTill then card.note = ShopMod.note("fee") return end
		local id, why, secs = Eats.PlaceOrder(x.c.key, { { item = "p" .. x.p.key, stacks = 1 } }, card.fee.Read(x.c.key .. x.p.key))
		if why == "fee" then
			card.fee.Forget()
			card.feeTill = KitMod.now() + FEE_HOLD
		end
		if id then card.chosen = nil else card.note = ShopMod.note(why, secs) end
	end))
	card.promise = T.Para(f, "caption", "muted", inner)
	card.status = T.Para(f, "body", "white", inner, "medium")
	card.what = T.Para(f, "sub", "muted", inner)
	card.cancel = pill(f, inner, Eats.SHOP_WORDS.cancel, "dark", act(function()
		local o = Eats.MyOrder("portal")
		if o then Eats.CancelOrder(o.id) end
	end))
	card.back = pill(f, inner, Eats.CARD_WORDS.back, "dark", act(function()
		local o = Eats.MyOrder("portal")
		card.dismissed = o and o.id or nil
	end))
	card.noteLine = T.Para(f, "sub", "muted", inner)
	return card
end

-- the capitals, the chosen one's Mage and Order
local function drawPicks(card, list, y)
	local f = card.body
	card.shown, card.pick = list, nil
	if #list == 1 and card.place then card.chosen = list[1].p.key end -- (the capital searched: Order at once)
	for i, b in ipairs(card.picks) do
		local x = list[i]
		if x then
			local text = Eats.PortalText(x.p) .. " \194\183 " .. W.Money(x.c.portalFee)
			if card.chosen == x.p.key then card.pick = x end
			b:SetLabel(text)
			b:SetStyle(card.pick == x and "violet" or "dark")
			T.Tip(b, text)
		end
		y = put(f, b, x ~= nil, y)
	end
	local x = card.pick
	if not x then
		card.mage:Hide()
		card.order:Hide()
		card.promise:Hide()
		return y
	end
	local zone = x.c.sameZone and Eats.SHOP_WORDS.here or W.Mod("Eats.Order").zoneName(x.c.map) or nil
	y = put(f, card.mage, W.ShowName(tostring(x.c.name), "mage", "as") .. (zone and (" \194\183 " .. zone) or ""), y)
	local text = Eats.SHOP_WORDS.order .. " \194\183 " .. W.Money(x.c.portalFee)
	card.order:SetLabel(text)
	T.Tip(card.order, text)
	card.fee.Say(x.c.key .. x.p.key, tonumber(x.c.portalFee) or 0)
	y = put(f, card.order, true, y)
	return put(f, card.promise, Eats.SHOP_WORDS.promise, y)
end

-- the order: what it is doing, the Mage on the map, the hand-over and the stars, Cancel or Back
local function drawOrder(card, o, y)
	local f = card.body
	y = put(f, card.status, o and (Eats.StatusText(o) or "") or nil, y)
	y = put(f, card.what, o and Eats.RowsText(o.rows) or nil, y)
	y = Eats.TrackerDraw(f, card.inner, y, "portal")
	y = Eats.DrawStrip(f, o, y) or y
	local live = o and (o.state == "waiting" or o.state == "accepted") or false
	y = put(f, card.cancel, live, y)
	return put(f, card.back, o ~= nil and not live, y)
end

local function drawCard(card)
	local o = Eats.IsOn() and Eats.MyOrder("portal") or nil
	if o and o.state ~= "waiting" and o.state ~= "accepted" and o.id == card.dismissed then o = nil end
	local off = Eats.CardState() ~= "on" or CardMod.rideOrBooking()
	local list = not off and not o and wanted(card.place) or {}
	if off or not o and #list == 0 then
		card.chosen, card.pick = nil, nil
		card:Hide()
		return
	end
	card.title:SetPara(WORDS.title)
	local y = drawPicks(card, list, 0)
	y = drawOrder(card, o, y)
	y = put(card.body, card.noteLine, card.note, y)
	finish(card, y)
end

local function redrawCard(card)
	local wasShown, wasH = card:IsShown(), tonumber((card:GetHeight())) or 0
	if not Eats.Safe("portal-card", drawCard, card) then card:Hide() end
	-- (Ride home places what is under it again when it came, went or changed height, as UI.Eats.Card does)
	if card.placed and (card:IsShown() ~= wasShown or card:IsShown() and math.abs((tonumber((card:GetHeight())) or 0) - wasH) > 0.5) then
		if type(W.UI.Refresh) == "function" then W.Safe("portal-card-home", W.UI.Refresh, true) end
	end
end

function Eats.RefreshPortalCard()
	for _, card in ipairs(cards) do redrawCard(card) end
end

local function slot(content, width, x, y, place)
	local card = content.wuberPortalCard
	if not card then
		card = buildCard(content, width)
		content.wuberPortalCard = card
		cards[#cards + 1] = card
	end
	if card.place ~= place then card.place, card.chosen = place, nil end
	card.placed = nil -- (drawn for the page that is being laid out now: no second refresh for it)
	redrawCard(card)
	card.placed = true
	if not card:IsShown() then return 0, nil end
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
	return (tonumber((card:GetHeight())) or 0) + 8, card
end

-- Eats.PortalSlot(content, width, x, y, place) -> the room the Portals card takes on Ride home and the card (0: none).
-- place: as wanted(). Never throws.
function Eats.PortalSlot(content, width, x, y, place)
	local ok, room, card = Eats.Safe("portal-slot", slot, content, width, x, y, place)
	return ok and room or 0, ok and card or nil
end

-- Simple mode's "Where to?": a row over the last one (above) while a Mage nearby offers a portal; it turns Ride home to the
-- page with the card. Nothing where there is no room over lowest.
local function whereRow(page, above, lowest)
	local n = Eats.CardState() == "on" and #wanted(nil) or 0
	if not where then
		if n == 0 then return nil end
		local width = KitMod.WIN_W - PAD * 2
		local btn = CreateFrame("Button", nil, page)
		btn:SetSize(width, ROW_H)
		btn:RegisterForClicks("LeftButtonUp")
		btn.bg = T.Rounded(btn, "card", 14, "BACKGROUND", 0)
		btn.pic = btn:CreateTexture(nil, "ARTWORK", nil, 1)
		btn.pic:SetTexture(T.MEDIA .. "portal_still")
		btn.pic:SetSize(22, 22)
		btn.pic:SetPoint("LEFT", btn, "LEFT", PAD, 0)
		btn.chevron = T.Text(btn, "body", "muted", "RIGHT", "bold")
		btn.chevron:SetPoint("RIGHT", btn, "RIGHT", -PAD, 0)
		btn.chevron:SetText(">")
		btn.label = T.Para(btn, "sub", "white", width - PAD * 2 - 22 - 10 - 20, "medium")
		btn.label:SetPoint("LEFT", btn.pic, "RIGHT", 10, 0)
		T.Press(btn, { fill = btn.bg })
		btn:SetScript("OnClick", function() Eats.Safe("portal-where", function()
			if CardMod.cardPage() and type(W.UI.Refresh) == "function" then W.UI.Refresh(true) end
		end) end)
		where = { btn = btn }
	end
	local btn = where.btn
	if n == 0 then btn:Hide() return nil end
	btn:SetHeight(math.max(ROW_H, math.ceil(tonumber(btn.label:SetPara(WORDS.order)) or 14) + 14))
	T.Tip(btn, WORDS.order)
	btn:ClearAllPoints()
	btn:SetPoint("BOTTOM", above, "TOP", 0, 6)
	btn:Show()
	local top, bottom = tonumber((btn:GetTop())), lowest and tonumber((lowest:GetBottom()))
	if top and bottom and top > bottom - 2 then btn:Hide() return nil end
	return btn
end

function Eats.PortalWhereSlot(page, above, lowest)
	local ok, btn = Eats.Safe("portal-where", whereRow, page, above, lowest)
	return ok and btn or above
end

---------------------------------------------------------------------------
-- The Mage (Drive)
---------------------------------------------------------------------------

-- Eats.ShowsPortalPanel() -> true for a Mage who has learned a portal: Drive has her Portals card (and is there for her in
-- Simple mode: UI.Window)
function Eats.ShowsPortalPanel() return Eats.IsOn() and Eats.IsMage() and Eats.KnownPortals() ~= "" end
local showsPanel = Eats.ShowsPortalPanel

local function refused(p)
	p.combat = W.InCombat() or nil
	if p.combat then Eats.RefreshConsole() end
	return p.combat
end

local function commitFee(p, text)
	if refused(p) then return end
	local copper = W.ParseMoney(text)
	if copper then Eats.SetPortalFee(copper) end
	Eats.RefreshConsole()
end

local function buildPanel(holder, width)
	local p = base(holder, width)
	local f, inner = p.body, p.inner
	p.noteLine = T.Para(f, "sub", "muted", inner)
	p.switch = pill(f, inner, WORDS.off, "dark", function()
		if refused(p) then return end
		Eats.SetPortalsOn(not Eats.PortalsOn())
		Eats.RefreshConsole()
	end)
	for _, name in ipairs({ "offer", "handover", "track" }) do -- (filled by UI.Eats.Shop, Handover and Tracker)
		local h = CreateFrame("Frame", nil, f)
		h:SetSize(inner, 1)
		h:Hide()
		p[name] = h
	end
	p.cities = T.Para(f, "sub", "white", inner)
	p.feeLabel = T.Para(f, "sub", "muted", inner - 170, "medium")
	p.fee = T.Field(f, 160, 32, { max = 16, get = function() return W.Money(Eats.PortalFee() or 0) end,
		onCommit = function(text) Eats.Safe("portal-fee", commitFee, p, text) end })
	p.fee:Hide()
	p.earned = T.Para(f, "sub", "gold", inner, "medium")
	return p
end

-- the fee: its label at the left, the box at the right; returns the y below it
local function feeRow(p, on, y)
	if not on then
		p.feeLabel:Hide()
		p.fee:Hide()
		return y
	end
	if type(p.fee.Sync) == "function" then p.fee:Sync() end
	p.fee:ClearAllPoints()
	p.fee:SetPoint("TOPRIGHT", p.body, "TOPRIGHT", 0, -y)
	p.fee:Show()
	p.feeLabel:ClearAllPoints()
	p.feeLabel:SetPoint("TOPLEFT", p.body, "TOPLEFT", 0, -(y + 8))
	p.feeLabel:SetPoint("TOPRIGHT", p.body, "TOPRIGHT", -170, -(y + 8))
	local h = tonumber(p.feeLabel:SetPara(WORDS.fee)) or 14
	p.feeLabel:Show()
	return y + math.max((tonumber((p.fee:GetHeight())) or 32), h + 8) + GAP
end

local function drawPanel(p)
	if not showsPanel() then
		p:Hide()
		return
	end
	local f, inner, y = p.body, p.inner, 0
	local on = Eats.PortalsOn()
	if not W.InCombat() then p.combat = nil end
	p.title:SetPara(WORDS.title)
	y = put(f, p.noteLine, p.combat and Eats.CARD_WORDS.combat or on and Eats.PauseReason() and Eats.CONSOLE_WORDS.paused or nil, y)
	p.switch:SetLabel(on and WORDS.on or WORDS.off)
	p.switch:SetStyle(on and "violet" or "dark")
	T.Tip(p.switch, on and WORDS.on or WORDS.off)
	y = put(f, p.switch, true, y)
	-- the orders first, as on the Eats console
	Eats.DrawOffers(p.offer, inner, "portal")
	Eats.DrawHandover(p.handover, inner, "portal")
	Eats.DrawTrack(p.track, inner, "portal")
	for _, name in ipairs({ "offer", "handover", "track" }) do
		if p[name]:IsShown() then y = put(f, p[name], true, y) end
	end
	local busy = #Eats.Offers("portal") > 0 -- (an order going: the rest folds away under it)
	local ready = on and Eats.PortalsReady() or ""
	local cities = not on and Eats.PortalCities(Eats.KnownPortals()) or ready ~= "" and Eats.PortalCities(ready) or WORDS.rune
	y = put(f, p.cities, (not busy or ready == "") and cities or nil, y)
	y = feeRow(p, not busy, y)
	local week = Eats.BookSum("pmage").week
	y = put(f, p.earned, not busy and week.n > 0 and (WORDS.earned .. "  " .. W.Money(week.fee)) or nil, y)
	finish(p, y)
end

local function redrawPanel(p)
	local wasShown, wasH = p:IsShown(), tonumber((p:GetHeight())) or 0
	if not Eats.Safe("portal-panel", drawPanel, p) then p:Hide() end
	local D = W.Driver
	if p.placed and (p:IsShown() ~= wasShown or math.abs((tonumber((p:GetHeight())) or 0) - wasH) > 0.5) and type(D) == "table" and type(D.Refresh) == "function" then
		D.Refresh(true)
	end
end

function Eats.RefreshPortalPanel()
	for _, p in ipairs(panels) do redrawPanel(p) end
end

-- Eats.PortalPanel(holder, width) -> the Mage's Portals card for that holder (made once), drawn for the state now; hidden
-- for anybody but a Mage who has learned a portal. The caller places it.
function Eats.PortalPanel(holder, width)
	local p = holder.wuberPortalPanel
	if not p then
		if not showsPanel() then return nil end
		p = buildPanel(holder, width)
		holder.wuberPortalPanel = p
		panels[#panels + 1] = p
	end
	p.placed = nil
	redrawPanel(p)
	p.placed = true
	return p
end

-- Eats.DrivePortals(content, x, width, y) -> the y under the card in Drive's console (y itself: no card)
function Eats.DrivePortals(content, x, width, y)
	local ok, p = Eats.Safe("portal-drive", Eats.PortalPanel, content, width)
	if not ok or not p or not p:IsShown() then return y end
	p:ClearAllPoints()
	p:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
	return y + (tonumber((p:GetHeight())) or 0) + 8
end

local function welcome(v)
	if not v.portals then
		if not showsPanel() then return false end
		v.portals = T.Scroll(v)
		v.portals:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -54)
		v.portals:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -54)
		v.portals:SetPoint("BOTTOM", v.go, "TOP", 0, 10)
	end
	local y = Eats.DrivePortals(v.portals.content, 10, KitMod.WIN_W - 20, 0)
	v.portals:SetContentHeight(math.max(1, y))
	v.portals:SetShown(y > 0)
	return y > 0
end

-- Eats.DriveWelcome(v) -> true: Drive's welcome (v), which tells how to run a summoning service, gives its page above Set up
-- driving to this Mage's Portals card
function Eats.DriveWelcome(v)
	local ok, on = Eats.Safe("portal-welcome", welcome, v)
	return ok and on or false
end
