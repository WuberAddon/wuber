-- Module: UI.Eats.Console
-- Purpose: The Mage console of Wuber Eats (2.6.0): sign-up, Delivering on/off, the stock rows (counts from the bags, or
--   the Water ready / Food ready toggles when no conjured id was found, design U1), the fee box, and five empty, named
--   holder frames later screens fill (console.offer, console.handover, console.track, console.advert, console.title).
--   Fit rule from the start: every label is a T.Para line (wraps, the console grows) or a full-width T.Pill (T.Box bound);
--   no typed width on a translated label. Every button refuses in combat ("After combat").
--   The Mage's offers, each on console.offer (who, zone, what, fee) with Accept / Decline, and for an accepted order
--   "Can't reach them": the sheet Try again / Hand over to another Mage / Cancel (the Mage's only).
-- API: Eats.Console, Eats.RefreshConsole, Eats.CONSOLE_WORDS, Eats.AdvertTarget, Eats.DrawOffers
-- Internals: WORDS, PAD, GAP, HOLDERS, consoles, build, line, place, stockLine, bagRows, refuse, click, commitFee, draw,
--   redraw, drawAdvert, drawTitle, syncSecure; the offers: offerHolders, cancelNotice, openAskInnChat, buildOffer, drawOffer,
--   lastScrollReady, refreshOffersScroll
-- (2.6.0, E5) console.advert holds the "Advertise deliveries" pill (the secure overlay WuberEatsAdvertButton lies over it
-- and posts only on the Mage's own click; the pill says why it is muted: "Advert %dm", "In combat", "No channel");
-- console.title holds the Mage's title (a label: wraps) with its tip "Counted by the Mage's own Wuber."; console.track
-- is filled by Eats.DrawTrack, which lives in UI/Eats/Tracker.lua. (2.9.2) Behind More: "Invite my buyers so we can find
-- each other" (Eats.InviteOn / SetInviteOn, Eats.Track; violet while on).
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Mage
-- Later: UI.Eats.Card (the console inside the Ride home card for a Mage), Eats.Order (Eats.Offers, OfferText, AcceptOrder,
--   DeclineOrder, CancelOrder, ORDER_WORDS), Eats.Handover / Track / Advert / Titles (fill the other holders)
-- Events: listens Listen EATS, Listen SETTINGS, On PLAYER_REGEN_ENABLED; the offers: Listen EATS, On GROUP_ROSTER_UPDATE,
--   On BAG_UPDATE_DELAYED, On BAG_UPDATE_COOLDOWN, On PLAYER_CONTROL_LOST, On PLAYER_CONTROL_GAINED (once needed), On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/eats/mage_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Console", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net", "Eats.Mage" })
if not Eats.ENABLED then return end
local T = W.Theme

local PAD, GAP = 14, 8
-- (2.8.0) one point, the old ones cleared first
local function anchor(f, ...)
	f:ClearAllPoints()
	f:SetPoint(...)
end
local HOLDERS = { "offer", "handover", "track", "advert", "title" }

local WORDS = W.LWords(function() return {
	signup = W.L["Start delivering"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	on = W.L["Delivering: on"], -- drawn on a small T.Pill at the top right (2.8.0; T.GrowPill: grows)
	off = W.L["Delivering: off"], -- drawn on a small T.Pill at the top right (2.8.0; T.GrowPill: grows)
	water = W.L["Water ready"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	food = W.L["Food ready"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	fee = W.L["Fee per order"], -- drawn by a T.Para line (wraps; the console grows)
	feeCap = W.L["Up to 6 stacks (one trade)"], -- drawn by a T.Para line (wraps; the console grows)
	combat = W.L["After combat"], -- drawn by a T.Para line (wraps; the console grows)
	unavailable = W.L["Wuber Eats is unavailable on this client"], -- drawn by a T.Para line (wraps; the console grows)
	off2 = W.L["Wuber Eats is off (Settings)"], -- drawn by a T.Para line (wraps; the console grows)
	advert = W.L["Advertise deliveries"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	canMake = W.L["You can make"], -- drawn by a T.Para line (wraps; the console grows)
	inBags = W.L["In your bags"], -- drawn by a T.Para line (wraps; the console grows)
	more = W.L["More"], -- (2.8.0) drawn on a small T.Pill (T.GrowPill: grows)
	paused = W.L["Delivering is paused while you are Away."], -- (2.8.2) drawn by the status T.Para line (wraps; the console grows)
	noSpell = W.L["Learn Conjure Water or Conjure Food to deliver."], -- (2.8.2) drawn by the status T.Para line (wraps; the console grows)
	invite = W.L["Invite my buyers so we can find each other"], -- (2.9.2) drawn on a full-width T.Pill behind More (T.Box: grows, then wraps)
} end)
Eats.CONSOLE_WORDS = WORDS

local consoles = {} -- every console made (one per holder), redrawn on EATS and SETTINGS

-- a click in combat: refused, the console says so until combat ends
local function refuse(con)
	if not W.InCombat() then return false end
	con.combat = true
	Eats.RefreshConsole()
	return true
end

local function click(con, what)
	if refuse(con) then return end
	-- (2.8.2) no Conjure spell and nothing conjured: Start delivering (and Delivering: off) stay off, the reason shows
	if (what == "signup" or (what == "deliver" and not Eats.Delivering())) and type(Eats.CanDeliver) == "function" and not Eats.CanDeliver() then
		Eats.RefreshConsole()
		return
	end
	if what == "signup" then
		if Eats.SignUp() then Eats.SetDelivering(true) end
	elseif what == "deliver" then
		Eats.SetDelivering(not Eats.Delivering())
	elseif what == "water" or what == "food" then
		Eats.SetReady(what, not Eats.Ready(what))
	elseif what == "invite" and type(Eats.SetInviteOn) == "function" then
		Eats.SetInviteOn(not Eats.InviteOn())
	end
	Eats.RefreshConsole()
end

local function commitFee(con, text)
	if refuse(con) then return end
	local copper = W.ParseMoney(text)
	if copper then Eats.SetFee(copper) end
	Eats.RefreshConsole()
end

local function pill(con, inner, text, what, style, h)
	local b = T.Pill(con, text, style or "dark", inner, h or 40)
	b:SetScript("OnClick", function() Eats.Safe("console " .. what, click, con, what) end)
	b:Hide()
	return b
end

local function build(holder, width)
	local con = T.Card(holder, width, 60, { colour = "card" })
	local inner = width - 2 * PAD
	con.width = width
	con.status = T.Para(con, "sub", "muted", inner)
	-- (2.8.0) "Wuber Eats" at the top left, Delivering on/off as a small pill at the top right
	con.brand = type(Eats.Brand) == "function" and Eats.Brand(con, 18) or CreateFrame("Frame", nil, con)
	con.brand:Hide()
	con.signup = pill(con, inner, WORDS.signup, "signup", "primary")
	con.deliver = pill(con, 120, WORDS.off, "deliver", "dark", 26)
	con.stockLine = T.Para(con, "body", "white", inner) -- (2.8.0) the bags on one line
	con.more = T.Pill(con, WORDS.more, "dark", 72, 24)
	con.more:SetScript("OnClick", function() Eats.Safe("console more", function()
		if refuse(con) then return end
		con.moreOpen = not con.moreOpen
		Eats.RefreshConsole()
	end) end)
	T.Tip(con.more, WORDS.more)
	con.more:Hide()
	con.canMakeLabel = T.Para(con, "sub", "muted", inner, "medium")
	con.canWater = T.Para(con, "sub", "white", inner)
	con.canFood = T.Para(con, "sub", "white", inner)
	con.bagsLabel = T.Para(con, "sub", "muted", inner, "medium")
	con.bagLines = {}
	con.waterLine = T.Para(con, "body", "white", inner)
	con.waterReady = pill(con, inner, WORDS.water, "water")
	con.foodLine = T.Para(con, "body", "white", inner)
	con.foodReady = pill(con, inner, WORDS.food, "food")
	con.feeLabel = T.Para(con, "sub", "muted", inner - 170, "medium") -- (2.8.0) at the left of the fee box
	con.feeCap = T.Para(con, "caption", "muted", inner)
	con.invite = pill(con, inner, WORDS.invite, "invite") -- (2.9.2) behind More: violet while on
	T.Tip(con.invite, WORDS.invite)
	con.fee = T.Field(con, 160, 32, { max = 16, get = function() return W.Money(Eats.Fee()) end,
		onCommit = function(text) Eats.Safe("fee", commitFee, con, text) end })
	con.fee:Hide()
	-- the holders later screens fill (empty and hidden until then)
	for _, name in ipairs(HOLDERS) do
		local f = CreateFrame("Frame", nil, con)
		f:SetSize(inner, 1)
		f:Hide()
		con[name] = f
	end
	-- (E5) the advert pill: the secure overlay over it posts; a click on the pill itself (no overlay: in combat, a wait,
	-- no channel) only says why on the console
	con.advert.pill = T.Pill(con.advert, WORDS.advert, "primary", inner, 40)
	con.advert.pill:SetPoint("TOPLEFT", con.advert, "TOPLEFT", 0, 0)
	con.advert.pill:SetScript("OnClick", function() Eats.Safe("console-advert", function() refuse(con) end) end)
	-- (E5) the title: a label line, its tip says who counted it
	con.title.line = T.Para(con.title, "sub", "glow", inner, "medium")
	con.title:EnableMouse(true)
	con.title:SetScript("OnEnter", function(self)
		if type(Eats.TitleTip) == "function" and type(Eats.TitleName) == "function" then
			T.TipShow(self, Eats.TitleName(Eats.TitleRank()) or "", { Eats.TitleTip() }, "ANCHOR_RIGHT")
		end
	end)
	con.title:SetScript("OnLeave", function(self) T.TipHide(self) end)
	con:Hide()
	return con
end

-- one T.Para line under the last: shown with its text, or hidden; returns the y below it
local function line(con, fs, text, y)
	if not text or text == "" then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", con, "TOPLEFT", PAD, -y)
	fs:SetPoint("TOPRIGHT", con, "TOPRIGHT", -PAD, -y) -- (both sides: the line wraps inside the console)
	local h = fs:SetPara(text)
	fs:Show()
	return y + h + GAP
end

-- a frame (pill, field, holder) under the last, or hidden; returns the y below it
local function place(con, f, shown, y)
	if not shown then
		f:Hide()
		return y
	end
	anchor(f, "TOPLEFT", con, "TOPLEFT", PAD, -y)
	f:Show()
	return y + (tonumber((f:GetHeight())) or 0) + GAP
end

-- the words of a stock row: the item's name (the game's, or "Conjured water" / "Conjured food") and the count or "Ready now"
local function stockLine(s, kind)
	local id = Eats.ITEMS[kind][1]
	for _, r in ipairs(s.rows) do if r.kind == kind then id = r.id end end
	local amount = Eats.StockText(kind)
	local name = Eats.ItemName(id) or ""
	if amount == "" then return name end
	return name .. "  " .. amount
end

-- bag rows ordered highest rank first (water then food), one row per item id in the bags (B3)
local function bagRows(s)
	local out = {}
	for _, kind in ipairs({ "water", "food" }) do
		for i = #(s.rows or {}), 1, -1 do
			local r = s.rows[i]
			if r.kind == kind then out[#out + 1] = r end
		end
	end
	return out
end

-- (E5) console.advert: the pill and why it is muted (Eats.AdvertPlan); shown for a signed-up Mage
local function drawAdvert(con, signed)
	local h = con.advert
	if not (signed and type(Eats.AdvertPlan) == "function") then
		h:Hide()
		return
	end
	local b = h.pill
	local plan, why, wait = Eats.AdvertPlan()
	local label = WORDS.advert
	if not plan then
		if why == "wait" then
			label = W.Lf("Advert %dm", math.max(1, math.ceil((tonumber(wait) or 60) / 60)))
		elseif why == "combat" then
			label = W.L["In combat"]
		elseif why == "channel" then
			label = W.L["No channel"]
		end
	end
	b:SetLabel(label)
	b:SetStyle(plan and "primary" or "dark") -- (2.8.0) gold while it can post: the Mage's main action while waiting
	if not plan then b.label:SetTextColor(T.RGB("muted")) end
	h:SetSize(con.width - 2 * PAD, tonumber((b:GetHeight())) or 40)
	b:Show()
	h:Show()
end

-- (E5) console.title: the Mage's title in the shown language (a label: wraps; the holder takes the line's height)
local function drawTitle(con, signed, shown)
	local h = con.title
	local name = signed and type(Eats.TitleName) == "function" and Eats.TitleName(Eats.TitleRank()) or nil
	if not name then
		h:Hide()
		return
	end
	local fs = h.line
	local tw = con.width - 2 * PAD
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
	fs:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 0)
	fs:SetWidth(tw)
	fs.paraW = tw -- (2.8.0) wraps at the console's own width
	h:SetWidth(tw)
	local lh = fs:SetPara(name)
	fs:Show()
	h:SetSize(con.width - 2 * PAD, math.max(1, lh))
	-- (2.8.0) laid out on every draw, shown only behind More (shown false: hidden, its words ready)
	if shown == false then h:Hide() else h:Show() end
end

-- (2.8.0) the Mage has an order going (one waiting for an answer, or accepted): it goes on top and the rest folds
local function busy()
	if type(Eats.Offers) ~= "function" then return false end
	for _, o in ipairs(Eats.Offers() or {}) do
		if o.state == "waiting" or o.state == "accepted" then return true end
	end
	return false
end

-- (2.8.0, the V4 design) top: "Wuber Eats" and Delivering on/off; an order going: the order, the hand-over and the map
-- first; else the bags on one line, the fee on one row and Advertise deliveries in gold; More: You can make, the cap line
-- and the title (with an order going also the bags, the fee and the advert)
local function draw(con)
	local y = PAD
	local on = Eats.IsOn()
	local signed = on and Eats.SignedUp()
	local s = signed and Eats.Stock() or nil
	local inner = con.width - 2 * PAD
	if not on then
		local state, why = Eats.State()
		y = line(con, con.status, state == "off" and WORDS.off2 or (why == "error" and Eats.CARD_WORDS and Eats.CARD_WORDS.broken) or WORDS.unavailable, y)
	else
		-- (2.8.2) Away pauses Delivering (Eats.PauseReason); a Mage with no Conjure spell is told why she cannot start
		local canDeliver = type(Eats.CanDeliver) ~= "function" or Eats.CanDeliver()
		local why = con.combat and WORDS.combat
			or (Eats.Delivering() and type(Eats.PauseReason) == "function" and Eats.PauseReason() and WORDS.paused)
			or (not Eats.Delivering() and not canDeliver and WORDS.noSpell) or nil
		y = line(con, con.status, why, y)
		con.signup:SetStyle(canDeliver and "primary" or "off")
		con.signup.disabled = (not canDeliver) or nil
	end
	-- the top row
	if on then
		anchor(con.brand, "TOPLEFT", con, "TOPLEFT", PAD, -y)
		con.brand:Show()
	else
		con.brand:Hide()
	end
	local rowH = on and 18 or 0
	if signed then
		con.deliver:SetLabel(Eats.Delivering() and WORDS.on or WORDS.off)
		-- (2.8.2) no Conjure spell and nothing conjured: its click cannot start Delivering, so it looks off, as Start delivering
		local noStart = not Eats.Delivering() and type(Eats.CanDeliver) == "function" and not Eats.CanDeliver()
		con.deliver:SetStyle(Eats.Delivering() and "violet" or (noStart and "off") or "dark")
		con.deliver.disabled = noStart or nil
		T.Tip(con.deliver, (Eats.CARD_WORDS and Eats.CARD_WORDS.mage) or WORDS.on) -- ("Deliver as a Mage")
		T.GrowPill(con.deliver)
		anchor(con.deliver, "TOPRIGHT", con, "TOPRIGHT", -PAD, -(y - 4))
		con.deliver:Show()
		rowH = math.max(rowH, (tonumber((con.deliver:GetHeight())) or 26) - 4)
	else
		con.deliver:Hide()
	end
	if rowH > 0 then y = y + rowH + GAP end
	y = place(con, con.signup, on and not signed, y)
	local going = signed and busy()
	local more = signed and con.moreOpen
	-- the order, the hand-over and the map (filled and sized by their screens)
	if type(Eats.DrawOffers) == "function" then Eats.DrawOffers(con.offer, inner) end
	if type(Eats.DrawHandover) == "function" then Eats.DrawHandover(con.handover, inner) end
	if type(Eats.DrawTrack) == "function" then Eats.DrawTrack(con.track, inner) end
	for _, name in ipairs({ "offer", "handover", "track" }) do
		local f = con[name]
		if f:IsShown() then y = place(con, f, true, y) end
	end
	-- the bags
	local showStock = signed and (not going or more)
	for _, fs in ipairs(con.bagLines) do fs:Hide() end
	con.waterLine:Hide()
	con.foodLine:Hide()
	if showStock and s and not s.byHand then
		con.waterReady:Hide()
		con.foodReady:Hide()
		y = line(con, con.bagsLabel, WORDS.inBags, y)
		local parts = {}
		for _, r in ipairs(bagRows(s)) do parts[#parts + 1] = (Eats.ItemName(r.id) or "") .. "  " .. tostring(r.count) end
		if #parts == 0 then
			parts[1] = stockLine(s, "water")
			parts[2] = stockLine(s, "food")
		end
		y = line(con, con.stockLine, table.concat(parts, " \194\183 "), y)
	elseif showStock and s then
		con.bagsLabel:Hide()
		con.stockLine:Hide()
		y = line(con, con.waterLine, stockLine(s, "water"), y)
		con.waterReady:SetStyle(Eats.Ready("water") and "violet" or "dark")
		y = place(con, con.waterReady, true, y)
		y = line(con, con.foodLine, stockLine(s, "food"), y)
		con.foodReady:SetStyle(Eats.Ready("food") and "violet" or "dark")
		y = place(con, con.foodReady, true, y)
	else
		con.bagsLabel:Hide()
		con.stockLine:Hide()
		con.waterReady:Hide()
		con.foodReady:Hide()
	end
	-- the fee: its label at the left, the box at the right
	if showStock then
		if type(con.fee.Sync) == "function" then con.fee:Sync() end
		anchor(con.fee, "TOPRIGHT", con, "TOPRIGHT", -PAD, -y)
		con.fee:Show()
		con.feeLabel:ClearAllPoints()
		con.feeLabel:SetPoint("TOPLEFT", con, "TOPLEFT", PAD, -(y + 8))
		con.feeLabel:SetPoint("TOPRIGHT", con, "TOPRIGHT", -(PAD + 170), -(y + 8))
		local lh = tonumber(con.feeLabel:SetPara(WORDS.fee)) or 14
		con.feeLabel:Show()
		y = y + math.max((tonumber((con.fee:GetHeight())) or 32), lh + 8) + GAP
	else
		con.feeLabel:Hide()
		con.fee:Hide()
	end
	-- Advertise deliveries (gold while it can post)
	drawAdvert(con, signed and (not going or more))
	if con.advert:IsShown() then y = place(con, con.advert, true, y) end
	-- More
	if signed then T.GrowPill(con.more) end
	y = place(con, con.more, signed, y)
	local wMake, fMake = nil, nil
	if more and Eats.RANKS and type(Eats.CanMake) == "function" then
		local mw = Eats.CanMake("water")
		local mf = Eats.CanMake("food")
		if type(mw) == "number" and mw >= 1 then
			wMake = W.Lf("Water: up to %s", Eats.ItemName(Eats.ITEMS.water[mw]) or "") -- drawn by a T.Para line (wraps; the console grows)
		end
		if type(mf) == "number" and mf >= 1 then
			fMake = W.Lf("Food: up to %s", Eats.ItemName(Eats.ITEMS.food[mf]) or "") -- drawn by a T.Para line (wraps; the console grows)
		end
	end
	y = line(con, con.canMakeLabel, (wMake or fMake) and WORDS.canMake or nil, y)
	y = line(con, con.canWater, wMake, y)
	y = line(con, con.canFood, fMake, y)
	y = line(con, con.feeCap, more and WORDS.feeCap or nil, y)
	-- (2.9.2) Invite my buyers so we can find each other (violet: on)
	local inviteOn = type(Eats.InviteOn) ~= "function" or Eats.InviteOn()
	if more then con.invite:SetStyle(inviteOn and "violet" or "dark") end
	y = place(con, con.invite, more and type(Eats.InviteOn) == "function", y)
	-- the title's place first, then its words: the game wraps a line only once it knows the line's width
	anchor(con.title, "TOPLEFT", con, "TOPLEFT", PAD, -y)
	drawTitle(con, signed, more and true or false)
	if con.title:IsShown() then y = place(con, con.title, true, y) end
	con:SetHeight(math.max(y - GAP + PAD, 2 * PAD))
	con:Show()
end

local function redraw(con)
	if Eats.broken then W.Safe("eats console", draw, con) else Eats.Safe("console", draw, con) end
end

-- the secure overlays follow the pills (UI.SyncSecure does nothing in combat)
local function syncSecure()
	local UI = W.UI
	if type(UI) == "table" and type(UI.SyncSecure) == "function" then pcall(UI.SyncSecure) end
end

-- Eats.Console(holder, width) -> the console for that holder (made once), drawn for the state now; the caller places it
function Eats.Console(holder, width)
	if type(holder) ~= "table" then return nil end
	local con = holder.wuberEatsConsole
	if not con then
		con = build(holder, tonumber(width) or 340)
		holder.wuberEatsConsole = con
		consoles[#consoles + 1] = con
	end
	redraw(con)
	syncSecure()
	return con
end

function Eats.RefreshConsole()
	for _, con in ipairs(consoles) do redraw(con) end
	syncSecure()
end

-- Eats.AdvertTarget() -> the "Advertise deliveries" pill the overlay may lie over now (shown, a plan ready), else nil
function Eats.AdvertTarget()
	if W.InCombat() or type(Eats.AdvertPlan) ~= "function" or not Eats.AdvertPlan() then return nil end
	for _, con in ipairs(consoles) do
		local b = con.advert and con.advert.pill
		if b and b:IsVisible() then return b end
	end
	return nil
end

W.Listen("EATS", function() Eats.RefreshConsole() end)
W.Listen("SETTINGS", function() Eats.RefreshConsole() end)
W.On("PLAYER_REGEN_ENABLED", function()
	local any = false
	for _, con in ipairs(consoles) do
		if con.combat then con.combat, any = nil, true end
	end
	if any then Eats.RefreshConsole() end
end)

---------------------------------------------------------------------------
-- The Mage's offers (console.offer): who, zone, what, fee, Accept and Decline; for an accepted order "Can't reach them".
-- A block of its own: its pill and its words are not the console's above
---------------------------------------------------------------------------
do
local WORDS = W.LWords(function() return {
	accept = W.L["Accept"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	decline = W.L["Decline"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	cantReach = W.L["Can't reach them"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	innMageAt = W.L["Buyer is at an Inn."], -- drawn by a T.Para line on the accepted offer (wraps; the console grows)
	innMageNot = W.L["Buyer is not at an Inn."], -- drawn by a T.Para line on the accepted offer (wraps; the console grows)
	innMageScroll = W.L["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."], -- drawn by a T.Para line on the accepted offer (wraps; the console grows)
	askInn = W.L["Ask to meet at an Inn"], -- drawn on a full-width T.Pill on the accepted offer (T.Box: grows, then wraps)
	askInnWhisper = W.L["To get your order faster, wait at an Inn or in a city and I'll come to you."], -- pre-filled into the Mage's chat edit box (never sent)
	combat = W.L["After combat"], -- drawn by a T.Para line (wraps; the console grows)
} end)

local offerHolders = {} -- every offer holder (cleared on PLAYER_REGEN_ENABLED)
local cancelNotice = nil -- last buyer cancellation notice shown on the Mage's console until the next offer/shift
local cancelSerial = 0

local function para(parent, inner, size, colour, weight)
	return T.Para(parent, size or "sub", colour or "white", inner, weight)
end

local function pill(parent, inner, text, style, fn)
	local b = T.Pill(parent, text, style or "dark", inner, 36)
	b:SetScript("OnClick", function() Eats.Safe("shop-click", fn) end)
	if text ~= "" then T.Tip(b, text) end
	b:Hide()
	return b
end

-- a line (text: a string) or a frame (text: true) under the last one inside holder (x 0), or hidden (false or "");
-- returns the y below it
local function put(holder, f, text, y)
	if text == false or text == "" then
		f:Hide()
		return y
	end
	anchor(f, "TOPLEFT", holder, "TOPLEFT", 0, -y)
	local h
	if type(text) == "string" then
		f:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, -y) -- (both sides: the line wraps inside the card)
		h = f:SetPara(text)
	else
		h = tonumber((f:GetHeight())) or 0
	end
	f:Show()
	return y + h + GAP
end

local function openAskInnChat(buyerName)
	local text = "/w " .. W.Tell(buyerName) .. " " .. WORDS.askInnWhisper
	local cfu = W.Plain(rawget(_G, "ChatFrameUtil"))
	local open = (type(cfu) == "table" and W.Plain(cfu.OpenChat)) or W.Plain(rawget(_G, "ChatFrame_OpenChat"))
	if type(open) == "function" then
		local ok = pcall(open, text, rawget(_G, "DEFAULT_CHAT_FRAME"))
		if ok then return true end
	end
	W.Print(text)
	return false
end

local function buildOffer(holder, inner, slot)
	local f = { slot = slot }
	f.who = para(holder, inner, "body", "white", "medium")
	f.what = para(holder, inner, "sub", "white")
	f.fee = para(holder, inner, "sub", "muted")
	f.state = para(holder, inner, "sub", "muted")
	f.innState = para(holder, inner, "sub", "muted")
	f.innScroll = para(holder, inner, "sub", "white")
	local function on(fn)
		return function()
			if W.InCombat() then
				holder.wuberNote = WORDS.combat
			else
				holder.wuberNote = nil
				local o = f.order
				if o then fn(o) end
			end
			if type(Eats.RefreshConsole) == "function" then Eats.RefreshConsole() end
		end
	end
	-- (2.8.0) Accept in gold and Decline side by side
	local hw = math.floor((inner - GAP) / 2)
	f.accept = pill(holder, hw, WORDS.accept, "primary", on(function(o) Eats.AcceptOrder(o.id) end))
	f.decline = pill(holder, inner - GAP - hw, WORDS.decline, "dark", on(function(o) Eats.DeclineOrder(o.id) end))
	f.askInn = pill(holder, inner, WORDS.askInn, "dark", on(function(o)
		if o.buyerName and o.buyerName ~= "" then openAskInnChat(o.buyerName) end
	end))
	f.reach = pill(holder, inner, WORDS.cantReach, "dark", on(function(o) f.sheet = true end))
	local words = Eats.ORDER_WORDS
	f.again = pill(holder, inner, words.tryAgain, "dark", on(function() f.sheet = false end))
	f.hand = pill(holder, inner, words.handOver, "dark", on(function(o) Eats.CancelOrder(o.id, "h") f.sheet = false end))
	f.stop = pill(holder, inner, words.cancel, "dark", on(function(o) Eats.CancelOrder(o.id, "c") f.sheet = false end))
	return f
end

local OFFER_PARTS = { "who", "what", "fee", "state", "innState", "innScroll", "accept", "decline", "askInn", "reach", "again", "hand", "stop" }

local function drawOffer(holder, f, o, y)
	if f.order and (not o or f.order.id ~= o.id) then f.sheet = false end
	f.order = o
	if not o then
		for _, k in ipairs(OFFER_PARTS) do f[k]:Hide() end
		return y
	end
	local who, what, fee, state = Eats.OfferText(o)
	y = put(holder, f.who, who, y)
	y = put(holder, f.what, what, y)
	y = put(holder, f.fee, fee, y)
	y = put(holder, f.state, state or false, y)
	local waiting, accepted = o.state == "waiting", o.state == "accepted"
	local scrollReady = accepted and type(Eats.HasScrollReady) == "function" and Eats.HasScrollReady() == true
	local innText, scrollText = false, false
	if accepted then
		if o.buyerResting == true then
			innText = WORDS.innMageAt
			if scrollReady and type(Eats.BuyerInGroup) == "function" and Eats.BuyerInGroup(o) then scrollText = WORDS.innMageScroll end
		elseif o.buyerResting == false then
			innText = WORDS.innMageNot
		end
	end
	y = put(holder, f.innState, innText, y)
	y = put(holder, f.innScroll, scrollText, y)
	if waiting then
		local yy = put(holder, f.accept, true, y)
		anchor(f.decline, "TOPRIGHT", holder, "TOPRIGHT", 0, -y)
		f.decline:Show()
		y = math.max(yy, y + (tonumber((f.decline:GetHeight())) or 36) + GAP)
	else
		f.accept:Hide()
		f.decline:Hide()
	end
	-- (2.8.0) put shows on nil, so the sheet's flag is made a real true/false: before, Try again, Hand over and Cancel
	-- showed from the moment of Accept (f.sheet nil), not only after "Can't reach them"
	local sheet = (accepted and f.sheet == true) and true or false
	y = put(holder, f.askInn, accepted and scrollReady and o.buyerResting ~= true and not sheet, y)
	y = put(holder, f.reach, accepted and not sheet, y)
	y = put(holder, f.again, sheet, y)
	y = put(holder, f.hand, sheet, y)
	y = put(holder, f.stop, sheet, y)
	return y
end

-- Eats.DrawOffers(holder, inner): the Mage's live offers in console.offer (shown and sized; hidden when there are none).
-- Waiting offers are drawn first so an unanswered buyer always gets Accept/Decline even with 4 accepted orders (E2).
local ensureControlGained
function Eats.DrawOffers(holder, inner)
	if type(holder) ~= "table" then return end
	if not holder.wuberTracked then
		holder.wuberTracked = true
		offerHolders[#offerHolders + 1] = holder
	end
	holder.wuberOffers = holder.wuberOffers or {}
	local slots = holder.wuberOffers
	local raw = Eats.IsOn() and Eats.Offers() or {}
	local list = {}
	for _, o in ipairs(raw) do if o.state == "waiting" then list[#list + 1] = o end end
	for _, o in ipairs(raw) do if o.state ~= "waiting" then list[#list + 1] = o end end
	local y = 0
	if #list > 0 then
		local fn = W.Plain(rawget(_G, "UnitOnTaxi"))
		if type(fn) == "function" then
			local okT, onT = pcall(fn, "player")
			if okT and W.Plain(onT) == true then ensureControlGained() end
		end
	end
	for i = 1, math.max(#slots, #list) do
		if list[i] and not slots[i] then slots[i] = buildOffer(holder, inner, i) end
		if slots[i] then y = drawOffer(holder, slots[i], list[i], y) end
	end
	if not Eats.IsOn() or not (type(Eats.Delivering) == "function" and Eats.Delivering()) then
		cancelNotice = nil
	end
	holder.wuberNoteLine = holder.wuberNoteLine or para(holder, inner, "sub", "muted")
	local noteText = Eats.IsOn() and ((#list > 0 and holder.wuberNote) or (#list == 0 and cancelNotice)) or false
	y = put(holder, holder.wuberNoteLine, noteText, y)
	if #list == 0 and not noteText then
		holder:Hide()
		return
	end
	holder:SetHeight(math.max(1, y - GAP))
	holder:Show()
end

W.Listen("EATS", function(ev, id, why)
	if ev == "ended" then
		if why == "bcancel" then
			local o = type(Eats.Order) == "function" and Eats.Order(id) or nil
			if o and o.role == "mage" then
				cancelNotice = W.L["The buyer cancelled the order"] -- drawn by a T.Para line (wraps; the console grows)
				cancelSerial = cancelSerial + 1
				local serial = cancelSerial
				if W.After then
					W.After(15, function()
						if cancelSerial == serial then
							cancelNotice = nil
							if Eats.IsOn() and type(Eats.RefreshConsole) == "function" then
								Eats.Safe("cancel-fade", Eats.RefreshConsole)
							end
						end
					end)
				end
			end
		else
			cancelNotice = nil
		end
	elseif ev == "offer" or ev == "accepted" or ev == "off" or ev == "clear"
		or (ev == "delivering" and not (type(Eats.Delivering) == "function" and Eats.Delivering())) then
		cancelNotice = nil
	end
end)
W.On("GROUP_ROSTER_UPDATE", function()
	if Eats.IsOn() and #offerHolders > 0 and type(Eats.RefreshConsole) == "function" then
		Eats.Safe("offers-roster", Eats.RefreshConsole)
	end
end)
-- BAG_UPDATE_COOLDOWN fires on every global cooldown, so redraw only when the scroll's ready state really changed.
local lastScrollReady = nil
local function refreshOffersScroll()
	if not (Eats.IsOn() and #offerHolders > 0 and type(Eats.RefreshConsole) == "function") then return end
	local ready = type(Eats.HasScrollReady) == "function" and Eats.HasScrollReady() == true or false
	if ready == lastScrollReady then return end
	lastScrollReady = ready
	Eats.Safe("offers-scroll", Eats.RefreshConsole)
end
local controlGainedWired = false
ensureControlGained = function()
	if controlGainedWired then return end
	controlGainedWired = true
	W.On("PLAYER_CONTROL_GAINED", refreshOffersScroll)
end
W.On("BAG_UPDATE_DELAYED", refreshOffersScroll)
W.On("BAG_UPDATE_COOLDOWN", refreshOffersScroll)
W.On("PLAYER_CONTROL_LOST", function()
	ensureControlGained()
	refreshOffersScroll()
end)
W.On("PLAYER_REGEN_ENABLED", function()
	local anyOffer = false
	for _, h in ipairs(offerHolders) do
		if h.wuberNote == WORDS.combat then h.wuberNote, anyOffer = nil, true end
	end
	if anyOffer and Eats.IsOn() and type(Eats.RefreshConsole) == "function" then
		Eats.Safe("offers-combat", Eats.RefreshConsole)
	end
end)
end
