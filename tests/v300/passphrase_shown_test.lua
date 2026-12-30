-- 3.0.0: "Passphrase: Violet Otter" on the ride's page, played the whole way: the driver's own setting, their beacons, two windows.
-- The rider reads it from the moment they are in the group until the summon, both read the same two words, and nobody reads
-- them of a driver who does not show them.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a rider in the group of a driver, the ride's page up; on: the driver's setting "Show ride passphrase"
local function scene(on)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	d.W.Drive.SetOpt("showPass", on)
	T.goOnline(d, { price = 10000 })
	w:advance(3)
	r.W.UI.Toggle(true)
	w:advance(1)
	ok(r.W.RequestRide(r.W.Key(d.player.name)), "asked")
	w:advance(4)
	eq(r.W.ride and r.W.ride.state, "ingroup", "control: in the group")
	return w, d, r
end
-- the two words on the rider's page, or nil
local function words(r)
	local hit = r:findText("Passphrase: ", false, true)[1]
	return hit and (hit.wuberText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")):match("^Passphrase: (%a+ %a+)\n")
end

test("passphrase: a driver who shows it: the rider reads it all the time in the group, through every beacon, the driver's own two words", function()
	local w, d, r = scene(true)
	local theirs
	for _, c in pairs(d.W.Drive.customers) do theirs = theirs or d.W.Mod("UI.Driver.Rows") and d.W.Driver.Passphrase(c) end
	ok(theirs, "the driver's own row has it")
	for i = 1, 90 do
		eq(words(r), theirs, i .. " s in the group")
		w:advance(1)
	end
	T.clean(w)
end)

test("passphrase: a driver who does not show it: the rider reads none, and it comes and goes with the driver's setting", function()
	local w, d, r = scene(false)
	for i = 1, 20 do
		eq(words(r), nil, i .. " s in the group")
		w:advance(1)
	end
	d.W.Drive.SetOpt("showPass", true)
	w:advance(20)
	ok(words(r), "switched on during the ride: it is there")
	d.W.Drive.SetOpt("showPass", false)
	w:advance(20)
	eq(words(r), nil, "and gone when it is off again")
	T.clean(w)
end)
