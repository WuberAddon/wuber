-- tests/v3_slots_eats/purse_test.lua: an order the buyer cannot pay does not go out. The button is grey, says how much is needed and follows the
-- gold; a purse that can't be read stops nobody. Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local ORDER, NEED = "Order \194\183", "You need 70s"

local function purse(S, copper)
	S.b.player.money = copper
	S.b:fire("PLAYER_MONEY")
	S.w:advance(0.5)
end

test("v3 slots eats purse: too little gold for the fee: Order is grey and says how much, and with the gold one press orders", function()
	local S = X.scene({ fee = 7000, buyer = { class = "WARRIOR", money = 500 } })
	X.press(S, S.b, "Ana")
	eq(X.press(S, S.b, "You need"), NEED, "the button")
	eq(S.b.W.Eats.MyOrder(), nil, "a press orders nothing")
	purse(S, 7000)
	eq(X.press(S, S.b, ORDER), "Order \194\183 70s", "the gold is there")
	S.w:advance(1)
	eq(S.b.W.Eats.MyOrder().fee, 7000, "ordered")
	-- the gold goes meanwhile: the order stands
	purse(S, 0)
	S.w:advance(3)
	eq(S.b.W.Eats.MyOrder().state, "waiting", "an order under way goes on")
	X.done(S)
end)

test("v3 slots eats purse: gold that went without a word: nothing goes out, and the page says why", function()
	local S = X.scene({ fee = 7000, buyer = { class = "WARRIOR", money = 7000 } })
	X.sheet(S)
	local at = X.point(S, S.b, ORDER)
	S.b.player.money = 500
	at.press()
	eq(S.b.W.Eats.MyOrder(), nil, "nothing is ordered")
	ok(X.says(S.b, NEED), "why: " .. X.words(S.b))
	X.done(S)
end)

test("v3 slots eats purse: a purse the game keeps secret: never in the way", function()
	local S = X.scene({ fee = 7000, buyer = { class = "WARRIOR", money = 0, secrets = { "GetMoney" } } })
	X.sheet(S)
	eq(X.press(S, S.b, ORDER), "Order \194\183 70s", "the button")
	S.w:advance(1)
	ok(S.b.W.Eats.MyOrder(), "ordered")
	X.done(S)
end)

test("v3 slots eats purse: Order again: grey while the purse can't pay the fee again, and back with the gold", function()
	local S = X.scene({ fee = 7000, buyer = { class = "WARRIOR", money = 7100 } })
	X.accepted(S)
	X.trade(S, nil, 7000)
	X.both(S)
	eq(S.b.player.money, 100, "control: the fee is paid")
	eq(X.press(S, S.b, "You need"), NEED, "one silver is left")
	eq(#X.sent(S, S.b, "o"), 1, "no second order")
	purse(S, 7000)
	S.w:advance(1)
	eq(X.press(S, S.b, "Order again"), "Order again \194\183 70s", "the gold is there")
	S.w:advance(1)
	eq(#X.sent(S, S.b, "o"), 2, "and it is ordered")
	X.done(S)
end)
