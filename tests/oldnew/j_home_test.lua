-- The same messages as main: what is asked by the buttons of Ride home that no ride is about: the raid's "Summon me" and
-- its Cancel, an order of Wuber Eats. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq, H = T.ok, T.eq, T.H

-- how often a player asked whether a Mage delivers. When it goes changed in 3.0.0 (allowed.lua), so the scripts count it themselves
local function asks(w, name)
	local n = 0
	for _, e in ipairs(X.sent(w, name, "WUBER", "E")) do if e.text:find("^E~1~e1~a~") then n = n + 1 end end
	return n
end

X.same("a raider asks for a summon and takes it back by the buttons of Ride home", function(w)
	local LEAD, RAY = "Lea Dorn", "Ray Ash"
	w:addBot(LEAD, { spot = "Blackrock Mountain", class = "WARRIOR" })
	local cal = w:addClient(T.CAL, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	local ray = w:addClient(RAY, { spot = "Orgrimmar", class = "ROGUE", saved = { Wuber = { eatsCard = false } } }) -- (no Eats, so no ask for Mages: that one goes later in 3.0.0 and would move what follows)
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
	P.clickWords(ray, "Summon me")
	w:advance(3)
	eq(asked(), 1, "on the list")
	-- (3.0.0: the page says it as soon as the answer comes, the old one with its next look, up to 27 s later: both sides wait the same time)
	local full = w.time + 30
	P.wait(w, 30, "the card says so", function() return P.sees(ray, "Cancel request") end)
	w:advance(full - w.time)
	P.clickWords(ray, "Cancel request")
	w:advance(3)
	eq(asked(), 0, "off the list")
	P.wait(w, 30, "the button is back", function() return P.sees(ray, "Summon me") end)
	P.clickWords(ray, "Summon me")
	w:advance(3)
	eq(asked(), 1, "and on it again")
end, "WUBERT.HI, WUBERT.RQ 2, WUBERT.RA", nil, {
	{ "the raid's Request a summon does nothing", "UI/Rider/Home.lua", "local ok, why = call(DRr.RaidAsk)", "local ok, why = true" },
})

local cardAfter -- seconds until main's card came
X.same("Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", function(w)
	local WATER, BREAD = 5350, 5349
	local m = w:addClient(T.ANA, { spot = "Orgrimmar", class = "MAGE", money = 100000 })
	local b = P.rider(w, T.BEA, { class = "PRIEST", saved = { Wuber = { helperNudgeOff = true } } }) -- (no card of the Helper's before the one of Eats; a class with mana: 3.0.0 starts the others with food)
	T.settle(w)
	m:setBag(WATER, 80)
	m:setBag(BREAD, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	P.look(b)
	P.idle(w, 60)
	P.answer(w, b)
	b.W.UI.Toggle(false)
	-- main's card comes by itself and its Order button leads to Wuber Eats; this tree brings no card (3.0.0): its buyer presses the mark
	-- on the minimap button at that moment
	local mark = b.W.MIN_PRICE_HEARD and b.env.WuberEatsMinimapMark
	if b.W.MIN_PRICE_HEARD then
		w:advance(assert(cardAfter, "main's run is the first"))
		eq(P.sees(b, "Order"), nil, "no card by itself")
		ok(mark and H.visible(mark), "the mark says that a Mage delivers")
	else
		local from = w.time
		P.wait(w, 60, "the card that says a Mage delivers", function() return P.sees(b, "Order") end)
		cardAfter = w.time - from
	end
	w:advance(1)
	local asked = asks(w, T.BEA)
	if mark then b:clickOn(mark) else P.clickWords(b, "Order") end
	w:advance(3)
	eq(asks(w, T.BEA), asked + 1, "whoever presses it asks for Mages at once")
	P.answer(w, b)
	b:clickText("^Ana Smith", { pattern = true })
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
	-- (3.0.0: the row on Ride home leads to the page with Accept; both press it at the same moment)
	local seen = w.time
	if not P.sees(m, "Accept") then m:clickText("^Bea Jones in ", { pattern = true }) end
	w:advance(seen + 2 - w.time)
	P.clickWords(m, "Accept")
	w:advance(3)
	eq((b.W.Eats.Order(id) or {}).state, "accepted", "the buyer hears the yes")
	-- the player scrolls to the button first, and how far is not the same on the old and the new card: both press it at the same moment
	local at = w.time
	b:scrollIntoView(P.sees(b, "Cancel"))
	w:advance(at + 5 - w.time)
	b:clickText("Cancel")
	w:advance(3)
	eq((m.W.Eats.Order(id) or {}).state, "bcancel", "the Mage hears that it was taken back")
end, "E, O:o, O:a, O:x", { tradeOrder = "real" }, {
	{ "the Order button orders nothing", "UI/Eats/Shop.lua", "local id, why, secs = Eats.PlaceOrder(st.mage, rows, sh.fee.Read(st.mage))", "local id, why, secs = nil" },
})
