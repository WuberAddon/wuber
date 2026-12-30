-- May-I-open, group a: the milestone (3.0.0: a line in the open window, never a card by itself) waits for a cinematic and the login delay, and a cinematic that closes it does not use it up (P1-P3).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


test("mayopen a: P1 the milestone card waits for a cinematic", function()
	local w, c = L.settled()
	c.W.UI.Toggle(true)
	w:advance(1)
	L.cinematic(c, true)
	c.W.Fire("MILESTONE", "first", { "first" })
	w:advance(3)
	ok(not L.pop(c), "no milestone card during a cinematic")
	L.cinematic(c, false)
	w:advance(4)
	ok(L.pop(c), "the card shows once the cinematic is over")
	T.clean(w)
end)

test("mayopen a: P2 a cinematic that closes the milestone card does not use it up", function()
	local w, c = L.settled()
	c.W.Fire("MILESTONE", "first", { "first" })
	w:advance(1)
	ok(not L.pop(c), "nothing by itself while the window is shut")
	c.W.UI.Toggle(true)
	w:advance(3)
	ok(L.pop(c), "setup: the card is up")
	local title = c.W.UI.state.pop.data.title
	L.cinematic(c, true)
	w:advance(10) -- longer than the card's own 7 seconds
	L.cinematic(c, false)
	w:advance(4)
	ok(L.pop(c), "the same card is up again")
	eq(c.W.UI.state.pop.data.title, title, "the same card, not lost")
	T.clean(w)
end)

test("mayopen a: P3 the milestone card respects the login delay", function()
	local w, c = L.fresh()
	c.W.UI.Toggle(true)
	c.W.Fire("MILESTONE", "first", { "first" })
	w:advance(0.5)
	ok(not L.pop(c), "not in the first moments after login")
	w:advance(4)
	ok(L.pop(c), "it shows a little later")
	T.clean(w)
end)
