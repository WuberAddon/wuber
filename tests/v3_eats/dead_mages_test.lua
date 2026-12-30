-- Version 3, the part "eats": a buyer never has to click through Mages who are not there. A player on the released version wrote that almost every
-- Mage was offline, and that each one had to be tried by hand. Two kinds of them: who logged out without a word, and who speaks on the channel
-- while the game answers every whisper to them "No player named" (they play on another server; Net/Beacons.lua, Reach).
-- The buyer's own clicks, on the words they read. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local ORDER, NEXT = "Order \194\183", "Try the next Mage"
local FAR = { "Far Aa", "Far Bb", "Far Cc", "Far Dd", "Far Ee", "Far Ff", "Far Gg" }

-- a beacon of somebody no whisper gets to; how: "CHANNEL" or "WHISPER"
local function say(S, name, o, how)
	o = o or {}
	local text = S.b.W.Eats.EncodeBeacon({ on = o.on ~= false, faction = S.b.W.Faction(), water = o.water or 60, food = o.food or 40, fee = o.fee or 5000,
		map = 1411, rank = 0, maxWater = 1, maxFood = 1 })
	ok(text, "control: a beacon")
	if how == "WHISPER" then S.w:inject(name, text, "WHISPER", S.b) else S.w:inject(name, text, "CHANNEL", S.b, "WUBER", S.b.W.CHANNEL) end
	S.w:advance(0.2)
end
local function lists(S, name)
	for _, c in ipairs(S.b.W.Eats.Couriers()) do if c.name:find(name, 1, true) then return true end end
	return false
end
local function orders(S) return #X.sent(S, S.b, "o") end
local function secs(S, most, fn)
	for s = 0, most do
		if fn() then return s end
		S.w:advance(1)
	end
end

test("v3 eats dead mages: a dearer Mage is never asked by itself: one button leads there", function()
	local S = X.scene({ fee = 5000 })
	for i = 1, 3 do say(S, FAR[i], { fee = 4000 }) end
	X.sheet(S, S.b, "Far Aa")
	X.press(S, S.b, "+", 1)
	local at = X.words(S.b)
	X.press(S, S.b, ORDER)
	-- the order goes through the three at the fee the button said; the Mage who is there is dearer: that takes the buyer's word
	ok(secs(S, 5, function() return X.state(S.b) == "gone" end), "nobody dearer is asked: " .. tostring(X.state(S.b)) .. " after " .. at)
	eq(orders(S), 3) eq(#S.m.W.Eats.Offers(), 0)
	X.press(S, S.b, NEXT)
	ok(X.button(S.b, ORDER) and not X.says(S.b, "Far"), "the next page is of the one who is there: " .. X.words(S.b))
	X.done(S)
end)

test("v3 eats dead mages: at the same fee nothing else has to be pressed, and the same goods are ordered", function()
	local S = X.scene({ fee = 5000 })
	for i = 1, 4 do say(S, FAR[i]) end
	X.sheet(S, S.b, "Far Aa")
	X.press(S, S.b, "+", 1)
	X.press(S, S.b, ORDER)
	local rows = S.b.W.Eats.MyOrder().rows
	ok(secs(S, 8, function() return #S.m.W.Eats.Offers() == 1 end), "the order is with the Mage who is there: " .. X.words(S.b))
	local o = S.b.W.Eats.MyOrder()
	eq(o.state, "waiting") eq(o.mage, S.b.W.Key(X.MAGE))
	eq(#o.rows, #rows)
	for i, r in ipairs(rows) do eq(o.rows[i].item, r.item) eq(o.rows[i].stacks, r.stacks, "the same goods") end
	ok(X.says(S.b, "Waiting for Ana"), "the buyer reads whose answer it waits for: " .. X.words(S.b))
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "and it is an order like any other")
	X.done(S)
end)

test("v3 eats dead mages: an order that reached nobody is none of the four in ten minutes", function()
	local S = X.scene({ fee = 5000 })
	S.m.W.Eats.SetDelivering(false)
	S.w:advance(2)
	for i = 1, 5 do
		say(S, FAR[i])
		ok(S.b.W.Eats.PlaceOrder(S.b.W.Key(FAR[i]), { { item = "w", stacks = 1 } }), "order " .. i .. " goes")
		S.w:advance(2)
		eq(X.state(S.b), "gone", "control: it reached nobody")
	end
	X.done(S)
end)

test("v3 eats dead mages: a Mage no whisper gets to is not listed again by speaking on, and is once a word from there gets here", function()
	local S = X.scene({ fee = 5000 })
	say(S, FAR[1])
	ok(lists(S, FAR[1]), "control: listed")
	X.sheet(S, S.b, FAR[1])
	X.press(S, S.b, ORDER)
	S.w:advance(2)
	for i = 1, 4 do
		say(S, FAR[1])
		ok(not lists(S, FAR[1]), "beacon " .. i .. " after it does not bring the name back")
		S.w:advance(60)
	end
	say(S, FAR[1], nil, "WHISPER")
	ok(lists(S, FAR[1]), "a whisper does")
	X.done(S)
end)

test("v3 eats dead mages: who had logged out and is back is listed at the first beacon", function()
	local S = X.scene({ fee = 5000 })
	S.w:logout(S.m)
	S.w:advance(5)
	X.sheet(S, S.b)
	X.press(S, S.b, ORDER)
	S.w:advance(2)
	eq(X.state(S.b), "gone", "control")
	S.w:advance(90)
	say(S, X.MAGE)
	ok(lists(S, X.MAGE), "there again")
	X.done(S)
end)

test("v3 eats dead mages: who fell silent is off the list after a minute and a half, before the window opens", function()
	local S = X.scene({ fee = 5000 })
	S.b.W.UI.Toggle()
	S.w:advance(3)
	say(S, FAR[1])
	S.w:advance(80)
	ok(lists(S, FAR[1]), "one beacon may get lost")
	S.w:advance(15)
	ok(not lists(S, FAR[1]), "gone")
	ok(lists(S, X.MAGE), "who speaks on stays")
	X.done(S)
end)

test("v3 eats dead mages: nobody heard over the community's channel is asked by itself: a whisper there may reach a stranger", function()
	local S = X.scene({ fee = 5000 })
	S.m.W.Eats.SetDelivering(false)
	S.w:advance(2)
	say(S, FAR[1])
	local real = S.b.W.IsCommunityChannel
	S.b.W.IsCommunityChannel = function() return true end
	say(S, FAR[2])
	S.b.W.IsCommunityChannel = real
	ok(lists(S, FAR[2]), "control: listed")
	ok(S.b.W.Eats.PlaceOrder(S.b.W.Key(FAR[1]), { { item = "w", stacks = 1 } }))
	S.w:advance(3)
	eq(X.state(S.b), "gone") eq(orders(S), 1)
	X.done(S)
end)

test("v3 eats dead mages: nothing goes on without the buyer: goods the next one lacks, a fight, an order taken back, more than five", function()
	local function start(others)
		local S = X.scene({ fee = 5000, food = 0, mage = { spells = { 5504 } } })
		for i = 1, others or 1 do say(S, FAR[i]) end
		return S
	end
	local S = start()
	ok(S.b.W.Eats.PlaceOrder(S.b.W.Key(FAR[1]), { { item = "f", stacks = 1 } }))
	S.w:advance(3)
	eq(X.state(S.b), "gone", "no food there: not asked") eq(#S.m.W.Eats.Offers(), 0)
	X.done(S)

	S = start()
	ok(S.b.W.Eats.PlaceOrder(S.b.W.Key(FAR[1]), { { item = "w", stacks = 1 } }))
	S.w:enterCombat(S.b)
	S.w:advance(3)
	eq(X.state(S.b), "gone", "in a fight nothing is sent") eq(orders(S), 1)
	X.done(S)

	S = start()
	local id = S.b.W.Eats.PlaceOrder(S.b.W.Key(FAR[1]), { { item = "w", stacks = 1 } })
	S.b.W.Eats.CancelOrder(id)
	S.w:advance(3)
	eq(X.state(S.b), "cancelled", "taken back is taken back") eq(#S.m.W.Eats.Offers(), 0)
	X.done(S)

	S = start(7)
	S.m.W.Eats.SetDelivering(false)
	S.w:advance(1)
	ok(S.b.W.Eats.PlaceOrder(S.b.W.Key(FAR[1]), { { item = "w", stacks = 1 } }))
	S.w:advance(12)
	eq(X.state(S.b), "gone") eq(orders(S), 6, "the first and five more")
	X.done(S)
end)
