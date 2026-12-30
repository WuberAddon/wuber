-- (speed, 2.7.0, from the garage's search) The driver console's clock and combat questions are asked only when the
-- answer can matter. Every answer is the same as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("garage270 driver state: no clock or combat question that cannot matter; the same answers", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	T.openDrive(a)
	local v = D.ui.console

	local calls = { clock = 0, combat = 0 }
	local getTime, inCombat = a.env.GetTime, W.InCombat
	local fighting = false
	a.env.GetTime = function() calls.clock = calls.clock + 1 return getTime() end
	W.InCombat = function() calls.combat = calls.combat + 1 return fighting end
	local realOpen, realTonight = DR.IsOpen, DR.TonightRides
	local open = false
	DR.IsOpen = function() return open end

	-- the advert pills: "go" only while closed, "advert" only while open, neither in a fight
	local function pills()
		local go, advert, other = D.AdvertTarget("go"), D.AdvertTarget("advert"), D.AdvertTarget("nothing")
		return table.concat({ tostring(go == v.open and "go" or go), tostring(advert == v.advert and "advert" or advert), tostring(other) }, " ")
	end
	D.RefreshNow()
	calls.combat = 0
	local closed = pills()
	eq(calls.combat, 2, "closed: combat questions for the three asks (4 before)")
	eq(closed, "go nil nil", "closed: the Open pill")
	open = true
	D.RefreshNow()
	calls.combat = 0
	local opened = pills()
	eq(calls.combat, 2, "open: combat questions (4 before)")
	eq(opened, "nil advert nil", "open: the Advertise pill")
	fighting = true
	eq(pills(), "nil nil nil", "open, in a fight: none")
	open = false
	eq(pills(), "nil nil nil", "closed, in a fight: none")
	fighting = false

	-- the clock: not read while no timer and no praise is waiting
	open = true
	DR.TonightRides = function() return 3 end
	D.ClearTenMore()
	D.PraiseLine(0) -- (drops a praise line left over from opening)
	calls.clock = 0
	for _ = 1, 10 do
		D.TenMoreInfo()
		D.TenMoreTick()
		eq(D.CheckPraise(), nil, "no milestone, no praise")
		eq(D.PraiseLine(), nil, "no praise line")
	end
	eq(calls.clock, 0, "clock reads over ten idle draws (30 before)")

	-- a running timer still reads it and counts down, then says done
	ok(D.StartTenMore(), "the ten minutes start")
	local first = D.TenMoreInfo()
	eq(first.mode, "counting", "counting")
	w:advance(5)
	eq(D.TenMoreInfo().left, first.left - 5, "five seconds less")
	eq(D.TenMoreInfo(getTime() + 100000).mode, "done", "over: done")
	eq(D.TenMoreInfo().mode, "counting", "asking for later ends nothing")
	D.TenMoreTick(getTime() + 100000)
	eq(D.TenMoreInfo().mode, "done", "stays done")
	D.ClearTenMore()

	-- praise at the tenth rider: shown for its two minutes, then gone, and not twice
	DR.TonightRides = function() return 10 end
	local line = D.CheckPraise()
	ok(type(line) == "string" and line ~= "", "praise at ten")
	eq(D.CheckPraise(), nil, "only once")
	eq(D.PraiseLine(), line, "the line shows")
	w:advance(119)
	eq(D.PraiseLine(), line, "still there before two minutes")
	w:advance(2)
	eq(D.PraiseLine(), nil, "gone after two minutes")
	eq(D.PraiseLine(), nil, "and stays gone")

	a.env.GetTime, W.InCombat, DR.IsOpen, DR.TonightRides = getTime, inCombat, realOpen, realTonight
	T.clean(w)
end)
