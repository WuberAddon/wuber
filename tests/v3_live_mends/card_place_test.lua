-- tests/v3_live_mends/card_place_test.lua: a driver's page asks for the place it opened with. Once the driver goes to another one,
-- however long ago the page was drawn again, a click asks nobody and says so once, and the next click asks for the place now shown.
-- Two names of one place are the same, and a lower fare is no word about a place. Held in UI/Secure.lua (rec.agreed, stillTrue, refuse),
-- out of a fight and in one. The same promise for the fare: tests/v296/card_price_test.lua. Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P
local MOVED = "They have just moved to another place."

local function open(way)
	local S = X.scene()
	X.PAGES[1].open(S)
	ok(P.sees(S.r, "Summon to " .. C.PLACE), "control: the page says " .. C.PLACE)
	X.fight(S, way or "calm")
	return S
end
local function row(S) return S.W.drivers[S.akey] end
-- the rider's addon hears of another place, and perhaps a fare; drawn: the page has been drawn again with it
local function heard(S, place, price, drawn)
	local d = row(S)
	d.dest, d.destWire, d.price = place, place, price or d.price
	if drawn then S.UI.RefreshNow() end
end

for _, way in ipairs(X.WAYS) do
	for _, wait in ipairs({ 0, 3 }) do
		test(("v3 card place: %s: the driver moves, a click %d s after the page may know it is told so, a double-click does nothing, then the new place is asked for"):format(way, wait), function()
			local S = open(way)
			X.learn(S, function() S.w:move(T.ANITA, C.ELSEWHERE) end, function() return row(S) and row(S).dest == C.ELSEWHERE end)
			S.w:advance(wait)
			if wait > 0 then ok(P.sees(S.r, "Summon to " .. C.ELSEWHERE), "control: the page has said the new place for a while") end
			local x, y = X.middle(X.button(S))
			local sent, said = X.press(S, x, y, 0.2)
			X.nobody(sent, "the first click")
			eq(said, MOVED, "the rider is told")
			sent, said = X.press(S, x, y, 0.2)
			X.nobody(sent, "the second half of a double-click")
			eq(said, nil, "told once")
			S.w:advance(0.4)
			ok(P.sees(S.r, "Summon to " .. C.ELSEWHERE), "the page says the new place")
			X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.ELSEWHERE, price = C.SHOWN }, "the next click", way ~= "calm")
			T.clean(S.w)
		end)
	end

	test("v3 card place: " .. way .. ": another name of the same place asks at the first click", function()
		local S = open(way)
		local name, alias = "Stormwind", "Stormwind City"
		eq(S.W.SamePlace(name, alias), true, "control: two names of one place")
		heard(S, name)
		S.UI.Show("home") S.w:advance(0.5)
		S.UI.Show("confirm", S.akey)
		S.w:advance(1)
		heard(S, alias, nil, true)
		S.w:advance(0.05)
		local sent, said = X.click(S, X.button(S), 0.1)
		eq(#sent.asks, 1, "one request (told: " .. tostring(said) .. ")")
		T.clean(S.w)
	end)
end

test("v3 card place: a lower fare that comes with the new place does not agree to it", function()
	local S = open()
	heard(S, C.ELSEWHERE, C.SHOWN - 100, true)
	S.w:advance(1)
	heard(S, C.ELSEWHERE, C.SHOWN - 100, true)
	local sent, said = X.click(S, X.button(S), 0.1)
	X.nobody(sent, "the first click")
	eq(said, MOVED, "the rider is told")
	T.clean(S.w)
end)

test("v3 card place: a page opened anew after the driver moved asks for the new place at the first click", function()
	local S = open()
	X.learn(S, function() S.w:move(T.ANITA, C.ELSEWHERE) end, function() return row(S) and row(S).dest == C.ELSEWHERE end)
	S.UI.Show("home") S.w:advance(1)
	S.UI.Show("confirm", S.akey) S.w:advance(1)
	X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.ELSEWHERE, price = C.SHOWN }, "one click")
	T.clean(S.w)
end)
