-- Tests for the 2.8.1 Settings toggle "ballerShades" (BALLER MODE shades over head).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setupArrivedRide(rider, driverName, price)
	price = price or 5000
	local W = rider.W
	W.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or W.Now()
	W.ride = {
		id = "balset1",
		driver = driverName,
		addr = driverName,
		driverKey = W.Key(driverName),
		service = driverName,
		dest = "Undercity",
		price = price,
		state = "arrived",
		at = wall,
		acceptedAt = wall - 60,
		arrivedAt = wall - 5,
	}
	W.Fire("RIDE", W.ride)
	return W.ride
end

test("baller_shades_setting: default true and InitDB boolean guard", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	eq(W.DEFAULTS.ballerShades, true, "DEFAULTS.ballerShades is true")
	eq(W.db.ballerShades, true, "db.ballerShades defaults to true")

	W.db.ballerShades = "yes"
	W.InitDB()
	eq(W.db.ballerShades, true, "InitDB resets non-boolean ballerShades to true")

	W.db.ballerShades = false
	W.InitDB()
	eq(W.db.ballerShades, false, "InitDB preserves explicit false")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller_shades_setting: toggling off drops own shades, keeps others, toggling on restores own", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local P = W.Plates
	ok(P and type(P.BallerSweep) == "function", "Plates.BallerSweep exists")

	local myName = W.UnitName("player") or TESTCHAR
	local myKey = W.myKey or W.Key(myName)
	local otherKey = W.Key(BOB)

	local plate1 = r.env.CreateFrame("Frame", "TestBallerPlateSelf", r.env.UIParent)
	local plate2 = r.env.CreateFrame("Frame", "TestBallerPlateOther", r.env.UIParent)
	local origGetPlate = r.env.C_NamePlate and r.env.C_NamePlate.GetNamePlateForUnit
	local origUnitName = r.env.UnitName
	local origUnitIsPlayer = r.env.UnitIsPlayer
	r.env.C_NamePlate = r.env.C_NamePlate or {}
	r.env.C_NamePlate.GetNamePlateForUnit = function(u)
		if u == "nameplate1" then return plate1 end
		if u == "nameplate2" then return plate2 end
		return origGetPlate and origGetPlate(u) or nil
	end
	r.env.UnitName = function(u)
		if u == "nameplate1" then return myName end
		if u == "nameplate2" then return BOB end
		return origUnitName and origUnitName(u) or nil
	end
	r.env.UnitIsPlayer = function(u)
		if u == "nameplate1" or u == "nameplate2" then return true end
		return origUnitIsPlayer and origUnitIsPlayer(u) or false
	end

	W.db.plates = true
	W.db.ballerShades = true
	W.BallerMark(myKey, "1")
	W.BallerMark(otherKey, "1")
	P.BallerSweep()

	ok(P.BallerHolder("nameplate1") ~= nil, "own shades shown when ballerShades is true")
	ok(P.BallerHolder("nameplate2") ~= nil, "other player's shades shown")

	-- Toggle off via SETTINGS event
	W.db.ballerShades = false
	W.Fire("SETTINGS", "ballerShades")
	eq(P.BallerHolder("nameplate1"), nil, "own shades dropped when ballerShades toggled off")
	ok(P.BallerHolder("nameplate2") ~= nil, "other player's shades remain when own toggled off")

	-- Sweep again while off: own shades stay hidden
	P.BallerSweep()
	eq(P.BallerHolder("nameplate1"), nil, "own shades stay hidden on sweep while off")

	-- Toggle back on via SETTINGS event
	W.db.ballerShades = true
	W.Fire("SETTINGS", "ballerShades")
	ok(P.BallerHolder("nameplate1") ~= nil, "own shades restored when ballerShades toggled back on")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("baller_shades_setting: off skips local mark and channel U broadcast, keeps driver whisper", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W

	local marks, chanU, whisperU = {}, {}, {}
	local origMark, origChan, origSendTo = W.BallerMark, W.SendChannel, W.SendTo
	W.BallerMark = function(k, f) marks[#marks + 1] = { k = k, f = f }; return true end
	W.SendChannel = function(t, id, f)
		if t == "U" then chanU[#chanU + 1] = { id = id, f = f } end
		return origChan and origChan(t, id, f) or true
	end
	W.SendTo = function(addr, t, id, f)
		if t == "U" then whisperU[#whisperU + 1] = { addr = addr, id = id, f = f } end
		return origSendTo and origSendTo(addr, t, id, f) or true
	end

	-- With ballerShades = false: SetBaller(true) skips BallerMark and SendChannel("U"), keeps SendTo
	W.db.ballerShades = false
	setupArrivedRide(r, BOB, 5000)
	local okOn, isOn = W.SetBaller(true)
	eq(okOn, true, "SetBaller(true) succeeds when shades off")
	eq(isOn, true, "BALLER MODE is on when shades off")
	eq(#marks, 0, "BallerMark skipped when ballerShades is false")
	eq(#chanU, 0, "SendChannel('U') skipped when ballerShades is false")
	eq(#whisperU, 1, "driver still gets whisper 'U'")
	eq(whisperU[1].f, "1", "whisper flag is '1'")

	-- With ballerShades = true: SetBaller(true) marks locally and broadcasts channel "U"
	marks, chanU, whisperU = {}, {}, {}
	W.db.ballerShades = true
	setupArrivedRide(r, BOB, 5000)
	okOn, isOn = W.SetBaller(true)
	eq(okOn, true, "SetBaller(true) succeeds when shades on")
	eq(isOn, true, "BALLER MODE is on when shades on")
	eq(#marks, 1, "BallerMark called when ballerShades is true")
	eq(#chanU, 1, "SendChannel('U') called when ballerShades is true")
	eq(#whisperU, 1, "driver gets whisper 'U'")

	W.BallerMark, W.SendChannel, W.SendTo = origMark, origChan, origSendTo
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
