-- Module: UI.Eats.Offer
-- Purpose: Wuber Eats offers (2.7.7), only in the player's own game: (1) the food and water card: while a Mage is open for
--   Wuber Eats and can bring them something, a player who is not a Mage and has no conjured food (or, for water, no
--   conjured water) in the bags gets "Hungry? A Mage can bring you food." / "Thirsty? ... water." / "A Mage can bring you
--   food and water." with how many Mages deliver, Order (the Eats order sheet with the stack chosen), Not now and the x.
--   Its moments: sitting down to eat or drink bought or looted food (the Food or Drink buff, not a conjured one) - the card
--   comes EAT_DELAY seconds later and goes when they stand up (not a Not now) - and a fight that ends with health (food) or
--   mana (water) under half and nothing to eat (drink) in the bags. Water only for the classes with mana. (2) "Wuber Eats is
--   here": the first time on a character a Mage is open, then at most once a day when a Mage newly opens, HELLO_MAX times
--   in all, never again once the player orders. (3) the Wuber Eats mark beside Wuber's minimap button while a Mage is open
--   (the number of Mages; a click opens the order screen), never over the minimap or another addon's button.
--   Shared limits: one Eats card an hour (saved), "Not now" or the x on any quiets them all for the session, an order on
--   the go ends them. Never in a fight, an instance, a ride, a booking, a flight, with the window open or another Wuber card
--   on screen (UI.OtherCardUp, UI.MayOpen "eatsOffer"). Nothing is sent: no whisper, chat line or sound. The card is a UI.Float: that finds
--   its place and keeps it clear of buttons, the big round one and toasts; when it goes is decided here.
--   (2.8.3) The first Mage heard by the quiet listen (Eats.Listening, Eats.Mage) gets the food or water card's look again
--   (couriersChanged).
-- API: Mod.Data, Mod.Acts, Mod.Card, Mod.Mark, Mod.Why, Mod.Kinds, Mod.Try, Mod.Hide, Mod.NotNow, Mod.Order, Mod.RefreshMark, Mod.MarkTip
-- Internals: WORDS, st, data, call, num, noteBags, recentConj,
--   delivering, buildCard, paint, closed, show, watch, sitCheck, helloLook, buildMark, placeMark
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Mage, Eats.Order, UI.Eats.Card
-- Later: UI.Kit (UI.Float, UI.MayOpen, UI.OtherCardUp), UI.Minimap
--   (WuberMinimapButton): looked up when used
-- Events: listens UNIT_AURA, PLAYER_REGEN_ENABLED, BAG_UPDATE_DELAYED, Listen EATS, SETTINGS, MAYOPEN_CLOSED, PAGE; fires (none)
-- Standalone: no
-- Test: tests/v3_eats/data_test.lua
-- Also tested in: tests/eats/eats_offer_test.lua, tests/eats/pictures_280_test.lua
-- From: new in Wuber 2.7.7; the card drawn anew in 3.0.0
--
-- Saved (this character, W.Char().eatsOffer): at (time() an Eats card last showed), hello (times "Wuber Eats is here"
-- showed), helloAt (time() it last showed), bought (the player ordered: no hello card again).
-- Settings (WuberDB): eatsOffers ("Food and water offers", the cards; default on), eatsMark ("Show when Mages are
-- delivering", the minimap mark; default on). Both under Wuber Eats in Settings.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Offer", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Mage", "Eats.Order", "UI.Eats.Card" })
if not Eats.ENABLED then return end
local T = W.Theme
local UI = W.UI
local Look = W.Mod("UI.Eats.Card") -- (the courier's pictures and the name)

local EAT_DELAY = 4      -- seconds after sitting down to eat or drink before the card comes
local FIGHT_DELAY = 2    -- seconds after a fight ends before it looks
local HOUR = 3600        -- one Eats card an hour at most
local HELLO_AGAIN = 86400 -- "Wuber Eats is here" again at most once a day
local HELLO_MAX = 3      -- ... and at most this many times in all
local HELLO_LOOK = 5     -- seconds between looks while something else is going on
local HELLO_WINDOW = 1800 -- the looks stop this long after a Mage opened
local LOGIN_SETTLE = 60  -- a Mage heard this soon after login was open already (not a new opening)
local CONJ_RECENT = 15   -- conjured food or water that left the bags this recently was what they sat down with
local CHECK = 1          -- seconds between the shown card's checks

local WORDS = W.LWords(function() return { -- (all in a T.Column: they wrap, and the card grows)
	food = W.L["Hungry? A Mage can bring you food."], -- (the card's title: a T.Para)
	water = W.L["Thirsty? A Mage can bring you water."], -- (the card's title: a T.Para)
	both = W.L["A Mage can bring you food and water."], -- (the card's title: a T.Para)
	helloLine = W.L["Order from Wuber, and a Mage brings it wherever you are."], -- (wraps in its T.Column, as a T.Para does)
	order = W.L["Order"],
	orderFood = W.L["Order food"],
	orderWater = W.L["Order water"],
	notNow = W.L["Not now"],
} end)

local st = { card = nil, mark = nil, quiet = false, sitting = false, sitToken = nil, conj = nil, conjDropAt = {},
	open = 0, loginAt = nil, newOpen = false, helloToken = nil, hooked = false }

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
	return nil
end
local function num(v)
	v = W.Plain(v)
	return type(v) == "number" and v or nil
end
local function now() return num(call(GetTime)) or 0 end
-- how hungry and thirsty the player is, and whether an order is on the go, are the engine's facts (Eats.Mage)
local MageMod = W.Mod("Eats.Mage")
local eatingNow, bagsHave, hasMana, lowHealth, lowMana, conjured, orderLive, inRaidOrInstance = MageMod.eatingNow, MageMod.bagsHave,
	MageMod.hasMana, MageMod.lowHealth, MageMod.lowMana, MageMod.conjured, MageMod.orderLive, MageMod.inRaidOrInstance

-- this character's saved line (made when asked to write)
local function data(make)
	local ok, c = pcall(W.Char)
	if not (ok and type(c) == "table") then return nil end
	if type(c.eatsOffer) ~= "table" then
		if not make then return {} end
		c.eatsOffer = {}
	end
	return c.eatsOffer
end

-- conjured food and water in the bags: a drop is remembered (what they sat down with was conjured)
local function noteBags()
	local c = conjured()
	local old = st.conj
	if old then
		for _, k in ipairs({ "water", "food" }) do
			if c[k] < old[k] then st.conjDropAt[k] = now() end
		end
	end
	st.conj = c
end
local function recentConj(kind)
	local t = st.conjDropAt[kind]
	return t ~= nil and now() - t < CONJ_RECENT
end

local function rideOn()
	local K = W.modules["UI.Kit"] and W.Mod("UI.Kit") or nil
	if type(K) ~= "table" or type(K.rideActive) ~= "function" or type(K.rideView) ~= "function" then return false end
	return K.rideActive(K.rideView()) and true or false
end

local function otherCardUp()
	if type(UI.OtherCardUp) == "function" then return UI.OtherCardUp("WuberEatsOfferCard") end
	return nil
end

-- Mod.Kinds(moment) -> { food = true, water = true } (either or both) the player would want and a Mage can bring, or nil.
-- moment "fight": only what is low (health for food, mana for water) with nothing of that kind in the bags.
function Mod.Kinds(moment)
	local offF, offW = false, false
	for _, c in ipairs(Eats.OpenCouriers()) do
		if Eats.CourierOffers(c, "food") then offF = true end
		if Eats.CourierOffers(c, "water") then offW = true end
	end
	local have = conjured()
	local food = offF and have.food <= 0 and not recentConj("food")
	local water = offW and hasMana() and have.water <= 0 and not recentConj("water")
	if moment == "fight" then
		local f, d = bagsHave()
		food = food and f == false and lowHealth()
		water = water and d == false and lowMana()
	end
	if not (food or water) then return nil end
	return { food = food or nil, water = water or nil }
end

-- Mod.Why(moment, force) -> nil when a card for that moment ("eat" | "fight" | "hello") may show now, else the first rule
-- that says no. force: no need to be eating or after a fight (the kinds then are the "eat" ones).
function Mod.Why(moment, force)
	if not W.db or W.db.eatsOffers == false then return "setting" end
	if not Eats.IsOn() then return "eats off" end
	if call(Eats.IsMage) == true then return "mage" end
	if #Eats.OpenCouriers() == 0 then return "no mage" end
	if st.quiet then return "not now" end
	if orderLive() then return "order" end
	local d = data() or {}
	if type(d.at) == "number" and time() - d.at < HOUR then return "hour" end
	if moment == "hello" then
		if d.bought then return "ordered" end
		local n = tonumber(d.hello) or 0
		if n >= HELLO_MAX then return "hello done" end
		if n > 0 then
			if type(d.helloAt) == "number" and time() - d.helloAt < HELLO_AGAIN then return "today" end
			if not st.newOpen then return "not new" end
		end
	elseif not Mod.Kinds((force or moment ~= "fight") and "eat" or "fight") then
		return "nothing"
	end
	if moment == "eat" and not force then
		local f, d = eatingNow()
		local have = conjured()
		local bought = (f and have.food <= 0 and not recentConj("food")) or (d and have.water <= 0 and not recentConj("water"))
		if not (st.sitting and bought) then return "not eating" end
	end
	if W.InCombat() or W.Plain(call(InCombatLockdown)) == true then return "combat" end
	if inRaidOrInstance() then return "instance" end
	if W.Plain(call(rawget(_G, "UnitIsDeadOrGhost"), "player")) == true then return "dead" end
	if rideOn() then return "ride" end
	local bs = type(W.Booking) == "table" and call(W.Booking.State) or nil
	if type(bs) == "table" and bs.active then return "booking" end
	if W.Plain(call(rawget(_G, "UnitOnTaxi"), "player")) == true then return "flight" end
	if UI.IsShown and UI.IsShown() then return "window" end
	if call(Eats.HomeUp) == true then return "window" end
	if otherCardUp() then return "card" end
	if type(UI.MayOpen) == "function" then
		local may, why = UI.MayOpen("eatsOffer")
		if not may then return why or "wait" end
	end
	return nil
end

-- how many Mages have something to bring (Eats.OpenCouriers only looks, whatever tools/marks.lua makes of its name)
local function delivering() return #Eats.OpenCouriers() end

-- [data]
-- What the card says: arg = { moment ("eat" | "fight" | "hello"), kinds = { food, water } } -> title, line, picture ("hungry" | "thirsty" |
-- "here"), order and notNow (offers).
function Mod.Data(arg, out)
	out = out or {}
	local food, water = arg.kinds ~= nil and arg.kinds.food == true, arg.kinds ~= nil and arg.kinds.water == true
	local both = arg.moment == "hello" or food == water
	out.title = both and WORDS.both or food and WORDS.food or WORDS.water
	out.line = arg.moment == "hello" and WORDS.helloLine or W.Plural(delivering(), "%d Mage delivering", "%d Mages delivering") -- (a T.Para line: it wraps)
	out.picture = both and "here" or food and "hungry" or "thirsty"
	-- (the button says what it orders)
	out.order = { label = both and WORDS.order or food and WORDS.orderFood or WORDS.orderWater, act = "order" }
	out.notNow = { label = WORDS.notNow, act = "notNow" }
	return out
end
-- [acts]
local function act(tag, fn)
	return function() return (Eats.Safe(tag, fn)) end
end
Mod.Acts = {
	-- the Eats order screen: the sheet with the stack chosen, or for "Wuber Eats is here" the list of Mages
	order = act("offer-order", function() Mod.Order() end),
	notNow = act("offer-notnow", function() Mod.NotNow() end),
}

-- [draw]
local WIDTH, PIC = 340, 56
local function buildCard(onClose)
	local c = UI.Float("WuberEatsOfferCard", { what = "eatsOffer", near = "top", width = WIDTH, onClose = onClose })
	local col = c.column
	-- the courier, and beside him the name and one line (the sentence itself is the card's title)
	c.picBox = CreateFrame("Frame", nil, col.body)
	c.picBox:SetSize(PIC, PIC)
	c.pic = Look.Picture(c.picBox, PIC)
	c.pic:SetPoint("CENTER", c.picBox, "CENTER", 0, 0)
	c.words = T.Column(col.body, { gap = "gap.small" })
	c.brandRow = Look.Brand(c.words.body, 18)
	c.brand, c.mark = c.brandRow.text, c.brandRow.mark
	c.words:Add(c.brandRow)
	c.line = c.words:Add(T.Text(c.words.body, "sub", "quiet", "LEFT", "regular"))
	col:Row({ c.picBox, c.words }, { fill = c.words, gap = "gap.big" })
	c.order = T.Pill(col.body, WORDS.order, "primary", 100, 36)
	c.notNow = T.Pill(col.body, WORDS.notNow, "dark", 100, 36)
	c.answers = col:Grid({ c.order, c.notNow }, { cols = 2 })
	return c
end

local function paint(c, d)
	c.pic:SetKind(d.picture)
	c.line:SetText(d.line)
	c.order:Offer(d.order, Mod)
	c.notNow:Offer(d.notNow, Mod)
	c:SetTitle(d.title)
end
-- [end]

---------------------------------------------------------------------------
-- The card: when it comes and when it goes
---------------------------------------------------------------------------

function Mod.Card() return st.card end

-- immediate: gone at once, else it fades
function Mod.Hide(immediate)
	local c = st.card
	if not c then return end
	c.token = nil
	if immediate then c:Hide() else c:Close() end
end

-- Not now (and the x): every Eats card is quiet for the rest of the session
local function closed(byPlayer)
	if byPlayer then st.quiet = true end
end
function Mod.NotNow()
	st.quiet = true
	if st.card then
		st.card.token = nil
		st.card:Close(true)
	end
end

-- Order: the Eats order screen (the sheet with the stack chosen; for the hello card the list of Mages)
function Mod.Order()
	local c = st.card
	local kinds = c and c.kinds or nil
	if c and c.moment == "hello" then
		local d = data(true)
		if d then d.bought = true end
	end
	Mod.Hide(true)
	if type(Eats.OpenOrder) == "function" then Eats.OpenOrder(kinds) end
end

-- what is on the card, again when the number of Mages changes
local function repaint()
	local c = st.card
	c.data = Mod.Data({ moment = c.moment, kinds = c.kinds }, c.data)
	paint(c, c.data)
end

local function show(moment, kinds)
	local c = st.card or buildCard(closed)
	st.card = c
	c.moment, c.kinds = moment, kinds
	repaint()
	if not c:Open() then return false end
	local d = data(true)
	if d then
		d.at = time()
		if moment == "hello" then
			d.hello = (tonumber(d.hello) or 0) + 1
			d.helloAt = time()
		end
	end
	if moment == "hello" then st.newOpen = false end
	local token = {}
	c.token = token
	-- once a second: a fight, the window, another card, an order or no Mage open takes it away
	local function watch()
		if c.token ~= token or not c:IsShown() then return end
		if (UI.IsShown and UI.IsShown()) or otherCardUp() or W.InCombat() or inRaidOrInstance() or orderLive()
			or #Eats.OpenCouriers() == 0 or (W.db and W.db.eatsOffers == false) then
			Mod.Hide(true)
			return
		end
		W.After(CHECK, watch)
	end
	W.After(CHECK, watch)
	return true
end

-- Mod.Try(moment, force) -> true when the card for that moment showed
function Mod.Try(moment, force)
	if Mod.Why(moment, force) then return false end
	local kinds = nil
	if moment ~= "hello" then
		kinds = Mod.Kinds((force or moment ~= "fight") and "eat" or "fight")
		if not kinds then return false end
	end
	return show(moment, kinds)
end

-- sat down: a few seconds later, if still sitting, the card; stood up: the card of that moment goes (not a Not now)
local function sitCheck()
	local sitting = Eats.Sitting()
	if sitting and not st.sitting then
		st.sitting = true
		local token = {}
		st.sitToken = token
		W.After(EAT_DELAY, function()
			if st.sitToken ~= token or not st.sitting then return end
			Eats.Safe("offer-eat", Mod.Try, "eat")
		end)
	elseif not sitting and st.sitting then
		st.sitting, st.sitToken = false, nil
		local c = st.card
		if c and c:IsShown() and c.moment == "eat" then Mod.Hide() end
	end
end

-- "Wuber Eats is here": looks every HELLO_LOOK seconds while something else is going on, for HELLO_WINDOW at most
local function helloLook()
	local token = {}
	st.helloToken = token
	local deadline = now() + HELLO_WINDOW
	local function look()
		if st.helloToken ~= token then return end
		local why = Mod.Why("hello")
		if not why then
			Eats.Safe("offer-hello", Mod.Try, "hello")
			return
		end
		if why == "setting" or why == "eats off" or why == "mage" or why == "no mage" or why == "not now" or why == "ordered"
			or why == "hello done" or why == "today" or why == "not new" or now() >= deadline then return end
		W.After(HELLO_LOOK, look)
	end
	look()
end

---------------------------------------------------------------------------
-- The mark beside the minimap button
---------------------------------------------------------------------------

function Mod.Mark() return st.mark end

function Mod.MarkTip()
	local n = #Eats.OpenCouriers()
	return W.Plural(n, "Wuber Eats: %d Mage delivering. Click to order.", "Wuber Eats: %d Mages delivering. Click to order.") -- drawn in Wuber's tip card (T.TipShow: wraps)
end

local function buildMark()
	local mm = rawget(_G, "Minimap")
	if type(mm) ~= "table" then return nil end
	local f = CreateFrame("Button", "WuberEatsMinimapMark", mm)
	f:SetSize(22, 22)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(9)
	f:RegisterForClicks("LeftButtonUp")
	f.mark = Eats.Mark(f, 22)
	f.mark:SetAllPoints(f)
	-- the number of Mages on a badge above the mark (a frame of its own: the mark is a child frame, drawn over f's own regions)
	-- (sized to hold the number's whole line height in every language, so the text never runs out of it)
	f.badge = CreateFrame("Frame", nil, f)
	f.badge:SetSize(20, 20)
	f.badge:SetPoint("CENTER", f, "BOTTOMRIGHT", -6, 8)
	f.badge:SetFrameLevel((tonumber((f:GetFrameLevel())) or 9) + 3)
	f.countBg = T.Circle(f.badge, 13, "gold", "ARTWORK", 0)
	f.countBg:SetPoint("CENTER", f.badge, "CENTER", 0, 0)
	f.count = T.Text(f.badge, "caption", "ink", "CENTER", "bold", "OVERLAY")
	f.count:SetPoint("CENTER", f.badge, "CENTER", 0, 0)
	f:SetScript("OnClick", function() Eats.Safe("offer-mark", function() Eats.OpenOrder(nil) end) end)
	f:SetScript("OnEnter", function(self) W.Safe("offer-mark-tip", T.TipShow, self, "Wuber Eats", { { Mod.MarkTip(), "white" } }, "ANCHOR_LEFT") end)
	f:SetScript("OnLeave", function(self) W.Safe("offer-mark-tip", T.TipHide, self) end)
	f:Hide()
	return f
end

-- a frame's box in UIParent units (l, r, b, t) or nil
local function box(f)
	if type(f) ~= "table" or type(f.GetLeft) ~= "function" then return nil end
	local l, r, t, b = num(call(f.GetLeft, f)), num(call(f.GetRight, f)), num(call(f.GetTop, f)), num(call(f.GetBottom, f))
	if not (l and r and t and b) then return nil end
	local fs, us = num(call(f.GetEffectiveScale, f)) or 1, num(call(UIParent.GetEffectiveScale, UIParent)) or 1
	local k = us > 0 and fs / us or 1
	return { l * k, r * k, b * k, t * k }
end
local function hits(a, b) return a[1] < b[2] and b[1] < a[2] and a[3] < b[4] and b[3] < a[4] end

-- the small buttons round the minimap (other addons' buttons, the game's own): what the mark must never cover
local function smallNeighbours(mark, btn)
	local out = {}
	for _, holder in ipairs({ rawget(_G, "Minimap"), rawget(_G, "MinimapCluster") }) do
		if type(holder) == "table" and type(holder.GetChildren) == "function" then
			for _, kid in ipairs({ holder:GetChildren() }) do
				if kid ~= mark and kid ~= btn and W.Plain(call(kid.IsShown, kid)) == true then
					local w, h = num(call(kid.GetWidth, kid)) or 0, num(call(kid.GetHeight, kid)) or 0
					if w > 0 and h > 0 and w <= 64 and h <= 64 then
						local b = box(kid)
						if b then out[#out + 1] = b end
					end
				end
			end
		end
	end
	return out
end

-- beside Wuber's minimap button, outward from the minimap's middle (never over the round minimap), turned a little either
-- way when another button or the screen's edge is there; false when no place is clear
local function placeMark(f)
	local mm, btn = rawget(_G, "Minimap"), rawget(_G, "WuberMinimapButton")
	if type(mm) ~= "table" or type(btn) ~= "table" then return false end
	if W.Plain(call(btn.IsShown, btn)) ~= true or call(btn.GetParent, btn) ~= mm then return false end
	local bx, by = call(btn.GetCenter, btn)
	local mx, my = call(mm.GetCenter, mm)
	bx, by, mx, my = num(bx), num(by), num(mx), num(my)
	if not (bx and by and mx and my) then return false end
	local dx, dy = bx - mx, by - my
	local rb = math.sqrt(dx * dx + dy * dy)
	if rb < 1 then return false end
	local fw = num(call(f.GetWidth, f)) or 22
	local bw = num(call(btn.GetWidth, btn)) or 32
	local r = math.max(rb + bw / 2 + fw / 2 + 2, (num(call(mm.GetWidth, mm)) or 140) / 2 + fw / 2 + 2)
	local base = math.atan2(dy, dx)
	local sw, sh = num(call(UIParent.GetWidth, UIParent)) or 0, num(call(UIParent.GetHeight, UIParent)) or 0
	local others = smallNeighbours(f, btn)
	others[#others + 1] = box(btn) -- (its square too: the corners of the two never touch)
	for _, out in ipairs({ 0, 6, 12 }) do
		for _, deg in ipairs({ 0, 15, -15, 30, -30, 45, -45, 60, -60 }) do
			local a = base + math.rad(deg)
			f:ClearAllPoints()
			f:SetPoint("CENTER", mm, "CENTER", math.cos(a) * (r + out), math.sin(a) * (r + out))
			local b = box(f)
			local clear = b ~= nil and b[1] >= 0 and b[3] >= 0 and (sw <= 0 or b[2] <= sw) and (sh <= 0 or b[4] <= sh)
			if clear then
				for _, o in ipairs(others) do
					if hits(b, o) then clear = false break end
				end
			end
			if clear then return true end
		end
	end
	return false
end

local function openCount()
	if Eats.OpenCourierCount then return Eats.OpenCourierCount() end
	return #Eats.OpenCouriers()
end

function Mod.RefreshMark(n)
	n = n or openCount()
	local want = n > 0 and W.db ~= nil and W.db.eatsMark ~= false and Eats.IsOn() and call(Eats.IsMage) ~= true
		and not W.db.minimapHidden
	local f = st.mark
	if not want then
		if f then f:Hide() end
		return
	end
	f = f or buildMark()
	st.mark = f
	if not f then return end
	f.count:SetText(tostring(n))
	if placeMark(f) then f:Show() else f:Hide() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

-- the open Mages counted again: a Mage newly open (after the login settle) may bring the hello card; none, the card goes
local function couriersChanged()
	local n = openCount()
	local was = st.open
	st.open = n
	if n > 0 and was == 0 then
		if st.loginAt and now() - st.loginAt >= LOGIN_SETTLE then st.newOpen = true end
		helloLook()
		-- (2.8.3) the first Mage heard by the quiet listen: the food or water card looks again (the fight's look found none)
		if Eats.Listening(true) and not (st.card and st.card:IsShown()) then
			local moment = st.sitting and "eat" or "fight"
			W.After(0, function() Eats.Safe("offer-heard", Mod.Try, moment) end)
		end
	elseif n == 0 then
		st.newOpen = false
		st.helloToken = nil
	end
	if Eats.MyOrder and call(Eats.MyOrder) ~= nil then
		local d = data(true)
		if d then d.bought = true end
	end
	if n > 0 and n ~= was and st.card and st.card.token and st.card:IsShown() then repaint() end
	Mod.RefreshMark(n)
end

W.OnLogin(function()
	st.loginAt = now()
	Eats.Safe("offer-bags", noteBags)
	local win = UI.state and UI.state.win
	if win and type(win.HookScript) == "function" and not st.hooked then
		st.hooked = true
		pcall(win.HookScript, win, "OnShow", function() W.Safe("eats_offer", Mod.Hide, true) end)
	end
	W.Every(5, function() Eats.Safe("offer-tick", couriersChanged) end)
end)
W.On("UNIT_AURA", function(unit)
	if unit ~= "player" then return end
	Eats.Safe("offer-aura", sitCheck)
end)
W.On("BAG_UPDATE_DELAYED", function() Eats.Safe("offer-bags", noteBags) end)
W.On("PLAYER_REGEN_ENABLED", function()
	W.After(FIGHT_DELAY, function() Eats.Safe("offer-fight", Mod.Try, "fight") end)
end)
W.Listen("EATS", function(what)
	if what == "couriers" or what == "off" then
		Eats.Safe("offer-eats", couriersChanged)
	end
end)
W.Listen("MAYOPEN_CLOSED", function() Mod.Hide(true) end)
W.Listen("PAGE", function()
	if UI.IsShown and UI.IsShown() then Mod.Hide(true) end
end)
W.Listen("SETTINGS", function(key)
	if key == "eatsOffers" and W.db and W.db.eatsOffers == false then Mod.Hide(true) end
	Eats.Safe("offer-settings", Mod.RefreshMark)
end)
