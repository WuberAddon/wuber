-- The /reload proof: the ride is called off after the driver updated. The invisible Cancel button is live again, the driver's list
-- lets the rider go, nobody is summoned and nothing is paid (tests/lib/reload_ride.lua).
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
for _, from in ipairs(Ride.Old.versions) do
	for _, at in ipairs(from == "2.9.0" and { "asking", "queued", "invited", "group" } or { "asking", "group" }) do
		local o = { from = from, who = "driver", at = at, cancel = true }
		T.test(Ride.name(o) .. "; then the rider cancels", function() Ride.play(o) end)
	end
end
