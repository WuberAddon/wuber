-- May-I-open, group c: the raincheck offer waits out a fight (P6). (P7, the crew offer, is phase B: its file is on the maintainer's hold list.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


test("mayopen c: P6 the raincheck offer waits out a fight", function()
	local w, c = L.settled()
	w:enterCombat(c)
	L.offerRaincheck(c)
	w:advance(2)
	local f = c.W.UI.state.rcOffer
	ok(not (f and L.up(f)), "no offer card in a fight")
	w:leaveCombat(c)
	w:advance(3)
	f = c.W.UI.state.rcOffer
	ok(f and L.up(f), "the offer shows after the fight")
	T.clean(w)
end)
