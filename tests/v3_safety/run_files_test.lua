-- tests/run.lua --files=a,b and tools/tests-for.lua: a run of a few parts runs every test of them, and every test file is known.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ROOT = T.dir .. "/.."
local LUA = (os.getenv("WUBER_LUA") or (arg and arg[-1]) or "lua5.1"):gsub("\\", "/")
local WINDOWS = package.config:sub(1, 1) == "\\"

-- (the run the first test below starts: this part loads another listed part, and has a test after that)
if os.getenv("WUBER_RUN_FILES_PROBE") == "1" then -- (a switch of its own: the safety list counts the real tests below)
	local spy = setmetatable({ test = function() end, pending = function() end }, { __index = T })
	assert(loadfile(T.dir .. "/attacks/ask_test.lua"))(spy)
	test("run files: a test after another part was loaded", function() end)
	return
end

local function lua(args, ...)
	local env = ""
	for _, e in ipairs({ ... }) do env = env .. (WINDOWS and ('set "' .. e .. '" && ') or (e .. " ")) end
	local cmd = 'cd "' .. ROOT .. '" && ' .. env .. '"' .. LUA .. '" ' .. args .. " 2>&1"
	local p = assert(io.popen(cmd))
	local out = p:read("*a")
	p:close()
	return out
end

test("run files: a part that loads another listed part keeps its own later tests", function()
	local out = lua("tests/run.lua --files=v3_safety/run_files_test,attacks/ask_test", "WUBER_LIST_PARTS=1", "WUBER_RUN_FILES_PROBE=1")
	ok(out:find("PART\tv3_safety/run_files_test\trun files: a test after another part was loaded", 1, true),
		"the test after it is still this part's: " .. out:sub(1, 600))
	ok(out:find("PART\tattacks/ask_test\t", 1, true), "and the other part has its own")
end)

test("run files: tests-for knows the test files run.lua finds by itself, and what a part's shots need", function()
	local function names(...) return lua("tools/tests-for.lua --quiet " .. table.concat({ ... }, " ")):gsub("%s+$", "") end
	eq(names("tests/v3_safety/run_files_test.lua"), "tests: --files=v3_safety/run_files_test", "a new part's folder")
	eq(names("tests/leave/crew_ride_test.lua"), "tests: --files=leave/crew_ride_test", "an older folder in no list")
	eq(names("tests/v3_slots/tour.lua"), "tests: --files=v3_safety/tour_test", "a part's shots")
	ok(names("tests/v3_slots/nothing_here.lua"):find("full suite", 1, true), "a file that is no test asks for everything")
	ok(names("Wuber/UI/Bird.lua"):find("v3_bird/", 1, true), "a file of the addon brings the part's own folder")
end)
