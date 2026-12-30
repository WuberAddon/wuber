-- tests/v3_live_mends/presses_test.lua: presses that must not ask for a summon nobody meant: a button that turns into Request under the
-- mouse, one whose place has no driver any more (it keeps the place: tests/ui/rider/picked_place_test.lua), and the second half of a double-click. The guards are UNREAD, FRESH and
-- placePrice in UI/Secure.lua. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P

-- usual: where the player usually goes, which the page marks without a tap (3.0.0; until then it marked the first tile)
local function home(S, usual)
	S.W.SetAdvanced(false)
	if usual then S.W.Usual = function() return { dest = usual, driverKey = S.akey } end end
	S.UI.Show("home")
	X.up(S)
	return S.UI.state.screens.home.where
end
local function close(S, key) S.W.drivers[key].state = "paused" S.UI.RefreshNow() end

for _, wait in ipairs({ 0.05, 0.3, 0.45 }) do
	test(("v3 presses: no tile tapped, the last driver to the lit place closes, a click %.2f s later asks nobody"):format(wait), function()
		local S = X.scene({ second = { price = 10200, spot = C.ELSEWHERE } })
		local w = home(S, C.PLACE)
		local lit = w.go.place
		local key = lit == C.PLACE and S.akey or S.bkey
		ok(lit == C.PLACE or lit == C.ELSEWHERE, "control: a served place is lit: " .. tostring(lit))
		S.w:advance(3)
		local x, y = X.middle(w.go)
		close(S, key)
		for _ = 1, math.floor(wait / 0.05 + 0.5) do S.w:advance(0.05) if S.W.drivers[key] then S.W.drivers[key].state = "paused" end end
		local sent, said = X.press(S, x, y)
		eq(w.go.place, lit, "no other place comes onto the button")
		eq(w.go.grey, true, "it offers the bell for that place now")
		X.nobody(sent, "the click meant for " .. lit)
		ok(said, "the rider is told")
		T.clean(S.w)
	end)
end

for _, gap in ipairs({ 0.05, 0.2, 0.35 }) do
	test(("v3 presses: Tell me when a driver opens turns into Summon me %.2f s before the click: nobody is asked"):format(gap), function()
		local S = X.scene()
		local w = home(S)
		S.r:clickOn(X.pick(S, S.W.PlaceLabel(C.PLACE)))
		S.w:advance(1)
		close(S, S.akey)
		for _ = 1, 20 do S.w:advance(0.1) if S.W.drivers[S.akey] then S.W.drivers[S.akey].state = "paused" end S.UI.RefreshNow() end
		eq(w.go.grey, true, "control: the button offers the bell")
		local x, y = X.middle(w.go)
		S.W.drivers[S.akey].state = "open"
		S.UI.RefreshNow()
		S.w:advance(gap)
		eq(w.go.grey, false, "control: it asks now")
		local sent = X.press(S, x, y, 0.1)
		X.nobody(sent, "the click meant for the bell")
		T.clean(S.w)
	end)
end

test("v3 presses: a double-click on Ride again opens the page and asks nobody", function()
	for _, gap in ipairs({ 0.1, 0.2, 0.3, 0.38 }) do
		local S = X.scene()
		S.W.SetAdvanced(true)
		S.W.Usual = function() return { dest = C.PLACE, driverKey = S.akey } end
		S.UI.Show("home")
		X.up(S)
		local b
		for _, f in ipairs(S.r.widgets) do
			if H.state[f].otype == "Button" and H.visible(f) and P.words(S.r, f):find("Ride again", 1, true) then
				local r = H.rect(f)
				if not b or r.w * r.h < H.rect(b).w * H.rect(b).h then b = f end
			end
		end
		ok(b, "control: Ride again shows")
		local x, y = X.middle(b)
		C.mark(S)
		S.r:clickAt(x, y) S.w:advance(gap) S.r:clickAt(x, y) S.w:advance(0.3)
		X.nobody(C.sent(S), ("%.2f s"):format(gap))
		eq(S.UI.state.screen, "confirm", "control: the page is up")
		T.clean(S.w)
	end
end)
