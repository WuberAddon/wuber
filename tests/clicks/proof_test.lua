-- The click tests can go red: tests/clicks/breaks.lua. In every run: each break still fits the addon's source and names tests that exist. With WUBER_PROVE=1 (a few minutes)
-- each named test is run on the broken copy, and must fail with the words the entry gives.
local T = ...
local test, ok = T.test, T.ok
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local BREAKS = dofile(T.dir .. "/clicks/breaks.lua")

-- the tests of a file, by name, not run
local function testsOf(file)
	local out = {}
	local spy = setmetatable({ test = function(name, body) out[#out + 1] = { name = name, body = body } end }, { __index = T })
	assert(loadfile(T.dir .. "/clicks/" .. file .. "_test.lua"))(spy)
	return out
end
local files = {}
local function named(entry)
	files[entry.file] = files[entry.file] or testsOf(entry.file)
	local out = {}
	for _, start in ipairs(entry.tests) do
		local n = #out
		start = "clicks " .. start
		for _, t in ipairs(files[entry.file]) do
			if t.name:sub(1, #start) == start then out[#out + 1] = t end
		end
		ok(#out > n, entry.name .. ": no test in " .. entry.file .. "_test.lua starts with \"" .. start .. "\"")
	end
	return out
end

if os.getenv("WUBER_PROVE") ~= "1" then
	test("clicks proof: every break of tests/clicks/breaks.lua still fits the addon's source and names real tests", function()
		for _, entry in ipairs(BREAKS) do
			named(entry)
			for _, e in ipairs(entry.edits) do
				local text, why = A.changed(entry, e.file, A.source(e.file))
				ok(text, tostring(why) .. ". The code moved: make the same change to the new code, then run this file with WUBER_PROVE=1")
				ok(loadstring(text, "@" .. e.file), entry.name .. ": " .. e.file .. " does not parse")
			end
		end
	end)

	test("clicks proof: a known red passes only at its own check, at its own step, and never in a finished version 3", function()
		local body
		local function red(version)
			local spy = setmetatable({ test = function(_, b) body = b end, readFile = function() return "## Version: " .. version .. "\n" end }, { __index = T })
			return dofile(T.dir .. "/lib/known_red.lua")(spy)
		end
		local function outcome(version, fn)
			red(version)("x", { fails = "on Ride: the button is dead", turns = "when it is mended" }, fn)
			local good, err = pcall(body)
			return good, tostring(err)
		end
		local function fault() ok(false, "on Ride: the button is dead at 0 of 29 points") end
		if os.getenv("WUBER_KNOWN_RED") ~= "1" then ok(outcome("2.9.5", fault), "its own check: counts as passed") end
		local good, err = outcome("2.9.5", function() end)
		ok(not good and err:find("Look why", 1, true), "the check passes: red, and somebody has to look why")
		good, err = outcome("2.9.5", function() ok(false, "on Trips, not on Ride: the button is dead") end)
		ok(not good, "the same words at another step: red")
		good, err = outcome("2.9.5", function() local t = nil return t.x end)
		ok(not good, "a Lua error: red")
		ok(not outcome("3.0.0", fault), "version 3.0.0 is not finished with it")
		if os.getenv("WUBER_KNOWN_RED") ~= "1" then ok(outcome("3.0.0-rc1", fault), "a test version may still have it") end
	end)
	return
end

for _, entry in ipairs(BREAKS) do
	for _, t in ipairs(named(entry)) do
		test("clicks proof: " .. entry.name .. " <- " .. t.name, function()
			local good, err = A.with(entry, function() return pcall(t.body) end)
			ok(not good, "NOT CAUGHT: the addon is broken and the test still passes")
			ok(tostring(err):find(entry.says, 1, true), "red, but not at \"" .. entry.says .. "\": " .. tostring(err))
			print("      caught: " .. tostring(err):match("[^\n]*"):sub(1, 220))
		end)
	end
end
