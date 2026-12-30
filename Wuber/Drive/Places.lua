-- Module: Drive.Places
-- Purpose: Place names riders use and reading "WTB summon to X" chat lines (was Drive_Places.lua).
-- API: W.Drive, DR.Norm, DR.PLACES, DR.Distance, DR.Near, DR.Summonish, DR.PlaceEntry, DR.DestNames,
--   DR.PlaceIn, DR.Mentions, DR.HasGameLink, DR.PublicWant, DR.AskedPlaces, DR.MapOf, DR.PlaceOf, DR.Stations, DR.WorkStations,
--   DR.MultiStation, DR.StationList, DR.SetStation, DR.StationOf, DR.MyStation, DR.ForMyStation,
--   DR.DestIn, DR.WishIn (3.0.0: the same with several places open), DR.Route, DR.ArrivedAt, DR.AwayStation, DR.HereFor
-- Internals: SELL, SELLISH, ADVERT_PHRASES, NearWord, Arrows, nickAt (W.NICKS in a line)
-- Uses: Core.Places (W.NICKS, Mod.nickList)
-- Later: Drive.Careful (IsWhisperIf at run time)
-- Events: listens Listen DRIVE_STATIONS; fires DRIVE_STATIONS
-- Standalone: no
-- Test: tests/drive/places_test.lua
-- From: Drive_Places.lua 1-703 (Wuber 2.2.1)
--
-- Drive_Places: the names players use for where they want to go, and reading a public chat
-- line for "I want to buy a summon to X" (Ritual Rides' Places.lua, on Wuber's one place table).
--
--   "wtb summon ratchet", "LF summ to rachet pls", "any lock for ratchet?"  -> a buyer, Ratchet
--   "WTS summons to Ratchet, whisper me"                                    -> a seller: left alone
--
-- RR's alias lists are merged into the matching W.PLACES entries (p.aliases, at load: only
-- Places.lua's table is touched, no Drive file is called). Places only RR knew are kept in a
-- local list for matching only.

local _, W = ...
local Mod = W.Module("Drive.Places", {})
W.Drive = W.Drive or {}
local DR = W.Drive

-- RR's names (lower case, no apostrophes). The first is how the place is written.
local RR_PLACES = {
	{ "Ratchet", "ratchet", "rachet", "ratchett", "rachett", "ratchit", "ratch", "ratchet docks" },
	{ "Orgrimmar", "orgrimmar", "orgrimar", "orgimmar", "orgrimmer", "orgri", "orgrim", "org", "og", "ogri", "oggri", "ogr" },
	{ "Thunder Bluff", "thunder bluff", "thunderbluff", "thunder bluf", "tb" },
	{ "Crossroads", "crossroads", "the crossroads", "xroads", "xr", "cross roads" },
	{ "Gadgetzan", "gadgetzan", "gadgetzen", "gadgetsan", "gadget", "gadge", "gz" },
	{ "Everlook", "everlook", "ever look" },
	{ "Cenarion Hold", "cenarion hold", "cenarion", "ch" },
	{ "Marshal's Refuge", "marshals refuge", "marshal refuge", "marshals" },
	{ "Splintertree Post", "splintertree", "splinter tree" },
	{ "Brackenwall Village", "brackenwall", "bracken wall" },
	{ "Camp Mojache", "camp mojache", "mojache" },
	{ "Valormok", "valormok" },
	{ "Moonglade", "moonglade", "nighthaven" },
	{ "Theramore", "theramore" },
	{ "Undercity", "undercity", "under city", "the undercity", "uc", "u c", "ucity", "undercit", "undercty", "undrcity", "undercitty", "undacity", "undercitee", "underctiy", "undercitys" },
	{ "Booty Bay", "booty bay", "bootybay", "booty", "bb" },
	{ "Kargath", "kargath" },
	{ "Thorium Point", "thorium point", "thorium" },
	{ "Light's Hope Chapel", "lights hope chapel", "lights hope", "light hope", "lhc" },
	{ "Grom'gol", "gromgol", "grom gol", "grom" },
	{ "Revantusk Village", "revantusk" },
	{ "Tarren Mill", "tarren mill", "tarrenmill", "tm" },
	{ "Hammerfall", "hammerfall" },
	{ "Stonard", "stonard" },
	{ "Ironforge", "ironforge", "iron forge" },
	{ "Stormwind", "stormwind", "storm wind", "sw" },
	{ "Darnassus", "darnassus", "darn" },
	{ "Blackrock Mountain", "blackrock mountain", "blackrock", "black rock", "brm", "brd", "lbrs", "ubrs", "mc", "molten core", "bwl", "blackrock depths", "blackrock spire" },
	{ "Stratholme", "stratholme", "strat", "strath", "stratholm" },
	{ "Scholomance", "scholomance", "scholo", "scholo mance" },
	{ "Dire Maul", "dire maul", "diremaul", "dm", "dmn", "dme", "dmw", "dm north", "dm east", "dm west" },
	{ "Zul'Farrak", "zulfarrak", "zul farrak", "zf" },
	{ "Maraudon", "maraudon", "mara" },
	{ "Sunken Temple", "sunken temple", "temple of atalhakkar", "st" },
	{ "Uldaman", "uldaman", "ulda", "uld" },
	{ "Razorfen Downs", "razorfen downs", "rfd" },
	{ "Razorfen Kraul", "razorfen kraul", "rfk" },
	{ "Wailing Caverns", "wailing caverns", "wc" },
	{ "Scarlet Monastery", "scarlet monastery", "scarlet", "sm", "sm cath", "sm arm", "sm lib", "sm gy" },
	{ "Shadowfang Keep", "shadowfang keep", "shadowfang", "sfk" },
	{ "Blackfathom Deeps", "blackfathom deeps", "blackfathom", "bfd" },
	{ "Gnomeregan", "gnomeregan", "gnomer", "gnomeragan" },
	{ "Zul'Gurub", "zulgurub", "zul gurub", "zg" },
	{ "Onyxia's Lair", "onyxias lair", "onyxia", "ony" },
	{ "Ahn'Qiraj", "ahnqiraj", "ahn qiraj", "aq", "aq20", "aq40" },
	{ "Tanaris", "tanaris" },
	{ "Un'Goro Crater", "ungoro crater", "ungoro", "un goro" },
	{ "Felwood", "felwood", "fel wood" },
	{ "Winterspring", "winterspring", "winter spring", "ws" },
	{ "Silithus", "silithus" },
	{ "Azshara", "azshara" },
	{ "Feralas", "feralas" },
	{ "Desolace", "desolace" },
	{ "Dustwallow Marsh", "dustwallow marsh", "dustwallow", "dwm" },
	{ "Thousand Needles", "thousand needles", "1k needles", "1000 needles", "needles" },
	{ "Stonetalon Mountains", "stonetalon mountains", "stonetalon", "stm" },
	{ "Ashenvale", "ashenvale" },
	{ "The Barrens", "the barrens", "barrens" },
	{ "Durotar", "durotar", "razor hill", "razorhill" },
	{ "Mulgore", "mulgore", "bloodhoof village", "bloodhoof" },
	{ "Searing Gorge", "searing gorge", "searing", "sg" },
	{ "Burning Steppes", "burning steppes", "burning steps", "steppes", "bs" },
	{ "Badlands", "badlands", "bad lands" },
	{ "Eastern Plaguelands", "eastern plaguelands", "eastern plague", "epl" },
	{ "Western Plaguelands", "western plaguelands", "western plague", "wpl" },
	{ "The Hinterlands", "the hinterlands", "hinterlands", "hinterland" },
	{ "Stranglethorn Vale", "stranglethorn vale", "stranglethorn", "stv" },
	{ "Swamp of Sorrows", "swamp of sorrows", "sos" },
	{ "Blasted Lands", "blasted lands", "blasted" },
	{ "Arathi Highlands", "arathi highlands", "arathi" },
	{ "Hillsbrad Foothills", "hillsbrad foothills", "hillsbrad" },
	{ "Alterac Mountains", "alterac mountains", "alterac" },
	{ "Silverpine Forest", "silverpine forest", "silverpine" },
	{ "Tirisfal Glades", "tirisfal glades", "tirisfal" },
	{ "Deadwind Pass", "deadwind pass", "deadwind", "kara" },
	{ "The Riverglades", "the riverglades", "riverglades", "river glades" },
	{ "Mount Hyjal", "mount hyjal", "hyjal", "mt hyjal" },
	{ "Shen'dralas", "shendralas", "shen dralas" },
	-- every other Classic zone and city riders name: a line asking for one is somewhere else
	{ "Loch Modan", "loch modan", "lochmodan", "loch", "thelsamar" },
	{ "Dun Morogh", "dun morogh", "dunmorogh", "morogh", "kharanos" },
	{ "Elwynn Forest", "elwynn forest", "elwynn", "elwyn", "goldshire" },
	{ "Westfall", "westfall", "west fall", "sentinel hill" },
	{ "Redridge Mountains", "redridge mountains", "redridge", "red ridge", "lakeshire" },
	{ "Duskwood", "duskwood", "dusk wood", "darkshire" },
	{ "Wetlands", "wetlands", "the wetlands", "menethil harbor", "menethil" },
	{ "Darkshore", "darkshore", "dark shore", "auberdine" },
	{ "Teldrassil", "teldrassil", "teldrasil", "dolanaar" },
	{ "Silvermoon City", "silvermoon city", "silvermoon" },
	{ "The Exodar", "the exodar", "exodar" },
	{ "Shattrath City", "shattrath city", "shattrath", "shatt" },
	{ "Dalaran", "dalaran" },
	{ "Southshore", "southshore", "south shore" },
	{ "Astranaar", "astranaar", "astranar" },
	{ "Camp Taurajo", "camp taurajo", "taurajo" },
	{ "The Sepulcher", "the sepulcher", "sepulcher" },
	{ "Ragefire Chasm", "ragefire chasm", "ragefire", "rfc" },
	{ "The Deadmines", "the deadmines", "deadmines", "deadmine" },
	{ "The Stockade", "the stockade", "stockade", "stockades" },
}

-- Names of W.PLACES that are common words in chat lines: never matched as a place.
local STOP = { ["if"] = true, ["the"] = true, ["bay"] = true, ["hold"] = true, ["or"] = true, ["in"] = true,
	["at"] = true, ["to"] = true, ["on"] = true, ["a"] = true, ["i"] = true, ["me"] = true, ["post"] = true,
	["vc"] = true } -- (voice chat, and "you" in Portuguese; Where to? still takes it for The Deadmines)

-- Lower case, apostrophes dropped, the rest not a letter or digit a space, padded with
-- spaces so " word " finds whole words only.
function DR.Norm(text)
	local s = tostring(text or ""):lower()
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	s = s:gsub("|h.-|h(.-)|h", "%1")
	s = s:gsub("['`]", ""):gsub("\226\128\153", "")
	s = s:gsub("[^%a%d]+", " ")
	return " " .. s:gsub("^%s+", ""):gsub("%s+$", "") .. " "
end

local function bare(text) return (DR.Norm(text):gsub("^ ", ""):gsub(" $", "")) end

-- The matching list: { name, alias, alias... } per place, RR's and Wuber's merged.
local PLACES = {}
DR.PLACES = PLACES

do
	local byName = {}
	local function entryFor(name)
		local n = bare(name)
		local e = byName[n]
		if not e then
			e = { name, seen = {} }
			byName[n] = e
			PLACES[#PLACES + 1] = e
		end
		return e
	end
	local function addName(e, n)
		n = bare(n)
		if n ~= "" and not STOP[n] and not e.seen[n] then
			e.seen[n] = true
			e[#e + 1] = n
		end
	end
	-- Wuber's places first (their names are how places are written on the network)
	local wByName = {}
	for _, p in ipairs(W.PLACES or {}) do
		local e = entryFor(p.name)
		e.place = p
		addName(e, p.name)
		for _, n in ipairs(p.names or {}) do addName(e, n) end
		wByName[bare(p.name)] = p
	end
	for _, r in ipairs(RR_PLACES) do
		local p = (W.ExactPlace and W.ExactPlace(r[1])) or wByName[bare(r[1])]
		local e = p and byName[bare(p.name)] or entryFor(r[1])
		for i = 2, #r do addName(e, r[i]) end
		addName(e, r[1])
		if p then
			-- the aliases riders type, on Wuber's own place
			p.aliases = p.aliases or {}
			local have = {}
			for _, a in ipairs(p.aliases) do have[a] = true end
			for _, n in ipairs(p.names or {}) do have[n] = true end
			have[W.NormPlace and W.NormPlace(p.name) or bare(p.name)] = true
			for i = 2, #r do
				local n = bare(r[i])
				if n ~= "" and not have[n] and not STOP[n] then
					have[n] = true
					p.aliases[#p.aliases + 1] = n
				end
			end
		end
	end
	for _, e in ipairs(PLACES) do e.seen = nil end
end

local function has(norm, phrase)
	return norm:find(" " .. phrase .. " ", 1, true) ~= nil
end

---------------------------------------------------------------------------
-- Typos
---------------------------------------------------------------------------

-- (the edit distance and the typo allowance are Core.Places': the rider's "/wuber <place>" uses the same)
local distance = W.EditDistance
DR.Distance = distance

local allowed = W.TyposAllowed

-- (2.9.9) words of their own one letter from a new place's name ("stocks", "Blackmaw"): no misspelt place
local OWN_WORD = { stock = true, stack = true, stacks = true, socks = true, sticks = true, shocks = true, smocks = true, stocky = true,
	stockt = true, blackmail = true, blackman = true, blackmage = true, blackcap = true }
-- (perf audit) a name's word count, typo allowance and joined spelling do not change: worked out once a name
local NAME_INFO = {}
local function infoOf(n)
	local count = 1
	for _ in n:gmatch(" ") do count = count + 1 end
	local spelt = n:gsub(" ", "")
	local info = { count, allowed(#n), spelt }
	NAME_INFO[n] = info
	return info
end
local function near(norm, phrase, words)
	if has(norm, phrase) then return true end
	local info = NAME_INFO[phrase] or infoOf(phrase)
	local n, limit, joined = info[1], info[2], info[3]
	if limit == 0 then return false end
	words = words or {}
	if #words == 0 then for w in norm:gmatch("%S+") do words[#words + 1] = w end end
	local long = #phrase
	for i = 1, #words do
		if i + n - 1 <= #words then
			local chunk = n == 1 and words[i] or table.concat(words, " ", i, i + n - 1)
			-- (a length further off than the allowance is never near: most words end here)
			local off = #chunk - long
			if off <= limit and -off <= limit and not OWN_WORD[chunk] and distance(chunk, phrase, limit) <= limit then return true end
		end
		if n > 1 and distance(words[i], joined, limit) <= limit then return true end
	end
	return false
end
DR.Near = near

-- "summon" misspelt: sumon, summn, summoon, sunmon, smmon, summonig ...
local SPELLINGS = { "summon", "summons", "summoning", "summoner" }
local function summonish(w)
	if #w < 4 then return false end
	for _, s in ipairs(SPELLINGS) do
		local limit = (#s >= 8 and #w >= 8) and 2 or 1
		if distance(w, s, limit) <= limit then return true end
	end
	return false
end
DR.Summonish = summonish

-- (20 Nov) topic words one letter off (one substitution, insertion, deletion or swap): only for a word
-- of 5+ letters against a target of 6+ letters, and never a real word ("postal", "mortal", "warlord").
local TYPO_TARGETS = { "portal", "portals", "teleport", "warlock", "warlocks" }
local NOT_TOPIC = { postal = true, mortal = true, mortals = true, portly = true, warlord = true, warlords = true, portico = true }
local function topicish(w)
	if #w < 5 or NOT_TOPIC[w] then return false end
	for _, s in ipairs(TYPO_TARGETS) do
		if distance(w, s, 1) <= 1 then return true end
	end
	return false
end

-- Every place name and alias in one table (a lookup, not a scan of
-- ~350 names): BYNAME[name or alias] = entry (the first entry that has it, in PLACES order);
-- ALIAS[alias] = entry and ORDER[alias] = its number for the exact search in a line; MAXW = the most words in one.
local BYNAME, ALIAS, ORDER, MAXW = {}, {}, {}, 1
do
	local order = 0
	for _, entry in ipairs(PLACES) do
		local own = bare(entry[1])
		if own ~= "" and not BYNAME[own] then BYNAME[own] = entry end
		for i = 2, #entry do
			local n = entry[i]
			order = order + 1
			if not BYNAME[n] then BYNAME[n] = entry end
			if not ALIAS[n] then ALIAS[n], ORDER[n] = entry, order end
			local nw = 1
			for _ in n:gmatch(" ") do nw = nw + 1 end
			if nw > MAXW then MAXW = nw end
		end
	end
	for _, e in ipairs(W.Mod("Core.Places").nickList) do -- (3.0.0: W.NICKS, the ones that are a place wherever they stand)
		local entry = e.nick == "any" and not BYNAME[e[1]] and BYNAME[bare(e[2].name)]
		if entry then
			order = order + 1
			BYNAME[e[1]], ALIAS[e[1]], ORDER[e[1]] = entry, entry, order
		end
	end
end

-- (3.0.0) The other words players have for a place (W.NICKS), as a line has them: the entry named at words[i], by which words, and
-- how they are read. alone: the line names no other place. Exactly spelled only: many are one letter from an everyday word.
local rideWord -- (below: "summon", "portal", "tp" and their misspellings)
local NICK_TWO = {} -- the first words of the ones of two words
for word in pairs(W.NICKS) do
	local first = word:match("^(%S+) %S+$")
	if first then NICK_TWO[first] = true end
end
local NOT_ASK = { me = true, e = true, w = true, n = true, east = true, west = true, north = true, tribute = true, tribut = true } -- ("dm me", and Dire Maul's wings)
local ASKS_TO = { me = true, us = true, pls = true, plz = true, please = true, lock = true, warlock = true, mage = true }
local TO = { to = true, ["2"] = true, too = true, into = true, towards = true, toward = true, til = true, till = true, nach = true }
local function nickAt(words, i, alone)
	local e, n = NICK_TWO[words[i]] and words[i + 1] and W.NICKS[words[i] .. " " .. words[i + 1]], 2
	if not e then e, n = W.NICKS[words[i]], 1 end
	if not e or e.nick == "box" or e.nick == "ask" and NOT_ASK[words[i + 1] or ""] then return nil end
	if e.nick == "near" or e.nick == "to" then
		local b = i - 1
		if words[b] == "the" then b = b - 1 end
		local before, after = words[b], words[i + n]
		if TO[before or ""] then
			local x = words[b - 1]
			if not (x and (ASKS_TO[x] or rideWord(x) or BYNAME[x])) then return nil end -- ("I have to dc")
		elseif not (e.nick == "near" and alone and (before and rideWord(before) or after and rideWord(after))) then
			return nil
		end
	end
	return BYNAME[bare(e[2].name)], e[1], e.nick
end

-- The matching entry of a place name ({ name, aliases... }), or nil.
function DR.PlaceEntry(name)
	local n = bare(name)
	if n == "" then return nil end
	return BYNAME[n]
end

-- Every name the destination goes by: its own, its place's names, and "Also called" words.
-- The last answer is kept: it follows from the destination and the "Also called" words alone (the place names are
-- built once, at load), and every chat line asks. Callers only read the list.
-- dest: the destination, from a caller who has it already (working it out asks the game where the driver stands).
local destList, destFor, destWordsFor
function DR.DestNames(dest)
	dest = dest or DR.Dest and DR.Dest() or ""
	local words = tostring(DR.char and DR.char().destWords or "")
	if destList and dest == destFor and words == destWordsFor then return destList end
	local out, seen = {}, {}
	local function add(n)
		n = bare(n)
		if n ~= "" and not seen[n] then
			seen[n] = true
			out[#out + 1] = n
		end
	end
	add(dest)
	local known = W.PlaceNamed(dest) -- (3.0.0: typed in another language, or with more words around it)
	local entry = DR.PlaceEntry(dest) or known and DR.PlaceEntry(known.name)
	if entry then
		for i = 2, #entry do add(entry[i]) end
	end
	-- (2.9.9) at a new entrance: also the names of the city or zone around it, which this spot was called before (W.GoesTo)
	local at = W.ExactPlace and W.ExactPlace(dest)
	local around = at and at.r and DR.PlaceEntry(at.wire)
	if around then
		for i = 2, #around do add(around[i]) end
	end
	local main = at and at.main and DR.PlaceEntry(at.main) -- (3.0.0: another door of that raid)
	for i = 2, main and #main or 0 do add(main[i]) end
	for w in words:gmatch("[^,]+") do add(w) end
	destList, destFor, destWordsFor = out, dest, words
	return out
end

-- The place a line names (the longest name found first), or nil.
function DR.PlaceIn(norm)
	local words = {}
	for w in norm:gmatch("%S+") do words[#words + 1] = w end
	-- exact: every run of up to MAXW words looked up (the longest name wins, then the first)
	local best, bestLen, bestOrder
	for i = 1, #words do
		for k = 1, MAXW do
			if i + k - 1 > #words then break end
			local run = table.concat(words, " ", i, i + k - 1)
			local entry = ALIAS[run]
			if entry then
				local n, order = #run, ORDER[run]
				if not bestLen or n > bestLen or (n == bestLen and order < bestOrder) then
					best, bestLen, bestOrder = entry, n, order
				end
			end
		end
	end
	if best then return best end
	for i = 1, #words do
		local entry = nickAt(words, i, true)
		if entry then return entry end
	end
	for _, entry in ipairs(PLACES) do
		for i = 2, #entry do
			if near(norm, entry[i], words) then return entry end
		end
	end
	return nil
end

-- (AUD-57) the word before a place, stepping over "the": "I'm in the badlands" is "in", not "the"
local function wordBefore(words, at)
	local b = words[at - 1]
	if b == "the" then b = words[at - 2] end
	return b
end
local FROM = { from = true, frm = true, fron = true, ["in"] = true, at = true, leaving = true, outside = true, near = true, von = true, form = true }

local function spanEnd(words, m)
	local nw = 1
	for _ in tostring(m.name or ""):gmatch(" ") do nw = nw + 1 end
	if nw > 1 and m.at + nw - 1 <= #words then
		local name = tostring(m.name or "")
		local limit = allowed(#name)
		local chunk = table.concat(words, " ", m.at, m.at + nw - 1)
		if chunk == name or (limit > 0 and #chunk >= 4 and distance(chunk, name, limit) <= limit) then
			return m.at + nw - 1
		end
	end
	return m.at
end

-- Place start indices preceded by FROM, including coordinated places ("in org? or UC").
local function markFromAt(words, mine, others)
	local fromAt, fromEnd = {}, {}
	local all = {}
	for _, m in ipairs(mine) do all[#all + 1] = m end
	for _, m in ipairs(others) do all[#all + 1] = m end
	table.sort(all, function(a, b) return a.at < b.at end)
	for _, m in ipairs(all) do
		local prev = m.at - 1
		if words[prev] == "the" then prev = prev - 1 end
		local b = words[prev]
		local isFrom = (b ~= nil and FROM[b] == true)
			or ((b == "or" or b == "and") and prev > 1 and fromEnd[prev - 1] == true)
		if isFrom then
			fromAt[m.at] = true
			fromEnd[spanEnd(words, m)] = true
		end
	end
	return fromAt
end

-- Words that follow "to"/"2" and are no place: pronouns, verbs ("to pay"), groups, counts
-- ("2 ppl"), fillers. Any other word there is a place, known or not ("summons to loch modan?").
local NOT_PLACE = {}
for w in ([[me us you u ya yall him her them it its my our your ur their his this that these those there here where
	wherever anywhere somewhere everywhere home a an any anyone anybody someone somebody everyone all both each some
	one two three four five other another same next first last be go get got buy pay do make help take come give have
	see sell trade join inv invite run fly walk travel finish turn quest farm grind kill save skip spend find meet
	bring use tank heal play start wait stay say ask know work try keep let put set show tip talk ride return head move
	reach catch hit raid level lvl queue que attune hand deliver collect gather pick loot learn train visit explore
	avoid rejoin hearth die rez res cast open close leave stop check sign accept decline cancel hurry rush chill relog
	log swap switch change craft cook fish follow look read reply answer call port hang spare afford tell thank sit
	group grp party dungeon dungeons dung instance inst stone stones meeting city town capital world zone boss
	bosses bg bgs guild friend friends mate mates buddy alt alts char chars toon toons people ppl peeps players player
	person persons guys more of x times min mins minute minutes sec secs hour hours hrs stack stacks spot spots slot
	slots man men pls plz please thanks thx ty asap now fast quick quickly soon today tonight lol lmao xd ok okay
	yes no not also again back off up out down over away
	location loc locations myself self yourself ourselves entrance entry inside front top bottom side middle centre center
	area place spot coords coordinates position pos arena afk bank banker ah auction auctioneer trainer trainers vendor
	vendors repair mailbox mail inn innkeeper tavern flightpath flight fp flightmaster fm gryphon wyvern bat zeppelin zep
	zepp boat ship tram docks dock graveyard gy spirit healer corpse body npc stable stables stablemaster barber gate
	gates bridge tower cave lake river pvp battleground battlegrounds duel duels event rogue warrior mage priest hunter
	druid shaman paladin class]]):gmatch("%a+") do NOT_PLACE[w] = true end
local TO_PLACE = { to = true, ["2"] = true, into = true, towards = true, toward = true }

-- The first word after "to"/"2" (past "the") that is no known place of the line (taken[i]), no common word and
-- no topic word, and not a typo of my own place (it starts as one of names does): the place the line asks
-- for that no list knows, and where; or nil. skip(w): more words that are no place (the request words).
local function unknownTo(words, taken, names, skip)
	for i = 1, #words - 1 do
		if TO_PLACE[words[i]] then
			local j = i + 1
			if words[j] == "the" then j = j + 1 end
			local w = words[j]
			local placeLike = w and not taken[j] and #w >= 3 and not w:find("%A") and not NOT_PLACE[w]
				and not (skip and skip(w))
			if placeLike then
				for _, n in ipairs(names or {}) do
					if (#n >= 3 and w:sub(1, 3) == n:sub(1, 3)) or (#n >= 3 and w:sub(1, #n) == n) then placeLike = false end
				end
			end
			if placeLike then return w, j end
		end
	end
	return nil
end

-- The word positions the found places cover (a place of two words covers both).
local function covered(lists)
	local t = {}
	for _, list in ipairs(lists) do
		for _, m in ipairs(list) do
			local nw = 1
			for _ in tostring(m.name or ""):gmatch(" ") do nw = nw + 1 end
			for k = m.at, m.at + nw - 1 do t[k] = true end
		end
	end
	return t
end

-- Every place a line names: `mine` (names of my destination) and `others`.
-- (perf audit) What a word of a chat line is near, remembered. Chat says the same few thousand words all day, and
-- holding each new word against every place name costs about as much as the rest of reading the line. So the first
-- time a word is seen it is held against every one-word place name once (SINGLES: the names of the place list), and
-- what it is near (within the typo allowance) is kept: usually nothing. The answer for a word and a name never
-- changes (it depends only on the two spellings and the allowance the name's length sets). Emptied at 4,000 words, so
-- it never holds more than a few hundred KB. A name not in the list gets the plain distance, as before.
-- (3.0.3, the memory and CPU hotfix) The names of the place list are looked up by what a word or a run of words could be, not walked
-- one by one for every word of every line: NAMES[o] and ENTRY[o] = the name and its place, in the list's own order; NAME_AT[name] = its
-- first number and SAME[o] = the next one of the same name; RUNS[words in it][letters in it] = the numbers of the names of several
-- words; SPELT[letters in it] = the names with an allowance by their joined spelling (each once).
local SINGLES, SINGLES_KEY = {}, nil
local NAMES, ENTRY, NAME_AT, SAME, RUNS, SPELT, RUN_MAX = {}, {}, {}, {}, {}, {}, 1
local WORD_NEAR, WORD_NEAR_N, NO_NEAR = {}, 0, {}
local function push(map, key, v)
	local list = map[key]
	if not list then
		list = {}
		map[key] = list
	end
	list[#list + 1] = v
end
-- A name's letters, each once, the rarest in English first. Every one of them that the other text has not costs at least one edit
-- (added or changed; two swapped bring no new letter), so after limit + 1 of them the pair is too far apart: mostly said after three
-- looks, before the edit distance is asked at all. seen(text) notes a text's letters: SEEN[letter] == SEEN_NOW.
local SEEN, SEEN_NOW = {}, 0
local LETTERS = {} -- [name] = them, one short string (made when first asked for)
local byte = string.byte
local function lettersOf(name)
	local kept = LETTERS[name]
	if not kept then
		kept = ("qzxjkvwybfpgcmudlhrsntoiae"):gsub("[^" .. name:gsub("[^a-z]", "") .. "]", "")
		LETTERS[name] = kept
	end
	return kept
end
local function seen(text)
	SEEN_NOW = SEEN_NOW + 1
	for i = 1, #text do SEEN[byte(text, i)] = SEEN_NOW end
end
local function lacks(letters, limit)
	local out, have, stamp = 0, SEEN, SEEN_NOW
	local a, b, c = byte(letters, 1, 3) -- (three looks settle nearly every pair)
	if a and have[a] ~= stamp then out = 1 end
	if b and have[b] ~= stamp then out = out + 1 end
	if out > limit then return true end
	if c and have[c] ~= stamp then
		if out == limit then return true end
		out = out + 1
	end
	for i = 4, #letters do
		if have[byte(letters, i)] ~= stamp then
			out = out + 1
			if out > limit then return true end
		end
	end
	return false
end
local function singlesNow()
	local key = #PLACES
	for _, entry in ipairs(PLACES) do key = key + #entry end
	if key ~= SINGLES_KEY then
		SINGLES, SINGLES_KEY, WORD_NEAR, WORD_NEAR_N = {}, key, {}, 0
		NAMES, ENTRY, NAME_AT, SAME, RUNS, SPELT, RUN_MAX = {}, {}, {}, {}, {}, {}, 1
		for _, entry in ipairs(PLACES) do
			for i = 2, #entry do
				local n = entry[i]
				if type(n) == "string" then
					local info = NAME_INFO[n] or infoOf(n)
					local nw, o = info[1], #NAMES + 1
					NAMES[o], ENTRY[o] = n, entry
					NAME_AT[n], SAME[o] = o, NAME_AT[n]
					if nw > 1 then
						if nw > RUN_MAX then RUN_MAX = nw end
						RUNS[nw] = RUNS[nw] or {}
						push(RUNS[nw], #n, o)
					end
					if info[2] > 0 and not SINGLES[n] then
						-- a name of several words is also matched by one word written without the spaces: joined to it
						SINGLES[n] = info
						push(SPELT, #info[3], n)
					end
				end
			end
		end
	end
	return SINGLES
end
local function nearWord(word)
	local near = WORD_NEAR[word]
	if near then return near end
	local lw = #word
	if lw < 4 or OWN_WORD[word] then return NO_NEAR end
	near = nil
	seen(word)
	for ln = lw - 2, lw + 2 do -- (two letters: the most W.TyposAllowed gives)
		local list = SPELT[ln]
		for i = 1, list and #list or 0 do
			local n = list[i]
			local info = SINGLES[n]
			local limit = info[2]
			if lw - ln <= limit and ln - lw <= limit and not lacks(LETTERS[n] or lettersOf(n), limit) then
				local d = distance(word, info[3], limit)
				if d <= limit then
					near = near or {}
					near[n] = d
				end
			end
		end
	end
	near = near or NO_NEAR
	WORD_NEAR[word] = near
	WORD_NEAR_N = WORD_NEAR_N + 1
	if WORD_NEAR_N >= 4000 then WORD_NEAR, WORD_NEAR_N = {}, 0 end
	return near
end
Mod.NearWord = nearWord
-- (perf audit, 2.7.0) What reading one line keeps in tables made once, not for every line: the line's words, what each is
-- near and the length of each run of words (each line sets them afresh; nothing reads them after it).
local SCAN_WORDS
local NEARS, REACH = {}, { [0] = 0 }
local function scan(names, from, into, skipEntry)
	local words, nears, reach, singles = SCAN_WORDS, NEARS, REACH, SINGLES
	for idx = from, #names do
		local n = names[idx]
		local info = NAME_INFO[n] or infoOf(n)
		local nw, limit, joined = info[1], info[2], info[3]
		if nw == 1 then
			-- (perf audit) the common case, a one-word name: a word is far from it unless its length is within the allowance
			local listed = singles[n] ~= nil
			local ln = #n
			for i = 1, #words do
				local chunk = words[i]
				local lc = #chunk
				if chunk == n then
					into[#into + 1] = { at = i, name = n, entry = skipEntry, dist = 0 }
				elseif limit > 0 and lc >= 4 and lc - ln <= limit and ln - lc <= limit then
					local dist
					if listed then
						local near = nears[i]
						if not near then near = nearWord(chunk) nears[i] = near end
						dist = near[n]
					else
						dist = distance(chunk, n, limit)
						if dist > limit then dist = nil end
					end
					if dist then into[#into + 1] = { at = i, name = n, entry = skipEntry, dist = dist } end
				end
			end
		else
		local listed = singles[n] ~= nil
		local ln = #n
		for i = 1, #words do
			local hit, dist = false, 0
			if i + nw - 1 <= #words then
				-- (perf audit) the run's length is known without writing it: only a run about as long as the name is looked at
				local clen = reach[i + nw - 1] - reach[i - 1] - 1
				if clen == ln or (limit > 0 and clen >= 4 and clen - ln <= limit and ln - clen <= limit) then
					local chunk = table.concat(words, " ", i, i + nw - 1)
					if chunk == n then
						hit = true
					elseif limit > 0 and #chunk >= 4 then
						dist = distance(chunk, n, limit)
						hit = dist <= limit
					end
				end
			end
			if not hit and nw > 1 and limit > 0 and #words[i] >= 4 then
				if listed then
					local near = nears[i]
					if not near then near = nearWord(words[i]) nears[i] = near end
					dist = near[n]
					hit = dist ~= nil
				else
					dist = distance(words[i], joined, limit)
					hit = dist <= limit
				end
			end
			if hit then into[#into + 1] = { at = i, name = n, entry = skipEntry, dist = dist } end
		end
		end
	end
end
-- Every place of the list but skip that the words of SCAN_WORDS name, in the order of the list, then of the entry's names, then of the
-- words: what scan() finds for one entry after the other, without holding each name against each word.
local HITS = {} -- (made once: the hits of one line)
local function hitOrder(a, b)
	if a.o ~= b.o then return a.o < b.o end
	return a.at < b.at
end
local function hit(n, o, at, dist, skip)
	if ENTRY[o] == skip then return n end
	HITS[n + 1] = { at = at, name = NAMES[o], entry = ENTRY[o], dist = dist, o = o }
	return n + 1
end
local function scanList(skip)
	local words, reach, names, n = SCAN_WORDS, REACH, NAMES, 0
	for i = 1, #words do
		local word, first = words[i], n + 1
		local exact = NAME_AT[word]
		while exact do
			n = hit(n, exact, i, 0, skip)
			exact = SAME[exact]
		end
		for nw = 2, math.min(RUN_MAX, #words - i + 1) do
			local lens, clen, chunk = RUNS[nw], reach[i + nw - 1] - reach[i - 1] - 1, nil
			for ln = clen - 2, clen + 2 do
				local list = lens and lens[ln]
				for j = 1, list and #list or 0 do
					local o = list[j]
					local name = names[o]
					local limit = NAME_INFO[name][2]
					if ln == clen or (clen >= 4 and clen - ln <= limit and ln - clen <= limit) then
						if not chunk then
							chunk = table.concat(words, " ", i, i + nw - 1)
							seen(chunk)
						end
						if chunk == name then
							n = hit(n, o, i, 0, skip)
						elseif limit > 0 and clen >= 4 and not lacks(LETTERS[name] or lettersOf(name), limit) then
							local dist = distance(chunk, name, limit)
							if dist <= limit then n = hit(n, o, i, dist, skip) end
						end
					end
				end
			end
		end
		if #word >= 4 then
			local last = n
			for name, dist in pairs(nearWord(word)) do
				if name ~= word then
					local o = NAME_AT[name]
					while o do
						local had = false -- (the run of words that starts here names it already)
						for x = first, last do had = had or HITS[x].o == o end
						if not had then n = hit(n, o, i, dist, skip) end
						o = SAME[o]
					end
				end
			end
		end
	end
	if n > 1 then table.sort(HITS, hitOrder) end
	return HITS
end
local function mentions(words, dest)
	local mine, others = {}, {}
	local destEntry = DR.PlaceEntry(dest)
	-- per word of this line: what it is near
	for i = 1, #words do NEARS[i] = nil end
	-- REACH[i]: the letters of words 1..i written with a space after each (a run of words' length without writing it)
	for i = 1, #words do REACH[i] = REACH[i - 1] + #words[i] + 1 end
	SCAN_WORDS = words
	scan(DR.DestNames(dest), 1, mine)
	local found = scanList(destEntry)
	for f = 1, #found do
		local m = found[f]
		found[f], m.o = nil, nil
		local taken = false
		-- one word names one place: "darkshore" is Darkshore, not Duskwood's "darkshire"
		-- one letter off; the nearest spelling wins, and the first place at a tie
		for j, x in ipairs(others) do
			if x.at == m.at then
				taken = true
				local d, e = m.dist or 0, x.dist or 0
				if d < e or d == 0 and e == 0 and #m.name > #x.name then others[j] = m end -- (3.0.0: "hyjal summit" is not "hyjal")
			end
		end
		if not taken then others[#others + 1] = m end
	end
	-- the driver's own place against the others, word by word: the nearer spelling wins,
	-- the driver's own place at a tie ("summon to darkshore" in Duskwood is Darkshore, "darkshire" is ours)
	local keptOthers = {}
	for _, m in ipairs(others) do
		local best
		for _, x in ipairs(mine) do
			if x.at == m.at and (not best or (x.dist or 0) < best) then best = x.dist or 0 end
		end
		if not best or (m.dist or 0) < best then
			keptOthers[#keptOthers + 1] = m
			if best then
				for i = #mine, 1, -1 do if mine[i].at == m.at then table.remove(mine, i) end end
			end
		end
	end
	-- (3.0.0) the words of W.NICKS: first those that need nothing else, then the ones that count only beside the word summon
	for pass = 1, 2 do
		local alone = #mine == 0 and #keptOthers == 0
		for i = 1, #words do
			local entry, name, how = nickAt(words, i, alone)
			local sure = how == "any" or how == "ask"
			if entry and sure == (pass == 1) then
				local own, taken = entry == destEntry, how == "ask" and entry ~= destEntry
				for _, list in ipairs({ mine, keptOthers }) do
					for j = #list, 1, -1 do
						if list[j].at == i and how ~= "ask" then
							if (list[j].dist or 0) == 0 then taken = true else table.remove(list, j) end
						end
					end
				end
				if not taken then
					local into = own and mine or keptOthers
					into[#into + 1] = { at = i, name = name, entry = entry, dist = 0 }
				end
			end
		end
	end
	return mine, keptOthers
end
-- (memory and speed pass) One chat line is read by several rules in turn (is it a request, where to, one place or
-- two), and each asked for the line's places again: the whole place list held against every word, and where the
-- driver stands asked of the client, three or four times a line. The last answer is kept with what it was worked
-- out from: the line's words, the destination, its "Also called" words and the place list. The same line again gets
-- the same answer as new lists (a caller may add to them); anything else is worked out as before.
local last = {}
local function copy(list)
	local out = {}
	for i = 1, #list do out[i] = list[i] end
	return out
end
local function mentionsKept(words)
	local dest = DR.Dest and DR.Dest() or ""
	local alsoCalled = tostring(DR.char and DR.char().destWords or "")
	singlesNow()
	local key = table.concat(words, " ")
	if last.mine and last.key == key and last.n == #words and last.dest == dest and last.also == alsoCalled
		and last.places == SINGLES_KEY and last.singles == SINGLES then
		return copy(last.mine), copy(last.others)
	end
	local mine, others = mentions(words, dest)
	last.key, last.n, last.dest, last.also, last.places, last.singles = key, #words, dest, alsoCalled, SINGLES_KEY, SINGLES
	last.mine, last.others = mine, others
	return copy(mine), copy(others)
end
function DR.Mentions(words) return DR.CharOnce(mentionsKept, words) end -- (it only reads the settings)

local TOPIC = {
	summon = true, summons = true, summoning = true, summoner = true, summonz = true, summonnig = true,
	sumon = true, sumons = true, summ = true, summs = true, sum = true, sums = true, summy = true,
	warlock = true, warlocks = true, lock = true, locks = true, lfs = true,
	-- (20 Nov hotfix, the author) riders who ask for a "portal" (or misspell it) take a summon just as well
	portal = true, portals = true, poral = true, porals = true, protal = true, portl = true, port = true, ports = true,
	tele = true, teleport = true,
	-- (#337, the maintainer 4 Dec 2026) "tp" is read exactly like "summon": "wtb tp to uc" asks for a summon to Undercity
	tp = true,
}
local WANT = {
	wtb = true, lf = true, lfs = true, lfg = true, looking = true, need = true, needs = true, needing = true,
	any = true, anyone = true, anybody = true, someone = true, somebody = true,
	buying = true, buy = true, paying = true, pay = true, want = true, wanting = true, wanted = true,
	pls = true, plz = true, please = true, lookin = true, iso = true,
}
local WANT_PHRASES = { "can i", "could i", "can u", "can you", "could you", "can someone", "can somebody", "summon me", "sum me", "summ me", "port me", "need a", "need sum", "need summon", "need summons" }
local ADVERT_PHRASES = { "w me", "msg me", "pm me", "pst me", "pst for", "whisper for", "for only" }
local SELL = {
	wts = true, selling = true, sell = true, sells = true, offering = true, offer = true, available = true,
	avail = true, lfm = true, recruiting = true, guild = true, whisper = true, whisp = true, wisp = true,
	cheap = true, cheapest = true, open = true, ready = true,
}
local SOFT_SELL = { whisper = true, whisp = true, wisp = true, ready = true }
-- (20 Nov hotfix) seller words that only count when the line doesn't ask for anything: "portal service
-- 70s to org" is an advert, but "anyone doing a summon service to org?" is still a buyer
local SELLISH = { service = true, services = true, svc = true, business = true, pst = true, dm = true }
-- (real Trade lines, 17 Dec 2026) the same, for the public reader alone: "Free portal UC > OG mp", "TP for UC in OG dispo",
-- "Portals to TB UC OG come to me"; the invite check does not read these as a seller ("mage dispo pour tp org?" asks)
local SELLISH_HERE, ADVERT_HERE = { mp = true, dispo = true }, "come to me"
Mod.ADVERT_PHRASES = ADVERT_PHRASES
Mod.SELL = SELL
Mod.SELLISH = SELLISH
local JOINED = { "^lf(s?u?m+o?n?s?)$", "^wtb(s?u?m+o?n?s?)$" }
local TRAIN_WORDS = { train = true, trainer = true, trainers = true, training = true }
local TRAIN_VERB = { train = true, training = true, learn = true, learning = true }
local TRAIN_PORTAL = { portal = true, portals = true, port = true, ports = true, teleport = true, tele = true }
local SUMMON_WORDS = {
	summon = true, summons = true, summoning = true, summoner = true, summonz = true, summonnig = true,
	sumon = true, sumons = true, summ = true, summs = true, sum = true, sums = true, summy = true,
	taxi = true, lfs = true,
}
local SUMMON_BUYER = { wtb = true, buying = true, paying = true }
-- (real Trade lines, 17 Dec 2026) a group-finder line looks for a role ("LF tank ZF, summon ready"); "lock" there is the
-- class, and "can summon" / "have summ" after anyone but the asker offers a summon to the group ("LF healer, can summon")
local ROLE = { tank = true, tanks = true, healer = true, healers = true, heal = true, heals = true, dps = true }
local PLEASE = { pls = true, plz = true, please = true }
local NOT_LOCK_NEXT = { box = true, boxes = true, pick = true, picks = true, picking = true }
local ASKER = { you = true, u = true, someone = true, somebody = true, anyone = true, anybody = true, who = true, any = true,
	lock = true, locks = true, warlock = true, warlocks = true, mage = true }
-- What a line asks for is what follows its asking word: "need summon org, healer here" asks for a summon whatever role
-- it names later, "LF healer ZF, summon ready" asks for a healer.
local ASKS = {
	lf = true, lfs = true, looking = true, lookin = true, iso = true, need = true, needs = true, needing = true,
	want = true, wanting = true, wtb = true, buy = true, buying = true, pay = true, paying = true,
	any = true, anyone = true, anybody = true, someone = true, somebody = true,
}
local NEEDS = { need = true, needs = true, want = true }
-- "anyone need a summon?", "if you need summ", "no need": not the writer's own need
local NOT_MY_NEED = { anyone = true, anybody = true, who = true, you = true, u = true, no = true, dont = true, ["not"] = true }
local ASK_FILLER = {
	a = true, an = true, the = true, some = true, to = true, ["for"] = true, from = true, get = true, quick = true, fast = true,
	pls = true, plz = true, please = true, ["and"] = true, ["or"] = true, me = true, us = true,
}
local ASK_STOP = { can = true, could = true, have = true, has = true, got = true, i = true, im = true, we = true }
local LOCKS = { lock = true, locks = true, warlock = true, warlocks = true }
local READY = { ready = true, rdy = true }
local SELF_BEFORE = { im = true, am = true, as = true }
local SELF_AFTER = { here = true, waiting = true, lfg = true }
function rideWord(w) return SUMMON_WORDS[w] or TRAIN_PORTAL[w] or w == "tp" or summonish(w) end
local ASK_REACH = 4   -- how many other words (places, dungeons) may stand between the asking word and what it asks for

local function isTrainingAsk(words)
	local train = false
	for _, w in ipairs(words) do
		if TRAIN_WORDS[w] then train = true end
		if SUMMON_WORDS[w] or SUMMON_BUYER[w] or summonish(w) then return false end
	end
	return train
end

local function trainsPortal(words)
	local hit = false
	for i, w in ipairs(words) do
		if SUMMON_WORDS[w] or summonish(w) then return false end
		if i < #words and TRAIN_VERB[w] and (TRAIN_PORTAL[words[i + 1]] or topicish(words[i + 1])) then
			hit = true
		end
	end
	return hit
end

-- What a public chat line asks for: "match" (names my destination, or with several stations an open
-- one a crew Warlock summons from), "elsewhere", "noplace", "unclear" (two places, listed only), or
-- nil (not a buyer). A tagged [Wuber] line is an advert.
-- (2.4 fix round, LRN-06) A game link ("|Hitem:..|h[Name]|h": item, spell, quest, achievement, enchant, trade skill) in a
-- public line means the words are about the linked thing, not a ride request. Careful, the public reader and the
-- auto-reply all ask this one question; a whisper to the driver is not asked.
function DR.HasGameLink(text)
	return type(text) == "string" and text:find("|H%a+[:%d]", 1) ~= nil and text:find("|h", 1, true) ~= nil
end

-- One line's words and the driver's own keywords: the same two tables for every line (nothing keeps them).
local lineWords, mineKw = {}, {}
-- "org > uc" and (real Trade lines, 17 Dec 2026) "OG-UC", "og - uc": an arrow, or a dash between two place
-- names, reads as "to"
local function arrows(text)
	text = text:gsub("([%w']+)%s*%-+%s*([%w']+)", function(a, b)
		-- the second one may be a long name misspelt ("ogr-tunderbluff")
		if DR.PlaceEntry(a) and (DR.PlaceEntry(b) or (#b >= 8 and DR.PlaceIn(DR.Norm(b)))) then return a .. " to " .. b end
	end)
	return (text:gsub(">+", " to "))
end
Mod.Arrows = arrows -- (2.8.2 sweep) Drive.AutoReply's DR.PortalAsk and DR.PortalSeller read a line the same way

local function isRide(w)
	if w == nil or LOCKS[w] then return false end
	return TOPIC[w] or SUMMON_WORDS[w] or mineKw[w] or summonish(w) or topicish(w) or false
end

-- For a line that names a role or says "can summon" / "have summ": does an asking word ask for a ride (asks), and does
-- one ask for a role (seeks)?
local function askedFor(words)
	local asks, seeks = false, false
	for i, w in ipairs(words) do
		local before = words[i - 1]
		local start = ASKS[w] or w:find("^lf%d+m?$") ~= nil
			or ((w == "you" or w == "u") and (before == "can" or before == "could" or before == "will"))
		if start and NEEDS[w] and NOT_MY_NEED[before or ""] then start = false end
		-- "any healer or lock that can summon me"
		if w == "lfs" or (isRide(w) and (words[i + 1] == "me" or words[i + 1] == "us")) then asks = true end
		for _, p in ipairs(JOINED) do
			local rest = w:match(p)
			if rest and rest:find("^s?um") then asks = true end
		end
		local j, skipped, lock = i + 1, 0, false
		while start and words[j] do
			local x, after = words[j], words[j + 1]
			if isRide(x) then
				-- "LF ZF, summon ready" offers one; "summon, ready to pay" asks
				if not READY[after or ""] or words[j + 2] == "to" then asks = true end
				break
			elseif ROLE[x] then
				local own = j > i + 1 and (SELF_BEFORE[words[j - 1]] or SELF_AFTER[after or ""])
				if own then break end
				seeks = true
				if after ~= "and" then break end
			elseif LOCKS[x] then
				lock = true
			elseif ASKS[x] or (ASK_STOP[x] and not ((x == "can" or x == "could") and ASKER[words[j - 1]])) then
				break
			elseif lock and DR.PlaceEntry(x) then
				break   -- "need lock org, healer here": a Warlock for a place
			elseif not ASK_FILLER[x] and not x:find("^%d+$") then
				skipped = skipped + 1
				if skipped > ASK_REACH then break end
			end
			j = j + 1
		end
	end
	return asks, seeks
end

-- a "?" asks for a ride only when the ride stands before it: "summon to org? w me", not "long way to X? summons for tips"
local function asksRideBefore(text)
	local head = text:match("^(.*)%?")
	for w in DR.Norm(head or ""):gmatch("%S+") do
		if TOPIC[w] or isRide(w) then return true end
	end
	return false
end

function DR.PublicWant(text)
	if type(text) ~= "string" or #text > 160 then return nil end
	if DR.HasGameLink(text) then return nil end
	if text:lower():find("[wuber]", 1, true) then return nil end
	local norm = DR.Norm(arrows(text))   -- "org > uc" reads as "org to uc"
	local topic, want, sellish, asked = false, false, false, text:find("?", 1, true) ~= nil
	local role, hasTo, offers, polite, ready = false, false, false, false, false
	for kw in pairs(mineKw) do mineKw[kw] = nil end
	local o = DR.opts and DR.opts() or {}
	for _, kw in ipairs(type(o.keywords) == "table" and o.keywords or {}) do
		kw = tostring(kw):lower()
		if #kw >= 3 and kw ~= "inv" and kw ~= "invite" and kw ~= "invites"
			and not kw:find("^%d+$") and not DR.PlaceEntry(kw) then
			mineKw[kw] = true
		end
	end
	-- (AU24-03) "whisper"/"ready" are seller words only when the line does not ask to buy
	local buyer, words, count = false, lineWords, 0
	for w in norm:gmatch("%S+") do
		count = count + 1
		words[count] = w
		if w == "wtb" or w == "lf" or w == "lfs" or w == "lfg" then buyer = true end
		if ROLE[w] then role = true end
		-- "LF 2 dps" is a count, not "to"
		if TO[w] and not (w == "2" and (words[count - 1] == "lf" or words[count - 1] == "need")) then hasTo = true end
		if PLEASE[w] then polite = true end
		for _, p in ipairs(JOINED) do
			local rest = w:match(p)
			if rest and rest ~= "" and rest:find("^s?um") then buyer = true end
		end
	end
	for i = #words, count + 1, -1 do words[i] = nil end -- a longer line before this one
	if isTrainingAsk(words) or trainsPortal(words) then return nil end
	local asks, seeks = false, false
	if role then asks, seeks = askedFor(words) end
	for i, w in ipairs(words) do
		if SELL[w] and not (buyer and SOFT_SELL[w]) then return nil end
		local isPort = (w == "port" or w == "ports")
		local nxt = words[i + 1]
		local nxt2 = nxt and words[i + 2] and (nxt .. " " .. words[i + 2]) or nil
		local portOK = not isPort or nxt == "to" or nxt == "2" or nxt == "me"
			or words[i - 1] == "mage"
			or (buyer and nxt == "from")
			or (nxt == "sum" or nxt == "summ" or nxt == "summon" or nxt == "summons")
			or (nxt ~= nil and (DR.PlaceEntry(nxt) ~= nil or (nxt2 ~= nil and DR.PlaceEntry(nxt2) ~= nil)))
			-- (real Trade lines) "wtb uc port", "org port pls", "wtb loch modan port", "port us to", "port for UC"
			or nxt == "us"
			or (i > 1 and DR.PlaceEntry(words[i - 1]) ~= nil)
			or (i > 2 and DR.PlaceEntry(words[i - 2] .. " " .. words[i - 1]) ~= nil)
			or (nxt == "for" and words[i + 2] ~= nil and DR.PlaceEntry(words[i + 2]) ~= nil)
		-- "lock" is the class in a group-finder line, and no summon in "lock boxes" / "lock pick"
		local notLock = (w == "lock" or w == "locks") and (seeks or (NOT_LOCK_NEXT[nxt or ""] and words[i + 2] ~= "me" and words[i + 2] ~= "us"))
		if (not isPort and TOPIC[w] and not notLock) or (isPort and portOK) or summonish(w) or topicish(w) or mineKw[w] then topic = true end
		if (w == "can" or w == "have") and i > 1 and not ASKER[words[i - 1]] and nxt ~= nil
			and (SUMMON_WORDS[nxt] or summonish(nxt)) and words[i + 2] ~= "me" and words[i + 2] ~= "us" then
			offers = true
		end
		if READY[nxt or ""] and isRide(w) then ready = true end
		if WANT[w] then want = true end
		if SELLISH[w] or SELLISH_HERE[w] then sellish = true end
		for _, p in ipairs(JOINED) do
			local rest = w:match(p)
			if rest and rest ~= "" and rest:find("^s?um") then topic, want = true, true end
		end
	end
	if not topic then return nil end
	-- a "please" keeps a doubtful line ("LF1M tank Org, have summon pls"): the driver sees it, Careful never invites on it
	if not polite then
		if offers and not role then asks = askedFor(words) end
		-- "org can summon?" asks, "LF healer, can summon?" does not
		if offers and not seeks and text:find("%?%s*$") then offers = false end
		if not asks and (offers or (seeks and (ready or not hasTo))) then return nil end
	end
	for _, p in ipairs(WANT_PHRASES) do
		if has(norm, p) then want = true end
	end
	if not want and not (asked and asksRideBefore(text)) then
		for _, p in ipairs(ADVERT_PHRASES) do
			if has(norm, p) then return nil end
		end
		if has(norm, ADVERT_HERE) then return nil end
	end
	want = want or asked
	if not want then
		if sellish then return nil end
		-- a price with no ask is an advert: "70s", "1g", "50 silver", "2 gold"
		if norm:find(" %d+ ?[gs] ") or norm:find(" %d+ ?silvers? ") or norm:find(" %d+ ?golds? ") then return nil end
	end
	local function notPlace(w)
		return TOPIC[w] or WANT[w] or SELLISH[w] or mineKw[w] or summonish(w) or topicish(w)
	end
	local mine, others = DR.Mentions(words)
	-- (AUD-47) with several open stations, a place one of them stands at is ours too
	if #others > 0 and DR.MultiStation and DR.MultiStation() then
		local kept = {}
		for _, m in ipairs(others) do
			local e, served = m.entry, false
			for _, st in ipairs(DR.Stations()) do
				if st.open and #st.summoners > 0 and e and (DR.PlaceEntry(st.place) == e
					or W.GoesTo(st.place, (e.place and e.place.name) or e[1])) then served = true end
			end
			if served then mine[#mine + 1] = m else kept[#kept + 1] = m end
		end
		others = kept
	end
	local fromAt = markFromAt(words, mine, others)
	if #mine > 0 and #others > 0 then
		local function marked(list, set, byAt)
			for _, m in ipairs(list) do
				if byAt and byAt[m.at] then return true end
				local before = wordBefore(words, m.at)
				if before and set[before] then return true end
			end
			return false
		end
		local mineTo, othersTo = marked(mine, TO), marked(others, TO)
		local mineFrom, othersFrom = marked(mine, FROM, fromAt), marked(others, FROM, fromAt)
		if mineTo and not othersTo then return "match" end
		if othersTo and not mineTo then return "elsewhere" end
		if mineFrom and othersFrom then return "elsewhere" end
		if mineFrom and not othersFrom then return "elsewhere" end
		if othersFrom and not mineFrom then return "match" end
		return "unclear"
	end
	if #mine > 0 then
		-- only "to my place" counts: a line naming only my place after "from"/"in"/"at" is where they are
		local function marked(set, byAt)
			for _, m in ipairs(mine) do
				if byAt and byAt[m.at] then return true end
				local before = wordBefore(words, m.at)
				if before and set[before] then return true end
			end
			return false
		end
		if marked(TO) then return "match" end
		if marked(FROM, fromAt) then return "elsewhere" end
		-- "org to xanadu": a place nobody knows after "to" is where they go
		if unknownTo(words, covered({ mine, others }), DR.DestNames(), notPlace) then return "elsewhere" end
		return "match"
	end
	if not want then return nil end
	if #others > 0 then return "elsewhere" end
	-- "Any summons to loch modan?" with no list knowing it: somewhere else, never a buyer
	if unknownTo(words, covered({ mine, others }), DR.DestNames(), notPlace) then return "elsewhere" end
	return "noplace"
end

-- (2.9.25) The place meant by one of the driver's own words. The typed place may be a name of the driver's own ("OG FP") that no
-- list knows, with the real place under "Also called": DR.ServedPlaces answers with the real one, so a request that names it
-- must too, or every ride booked through Wuber is refused as "elsewhere". Order: the word itself, then the "Also called" words.
local function realPlace(name)
	local e = DR.PlaceEntry(name)
	return e and ((e.place and e.place.name) or e[1]) or nil
end
local function ownPlace(m, dest)
	if realPlace(dest) or W.ExactPlace(dest) then return dest end
	-- (a zone no list knows by this name, as many are in other languages, with the driver standing in it: served as it is)
	for _, p in ipairs(DR.ServedPlaces and DR.ServedPlaces() or {}) do
		if DR.SamePlace(dest, p) then return dest end
	end
	local real = realPlace(m.name)
	if real then return real end
	for w in tostring(DR.char and DR.char().destWords or ""):gmatch("[^,]+") do
		real = realPlace(w)
		if real then return real end
	end
	return dest
end

-- The places a request (a whisper, a Wuber app line) asks to go to: { {name, to} },
-- to = written after "to". A place after "in"/"at"/"from" is where the rider stands, never where
-- they go ("summon pls, I'm in Ironforge"), so it is left out. Empty: no place named.
local function askedPlaces(text)
	if type(text) ~= "string" or text == "" or #text > 200 then return {} end
	local norm = DR.Norm(arrows(text))
	local words = {}
	for w in norm:gmatch("%S+") do words[#words + 1] = w end
	if trainsPortal(words) then return {} end
	local mine, others = DR.Mentions(words)
	local fromAt = markFromAt(words, mine, others)
	local out, dest = {}, DR.Dest and DR.Dest() or ""
	local function add(m, name)
		local before = wordBefore(words, m.at)
		if fromAt[m.at] or (before and FROM[before]) then return end
		if type(name) == "string" and name ~= "" then out[#out + 1] = { name = name, to = before ~= nil and TO[before] == true } end
	end
	for _, m in ipairs(mine) do add(m, ownPlace(m, dest)) end
	for _, m in ipairs(others) do
		local e, ours = m.entry, false
		for _, x in ipairs(mine) do ours = ours or x.at == m.at end -- (3.0.0: "dm" said to a driver at the Deadmines is the Deadmines)
		if not ours then add(m, e and ((e.place and e.place.name) or e[1]) or m.name) end
	end
	-- a place nobody knows after "to" ("summon to astranaar"): asked for, as written
	local hasTo = false
	for _, p in ipairs(out) do if p.to then hasTo = true end end
	if not hasTo then
		local w = unknownTo(words, covered({ mine, others }), DR.DestNames(),
			function(x) return TOPIC[x] or WANT[x] or summonish(x) or topicish(x) end)
		if w then out[#out + 1] = { name = (w:gsub("^%l", string.upper)), to = true } end
	end
	return out
end
function DR.AskedPlaces(text) return DR.CharOnce(askedPlaces, text) end -- (it only reads the settings)

---------------------------------------------------------------------------
-- Stations: several crew Warlocks summoning from different places, one service
---------------------------------------------------------------------------
-- A station = a place where at least one of the crew's summoners stands. Riders are routed
-- to the station their destination names; each summoner's button plans its own station.
-- One station (or none) = 2.0 exactly.

local function placeOfMap(map)
	local CM = rawget(_G, "C_Map")
	if not map or type(CM) ~= "table" or type(CM.GetMapInfo) ~= "function" then return nil end
	local zone = W.PlaceOfMap(map) -- (3.0.0) by its number: the map's name is in this client's language
	if zone then return zone end
	local ok, info = pcall(CM.GetMapInfo, map)
	info = ok and W.Plain(info)
	local name = type(info) == "table" and W.Str(info.name) or nil
	if not name then return nil end
	local p = W.FindPlace and W.FindPlace(name)
	return (p and p.name) or W.CleanDest(name)
end

local function mapOf(unit)
	local CM = rawget(_G, "C_Map")
	if not unit or type(CM) ~= "table" or type(CM.GetBestMapForUnit) ~= "function" then return nil end
	local ok, m = pcall(CM.GetBestMapForUnit, unit)
	return ok and W.Num(m) or nil
end
DR.MapOf = mapOf

-- (r54 FAB-11) Whether a map is a continent, the world or the cosmos (C_Map mapType 2, 1, 0): nobody stands at
-- such a map's name. A secret or unknown type: no.
local function onWideMap(map)
	local CM = rawget(_G, "C_Map")
	if not map or type(CM) ~= "table" or type(CM.GetMapInfo) ~= "function" then return false end
	local ok, info = pcall(CM.GetMapInfo, map)
	info = ok and W.Plain(info)
	local t = type(info) == "table" and W.Num(info.mapType) or nil
	return t ~= nil and t <= 2
end

-- (AUD-45) The town a unit stands at on map `map` (W.PlaceAt on its map position), or nil:
-- out of range, in an instance or no town near. Never a zone. (r32 AUD-50) false, not nil, when
-- the position is known and no town is near (out in the zone).
local function townOf(unit, map)
	local CM = rawget(_G, "C_Map")
	if not (unit and map) or type(CM) ~= "table" or type(CM.GetPlayerMapPosition) ~= "function" then return nil end
	local ok, pos = pcall(CM.GetPlayerMapPosition, map, unit)
	if not ok or pos == nil or W.Plain(pos) == nil then return nil end
	local okXY, x, y = pcall(function() return pos:GetXY() end)
	if not okXY then return nil end
	x, y = W.Num(x), W.Num(y)
	-- (2.9.9) at a new entrance, as my own window reads it; on the Undercity's map only when I am up in the ruins myself
	local door = W.DoorAt and W.DoorAt(map, x, y)
	if door and (door.under ~= map or (W.DestHere()) == door.name) then return door.name end
	local p = W.PlaceAt and x and y and W.PlaceAt(map, x, y, true) -- (true: the places with a map pin, as before 2.7.6)
	if p then return W.Str(p.name) or nil end
	if x and y and W.PlaceAt then return false end
	return nil
end

-- (2.9.9) A new entrance has an edge: two of a crew a few steps apart may read Ragefire Chasm and Orgrimmar there. A mate I
-- can see stands where I stand, so they stay one station. (3.0.0) So does one whose older Wuber has another name for the spot.
local function besideMe(place, unit)
	if not (place and unit and W.DestHere) then return nil end
	local mine = W.DestHere()
	if mine == place then return nil end
	local a, b = W.ExactPlace(mine), W.ExactPlace(place)
	return ((a and a.r) or (b and b.r) or W.SamePlace(place, W.PlaceBefore())) and DR.Here(unit) and mine or nil
end

-- (3.0.0) The place the driver chose, when `place` is only the zone it lies in: the game says "Feralas" at Dire Maul's gates, and
-- two of a crew there may read one name each. The chosen one is told to riders, and all of them are one station.
local function chosenIn(place, d)
	d = place and (d or W.Str(DR.char().dest))
	if not d or d == "" or DR.Mode() == "raid" then return place end
	local p = W.PlaceNamed(d)
	if p and p.kind ~= "zone" and p.zone and p.name ~= place and W.SamePlace(place, p.zone) then return p.name end
	return place
end

-- Where a crew member (key) or a unit stands: place name, map id. Me: the place for my
-- subzone, else my zone (W.DestHere); others: their HI, else the town at their map position,
-- else their map's name.
-- chosen: the place to count as the driver's chosen one (nil: the saved one; "": none, what the game reads).
function DR.PlaceOf(who, chosen)
	if who == nil then return nil end
	if who == "player" or who == W.myKey then
		local ok, name, place = pcall(W.DestHere)
		name = ok and W.Str(name) or nil
		if name == "Unknown" then name = nil end
		local map = mapOf("player")
		-- (r54 FAB-11) the first moments after a login (or a loading screen) the game puts the player on the
		-- continent's or the world's map with no zone text yet: "Kalimdor" is no place we stand at, not known yet
		if name and not (ok and place) and onWideMap(map) then name = nil end
		return chosenIn(name, chosen), map
	end
	local unit, key = nil, who
	if DR.units[who] then
		unit = DR.units[who]
	elseif type(who) == "string" and (who:find("^party%d+$") or who:find("^raid%d+$")) and rawget(_G, "UnitExists") then -- (a name may be one word)
		unit = who
		key = W.Key(W.UnitName(who))
	end
	local app = key and (DR.peers[key] or DR.apps[key])
	local map = app and app.map
	local place = app and app.place
	if not place then
		map = mapOf(unit)
		if not map then return nil end
		place = townOf(unit, map) or placeOfMap(map)
	end
	place = besideMe(place, unit) or place
	if key and DR.IsCrewKey(key) then place = chosenIn(place, chosen) end -- (a rider elsewhere in that zone is only in the zone)
	return place, map
end

local function stationOff(place)
	local ch = DR.char()
	local list = (ch.captain == "") and ch.stations or (DR.crewStations or {})
	for p, on in pairs(list) do
		if on == false and W.SamePlace(p, place) then return true end
	end
	return false
end

local cache = { at = nil, out = nil }
W.Listen("DRIVE_STATIONS", function() cache.at, cache.solo, cache.out = nil, nil, nil end)

-- Every station: { place, map, summoners = {keys}, helpers = {keys}, open, ready }. The
-- runner's own station first, then in the summoners' order. (Worked out once per moment.)
function DR.Stations()
	local now = GetTime()
	if cache.at == now and cache.out then return cache.out end
	if next(DR.units) == nil then
		local place, map = DR.PlaceOf(W.myKey)
		local cant = DR.CantSummon(W.myKey) == true
		local off = place and (stationOff(place) == true) or false
		local ch = DR.char()
		local sumN = #DR.Summoners()
		if cache.solo and cache.out and cache.place == place and cache.map == map
			and cache.cant == cant and cache.off == off and cache.sumN == sumN then
			cache.at = now
			return cache.out
		end
		local out = DR.WorkStations()
		cache.at, cache.out, cache.solo = now, out, true
		cache.place, cache.map, cache.cant, cache.off, cache.sumN = place, map, cant, off, sumN
		return out
	end
	local out = DR.WorkStations()
	cache.at, cache.out, cache.solo = now, out, false
	return out
end

local HEARD_TTL = 45 -- same 45 s silent rule as DR.CanCast (Drive/Service.lua)
local OFFLINE_GRACE = 25 -- loading-screen grace so a brief blip does not close a station
local summonerSeen = {} -- [key] = { place = ..., map = ..., downAt = ..., placeLost = ... } (reused per key, no per-tick alloc)

local function pruneLiveness()
	for k in pairs(summonerSeen) do
		if k == W.myKey or not DR.units[k] then summonerSeen[k] = nil end
	end
end

local function summonerActive(k, now, rec)
	if k == W.myKey then return true end
	local unit = DR.units[k]
	if not unit then
		summonerSeen[k] = nil
		return false
	end
	local online = not DR.Online or DR.Online(unit) ~= false
	local dead = DR.Dead and DR.Dead(unit) == true or false
	local m = DR.CrewEntry and DR.CrewEntry(k) or nil
	local noApp = m and m.app == false
	local peer = DR.peers and DR.peers[k] or nil
	local silent = not noApp and peer ~= nil and (now - (peer.at or 0)) > HEARD_TTL
	local neverHeard = not noApp and peer == nil
	local placeLost = rec and rec.placeLost
	if placeLost and placeLost > now then
		rec.placeLost = now
		placeLost = now
	end
	local placeOk = not placeLost or (now - placeLost) <= OFFLINE_GRACE
	if online and not dead and not silent and not neverHeard and placeOk then
		if rec then rec.downAt = nil end
		return true
	end
	if silent or not placeOk then
		if rec and (not rec.downAt or rec.downAt > now) then rec.downAt = now end
		return false
	end
	local since = rec and rec.downAt
	if not since or since > now then
		if rec then rec.downAt = now end
		return true
	end
	return (now - since) <= OFFLINE_GRACE
end

local function stationAt(out, byPlace, place, map)
	local n = W.NormPlace(place)
	local st = byPlace[n]
	if not st then
		local off = stationOff(place)
		st = { place = place, map = map, summoners = {}, helpers = {}, open = not off, off = off or nil }
		byPlace[n] = st
		out[#out + 1] = st
	end
	st.map = st.map or map
	return st
end

function DR.WorkStations()
	local now = GetTime()
	pruneLiveness()
	local out, byPlace = {}, {}
	local keys = {}
	local chosen = DR.Summoners and DR.Summoners() or nil
	if chosen and #chosen > 0 then
		for i = 1, #chosen do keys[i] = chosen[i] end
	else
		local lst
		if next(DR.units) ~= nil then
			lst = {}
			for k in pairs(DR.units) do
				local m = DR.CrewEntry(k)
				local peer = DR.peers[k]
				if ((m and m.role == "lock" and (m.app == false or peer)) or (peer and peer.role == "L" and DR.TrustKey(k)))
					and not DR.CantSummon(k) then
					lst[#lst + 1] = k
				end
			end
			if #lst > 1 then table.sort(lst) end
		end
		-- (I cannot summon and another Warlock can: I am a helper at their station)
		if DR.IsWarlock() and (not lst or #lst == 0 or not DR.CantSummon(W.myKey)) then keys[1] = W.myKey end
		if lst then
			for i = 1, #lst do keys[#keys + 1] = lst[i] end
		end
	end
	local isSummoner, activeKeys = {}, {}
	for i = 1, #keys do
		local k = keys[i]
		if k == W.myKey or DR.units[k] then
			local place, map = DR.PlaceOf(k)
			local rec
			if k ~= W.myKey then
				rec = summonerSeen[k]
				if not rec then
					rec = {}
					summonerSeen[k] = rec
				end
				if place then
					rec.place, rec.map, rec.placeLost = place, map, nil
				elseif rec.place then
					if not rec.placeLost or rec.placeLost > now then rec.placeLost = now end
					place, map = rec.place, rec.map
				end
			end
			if place then
				local st = stationAt(out, byPlace, place, map)
				st.summoners[#st.summoners + 1] = k
				isSummoner[k] = true
				if summonerActive(k, now, rec) then activeKeys[k] = true end
			end
		end
	end
	if #out == 0 then return out end -- no station: nobody to count as a helper
	-- the helpers (any crew member, the runner too) where they stand
	local others = { W.myKey }
	for _, m in ipairs(DR.char().crew) do others[#others + 1] = W.Key(m.name) end
	local cap = DR.char().captain
	if cap ~= "" then others[#others + 1] = W.Key(cap) end
	local runner = #out > 1 and DR.CaptainKey() or nil -- with one station there is nothing to put first
	local runnerPlace
	for _, k in ipairs(others) do
		local place
		if k and not isSummoner[k] and (k == W.myKey or DR.units[k]) then
			place = DR.PlaceOf(k)
			local st = place and byPlace[W.NormPlace(place)]
			if st then
				local dup = false
				for _, h in ipairs(st.helpers) do if h == k then dup = true end end
				if not dup then st.helpers[#st.helpers + 1] = k end
			end
		end
		if k and k == runner then runnerPlace = place or DR.PlaceOf(k) end
	end
	for _, st in ipairs(out) do
		local activeN = 0
		for _, k in ipairs(st.summoners) do
			if activeKeys[k] then activeN = activeN + 1 end
		end
		if activeN >= 1 then
			st.ready = activeN + #st.helpers >= 3
		else
			st.open = false
			st.away = true
			st.ready = false
		end
	end
	if runnerPlace then
		for i, st in ipairs(out) do
			if W.SamePlace(st.place, runnerPlace) and i > 1 then
				table.remove(out, i)
				table.insert(out, 1, st)
				break
			end
		end
	end
	return out
end

local function openStations()
	local out = {}
	for _, st in ipairs(DR.Stations()) do
		if st.open then out[#out + 1] = st end
	end
	return out
end

-- Two or more open stations: riders are routed (else 2.0 exactly).
function DR.MultiStation()
	if DR.Mode and DR.Mode() == "raid" then return false end
	local open = 0
	for _, st in ipairs(DR.Stations()) do
		if st.open then
			open = open + 1
			if open >= 2 then return true end
		end
	end
	return false
end

-- "Undercity, Orgrimmar": where we summon to (open stations).
function DR.StationList()
	local names = {}
	for _, st in ipairs(DR.Stations()) do
		if st.open then names[#names + 1] = st.place end
	end
	return table.concat(names, ", ")
end

-- The runner switches a station off (or on again). Synced in CFG.
function DR.SetStation(place, on)
	place = W.Clean(place or "", 32)
	if place == "" or DR.char().captain ~= "" then return false end
	local list = DR.char().stations
	for p in pairs(list) do
		if W.SamePlace(p, place) then list[p] = nil end
	end
	if not on then list[place] = false end
	cache.at = nil
	if DR.SendConfig then DR.SendConfig() end
	W.Fire("DRIVE_STATIONS")
	DR.Changed()
	return true
end

-- The station (place name) a rider was routed to, or nil.
function DR.StationOf(name)
	local c = name and DR.Find and DR.Find(name)
	return c and c.station or nil
end

-- The station where this window stands: place, station; nil when I am at none.
function DR.MyStation()
	local place = DR.PlaceOf("player")
	if not place then return nil end
	for _, st in ipairs(DR.Stations()) do
		if W.SamePlace(st.place, place) then return st.place, st end
	end
	return nil
end

-- Whether this window's button plans this rider: always with one station; with several,
-- only riders of the station I stand at (a window at no station plans everyone).
function DR.ForMyStation(c)
	if not c or not c.station or not DR.MultiStation() then return true end
	local mine = DR.MyStation()
	if not mine then return true end
	return W.SamePlace(mine, c.station)
end

-- The place a line names (a whisper, a Wuber request), as Wuber writes it, or nil.
-- (r28 AUD-46) A known place after "to" wins, and a place after "from"/"in"/"at" is where the
-- rider stands, so "from Ironforge to UC" is Undercity; otherwise the longest name the line holds.
local function placeName(entry)
	return entry and ((entry.place and entry.place.name) or entry[1]) or nil
end
local function whisperIf(text)
	return W.Mod("Drive.Careful").IsWhisperIf(text)
end
function DR.DestIn(text)
	if type(text) ~= "string" or text == "" then return nil end
	local longest = placeName(DR.PlaceIn(DR.Norm(text)))
	if not longest then return whisperIf(text) and "Ironforge" or nil end
	local known, longestAsked = {}, false
	for _, p in ipairs(DR.AskedPlaces(text)) do
		local name = placeName(DR.PlaceIn(DR.Norm(p.name)))
		if name then
			if p.to then return name end
			known[#known + 1] = name
			if name == longest then longestAsked = true end
		end
	end
	if not longestAsked and known[1] then return known[1] end
	return longest
end

-- (3.0.0) The same with several places open, where the words choose the Warlock: "summon pls, im in org" says where they stand, not
-- where they go (nil: they are asked).
local STANDS = { " im ", " i am ", " we are " }
function DR.WishIn(text)
	local dest = DR.DestIn(text)
	if not dest or #DR.AskedPlaces(text) > 0 then return dest end
	local norm = DR.Norm(text)
	if norm:find(" to ", 1, true) then return dest end
	for _, p in ipairs(STANDS) do
		local _, e = norm:find(p, 1, true)
		if e and (norm:find(" in ", e, true) or norm:find(" at ", e, true)) then return nil end
	end
	return dest
end

-- Routes a rider: "ok" (c.station set, or one station), "ask" (no place named:
-- the station they have if it is still open, else the runner's, and "Where to?" once: c.askWhere), "elsewhere" (a place no open
-- station summons to: not queued, c.elsewhere).
function DR.Route(c, text)
	if not c then return "ok" end
	local dest = (DR.MultiStation() and DR.WishIn or DR.DestIn)(text)
	if dest then c.dest = dest end
	if DR.relayStation then
		c.station, c.askWhere = DR.relayStation, nil
		return "ok"
	end
	local list = openStations()
	if #list < 2 then
		c.station = list[1] and list[1].place or nil
		return "ok"
	end
	if c.dest then
		for _, st in ipairs(list) do
			if W.SamePlace(st.place, c.dest) then
				c.station, c.askWhere, c.elsewhere = st.place, nil, nil
				return "ok"
			end
		end
		for _, st in ipairs(list) do -- (2.9.9: "org" for the station at Ragefire Chasm's door, when none is in the city itself)
			if W.GoesTo(st.place, c.dest) then
				c.station, c.askWhere, c.elsewhere = st.place, nil, nil
				return "ok"
			end
		end
		return "elsewhere"
	end
	-- (r32 AUD-51) a station kept from an earlier ride that is closed now (or gone) is replaced
	local keep = false
	for _, st in ipairs(list) do
		if c.station and W.SamePlace(st.place, c.station) then keep = true end
	end
	if not keep then c.station = list[1].place end
	if not c.whereTold then c.askWhere = true end
	return "ask"
end

-- (3.0.0) The one station while I stand somewhere else and see none of its Warlocks (a captain in Orgrimmar, the crew in
-- Ratchet): its place, its map (nil: not known), the station (nil: its Warlock has left the group, so the place this rider
-- was to go to). nil: beside the crew, several stations, a raid, or my own place not known; all of that is as it was.
function DR.AwayStation(c)
	if (DR.Mode and DR.Mode() == "raid") or DR.MultiStation() then return nil end
	if not c and next(DR.units) == nil then return nil end -- (in no group: the one Warlock is me; every chat line a driver hears asks)
	local mine = DR.PlaceOf("player")
	if not mine then return nil end
	-- (whoever summons them, ticked or not, is me or stands with me: they land beside me)
	local by, want, one = c and c.caster, c and c.station or nil, nil
	if by and (by == W.myKey or DR.Visible(DR.units[by])) then return nil end
	for _, st in ipairs(DR.Stations()) do
		if not (st.off and #openStations() > 0) then -- (a place I closed, while another is open: nobody is summoned here)
			if W.SamePlace(st.place, mine) then return nil end
			for _, k in ipairs(st.summoners) do
				if DR.Visible(DR.units[k]) then return nil end
			end
		end
		if st.open or not one and want and W.SamePlace(st.place, want) then one = st end
	end
	if one then return one.place, one.map, one end
	if want and not W.SamePlace(want, mine) then return want end
	return nil
end

-- (3.0.0) A station out in a zone is called by the zone's name, and a rider somewhere in that zone is not at it yet. True while unit is
-- known to be more than W.TOWN_YARDS from every one of these Warlocks (keys); not known: false. With the summon up they may also have
-- landed where a Warlock stood who has gone on since: then they are far from where they waited (c.farX, c.farY).
local function spotOf(unit, map)
	local CM = rawget(_G, "C_Map")
	if not unit or type(CM) ~= "table" or type(CM.GetPlayerMapPosition) ~= "function" then return nil end
	local ok, pos = pcall(CM.GetPlayerMapPosition, map, unit)
	if not ok or pos == nil or W.Plain(pos) == nil then return nil end
	local okXY, x, y = pcall(function() return pos:GetXY() end)
	if okXY then return W.Num(x), W.Num(y) end
end
local function stillFar(c, locks, unit, map)
	local x, y = spotOf(unit, map)
	if not (c and x and y) or not locks[1] then return false end
	for _, k in ipairs(locks) do
		local yards = W.YardsApart(map, x, y, spotOf(k == W.myKey and "player" or DR.units[k], map))
		if not yards or yards <= W.TOWN_YARDS then return false end
	end
	if c.state == "summoning" or c.state == "waiting" then
		return (W.YardsApart(map, x, y, c.farX, c.farY) or 0) <= W.TOWN_YARDS
	end
	c.farX, c.farY = x, y
	return true
end
-- the Warlocks who stand at a place now
local function locksAt(place)
	local out = {}
	for _, k in ipairs(DR.Summoners() or {}) do
		if W.SamePlace(DR.PlaceOf(k) or "", place) then out[#out + 1] = k end
	end
	return out
end

-- (3.0.0) Whether this rider is where the crew summons them to: beside me (DR.Here), or at the station I am away from. Its
-- Warlock may go on while the summon is still up: landed where the ride was booked to counts as well, and the town the rider was
-- in when the cast began (c.castFrom) is no landing, should the Warlock go there.
local function standsAt(c, unit, place, map)
	local m = mapOf(unit)
	if not m or map and m ~= map then return false end
	local zone = placeOfMap(m)
	if zone and W.SamePlace(zone, place) then return not stillFar(c, locksAt(place), unit, m) end
	local town = townOf(unit, m)
	if town == nil then return map ~= nil end
	return town ~= false and W.SamePlace(town, place)
end
function DR.HereFor(c, unit)
	local place, map = DR.AwayStation(c)
	if not place then return DR.Here(unit) end
	if standsAt(c, unit, place, map) then
		return not (c and c.castFrom and (c.state == "summoning" or c.state == "waiting") and W.SamePlace(c.castFrom, place))
	end
	local booked = c and c.station
	if not booked or W.SamePlace(booked, place) then return false end
	if W.SamePlace(booked, DR.PlaceOf("player")) then return DR.Here(unit) end
	return standsAt(c, unit, booked)
end

-- (2.9.26) A rider still waiting (never summoned) for another Warlock's station, open or quiet just now (their window silent, a
-- loading screen): beside me is not there. (3.0.0: a station I am away from is DR.HereFor's to say, a Warlock without Wuber may have
-- summoned them there unseen.)
local function waitsElsewhere(c)
	if not (c and c.station) or c.state ~= "joined" or (c.tries or 0) > 0 or (DR.Mode and DR.Mode() == "raid") then return false end
	local mine = DR.MyStation()
	if not mine or W.SamePlace(mine, c.station) then return false end
	for _, st in ipairs(DR.Stations()) do
		if W.SamePlace(st.place, c.station) then return DR.AwayStation(c) == nil end
	end
	return false
end

-- (3.0.0) The other Warlock's station a rider was summoned to, while only mine counts as open (theirs is quiet, or gone; raid summons
-- run by now): beside me is not there. Returns its place and map.
local function sentElsewhere(c)
	if not (c and c.station and c.caster) or (c.tries or 0) == 0 or c.caster == W.myKey or DR.Visible(DR.units[c.caster]) then return nil end
	local mine = DR.MyStation()
	if mine and W.SamePlace(mine, c.station) or DR.AwayStation(c) then return nil end
	for _, st in ipairs(DR.Stations()) do
		if W.SamePlace(st.place, c.station) then return c.station, st.map end
	end
	return c.station
end

-- Arrived: with one station, or at the station I stand at, here (DR.HereFor). (r32 AUD-50) At another
-- window's station: on its map and, for a town station, at that
-- town by their map position (only the map when the position is unknown).
function DR.ArrivedAt(c, unit)
	local sim = DR.SimHooks -- the test addon's shard-free test mode: see DR.Here
	if sim and sim.here and unit then
		local ok, v = pcall(sim.here, unit, c)
		if ok and v == true then return true end
	end
	if c and c.station and DR.MultiStation() then
		local mine = DR.MyStation()
		if mine and W.SamePlace(mine, c.station) then return DR.Here(unit) end
		for _, st in ipairs(DR.Stations()) do
			if W.SamePlace(st.place, c.station) and st.map then
				local m = mapOf(unit)
				if m then
					if m ~= st.map then return false end
					local zone = placeOfMap(st.map)
					if zone and W.SamePlace(zone, st.place) then return not stillFar(c, st.summoners, unit, m) end
					local town = townOf(unit, m)
					if town == nil then return true end
					return town ~= false and W.SamePlace(town, st.place)
				end
			end
		end
	end
	if waitsElsewhere(c) then return false end
	local place, map = sentElsewhere(c)
	if place then return standsAt(c, unit, place, map) end
	return DR.HereFor(c, unit)
end
