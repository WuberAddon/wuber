-- tests/speed/drive_cost_test.lua: what an open driver's own screens cost her computer every second, held to a budget.
-- tests/speed/flood_cost_test.lua keeps the cost of HEARING a busy evening down. This file keeps the cost of LOOKING at
-- it down: the Drive tab redraws once a second, the small driver bar repaints once a second, and her beacon is built
-- again at every answer. Each of those asked for the driver's settings (DR.char()) at every step, and every such ask
-- walked all the defaults and checked the crew again; the count of riders heard asking asked twice for every rider.
--   1. With the Drive tab open and 300 riders heard asking, a second of her own code stays under the budget, the riders
--      add little to it, and her settings are made sane about 200 times a second, not at every question about them
--      (before: 2,690,000 instructions a second, 470,000 of them for the riders, her settings made sane 1,120 times a
--      second; now 2,450,000, 320,000 and 200).
--   2. The short cuts give the answers the long way gave: the settings inside a pass (DR.CharOnce) are the same table,
--      a value written inside is read back, an unsound value is made sound again right after the pass; the count of
--      riders asking is the same with and without the pass; a text's width is the sum of its letters' widths, the
--      first time and every time after.
-- Measured with tests/lib/flood_cost.lua's "count" pass (VM instructions: the same on any PC; the fake game's own
-- widget work is in them, which is why the budgets sit a fifth over today's figures and not at twice them). WUBER_FLOOD_ADDON=<a Wuber folder> measures that folder instead (the figures before a
-- change); the budgets then apply to it. Every test prints its figures.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local FC = dofile(T.dir .. "/lib/flood_cost.lua")(H)
local OTHER = os.getenv("WUBER_FLOOD_ADDON")
if OTHER == "" then OTHER = nil end

local FIRST = { "Alda", "Bryn", "Cato", "Dara", "Edda", "Faro", "Gwen", "Holt", "Ilsa", "Joss", "Kell", "Lena", "Milo", "Nora", "Odo",
	"Pia", "Quin", "Rhea", "Sven", "Tess" }
local SUR = { "Ashby", "Birch", "Clay", "Dale", "Elm", "Frost", "Gorse", "Hart", "Ives", "Jude", "Kemp", "Lowe", "Mead", "Nash", "Oake" }
local ASKERS = 300

local function names(n)
	local out = {}
	for i = 0, n - 1 do out[#out + 1] = FIRST[i % #FIRST + 1] .. " " .. SUR[math.floor(i / #FIRST) % #SUR + 1] end
	return out
end

-- an open driver, the whole addon; the askers are players without a client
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

local function measure(w, d, seconds)
	local m = FC.meter(w, d, { pass = "count", step = 200 })
	m:start()
	w:advance(seconds)
	m:stop()
	m:close()
	return m:figures()
end

test("drive cost: the open Drive tab costs a driver under 3,000,000 instructions a second, 300 riders heard asking add under 400,000, and her settings are made sane under 300 times a second", function()
	local w, d, who = openDriver()
	local W = d.W
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(5)
	local quiet = measure(w, d, 20)
	-- every one of them whispers her a question (the riders "heard asking" of the busy-zone line), over a minute
	local proto = tostring(W.PROTO)
	for i, name in ipairs(who) do
		w:inject(name, "Q~" .. proto .. "~0", "WHISPER", d)
		if i % 5 == 0 then w:advance(1) end
	end
	w:advance(5)
	local rows = 0
	for _ in pairs(W.Mod("Net.BusyZones").rows()) do rows = rows + 1 end
	-- how often her saved settings are looked up and made sane (W.Char() walks every default each time)
	local realChar, asks = W.Char, 0
	W.Char = function(...) asks = asks + 1 return realChar(...) end
	local busy = measure(w, d, 20)
	W.Char = realChar
	local asksPerSec = asks / busy.seconds
	local extra = busy.instrPerSec - quiet.instrPerSec
	print(string.format("drive cost, tab open: a second costs %.0f instructions with nobody heard, %.0f with %d riders heard asking (%.0f more); dearest second %.0f; her settings are made sane %.0f times a second",
		quiet.instrPerSec, busy.instrPerSec, rows, extra, busy.perSec.peak, asksPerSec))
	eq(rows, ASKERS, "every asker is on her list of riders heard")
	ok(busy.instrPerSec < 3000000, string.format("a second of the open Drive tab costs %.0f instructions (budget 3,000,000)", busy.instrPerSec))
	ok(extra < 400000, string.format("300 riders heard asking add %.0f instructions a second (budget 400,000)", extra))
	ok(asksPerSec < 300, string.format("her settings are made sane %.0f times a second (budget 300: half as much again as today's 203)", asksPerSec))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("drive cost: inside a read-only pass the driver's settings are the same table, a write is read back, and an unsound value is made sound after it", function()
	local w, d = openDriver(2)
	local W = d.W
	local DR = W.Drive
	if OTHER and type(DR.CharOnce) ~= "function" then T.clean(w) return end -- (the folder measured is older than the pass)
	local outside = DR.char()
	eq(outside, W.Char(), "the settings are this character's saved table")
	local a, b, c = DR.CharOnce(function(x, y)
		local c1 = DR.char()
		eq(c1, outside, "inside: the same table")
		eq(DR.char(), c1, "and again")
		c1.dest = "Ratchet"
		eq(DR.char().dest, "Ratchet", "a value written inside is read back inside")
		-- a pass inside a pass
		local inner = DR.CharOnce(function() return DR.char() end)
		eq(inner, c1, "a pass inside a pass: the same table")
		eq(DR.char(), c1, "and the outer pass goes on")
		c1.price = 1 -- (unsound: under the lowest price)
		c1.mode = "nonsense"
		return x + y, "two", nil
	end, 2, 3)
	eq(a, 5, "the pass hands back what its function returned") eq(b, "two", "(the second value)") eq(c, nil, "(the third)")
	local after = DR.char()
	eq(after, outside, "after the pass: the same table")
	eq(after.dest, "Ratchet", "the value written inside is kept")
	eq(after.price, W.MIN_PRICE or 5000, "the unsound price is made sound by the first ask after the pass")
	eq(after.mode, "sell", "and the unsound mode")
	-- an error inside is passed on, and the pass is over
	local okE, err = pcall(DR.CharOnce, function() DR.char().price = 2 error("boom") end)
	eq(okE, false, "an error inside the pass is passed on")
	ok(tostring(err):find("boom", 1, true) ~= nil, "with its text (" .. tostring(err) .. ")")
	eq(DR.char().price, W.MIN_PRICE or 5000, "and the pass is over: the next ask makes the settings sound")
	-- a default taken away outside a pass comes back at the next ask, as ever
	after.caster = nil
	eq(DR.char().caster, "", "a default taken away comes back at the next ask")
	-- the saved table replaced (another character's data put in place): the next ask outside a pass finds the new one
	local key = W.myKey
	local fresh = {}
	W.db.chars[key] = fresh
	eq(DR.char(), fresh, "a replaced table is found by the next ask")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("drive cost: the riders heard asking are counted the same with the settings looked up once as with every rider asking for them", function()
	local w, d, who = openDriver(40)
	local W = d.W
	local DR, BZ = W.Drive, W.BusyZones
	BZ.Clear()
	local places = { "Orgrimmar", "Ratchet", "Gadgetzan", "Undercity" }
	for i = 1, 24 do BZ.Heard(W.Key(who[i]), places[i % #places + 1]) end
	for i = 25, 34 do BZ.Heard(W.Key(who[i]), nil) end
	-- some who do not count: two of her crew, her captain's name is hers; a blocked player; a known driver
	local c = DR.char()
	c.crew = { { name = who[2], role = "helper", app = true }, { name = who[26], role = "lock", app = false } }
	W.db.drive = type(W.db.drive) == "table" and W.db.drive or {}
	W.db.drive.blocklist = type(W.db.drive.blocklist) == "table" and W.db.drive.blocklist or {}
	W.db.drive.blocklist[W.Key(who[3])] = true
	W.drivers[W.Key(who[5])] = { key = W.Key(who[5]), name = who[5], at = W.Now() }
	local function flat(s)
		if s == nil then return "nil" end
		local keys = {}
		for k, v in pairs(s.byKey or {}) do keys[#keys + 1] = k .. "=" .. tostring(v) end
		table.sort(keys)
		local zones = {}
		for _, z in ipairs(s.zones or {}) do zones[#zones + 1] = z.zone .. ":" .. z.riders end
		return table.concat({ tostring(s.riders), tostring(s.asking), tostring(s.checking), tostring(s.capped), table.concat(zones, ","), table.concat(keys, ",") }, "|")
	end
	local once = DR.CharOnce
	local short, shortAsking = flat(BZ.Summary()), flat(BZ.Summary("asking"))
	DR.CharOnce = nil -- (the long way: every rider asks for the settings herself)
	local long, longAsking = flat(BZ.Summary()), flat(BZ.Summary("asking"))
	DR.CharOnce = once
	eq(short, long, "the full count is the same")
	eq(shortAsking, longAsking, "the asking count is the same")
	local s = BZ.Summary()
	ok(s and s.byKey, "riders were heard")
	eq(s.byKey[W.Key(who[2])], nil, "a crew member who asked is not counted")
	eq(s.byKey[W.Key(who[26])], nil, "nor the other")
	eq(s.byKey[W.Key(who[3])], nil, "nor a blocked player")
	eq(s.byKey[W.Key(who[5])], nil, "nor a known driver")
	ok(s.byKey[W.Key(who[1])] ~= nil, "a rider who asked is")
	-- a test or another addon may answer "is she crew?" itself: it is still asked for every rider
	local real, asked = DR.IsCrewKey, 0
	DR.IsCrewKey = function(k) asked = asked + 1 return k == W.Key(who[7]) or real(k) end
	local s2 = BZ.Summary()
	DR.IsCrewKey = real
	ok(asked >= 20, "a replaced crew question is asked for every rider (" .. asked .. ")")
	eq(s2.byKey[W.Key(who[7])], nil, "and its answer counts")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("drive cost: a text's width is the sum of its letters' widths, the first time, the second time and after 2,000 other texts", function()
	local w, d = openDriver(2)
	local W = d.W
	local Th = W.Theme
	local Tok = W.Mod("Theme.Tokens")
	local FONT_W, ACCENT_W = Tok.FONT_W, Tok.ACCENT_W
	ok(type(FONT_W) == "table" and type(ACCENT_W) == "number", "the width tables are there")
	-- the long way, as Theme.Tokens has always added it up
	local function long(text, px, weight)
		text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW")
		local tbl = FONT_W[weight or "medium"] or FONT_W.medium
		local sum = 0
		for i = 1, #text do
			local b = text:byte(i)
			if b >= 32 and b <= 126 then
				sum = sum + tbl[b - 31]
			elseif b >= 0xE3 and b <= 0xED then
				sum = sum + 1000
			elseif b >= 0xC0 then
				sum = sum + ACCENT_W
			end
		end
		return sum * px / 1000 * 1.03
	end
	local texts = { "", "Open", "YOU ARE OPEN · riders see you in Ratchet for 5g", "|cff00ff00Green|r words", "a |TInterface\\Icons\\x:12|t picture",
		"Продолжить", "0:45", "12345 67890", "Größe", "司机", 42 }
	local sizes = { 9, 11, 12, 14, 18 }
	-- (a size is drawn as the game draws it: measure against the width at the drawn size, whatever that is)
	local drawnOf = {}
	for _, px in ipairs(sizes) do
		local unit = Th.MeasureText("W", px, "medium") / (FONT_W.medium[string.byte("W") - 31] / 1000 * 1.03)
		drawnOf[px] = unit
	end
	local function all2(what)
		for _, text in ipairs(texts) do
			for _, weight in ipairs({ "regular", "medium", "bold" }) do
				for _, px in ipairs(sizes) do
					local got = Th.MeasureText(text, px, weight)
					local want = long(text, drawnOf[px], weight)
					ok(math.abs(got - want) < 1e-6, what .. ": '" .. tostring(text) .. "' " .. weight .. " " .. px .. ": " .. tostring(got) .. " against " .. tostring(want))
				end
			end
		end
	end
	all2("the first time")
	all2("the second time")
	for i = 1, 2000 do Th.MeasureText("clock " .. i, 12, "medium") end
	all2("after 2,000 other texts")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
