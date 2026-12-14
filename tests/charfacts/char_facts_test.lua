-- Core.Base W.SaveCharFacts: the saved file says each character's side, server id and realm type, so a tool that
-- reads the file (the Wuber Helper) need not ask the player. Nothing here is shown or sent.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

-- A made-up player GUID on server id "id" (the game's shape: Player-<server id>-<hex>).
local function guid(id, n)
	return ("Player-%d-%08X"):format(id, n or 1)
end

-- Build 71037: the game names no realm at all.
local function noRealmName(c, id, n)
	c.realm = ""
	c.env.GetRealmName = function() return "" end
	c.env.GetNormalizedRealmName = function() return "" end
	c.env.UnitFullName = function() return c.name, "" end
	if id then c.env.UnitGUID = function() return guid(id, n) end end
end

local function namedRealm(c, realm, id, n)
	c.realm = realm
	c.env.GetRealmName = function() return realm end
	if id then c.env.UnitGUID = function() return guid(id, n) end end
end

local function entry(c)
	return c.W.db.chars[c.W.myKey]
end

-- A loading screen (and the end of a login): the moment Wuber writes the facts down.
local function loadingScreen(w, c)
	c:fire("PLAYER_ENTERING_WORLD", false, false)
	w:advance(0.1)
end

test("char facts: a Horde and an Alliance character each have their side saved from login", function()
	local w = newWorld()
	local h = w:addClient("Horde Char", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	local a = w:addClient("Alliance Char", { spot = "Orgrimmar", class = "MAGE", faction = "Alliance" })
	settle(w)
	eq(type(h.W.SaveCharFacts), "function", "W.SaveCharFacts exists")
	eq(entry(h).faction, "H", "the Horde character's saved side")
	eq(entry(a).faction, "A", "the Alliance character's saved side")
	eq(h.W.Faction(), "H", "the saved side is the one the beacon carries (Horde)")
	eq(a.W.Faction(), "A", "the saved side is the one the beacon carries (Alliance)")
	clean(w)
end)

test("char facts: a neutral Pandaren has no side saved, then the side it picks; a stale side is dropped for a neutral character", function()
	local w = newWorld()
	local c = w:addClient("Panda Char", { spot = "Orgrimmar", class = "MAGE", faction = "Neutral" })
	settle(w)
	eq(c.env.UnitFactionGroup("player"), "Neutral", "the game calls it Neutral")
	eq(entry(c).faction, nil, "no side is saved for a neutral character")

	-- it picks the Alliance: the game moves it to its capital through a loading screen
	c.player.faction = "Alliance"
	loadingScreen(w, c)
	eq(entry(c).faction, "A", "the picked side is saved after the loading screen")

	-- a deleted character's name taken by a new neutral one: the old side must not stay
	entry(c).faction = "H"
	c.player.faction = "Neutral"
	loadingScreen(w, c)
	eq(entry(c).faction, nil, "a neutral character keeps no older side")
	clean(w)
end)

test("char facts: while the game gives no answer about the side, the saved one stays", function()
	local w = newWorld()
	local c = w:addClient("Quiet Char", { spot = "Orgrimmar", class = "WARLOCK", faction = "Alliance" })
	settle(w)
	eq(entry(c).faction, "A", "saved at login")
	for _, answer in ipairs({ "nothing", "empty", "odd", "error", "missing" }) do
		if answer == "nothing" then c.env.UnitFactionGroup = function() return nil end
		elseif answer == "empty" then c.env.UnitFactionGroup = function() return "" end
		elseif answer == "odd" then c.env.UnitFactionGroup = function() return "Pirates" end
		elseif answer == "error" then c.env.UnitFactionGroup = function() error("not now") end
		else c.env.UnitFactionGroup = nil end
		loadingScreen(w, c)
		eq(entry(c).faction, "A", "the saved side stays when the game says " .. answer)
	end
	clean(w)
end)

-- Every realm kind the game can name, in both regions: the saved realm type is the one Wuber works out.
local KINDS = {
	{ "PvE", "PvE" }, { "Normal", "PvE" }, { "PvP", "PvP" }, { "RP", "RP" }, { "Roleplay", "RP" },
	{ "RP PvP", "RPPvP" }, { "RP-PvP", "RPPvP" }, { "Hardcore", "HC" }, { "HC", "HC" },
}

test("char facts: every realm kind in both regions and on both sides: realm type, side and server id are saved", function()
	local w = newWorld()
	local clients = {
		Horde = w:addClient("Kind Horde", { spot = "Orgrimmar", class = "MAGE", faction = "Horde" }),
		Alliance = w:addClient("Kind Alliance", { spot = "Orgrimmar", class = "MAGE", faction = "Alliance" }),
	}
	settle(w)
	local n = 0
	for _, region in ipairs({ "EU", "US" }) do
		for _, kind in ipairs(KINDS) do
			for _, side in ipairs({ "Horde", "Alliance" }) do
				n = n + 1
				local c, id = clients[side], 7000 + n
				local what = side .. " on a " .. region .. " " .. kind[1] .. " realm"
				c.W.db.chars[c.W.myKey] = nil -- as a character Wuber has never seen
				namedRealm(c, "CAMWOW " .. region .. "3 Realm 2 " .. kind[1], id, n)
				loadingScreen(w, c)
				local e = entry(c)
				eq(type(e), "table", what .. ": the character has an entry")
				eq(e.ruleset, region .. "-" .. kind[2], what .. ": realm type")
				eq(e.faction, side == "Horde" and "H" or "A", what .. ": side")
				eq(e.server, id, what .. ": server id")
				eq(e.rulesetChosen, nil, what .. ": a realm type the game names is not marked as the player's pick")
			end
		end
	end
	eq(n, 36, "9 realm names x 2 regions x 2 sides")
	clean(w)
end)

test("char facts: the game names no realm: the server id is still saved, and the realm type once it is known", function()
	local w = newWorld()
	-- nothing known: no realm type, but the server id (the best fact there is)
	local c = w:addClient("Nameless One", { spot = "Orgrimmar", class = "WARLOCK", faction = "Alliance" })
	noRealmName(c, 9871, 1)
	loadingScreen(w, c)
	eq(c.W.Ruleset(), nil, "no realm type is known")
	eq(entry(c).ruleset, nil, "none is saved (nothing is guessed)")
	eq(entry(c).server, 9871, "the server id is saved")
	eq(entry(c).faction, "A", "the side is saved")

	-- the player picks the realm type in Settings: saved, and marked as their pick
	eq(c.W.SetRuleset("US-HC"), true, "the player picks US Hardcore")
	loadingScreen(w, c)
	eq(entry(c).ruleset, "US-HC", "the picked realm type is saved")
	eq(entry(c).rulesetChosen, true, "marked as the player's pick")
	eq(entry(c).server, 9871, "the server id stays")

	-- a second character of the account on the same server id: it gets the realm type without ever asking for it
	local second = w:addClient("Nameless Two", { spot = "Orgrimmar", class = "MAGE", faction = "Horde", saved = { Wuber = c.W.db } })
	noRealmName(second, 9871, 2)
	loadingScreen(w, second)
	eq(entry(second).ruleset, "US-HC", "the account's memory of the server id fills the second character's realm type")
	eq(entry(second).server, 9871, "its server id is saved")
	eq(entry(second).faction, "H", "its own side is saved")
	eq(second.W.db.chars[c.W.myKey].faction, "A", "the first character's side is untouched")

	-- a founders' server id: the realm type is known from the id alone
	local f = w:addClient("Nameless Three", { spot = "Orgrimmar", class = "MAGE" })
	noRealmName(f, 6939, 3)
	loadingScreen(w, f)
	eq(entry(f).ruleset, "EU-PvE", "a founders' server id gives EU-PvE")
	eq(entry(f).server, 6939, "and its id is saved")
	clean(w)
end)

test("char facts: a GUID that is not a player's gives no server id, and a new server id replaces the old one", function()
	local w = newWorld()
	local c = w:addClient("Moved Char", { spot = "Orgrimmar", class = "WARLOCK" })
	for _, bad in ipairs({ "", "Creature-0-1-2-3-4-0000000001", "Player-abc-00000001", "Player-12" }) do
		c.env.UnitGUID = function() return bad end
		loadingScreen(w, c)
		eq(entry(c).server, nil, "no server id from the GUID '" .. bad .. "'")
	end
	c.env.UnitGUID = function() return guid(9001) end
	loadingScreen(w, c)
	eq(entry(c).server, 9001, "the server id is saved")
	c.env.UnitGUID = function() return nil end
	loadingScreen(w, c)
	eq(entry(c).server, 9001, "it stays while the game gives no GUID")
	c.env.UnitGUID = function() return guid(9002) end
	loadingScreen(w, c)
	eq(entry(c).server, 9002, "a character moved to another server has the new id")
	clean(w)
end)

test("char facts: nothing is saved under an unknown name; the facts are saved once the name is known", function()
	local w = newWorld()
	local c = w:addClient("Late Name", { spot = "Orgrimmar", class = "WARLOCK", faction = "Alliance" })
	settle(w)
	local W = c.W
	local name, key = W.myName, W.myKey
	W.db.chars[key] = nil
	-- the name is not known yet (the game can say so at login)
	local realUnitName = c.env.UnitName
	c.env.UnitName = function() return nil end
	W.myName, W.myKey = "?", "?"
	eq(W.SaveCharFacts(), nil, "nothing to save under an unknown name")
	eq(W.db.chars["?"], nil, "no entry is made for the unknown name")
	eq(W.db.chars[key], nil, "and none for the character yet")
	-- the world is loaded: the name is known, and the facts are written
	c.env.UnitName = realUnitName
	namedRealm(c, "CAMWOW EU1 Realm 1 PvP", 9111)
	loadingScreen(w, c)
	eq(W.myKey, key, "the name is learnt (" .. tostring(name) .. ")")
	eq(type(W.db.chars[key]), "table", "the character has its entry")
	eq(W.db.chars[key].faction, "A", "with its side")
	eq(W.db.chars[key].ruleset, "EU-PvP", "its realm type")
	eq(W.db.chars[key].server, 9111, "and its server id")
	clean(w)
end)

test("char facts: saving them sends nothing, prints nothing and changes no setting", function()
	local w = newWorld()
	local c = w:addClient("Silent Char", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	settle(w)
	w:advance(120)
	local W = c.W
	local before = {}
	for k, v in pairs(entry(c)) do before[k] = v end
	local sent, said = #w.addonLog, #c.chatLines
	c.env.UnitGUID = function() return guid(9222) end
	local side, server = W.SaveCharFacts()
	eq(side, "H", "returns the side")
	eq(server, 9222, "and the server id")
	eq(#w.addonLog, sent, "no addon message is sent")
	eq(#c.chatLines, said, "nothing is printed to chat")
	for k, v in pairs(entry(c)) do
		if k ~= "server" then eq(v, before[k], "the character's saved '" .. tostring(k) .. "' is unchanged") end
	end
	for k in pairs(before) do ok(entry(c)[k] ~= nil, "the character's saved '" .. tostring(k) .. "' is still there") end
	clean(w)
end)
