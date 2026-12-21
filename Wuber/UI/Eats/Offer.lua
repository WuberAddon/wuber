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
--   on screen (UI.OtherCardUp, UI.MayOpen "eatsOffer"). Nothing is sent: no whisper, chat line or sound.
--   (2.8.3) The quiet listen (Mod.Listening, W.Eats.Listening): while the player is low the way the cards read it (sitting
--   down to eat or drink bought food; health under half with no food, or mana under half with no drink, nothing conjured
--   of that kind) Net.ChannelSlots holds the faction's channel name as for a rider, window shut too, so the cards and the
--   mark can find the Mages' beacons. It sends nothing. It ends LISTEN_TAIL s after the player is no longer low; it never
--   starts in a fight, and never runs in an instance or a raid, for a Mage, with an order on the go or with both Eats
--   settings off. Mages first heard while low get the card's look again (couriersChanged).
-- API: Mod.Card, Mod.Mark, Mod.Why, Mod.Kinds, Mod.Try, Mod.Hide, Mod.NotNow, Mod.Order, Mod.RefreshMark, Mod.MarkTip,
--   Mod.Low, Mod.Listening (also Eats.Listening)
-- Internals: WORDS, st, data, call, num, eatingNow, bagsHave, hasMana, lowHealth, lowMana, conjured, recentConj, orderLive,
--   buildCard, layout, place, show, watch, sitCheck, helloLook, buildMark, placeMark, markFits
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Mage, Eats.Order, UI.Eats.Card
-- Later: UI.Kit (UI.MayOpen, UI.OtherCardUp), UI.Bird (UI.PlaceCardTop, UI.LiftCardOverToasts, UI.CardCoveredByBig), UI.Minimap
--   (WuberMinimapButton): looked up when used
-- Events: listens UNIT_AURA, PLAYER_REGEN_ENABLED, BAG_UPDATE_DELAYED, Listen EATS, SETTINGS, MAYOPEN_CLOSED, PAGE; fires (none)
-- Standalone: no
-- Test: tests/eats/eats_offer_test.lua
-- From: new in Wuber 2.7.7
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
local A = T.Animate
local UI = W.UI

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
local PIC = 56            -- (2.8.0) the gnome picture on the "Wuber Eats is here" card
local LISTEN_TAIL = 30    -- (2.8.3) seconds the quiet listen goes on after the player is no longer low (a health bar near
                          -- half does not join, leave and join the channel name again)
local LISTEN_LOOK = 1     -- (2.8.3) seconds one answer of Mod.Listening is kept (Net.ChannelSlots asks it often)
local BAGS_KEEP = 10      -- (2.8.3) seconds a look at the bags for food and drink is kept (a bag change clears it)
-- (2.8.0) one point, the old ones cleared first
local function anchor(f, ...)
	f:ClearAllPoints()
	f:SetPoint(...)
end
local MANA = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = true, HUNTER = true }

local WORDS = W.LWords(function() return {
	food = W.L["Hungry? A Mage can bring you food."], -- drawn by a T.Para line (wraps; the card grows)
	water = W.L["Thirsty? A Mage can bring you water."], -- drawn by a T.Para line (wraps; the card grows)
	both = W.L["A Mage can bring you food and water."], -- drawn by a T.Para line (wraps; the card grows)
	helloLine = W.L["Order from Wuber, and a Mage brings it wherever you are."], -- drawn by a T.Para line (wraps; the card grows)
	order = W.L["Order"], -- drawn on a T.Pill (T.GrowPill: grows; the pills stack when they do not fit side by side)
	orderFood = W.L["Order food"], -- (2.8.0) the food card's button (T.GrowPill: grows; the pills stack)
	orderWater = W.L["Order water"], -- (2.8.0) the water card's button (T.GrowPill: grows; the pills stack)
	notNow = W.L["Not now"], -- drawn on a T.Pill (T.GrowPill: grows; the pills stack when they do not fit side by side)
} end)

local st = { card = nil, mark = nil, quiet = false, sitting = false, sitToken = nil, conj = nil, conjDropAt = {},
	open = 0, loginAt = nil, newOpen = false, helloToken = nil, hooked = false,
	listening = false, listenAt = nil, lowAt = nil, bags = nil, bagsAt = nil } -- (2.8.3) the quiet listen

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

-- the game's own names of the Food and Drink buffs (the buff of bread from a vendor, spell 433, and of water, 430;
-- UNVERIFIED ids), English when the game does not say
local function buffNames()
	local cs = rawget(_G, "C_Spell")
	local get = type(cs) == "table" and cs.GetSpellName or nil
	local f, d = W.Plain(call(get, 433)), W.Plain(call(get, 430))
	return (type(f) == "string" and f ~= "") and f or "Food", (type(d) == "string" and d ~= "") and d or "Drink"
end

-- sitting with the Food buff, the Drink buff (a missing or secret answer: no)
local function eatingNow()
	local ua = rawget(_G, "C_UnitAuras")
	local get = type(ua) == "table" and ua.GetBuffDataByIndex or nil
	if type(get) ~= "function" then return false, false end
	local food, drink = buffNames()
	local f, d = false, false
	for i = 1, 40 do
		local a = W.Plain(call(get, "player", i))
		if type(a) ~= "table" then break end
		local n = W.Plain(a.name)
		if n == food then f = true elseif n == drink then d = true end
	end
	return f, d
end

-- anything to eat, anything to drink in the bags (an item whose use spell is Food or Drink); nil, nil when the game cannot say
local function bagsHave()
	local cc, ci = rawget(_G, "C_Container"), rawget(_G, "C_Item")
	local slots = type(cc) == "table" and cc.GetContainerNumSlots or nil
	local idAt = type(cc) == "table" and cc.GetContainerItemID or nil
	local spell = type(ci) == "table" and ci.GetItemSpell or nil
	if type(slots) ~= "function" or type(idAt) ~= "function" or type(spell) ~= "function" then return nil, nil end
	local food, drink = buffNames()
	local f, d = false, false
	for bag = 0, 4 do
		for slot = 1, num(call(slots, bag)) or 0 do
			local id = num(call(idAt, bag, slot))
			if id then
				local n = W.Plain(call(spell, id))
				if n == food then f = true elseif n == drink then d = true end
			end
		end
	end
	return f, d
end

local function hasMana()
	local _, cls = call(UnitClass, "player")
	return MANA[W.Plain(cls)] == true
end

local function share(cur, max)
	cur, max = num(cur), num(max)
	if not (cur and max and max > 0) then return nil end
	return cur / max
end
local function lowHealth()
	local s = share(call(rawget(_G, "UnitHealth"), "player"), call(rawget(_G, "UnitHealthMax"), "player"))
	return s ~= nil and s < 0.5
end
local function lowMana()
	local s = share(call(rawget(_G, "UnitPower"), "player", 0), call(rawget(_G, "UnitPowerMax"), "player", 0))
	return s ~= nil and s < 0.5
end

-- conjured food and water in the bags now; a drop is remembered (what they sat down with was conjured)
local function conjured()
	local s = type(Eats.Stock) == "function" and Eats.Stock() or {}
	return { water = tonumber(s.water) or 0, food = tonumber(s.food) or 0 }
end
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

local function orderLive()
	local o = type(Eats.MyOrder) == "function" and call(Eats.MyOrder) or nil
	return type(o) == "table" and (o.state == "waiting" or o.state == "accepted")
end

local function inRaidOrInstance()
	if W.InInstance() then return true end
	return W.Plain(call(rawget(_G, "IsInRaid"))) == true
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

---------------------------------------------------------------------------
-- (2.8.3) The quiet listen
---------------------------------------------------------------------------

-- food, drink in the bags (bagsHave), kept BAGS_KEEP s: the quiet listen asks it only while health or mana is low
local function bagsKept()
	local t = now()
	if not st.bags or not st.bagsAt or t - st.bagsAt >= BAGS_KEEP then
		local f, d = bagsHave()
		st.bags, st.bagsAt = { f, d }, t
	end
	return st.bags[1], st.bags[2]
end

-- Mod.Low() -> true while the player is low the way the food and water cards read it, whether or not a Mage is known:
-- sitting down to eat or drink (the Food or Drink buff), or health under half with no food in the bags and nothing
-- conjured to eat, or (the classes with mana) mana under half with no drink and nothing conjured to drink.
function Mod.Low()
	if st.sitting then return true end
	local have = st.conj or conjured()
	if have.food <= 0 and lowHealth() then
		local f = bagsKept()
		if f == false then return true end
	end
	if have.water <= 0 and hasMana() and lowMana() then
		local _, d = bagsKept()
		if d == false then return true end
	end
	return false
end

-- Mod.Listening() -> true while Wuber listens for Mages' beacons in the background (Net.ChannelSlots holds the channel
-- name as for a rider whose window is open). Nothing is sent for it.
function Mod.Listening()
	local t = now()
	if st.listenAt and t >= st.listenAt and t - st.listenAt < LISTEN_LOOK then return st.listening end
	st.listenAt = t
	local on = false
	if W.db and not (W.db.eatsOffers == false and W.db.eatsMark == false) and Eats.IsOn() and call(Eats.IsMage) ~= true
		and not inRaidOrInstance() and not orderLive()
		and W.Plain(call(rawget(_G, "UnitIsDeadOrGhost"), "player")) ~= true then
		-- (never starts in a fight: the channel name is joined after it; one already held stays)
		if (st.listening or not W.InCombat()) and Mod.Low() then st.lowAt = t end
		on = st.lowAt ~= nil and t >= st.lowAt and t - st.lowAt <= LISTEN_TAIL
	end
	if not on then st.lowAt = nil end
	st.listening = on
	return on
end
Eats.Listening = Mod.Listening

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------

local function closeBtn(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(22, 22)
	b:RegisterForClicks("LeftButtonUp")
	b.glyph = T.Icon(b, "close", 9, "muted", "ARTWORK")
	b.glyph:SetPoint("CENTER", b, "CENTER")
	T.Press(b)
	b:SetScript("OnClick", function() Eats.Safe("offer-x", onClick) end)
	return b
end

local function buildCard()
	local f = CreateFrame("Frame", "WuberEatsOfferCard", UIParent)
	f:SetSize(300, 130)
	f:SetPoint("TOP", UIParent, "TOP", 0, -140)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f.card = T.Card(f, 300, 130, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
	f.card:SetAllPoints(f)
	f.brandRow = Eats.Brand(f.card, 18)
	-- (2.8.0) the gnome courier on the "Wuber Eats is here" card
	f.pic = type(Eats.Picture) == "function" and Eats.Picture(f.card, PIC) or f.card:CreateTexture(nil, "ARTWORK")
	f.pic:Hide()
	f.brand, f.mark = f.brandRow.text, f.brandRow.mark
	f.title = T.Para(f.card, "body", "white", 272, "bold") -- drawn by a T.Para line (wraps; the card grows)
	f.line = T.Para(f.card, "sub", "muted", 272) -- drawn by a T.Para line (wraps; the card grows)
	f.x = closeBtn(f.card, function() Mod.NotNow() end)
	f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
	T.Tip(f.x, W.L["Close"])
	f.order = T.Pill(f.card, WORDS.order, "primary", 96, 24)
	f.order:SetScript("OnClick", function() Eats.Safe("offer-order", Mod.Order) end)
	f.notNow = T.Pill(f.card, WORDS.notNow, "dark", 86, 24)
	f.notNow:SetScript("OnClick", function() Eats.Safe("offer-notnow", Mod.NotNow) end)
	f:Hide()
	return f
end

-- sizes the card from its words (they wrap, the pills grow; the pills stack when they do not fit side by side)
local function layout(c)
	local pad, gap = 14, 8
	local w = 300
	T.GrowPill(c.order)
	T.GrowPill(c.notNow)
	local pw1 = tonumber((c.order:GetWidth())) or 96
	local pw2 = tonumber((c.notNow:GetWidth())) or 86
	local stacked = false
	if pad + pw1 + gap + pw2 + pad > w then
		if pad + pw1 + gap + pw2 + pad <= 360 then w = pad + pw1 + gap + pw2 + pad else stacked = true end
	end
	w = math.max(w, pad + pw1 + pad, pad + pw2 + pad)
	c:SetWidth(w)
	c.card:SetWidth(w)
	local function para(fs, width, text)
		fs:SetWidth(width)
		fs.paraW = width
		return tonumber(fs:SetPara(text)) or 14
	end
	local y = 12
	anchor(c.brandRow, "TOPLEFT", c, "TOPLEFT", pad, -y)
	y = y + 18 + 8
	-- (2.8.0) every Eats offer card: the painted picture at the left (here / hungry / thirsty), the words beside it
	local x = pad
	local picTop = y
	do
		local k = "here"
		if c.moment ~= "hello" and type(c.kinds) == "table" and not (c.kinds.food and c.kinds.water) then
			k = c.kinds.food and "hungry" or "thirsty"
		end
		if c.pic.SetKind then c.pic:SetKind(k) end
		anchor(c.pic, "TOPLEFT", c, "TOPLEFT", pad, -y)
		c.pic:Show()
		x = pad + PIC + 10
	end
	local th = para(c.title, w - x - 34, c.words.title) -- (room for the x)
	anchor(c.title, "TOPLEFT", c, "TOPLEFT", x, -y)
	y = y + th + 4
	local lh = para(c.line, w - x - pad, c.words.line)
	anchor(c.line, "TOPLEFT", c, "TOPLEFT", x, -y)
	y = y + lh + 10
	y = math.max(y, picTop + PIC + 10)
	anchor(c.order, "TOPLEFT", c, "TOPLEFT", pad, -y)
	c.notNow:ClearAllPoints()
	if stacked then
		y = y + 24 + 6
		c.notNow:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
	else
		c.notNow:SetPoint("LEFT", c.order, "RIGHT", gap, 0)
	end
	y = y + 24 + 12
	c:SetSize(w, y)
	c.card:SetSize(w, y)
	return w, y
end

-- top middle, else the nearest place clear of the big round button and its console (as the Next stop card), above a toast
local function place(c)
	local w, h = layout(c)
	if type(UI.PlaceCardTop) == "function" then
		UI.PlaceCardTop(c, w, h)
	else
		anchor(c, "TOP", UIParent, "TOP", 0, -140)
	end
end

function Mod.Card() return st.card end

function Mod.Hide(immediate)
	local c = st.card
	if not c then return end
	c.token = nil
	if c:IsShown() then
		if immediate then c:Hide() else A.FadeOut(c, 0.2) end
	end
end

-- Not now (and the x): every Eats card is quiet for the rest of the session
function Mod.NotNow()
	st.quiet = true
	Mod.Hide()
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

local function words(moment, kinds)
	local n = #Eats.OpenCouriers()
	local count = W.Plural(n, "%d Mage delivering", "%d Mages delivering") -- drawn by a T.Para line (wraps; the card grows)
	-- (2.8.0) the button says what it orders: Order food / Order water, "Order" for both
	if moment == "hello" or type(kinds) ~= "table" then return { title = WORDS.both, line = WORDS.helloLine, order = WORDS.order } end
	local order = (kinds.food and not kinds.water) and WORDS.orderFood or ((kinds.water and not kinds.food) and WORDS.orderWater or WORDS.order)
	local title = (kinds.food and kinds.water) and WORDS.both or (kinds.food and WORDS.food or WORDS.water)
	return { title = title, line = count, order = order }
end

local function show(moment, kinds)
	local c = st.card or buildCard()
	st.card = c
	c.moment, c.kinds = moment, kinds
	c.words = words(moment, kinds)
	c.order:SetLabel(c.words.order or WORDS.order)
	T.Tip(c.order, c.words.order or WORDS.order)
	place(c)
	local d = data(true)
	if d then
		d.at = time()
		if moment == "hello" then
			d.hello = (tonumber(d.hello) or 0) + 1
			d.helloAt = time()
		end
	end
	if moment == "hello" then st.newOpen = false end
	A.FadeIn(c, 0.2)
	local token = {}
	c.token = token
	-- once a second: a fight, the window, another card, an order or no Mage open takes it away; the big button dragged onto
	-- it moves it; a toast over it puts it on top
	local function watch()
		if c.token ~= token or not c:IsShown() then return end
		if (UI.IsShown and UI.IsShown()) or otherCardUp() or W.InCombat() or inRaidOrInstance() or orderLive()
			or #Eats.OpenCouriers() == 0 or (W.db and W.db.eatsOffers == false) then
			Mod.Hide(true)
			return
		end
		if type(UI.CardCoveredByBig) == "function" and UI.CardCoveredByBig(c) then place(c) end
		if type(UI.LiftCardOverToasts) == "function" then UI.LiftCardOverToasts(c) end
		W.After(CHECK, watch)
	end
	W.After(CHECK, watch)
end

-- Mod.Try(moment, force) -> true when the card for that moment showed
function Mod.Try(moment, force)
	if Mod.Why(moment, force) then return false end
	local kinds = nil
	if moment ~= "hello" then
		kinds = Mod.Kinds((force or moment ~= "fight") and "eat" or "fight")
		if not kinds then return false end
	end
	show(moment, kinds)
	return true
end

-- sat down: a few seconds later, if still sitting, the card; stood up: the card of that moment goes (not a Not now)
local function sitCheck()
	local f, d = eatingNow()
	local sitting = f or d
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
			anchor(f, "CENTER", mm, "CENTER", math.cos(a) * (r + out), math.sin(a) * (r + out))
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
		if st.listening and not (st.card and st.card:IsShown()) then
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
W.On("BAG_UPDATE_DELAYED", function()
	st.bags, st.bagsAt = nil, nil
	Eats.Safe("offer-bags", noteBags)
end)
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
