-- Wuber Eats, the buyer's page: a way on when "Order again" can't be clicked, and no sum to type under somebody else's trade.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)

-- two stacks of water and one of food for 70s, on the way
local function onTheWay(more)
	local S = X.scene({ fee = 7000, two = more and { fee = 3000 } })
	X.sheet(S, S.b, more and "Ana" or nil)
	X.press(S, S.b, "+", 1)
	X.press(S, S.b, "+", 2)
	X.press(S, S.b, "Order \194\183")
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "control: on the way")
	return S
end
local function delivered(more)
	local S = onTheWay(more)
	ok(S.w:openTrade(S.m, S.b), "control: the trade opens")
	S.w:tradeItem(S.m, 1, X.WATER, 20)
	S.w:tradeItem(S.m, 2, X.WATER, 20)
	S.w:tradeItem(S.m, 3, X.FOOD, 20)
	S.w:typeTradeMoney(S.b, 0, 70, 0)
	X.both(S)
	eq(X.state(S.b), "delivered", "control: delivered")
	S.w:advance(2)
	return S
end
local function strip(S) -- the buyer's order page: "Order again" and the button at its foot
	local card = X.card(S.b)
	local again, others
	for _, b in ipairs(X.buttons(S.b, "Order again")) do again = b end
	for _, words in ipairs({ "Try the next Mage", "Back" }) do for _, b in ipairs(X.buttons(S.b, words)) do others = others or b end end
	return card, again, others
end

test("v300 eats after delivery: the Mage has stopped: the page still has a way on beside the greyed \"Order again\"", function()
	for _, more in ipairs({ true, false }) do
		local S = delivered(more)
		local _, again, others = strip(S)
		ok(again, "control: \"Order again\" is there")
		eq(others, nil, "while it can be clicked it is the way on")
		S.m.W.Eats.SetDelivering(false)
		S.w:advance(3)
		_, again, others = strip(S)
		ok(others, "a way on: " .. X.words(S.b))
		X.done(S)
	end
end)

test("v300 eats after delivery: under a trade with somebody else the page names no sum at all", function()
	local S = onTheWay()
	ok(X.says(S.b, "70s"), "control: the fee is on the page")
	S.w:addBot("Dan Stranger", { spot = S.b.player.spot, class = "WARRIOR" })
	ok(S.w:openTrade(S.w:player("Dan Stranger"), S.b), "control: somebody else opens a trade")
	S.w:advance(1)
	ok(S.b.W.Eats.TradeWarning(S.b.W.Eats.MyOrder().id), "control: the page warns: " .. X.words(S.b))
	ok(not X.says(S.b, "70s"), "no sum: " .. X.words(S.b))
	S.w:tradeCancel(S.b)
	S.w:advance(2)
	ok(X.says(S.b, "70s"), "the trade is over: the fee is back")
	X.done(S)
end)
