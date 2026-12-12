-- tests/speed/flood_cost_test.lua: what a busy evening costs a driver's own computer, held to a budget.
-- On a real evening (11 December 2026) an open driver heard about 110 addon whispers a minute from about 300 players.
-- tools/flood-cost.lua measures that whole evening (the real-load scene, minutes of CPU); these tests keep its lessons
-- cheaply: one driver with the whole addon loaded and the window shut, and 300 players who each whisper her a question
-- (three in four also a list of flight prices, half a list of names), as the old releases do. Measured with
-- tests/lib/flood_cost.lua's "count" pass: VM instructions and KB allocated by the driver's own event handlers, timers
-- and frame scripts. The same code gives the same instruction count on any PC, so the budgets do not depend on its speed.
--   1. HOLDING the askers costs little: the work the driver does every second with 300 recent askers on her lists
--      stays close to the work with none. Before the fixes every asker was compared with all 44 party and raid slots
--      once a second, the driver's whole beacon was built again for every asker still owed an answer, and the small
--      driver bar counted the askers against the driver's lists four times a second: 9,000,000 instructions more a
--      second and 29 MB of garbage a second; 90,000 and 25 KB now.
--   2. HEARING a whisper stays cheap: 525,000 instructions and 1.7 MB of garbage a whisper before, 47,000 and 27 KB now;
--      and no second of the minute in which all 300 whisper costs more than a few quiet ones (11,000,000 instructions in
--      the dearest second before, 1,050,000 now: a round of her own questions built her beacon once for every driver she knows).
--   3. Her memory: what 300 askers leave behind in her tables and in her saved variables, and that it goes again.
--   4. The short cuts give the answers the long way gave.
-- The budgets are about twice today's figures: room for honest growth, none for the old cost to come back. The KB
-- budgets are four times: what a piece of work allocates differs more between Lua builds than its instruction count.
-- WUBER_FLOOD_ADDON=<a Wuber folder> measures that folder instead (the figures before a change); the budgets then apply
-- to it. Every test prints its figures.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local FC = dofile(T.dir .. "/lib/flood_cost.lua")(H)
local OTHER = os.getenv("WUBER_FLOOD_ADDON")
if OTHER == "" then OTHER = nil end
local DEEP = os.getenv("WUBER_FLOOD_DEEP") == "1" -- prints where the instructions of each measured stretch go (no budget holds then)

local FIRST = { "Alda", "Bryn", "Cato", "Dara", "Edda", "Faro", "Gwen", "Holt", "Ilsa", "Joss", "Kell", "Lena", "Milo", "Nora", "Odo",
	"Pia", "Quin", "Rhea", "Sven", "Tess" }
local SUR = { "Ashby", "Birch", "Clay", "Dale", "Elm", "Frost", "Gorse", "Hart", "Ives", "Jude", "Kemp", "Lowe", "Mead", "Nash", "Oake" }
local TOWNS = { "orgrimmar", "undercity", "thunder bluff", "crossroads", "camp mojache", "brackenwall village", "splintertree post",
	"sun rock retreat", "shadowprey village", "freewind post", "booty bay" }
local ASKERS = 300

local function names(n)
	local out = {}
	for i = 0, n - 1 do out[#out + 1] = FIRST[i % #FIRST + 1] .. " " .. SUR[math.floor(i / #FIRST) % #SUR + 1] end
	return out
end

-- an open driver at Ratchet, the whole addon, window shut; the askers are players without a client (their answers go nowhere)
local function openDriver(n)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { addonDirs = OTHER and { Wuber = OTHER } or nil })
	local who = names(n or ASKERS)
	for _, name in ipairs(who) do w:addBot(name) end
	T.settle(w)
	T.goOnline(d)
	w:advance(20)
	return w, d, who
end

-- the i-th asker's whispers, as a 2.6.3 sends them: a question; three in four a full list of six flight prices; half a list of names
local function whispers(d, who, i)
	local proto = tostring(d.W.PROTO)
	local out = { "Q~" .. proto .. "~0" }
	if i % 4 ~= 0 then
		local parts = { "F", proto, "H" }
		for j = 1, 6 do
			local a = TOWNS[(i * 7 + j) % #TOWNS + 1]
			local b = TOWNS[(i * 7 + j * 3 + 1) % #TOWNS + 1]
			if a == b then b = TOWNS[(i + j) % #TOWNS + 1] end
			if a == b then b = TOWNS[(i + j + 1) % #TOWNS + 1] end
			parts[#parts + 1] = a .. ":" .. b .. ":" .. (50 + (i * 31 + j * 17) % 850) .. ":" .. ((i + j * 9) % 600) .. ":"
		end
		out[#out + 1] = table.concat(parts, "~")
	end
	if i % 2 == 0 then
		local parts = { "K", proto }
		for j = 1, 5 do parts[#parts + 1] = who[(i * 13 + j * 29) % #who + 1] .. (j > 2 and (":" .. (i + j) % 500) or "") end
		out[#out + 1] = table.concat(parts, "~")
	end
	return out
end

-- every asker whispers once, spread evenly over the seconds given; returns how many whispers she heard
local function flood(w, d, who, seconds)
	local heard, per = 0, #who / seconds
	local done = 0
	for sec = 1, seconds do
		local upTo = math.floor(sec * per + 0.5)
		for i = done + 1, upTo do
			for _, text in ipairs(whispers(d, who, i)) do
				w:inject(who[i], text, "WHISPER", d)
				heard = heard + 1
			end
		end
		done = upTo
		w:advance(1)
	end
	return heard
end

-- the driver's own work over the next seconds: FloodCost's figures
local function measure(w, d, seconds, during)
	local m = FC.meter(w, d, { pass = DEEP and "deep" or "count", step = 200 })
	m:start()
	local extra
	if during then extra = during() else w:advance(seconds) end
	m:stop()
	m:close()
	local f = m:figures()
	if DEEP then
		local list = {}
		for _, fn in ipairs(f.fns) do if fn.where:sub(1, 6) == "Wuber/" then list[#list + 1] = fn end end
		table.sort(list, function(a, b) if a.incl ~= b.incl then return a.incl > b.incl end return a.where < b.where end)
		print(string.format("flood cost, deep: %.0f instructions a second; by addon function, with what it calls / its own:", f.instrPerSec))
		for i = 1, math.min(45, #list) do
			print(string.format("  %5.1f%% %5.1f%%  %s %s", 100 * list[i].incl / math.max(1, f.instr), 100 * list[i].self / math.max(1, f.instr), list[i].where, tostring(list[i].name or "")))
		end
	end
	return f, extra
end

test("speed: 300 players who whispered a driver in the last minutes add under 200,000 instructions to each of her seconds", function()
	local w, d, who = openDriver()
	local quiet = measure(w, d, 30)
	flood(w, d, who, 60)
	w:advance(5)
	local busy = measure(w, d, 30)
	local riders = 0
	for _ in pairs(d.W.fallback.riders) do riders = riders + 1 end
	local extra = busy.instrPerSec - quiet.instrPerSec
	print(string.format("flood cost, holding: %d askers on her list; a second costs %.0f instructions with nobody, %.0f with them (%.0f more, %.0f an asker); dearest second %.0f; %.1f KB a second against %.1f",
		riders, quiet.instrPerSec, busy.instrPerSec, extra, extra / math.max(1, riders), busy.perSec.peak, busy.kbPerSec, quiet.kbPerSec))
	eq(riders, ASKERS, "every asker is on her list of whisper riders")
	if DEEP then T.clean(w) return end
	ok(extra < 200000, string.format("300 recent askers add %.0f instructions a second (budget 200,000)", extra))
	ok(busy.kbPerSec - quiet.kbPerSec < 150, string.format("and %.1f KB a second of garbage (budget 150)", busy.kbPerSec - quiet.kbPerSec))
	T.clean(w)
end)

test("speed: hearing a whisper costs a driver under 100,000 instructions and 120 KB, and no second over 3,000,000", function()
	local w, d, who = openDriver()
	local quiet = measure(w, d, 30)
	local heard
	local f = measure(w, d, 60, function() heard = flood(w, d, who, 60) end)
	local base = quiet.instrPerSec * f.seconds
	local each = (f.instr - base) / heard
	local kbEach = (f.kb - quiet.kbPerSec * f.seconds) / heard
	local ev
	for _, s in ipairs(f.byWhere) do if s.where == "OnEvent CHAT_MSG_ADDON" then ev = s end end
	print(string.format("flood cost, hearing: %d whispers in %d s; %.0f instructions and %.2f KB a whisper over a quiet minute (the handler alone: %.0f and %.2f KB); dearest second %.0f",
		heard, f.seconds, each, kbEach, ev and ev.instr / heard or 0, ev and ev.kb / heard or 0, f.perSec.peak))
	ok(heard >= ASKERS * 2, "the askers sent their questions, prices and names (" .. heard .. ")")
	if DEEP then T.clean(w) return end
	ok(each < 100000, string.format("a whisper costs %.0f instructions (budget 100,000)", each))
	ok(f.perSec.peak < 3000000, string.format("the dearest second cost %.0f instructions (budget 3,000,000)", f.perSec.peak))
	ok(kbEach < 120, string.format("a whisper allocates %.2f KB (budget 120)", kbEach))
	T.clean(w)
end)

test("speed: 300 askers leave under 2,000 KB in a driver's tables and under 60 KB in her saved variables, and less once they are quiet", function()
	local w, d, who = openDriver()
	collectgarbage("collect")
	local before = FC.heap(d)
	flood(w, d, who, 60)
	w:advance(30)
	collectgarbage("collect")
	local after = FC.heap(d)
	local rows, grew = FC.heapDiff(before, after)
	local top = {}
	for i = 1, math.min(5, #rows) do top[#top + 1] = string.format("%s %.0f KB", rows[i].label, rows[i].grew / 1024) end
	print(string.format("flood cost, memory: her tables grew %.0f KB (%.2f KB an asker), her saved variables %.1f KB; most: %s",
		grew.total / 1024, grew.total / 1024 / ASKERS, grew.saved / 1024, table.concat(top, ", ")))
	ok(grew.total / 1024 < 2000, string.format("her tables grew %.0f KB (budget 2,000)", grew.total / 1024))
	ok(grew.saved / 1024 < 60, string.format("her saved variables grew %.1f KB (budget 60)", grew.saved / 1024))
	-- twelve quiet minutes on: the askers are forgotten again (her lists of recent askers last 5.5 and 10 minutes)
	w:advance(720)
	collectgarbage("collect")
	local later = FC.heap(d)
	local rows2, grew2 = FC.heapDiff(before, later)
	local top2 = {}
	for i = 1, math.min(5, #rows2) do top2[#top2 + 1] = string.format("%s %.0f KB", rows2[i].label, rows2[i].grew / 1024) end
	print(string.format("flood cost, memory: twelve quiet minutes later %.0f KB of it are left, %.1f KB in her saved variables; most: %s",
		grew2.total / 1024, grew2.saved / 1024, table.concat(top2, ", ")))
	ok(grew2.total <= grew.total, string.format("nothing grew on without askers (%.0f KB then, %.0f KB now)", grew.total / 1024, grew2.total / 1024))
	T.clean(w)
end)

test("speed: the short count of riders asking is the full count's own number, and a group walked once answers as slot by slot", function()
	local w, d, who = openDriver(40)
	local W = d.W
	local BZ = W.BusyZones
	-- 1. the count for the header: BZ.Summary("asking") against BZ.Summary().asking, with players who do not count
	BZ.Clear()
	eq(BZ.Summary("asking"), nil, "nobody asking: nothing, as the full count")
	eq(BZ.Summary(), nil, "(the full count: nothing)")
	local places = { "Orgrimmar", "Ratchet", "Gadgetzan", "Undercity" }
	for i = 1, 24 do BZ.Heard(W.Key(who[i]), places[i % #places + 1]) end
	for i = 25, 30 do BZ.Heard(W.Key(who[i]), nil) end -- a question alone: no place named
	W.db.drive = type(W.db.drive) == "table" and W.db.drive or {}
	W.db.drive.blocklist = type(W.db.drive.blocklist) == "table" and W.db.drive.blocklist or {}
	W.db.drive.blocklist[W.Key(who[3])] = true                                   -- blocked
	W.drivers[W.Key(who[5])] = { key = W.Key(who[5]), name = who[5], at = W.Now() } -- a known driver
	local full = BZ.Summary()
	local short = BZ.Summary("asking")
	ok(full and full.asking and full.asking > 0, "riders are asking (" .. tostring(full and full.asking) .. ")")
	ok(full.riders > full.asking, "and some asked without naming a place (" .. full.riders .. " heard)")
	eq(short and short.asking, full.asking, "the short count is the full count's number")
	W.drivers[W.Key(who[5])] = nil
	eq(BZ.Summary("asking").asking, BZ.Summary().asking, "and again once the driver is a rider")
	eq(BZ.Summary("asking").asking, full.asking + 1, "(one more asking)")
	w:advance(BZ.WINDOW + 5)
	eq(BZ.Summary("asking"), nil, "ten minutes on: nothing, as the full count")
	eq(BZ.Summary(), nil, "(the full count: nothing)")
	-- 2. W.InGroupWith against the old slot-by-slot walk, alone, in a party and in a raid
	local function slotBySlot(key)
		key = key and W.Key(key)
		if not key then return false end
		for i = 1, 4 do if W.Key(W.UnitName("party" .. i)) == key then return true end end
		for i = 1, 40 do if W.Key(W.UnitName("raid" .. i)) == key then return true end end
		return false
	end
	local asks = { who[1], who[2], who[7], who[12], who[40], W.Key(who[2]), who[2]:upper(), who[2] .. "-Somewhere", T.ANITA, "?", "", "Nobody Here" }
	local function same(what)
		for _, name in ipairs(asks) do eq(W.InGroupWith(name), slotBySlot(name), what .. ": " .. tostring(name)) end
		eq(W.InGroupWith(nil), slotBySlot(nil), what .. ": no name")
	end
	same("alone")
	eq(W.InGroupWith(who[1]), false, "alone: with nobody")
	w:group({ T.ANITA, who[1], who[2] })
	w:advance(1)
	same("a party of three")
	eq(W.InGroupWith(who[2]), true, "a party of three: with the second")
	eq(W.InGroupWith(who[7]), false, "a party of three: not with a stranger")
	local raid = { T.ANITA }
	for i = 1, 12 do raid[#raid + 1] = who[i] end
	w:group(raid)
	w:advance(1)
	same("a raid of thirteen")
	eq(W.InGroupWith(who[12]), true, "a raid of thirteen: with the last")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
