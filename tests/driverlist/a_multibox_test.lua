-- Driver list, Build A: two game windows (tests/multibox/mb.lua): a driver with a note, a rider who sees it.
-- Loaded by tests/run.lua with its helper table T (tests/driverlist/ is found by name, no line needed there).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local M = dofile(T.dir .. "/multibox/mb.lua")(T)
local ANA = T.ANA

test("driver list A two windows: window 1 drives with a note, window 2 sees the row with the note", function()
	local w, cs = M.windows({ ANITA, ANA })
	local one, two = cs[1], cs[2]
	one.W.Char().driverNote = "Free for guildies"
	w:advance(90)
	local d = two.W.drivers["anita lift"]
	ok(d, "window 2 hears window 1 as a driver")
	eq(d.note, "Free for guildies", "with its note")
	eq(one.W.DriverList.Note(), "Free for guildies", "window 1 reports its own note")
	eq(two.W.DriverList.Sorted("price")[1].note, "Free for guildies", "and the sorted list carries it")
	one.W.Char().driverNote = nil
	w:advance(90)
	eq(two.W.drivers["anita lift"].note, nil, "the note removed: the next beacon clears it")
	T.clean(w)
end)

test("driver list A two windows: an older driver (no field 23) is listed without a note", function()
	local w, cs = M.windows({ ANITA, ANA })
	local two = cs[2]
	w:inject("Old Timer", table.concat({ "D", "1", "Orgrimmar", "1454", "500", "500", "5000", "", "open", "1", "4", "", "2.3.4", "", "0", "1", "", "1", "", "", "", "", "45", "7" }, "~"), "CHANNEL")
	w:advance(1)
	local d = two.W.drivers["old timer"]
	ok(d, "listed")
	eq(d.note, nil, "no note")
	eq(d.avgSummon, 45, "the rest of the 22 fields read as before")
	T.clean(w)
end)
