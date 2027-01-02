-- 2.8.2: the Wuber Helper's list is loaded, but not for this character's realm type or side. The game names no realm
-- on WoW Forever, so a character on a server Wuber has no memory of has no realm type in game, while the player picked
-- one in the Helper: the Helper's one list for this side is used then. When no list fits, W.HelperStatus says "elsewhere"
-- (never "none"), and a realm type picked in Settings later loads the list with no /reload.
-- (4.2.1) The Helper is retired: the signal bars' tip names it in none of these cases.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local PVP = "CAMWOW EU5 Realm 5 PvP"
local PVE = "CAMWOW EU1 Realm 1 PvE"

-- Shaped as the Helper 1.1.4 writes it (names made up).
local function helperFile(now, lists, age)
	local d = { v = 1, made = now - (age or 60), checked = now - (age or 60), helper = "1.1.4" }
	for rs, byFac in pairs(lists) do d[rs] = byFac end
	return d
end
local TWO = { "Moxie Gearspark|d|0|0", "Bramble Tinkerwick|r|0|0" }

local function client(w, realm, faction, lists, age)
	local c = w:addClient("Rider Elsewhere", { spot = "Orgrimmar", class = "MAGE", faction = faction, realm = realm, allowMissing = true })
	c.env.WuberHelperData = helperFile(c.env.time(), lists, age)
	c.W.Mod("Net.Discovery").loadHelperList()
	return c
end

local function tipOf(c)
	c.W.UI.Toggle(true)
	c.W.UI.UpdateStatusBar()
	local sig = c.W.UI.state.phone.signal
	local body = sig.wuberTip and sig.wuberTip.text
	if type(body) == "function" then return body(sig) end
	return body or ""
end

-- the tip every player has: the network's line and what a click does, and no word of the Helper
local function plainTip(c)
	local tip = tipOf(c)
	ok(not tip:find("Helper", 1, true), "the tip names no Helper: " .. tip)
	ok(tip:find("Few drivers? Click to see how Wuber finds them", 1, true), "it ends with what a click does: " .. tip)
end

test("helper elsewhere 282: no realm type in game, one Helper list for this side -> that list is used", function()
	local w = T.newWorld({ realm = "" })
	local c = client(w, "", "Alliance", { ["EU-PvP"] = { A = TWO } })
	-- (2.8.2, zero setup) the Helper's one list is the player's own pick there: Wuber takes it as a guess (never saved or sent)
	eq(c.W.Ruleset(), "EU-PvP", "the game names no realm, Wuber has no memory: the Helper's one list says it")
	eq(c.W.RulesetSource(), "helperlist")
	eq(c.W.HelperStatus(), "ok", "the Helper's own list for this side is used")
	local info = c.W.HelperListInfo()
	eq(info and info.count, 2, "both names loaded")
	eq(info and info.drivers, 1, "one driver")
	T.clean(w)
end)

test("helper elsewhere 282: list for another realm type -> 'elsewhere', not 'none', and the tip names no Helper", function()
	local w = T.newWorld({ realm = PVE })
	local c = client(w, PVE, "Alliance", { ["EU-PvP"] = { A = TWO } })
	eq(c.W.Ruleset(), "EU-PvE", "the game names EU-PvE")
	eq(c.W.HelperStatus(), "elsewhere", "a list is loaded, just not for this character")
	eq(c.W.HelperListInfo(), nil, "no list in use")
	local e = c.W.HelperElsewhere()
	eq(e and e.rs, "EU-PvE", "what this character is") eq(e and e.held[1].rs, "EU-PvP", "what the list is for")
	plainTip(c)
	T.clean(w)
end)

test("helper elsewhere 282: list for the other side -> 'elsewhere', and the tip names no Helper", function()
	local w = T.newWorld({ realm = PVP })
	local c = client(w, PVP, "Horde", { ["EU-PvP"] = { A = TWO } })
	eq(c.W.HelperStatus(), "elsewhere", "Alliance list, Horde character")
	local e = c.W.HelperElsewhere()
	eq(e and e.fac, "H", "this character's side") eq(e and e.held[1].fac, "A", "the list's side")
	plainTip(c)
	T.clean(w)
end)

test("helper elsewhere 282: no realm type in game, two Helper lists -> 'elsewhere', the tip names no Helper; a pick in Settings loads it", function()
	local w = T.newWorld({ realm = "" })
	local c = client(w, "", "Alliance", { ["EU-PvP"] = { A = TWO }, ["EU-PvE"] = { A = { "Pip Cogwhistle|d|0|0" } } })
	eq(c.W.HelperStatus(), "elsewhere", "which of the two cannot be told")
	local e = c.W.HelperElsewhere()
	eq(e and e.rs, nil, "no server type known") eq(e and #e.held, 2, "two lists held")
	plainTip(c)
	ok(c.W.SetRuleset("EU-PvP"), "the player picks EU-PvP in Settings")
	eq(c.W.HelperStatus(), "ok", "the list is used at once, no /reload")
	eq(c.W.HelperListInfo().count, 2, "the EU-PvP list")
	T.clean(w)
end)

test("helper elsewhere 282: a stopped Helper's old list for another realm type -> 'stale', and the tip names no Helper", function()
	local w = T.newWorld({ realm = PVE })
	local c = client(w, PVE, "Alliance", { ["EU-PvP"] = { A = TWO } }, 3 * 3600)
	eq(c.W.HelperStatus(), "stale", "last checked 3 hours ago: the Helper is not running")
	plainTip(c)
	T.clean(w)
end)

test("helper elsewhere 282: no file at all -> still 'none'", function()
	local w = T.newWorld({ realm = PVP })
	local c = w:addClient("Rider Nofile", { spot = "Orgrimmar", class = "MAGE", faction = "Alliance", realm = PVP, allowMissing = true })
	eq(c.W.HelperStatus(), "none", "not installed is still not installed")
	T.clean(w)
end)
