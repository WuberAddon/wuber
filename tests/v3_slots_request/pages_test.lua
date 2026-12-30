-- tests/v3_slots_request/pages_test.lua: a request goes only to the driver, at the price and to the place that the page showed as the
-- player clicked. For the driver's page, the place's page and "Where to?", out of a fight, with the invisible button stuck in one, and
-- with the drawn button in one. The attacks of tests/attacks/ prove the engine under these pages button by button; this file asks the
-- same of the page as a player reads it, so that no line of it has to change with the drawing. What the attacks prove for these very pages
-- is not repeated here: a price that rises (shown-*-price), one drawn 50 ms before the click (unread-*), a driver's page when the driver
-- moves (shown-page-place), a guild ride that ends (shown-page-house). Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P

-- kind: only the pages of this kind (a driver's, a place's)
local function each(name, body, kind)
	for _, page in ipairs(X.PAGES) do
		for _, way in ipairs(kind and page.kind ~= kind and {} or X.WAYS) do
			test(("slots-request pages: %s, %s: %s"):format(page.id, way, name), function() body(page, way, way ~= "calm") end)
		end
	end
end
-- a second driver no click may reach: beside a driver's page a cheaper one, beside a place's a dearer one
local function rival(page) return { price = page.kind == "driver" and 10000 or 10200 } end
local function start(page, way, opts)
	local S = X.scene(opts or { second = rival(page) })
	page.open(S)
	X.fight(S, way)
	return S
end
local function gone(S) return function() T.goOffline(S.a) end, function() local d = S.W.drivers[S.akey] return d == nil or d.state ~= "open" end end

each("one click asks the driver shown, at the price and for the place on the page", function(page, way, fight)
	local S = start(page, way)
	local words = P.words(S.r, P.page(S.r))
	ok(C.says(S.r, words, C.SHOWN) and words:find(C.PLACE, 1, true), "control: the page says the price and the place: " .. words)
	local sent = X.click(S, X.button(S))
	X.one(S, sent, { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "one click", fight)
	S.w:advance(1)
	ok(C.holds(S, T.ANITA) and not C.holds(S, T.BOB), "only the driver asked has it in her list")
	T.clean(S.w)
end)

each("the driver leaves while the page still shows her: she is not asked, and nobody dearer is", function(page, way, fight)
	local S = start(page, way)
	local b = X.button(S)
	X.learn(S, gone(S))
	local sent, said = X.click(S, b)
	if page.kind == "driver" then
		X.nobody(sent, "a click on the page of a driver who left")
		ok(said, "and it says so")
		S.w:advance(1.5)
		X.asksNobody(S, "her page a moment later", way)
		ok(P.sees(S.r, "gone offline"), "the page says that she left: " .. P.words(S.r, P.page(S.r)))
	else -- (the page promised a driver up to this price, and one is left)
		X.one(S, sent, { to = T.BOB, place = C.PLACE, price = 10200 }, "the place's click", fight)
	end
	T.clean(S.w)
end)

each("the last driver leaves: the click asks nobody, and says so", function(page, way)
	local S = start(page, way, {})
	local b = X.button(S)
	X.learn(S, gone(S))
	local sent, said = X.click(S, b)
	X.nobody(sent, "the click")
	ok(said, "and it says so")
	S.w:advance(2)
	X.asksNobody(S, "a moment later", way)
	T.clean(S.w)
end)

each("the driver moves to another town while the page still shows the first: nobody is asked for the other", function(page, way)
	local S = start(page, way, {})
	local b = X.button(S)
	X.learn(S, function() S.w:move(T.ANITA, C.ELSEWHERE) end, function() local d = S.W.drivers[S.akey] return d and d.dest == C.ELSEWHERE end)
	local sent, said = X.click(S, b)
	X.nobody(sent, "the click for " .. C.PLACE)
	ok(said, "and it says so")
	S.w:advance(1.5)
	local on = S.UI.SlotButtons().request
	ok(not on or page.tiles, "the place's page asks nobody")
	if not on then X.asksNobody(S, page.id, way) end
	T.clean(S.w)
end, "place")

each("the price falls: the click on the old words still books, at the lower one", function(page, way, fight)
	local S = start(page, way, {})
	local b = X.button(S)
	X.learn(S, X.priced(S, 10050))
	X.one(S, X.click(S, b), { to = T.ANITA, place = C.PLACE, price = 10050 }, "one click", fight)
	T.clean(S.w)
end)

each("the driver is asked once and no more, whatever happens to the page in the next second", function(page, way)
	local S = start(page, way)
	local x, y = X.middle(X.button(S))
	C.mark(S)
	S.r:moveMouse(x, y)
	for _ = 1, 5 do
		S.r:clickAt(x, y)
		S.w:advance(0.1)
	end
	S.w:advance(0.5)
	local sent = C.sent(S)
	eq(#sent.asks, 1, "five clicks in half a second: asks")
	eq(#sent.cancels, 0, "and none of them cancels")
	T.clean(S.w)
end)

for _, page in ipairs(X.PAGES) do
	test(("slots-request pages: %s: a fight begins and ends with the page up: every click asks once, the whisper only out of it"):format(page.id), function()
		for _, stuck in ipairs({ true, false }) do
			local S = start(page, "calm")
			if stuck then C.fightStuck(S) else C.fight(S) end
			S.w:advance(0.05) -- (the click comes as the fight begins)
			X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "as the fight begins", true)
			T.clean(S.w)
			S = start(page, "drawn")
			S.w:leaveCombat(S.r)
			S.w:advance(0.6)
			X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "after the fight")
			T.clean(S.w)
		end
	end)

	test(("slots-request pages: %s: with another ride under way, in a group, or there already it asks nobody"):format(page.id), function()
		local S = start(page, "calm")
		S.w:invite(S.a, S.r.player.name)
		S.w:join(S.a.player, S.r.player)
		S.w:advance(0.05)
		eq(S.W.InGroup(), true, "control: in a group")
		S.w:advance(1.5)
		if page.kind == "driver" then -- (in the driver's own group a request is fine: she may summon again)
			ok(S.UI.SlotButtons().request, "in her own group her page still asks")
		else
			local on = S.UI.SlotButtons().request
			if on then
				local sent = X.click(S, on)
				ok(#sent.asks == 0 or sent.asks[1].place == C.PLACE and sent.asks[1].price <= 10200, "a press asks nothing the page did not show")
			end
		end
		T.clean(S.w)
		S = start(page, "calm")
		ok(S.W.RequestRide(S.bkey), "control: a ride with the other driver")
		S.w:advance(1)
		S.UI.Show(page.kind == "driver" and "confirm" or "place", page.kind == "driver" and S.akey or C.PLACE)
		S.w:advance(1.5)
		X.asksNobody(S, "with a ride under way")
		T.clean(S.w)
	end)

	test(("slots-request pages: %s: the page is up for a minute, is drawn again and again, is closed and opened: nothing is asked without a click"):format(page.id), function()
		local S = start(page, "calm")
		C.mark(S)
		for i = 1, 12 do
			S.w:advance(5)
			S.UI.Refresh(true)
			if i == 6 then S.UI.Toggle() S.w:advance(1) S.UI.Toggle() end
		end
		X.nobody(C.sent(S), "a minute")
		T.clean(S.w)
	end)
end

test("slots-request pages: Where to?: the drivers to the usual town go, and the click meant for it asks nobody", function() -- (3.0.0: it marks no other town by itself)
	local S = X.scene({ second = { price = 10200, spot = C.ELSEWHERE } })
	S.W.SetAdvanced(false)
	S.W.Usual = function() return { dest = C.PLACE, driverKey = S.akey } end
	S.UI.Show("home")
	X.up(S)
	local b = X.button(S)
	local first = P.words(S.r, b):find(C.PLACE, 1, true) and { S.a, S.akey, C.PLACE } or { S.b, S.bkey, C.ELSEWHERE }
	X.learn(S, function() T.goOffline(first[1]) end, function() local d = S.W.drivers[first[2]] return d == nil or d.state ~= "open" end)
	X.nobody((X.click(S, b, 0.05)), "the click for " .. first[3])
	T.clean(S.w)
end)
