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

-- the tests a file makes, in order, without running them; a pending or skipped one is an error
local function namesOf(file)
	local names, all = {}, {}
	local function leave(name) error("tests/reload/" .. file .. " leaves a test out: " .. tostring(name), 0) end
	local fake = setmetatable({
		test = function(name, body)
			ok(type(body) == "function", file .. ": no body: " .. tostring(name))
			ok(not names[name], file .. ": two tests with one name: " .. tostring(name))
			names[name], all[#all + 1] = true, name
		end,
		pending = leave, skip = leave,
	}, { __index = T })
	assert(loadstring(read("reload/" .. file), "@tests/reload/" .. file))(fake)
	return names, all
end

test("reload list: every release has a ride for the rider and for the driver at every moment", function()
	local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
	ok(#Old.versions >= 2, "two releases at least")
	ok(#Ride.MOMENTS >= 12, "the moments of the ride: " .. #Ride.MOMENTS)
	for _, version in ipairs(Old.versions) do
		Old.get(version)
		for _, who in ipairs({ "rider", "driver" }) do
			local names = {}
			for _, half in ipairs({ "early", "late" }) do
				for name in pairs((namesOf(("%s_%s_%s_test.lua"):format(who, (version:gsub("%.", "")), half)))) do names[name] = true end
			end
			for _, m in ipairs(Ride.MOMENTS) do
				local name = Ride.name({ from = version, who = who, at = m[1] })
				ok(names[name] or names[name .. " (known red)"], "no test: " .. name)
			end
		end
	end
end)

test("reload list: every group of screens is clicked, whole, from every release that lacks other files", function()
	local Clicks = dofile(T.dir .. "/lib/reload_clicks.lua")(T)
	local made = {}
	for i = 1, 60 do
		local f = io.open(T.dir .. "/reload/clicks" .. i .. "_test.lua", "rb")
		if f then
			f:close()
			for name in pairs((namesOf("clicks" .. i .. "_test.lua"))) do made[name] = true end
		end
	end
	local lacking = 0
	for _, version in ipairs(Old.versions) do if #Old.missing(version) > 0 then lacking = lacking + 1 end end
	ok(lacking == 0 or #Clicks.releases() > 0, "a release lacks files and nothing is clicked for it")
	local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
	for _, version in ipairs(Clicks.releases()) do
		for _, g in ipairs(Lib.GROUP_NAMES) do
			local whole = made[Clicks.name(version, g)]
			for of = 2, 12 do
				local all = true
				for k = 1, of do all = all and made[Clicks.name(version, g .. " " .. k .. "/" .. of)] end
				whole = whole or all
			end
			ok(whole, "no reload click test for all screens of " .. g .. " from " .. version)
		end
	end
end)

-- every file of the proof and how many tests it makes at least; a file that is not here is an error too
local LEAST = { again = 6, both = 9, broken_dead = 1, broken_quiet = 2, broken_ride = 4, broken_state = 3, cancel_driver = 6, cancel_rider = 6, copies = 1, fight = 8, german = 5,
	later = 6, list = 4, lost_driver = 8, lost_rider = 7, message = 5, needs = 4, open = 4, unsure = 8 }

test("reload list: no file of the proof is gone, none makes fewer tests, none leaves one out", function()
	for name in pairs(LEAST) do read("reload/" .. name .. "_test.lua") end
	for _, path in ipairs(H.listFiles(T.dir .. "/reload", "lua")) do
		local file = path:match("([^/]+)$")
		local name = file:match("^(.+)_test%.lua$")
		ok(name, "not a test file: " .. file)
		local least = LEAST[name]
		if name:find("^clicks%d+$") then least = #dofile(T.dir .. "/lib/reload_clicks.lua")(T).releases()
		elseif name:find("^%l+_%d+_%l+$") then least = 5 end
		ok(least, file .. ": name it in this list with the number of its tests")
		if name ~= "list" then
			local _, all = namesOf(file)
			ok(#all >= least, ("tests/reload/%s makes %d tests, it had %d"):format(file, #all, least))
		end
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
