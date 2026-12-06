-- Module: UI.Eats.Shop
-- Purpose: Wuber Eats (2.6.0), the buyer's screens inside the Ride home card and the Mage's offers on the console. The
--   buyer: the Mage list (Mages with stock ready: name, zone or "In your zone", title rank as a number, fee), the order
--   sheet (conjured water and food by the stack, 6 stacks at most = one trade, the cap shown), the promise line "Your
--   Mage comes to you. Your spot is shared with them until the order ends.", Order, then the order status (waiting,
--   accepted, declined, no answer, cancelled) with Cancel. The Mage: each offer on console.offer (who, zone, what,
--   fee) with Accept / Decline, and for an accepted order "Can't reach them": the sheet Try again / Hand over to another
--   Mage / Cancel (the Mage's only). Fit rule from the start: every label is a T.Para line (wraps, the card grows) or a
--   full-width T.Pill (T.Box bound); no typed width on a translated label. Every button refuses in combat.
-- API: Eats.ShopDraw, Eats.DrawOffers, Eats.SHOP_WORDS
-- Internals: WORDS, NOTE, MAX_ROWS, MAX_OFFERS, buildShop, para, pill, put, listed, total, rowLabel, drawList, drawSheet,
--   drawStatus, act, buildOffer, drawOffer, offerAct
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Mage, Eats.Order, UI.Eats.Card, UI.Eats.Console
-- Later: (none)
-- Events: (none: UI.Eats.Card and UI.Eats.Console redraw on EATS and call in here)
-- Standalone: no
-- Test: tests/eats/shop_layout_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Shop", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net", "Eats.Mage", "Eats.Order",
	"UI.Eats.Card", "UI.Eats.Console" })
if not Eats.ENABLED then return end
local T = W.Theme
local OrderMod = W.Mod("Eats.Order")

local GAP = 8
local MAX_ROWS = 6   -- Mages listed at most
local MAX_OFFERS = 4 -- offers drawn at most on the console (3 waiting and an accepted one)

local WORDS = W.LWords(function() return {
	none = W.L["No Mages are delivering right now"], -- drawn by a T.Para line (wraps; the card grows)
	here = W.L["In your zone"], -- glued into the Mage row's full-width T.Pill (T.Box: grows, then wraps)
	promise = W.L["Your Mage comes to you. Your spot is shared with them until the order ends."], -- drawn by a T.Para line (wraps; the card grows)
	cap = W.L["Up to 6 stacks (one trade)"], -- drawn by a T.Para line (wraps; the card grows)
	add = W.L["Add a stack"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	sub = W.L["Take a stack off"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	order = W.L["Order"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	back = W.L["Back"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	cancel = W.L["Cancel"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	combat = W.L["After combat"], -- drawn by a T.Para line (wraps; the card grows)
	accept = W.L["Accept"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	decline = W.L["Decline"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	cantReach = W.L["Can't reach them"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
} end)
Eats.SHOP_WORDS = WORDS

-- the line under the Order button when an order is refused (Eats.PlaceOrder's why)
local function note(why, secs)
	if why == "combat" then return WORDS.combat end
	if why == "live" then return W.L["You already have an order"] end -- drawn by a T.Para line (wraps; the card grows)
	if why == "wait" then return W.Lf("Wait %d s before ordering again", tonumber(secs) or 30) end -- drawn by a T.Para line (wraps)
	if why == "limit" then return W.L["Too many orders. Try again in a few minutes."] end -- drawn by a T.Para line (wraps)
	if why == "zone" then return W.L["The game didn't say which zone you're in"] end -- drawn by a T.Para line (wraps)
	if why == "mage" then return W.L["That Mage isn't delivering any more"] end -- drawn by a T.Para line (wraps)
	return nil
end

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
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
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

-- the Mages with stock ready (water or food, a count or ready by hand)
local function listed()
	local out = {}
	for _, c in ipairs(Eats.Couriers()) do
		local any = (c.water == "r" or (tonumber(c.water) or 0) > 0) or (c.food == "r" or (tonumber(c.food) or 0) > 0)
		if any then out[#out + 1] = c end
	end
	return out
end
Mod.listed = listed

local function has(c, kind)
	local v = c and c[kind]
	return v == "r" or (tonumber(v) or 0) > 0
end

local function rowLabel(c)
	local where = c.sameZone and WORDS.here or OrderMod.zoneName(c.map) or "?"
	-- (E5) the Mage's title in this client's language (Eats.Titles, guarded); the rank number until it is there
	local title = type(Eats.TitleName) == "function" and Eats.TitleName(tonumber(c.rank) or 0) or nil
	return tostring(c.name) .. " \194\183 " .. where .. " \194\183 " .. (title or W.Lf("Rank %d", tonumber(c.rank) or 0))
		.. " \194\183 " .. W.Money(c.fee or 0)
end

---------------------------------------------------------------------------
-- The buyer (inside the card)
---------------------------------------------------------------------------

local function buildShop(card, holder, inner)
	local sh = { holder = holder, inner = inner, st = { mode = "list", water = 0, food = 0 }, rows = {} }
	local st = sh.st
	local function redraw() if type(Eats.RefreshCard) == "function" then Eats.RefreshCard() end end
	local function act(fn)
		return function()
			if W.InCombat() then
				st.note = WORDS.combat
				redraw()
				return
			end
			st.note = nil
			fn()
			redraw()
		end
	end
	sh.total = function() return st.water + st.food end
	sh.empty = para(holder, inner, "sub", "muted")
	for i = 1, MAX_ROWS do
		sh.rows[i] = pill(holder, inner, "", "dark", act(function()
			local c = sh.shownMages and sh.shownMages[i]
			if not c then return end
			st.mode, st.mage, st.water, st.food = "sheet", c.key, 0, 0
		end))
	end
	sh.head = para(holder, inner, "body", "white", "medium")
	sh.waterLine = para(holder, inner)
	sh.addWater = pill(holder, inner, WORDS.add, "dark", act(function() if sh.total() < Eats.EATS.MAX_STACKS then st.water = st.water + 1 end end))
	sh.subWater = pill(holder, inner, WORDS.sub, "dark", act(function() if st.water > 0 then st.water = st.water - 1 end end))
	sh.foodLine = para(holder, inner)
	sh.addFood = pill(holder, inner, WORDS.add, "dark", act(function() if sh.total() < Eats.EATS.MAX_STACKS then st.food = st.food + 1 end end))
	sh.subFood = pill(holder, inner, WORDS.sub, "dark", act(function() if st.food > 0 then st.food = st.food - 1 end end))
	sh.cap = para(holder, inner, "caption", "muted")
	sh.promise = para(holder, inner, "sub", "white")
	sh.order = pill(holder, inner, WORDS.order, "violet", act(function()
		local rows = {}
		if st.water > 0 then rows[#rows + 1] = { item = "w", stacks = st.water } end
		if st.food > 0 then rows[#rows + 1] = { item = "f", stacks = st.food } end
		local id, why, secs = Eats.PlaceOrder(st.mage, rows)
		if id then
			st.mode, st.water, st.food = "list", 0, 0 -- (the status shows while the order is the latest)
		else
			st.note = note(why, secs)
		end
	end))
	sh.back = pill(holder, inner, WORDS.back, "dark", act(function()
		local o = Eats.MyOrder()
		if o then st.dismissed = o.id end
		st.mode = "list"
	end))
	sh.status = para(holder, inner, "body", "white", "medium")
	sh.what = para(holder, inner, "sub", "muted")
	sh.cancel = pill(holder, inner, WORDS.cancel, "dark", act(function()
		local o = Eats.MyOrder()
		if o then Eats.CancelOrder(o.id) end
	end))
	sh.note = para(holder, inner, "sub", "muted")
	card.shop = sh
	return sh
end

local function hideAll(sh)
	for _, k in ipairs({ "empty", "head", "waterLine", "addWater", "subWater", "foodLine", "addFood", "subFood", "cap",
		"promise", "order", "back", "status", "what", "cancel", "note" }) do sh[k]:Hide() end
	for _, r in ipairs(sh.rows) do r:Hide() end
end

local function drawList(sh, y)
	local list = listed()
	sh.shownMages = {}
	y = put(sh.holder, sh.empty, #list == 0 and WORDS.none or false, y)
	for i = 1, MAX_ROWS do
		local c = list[i]
		local r = sh.rows[i]
		if c then
			sh.shownMages[i] = c
			r:SetLabel(rowLabel(c))
			T.Tip(r, rowLabel(c))
			y = put(sh.holder, r, true, y)
		else
			r:Hide()
		end
	end
	return y
end

local function kindLine(kind, n)
	local name = kind == "water" and W.L["Conjured water"] or W.L["Conjured food"] -- drawn in the sheet's T.Para stack line (wraps; the card grows)
	return name .. " \195\151 " .. tostring(n)
end

local function drawSheet(sh, y)
	local st = sh.st
	local c = nil
	for _, x in ipairs(Eats.Couriers()) do if x.key == st.mage then c = x end end
	if not c then
		st.mode = "list"
		st.note = W.L["That Mage isn't delivering any more"] -- drawn by the shop's T.Para note line (wraps)
		return drawList(sh, y)
	end
	local h = sh.holder
	y = put(h, sh.head, tostring(c.name) .. " \194\183 " .. W.Money(c.fee or 0), y)
	y = put(h, sh.waterLine, has(c, "water") and kindLine("water", st.water) or false, y)
	y = put(h, sh.addWater, has(c, "water"), y) -- (stays: a 7th stack is refused, the cap line says why)
	y = put(h, sh.subWater, has(c, "water") and st.water > 0, y)
	y = put(h, sh.foodLine, has(c, "food") and kindLine("food", st.food) or false, y)
	y = put(h, sh.addFood, has(c, "food"), y)
	y = put(h, sh.subFood, has(c, "food") and st.food > 0, y)
	y = put(h, sh.cap, WORDS.cap, y)
	y = put(h, sh.promise, WORDS.promise, y)
	y = put(h, sh.order, sh.total() > 0, y)
	y = put(h, sh.back, true, y)
	return y
end

local function drawStatus(sh, o, y)
	local h = sh.holder
	y = put(h, sh.status, Eats.StatusText(o) or "", y)
	y = put(h, sh.what, Eats.RowsText(o.rows), y)
	-- (E5) the map with the Mage pin on an accepted order (UI.Eats.Tracker, guarded)
	if type(Eats.TrackerDraw) == "function" then y = Eats.TrackerDraw(h, sh.inner, y) end
	-- (UI.Eats.Handover) the hand-over strip under the status: "Type 50s", I got it, the stars
	if type(Eats.DrawStrip) == "function" then y = Eats.DrawStrip(h, o, y) or y end
	local live = o.state == "waiting" or o.state == "accepted"
	y = put(h, sh.cancel, live, y)
	y = put(h, sh.back, (not live), y)
	return y
end

-- Eats.ShopDraw(card, holder, inner) -> the height the buyer's screens take in holder (0: nothing)
function Eats.ShopDraw(card, holder, inner)
	local sh = card.shop or buildShop(card, holder, inner)
	local st = sh.st
	hideAll(sh)
	if type(Eats.DrawStrip) == "function" then Eats.DrawStrip(holder, nil) end -- (UI.Eats.Handover: hidden unless the status draws it)
	local y = 0
	local o = Eats.MyOrder()
	if o and (o.state == "waiting" or o.state == "accepted" or o.id ~= st.dismissed) then
		y = drawStatus(sh, o, y)
	elseif st.mode == "sheet" then
		y = drawSheet(sh, y)
	else
		st.mode = "list"
		y = drawList(sh, y)
	end
	y = put(holder, sh.note, st.note or false, y)
	return math.max(0, y - GAP)
end

---------------------------------------------------------------------------
-- The Mage (console.offer)
---------------------------------------------------------------------------

local function buildOffer(holder, inner, slot)
	local f = { slot = slot }
	f.who = para(holder, inner, "body", "white", "medium")
	f.what = para(holder, inner, "sub", "white")
	f.fee = para(holder, inner, "sub", "muted")
	f.state = para(holder, inner, "sub", "muted")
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
	f.accept = pill(holder, inner, WORDS.accept, "violet", on(function(o) Eats.AcceptOrder(o.id) end))
	f.decline = pill(holder, inner, WORDS.decline, "dark", on(function(o) Eats.DeclineOrder(o.id) end))
	f.reach = pill(holder, inner, WORDS.cantReach, "dark", on(function(o) f.sheet = true end))
	local words = Eats.ORDER_WORDS
	f.again = pill(holder, inner, words.tryAgain, "dark", on(function() f.sheet = false end))
	f.hand = pill(holder, inner, words.handOver, "dark", on(function(o) Eats.CancelOrder(o.id, "h") f.sheet = false end))
	f.stop = pill(holder, inner, words.cancel, "dark", on(function(o) Eats.CancelOrder(o.id, "c") f.sheet = false end))
	return f
end

local OFFER_PARTS = { "who", "what", "fee", "state", "accept", "decline", "reach", "again", "hand", "stop" }

local function drawOffer(holder, f, o, y)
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
	y = put(holder, f.accept, waiting, y)
	y = put(holder, f.decline, waiting, y)
	y = put(holder, f.reach, accepted and not f.sheet, y)
	y = put(holder, f.again, accepted and f.sheet, y)
	y = put(holder, f.hand, accepted and f.sheet, y)
	y = put(holder, f.stop, accepted and f.sheet, y)
	return y
end

-- Eats.DrawOffers(holder, inner): the Mage's live offers in console.offer (shown and sized; hidden when there are none)
function Eats.DrawOffers(holder, inner)
	if type(holder) ~= "table" then return end
	holder.wuberOffers = holder.wuberOffers or {}
	local slots = holder.wuberOffers
	local list = Eats.IsOn() and Eats.Offers() or {}
	local y = 0
	for i = 1, MAX_OFFERS do
		if list[i] and not slots[i] then slots[i] = buildOffer(holder, inner, i) end
		if slots[i] then y = drawOffer(holder, slots[i], list[i], y) end
	end
	holder.wuberNoteLine = holder.wuberNoteLine or para(holder, inner, "sub", "muted")
	y = put(holder, holder.wuberNoteLine, (#list > 0 and holder.wuberNote) or false, y)
	if #list == 0 then
		holder:Hide()
		return
	end
	holder:SetHeight(math.max(1, y - GAP))
	holder:Show()
end
