-- Module: Core.Base
-- Purpose: identity and constants (W.VERSION, PREFIX, CHANNEL, CREATOR), rulesets and seed drivers (the
--   W.SEEDS block tools/build-seeds.js rewrites), secret-value guards (W.Plain/Str/Num), saved-settings
--   defaults and W.InitDB / W.Char.
-- API: W.ADDON, Wuber, W.VERSION, W.PREFIX, W.CHANNEL, W.PROTO, W.CREATOR, W.IsCreator, W.IsFounder, W.IsVig, W.VigGold,
--   W.CheckVigCode, W.VigSpelling, W.VigProof, W.UnlockVig, W.VigFlag, W.VIG_REVOKED, W.MIN_PRICE, W.MIN_PRICE_HEARD,
--   W.SCROLL_HOP_ON, W.MANY_DRIVERS_ON, W.FOUNDER_RULESET, W.SERVER_TYPES, W.RulesetOf, W.Ruleset, W.NamedRuleset, W.ServerId, W.SetRuleset, W.RulesetChosen, W.RulesetSource, W.RulesetKnown, W.RulesetDoubt, W.RulesetSure, W.OnFounderRuleset, W.SaveCharFacts, W.SEEDS, W.SEED_FOUNDERS, W.SeedList,
--   W.IsSeed, W.PIONEERS, W.PIONEER_NO, W.PIONEER_PLACES, W.PIONEER_LEFT, W.PioneerKind, W.PioneerNo, W.IsPioneer, W.AnyPioneers, W.PioneerNames, W.Plain, W.Str, W.Num, W.DEFAULTS,
--   W.CHAR_DEFAULTS, W.InitDB, W.Char, W.Advanced, W.SetAdvanced, W.XMAS_HAT_TEX, W.IsXmasDay, W.XmasPreview, W.SetXmasPreview, W.XmasHatOn,
--   W.BALLER_HOUR_TIP, W.WUBER_HOUR_PRICE, W.BallerTipFor, W.RealmClock, W.RealmDay, W.WuberHourWindow, W.WuberHourHeard, W.CheckWuberHour
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires SETTINGS (advanced, from W.SetAdvanced), WUBER_HOUR_CHANGED
-- Standalone: no
-- Test: tests/core/base_test.lua
-- From: Core.lua 1-274 (Wuber 2.2.1)
--
-- Rule for new code: read the game before logout, never at PLAYER_LOGOUT (the game answers wrongly then: no gold, no
-- map, not resting). Saved data can also load empty while the file is intact: keep only preferences in it and work
-- the rest out from the live game (W.Ruleset does; an empty WuberDB is today taken for a new install).
--
-- Wuber: a "call a summon" network for WoW Forever.
-- Core: the namespace every file shares, saved settings, events, timers, and the small
-- helpers for values the 1.60.1 client may keep secret. Nothing here draws or talks.

local ADDON, W = ...
-- (localisation) a /reload right after an update runs the old file list (a new file needs a game restart), so
-- Core/Locale.lua may be missing: the words then read their English keys instead of stopping with a Lua error.
if not W.L then
	W.L = setmetatable({}, { __index = function(_, k) return k end })
	W.LC = function(_, text) return text end
	W.Lf = function(fmt, ...)
		local ok, text = pcall(string.format, fmt, ...)
		return ok and text or tostring(fmt)
	end
	W.Plural = function(n, one, many, ...)
		local ok, text = pcall(string.format, n == 1 and one or many, n, ...)
		return ok and text or tostring(many)
	end
	W.LWords = function(build)
		local t = {}
		local src = build(t)
		if type(src) == "table" and src ~= t then
			for k, v in pairs(src) do t[k] = v end
		end
		return t
	end
end
local Mod = W.Module("Core.Base", {})
W.ADDON = ADDON
Wuber = W -- the one global (also read by tests and by /dump)

-- Internal builds say "a.b.c-dev" (PLAN-2.3.2 release rule): the update notice's strict a.b.c
-- parse ignores it, every version gate (W.VerAtLeast) reads it as a.b.c. Only the CurseForge build
-- says the plain number.
W.VERSION = "3.0.4"
-- A TEST install (the build the maintainer looks at in the game before it is published) is marked by one toc line,
-- "## X-Wuber-Test-Build: 1", that tools/test-build.py writes into the installed Wuber.toc only; the published zip
-- never has it (tools/make_release_zip.py refuses one that does). W.VERSION stays the plain number, because Leylines
-- and every version gate read it. What a marked build SENDS says "a.b.c-dev" (W.WireVersion): an older Wuber's strict
-- parse (Net.Update) ignores that, so the founder's test build never makes other players think a newer Wuber is out,
-- while W.VerAtLeast reads it as its number. A marked build also does not take the founder's word alone (Net.Update).
function W.IsTestBuild()
	local get = type(C_AddOns) == "table" and C_AddOns.GetAddOnMetadata or nil
	if type(get) ~= "function" then return false end
	local ok, v = pcall(get, ADDON, "X-Wuber-Test-Build")
	return ok and v == "1"
end
-- TEST BUILDS ONLY: the two-account test (W.LabCrewWaiver, set for the session and counted only beside the
-- marker) opens a driver on the live network, so that driver is private: she answers, invites and whispers only the
-- test's other account (W.LabCrewPartner), and her channel beacon goes out behind W.TEST_WRAP, a kind no released
-- Wuber reads (Net.Transport wraps it, a test build's Net.Inbox unwraps it).
W.TEST_WRAP = "LT~"
function W.LabPrivate()
	return W.LabCrewWaiver == true and W.IsTestBuild()
end
-- true: this character is private and name is not the partner (nobody is, while the partner is unknown)
function W.LabStranger(name)
	if not W.LabPrivate() then return false end
	local k = W.Key(W.Str(name))
	return k == nil or (k ~= W.Key(W.LabCrewPartner) and k ~= W.Key(W.UnitName("player")))
end
-- the version this window puts on the wire (beacon, ride request, crew hello, bell): W.VERSION, with "-dev" after it in a test install
function W.WireVersion()
	local v = W.VERSION
	if type(v) == "string" and not v:find("-", 1, true) and W.IsTestBuild() then return v .. "-dev" end
	return v
end
W.PREFIX = "WUBER"      -- addon message prefix (registered at login)
W.CHANNEL = "WuberNet"  -- the hidden chat channel the network runs on
W.PROTO = 1             -- protocol version carried in every message
-- The founder's characters (keys as W.Key), for the network alone (who is asked first, whose word on a new version counts, whose
-- name nobody else may wear): W.IsFounder. (3.0.0) They look like every other driver: W.IsCreator, which the screens ask, is
-- always false. Checked locally against
-- the names the game reports, so nobody can claim it over the network. Another player's name
-- only counts on the founders' ruleset (review 2.2 #12: anywhere else those names may be
-- anyone's); the player's own character always does.
W.CREATOR = { ["anita lift"] = true, ["farra way"] = true, ["hayley cab"] = true, ["wuber rocks"] = true }
function W.IsFounder(nameOrKey)
	local k = W.Key and W.Key(nameOrKey)
	if k == nil or W.CREATOR[k] ~= true then return false end
	local me = W.myKey
	if not me and W.UnitName and W.Key then me = W.Key(W.UnitName("player")) end
	if k == me then return true end
	return type(W.OnFounderRuleset) == "function" and W.OnFounderRuleset() == true
end
function W.IsCreator() return false end
-- VIG: a gold look and nothing else (3.0.0); never the order of drivers, price, trust or counts.
-- Since 2.9.6 the mark is a proof made for one character of one world (W.ProofCheck, Core.Proof). Each character keeps its own
-- in db.vigProofs; db.vig, the old account-wide unlock, means nothing here. What others claim: Net.Vig.
W.VIG_REVOKED = {} -- numbers of proofs that no longer count
local own = {} -- the last look at my own proof: text, key, world, serial
local function me()
	return W.myKey or (W.UnitName and W.Key and W.Key(W.UnitName("player"))) or nil
end

-- The name a proof must have been made for when the game calls somebody this, as W.ProofCheck takes it: the key of their own
-- row and no other reading of the name (the "-1" stands for a realm: W.Key then cuts nothing else off). None when W.Key cut off
-- more than a server's realm: that may be a part of somebody else's name. Second: whether the name can be read in one way only
-- (plain letters with one space: no "-" in it, no accents).
function W.VigSpelling(name)
	name = W.Str(name)
	local key = name and W.Key(name)
	if not key then return nil, false end
	local person, tail = name:match("^(.+)%-([^%-]+)$")
	if not (person and W.IsRealmTail(tail)) then person = name end
	if W.Key(person .. "-1") ~= key then return nil, false end
	return key .. "-1", person:find("^[A-Za-z]+ [A-Za-z]+$") ~= nil
end

-- The number of a proof made for the character being played, else false.
function W.CheckVigCode(code)
	if type(code) ~= "string" or not me() or type(W.ProofCheck) ~= "function" then return false end
	code = code:gsub("%s+", "")
	local ok, serial = pcall(W.ProofCheck, code, (W.VigSpelling(W.UnitName and W.UnitName("player") or me())))
	return ok and serial or false
end

-- My proof and its number while it checks out for the character being played, else nil.
function W.VigProof()
	local all, key = type(W.db) == "table" and W.db.vigProofs, me()
	local text = type(all) == "table" and key and all[key]
	if type(text) ~= "string" then return nil end
	local world = W.RulesetKnown()
	if own.text ~= text or own.key ~= key or own.world ~= world then
		own = { text = text, key = key, world = world, serial = W.CheckVigCode(text) }
	end
	if own.serial then return text, own.serial end
end

function W.IsVig(nameOrKey)
	-- (asked for every row of every list: most players have no proof of their own, so the usual no costs next to nothing)
	local all = type(W.db) == "table" and W.db.vigProofs
	local mine = type(all) == "table" and next(all) ~= nil
	local proven = type(W.VigProven) == "function" and W.VigProven(nameOrKey) == true
	if not (mine or proven) then return false end
	local k = W.Key and W.Key(nameOrKey)
	if k == nil then return false end
	if k == me() then return W.VigProof() ~= nil end
	return proven
end
function W.VigGold(nameOrKey)
	return W.IsVig(nameOrKey) and not W.IsCreator(nameOrKey)
end
function W.VigFlag()
	return W.VigProof() and "1" or nil
end

-- "/wuber vig <code>": nothing is said about a code that is not this character's.
function W.UnlockVig(code)
	if not W.CheckVigCode(code) then return false end
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return false end
	if type(db.vigProofs) ~= "table" then db.vigProofs = {} end
	db.vigProofs[me()] = code:gsub("%s+", "")
	db.vigAsked = true -- (Net.Vig: the line about new codes is not needed any more)
	local inFight = type(W.InCombat) == "function" and W.InCombat() == true
	if W.Plates and type(W.Plates.EnsureSelf) == "function" then
		if not inFight then
			pcall(W.Plates.EnsureSelf)
		elseif type(W.AfterCombat) == "function" then
			W.AfterCombat(function()
				if W.Plates and type(W.Plates.EnsureSelf) == "function" then pcall(W.Plates.EnsureSelf) end
			end)
		end
	end
	if type(W.SendBeacon) == "function" then pcall(W.SendBeacon) end
	if W.FX and type(W.FX.OnVig) == "function" then pcall(W.FX.OnVig) end
	return true
end
-- (3.0.0) What a player may SET and what is still HEARD from others are two numbers. An older Wuber lets its driver ask 50s
-- and its rider offer 50s, WUBER HOUR is 67s and a regular's own price may be under 1g: these are listed, booked and paid as said.
W.MIN_PRICE = 10000     -- 1g: the lowest fare a driver can set and a rider can offer (WUBER HOUR: W.WUBER_HOUR_PRICE)
W.MIN_PRICE_HEARD = 5000 -- 50s: the lowest fare that counts in a message, a request, an agreed ride or a saved one; a driver
                        -- beaconing less is not shown to riders at all. No player's own setting is held to this one.
W.USUAL_MOST = 100000   -- 10g: the most a place's button comes to while somebody there asks less (UI.Secure placeMaxCopper, W.DriverList.PlaceFirst)
W.TIMEGOLD_ON = true     -- 2.7.0: "time is gold" (W.OwnWay): fly-or-summon from the flight paths this character has; false = the old lines
W.SCROLL_HOP_ON = false -- 2.6.1: Scroll of Liminal Passage hop route switch (anti-abuse protection is on by default)
W.MANY_DRIVERS_ON = true -- 3.0.0: the driver list with short rows for many drivers (the rider's list reads it; false = the full cards)
W.RINGS_ON = true       -- 2.6.4: first-hand rings (Net.Rings and the Ring* files); a developer switch, no setting, no command, no saved value
W.RINGS_LISTS_ON = true  -- 2.6.4: the list message M and the new Q fields (Net.RingList); needs W.RINGS_ON, same kind of switch

---------------------------------------------------------------------------
-- Rulesets and seed drivers
---------------------------------------------------------------------------
-- Forever runs separate worlds per region and ruleset (EU / US; Normal = PvE, PvP, RP,
-- Hardcore): whispers don't cross them. The founders play on EU Normal, so only clients on
-- W.FOUNDER_RULESET ever whisper them (seed pings, driver announces) or crown them; anywhere
-- else their names may belong to other people.
W.FOUNDER_RULESET = "EU-PvE"
-- Server ids of the EU-PvE characters, as the middle part of a player GUID "Player-<id>-<hex>". Build 71037 names
-- no realm at all (GetRealmName "", UnitFullName no realm: the in-game realm census, recorded fact realm.name.empty71037), so W.Ruleset
-- falls back on this, only then. Evidence: the founders' own characters' GUIDs in the author's saved data show 6939
-- (Farra Way, Hayley Cab), 6941 (Wuber Rocks), 6947 (Anita Lift); chat on the same ruleset (channels never cross
-- rulesets) also shows 6841, 6855, 6937, 6945, 6949.
W.FOUNDER_SERVERS = { [6841] = true, [6855] = true, [6937] = true, [6939] = true, [6941] = true, [6945] = true,
	[6947] = true, [6949] = true }
-- (2.9.24) The servers whose realm type 3 or more installs of the Wuber Helper agree on (its list of 26 December 2026): the player
-- need not say it there, so nobody stands in a list of another realm type for want of an answer. [server id] = ruleset.
-- (2.9.25) The EU's RP-PvP servers too: fewer installs name them, and the drivers' own beacons say the same. The player's own pick
-- still goes first. A server whose players do not agree is not in it: a wrong type hides drivers who can be reached.
W.SERVER_TYPES = {}
for rs, ids in pairs({
	["US-PvE"] = { 6794, 6796, 6797, 6921, 6923, 6925, 6929, 6931, 6933 },
	["US-PvP"] = { 6798, 6800, 6801, 6922, 6924, 6926, 6930, 6932, 6934 },
	["US-RP"] = { 6928, 7055 },
	["US-RPPvP"] = { 6927, 6935 },
	["EU-PvE"] = { 6841, 6855, 6937, 6939, 6941, 6945, 6947, 6949 },
	["EU-PvP"] = { 6842, 6856, 6938, 6940, 6942, 6946, 6948, 6950 },
	["EU-RPPvP"] = { 6943, 6951 },
}) do
	for _, id in ipairs(ids) do W.SERVER_TYPES[id] = rs end
end
-- (2.9.25) A type 2.9.24 had built in, and saved, for a server whose players do not agree on it: not remembered there any more
-- (resolveRuleset), so nobody is left out by it. The player's own pick, and the game's own word, stand.
W.SERVER_UNSURE = { [6936] = "US-RPPvP" }

-- "CAMWOW EU5 Realm 5 PvE" -> "EU-PvE"; "... US2 Realm 1 PvP" -> "US-PvP"; also RP, RPPvP
-- and HC (Hardcore). The internal realm numbers are ignored. nil when the name carries no
-- region or no ruleset.
local RULE_WORDS = { pve = "PvE", normal = "PvE", pvp = "PvP", rp = "RP", rppvp = "RPPvP", ["rp-pvp"] = "RPPvP",
	hardcore = "HC", hc = "HC" }
local RULE_SUFFIXES = { "rppvp", "hardcore", "normal", "pve", "pvp", "rp", "hc" }
local rulesetCache, rulesetCacheN = {}, 0
function W.RulesetOf(realm)
	if type(realm) ~= "string" or realm == "" then return nil end
	local hit = rulesetCache[realm]
	if hit ~= nil then return hit or nil end
	-- "Roleplay" is RP; "RP PvP" and "RP-PvP" are one ruleset, not the last word's
	local low = realm:lower():gsub("roleplay", "rp"):gsub("%f[%a]rp[%s%-]+pvp", "rppvp")
	local region, rule
	for token in low:gmatch("[%w%-]+") do
		local t = token:gsub("%-$", "")
		if not region then
			local r = t:match("^(eu)%d*$") or t:match("^(us)%d*$")
			if r then region = r:upper() end
		end
		if RULE_WORDS[t] then rule = RULE_WORDS[t] end
	end
	if not (region and rule) and not low:find("%s") then
		-- a normalised name ("CAMWOWEU5Realm5PvE")
		region = region or ((low:find("eu%d") and "EU") or (low:find("us%d") and "US") or nil)
		for i = 1, #RULE_SUFFIXES do
			local w = RULE_SUFFIXES[i]
			if low:sub(-#w) == w then
				rule = rule or RULE_WORDS[w]
				break
			end
		end
	end
	local res = (region and rule) and (region .. "-" .. rule) or false
	if rulesetCacheN >= 64 then rulesetCache, rulesetCacheN = {}, 0 end
	rulesetCache[realm] = res
	rulesetCacheN = rulesetCacheN + 1
	return res or nil
end

-- A ruleset W.RulesetOf can give (an edited saved value of another shape counts for nothing).
local RULESETS = { ["EU-PvE"] = true, ["EU-PvP"] = true, ["EU-RP"] = true, ["EU-RPPvP"] = true, ["EU-HC"] = true,
	["US-PvE"] = true, ["US-PvP"] = true, ["US-RP"] = true, ["US-RPPvP"] = true, ["US-HC"] = true }

local pCache = nil

-- This client's ruleset ("EU-PvE"), or nil when the realm name doesn't say. A ruleset the game
-- names is remembered for this character (W.db.chars[W.myKey].ruleset) and per server id
-- (W.db.serverRuleset[id]); only while the game names no realm at all (build 71037 gives nil) is
-- that memory used. A named realm always wins.
local function playerServerId()
	local unitGuid = rawget(_G, "UnitGUID")
	if type(unitGuid) ~= "function" then return nil end
	local ok, g = pcall(unitGuid, "player")
	g = ok and W.Str(g) or nil
	local id = g and g:match("^Player%-(%d+)%-%x+$")
	return id and tonumber(id) or nil
end

local function namedRuleset()
	local r, n
	if type(GetRealmName) == "function" then
		local ok, v = pcall(GetRealmName)
		r = ok and W.Str(v) or nil
	end
	local rs = W.RulesetOf(r)
	if not rs and type(GetNormalizedRealmName) == "function" then
		local ok, v = pcall(GetNormalizedRealmName)
		n = ok and W.Str(v) or nil
		rs = W.RulesetOf(n)
	end
	if not rs and type(UnitFullName) == "function" then
		-- build 71037 gives GetRealmName "" ; the realm part of the player's full name may still name it.
		-- Only a name that reads as a real realm (region and ruleset in it) counts; nothing is assumed.
		local ok, _, v = pcall(UnitFullName, "player")
		local u = ok and W.Str(v) or nil
		rs = W.RulesetOf(u)
	end
	return rs, r, n
end

-- The realm type the game itself names now (nil: it names none, so memory or the player's choice answers).
function W.NamedRuleset()
	return (namedRuleset())
end

-- This character's saved entry, made when missing.
local function charEntry(chars, me)
	local c = chars[me]
	if type(c) ~= "table" then
		c = {}
		chars[me] = c
	end
	return c
end

-- Saves rs beside this character with the server it holds for (`id`), and whether the player chose it. Characters are
-- saved by name, and a same-named one on another server (another ruleset) shares the entry.
local function setChar(c, rs, id, chosen)
	if c.ruleset ~= rs then c.ruleset = rs end
	if id and c.rulesetServer ~= id then c.rulesetServer = id end
	if c.rulesetChosen ~= chosen then c.rulesetChosen = chosen end
end

local function serverMemory(db, id)
	local sr = id and type(db.serverRuleset) == "table" and db.serverRuleset[id] or nil
	return type(sr) == "string" and RULESETS[sr] and sr or nil
end

local function serverChosen(db, id)
	return id ~= nil and type(db.serverRulesetChosen) == "table" and db.serverRulesetChosen[id] == true
end

local function keepServer(db, id, rs)
	if type(db.serverRuleset) ~= "table" then db.serverRuleset = {} end
	db.serverRuleset[id] = rs
end

-- 2.8.2: a GUESS for a server nothing else knows, never saved as this character's or this server's own type, never sent
-- to other players and never enough to whisper the founders (W.RulesetSure): the Wuber Helper's servers table (its list
-- service publishes a server once 3 or more Helper installs agree on it: WuberHelperData.servers[id]), then what 3 or
-- more other Wuber players on this server said (W.db.serverRulesetHeard[id], Net.Beacons W.HeardRealmClaim), then the
-- one realm type the Helper's lists are for (the player's own pick in the Helper). Returns the ruleset and its source.
local function guessRuleset(id)
	local hd = rawget(_G, "WuberHelperData")
	hd = type(hd) == "table" and hd.v == 1 and hd or nil
	local hs = id and hd and type(hd.servers) == "table" and hd.servers[id] or nil
	if type(hs) == "string" and RULESETS[hs] then return hs, "helper" end
	if id and W.SERVER_TYPES[id] then return W.SERVER_TYPES[id], "helper" end -- (2.9.24: what puts a pick in doubt there)
	local db = W.db
	local heard = id and type(db) == "table" and type(db.serverRulesetHeard) == "table" and db.serverRulesetHeard[id] or nil
	if type(heard) == "string" and RULESETS[heard] then return heard, "peers" end
	if not hd then return nil end
	local one
	for k, v in pairs(hd) do
		if type(k) == "string" and RULESETS[k] and type(v) == "table" then
			if one and one ~= k then return nil end
			one = k
		end
	end
	if one then return one, "helperlist" end
	return nil
end

-- With no realm named: the player's choice for this server, then the founders' server list (2.7.1 could save another
-- character's type for a server), then what is known of this server, then this character's memory (never one made on
-- another server), then a guess (guessRuleset). Returns the ruleset and where it came from: "named", "chosen",
-- "founders", "memory" (known: W.RulesetKnown), or a guess's source.
local function resolveRuleset()
	local rs, r, n = namedRuleset()
	local db, me = W.db, W.myKey
	local chars = type(db) == "table" and type(db.chars) == "table" and type(me) == "string" and me ~= "?" and me ~= ""
		and db.chars or nil
	local id = playerServerId()
	if rs then
		if chars and RULESETS[rs] then setChar(charEntry(chars, me), rs, id, nil) end
		if id and type(db) == "table" and RULESETS[rs] then
			if serverMemory(db, id) ~= rs then keepServer(db, id, rs) end
			if serverChosen(db, id) then db.serverRulesetChosen[id] = nil end
		end
		return rs, "named"
	end
	if not chars then return guessRuleset(id) end
	local c = type(chars[me]) == "table" and chars[me] or nil
	local sr = serverMemory(db, id)
	if sr and serverChosen(db, id) then
		setChar(charEntry(chars, me), sr, id, true)
		return sr, "chosen"
	end
	local m = c and type(c.ruleset) == "string" and RULESETS[c.ruleset] and c.ruleset or nil
	local from = c and (c.rulesetServer or c.server) -- (2.7.1 saved no .rulesetServer; .server is the last one logged)
	if m and id and from and from ~= id then m = nil end
	-- a choice: with a server number it is the one saved for that number (above)
	if m and c.rulesetChosen == true and (not id or c.rulesetServer == id) then return m, "chosen" end
	if (r and r ~= "") or (n and n ~= "") then return nil end -- named: the name decides unless the player chose
	if id and W.FOUNDER_SERVERS[id] then
		setChar(charEntry(chars, me), W.FOUNDER_RULESET, id, nil)
		keepServer(db, id, W.FOUNDER_RULESET)
		return W.FOUNDER_RULESET, "founders"
	end
	local built = id and W.SERVER_TYPES[id]
	if built then
		setChar(charEntry(chars, me), built, id, nil)
		keepServer(db, id, built)
		return built, "servers"
	end
	local unsure = id and W.SERVER_UNSURE[id]
	if unsure then
		if sr == unsure then db.serverRuleset[id], sr = nil, nil end
		if m == unsure then c.ruleset, m = nil, nil end
	end
	if sr then
		setChar(charEntry(chars, me), sr, id, nil)
		return sr, "memory"
	end
	if m then
		if id then keepServer(db, id, m) end
		return m, "memory"
	end
	return guessRuleset(id)
end

local KNOWN_FROM = { named = true, chosen = true, founders = true, servers = true, memory = true }

function W.Ruleset()
	return (resolveRuleset())
end

-- 2.8.2: where W.Ruleset() came from ("named", "chosen", "founders", "memory"; a guess: "helper", "peers",
-- "helperlist"; nil: not known).
function W.RulesetSource()
	local _, from = resolveRuleset()
	return from
end

-- The ruleset the game named, the player picked, the founders' list has for this server or that was remembered from one of
-- those; never a guess. A pick others contradict (W.RulesetDoubt) is still in it: for the proofs, which say what they were made for.
function W.RulesetKnown()
	local rs, from = resolveRuleset()
	if rs and KNOWN_FROM[from] then return rs end
	return nil
end

-- (2.9.8) A pick is one tap, and a wrong one hid its player from everybody who knows the type. The type others name for this
-- very server when it is not the picked one, else nil: the Wuber Helper's servers table, or 3 or more other players and more
-- than twice those who say anything else (guessRuleset). A server has one type; claims made on another server count for nothing.
-- The pick itself stays (W.Ruleset, Settings): in doubt it is only not told and leaves nobody out (W.RulesetSure).
function W.RulesetDoubt()
	local rs, from = resolveRuleset()
	local id = from == "chosen" and playerServerId() or nil
	if not id then return nil end
	local said, by = guessRuleset(id)
	if not said or by == "helperlist" or said == rs then return nil end
	local heard = type(W.db.serverRulesetHeard) == "table" and W.db.serverRulesetHeard[id]
	return heard ~= rs and said or nil
end

-- 2.8.2: this client's ruleset when it is no guess and not in doubt: what may go on the wire, be saved beside a driver, leave
-- a driver out or let the founders be whispered.
function W.RulesetSure()
	local rs = W.RulesetKnown()
	if rs and not W.RulesetDoubt() then return rs end
	return nil
end

function W.SetRuleset(rs)
	if type(rs) ~= "string" or RULESETS[rs] ~= true then return false end
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return false end
	local was = W.RulesetKnown() -- (2.9.6: what a wrong pick did is put right by those who listen)
	local me = W.myKey
	if type(db.chars) == "table" and type(me) == "string" and me ~= "?" and me ~= "" then
		local c = db.chars[me]
		if type(c) ~= "table" then
			c = {}
			db.chars[me] = c
		end
		setChar(c, rs, playerServerId(), true)
	end
	local id = playerServerId()
	if id then
		if type(db.serverRuleset) ~= "table" then db.serverRuleset = {} end
		db.serverRuleset[id] = rs
		if type(db.serverRulesetChosen) ~= "table" then db.serverRulesetChosen = {} end
		db.serverRulesetChosen[id] = true
	end
	pCache = nil
	if W.Fire then
		W.Fire("SETTINGS", "ruleset", was)
		W.Fire("DRIVERS")
	end
	if type(W.Ping) == "function" then
		if W.Safe then W.Safe("ping", W.Ping) else pcall(W.Ping) end
	end
	if W.Emblem and type(W.Emblem.Sweep) == "function" and W.Safe then W.Safe("emblem", W.Emblem.Sweep) end
	return true
end

function W.RulesetChosen()
	local rs = namedRuleset()
	if rs then return false end
	local db, me = W.db, W.myKey
	if type(db) ~= "table" then return false end
	local id = playerServerId()
	if serverChosen(db, id) then return true end
	if type(db.chars) == "table" and type(me) == "string" and me ~= "?" and me ~= "" then
		local c = db.chars[me]
		if type(c) == "table" and c.rulesetChosen == true then return not id or c.rulesetServer == id end
	end
	return false
end

-- This character's server number, the middle of its GUID (nil: not known).
function W.ServerId()
	return playerServerId()
end

-- Whether this client may whisper the founders (it plays on their ruleset).
function W.OnFounderRuleset()
	return W.RulesetSure() == W.FOUNDER_RULESET
end

-- Facts about this character for a tool that reads the saved file (the Wuber Helper), written at login and after
-- every loading screen (Core.Runtime): its side as the beacon carries it, "H" or "A", in W.db.chars[W.myKey].faction,
-- and the server id of its GUID in .server, the one fact about its realm the game still gives when it names none
-- (build 71037). W.Ruleset is asked as well, so the realm type it knows is remembered (.ruleset) once the character's
-- name is known. A character the game calls Neutral has no side saved; while the game gives no answer, what was saved
-- stays. Nothing here is shown or sent. Returns the saved side and server id (nil: not known).
local SIDES = { Horde = "H", Alliance = "A" }
function W.SaveCharFacts()
	local db, me = W.db, W.myKey
	if type(db) ~= "table" or type(db.chars) ~= "table" or type(me) ~= "string" or me == "?" or me == "" then return nil end
	local c = db.chars[me]
	if type(c) ~= "table" then
		c = {}
		db.chars[me] = c
	end
	if type(UnitFactionGroup) == "function" then
		local ok, v = pcall(UnitFactionGroup, "player")
		local f = ok and W.Str(v) or nil
		local side = f and SIDES[f] or nil
		if side then
			if c.faction ~= side then c.faction = side end
		elseif f == "Neutral" and c.faction ~= nil then
			c.faction = nil
		end
	end
	local id = playerServerId()
	if id and c.server ~= id then
		-- the old number is what a memory without one (2.7.1) was made on: keep it beside the memory
		if c.ruleset and not c.rulesetServer then c.rulesetServer = c.server end
		c.server = id
	end
	W.Ruleset()
	return c.faction, c.server
end

-- Seed drivers per ruleset: asked by whisper at login like the founders (and with the same
-- 30-min back-off when they are offline), so a brand-new rider with no contacts still finds
-- someone to ask; the gossip mesh does the rest. The founders are added to their own ruleset
-- below. To add a driver by hand: put "First Surname" in the list of his ruleset (keep the
-- markers: tools/build-seeds.js rewrites what is between them from the author's saved variables,
-- with every driver seen in the last 14 days who didn't opt out in Settings).
-- BEGIN SEEDS (tools/build-seeds.js)
W.SEEDS = {
	["EU-PvE"] = { "Summgolf Four", "Kane Blackdeath", "Craito Go", "Doc Porter", "Apotheker Deadhawk", "Rippsaw Lock", "Nakitu Mijasi", "Lunter Hugin", "Kage Oniyama", "Bungus Enjoyer", "Luna Soulshatter", "Twinkdeath Moansoul", "Morpheus Thul", "Zulmarx Manifesto", "Slovved Warlock", "Tyrine Arlesia", "Nestum Noir", "Drazhul Iceskull", "Assi Osborn", "Nekrissa Morthera", "Granz Bert", "Enzo Pirelli", "Winston Gravecourt", "Kyscha Velkrath", "Zeus Keinplan", "Lootwig Mcgreed", "Mikesch Schwarzmaler", "Barrie Cinque", "Lynara Pinias", "Vexia Forg" },
	["EU-PvP"] = {},
	["EU-RP"] = {},
	["EU-RPPvP"] = {},
	["EU-HC"] = {},
	["US-PvE"] = {},
	["US-PvP"] = {},
	["US-RP"] = {},
	["US-RPPvP"] = {},
	["US-HC"] = {},
}
-- END SEEDS
W.SEED_FOUNDERS = { "Anita Lift", "Farra Way", "Hayley Cab", "Wuber Rocks" } -- = W.CREATOR, as names
do
	local list = W.SEEDS[W.FOUNDER_RULESET] or {}
	W.SEEDS[W.FOUNDER_RULESET] = list
	for i = #W.SEED_FOUNDERS, 1, -1 do table.insert(list, 1, W.SEED_FOUNDERS[i]) end
end

-- The seed names for a ruleset (default: ours, known only), founders first; {} when unknown or guessed.
function W.SeedList(ruleset)
	if ruleset == nil then ruleset = W.RulesetSure() end
	local list = ruleset and W.SEEDS[ruleset]
	return type(list) == "table" and list or {}
end

-- Whether this key is a seed driver of our ruleset (founders included there).
function W.IsSeed(nameOrKey)
	local k = W.Key and W.Key(nameOrKey)
	if not k then return false end
	for _, n in ipairs(W.SeedList()) do
		if W.Key(n) == k then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Pioneers: Wuber's first riders and drivers (cosmetic badges and the credits)
---------------------------------------------------------------------------
-- By hand, per ruleset like W.SEEDS (the claimed places are in W.PIONEER_LIST, below): { ["EU-PvE"] = { "Name-Realm" or "First Surname", ... } }.
-- Unforgeable: a badge comes ONLY from these lists, never from a network field, saved data or
-- another player's claim. A name only counts on this client's ruleset's list (anywhere else it
-- may be someone else's), the player's own character too; only when the realm names no ruleset
-- (W.Ruleset() nil) does the player's own character count on any list. Empty lists:
-- nothing shows anywhere. The founders' look (W.IsCreator) is separate and wins where both apply.
W.PIONEERS = { riders = {}, drivers = {} }
W.PIONEER_NO = {}

W.PIONEER_PLACES = 1000
W.PIONEER_LEFT = 0 -- (3.0.3) the race for the places is over, no place is given out: no progress line and no claim anywhere

-- (3.0.0) The Pioneer Drivers with their numbers, up to 1,000: W.PIONEER_LIST = { ["EU-PvE"] = "1=rowan vale,2=mira stone," }, written at
-- a release (tools/pioneer-list.py, Core/PioneerList.lua). One text for each realm type, searched as it is: no table of names is ever
-- built from it, and nothing is read before somebody asks for a name.
local function packedText(rs)
	local L = W.PIONEER_LIST
	if type(L) ~= "table" then return nil end
	if rs then return type(L[rs]) == "string" and L[rs] ~= "" and L[rs] or nil end
	local all = {}
	for _, text in pairs(L) do if type(text) == "string" then all[#all + 1] = text end end
	local text = table.concat(all)
	return text ~= "" and text or nil
end
-- the number of a key in it, or nil. What was found is kept, for 400 names at most.
local function packedNo(c, k)
	if not c.text then return nil end
	local no = c.found[k]
	if no == nil then
		local at = c.text:find("=" .. k .. ",", 1, true)
		no = at and tonumber(c.text:sub(math.max(1, at - 4), at - 1):match("%d+$")) or false
		if c.nFound >= 400 then c.found, c.nFound = {}, 0 end
		c.found[k], c.nFound = no, c.nFound + 1
	end
	return no or nil
end

-- Whether any list names anyone at all.
function W.AnyPioneers()
	local P = W.PIONEERS
	for i = 1, 2 do
		local part = type(P) == "table" and (i == 1 and P.riders or i == 2 and P.drivers) or nil
		if type(part) == "table" then
			for _, names in pairs(part) do
				if type(names) == "table" and #names > 0 then return true end
			end
		end
	end
	for _, text in pairs(type(P) == "table" and type(W.PIONEER_LIST) == "table" and W.PIONEER_LIST or {}) do
		if type(text) == "string" and text ~= "" then return true end
	end
	return false
end

local function pioneerCache()
	local P = W.PIONEERS
	if type(P) ~= "table" then return nil end
	local N, L = W.PIONEER_NO, W.PIONEER_LIST
	local rs = W.Ruleset()
	local dList = type(P.drivers) == "table" and P.drivers or nil
	local rList = type(P.riders) == "table" and P.riders or nil
	local dRs = rs and dList and dList[rs] or nil
	local rRs = rs and rList and rList[rs] or nil
	local nRs = rs and type(N) == "table" and N[rs] or nil
	local c = pCache
	if c and c.p == P and c.n == N and c.rs == rs and c.dList == dList and c.rList == rList and c.dRs == dRs and c.rRs == rRs and c.nRs == nRs and c.L == L then
		return c
	end
	local drivers, riders, nos, empty = {}, {}, {}, true
	for i = 1, 2 do
		local list, set = i == 1 and dList or rList, i == 1 and drivers or riders
		if list then
			if rs ~= nil then
				local names = list[rs]
				if type(names) == "table" then
					for _, n in ipairs(names) do
						local k = W.Key and W.Key(n)
						if k then set[k] = true empty = false end
					end
				end
			else
				for _, names in pairs(list) do
					if type(names) == "table" then
						for _, n in ipairs(names) do
							local k = W.Key and W.Key(n)
							if k then set[k] = true empty = false end
						end
					end
				end
			end
		end
	end
	if type(N) == "table" then
		local function addNo(tbl)
			if type(tbl) ~= "table" then return end
			for name, num in pairs(tbl) do
				if type(num) == "number" and num > 0 and num == math.floor(num) then
					local k = W.Key and W.Key(name)
					if k then nos[k] = num end
				end
			end
		end
		if rs ~= nil then
			addNo(N[rs])
		else
			for _, tbl in pairs(N) do addNo(tbl) end
		end
	end
	local text = packedText(rs)
	if text then empty = false end
	c = { L = L, text = text, found = {}, nFound = 0, p = P, n = N, rs = rs, dList = dList, rList = rList, dRs = dRs, rRs = rRs, nRs = nRs, drivers = drivers, riders = riders, nos = nos, empty = empty }
	pCache = c
	return c
end

-- Claim number for a listed Pioneer Driver from W.PIONEER_NO, or nil when none.
function W.PioneerNo(nameOrKey)
	local c = pioneerCache()
	if not c or c.empty then return nil end
	local k = W.Key and W.Key(nameOrKey)
	if not k then return nil end
	if c.rs == nil then
		local me = W.myKey or (W.UnitName and W.Key(W.UnitName("player")))
		if k ~= me then return nil end
	end
	if not c.drivers[k] then return packedNo(c, k) end
	return c.nos[k]
end

-- "driver", "rider" or nil (driver wins when a name is on both lists).
function W.PioneerKind(nameOrKey)
	local c = pioneerCache()
	if not c or c.empty then return nil end
	local k = W.Key and W.Key(nameOrKey)
	if not k then return nil end
	if c.rs == nil then
		local me = W.myKey or (W.UnitName and W.Key(W.UnitName("player")))
		if k ~= me then return nil end
	end
	if c.drivers[k] or packedNo(c, k) then return "driver" end
	if c.riders[k] then return "rider" end
	return nil
end

-- Whether the name is a Pioneer (kind "rider" or "driver": of that kind; a Pioneer Driver also
-- counts as a rider Pioneer only when his name is on the riders' list too).
function W.IsPioneer(nameOrKey, kind)
	if kind == nil then return W.PioneerKind(nameOrKey) ~= nil end
	if kind ~= "rider" and kind ~= "driver" then return false end
	local c = pioneerCache()
	if not c or c.empty then return false end
	local k = W.Key and W.Key(nameOrKey)
	if not k then return false end
	if c.rs == nil then
		local me = W.myKey or (W.UnitName and W.Key(W.UnitName("player")))
		if k ~= me then return false end
	end
	if kind == "driver" then return c.drivers[k] == true or packedNo(c, k) ~= nil end
	return c.riders[k] == true
end

-- The credits: this ruleset's Pioneers as short names, sorted, each once; a name on both lists
-- is a driver. { riders = {}, drivers = {} } when the lists are empty.
function W.PioneerNames()
	local out = { riders = {}, drivers = {} }
	local P = W.PIONEERS
	local rs = W.Ruleset()
	if type(P) ~= "table" or rs == nil then return out end
	local seen, keys = {}, {}
	-- (the packed names are keys: their first letter is written large again)
	for k in (packedText(rs) or ""):gmatch("=([^,]+),") do
		local s = W.Short(k):gsub("^%l", string.upper)
		keys[k] = true
		if not seen["drivers|" .. s:lower()] then
			seen["drivers|" .. s:lower()] = true
			out.drivers[#out.drivers + 1] = s
		end
	end
	for _, kind in ipairs({ "drivers", "riders" }) do
		local names = type(P[kind]) == "table" and P[kind][rs]
		if type(names) == "table" then
			for _, n in ipairs(names) do
				local k = W.Key(n)
				if k and not keys[k] then
					keys[k] = true
					local s = W.Short(n)
					local sk = kind .. "|" .. s:lower()
					if not seen[sk] then
						seen[sk] = true
						local t = out[kind]
						t[#t + 1] = s
					end
				end
			end
		end
	end
	table.sort(out.riders, function(a, b) return a:lower() < b:lower() end)
	table.sort(out.drivers, function(a, b) return a:lower() < b:lower() end)
	return out
end

---------------------------------------------------------------------------
-- Values the client may keep secret
---------------------------------------------------------------------------
-- Asked before anything else is done with a value: even comparing a secret is an error.

local function secret(v)
	-- (memory and speed pass) nil holds nothing: never secret, and it is what most of the questions are about (the
	-- second answer of a call that gave one, a field that is not there), so the client is not asked
	if type(v) == "nil" or not issecretvalue then return false end -- (type() is allowed on a secret; == is not)
	local ok, is = pcall(issecretvalue, v)
	return not ok or is == true
end

function W.Plain(v)
	if secret(v) then return nil end
	return v
end

-- W.Str / W.Num answer the same as "W.Plain first, then the type": a value of the wrong type is nil whether it is secret or
-- not, so it is turned away at once (type() is allowed on a secret); only a string or a number is asked about secrecy,
-- and only a plain one is compared. They are called thousands of times in one redraw, hence no call through W.Plain.
function W.Str(v)
	if type(v) ~= "string" then return nil end
	if secret(v) then return nil end
	if v ~= "" then return v end
	return nil
end

function W.Num(v)
	if type(v) ~= "number" then return nil end
	if secret(v) then return nil end
	if v == v then return v end
	return nil
end

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------

W.DEFAULTS = {
	-- buyer
	minimapAngle = 215,
	minimapHidden = false,
	pos = nil,              -- the window's place: { point, relPoint, x, y }
	scale = nil,            -- nil: fits the screen (W.AutoScale)
	sound = true,
	soundMaster = false,    -- true: Wuber's sounds play on the Master channel
	leadSound = true,       -- the sound for a new chat request
	clickSound = true,      -- the soft pop of every button (3.0.1)
	driverSounds = "all",   -- driver sounds: "all", "fares" (fares only), or "off"
	mapPins = true,         -- drivers on the world map
	dangerMarks = false,    -- warn when enemy players were seen near a summon spot (3.0.2: off until switched on)
	lastDest = nil,         -- the destination picked last time
	rides = {},             -- the rider's trip history, newest last, at most 100 (W.AddTrip)
	chars = {},             -- per character (W.Char()): driver settings
	-- round two (every change fires "SETTINGS" with the key)
	fx = "full",            -- effects: "full", "light" or "off"
	plates = true,          -- crowns and badges over heads (nameplates)
	ballerShades = true,    -- "Show my BALLER shades": the Gold Aviator Shades over your own head (and sent to others)
	ballerOthers = true,    -- (2.8.2) "Show shades on other players"
	glowMine = true,        -- (2.9.0) "Show my GLOW UP": off = tier 0 everywhere for this account (Drive.Glow keeps counting)
	glowOthers = true,      -- (2.9.0) "Show GLOW UP on other players": the lights over other drivers' heads
	xmasHat = true,         -- (2.9.0) "Christmas hat": Santa hat over Wuber players' heads on 24 & 25 Dec
	timeValue = 100000,     -- "My time is worth": copper per hour (10g/h; slider 1g..100g)
	bookMaxGold = 10,       -- "Most I'll pay for a one-click ride": gold (1g..20g, default 10g)
	favs = {},              -- favourite drivers: favs[driverKey] = true (W.ToggleFav)
	watch = {},             -- "tell me when a driver to X comes online": watch[destKey] = true
	hidden = {},            -- hidden drivers: hidden[driverKey] = true (W.HideDriver)
	milestones = {},        -- earned milestones: milestones[id] = time() (0 when backfilled) (W.CheckMilestones)
	milestonesFor = nil,    -- (2.6.0) "2.6.0" once the milestones old trips earned were marked silently (W.InitDB)
	milestonesRepaired = nil, -- (2.6.1) "2.6.1" once 2.6.0 login-stamped medals were repaired (W.InitDB)
	clicker = nil,          -- (2.6.0) { all = portal clicks }: the Clicker medals (W.AddClick)
	clickMedalsFor = nil,   -- (3.0.0) "3.0.0" once the Clicker medals of clicks made before were marked silently (W.InitDB)
	toastAt = {},           -- toast rate limits: toastAt[what] = time() of the last one
	coach = false,          -- true once the first-open coach marks were seen or skipped
	autoAccept = true,      -- accept the booked driver's group invite for you (W.Try "accept")
	autoLeave = true,       -- leave the driver's group 3 s after a paid ride
	thankWhisper = true,    -- whisper the driver a thank-you after a paid or free ride (thankText filled in InitDB)
	blockedBuild = {},      -- what the game refused, per client build: [build][cap] = true (W.Try)
	totals = nil,           -- lifetime trip totals (W.AddTrip; built from rides on first load)
	-- adverts in public chat (driver)
	advertOnline = true,    -- GO ONLINE also posts one advert line (W.AdvertPlan), by the same click
	advertAt = nil,         -- time() of our last advert (at most one per W.ADVERT_GAP)
	directory = {},         -- founder clients: drivers confirmed directly, [key] = { name, lastSeen, dest, ruleset }
	ruleset = nil,          -- the ruleset at the last login (tools/build-seeds.js reads it)
	serverRuleset = {},     -- 2.6.4: [serverId] = ruleset (account-wide; only values in RULESETS)
	serverRulesetChosen = {}, -- 2.6.4: [serverId] = true when set by the player via W.SetRuleset
	serverRulesetHeard = {}, -- 2.8.2: [serverId] = ruleset 3 or more other Wuber players on that server said (a guess: Net.Beacons)
	realmAsked = {},        -- 2.8.2: [serverId] = true once UI.Bird's realm type question was shown there (asked once per server)
	openMapHint = false,    -- true once Home showed the "Get OpenMap" hint (shown once, never with OpenMap)
	tipsOn = true,          -- no switch since 3.0.0, and nothing reads it; kept for a player who goes back to an older version
	tipsSeen = {},          -- the login tips already shown: tipsSeen[id] = true
	reduceMotion = false,   -- "Reduce motion": pages and sheets fade in place, nothing travels (T.ReduceMotion)
	advanced = nil,         -- Simple or Advanced (W.Advanced): W.InitDB makes it false the first time; never filled from here
	groupShare = true,      -- "Share drivers with my guild and group" (Net.GroupRoute): on, a hidden Q or K asks the guild and group about drivers; off, none sent or answered
	heardSellers = true,    -- the "Heard in chat" block (Net.Heard): on by default; sellers heard in public chat are listed when no Wuber driver is open (never as drivers)
	thankSellers = true,    -- "Say thanks to drivers without Wuber" (Net.Heard): the card after a summon from a seller heard in chat; the player sends the words
	acceptSeller = false,   -- "Accept the invite of a seller I whispered" (Net.Heard): off by default; on, the group invite of the exact player whispered from "Heard in chat", once, for 5 minutes
	groupFinder = false,    -- the Group Finder preview (draft, Net.GroupFinder): off by default; on, Wuber may search and delist from clicks
	simpleNote = nil,       -- true while a player whose saved data is older than Simple mode has not been told yet
	showNotes = true,       -- "Show my notes on players" (Net.Notes): marks and lines from the player's own private notes; they never leave the PC
	suggestions = true,     -- "Suggestions" (UI.Rider.Home / Cards): the ride to the next stop on Ride home
	mageTip = true,         -- (2.7.7) "Mage tip" (UI.Bird, under Wuber Eats in Settings): the card that tells a Mage they can deliver with Wuber Eats
	helperCardLaterAt = nil, -- "Get Wuber Helper" card (UI.Bird): time() when "Not now" was clicked (3 days)
	helperCardOff = false,  -- "Get Wuber Helper" card (UI.Bird): true once "Don't show again" was clicked
	onlyWhenOpened = false, -- (2.9.5) "No pop-ups": nothing but a ride, a payment or a warning comes up by itself (UI.MayOpen, UI.Toast)
	askRemoved = true,      -- "Ask to keep a note when I am removed after a summon" (Warlocks only; a later step)
	streamMark = false,     -- (2.7.2) "Streaming: login cover marker": a tiny block drawn while in the world, for the Streamer Kit's login cover (UI.StreamMark); off by default
	streamHide = false,     -- (2.7.1) "Streaming: hide names": Wuber's own windows show other players as "Rider 1" / "Driver 2" (W.ShowName); display only, off by default
	theme = "classic",      -- window theme: "classic", "daylight", "night", "fel", "ember", "contrast", "parchment", "ocean" or "rose" (Theme.Tokens)
	glass = 20,             -- (2.9.1) "Glass": 0..40 percent of a living skin's backdrop through the cards' fills (T.GlassPercent); none in other looks
}

-- 2.8.1 BALLER MODE: flat +5g tip (copper), the Gold Aviator Shades after a paid BALLER ride (2.8.2: 3 days of real
-- time, for every character on the account: W.db.ballerShadesUntil), and asset paths.
W.BALLER_TIP = 50000
W.BALLER_HOUR_TIP = 25000 -- 2.9.1 WUBER HOUR: half-price BALLER tip (2g 50s)
W.WUBER_HOUR_PRICE = 6700 -- 2.9.1 WUBER HOUR: fare cap (67s)
-- 2.9.1: BALLER tip due for a ride or customer record (2.5g when locked to WUBER HOUR unless an older rider sent 5g; 5g otherwise).
function W.BallerTipFor(r)
	if type(r) == "table" and type(r.raw) == "table" then r = r.raw end
	if type(r) == "table" and r.wuberHour == true then
		return tonumber(r.ballerTip) or W.BALLER_HOUR_TIP or 25000
	end
	return W.BALLER_TIP or 50000
end

-- 2.9.1 WUBER HOUR realm clock: reads realm time strictly from GetGameTime() (mins = h*60 + m),
-- and computes realmDay from GetServerTime() + 15-min-rounded UTC offset (never trusting PC time()).
-- Returns mins (0..1439), realmDay (integer or nil), secInMin (0..59 or nil).
function W.RealmClock()
	if type(GetGameTime) ~= "function" then return nil, nil, nil end
	local ok, h, m = pcall(GetGameTime)
	if not ok then return nil, nil, nil end
	h, m = W.Num(h), W.Num(m)
	if not h or not m or h ~= h or m ~= m then return nil, nil, nil end
	h, m = math.floor(h), math.floor(m)
	if h < 0 or h > 23 or m < 0 or m > 59 then return nil, nil, nil end
	local mins = h * 60 + m
	local realmDay, secInMin
	if type(GetServerTime) == "function" then
		local okS, srv = pcall(GetServerTime)
		if okS then
			srv = W.Num(srv)
			if srv and srv > 0 and srv == srv then
				local rawOffset = (h * 3600 + m * 60) - (srv % 86400)
				while rawOffset > 50400 do rawOffset = rawOffset - 86400 end
				while rawOffset < -43200 do rawOffset = rawOffset + 86400 end
				local offset = math.floor(rawOffset / 900 + 0.5) * 900
				realmDay = math.floor((srv + offset) / 86400)
				secInMin = math.floor(srv % 60)
			end
		end
	end
	return mins, realmDay, secInMin
end

function W.RealmDay()
	local _, day = W.RealmClock()
	return day
end

-- "pre" (16:15-16:19: 975 <= mins < 980), "active" (16:20-17:19: 980 <= mins < 1040), or nil.
function W.WuberHourWindow()
	local mins = W.RealmClock()
	if not mins then return nil end
	if mins >= 975 and mins < 980 then return "pre" end
	if mins >= 980 and mins < 1040 then return "active" end
	return nil
end

-- (2.9.6) Whether a driver's word that it is WUBER HOUR for them counts now: inside the hour by the realm's clock, and a minute
-- at both ends (two clients may read the clock's minute a moment apart). No sane clock yet: no.
function W.WuberHourHeard()
	local mins = W.RealmClock()
	return mins ~= nil and mins >= 979 and mins < 1041
end

-- 2.9.1: the window as last seen. W.CheckWuberHour() (Net.Inbox's once-a-second tick) fires
-- "WUBER_HOUR_CHANGED" (old, new) only when W.WuberHourWindow() moves (nil -> "pre" -> "active" -> nil), so the
-- Drive tab, Mini console, 4:15 pop-up, rider window and driver beacon/CFG follow the clock with no other action.
-- The first look at login or /reload only records the current window: everything is drawn fresh then anyway.
local whSeen, whLooked, whMins = nil, false, nil
function W.CheckWuberHour()
	-- (once a second: the same realm minute as last time costs one GetGameTime and nothing more)
	local gt = GetGameTime
	if type(gt) ~= "function" then return false end
	local okT, h, m = pcall(gt)
	if not okT then return false end
	h, m = W.Num(h), W.Num(m)
	local mins = (h and m) and (math.floor(h) * 60 + math.floor(m)) or -1
	if mins == whMins then return false end
	whMins = mins
	local now = W.WuberHourWindow()
	if not whLooked then
		whSeen, whLooked = now, true
		return false
	end
	if now == whSeen then return false end
	local old = whSeen
	whSeen = now
	if W.Fire then W.Fire("WUBER_HOUR_CHANGED", old, now) end
	return true
end
W.BALLER_SHADES_SECS = 3 * 86400
W.BALLER_SHADES_EVERY = 1200 -- s: the shades still worn are told to the channel at most this often (Net.Rides, kind U "4")
W.BALLER_BADGE_TEX = "Interface\\AddOns\\Wuber\\Media\\badge_baller_silver"
W.BALLER_SHADES_TEX = "Interface\\AddOns\\Wuber\\Media\\fx\\baller_shades"
W.XMAS_HAT_TEX = "Interface\\AddOns\\Wuber\\Media\\fx\\xmas_hat"

-- 2.9.0 Christmas hat: server time decides 24 & 25 Dec (falls back to local date if server time is missing),
-- repeats every year, turns off on 26 Dec. Session-only preview override via /wuber xmas.
local xmasPreview = false
local xmasCache = {}
local function xmasDate()
	local srv
	if type(GetServerTime) == "function" then
		local ok, t = pcall(GetServerTime)
		if ok then
			t = W.Num(t)
			if t and t > 0 and t == t then srv = t end
		end
	end
	if type(date) == "function" then
		if srv then
			local bucket = math.floor(srv / 60)
			if xmasCache.b == bucket and xmasCache.fn == date then
				return xmasCache.m, xmasCache.d
			end
			local ok, dt = pcall(date, "*t", srv)
			if ok and type(dt) == "table" then
				local m, d = W.Num(dt.month), W.Num(dt.day)
				if m and d then
					xmasCache.b, xmasCache.fn, xmasCache.m, xmasCache.d = bucket, date, m, d
					return m, d
				end
			end
		end
		local ok, dt = pcall(date, "*t")
		if ok and type(dt) == "table" then
			local m, d = W.Num(dt.month), W.Num(dt.day)
			if m and d then return m, d end
		end
	end
	return nil, nil
end
function W.IsXmasDay()
	local m, d = xmasDate()
	return m == 12 and (d == 24 or d == 25)
end
function W.XmasPreview() return xmasPreview == true end
function W.SetXmasPreview(on)
	local nextOn = on and true or false
	if xmasPreview == nextOn then return xmasPreview end
	xmasPreview = nextOn
	if W.Fire then W.Fire("SETTINGS", "xmasHat") end
	return xmasPreview
end
function W.XmasHatOn()
	if W.db and W.db.xmasHat == false then return false end
	return xmasPreview == true or W.IsXmasDay()
end

-- 2.9.0 GLOW UP: riders' tips light up their driver (Drive.Glow counts; Net.Beacons sends field 30; FX.Nameplates draws).
-- One table (Base.lua is near the locals limit). Every number players read comes from here.
W.GLOW = {
	MIN_PCT = 10,          -- a ride counts when its tip is at least this share of the fare (rounded up to a copper), and >= 1 copper
	TIERS = { 1, 3, 6, 10 }, -- bars for LIT, GLOWING, BLAZING, SUPERNOVA
	NAMES = { "LIT", "GLOWING", "BLAZING", "SUPERNOVA" }, -- kept in English in every language, as BALLER MODE
	MAX = 10,              -- bars never go over this
	BALLER_BARS = 3,       -- bars for one ride whose tip is W.BALLER_TIP or more (and at least one whole tier)
	-- (bars never fade below SUPERNOVA: LIT, GLOWING and BLAZING are kept, on the road or parked, until SUPERNOVA)
	NOVA_SECS = 3600,      -- seconds on the road SUPERNOVA lasts from the ride that reached it
	NOVA_ADD = 600,        -- each counted ride during SUPERNOVA adds this
	NOVA_ADD_BALLER = 1800, -- a BALLER one adds this
	NOVA_MAX = 7200,       -- SUPERNOVA time left never goes over this
	NOVA_BACK = 6,         -- bars after SUPERNOVA burns out (BLAZING), and it builds again
	TICK_CAP = 120,        -- most seconds one tick may add to the road clock
	VER = "2.9.0",         -- the first Wuber that knows GLOW UP
	TEX = "Interface\\AddOns\\Wuber\\Media\\fx\\glow_ui", -- the screens' atlas (rider sign, tier badges)
	ART = "Interface\\AddOns\\Wuber\\Media\\fx\\glow_up\\", -- the over-head sheets (FX.Nameplates GL.SHEETS)
	STARS = 5,             -- gold stars over every lit driver, at every tier (never fewer)
	STAR_BOOST = 1.25,     -- the stars drawn this much bigger and brighter than the art's own size and light
	MAX_PLATES = 8,        -- at most this many glows over heads at once (pooled)
	MAX_MOVING = 3,        -- at most this many of them animated; the rest are stills
	MAX_LAYERS = 3,        -- at most this many effect layers at once over one head (the five stars not counted)
}

-- Driver mode settings belong to one character (logging in on another Warlock must not
-- put it online by itself).
W.CHAR_DEFAULTS = {
	drive = false,          -- online as a driver
	price = 10000,          -- copper (W.MIN_PRICE)
	service = "",           -- the name riders see; "" = the character's name
	team = 1,               -- Warlocks summoning together (1..3); riders bring 3 - team helpers
	badge = "",             -- the driver's badge (an id from W.BADGES), beaconed; "" none
	starter = true,         -- "List me in Wuber's starter list": false is sent as D's last field "0"
	-- 2.0: the built-in driver engine (W.Drive, Drive_*.lua). team above is no
	-- longer read (the beacon's team is counted from the crew in the group).
	paused = false,         -- no new invites; rides under way carry on
	dest = "",              -- where I summon to, typed by hand ("" = where I stand)
	destWords = "",         -- more names riders use for it ("Also called")
	caster = "",            -- the main caster's name ("" = whoever clicks)
	crew = {},              -- { { name = "Farra Way", role = "lock"|"helper", app = true|false } }
	captain = "",           -- "" = I am the captain (or solo); else the captain's name
	wizard = false,         -- the crew wizard was finished once
	alertWindow = false,    -- true: first crew hello accepted only from own driver (Drive.Bell)
	queue = nil,            -- { at = time(), list = {...} }: the queue saved on PLAYER_LOGOUT
	ruleset = nil,          -- the ruleset the game last named for this character (W.Ruleset; used only with no realm name)
	realmAsked = nil,       -- 2.9.6: the server id on which this character saw UI.Bird's realm type question
	rank = nil,             -- { n = verified summons, seen = { [riderKey] = day } }: made by Drive.Rank on first use
	shiftEndsAt = 0,        -- 2.6.3 raid end card: wall-clock time() when its 15 minutes end (0 = none)
	raidCardDay = "",       -- 2.6.3 raid end card: server day ("%Y%m%d") the card last showed
	forYouDismissed = {},   -- 2.6.3 05a: { ["kind:place"] = "YYYYMMDD" } hidden until next server day
	pioneerRaceHidden = false, -- 2.6.4 04a: true once the driver clicks close on the Pioneer race line
	helperSummons = 0,        -- "Get Wuber Helper" card (UI.Bird): completed summons on this character as a driver
	wuberHourAuto = false,    -- 2.9.1 WUBER HOUR: auto-join every day (Settings > Driving)
	wuberHourJoinDay = 0,     -- 2.9.1 WUBER HOUR: realmDay joined for today
	wuberHourSkipDay = 0,     -- 2.9.1 WUBER HOUR: realmDay skipped for today
	wuberHourPopDay = 0,      -- 2.9.1 WUBER HOUR: realmDay standalone pop-up last shown
	wuberHourAdvertDay = 0,   -- 2.9.1 WUBER HOUR: realmDay an advert was posted during WUBER HOUR
}

local function fill(db, defaults)
	for k, v in pairs(defaults) do
		if db[k] == nil then
			if type(v) == "table" then
				local copy = {}
				for kk, vv in pairs(v) do copy[kk] = vv end
				db[k] = copy
			else
				db[k] = v
			end
		end
	end
end

local FX_LEVELS = { full = true, light = true, off = true }
local THEME_IDS = { classic = true, daylight = true, night = true, fel = true, ember = true, contrast = true, parchment = true, ocean = true, rose = true,
	-- the living skins (Theme/Skins/*): a saved choice is kept even when this window loaded without the skin files (a /reload with the old file list); T.ThemeId shows classic until they load
	arcane_plasma = true, fel_fire = true, liquid_gold = true, molten = true, frost = true, shadow = true, daylight_deluxe = true, midnight_neon = true, colorblind_safe = true }

-- saved lifetime totals that W.Stats and W.AddTrip can use: the table with its drivers and places tables
local function totalsUsable(t)
	return type(t) == "table" and type(t.drivers) == "table" and type(t.places) == "table"
end

-- (2.6.1) One-time repair for profiles that ran 2.6.0's catch-up (which stamped old medals with the login clock):
-- a medal's date becomes 0 (earned, date unknown) when no saved paid ride ended shortly before it. Clicker medals
-- (earned by portal clicks, not rides) and medals older than the 100-ride history cap are left untouched.
local CLICK_MEDALS = { click1 = 1, click10 = 10, click50 = 50 }
local function repairMilestoneStamps(db)
	local rides = type(db.rides) == "table" and db.rides or {}
	local capped, oldestAt = #rides >= 100, nil
	for i = 1, #rides do
		local at = type(rides[i]) == "table" and tonumber(rides[i].at) or nil
		if at and (not oldestAt or at < oldestAt) then oldestAt = at end
	end
	for id, stamp in pairs(db.milestones) do
		if type(stamp) == "number" and stamp > 0 and not CLICK_MEDALS[id] then
			if not (capped and oldestAt and stamp < oldestAt) then
				local nearRide = false
				for i = 1, #rides do
					local t = rides[i]
					if type(t) == "table" and not t.unpaid then
						local at = tonumber(t.at)
						if at and stamp >= at - 60 and stamp <= at + 300 then
							nearRide = true
							break
						end
					end
				end
				if not nearRide then db.milestones[id] = 0 end
			end
		end
	end
end

function W.InitDB()
	if type(WuberDB) ~= "table" then WuberDB = {} end
	local db = WuberDB
	local had = next(db) ~= nil -- saved data from before this load
	fill(db, W.DEFAULTS)
	for _, k in ipairs({ "chars", "rides", "favs", "watch", "hidden", "milestones", "toastAt", "blockedBuild", "directory", "tipsSeen", "feedback", "serverRuleset", "serverRulesetChosen", "serverRulesetHeard", "realmAsked", "vigProofs" }) do
		if type(db[k]) ~= "table" then db[k] = {} end
	end
	if type(db.advertOnline) ~= "boolean" then db.advertOnline = true end
	if not FX_LEVELS[db.fx] then db.fx = "full" end
	if not THEME_IDS[db.theme] then db.theme = "classic" end
	if type(db.plates) ~= "boolean" then db.plates = true end
	if type(db.ballerShades) ~= "boolean" then db.ballerShades = true end
	if type(db.ballerOthers) ~= "boolean" then db.ballerOthers = true end
	if type(db.glowMine) ~= "boolean" then db.glowMine = true end
	if type(db.glowOthers) ~= "boolean" then db.glowOthers = true end
	if type(db.xmasHat) ~= "boolean" then db.xmasHat = true end
	if not had then
		db.coach = true
		W.freshInstall = true
	else
		W.freshInstall = false
	end
	-- (3.0.0) one switch for the suggestions: "Next stop rides", which 2.9 had beside it, was off: they stay off
	if db.nextStop == false then db.suggestions, db.nextStop = false, true end
	if type(db.coach) ~= "boolean" then db.coach = false end
	if type(db.tipsOn) ~= "boolean" then db.tipsOn = true end
	if type(db.autoAccept) ~= "boolean" then db.autoAccept = true end
	if type(db.autoLeave) ~= "boolean" then db.autoLeave = true end
	if type(db.thankWhisper) ~= "boolean" then db.thankWhisper = true end
	if type(db.thankText) ~= "string" then db.thankText = W.L["Thank you, {driver}! o/"] end
	-- Simple or Advanced: everyone starts in Simple with this version. A player whose saved data is from
	-- before is told once (db.simpleNote: the UI shows the line and clears it). No other value changes.
	if type(db.advanced) ~= "boolean" then
		db.advanced = false
		if had then db.simpleNote = true end
	end
	local tv = tonumber(db.timeValue)
	if not tv or tv ~= tv then tv = 100000 end
	db.timeValue = math.max(10000, math.min(1000000, math.floor(tv + 0.5)))
	local bg = tonumber(db.bookMaxGold)
	if not bg or bg ~= bg then bg = 10 end
	db.bookMaxGold = math.max(1, math.min(20, math.floor(bg + 0.5)))
	local gl = tonumber(db.glass)
	if not gl or gl ~= gl then gl = 20 end
	db.glass = math.max(0, math.min(40, math.floor(gl + 0.5)))
	W.db = db
	if W.ListMedals then W.ListMedals() end
	-- first load with this version: lifetime totals from the saved trips, and the
	-- milestones those trips already earned, marked without any celebration
	if not db.progressReady then
		db.progressReady = true
		if not totalsUsable(db.totals) then W.RebuildTotals() end
		if W.CheckMilestones then W.CheckMilestones(true) end
	elseif not totalsUsable(db.totals) then
		W.RebuildTotals()
	elseif not db.totals.paidOnly and #db.rides < 100 then
		-- totals from an older version counted unpaid rides; every trip is still saved (fewer than 100), so count again
		if db.totalsOld == nil then db.totalsOld = db.totals end -- kept so the owner can restore the old counts in one line
		W.RebuildTotals()
	end
	-- (2.6.0) the first load with the streak and place milestones: the ones old trips already earned are
	-- marked once, silently (no card, no toast, no sound), so an update never brings a flood of celebrations; a
	-- milestone earned after this is celebrated as usual. Nothing else in the saved data changes.
	local had260 = db.milestonesFor == "2.6.0"
	if not had260 then
		db.milestonesFor = "2.6.0"
		if W.CheckMilestones then W.CheckMilestones(true) end
	end
	-- (3.0.0) these medals count every portal click now: the ones already reached are marked without any celebration
	if db.clickMedalsFor ~= "3.0.0" then
		db.clickMedalsFor = "3.0.0"
		for id, need in pairs(CLICK_MEDALS) do
			if W.ClickTotal and W.ClickTotal() >= need and not db.milestones[id] then db.milestones[id] = 0 end
		end
	end
	if db.milestonesRepaired ~= "2.6.1" then
		if had260 then repairMilestoneStamps(db) end
		db.milestonesRepaired = "2.6.1"
	end
	-- (2.6.3) "Heard in chat" sellers shown by default when no Wuber driver is open: switch on once for everyone.
	if db.heardSellersFor ~= "2.6.3" then
		db.heardSellersFor = "2.6.3"
		db.heardSellers = true
	end
	return db
end

-- Simple or Advanced (2.4). Simple shows what one ride or one summon needs on a normal day; Advanced also
-- shows the tuning, statistics, crews, raids and extra facts. One saved switch (db.advanced). Switching it
-- changes no other saved value, ends no ride and closes no driver: the UI only asks W.Advanced() when it
-- draws a power-user control, and draws again on SETTINGS "advanced".
function W.Advanced()
	local db = W.db
	return type(db) == "table" and db.advanced == true
end

function W.SetAdvanced(on)
	local db = W.db or W.InitDB()
	on = on and true or false
	if db.advanced == on then return end
	db.advanced = on
	if W.Fire then W.Fire("SETTINGS", "advanced") end
end

-- (3.0.0) A driver who typed the old fare as a number into their own advert or price whisper ("only 50s") would go on telling riders that
-- one: there it becomes {price}. Only that very amount, as W.Money writes it, standing alone: never the "50s" of "150s", "1g 50s" or "1 gold 50s".
local function priceInWords(was)
	local drive = type(W.db) == "table" and W.db.drive
	local own = type(drive) == "table" and drive.templates
	if type(own) ~= "table" then return end
	for _, kind in ipairs({ "advert", "price" }) do
		local text = own[kind]
		if type(text) == "string" then
			own[kind] = text:gsub("()%f[%w]" .. W.Money(was) .. "%f[%W]()", function(from, to)
				local before = text:sub(1, from - 1)
				if before:find("%d%s*g%s*$") or before:find("%d%s*gold%s*$") or before:find("%d[.,]$") or text:find("^%s*%d+c%f[%W]", to) then return nil end
				return "{price}"
			end)
		end
	end
end

-- (3.0.0) Once for each character: a fare saved under today's lowest (W.MIN_PRICE) becomes the lowest. While the character
-- clicks for a captain the price in use is the captain's (who may have an older Wuber): the character's own one, kept aside,
-- is raised. c.priceRaised: still to be told, by the driver engine when this character opens (DR.TellPriceRaised).
local function raisePrice(c)
	c.priceFloor = W.MIN_PRICE
	local own = c
	if type(c.captain) == "string" and c.captain ~= "" then own = type(c.crewOwn) == "table" and c.crewOwn or nil end
	local price = own and tonumber(own.price)
	if price and price < W.MIN_PRICE then
		own.price, c.priceRaised = W.MIN_PRICE, true
		priceInWords(price)
	end
	local least = tonumber(c.lowestPrice) -- (the lowest offer this driver takes: nil or 0 is off)
	if least and least > 0 and least < W.MIN_PRICE then c.lowestPrice = W.MIN_PRICE end
end

-- This character's driver settings (W.CHAR_DEFAULTS), created on first use.
function W.Char()
	local db = W.db or W.InitDB()
	local key = W.myKey
	if (not key or key == "?") and W.UnitName then
		-- the name was unknown at login: ask again, so the saved entry is found
		local me = W.UnitName("player")
		key = me and W.Key(me) or nil
		if key then W.myName, W.myKey = me, key end
	end
	if not key or key == "?" then
		-- still unknown: settings for now, but no "?" entry is saved
		local tmp = {}
		fill(tmp, W.CHAR_DEFAULTS)
		return tmp
	end
	local c = db.chars[key]
	if type(c) ~= "table" then
		c = {}
		db.chars[key] = c
	end
	fill(c, W.CHAR_DEFAULTS)
	if c.priceFloor ~= W.MIN_PRICE then raisePrice(c) end
	return c
end
