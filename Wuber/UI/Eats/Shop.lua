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
-- Internals: WORDS, NOTE, MAX_ROWS, made, offerHolders, cancelNotice, openAskInnChat, lastScrollReady, refreshOffersScroll, buildShop, para, pill, stepper, rankRow, put, listed, has, canMake,
--   offers, kindChoices, pickedIndex, drawKind, drawPortals, sheetFee, drawMore, marks, mark, rowLabel, drawList, drawSheet, drawStatus, buildOffer, drawOffer
--   (2.9.9) sh.fee: the fee Order has shown long enough to be read, by ReadPrice of UI.Kit: the most a press orders at;
--   sh.said[Mage key]: the same for the fee on her row, handed over when the player picks her
-- Uses: UI.Kit, Eats.Core, Eats.Switch, Eats.Items, Eats.Portals, Eats.Net, Eats.Mage, Eats.Order, UI.Eats.Card, UI.Eats.Console
-- Later: (none)
-- Events: listens Listen EATS, On PLAYER_REGEN_ENABLED, On GROUP_ROSTER_UPDATE, On BAG_UPDATE_DELAYED, On BAG_UPDATE_COOLDOWN, On PLAYER_CONTROL_GAINED, On PLAYER_CONTROL_LOST; fires (none)
-- Standalone: no
-- Test: tests/eats/shop_layout_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Shop", { "UI.Kit", "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Portals", "Eats.Net", "Eats.Mage", "Eats.Order",
	"UI.Eats.Card", "UI.Eats.Console" })
if not Eats.ENABLED then return end
local T = W.Theme
local OrderMod = W.Mod("Eats.Order")
local KitMod = W.Mod("UI.Kit")

local GAP = 8
local MAX_ROWS = 6   -- Mages listed at most
local FEE_HOLD = 0.6 -- s after "the fee has changed" in which Order does nothing: the second press of a double-click
local STEP_W, STEP_H = 120, 30 -- (2.8.0) the compact stepper at the right of a stack row
-- (2.8.0) one point, the old ones cleared first
local function anchor(f, ...)
	f:ClearAllPoints()
	f:SetPoint(...)
end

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
	water = W.L["Water"], -- drawn by a T.Para heading (wraps; the card grows)
	food = W.L["Food"], -- drawn by a T.Para heading (wraps; the card grows)
	best = W.L["Best for your level"], -- drawn by a T.Para caption (wraps; the card grows)
	mageBest = W.L["This Mage's best"], -- drawn by a T.Para caption (wraps; the card grows)
	ready = W.L["Ready now"], -- drawn by a T.Para caption (wraps; the card grows)
	mto = W.L["Made to order"], -- drawn by a T.Para caption (wraps; the card grows)
	oldMage = W.L["This Mage hasn't said what they can make."], -- drawn by a T.Para sub line (wraps; the card grows)
	stronger = W.L["Stronger"], -- drawn on a half-width T.Pill (T.Box: wraps to 2 lines)
	weaker = W.L["Weaker"], -- drawn on a half-width T.Pill (T.Box: wraps to 2 lines)
	more = W.L["More"], -- (2.8.0) drawn on a small T.Pill (T.GrowPill: grows)
	change = W.L["Change Mage"], -- (2.8.0) drawn on a full-width T.Pill under More (T.Box: grows, then wraps)
	innBuyerWait = W.L["Faster delivery: wait at an Inn or in a city."], -- drawn by a T.Para line on the accepted order card (wraps; the card grows)
	innBuyerAt = W.L["You're at an Inn: your Mage can reach you fast."], -- drawn by a T.Para line on the accepted order card (wraps; the card grows)
	innBuyerFlight = W.L["Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready."], -- drawn by a T.Para line on the accepted order card (wraps; the card grows)
	innMageAt = W.L["Buyer is at an Inn."], -- drawn by a T.Para line on the accepted offer (wraps; the console grows)
	innMageNot = W.L["Buyer is not at an Inn."], -- drawn by a T.Para line on the accepted offer (wraps; the console grows)
	innMageScroll = W.L["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."], -- drawn by a T.Para line on the accepted offer (wraps; the console grows)
	askInn = W.L["Ask to meet at an Inn"], -- drawn on a full-width T.Pill on the accepted offer (T.Box: grows, then wraps)
	askInnWhisper = W.L["To get your order faster, wait at an Inn or in a city and I'll come to you."], -- pre-filled into the Mage's chat edit box (never sent)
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
	if why == "here" then return W.L["You're already there"] end -- drawn by a T.Para line (wraps)
	if why == "send" then return W.L["Orders aren't getting through on this client"] end -- drawn by a T.Para line (wraps)
	if why == "fee" then return W.L["Their price has just changed."] end -- drawn by a T.Para line (wraps)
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

-- compact stack stepper: [ - ]  count  [ + ] (option b; 2.8.0: STEP_W wide at the right of the stack's row)
local function stepper(parent, inner, onSub, onAdd)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(STEP_W, STEP_H)
	local sub = T.Pill(row, "-", "dark", 42, STEP_H)
	sub:SetPoint("LEFT", row, "LEFT", 0, 0)
	sub:SetScript("OnClick", function() Eats.Safe("shop-click", onSub) end)
	T.Tip(sub, WORDS.sub)
	local add = T.Pill(row, "+", "dark", 42, STEP_H)
	add:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	add:SetScript("OnClick", function() Eats.Safe("shop-click", onAdd) end)
	T.Tip(add, WORDS.add)
	local val = T.Text(row, "body", "white", "CENTER", "medium")
	val:SetPoint("LEFT", sub, "RIGHT", 2, 0)
	val:SetPoint("RIGHT", add, "LEFT", -2, 0)
	val:SetText("0")
	row.sub, row.add, row.val = sub, add, val
	function row.SetValue(self, n, canSub, canAdd)
		self.val:SetText(tostring(n))
		self.sub:SetActive(canSub)
		self.add:SetActive(canAdd)
	end
	row:Hide()
	return row
end

-- side-by-side Stronger / Weaker pills for rank stepping
local function rankRow(parent, inner, onStronger, onWeaker)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(inner, 36)
	local hw = math.floor((inner - GAP) / 2)
	local stronger = T.Pill(row, WORDS.stronger, "dark", hw, 36)
	stronger:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	stronger:SetScript("OnClick", function() Eats.Safe("shop-click", onStronger) end)
	T.Tip(stronger, WORDS.stronger)
	local weaker = T.Pill(row, WORDS.weaker, "dark", inner - GAP - hw, 36)
	weaker:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
	weaker:SetScript("OnClick", function() Eats.Safe("shop-click", onWeaker) end)
	T.Tip(weaker, WORDS.weaker)
	row.stronger, row.weaker = stronger, weaker
	row:Hide()
	return row
end

-- (2.8.0 release fix) while the buyer's screens draw: every line and control shown, as { top, bottom } in the holder
-- (UI.Eats.Card hands them to Eats.HomeReveal, which scrolls Ride home's list so its edges fall between lines)
local marks = nil
local function mark(top, bottom)
	if marks then marks[#marks + 1] = { top, bottom } end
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
	mark(y, y + h)
	return y + h + GAP
end

-- (2.8.0) a line at the left of a stack row (room for the stepper at the right); returns the y below it
local function putLeft(holder, fs, text, y)
	if not text or text == "" then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
	fs:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -(STEP_W + GAP), -y)
	local h = fs:SetPara(text)
	fs:Show()
	mark(y, y + h)
	return y + h
end

local function has(c, kind)
	local v = c and c[kind]
	return v == "r" or (tonumber(v) or 0) >= (Eats.TUNE.stackSize or 20)
end

local function canMake(c, kind)
	if not (Eats.RANKS and c) then return false end
	local m = kind == "water" and c.maxWater or c.maxFood
	return type(m) == "number" and m > 0
end

local function offers(c, kind)
	return has(c, kind) or canMake(c, kind)
end

-- the Mages the buyer can order from: stock ready, or (D3) 2.6.1 Mages who can conjure to order;
-- ordered by: can make buyer's best first, then same zone, then lower fee, then newest beacon
local function listed()
	local out = {}
	for _, c in ipairs(Eats.Couriers()) do
		if offers(c, "water") or offers(c, "food") or Eats.CourierHasPortal(c) then out[#out + 1] = c end
	end
	if Eats.RANKS and #out > 1 then
		local lv = Eats.MyLevel()
		local bestW = lv and Eats.BestRank("water", lv) or nil
		local bestF = lv and Eats.BestRank("food", lv) or nil
		local function bestScore(c)
			if not lv then return 0 end
			local s = 0
			if bestW and type(c.maxWater) == "number" and c.maxWater >= bestW.rank then s = s + 1 end
			if bestF and type(c.maxFood) == "number" and c.maxFood >= bestF.rank then s = s + 1 end
			return s
		end
		table.sort(out, function(a, b)
			local sa, sb = bestScore(a), bestScore(b)
			if sa ~= sb then return sa > sb end
			local za, zb = a.sameZone == true, b.sameZone == true
			if za ~= zb then return za end
			local fa, fb = a.fee or 0, b.fee or 0
			if fa ~= fb then return fa < fb end
			if a.age ~= b.age then return a.age < b.age end
			return a.key < b.key
		end)
	end
	return out
end
Mod.listed = listed

local function rowLabel(c)
	local where = c.sameZone and WORDS.here or OrderMod.zoneName(c.map) or "?"
	-- (2.8.0) name, zone and fee: the title is on the order screen, under the name
	return W.ShowName(tostring(c.name), "mage", "as") .. " \194\183 " .. where .. " \194\183 " .. W.Money(c.fee or 0)
		.. (Eats.CourierHasPortal(c) and (" \194\183 " .. W.Lf("Portals: %s", Eats.PortalCities(c.portals))) or "") -- glued into the Mage row's full-width T.Pill (T.Box: grows, then wraps)
end

-- (E5) the Mage's title in this client's language (Eats.Titles, guarded); the rank number until it is there
local function titleOf(c)
	local title = type(Eats.TitleName) == "function" and Eats.TitleName(tonumber(c.rank) or 0) or nil
	return title or W.Lf("Rank %d", tonumber(c.rank) or 0)
end

---------------------------------------------------------------------------
-- The buyer (inside the card)
---------------------------------------------------------------------------

local function kindChoices(kind, c)
	if not Eats.RANKS then return nil end
	local lv = Eats.MyLevel()
	if not lv then return nil end
	local list = Eats.RankChoices(kind, lv, c)
	if #list == 0 then return nil end
	return list, lv
end

local function pickedIndex(list, savedId)
	if savedId then
		for i, ch in ipairs(list) do
			if ch.id == savedId then return i end
		end
	end
	return 1
end

local function courierByKey(key)
	for _, x in ipairs(Eats.Couriers()) do
		if x.key == key then return x end
	end
	return nil
end

local made = {} -- every built shop table (cleared on PLAYER_REGEN_ENABLED)
local offerHolders = {} -- every offer holder (cleared on PLAYER_REGEN_ENABLED)
local cancelNotice = nil -- last buyer cancellation notice shown on the Mage's console until the next offer/shift
local cancelSerial = 0

local function clampCount(v, max)
	local n = tonumber(v)
	if not n or n ~= n or n <= 0 then return 0 end -- NaN or non-positive -> 0
	return math.min(max, math.floor(n))
end

local function saveLastStacks(water, food)
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return end
	local max = (Eats.EATS and Eats.EATS.MAX_STACKS) or 6
	local w = clampCount(water, max)
	local f = clampCount(food, max - w)
	db.eatsLastStacks = { waterStacks = w, foodStacks = f }
end

local function loadLastStacks(c)
	local saved = W.db and W.db.eatsLastStacks
	if type(saved) ~= "table" then return 0, 0 end
	local max = (Eats.EATS and Eats.EATS.MAX_STACKS) or 6
	local w = offers(c, "water") and clampCount(saved.waterStacks, max) or 0
	local f = offers(c, "food") and clampCount(saved.foodStacks, max - w) or 0
	return w, f
end

local function buildShop(card, holder, inner)
	local sh = { holder = holder, inner = inner, st = { mode = "list", water = 0, food = 0 }, rows = {}, fee = KitMod.ReadPrice(), said = {} }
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
	local function stepRank(kind, delta)
		return act(function()
			local c = courierByKey(st.mage)
			local choices = c and kindChoices(kind, c)
			if not choices or #choices <= 1 then return end
			local idKey = kind == "water" and "waterId" or "foodId"
			local idx = pickedIndex(choices, st[idKey])
			local nextIdx = idx + delta
			if nextIdx >= 1 and nextIdx <= #choices then
				st[idKey] = choices[nextIdx].id
			end
		end)
	end
	sh.total = function() return st.water + st.food end
	-- (a stack chosen: the portal goes, and Order says the other fee, read from now)
	local function noPortal() if st.portal then st.portal = nil sh.fee.Pick() end end
	sh.empty = para(holder, inner, "sub", "muted")
	for i = 1, MAX_ROWS do
		sh.rows[i] = pill(holder, inner, "", "dark", act(function()
			local c = sh.shownMages and sh.shownMages[i]
			if not c then return end
			local w, f = loadLastStacks(c)
			-- (2.8.0) from Change Mage: the stacks already chosen stay
			if st.changing and (st.water + st.food) > 0 then w, f = st.water, st.food end
			st.mode, st.mage, st.water, st.food, st.waterId, st.foodId = "sheet", c.key, w, f, nil, nil
			st.portal = nil
			st.more, st.changing, st.reveal = false, nil, true -- (Ride home's list brings Order into view once)
			sh.fee.Pick(sh.said[c.key] and sh.said[c.key].Read(c.key))
		end))
	end
	sh.head = para(holder, inner, "body", "white", "medium")
	sh.headSub = para(holder, inner, "caption", "muted") -- (2.8.0) the Mage's title under the name
	sh.waterHead = para(holder, inner, "sub", "muted")
	sh.waterRank = para(holder, inner - STEP_W - GAP, "body", "white", "medium") -- (2.8.0) left of the stepper
	sh.waterRanks = rankRow(holder, inner, stepRank("water", -1), stepRank("water", 1))
	sh.waterStronger, sh.waterWeaker = sh.waterRanks.stronger, sh.waterRanks.weaker
	sh.waterSub = para(holder, inner - STEP_W - GAP, "caption", "muted")
	sh.waterLine = para(holder, inner - STEP_W - GAP)
	sh.waterStep = stepper(holder, inner,
		act(function() if st.water > 0 then st.water = st.water - 1 end end),
		act(function() if sh.total() < Eats.EATS.MAX_STACKS then st.water = st.water + 1 noPortal() end end))
	sh.addWater, sh.subWater = sh.waterStep.add, sh.waterStep.sub
	sh.foodHead = para(holder, inner, "sub", "muted")
	sh.foodRank = para(holder, inner - STEP_W - GAP, "body", "white", "medium") -- (2.8.0) left of the stepper
	sh.foodRanks = rankRow(holder, inner, stepRank("food", -1), stepRank("food", 1))
	sh.foodStronger, sh.foodWeaker = sh.foodRanks.stronger, sh.foodRanks.weaker
	sh.foodSub = para(holder, inner - STEP_W - GAP, "caption", "muted")
	sh.foodLine = para(holder, inner - STEP_W - GAP)
	sh.foodStep = stepper(holder, inner,
		act(function() if st.food > 0 then st.food = st.food - 1 end end),
		act(function() if sh.total() < Eats.EATS.MAX_STACKS then st.food = st.food + 1 noPortal() end end))
	sh.addFood, sh.subFood = sh.foodStep.add, sh.foodStep.sub
	-- a pill per capital this Mage opens a portal to (violet: chosen; a portal is an order of its own, so the stacks go)
	sh.portals = {}
	for i = 1, 3 do
		sh.portals[i] = pill(holder, inner, "", "dark", act(function()
			local p = sh.shownPortals and sh.shownPortals[i]
			if not p then return end
			if st.portal == p.key then st.portal = nil else st.portal, st.water, st.food = p.key, 0, 0 end
			sh.fee.Pick()
		end))
	end
	sh.oldMage = para(holder, inner, "sub", "muted")
	sh.cap = para(holder, inner, "caption", "muted")
	sh.promise = para(holder, inner, "caption", "muted")
	sh.order = pill(holder, inner, WORDS.order, "primary", act(function()
		if sh.feeTill and KitMod.now() < sh.feeTill then st.note = note("fee") return end
		local c = courierByKey(st.mage)
		if c then
			if not offers(c, "water") then st.water, st.waterId = 0, nil end
			if not offers(c, "food") then st.food, st.foodId = 0, nil end
		end
		local rows = {}
		if st.portal then rows[1] = { item = "p" .. st.portal, stacks = 1 } end
		local lv = Eats.RANKS and Eats.MyLevel() or nil
		if st.water > 0 then
			local item = "w"
			if lv and c then
				local ch = kindChoices("water", c)
				if ch then item = ch[pickedIndex(ch, st.waterId)].id end
			end
			rows[#rows + 1] = { item = item, stacks = st.water }
		end
		if st.food > 0 then
			local item = "f"
			if lv and c then
				local ch = kindChoices("food", c)
				if ch then item = ch[pickedIndex(ch, st.foodId)].id end
			end
			rows[#rows + 1] = { item = item, stacks = st.food }
		end
		if #rows == 0 then return end
		local id, why, secs = Eats.PlaceOrder(st.mage, rows, sh.fee.Read(st.portal and (st.mage .. ":portal") or st.mage))
		if why == "fee" then
			sh.fee.Forget() -- (told now: the next press is for the fee the button says next)
			sh.feeTill = KitMod.now() + FEE_HOLD
		end
		if id then
			if not st.portal then saveLastStacks(st.water, st.food) end
			st.portal = nil
			st.mode, st.water, st.food, st.waterId, st.foodId = "list", 0, 0, nil, nil -- (the status shows while the order is the latest)
		else
			st.note = note(why, secs)
		end
	end))
	-- the way back (2.8.0: the card's small Back at the top calls it; this pill is no longer drawn): an order that ended is
	-- put away, then the list
	sh.goBack = function()
		local o = Eats.MyOrder()
		if o and o.state ~= "waiting" and o.state ~= "accepted" and o.id ~= st.dismissed then
			st.dismissed = o.id
			if #listed() == 0 then card.isOpen = false end
		end
		st.mode, st.more, st.changing = "list", false, nil
	end
	sh.back = pill(holder, inner, WORDS.back, "dark", act(sh.goBack))
	-- (2.8.0) More: Stronger / Weaker and Change Mage; Change Mage: the list (the stacks chosen stay)
	sh.more = T.Pill(holder, WORDS.more, "dark", 72, 24)
	sh.more:SetScript("OnClick", function() Eats.Safe("shop-click", act(function() st.more = not st.more end)) end)
	T.Tip(sh.more, WORDS.more)
	sh.more:Hide()
	sh.change = pill(holder, inner, WORDS.change, "dark", act(function()
		st.mode, st.more, st.changing = "list", false, true
	end))
	sh.status = para(holder, inner, "body", "white", "medium")
	sh.what = para(holder, inner, "sub", "muted")
	sh.innTip = para(holder, inner, "sub", "muted")
	sh.cancel = pill(holder, inner, WORDS.cancel, "dark", act(function()
		local o = Eats.MyOrder()
		local wasSilent = o and type(OrderMod.mageWentSilent) == "function" and OrderMod.mageWentSilent(o)
		if o and Eats.CancelOrder(o.id) and wasSilent then
			card.isOpen = true
			if #listed() > 0 then
				st.dismissed = o.id
				st.mode = "list"
			else
				st.dismissed = nil
			end
		end
	end))
	sh.note = para(holder, inner, "sub", "muted")
	card.shop = sh
	made[#made + 1] = sh
	return sh
end

local function hideAll(sh)
	for _, k in ipairs({ "empty", "head", "headSub", "waterHead", "waterRank", "waterRanks", "waterSub", "waterLine", "waterStep",
		"foodHead", "foodRank", "foodRanks", "foodSub", "foodLine", "foodStep", "oldMage", "cap",
		"promise", "order", "back", "more", "change", "status", "what", "innTip", "cancel", "note" }) do sh[k]:Hide() end
	for _, r in ipairs(sh.rows) do r:Hide() end
	for _, r in ipairs(sh.portals) do r:Hide() end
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
			sh.said[c.key] = sh.said[c.key] or KitMod.ReadPrice()
			sh.said[c.key].Say(c.key, tonumber(c.fee) or 0)
			r:SetLabel(rowLabel(c))
			T.Tip(r, rowLabel(c))
			y = put(sh.holder, r, true, y)
		else
			r:Hide()
		end
	end
	return y
end

local function drawKind(sh, c, kind, y)
	local st, h = sh.st, sh.holder
	local idKey = kind == "water" and "waterId" or "foodId"
	local headF = kind == "water" and sh.waterHead or sh.foodHead
	local rankF = kind == "water" and sh.waterRank or sh.foodRank
	local ranksF = kind == "water" and sh.waterRanks or sh.foodRanks
	local subF = kind == "water" and sh.waterSub or sh.foodSub
	local lineF = kind == "water" and sh.waterLine or sh.foodLine
	local stepF = kind == "water" and sh.waterStep or sh.foodStep
	if not offers(c, kind) then
		st[kind], st[idKey] = 0, nil
		return y
	end
	local choices, lv = kindChoices(kind, c)
	if choices then
		local idx = pickedIndex(choices, st[idKey])
		local ch = choices[idx]
		st[idKey] = ch.id
		-- (2.8.0) one row: the item at the left (its caption under it), the stepper at the right; Stronger / Weaker under
		-- More (with the kind's heading: drawMore, under the More button, so they never push Order down)
		headF:Hide()
		ranksF:Hide()
		local top = y
		y = putLeft(h, rankF, W.Lf("%s \194\183 level %d+", Eats.ItemName(ch.id), ch.minLevel), y)
		local is261 = (kind == "water" and c.maxWater ~= nil) or (kind == "food" and c.maxFood ~= nil)
		local buyerBest = Eats.BestRank(kind, lv)
		local parts = {}
		if buyerBest and ch.rank == buyerBest.rank then
			parts[#parts + 1] = WORDS.best
		elseif is261 and idx == 1 then
			parts[#parts + 1] = WORDS.mageBest
		end
		if is261 then
			parts[#parts + 1] = ch.ready and WORDS.ready or WORDS.mto
		end
		y = putLeft(h, subF, #parts > 0 and table.concat(parts, " \194\183 ") or false, y)
		stepF:SetValue(st[kind], st[kind] > 0, sh.total() < Eats.EATS.MAX_STACKS)
		anchor(stepF, "TOPRIGHT", h, "TOPRIGHT", 0, -top)
		stepF:Show()
		mark(top, top + STEP_H)
		y = math.max(y - GAP, top + STEP_H) + GAP
	else
		st[idKey] = nil
		local name = kind == "water" and W.L["Conjured water"] or W.L["Conjured food"] -- drawn in the sheet's T.Para stack line (wraps; the card grows)
		local top = y
		y = putLeft(h, lineF, name, y)
		stepF:SetValue(st[kind], st[kind] > 0, sh.total() < Eats.EATS.MAX_STACKS)
		anchor(stepF, "TOPRIGHT", h, "TOPRIGHT", 0, -top)
		stepF:Show()
		mark(top, top + STEP_H)
		y = math.max(y, top + STEP_H) + GAP
	end
	return y
end

-- (2.8.0) under More, after the More button: the kind's heading and Stronger / Weaker (only with a choice of ranks). Drawn
-- below Order, never above it: opened above it they pushed Order past the edge of Ride home's list.
local function drawMore(sh, c, kind, y)
	local st, h = sh.st, sh.holder
	if not (st.more and offers(c, kind)) then return y end
	local choices = kindChoices(kind, c)
	if not (choices and #choices > 1) then return y end
	local idx = pickedIndex(choices, st[kind == "water" and "waterId" or "foodId"])
	local ranksF = kind == "water" and sh.waterRanks or sh.foodRanks
	y = put(h, kind == "water" and sh.waterHead or sh.foodHead, kind == "water" and WORDS.water or WORDS.food, y)
	ranksF.stronger:SetActive(idx > 1)
	ranksF.weaker:SetActive(idx < #choices)
	return put(h, ranksF, true, y)
end

-- the capitals this Mage opens a portal to, each with the fee
local function drawPortals(sh, c, y)
	local st = sh.st
	sh.shownPortals = {}
	for _, p in ipairs(Eats.PORTALS or {}) do
		if Eats.CourierHasPortal(c, p) then sh.shownPortals[#sh.shownPortals + 1] = p end
	end
	for i, b in ipairs(sh.portals) do
		local p = sh.shownPortals[i]
		if p then
			local text = Eats.PortalText(p) .. " \194\183 " .. W.Money(c.portalFee)
			b:SetLabel(text)
			b:SetStyle(st.portal == p.key and "violet" or "dark")
			T.Tip(b, text)
		end
		y = put(sh.holder, b, p ~= nil, y)
	end
	return y
end

local function sheetFee(st, c) return tonumber(st.portal and c.portalFee or c.fee) or 0 end

local function drawSheet(sh, y)
	local st = sh.st
	local c = courierByKey(st.mage)
	if not c then
		st.mode = "list"
		st.note = W.L["That Mage isn't delivering any more"] -- drawn by the shop's T.Para note line (wraps)
		return drawList(sh, y)
	end
	if not offers(c, "water") then st.water, st.waterId = 0, nil end
	if not offers(c, "food") then st.food, st.foodId = 0, nil end
	local h = sh.holder
	-- (2.8.0) the Mage picked for you (name, zone, fee; the title under it), one row per kind, Order in gold, the promise
	-- under it, then More (Stronger / Weaker, Change Mage, all under the More button); the cap line only when + has stopped at
	-- the cap. sh.orderBottom: where Order ends in the holder (UI.Eats.Card brings it into Ride home's view)
	local where = c.sameZone and WORDS.here or OrderMod.zoneName(c.map) or nil
	y = put(h, sh.head, W.ShowName(tostring(c.name), "mage", "as") .. (where and (" \194\183 " .. where) or "") .. " \194\183 " .. W.Money(c.fee or 0), y - 0)
	y = put(h, sh.headSub, titleOf(c), y - GAP + 2)
	y = drawKind(sh, c, "water", y)
	y = drawKind(sh, c, "food", y)
	if st.portal and not Eats.CourierHasPortal(c, Eats.PortalOf("p" .. st.portal)) then st.portal = nil end
	y = drawPortals(sh, c, y)
	local isOldMage = Eats.RANKS and Eats.MyLevel() ~= nil and c.maxWater == nil and c.maxFood == nil
	y = put(h, sh.oldMage, isOldMage and WORDS.oldMage or false, y)
	y = put(h, sh.cap, sh.total() >= Eats.EATS.MAX_STACKS and WORDS.cap or false, y)
	-- (2.8.0 release fix) the fee rides on the gold button ("Order · 50s"): the Mage's line with the fee can be above the
	-- list's top at the window's normal size once Order is brought into view, and the price must show beside Order
	local fee = sheetFee(st, c)
	local orderText = fee > 0 and (WORDS.order .. " \194\183 " .. W.Money(fee)) or WORDS.order
	sh.order:SetLabel(orderText)
	sh.fee.Say(st.portal and (c.key .. ":portal") or c.key, fee)
	T.Tip(sh.order, orderText)
	sh.orderTop = y
	y = put(h, sh.order, sh.total() > 0 or st.portal ~= nil, y)
	sh.orderBottom = y - GAP
	y = put(h, sh.promise, WORDS.promise, y)
	sh.back:Hide()
	T.GrowPill(sh.more)
	y = put(h, sh.more, true, y)
	y = drawMore(sh, c, "water", y)
	y = drawMore(sh, c, "food", y)
	y = put(h, sh.change, (st.more == true and #listed() > 1) and true or false, y)
	return y
end

local function drawStatus(sh, o, y)
	local h = sh.holder
	y = put(h, sh.status, Eats.StatusText(o) or "", y)
	y = put(h, sh.what, Eats.RowsText(o.rows), y)
	local innTipText = false
	if o.state == "accepted" then
		if o.mageScroll == true then
			innTipText = (type(Eats.IsResting) == "function" and Eats.IsResting()) and WORDS.innBuyerAt or WORDS.innBuyerWait
		elseif o.mageScroll == "landing" then
			innTipText = WORDS.innBuyerFlight
		end
	end
	y = put(h, sh.innTip, innTipText, y)
	-- (E5) the map with the Mage pin on an accepted order (UI.Eats.Tracker, guarded)
	if type(Eats.TrackerDraw) == "function" then y = Eats.TrackerDraw(h, sh.inner, y) end
	-- (UI.Eats.Handover) the hand-over strip under the status: "Type 50s", I got it, the stars
	if type(Eats.DrawStrip) == "function" then y = Eats.DrawStrip(h, o, y) or y end
	local live = o.state == "waiting" or o.state == "accepted"
	y = put(h, sh.cancel, live, y)
	sh.back:Hide() -- (2.8.0) the card's small Back at the top puts an ended order away
	return y
end

-- Eats.ShopDraw(card, holder, inner) -> the height the buyer's screens take in holder (0: nothing)
function Eats.ShopDraw(card, holder, inner)
	local sh = card.shop or buildShop(card, holder, inner)
	local st = sh.st
	hideAll(sh)
	sh.orderBottom, sh.orderTop = nil, nil
	sh.marks = {}
	marks = sh.marks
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
	marks = nil
	return math.max(0, y - GAP)
end

---------------------------------------------------------------------------
-- The Mage (console.offer)
---------------------------------------------------------------------------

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
	local anyShop, anyOffer = false, false
	for _, sh in ipairs(made) do
		if sh.st.note == WORDS.combat then sh.st.note, anyShop = nil, true end
	end
	for _, h in ipairs(offerHolders) do
		if h.wuberNote == WORDS.combat then h.wuberNote, anyOffer = nil, true end
	end
	if anyShop and Eats.IsOn() and type(Eats.RefreshCard) == "function" then
		Eats.Safe("shop-combat", Eats.RefreshCard)
	end
	if anyOffer and Eats.IsOn() and type(Eats.RefreshConsole) == "function" then
		Eats.Safe("offers-combat", Eats.RefreshConsole)
	end
end)
