-- Tests for "Eats facts" in lab/WuberLab/GameFacts6.lua:
--   1. panel row before "Show the answers" and EATS in G.IDS
--   2. pressing "Eats facts" stores 14 item rows and 14 spell rows; a nil GetItemInfo gives "press again"
--   3. a secret UnitLevel is stored as "secret"; on a Mage IsPlayerSpell/IsSpellKnown are read; trade calls checked; nothing sent
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup(class)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = class or "WARLOCK", level = 60, money = 100000, addons = { "Wuber", "WuberLab" } })
	settle(w)
	return w, c, function() clean(w) end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

test("lab eats facts: panel row before Show the answers and EATS in G.IDS", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Eats facts"], "Eats facts button in the panel")
	ok(names["Eats facts"] < names["Show the answers"], "before Show the answers")
	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.EATS, "moment")
	done()
end)

test("lab eats facts: 14 items and 14 spells, nil GetItemInfo gives press again, nothing sent", function()
	local w, c, done = setup("WARLOCK")
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.EatsPress) == "function", "G.EatsPress exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	-- First press: harness GetItemInfo returns nil on first ask and schedules cache
	local rec1 = G.EatsPress()
	ok(type(rec1) == "table", "first press returns answers")
	eq(#rec1.items, 14, "14 item rows")
	eq(#rec1.spells, 14, "14 spell rows")
	eq(rec1.pressAgain, true, "nil GetItemInfo sets pressAgain")
	local list = facts(c, "EATS")
	eq(#list, 1, "one EATS entry saved")
	ok(list[1].line:find("press again", 1, true), "line says press again: " .. list[1].line)
	eq(rec1.isMage, false, "not a Mage")
	eq(rec1.spells[1].playerSpell, nil, "IsPlayerSpell not read on non-Mage")
	eq(rec1.spells[1].spellKnown, nil, "IsSpellKnown not read on non-Mage")
	eq(rec1.level, 60, "plain UnitLevel")
	eq(rec1.tradeTargetItemInfo, true, "GetTradeTargetItemInfo exists")
	eq(rec1.tradeTargetItemLink, true, "GetTradeTargetItemLink exists, as in the real client")

	-- Advance so GetItemInfo caches all 14 items, then press again
	w:advance(1)
	local rec2 = G.EatsPress()
	eq(rec2.pressAgain, false, "second press has all 14 items")
	eq(#rec2.items, 14, "still 14 item rows")
	ok(type(rec2.items[1].name) == "string" and rec2.items[1].name ~= "nil", "item name populated")
	eq(rec2.items[1].level, 1, "item minLevel populated")
	eq(rec2.items[1].stack, 20, "item stack size populated")
	list = facts(c, "EATS")
	eq(#list, 2, "two EATS entries saved")
	ok(not list[2].line:find("press again", 1, true), "second press does not say press again: " .. list[2].line)

	eq(c.sent or 0, sent0, "no addon message sent")
	eq(#(w.whispers or {}), wh0, "no whisper sent")
	eq(#(w.macros or {}), mac0, "no macro touched")
	eq(#(w.invites or {}), inv0, "no invite sent")
	done()
end)

test("lab eats facts: secret UnitLevel is stored as secret, Mage reads spellbook", function()
	local w, c, done = setup("MAGE")
	local G = c.ns.WuberLab.GameFacts
	c.env.UnitLevel = function() return H.SECRET end
	c.env.C_Spell.GetSpellName = function(id) return "Spell " .. tostring(id) end
	c.env.IsPlayerSpell = function(id) return id == 10140 end
	c.env.IsSpellKnown = function(id) return id == 10140 or id == 5504 end
	c.env.GetTradeTargetItemLink = function() return nil end

	local rec = G.EatsPress()
	eq(rec.level, "secret", "secret UnitLevel stored as secret")
	eq(rec.isMage, true, "Mage detected")
	eq(rec.tradeTargetItemInfo, true)
	eq(rec.tradeTargetItemLink, true)

	local bySpell = {}
	for _, s in ipairs(rec.spells) do bySpell[s.id] = s end
	eq(bySpell[10140].name, "Spell 10140")
	eq(bySpell[10140].playerSpell, true)
	eq(bySpell[10140].spellKnown, true)
	eq(bySpell[5504].playerSpell, false)
	eq(bySpell[5504].spellKnown, true)
	done()
end)
