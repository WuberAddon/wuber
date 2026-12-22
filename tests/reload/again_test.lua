-- The /reload proof: the player does what the message says. In the middle of the ride he updates, types /reload, plays on for some seconds,
-- leaves the game and comes back, and now every file is there: the ride has to be read back a second time (tests/lib/reload_ride.lua).
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
for _, o in ipairs({ { who = "rider", at = "group" }, { who = "driver", at = "group" }, { who = "rider", at = "landed" }, { who = "driver", at = "landed" },
	{ who = "rider", at = "queued" }, { who = "driver", at = "queued" } }) do
	o.from, o.restart = "2.9.0", true
	T.test(Ride.name(o) .. "; then he restarts the game", function() Ride.play(o) end)
end
