-- The proof goes red on copies that lose what was saved, or say nothing (tests/lib/reload_broken.lua, docs/RELOAD-PROOF.md).
local T = ...
local test, ok = T.test, T.ok
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local B = dofile(T.dir .. "/lib/reload_broken.lua")(T)
local Old = Ride.Old

local function copy(path, from, to) return Old.copy({ [path] = Old.changed(path, from, to) }) end

-- (once the rider has landed nothing is lost without the list: the driver's Wuber finds him in the group and takes the gold)
test("reload broken: a driver whose list is not restored is caught in the middle of the ride", function()
	B.red({ who = "driver", at = "group", dir = copy("Drive/Core.lua", "local function restore()\n", "local function restore()\n\tif true then return end\n") }, "never happened")
end)

test("reload broken: a rider whose ride is not restored is caught in the middle of the ride", function()
	B.red({ who = "rider", at = "group", dir = copy("Net/Rides.lua", "local function restoreRide()\n", "local function restoreRide()\n\tif true then return end\n") }, "never happened")
end)

test("reload broken: a restart message that never comes is caught by any ride with a missing file", function()
	local dir = copy("UI/Commands.lua", "\tlocal missing = W.MissingParts()\n", "\tlocal missing = {}\n")
	local good, err = pcall(Ride.play, { from = "2.9.0", who = "rider", at = "group", dir = dir })
	ok(not good and tostring(err):find("was never told to restart the game", 1, true), "caught: " .. tostring(err))
end)
