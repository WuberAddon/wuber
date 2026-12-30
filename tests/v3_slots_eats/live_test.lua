-- Version 3, slots-eats: an order that goes on beside a ride, and "I got it", which comes when the Mage is there. During a ride the order is one
-- small line on the ride's own page: it says how the order stands and opens it. It never lies on a button of the ride and moves none.
-- Every click is the player's own. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local R = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)

-- the page Ride's part that shows now, and in it: the frame whose own words begin with these
local function find(c, words)
	local found
	local function walk(f)
		if found or not H.visible(f) then return end
		for _, r in ipairs({ f:GetRegions() }) do
			if type(r.GetText) == "function" and H.visible(r) and X.E.text(r):sub(1, #words) == words then found = f return end
		end
		for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
	end
	for _, t in ipairs(c.W.UI.state.tabs) do if t.name == "Ride" then walk(t.body) end end
	return found
end


local function same(a, b, why)
	for _, k in ipairs({ "l", "b", "w", "h" }) do ok(math.abs(a[k] - b[k]) < 0.6, ("%s: %s was %s, is %s"):format(why, k, a[k], b[k])) end
end

-- a ride of the player's own while an order is on: the line on its page
local function beside(S, c, ride, button, words)
	R.put(S.w, c, ride)
	S.w:advance(1)
	local main = find(c, button)
	ok(main, "control: the page of the ride, with " .. button)
	local line = find(c, words)
	ok(line, "the order's line is on the page: " .. words)
	local a, b = H.rect(main), H.rect(line)
	ok(a.b >= b.b + b.h - 0.5 or b.b >= a.b + a.h - 0.5, "and lies on no button")
	return main, line
end

test("v3 slots eats live: a buyer who rides: the order is one line on the ride's page, which opens it; the ride's buttons stay where they are", function()
	local S = X.scene()
	X.accepted(S)
	local main = beside(S, S.b, "portal", "Accept summon", "Ana")
	local at = H.rect(main)
	S.b:clickOn(find(S.b, "Ana"))
	S.w:advance(1)
	ok(X.button(S.b, "Cancel") and X.says(S.b, "Type 50s"), "the line opened the order: " .. X.words(S.b))
	X.press(S, S.b, "Cancel")
	S.w:advance(1)
	eq(X.state(S.b), "cancelled", "Cancel works there")
	ok(S.b.W.ride, "the ride goes on")
	ok(not X.button(S.b, "Order again"), "and nothing is ordered during it")
	X.ride(S, S.b)
	main = find(S.b, "Accept summon")
	ok(main, "the Ride tab: the ride")
	ok(not find(S.b, "Ana"), "the line went with the order")
	same(at, H.rect(main), "the ride's button has not moved")
	T.clean(S.w)
end)

test("v3 slots eats live: a booking made meanwhile leaves the order in reach, on its page and on Ride home; nothing ends it and nothing is offered anew", function()
	-- (takes the place of "a ride or a booking puts the card away": until 3.0.0 the buyer had no Cancel while a booking ran)
	local S = X.scene()
	R.put(S.w, S.b, "booking")
	S.w:advance(1)
	ok(find(S.b, "Cancel request"), "control: the page of the booking")
	ok(not find(S.b, "Wuber Eats") and not find(S.b, "Waiting for Ana"), "no order: no line")
	S.b.W.ride = nil
	S.b.W.Booking.State = function() return nil end
	S.b.W.Fire("RIDE")
	X.open(S, S.b)
	X.order(S)
	beside(S, S.b, "booking", "Cancel request", "Waiting for Ana")
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "the yes arrives all the same")
	ok(find(S.b, "Ana"), "and the line says so")
	-- a look at Ride home meanwhile: the row of the order, and no new one
	S.b.W.UI.Show("home")
	S.w:advance(1)
	ok(X.says(S.b, "Ana") and not X.button(S.b, "Order water"), "Ride home has the row: " .. X.words(S.b))
	X.row(S, S.b)
	ok(X.says(S.b, "Type 50s"), "the row opens the order: " .. X.words(S.b))
	eq(#X.sent(S, S.b, "x"), 0, "nothing was called off")
	X.press(S, S.b, "Cancel")
	S.w:advance(1)
	eq(X.state(S.b), "cancelled", "and it can be, during the booking")
	ok(not X.button(S.b, "Order again") and not X.button(S.b, "Order \194\183"), "no new order while it runs")
	T.clean(S.w)
end)

test("v3 slots eats live: a Mage who rides reads who waits, answers on the order's page, and goes back to the ride", function()
	local S = X.scene()
	X.order(S)
	beside(S, S.m, "ingroup", "Cancel ride", "Bea Jones")
	S.m:clickOn(find(S.m, "Bea Jones"))
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "answered during the ride")
	X.ride(S, S.m)
	ok(find(S.m, "Cancel ride"), "and the Ride tab has the ride")
	T.clean(S.w)
end)

local function far()
	local S = X.scene({ mage = { spot = "Undercity" } })
	S.m.player.inInstance = false
	X.accepted(S)
	return S
end

test("v3 slots eats live: I got it is not there before the Mage is; it comes without moving anything, and stays", function()
	local S = far()
	ok(not X.button(S.b, "I got it"), "the Mage is far away: " .. X.words(S.b))
	local cancel = H.rect((X.button(S.b, "Cancel")))
	S.w:placePlayer(S.m.player, "Orgrimmar")
	local came
	for _ = 1, 400 do
		S.w:advance(0.1)
		came = X.button(S.b, "I got it")
		if came then break end
	end
	ok(came, "the Mage is here: " .. X.words(S.b))
	same(cancel, H.rect((X.button(S.b, "Cancel"))), "Cancel stands where it stood")
	-- a click that was on its way to something else
	S.b:clickOn(came)
	S.w:advance(0.1)
	eq(#X.sent(S, S.b, "g"), 0, "in its first half second it takes no click")
	eq(X.state(S.b), "accepted", "nothing ended")
	S.w:advance(0.6)
	S.w:placePlayer(S.m.player, "Undercity")
	S.w:advance(40)
	ok(X.button(S.b, "I got it"), "once seen near it stays: " .. X.words(S.b))
	X.press(S, S.b, "I got it")
	S.w:advance(1)
	eq(X.state(S.b), "delivered", "and then it counts")
	X.done(S)
end)

-- (3.0.0: it was there two minutes after the yes wherever the Mage was, the one gold button of the page, and one press ended an order that was on its way)
test("v3 slots eats live: two minutes after the yes I got it is there when no word comes of where the Mage is, and not while she is far away", function()
	local S = far()
	S.w:advance(110)
	eq(X.state(S.b), "accepted", "control: still on the way")
	ok(not X.button(S.b, "I got it"), "not before: " .. X.words(S.b))
	S.w:advance(14)
	ok(not X.button(S.b, "I got it"), "known to be in Undercity: " .. X.words(S.b))
	S.m.W.MyPosition = function() return nil end -- (her game stops saying where she is)
	S.w:advance(S.b.W.Eats.EATS.PIN_HIDE + 35)
	eq(X.state(S.b), "accepted", "control: still on the way")
	ok(X.button(S.b, "I got it"), "after two minutes: " .. X.words(S.b))
	X.done(S)
end)

test("v3 slots eats live: why nothing was ordered is said over Order, in view without scrolling, in the narrow window", function()
	local S = X.scene()
	X.sheet(S)
	S.w:enterCombat(S.b)
	S.w:advance(0.3)
	X.press(S, S.b, "Order \194\183")
	local page = S.b.W.Mod("UI.Eats.Card").page.frame
	local note, order = page.shop.note, page.shop.order
	eq(X.E.text(note), "After combat")
	ok(S.b:onScreen(order), "Order is in view")
	local a, b, all = H.rect(note), H.rect(order), H.rect(page)
	ok(a.b >= b.b + b.h - 0.5 and a.b - (b.b + b.h) < 20, "the reason stands right over it")
	ok(a.b >= all.b and a.b + a.h <= all.b + all.h, "on the page")
	X.done(S)
end)
