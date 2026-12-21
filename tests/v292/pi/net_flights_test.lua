-- 20261220-080000-H-Wuber-Net-Flights-lua
local T = ...
local test, eq = T.test, T.eq

test("pitrickle W.AskFlight stops at NETK.FLY_PEER_MAX per peer", function()
	local w = T.newWorld({})
	local r = T.rider(w, "Testchar", { spot = "Ratchet" })
	T.settle(w)
	local W = r.W
	w:addBot("Anita Lift", { spot = "Gadgetzan" })
	W.FlightCost = function() return nil end

	local NETK = W.Mod("Net.Base").NETK
	local dkey = "anita lift"
	local drow = { key = dkey, name = "Anita Lift", dest = "Gadgetzan", ver = "2.7.0" }

	for i = 1, NETK.FLY_PEER_MAX do
		W.drivers[dkey] = drow
		eq(W.AskFlight(dkey), true, "ask #" .. i .. " within FLY_PEER_MAX succeeds")
		w:advance(NETK.FLY_GAP + 5)
	end

	W.drivers[dkey] = drow
	eq(W.AskFlight(dkey), false, "ask beyond FLY_PEER_MAX is refused")
	eq(W.FlyNet.count[dkey], NETK.FLY_PEER_MAX, "per-peer F count stays at FLY_PEER_MAX")
	T.clean(w)
end)
