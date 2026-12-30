-- 3.0.0: "Free, or up to 1g 20s": the guild's driver is asked first, and their game has no guild list yet, so their first yes names the
-- fare. The word that it is a guild ride follows in a moment: the rider waits for it before the next driver is asked. And "Ask again".
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local ANA, JONES, HOME = G.key(G.LOCK), G.key(G.BEA), G.HOME

local function scene(late)
	local s = G.scene({ wuber = true, roster = late and "late" or nil })
	local b = s.w:addClient(G.BEA, { spot = HOME, class = "WARLOCK", shards = 10, version = G.VER })
	b.W.Char().frontDoor = true
	b.W.Char().price = 12000
	s.w:advance(12)
	b.W.Drive.SetOpen(true)
	s.w:advance(10)
	return s, b
end
local function asked(s, name)
	local n = 0
	for _, e in ipairs(T.msgs(s.w, "R", G.DAN)) do if tostring(e.target):find(name, 1, true) then n = n + 1 end end
	return n
end

test("v300 guild ride first: the driver's guild list comes a moment after their yes: the ride stays on the house", function()
	local s = scene(true)
	local W = s.r.W
	ok(W.Booking.Start(HOME, 12000, nil, 100000), "control: a booking")
	eq(W.ride.driverKey, ANA, "control: Ana is asked first")
	for _ = 1, 20 do
		s.w:advance(0.1)
		if #T.msgs(s.w, "A", G.LOCK) > 0 then break end
	end
	ok(#T.msgs(s.w, "A", G.LOCK) > 0, "control: her yes names the fare")
	s.w:advance(0.4)
	s.load()
	s.w:advance(5)
	eq(W.ride.driverKey, ANA, "still Ana's ride")
	eq(W.ride.gifted, true, "on the house")
	eq(W.ride.price, 0)
	eq(asked(s, G.BEA), 0, "nobody else was asked")
	T.clean(s.w)
end)

test("v300 guild ride first: no such word comes: the next driver is asked after two seconds", function()
	local s = scene(true)
	local W = s.r.W
	ok(W.Booking.Start(HOME, 12000, nil, 100000), "control: a booking")
	s.w:advance(5)
	eq(asked(s, G.LOCK), 1, "Ana once")
	eq(asked(s, G.BEA), 1, "then Bea")
	eq(W.ride.driverKey, JONES)
	ok((W.ride.price or 0) <= 12000, "at the fare that was read")
	T.clean(s.w)
end)

test("v300 ask again: the guild's driver gives no free rides any more: the fare is shown first, nobody is asked at once", function()
	for _, off in ipairs({ false, true }) do
		local s = G.scene({ wuber = true })
		local W = s.r.W
		W.UI.Toggle(true)
		ok(W.RequestRide(ANA, 0), "control: asked for a ride on the house")
		W.ride.state, W.ride.reason, W.ride.fareToCome = "declined", "invite", 0
		W.Fire("RIDE", W.ride)
		s.w:advance(1)
		if W.InGroup() then s.w:leave(G.DAN) s.w:advance(1) end
		local id, n = W.ride and W.ride.id, asked(s, G.LOCK)
		if off then
			s.d.W.Drive.SetOpt("guildHouse", false)
			s.w:advance(8)
			ok(not W.GuildRideWith(W.drivers[ANA]), "control: the news has come")
		end
		W.Mod("UI.Rider.Done").Acts.same(ANA)
		s.w:advance(0.5)
		if off then
			eq(asked(s, G.LOCK), n, "not asked at a fare nobody has read")
			ok(not W.RideActive(), "no ride")
		else
			ok(W.RideActive() and W.ride.id ~= id, "control: still on the house, it asks at once")
		end
		T.clean(s.w)
	end
end)
