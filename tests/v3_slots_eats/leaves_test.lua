-- Version 3, slots-eats: what goes wrong around an order: a Mage or a buyer who leaves, /reload on either side, a fight, a ride booked meanwhile.
-- Nobody waits for ever, nobody is bound to an order the other side does not know, and a click never sends in a fight. Every click is the
-- player's own, on the words they read. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local ORDER = "Order \194\183"

local function until_(S, seconds, fn)
	for _ = 1, seconds do
		if fn() then return true end
		S.w:advance(1)
	end
	return fn()
end
local function live(c, id)
	local s = X.state(c, id)
	return s == "waiting" or s == "accepted"
end

test("v3 slots eats leaves: a Mage who is gone before answering: the order ends within the 45 seconds, and the next Mage, a dearer one, can be asked", function()
	local S = X.scene({ two = { fee = 9000 } })
	X.sheet(S, S.b, "Ana")
	X.press(S, S.b, ORDER)
	S.w:logout(S.m)
	S.m = nil
	ok(until_(S, 47, function() return not live(S.b) end), "it does not wait for ever: " .. tostring(X.state(S.b)))
	ok(S.b.W.Mod("UI.Eats.Card").page:IsOpen(), "a way on: " .. X.words(S.b))
	X.press(S, S.b, "Back")
	X.sheet(S, S.b, "Cal")
	X.press(S, S.b, ORDER)
	S.w:advance(1)
	eq(X.state(S.b), "waiting", "the other Mage is asked at once")
	eq(#S.m2.W.Eats.Offers(), 1, "and has the order")
	X.done(S)
end)

test("v3 slots eats leaves: a Mage who goes after the yes: the buyer reads it, and is free", function()
	local S = X.scene()
	X.accepted(S)
	S.w:logout(S.m)
	S.m = nil
	ok(until_(S, 240, function() return not live(S.b) or X.says(S.b, "position stopped arriving") or X.says(S.b, "Last seen") end), "said in time: " .. X.words(S.b))
	if live(S.b) then X.press(S, S.b, "Cancel") end
	ok(not live(S.b), "the buyer is free: " .. tostring(X.state(S.b)))
	X.done(S)
end)

test("v3 slots eats leaves: a buyer who goes: the Mage is not left standing with an order nobody takes", function()
	local S = X.scene()
	X.accepted(S)
	S.w:logout(S.b)
	S.b = nil
	ok(until_(S, 240, function() return not live(S.m, S.id) or X.button(S.m, "Can't reach them") ~= nil end), "a way on: " .. X.words(S.m))
	if live(S.m, S.id) then
		X.press(S, S.m, "Can't reach them")
		X.press(S, S.m, "Cancel")
	end
	ok(not live(S.m, S.id), "the Mage is free")
	eq(S.m.W.Eats.Delivering(), true, "and still delivering")
	X.done(S)
end)

test("v3 slots eats leaves: /reload of the buyer while the order waits: a yes to it binds nobody, and the buyer can order again", function()
	local S = X.scene()
	local o = X.order(S)
	X.reload(S, "b")
	eq(X.state(S.b), nil, "control: the order did not come through the /reload")
	if live(S.m, o.id) then X.press(S, S.m, "Accept") end
	S.w:advance(3)
	ok(not live(S.m, o.id), "the Mage hears that the buyer knows nothing of it: " .. tostring(X.state(S.m, o.id)))
	ok(not X.says(S.m, "The buyer is waiting for you"), "and is not sent on the way: " .. X.words(S.m))
	ok(until_(S, 70, function() return #S.b.W.Eats.Couriers() > 0 end), "the Mage is heard again")
	X.sheet(S)
	X.press(S, S.b, ORDER)
	S.w:advance(1)
	eq(X.state(S.b), "waiting", "a new order goes")
	eq(#S.m.W.Eats.Offers(), 1, "and there is one, not two")
	X.done(S)
end)

for _, side in ipairs({ "b", "m" }) do
	local who, other = side == "b" and "the buyer" or "the Mage", side == "b" and "m" or "b"
	test("v3 slots eats leaves: /reload of " .. who .. " on the way: the other side is told within a minute, and no click does anything for the order that is gone", function()
		local S = X.scene()
		X.accepted(S)
		X.reload(S, side)
		eq(#S[side].W.Eats.Offers(), 0, "control: it did not come through the /reload")
		ok(not X.button(S[side], "I got it") and not X.button(S[side], "Target ") and not X.button(S[side], "Can't reach them"), "no button of it: " .. X.words(S[side]))
		ok(until_(S, 60, function() return not live(S[other], S.id) end), "the other side's ends too: " .. tostring(X.state(S[other], S.id)))
		ok(not X.button(S[other], "I got it") and not X.button(S[other], "Target "), "with its buttons: " .. X.words(S[other]))
		X.done(S)
	end)
end

-- every button on the card pressed once, where it is drawn, with the fight begun after the page was
local function pressAll(S, c)
	local n = 0
	for _, b in ipairs(X.buttons(c, "")) do
		if H.visible(b.f) and (c:onScreen(b.f) or c:scrollIntoView(b.f)) then
			local r = H.rect(b.f)
			c:clickAt(r.l + r.w / 2, r.b + r.h / 2)
			S.w:advance(0.2)
			n = n + 1
		end
	end
	return n
end
local function wire(S) return #T.msgs(S.w, "O", X.MAGE) + #T.msgs(S.w, "O", X.BUYER) end

test("v3 slots eats leaves: in a fight no button of the order screen sends anything; it says After combat, and Order works when the fight is over", function()
	local S = X.scene()
	X.sheet(S)
	local before = wire(S)
	S.w:enterCombat(S.b)
	S.w:advance(0.3)
	X.press(S, S.b, ORDER)
	ok(X.says(S.b, "After combat"), "it says when: " .. X.words(S.b))
	ok(pressAll(S, S.b) >= 5, "control: the page had buttons")
	eq(wire(S), before, "nothing went out")
	eq(X.state(S.b), nil, "no order")
	S.w:leaveCombat(S.b)
	S.w:advance(1)
	ok(not X.says(S.b, "After combat"), "the words go with the fight")
	if not X.button(S.b, ORDER) then X.sheet(S) end
	X.press(S, S.b, ORDER)
	S.w:advance(1)
	eq(X.state(S.b), "waiting", "now it goes")
	X.done(S)
end)

test("v3 slots eats leaves: in a fight no answer, no end and no I got it goes out, on either side", function()
	local S = X.scene()
	X.order(S)
	S.w:enterCombat(S.m)
	S.w:advance(0.3)
	X.press(S, S.m, "Accept")
	ok(X.says(S.m, "After combat"), "the Mage reads when: " .. X.words(S.m))
	pressAll(S, S.m)
	eq(X.state(S.m, S.id), "waiting", "no answer in a fight")
	S.w:leaveCombat(S.m)
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "the fight over: answered in time")
	S.w:enterCombat(S.b)
	S.w:enterCombat(S.m)
	S.w:advance(0.3)
	pressAll(S, S.b)
	pressAll(S, S.m)
	eq(X.state(S.b), "accepted", "nothing of the buyer's ended it")
	eq(X.state(S.m, S.id), "accepted", "nothing of the Mage's did")
	eq(#X.sent(S, S.b, "x") + #X.sent(S, S.m, "x") + #X.sent(S, S.b, "g"), 0, "nothing said")
	X.done(S)
end)

test("v3 slots eats leaves: no answer for 45 seconds: both sides read it, and a late Accept answers nobody", function()
	local S = X.scene()
	local o = X.order(S)
	S.w:advance(30)
	ok(X.button(S.m, "Accept"), "control: there to answer")
	S.w:advance(20)
	eq(X.state(S.b, o.id), "noanswer", "the buyer's ended")
	ok(X.says(S.b, "No answer from this Mage"), X.words(S.b))
	ok(not X.button(S.m, "Accept"), "no Accept is left for it: " .. X.words(S.m))
	eq(#X.sent(S, S.m, "a"), 0, "no yes went out")
	X.done(S)
end)
