-- The /reload proof with a slow /reload: 8 s without a window (9 s were recorded), and everything the other side sends meanwhile is
-- lost. Whether the game loses it or hands it over afterwards nobody knows (docs/RELOAD-PROOF.md); this is the worse case.
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local function play(o)
	o.from, o.gap = "2.9.0", 8
	return Ride.name(o) .. "; 8 s of messages are lost", function() Ride.play(o) end
end

T.test(play({ who = "driver", at = "asking", deaf = true })) -- (the request message is among what is lost, the chat whisper was heard)
for _, at in ipairs({ "queued", "group", "portal", "onway", "landed" }) do T.test(play({ who = "driver", at = at })) end

-- The rider left the group while the driver's window was reloading: the paid row comes back as one who has left, for the thanks
-- (Drive/Core.lua restore). Ride.play's end asks for one trade, the fare once in the earnings, one line in the log and one trip.
local name, body = play({ who = "driver", at = "paid" })
T.test(name, body)
name, body = play({ who = "driver", at = "paid", noThanks = true })
T.test(name .. ", all but the driver's thank-you", body)
