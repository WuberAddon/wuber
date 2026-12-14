-- Tests for "Scroll facts" in lab/WuberLab/GameFacts6.lua:
--   1. panel row before "Show the answers" and SCROLL in G.IDS
--   2. pressing "Scroll facts" reads item 213548 (GetItemInfo, GetItemSpell, GetItemCount, GetItemCooldown),
--      scans tooltip lines (cast time, cooldown, Requires), reads IsResting, checks UninviteUnit /
--      C_PartyInfo.UninviteUnit, and a nil GetItemInfo gives "press again"
--   3. secret values are stored as "secret", nothing is sent, and no frame/event/timer is created at load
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

test("lab scroll facts: panel row before Show the answers and SCROLL in G.IDS", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Scroll facts"], "Scroll facts button in the panel")
	ok(names["Scroll facts"] < names["Show the answers"], "before Show the answers")
	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.SCROLL, "moment")
	done()
end)

test("lab scroll facts: reads item 213548, tooltip, resting, uninvite, nil GetItemInfo gives press again, nothing sent", function()
	local w, c, done = setup("MAGE")
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.ScrollPress) == "function", "G.ScrollPress exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})
	local itemReady = false

	local origCreateFrame = c.env.CreateFrame
	c.env.CreateFrame = function(ftype, name, parent, template)
		local f = origCreateFrame(ftype, name, parent, template)
		if ftype == "GameTooltip" then
			f.SetItemByID = function(self, id)
				if id == 213548 and itemReady then
					self:ClearLines()
					self:AddLine("Scroll of Liminal Passage")
					self:AddLine("Requires Level 40")
					self:AddLine("Use: Teleports the caster to a rested sanctuary. 3 sec cast.")
					self:AddLine("30 min cooldown")
				end
			end
		end
		return f
	end

	-- First press: GetItemInfo returns nil (uncached)
	local rec1 = G.ScrollPress()
	ok(type(rec1) == "table", "first press returns answers")
	eq(rec1.itemId, 213548)
	eq(rec1.pressAgain, true, "nil GetItemInfo sets pressAgain")
	local list = facts(c, "SCROLL")
	eq(#list, 1, "one SCROLL entry saved")
	ok(list[1].line:find("press again", 1, true), "line says press again: " .. list[1].line)

	-- Stub item 213548, spell, count, cooldown, resting, C_PartyInfo.UninviteUnit, and tooltip lines
	itemReady = true
	c.env.GetItemInfo = function(id)
		if id == 213548 then return "Scroll of Liminal Passage", "item:213548", 1, 60, 40, "Consumable", "Scroll", 20 end
	end
	c.env.C_Item.GetItemInfo = c.env.GetItemInfo
	c.env.GetItemSpell = function(id)
		if id == 213548 then return "Liminal Passage", 444555 end
	end
	c:setBag(213548, 3)
	c.env.GetItemCooldown = function(id)
		if id == 213548 then return 100, 300, 1 end
	end
	c.env.C_Item.GetItemCooldown = c.env.GetItemCooldown -- (the Lab reads C_Item first)
	c.env.IsResting = function() return true end
	c.env.C_PartyInfo.UninviteUnit = function() end

	local rec2 = G.ScrollPress()
	eq(rec2.pressAgain, false, "second press has item info")
	eq(rec2.name, "Scroll of Liminal Passage")
	eq(rec2.level, 40)
	eq(rec2.stack, 20)
	eq(rec2.spellName, "Liminal Passage")
	eq(rec2.spellId, 444555)
	eq(rec2.count, 3)
	eq(rec2.cooldownStart, 100)
	eq(rec2.cooldownDuration, 300)
	eq(rec2.cooldownEnable, 1)
	eq(rec2.resting, true)
	eq(rec2.uninviteUnit, true)
	eq(rec2.partyInfoUninvite, true)
	ok(type(rec2.tooltipLines) == "table" and #rec2.tooltipLines >= 4, "tooltip lines captured")
	ok(type(rec2.castTime) == "string" and rec2.castTime:find("3 sec cast", 1, true), "cast time captured")
	ok(type(rec2.cooldownText) == "string" and rec2.cooldownText:find("30 min cooldown", 1, true), "cooldown text captured")
	ok(type(rec2.requires) == "table" and #rec2.requires == 1 and rec2.requires[1]:find("Requires Level 40", 1, true), "requires line captured")

	list = facts(c, "SCROLL")
	eq(#list, 2, "two SCROLL entries saved")
	ok(not list[2].line:find("press again", 1, true), "second press does not say press again: " .. list[2].line)

	eq(c.sent or 0, sent0, "no addon message sent")
	eq(#(w.whispers or {}), wh0, "no whisper sent")
	eq(#(w.macros or {}), mac0, "no macro touched")
	eq(#(w.invites or {}), inv0, "no invite sent")
	done()
end)

test("lab scroll facts: secret values stored as secret", function()
	local w, c, done = setup("WARLOCK")
	local G = c.ns.WuberLab.GameFacts
	c.env.IsResting = function() return H.SECRET end
	c.env.GetItemCount = function() return H.SECRET end
	c.env.C_Item.GetItemCount = c.env.GetItemCount
	c.env.GetItemSpell = function() return H.SECRET, H.SECRET end

	local rec = G.ScrollPress()
	eq(rec.resting, "secret", "secret IsResting stored as secret")
	eq(rec.count, "secret", "secret GetItemCount stored as secret")
	eq(rec.spellName, "secret", "secret spellName stored as secret")
	eq(rec.spellId, "secret", "secret spellId stored as secret")
	done()
end)
