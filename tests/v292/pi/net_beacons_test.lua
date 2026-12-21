-- 20261219-024542-H-Wuber-Net-Beacons-lua
local T = ...
local test, eq = T.test, T.eq

test("pitrickle Net.Beacons: normaliseBeacon drops ahead when 0, out of range, or not open", function()
	local w = T.newWorld()
	local d = w:addClient("Anita Lift", { spot = "Ratchet", class = "WARLOCK" })

	d.W.SetEngine({
		name = "Test Driver",
		beacon = function()
			return { dest = "Ratchet", price = 500, service = "Summon", state = "open", seats = 3, ahead = 0 }
		end,
	})
	eq(d.W.DriverBeacon().ahead, nil, "ahead = 0 is normalised to nil")

	d.W.SetEngine({
		name = "Test Driver",
		beacon = function()
			return { dest = "Ratchet", price = 500, service = "Summon", state = "open", seats = 3, ahead = 5 }
		end,
	})
	eq(d.W.DriverBeacon().ahead, nil, "ahead outside 1..2 is normalised to nil")

	d.W.SetEngine({
		name = "Test Driver",
		beacon = function()
			return { dest = "Ratchet", price = 500, service = "Summon", state = "busy", seats = 3, ahead = 1 }
		end,
	})
	eq(d.W.DriverBeacon().ahead, nil, "ahead while not open is normalised to nil")

	d.W.SetEngine({
		name = "Test Driver",
		beacon = function()
			return { dest = "Ratchet", price = 500, service = "Summon", state = "open", seats = 3, ahead = 2 }
		end,
	})
	eq(d.W.DriverBeacon().ahead, 2, "valid ahead (1 or 2 while open) is kept")

	T.clean(w)
end)
