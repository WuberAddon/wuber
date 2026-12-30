-- The /reload proof: both players update in the same moment (tests/lib/reload_ride.lua, docs/RELOAD-PROOF.md).
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
Ride.tests("2.9.0", "both", { "asking", "group", "portal", "box", "trade", "paid" })
Ride.tests("2.9.5", "both", { "queued", "landed", "accepted" })
