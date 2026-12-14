-- Module: UI.Eats.Console
-- Purpose: The Mage console of Wuber Eats (2.6.0): sign-up, Delivering on/off, the stock rows (counts from the bags, or
--   the Water ready / Food ready toggles when no conjured id was found, design U1), the fee box, and five empty, named
--   holder frames later screens fill (console.offer, console.handover, console.track, console.advert, console.title).
--   Fit rule from the start: every label is a T.Para line (wraps, the console grows) or a full-width T.Pill (T.Box bound);
--   no typed width on a translated label. Every button refuses in combat ("After combat").
-- API: Eats.Console, Eats.RefreshConsole, Eats.CONSOLE_WORDS, Eats.AdvertTarget
-- Internals: WORDS, PAD, GAP, HOLDERS, consoles, build, line, place, stockLine, bagRows, refuse, click, commitFee, draw,
--   redraw, drawAdvert, drawTitle, syncSecure
-- (2.6.0, E5) console.advert holds the "Advertise deliveries" pill (the secure overlay WuberEatsAdvertButton lies over it
-- and posts only on the Mage's own click; the pill says why it is muted: "Advert %dm", "In combat", "No channel");
-- console.title holds the Mage's title (a label: wraps) with its tip "Counted by the Mage's own Wuber."; console.track
-- is filled by Eats.DrawTrack, which lives in UI/Eats/Tracker.lua.
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Mage
-- Later: UI.Eats.Card (the console inside the Ride home card for a Mage), UI.Eats.Shop (Eats.DrawOffers fills
--   console.offer), Eats.Handover / Track / Advert / Titles (fill the other holders)
-- Events: listens Listen EATS, Listen SETTINGS, PLAYER_REGEN_ENABLED; fires (none)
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
local HOLDERS = { "offer", "handover", "track", "advert", "title" }

local WORDS = W.LWords(function() return {
	signup = W.L["Start delivering"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	on = W.L["Delivering: on"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	off = W.L["Delivering: off"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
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
} end)
Eats.CONSOLE_WORDS = WORDS

local consoles = {} -- every console made (one per holder), redrawn on EATS and SETTINGS
local redraw, syncSecure

-- a click in combat: refused, the console says so until combat ends
local function refuse(con)
	if not W.InCombat() then return false end
	con.combat = true
	Eats.RefreshConsole()
	return true
end

local function click(con, what)
	if refuse(con) then return end
	if what == "signup" then
		if Eats.SignUp() then Eats.SetDelivering(true) end
	elseif what == "deliver" then
		Eats.SetDelivering(not Eats.Delivering())
	elseif what == "water" or what == "food" then
		Eats.SetReady(what, not Eats.Ready(what))
	end
	Eats.RefreshConsole()
end

local function commitFee(con, text)
	if refuse(con) then return end
	local copper = W.ParseMoney(text)
	if copper then Eats.SetFee(copper) end
	Eats.RefreshConsole()
end

local function pill(con, inner, text, what)
	local b = T.Pill(con, text, "dark", inner, 40)
	b:SetScript("OnClick", function() Eats.Safe("console " .. what, click, con, what) end)
	b:Hide()
	return b
end

local function build(holder, width)
	local con = T.Card(holder, width, 60, { colour = "card" })
	local inner = width - 2 * PAD
	con.width = width
	con.status = T.Para(con, "sub", "muted", inner)
	con.signup = pill(con, inner, WORDS.signup, "signup")
	con.deliver = pill(con, inner, WORDS.off, "deliver")
	con.canMakeLabel = T.Para(con, "sub", "muted", inner, "medium")
	con.canWater = T.Para(con, "sub", "white", inner)
	con.canFood = T.Para(con, "sub", "white", inner)
	con.bagsLabel = T.Para(con, "sub", "muted", inner, "medium")
	con.bagLines = {}
	con.waterLine = T.Para(con, "body", "white", inner)
	con.waterReady = pill(con, inner, WORDS.water, "water")
	con.foodLine = T.Para(con, "body", "white", inner)
	con.foodReady = pill(con, inner, WORDS.food, "food")
	con.feeLabel = T.Para(con, "sub", "muted", inner, "medium")
	con.feeCap = T.Para(con, "caption", "muted", inner)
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
	con.advert.pill = T.Pill(con.advert, WORDS.advert, "dark", inner, 40)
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
	con:HookScript("OnShow", function(self)
		if self._dirty then
			self._dirty = nil
			redraw(self)
			syncSecure()
		end
	end)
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
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", con, "TOPLEFT", PAD, -y)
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
	b:SetStyle("dark")
	if not plan then b.label:SetTextColor(T.RGB("muted")) end
	h:SetSize(con.width - 2 * PAD, tonumber((b:GetHeight())) or 40)
	b:Show()
	h:Show()
end

-- (E5) console.title: the Mage's title in the shown language (a label: wraps; the holder takes the line's height)
local function drawTitle(con, signed)
	local h = con.title
	local name = signed and type(Eats.TitleName) == "function" and Eats.TitleName(Eats.TitleRank()) or nil
	if not name then
		h:Hide()
		return
	end
	local fs = h.line
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
	fs:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 0)
	local lh = fs:SetPara(name)
	fs:Show()
	h:SetSize(con.width - 2 * PAD, math.max(1, lh))
	h:Show()
end

local function draw(con)
	local y = PAD
	local on = Eats.IsOn()
	local signed = on and Eats.SignedUp()
	local s = signed and Eats.Stock() or nil
	if not on then
		local state, why = Eats.State()
		y = line(con, con.status, state == "off" and WORDS.off2 or (why == "error" and Eats.CARD_WORDS and Eats.CARD_WORDS.broken) or WORDS.unavailable, y)
	else
		y = line(con, con.status, con.combat and WORDS.combat or nil, y)
	end
	y = place(con, con.signup, on and not signed, y)
	if signed then
		con.deliver:SetLabel(Eats.Delivering() and WORDS.on or WORDS.off)
		con.deliver:SetStyle(Eats.Delivering() and "violet" or "dark")
	end
	y = place(con, con.deliver, signed, y)
	local wMake, fMake = nil, nil
	if signed and Eats.RANKS and type(Eats.CanMake) == "function" then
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
	for _, fs in ipairs(con.bagLines) do fs:Hide() end
	if signed and s and not s.byHand then
		con.waterReady:Hide()
		con.foodReady:Hide()
		local rows = bagRows(s)
		y = line(con, con.bagsLabel, WORDS.inBags, y)
		if #rows > 0 then
			con.waterLine:Hide()
			con.foodLine:Hide()
			for i, r in ipairs(rows) do
				local fs = con.bagLines[i]
				if not fs then
					fs = T.Para(con, "body", "white", con.width - 2 * PAD)
					con.bagLines[i] = fs
				end
				y = line(con, fs, (Eats.ItemName(r.id) or "") .. "  " .. tostring(r.count), y)
			end
		else
			y = line(con, con.waterLine, stockLine(s, "water"), y)
			y = line(con, con.foodLine, stockLine(s, "food"), y)
		end
	else
		con.bagsLabel:Hide()
		y = line(con, con.waterLine, signed and stockLine(s, "water") or nil, y)
		if signed then con.waterReady:SetStyle(Eats.Ready("water") and "violet" or "dark") end
		y = place(con, con.waterReady, signed and s.byHand, y)
		y = line(con, con.foodLine, signed and stockLine(s, "food") or nil, y)
		if signed then con.foodReady:SetStyle(Eats.Ready("food") and "violet" or "dark") end
		y = place(con, con.foodReady, signed and s.byHand, y)
	end
	y = line(con, con.feeLabel, signed and WORDS.fee or nil, y)
	y = line(con, con.feeCap, signed and WORDS.feeCap or nil, y)
	if signed and type(con.fee.Sync) == "function" then con.fee:Sync() end
	y = place(con, con.fee, signed, y)
	-- (UI.Eats.Handover) the hand-over of an accepted order fills console.handover: shown and sized there, else hidden
	if type(Eats.DrawHandover) == "function" then Eats.DrawHandover(con.handover, con.width - 2 * PAD) end
	-- (UI.Eats.Shop) the Mage's offers fill console.offer: shown and sized there, hidden when there are none
	if type(Eats.DrawOffers) == "function" then Eats.DrawOffers(con.offer, con.width - 2 * PAD) end
	-- (E5) the buyer's pin on an accepted order, the advert pill, the title
	if type(Eats.DrawTrack) == "function" then Eats.DrawTrack(con.track, con.width - 2 * PAD) end
	drawAdvert(con, signed)
	drawTitle(con, signed)
	-- (the holders keep their place under the fee; a later screen shows and sizes them)
	for _, name in ipairs(HOLDERS) do
		local f = con[name]
		if f:IsShown() then y = place(con, f, true, y) end
	end
	con:SetHeight(math.max(y - GAP + PAD, 2 * PAD))
	con:Show()
end

redraw = function(con)
	if Eats.broken then W.Safe("eats console", draw, con) else Eats.Safe("console", draw, con) end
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
	con._dirty = nil
	redraw(con)
	return con
end

-- the secure overlays follow the pills (UI.SyncSecure does nothing in combat)
syncSecure = function()
	local UI = W.UI
	if type(UI) == "table" and type(UI.SyncSecure) == "function" then pcall(UI.SyncSecure) end
end

function Eats.RefreshConsole()
	local any = false
	for _, con in ipairs(consoles) do
		if con:IsVisible() then
			con._dirty = nil
			redraw(con)
			any = true
		else
			con._dirty = true
		end
	end
	if any then syncSecure() end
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
