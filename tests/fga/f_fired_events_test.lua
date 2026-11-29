-- fga f (events fired): the gate in f_dead_events_test.lua proves every event Wuber listens to is KNOWN to the fake; this one proves
-- it is FIRED: some test or fake-game helper sends it, so the handler runs offline at least once. An event that is only registered
-- (listed in H.KNOWN_EVENTS, listened to by Wuber, sent by nothing) is a handler the suite never reaches.
-- The scan is static: a string literal "NAME" on a line of a test or of the fake game that is not a comment, not the known-event
-- list, and not a register / unregister / is-registered call. An event sent through a name built at run time is listed in BUILT.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

-- Events Wuber asks for through a variable (the scan of the addon's source cannot read them; f_dead_events_test.lua has the same list)
-- and whose sending is spelled out by name in the fake. None needed today: every one has a literal firing site.
local BUILT = {}

local function wuberEvents()
	local files, dir = H.tocFiles("Wuber")
	local seen, out = {}, {}
	local function add(name)
		if not seen[name] then seen[name] = true out[#out + 1] = name end
	end
	for _, file in ipairs(files) do
		if file:match("%.lua$") then
			local fh = io.open(dir .. "/" .. file, "rb")
			if fh then
				local text = fh:read("*a")
				fh:close()
				for line in (text .. "\n"):gmatch("(.-)\r?\n") do
					if not line:match("^%s*%-%-") then
						for name in line:gmatch('W%.On%(%s*"([A-Z][A-Z0-9_]+)"') do add(name) end
					end
				end
			end
		end
	end
	table.sort(out)
	return out
end

-- every .lua file under tests/ (three folders deep), without the fixtures and the results folder
local function luaFiles(dir, depth, out)
	for _, path in ipairs(H.listFiles(dir)) do
		local name = path:match("([^/\\]+)$")
		if name:match("%.lua$") then
			out[#out + 1] = path
		elseif not name:find("%.") and depth > 0 and name ~= "fixtures" and name ~= "out" then
			luaFiles(path, depth - 1, out)
		end
	end
	return out
end

-- the events some test or helper sends: set of name -> first file
local function firedNames(wanted)
	local want, found = {}, {}
	for _, n in ipairs(wanted) do want[n] = true end
	for _, path in ipairs(luaFiles(T.dir, 3, {})) do
		local base = path:match("([^/\\]+)$")
		if base ~= "f_dead_events_test.lua" and base ~= "f_fired_events_test.lua" then
			local fh = io.open(path, "rb")
			local text = fh and fh:read("*a")
			if fh then fh:close() end
			local inList = false
			for line in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
				if base == "harness.lua" and line:find("H.KNOWN_EVENTS = {}", 1, true) then inList = true end
				if inList then
					if line:find("H.KNOWN_EVENTS[e] = true", 1, true) then inList = false end
				elseif not line:match("^%s*%-%-") and not line:find("Register", 1, true) and not line:find("W.On(", 1, true)
					and not line:find("IsEventRegistered", 1, true) then
					for name in line:gmatch('"([A-Z][A-Z0-9_]+)"') do
						if want[name] and not found[name] then found[name] = path end
					end
				end
			end
		end
	end
	return found
end

-- gate: every event Wuber listens to is sent by at least one test or helper (failed before: TRADE_PLAYER_ITEM_CHANGED was listened to, known, and never sent)
test("fga f fired: every event Wuber listens to is sent by some test or fake-game helper", function()
	local names = wuberEvents()
	ok(#names > 40, "control: the scan found " .. #names .. " W.On events")
	local found = firedNames(names)
	local never = {}
	for _, name in ipairs(names) do
		if not found[name] and not BUILT[name] then never[#never + 1] = name end
	end
	ok(#never == 0, "listened to by Wuber, known to the fake, sent by nothing (add a helper step and a test that proves the handler ran): " .. table.concat(never, ", "))
end)

-- control: the scan really does tell a fired event from a registered one
test("fga f fired: the scan sees a fired event and ignores a mere registration", function()
	local found = firedNames({ "TRADE_SHOW", "TRADE_UPDATE_WARNINGS", "NO_SUCH_EVENT_X" })
	ok(found.TRADE_SHOW, "TRADE_SHOW is sent by the fake's trade helper")
	eq(found.NO_SUCH_EVENT_X, nil, "an event nobody names is not found")
end)
