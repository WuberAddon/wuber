-- Changed copies of this tree (tests/lib/oldwuber.lua, Old.copy) made by two test files that share one process: each in a folder of its own.
-- When they shared one, a test played the other one's broken Wuber: red or green by which files a shard happened to hold.
local T = ...
local test, ok = T.test, T.ok

test("reload copies: two test files in one process never share a copy's folder", function()
	local a = dofile(T.dir .. "/lib/oldwuber.lua")(T.H)
	local b = dofile(T.dir .. "/lib/oldwuber.lua")(T.H)
	local one, two = a.copy({ ["UI/A.lua"] = "-- a" }), b.copy({ ["UI/A.lua"] = "-- b" })
	ok(one ~= two, "both copies are in " .. tostring(one))
end)
