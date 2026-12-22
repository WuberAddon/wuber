-- The /reload proof with a slow /reload: 8 s without a window (9 s were recorded), and everything the other side sends meanwhile is
-- lost. Whether the game loses it or hands it over afterwards nobody knows (docs/RELOAD-PROOF.md); this is the worse case.
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local function play(o)
	o.from, o.gap = "2.9.0", 8
	return Ride.name(o) .. "; 8 s of messages are lost", function() Ride.play(o) end
end

T.test(play({ who = "rider", at = "asking", inviteLost = true })) -- (the invite never came: the ride ends by itself, asking again works)
for _, at in ipairs({ "queued", "group", "portal", "box", "onway", "landed" }) do T.test(play({ who = "rider", at = at })) end
