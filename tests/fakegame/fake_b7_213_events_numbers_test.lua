-- Issue 213 (fake game audit, events and numbers), closed with a new file only:
-- 1. Every game event Wuber's source asks for is either fired by a helper of the fake (its name is in tests/harness.lua or
--    tests/lib/*.lua outside the H.KNOWN_EVENTS list, or it is a CHAT_MSG_ kind World:chatFrom builds as "CHAT_MSG_" .. kind)
--    or is on NEVER_FIRED below: accepted by the fake (RegisterEvent works) but fired only by a test's own c:fire. The list is
--    exact both ways: a new event Wuber asks for that no helper fires fails here until it is fired or listed, and a helper
--    that starts firing a listed event fails here until its line is taken off. Making the fake fire one is a harness change
--    (tests/fakegame/FAKE-B7-GAPS.md).
-- 2. joinDelay, a number of the fake that now carries a real-game note: the note is on its line and the default is inside it.
-- Loaded by tests/run.lua with its helper table T. Prefix "fake b7 213".
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- asked for through a variable, which the scan cannot read (as tests/fga/f_dead_events_test.lua lists them)
local DYNAMIC = { "CAN_LOCAL_WHISPER_TARGET_RESPONSE", "CLUB_ADDED", "CLUB_REMOVED", "CLUB_STREAMS_LOADED", "CLUB_STREAM_ADDED",
	"CLUB_STREAM_REMOVED", "INITIAL_CLUBS_LOADED", "CLUB_MEMBER_ROLE_UPDATED", "CLUB_INVITATION_ADDED_FOR_SELF",
	"CLUB_INVITATION_REMOVED_FOR_SELF", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
	"PLAYER_ALIVE", "PLAYER_UNGHOST" }

-- Known to the fake, asked for by Wuber, fired by no helper of the fake (only by a test's own c:fire). Each line: why.
local NEVER_FIRED = {
	ZONE_CHANGED_INDOORS = "the fake's moves fire ZONE_CHANGED and ZONE_CHANGED_NEW_AREA only; it has no indoor/outdoor state",
	TRADE_UPDATE = "not seen in the one recorded trade (fga f notes); the fake's trade helpers do not fire it",
	UI_ERROR_MESSAGE = "no fake action fails with a red error line (a cast out of range, a full group)",
	DISPLAY_SIZE_CHANGED = "the fake's screen size is fixed when a client is made",
	UI_SCALE_CHANGED = "the fake's UI scale is fixed when a client is made",
	ENCOUNTER_START = "the fake has no boss fights",
	ENCOUNTER_END = "the fake has no boss fights",
	CHAT_SERVER_RECONNECTED = "the fake's chat server never goes away; tests/v300/name_record_test.lua fires it",
	PLAYER_ALIVE = "the fake's players never die, so none comes back to life",
	PLAYER_UNGHOST = "the fake's players are never ghosts",
	PLAYER_UPDATE_RESTING = "the fake has no resting state; a test sets IsResting and fires it",
	CLUB_REMOVED = "World:addClub adds a community; nothing removes one",
	CLUB_STREAMS_LOADED = "the fake's communities have their streams at once",
	CLUB_STREAM_ADDED = "the fake's communities never gain a stream",
	CLUB_STREAM_REMOVED = "the fake's communities never lose a stream",
	INITIAL_CLUBS_LOADED = "the fake's communities are there at login",
	CLUB_MEMBER_ROLE_UPDATED = "the fake's community members never change role",
}

local function readAll(path)
	local fh = assert(io.open(path, "rb"), "open " .. path)
	local text = fh:read("*a")
	fh:close()
	return text
end

local function wuberEventNames()
	local files, dir = H.tocFiles("Wuber")
	local seen, out = {}, {}
	local function add(name) if not seen[name] then seen[name] = true out[#out + 1] = name end end
	for _, file in ipairs(files) do
		if file:match("%.lua$") then
			local fh = io.open(dir .. "/" .. file, "rb")
			if fh then
				local text = fh:read("*a")
				fh:close()
				for line in (text .. "\n"):gmatch("(.-)\r?\n") do
					if not line:match("^%s*%-%-") then
						for name in line:gmatch('W%.On%(%s*"([A-Z][A-Z0-9_]+)"') do add(name) end
						for name in line:gmatch('Register%a*Event%(%s*"([A-Z][A-Z0-9_]+)"') do add(name) end
					end
				end
			end
		end
	end
	for _, name in ipairs(DYNAMIC) do add(name) end
	table.sort(out)
	return out
end

-- the source of the fake's helpers, without the H.KNOWN_EVENTS list (a name there is accepted, not fired) and without comments
local function fakeSource()
	local root = H.root .. "/tests"
	local parts = { readAll(root .. "/harness.lua") }
	for _, path in ipairs(H.listFiles(root .. "/lib", "lua")) do
		local p = path:find("/", 1, true) and path or (root .. "/lib/" .. path)
		if not p:find("[/\\]") then p = root .. "/lib/" .. path end
		parts[#parts + 1] = readAll(p)
	end
	local text = table.concat(parts, "\n")
	local a = text:find("H.KNOWN_EVENTS = {}", 1, true)
	local b = a and text:find("H.KNOWN_EVENTS[e] = true", a, true)
	ok(a and b, "control: the H.KNOWN_EVENTS list is in tests/harness.lua")
	if a and b then text = text:sub(1, a - 1) .. text:sub(b) end
	local lines = {}
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		if not line:match("^%s*%-%-") then lines[#lines + 1] = (line:gsub("%-%-.*$", "")) end
	end
	return table.concat(lines, "\n")
end

local function keys(t) local out = {} for k in pairs(t) do out[#out + 1] = k end table.sort(out) return out end

test("fake b7 213 events: every event Wuber asks for is fired by a fake helper, or is on the exact never-fired list", function()
	local names = wuberEventNames()
	ok(#names > 50, "control: the scan found " .. #names .. " event names")
	local src = fakeSource()
	ok(src:find('"CHAT_MSG_" ..', 1, true), "control: World:chatFrom builds CHAT_MSG_ .. kind")
	local never = {}
	for _, name in ipairs(names) do
		if H.KNOWN_EVENTS[name] then
			local fired = src:find('"' .. name .. '"', 1, true) or name:find("^CHAT_MSG_")
			if not fired then never[name] = true end
		end
	end
	local unlisted, stale = {}, {}
	for _, name in ipairs(keys(never)) do if not NEVER_FIRED[name] then unlisted[#unlisted + 1] = name end end
	for _, name in ipairs(keys(NEVER_FIRED)) do if not never[name] then stale[#stale + 1] = name end end
	eq(table.concat(unlisted, ", "), "", "asked for by Wuber, fired by no fake helper and not on NEVER_FIRED (fire it from a helper, or list it with why)")
	eq(table.concat(stale, ", "), "", "on NEVER_FIRED but now fired by a fake helper, or no longer asked for (take its line off)")
	for name, why in pairs(NEVER_FIRED) do
		ok(H.KNOWN_EVENTS[name], name .. ": accepted by the fake (RegisterEvent works)")
		ok(type(why) == "string" and #why > 10, name .. ": says why")
	end
end)

test("fake b7 213 events: a never-fired event still reaches Wuber's handler when a test fires it by hand", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local listened = 0
	for _, name in ipairs(keys(NEVER_FIRED)) do
		for _, f in ipairs(c.frames) do
			if f.IsEventRegistered and f:IsEventRegistered(name) then listened = listened + 1 break end
		end
	end
	ok(listened >= 8, "control: a fresh driver's frames listen to " .. listened .. " of the never-fired events")
	local err0 = #w.errors
	for _, name in ipairs(keys(NEVER_FIRED)) do c:fire(name) end
	eq(#w.errors, err0, "no Lua errors firing them by hand: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("fake b7 213 numbers: joinDelay carries its real-game note and its default is inside the noted range", function()
	local harness = readAll(H.root .. "/tests/harness.lua")
	local line = harness:match("[^\n]*joinDelay = opts%.joinDelay or [^\n]*")
	ok(line, "control: the joinDelay line is in tests/harness.lua")
	local v = tonumber(line and line:match("opts%.joinDelay or ([%d%.]+)"))
	local lo, hi = (line or ""):match("%-%-.-([%d%.]+)%-([%d%.]+) s in the real game")
	lo, hi = tonumber(lo), tonumber(hi)
	ok(lo and hi, "joinDelay has a real-game note (a range in seconds): " .. tostring(line))
	ok(v and lo and hi and v >= lo and v <= hi, "the default " .. tostring(v) .. " is inside " .. tostring(lo) .. "-" .. tostring(hi))
	local w = T.newWorld()
	eq(w.joinDelay, v, "a world takes that default")
end)
