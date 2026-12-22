-- The same messages as main: Simple mode's "Where to?" page and a driver the rider only knows from another driver's list. The
-- page itself makes the rider's Wuber ask that driver, so that "Summon me" is there: the one place where the engine reads a
-- screen (Net/RingRider.lua, whereScreen). Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("Where to?: a driver known only from another driver's list is asked, then booked by Summon me", function(w)
	local PLACE = "Undercity"
	local d1 = P.driver(w, P.DRIVER, { clickerNames = { "Gus Helper", "Hal Helper" } })
	local d2 = P.driver(w, P.SECOND, { spot = PLACE, price = 11000 })
	local r = P.rider(w)
	T.settle(w)
	P.open(w, d1)
	P.knows(w, r, P.DRIVER)
	w:advance(5)
	-- from here on the rider's channels reach nobody (another layer): what they learn comes by whisper
	w:splitChannel(r, "alone")
	P.open(w, d2)
	P.idle(w, 60)
	P.answer(w, r)
	r:clickText(r.W.PlaceLabel(PLACE)) -- the tile
	w:advance(1)
	P.clickWords(r, "Summon me", "WuberRequestButton")
	w:advance(0.3)
	eq(r.W.Booking.State().place, PLACE, "booked")
	P.finish(w, d2, r, 11000, 5)
	eq(r.player.money, 489000, "1g 10s")
	P.idle(w, 20)
end, "D 4, Q 4, Z 2, R, A, S:arrived, S:paid, T", nil, {
	{ "the search does not see that Where to? is up", "Net/RingRider.lua", "if shown and shown(f) then out = ui end", "" },
})
