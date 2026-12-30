-- The /reload proof: the driver is closed when he updates and opens afterwards, with a click on Open where it is drawn: once with an
-- advert due (the invisible advert button lies over Open) and once just after one (it does not). Then the whole ride
-- (tests/lib/reload_ride.lua, docs/RELOAD-PROOF.md).
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
for _, from in ipairs(Ride.Old.versions) do
	for _, advert in ipairs({ "due", "recent" }) do
		local o = { from = from, who = "driver", at = "closed", advert = advert }
		T.test(Ride.name(o) .. (advert == "due" and ", and an advert is due when he opens" or ", and he advertised just before"), function() Ride.play(o) end)
	end
end
