local T = ...
local test, eq = T.test, T.eq

local function world()
	local W, w = T.contract("Drive.Cut", "tests/drive/cut_test.lua", {})
	W.VERSION = "2.3.0"
	W.Drive.Selling = function() return true end
	return W, w
end

test("pitrickle reload after logging an overwritten shift does not log it twice", function()
	local W1, w1 = world()
	W1.db.drive.log.shift = {
		start = 5000,
		seen = 5000,
		cut = {
			since = 100,
			gold = 70000,
			casts = { anita = 2 },
			clicks = { testchar = 3 },
			names = { anita = "Anita Lift", testchar = "Testchar" },
		},
	}
	W1.Drive.CutTick()
	eq(#W1.Drive.CutLog(), 1, "old shift logged once")

	-- simulate /reload before any cast/click/payment in the new shift
	local W2, w2 = world()
	W2.db.drive.log = W1.db.drive.log
	W2.Drive.CutTick()
	eq(#W2.Drive.CutLog(), 1, "old shift not logged a second time after reload")

	T.clean(w2)
	T.clean(w1)
end)
