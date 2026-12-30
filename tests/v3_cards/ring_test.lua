-- The guide's ring on "Pick a driver" goes round the words of the heading, never into the header's buttons, and follows them when the
-- heading changes (UI.Coach Mod.Ring).
local T = ...
local H, test, ok = T.H, T.test, T.ok

test("v3 cards: the guide's ring hugs the heading's words, also after a driver came", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	T.settle(w)
	c.W.UI.Toggle(true)
	c.W.UI.ReplayCoach()
	local card
	for _ = 1, 80 do
		card = rawget(c.env, "WuberGuideCard")
		if card and card.open and H.visible(card) then break end
		w:advance(0.5)
	end
	w:advance(1)
	c:clickOn(card.next)
	w:advance(1)
	local head = c.W.UI.state.screens.home.header
	local function look(when)
		local ring = card.ring
		ok(ring and H.visible(ring), when .. ": the ring stands")
		local r, h = H.rect(ring), H.rect(head)
		local over = r.l + r.w - (h.l + math.min(head:GetStringWidth(), h.w))
		ok(over > 0 and over < 8, ("%s: the ring ends %.0f after the words %q"):format(when, over, head:GetText()))
	end
	ok(not (card.ring and H.visible(card.ring)), "nobody is listed: no ring round a heading over nothing (3.0.0)")
	local before = head:GetText()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(5)
	d.W.Driver.SetOnline(true)
	for _ = 1, 60 do
		if head:GetText() ~= before then break end
		w:advance(0.5)
	end
	ok(head:GetText() ~= before, "control: the heading changed")
	w:advance(1)
	look("with a driver")
	T.clean(w)
end)
