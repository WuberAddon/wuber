-- Version 3, slots-eats: the list of the Mages follows by itself. A Mage who logged out, stopped or answers nobody goes from it soon and is not
-- offered again as if nothing had happened; Back from a Mage's page is the list; the way to another Mage is one plain button.
-- Every click is the player's own, on the words they read. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local ORDER, NEXT = "Order \194\183", "Try the next Mage"
local ANA, CAL = "Ana", "Cal"

local function secs(S, most, fn)
	for s = 0, most do
		if fn() then return s end
		S.w:advance(1)
	end
end
local function lists(S, name) return X.button(S.b, name) ~= nil end
local function age(S, name)
	for _, c in ipairs(S.b.W.Eats.Couriers()) do if c.name:find(name, 1, true) then return c.age end end
	return math.huge
end
-- her beacon was heard a moment ago: the longest that a row can be good for
local function justHeard(S, name) ok(secs(S, 70, function() return age(S, name) < 1.5 end), "control: heard " .. name) end
local AWAY = {
	["logged out"] = { go = function(S) S.w:logout(S.m) S.m = nil end, press = 10, open = 90 },
	["answers nobody"] = { go = function(S) S.w:reload(S.m).W.Char().eatsOn = nil S.m = nil end, press = 26, open = 110 }, -- (a /reload after which Delivering cannot go on: it is off, and no message says so)
	["stopped"] = { go = function(S) S.m.W.Eats.SetDelivering(false) end, press = 1, open = 2 },
}

for how, a in pairs(AWAY) do
	test("v3 slots eats follow: a Mage who " .. how .. " goes from the open list by itself", function()
		local S = X.scene({ two = { fee = 3000 } })
		ok(lists(S, ANA) and lists(S, CAL), "control: both names: " .. X.words(S.b))
		justHeard(S, ANA)
		a.go(S)
		local t = secs(S, 200, function() return not lists(S, ANA) end)
		ok(t and t <= a.open, "gone after " .. tostring(t) .. " s, at most " .. a.open)
		for _ = 1, 70 do
			S.w:advance(1)
			ok(not lists(S, ANA) and lists(S, CAL), "and stays gone; the other one stays: " .. X.words(S.b))
		end
		X.done(S)
	end)
	test("v3 slots eats follow: a Mage who " .. how .. " before the list was opened goes soon after", function()
		local S = X.scene({ two = { fee = 3000 } })
		S.b.W.UI.Show("home")
		S.w:advance(65) -- (whoever asked last when the window opened is a minute ago)
		justHeard(S, ANA)
		a.go(S)
		S.w:advance(16)
		S.b.W.UI.Show("Eats")
		local t = secs(S, 200, function() return not lists(S, ANA) and not (X.button(S.b, ORDER) and X.says(S.b, ANA)) end)
		ok(t and t <= a.press, "gone after " .. tostring(t) .. " s, at most " .. a.press)
		X.done(S)
	end)
	test("v3 slots eats follow: the page of the only Mage, who " .. how .. ": the list comes, and says that there is nobody", function()
		local S = X.scene()
		X.press(S, S.b, ANA)
		ok(X.button(S.b, ORDER), "control: the Mage's page")
		justHeard(S, ANA)
		a.go(S)
		local t = secs(S, 200, function() return not X.button(S.b, ORDER) end)
		ok(t and t <= a.open, "gone after " .. tostring(t) .. " s, at most " .. a.open)
		ok(X.says(S.b, "That Mage isn't delivering any more"), "it says why: " .. X.words(S.b))
		if H.visible(S.b.W.Mod("UI.Eats.Card").page.back) then X.press(S, S.b, "Back") end
		ok(not lists(S, ANA) and not X.button(S.b, ORDER), "and offers nobody: " .. X.words(S.b))
		X.done(S)
	end)
end

test("v3 slots eats follow: a Mage who comes while the list is open is on it, last, and is there a quarter of an hour later", function()
	local S = X.scene({ two = { fee = 3000 } })
	S.m.W.Eats.SetDelivering(false)
	S.w:advance(2)
	ok(lists(S, CAL) and not lists(S, ANA), "control: one name")
	S.m.W.Eats.SetDelivering(true)
	ok(secs(S, 5, function() return lists(S, ANA) end), "there by itself")
	ok(H.rect((X.button(S.b, ANA))).b < H.rect((X.button(S.b, CAL))).b, "under the one who was there")
	for _ = 1, 900 do
		S.w:advance(1)
		ok(lists(S, ANA) and lists(S, CAL), "nobody who delivers ever goes: " .. X.words(S.b))
	end
	X.done(S)
end)

test("v3 slots eats follow: a Mage who does not answer an order is not offered again", function()
	local S = X.scene()
	X.order(S)
	local t = secs(S, 60, function() return X.state(S.b) == "noanswer" end)
	ok(t and t <= 45, "the order ends by itself: " .. tostring(t))
	eq(#S.b.W.Eats.Couriers(), 0, "and the Mage is off the list")
	eq((S.b.W.Eats.PlaceOrder(S.b.W.Key(X.MAGE), { { item = "w", stacks = 1 } })), nil, "no order goes there")
	X.press(S, S.b, "Back")
	for _ = 1, 130 do -- (the beacons go on: she is at the game, and not at the keyboard)
		S.w:advance(1)
		ok(not lists(S, ANA), "the list does not lead there again")
	end
	eq(#S.m.W.Eats.Offers(), 0, "control: nothing waits")
	-- she stops and starts by her own hand: she is there
	S.m.W.Eats.SetDelivering(false)
	S.w:advance(2)
	S.m.W.Eats.SetDelivering(true)
	ok(secs(S, 5, function() return lists(S, ANA) end), "back at once")
	X.done(S)
end)

test("v3 slots eats follow: a Mage who did not answer is tried again after five minutes, or once she answers late", function()
	for _, late in ipairs({ false, true }) do
		local S = X.scene()
		local said = X.order(S)
		S.w:advance(46)
		eq(X.state(S.b), "noanswer", "control")
		if late then S.m.W.Eats.Send(T.BEA, "a", { id = said.id, scroll = 0 }) end
		local t = secs(S, 400, function() return #S.b.W.Eats.Couriers() > 0 end)
		ok(t and (late and t <= 62 or not late and t >= 240 and t <= 362), "listed again after " .. tostring(t) .. " s")
		X.done(S)
	end
end)

test("v3 slots eats follow: no answer: one gold button leads to the next Mage, with the same goods; a double click on it orders nothing", function()
	for _, twice in ipairs({ false, true }) do
		local S = X.scene({ two = { fee = 3000 } })
		X.sheet(S, S.b, ANA)
		X.press(S, S.b, "+", 1)
		X.press(S, S.b, "+", 2)
		X.press(S, S.b, ORDER)
		local rows = S.b.W.Eats.MyOrder().rows
		S.w:advance(47)
		eq(X.state(S.b), "noanswer", "control")
		ok(X.button(S.b, NEXT) and not X.button(S.b, "Change Mage"), "one way on: " .. X.words(S.b))
		if twice then X.twice(S, S.b, NEXT) else X.press(S, S.b, NEXT) end
		ok(X.button(S.b, ORDER) and X.says(S.b, CAL) and not X.says(S.b, ANA), "the next Mage's page: " .. X.words(S.b))
		eq(#X.sent(S, S.b, "o"), 1, "nothing is ordered by that")
		X.press(S, S.b, ORDER)
		local o = S.b.W.Eats.MyOrder()
		eq(o.mage, S.b.W.Key(X.MAGE2), "Order orders from the next one")
		for i, r in ipairs(rows) do
			eq(o.rows[i].item, r.item) eq(o.rows[i].stacks, r.stacks, "the same goods")
		end
		eq(#o.rows, #rows)
		X.done(S)
	end
end)

test("v3 slots eats follow: the Mage logged out, the other one is dearer: the order ends at once, and the same button is there", function()
	local S = X.scene({ two = { fee = 9000 } })
	X.sheet(S, S.b, ANA)
	S.w:logout(S.m)
	S.m = nil
	X.press(S, S.b, ORDER)
	ok(secs(S, 3, function() return X.state(S.b) == "gone" end), "ended: " .. tostring(X.state(S.b)))
	X.press(S, S.b, NEXT)
	ok(X.button(S.b, ORDER) and X.says(S.b, CAL), "the next Mage's page: " .. X.words(S.b))
	X.press(S, S.b, "Back")
	ok(lists(S, CAL) and not lists(S, ANA), "the list has the one who is there")
	X.done(S)
end)

test("v3 slots eats follow: Back from a Mage's page is the list of Mages, with one and with two; the list is the tab's first page and has no Back", function()
	for _, two in ipairs({ false, true }) do
		local S = X.scene({ two = two and { fee = 3000 } or nil })
		X.press(S, S.b, ANA)
		X.press(S, S.b, "+", 2)
		X.press(S, S.b, "Back")
		ok(not X.button(S.b, ORDER) and lists(S, ANA), "the list: " .. X.words(S.b))
		eq(lists(S, CAL), two)
		X.press(S, S.b, ANA)
		ok(X.button(S.b, ORDER), "and in again")
		X.press(S, S.b, "Back")
		ok(lists(S, ANA) and not H.visible(S.b.W.Mod("UI.Eats.Card").page.back), "the list, and no way back from it: " .. X.words(S.b))
		-- the tab pressed again from a Mage's page: the list
		X.press(S, S.b, ANA)
		S.b:clickOn(X.E.tab(S.b))
		S.w:advance(1)
		ok(lists(S, ANA) and not X.button(S.b, ORDER), "the lit tab leads to it too")
		X.done(S)
	end
end)

test("v3 slots eats follow: Change Mage is a plain button on the Mage's page, and Order never moves for it", function()
	local S = X.scene({ two = { fee = 3000 } })
	S.m2.W.Eats.SetDelivering(false)
	S.w:advance(2)
	X.press(S, S.b, ANA)
	ok(X.button(S.b, ORDER) and not X.button(S.b, "Change Mage"), "one Mage: nobody to change to")
	local order = X.button(S.b, ORDER)
	local at = H.rect(order)
	S.m2.W.Eats.SetDelivering(true)
	S.w:advance(3)
	local change = X.button(S.b, "Change Mage")
	ok(change and S.b:onScreen(change), "two: there, without More and without scrolling: " .. X.words(S.b))
	eq(H.rect(order).b, at.b, "Order stands where it stood")
	ok(H.rect(change).b >= at.b + at.h, "over it")
	S.m2.W.Eats.SetDelivering(false)
	S.w:advance(3)
	eq(H.rect(order).b, at.b, "and stands there when the other one goes")
	S.m2.W.Eats.SetDelivering(true)
	S.w:advance(3)
	X.press(S, S.b, "Change Mage")
	ok(lists(S, ANA) and lists(S, CAL), "the list: " .. X.words(S.b))
	X.press(S, S.b, CAL)
	ok(X.button(S.b, ORDER) and X.says(S.b, CAL), "and the other one's page")
	X.done(S)
end)

test("v3 slots eats follow: a Mage who logged out keeps the place under the mouse, and a click there orders from nobody", function()
	local S = X.scene({ two = { fee = 3000 } })
	local first = X.buttons(S.b, "")
	local top = H.rect((X.button(S.b, ANA))).b > H.rect((X.button(S.b, CAL))).b and ANA or CAL
	local low = top == ANA and CAL or ANA
	ok(#first > 0)
	justHeard(S, top)
	local row = X.button(S.b, low)
	S.b:hoverOn(row)
	local at = H.rect(row).b
	S.w:logout(top == ANA and S.m or S.m2)
	ok(secs(S, 200, function() return #S.b.W.Eats.Couriers() == 1 end), "control: known to be gone")
	S.w:advance(1)
	eq(H.rect((X.button(S.b, low))).b, at, "the name under the mouse did not move")
	S.b:clickOn((X.button(S.b, top)))
	S.w:advance(0.3)
	ok(not X.button(S.b, ORDER), "the pale name opens nothing: " .. X.words(S.b))
	eq(#X.sent(S, S.b, "o"), 0)
	S.b:moveMouse(1, 1)
	S.w:advance(0.5)
	ok(not lists(S, top) and lists(S, low), "the mouse is gone: so is that name")
	X.done(S)
end)

test("v3 slots eats follow: a double click on the way to a Mage's page orders nothing", function()
	local S = X.scene()
	for _, gap in ipairs({ 0.1, 0.2, 0.3 }) do
		X.twice(S, S.b, ANA, 1, gap)
		eq(#X.sent(S, S.b, "o"), 0, "from the list, " .. gap .. " s")
		X.press(S, S.b, "Back")
	end
	X.done(S)
end)
