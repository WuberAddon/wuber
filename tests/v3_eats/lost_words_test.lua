-- Version 3, the part "eats": an order whose message got lost, came twice or found nobody, and a trade the game refused. Neither side is left
-- with an order the other one ended, and nothing counts as delivered that never changed hands. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)

-- the next n order messages of these kinds ("a" a yes, "x" an end, "m" where the Mage is) from c are taken by the game and reach nobody
local function lose(S, c, kinds, n)
	local send, gone = S.w.sendAddon, { n = 0 }
	S.w.sendAddon = function(w, client, prefix, text, chatType, target)
		local kind = tostring(text):match("^O~%d+~(%a)~")
		if client == c and kind and kinds:find(kind, 1, true) and gone.n < n then
			gone.n = gone.n + 1
			return 0
		end
		return send(w, client, prefix, text, chatType, target)
	end
	return gone
end
local function secs(S, most, fn)
	for s = 0, most do
		if fn() then return s end
		S.w:advance(1)
	end
end

local FULL = "Trade failed, target doesn't have enough space."
for _, how in ipairs({ "before the window closes", "after it" }) do
	test("v3 eats lost words: the game refuses the trade " .. how .. " and the Mage drinks: nothing was delivered", function()
		local S = X.scene()
		X.accepted(S)
		S.m.env.ERR_TRADE_TARGET_BAG_FULL = FULL
		X.trade(S)
		S.w:tradeAccept(S.m)
		S.w:advance(0.2)
		local function no() S.m:fire("UI_ERROR_MESSAGE", 0, FULL) end
		if how ~= "after it" then no() end
		S.m.player.trade, S.b.player.trade = nil, nil -- (closed without the game's word that somebody cancelled)
		S.m:fire("TRADE_CLOSED") S.b:fire("TRADE_CLOSED")
		if how == "after it" then no() end
		S.w:advance(0.3)
		S.m:setBag(X.WATER, 59)
		S.w:advance(7)
		eq(X.state(S.m, S.id), "accepted", "the Mage still owes it")
		eq(S.m.W.Eats.Tally().delivered, 0, "and it counts for nothing")
		eq(X.state(S.b), "accepted")
		X.done(S)
	end)
end

test("v3 eats lost words: a refused trade that stays open and goes through at the second try is delivered, also when the game's last line cannot be read", function()
	local S = X.scene({ world = {} })
	X.accepted(S)
	S.m.env.ERR_TRADE_TARGET_BAG_FULL = FULL
	S.m.env.ERR_TRADE_COMPLETE, S.b.env.ERR_TRADE_COMPLETE = "(another text)", "(another text)"
	X.trade(S)
	S.m:fire("TRADE_ACCEPT_UPDATE", 1, 0)
	S.m:fire("UI_ERROR_MESSAGE", 0, FULL)
	S.w:advance(1)
	X.both(S)
	eq(X.state(S.m, S.id), "delivered", "the Mage's side")
	eq(X.state(S.b), "delivered", "the buyer's side")
	X.done(S)
end)

test("v3 eats lost words: the Mage's yes comes twice: the order goes on, and one after the delivery ends nothing either", function()
	local S = X.scene()
	X.accepted(S)
	local function again()
		S.m.W.Eats.Send(X.BUYER, "a", { id = S.id, scroll = 0 })
		S.w:advance(2)
	end
	again()
	eq(X.state(S.b), "accepted", "the buyer's side")
	eq(X.state(S.m, S.id), "accepted", "the Mage's side")
	eq(#X.sent(S, S.b, "x"), 0, "nobody was told of an end")
	X.near(S)
	X.press(S, S.b, "I got it")
	again()
	eq(#X.sent(S, S.b, "x"), 0, "nor after the delivery")
	eq(X.state(S.m, S.id), "delivered")
	X.done(S)
end)

test("v3 eats lost words: the Mage's yes is lost: the next word of where she is says it too, and the order goes on", function()
	local S = X.scene()
	X.order(S)
	local gone = lose(S, S.m, "a", 1)
	X.press(S, S.m, "Accept")
	eq(gone.n, 1, "control: the yes got lost")
	ok(secs(S, 40, function() return X.state(S.b) == "accepted" end), "the buyer reads it in time: " .. tostring(X.state(S.b)))
	S.w:advance(60)
	eq(X.state(S.b), "accepted", "and it stays so")
	eq(X.state(S.m, S.id), "accepted")
	ok(S.b.W.Eats.TrackOf(S.id).peer, "with where she is")
	X.done(S)
end)

test("v3 eats lost words: where another player is says yes to nothing", function()
	local S = X.scene({ two = {} })
	local o = X.order(S)
	S.m2.W.Eats.Send(X.BUYER, "m", { id = o.id, stage = "r" })
	S.w:advance(2)
	eq(X.state(S.b), "waiting")
	X.done(S)
end)

test("v3 eats lost words: the buyer's Cancel is lost: the Mage's next word is answered with it, once", function()
	local S = X.scene()
	X.accepted(S)
	local gone = lose(S, S.b, "x", 1)
	S.w:advance(10)
	S.b.W.Eats.CancelOrder(S.id)
	S.w:advance(1)
	eq(gone.n, 1, "control: it got lost")
	eq(X.state(S.m, S.id), "accepted", "control: the Mage knows nothing of it")
	ok(secs(S, 70, function() return X.state(S.m, S.id) == "bcancel" end), "told within about a minute: " .. tostring(X.state(S.m, S.id)))
	eq(S.m.W.Eats.Reserved("water"), 0, "the food and water are free for others")
	local n = #X.sent(S, S.b, "x")
	for _ = 1, 3 do
		S.m.W.Eats.Send(X.BUYER, "m", { id = S.id, stage = "r" })
		S.w:advance(35)
	end
	eq(#X.sent(S, S.b, "x"), n, "it is said again once, not for every word")
	X.done(S)
end)

for _, e in ipairs({ { "c", "mcancel" }, { "r", "reach" }, { "h", "handover" } }) do
	test("v3 eats lost words: the Mage's end of an order is lost: the buyer reads how it ended and can order again: " .. e[2], function()
		local S = X.scene()
		X.accepted(S)
		local gone = lose(S, S.m, "x", 1)
		S.w:advance(10)
		S.m.W.Eats.CancelOrder(S.id, e[1])
		S.w:advance(1)
		eq(gone.n, 1, "control: it got lost")
		eq((select(2, S.b.W.Eats.PlaceOrder(S.b.W.Key(X.MAGE), { { item = "w", stacks = 1 } }))), "live", "control: no other order goes meanwhile")
		ok(secs(S, 70, function() return X.state(S.b) == e[2] end), "told within about a minute: " .. tostring(X.state(S.b)))
		ok(S.b.W.Eats.PlaceOrder(S.b.W.Key(X.MAGE), { { item = "w", stacks = 1 } }), "a new order goes")
		X.done(S)
	end)
end

test("v3 eats lost words: an end that arrives is said once, whatever is still on its way", function()
	local S = X.scene()
	X.accepted(S)
	S.w:advance(5)
	S.b.W.Eats.CancelOrder(S.id)
	S.w:inject(X.MAGE, "O~1~m~e1~" .. S.id .. "~r~1454~500~500", "WHISPER", S.b)
	S.w:advance(40)
	eq(#X.sent(S, S.b, "x"), 1)
	eq(X.state(S.m, S.id), "bcancel")
	X.done(S)
end)

test("v3 eats lost words: the yes came too late for the buyer: the Mage hears it, and is on the list again", function()
	local S = X.scene()
	X.order(S)
	S.w:advance(38)
	local yes, no = lose(S, S.m, "am", 2), lose(S, S.b, "x", 1)
	X.press(S, S.m, "Accept")
	S.w:advance(9)
	eq(X.state(S.b), "noanswer", "control: the buyer heard nothing in time")
	eq(yes.n + no.n, 3, "control: what got lost")
	eq(X.state(S.m, S.id), "accepted", "control: the Mage knows nothing of it")
	ok(secs(S, 70, function() return X.state(S.m, S.id) == "timeout" end), "she is told: " .. tostring(X.state(S.m, S.id)))
	ok(secs(S, 65, function() return #S.b.W.Eats.Couriers() > 0 end), "and offered again, for she is there")
	X.done(S)
end)

for _, side in ipairs({ "m", "b" }) do
	local other = side == "m" and "b" or "m"
	test("v3 eats lost words: Wuber Eats stops after three errors of its own: the other side's order ends too: " .. (side == "m" and "the Mage's stops" or "the buyer's stops"), function()
		local S = X.scene()
		X.accepted(S)
		for _ = 1, 3 do S[side].W.Eats.Safe("test", function() error("eats boom") end) end
		eq(S[side].W.Eats.IsOn(), false, "control: off")
		S.w:advance(3)
		eq(X.state(S[other], S.id), side == "m" and "off" or "bcancel", "told at once")
		S.w.errors, S[side].W.lastError = {}, nil
		X.done(S)
	end)
end

test("v3 eats lost words: the buyer logged out after the yes: the Mage's order ends within a minute or so, and the stacks are free", function()
	local S = X.scene()
	X.accepted(S)
	S.w:advance(5)
	ok(S.m.W.Eats.Reserved("water") > 0, "control: set aside")
	S.w:logout(S.b)
	S.b = nil
	local t = secs(S, 120, function() return X.state(S.m, S.id) ~= "accepted" end)
	ok(t and t >= 20, "not at the first word that finds nobody, and not after half an hour: " .. tostring(t))
	eq(X.state(S.m, S.id), "bcancel")
	eq(S.m.W.Eats.Reserved("water"), 0, "free for others")
	eq(S.m.W.Eats.Delivering(), true, "and she delivers on")
	X.done(S)
end)

test("v3 eats lost words: one word that finds nobody ends nothing while the buyer is heard again", function()
	local S = X.scene()
	X.accepted(S)
	local function nobody() S.m:chatEvent("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(X.BUYER)) end
	for _ = 1, 3 do
		nobody() nobody()
		S.w:advance(1)
		S.b.W.Eats.Send(X.MAGE, "w", { id = S.id, map = 1454, x = 500, y = 500 })
		S.w:advance(40)
		eq(X.state(S.m, S.id), "accepted", "the buyer is there")
	end
	X.done(S)
end)
