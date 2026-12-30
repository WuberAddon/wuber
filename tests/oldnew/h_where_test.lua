-- The same messages as main: Simple mode's "Where to?" page and a driver the rider only knows from another driver's list. The
-- rider's Wuber asks that driver, so that "Summon me" is there. The page asks as well: the one place where the engine reads a
-- screen (Net/RingRider.lua, whereScreen). Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

-- lost: the driver's first answer to the rider does not arrive. (2.9.15: whoever a rider is only told of is asked by itself, before the row
-- is listed. The page asks as well, once the row is there: a driver whose answer got lost is not left to the next turn.)
local function whereTo(lost) return function(w)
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
	local send, gone = w.sendAddon, 0
	w.sendAddon = function(self, c, prefix, text, chat, to, ...)
		if lost and gone == 0 and prefix == "WUBER" and chat == "WHISPER" and c.player.name == P.SECOND and P.key(to) == P.key(P.RIDER) and text:match("^D~") then gone = 1 return 0 end
		return send(self, c, prefix, text, chat, to, ...)
	end
	P.idle(w, lost and 100 or 60)
	eq(gone, lost and 1 or 0, "setup: answers lost")
	P.answer(w, r)
	r:clickText(r.W.PlaceLabel(PLACE)) -- the tile
	w:advance(1)
	P.clickWords(r, "Summon me", "WuberRequestButton")
	w:advance(0.3)
	eq(r.W.Booking.State().place, PLACE, "booked")
	P.finish(w, d2, r, 11000, 5)
	eq(r.player.money, 489000, "1g 10s")
	P.idle(w, 20)
end end

X.same("Where to?: a driver known only from another driver's list is asked, then booked by Summon me", whereTo(false), "D 4, Q 4, Z 2, R, A, S:arrived, S:paid")
X.same("Where to?: the same, and the driver's first answer is lost: the page asks again", whereTo(true), "D 4, Q 4, Z 2, R, A, S:arrived, S:paid", nil, {
	{ "the search does not see that Where to? is up", "Net/RingRider.lua", "if shown and shown(f) then out = ui end", "" },
})
