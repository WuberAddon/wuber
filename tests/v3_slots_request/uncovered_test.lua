-- What lies over Request (a sheet, a floating card) takes the whole double-click that closes it: the second half asks no driver of the page
-- under it. The first click after it has gone books, as always (tests/r56 and tests/v3_slots/covers_test.lua hold that).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P

-- A card of its own window (UI.Float) can be dragged over Request; it fades out in 0.2 s, and the page of another driver opens under it. The
-- 0.4 s of a page that opens do not start there: the button was on the screen all along. The card is made up, its way out is the real one.
test("v3 request uncovered: a card over Request opens another driver's page: the second half of the double-click asks nobody", function()
	local bad = {}
	for _, gap in ipairs({ 0.05, 0.12, 0.2, 0.25, 0.3 }) do
		local S = X.scene({ second = { price = 30000 } })
		X.PAGES[1].open(S)
		local r = H.rect(X.button(S))
		local x, y = X.middle(X.button(S))
		local card = S.UI.Float("UncoveredCard", { near = "window", layer = "FULLSCREEN_DIALOG", width = 324 })
		card:Open()
		S.w:advance(1)
		card:ClearAllPoints()
		card:SetPoint("CENTER", S.env.UIParent, "BOTTOMLEFT", r.l + r.w / 2, r.b + r.h / 2)
		S.UI.Cover(card, true) -- (it was moved)
		local book = S.env.CreateFrame("Button", nil, card)
		book:SetAllPoints(card)
		book:SetFrameLevel(card:GetFrameLevel() + 50)
		book:SetScript("OnClick", function() card:Close(true) S.UI.Picked("request") S.UI.Show("confirm", S.bkey) end)
		S.w:advance(1)
		ok(S.UI.Covered(X.button(S) or S.env.WuberRequestButton) and S.r:frameAt(x, y) == book, "control: the card lies over Request")
		C.mark(S)
		S.r:moveMouse(x, y)
		S.r:clickAt(x, y)
		eq(S.UI.state.confirmKey, S.bkey, "control: the first click was the card's")
		S.w:advance(gap)
		S.r:clickAt(x, y)
		S.w:advance(0.3)
		local sent = C.sent(S)
		if #sent.asks + #sent.whispers > 0 then bad[#bad + 1] = ("%.2f s: %s at %s"):format(gap, tostring(sent.asks[1] and sent.asks[1].to), tostring(sent.asks[1] and sent.asks[1].price)) end
		S.w:advance(0.6)
		if #sent.asks == 0 then X.one(S, X.press(S, x, y), { to = "Bob Stone", place = C.PLACE, price = 30000 }, "a second later one click asks") end
		T.clean(S.w)
	end
	eq(table.concat(bad, "; "), "", "asked by the second click")
end)
