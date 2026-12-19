local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pi282 Drive.Kitchen clears held phase when state reverts to last sent", function()
	local w = T.newWorld()
	local ana = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK" })
	local W = ana.W
	local DR = W.Drive

	local sent = {}
	DR.NetDriver = function() return true end
	DR.DangerLevel = function() return 0 end
	W.SendRitual = function(ride, buyer, phase, tapped, need, caster, danger)
		sent[#sent + 1] = { ride = ride, buyer = buyer, phase = phase, tapped = tapped }
	end

	local c = { wuberRide = "ride1", wuberBuyer = "Testchar", wuberVer = "2.5.2" }

	eq(DR.KitchenSend(c, "q"), true, "initial q sent")
	eq(#sent, 1, "one send so far")
	eq(sent[1].phase, "q", "first phase is q")

	w:advance(0.2)
	eq(DR.KitchenSend(c, "w"), "held", "w is held during gap")

	w:advance(0.2)
	DR.KitchenSend(c, "q")

	w:advance(2)
	eq(#sent, 1, "no stale held w sent after reverting to q")
	eq(sent[#sent].phase, "q", "rider still sees q")

	T.clean(w)
end)
