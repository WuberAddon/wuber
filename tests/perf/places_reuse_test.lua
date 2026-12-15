-- From the garage's search (2.7.0): chat place checks (Wuber/Drive/Places.lua) keep the destination's names until the
-- destination or the "Also called" words change, read a public line with the same two tables, count open stations
-- without listing them, and ask where a crew member stands only when the answer is used. The answers must not change.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a.W, a.W.Drive
end

local LINES = {
	"anyone summon to Orgrimmar please", "wtb summ uc", "lf summon to rachet, paying well and ready now thanks a lot",
	"WTS summons to Ratchet, whisper me", "need a port to xanadu", "org > uc", "summon to crossroads?", "lf1m ZG pst",
	"wtb taxi to tb", "any lock for loch modan?", "can someone summon me im in ironforge", "lfs", "summon pls",
	"selling water cheap", "need summon from org to uc", "lf warlock", "wtb zorb to mara", "zorb uc",
}
local SETUPS = {
	{ dest = "Undercity", words = "" }, { dest = "Ratchet", words = "" }, { dest = "Ratchet", words = "docks, xanadu" },
	{ dest = "Ratchet", words = "docks" }, { dest = "Somewhere Odd", words = "docks" }, { dest = "", words = "" },
	{ dest = "Undercity", words = "", keywords = { "zorb", "uc", "12", "inv" } }, { dest = "Undercity", words = "" },
}

local function apply(DR, s)
	DR.char().dest, DR.char().destWords = s.dest, s.words
	DR.opts().keywords = s.keywords or {}
end

-- the names as built from the place list every time
local function namesNow(DR)
	local out, seen = {}, {}
	local function add(n)
		n = DR.Norm(n):gsub("^ ", ""):gsub(" $", "")
		if n ~= "" and not seen[n] then seen[n] = true out[#out + 1] = n end
	end
	add(DR.Dest())
	local entry = DR.PlaceEntry(DR.Dest())
	for i = 2, entry and #entry or 0 do add(entry[i]) end
	for word in DR.char().destWords:gmatch("[^,]+") do add(word) end
	return table.concat(out, "|")
end

test("perf places: the destination's names follow every change of destination and words, and are reused between", function()
	local w, _, DR = setup()
	for _, s in ipairs(SETUPS) do
		apply(DR, s)
		local first = DR.DestNames()
		eq(table.concat(first, "|"), namesNow(DR), "names for " .. s.dest .. " / " .. s.words)
		eq(DR.DestNames(), first, "the same list while nothing changes")
	end
	T.clean(w)
end)

test("perf places: a public line reads the same whatever line came before it", function()
	local w, _, DR = setup()
	for _, s in ipairs(SETUPS) do
		apply(DR, s)
		local alone = {}
		for i, line in ipairs(LINES) do
			DR.PublicWant("x")
			alone[i] = tostring(DR.PublicWant(line))
		end
		for i = #LINES, 1, -1 do
			DR.PublicWant(("summon to uc "):rep(12))
			eq(tostring(DR.PublicWant(LINES[i])), alone[i], LINES[i])
		end
	end
	apply(DR, SETUPS[1])
	eq(DR.PublicWant("wtb zorb to mara"), nil, "no keyword: not a ride request")
	DR.opts().keywords = { "zorb" }
	eq(DR.PublicWant("wtb zorb to mara"), "elsewhere", "the driver's keyword counts at once")
	DR.opts().keywords = {}
	eq(DR.PublicWant("wtb zorb to mara"), nil, "and stops counting when taken out")
	T.clean(w)
end)

-- a crew standing where `at` says; returns the calls made to DR.PlaceOf, by player
local function crew(W, DR, at, summoners, captain)
	local asked = {}
	DR.Summoners = function() return summoners end
	DR.units = {}
	DR.char().crew = {}
	for who in pairs(at) do
		if who ~= "me" then
			DR.units[who] = "party1"
			DR.char().crew[#DR.char().crew + 1] = { name = who }
		end
	end
	DR.CaptainKey = function() return captain or W.myKey end
	DR.PlaceOf = function(k)
		asked[k] = (asked[k] or 0) + 1
		return at[k == W.myKey and "me" or k]
	end
	return asked
end

local function total(asked)
	local n = 0
	for _, c in pairs(asked) do n = n + c end
	return n
end

local function shape(W, DR)
	local out = {}
	for _, st in ipairs(DR.WorkStations()) do
		out[#out + 1] = table.concat({ st.place, tostring(st.open), tostring(st.ready), table.concat(st.summoners, ","),
			table.concat(st.helpers, ",") }, ";")
	end
	return (table.concat(out, " / "):gsub(W.myKey, "me"))
end

test("perf places: stations are the same, the open ones are counted alike, and each player is placed once", function()
	local w, W, DR = setup()
	local at = { me = "Undercity", ["bea jones"] = "Orgrimmar", ["cal brown"] = "Orgrimmar", ["dee poe"] = "Undercity" }
	-- no station: the helpers are not looked for
	local asked = crew(W, DR, { me = false, ["bea jones"] = false }, { "bea jones" })
	eq(shape(W, DR), "", "no station")
	eq(total(asked), 1, "only the summoner is placed when there is no station")
	-- one station: nothing to put first, so the captain is not placed a second time
	asked = crew(W, DR, at, { W.myKey }, "bea jones")
	eq(shape(W, DR), "Undercity;true;false;me;dee poe", "one station")
	eq(total(asked), 4, "everybody once")
	-- two stations: the runner's first
	asked = crew(W, DR, at, { W.myKey, "bea jones" }, "cal brown")
	eq(shape(W, DR), "Orgrimmar;true;false;bea jones;cal brown / Undercity;true;false;me;dee poe", "runner first")
	eq(total(asked), 4, "a helping captain is placed once")
	W.Fire("DRIVE_STATIONS")
	eq(DR.MultiStation(), true, "two open")
	eq(DR.StationList(), "Orgrimmar, Undercity", "listed in order")
	DR.SetStation("Undercity", false)
	eq(DR.MultiStation(), false, "one open")
	eq(DR.StationList(), "Orgrimmar", "the closed one is left out")
	T.clean(w)
end)

test("perf places: reading a chat line makes less garbage", function()
	local w, _, DR = setup()
	apply(DR, SETUPS[1])
	for _, line in ipairs(LINES) do DR.PublicWant(line) end -- warm the word memory
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 50 do
		for _, line in ipairs(LINES) do DR.PublicWant(line) end
	end
	local used = (collectgarbage("count") - before) * 1024 / (50 * #LINES)
	collectgarbage("restart")
	print(("perf places: %.0f bytes of garbage per chat line"):format(used))
	ok(used < 1700, "bytes per chat line: " .. used)
	T.clean(w)
end)
