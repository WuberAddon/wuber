-- tests/v3_slots_request/appears_test.lua: a click must never reach a Request button that has only just come up under the mouse. The
-- second half of a double-click on a driver's row, on "Ride again" or on a card presses whatever the next page draws there; today that
-- is a request, with its whisper. Held by the guard in UI/Secure.lua (firstSeen, tooFresh): Request takes no click in its first 0.4 s on
-- the screen, out of a fight and in one. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C

local EARLY = { 0.02, 0.1, 0.2, 0.3, 0.38 }

-- the page is opened anew while the mouse rests where its Request button will be; the click comes `gap` later
local function comeUp(page, way, gap)
	local S = X.scene({ second = { price = 10200 } })
	page.open(S)
	local x, y = X.middle(X.button(S))
	if way == "stuck" then C.fightStuck(S) end -- (the invisible button stays there through the whole test)
	S.UI.SelectTab("Trips")
	S.w:advance(2)
	if way == "drawn" then C.fight(S) S.w:advance(0.5) end
	S.r:moveMouse(x, y)
	S.UI.SelectTab("Ride")
	if page.id == "driver" then S.UI.Show("confirm", S.akey) elseif page.id == "place" then S.UI.Show("place", C.PLACE) end
	S.w:advance(gap)
	return S, x, y
end

for _, page in ipairs(X.PAGES) do
	for _, way in ipairs(X.WAYS) do
		test(("slots-request appears: %s, %s: no click counts in the first 0.4 s after Request came up"):format(page.id, way), function()
			for _, gap in ipairs(EARLY) do
				local S, x, y = comeUp(page, way, gap)
				local b = X.button(S)
				local l = H.rect(b)
				ok(x > l.l and x < l.l + l.w and y > l.b and y < l.b + l.h, "control: Request is under the mouse")
				local sent, said = X.press(S, x, y, 0.05)
				eq(#sent.asks + #sent.whispers, 0, "too soon after it came up")
				ok(said, "the click that asks nobody says so")
				-- and it is no dead button: the next click, with the words read, books
				S.w:advance(0.6)
				sent = X.press(S, x, y)
				X.one(S, sent, { place = C.PLACE, most = 10200 }, "a click 0.6 s later", way ~= "calm")
				T.clean(S.w)
			end
		end)
		test(("slots-request appears: %s, %s: half a second after it came up one click books"):format(page.id, way), function()
			local S, x, y = comeUp(page, way, 0.5)
			X.one(S, X.press(S, x, y), { place = C.PLACE, most = 10200 }, "one click", way ~= "calm")
			T.clean(S.w)
		end)
	end
end

-- with real rows: as many cheaper drivers above Anita, and dearer ones under her, as it takes to have her row where Request comes up on
-- her page
local function rowUnderRequest(simple)
	for n = 0, 12 do
		local S = X.scene()
		X.PAGES[1].open(S)
		local x, y = X.middle(X.button(S))
		S.W.SetAdvanced(not simple)
		for i = 1, n + 4 do
			local name = "Row " .. string.char(64 + i)
			S.W.drivers[name:lower()] = { name = name, key = name:lower(), dest = "Undercity", price = (i <= n and 10000 or 15000) + i, state = "open", team = 3, crew = 3, queue = 0, heard = S.env.GetTime() }
		end
		S.UI.HomeView("list")
		S.UI.Show("home")
		S.w:advance(1.5)
		S.r:moveMouse(x, y)
		local f, row = S.r:frameAt(x, y), S.UI.state.cards[S.akey]
		if f and row and H.visible(row) and X.inside(f, row) then return S, x, y end
	end
	error("control: her row never stands where Request comes up", 0)
end

for _, simple in ipairs({ false, true }) do
	test("slots-request appears: a double-click on a driver's row opens her page and asks nobody" .. (simple and " (the plain list)" or ""), function()
		for _, gap in ipairs({ 0.1, 0.2, 0.3 }) do
			local S, x, y = rowUnderRequest(simple)
			C.mark(S)
			S.r:clickAt(x, y)
			S.w:advance(gap)
			S.r:clickAt(x, y)
			S.w:advance(0.3)
			local sent = C.sent(S)
			eq(S.UI.state.screen == "confirm" or #sent.asks > 0, true, "control: her page is up")
			eq(#sent.asks + #sent.whispers, 0, ("a double-click, %.1f s"):format(gap))
			S.w:advance(0.6)
			X.one(S, X.press(S, x, y), { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "a click later")
			T.clean(S.w)
		end
	end)
end

test("slots-request appears: the player's own pick on a page that is up counts at once: a tile, then Summon me", function()
	local S = X.scene({ second = { price = 10200, spot = C.ELSEWHERE } })
	X.PAGES[3].open(S)
	local tile = X.pick(S, C.ELSEWHERE)
	ok(tile, "control: a tile for the second town")
	S.r:clickOn(tile)
	S.w:advance(0.1)
	X.one(S, X.click(S, X.button(S)), { to = T.BOB, place = C.ELSEWHERE, price = 10200 }, "Summon me 0.1 s after the tile")
	T.clean(S.w)
end)

-- A double-click on the button itself: one request, and the page that comes after it is not pressed.
test("slots-request appears: a double-click on Request asks once and cancels nothing", function()
	for _, page in ipairs(X.PAGES) do
		for _, way in ipairs(X.WAYS) do
			local S = X.scene({ second = { price = 10200 } })
			page.open(S)
			X.fight(S, way)
			local x, y = X.middle(X.button(S))
			C.mark(S)
			S.r:moveMouse(x, y)
			S.r:clickAt(x, y)
			S.w:advance(0.2)
			C.cancelInBigPlace(S) -- (3.0.0: Cancel is over the big place now; put back under the second click, or this proves nothing)
			S.r:clickAt(x, y)
			S.w:advance(0.5)
			local sent = C.sent(S)
			eq(#sent.asks, 1, page.id .. ", " .. way .. ": asks")
			eq(#sent.cancels, 0, page.id .. ", " .. way .. ": cancels")
			eq(#sent.whispers, way == "calm" and 1 or 0, page.id .. ", " .. way .. ": whispers")
			T.clean(S.w)
		end
	end
end)
