-- tests/v3_joiner/retired_test.lua: tests/lib/retired.lua and its place in tests/run.lua. An old test may only be left out of a
-- run when its file is gone AND a version 3 part said so.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("v3 retired tests: only a file that is gone and named in a part's list is left out", function()
	local retired = assert(loadfile(T.dir .. "/lib/retired.lua"))()
	local here = T.dir .. "/v3_joiner/lists"
	local live = retired(here, function() return { here .. "/ui", here .. "/v3_cards", here .. "/v3_done", here .. "/v3_none" } end)
	local got = live({ "ui/there_named_test", "ui/gone_named_test", "ui/gone_silent_test", "ui/gone_no_reason_test", "ui/gone_wrong_place_test" })
	eq(table.concat(got, ","), "ui/there_named_test,ui/gone_silent_test,ui/gone_no_reason_test,ui/gone_wrong_place_test",
		"still in the run: the file that is there, and those missing without a word (they stop the run)")
end)

test("v3 retired tests: every list of named test files in run.lua goes through it", function()
	ok(type(H.live) == "function", "run.lua made H.live")
	local text = T.readFile(T.dir .. "/run.lua")
	for list, body in text:gmatch("\nfor _, part in ipairs%((.-)%) do\n(.-)\nend") do
		if body:find("assert(loadfile(dir", 1, true) then
			eq(list:sub(1, 7), "H.live(", "a list that stops on a missing file: " .. list:sub(1, 60))
		end
	end
end)
