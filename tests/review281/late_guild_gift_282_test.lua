-- 2.8.2 sweep, finding 12: a guild ride's gift (S "gift" with the note "g") that comes late, after the rider opened a
-- trade on the pay card (the ride is "paying", also after that trade is cancelled), keeps the guild ride's wait on the
-- pay card (time to tip), as it does when it comes on the pay card ("arrived"); the ride ends by itself after the wait.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setup()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local RW, DW = rider.W, driver.W
	RW.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or RW.Now()
	RW.ride = { id = "gldAbc", driver = BOB, addr = BOB, driverKey = RW.Key(BOB), service = BOB, dest = "Undercity",
		price = 5000, state = "arrived", at = wall, acceptedAt = wall - 60, arrivedAt = wall - 5 }
	RW.Fire("RIDE", RW.ride)
	rider.env.UnitName = function(u) return u == "npc" and BOB or TESTCHAR end
	w:advance(0.5)
	return w, rider, DW
end

for _, how in ipairs({ "arrived", "paying" }) do
	test("sweep282 late guild gift: heard while " .. how .. " -> the guild ride's wait, then done", function()
		local w, rider, DW = setup()
		local RW = rider.W
		if how == "paying" then
			rider:fire("TRADE_SHOW")
			w:advance(0.5)
			rider:fire("TRADE_CLOSED") -- (cancelled: the ride stays "paying")
			w:advance(0.5)
		end
		eq(RW.ride.state, how, "the ride is " .. how)
		DW.SendTo(TESTCHAR, "S", "gldAbc", "gift", "g")
		w:advance(2)
		eq(RW.ride.guildRide, true, "the guild note is heard")
		ok(RW.ride.state ~= "done", "the ride waits on the pay card for a tip (" .. tostring(RW.ride.state) .. ")")
		w:advance(100)
		eq(RW.ride.state, "done", "the wait over, the ride ends by itself")
		T.clean(w)
	end)
end
