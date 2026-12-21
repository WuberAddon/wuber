local T = ...
local test, eq = T.test, T.eq

test("pitrickle Drive.Kitchen respects 1.5s gap after immediate f while timer is pending", function()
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

	local c = { wuberRide = "ride1", wuberBuyer = "Testchar", wuberVer = "2.5.2", helps = { a = true } }

	eq(DR.KitchenSend(c, "q"), true, "initial q sent at t=0")
	w:advance(0.2)
	eq(DR.KitchenSend(c, "t"), "held", "t held at t=0.2; timer fires at t=1.51")

	w:advance(0.8) -- t=1.0
	eq(DR.KitchenSend(c, "f"), true, "f sent immediately at t=1.0, resetting gap")

	w:advance(0.2) -- t=1.2
	eq(DR.KitchenSend(c, "h"), "held", "h held at t=1.2; must not go before t=2.5")

	w:advance(0.4) -- t=1.6 (old timer fired at t=1.51, only 0.51s after f)
	eq(#sent, 2, "h must not be sent before 1.5s after f")

	w:advance(1.5) -- t=3.1
	eq(#sent, 3, "h is sent once the full gap after f passes")
	eq(sent[3].phase, "h", "latest held phase is h")

	T.clean(w)
end)
