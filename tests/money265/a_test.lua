-- Money 265, group A: a driver who asks for nothing.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DRIVER, RIDER = "Ana Smith", "Wuber TestCharacter"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function scene()
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK" })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local s = { w = w, d = d, r = r, accepts = {} }
	local accept = d.W.AcceptRequest
	d.W.AcceptRequest = function(...)
		s.accepts[#s.accepts + 1] = { ... }
		return accept(...)
	end
	d.W.Drive.SetOpen(true)
	w:advance(8)
	return s
end

-- The shape a 2.6.5 driver sends for a covered fare (A with price 0), sent raw by the driver
-- window: a rider of any version must take it without trouble (2.6.4 clamps it to the lowest fare;
-- 2.6.5 shows a free ride). Run on both versions.
test("money 265: a rider takes a covered-fare quote of 0 from a driver without error", function()
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK" })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	d.W.AcceptRequest = function(id, eta, buyer)
		return d.W.SendTo(RIDER, "A", id, 0, 5)
	end
	d.W.Drive.SetOpen(true)
	w:advance(8)
	ok(r.W.RequestRide(key(DRIVER)), "requested")
	w:advance(9)
	local ride = r.W.ride
	ok(ride and r.W.RideActive(), "the ride is on")
	local p = ride and tonumber(ride.price)
	ok(p == 0 or p == r.W.MIN_PRICE, "the quote is a free ride or the lowest fare, got " .. tostring(p))
	T.clean(w)
end)
