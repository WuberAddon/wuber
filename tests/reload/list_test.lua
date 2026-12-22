-- The /reload proof is whole: every packed release has its ride tests, every moment is in them, and every group of screens is clicked.
-- A test that is taken out or skipped would leave a hole nobody sees; this one (and tools/reload-proof.py) makes it red.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local H = T.H
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)

local function read(path)
	local f = io.open(T.dir .. "/" .. path, "rb")
	if not f then error("missing: tests/" .. path, 0) end
	local text = f:read("*a")
	f:close()
	return text
end

-- the tests a file makes, without running them; a pending or skipped one is an error
local function namesOf(file)
	local names, all = {}, {}
	local fake = setmetatable({
		test = function(name) names[name], all[#all + 1] = true, name end,
		pending = function(name) error("tests/reload/" .. file .. " leaves a test out: " .. tostring(name), 0) end,
	}, { __index = T })
	assert(loadstring(read("reload/" .. file), "@tests/reload/" .. file))(fake)
	return names, all
end

test("reload list: every release has a ride for the rider and for the driver at every moment", function()
	ok(#Old.versions >= 2, "two releases at least")
	for _, version in ipairs(Old.versions) do
		Old.get(version)
		for _, who in ipairs({ "rider", "driver" }) do
			local seen, n = {}, 0
			for _, half in ipairs({ "early", "late" }) do
				for name in pairs((namesOf(("%s_%s_%s_test.lua"):format(who, (version:gsub("%.", "")), half)))) do
					if not seen[name] then seen[name], n = true, n + 1 end
				end
			end
			eq(n, 11, who .. " from " .. version .. ": a test for each of the 11 moments")
		end
	end
end)

test("reload list: every group of screens is clicked, whole", function()
	local groups = {}
	for i = 1, 40 do
		local f = io.open(T.dir .. "/reload/clicks" .. i .. "_test.lua", "rb")
		if f then
			for name in f:read("*a"):match("%.tests(%b())"):gmatch('"([^"]+)"') do groups[name] = true end
			f:close()
		end
	end
	local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
	for _, g in ipairs(Lib.GROUP_NAMES) do
		local whole = groups[g] ~= nil
		for of = 2, 9 do
			local all = true
			for k = 1, of do all = all and groups[g .. " " .. k .. "/" .. of] end
			whole = whole or all
		end
		ok(whole, "no reload click test for all screens of " .. g)
	end
end)

test("reload list: the other halves of the proof are there", function()
	for file, least in pairs({ both = 9, broken_quiet = 2, broken_ride = 4, broken_state = 3, cancel_driver = 6, cancel_rider = 6, lost_driver = 7, lost_rider = 6, message = 5, unsure = 7 }) do
		local _, all = namesOf(file .. "_test.lua")
		ok(#all >= least, ("tests/reload/%s_test.lua makes %d tests, it had %d"):format(file, #all, least))
	end
end)

-- the game reads the saved variables by the names in the .toc it read when it started: a new name would not be saved or loaded for a
-- player who only types /reload. (Whether the game reads the .toc again nobody knows: docs/RELOAD-PROOF.md.)
test("reload list: no saved variable is new since any packed release", function()
	local function saved(version)
		local out = {}
		for _, field in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
			for _, name in ipairs(H.tocField("Wuber", field, version and Old.get(version).dir)) do out[field .. " " .. name] = true end
		end
		return out
	end
	local now = saved()
	ok(now["SavedVariables WuberDB"], "control: WuberDB is saved")
	for _, version in ipairs(Old.versions) do
		local old = saved(version)
		for name in pairs(now) do ok(old[name], name .. " is new since " .. version .. ": a player who types /reload may lose it") end
		for name in pairs(old) do ok(now[name], name .. " is gone since " .. version) end
	end
end)
