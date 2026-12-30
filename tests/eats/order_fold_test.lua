-- Tests of the Wuber Eats order screen on Ride home at the window's normal size (2.8.0 release fix): the maintainer pressed
-- "Order water" on the gnome card with three drivers open in the list, and the order screen opened with its gold Order
-- button below the list's fold (cut off by the list's edge): an order screen with no way to send it. The layout scenes
-- drew the card alone on the screen, never inside Ride home's scrolling list, so nothing saw the cut. Here the card is
-- inside the real list (three drivers open, normal size, English and German): opening the order screen brings the whole
-- Order button inside the list's visible area by itself, More's extras (Stronger / Weaker, Change Mage) go under More so
-- they never push Order down, and a player who scrolls away afterwards is not pulled back.
-- (3.0.0) The order screen is a page of its own in the Eats tab, and Order is pinned at its foot: the same promises, asked of that page.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats order fold"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local SPELLS60 = { 5504, 5505, 5506, 6127, 10138, 10139, 10140, 587, 597, 990, 6129, 10144, 10145, 28612 }

local function drv(env, name, dest, price)
	return { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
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

-- the page of Wuber Eats of a client (inside the window)
local homeCard = E.home

-- a buyer (level 60 Priest) at Ride home, normal size, three drivers open in the list, and a level 60 Mage delivering
-- water and food made to order
local function world(opts)
	opts = opts or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { level = 60, spells = SPELLS60 })
	local b = T.rider(w, BUYER, { class = "PRIEST", level = 60, spot = "Thunder Bluff", locale = opts.locale,
		screenW = opts.screenW, screenH = opts.screenH, physW = opts.physW, physH = opts.physH })
	T.settle(w)
	for _, c in ipairs({ m, b }) do if c.W.db then c.W.db.helperNudgeOff = true end end
	b.W.db.coach = true -- (the first-run coach is done: it stands over the list otherwise)
	local okc, Coach = pcall(b.W.Mod, "UI.Coach")
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
	local d = b.W.Char()
	d.eatsOffer = d.eatsOffer or {}
	d.eatsOffer.bought = true -- (no "Wuber Eats is here" card over the window)
	m:setBag(8079, 40) -- (the Mage carries stronger water and food: Stronger / Weaker have a choice)
	m:setBag(8076, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(5)
	local UI = b.W.UI
	local list = { drv(b.env, "Anita", "Orgrimmar", 5000), drv(b.env, "Mia", "Undercity", 7500), drv(b.env, "Zed", "Stormwind City", 9000) }
	UI.Drivers = function() return list end
	UI.Driver = function(key) for _, x in ipairs(list) do if x.key == key then return x end end end
	b.W.Usual = function() return nil end
	b.W.AlreadyAt = function() return nil end
	UI.Toggle(true)
	w:advance(3)
	if UI.Fold and UI.Fold.IsUnfolded and UI.Fold.IsUnfolded() then UI.Fold.Toggle() w:advance(3) end -- normal size, not Wide
	UI.Refresh(true)
	w:advance(2)
	return w, m, b, UI.state.screens.home
end

-- true when f stands wholly on the page, at its foot where nothing scrolls or fades, with the numbers for the message
local function inside(f, clip)
	local ft, fb, ct, cb = f:GetTop(), f:GetBottom(), clip:GetTop(), clip:GetBottom()
	if not (ft and fb and ct and cb) then return false, "no position" end
	return fb >= cb and ft <= ct + 0.5, ("button %.1f..%.1f, page %.1f..%.1f"):format(fb, ft, cb, ct)
end

local function orderWaterOpens(locale, screen)
	local o = { locale = locale }
	for k, v in pairs(screen or {}) do o[k] = v end
	local w, m, b, home = world(o)
	local L = b.W.L
	b:clickOn(E.tab(b)) -- (24 Dec: the way to Wuber Eats is its tab; before it was a card with Order water in the list)
	w:advance(1)
	ok(not home.wide, "normal size")
	b:clickText("Ana Smith")
	w:advance(2)
	local card
	card = homeCard(b)
	ok(card and card.page and H.visible(card), "the page of Wuber Eats is open")
	local sh = card.shop
	eq(sh and sh.st.mode, "sheet", "a press on the Mage opened the order screen")
	local order = sh and sh.order and H.visible(sh.order) and sh.order or nil
	ok(order ~= nil, "Order is drawn")
	if order then
		eq(E.text(order.label), L["Order"] .. " \194\183 " .. b.W.Money(5000), "the price shows on the gold button with Order (the Mage's fee)")
	end
	if not order then T.clean(w) return end
	local yes, why = inside(order, card)
	ok(yes, (locale or "enUS") .. ": the whole Order button is on the page (" .. why .. ")")
	ok(b:topAt(order) == order, "and takes the mouse")
	-- the way back and the Mage's name, zone and fee line are in view too
	ok(b:topAt(card.back) == card.back, "the way back is in view")
	ok(H.visible(sh.head) and sh.head:GetBottom() > order:GetTop() and sh.head:GetTop() <= card:GetTop(), "so is the line of the Mage")
	return w, b, card, home, order
end

test("eats order fold: the Mage in the Eats tab opens the order screen with Order in view (three drivers open, normal size)", function()
	if not T.HAVE_UI then return end
	local w = orderWaterOpens(nil)
	if w then eq(#w.errors, 0, "no Lua errors") T.clean(w) end
end)

test("eats order fold: the same in German (longer words)", function()
	if not T.HAVE_UI then return end
	local w = orderWaterOpens("deDE")
	if w then eq(#w.errors, 0, "no Lua errors") T.clean(w) end
end)

test("eats order fold: the same on a 1920x1080 game window (the maintainer's)", function()
	if not T.HAVE_UI then return end
	local w = orderWaterOpens(nil, { screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 })
	if w then eq(#w.errors, 0, "no Lua errors") T.clean(w) end
end)

test("eats order fold: More opens under Order, never pushing it out of view", function()
	if not T.HAVE_UI then return end
	local w, b, card, home, order = orderWaterOpens(nil)
	if not w then return end
	local L = b.W.L
	local more = button(card, L["More"])
	ok(more ~= nil, "More shows")
	if more then
		local orderAt = (card:GetTop() or 0) - (order:GetTop() or 0) -- (Order's place in the card)
		b:scrollIntoView(more) -- (the player brings More into view with the wheel if it is past the edge)
		b:clickOn(more)
		w:advance(2)
		local stronger = button(card, L["Stronger"])
		ok(stronger ~= nil, "More shows Stronger / Weaker")
		ok(math.abs(((card:GetTop() or 0) - (order:GetTop() or 0)) - orderAt) < 0.5, "Order kept its place in the card")
		ok(stronger and stronger:GetTop() <= more:GetBottom() + 0.5, "Stronger / Weaker are under More")
		if stronger then b:scrollIntoView(stronger) w:advance(1) end
		ok(stronger and stronger:GetBottom() >= order:GetTop(), "and come into view over Order, not behind it")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("eats order fold: once in view, a player who scrolls back up is not pulled down again", function()
	if not T.HAVE_UI then return end
	local w, b, card = orderWaterOpens(nil)
	if not w then return end
	local more = button(card, b.W.L["More"])
	b:scrollIntoView(more)
	b:clickOn(more)
	w:advance(1)
	for _, way in ipairs({ -1, 1 }) do
		for _ = 1, 3 do b:wheelOn(card.shop.more, way) end
		w:advance(1)
		local at = card.column.scroll.offset
		b.W.UI.Refresh(true)
		b.W.Eats.RefreshCard()
		w:advance(2)
		eq(card.column.scroll.offset, at, "the page stays where the player put it")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
