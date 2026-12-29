-- Module: UI.Eats.Handover
-- Purpose: Wuber Eats (2.6.0), the hand-over on screen. The Mage's console (console.handover, Eats.DrawHandover): the
--   by-hand line "Right-click %s's portrait, then Trade.", a tick per ordered row the trade window can read, Open trade
--   on proven builds only (design U6: shown only when Eats.TradeOpenable(), lit when the target is the order's buyer,
--   "Get close first" while the range is not plainly known (U5), InitiateTrade only inside the button's own click,
--   through W.Try("trade-open")), and the refused trade (U8: "The game refused the trade", Try again / Cancel). The
--   buyer's strip under the order status (Eats.DrawStrip): "Type %s" with the fee and "I got it" while the order is
--   on its way; after a delivery this client saw, the stars (1-5, an optional tag) and "Order again". Every line wraps
--   (T.Para) and every button is a full-width T.Pill; every button refuses in combat ("After combat"). (2.9.2) The Mage's
--   Invite <buyer> (while the buyer is not in the group: Eats.InviteBuyer) and Target <buyer> (while the target is not the
--   buyer; the secure overlay WuberEatsTargetButton of UI.Secure lies over it out of combat: Eats.TargetPill,
--   Eats.TargetMacro "/target <buyer>", Eats.TargetClicked). Eats.InviteBlock and Eats.InviteBuyer live in Eats/Track.lua
--   (loaded before this file).
-- API: Eats.DrawHandover, Eats.DrawStrip, Eats.HANDOVER_WORDS, Eats.TargetPill, Eats.TargetMacro, Eats.TargetClicked, Eats.PortalPill
-- Internals: shownPill, drawPortal, portalHint, WORDS, TAG_WORDS, GAP, READY, WAIT, made, mages, plainCall, refresh, mageOrder, targetIsBuyer, inRange, put, pill, buildMage,
--   openClick, buildStrip, starRow, paintStars, againWhy
--   (2.9.9) s.askFee: the fee "Order again" was told is asked now; it is on the button and the most the next press orders at.
--   Before that the button says none and stands for the fee just paid.
-- Uses: UI.Kit, Eats.Core, Eats.Switch, Eats.Portals, Eats.Net, Eats.Order, Eats.Handover, Eats.PortalRun
-- Later: UI.Secure (WuberEatsTargetButton), UI.Eats.Console (calls Eats.DrawHandover for console.handover), UI.Eats.Shop (calls Eats.DrawStrip under the
--   buyer's status)
-- Events: listens PLAYER_TARGET_CHANGED, PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/eats/stars_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Handover", { "UI.Kit", "Eats.Core", "Eats.Switch", "Eats.Portals", "Eats.Net", "Eats.Order", "Eats.Handover", "Eats.PortalRun" })
if not Eats.ENABLED then return end
local T = W.Theme
local now = W.Mod("UI.Kit").now

local GAP = 8
local FEE_HOLD = 0.6 -- s after "the fee has changed" in which Order again does nothing: the second press of a double-click
local made = {} -- every Mage hand-over and buyer strip made (their combat notes go when combat ends)
local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " -- a ticked row (the game's own ready-check tick)
local WAIT = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:0|t " -- a row not in the trade yet

local WORDS = W.LWords(function() return {
	open = W.L["Open trade"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	close = W.L["Get close first"], -- drawn by a T.Para line (wraps; the console grows)
	refused = W.L["The game refused the trade"], -- drawn by a T.Para line (wraps; the console grows)
	got = W.L["I got it"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	prompt = W.L["Rate your delivery"], -- drawn by a T.Para line (wraps; the card grows)
	tap = W.L["Tap a star"], -- drawn by a T.Para line (wraps; the card grows)
	thanks = W.L["Thanks for rating"], -- drawn by a T.Para line (wraps; the card grows)
	feeFirst = W.L["Take the fee first, then open the portal."], -- drawn by a T.Para line (wraps; the console grows)
	traded = W.L["The trade went through. Open the portal."], -- drawn by a T.Para line (wraps; the console grows)
	needGroup = W.L["The portal only works for your group. Invite them first."], -- drawn by a T.Para line (wraps; the console grows)
	needRune = W.L["You need a Rune of Portals."], -- drawn by a T.Para line (wraps; the console grows)
	portalUp = W.L["The portal is open. Waiting for them to arrive."], -- drawn by a T.Para line (wraps; the console grows)
	portalGone = W.L["The portal has closed. Open it again, or press Done."], -- drawn by a T.Para line (wraps; the console grows)
	done = W.L["Done"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	again = W.L["Order again"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	combat = W.L["After combat"], -- drawn by a T.Para line (wraps; the card or console grows)
} end)
local mages = {} -- (2.9.2) every Mage hand-over made (the Target pill the secure overlay lies over)
-- the rating's optional tags (Eats.TAGS: the t message's tag id)
local TAG_WORDS = W.LWords(function() return {
	[1] = W.L["Quick delivery"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	[2] = W.L["Friendly Mage"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
} end)
Eats.HANDOVER_WORDS = WORDS

-- the Mage's accepted order the hand-over is about (open trade, else targeted buyer, else oldest), else nil
-- (kind "food": Wuber Eats' console; "portal": Drive's Portals card; nil: either)
local function mageOrder(kind)
	if type(Eats.ActiveOrder) == "function" then return Eats.ActiveOrder(kind) end
	for _, o in ipairs(Eats.Offers(kind)) do
		if o.state == "accepted" then return o end
	end
	return nil
end

local function plainCall(name, ...)
	local f = W.Plain(rawget(_G, name))
	if type(f) ~= "function" then return nil end
	local ok, a, b = pcall(f, ...)
	if not ok then return nil end
	return W.Plain(a), W.Plain(b)
end

-- the target is the order's buyer (the name the game gives, as a key)
local function targetIsBuyer(o)
	local name, realm = plainCall("UnitName", "target")
	if type(name) ~= "string" or name == "" then return false end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	return W.Key(name) == o.buyer
end

-- in trade range, plainly (an error, nil or a secret value is "not known": design U5)
local function inRange()
	return plainCall("CheckInteractDistance", "target", 2) == true
end

-- a line (text: a string) or a frame (text: true) under the last one inside parent (x 0), or hidden; returns the y below
local function put(parent, f, text, y)
	if not text or text == "" then
		f:Hide()
		return y
	end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
	local h
	if type(text) == "string" then
		f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -y) -- (both sides: the line wraps inside its parent)
		h = f:SetPara(text)
	else
		h = tonumber((f:GetHeight())) or 0
	end
	f:Show()
	return y + h + GAP
end

local function pill(parent, inner, text, style, where, fn)
	local b = T.Pill(parent, text, style or "dark", inner, 36)
	b:SetScript("OnClick", function() Eats.Safe(where, fn) end)
	T.Tip(b, text)
	b:Hide()
	return b
end

local function refresh()
	if type(Eats.RefreshConsole) == "function" then Eats.RefreshConsole() end
	if type(Eats.RefreshCard) == "function" then Eats.RefreshCard() end
end

---------------------------------------------------------------------------
-- The Mage (console.handover)
---------------------------------------------------------------------------

-- the Open trade click (the Mage's own): the only place Eats calls InitiateTrade, and only on a proven build
local function openClick(h)
	if W.InCombat() then
		h.note = WORDS.combat
		refresh()
		return
	end
	h.note = nil
	local o = mageOrder(h.kind)
	if not (o and Eats.TradeOpenable() and targetIsBuyer(o)) then
		refresh()
		return
	end
	W.Try("trade-open", InitiateTrade, "target")
	refresh()
end

local function buildMage(holder, inner)
	local h = { inner = inner, ticks = {} }
	h.byHand = T.Para(holder, "sub", "white", inner)
	for i = 1, Eats.EATS.MAX_STACKS do h.ticks[i] = T.Para(holder, "sub", "muted", inner) end
	h.open = pill(holder, inner, WORDS.open, "primary", "open-trade", function() openClick(h) end)
	h.close = T.Para(holder, "sub", "muted", inner)
	h.refused = T.Para(holder, "sub", "white", inner, "medium")
	local ow = Eats.ORDER_WORDS
	h.again = pill(holder, inner, ow.tryAgain, "dark", "refused-again", function()
		if W.InCombat() then h.note = WORDS.combat elseif h.id then Eats.ClearRefused(h.id) end
		refresh()
	end)
	h.cancel = pill(holder, inner, ow.cancel, "dark", "refused-cancel", function()
		if W.InCombat() then h.note = WORDS.combat elseif h.id then Eats.ClearRefused(h.id) Eats.CancelOrder(h.id, "c") end
		refresh()
	end)
	-- (2.9.2) Invite <buyer> (fallback when auto-invite was off, refused or declined) and Target <buyer> (backed by the
	-- secure overlay WuberEatsTargetButton out of combat: "/target <buyer>", never calls TargetUnit)
	h.invite = pill(holder, inner, "", "dark", "eats-invite", function()
		if W.InCombat() then h.note = WORDS.combat elseif h.id then h.note = nil Eats.InviteBuyer(h.id) end
		refresh()
	end)
	h.target = pill(holder, inner, "", "dark", "eats-target", function()
		if W.InCombat() then h.note = WORDS.combat end -- (out of combat the secure overlay takes the click)
		refresh()
	end)
	-- a portal order: what to do next, "Portal to <city>" (backed by the secure overlay WuberEatsPortalButton) and Done
	h.portalLine = T.Para(holder, "sub", "gold", inner, "medium")
	h.portal = pill(holder, inner, "", "primary", "eats-portal", function()
		if W.InCombat() then h.note = WORDS.combat end -- (out of combat the secure overlay takes the click)
		refresh()
	end)
	h.done = pill(holder, inner, WORDS.done, "dark", "eats-portal-done", function()
		if W.InCombat() then h.note = WORDS.combat elseif h.id then h.note = nil Eats.PortalDone(h.id) end
		refresh()
	end)
	h.note = nil
	h.noteLine = T.Para(holder, "sub", "muted", inner)
	h.others = {}
	for i = 1, 4 do h.others[i] = T.Para(holder, "sub", "muted", inner) end
	holder.wuberHandover = h
	made[#made + 1] = h
	mages[#mages + 1] = h
	return h
end

-- the Mage's next step of a portal order, in words
local function portalHint(o)
	local _, why = Eats.PortalMacro()
	if Eats.PortalOpen(o.id) then return WORDS.portalUp end
	if why == "group" then return WORDS.needGroup end
	if why == "rune" then return WORDS.needRune end
	if Eats.PortalOpened(o.id) then return WORDS.portalGone end
	return Eats.Traded(o.id) and WORDS.traded or WORDS.feeFirst
end

local function drawPortal(holder, h, o, y)
	local p = Eats.PortalOrder(o)
	y = put(holder, h.portalLine, p and portalHint(o) or nil, y)
	if p then
		local label = Eats.PortalText(p)
		h.portal:SetLabel(label)
		T.Tip(h.portal, label)
		h.portal:SetStyle((Eats.PortalMacro() and not Eats.PortalOpen(o.id)) and "primary" or "dark")
	end
	y = put(holder, h.portal, p ~= nil, y)
	return put(holder, h.done, p ~= nil and Eats.PortalOpened(o.id), y)
end

-- Eats.DrawHandover(holder, inner): the hand-over of the Mage's accepted order in console.handover (shown and sized
-- here), hidden when there is none; kind: "food" (Wuber Eats' console, the default) or "portal" (Drive)
function Eats.DrawHandover(holder, inner, kind)
	if type(holder) ~= "table" then return end
	local h = holder.wuberHandover or buildMage(holder, tonumber(inner) or 300)
	h.kind = kind or "food"
	local o = Eats.IsOn() and mageOrder(h.kind) or nil
	if not o then
		h.id, h.lit = nil, false
		holder:Hide()
		return
	end
	h.id = o.id
	local y = 0
	y = put(holder, h.byHand, not Eats.Traded(o.id) and Eats.ByHandText(o) or nil, y)
	-- (2.9.2) Invite <buyer> while the buyer is not in the group (shown when an invite can go, or only combat is in the way)
	local who = W.ShowName(tostring(o.buyerName or "?"), "rider", "as")
	local block = "order"
	if type(Eats.InviteBlock) == "function" then block = Eats.InviteBlock(o.id) end
	local showInvite = block == nil or block == "combat"
	if showInvite then
		local label = W.Lf("Invite %s", who) -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
		h.invite:SetLabel(label)
		T.Tip(h.invite, label)
	end
	y = put(holder, h.invite, showInvite, y)
	-- (2.9.2) Target <buyer> while the target is not the buyer (WuberEatsTargetButton lies over it out of combat)
	local showTarget = not targetIsBuyer(o) and type(o.buyerName) == "string" and o.buyerName ~= ""
	if showTarget then
		local label = W.Lf("Target %s", who) -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
		h.target:SetLabel(label)
		T.Tip(h.target, label)
	end
	y = put(holder, h.target, showTarget, y)
	y = drawPortal(holder, h, o, y)
	local ticks = Eats.TradeTicks(o.id)
	for i, fs in ipairs(h.ticks) do
		local r = o.rows[i]
		y = put(holder, fs, (ticks and r) and ((ticks[i] and READY or WAIT) .. Eats.RowsText({ r })) or nil, y)
	end
	local openable = Eats.TradeOpenable()
	h.lit = openable and targetIsBuyer(o) or false
	if openable then
		h.open:SetStyle(h.lit and "primary" or "dark") -- (2.8.0) gold: the main action of the screen
		h.open:SetAlpha(h.lit and 1 or 0.6)
	end
	y = put(holder, h.open, openable, y)
	y = put(holder, h.close, (h.lit and not inRange()) and WORDS.close or nil, y)
	local refused = Eats.Refused(o.id)
	y = put(holder, h.refused, refused and WORDS.refused or nil, y)
	y = put(holder, h.again, refused, y)
	y = put(holder, h.cancel, refused, y)
	y = put(holder, h.noteLine, h.note, y)
	local others = {}
	for _, x in ipairs(Eats.Offers(h.kind)) do
		if x.state == "accepted" and x.id ~= o.id then others[#others + 1] = x end
	end
	for i, fs in ipairs(h.others) do
		y = put(holder, fs, others[i] and Eats.ByHandText(others[i]) or nil, y)
	end
	holder:SetHeight(math.max(1, y - GAP))
	holder:Show()
end

---------------------------------------------------------------------------
-- The buyer (the strip under the order status)
---------------------------------------------------------------------------

local function paintStars(s, n)
	for i, st in ipairs(s.stars) do
		st.fill:SetShown(i <= n)
		st.outline:SetShown(i > n)
	end
end

local function starRow(s, inner)
	local row = CreateFrame("Frame", nil, s)
	row:SetSize(inner, 40)
	s.stars = {}
	for i = 1, 5 do
		local st = CreateFrame("Button", nil, row)
		st:SetSize(38, 38)
		st:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * 42, -1)
		st.fill = T.Icon(st, "star", 30, "glow", "ARTWORK")
		st.fill:SetPoint("CENTER", st, "CENTER")
		st.outline = T.Icon(st, "star_outline", 30, "muted", "ARTWORK")
		st.outline:SetPoint("CENTER", st, "CENTER")
		st.fill:Hide()
		st:RegisterForClicks("LeftButtonUp")
		st:SetScript("OnClick", function() Eats.Safe("eats-star", function()
			if W.InCombat() then s.note = WORDS.combat refresh() return end
			if s.id then Eats.Rate(s.id, i, s.tag) end
			refresh()
		end) end)
		T.Tip(st, W.Plural(i, "%d star", "%d stars"))
		s.stars[i] = st
	end
	row:Hide()
	return row
end

-- the line for a refused Order again (Eats.PlaceOrder's why), in the order sheet's own words
local function againWhy(why, secs)
	if why == "combat" then return WORDS.combat end
	if why == "live" then return W.L["You already have an order"] end -- drawn by a T.Para line (wraps; the card grows)
	if why == "wait" then return W.Lf("Wait %d s before ordering again", tonumber(secs) or 30) end -- drawn by a T.Para line (wraps)
	if why == "limit" then return W.L["Too many orders. Try again in a few minutes."] end -- drawn by a T.Para line (wraps)
	if why == "zone" then return W.L["The game didn't say which zone you're in"] end -- drawn by a T.Para line (wraps)
	if why == "mage" then return W.L["That Mage isn't delivering any more"] end -- drawn by a T.Para line (wraps)
	if why == "here" then return W.L["You're already there"] end -- drawn by a T.Para line (wraps)
	if why == "send" then return W.L["Orders aren't getting through on this client"] end -- drawn by a T.Para line (wraps)
	if why == "fee" then return W.L["Their price has just changed."] end -- drawn by a T.Para line (wraps)
	return nil
end

local function buildStrip(holder, inner)
	local s = CreateFrame("Frame", nil, holder)
	s:SetSize(inner, 1)
	s.typeLine = T.Para(s, "body", "gold", inner, "medium") -- (2.8.0) "Type 50s" in gold: what the buyer does next
	s.portalLine = T.Para(s, "body", "white", inner, "medium") -- a portal order: it is open, click it
	s.warnLine = T.Para(s, "sub", "red", inner)
	s.got = pill(s, inner, WORDS.got, "primary", "eats-got", function()
		if W.InCombat() then s.note = WORDS.combat elseif s.id then s.note = nil Eats.GotIt(s.id) end
		refresh()
	end)
	s.prompt = T.Para(s, "body", "white", inner, "medium")
	s.tap = T.Para(s, "caption", "muted", inner)
	s.tags = {}
	for _, tag in ipairs(Eats.TAGS) do
		s.tags[tag] = pill(s, inner, TAG_WORDS[tag] or "", "dark", "eats-tag", function()
			if W.InCombat() then s.note = WORDS.combat else s.tag = (s.tag ~= tag) and tag or nil end
			refresh()
		end)
	end
	s.row = starRow(s, inner)
	-- (2.8.0) the optional tags wait behind More (the stars and Order again are the screen)
	s.more = T.Pill(s, W.L["More"], "dark", 72, 24)
	s.more:SetScript("OnClick", function() Eats.Safe("eats-more", function()
		if W.InCombat() then s.note = WORDS.combat else s.moreOpen = not s.moreOpen end
		refresh()
	end) end)
	T.Tip(s.more, W.L["More"])
	s.more:Hide()
	s.again = pill(s, inner, WORDS.again, "primary", "eats-again", function()
		if W.InCombat() then s.note = WORDS.combat refresh() return end
		local o = s.id and Eats.Order(s.id)
		if not o or (s.feeTill and now() < s.feeTill) then return end
		local id, why, secs = Eats.PlaceOrder(o.mage, o.rows, s.askFee or tonumber(o.fee) or 0)
		if why == "fee" then s.askFee, s.feeTill = secs, now() + FEE_HOLD end
		s.note = (not id) and againWhy(why, secs) or nil
		refresh()
	end)
	s.noteLine = T.Para(s, "sub", "muted", inner)
	s:Hide()
	holder.wuberStrip = s
	made[#made + 1] = s
	return s
end

-- Eats.DrawStrip(holder, o, y) -> the y below the strip: the buyer's hand-over strip for the order o (Eats.Order's
-- copy) placed at y inside holder; o nil (or nothing to show) hides it and returns y
function Eats.DrawStrip(holder, o, y)
	if type(holder) ~= "table" then return y end
	local s = holder.wuberStrip or buildStrip(holder, tonumber((holder:GetWidth())) or 300)
	y = tonumber(y) or 0
	if type(o) ~= "table" or o.role ~= "buyer" or not Eats.IsOn() then
		s:Hide()
		return y
	end
	if s.id ~= o.id then s.id, s.tag, s.note, s.moreOpen, s.askFee, s.feeTill = o.id, nil, nil, nil, nil, nil end
	local yy = 0
	local rated = Eats.Rated(o.id)
	if o.state == "accepted" then
		local warn, notMage
		if type(Eats.TradeWarning) == "function" then warn, notMage = Eats.TradeWarning(o.id) end
		yy = put(s, s.typeLine, not notMage and not Eats.Traded(o.id) and Eats.ByHandText(o) or nil, yy) -- (never "Type 50s" under somebody else's trade)
		yy = put(s, s.warnLine, warn, yy)
		local portal = Eats.PortalOrder(o)
		yy = put(s, s.portalLine, (portal and Eats.PortalOpen(o.id)) and W.Lf("Your portal to %s is open. Click it within a minute.", Eats.PortalCity(portal)) or nil, yy) -- drawn by a T.Para line (wraps; the card grows)
		yy = put(s, s.got, not portal or Eats.PortalOpened(o.id), yy) -- (a portal: nothing to have got before it opened)
	else
		s.portalLine:Hide()
		s.typeLine:Hide()
		s.warnLine:Hide()
		s.got:Hide()
	end
	local stars = o.state == "delivered" and Eats.Seen(o.id) ~= nil
	yy = put(s, s.prompt, stars and (rated and WORDS.thanks or WORDS.prompt) or nil, yy)
	s.tap:Hide() -- (2.8.0) the stars say it themselves
	if stars then paintStars(s, rated or 0) end
	yy = put(s, s.row, stars, yy)
	if stars then
		local text = s.askFee and (WORDS.again .. " \194\183 " .. W.Money(s.askFee)) or WORDS.again
		if text ~= s.againText then s.againText = text s.again:SetLabel(text) T.Tip(s.again, text) end
	end
	yy = put(s, s.again, stars, yy)
	-- (2.8.0) More (before a rating): the optional tags, picked before the star
	local canTag = stars and not rated
	if canTag then T.GrowPill(s.more) end
	yy = put(s, s.more, canTag, yy)
	for _, tag in ipairs(Eats.TAGS) do
		local b = s.tags[tag]
		if canTag and s.moreOpen then b:SetStyle(s.tag == tag and "violet" or "dark") end
		yy = put(s, b, canTag and s.moreOpen and true or false, yy)
	end
	yy = put(s, s.noteLine, s.note, yy)
	if yy <= 0 then
		s:Hide()
		return y
	end
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
	s:SetHeight(yy - GAP)
	s:Show()
	return y + yy
end

-- the shown pill of that name ("target" | "portal") on a console or card of the Mage's, and the order it is for; else nil
local function shownPill(name)
	if W.InCombat() or not Eats.IsOn() then return nil end
	for _, h in ipairs(mages) do
		local o = h.id and mageOrder(h.kind) or nil
		if o and h.id == o.id and h[name]:IsVisible() then return h[name], o end
	end
	return nil
end

-- Eats.TargetPill() -> (2.9.2) the shown "Target <buyer>" pill the secure overlay may lie over now (out of combat), else nil
function Eats.TargetPill()
	local b, o = shownPill("target")
	if not b or targetIsBuyer(o) then return nil end
	return b
end

-- Eats.PortalPill() -> the shown "Portal to <city>" pill the secure overlay may lie over now (the cast can go), else nil
function Eats.PortalPill()
	local b = shownPill("portal")
	return b and Eats.PortalMacro() and b or nil
end

-- Eats.TargetMacro() -> (2.9.2) "/target <buyer>" for the Mage's order, set only in the overlay's own click; nil when the
-- name could break the line
function Eats.TargetMacro()
	if W.InCombat() then return nil end
	local _, o = shownPill("target")
	o = o or mageOrder()
	local name = o and W.Plain(o.buyerName)
	if type(name) ~= "string" or name == "" or #name > 60 or name:find("^%s") or name:find("[%c|;/\\%[%]]") then return nil end
	return "/target " .. name
end

-- Eats.TargetClicked(armed): (2.9.2) called from WuberEatsTargetButton's PostClick so a combat click over the overlay
-- shows "After combat" on the Mage's hand-over, matching the pill underneath
function Eats.TargetClicked(armed)
	if not armed and W.InCombat() then
		for _, h in ipairs(mages) do
			local o = h.id and mageOrder(h.kind) or nil
			if o and h.id == o.id then h.note = WORDS.combat end
		end
	end
	refresh()
end

W.On("PLAYER_TARGET_CHANGED", function()
	if Eats.IsOn() and mageOrder() and type(Eats.RefreshConsole) == "function" then Eats.RefreshConsole() end
end)
W.On("PLAYER_REGEN_ENABLED", function()
	local any = false
	for _, x in ipairs(made) do
		if x.note == WORDS.combat then x.note, any = nil, true end
	end
	if any and Eats.IsOn() then Eats.Safe("handover-combat", refresh) end
end)
