-- The fake game's locale layer: a client of another language (deDE, frFR, esES, esMX, ptBR, ruRU, koKR,
-- zhCN, zhTW; enUS for the same shape in English). w:setLocale("deDE") (tests/harness.lua) loads this file
-- once and makes every client added AFTER it play that language: GetLocale, the game's own chat channels
-- ("Allgemein - Orgrimmar", "Handel - Stadt", "SucheNachGruppe"), the zone and subzone texts and map names
-- (by uiMapID, which no language changes), flight node names, UnitClass / UnitRace names (male and female),
-- LOCALIZED_CLASS_NAMES_*, the money words (GOLD_AMOUNT ...), the GlobalStrings Wuber reads (ERR_*, JOINED_PARTY
-- ...), the system lines the fake prints (CHAT_MSG_SYSTEM, UI_INFO_MESSAGE) and the Ritual of Summoning's name.
-- Realm names are not translated (the game does not). A world with no setLocale is the old English fake.
--
-- The names come from tests/lib/locales/<locale>.lua: each { text, "CONFIRMED <source>" | "UNCONFIRMED <why>" }.
-- A name the data does not have stays English and is counted in L.missing (L.report lists them).
--
-- What this layer can NOT prove (tests/localisation/KNOWN-FAILURES.md "What the fake cannot prove"): fonts and
-- glyphs (the fake draws no letters), the real client's string tables (the data is what sources say), the real
-- channel numbering after a zone change, the real CHAT_MSG_CHANNEL argument shapes per language.

return function(H)
	local L = { missing = {} }
	L.LOCALES = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
	L.OTHER = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

	local dataDir = H.root .. "/tests/lib/locales/"
	local cache = {}
	function L.data(loc)
		if cache[loc] == nil then
			local chunk = loadfile(dataDir .. tostring(loc) .. ".lua")
			if not chunk then error("tests/lib/locales/" .. tostring(loc) .. ".lua: no data for this locale", 2) end
			local d = chunk()
			for _, k in ipairs({ "channels", "classes", "races", "maps", "places", "subzones", "money", "globals", "spells" }) do
				d[k] = d[k] or {}
			end
			cache[loc] = d
		end
		return cache[loc]
	end

	-- an entry's text: { text, status }, a list of those (several sources: the first counts) or a plain string
	local function text(e)
		if type(e) == "table" then
			if type(e[1]) == "table" then return e[1][1] end
			return e[1]
		end
		return e
	end
	L.text = text
	function L.status(e)
		if type(e) == "table" then
			if type(e[1]) == "table" then return e[1][2] end
			return e[2] or e.src
		end
		return nil
	end

	local function miss(loc, what)
		L.missing[loc] = L.missing[loc] or {}
		L.missing[loc][what] = true
	end

	-- English zone / map name -> uiMapID (H.MAPS), built once
	local byName
	local function mapIdOf(name)
		if not byName then
			byName = {}
			for id, m in pairs(H.MAPS) do byName[m[1]] = id end
		end
		return byName[name]
	end
	L.mapIdOf = mapIdOf

	-- An English place, zone or subzone text as the client of locale "loc" shows it (unknown: English, counted).
	function L.place(loc, s, prefer)
		if type(s) ~= "string" or s == "" or loc == "enUS" then return s end
		local d = L.data(loc)
		local id = mapIdOf(s)
		local order = prefer == "sub" and { "subzones", "places", "maps" } or { "maps", "places", "subzones" }
		for _, k in ipairs(order) do
			local e
			if k == "maps" then e = id and d.maps[id] else e = d[k][s] end
			if e and text(e) then return text(e) end
		end
		miss(loc, "place " .. s)
		return s
	end

	function L.mapName(loc, id, english)
		if loc == "enUS" then return english end
		local e = L.data(loc).maps[id]
		if e and text(e) then return text(e) end
		miss(loc, "map " .. tostring(id))
		return english
	end

	-- the game's channels: English base key -> the zoneChannelID the game gives it (warcraft.wiki.gg
	-- CHAT_MSG_CHANNEL: 1 General, 2 Trade, 22 LocalDefense; LookingForGroup UNCONFIRMED: 26 as LFG-Bulletin-Board
	-- reads it, 24 in the wago.tools ChatChannels rows the zhCN data cites). Wuber reads none of them today.
	L.ZONE_CHANNEL_ID = { general = 1, trade = 2, localdefense = 22, lookingforgroup = 26 }
	local BASE_OF = { General = "general", Trade = "trade", LocalDefense = "localdefense", LookingForGroup = "lookingforgroup",
		WorldDefense = "worlddefense", Services = "services" }
	L.BASE_OF = BASE_OF

	-- The full name a channel shows on this client: General and LocalDefense carry the zone
	-- ("Allgemein - Orgrimmar"), Trade and Services the city word ("Handel - Stadt"), LookingForGroup nothing.
	function L.channelName(loc, base, zone, opts)
		local d = L.data(loc)
		local name = text(d.channels[base])
		if not name then miss(loc, "channel " .. base) name = base end
		if opts and opts.suffix == false then return name end
		if base == "general" or base == "localdefense" then
			return name .. " - " .. L.place(loc, zone or "")
		elseif base == "trade" or base == "services" then
			return name .. " - " .. (text(d.cityWord) or "City")
		end
		return name
	end

	-- (harness hook, World:addClient) the game's own channels of a new client in its language
	function L.channels(w, loc, list, zone)
		for _, c in ipairs(list) do
			local base = BASE_OF[c.name]
			if base then
				c.base = base
				c.name = L.channelName(loc, base, zone, w.localeOpts)
				c.zoneID = L.ZONE_CHANNEL_ID[base]
			end
		end
	end

	-- English format -> Lua pattern with captures for %s / %d
	local function toPattern(fmt)
		local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
		p = p:gsub("%%%%s", "(.-)"):gsub("%%%%d", "(%%d+)")
		return "^" .. p .. "$"
	end

	-- The English lines the fake prints itself (H.SYSTEM_LINES, "Trade complete.") in the client's language
	local ENGLISH = { ERR_TRADE_COMPLETE = "Trade complete.", ERR_TRADE_CANCELLED = "Trade cancelled." }
	for k, v in pairs(H.SYSTEM_LINES) do ENGLISH[k] = v end
	function L.systemText(loc, s)
		if type(s) ~= "string" or loc == "enUS" then return s end
		local g = L.data(loc).globals
		for k, eng in pairs(ENGLISH) do
			local own = text(g[k])
			if own then
				if s == eng then return own end
				local caps = { s:match(toPattern(eng)) }
				if #caps > 0 then
					local ok, out = pcall(string.format, own, unpack(caps))
					if ok then return out end
				end
			end
		end
		return s
	end

	-- (harness hook, World:addClient, before any addon loads) the client's API in its language
	function L.install(client)
		local loc = client.locale
		if not loc then return end
		local d = L.data(loc)
		local env = client.env
		env.GetLocale = function() return loc end
		-- zone texts: the fake keeps English in player.zone / subZone; the client shows its own
		local function wrapZone(name, prefer)
			local orig = env[name]
			if type(orig) ~= "function" then return end
			env[name] = function(...)
				local v = orig(...)
				if type(v) == "string" then return L.place(loc, v, prefer) end
				return v
			end
		end
		wrapZone("GetRealZoneText") wrapZone("GetZoneText") wrapZone("GetSubZoneText", "sub") wrapZone("GetMinimapZoneText", "sub")
		-- map names by uiMapID
		local CM = env.C_Map
		if type(CM) == "table" then
			local function info(t)
				if type(t) ~= "table" or type(t.name) ~= "string" or type(t.mapID) ~= "number" then return t end
				local c = {}
				for k, v in pairs(t) do c[k] = v end
				c.name = L.mapName(loc, t.mapID, t.name)
				return c
			end
			for _, fn in ipairs({ "GetMapInfo", "GetMapInfoAtPosition" }) do
				local orig = CM[fn]
				if type(orig) == "function" then CM[fn] = function(...) return info(orig(...)) end end
			end
			local area = CM.GetAreaInfo
			if type(area) == "function" then
				CM.GetAreaInfo = function(...)
					local v = area(...)
					if type(v) == "string" then return L.place(loc, v, "sub") end
					return v
				end
			end
			local kids = CM.GetMapChildrenInfo
			if type(kids) == "function" then
				CM.GetMapChildrenInfo = function(...)
					local t = kids(...)
					if type(t) ~= "table" then return t end
					local out = {}
					for i, x in ipairs(t) do out[i] = info(x) end
					return out
				end
			end
		end
		-- class and race names (the token stays English, as in the game)
		local function sexOf(unit)
			local u = client:unit(unit or "player")
			return u and u.sex or 2
		end
		local function className(tok, sex)
			local e = d.classes[tok]
			if not e then miss(loc, "class " .. tostring(tok)) return nil end
			return (sex == 3 and e.female) or e.male
		end
		local origClass = env.UnitClass
		if type(origClass) == "function" then
			env.UnitClass = function(unit)
				local n, tok, id = origClass(unit)
				if type(n) == "string" and type(tok) == "string" then n = className(tok, sexOf(unit)) or n end
				return n, tok, id
			end
		end
		if env.UnitSex == nil then env.UnitSex = function(unit) return sexOf(unit) end end
		local RACE_ID = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Tauren = 6, Gnome = 7, Troll = 8 }
		if env.UnitRace == nil then
			env.UnitRace = function(unit)
				local u = client:unit(unit or "player")
				if not u then return nil end
				local tok = u.race or ((u.faction or "Horde") == "Alliance" and "Human" or "Orc")
				local e = d.races[tok]
				local n = e and ((sexOf(unit) == 3 and e.female) or e.male) or tok
				return n, tok, RACE_ID[tok]
			end
		end
		local male, female = {}, {}
		for tok, e in pairs(d.classes) do male[tok] = e.male female[tok] = e.female or e.male end
		env.LOCALIZED_CLASS_NAMES_MALE, env.LOCALIZED_CLASS_NAMES_FEMALE = male, female
		-- GlobalStrings and money words
		for k, e in pairs(d.globals) do if text(e) then env[k] = text(e) end end
		for k, e in pairs(d.money) do if text(e) then env[k] = text(e) end end
		-- the lines the fake prints in English: in the client's language
		local chatEvent, fire = H.Client.chatEvent, H.Client.fire
		client.chatEvent = function(self, event, msg, ...)
			if event == "CHAT_MSG_SYSTEM" then msg = L.systemText(loc, msg) end
			return chatEvent(self, event, msg, ...)
		end
		client.fire = function(self, event, a, b, ...)
			if event == "UI_INFO_MESSAGE" then b = L.systemText(loc, b) end
			return fire(self, event, a, b, ...)
		end
	end

	-- World:openTaxi / World:openTaxiMap (tests/lib/fakes8.lua): the flight master's node names
	-- ("Ratchet, The Barrens") in the client's language
	local function localNodes(loc, nodes)
		if not loc or loc == "enUS" or type(nodes) ~= "table" then return nodes end
		local out = {}
		for i, n in ipairs(nodes) do
			local c = {}
			for k, v in pairs(n) do c[k] = v end
			if type(n.name) == "string" then
				local head, tail = n.name:match("^([^,]+),%s*(.+)$")
				if head then c.name = L.place(loc, head, "sub") .. ", " .. L.place(loc, tail)
				else c.name = L.place(loc, n.name, "sub") end
			end
			out[i] = c
		end
		return out
	end
	L.localNodes = localNodes
	for _, name in ipairs({ "openTaxi", "openTaxiMap" }) do
		local orig = H.World[name]
		if type(orig) == "function" then
			H.World[name] = function(self, client, nodes, ...)
				return orig(self, client, localNodes(client.locale, nodes), ...)
			end
		end
	end

	-- w:setLocale(loc [, { suffix = false }]): clients added from now on play "loc"; nil goes back to the
	-- old English fake. The spell name is the world's (every client's game names it the same in one world).
	function L.setWorld(w, loc, opts)
		if loc ~= nil then L.data(loc) end
		w.locale, w.localeOpts = loc, opts
		local spell = loc and text(L.data(loc).spells.RITUAL_OF_SUMMONING)
		w.ritualName = (loc and loc ~= "enUS" and spell) or "Ritual of Summoning"
		return w
	end

	-- the names this run could not translate (a gap in the data, not a Wuber bug)
	function L.report()
		local out = {}
		for loc, set in pairs(L.missing) do
			for what in pairs(set) do out[#out + 1] = loc .. ": " .. what end
		end
		table.sort(out)
		return out
	end

	return L
end
