-- Version 3, the part "eats": what is drawn of the Ride home card, the offer and the map of an order, and what their clicks do. A player's
-- own clicks (c:clickOn), real Mages. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local WATER, FOOD = 5350, 5349
local ORG = { mapID = 1454, x = 0.25, y = 0.75, zone = "Orgrimmar", sub = "" }

local function world(opts)
	opts = opts or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { spells = { 5504, 587 }, spot = opts.spot })
	local b = T.rider(w, BUYER, { class = "PRIEST", spot = opts.spot and { mapID = 1454, x = 0.5, y = 0.5, zone = "Orgrimmar", sub = "" } or nil })
	for _, c in ipairs({ m, b }) do c.W.db.helperNudgeOff = true end -- (the Helper's card waits in front of every card)
	b.W.Char().eatsOffer = { bought = true } -- (no "Wuber Eats is here" by itself)
	T.settle(w)
	m:setBag(WATER, 40)
	m:setBag(FOOD, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(5)
	return w, b, m
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function box(f) return H.rect(f) end
local function top(f) return box(f).b + box(f).h end

test("v3 eats card: the gnome is 48, as tall as the three lines beside him, over two gold buttons of one size", function()
	local w, b = world()
	local card = E.card(b, 324)
	w:advance(0.5)
	eq(box(card.pic).w, 48) eq(box(card.pic).h, 48)
	eq(E.text(card.heroName), "Wuber Eats")
	local up, down = top(card.heroName), box(card.heroCount).b
	ok(math.abs((up - down) - 48) <= 10, "the three lines are about as tall: " .. (up - down))
	ok(box(card.heroName).l > box(card.pic).l + 48, "beside him")
	eq(box(card.orderWater).w, box(card.orderFood).w) eq(top(card.orderWater), top(card.orderFood))
	ok(top(card.orderWater) < box(card.pic).b, "the buttons under the picture")
	ok(box(card).h < 136, "a low card, so more drivers show: " .. box(card).h)
	done(w)
end)

test("v3 eats card: the name turns to the theme's own gold", function()
	local w, b = world()
	local card, Th = E.card(b, 324), b.W.Theme
	for _, id in ipairs({ "daylight", "classic" }) do
		Th.SetTheme(id)
		w:advance(0.5)
		ok(card.heroName:GetText():find(Th.Code("gold"), 1, true), id .. ": " .. card.heroName:GetText())
	end
	done(w)
end)

test("v3 eats card: in a fight a press does nothing, the button says so and is itself again after it", function()
	local w, b = world()
	local card = E.card(b, 324)
	w:advance(0.5)
	local high = box(card).h
	w:enterCombat(b)
	b:clickOn(card.orderWater)
	w:advance(0.5)
	eq(E.text(card.orderWater.label), "After combat")
	eq(E.text(card.orderFood.label), "Order food", "only the one that was pressed")
	ok(not card.isOpen, "no order screen")
	eq(box(card).h, high, "nothing on the page moved")
	w:leaveCombat(b)
	w:advance(1)
	eq(E.text(card.orderWater.label), "Order water")
	b:clickOn(card.orderWater)
	w:advance(0.5)
	ok(card.isOpen and card.shop.st.mode == "sheet", "and it works")
	eq(card.shop.st.water, 1) eq(card.shop.st.food, 0)
	done(w)
end)

test("v3 eats card: an error in a click counts for Wuber Eats' own switch-off and does not break the page", function()
	local w, b = world()
	local card = E.card(b, 324)
	b.W.Mod("UI.Eats.Shop").listed = function() error("made up") end
	b:clickOn(card.orderWater)
	w:advance(0.5)
	ok((b.W.Eats.errors or 0) >= 1, "counted")
	ok(H.visible(card), "the card is still there")
	w.errors = {}
	b.W.lastError = nil
	T.clean(w)
end)

-- three Mages, as the engine hears them: two with water and food, one with food alone
local function three(c)
	local heard = {}
	for i, n in ipairs({ "Miarosalind", "Talvenorith", "Bramwell" }) do
		heard[i] = { key = n:lower() .. "-demo", name = n, map = 1454, sameZone = true, water = i < 3 and 20 or 0, food = 20, fee = 1000 * i, rank = i, age = 2 }
	end
	c.W.Eats.Couriers = function() return heard end
	c.W.Eats.RefreshCard()
end
local function names(sh)
	local out = {}
	for _, r in ipairs(sh.rows) do if H.visible(r) then out[#out + 1] = E.text(r.label) end end
	return out
end

test("v3 eats several Mages: See all and Order water both lead to every name in one click, and a name to its order", function()
	local w, b = world()
	local card = E.card(b, 324)
	ok(not H.visible(card.seeAll), "one Mage: no See all")
	three(b)
	w:advance(0.5)
	eq(E.text(card.heroCount), "3 Mages delivering")
	local link, food = box(card.seeAll), box(card.orderFood)
	ok(math.abs((link.l + link.w) - (food.l + food.w)) < 1 and link.w < 60, "the link ends where the buttons end, as wide as its words: " .. link.w .. " ends " .. (link.l + link.w) .. " / " .. (food.l + food.w))
	b:clickOn(card.seeAll)
	w:advance(0.5)
	local sh = card.shop
	eq(#names(sh), 3, "all three")
	b:clickOn(card.back)
	w:advance(0.5)
	b:clickOn(card.orderWater)
	w:advance(0.5)
	local n = names(sh)
	eq(#n, 3, "all three")
	ok(n[1]:find("Miarosalind", 1, true) and n[2]:find("Talvenorith", 1, true), "who has water comes first")
	ok(n[3]:find("Bramwell", 1, true) and n[3]:find("Food", 1, true), "who has none says what they bring: " .. n[3])
	b:clickOn(sh.rows[2])
	w:advance(0.5)
	eq(sh.st.mage, "talvenorith-demo") eq(sh.st.water, 1) eq(sh.st.food, 0)
	ok(H.visible(sh.order), "Order is there")
	eq(b.W.Eats.MyOrder(), nil, "nothing is ordered yet")
	b:clickOn(card.back)
	w:advance(0.5)
	eq(#names(sh), 3, "Back: the names again")
	b:clickOn(sh.rows[3])
	w:advance(0.5)
	eq(sh.st.water, 0) eq(sh.st.food, 1, "one stack of what this Mage has")
	ok(H.visible(sh.order), "and Order is there")
	b:clickOn(card.back)
	w:advance(0.5)
	b:clickOn(card.back)
	w:advance(0.5)
	ok(H.visible(card.orderWater), "Back twice: the first look")
	done(w)
end)

test("v3 eats several Mages: nine Mages are nine names", function()
	local w, b = world()
	local card = E.card(b, 324)
	local heard = {}
	for i = 1, 9 do heard[i] = { key = "m" .. i, name = "Mage" .. i, map = 1454, sameZone = true, water = 20, food = 20, fee = 1000, rank = 1, age = i } end
	b.W.Eats.Couriers = function() return heard end
	b.W.Eats.RefreshCard()
	b:clickOn(card.seeAll)
	w:advance(0.5)
	eq(#names(card.shop), 9)
	table.remove(heard)
	b.W.Eats.RefreshCard()
	eq(#names(card.shop), 8, "one who stops goes")
	done(w)
end)

-- (the new Ride home asks for a block; nothing else on the page knows this file)
test("v3 eats block: Ride home's block is this card, comes and goes by itself, and brings Order into view once", function()
	local w, b, m = world()
	local UI, Th = b.W.UI, b.W.Theme
	local page = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	page:SetSize(360, 260)
	page:SetPoint("CENTER")
	local col = Th.Column(page, { scroll = true })
	local spacer = b.env.CreateFrame("Frame", nil, page)
	spacer:SetSize(10, 150)
	col:Add(spacer)
	local refreshed = 0
	local function draw() col:Blocks("home", { "eats" }) col:Layout() end
	UI.Refresh = function() refreshed = refreshed + 1 draw() end
	draw()
	w:advance(1)
	local card = UI.BlockPart("home", "eats", col.body)
	ok(card and H.visible(card), "the card stands on the page")
	eq(E.text(card.heroCount), MAGE .. " \194\183 In your zone \194\183 50s", "the one Mage by name")
	b:scrollIntoView(card.orderWater)
	b:clickOn(card.orderWater)
	w:advance(2)
	ok(refreshed > 0, "a card that grew asks the page to draw itself")
	local order = card.shop.order
	ok(H.visible(order) and col:InView(order), "Order is drawn, and in view")
	ok(box(order).b >= box(page).b - 0.5, "all of it")
	col.scroll:ScrollTo(0, true)
	draw()
	w:advance(1)
	eq(col.scroll.offset, 0, "the player's own scrolling is left alone")
	b:scrollIntoView(card.back)
	b:clickOn(card.back)
	w:advance(1)
	m.W.Eats.SetDelivering(false)
	w:advance(5)
	ok(not H.visible(card), "no Mage: no card")
	done(w)
end)

test("v3 eats offer: Not now and the x quiet them for the session, a Mage who stops only takes the card away", function()
	for _, how in ipairs({ "notNow", "x", "stop" }) do
		local w, b, m = world()
		local Offer = b.W.Mod("UI.Eats.Offer")
		ok(Offer.Try("eat", true), "it may come: " .. tostring(Offer.Why("eat", true)))
		w:advance(1)
		local c = Offer.Card()
		ok(c and H.visible(c), how .. ": the offer is up")
		if how == "stop" then
			m.W.Eats.SetDelivering(false)
			w:advance(4)
		else
			b:clickOn(c[how])
			w:advance(1)
		end
		ok(not H.visible(c), how .. ": it is gone")
		b.W.Char().eatsOffer = {} -- (an hour later)
		local why = Offer.Why("eat", true)
		eq(why, how == "stop" and "no mage" or "not now", how)
		done(w)
	end
end)

test("v3 eats map: the courier's face where the Mage is; no map once the Mage is somewhere else, the words say where", function()
	local w, b, m = world({ spot = ORG })
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	local holder = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	holder:SetSize(300, 400)
	holder:SetPoint("CENTER")
	b.W.Eats.TrackerDraw(holder, 300, 0)
	local tr = holder.wuberEatsTracker
	ok(H.visible(tr.pin) and H.visible(tr.panel), "the pin on its map")
	eq(E.text(tr.courier), MAGE)
	ok(E.text(tr.estimate):find("^About"), "how far: " .. E.text(tr.estimate))
	local real = b.W.Eats.PinView
	-- further away than the strip shows: the face stands at the edge, whole
	b.W.Eats.PinView = function() return { state = "shown", map = 1454, x = 0.6, y = 0.02, alpha = 1 } end
	b.W.Eats.TrackerDraw(holder, 300, 0)
	ok(top(tr.pin) <= top(tr.panel) + 0.5 and box(tr.pin).b >= box(tr.panel).b, "the whole face on the strip")
	b.W.Eats.PinView = function() return { state = "zone", line = "Your Mage is in Undercity" } end
	local y = b.W.Eats.TrackerDraw(holder, 300, 0)
	ok(not H.visible(tr.panel) and not H.visible(tr.pin), "no map that can't show the Mage")
	eq(E.text(tr.status), "Your Mage is in Undercity")
	ok(y < 100, "and no hole where it was: " .. y)
	b.W.Eats.PinView = real
	b.W.Eats.TrackerDraw(holder, 300, 0)
	ok(H.visible(tr.pin), "back on the map")
	done(w)
end)
