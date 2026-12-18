-- Proof tests for Wuber 2.8.1 review fixes #5, #6, #7:
--   #5 Drive/Button.lua: windowBox() must not mutate settled state.winBox in place.
--   #6 Drive/Places.lua: DRIVE_STATIONS must invalidate DR.Stations() solo cache.
--   #7 Net/Beacons.lua: error inside tickBeacon() must not leave tickBOn stuck true.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local BOB = T.BOB

test("review_fixes_281: #5 windowBox does not mutate settled state.winBox before settle", function()
	local w = T.newWorld()
	local d = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.settle(w)
	local W = d.W
	local DR = W.Drive
	local B = DR.Button
	local state = W.Mod("Drive.Cast").state
	local frame = d.env.WuberFrame
	ok(frame ~= nil, "WuberFrame exists")
	frame:Show()
	local l, r, bt, tp = 100, 420, 100, 700
	frame.GetLeft = function() return l end
	frame.GetRight = function() return r end
	frame.GetBottom = function() return bt end
	frame.GetTop = function() return tp end
	frame.GetEffectiveScale = function() return 1 end
	d.env.UIParent.GetEffectiveScale = function() return 1 end
	state.winBox, state.winKey, state.winSeen = nil, nil, nil
	B.Place()
	ok(type(state.winBox) == "table", "state.winBox settled on first Place")
	local a1, a2, a3, a4 = state.winBox[1], state.winBox[2], state.winBox[3], state.winBox[4]
	ok(a1 and a2 and a3 and a4, "state.winBox has 4 coordinates")

	-- Move WuberFrame and let a single settleWindow(false) tick run (every 4th 0.25s tick, or while dragging):
	-- it records state.winSeen and returns false without settling.
	state.dragging = true
	l, r, bt, tp = 300, 620, 180, 780
	w:advance(0.26)
	state.dragging = false
	eq(state.winBox[1], a1, "state.winBox[1] unchanged before settle")
	eq(state.winBox[2], a2, "state.winBox[2] unchanged before settle")
	eq(state.winBox[3], a3, "state.winBox[3] unchanged before settle")
	eq(state.winBox[4], a4, "state.winBox[4] unchanged before settle")
end)

test("review_fixes_281: #6 solo DRIVE_STATIONS updates DR.Stations()", function()
	local w = T.newWorld()
	local d = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.settle(w)
	local W = d.W
	local DR = W.Drive
	ok(type(DR) == "table" and type(DR.Stations) == "function", "DR.Stations exists")
	DR.units = {}
	local ch = DR.char()
	ch.captain = ""
	ch.summoners = { "LockA" }
	DR.PlaceOf = function() return "Orgrimmar", 1454 end
	local first = DR.Stations()
	ok(type(first) == "table" and #first >= 1, "first DR.Stations() returns a station")

	-- Swap summoner name with same list length so sumN is unchanged.
	ch.summoners = { W.myName }
	local calls = 0
	local origWork = DR.WorkStations
	DR.WorkStations = function()
		calls = calls + 1
		return origWork()
	end
	W.Fire("DRIVE_STATIONS")
	local second = DR.Stations()
	DR.WorkStations = origWork
	eq(calls, 1, "DRIVE_STATIONS invalidates solo cache and recomputes DR.Stations()")
	ok(type(second) == "table" and #second >= 1 and second ~= first, "solo cache returns fresh table after DRIVE_STATIONS")
end)

test("review_fixes_281: #7 error in W.TickAnnounce resets tickBOn", function()
	local w = T.newWorld()
	local d = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.settle(w)
	local W = d.W
	local B = W.Mod("Net.Beacons")
	local origEngine = W.engine
	local origAnnounce = W.TickAnnounce
	local fakeBeacon = { dest = "Orgrimmar", mapID = 1454, x = 0.5, y = 0.5, price = 10000, service = BOB, state = "open" }
	local driving = true
	W.engine = { beacon = function() return driving and fakeBeacon or nil end }
	W.TickAnnounce = function() error("boom in TickAnnounce", 0) end

	local okCall, err = pcall(B.tickBeacon)
	eq(okCall, false, "tickBeacon re-raises the error")
	ok(tostring(err):find("boom in TickAnnounce", 1, true) ~= nil, "original error preserved")

	-- Restore TickAnnounce and close the driver beacon.
	W.TickAnnounce = origAnnounce
	driving = false
	eq(W.BeaconFor(nil), nil, "BeaconFor returns nil after error and close (tickBOn not stuck)")
	W.engine = origEngine
end)
