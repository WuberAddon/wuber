-- tests/v3_slots_request/toast_test.lua: a click aimed at a message (a toast) never reaches a Request button that lies under it. The
-- button may come up under a message that is already there: from its very first frame the message takes the click. A double-click on the
-- message, which goes away at the first, does not press what was under it. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C

-- a message with an act of its own, 1 s old; then a Request button comes up under it; way: as in setup.lua ("stuck": the invisible
-- button was up there before the message came)
local function scene(way)
	local S = X.scene()
	S.w:advance(2)
	local ran = 0
	local t
	local function say()
		t = S.UI.Toast("Mia now drives to Undercity for 50s", "favonline", function() ran = ran + 1 end, true)
		S.w:advance(1)
	end
	local b = S.env.CreateFrame("Button", nil, S.env.UIParent)
	b:SetSize(900, 700) -- (the message has nowhere to go)
	b:SetPoint("TOP", S.env.UIParent, "TOP", 0, 0)
	b:EnableMouse(true)
	b:Hide()
	local function comes()
		b:Show()
		S.UI.Slot("request", b, { key = S.akey, price = C.SHOWN, place = C.PLACE })
	end
	if way == "stuck" then
		comes()
		S.w:advance(1)
		C.fightStuck(S)
		say()
	else
		say()
		if way == "drawn" then C.fight(S) end
		comes()
	end
	ok(t and H.visible(t), "control: the message is up")
	return S, t, function() return ran end
end

for _, way in ipairs(X.WAYS) do
	test(("slots-request toast: %s: Request comes up under a message: a click on the message asks nobody"):format(way), function()
		for _, gap in ipairs({ 0, 0.02, 0.05, 0.1, 0.25, 0.45, 0.6, 1 }) do
			local S, t, ran = scene(way)
			if gap > 0 then S.w:advance(gap) end
			local x, y = X.middle(t)
			local sent = X.press(S, x, y)
			eq(#sent.asks + #sent.whispers, 0, ("a click on the message %.2f s after Request came up"):format(gap))
			eq(ran(), 1, "the message's own act")
			T.clean(S.w)
		end
	end)
	test(("slots-request toast: %s: a double-click on a message presses nothing that lay under it"):format(way), function()
		for _, gap in ipairs({ 0.1, 0.15, 0.2, 0.3, 0.45 }) do
			local S, t = scene(way)
			S.w:advance(1)
			local x, y = X.middle(t)
			C.mark(S)
			S.r:moveMouse(x, y)
			S.r:clickAt(x, y)
			S.w:advance(gap)
			S.r:clickAt(x, y)
			S.w:advance(0.3)
			local sent = C.sent(S)
			eq(#sent.asks + #sent.whispers, 0, ("a double-click on the message, %.2f s"):format(gap))
			T.clean(S.w)
		end
	end)
end

test("slots-request toast: beside the message, and a second after it went, Request books at the first click", function()
	-- (a message that steps out of the button's way is fine too; while one lies over a corner of the button, the request may go without
	-- its chat whisper, as in a fight)
	local function asked(S, sent, what)
		eq(#sent.asks, 1, what .. ": one driver is asked (the rider was told: " .. tostring(S.toasts[#S.toasts]) .. ")")
		local ask = sent.asks[1]
		eq(ask.to, T.ANITA, what .. ": the driver") eq(ask.place, C.PLACE, what .. ": the place") eq(ask.price, C.SHOWN, what .. ": the price")
		ok(#sent.whispers <= 1, what .. ": one whisper at most")
	end
	local S, t = scene("calm")
	S.w:advance(1)
	local l, r = H.rect(X.button(S)), H.rect(t)
	local x, y = l.l + l.w / 2, l.b + 60
	ok(H.visible(t) and (y > r.b + r.h or y < r.b), "control: the message is up, and the mouse is not on it")
	asked(S, X.press(S, x, y), "a click beside it")
	T.clean(S.w)
	S, t = scene("calm")
	S.r:clickOn(t)
	S.w:advance(1.5)
	ok(not H.visible(t), "control: the message went")
	local sent = X.click(S, X.button(S))
	asked(S, sent, "a click after it went")
	eq(#sent.whispers, 1, "and the whisper goes with it")
	T.clean(S.w)
end)
