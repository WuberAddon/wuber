-- Wuber Eats in Simple mode, where every player starts (a player's report on 2.9.5: "my mage did not appear in list"):
-- "Where to?", the page the window opens on, said nothing of Wuber Eats. The buyer's Wuber heard the Mage and the player
-- saw no Mage, no count and no Order. In 2.9.6 a row there said how many Mages deliver and opened the list of them, by name; version 3
-- has the Eats tab for it, in the bottom row of every page (24 Dec): one press, and every Mage is there by name. "Where to?" itself is
-- about summons only, but for an order on its way. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats where to"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

local function whereWords(c)
	local out = {}
	for _, s in ipairs(c:visibleTexts()) do out[#out + 1] = (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	return out
end
local function shows(c, text)
	for _, s in ipairs(whereWords(c)) do if s:find(text, 1, true) then return true end end
	return false
end

local function simplePair(o)
	o = o or {}
	local w = T.newWorld({ seed = 2 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local m = E.mage(w, MAGE, { level = 60 })
	local b = T.rider(w, BUYER, { class = "WARRIOR", simple = true, locale = o.locale, languageOn = o.locale and true or nil })
	if o.driver then
		local d = T.driver(w, T.CAL, { spot = "Booty Bay", netOnly = true })
		T.goOnline(d, { price = 10000 })
	end
	T.settle(w, 30)
	b.W.db.coach = true
	b.W.db.helperNudgeOff = true
	m:setBag(5350, 40)
	b.W.UI.Show("home")
	if b.W.UI.state.splashing then b.W.UI.EndSplash() end
	b.W.UI.RefreshNow()
	w:advance(5)
	return w, m, b
end

local MAGE2 = T.CAL
local function hears(w, b, n) return until_(w, 90, function() return b.W.Eats.OpenCourierCount() == n end) ~= nil end

local function eatsTab(w, b)
	b:clickOn(E.tab(b))
	w:advance(1)
	ok(b.W.Mod("UI.Eats.Card").page.frame:IsVisible(), "one press on the tab: the page of Wuber Eats")
end

for _, driver in ipairs({ false, true }) do
	test("eats where to: Simple mode: the Eats tab names the Mage who delivers, one press from Where to? (" .. (driver and "a driver open" or "no driver") .. ")", function()
		local w, m, b = simplePair({ driver = driver })
		local where = b.W.UI.state.screens.home.where
		ok(where and where:IsVisible(), "setup: the buyer is on Where to?")
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
		ok(hears(w, b, 1), "setup: the buyer's Wuber heard the Mage")
		w:advance(2)
		ok(where:IsVisible(), "still on Where to?")
		ok(not shows(b, "Ana Smith") and not shows(b, "Order water"), "which is about summons: " .. table.concat(whereWords(b), " / "))
		ok(shows(b, "See all drivers"), "See all drivers is there")
		eatsTab(w, b)
		ok(shows(b, "Ana Smith"), "with the Mage on it: " .. table.concat(whereWords(b), " / "))
		b:clickText("Ana Smith")
		w:advance(1)
		ok(shows(b, "Order \194\183"), "a press on the name: the order screen: " .. table.concat(whereWords(b), " / "))
		m.W.Eats.SetDelivering(false)
		w:advance(3)
		T.clean(w)
	end)
end

test("eats where to: two Mages: the tab lists both by name", function()
	local w, m, b = simplePair()
	local m2 = E.mage(w, MAGE2, { level = 60 })
	T.settle(w, 10)
	m2:setBag(5350, 40)
	for _, c in ipairs({ m, m2 }) do
		c.W.Eats.SignUp()
		c.W.Eats.SetDelivering(true)
	end
	ok(hears(w, b, 2), "setup: the buyer's Wuber heard both")
	eatsTab(w, b)
	ok(shows(b, "Ana Smith") and shows(b, "Cal Brown"), "both names: " .. table.concat(whereWords(b), " / "))
	T.clean(w)
end)

test("eats where to: the Mage leaves the list when they stop; the tab goes with Wuber Eats switched off", function()
	local w, m, b = simplePair()
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	hears(w, b, 1)
	eatsTab(w, b)
	ok(shows(b, "Ana Smith"), "setup: on the page")
	m.W.Eats.SetDelivering(false)
	w:advance(3)
	ok(not shows(b, "Ana Smith") and not shows(b, "Order \194\183"), "gone with the last Mage")
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	ok(shows(b, "Ana Smith"), "and back")
	b.W.Eats.SetOn(false)
	b.W.UI.RefreshNow()
	w:advance(1)
	ok(not E.tab(b):IsVisible(), "no tab with Wuber Eats off")
	eq(b.W.UI.state.tab, "Ride", "and the window stands on Ride")
	ok(not shows(b, "Ana Smith"), "without the Mage")
	T.clean(w)
end)

-- the row of an order on its way stands clear of the words around it, with the gold Summon me and its two lines too
for _, loc in ipairs({ "enUS", "deDE", "ruRU", "koKR" }) do
	test("eats where to: the row of an order covers nothing on Where to? (" .. loc .. ", a price on the gold button)", function()
		local w, m, b = simplePair({ driver = true, locale = loc })
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
		hears(w, b, 1)
		ok(b.W.Eats.PlaceOrder(b.W.Key(m.player.name), { { item = "w", stacks = 1 } }), "setup: an order is on its way")
		w:advance(1)
		local home = b.W.UI.state.screens.home
		local wh = home.where
		for _, t in ipairs(wh.tiles) do if t:IsShown() and t.place == "Booty Bay" then b:clickOn(t) end end
		w:advance(2)
		ok(wh.pay2:IsShown(), "setup: the gold button names its price")
		local card = home.content.wuberEatsCard
		ok(card and H.visible(card) and H.visible(card.live) and shows(b, "Ana Smith"), "the row is on the page: " .. table.concat(whereWords(b), " / "))
		ok(card:GetTop() <= wh.pay2:GetBottom(), "under the last line")
		ok(card:GetBottom() >= wh:GetBottom(), "and over the page's end")
		ok(card:GetBottom() >= wh.allBtn:GetTop() or card:GetTop() <= wh.allBtn:GetBottom(), "clear of See all drivers")
		ok(card:GetLeft() >= wh:GetLeft() and card:GetRight() <= wh:GetRight(), "inside the page")
		T.clean(w)
	end)
end
