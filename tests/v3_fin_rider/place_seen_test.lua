-- A row or a card that says the fare to a place opens the place's page, and its Request asks any driver there up to what its button says.
-- When the fare rose since the player read it on the row, that button asks nobody at the new one before the player was told: a town's
-- row on Explore, a Stowaway's row. (UI.Rider.Cards OpenPlace, UI.Secure UI.Picked; the price rule itself:
-- tests/v3_slots_request/price_read_test.lua.) Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local M = assert(loadfile(T.dir .. "/v3_explore/made_up.lua"))()
local C, SAID = X.C, "Their price has just changed."
local LOW, HIGH = 10000, 90000

local function row(S, mine)
	for _, f in ipairs(S.r.widgets) do
		if H.state[f].otype == "Button" and type(f.wuberShown) == "table" and f:IsVisible() and mine(f.wuberShown) then return f end
	end
end
local WAYS = {
	["a town's row on Explore"] = function(S)
		M.spots(S.W, {})
		M.flights(S.W, 0)
		S.UI.Show("flightmap")
		X.up(S)
		local b = row(S, function(it) return it.place == C.PLACE and it.fare ~= nil end) or error("control: no such row", 0)
		local s = S.UI.state.screens.flightmap
		s.column.scroll:ScrollTo(math.max(0, math.min(s.column.scroll.max, s.view:GetTop() - b:GetTop() - 100)), true)
		S.w:advance(1)
		return b
	end,
	["a Stowaway's row"] = function(S)
		M.spots(S.W, { { creature = "s1", place = "Orgrimmar", here = M.HERE }, { creature = "s2", place = C.PLACE, here = M.away(3) } })
		S.UI.Toggle(true)
		X.up(S)
		S.W.Stow.OpenShelf()
		S.w:advance(1.5)
		return row(S, function(it) return it.place == C.PLACE and it.price ~= nil and it.face ~= nil end)
	end,
}
local function price(S, copper, key, who)
	(who or S.a).offer.price = copper
	S.W.drivers[key or S.akey].price = copper
end
local function start(S) C.mark(S) for i = #S.toasts, 1, -1 do S.toasts[i] = nil end end
local function click(S, b, wait)
	S.r:clickOn(b)
	eq(S.UI.state.placeName, C.PLACE, "the place's page opens")
	S.w:advance(wait)
	return X.click(S, X.button(S))
end

for name, way in pairs(WAYS) do
	local soon = 0.45
	for _, wait in ipairs({ soon, 1.6 }) do
		test(("v3 place fare: %s: it rose since it was read: Request %s s later asks nobody and says so, the next click is for it"):format(name, wait), function()
			local S = X.scene({ price = LOW })
			local b = way(S) or error("control: there is something to click", 0)
			price(S, HIGH)
			start(S)
			local sent, said = click(S, b, wait)
			X.nobody(sent, "at a fare that was not read")
			eq(said, SAID)
			S.w:advance(0.7)
			X.one(S, X.click(S, X.button(S)), { place = C.PLACE, price = HIGH }, "the next click")
			T.clean(S.w)
		end)
	end
	test(("v3 place fare: %s: it stands: the first click asks"):format(name), function()
		local S = X.scene({ price = LOW })
		local b = way(S)
		start(S)
		X.one(S, (click(S, b, soon)), { place = C.PLACE, price = LOW }, "one click")
		T.clean(S.w)
	end)
	test(("v3 place fare: %s: it fell: the first click asks, at the lower one"):format(name), function()
		local S = X.scene({ price = HIGH })
		S.W.db.bookMaxGold = nil
		local b = way(S)
		price(S, LOW)
		start(S)
		X.one(S, (click(S, b, soon)), { place = C.PLACE, price = LOW }, "one click")
		T.clean(S.w)
	end)
	test(("v3 place fare: %s: two drivers, nothing changed: the booking goes up to what the button says, as from anywhere else"):format(name), function()
		local S = X.scene({ price = LOW, second = { price = 10200 } })
		local b = way(S)
		start(S)
		X.one(S, (click(S, b, soon)), { to = T.ANITA, place = C.PLACE, price = LOW }, "one click")
		eq(S.W.Booking.State().maxCopper, 10200)
		T.clean(S.w)
	end)
end

-- The rule itself. open(S, fare): the page of the place opens by a pick that read this fare (nil: none), as a row does it.
local function open(S, fare)
	S.UI.Picked("request", fare)
	S.UI.Show("place", C.PLACE)
end
local function limit(S, wait)
	S.w:advance(wait)
	start(S)
	local sent, said = X.click(S, X.button(S))
	return #sent.asks, said, S.W.Booking.State().maxCopper
end

test("v3 place fare: the fare of a pick stays when the page's own pick, without one, follows in the same frame", function()
	for _, up in ipairs({ false, true }) do
		local S = X.scene({ price = HIGH, second = { price = 10200, spot = "Undercity" } })
		S.UI.Toggle(true)
		X.up(S)
		if up then -- (a place's page is up already, so its button is on the screen)
			open(S)
			S.UI.Show("place", "Undercity")
			S.w:advance(3)
		end
		S.UI.Picked("request", LOW)
		S.UI.Picked("request")
		S.UI.Show("place", C.PLACE)
		local asked, said = limit(S, 0.6)
		eq(asked, 0, up and "a page to a page" or "a page that opens")
		eq(said, SAID)
		T.clean(S.w)
	end
end)

test("v3 place fare: a pick from an earlier moment says nothing about a page that is opened later", function()
	for _, later in ipairs({ 0.1, 0.6, 5 }) do
		local S = X.scene({ price = HIGH })
		S.UI.Toggle(true)
		X.up(S)
		S.UI.Picked("request", LOW)
		S.w:advance(later)
		open(S)
		eq((limit(S, 0.6)), 1, later .. " s later: the first click asks")
		T.clean(S.w)
	end
end)

test("v3 place fare: a pick is used up by the page it opens: the same page opened again without one asks at the first click", function()
	local S = X.scene({ price = HIGH })
	S.UI.Toggle(true)
	X.up(S)
	open(S, LOW)
	S.w:advance(2.5) -- (the new fare has stood there long enough)
	S.UI.Show("home")
	S.w:advance(1)
	open(S)
	eq((limit(S, 0.6)), 1)
	T.clean(S.w)
end)

test("v3 place fare: a new fare that has stood on the button for two seconds asks at the first click", function()
	local S = X.scene({ price = HIGH })
	S.UI.Toggle(true)
	X.up(S)
	open(S, LOW)
	eq((limit(S, 2.2)), 1)
	T.clean(S.w)
end)
