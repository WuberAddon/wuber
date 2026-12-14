-- Tests of tools/stub-report.lua: the warning-only count of tests that replace one of Wuber's own functions.
-- A test that sets W.Faction to a function returning "Horde" (the real one says "H") proves nothing about the
-- addon; the report makes such stubs visible. It never changes a gate's result.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function lib() return assert(loadfile(T.dir .. "/../tools/stub-report.lua"))("--lib") end
local function scan(lines) return lib().scan(table.concat(lines, "\n")) end
local function names(list)
	local out = {}
	for _, s in ipairs(list) do out[#out + 1] = s.line .. ":" .. s.name .. (s.explained and "+" or "") end
	return table.concat(out, " ")
end

test("stub report: finds functions put under the addon table, however the test reaches it", function()
	local r = scan({
		"W.Faction = function() return 'Horde' end",
		"r.W.UI.Open = function() end",
		"c.W.X=function(a) return a end",
		"function d.W.Drive.Go() end",
		"local DR = a.W.Drive",
		"DR.Button = function() end",
		"clients[2].W.Y = function() end",
	})
	eq(names(r.stubs), "1:W.Faction 2:r.W.UI.Open 3:c.W.X 4:d.W.Drive.Go 6:DR.Button 7:W.Y")
	eq(#r.env, 0)
end)

test("stub report: the game's API is listed apart", function()
	local r = scan({ "env.GetTime = function() return 1 end", "c.env.C_Map.GetBestMapForUnit = function() end",
		"function r.env.UnitName() end" })
	eq(#r.stubs, 0)
	eq(names(r.env), "1:env.GetTime 2:c.env.C_Map.GetBestMapForUnit 3:r.env.UnitName")
end)

test("stub report: other tables, plain values, comments and strings are no stubs", function()
	local r = scan({
		"local t = {}",
		"t.f = function() end",
		"function f.GetLeft() return 1 end",
		"W.Faction = old",
		"W.Name = 'function'",
		"-- W.A = function() end",
		"local s = 'W.B = function() end'",
		"local long = [[",
		"W.C = function() end",
		"]]",
		"--[[",
		"W.D = function() end",
		"]]",
		"local functionary = 1; W.E = functionary",
		"local world = w.clock; world.f = function() end",
	})
	eq(names(r.stubs), "")
end)

test("stub report: a '-- stub:' comment on the line or the line above explains a stub", function()
	local r = scan({
		"-- stub: returns 'H' or 'A'; the fake player has no faction",
		"W.A = function() return 'H' end",
		"W.B = function() return 'H' end -- stub: returns 'H' or 'A'; the fake player has no faction",
		"W.C = function() end -- stub:",
		"-- a stub, but not said the agreed way",
		"W.D = function() end",
		"local s = '-- stub: in a string' W.E = function() end",
		"W.F = function() end -- stub: the real one returns nil; no clock in the fake",
		"W.G = function() end",
	})
	eq(names(r.stubs), "2:W.A+ 3:W.B+ 4:W.C 6:W.D 7:W.E 8:W.F+ 9:W.G")
end)

test("stub report: counts per folder, and names only the unexplained stubs a branch added", function()
	local S = lib()
	local files = {
		["tests/aa/x_test.lua"] = "W.Old = function() end\nW.New = function() end\n-- stub: says nothing; no such thing here\nW.Said = function() end\n",
		["tests/bb/y_test.lua"] = "env.GetTime = function() end\nW.Z = function() end\n",
	}
	local added = S.addedLines(table.concat({
		"diff --git a/tests/aa/x_test.lua b/tests/aa/x_test.lua",
		"--- a/tests/aa/x_test.lua",
		"+++ b/tests/aa/x_test.lua",
		"@@ -1,0 +2,3 @@ W.Old = function() end",
		"+W.New = function() end",
	}, "\n"))
	local text = table.concat(S.report({ "tests/aa/x_test.lua", "tests/bb/y_test.lua" },
		function(path) return files[path] end, added), "\n")
	ok(text:find("warning only", 1, true), text)
	ok(text:find("3 without a '-- stub:' comment, 1 with one", 1, true), text)
	ok(text:find("game API assignments: 1", 1, true), text)
	ok(text:find("tests/aa 2, tests/bb 1", 1, true), text)
	ok(text:find("added by this branch without one: 1", 1, true), text)
	ok(text:find("tests/aa/x_test.lua:2 W.New", 1, true), text)
	ok(not text:find("W.Old", 1, true), text)
end)
