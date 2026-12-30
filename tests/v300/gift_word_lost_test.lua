-- 3.0.0: a ride given away after the rider has landed, and the one message that tells them is lost: they still read the fare. As they open
-- the trade to pay it their Wuber is told again, before any gold is in it. Who knows of the gift hears nothing more.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

-- the rider has landed, and the driver gives the ride away. lose: how many of the words about it do not get through
local function given(lose)
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	P.open(w, d)
	r.W.db.autoLeave = false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	local words, real = { n = 0 }, w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		if client == d and prefix == "WUBER" and text:find("^S~.*~gift") then
			words.n = words.n + 1
			if words.n <= lose then return 0 end
		end
		return real(self, client, prefix, text, ...)
	end
	ok(d.W.Drive.GiftRide(P.row(d, P.RIDER), true), "the driver's click on Gift")
	w:advance(d.W.Drive.GIFT_UNDO + 1.5)
	eq(words.n, 1, "control: the rider is told once")
	return w, d, r, words
end
local function due(r) return r.W.FareDue and r.W.FareDue() or (r.W.ride.gifted and 0 or r.W.ride.price) end

test("v300 gift after landing, the word lost: opening the trade brings it again", function()
	local w, d, r, words = given(1)
	ok(not r.W.ride.gifted, "control: the rider knows nothing of it")
	ok(w:openTrade(r, d), "the rider opens the trade to pay")
	w:advance(1)
	eq(words.n, 2, "told again")
	ok(r.W.ride.gifted, "now they know")
	T.clean(w)
end)

test("v300 gift after landing: a trade opened later is theirs, and once a ride is enough", function()
	local w, d, r, words = given(1)
	for i = 1, 3 do
		ok(w:openTrade(r, d), "trade " .. i)
		w:advance(1)
		if r.player.trade then w:tradeCancel(r.player) end
		w:advance(3)
	end
	eq(words.n, 2, "told again once")
	T.clean(w)
end)
