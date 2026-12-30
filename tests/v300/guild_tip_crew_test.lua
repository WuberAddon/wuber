-- 3.0.0: a guild ride on the house: gold the rider gives another Warlock of the crew is a present. No window shows them as short.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, ANA, BEA, HOME = G.DAN, G.LOCK, G.BEA, G.HOME

local function crew()
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [G.key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == ANA and "" or ANA, wizard = true,
			frontDoor = true, price = G.FARE } } } }
	end
	local a = w:addClient(ANA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(ANA, BEA), version = G.VER })
	local b = w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(BEA, ANA), version = G.VER })
	local r = w:addClient(DAN, { spot = G.FAR, class = "MAGE", money = 1000000, version = G.VER })
	r.W.Char().frontDoor = true
	w:player(ANA).guild, w:player(DAN).guild = G.OURS, G.OURS
	w:group({ ANA, BEA })
	w:advance(15)
	a.W.Drive.SetOpen(true)
	w:advance(4)
	a.W.Drive.SetOpt("guildHouse", true)
	w:advance(8)
	ok(r.W.RequestRide(G.key(ANA)), "booked")
	w:advance(6)
	if not r.W.InGroup() and w:player(DAN).pendingInvite then r.env.AcceptGroup() w:advance(2) end
	b.W.Drive.Do("CAST", DAN)
	b.W.Drive.Do("END", DAN, "1")
	w:advance(3)
	return w, a, b
end
local function row(c) return c.W.Drive.customers[G.key(DAN)] end

for _, landed in ipairs({ true, false }) do
	test("v300 guild ride: a small present given " .. (landed and "after" or "before") .. " landing is not a fare that is short, in both windows", function()
		local w, a, b = crew()
		if landed then w:move(DAN, HOME) w:advance(6) end
		ok(row(b) and row(b).gifted, "control: Bea's window knows the ride is free")
		b.W.Drive.Do("PAID", DAN, 1000)
		w:advance(1)
		for _, c in ipairs({ a, b }) do
			local x = row(c)
			ok(x and not x.short, c.player.name .. ": not short")
			if landed then ok(x.state == "paid" or x.state == "done", c.player.name .. ": the ride is settled: " .. x.state) end
		end
		T.clean(w)
	end)
end
