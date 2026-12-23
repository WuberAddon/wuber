-- Wuber Eats in Simple mode, where every player starts (a player's report on 2.9.5: "my mage did not appear in list"):
-- "Where to?", the page the window opens on, said nothing of Wuber Eats. The buyer's Wuber heard the Mage and the player
-- saw no Mage, no count and no Order. Now a row there says how many Mages deliver and opens the list of them, by name
-- (Eats.WhereSlot in UI/Eats/Card.lua). Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats where to"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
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

for _, driver in ipairs({ false, true }) do
	test("eats where to: Simple mode says how many Mages deliver, and a click lists them by name (" .. (driver and "a driver open" or "no driver") .. ")", function()
		local w, m, b = simplePair({ driver = driver })
		local where = b.W.UI.state.screens.home.where
		ok(where and where:IsVisible(), "setup: the buyer is on Where to?")
		ok(not shows(b, "Mage delivering"), "nothing about Mages while none delivers")
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
		ok(until_(w, 90, function() return b.W.Eats.OpenCourierCount() == 1 end) ~= nil, "setup: the buyer's Wuber heard the Mage")
		w:advance(2)
		ok(where:IsVisible(), "still on Where to?")
		ok(shows(b, "1 Mage delivering"), "the page says so: " .. table.concat(whereWords(b), " / "))
		ok(shows(b, "Wuber Eats"), "and names Wuber Eats")
		ok(shows(b, "See all drivers"), "See all drivers is still there")
		b:clickText("1 Mage delivering")
		w:advance(2)
		ok(shows(b, MAGE), "the Mage's name is on screen after the click: " .. table.concat(whereWords(b), " / "))
		m.W.Eats.SetDelivering(false)
		w:advance(3)
		T.clean(w)
	end)
end

test("eats where to: the Mages' button leaves Where to? when the last Mage stops, and with the Eats card hidden", function()
	local w, m, b = simplePair()
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	until_(w, 90, function() return b.W.Eats.OpenCourierCount() == 1 end)
	w:advance(2)
	ok(shows(b, "1 Mage delivering"), "setup: on the page")
	m.W.Eats.SetDelivering(false)
	w:advance(3)
	ok(not shows(b, "Mage delivering"), "gone with the last Mage")
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	ok(shows(b, "1 Mage delivering"), "and back")
	b.W.db.eatsCard = false
	b.W.Fire("SETTINGS", "eatsCard")
	b.W.UI.RefreshNow()
	w:advance(1)
	ok(not shows(b, "Mage delivering"), "not with the Eats card hidden")
	T.clean(w)
end)

-- the button stands clear of the words above it and of "See all drivers", with the gold Summon me and its two lines too
for _, loc in ipairs({ "enUS", "deDE", "ruRU", "koKR" }) do
	test("eats where to: the Mages' button covers nothing on Where to? (" .. loc .. ", a price on the gold button)", function()
		local w, m, b = simplePair({ driver = true, locale = loc })
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
		until_(w, 90, function() return b.W.Eats.OpenCourierCount() == 1 end)
		local home = b.W.UI.state.screens.home
		local wh = home.where
		for _, t in ipairs(wh.tiles) do if t:IsShown() and t.place == "Booty Bay" then b:clickOn(t) end end
		w:advance(2)
		ok(wh.pay2:IsShown(), "setup: the gold button names its price")
		local btn
		for _, f in ipairs({ wh:GetChildren() }) do
			if f ~= wh.allBtn and f:IsShown() and f.label and (f.label:GetText() or "") == b.W.Plural(1, "%d Mage delivering", "%d Mages delivering") then btn = f end
		end
		ok(btn ~= nil, "the button is on the page (room between the last line and See all drivers: "
			.. tostring(math.floor((wh.pay2:GetBottom() or 0) - (wh.allBtn:GetTop() or 0))) .. ")")
		ok(btn:GetTop() <= wh.pay2:GetBottom(), "under the last line")
		ok(btn:GetBottom() >= wh.allBtn:GetTop(), "above See all drivers")
		ok(btn:GetLeft() >= wh:GetLeft() and btn:GetRight() <= wh:GetRight(), "inside the page")
		T.clean(w)
	end)
end
