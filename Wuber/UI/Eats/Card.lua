-- Module: UI.Eats.Card
-- Purpose: The Wuber Eats card on Ride home (the Eats design, "Answer 1" A and B; Q2 A: a card, no fourth tab): three
--   states that do not take orders: unavailable (greyed: "Wuber Eats is unavailable on this client" or "... (it hit an
--   error)", one plain reason, a Details line with the login probe's answers), off ("Wuber Eats is off (Settings)") and
--   hidden (the card setting WuberDB.eatsCard = false: no card); and the working card (on): "Thirsty? A Mage can bring
--   it." with how many Mages deliver, a tap opens the buyer's screens (UI.Eats.Shop: list, sheet, status) inside the
--   card; a Mage also gets "Deliver as a Mage" (the Mage console, UI.Eats.Console, inside the card). With Eats on the
--   card shows only when there is something to do: Mages delivering, an order, the "Orders aren't getting through"
--   line (design U2, with Details), or the player is a Mage. Every line wraps (T.Para) and the card grows to hold it:
--   no typed width on a translated label. Ride home places it through Eats.HomeSlot (one guarded line).
-- API: Eats.HomeCard, Eats.HomeSlot, Eats.RefreshCard, Eats.OpenMage, Eats.CARD_WORDS
-- Internals: WORDS, REASON, PAD, GAP, cards, wantMage, buildOn, build, line, detailsText, draw, drawOn, redraw, relayout, slot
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

local WORDS = W.LWords(function() return {
	unavailable = W.L["Wuber Eats is unavailable on this client"], -- drawn by a T.Para line (wraps; the card grows)
	broken = W.L["Wuber Eats is unavailable on this client (it hit an error)"], -- drawn by a T.Para line (wraps; the card grows)
	off = W.L["Wuber Eats is off (Settings)"], -- drawn by a T.Para line (wraps; the card grows)
	details = W.L["Details"], -- drawn by a T.Para line (wraps; the card grows)
	title = W.L["Thirsty? A Mage can bring it."], -- drawn by a T.Para line (wraps; the card grows)
	mage = W.L["Deliver as a Mage"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	start = W.L["Start delivering"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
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
	card.tap:SetScript("OnClick", function() Eats.Safe("card-tap", function()
		if W.InCombat() then card.note = WORDS.combat else card.note, card.isOpen = nil, not card.isOpen end
		Eats.RefreshCard()
	end) end)
	card.tap:Hide()
	T.Tip(card.tap, WORDS.title)
	card.mageBtn = T.Pill(card, WORDS.mage, "dark", inner, 36)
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
	T.Tip(card.mageBtn, WORDS.mage)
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
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
	f:SetHeight(h)
	f:Show()
	return y + h + GAP
end

local function hideOn(card)
	for _, k in ipairs({ "tap", "offTap", "mageBtn", "shopHolder", "conHolder", "noteLine" }) do
		if card[k] then card[k]:Hide() end
	end
end

-- the working card (Eats on): nothing to do = no card
local function drawOn(card)
	local couriers = type(Eats.Couriers) == "function" and Eats.Couriers() or {}
	local n = 0
	local stack = Eats.TUNE.stackSize or 20
	for _, c in ipairs(couriers) do
		local stock = c.water == "r" or c.food == "r" or (tonumber(c.water) or 0) >= stack or (tonumber(c.food) or 0) >= stack
		local mto = Eats.RANKS and ((tonumber(c.maxWater) or 0) > 0 or (tonumber(c.maxFood) or 0) > 0)
		if stock or mto then n = n + 1 end
	end
	local order = type(Eats.MyOrder) == "function" and Eats.MyOrder() or nil
	local dismissed = card.shop and card.shop.st and card.shop.st.dismissed
	local showOrder = order and (order.state == "waiting" or order.state == "accepted" or order.id ~= dismissed)
	local silentText = type(Eats.SilentText) == "function" and Eats.SilentText() or nil
	-- (a Mage sees "Deliver as a Mage" once signed up, carrying conjured food/water, or opened from Settings)
	local isMage = type(Eats.IsMage) == "function" and Eats.IsMage() and (Eats.SignedUp() or not Eats.Stock().byHand or card.mageOpen)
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
	if card.offTap then card.offTap:Hide() end
	local y = PAD
	local top = y
	y = line(card, card.title, WORDS.title, y)
	local count = n > 0 and W.Plural(n, "%d Mage delivering", "%d Mages delivering") or nil -- drawn by a T.Para line (wraps; the card grows)
	y = line(card, card.reason, count, y)
	card.tap:ClearAllPoints()
	card.tap:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -top + PAD)
	card.tap:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, -top + PAD)
	card.tap:SetHeight(math.max(1, y - top))
	card.tap:Show()
	y = line(card, card.detailsLabel, silentText, y)
	y = line(card, card.details, silentText and detailsText(nil) or nil, y)
	local shopH = 0
	if (card.isOpen or showOrder) and type(Eats.ShopDraw) == "function" then
		shopH = Eats.ShopDraw(card, card.shopHolder, card.inner) or 0
	end
	y = place(card, card.shopHolder, shopH, y)
	if isMage then
		local startMode = not (type(Eats.Delivering) == "function" and Eats.Delivering()) and not card.mageOpen
		local label = startMode and WORDS.start or WORDS.mage
		card.mageBtn:SetLabel(label)
		T.Tip(card.mageBtn, label)
		y = place(card, card.mageBtn, tonumber((card.mageBtn:GetHeight())) or 36, y)
	else
		card.mageBtn:Hide()
	end
	local conH = 0
	if isMage and card.mageOpen and type(Eats.Console) == "function" then
		local con = Eats.Console(card.conHolder, card.inner)
		if con then
			con:ClearAllPoints()
			con:SetPoint("TOPLEFT", card.conHolder, "TOPLEFT", 0, 0)
			conH = tonumber((con:GetHeight())) or 0
		end
	end
	y = place(card, card.conHolder, conH, y)
	y = line(card, card.noteLine, card.note, y)
	card:SetAlpha(1)
	card:SetHeight(y - GAP + PAD)
	card:Show()
end

local function draw(card)
	local state, why = Eats.CardState(), nil
	if state == "unavailable" then state, why = Eats.State() end
	if state == "on" then
		drawOn(card)
		return
	end
	hideOn(card)
	if state ~= "unavailable" and state ~= "off" then
		card:Hide() -- hidden (the card setting)
		return
	end
	if card.offTap then card.offTap:Hide() end
	local y = PAD
	if state == "off" then
		y = line(card, card.title, WORDS.off, y)
		y = line(card, card.reason, nil, y)
		y = line(card, card.detailsLabel, nil, y)
		y = line(card, card.details, nil, y)
		card:SetAlpha(1)
		if not card.offTap then
			card.offTap = CreateFrame("Button", nil, card)
			card.offTap:RegisterForClicks("LeftButtonUp")
			card.offTap:SetScript("OnClick", function() Eats.Safe("card-off-tap", function()
				local ui = W.UI
				if type(ui) == "table" and type(ui.OpenSettings) == "function" then ui.OpenSettings("eats") end
			end) end)
			T.Tip(card.offTap, WORDS.off)
		end
		card.offTap:ClearAllPoints()
		card.offTap:SetAllPoints(card)
		card.offTap:Show()
	else
		y = line(card, card.title, why == "error" and WORDS.broken or WORDS.unavailable, y)
		y = line(card, card.reason, why ~= "error" and REASON[why] or nil, y)
		y = line(card, card.detailsLabel, WORDS.details, y)
		y = line(card, card.details, detailsText(why), y)
		card:SetAlpha(0.6) -- greyed: nothing on it can be used
	end
	card:SetHeight(y - GAP + PAD)
	card:Show()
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

-- the card placed on Ride home at (x, y) in content; returns the room it takes (its height and a gap; 0 when there is
-- no card) and the card when it shows
local function slot(content, width, x, y)
	local card = Eats.HomeCard(content, width)
	if not (card and card:IsShown()) then return 0, nil end
	card.onHome = true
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

W.Listen("EATS", function() Eats.RefreshCard() end)
W.Listen("SETTINGS", function() Eats.RefreshCard() end)
