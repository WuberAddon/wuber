-- Tests for 2.6.2 step 13a ("Helper file test", RELOADDATA) in lab/WuberLab/GameFacts6.lua:
--   1. Panel row "Helper file test" before "Show the answers" and RELOADDATA in G.IDS as "moment"
--   2. Missing WuberHelperData handled safely and stored in WuberLabDB.facts["RELOADDATA"]
--   3. Present WuberHelperData records v, made, and counts per realm type and faction (counts only; never player names)
--   4. Updated WuberHelperData after reload records the new made and counts
--   5. Secret or malformed WuberHelperData handled safely without errors; nothing sent
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, addons = { "Wuber", "WuberLab" } })
	settle(w)
	return w, c, function() clean(w) end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function dumpStrings(tbl, out)
	out = out or {}
	if type(tbl) == "string" then
		out[#out + 1] = tbl
	elseif type(tbl) == "table" then
		for k, v in pairs(tbl) do
			if type(k) == "string" then out[#out + 1] = k end
			dumpStrings(v, out)
		end
	end
	return out
end

local function panelRow(G, label)
	for i, row in ipairs(G.PANEL) do
		if row[1] == label then return i, row end
	end
	return nil, nil
end

test("lab 262 helper file: panel row before Show the answers and RELOADDATA in G.IDS", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local idx = panelRow(G, "Helper file test")
	local showIdx = panelRow(G, "Show the answers")
	ok(idx, "Helper file test button in G.PANEL")
	ok(showIdx and idx < showIdx, "Helper file test before Show the answers")

	local kind = nil
	for _, row in ipairs(G.IDS) do
		if row[1] == "RELOADDATA" then kind = row[3] break end
	end
	eq(kind, "moment", "RELOADDATA is moment in G.IDS")
	done()
end)

test("lab 262 helper file: missing WuberHelperData stores present=false and sends nothing", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.HelperFilePress) == "function", "G.HelperFilePress exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	c.env.WuberHelperData = nil
	local _, row = panelRow(G, "Helper file test")
	local rec = row[3]()
	eq(rec.present, false, "present is false when WuberHelperData is nil")
	local list = facts(c, "RELOADDATA")
	eq(#list, 1, "one RELOADDATA entry saved")
	eq(list[1].a.present, false)

	eq(c.sent or 0, sent0, "no addon message sent")
	eq(#(w.whispers or {}), wh0, "no whisper sent")
	eq(#(w.macros or {}), mac0, "no macro touched")
	eq(#(w.invites or {}), inv0, "no invite sent")
	done()
end)

test("lab 262 helper file: reads v, made, and counts only; detects changed made after reload", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	c.env.WuberHelperData = {
		v = 1,
		made = 1765093320,
		["EU-PvE"] = {
			H = { "Mia Farwalker|d|1765091400|3", "Dan Oakhollow|r|0|0" },
			A = { "Tia Stonepath|d|1765091400|1" },
		},
		["US-PvP"] = {
			H = {},
		},
	}

	local rec1 = G.HelperFilePress()
	eq(rec1.present, true)
	eq(rec1.v, 1)
	eq(rec1.made, 1765093320)
	eq(rec1.total, 3)
	eq(rec1.counts["EU-PvE"].H, 2)
	eq(rec1.counts["EU-PvE"].A, 1)
	eq(rec1.counts["US-PvP"].H, 0)

	local list = facts(c, "RELOADDATA")
	eq(#list, 1)
	eq(list[1].a.v, 1)
	eq(list[1].a.made, 1765093320)
	ok(list[1].line:find("v=1", 1, true), "line includes v=1")
	ok(list[1].line:find("made=1765093320", 1, true), "line includes made")
	ok(list[1].line:find("EU-PvE", 1, true), "line includes realm type")

	local dumped = table.concat(dumpStrings(list), "\n")
	ok(not dumped:find("Mia Farwalker", 1, true), "never stores player names")
	ok(not dumped:find("Dan Oakhollow", 1, true), "never stores player names")
	ok(not dumped:find("Tia Stonepath", 1, true), "never stores player names")

	-- Simulate newer data loaded after /reload
	c.env.WuberHelperData = {
		v = 1,
		made = 1765094220,
		["EU-PvE"] = {
			H = { "Mia Farwalker|d|1765091400|3", "Dan Oakhollow|r|0|0", "New Driver|d|1765094000|1" },
			A = { "Tia Stonepath|d|1765091400|1" },
		},
	}
	local rec2 = G.HelperFilePress()
	eq(rec2.made, 1765094220)
	eq(rec2.total, 4)
	list = facts(c, "RELOADDATA")
	eq(#list, 2)
	ok(list[2].a.made ~= list[1].a.made, "made changed between presses")

	eq(c.sent or 0, sent0)
	eq(#(w.whispers or {}), wh0)
	eq(#(w.macros or {}), mac0)
	eq(#(w.invites or {}), inv0)
	done()
end)

test("lab 262 helper file: secret and malformed WuberHelperData handled safely", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts

	c.env.WuberHelperData = "not a table"
	local r1 = G.HelperFilePress()
	eq(r1.present, false)

	c.env.WuberHelperData = H.SECRET
	local r2 = G.HelperFilePress()
	eq(r2.present, false)

	c.env.WuberHelperData = {
		v = H.SECRET,
		made = H.SECRET,
		["EU-PvE"] = { H = H.SECRET, A = "bad" },
	}
	local r3 = G.HelperFilePress()
	eq(r3.present, true)
	eq(r3.v, "secret")
	eq(r3.made, "secret")
	eq(r3.total, 0)
	done()
end)
