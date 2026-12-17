-- Two Warlocks in one crew, whole shifts with real addon copies (tests/lib/crew_shift.lua): a few seeds in every game the real one
-- could be. The big run is tools/crew-shift.lua. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Shift = dofile(T.H.root .. "/tests/lib/crew_shift.lua")(T.H)

local function kept(o, name)
	local s = Shift.run(o)
	eq(Shift.problemText(s), "", name .. ": " .. Shift.line(s))
	return s
end

test("crew shift: two Warlocks, two clickers, six riders: the idle Warlock takes the next rider instead of reading CLICK THE PORTAL", function()
	local s = kept({ seed = 1, game = "both", next = true, faults = false }, "calm shift")
	ok((s.overlaps or 0) > 0, "two portals were up at once")
end)
