local T = ...
local test, eq = T.test, T.eq

test("pitrickle handPaid cleared when row drops below paid before being counted", function()
	local w = T.newWorld()
	local driver = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(10)
	local W, DR = driver.W, driver.W.Drive

	local row = { name = "Anita Lift", state = "queued", price = 50000 }
	local origFind = DR.Find
	DR.Find = function(name)
		if name == "Anita Lift" then return row end
		return origFind and origFind(name)
	end

	-- Hand-mark a payment before the row reaches "paid" (counted[row] is still nil)
	W.Fire("DRIVE_PAID", "Anita Lift", 50000, 0, nil, true, "m", 50000)
	local ever1 = DR.Stats()
	eq(ever1.copper, 50000, "hand mark counted 5g")

	-- Row transitions back below "paid" without ever having been counted
	row.state = "queued"
	W.Fire("DRIVE_STATE", row, "summoned")

	-- Later, the same row pays 5g by trade for a new ride
	W.Fire("DRIVE_PAID", "Anita Lift", 50000, 0, nil, true, "t", 50000)
	local ever2 = DR.Stats()
	eq(ever2.copper, 100000, "new trade ride after reset counts its full 5g")

	DR.Find = origFind
	T.clean(w)
end)
