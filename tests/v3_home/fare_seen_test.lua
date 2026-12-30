-- "Ride again" on Ride home and the "Next best" row of the Sorry page say a driver's fare and open that driver's page, whose Request
-- button lies on the same spot. A fare that changed since it was drawn, or that nobody can have read yet, is said there first, and no
-- quick second click asks at it. (As the driver list does: UI.Rider.Cards, Acts.open.)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, dofile(T.dir .. "/lib/attacks.lua")(T))
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local HIGH = 80000

local function middle(f)
	local b = H.rect(f)
	return b.l + b.w / 2, b.b + b.h / 2
end
-- Ride home with a usual driver to Ratchet, so that the gold button is "Ride again"
local function home(opts, before)
	local S = C.scene(opts or {})
	local W = S.r.W
	W.SetAdvanced(true)
	W.db.suggestions, W.db.eatsOff = false, true
	W.Usual = function() return { dest = "Ratchet", driverKey = S.akey, count = 5 } end
	if before then before(W, S) end
	W.UI.Toggle(true)
	S.w:advance(2)
	W.UI.Show("home")
	W.UI.HomeView("list")
	W.UI.Refresh(true)
	W.UI.RefreshNow()
	S.w:advance(2.5)
	return S, W, W.UI.state.screens.home
end
local function asks(S) return C.sent(S).asks end
local function start(S)
	C.mark(S)
	S.toasts = {}
end

for _, gap in ipairs({ 0.1, 0.3 }) do
	test("v3 home fare: it rose between the drawing and the click on Ride again: no ask from a second click after " .. gap .. " s", function()
		local S, W, s = home()
		ok(H.visible(s.main) and s.main.label:GetText():find("Ride again", 1, true), "control: the gold button is Ride again")
		local x, y = middle(s.main)
		W.drivers[S.akey].price = HIGH
		start(S)
		S.r:clickAt(x, y)
		S.w:advance(gap)
		eq(W.UI.state.screen, "confirm", "the driver's page opens")
		ok(table.concat(S.toasts, "\n"):find("Their price has just changed.", 1, true), "and says why to read it: " .. table.concat(S.toasts, " / "))
		S.r:clickAt(x, y)
		S.r:clickAt(middle(SCREENS.confirm.button(S)))
		S.w:advance(0.3)
		eq(#asks(S), 0, "nobody is asked at a fare that was not read")
		S.w:advance(1.5)
		S.r:clickOn(SCREENS.confirm.button(S))
		S.w:advance(0.3)
		local a = asks(S)
		ok(#a == 1 and a[1].price == HIGH, "control: read, and then asked at that fare")
		T.clean(S.w)
	end)
end

test("v3 home fare: it changed on the button 0.1 s before a double click: nobody is asked", function()
	local S, W, s = home()
	local x, y = middle(s.main)
	W.drivers[S.akey].price = HIGH
	W.Fire("DRIVERS")
	W.UI.Refresh(true)
	W.UI.RefreshNow()
	S.w:advance(0.1)
	start(S)
	S.r:clickAt(x, y)
	S.w:advance(0.1)
	S.r:clickAt(x, y)
	S.w:advance(0.3)
	eq(#asks(S), 0)
	T.clean(S.w)
end)

test("v3 home fare: unchanged: a double click on Ride again is no request, a click on the page that has been read is", function()
	local S, W, s = home()
	local x, y = middle(s.main)
	start(S)
	S.r:clickAt(x, y)
	S.w:advance(0.12)
	S.r:clickAt(x, y)
	S.w:advance(0.3)
	eq(#asks(S), 0, "a double click")
	eq(W.UI.state.screen, "confirm")
	eq(table.concat(S.toasts, " / "), "One moment - click again", "the second click is answered; no word of a fare that has not changed")
	S.w:advance(1)
	S.r:clickOn(SCREENS.confirm.button(S))
	S.w:advance(0.3)
	eq(#asks(S), 1, "a click after reading")
	T.clean(S.w)
end)

test("v3 home fare: a guild ride on the house: the gold button names no fare", function()
	local S, W, s = home(nil, function(W) W.GuildRideWith = function() return true end end)
	ok(s.main.label:GetText():find("On the house", 1, true), s.main.label:GetText())
	T.clean(S.w)
end)

test("v3 home fare: Next best on the Sorry page: its fare rose since the row was drawn: said, and nobody is asked", function()
	local S, W = home({ second = { price = 12000, spot = "Ratchet" } })
	W.Usual = function() return nil end
	W.UI.Show("confirm", S.akey)
	S.w:advance(2)
	S.r:clickOn(SCREENS.confirm.button(S))
	S.w:advance(1)
	S.a.W.SetLocalDriver(function() return nil end)
	ok(W.ride, "control: a ride is asked for")
	C.declineNow(S, T.ANITA)
	S.w:advance(2)
	local alt = W.UI.state.screens.sorry.alt
	ok(alt:IsVisible() and alt.price:GetText():find("1g 20s", 1, true), "control: the row says the old fare")
	W.drivers[S.bkey].price = HIGH
	start(S)
	S.r:clickOn(alt)
	S.w:advance(0.1)
	eq(W.UI.state.screen, "confirm")
	ok(table.concat(S.toasts, "\n"):find("Their price has just changed.", 1, true), "said: " .. table.concat(S.toasts, " / "))
	S.r:clickAt(middle(SCREENS.confirm.button(S)))
	S.w:advance(0.3)
	eq(#asks(S), 0)
	T.clean(S.w)
end)

-- (v297/search_place_only_test holds the rule; here the page a rider sees then, and that its offer is for the place typed. 3.0.0: where a
-- price can be offered no bell stands beside it, for asking turns the place's alert on too; where none can be, the page's button is the bell)
test("v3 home: a place typed that nobody goes to: the empty page with its bounty, which is the bell too, also when a driver is named after it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.drivers = { ["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 10000, state = "open", team = 3,
		service = "Ratchet Taxi", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" } }
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show("home")
	w:advance(1)
	local s = r.W.UI.state.screens.home
	local function typed(text)
		s.search.edit:SetText(text)
		s.search.edit:GetScript("OnEnterPressed")(s.search.edit)
		w:advance(1)
	end
	typed("Ratchet")
	local BELL = "Tell me when a driver opens"
	local BOUNTY, ASK = "Nobody goes there yet. Drivers see what you'd like to pay.", "Ask for a summon \194\183 1g"
	ok(#r:findText(BOUNTY, false, true) == 1, "the empty page has its bounty: " .. T.list(r:visibleTexts()):sub(1, 400))
	eq(#r:findText(BELL, false, true), 0, "and one button, not two")
	eq(#r:findText("Ratchet Taxi", false, true), 0, "the driver to Undercity is not listed")
	typed("Ratchet Taxi")
	ok(#r:findText("Ratchet Taxi", false, true) > 0, "their own name still finds them")
	eq(#r:findText(BOUNTY, false, true), 0, "and the empty page is gone")
	typed("Ratchet")
	ok(#r:findText(BOUNTY, false, true) == 1, "the place again: the empty page is back")
	ok(not r.W.IsWatched("Ratchet") and not r.W.UI.BountyMine(), "control: no bell and no ask yet")
	r:clickText(ASK)
	w:advance(1)
	eq(r.W.UI.BountyMine() and r.W.UI.BountyMine().place, "Ratchet", "the ask is for Ratchet")
	ok(r.W.IsWatched("Ratchet"), "and so is the bell that comes with it")
	-- the town the rider stands in: no price to offer, so the bell itself is there
	typed("Orgrimmar")
	eq(#r:findText(BOUNTY, false, true), 0, "control: no price is offered for the town they stand in")
	ok(#r:findText(BELL, false, true) == 1, "the empty page has its bell: " .. T.list(r:visibleTexts()):sub(1, 400))
	ok(not r.W.IsWatched("Orgrimmar"), "control: no bell yet")
	r:clickText(BELL)
	w:advance(1)
	ok(r.W.IsWatched("Orgrimmar"), "the bell is for the place typed")
	T.clean(w)
end)
