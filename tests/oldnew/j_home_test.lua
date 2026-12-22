-- The same messages as main: what is asked by the buttons of Ride home that no ride is about: the raid's "Request a summon" and
-- its Cancel, an order of Wuber Eats. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("a raider asks for a summon and takes it back by the buttons of Ride home", function(w)
	local LEAD, RAY = "Lea Dorn", "Ray Ash"
	w:addBot(LEAD, { spot = "Blackrock Mountain", class = "WARRIOR" })
	local cal = w:addClient(T.CAL, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	local ray = w:addClient(RAY, { spot = "Orgrimmar", class = "ROGUE" })
	local names = { LEAD, T.CAL, RAY }
	for i = 1, 5 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = "Blackrock Mountain", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	w:setAssist(T.CAL, true)
	T.settle(w)
	ok(cal.W.Drive.SetMode("raid"), "raid summons")
	ok(cal.W.Drive.RaidPick(T.CAL, true) ~= false, "picked")
	ok(cal.W.Drive.SetOpen(true), "started")
	P.idle(w, 10)
	P.look(ray)
	w:advance(3)
	local function asked() return #cal.W.Drive.RaidQueue() end
	P.answer(w, ray)
	P.clickWords(ray, "Request a summon")
	w:advance(3)
	eq(asked(), 1, "on the list")
	P.wait(w, 30, "the card says so", function() return P.sees(ray, "Cancel request") end)
	P.clickWords(ray, "Cancel request")
	w:advance(3)
	eq(asked(), 0, "off the list")
	P.wait(w, 30, "the button is back", function() return P.sees(ray, "Request a summon") end)
	P.clickWords(ray, "Request a summon")
	w:advance(3)
	eq(asked(), 1, "and on it again")
end, "WUBERT.HI, WUBERT.RQ 2, WUBERT.RA", nil, {
	{ "the raid's Request a summon does nothing", "UI/Rider/Home.lua", "local ok, why = call(DRr.RaidAsk)", "local ok, why = true" },
})

X.same("Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", function(w)
	local WATER, BREAD = 5350, 5349
	local m = w:addClient(T.ANA, { spot = "Orgrimmar", class = "MAGE", money = 100000 })
	local b = P.rider(w, T.BEA, { class = "WARRIOR", saved = { Wuber = { helperNudgeOff = true } } }) -- (no card of the Helper's before the one of Eats)
	T.settle(w)
	m:setBag(WATER, 80)
	m:setBag(BREAD, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	P.look(b)
	P.idle(w, 60)
	P.answer(w, b)
	b.W.UI.Toggle(false)
	P.wait(w, 60, "the card that says a Mage delivers", function() return P.sees(b, "Order") end)
	w:advance(1)
	P.clickWords(b, "Order")
	w:advance(3)
	P.answer(w, b)
	b:clickText("^Ana Smith ", { pattern = true })
	w:advance(2)
	P.clickTip(b, "Add a stack")
	w:advance(1)
	P.answer(w, b)
	b:clickText("^Order · ", { pattern = true })
	w:advance(3)
	local id = (b.W.Eats.MyOrder() or {}).id
	ok(id, "ordered")
	P.window(w, m)
	P.answer(w, m)
	P.clickWords(m, "Accept")
	w:advance(3)
	eq((b.W.Eats.Order(id) or {}).state, "accepted", "the buyer hears the yes")
	b:clickText("Cancel")
	w:advance(3)
	eq((m.W.Eats.Order(id) or {}).state, "bcancel", "the Mage hears that it was taken back")
end, "E, O:o, O:a, O:x", { tradeOrder = "real" }, {
	{ "the Order button orders nothing", "UI/Eats/Shop.lua", "local id, why, secs = Eats.PlaceOrder(st.mage, rows)", "local id, why, secs = nil" },
})
