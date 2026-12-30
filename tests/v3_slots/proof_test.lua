-- tests/v3_slots/proof_test.lua: the slot tests can go red (tests/v3_slots/breaks.lua). In every run: each break still fits the addon's
-- source and names tests that exist. With WUBER_PROVE=1 each named test is run on the broken copy, and must fail with the words the
-- entry gives. Run through tests/run.lua.
local T = ...
local test, ok = T.test, T.ok
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local DIR = T.proof or "v3_slots" -- (tests/v3_slots_riding/proof_test.lua runs this file on its own breaks and tests)
local BREAKS = dofile(T.dir .. "/" .. DIR .. "/breaks.lua")
local PROOF = DIR == "v3_slots" and "slots proof: " or DIR .. " proof: "

local files = {}
-- the tests of a file that an entry names, not run
local function named(entry)
	if not files[entry.file] then
		local all = {}
		local spy = setmetatable({ test = function(name, body) all[#all + 1] = { name = name, body = body } end }, { __index = T })
		assert(loadfile(T.dir .. "/" .. DIR .. "/" .. entry.file .. "_test.lua"))(spy)
		files[entry.file] = all
	end
	local out = {}
	for _, start in ipairs(entry.tests) do
		local n = #out
		for _, t in ipairs(files[entry.file]) do
			if t.name:sub(1, #start) == start then out[#out + 1] = t end
		end
		ok(#out > n, entry.name .. ": no test in " .. entry.file .. "_test.lua starts with \"" .. start .. "\"")
	end
	return out
end

if os.getenv("WUBER_PROVE") ~= "1" then
	test(PROOF .. "every break of tests/" .. DIR .. "/breaks.lua still fits the addon's source and names real tests", function()
		for _, entry in ipairs(BREAKS) do
			named(entry)
			for _, e in ipairs(entry.edits) do
				local text, why = A.changed(entry, e.file, A.source(e.file))
				ok(text, tostring(why) .. ". The code moved: make the same change to the new code, then run this file with WUBER_PROVE=1")
				ok(loadstring(text, "@" .. e.file), entry.name .. ": " .. e.file .. " does not parse")
			end
		end
	end)
	return
end

for _, entry in ipairs(BREAKS) do
	for _, t in ipairs(named(entry)) do
		test(PROOF .. entry.name .. " <- " .. t.name, function()
			local good, err = A.with(entry, function() return pcall(t.body) end)
			ok(not good, "NOT CAUGHT: the addon is broken and the test still passes")
			ok(tostring(err):find(entry.says, 1, true), "red, but not at \"" .. entry.says .. "\": " .. tostring(err))
			print("      caught: " .. tostring(err):match("[^\n]*"):sub(1, 220))
		end)
	end
end
