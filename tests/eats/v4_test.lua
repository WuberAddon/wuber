-- Tests of Wuber Eats V4 (2.8.0): simpler screens with the gnome courier. One main action per screen in Wuber's gold
-- (the "primary" pill), the gnome on the screens ("Wuber Eats" with the gnome head at the top, the gnome picture on the
-- first card), everything a first-time player does not need behind one "More". The buyer: the Ride home card says
-- "A Mage can bring you food and water." with "Order water" / "Order food", which open the order screen on the best Mage
-- with one stack chosen (the Mage list only behind More > "Change Mage"; Stronger / Weaker behind More; the cap line only
-- at the cap). The Mage: "Start delivering" under the Mage's own line, then the console straight away (no "Deliver as a
-- Mage" step on the card), an order on top with Accept and Decline side by side, "You can make" and the title behind More.
-- The art: three 32-bit TGAs in Wuber/Media (the card picture, the painted head, the flat head for 16-24 px).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats v4"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local W324 = 324

-- every shown font string under f, with its text (colour codes out)
local function strings(f, out)
	out = out or {}
	if type(f) ~= "table" or type(f.GetRegions) ~= "function" then return out end
	for _, r in ipairs({ f:GetRegions() }) do
		if type(r.GetText) == "function" and H.visible(r) and E.text(r) ~= "" then out[#out + 1] = r end
	end
	for _, kid in ipairs({ f:GetChildren() }) do strings(kid, out) end
	return out
end
local function says(f, text)
	for _, fs in ipairs(strings(f)) do if E.text(fs) == text then return fs end end
	return nil
end
-- the shown button under f whose label says text
local function button(f, text)
	local found
	local function walk(x)
		if found or type(x) ~= "table" or type(x.GetChildren) ~= "function" then return end
		if H.visible(x) and type(x.label) == "table" and E.text(x.label) == text then found = x return end
		for _, kid in ipairs({ x:GetChildren() }) do walk(kid) end
	end
	walk(f)
	return found
end
-- a shown texture under f whose file ends with name
local function texture(f, name)
	local found
	local function walk(x)
		if found or type(x) ~= "table" or type(x.GetRegions) ~= "function" or not H.visible(x) then return end
		for _, r in ipairs({ x:GetRegions() }) do
			local s = H.state[r]
			local p = s and s.texture
			if type(p) == "string" and H.visible(r) and p:gsub("\\", "/"):lower():find(name, 1, true) then found = r return end
		end
		for _, kid in ipairs({ x:GetChildren() }) do walk(kid) end
	end
	walk(f)
	return found
end
local function top(r) return H.rect(r).b + H.rect(r).h end

local SPELLS60 = { 5504, 5505, 5506, 6127, 10138, 10139, 10140, 587, 597, 990, 6129, 10144, 10145, 28612 }

-- opts.water / opts.food false: that kind not in the Mage's bags; opts.mages: how many Mages (default 1)
local function buyerWorld(opts)
	opts = opts or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local ms = {}
	local names = { MAGE, "Cara Lee", "Dov Mars" }
	for i = 1, opts.mages or 1 do
		ms[i] = E.mage(w, names[i], { level = 60, spells = opts.spells or { 5504, 587 } })
	end
	local b = T.rider(w, BUYER, { class = "PRIEST", level = opts.level or 60 })
	T.settle(w)
	for _, m in ipairs(ms) do
		if m.W.db then m.W.db.helperNudgeOff = true end
		if opts.water ~= false then m:setBag(opts.waterId or 5350, 40) end
		if opts.food ~= false then m:setBag(opts.foodId or 5349, 20) end
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
	end
	w:advance(5)
	local card = E.card(b, W324)
	b.W.Eats.RefreshCard()
	return w, ms, b, card
end

---------------------------------------------------------------------------
-- The art
---------------------------------------------------------------------------

-- width, height, bits and image type of a TGA file (nil when it cannot be read)
local function tga(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local h = f:read(18)
	f:close()
	if not h or #h < 18 then return nil end
	local function u16(i) return h:byte(i) + 256 * h:byte(i + 1) end
	return { kind = h:byte(3), w = u16(13), h = u16(15), bits = h:byte(17) }
end

test("eats v4 art: the card picture, the painted head and the flat head are 32-bit uncompressed TGAs, power of two", function()
	for _, a in ipairs({ { "eats_gnome", 128 }, { "eats_head", 64 }, { "eats_head_flat", 32 } }) do
		local t = tga(H.root .. "/Wuber/Media/" .. a[1] .. ".tga")
		ok(t ~= nil, a[1] .. ".tga is in Wuber/Media")
		if t then
			eq(t.kind, 2, a[1] .. ": uncompressed true colour")
			eq(t.bits, 32, a[1] .. ": 32 bits (8 alpha)")
			eq(t.w, a[2], a[1] .. ": width")
			eq(t.h, a[2], a[1] .. ": height")
		end
	end
end)

test("eats v4 art: the Wuber Eats mark is the gnome head (flat up to 24 px, painted above)", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "PRIEST" })
	T.settle(w)
	local Eats = b.W.Eats
	local holder = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	holder:SetSize(100, 100)
	holder:SetPoint("CENTER")
	local small = Eats.Mark(holder, 18)
	small:SetPoint("TOPLEFT", holder, "TOPLEFT")
	ok(texture(small, "media/eats_head_flat") ~= nil, "18 px: the flat head")
	local big = Eats.Mark(holder, 40)
	big:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -30)
	ok(texture(big, "media/eats_head") ~= nil and texture(big, "media/eats_head_flat") == nil, "40 px: the painted head")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The buyer
---------------------------------------------------------------------------

test("eats v4 buyer: the Ride home card shows the gnome, Wuber Eats, the line, the count and Order water / Order food in gold", function()
	local w, ms, b, card = buyerWorld()
	ok(card and H.visible(card), "the card shows")
	ok(texture(card, "media/eats_gnome") ~= nil, "the gnome picture")
	ok(says(card, "Wuber Eats") ~= nil, "Wuber Eats")
	ok(says(card, "A Mage can bring you food and water.") ~= nil, "the line")
	ok(H.visible(card.heroCount) and E.text(card.heroCount):find(MAGE, 1, true), "the one Mage there is, by name (3.0.0)")
	ok(says(card, "Thirsty? A Mage can bring it.") == nil, "not the old title")
	local ow, of = button(card, "Order water"), button(card, "Order food")
	ok(ow ~= nil and of ~= nil, "Order water and Order food")
	eq(ow and ow.style, "primary", "Order water is the gold main button")
	eq(of and of.style, "primary", "Order food is the gold main button")
	if ow and of then ok(math.abs(top(ow) - top(of)) < 1, "side by side") end
	T.clean(w)
end)

test("eats v4 buyer: only the kinds a Mage brings get a button", function()
	local w, ms, b, card = buyerWorld({ food = false, spells = { 5504 } }) -- (a Mage who knows Conjure Food makes it to order)
	ok(button(card, "Order water") ~= nil, "Order water")
	ok(button(card, "Order food") == nil, "no Order food: no Mage brings food")
	T.clean(w)
end)

test("eats v4 buyer: Order water with three Mages opens their names, a name the order screen with one stack of water, the rest behind More", function()
	local w, ms, b, card = buyerWorld({ mages = 3, spells = SPELLS60, waterId = 8079, foodId = 8076 })
	local ow = button(card, "Order water")
	ok(ow ~= nil, "Order water")
	if not ow then T.clean(w) return end
	b:clickOn(ow)
	w:advance(0.2)
	local sh = card.shop
	-- (3.0.0: with several Mages the player chooses; before, the best one was picked and the others hid behind More)
	ok(sh and sh.st.mode == "list" and H.visible(sh.rows[3]), "all three Mages by name")
	b:clickOn(sh.rows[1])
	w:advance(0.2)
	ok(sh and sh.st.mode == "sheet", "the order screen")
	eq(sh and sh.st.water, 1, "one stack of water")
	eq(sh and sh.st.food, 0, "no food")
	local order = sh and sh.order and H.visible(sh.order) and sh.order or nil -- (its label carries the fee: "Order · 15s")
	ok(order ~= nil, "Order shows")
	ok(order and E.text(order.label):find("Order", 1, true) == 1, "the gold button says Order, then the fee")
	eq(order and order.style, "primary", "Order is the gold main button")
	ok(button(card, "Stronger") == nil and button(card, "Weaker") == nil, "Stronger / Weaker wait behind More")
	ok(says(card, "Up to 6 stacks (one trade)") == nil, "no cap line below the cap")
	ok(not H.visible(sh.rows[1]), "the list gives way")
	ok(button(card, "Change Mage") == nil, "Change Mage waits behind More")
	local more = button(card, "More")
	ok(more ~= nil, "More shows")
	if more then
		b:clickOn(more)
		w:advance(0.2)
		ok(button(card, "Stronger") ~= nil and button(card, "Weaker") ~= nil, "More shows Stronger / Weaker")
		local cm = button(card, "Change Mage")
		ok(cm ~= nil, "More shows Change Mage (three Mages)")
		if cm then
			b:clickOn(cm)
			w:advance(0.2)
			eq(sh.st.mode, "list", "Change Mage opens the list")
			ok(sh.rows[3] and H.visible(sh.rows[3]), "all three Mages listed")
			ok(not E.text(sh.rows[1].label):find("Intern", 1, true), "a row is name, zone and fee (the title is on the order screen)")
		end
	end
	T.clean(w)
end)

test("eats v4 buyer: the cap line shows only when + stops at 6 stacks", function()
	local w, ms, b, card = buyerWorld()
	b:clickOn(button(card, "Order water"))
	w:advance(0.2)
	local sh = card.shop
	for _ = 1, 8 do if H.visible(sh.addWater) and sh.total() < 6 then b:clickOn(sh.addWater) end end
	w:advance(0.2)
	eq(sh.total(), 6, "six stacks")
	ok(says(card, "Up to 6 stacks (one trade)") ~= nil, "the cap line at the cap")
	T.clean(w)
end)

test("eats v4 buyer: Back at the top of the order screen goes back to the card", function()
	local w, ms, b, card = buyerWorld()
	b:clickOn(button(card, "Order food"))
	w:advance(0.2)
	ok(button(card, "Order water") == nil, "the card's buttons give way to the order screen")
	local back = button(card, "Back")
	ok(back ~= nil, "Back shows")
	if back then
		ok(top(back) > top(card.shop.order), "Back is at the top, above Order")
		b:clickOn(back)
		w:advance(0.2)
		ok(button(card, "Order water") ~= nil, "the card again")
	end
	T.clean(w)
end)

test("eats v4 buyer: on the way, I got it is the gold main button; after the delivery the stars and Order again, tags behind More", function()
	local w, ms, b, card = buyerWorld()
	local m = ms[1]
	b:clickOn(button(card, "Order water"))
	w:advance(0.2)
	b:clickOn(card.shop.order)
	w:advance(1)
	local o = b.W.Eats.MyOrder()
	ok(o ~= nil, "an order")
	if not o then T.clean(w) return end
	m.W.Eats.AcceptOrder(o.id)
	w:advance(2)
	b.W.Eats.RefreshCard()
	local got = button(card, "I got it")
	eq(got and got.style, "primary", "I got it is gold")
	ok(button(card, "Cancel") ~= nil, "Cancel stays in sight")
	E.trade(w, m, b, { { 5350, 20 } })
	w:advance(1)
	b.W.Eats.RefreshCard()
	local again = button(card, "Order again")
	eq(again and again.style, "primary", "Order again is gold")
	ok(says(card, "Tap a star") == nil, "no 'Tap a star' line")
	ok(button(card, "Quick delivery") == nil, "the tags wait behind More")
	local more = button(card, "More")
	ok(more ~= nil, "More")
	if more then
		b:clickOn(more)
		w:advance(0.2)
		ok(button(card, "Quick delivery") ~= nil, "More shows the tags")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The Mage
---------------------------------------------------------------------------

local function mageWorld(signed)
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { level = 60, spells = { 5504, 587 } })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	if m.W.db then m.W.db.helperNudgeOff = true end
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	if signed then
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
	end
	w:advance(5)
	local card = E.card(m, W324)
	m.W.Eats.RefreshCard()
	return w, m, b, card
end

test("eats v4 mage: the first look is the gnome, the Mage's line and Start delivering in gold", function()
	local w, m, b, card = mageWorld(false)
	ok(card and H.visible(card), "the card shows")
	ok(texture(card, "media/eats_pic_mage") ~= nil, "the Mage picture")
	ok(texture(card, "media/eats_gnome") == nil, "not the gnome")
	ok(says(card, "Deliver it with Wuber Eats: riders order from you, and you set your own fee.") ~= nil, "the Mage's line")
	ok(says(card, "Thirsty? A Mage can bring it.") == nil, "not the buyer's line")
	local start = button(card, "Start delivering")
	eq(start and start.style, "primary", "Start delivering is gold")
	ok(button(card, "Deliver as a Mage") == nil, "no Deliver as a Mage step")
	if start then
		m:clickOn(start)
		w:advance(1)
		m.W.Eats.RefreshCard()
		ok(m.W.Eats.Delivering(), "delivering")
		ok(button(card, "Advertise deliveries") ~= nil, "the console straight away")
	end
	T.clean(w)
end)

test("eats v4 mage: delivering, the console shows the stock, the fee and Advertise in gold; You can make and the title behind More", function()
	local w, m, b, card = mageWorld(true)
	local adv = button(card, "Advertise deliveries")
	ok(adv ~= nil, "Advertise deliveries")
	eq(adv and adv.style, "primary", "Advertise is gold")
	ok(says(card, "Wuber Eats") ~= nil, "Wuber Eats at the top")
	ok(button(card, "Delivering: on") ~= nil, "Delivering: on")
	ok(says(card, "You can make") == nil, "You can make waits behind More")
	ok(says(card, "Fee per order") ~= nil, "the fee")
	local more = button(card, "More")
	ok(more ~= nil, "More")
	if more then
		m:clickOn(more)
		w:advance(0.2)
		m.W.Eats.RefreshCard()
		ok(says(card, "You can make") ~= nil, "More shows You can make")
	end
	T.clean(w)
end)

test("eats v4 mage: an order comes in on top, Accept (gold) and Decline side by side, Advertise folded away", function()
	local w, m, b, card = mageWorld(true)
	local id = b.W.Eats.PlaceOrder(b.W.Key(m.player.name), { { item = "w", stacks = 2 } })
	w:advance(1)
	m.W.Eats.RefreshCard()
	local acc, dec = button(card, "Accept"), button(card, "Decline")
	ok(acc ~= nil and dec ~= nil, "Accept and Decline")
	if acc and dec then
		eq(acc.style, "primary", "Accept is gold")
		ok(math.abs(top(acc) - top(dec)) < 1, "side by side")
		local fee = says(card, "Fee per order")
		ok(fee == nil or top(acc) > top(fee), "the order sits above the stock and the fee")
	end
	ok(button(card, "Advertise deliveries") == nil, "Advertise folds away while an order waits")
	if id then
		m.W.Eats.AcceptOrder(id)
		w:advance(1)
		m.W.Eats.RefreshCard()
		ok(button(card, "Can't reach them") ~= nil, "Can't reach them")
		local con = card.conHolder and card.conHolder.wuberEatsConsole
		local slot = con and con.offer and con.offer.wuberOffers and con.offer.wuberOffers[1]
		ok(slot and not H.visible(slot.again) and not H.visible(slot.hand), "the sheet only after Can't reach them")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The cards that come by themselves
---------------------------------------------------------------------------

test("eats v4 cards: the food and water cards say Order food / Order water; the Mage tip carries Wuber Eats", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	if b.W.db then b.W.db.helperNudgeOff = true end
	if m.W.db then m.W.db.helperNudgeOff = true end
	local d = b.W.Char()
	d.eatsOffer = d.eatsOffer or {}
	d.eatsOffer.bought = true
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(10)
	local Off = b.W.Mod("UI.Eats.Offer")
	local kinds = Off.Kinds and Off.Kinds("eat")
	ok(Off.Try("eat", true), "the card shows")
	local c = Off.Card()
	local want = (kinds and kinds.food and kinds.water) and "Order" or (kinds and kinds.food and "Order food" or "Order water")
	ok(c and button(c, want) ~= nil, "the Order button says " .. want)
	T.clean(w)
	-- the Mage tip
	local w2 = T.newWorld()
	local m2 = E.mage(w2, MAGE, { level = 60, spells = { 5504 } })
	if m2.W.db then m2.W.db.helperNudgeOff = true end
	T.settle(w2)
	w2:advance(130)
	local B = m2.W.Mod("UI.Bird")
	local tip = B.MageTipCard and B.MageTipCard()
	ok(tip and H.visible(tip), "the Mage tip shows")
	ok(tip and says(tip, "Wuber Eats") ~= nil, "the Mage tip says Wuber Eats")
	ok(tip and texture(tip, "media/eats_head") ~= nil, "with the gnome head")
	T.clean(w2)
end)

test("eats v4 cards: the Wuber Eats is here card says A Mage can bring you food and water. with the gnome picture", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	if b.W.db then b.W.db.helperNudgeOff = true end
	T.settle(w)
	w:advance(70)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(10)
	local Off = b.W.Mod("UI.Eats.Offer")
	Off.Try("hello", true) -- (it may have come by itself already: the first time a Mage is open)
	local c = Off.Card()
	ok(c and H.visible(c), "the hello card shows")
	ok(c and says(c, "A Mage can bring you food and water.") ~= nil, "its title")
	ok(c and says(c, "Wuber Eats: a Mage delivers food and water to you.") == nil, "not the old title")
	ok(c and texture(c, "media/eats_pic_here") ~= nil, "the Wuber Eats is here picture")
	T.clean(w)
end)
