-- 3.0.0: a rider books, and the request itself is lost: only the chat line of their Wuber reaches the driver, who invites them for it.
-- Their cancel does arrive. It is about that row, so they are not summoned any more; a cancel that is about nothing here changes nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

-- a request whose R never arrives. lose: false = it does
local function booked(lose)
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	r.W.db.autoLeave = false
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	local real = w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		if lose and client == r and prefix == "WUBER" and text:find("^R~") then return 0 end
		return real(self, client, prefix, text, ...)
	end
	P.request(w, r, P.DRIVER)
	P.wait(w, 40, "in the group", function() return P.rowState(d, P.RIDER) == "joined" end)
	eq(P.row(d, P.RIDER).wuberRide == nil, lose, "control: the request itself is lost: " .. tostring(lose))
	return w, d, r
end
local function says(w, r, id) ok(r.W.SendTo(P.DRIVER, "C", id), "sent") w:advance(3) end

test("v300 the request was lost, the cancel arrives: off the list, and no Soul Shard for them", function()
	local w, d, r = booked(true)
	local shards = d.player.shards
	w:enterCombat(r)
	r:clickText("^Cancel ride$", { pattern = true })
	w:advance(3)
	eq(r.player.group ~= nil, true, "control: still in the group, for they fight")
	eq(P.row(d, P.RIDER), nil, "off the list")
	eq(d.W.Drive.NextSummon(), nil, "nobody to summon")
	eq(d.player.shards, shards, "no shard")
	w:leaveCombat(r)
	T.clean(w)
end)

test("v300 the request was lost, and they cancel during the cast: the summon goes on, but not a second one", function()
	local w, d, r = booked(true)
	P.cast(w, d, P.RIDER)
	says(w, r, r.W.ride.id)
	eq(P.rowState(d, P.RIDER), "summoning", "the cast goes on")
	eq(P.row(d, P.RIDER).cancelled, "app", "known as called off")
	T.clean(w)
end)

test("v300 a cancel for some other ride takes nobody off", function()
	local w, d, r = booked(false)
	says(w, r, "QqWwEe")
	eq(P.rowState(d, P.RIDER), "joined", "the ride they have here stands")
	T.clean(w)
end)

test("v300 a cancel for a ride nobody here knows leaves who asked by hand on the list", function()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	w:whisper(r, P.DRIVER, "summon to Ratchet pls")
	P.wait(w, 40, "on the list", function() return P.row(d, P.RIDER) end)
	says(w, r, "QqWwEe")
	ok(P.row(d, P.RIDER), "still there")
	T.clean(w)
end)
