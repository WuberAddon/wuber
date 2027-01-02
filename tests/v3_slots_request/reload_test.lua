-- tests/v3_slots_request/reload_test.lua: /reload, or a game that crashed, with one of these pages up. Nothing is asked by itself, no
-- invisible button is left on the screen, and the page opened again books at its first click. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C
local turns = dofile(T.dir .. "/lib/turns.lua")(T) -- whose turn it is for this rider

local function reload(S)
	S.r = S.w:reload(S.r)
	S.W, S.UI, S.env = S.r.W, S.r.W.UI, S.r.env
	S.W.db.coach = true
	local real = S.UI.Toast
	S.UI.Toast = function(text, ...) S.toasts[#S.toasts + 1] = tostring(text) return real(text, ...) end
end

for _, page in ipairs(X.PAGES) do
	for _, fight in ipairs({ false, true }) do
		test(("slots-request reload: %s%s: nothing is asked by itself, and the page books at its first click"):format(page.id, fight and ", in a fight" or ""), function()
			local S = X.scene({ second = { price = 10200 } })
			-- (4.2.1: after the /reload these two close fares take turns as in the game, and whose turn it is, is each rider's own: here Anita's)
			turns(S.r, T.ANITA, T.BOB)
			page.open(S)
			if fight then C.fightStuck(S) end
			local x, y = X.middle(X.button(S))
			C.mark(S)
			reload(S)
			S.w:advance(15)
			X.nobody(C.sent(S), "15 s after /reload")
			local over = S.env.WuberRequestButton
			ok(not over or not H.visible(over), "no invisible button is left on the screen")
			X.nobody((X.press(S, x, y)), "a click where the button was")
			if fight then S.w:leaveCombat(S.r) end
			C.waitFor(S, "her offer after /reload", function() local d = S.W.drivers[S.akey] return d and d.state == "open" end)
			S.UI.Toggle(true)
			page.open(S)
			X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "the first click on the page")
			T.clean(S.w)
		end)
	end
end

test("slots-request reload: a request under way is not sent again, and the page asks nobody while it runs", function()
	local S = X.scene({ second = { price = 10200 } })
	X.PAGES[1].open(S)
	X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "control: one click")
	C.mark(S)
	reload(S)
	S.w:advance(6)
	local sent = C.sent(S)
	eq(#sent.whispers, 0, "no second whisper")
	for _, a in ipairs(sent.asks) do ok(a.to == T.ANITA and a.price == C.SHOWN and a.place == C.PLACE, "only the same request may be told again: " .. a.to .. " " .. a.price) end
	if S.W.RideActive() then
		S.UI.Toggle(true)
		S.UI.Show("confirm", S.bkey)
		S.w:advance(2)
		eq(S.UI.SlotButtons().request, nil, "another driver's page asks nobody meanwhile")
	end
	T.clean(S.w)
end)
