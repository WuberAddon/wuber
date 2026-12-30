-- Module: Core.Words
-- Purpose: the one editable data file of blocked words: what a driver's service name or sentence may not
--   contain, and the place nicknames a sentence may use although a service name may not. Below the lists: the one rule that
--   takes players' names out of a text before the player copies it out of the game (W.NameScrubber).
-- API: W.Words (BLOCKED, ANYWHERE, ALLOWED_PLACES, ALLOWED_OWN), W.SPAM_WORDS (the same table as W.Words.BLOCKED), W.NameScrubber,
--   W.ScrubNames
-- Internals: NAME_FIELDS, plain, canon, names, variants, realmWord, anonymise, NAME_REALM, anonymiseRealms
-- Uses: (none)
-- Later: Core.Runtime (W.Key, W.Short, W.Me, W.IsRealmTail), Drive.Core and Drive.Careful (the riders and group; DR.FalseLeadNames): all
--   at call time
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/p242/i_words_test.lua, tests/v3_engine/name_scrub_test.lua
-- From: Core/Places.lua (anti-spam lists, 2.4.2), UI/Bug.lua (players' names, 3.0)
--
-- HOW TO EDIT (for the dev team): these are plain lists of lowercase words; Core.Places reads them on every
-- check, so a word added here (or at run time) takes effect at once. Nothing else needs to change.
--
--   ALLOWED_OWN     words refused in a service name and in lines Wuber builds, but let through in a driver's OWN advert
--                   line and own messages ("WTS summons to Ratchet" is their sales line in trade chat). WTB, gold
--                   amounts and links stay refused. Add a word only if it is also in BLOCKED.
--   BLOCKED         whole words a driver's service name may not contain (any case; a plural "s" is ignored;
--                   "g o l d" is caught by joining short pieces). Add a word to block it.
--   ANYWHERE        pieces refused anywhere in the text, even inside another word ("www", "http").
--   ALLOWED_PLACES  place nicknames let through in a driver's own SENTENCE (advert line, messages) although
--                   BLOCKED holds them for service names ("org" is also the web suffix). Not let through when
--                   written as a web address (".org"). Add a nickname only if it is also in BLOCKED.

local _, W = ...
local Mod = W.Module("Core.Words", {})

W.Words = {
	BLOCKED = {
		"gold", "g0ld", "wts", "wtb", "www", "http", "https", "com", "net", "org", "cheap",
		"cheapest", "sell", "selling", "seller", "buy", "buying", "discount", "boost", "boosting",
		"usd", "eur", "dot", "paypal", "powerlevel", "powerleveling",
	},
	ANYWHERE = { "www", "http" },
	ALLOWED_PLACES = { "org" },
	ALLOWED_OWN = { "wts" },
}

-- public name kept: the same table as the blocked list
W.SPAM_WORDS = W.Words.BLOCKED

---------------------------------------------------------------------------
-- Players' names out of a text (the bug report, the list of requests Wuber was unsure about)
---------------------------------------------------------------------------

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
	return nil
end

-- the fields that hold a player's name in Wuber's tables (never "service": a driver's own words)
local NAME_FIELDS = { name = true, addr = true, driver = true, driverKey = true, buyer = true, buyerKey = true,
	summoner = true, caster = true, captain = true, key = true }

local function plain(v)
	v = W.Plain(v)
	if type(v) ~= "string" then return nil end
	v = v:gsub("^%s+", ""):gsub("%s+$", "")
	-- (review) two-letter names too: they only match whole and capitalised (anonymise)
	if #v < 2 or #v > 60 then return nil end
	return v
end

-- the person a written name stands for (W.Key: lower case, one form whatever the separator)
local function canon(v)
	local k = type(W.Key) == "function" and call(W.Key, v) or nil
	k = type(k) == "string" and k or v:lower()
	return (k:gsub("[%s%-]+", " "))
end

-- every name Wuber holds now: drivers, requests, the ride, trips, favourites, crew, the group. low: the one text they are for, in small
-- letters (of the customer book, which can be long, only who can be in it)
local function names(low)
	local found, list = {}, {}
	local function add(v)
		v = plain(v)
		if not v or found[v] then return end
		found[v] = true
		list[#list + 1] = v
	end
	-- t's name fields, and those of the tables in it down to `depth` levels (keys too when keysAreNames)
	local function walk(t, depth, keysAreNames)
		if type(t) ~= "table" then return end
		for k, v in pairs(t) do
			if keysAreNames and type(k) == "string" then add(k) end
			if type(v) == "string" and NAME_FIELDS[k] then add(v)
			elseif type(v) == "table" and depth > 0 then walk(v, depth - 1, false) end
		end
	end
	walk(W.drivers, 1, true)
	walk(W.hiddenDrivers, 1, true) -- (2.9.6: not only those I hid, who are in db.hidden)
	walk(W.incoming, 1, false)
	walk(W.ride, 1, false)
	local db = W.db
	if type(db) == "table" then
		walk(db.rides, 1, false)
		walk(db.favs, 0, true)
		walk(db.hidden, 0, true)
		walk(db.directory, 1, true)
		-- (3.0.0) the Mages heard delivering, the player's private notes, the kept VIG proofs
		walk(db.eatsMages, 1, true)
		walk(type(db.notes) == "table" and db.notes.list or nil, 1, true)
		for _, of in pairs(type(db.vigKept) == "table" and db.vigKept or {}) do
			walk(of, 0, true)
			for _, e in pairs(type(of) == "table" and of or {}) do add(type(e) == "table" and e.by or nil) end
		end
		if type(db.chars) == "table" then
			for k in pairs(db.chars) do if type(k) == "string" then add(k:match("^(.-)%s+%-%s+") or k) end end
		end
	end
	local ok, c = pcall(W.Char)
	if ok and type(c) == "table" then
		walk(c.crew, 1, false)
		add(c.captain)
		add(c.caster)
		walk(c.queue, 2, false)
		-- (H24-11) the rank count's riders: [key] = day, the key is the rider's name
		if type(c.rank) == "table" then walk(c.rank.seen, 0, true) end
	end
	local DR = W.Drive
	if type(DR) == "table" then
		-- the driver's riders and group: [key] = customer, unit, crew window
		walk(DR.customers, 1, true)
		walk(DR.units, 0, true)
		walk(DR.peers, 0, true)
		walk(DR.apps, 0, true)
		walk(DR.attempts, 0, true)
		-- (#1131) the players whose lines were marked false leads (gone from the list, still named in their words)
		if type(DR.FalseLeadNames) == "function" then
			local fl = call(DR.FalseLeadNames)
			if type(fl) == "table" then for _, n in ipairs(fl) do add(n) end end
		end
		if type(DR.db) == "table" then
			if type(DR.db.blocklist) == "table" then
				for k, v in pairs(DR.db.blocklist) do add(k) if type(v) == "table" then add(v.name) end end
			end
			if type(DR.db.oops) == "table" and type(DR.db.oops.players) == "table" then
				for k in pairs(DR.db.oops.players) do add(k) end
			end
			local book = type(DR.db.book) == "table" and DR.db.book.list -- (3.0.0)
			for k, rec in pairs(type(book) == "table" and book or {}) do
				local first = type(k) == "string" and k:match("^[^%s%-]+")
				if first and (not low or low:find(first, 1, true)) then
					add(k)
					add(type(rec) == "table" and rec.name or nil)
				end
			end
		end
	end
	if type(UnitName) == "function" then
		for i = 1, 4 do add(W.UnitName("party" .. i)) end
		if type(GetNumGroupMembers) == "function" and type(IsInRaid) == "function" and call(IsInRaid) then
			for i = 1, math.min(40, tonumber(call(GetNumGroupMembers)) or 0) do add(W.UnitName("raid" .. i)) end
		end
	end
	return list
end

-- the forms a name is written in: as held, with a space or a hyphen, without its realm (both words of it), and the first name alone
local function variants(list, me)
	local out, seen = {}, {}
	local function put(text, id)
		local low = text:lower()
		if #low < 2 or seen[low] then return end
		local entry = { low = low, id = id, short = #low <= 2 }
		seen[low] = entry
		out[#out + 1] = entry
	end
	local function forms(v, id)
		put(v, id)
		put((v:gsub("%-", " ")), id)
		put((v:gsub(" ", "-")), id)
		local whole = plain(call(W.Full, v))
		if whole and whole ~= v then
			put(whole, id)
			put((whole:gsub(" ", "-")), id)
		end
		local first = v:match("^([^%s%-]+)")
		if first then put(first, id) end
	end
	if me then forms(me, "me") end
	for _, v in ipairs(list) do
		local id = canon(v)
		local first = id:match("^(%S+)")
		-- "Anita" and "Anita Lift" are one person: the full name's id wins
		forms(v, id)
		if first and first ~= id then
			local x = seen[first]
			if x and x.id ~= "me" then x.id = id end
		end
	end
	-- the longest first, so "Anita Lift" is taken before "Anita"
	table.sort(out, function(a, b) if #a.low ~= #b.low then return #a.low > #b.low end return a.low < b.low end)
	return out
end

local function isWordByte(c) return c ~= nil and c ~= "" and (c:match("[%w_]") ~= nil or c:byte() > 127) end

-- text with each name replaced; ctx = { vars, ids = { [id] = n }, n } shared by the whole report
-- a tail after "Name-": a capitalised word (a realm or surname) or what W.IsRealmTail accepts (digits, CAMWOW)
local function realmWord(tail)
	if not tail or tail == "" then return false end
	-- (a short tail such as the 1 of "Alt-1" or the 2 of "Wuber-2" is no realm: a server node is long and holds letters)
	return tail:find("^%u%l") ~= nil or (#tail >= 5 and tail:find("%a") ~= nil and W.IsRealmTail(tail))
end

-- what stands for a player: the label the caller gives them, or "player 1", "player 2" in the order they come up
local function numberOf(ctx, id)
	if ctx.label then return ctx.label(id) end
	if not ctx.ids[id] then
		ctx.n = ctx.n + 1
		ctx.ids[id] = ctx.n
	end
	return "player " .. ctx.ids[id]
end

local function anonymise(text, ctx)
	text = tostring(text or "")
	if text == "" then return text end
	local low, out, pos = text:lower(), {}, 1
	while pos <= #text do
		local bestS, bestE, bestId
		for _, v in ipairs(ctx.vars) do
			local from = pos
			while true do
				local s, e = low:find(v.low, from, true)
				if not s then break end
				-- whole words only; a two-letter name only where it is written with a capital ("Al", never "al")
				if not isWordByte(low:sub(s - 1, s - 1)) and not isWordByte(low:sub(e + 1, e + 1))
					and (not v.short or text:sub(s, s):match("%u")) then
					if not bestS or s < bestS then bestS, bestE, bestId = s, e, v.id end
					break
				end
				from = s + 1
			end
		end
		if not bestS then break end
		out[#out + 1] = text:sub(pos, bestS - 1)
		if ctx.mask then
			out[#out + 1] = ctx.mask
		elseif bestId == "me" then
			out[#out + 1] = "me"
		else
			out[#out + 1] = numberOf(ctx, bestId)
		end
		pos = bestE + 1
		-- "Name-Realm": the realm goes with the name
		local realm = text:match("^%-[%u%d][%w\128-\255']*", pos)
		if realm and not realmWord(realm:sub(2)) then realm = nil end
		if realm and not isWordByte(text:sub(pos + #realm, pos + #realm)) then pos = pos + #realm end
	end
	out[#out + 1] = text:sub(pos)
	return table.concat(out)
end

-- (review) in error lines, anything shaped like Name-Realm ("Zed-Argent": a capitalised word, a
-- hyphen, a capitalised word) is a player too, even one in none of Wuber's tables
local NAME_REALM = "()(%u%l[%w\128-\255']*%-[%u%d][%w\128-\255']*)()"

local function anonymiseRealms(text, ctx)
	-- (a name of two words that Wuber does not hold, with its realm: the first word goes too. Only where a label is given: the bug report)
	if ctx.label then
		text = text:gsub("()%f[%w\128-\255](%u[%w\128-\255']* %u%l[%w\128-\255']*%-%u[%w\128-\255']*)()", function(s, word, e)
			if isWordByte(text:sub(s - 1, s - 1)) or isWordByte(text:sub(e, e)) or not realmWord(word:match("%-(.*)$")) then return nil end
			return numberOf(ctx, canon(word:match("^(.*)%-")))
		end)
	end
	text = text:gsub(NAME_REALM, function(s, word, e)
		if isWordByte(text:sub(s - 1, s - 1)) or isWordByte(text:sub(e, e)) or text:sub(e, e) == "-" then return nil end
		if not realmWord(word:match("%-(.*)$")) then return nil end
		if ctx.mask then return ctx.mask end
		return numberOf(ctx, canon(word))
	end)
	-- (a tag that starts with a known name: "<name>#1234" by now, its number goes too)
	return (text:gsub("[%w\128-\255]+#%d%d%d%d+", "<battletag>"):gsub("(<name>)#%d%d%d%d+", "%1"))
end

-- W.NameScrubber(extra, extraSet, numbered) -> scrub(text, knownOnly) -> the text without players' names: every name Wuber
-- holds now, and extra (a name, or a list of them) and extraSet ([name] = true), in every spelling; anything shaped like Name-Realm
-- too, unless knownOnly. Each becomes "<name>"; numbered: "player 1", "player 2" (one scrubber, one player: one number), or what
-- numbered(key) says when it is a function; and this player "me". The names are gathered once, here: one scrubber for a batch of lines.
local function scrubber(extra, extraSet, numbered, low)
	local list, seen = names(low), {}
	for _, v in ipairs(list) do seen[v] = true end
	local function addExtra(raw)
		if type(raw) ~= "string" or raw == "" then return end
		local full = plain(raw)
		if full and not seen[full] then seen[full] = true list[#list + 1] = full end
		local short = plain((type(W.Short) == "function" and call(W.Short, raw)) or raw:match("^([^%-]+)") or raw)
		if short and not seen[short] then seen[short] = true list[#list + 1] = short end
	end
	if type(extra) == "string" then addExtra(extra)
	elseif type(extra) == "table" then for _, v in ipairs(extra) do addExtra(v) end end
	if type(extraSet) == "table" then for k in pairs(extraSet) do addExtra(k) end end
	local me = type(W.Me) == "function" and call(W.Me) or nil
	local ctx = { vars = variants(list, plain(me)), ids = {}, n = 0, mask = not numbered and "<name>" or nil, label = type(numbered) == "function" and numbered or nil }
	return function(text, knownOnly)
		text = tostring(text or "")
		if text == "" then return "" end
		text = anonymise(text, ctx)
		return knownOnly and text or anonymiseRealms(text, ctx)
	end
end
function W.NameScrubber(extra, extraSet, numbered) return scrubber(extra, extraSet, numbered) end

-- W.ScrubNames(text, extra, extraSet) -> the text with every known name (and any Name-Realm) as "<name>"
function W.ScrubNames(text, extra, extraSet)
	text = tostring(text or "")
	if text == "" then return "" end
	return scrubber(extra, extraSet, nil, text:lower())(text)
end
