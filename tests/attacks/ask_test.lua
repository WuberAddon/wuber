-- tests/attacks/ask_test.lua: the ask for a summon (today's bounty). What riders pledge reaches the drivers, it never shows beside an
-- open driver, nothing is ever booked by itself, and when a driver opens the rider is led to them. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local ASK = dofile(T.dir .. "/attacks/screens.lua")(T).ask
local H, eq, ok = T.H, T.eq, T.ok

local PLACE = "Gadgetzan"

local function wsOf(w, from)
	local out = {}
	for _, e in ipairs(T.msgs(w, "W", from, "CHANNEL")) do out[#out + 1] = T.fields(e) end
	return out
end

-- a rider who asked for a summon to PLACE with the page's own buttons; a driver there who is not open yet
local function askedScene()
	local S = C.scene({ second = { price = 5200, spot = PLACE, state = "off" } })
	ASK.type(S, PLACE)
	ASK.ask(S, 7500)
	local sent = wsOf(S.w, S.r.player.name)
	ok(#sent == 1 and sent[1][3] == PLACE and sent[1][4] == "7500", "control: the ask went out")
	return S
end

for _, copper in ipairs({ 5000, 7500, 10000 }) do
	A.attack("ask-price-" .. copper, "a rider's pledge reaches the drivers whole, beside two others", function()
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA)
		local S = { w = w, r = T.rider(w) }
		w:addBot("Dora Rider", { spot = "Orgrimmar" })
		w:addBot("Emil Rider", { spot = "Orgrimmar" })
		T.settle(w)
		S.r.W.db.coach = true
		for _, bot in ipairs({ "Dora Rider", "Emil Rider" }) do w:inject(bot, "W~1~" .. PLACE .. "~5000~H~30", "CHANNEL") end
		ASK.type(S, PLACE)
		ASK.ask(S, copper)
		w:advance(3)
		local seen
		for _, x in ipairs(d.W.Bounty.Demand()) do if x.place == PLACE then seen = x end end
		A.promise(seen and seen.riders == 3, "drivers count every rider who asks")
		A.promise(seen.high == copper, "and see the highest price asked (" .. tostring(seen.high) .. ")")
		T.clean(w)
	end)
end

A.attack("ask-served", "no ask is offered or taken for a place an open driver serves", function()
	local S = C.scene()
	ASK.type(S, C.PLACE)
	A.promise(ASK.button(S) == nil, "beside an open driver no ask is offered")
	A.promise(S.r.W.Bounty.Pin(C.PLACE, 5000) == false, "and the engine takes none")
	S.w:advance(2)
	A.promise(#wsOf(S.w, S.r.player.name) == 0, "no message goes out")
	T.clean(S.w)
end)

A.attack("ask-books-nothing", "a driver opens at the place asked for: nothing is booked by itself", function()
	local S = askedScene()
	C.mark(S)
	S.b.offer.state = "open"
	T.goOnline(S.b)
	S.w:advance(90)
	local d = S.r.W.drivers[S.bkey]
	ok(d and d.state == "open" and d.dest == PLACE, "control: the rider heard of the driver")
	ok(S.r.W.Bounty.Mine() == nil, "control: the ask is over")
	local sent = C.sent(S)
	A.promise(#sent.asks == 0 and #sent.whispers == 0 and not S.r.W.RideActive(), "nothing is requested without a click")
	T.clean(S.w)
end)

-- (the contract of the "Ask for a summon" page) leads(S): the page's Request button for the driver who opened, or nil
local function handsOver(leads)
	local S = askedScene()
	S.b.offer.state = "open"
	T.goOnline(S.b)
	S.w:advance(90)
	ok(S.r.W.drivers[S.bkey] and S.r.W.drivers[S.bkey].state == "open", "control: the rider heard of the driver")
	local b = leads(S)
	S.w:advance(1)
	A.promise(b and H.visible(b) and C.sees(S.r, "Bob") and C.seesPrice(S.r, 5200),
		"a minute and a half after a driver opened, the page still names them and the price, with a Request button")
	C.mark(S)
	S.r:clickOn(b)
	S.w:advance(0.5)
	local sent = C.sent(S)
	A.promise(#sent.asks == 1 and sent.asks[1].to == T.BOB and sent.asks[1].price == 5200 and sent.asks[1].place == PLACE,
		"one click asks that driver, at that price")
	T.clean(S.w)
end
A.attack("ask-hands-over", "a driver opens at the place asked for: the page leads to them", function() handsOver(ASK.leads) end)
A.attack("ask-hands-over-tried", "the same contract, tried on the driver's page opened by hand", function()
	handsOver(function(S)
		S.r.W.UI.Show("confirm", S.bkey)
		S.w:advance(2.5)
		return S.r.W.UI.state.screens.confirm.request
	end)
end)

A.attack("ask-zone", "a zone typed offers its town", function()
	local S = C.scene()
	ASK.type(S, "Winterspring")
	A.promise(C.sees(S.r, "Everlook"), "a zone offers its towns (Everlook, in Winterspring)")
	ASK.ask(S, 5000)
	local sent = wsOf(S.w, S.r.player.name)
	A.promise(#sent == 1 and sent[1][3] == "Everlook", "and the ask goes out for the town")
	T.clean(S.w)
end)
