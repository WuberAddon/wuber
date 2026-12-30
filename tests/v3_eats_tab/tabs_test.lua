-- The window's bottom row in version 3 (24 Dec): Ride, Trips, Drive, Eats. Where Clickers was, Wuber Eats is: one press, no message for a
-- summon to wait for, and nothing of it built before it is wanted. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local METRICS = dofile("tools/preview/textlayout.lua") -- (the shipped fonts' own widths)
local NAMES = { "Ride", "Trips", "Drive", "Eats" }

local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function bar(c)
	local out = {}
	for _, tab in ipairs(c.W.UI.state.tabs) do if tab.button:IsShown() then out[#out + 1] = tab end end
	return out
end
local function names(c)
	local out = {}
	for i, tab in ipairs(bar(c)) do out[i] = tab.name end
	return table.concat(out, " ")
end
local function word(tab)
	for _, r in ipairs({ tab.button:GetRegions() }) do if type(r.GetText) == "function" and (r:GetText() or "") ~= "" then return r end end
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 eats tab: the four tabs stand in one row, each word whole, dark and light (" .. loc .. ")", function()
		H.textMetrics = METRICS
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { locale = loc, languageOn = loc ~= "enUS" or nil, screenW = 1920, screenH = 1080, saved = { Wuber = { coach = true } } })
		T.settle(w)
		c.W.UI.Toggle(true)
		w:advance(3)
		for _, theme in ipairs({ "classic", "daylight" }) do
			c.W.Theme.SetTheme(theme)
			w:advance(1)
			eq(names(c), table.concat(NAMES, " "), theme)
			local last
			for _, tab in ipairs(bar(c)) do
				local b, text = H.rect(tab.button), word(tab)
				if tab.name == "Eats" then -- (the painted sign says it)
					local g = H.rect(tab.button.glyph)
					ok(tab.button.glyph:IsVisible() and not text:IsVisible(), theme .. ": Eats has its sign, and no word")
					ok(g.w <= b.w and g.h <= b.h and g.l >= b.l and g.b >= b.b, theme .. ": the sign is inside its tab")
				else
					ok(text and text:IsVisible(), theme .. ": " .. tab.name .. " has a word")
					ok(not text:IsTruncated(), theme .. ": and it is whole: " .. tostring(text:GetText()))
					ok(text:GetStringWidth() <= b.w, theme .. ": inside its tab")
				end
				if last then
					ok(math.abs(b.b - last.b) < 0.6 and math.abs(b.h - last.h) < 0.6, theme .. ": in one row")
					ok(b.l >= last.l + last.w - 0.6, theme .. ": beside the one before")
				end
				last = b
				c:clickOn(tab.button)
				w:advance(0.6)
				eq(c.W.UI.state.tab, tab.name, theme .. ": a press opens it")
			end
		end
		H.textMetrics = nil
		done(w)
	end)
end

test("v3 eats tab: a saved file of 2.9 with the Clickers tab open or its board switched off opens Ride, without an error", function()
	for _, saved in ipairs({ { tab = "Clickers", lastTab = "Clickers", clickersBoard = true }, { clickersBoard = false }, { clickersBoard = true, clickersToast = false, clicker = { n = 3, via = {} } },
		{ eatsCard = false } }) do
		saved.coach = true
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = saved } })
		T.settle(w)
		c.W.UI.Toggle(true)
		w:advance(3)
		eq(c.W.UI.state.tab, "Ride")
		eq(names(c), table.concat(NAMES, " "))
		c.W.UI.Show("clickers") -- (an old macro)
		w:advance(1)
		eq(c.W.UI.state.tab, "Ride", "the old name leads nowhere")
		eq(c.W.UI.GetTab("Clickers"), nil)
		c:clickOn(E.tab(c))
		w:advance(1)
		local page = c.W.Mod("UI.Eats.Card").page
		ok(page.frame:IsVisible() and page.frame.data.view ~= nil, "the Eats tab is never an empty page, whatever 2.9 had saved")
		done(w)
	end
end)

test("v3 eats tab: one press on Eats, and an order works from start to end: chosen, ordered, accepted, the row on Ride home, handed over", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR", saved = { Wuber = { coach = true } } })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(5)
	b.W.UI.Toggle(true)
	w:advance(3)
	eq(b.W.UI.state.tab, "Ride", "the window opens on Ride")
	eq(#b:findText("Order water", false, true) + #b:findText("Wuber Eats", false, true), 0, "nothing of Wuber Eats there")
	b:clickOn(E.tab(b))
	w:advance(1)
	b:clickText("Ana Smith")
	w:advance(1)
	local page = b.W.Mod("UI.Eats.Card").page
	b:clickOn(page.frame.shop.order)
	w:advance(1)
	local o = b.W.Eats.MyOrder()
	ok(o and o.state == "waiting", "ordered")
	m.W.Eats.AcceptOrder(o.id)
	w:advance(1)
	eq(b.W.Eats.MyOrder().state, "accepted")
	b:clickOn(b.W.UI.state.tabs[1].button)
	w:advance(1)
	local rows = b:findText("Ana Smith", false, true)
	ok(#rows > 0, "Ride home says how the order stands")
	b:clickOn(E.tab(b))
	w:advance(1)
	E.trade(w, m, b, { { 5350, 20 } })
	w:advance(3)
	local now = b.W.Eats.MyOrder()
	ok(not now or now.state ~= "accepted", "the trade ends it: " .. tostring(now and now.state))
	done(w)
end)

test("v3 eats tab: a summon has the way to itself: the portal is up, and the window leaves Eats for the ride; Accept is not covered", function()
	local R = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
	ok(type(R.put) == "function", "control")
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", saved = { Wuber = { coach = true } } })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(2)
	R.put(w, r, "accepted")
	r.W.UI.SelectTab("Eats")
	w:advance(1)
	eq(r.W.UI.state.tab, "Eats", "during a ride the player may look at Eats")
	ok(#r:findText("Not during a ride", false, true) > 0, "which says that it waits")
	ok(r.W.UI.state.tabs[1].button:IsVisible(), "and the way back is there")
	R.put(w, r, "portal")
	w:advance(1)
	eq(r.W.UI.state.tab, "Ride", "the portal is up: the ride")
	done(w)
end)

test("v3 eats tab: nothing of the tab is made at login or with the window's first picture, and the other tabs send nothing for it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	T.settle(w)
	local card = r.W.Mod("UI.Eats.Card")
	eq(card.page, nil, "at login")
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(card.page, nil, "nor with the first picture")
	for _, tab in ipairs({ "Trips", "Drive", "Ride" }) do
		r.W.UI.SelectTab(tab)
		w:advance(15)
	end
	eq(card.page, nil, "nor by the other tabs")
	eq(#T.msgs(w, "E", T.TESTCHAR), 0, "and no message of Wuber Eats goes from them")
	r.W.UI.SelectTab("Eats")
	w:advance(1)
	ok(card.page and card.page.frame:IsVisible(), "the press makes it")
	done(w)
end)

test("v3 eats tab: a driver without clickers: the setup says that two are needed and has one gold way on; Find clickers beside it is quiet, and no list of strangers shows", function()
	local w = T.newWorld()
	local d = w:addClient(MAGE, { spot = "Orgrimmar", class = "WARLOCK", saved = { Wuber = { coach = true } } })
	d.crewRule = true
	T.settle(w)
	d.W.UI.Toggle(true)
	d.W.UI.SelectTab("Drive")
	w:advance(3)
	local v = d.W.Mod("UI.Driver.Wizard").view
	ok(v and H.visible(v.main), "the setup shows")
	ok(#d:findText("You need 2 clickers", false, true) > 0, "it says what is missing: " .. table.concat(d:visibleTexts(), " / "))
	eq(v.main.label:GetText(), "Invite a friend")
	eq(v.main.style, "primary", "the gold one")
	eq(v.can.label:GetText(), "Find clickers", "(28 Dec) the other way")
	eq(v.can.style, "dark", "not gold")
	eq(#d:findText("Can click for you", false, true), 0, "no list")
	d:clickOn(v.main)
	w:advance(0.5)
	eq(d.chatBox, "/invite ", "a press starts the game's own invite")
	eq(#T.msgs(w, nil, MAGE, "CHANNEL") - #T.msgs(w, "Q", MAGE, "CHANNEL") - #T.msgs(w, "K", MAGE, "CHANNEL"), 0, "and tells nobody on the network")
	done(w)
end)

test("v3 eats tab: a Mage who never delivered reads over the button what it does; once they have signed up the line is gone", function()
	local LINE = "Deliver it with Wuber Eats: riders order from you, and you set your own fee."
	local w = T.newWorld()
	local m = T.rider(w, MAGE, { class = "MAGE" })
	T.settle(w)
	m.W.Eats.CanMake = function() return 7 end
	m.W.UI.Toggle(true)
	w:advance(3)
	m:clickOn(bar(m)[4].button)
	w:advance(1)
	local at, button = m:findText(LINE, false, true)[1], m:findText("Start delivering", false, true)[1]
	ok(at and button, "the line and the button are there")
	ok(H.rect(at).b >= H.rect(button).b + H.rect(button).h, "the line over the button")
	m:clickText("Start delivering")
	w:advance(1)
	eq(m.W.Eats.SignedUp(), true, "the press signed them up")
	eq(#m:findText(LINE, false, true), 0, "the line has done its work")
	done(w)
end)
