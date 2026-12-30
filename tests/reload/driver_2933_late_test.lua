-- The /reload proof: a driver with Wuber 2.9.33 replaces the addon's folder with this tree and types /reload in the middle of a ride, at
-- every moment of it from the portal on; then the ride goes on to the end (tests/lib/reload_ride.lua, docs/RELOAD-PROOF.md).
local T = ...
dofile(T.dir .. "/lib/reload_ride.lua")(T).tests("2.9.33", "driver", "late")
