-- Module: Net.Discovery
-- Purpose: Whisper rounds, the gossip mesh (K), known drivers and contacts, community seeds,
--   the founders' directory and driver announces (sets Net.Beacons.noteDirectory).
-- API: W.NameFromKey, W.CommunitySeeds, W.KnownDrivers, W.IsKeptKnown, W.Contacts, W.WhisperRound,
--   W.AmFounder, W.PruneDirectory, W.DirectoryNames, W.TickAnnounce, W.HelperListInfo, W.HelperStatus, W.HelperElsewhere, W.HelperOutdated, W.HELPER_LATEST,
--   NETK.{KEEP_ASK,KEEP_LOOK,OFFLINE_AGAIN,BOUNCE_KEEP,CHANNEL_FRESH,ROUND_MAX,ROUND_STEP,OPEN_EVERY,OPEN_BURST_GAP,OPEN_MAX,CLOSED_EVERY,CLOSED_OTHERS,SILENT_AFTER,REJOIN_GAP,Q_GAP,Q_CAP,OFFLINE_FOR,OFFLINE_FOUNDER,KNOWN_MAX,RODE_FOR,RODE_MAX,RODE_ASK,RODE_GAP,SEEDS_KNOWN,SEEDS_PER_ROUND,OWN_WAIT,SEED_SILENT,SEEDS_OWN,PEERS_MAX,GOSSIP_NAMES,GOSSIP_FRESH,GOSSIP_PEER_GAP,GOSSIP_CAP,GOSSIP_LIVE_MIN,GOSSIP_SEEN,GOSSIP_TOLD_KEEP,GOSSIP_AGED_ASK,UNCONFIRMED_MAX,UNCONFIRMED_FOUNDER,UNCONFIRMED_TRIES,K_SEEN_FRESH,ADVERT_FRESH,MENTION_GAP,MENTION_CAP,MENTION_STEP,MENTION_QUEUE,MENTION_QUIET,DIRECTORY_KEEP,DIRECTORY_MAX,DIRECTORY_FRESH,ANNOUNCE_EVERY,ANNOUNCE_MAX,HELPER_SAME_AGE}
-- Internals: capLeft, directoryGone, goodName, gossipNames, heardGossip, keepAlive, maybeGossip, rememberPeer, riderPlaces, round, sendMentionQ, tickWhisper, mapStep, mapBegun, mapLooks, mapHolds, mapOnly, mapAsks, mapListens, mapMay, mapLookAt, placePicked (3.0.0),
--   held / newsFor (the names a peer holds already, from our Ks to her and hers to us: a K with nothing else is not sent; sets
--   Net.Transport.namesLeft)
-- Uses: Net.Base, Net.Community, Net.Transport, Net.Beacons, Net.Favourites
-- Later: UI.Map.Map (W.Map.OpenFor: is the map open), FX.Emblem (W.EmblemFlag: the whispered Q's field 2), UI.Kit (UI.RiderPlaces; its state table only when that gives no answer)
-- Events: listens On PLAYER_LOGIN, SETTINGS (ruleset); fires (none); sets Net.Beacons.noteDirectory
-- Standalone: no
-- Test: tests/net/discovery_test.lua
-- From: Net.lua 3142-3851 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Being a rider: the whisper fallback and the gossip mesh
---------------------------------------------------------------------------
-- The channel is only a bonus. Every client keeps the drivers it knows (the founder's team,
-- favourites, trips, drivers heard in the last 14 days) and the Wuber users it has
-- whispered with ("contacts", 14 days), and asks them by whisper (Q) in small rounds. Two
-- clients that whisper may swap a K: up to 8 names of drivers each heard DIRECTLY (their
-- own D) in the last 30 min. A name from a K is only "unconfirmed": it is never shown as a
-- driver; we ask it (Q) and list it only when that character answers with its own D. So a
-- K can only suggest names to ask; price, state and dest always come from the driver.

local _, W = ...
local Mod = W.Module("Net.Discovery", { "Net.Base", "Net.Community", "Net.Transport", "Net.Beacons", "Net.Favourites" })
local BaseMod = W.Mod("Net.Base")
local CommunityMod = W.Mod("Net.Community")
local TransportMod = W.Mod("Net.Transport")
local BeaconsMod = W.Mod("Net.Beacons")
local FavouritesMod = W.Mod("Net.Favourites")
local NETK, address, call, clock, fb = BaseMod.NETK, BaseMod.address, BaseMod.call, BaseMod.clock, BaseMod.fb
local myKey, now, pruneSeen, seenList = BaseMod.myKey, BaseMod.now, BaseMod.pruneSeen, BaseMod.seenList
local CX, comm = CommunityMod.CX, CommunityMod.comm
local whisperKind = TransportMod.whisperKind
local beaconFor, whisperBeacon = BeaconsMod.beaconFor, BeaconsMod.whisperBeacon
local db = FavouritesMod.db
local plain, str, num = W.Plain, W.Str, W.Num

NETK.CHANNEL_FRESH = 90    -- a driver heard on the channel this recently needs no whispered Q
NETK.ROUND_MAX = 8         -- whispered Qs per round
NETK.ROUND_STEP = 1        -- seconds between them
NETK.OPEN_EVERY = 60       -- a round this often while the Wuber window is open
NETK.OPEN_BURST_GAP = 120  -- at most one full-pool opening burst per this many seconds
NETK.OPEN_MAX = 40         -- whispered Qs in one opening burst (every known driver)
NETK.CLOSED_EVERY = 300    -- ... and this often while it is closed (a smaller one)
NETK.CLOSED_OTHERS = 600   -- ... and this often for non-favourite drivers while closed
NETK.SILENT_AFTER = 75     -- a rider who heard nobody on the channel this long after its ping tries a rejoin, only if its own ping did not come back (2.6.5: no forced whisper round any more)
NETK.REJOIN_GAP = 300      -- channel rejoin is attempted at most once per this many seconds, and never if our own echo or another player was heard since joining
NETK.Q_GAP = 45            -- one whispered Q per driver per this (see qGap)
NETK.Q_CAP = 16            -- whispered Qs in any 60 s
NETK.OFFLINE_FOR = 300     -- "No player named": no Q to them for 5 min
NETK.OFFLINE_FOUNDER = 1800 -- ... 30 min for a built-in name (not a founder's), and for anybody whose name bounces a second time in a row
NETK.OFFLINE_AGAIN = 3600  -- ... an hour from the third bounce in a row on (a built-in name: from the second). A whisper from them ends the row.
NETK.BOUNCE_KEEP = 14400   -- a row of bounces (fb.bounced) is forgotten this long after its last one
NETK.KNOWN_MAX = 40        -- known drivers (confirmed) asked at most
NETK.RODE_FOR = 86400      -- s: who took us somewhere this lately is asked first, as a favourite is: they may speak on a channel that we ...
NETK.RODE_MAX = 6          -- ... do not hear, and in a crowd everybody heard on ours is a fresher name (the latest so many of them)
NETK.RODE_ASK = 3          -- ... and so many of them once more when the rider picks a place, each at most once in NETK.RODE_GAP s
NETK.RODE_GAP = 60
NETK.SEEDS_KNOWN = 8       -- starter-list seeds kept at most in KnownDrivers
NETK.SEEDS_PER_ROUND = 2   -- starter-list seeds asked at most in one whisper round
NETK.OWN_WAIT = 12         -- (pre-mortem T1) a question to a driver of our own this fresh: starter names wait (the fail-over time)
NETK.HELPER_SAME_AGE = 600 -- with no channel, Helper drivers heard within the same ten minutes are one age: each client its own order
NETK.PEERS_MAX = 30        -- contacts kept (W.db.peers)
NETK.GOSSIP_NAMES = 8      -- names in a K
NETK.GOSSIP_FRESH = 1800   -- only drivers heard directly in the last 30 min are passed on
NETK.GOSSIP_PEER_GAP = 600 -- a K to the same peer at most once per 10 min
NETK.GOSSIP_CAP = 6        -- Ks we send in any 60 s
NETK.GOSSIP_LIVE_MIN = 6   -- fewer live names than this: recently seen ones follow
NETK.GOSSIP_SEEN = 4       -- ... at most this many
NETK.GOSSIP_TOLD_KEEP = 1800 -- a K goes to a peer only when it holds a name she has not had from us, nor told us herself, in this long
NETK.GOSSIP_AGED_ASK = 10  -- a name a peer passes on as "seen N minutes ago" is asked only when N is under this (see heardGossip)
NETK.UNCONFIRMED_MAX = 60  -- names to confirm (150 on a founder's client: the hub)
NETK.UNCONFIRMED_FOUNDER = 150
NETK.UNCONFIRMED_TRIES = 2 -- Qs to an unconfirmed name before it is dropped (and ignored 30 min)
NETK.K_SEEN_FRESH = 10     -- a known driver not answering us, whom a whispered K saw this many minutes ago or less (or no age), is asked at once

fb.unconfirmed = {} -- key -> { key, name, at, from, tries }
fb.rejected = fb.rejected or {}    -- key -> when an unconfirmed or unreachable name was dropped (not taken again for 30 min)
fb.direct = {}      -- key -> { name, at, ruleset, said (it is their own word) }: drivers whose own D we heard (for K)
fb.kSentTo = {}     -- key -> when we last sent them a K
fb.kSent = {}       -- times of our Ks, for the cap
fb.advertHeard = {} -- key -> { name, at, channel, confirmed }: senders of "[Wuber]" lines in public chat
fb.routeHeard = {}  -- key -> when a guild/group K named this known driver (to prompt a quick Q)
fb.announceAt = {}  -- founder key -> when our driver D was last whispered to them (driver announces)

NETK.MENTION_GAP = 3600   -- a name that says "wuber" in public chat gets one hidden Q per this (seconds)
NETK.MENTION_CAP = 12      -- ... and at most this many such Qs in any hour
NETK.MENTION_STEP = 10     -- ... at most one per this many seconds
NETK.MENTION_QUEUE = 5     -- ... at most this many wait to be sent (more mentions are dropped)
NETK.MENTION_QUIET = 60    -- ... none in the first this many seconds after login or reload
NETK.ADVERT_FRESH = 120    -- a "[Wuber]" line's sender is asked (Q) in the next rounds for this long

-- "anita lift" -> "Anita Lift": a name to whisper when only the key is known.
function W.NameFromKey(key)
	key = str(key)
	if not key then return nil end
	return (key:gsub("([^%s%-])([^%s%-]*)", function(a, b) return a:upper() .. b end))
end

-- A character name fit to whisper: "First Surname" (letters, ' and - in each part), at most
-- 40 bytes; else nil.
local function goodName(name)
	name = W.CleanName(name)
	if not name or #name > 40 then return nil end
	local first, last = name:match("^(%S+) (%S+)$")
	if not first then return nil end
	local part = "^[%a\128-\255][%a\128-\255'%-]*$"
	if not (first:match(part) and last:match(part)) or W.OddSpelling(name) then return nil end
	return name
end

-- The Wuber community's members online now: whisper seeds that
-- reach across Forever's internal realms. Up to 10, Warlocks first, then the latest asked
-- least; { key, name, addr, lock }. Read again at most once a minute; every field guarded
-- (a secret or missing field just leaves that member out).
function W.CommunitySeeds()
	if comm.state ~= "member" or not comm.clubId then return {} end
	local t = now()
	if CX.seeds and t - (CX.seedsAt or -1000) < 60 then return CX.seeds end
	local out, locks, others = {}, {}, {}
	local okc, ids = CX.call("GetClubMembers", comm.clubId)
	if okc and type(plain(ids)) == "table" then
		local E = type(Enum) == "table" and type(Enum.ClubMemberPresence) == "table" and Enum.ClubMemberPresence or {}
		local off = num(E.Offline) or 3
		local me = myKey()
		for i, mid in ipairs(ids) do
			if i > 500 then break end
			local okm, info = CX.call("GetMemberInfo", comm.clubId, plain(mid))
			info = okm and plain(info) or nil
			if type(info) == "table" then
				local raw = str(info.name)
				local pres = num(info.presence)
				local key = raw and W.Key(raw)
				local name = raw and goodName(raw)
				if key and name and key ~= me and plain(info.isSelf) ~= true and pres and pres ~= off and pres ~= 0
					and not W.IsHidden(key) then
					local e = { key = key, name = name, addr = address(raw) or name, lock = num(info.classID) == 9 }
					if e.lock then locks[#locks + 1] = e else others[#others + 1] = e end
				end
			end
		end
	end
	local function byAsked(a, b)
		local qa, qb = fb.qAt[a.key] or -1, fb.qAt[b.key] or -1
		if qa ~= qb then return qa < qb end
		return a.key < b.key
	end
	table.sort(locks, byAsked)
	table.sort(others, byAsked)
	for _, list in ipairs({ locks, others }) do
		for _, e in ipairs(list) do
			if #out < CX.SEEDS_MAX then out[#out + 1] = e end
		end
	end
	CX.seeds, CX.seedsAt = out, t
	return out
end

-- The saved contacts: W.db.peers[key] = { name, addr, at = time(), ruleset (new entries), heardOn (the server; W.SeenHere) }.
local function peerList()
	local d0 = db()
	if type(d0.peers) ~= "table" then d0.peers = {} end
	return d0.peers
end

-- Forgets contacts not heard for SEEN_KEEP and the oldest past PEERS_MAX.
local function prunePeers(stamp)
	local list = peerList()
	local n = 0
	for k, e in pairs(list) do
		if type(e) ~= "table" or not num(e.at) or stamp - e.at > NETK.SEEN_KEEP or type(k) ~= "string" then
			list[k] = nil
		else
			n = n + 1
		end
	end
	while n > NETK.PEERS_MAX do
		local oldKey, oldAt
		for k, e in pairs(list) do
			if not oldAt or e.at < oldAt or (e.at == oldAt and k < oldKey) then oldKey, oldAt = k, e.at end
		end
		list[oldKey] = nil
		n = n - 1
	end
end

local function rememberPeer(key, name, addr)
	local list, stamp = peerList(), clock()
	local p = list[key]
	local isNew = type(p) ~= "table"
	if isNew then
		p = { ruleset = W.Ruleset() }
	elseif p.ruleset then
		p.ruleset = W.Ruleset() or p.ruleset -- heard here now; an old untagged entry stays untagged
	end
	p.heardOn = (isNew or p.heardOn or p.ruleset) and W.ServerId() or nil -- (W.SeenHere: the tag is my type, not their word)
	p.name, p.addr, p.at = name, addr, stamp
	list[key] = p
	prunePeers(stamp)
end

local function isPureSeed(e)
	return e.seed and not e.founder and not e.fav and not e.club and not e.seen and not e.trip and not e.helper
end

-- a starter name or a founder this client knows only as such (never heard from, never saved by the player)
local function isStarterName(e)
	return (e.seed or e.founder) and not e.fav and not e.club and not e.seen and not e.trip and not e.helper
end

-- 2.6.5 (the pre-mortem's cold start): the starter names of every ruleset, for a client whose ruleset is unknown
local function unknownServerSeeds()
	local out, seen = {}, {}
	local names = {}
	for rs in pairs(W.SEEDS or {}) do names[#names + 1] = rs end
	table.sort(names)
	for _, rs in ipairs(names) do
		for _, n in ipairs(W.SeedList(rs)) do
			local k = W.Key(n)
			if k and not seen[k] then
				seen[k] = true
				out[#out + 1] = n
			end
		end
	end
	return out
end

-- 2.6.5 (the pre-mortem's cold start): which starter names a client keeps among its NETK.SEEDS_KNOWN. Before, every client kept
-- the same first 8 of the list, so with those 8 offline nobody ever asked the other 22. Now a name that bounced or stayed
-- silent to our last question (in the last 30 minutes) goes to the back, so the next one takes its place: the whole list is
-- walked, 8 at a time. The list is built newest-seen first (tools/build-seeds.js), so its head is the likeliest to be driving
-- and is kept first: the list in blocks of NETK.SEEDS_KNOWN, in order, each block in this client's own order (from its name).
-- (A start at a place of each client's own in the whole list left a rider who knows nobody 2-3 rounds from the open starter
-- drivers near the head: found nobody for over 60 s three times as often in the red team's chaos scene.)
-- A lower number = kept first.
NETK.SEED_SILENT = 1800 -- a starter name that did not answer our question goes to the back for this long
-- 2.6.5 (T2 with the chaos fix kept): of the NETK.SEEDS_KNOWN kept while we list nobody, the last NETK.SEEDS_OWN places of the
-- head block (its oldest-seen names) give way to as many names from this client's own place in the rest of the list. With the
-- head of the list offline (the red team's T2: names 1-8 gone, open drivers at 12, 19 and 27) the walk from the head reached
-- them only after one or two 60-s rounds; now clients spread over the rest of the list from the first question, while the
-- newest-seen names (where the chaos scene's open drivers are) are still asked first. Same number of questions; from the second
-- round on the walk is as before (the 3 head names left out follow the second block).
NETK.SEEDS_OWN = 3
local function seedSpot(e, n, off, t)
	local k, m = NETK.SEEDS_KNOWN, NETK.SEEDS_OWN
	local o = (e.seedPos or e.seedOrder or 1) - 1
	local b = o - o % k -- (the first name of its block)
	local i = 2 * (b + (o - b + off) % math.max(1, math.min(k, n - b)))
	local rest = n - k
	if rest > 0 then
		if o < k and o >= k - m then
			i = 4 * k - 0.5 + o / 100 -- (the head block's oldest-seen: after the second block, so the walk from the second round on is as before)
		elseif o >= k and (o - k - off) % rest < m then
			i = 2 * k - 1 -- (this client's own names: after the rest of the head block)
		end
	end
	if BaseMod.away(e.key, t) then return i + 2000 end
	local q, a = fb.qAt[e.key], fb.answeredAt[e.key]
	if q and t - q > 20 and t - q < NETK.SEED_SILENT and not (a and a >= q) then return i + 1000 end
	return i
end

local function clientOffset(n)
	local s, me = 0, tostring(myKey() or "")
	for i = 1, #me do s = (s * 31 + me:byte(i)) % 1000003 end
	return s % math.max(1, n)
end

local function isPureHelper(e)
	return e.helper and not e.founder and not e.fav and not e.club and not e.seen and not e.trip
end

---------------------------------------------------------------------------
-- Wuber Helper list reader (WuberHelperData, loaded at PLAYER_LOGIN)
---------------------------------------------------------------------------
-- Validates UTF-8 word: letter followed by letters, ' or -, returning UTF-8 character count or nil.
local function utf8WordLen(w)
	local len, i, chars = #w, 1, 0
	if len == 0 then return nil end
	while i <= len do
		local b = w:byte(i)
		if b < 0x80 then
			local isLetter = (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
			local isPunct = chars > 0 and (b == 39 or b == 45)
			if not (isLetter or isPunct) then return nil end
			i = i + 1
		elseif b >= 0xC2 and b <= 0xDF then
			if i + 1 > len then return nil end
			local b2 = w:byte(i + 1)
			if b2 < 0x80 or b2 > 0xBF then return nil end
			if b == 0xC2 and b2 <= 0xA0 then return nil end -- C1 controls and NBSP
			i = i + 2
		elseif b >= 0xE0 and b <= 0xEF then
			if i + 2 > len then return nil end
			local b2, b3 = w:byte(i + 1, i + 2)
			if b2 < 0x80 or b2 > 0xBF or b3 < 0x80 or b3 > 0xBF then return nil end
			if b == 0xE0 and b2 < 0xA0 then return nil end -- overlong
			if b == 0xED and b2 >= 0xA0 then return nil end -- surrogate
			i = i + 3
		elseif b >= 0xF0 and b <= 0xF4 then
			if i + 3 > len then return nil end
			local b2, b3, b4 = w:byte(i + 1, i + 3)
			if b2 < 0x80 or b2 > 0xBF or b3 < 0x80 or b3 > 0xBF or b4 < 0x80 or b4 > 0xBF then return nil end
			if b == 0xF0 and b2 < 0x90 then return nil end -- overlong
			if b == 0xF4 and b2 > 0x8F then return nil end -- > U+10FFFF
			i = i + 4
		else
			return nil
		end
		chars = chars + 1
	end
	return chars
end

local function validHelperName(name)
	if type(name) ~= "string" then return nil end
	local first, last = name:match("^(%S+) (%S+)$")
	if not first or name ~= first .. " " .. last then return nil end
	local c1, c2 = utf8WordLen(first), utf8WordLen(last)
	if not c1 or not c2 or (c1 + 1 + c2) > 40 then return nil end
	local tail = last:match("%-([^%-]+)$")
	if tail and W.IsRealmTail and W.IsRealmTail(tail) then return nil end
	return name
end

W.HELPER_LATEST = "1.0.7"

local function parseVersionParts(ver)
	if type(ver) ~= "string" or ver == "" then return nil end
	if not ver:match("^[%d%.]+$") or ver:match("^%.") or ver:match("%.$") or ver:match("%.%.") then
		return nil
	end
	local parts = {}
	for part in ver:gmatch("%d+") do
		parts[#parts + 1] = tonumber(part)
	end
	return parts
end

local function isHelperOutdated(ver)
	local isMac = rawget(_G, "IsMacClient")
	if type(isMac) == "function" and W.Plain(isMac()) == true then return false end
	if ver == nil then return true end
	local have = parseVersionParts(ver)
	local latest = parseVersionParts(W.HELPER_LATEST)
	if not have or not latest then return false end
	local n = math.max(#have, #latest)
	for i = 1, n do
		local a, b = have[i] or 0, latest[i] or 0
		if a < b then return true end
		if a > b then return false end
	end
	return false
end

local helperState = { valid = false, outdated = false, count = 0, driversCount = 0, made = nil, checked = nil, loginAt = nil, drivers = {}, asked = {}, askSeq = 0 }

local function loadHelperList(keepLogin)
	local loginAt = (keepLogin and helperState.loginAt) or time()
	helperState = { valid = false, outdated = false, count = 0, driversCount = 0, made = nil, checked = nil, loginAt = loginAt, drivers = {}, asked = {}, askSeq = 0 }
	local raw = rawget(_G, "WuberHelperData")
	if type(raw) ~= "table" or raw.v ~= 1 then return end
	local outdated = isHelperOutdated(raw.helper)
	helperState.outdated = outdated
	local made = num(raw.made)
	if not made or made < 0 or math.floor(made) ~= made then return end
	local checked = num(raw.checked)
	if not checked or checked < 0 or math.floor(checked) ~= checked then checked = nil end
	if type(W.SEEDS) ~= "table" then return end
	local rs = W.Ruleset()
	if rs and type(W.SEEDS[rs]) ~= "table" then rs = nil end
	local fac = type(W.Faction) == "function" and W.Faction() or ""
	if fac ~= "H" and fac ~= "A" then return end
	-- 2.8.2: the lists the file holds. The game names no realm on Forever, so a character on a server Wuber has no
	-- memory of has no realm type here, while the player picked one in the Helper: its one list for this side is used.
	local held, forSide = {}, {}
	for k, byFac in pairs(raw) do
		if type(k) == "string" and type(W.SEEDS[k]) == "table" and type(byFac) == "table" then
			for _, f in ipairs({ "A", "H" }) do
				if type(byFac[f]) == "table" then
					held[#held + 1] = { rs = k, fac = f }
					if f == fac then forSide[#forSide + 1] = k end
				end
			end
		end
	end
	table.sort(held, function(a, b)
		if a.rs ~= b.rs then return a.rs < b.rs end
		return a.fac < b.fac
	end)
	local use = rs
	if not use and #forSide == 1 then use = forSide[1] end
	local list = use and type(raw[use]) == "table" and raw[use][fac] or nil
	if type(list) ~= "table" then
		-- Loaded, just not for this character: the signal bars say why, never "not installed".
		if #held > 0 then helperState.elsewhere, helperState.checked = { held = held, rs = rs, fac = fac }, checked
		-- (2.9.0) a well-formed file with no list at all: the Helper is installed and has written, but holds no list yet
		-- (no character ticked in it, or no list fetched yet). Still not "not installed".
		else helperState.nolist, helperState.checked = true, checked end
		return
	end
	local count, drivers, seenIdx = 0, {}, {}
	local cap = math.min(#list, 2000)
	for i = 1, cap do
		local s = list[i]
		if type(s) == "string" then
			local name, role, heardStr, placeStr, extra = s:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)(.*)$")
			if name and extra == "" and (role == "d" or role == "r" or role == "c")
				and heardStr:match("^%d+$") and placeStr:match("^%d+$") and validHelperName(name) then
				count = count + 1
				if role == "d" then
					local k = W.Key(name)
					local heard = tonumber(heardStr) or 0
					if k then
						local prev = seenIdx[k]
						if prev then
							if heard > drivers[prev].heard then
								drivers[prev] = { key = k, name = name, heard = heard, place = tonumber(placeStr) or 0 }
							end
						else
							drivers[#drivers + 1] = { key = k, name = name, heard = heard, place = tonumber(placeStr) or 0 }
							seenIdx[k] = #drivers
						end
					end
				end
			end
		end
	end
	table.sort(drivers, function(a, b)
		if a.heard ~= b.heard then return a.heard > b.heard end
		return a.key < b.key
	end)
	helperState = { valid = true, outdated = outdated, count = count, driversCount = #drivers, made = made, checked = checked, loginAt = loginAt, drivers = drivers, asked = {}, askSeq = 0, loadedAt = now() }
	if W.db and W.db.helperListMade ~= made then
		W.db.helperListMade = made
		W.Print(W.Lf("Wuber Helper connected: %d drivers to check on your server type and faction.", #drivers))
	end
end

W.OnLogin(function() loadHelperList(false) end)
-- A realm type picked in Settings loads the Helper's list for it at once.
W.Listen("SETTINGS", function(key)
	if key == "ruleset" and W.loggedIn then loadHelperList(true) end
end)

function W.HelperListInfo()
	if not helperState.valid then return nil end
	return { count = helperState.count, drivers = helperState.driversCount, made = helperState.made, checked = helperState.checked }
end

function W.HelperStatus()
	local isMac = rawget(_G, "IsMacClient")
	if type(isMac) == "function" and W.Plain(isMac()) == true then return "mac" end
	if helperState.nolist then return "nolist" end -- (2.9.0) before stale: a Helper with no list writes only now and then
	if not helperState.valid and not helperState.elsewhere then return "none" end
	-- (2.8.2) stale first: a stopped Helper whose last list was for another realm type or side never says it is running
	if type(helperState.checked) == "number" then
		local ref = helperState.loginAt or time()
		if ref - helperState.checked > 7200 then return "stale" end
	end
	if not helperState.valid then return "elsewhere" end
	return "ok"
end

-- Why the loaded Helper list is not used (status "elsewhere"): { held = { { rs =, fac = }, ... }, rs = this character's
-- realm type (nil: not known), fac = "H" or "A" }; nil otherwise.
function W.HelperElsewhere()
	if helperState.valid then return nil end
	return helperState.elsewhere
end

function W.HelperOutdated()
	return helperState.outdated == true
end

-- Which of two Helper drivers is asked first: the one not asked yet (or longest ago), then the one the Helper heard later.
-- cold (no channel): ages count in steps of NETK.HELPER_SAME_AGE, and within one step each client shuffles for itself (drawn
-- once a driver, so the order holds), so that new players do not all ask the same first names.
local function helperBefore(aAsked, a, bAsked, b, cold)
	if aAsked ~= bAsked then return aAsked < bAsked end
	if cold then
		local x, y = math.floor(a.heard / NETK.HELPER_SAME_AGE), math.floor(b.heard / NETK.HELPER_SAME_AGE)
		if x ~= y then return x > y end
		a.own, b.own = a.own or math.random(), b.own or math.random()
		if a.own ~= b.own then return a.own < b.own end
	elseif a.heard ~= b.heard then
		return a.heard > b.heard
	end
	return a.key < b.key
end

-- No channel has told her of a driver (none joined, or a silent one: spec A1), and it is not just the join still to come:
-- the login round's time is over, or the player is looking already.
local function noChannel()
	if not helperState.valid then return false end
	for key, d in pairs(W.drivers) do -- (a told row is hearsay, not the channel's word)
		if not d.told and fb.chanHeard[key] then return false end
	end
	if now() - (helperState.loadedAt or now()) >= 10 then return true end
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

-- The drivers this client knows and may ask by whisper: the founder's team, favourites,
-- drivers heard in the last 14 days (W.db.seenDrivers, 60 at most; 40 kept here) and from the trip
-- history (40 in all), then the unconfirmed names from gossip; never ourselves or a hidden
-- driver. A list of { key, name, addr, founder, fav, seen (time() last heard), trip,
-- unconfirmed }: founders first, then favourites, then the latest heard.
function W.KnownDrivers()
	local me = myKey()
	local out, by = {}, {}
	-- the founders' names are only whispered on the founders' own ruleset (elsewhere they are
	-- other people, or nobody)
	local founderWorld = W.OnFounderRuleset()
	local function entry(key, make)
		key = W.Key(key)
		if not key or key == me or key == "?" or W.IsHidden(key) then return nil end
		if W.CREATOR[key] and not founderWorld then return nil end
		local e = by[key]
		if not e and make then
			e = { key = key }
			by[key] = e
			out[#out + 1] = e
		end
		return e
	end
	local function named(e, name, addr)
		if not e then return end
		if not e.name then e.name = goodName(name) end
		if not e.addr then e.addr = address(addr) end
	end
	-- the seeds of our ruleset (W.SEEDS; the founders first on theirs). 2.6.5: a server the code cannot name (no realm name,
	-- a server number not in W.FOUNDER_SERVERS) gets every ruleset's starter names, the founders left out (entry() drops them
	-- off their ruleset), so a newcomer there has someone to ask: before, she had nobody until a public advert
	-- (2.9.9) the same when all there is to go by is what other players said ("peers"): their word takes no name from her
	local seedNames = W.SeedList()
	if #seedNames == 0 and (W.Ruleset() == nil or W.RulesetSource() == "peers") then seedNames = unknownServerSeeds() end
	local seedN = 0 -- (the starter names' own places in the list: the founders head it on their ruleset and are not among them)
	for i, sname in ipairs(seedNames) do
		local e = entry(sname, true)
		if e then
			if W.CREATOR[e.key] then e.founder = true else e.seed = true end
			if not e.name then e.name = goodName(sname) end
			if not e.seedOrder then e.seedOrder = i end
			if e.seed and not e.seedPos then
				seedN = seedN + 1
				e.seedPos = seedN
			end
		end
	end
	for key, on in pairs(db().favs) do
		local e = on and W.FavHere(key) and entry(key, true)
		if e then e.fav = true end
	end
	-- the Wuber community's members online: seeds across internal realms
	local okS, club = pcall(W.CommunitySeeds)
	for _, m in ipairs(okS and club or {}) do
		local e = entry(m.key, true)
		if e then
			e.club = true
			e.name = e.name or m.name
			e.addr = e.addr or m.addr
		end
	end
	pruneSeen()
	for key, s in pairs(seenList()) do
		local e = W.SeenHere(s) and entry(key, true)
		if e then e.seen = s.at end
	end
	local rides, rode = db().rides, 0
	for i = #rides, 1, -1 do
		local t = rides[i]
		if type(t) == "table" and W.SeenHere(t) then
			local e = entry(t.driverKey or t.driver, true)
			if e then
				e.trip = true
				local at = num(t.at)
				if at and not e.rode and rode < NETK.RODE_MAX and clock() - at < NETK.RODE_FOR then e.rode, rode = true, rode + 1 end
			end
		end
	end
	-- names and addresses: as last heard, then as saved, then from the key
	for key, d in pairs(W.drivers) do named(entry(key), d.name, d.addr) end
	for key, s in pairs(seenList()) do
		if W.SeenHere(s) then named(entry(key), s.name, s.addr) end
	end
	for i = #rides, 1, -1 do
		local t = rides[i]
		if type(t) == "table" and W.SeenHere(t) then named(entry(t.driverKey or t.driver), t.driver, nil) end
	end
	local function rank(e)
		if e.founder then return 1 end
		if e.fav or e.club or e.rode then return 2 end
		if not isPureSeed(e) and not isPureHelper(e) then return 3 end
		return 4
	end
	-- With no channel the Helper's list is all a new player has: a starter-list name that is on it is no longer a guess
	-- but one of its drivers, asked in the Helper's order. A name that bounced is dropped from the list until she is heard again.
	local cold = noChannel()
	if helperState.valid then
		local tNow, eligible = now(), {}
		local asked, gone, drop = helperState.asked, fb.gone, {}
		for _, h in ipairs(helperState.drivers) do
			if h.key ~= me and not W.IsHidden(h.key) and (founderWorld or not W.CREATOR[h.key]) then
				if fb.offlineUntil[h.key] or fb.bounced[h.key] then gone[h.key] = true end
				local existing = by[h.key]
				if existing then
					if cold and isPureSeed(existing) then
						if gone[h.key] then
							drop[existing] = true
						else
							existing.seed, existing.helper, existing.helperAsked = nil, true, asked[h.key] or 0
						end
					end
					if not existing.seed then
						existing.helper = true
						existing.helperHeard, existing.helperRow = h.heard, h
					end
				elseif not gone[h.key] then
					local answered = fb.answeredAt[h.key] ~= nil or W.drivers[h.key] ~= nil or fb.chanHeard[h.key] ~= nil
					local backedOff = BaseMod.away(h.key, tNow) or (fb.qAt[h.key] and tNow - fb.qAt[h.key] < 300)
					if not answered and not backedOff then
						eligible[#eligible + 1] = h
					end
				end
			end
		end
		if next(drop) then
			local left = {}
			for _, e in ipairs(out) do
				if not drop[e] then left[#left + 1] = e end
			end
			out = left
		end
		table.sort(eligible, function(a, b)
			return helperBefore(asked[a.key] or 0, a, asked[b.key] or 0, b, cold)
		end)
		for i = 1, math.min(#eligible, NETK.KNOWN_MAX) do
			local h = eligible[i]
			local e = { key = h.key, name = h.name, addr = h.name, helper = true, helperHeard = h.heard, helperRow = h, helperAsked = asked[h.key] or 0 }
			by[h.key] = e
			out[#out + 1] = e
		end
	end
	local stamp, usuallyOn = clock(), W.DriverUsuallyOn
	local seedT = now()
	local seedOff = clientOffset(seedN)
	local spotOf = {}
	local function spot(e)
		local s = spotOf[e]
		if s == nil then
			s = seedSpot(e, seedN, seedOff, seedT)
			spotOf[e] = s
		end
		return s
	end
	-- The sort asks every comparison for a driver's rank, usual hours and last-heard time (hundreds of times for a full
	-- list, and this list is built for every list of names a peer sends): each is worked out once a driver, when first asked.
	local rankOf, onOf, seenOf = {}, {}, {}
	local function rankd(e)
		local r = rankOf[e]
		if r == nil then
			r = rank(e)
			rankOf[e] = r
		end
		return r
	end
	local function usually(e)
		local u = onOf[e]
		if u == nil then
			u = usuallyOn(e.key, stamp)
			onOf[e] = u
		end
		return u
	end
	local function seenAt(e)
		local s = seenOf[e]
		if s == nil then
			s = num(e.seen) or 0
			seenOf[e] = s
		end
		return s
	end
	table.sort(out, function(a, b)
		local ra, rb = rankd(a), rankd(b)
		if ra ~= rb then return ra < rb end
		if ra == 4 then
			local ah, bh = a.helper == true, b.helper == true
			if ah ~= bh then return ah end
			if ah then
				return helperBefore(a.helperAsked or 0, a.helperRow, b.helperAsked or 0, b.helperRow, cold)
			else
				local pa, pb = spot(a), spot(b)
				if pa ~= pb then return pa < pb end
			end
			return a.key < b.key
		end
		if (ra == 2 or ra == 3) and usuallyOn then
			local ua, ub = usually(a), usually(b)
			if ua ~= ub then return ua end
		end
		local sa, sb = seenAt(a), seenAt(b)
		if sa ~= sb then return sa > sb end
		return a.key < b.key
	end)
	local seeds, kept = 0, {}
	for _, e in ipairs(out) do
		if rankd(e) == 4 and not e.helper then
			seeds = seeds + 1
			if seeds <= NETK.SEEDS_KNOWN then kept[#kept + 1] = e end
		else
			kept[#kept + 1] = e
		end
	end
	out = kept
	while #out > NETK.KNOWN_MAX do table.remove(out) end
	by = {} -- the drivers trimmed out are no longer known (AUD-35)
	for _, e in ipairs(out) do
		e.name = e.name or goodName(W.NameFromKey(e.key)) or W.NameFromKey(e.key)
		e.addr = e.addr or e.name
		by[e.key] = e
	end
	-- unconfirmed names last, oldest first (they wait their turn)
	local un = {}
	for key, u in pairs(fb.unconfirmed) do
		if not by[key] and key ~= me and not W.IsHidden(key) and (founderWorld or not W.CREATOR[key]) then un[#un + 1] = u end
	end
	-- (fresh before stale, a name a peer heard live goes before one seen hours ago)
	table.sort(un, function(a, b)
		local fa, fb2 = (a.age or 0) < 60, (b.age or 0) < 60
		if fa ~= fb2 then return fa end
		if a.at ~= b.at then return a.at < b.at end
		return a.key < b.key
	end)
	for _, u in ipairs(un) do
		out[#out + 1] = { key = u.key, name = u.name, addr = u.name, unconfirmed = true }
	end
	return out
end

-- The contacts (Wuber users we whispered with) of this ruleset, latest first: { key, name, addr, contact = true }.
function W.Contacts()
	local out, me = {}, myKey()
	prunePeers(clock())
	for key, p in pairs(peerList()) do
		if key ~= me and not W.CREATOR[key] and W.SeenHere(p) then
			local name = goodName(p.name) or goodName(W.NameFromKey(key))
			if name then out[#out + 1] = { key = key, name = name, addr = address(p.addr) or name, contact = true, at = p.at } end
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return out
end

local round = { loginAt = nil, loginDone = false, lastFull = -1000, lastCore = -1000, lastOpen = -1000, shown = false, pruneAt = 0, confirmAt = nil, silentPingAt = nil }

local function capLeft(list, t, cap, window)
	for i = #list, 1, -1 do
		if t - list[i] >= (window or 60) then table.remove(list, i) end
	end
	return cap - #list
end

-- How long since our last Q to this one before another: 15 s for "Ping drivers"; while the
-- window is closed 5 min (favourites) or 10 min (founders, contacts); else 10 min for a
-- contact, 5 min for a driver who didn't answer our last Q (not driving now: they whisper
-- us when they go online), 100 s for one who answers (their changes come to us anyway),
-- otherwise 45 s.
local function qGap(e, scope, force, opening)
	if force then return 15 end
	-- a "[Wuber]" advert newer than our last Q: he is on now, ask soon
	local adv, q0 = fb.advertHeard[e.key], fb.qAt[e.key]
	if adv and now() - adv.at < NETK.ADVERT_FRESH and (not q0 or adv.at > q0) then return 15 end
	-- a guild/group K newer than our last Q: respect the per-driver Q_GAP cooldown
	local rh = fb.routeHeard[e.key]
	if rh and now() - rh < NETK.ADVERT_FRESH and (not q0 or rh > q0) then return NETK.Q_GAP end
	if e.contact then return 600 end
	if scope == "core" and not e.unconfirmed then
		if W.AnyWatch and W.AnyWatch() then return (e.fav or e.seen) and 300 or NETK.CLOSED_OTHERS end
		return e.fav and 300 or NETK.CLOSED_OTHERS
	end
	if opening and not e.unconfirmed then return 60 end
	local q, a = fb.qAt[e.key], fb.answeredAt[e.key]
	if q and not (a and a >= q) then return 300 end
	if a then return 100 end
	return NETK.Q_GAP
end

local function askable(e, t, scope, force, opening)
	local key = e.key
	local heard = fb.chanHeard[key]
	if heard and t - heard < NETK.CHANNEL_FRESH and W.drivers[key] then return false end
	if BaseMod.away(key, t) then return false end
	local q = fb.qAt[key]
	if q and t - q < qGap(e, scope, force, opening) then return false end
	return true
end

-- One round of whispered Qs: to up to 8 known drivers (or 40 on an opening burst)
-- not heard on the channel in the last 90 s, not known to be offline and not asked too
-- lately, a second apart; 16 at most in any minute (except the opening burst). scope: "full"
-- (window open, login, "Ping drivers"), "core" (window closed: favourites, contacts,
-- unconfirmed, community, and seen drivers heard in the last day or usually on at this hour),
-- "confirm" (unconfirmed names only, just after a K).
-- Returns how many were queued.
function W.WhisperRound(scope, force, opening)
	if not W.db or W.net.cantSend then return 0 end
	-- (a rider whose ride is under way has booked: no Qs, so no answers)
	if W.RideActive and W.RideActive() then return 0 end
	local t = now()
	if opening then round.lastOpen = t end
	if scope == "full" then round.lastFull = t end
	if scope ~= "confirm" then round.lastCore = t end
	if W.RINGS_ON and W.Mod("Net.RingRider").hold(scope, force, t, opening) then return 0 end -- rings
	local list = {}
	local function consider(e)
		if W.RINGS_ON and W.Mod("Net.RingRider").skip(e, scope, force, list) then return end -- rings
		local adv = fb.advertHeard[e.key]
		local advFresh = adv ~= nil and t - adv.at < NETK.ADVERT_FRESH and not W.drivers[e.key]
		local rh = fb.routeHeard[e.key]
		local routeFresh = rh ~= nil and t - rh < NETK.ADVERT_FRESH and (not fb.qAt[e.key] or rh > fb.qAt[e.key]) and not W.drivers[e.key]
		-- (window closed: a saved driver last heard over a day ago waits until the player looks; Net.Base longGone)
		local fits = scope == "full" or e.unconfirmed or advFresh or routeFresh
			or (scope == "core" and (e.fav or e.contact or e.club or (e.seen and not BaseMod.longGone(e.key))))
		if scope == "confirm" then fits = e.unconfirmed or advFresh or routeFresh end
		if fits and e.addr and askable(e, t, scope, force, opening) then
			e.order = #list + 1
			list[#list + 1] = e
		end
	end
	local knownDrivers = W.KnownDrivers()
	local known = {}
	for _, e in ipairs(knownDrivers) do
		known[e.key] = true
		consider(e)
	end
	for _, e in ipairs(W.Contacts()) do
		if not known[e.key] and not W.IsHidden(e.key) then consider(e) end
	end
	-- (pre-mortem T1) while she lists nobody, a driver of her own (saved, a favourite, her club, a past trip) asked in the last
	-- NETK.OWN_WAIT s (and not bounced) means the starter names and founders wait for the next round: one lost answer does not
	-- bring a crowd of questions, and a round with no fresh question of her own asks them all as before (spec A10)
	local listsNobody = next(W.drivers) == nil
	if listsNobody then
		local function own(e) return (e.fav or e.seen or e.club or e.trip) and not isStarterName(e) end
		local waits = false
		local turnAsked
		if W.RINGS_ON then turnAsked = W.Mod("Net.RingRider").turnAsked end -- rings
		for _, e in ipairs(knownDrivers) do
			if waits then break end
			local q = fb.qAt[e.key]
			-- (a turn's own table question does not count: only a round's question to her holds the starter names back)
			waits = own(e) and q ~= nil and t - q < NETK.OWN_WAIT and not BaseMod.away(e.key, t) and not (turnAsked and turnAsked(e.key, q))
		end
		if waits then
			local kept = {}
			for _, e in ipairs(list) do
				if not isStarterName(e) then kept[#kept + 1] = e end
			end
			list = kept
		end
	end
	local function tier(e)
		if e.fav then return 1 end
		if e.club then return 2 end
		local a = fb.answeredAt[e.key]
		if a and t - a < 300 then return 2 end
		if e.unconfirmed then return 4 end
		if e.contact then return 5 end
		if isPureHelper(e) then return 6 end
		if isPureSeed(e) then return 7 end
		return 3
	end
	if W.RINGS_ON then tier = W.Mod("Net.RingRider").tier(tier, t) end -- rings
	local stamp, usuallyOn = clock(), W.DriverUsuallyOn
	table.sort(list, function(a, b)
		local ta, tb = tier(a), tier(b)
		if ta ~= tb then return ta < tb end
		if opening then
			local sa, sb = a.seen or 0, b.seen or 0
			if sa ~= sb then return sa > sb end
		end
		if (ta == 1 or ta == 3) and usuallyOn then
			local ua, ub = usuallyOn(a.key, stamp), usuallyOn(b.key, stamp)
			if ua ~= ub then return ua end
		end
		local qa, qb = fb.qAt[a.key] or -1, fb.qAt[b.key] or -1
		if qa ~= qb then return qa < qb end
		return a.order < b.order
	end)
	-- (counted when planned; sent within 8 s: a 70 s window keeps any 60 s of sends to 16)
	local left = capLeft(fb.qSent, t, NETK.Q_CAP, 70)
	-- names from a K never use the whole allowance: half is kept for the drivers we know
	-- (a peer flooding K could otherwise keep every real Q from going out)
	if scope == "confirm" then left = left - NETK.ROUND_MAX end
	local maxQ
	if opening then
		maxQ = NETK.OPEN_MAX
	else
		maxQ = math.min(NETK.ROUND_MAX, math.max(0, left))
	end
	local picked, seedsPicked = {}, 0
	-- 2.6.5 (the pre-mortem's cold start): while we list no driver at all, every starter name we keep (the round's own cap and
	-- NETK.Q_CAP still hold): a starter name that bounces or stays silent gives its place to the next one for the next round
	local seedsMax = listsNobody and NETK.SEEDS_KNOWN or NETK.SEEDS_PER_ROUND
	-- (pre-mortem T1) once a listed driver has answered her by whisper, the founders count among the starter names of the
	-- round (they head the list). A driver only heard on the channel does not stop them: a founder's answer also carries
	-- the directory's names
	local function answered(since)
		for k in pairs(W.drivers) do
			if (fb.answeredAt[k] or -1) >= since then return true end
		end
		return false
	end
	local foundersCount = answered(0)
	for _, e in ipairs(list) do
		if #picked >= maxQ then break end
		if isPureSeed(e) or (foundersCount and isStarterName(e)) then
			if seedsPicked < seedsMax then
				seedsPicked = seedsPicked + 1
				picked[#picked + 1] = e
			end
		else
			picked[#picked + 1] = e
		end
	end
	-- (pre-mortem T2) the cold round's starter names and founders are only for finding a first driver: one not sent yet when a
	-- listed driver has answered this round stays unasked (and keeps its kept place)
	local coldPlan = listsNobody
	for i = 1, #picked do
		local e = picked[i]
		local q0 = fb.qAt[e.key]
		fb.qAt[e.key] = t
		fb.qSent[#fb.qSent + 1] = t
		if helperState.valid and e.helper then
			helperState.askSeq = helperState.askSeq + 1
			helperState.asked[e.key] = helperState.askSeq
			if W.FindLog and isPureHelper(e) then W.FindLog.Hint(e.key, "helper") end
		end
		if e.unconfirmed then
			local u = fb.unconfirmed[e.key]
			if u then u.tries = (u.tries or 0) + 1 end
		end
		local function send()
			if W.RideActive and W.RideActive() then return end -- booked meanwhile (an A came)
			-- heard on the channel meanwhile, or found offline: no Q
			local h = fb.chanHeard[e.key]
			if h and now() - h < NETK.CHANNEL_FRESH and W.drivers[e.key] then return end
			if BaseMod.away(e.key, now()) then return end
			if coldPlan and i > 1 and isStarterName(e) and answered(t) then
				if fb.qAt[e.key] == t then fb.qAt[e.key] = q0 end
				return
			end
			fb.qAddr[e.key] = e.addr
			whisperKind(e.addr, "Q", unpack(BeaconsMod.qArgs())) -- (the fields of every question, 2.6.5 version included: Net.Beacons qArgs)
		end
		if i == 1 then send() else W.After((i - 1) * NETK.ROUND_STEP + math.random() * 0.3, send) end
	end
	return #picked
end

-- The drivers we heard directly in the last 30 min, latest first, as names for a K (not
-- `except`, not ourselves, not hidden), fitting one message.
local function gossipNames(except)
	if W.RINGS_ON then return W.Mod("Net.Rings").names(except) end -- rings
	local t, me, rs, list = now(), myKey(), W.RulesetSure(), {} -- (2.9.6: never a guess)
	if rs == "" then rs = nil end
	for key, e in pairs(fb.direct) do
		if t - e.at > NETK.GOSSIP_FRESH then
			fb.direct[key] = nil
		elseif key ~= except and key ~= me and not W.IsHidden(key) and goodName(e.name)
			and not (rs and e.ruleset and e.ruleset ~= "" and e.ruleset ~= rs) then
			list[#list + 1] = { key = key, name = goodName(e.name), at = e.at }
		end
	end
	table.sort(list, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	-- (with few drivers live, up to 4 seen in the last 24 h follow,
	-- each as "Name Surname:minutes" since last heard; old clients skip those names)
	if #list < NETK.GOSSIP_LIVE_MIN then
		local stamp, old, have = num(call(time)) or 0, {}, {}
		for _, e in ipairs(list) do have[e.key] = true end
		for key, sd in pairs(seenList()) do
			local at = type(sd) == "table" and W.SeenHere(sd) and num(sd.at)
			local name = at and goodName(sd.name)
			if name and not have[key] and key ~= except and key ~= me and not sd.unlisted and not W.IsHidden(key)
				and stamp - at >= 0 and stamp - at < 86400 then
				old[#old + 1] = { key = key, name = name, age = math.floor((stamp - at) / 60) }
			end
		end
		table.sort(old, function(a, b)
			if a.age ~= b.age then return a.age < b.age end
			return a.key < b.key
		end)
		for i = 1, math.min(#old, NETK.GOSSIP_SEEN) do
			list[#list + 1] = { key = old[i].key, name = old[i].name .. ":" .. old[i].age, at = -1 }
		end
	end
	local names, size = {}, #W.Encode("K")
	for _, e in ipairs(list) do
		if #names >= NETK.GOSSIP_NAMES or size + 1 + #e.name > NETK.MAX_BYTES then break end
		names[#names + 1] = e.name
		size = size + 1 + #e.name
	end
	return names
end

---------------------------------------------------------------------------
-- The founders' directory (founder clients only)
---------------------------------------------------------------------------
-- Drivers announce themselves to the founders (below), so a founder's client learns every
-- Wuber driver of its ruleset directly. It keeps each driver it confirmed itself (his own D,
-- same faction, a real version, not opted out of the starter list) in W.db.directory
-- [key] = { name, lastSeen = time(), dest, ruleset }: 30 days, 300 at most. Anyone who
-- whispers a founder a Q gets a K of up to 8 of those names (latest seen first, rotating so
-- different askers get different names). The usual K rules hold for the asker: a name is
-- shown only once that driver answers with his own D.
-- Only names worth asking are passed on: a driver still listed from their own D, or heard in the last NETK.DIRECTORY_FRESH seconds (an open driver announces
-- herself every NETK.ANNOUNCE_EVERY, and a founder's client asks her before her row lapses), who has not said she closed
-- since (her X) and whose whisper from here did not bounce. The directory keeps its 30 days and 300 names; before, the
-- rotation handed every asker eight of them whatever their age (a real founder's held 53, 45 of them last heard over a day
-- before), and each of those names cost the asker a whisper that came back "No player named".

function W.AmFounder() return W.IsFounder(myKey()) end
local amFounder = W.AmFounder
do
NETK.DIRECTORY_KEEP = 30 * 86400
NETK.DIRECTORY_MAX = 300
NETK.DIRECTORY_FRESH = 600 -- an unlisted directory name goes into a K only when its driver was heard this recently (seconds)
local dirCursor = 0
local dirGone = {} -- key -> true: she said X (closed) after her last D; nothing is saved

local function directory()
	local d0 = db()
	if type(d0.directory) ~= "table" then d0.directory = {} end
	return d0.directory
end

-- Forgets entries older than 30 days and the oldest past 300. Returns the count left.
function W.PruneDirectory()
	local list, stamp, n = directory(), num(call(time)) or 0, 0
	for key, e in pairs(list) do
		local at = type(e) == "table" and num(e.lastSeen) or nil
		if type(key) ~= "string" or not at or stamp - at > NETK.DIRECTORY_KEEP or at > stamp + 86400 then
			list[key] = nil
		else
			n = n + 1
		end
	end
	while n > NETK.DIRECTORY_MAX do
		local oldKey, oldAt
		for key, e in pairs(list) do
			if not oldAt or e.lastSeen < oldAt or (e.lastSeen == oldAt and key < oldKey) then oldKey, oldAt = key, e.lastSeen end
		end
		list[oldKey] = nil
		n = n - 1
	end
	return n
end

BeaconsMod.noteDirectory = function(key, name, d)
	if not amFounder() or W.CREATOR[key] then return end
	local list = directory()
	if d.unlisted then
		list[key] = nil -- opted out: never passed on
		return
	end
	name = goodName(name)
	if not name then return end
	local e = list[key]
	local isNew = type(e) ~= "table"
	if isNew then e = {} end
	e.name, e.lastSeen, e.dest, e.ruleset = name, num(call(time)) or 0, d.dest, d.ruleset
	list[key] = e
	dirGone[key] = nil
	if isNew then W.PruneDirectory() end
end

-- Net.Inbox, a driver's own X: she closed, so a founder's client stops passing her name on until her next D.
function Mod.directoryGone(key)
	if key and amFounder() then dirGone[key] = true end
end

-- Up to 8 directory names for a K to `except` (not them, not us, not hidden, our ruleset; only drivers this client still
-- lists from their own D, or heard in the last NETK.DIRECTORY_FRESH seconds, who have not closed or bounced since), the
-- latest seen first, the window moving on by 8 at every call. (A listed driver's row lasts 660 s and is asked about at
-- 570 s: an answer later than 30 s would else drop an open driver from the names for that while.)
function W.DirectoryNames(except)
	W.PruneDirectory()
	local rs, me, all = W.Ruleset(), myKey(), {}
	local stamp, t = num(call(time)) or 0, now()
	for key, e in pairs(directory()) do
		local d = W.drivers[key]
		if type(e) == "table" and key ~= except and key ~= me and not W.IsHidden(key) and goodName(e.name)
			and (not e.ruleset or e.ruleset == "" or not rs or rs == "" or e.ruleset == rs)
			and ((d and not d.told) or stamp - (num(e.lastSeen) or 0) <= NETK.DIRECTORY_FRESH)
			and not dirGone[key] and not BaseMod.away(key, t) then
			all[#all + 1] = { key = key, name = goodName(e.name), at = num(e.lastSeen) or 0 }
		end
	end
	table.sort(all, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	local names, size = {}, #W.Encode("K")
	local n = #all
	if n == 0 then return names end
	local start = dirCursor % n
	for i = 0, math.min(n, NETK.GOSSIP_NAMES) - 1 do
		local e = all[(start + i) % n + 1]
		if size + 1 + #e.name > NETK.MAX_BYTES then break end
		names[#names + 1] = e.name
		size = size + 1 + #e.name
	end
	dirCursor = dirCursor + #names
	return names
end
end -- the directory

-- What a peer holds already: the names our Ks to her carried (noted when a K leaves, so one given up on a full outbox does
-- not count) and the names of her own Ks to us. A K of nothing but such names tells her nothing: a client of any version
-- skips a name it knows, and a name it could not confirm it would only ask once more. Such a K is not sent, so on a busy
-- driver the Ks that do go are the ones somebody can use. After GOSSIP_TOLD_KEEP a name counts as new to her again (that is
-- how long a client leaves a name alone that did not answer).
local held = { told = {}, heard = {} } -- [peer key] = { [name key] = when }
local function nameKey(name)
	name = tostring(name or "")
	return W.Key(goodName(name:match("^(.-):%d+$") or name)) -- ("Name Surname:minutes": the name)
end
local function noteNames(map, key, names, t)
	if not key then return end
	local row = map[key]
	for i = 1, math.min(#names, NETK.GOSSIP_NAMES) do
		local k = nameKey(names[i])
		if k then
			if not row then
				row = {}
				map[key] = row
			end
			row[k] = t
		end
	end
end
local function newsFor(key, names, t)
	local told, heard = held.told[key], held.heard[key]
	for _, name in ipairs(names) do
		local k = nameKey(name)
		if k then
			local a, b = told and told[k], heard and heard[k]
			if not ((a and t - a < NETK.GOSSIP_TOLD_KEEP) or (b and t - b < NETK.GOSSIP_TOLD_KEEP)) then return true end
		end
	end
	return false
end
local function pruneHeld(t)
	for _, map in pairs(held) do
		for key, row in pairs(map) do
			for k, at in pairs(row) do
				if t - at >= NETK.GOSSIP_TOLD_KEEP then row[k] = nil end
			end
			if not next(row) then map[key] = nil end
		end
	end
end
TransportMod.namesLeft = function(key, text)
	local kind, _, f = W.Decode(text)
	if kind == "K" and type(f) == "table" then noteNames(held.told, key, f, now()) end
end
Mod.held = held -- (read by the tests)

-- After any Wuber whisper from a peer: our K to them, if we have names she does not hold yet and haven't
-- looked at what to tell her in 10 min (6 Ks a minute at most; 12 on a founder's client), a moment later. A
-- founder answers a Q with names from the directory.
local function maybeGossip(addr, key, kind, f)
	-- (2.6.5) a table question (a list question that says its version) is answered by an open driver with her table, which
	-- names the other open drivers: no names (K) go with it. Any other question gets the names as before, also one that says
	-- its version: an asker whose own lists are off (the switches, a /reload after the update, the pause after malformed lists)
	-- never asks for a table, and her names come only this way. A player who is not driving still answers with names.
	-- While my lists are off (the switches, or the pause after malformed lists) no table goes: the names go as before.
	local tables = false
	if W.RINGS_ON then tables = W.Mod("Net.RingList").on() == true end -- rings
	if W.RINGS_ON and tables and kind == "Q" and type(f) == "table" and W.Mod("Net.RingList").turnQ(f) and W.DriverBeacon and W.DriverBeacon() then return end -- rings
	local t = now()
	if W.RINGS_ON and tables and not amFounder() and W.Mod("Net.Rings").namesKnown(key, kind, f) then return end -- rings
	local last = fb.kSentTo[key]
	if last and t - last < NETK.GOSSIP_PEER_GAP then return end
	local founderQ = kind == "Q" and amFounder()
	local names = founderQ and W.DirectoryNames(key) or gossipNames(key)
	if #names == 0 and founderQ then names = gossipNames(key) end
	if #names == 0 then return end
	if not newsFor(key, names, t) then
		fb.kSentTo[key] = t -- nothing new for her: looked at again when the gap is over, and no K counted
		return
	end
	if capLeft(fb.kSent, t, amFounder() and NETK.GOSSIP_CAP * 2 or NETK.GOSSIP_CAP) <= 0 then return end
	if TransportMod.kRoom and not TransportMod.kRoom() then return end
	fb.kSentTo[key] = t
	fb.kSent[#fb.kSent + 1] = t
	W.After(0.5 + math.random() * 1.5, function()
		if TransportMod.kRoom and not TransportMod.kRoom() then return end
		local fresh = founderQ and names or gossipNames(key)
		if #fresh > 0 and newsFor(key, fresh, now()) then W.SendTo(addr, "K", unpack(fresh)) end
	end)
end

-- K: names of drivers (whisper only, from any Wuber user). Unknown good names become
-- unconfirmed (asked soon; listed only when they answer with their own D).
-- A name passed on as "seen N minutes ago" (releases up to 2.6.3 add up to four of them to a K) is a driver the peer knows
-- and has NOT heard in the last half hour, though it asks her every few minutes: she has almost always logged off, and a
-- question to her comes back "No player named". Real traffic (11 December 2026, counts only): a name passed on with N of
-- 30 or more was 18 times as often a player whose whisper bounced as an open driver, a name with N under 15 was 14 times
-- as often an open driver, and every open driver was also passed on as heard just now. So a name of NETK.GOSSIP_AGED_ASK
-- minutes or more is not taken on that word (a younger one is: a peer who has just logged in knows her drivers only that
-- way), and neither is any "seen N minutes ago" name whose whisper from here bounced (fb.bounced: until she is heard herself).
-- A seen driver counts as known only while he is inside the kept 40 (AUD-36).
function W.IsKeptKnown(key)
	if not seenList()[key] then return false end
	for _, e in ipairs(W.KnownDrivers()) do
		if e.key == key then return not e.unconfirmed end
	end
	return false
end

local function heardGossip(key, f, allowSelf, source)
	local t, me = now(), myKey()
	local rs, seen = W.RulesetSure(), seenList() -- (2.9.6: never a guess: a name is left out only on what I know)
	if rs == "" then rs = nil end
	noteNames(held.heard, key, f, t) -- (she holds these: our K need not tell her)
	local cap = W.IsFounder(me) and NETK.UNCONFIRMED_FOUNDER or NETK.UNCONFIRMED_MAX
	local n, theirs = 0, 0
	for _, u in pairs(fb.unconfirmed) do
		n = n + 1
		if u.from == key then theirs = theirs + 1 end
	end
	-- One player's names wait in at most as many places as one K has names, so the names of others always find room (a K comes
	-- once in ten minutes from one player, and its names are asked and gone by then). A founder's directory is larger.
	local room = W.CREATOR[key] and cap or NETK.GOSSIP_NAMES
	-- (3.0.3, the memory and CPU hotfix) Whether I know a driver: listed now, among the drivers this client may ask, or a contact. The
	-- two lists are long to make (every saved driver, trip and starter name, sorted) and a busy driver hears a K every two seconds: they
	-- are made when a name's fate hangs on them (hangs, below), once a K at most. Nearly every name is listed, waiting or too old already.
	local lists
	local function isKnown(k)
		if W.drivers[k] then return true end
		if not lists then
			lists = {}
			for _, e in ipairs(W.KnownDrivers()) do
				if not e.unconfirmed then lists[e.key] = true end
			end
			for _, e in ipairs(W.Contacts()) do lists[e.key] = true end
		end
		return lists[k] == true
	end
	local added = 0
	for i = 1, math.min(#f, NETK.GOSSIP_NAMES) do
		-- "Name Surname:minutes": a driver the peer saw that long ago
		local raw, age = f[i], nil
		local base, mins = tostring(raw or ""):match("^(.-):(%d+)$")
		if base then raw, age = base, math.min(1440, tonumber(mins) or 1440) end
		local name = goodName(raw)
		local k = name and W.Key(name)
		local rej = k and fb.rejected[k]
		local stale = age ~= nil and k ~= nil and (age >= NETK.GOSSIP_AGED_ASK or fb.bounced[k] ~= nil)
		-- 2.6.5: a driver we know whose last Q from us went unanswered (the rounds leave her alone for 5 min), named in a
		-- whispered K as seen lately (no age: a 2.6.3/2.6.4 K), is asked at once, a founder too (the 12 Dec steps: a rider with
		-- no channel ignored seven lists naming its last driver, a founder on that back-off). The confirm round asks her,
		-- Q_GAP apart; only her own D lists her. One never asked, or answered, is the rounds' business as before.
		local q, a = k and fb.qAt[k], k and fb.answeredAt[k]
		local mayWait = k and not stale and not fb.unconfirmed[k] and not (rej and t - rej < NETK.GOSSIP_FRESH) and n < cap and theirs < room
		local unanswered = k and not allowSelf and (not age or age <= NETK.K_SEEN_FRESH) and q ~= nil and not (a and a >= q)
		local mayAsk = k and not W.drivers[k] and (unanswered or allowSelf and (k == key or not age))
		local hangs = mayWait or mayAsk -- (else nothing below is done, known or not)
		local known = hangs and isKnown(k)
		local seenLately = known and unanswered
		local sd = k and seen[k]
		local srs = type(sd) == "table" and sd.ruleset or nil
		local wrongRuleset = rs ~= nil and srs ~= nil and srs ~= "" and srs ~= rs
		if hangs and k ~= me and (allowSelf or k ~= key) and not (W.CREATOR[k] and not (allowSelf and k == key) and not seenLately)
			and not W.IsHidden(k) and not wrongRuleset then
			if not known then
				if mayWait then
					fb.unconfirmed[k] = { key = k, name = name, at = t, from = key, tries = 0, age = age or 0 }
					if W.FindLog then W.FindLog.Hint(k, source or (W.CREATOR[key] and "directory" or "gossip")) end
					n, theirs, added = n + 1, theirs + 1, added + 1
				end
			elseif mayAsk then
				fb.routeHeard[k] = t
				if W.FindLog then W.FindLog.Hint(k, source or (W.CREATOR[key] and "directory" or "gossip")) end
				added = added + 1
			end
		end
	end
	if added > 0 and not round.confirmAt then round.confirmAt = t + 3 + math.random() * 2 end
end

local function uiShown()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

---------------------------------------------------------------------------
-- The map look (3.0.0)
---------------------------------------------------------------------------
-- The pins on the world map are the driver list, but only an open Wuber window looked for drivers: who opened the map alone waited for the
-- next small round (NETK.CLOSED_EVERY), and the rows ran out (NETK.DRIVER_TTL) while the map was open. Now a map with the pins on that has
-- been open for NETK.MAP_OPEN s, over a list that is empty or old, looks for NETK.MAP_LOOK s at most, or until NETK.MAP_READ s after the
-- first table came. Far more players open the map than the window, and a driver can only say so much in a minute, so it takes much less:
--   the channel name, to listen: for NETK.MAP_HEAR s before anything is asked, or NETK.MAP_LISTEN s when nobody at all is heard (then it
--   asks on the name as well). When another rider is heard asking there, before or after that, it only listens: drivers can answer
--   only so many, and those answers are for the riders with a window open. Joining costs nobody anything, asking does (measured, 26 Dec
--   2026); what the drivers say on the name fills the map, more slowly. Every NETK.MAP_AGAIN s it looks for a quiet moment to ask one
--   driver (nor does a question that brought no table wait longer for the next, NETK.MAP_TRIES times);
--   else NETK.MAP_ASK table questions, the first to a driver known or just heard;
--   of the drivers a table names, only as many asked themselves as show that whispers get there (Net.Beacons NETK.REACH_MAP);
--   a whisper round only when nobody is listed after NETK.MAP_ALONE s.
-- Once for each opening of the map, and once in NETK.MAP_GAP s, the window's looks counted too. After it the map only keeps the channel
-- name, and every NETK.MAP_KEEP s one table question goes to one driver, so that the rows passed on by others don't run out.
-- People open the map all the time, in a fight and in a dungeon too: nothing starts there, on a ride, or for an open driver.
NETK.MAP_OPEN = 1    -- s
NETK.MAP_LOOK = 25   -- s
NETK.MAP_READ = 3    -- s
NETK.MAP_HEAR = 10   -- s (5 s missed one crowd in four, and the riders paid for it)
NETK.MAP_CROWD = 30  -- s without a question from another rider before the map asks
NETK.MAP_AGAIN = 15  -- s
NETK.MAP_TRIES = 3   -- questions without a table before the next waits NETK.MAP_KEEP s
NETK.MAP_LISTEN = 5  -- s
NETK.MAP_ASK = 3
NETK.MAP_ALONE = 9   -- s
NETK.MAP_GAP = 60    -- s
NETK.MAP_KEEP = 110  -- s (a passed-on row lives 150 s: ROW_LIFE of the rider's ring part)
NETK.MAP_KEEP_FOR = 8 -- s such a question has for its answer
NETK.MAP_FRESH = 3   -- so many open drivers heard within NETK.MAP_GAP s: the list is fresh
local map = { windowAt = -1000, lookAt = -1000, untilAt = nil, keepAt = nil, keepTill = nil, looked = false, left = 0, tries = 0, ready = false, crowd = false }

-- For how many seconds the world map has been open with Wuber's pins on, or nil. Nil too without the file that asks on the channel
-- (updated from a very old Wuber, and only /reload typed so far): then the map looks for nobody, as before.
local function mapOpenFor()
	local M = W.Map
	if type(M) ~= "table" or type(M.OpenFor) ~= "function" or not W.Mod("Net.ChannelSlots").ridersAsk then return nil end
	local fine, s = pcall(M.OpenFor)
	return fine and type(s) == "number" and s or nil
end

-- (hidden drivers have no pin)
local function listOld(t)
	local fresh, any = 0, false
	for key, d in pairs(W.drivers) do
		if d.state == "open" and not W.IsHidden(key) then
			any = true
			if t - (d.heard or 0) < NETK.MAP_GAP then fresh = fresh + 1 end
		end
	end
	if not any then return true end
	return W.Mod("Net.ChannelSlots").role() == nil and fresh < NETK.MAP_FRESH
end

local function crowd(t) return W.Mod("Net.ChannelSlots").ridersAsk(t - NETK.MAP_CROWD) end

-- When a driver's list last came, or nil.
local function tableAt()
	if W.RINGS_ON and W.Mod("Net.RingTurn").TT then return W.Mod("Net.RingTurn").TT.gotAt end -- rings
end

-- No table came since `from`: the next question goes soon.
local function mapNoTable(t, from)
	if (tableAt() or -1) >= from then map.tries = 0 return end
	map.tries = map.tries + 1
	if map.tries < NETK.MAP_TRIES then map.keepAt = t + NETK.MAP_AGAIN else map.tries = 0 end
end

-- Every second, before anything asks Mod.mapLooks or Mod.mapHolds.
local function mapStep(t)
	local open = mapOpenFor()
	if uiShown() then map.windowAt = t end
	if not open or beaconFor(nil) or W.net.cantSend or W.RideActive and W.RideActive() then
		map.untilAt, map.keepAt, map.keepTill, map.looked = nil, nil, nil, map.looked and open ~= nil
		return
	end
	if map.untilAt then
		local got = tableAt()
		if t >= map.untilAt or got and got >= map.lookAt and t - got >= NETK.MAP_READ then
			map.untilAt = nil
			if map.ready then mapNoTable(t, map.lookAt) end
		end
	end
	if map.untilAt and not map.ready and not map.crowd and t - map.lookAt >= (next(W.drivers) == nil and NETK.MAP_LISTEN or NETK.MAP_HEAR) then
		map.crowd = crowd(t)
		map.ready = not map.crowd
		if map.crowd then map.keepAt = t + NETK.MAP_AGAIN end
	elseif map.looked and not map.crowd and (map.ready or not map.untilAt) and crowd(t) then
		map.crowd, map.left = true, 0 -- (another rider asks now)
	end
	if map.keepTill and t >= map.keepTill then
		mapNoTable(t, map.keepTill - NETK.MAP_KEEP_FOR)
		map.keepTill = nil
	end
	if uiShown() then -- (the window looks: that is this opening's look as well)
		map.looked, map.untilAt, map.keepTill, map.keepAt = true, nil, nil, t + NETK.MAP_KEEP
		return
	end
	if map.untilAt or open < NETK.MAP_OPEN or W.InCombat() or W.InInstance() then return end
	if not map.looked then
		if t - math.max(map.lookAt, map.windowAt) < NETK.MAP_GAP or not listOld(t) then return end
		map.ready, map.crowd, map.tries = false, false, 0
		map.looked, map.lookAt, map.untilAt, map.keepAt, map.left = true, t, t + NETK.MAP_LOOK, t + NETK.MAP_KEEP, NETK.MAP_ASK
	elseif map.keepAt and t >= map.keepAt and crowd(t) then
		map.keepAt = t + NETK.MAP_AGAIN
	elseif map.keepAt and t >= map.keepAt then
		map.keepAt, map.keepTill, map.left, map.crowd = t + NETK.MAP_KEEP, t + NETK.MAP_KEEP_FOR, 1, false
	end
end

-- (nobody listed yet: no channel took the player in, or nobody there answered)
local function mapAlone(t)
	if not map.untilAt or map.crowd or map.rounded == map.lookAt or t - map.lookAt < NETK.MAP_ALONE or next(W.drivers) ~= nil then return false end
	map.rounded = map.lookAt
	return true
end

-- Whether the map has begun a look (the channel name is taken at once).
function Mod.mapBegun() return map.untilAt ~= nil end
-- Whether it asks drivers now, as an open window does; second: it only asks the one question that keeps its rows.
function Mod.mapLooks()
	if map.untilAt then return map.ready, false end
	return map.keepTill ~= nil, map.keepTill ~= nil
end
-- Whether the open map keeps the channel name (after its look).
function Mod.mapHolds() return map.looked and mapOpenFor() ~= nil and beaconFor(nil) == nil end
-- Whether what this player looked at last is the map, not the window: then fewer questions go out (Net.Beacons Reach.askTold, the cold
-- ask's whispers in Net.ChannelSlots).
function Mod.mapOnly() return map.lookAt > map.windowAt and not uiShown() end
-- Whether it only listens, as others were heard asking.
function Mod.mapListens() return map.crowd or map.untilAt ~= nil and not map.ready end
-- Whether the map may ask on the channel now (Net.ChannelSlots, the cold ask), and may ask one more driver for a table; spent: it did.
function Mod.mapAsks()
	return map.untilAt ~= nil and map.ready and not map.crowd and now() - map.lookAt >= NETK.MAP_LISTEN and next(W.drivers) == nil and not W.AskingDrivers()
end
function Mod.mapMay(spent)
	if not Mod.mapOnly() then return true end
	if spent then map.left = map.left - 1 end
	return map.left > 0
end
-- When the map last looked (a window opened right after it goes on with the same look: the ring part that opens it asks this).
function Mod.mapLookAt() return map.lookAt end

-- Which places the rider looks at is the screens' to say, through one call: UI.RiderPlaces() (UI.Kit) -> { picked = the place
-- her list is narrowed to, or nil; tiles = the places of "Where to?" { { place, served } }, open = the open drivers it counted;
-- both nil when it is not up }. Ring discovery used to read this out of the screens in a silent pcall: had a screen moved, riders
-- would just have found fewer drivers. So an answer that is missing, or in a shape the engine can't read, is an error that is seen
-- (once a session for each reason), and the old way goes on.
local placesSaid = {}
local function sayPlaces(why)
	why = tostring(why)
	if placesSaid[why] then return end
	placesSaid[why] = true
	W.Error("ring discovery", why)
end

-- The old way: the state table of UI.Kit (read only). One table, filled again each time (asked every second).
local OLD = {}
local function oldPlaces()
	OLD.picked, OLD.tiles, OLD.open = nil, nil, nil
	local ui = W.Mod("UI.Kit").ui
	if type(ui) ~= "table" then return end
	OLD.picked = type(ui.filter) == "table" and ui.filter.place or nil
	-- "Where to?" is up: no filter, not the driver list, not Advanced, its places kept and its view visible
	if ui.filter or ui.homeList or type(ui.whereTiles) ~= "table" or (W.Advanced and W.Advanced()) then return end
	local home = W.UI.state.screens.home
	local view = home and home.where
	local shown = view and (view.IsVisible or view.IsShown)
	if not shown then
		sayPlaces("\"Where to?\" showed its places, but its view is not where the old way looks for it")
	elseif shown(view) then
		OLD.tiles, OLD.open = ui.whereTiles, ui.whereOpen
	end
end

-- Why an answer can't be used, or nil when it can. The tiles are a page's own list, handed on as it is, so each one is looked at: an
-- empty list is fine, a gap in it or a tile without its place is not (that place would never be asked for, and nobody would know).
local function placesWrong(p)
	if type(p) ~= "table" then return "UI.RiderPlaces gave no answer" end
	if p.picked ~= nil and type(p.picked) ~= "string" then return "UI.RiderPlaces: picked is not the name of a place" end
	if p.tiles == nil then return nil end
	if type(p.tiles) ~= "table" then return "UI.RiderPlaces: tiles is not a list" end
	local n = 0
	for _ in pairs(p.tiles) do n = n + 1 end
	for i = 1, n do
		local tile = p.tiles[i]
		if type(tile) ~= "table" or type(tile.place) ~= "string" or tile.place == "" then
			return "UI.RiderPlaces: a tile without the name of its place, or a gap between the tiles"
		end
	end
	return nil
end

local function riderPlaces()
	local ask = type(W.UI) == "table" and W.UI.RiderPlaces or nil
	if ask then
		local ok, p = pcall(ask)
		local why = p
		if ok then why = placesWrong(p) end
		if ok and not why then return p end
		sayPlaces(why)
	elseif W.modules["UI.Kit"] then -- (a client without any screens has nobody who looks)
		sayPlaces("UI.RiderPlaces is missing")
	end
	local ok, err = pcall(oldPlaces)
	if not ok then sayPlaces(err) end
	return OLD
end

-- W.net.byWhisper, W.net.whisperOnly (see W.net).
local function health(t)
	local n = 0
	for _, d in pairs(W.drivers) do
		if d.via == "WHISPER" then n = n + 1 end
	end
	if W.RINGS_ON then n = n - W.Mod("Net.RingRider").whisperTold() end -- rings
	W.net.byWhisper = n
	local since = fb.joinedAt
	local quiet = since ~= nil and t - since >= 180 and (fb.chanOthersAt == nil or t - fb.chanOthersAt >= 180) and W.OnNetwork()
	local answered = false
	for _, a in pairs(fb.answeredAt) do
		if t - a < 180 then
			answered = true
			break
		end
	end
	W.net.whisperOnly = (quiet and answered) and true or false
	local u = 0
	for _ in pairs(fb.unconfirmed) do u = u + 1 end
	W.net.unconfirmed = u
end

-- Leaves and joins the channel again once a session (and at most once per REJOIN_GAP),
-- only when a rider's own channel question did not come back and nobody else was heard on the channel;
-- a client that has heard its own message or anyone else since it joined never leaves.
local function maybeRejoin(t)
	if W.net.rejoined or not W.OnNetwork() then return end
	if fb.pingHeld then return end -- (2.6.5 Net.ChannelSlots: the rider's Q never went on the channel, so no echo to judge by)
	local since = fb.joinedAt
	if not since then return end
	if fb.rejoinAt and t - fb.rejoinAt < NETK.REJOIN_GAP then return end
	if fb.chanOthersAt and t - fb.chanOthersAt < 300 then return end
	if (fb.echoAt and fb.echoAt >= since) or (fb.chanOthersAt and fb.chanOthersAt >= since) then return end
	local isRider = not (W.DriverBeacon and W.DriverBeacon())
	local pingAt = fb.pingAt
	if not (isRider and pingAt and pingAt >= since and t - pingAt >= NETK.SILENT_AFTER) then return end
	if W.InCombat() or type(LeaveChannelByName) ~= "function" then return end
	-- (Net.Base rejoin: the one channel repair at a time; it writes the find log's "rejoin isolated", leaves, and joins
	-- again 3 s later. False while another repair runs or at the session's cap: the next second looks again.)
	if not BaseMod.rejoin("isolated", 0) then return end
	W.net.rejoined = true
	fb.rejoinAt = t
end

local function pruneFallback(t)
	local function older(map, age)
		for k, v in pairs(map) do
			local at = type(v) == "table" and v.at or v
			if type(at) ~= "number" or t - at > age then map[k] = nil end
		end
	end
	older(fb.chanHeard, 600)
	older(fb.whispered, 60)
	older(fb.proofOut, 60)
	older(fb.proofWas, 60)
	older(fb.qAt, 1800)
	older(fb.answeredAt, 1800)
	older(fb.lastBeacon, 330)
	older(fb.prices, NETK.PRICE_KEEP)
	older(fb.hourPrices, NETK.PRICE_KEEP)
	older(fb.replyAt, 60)
	older(fb.booked, NETK.BOOKED_FOR or 600) -- booked() only clears the one it is asked about
	older(fb.ended or {}, NETK.BOOKED_FOR or 600) -- (when that ride ended: of no use once its booking is gone)
	for k in pairs(fb.qAddr) do -- only read while its Q is within RIDER_KEEP (Bounty, Rides)
		local q = fb.qAt[k]
		if not q or t - q > (NETK.RIDER_KEEP or 330) then fb.qAddr[k] = nil end
	end
	older(fb.riders, 330) -- (RIDER_KEEP) a client that never drives would keep every asker
	older(fb.kSentTo, NETK.GOSSIP_PEER_GAP)
	pruneHeld(t)
	older(fb.rejected, NETK.GOSSIP_FRESH)
	for k in pairs(fb.saidOther or {}) do if not fb.rejected[k] then fb.saidOther[k] = nil end end -- (Net.Beacons otherType)
	for k in pairs(fb.saidWrong or {}) do if not fb.rejected[k] then fb.saidWrong[k] = nil end end -- (Net.Beacons saysMine)
	if fb.reachPingAt then older(fb.reachPingAt, NETK.REACH_PING_GAP or 1800) end
	older(fb.direct, NETK.GOSSIP_FRESH)
	older(fb.routeHeard, NETK.ADVERT_FRESH)
	older(fb.bounced, NETK.BOUNCE_KEEP)
	older(fb.bounceAt, NETK.BOUNCE_KEEP)
	older(fb.unreached, NETK.BOUNCE_KEEP)
	for k, until_ in pairs(fb.offlineUntil) do
		if t >= until_ then fb.offlineUntil[k] = nil end
	end
	for k, u in pairs(fb.unconfirmed) do
		local q = fb.qAt[k]
		if (u.tries or 0) >= NETK.UNCONFIRMED_TRIES and q and t - q > 20 then -- no D within 20 s
			fb.unconfirmed[k] = nil
			fb.rejected[k] = t
		elseif t - u.at > NETK.GOSSIP_FRESH then
			fb.unconfirmed[k] = nil
		end
	end
end

local keepAlive -- (below: it sends with sendMentionQ)

-- Every second: the rounds (10 s after login; when the window opens; every 60 s while it is
-- open, every 5 min while closed; unconfirmed names a few seconds after a K), the health
-- figures and the rejoin check.
local function tickWhisper()
	local t = now()
	round.loginAt = round.loginAt or t
	W.Safe("map look", mapStep, t)
	local shown = uiShown()
	local wasLoginDone = round.loginDone
	if not round.loginDone then
		-- (with the window open the first round goes at once)
		if t - round.loginAt >= 10 or (shown and t - round.loginAt >= 1.5) then
			round.loginDone = true
			W.WhisperRound("full")
		end
	elseif shown and (not round.shown or t - round.lastFull >= NETK.OPEN_EVERY) then
		if not round.shown and t - round.lastOpen > NETK.OPEN_BURST_GAP then
			W.WhisperRound("full", false, true)
		else
			W.WhisperRound("full")
		end
	elseif not shown and mapAlone(t) then
		W.WhisperRound("full")
	elseif not shown and t - round.lastCore >= NETK.CLOSED_EVERY then
		W.WhisperRound("core")
	elseif round.confirmAt and t >= round.confirmAt then
		round.confirmAt = nil
		if shown or not Mod.mapHolds() or next(W.drivers) == nil then W.WhisperRound("confirm") end -- (3.0.0: the map has its pins: no more questions)
	end
	W.Safe("place picked", Mod.placePicked, t, shown)
	-- (2.6.5: no forced whisper round 75 s after a channel ping nobody answered: a rider with the window open asks open
	-- drivers in turn, and the rounds of the window and the login go on as before)
	if wasLoginDone then round.shown = shown end
	health(t)
	maybeRejoin(t)
	if t >= (round.keepAt or 0) then
		round.keepAt = t + NETK.KEEP_LOOK
		keepAlive(t)
	end
	if t >= round.pruneAt then
		round.pruneAt = t + 15
		pruneFallback(t)
	end
end

---------------------------------------------------------------------------
-- Drivers announce themselves to the founders
---------------------------------------------------------------------------
-- A driver (Wuber's own driver mode or a provider) whispers his D to each founder character
-- when he goes online and every 15 min while online, so founder clients learn every driver
-- of the ruleset (their directory, above) and can pass the names on. Only on the founders'
-- ruleset; not to a founder known to be offline ("No player named": 30 min back-off); not
-- from a founder's own client (founders are everyone's seeds anyway); at most 4 a round.

do
NETK.ANNOUNCE_EVERY = 900
NETK.ANNOUNCE_MAX = 4
local announce = { online = false, nextAt = 0 }

local function tickAnnounce(b)
	local t = now()
	if not b then
		announce.online = false
		return
	end
	if announce.online and t < announce.nextAt then return end
	announce.online, announce.nextAt = true, t + NETK.ANNOUNCE_EVERY
	if W.net.cantSend or amFounder() or not W.OnFounderRuleset() then return end
	local sent = 0
	for _, fname in ipairs(W.SEED_FOUNDERS) do
		local key = W.Key(fname)
		local off = key and BaseMod.away(key, t)
		local last = key and fb.announceAt[key]
		if key and key ~= myKey() and not off and not (last and t - last < NETK.ANNOUNCE_EVERY - 5)
			and sent < NETK.ANNOUNCE_MAX then
			sent = sent + 1
			fb.announceAt[key] = t
			W.After(0.2 + sent * 0.7, function()
				if BaseMod.away(key, now()) then return end
				local nb = beaconFor(key)
				if nb then whisperBeacon(goodName(fname) or fname, nb) end
			end)
		end
	end
end
W.TickAnnounce = tickAnnounce
end -- announces

-- One hidden Q to a name that mentioned Wuber in public chat (Net.Outreach decides who and when and
-- re-checks its rules just before): it counts against the normal whispered-Q cap, like a round's Q.
local function sendMentionQ(key, addr)
	local t = now()
	if capLeft(fb.qSent, t, NETK.Q_CAP, 70) <= 0 then return false end
	fb.qSent[#fb.qSent + 1] = t
	fb.qAt[key] = t
	fb.qAddr[key] = addr
	whisperKind(addr, "Q", unpack(BeaconsMod.qArgs())) -- (the fields of every question: Net.Beacons qArgs)
	return true
end

---------------------------------------------------------------------------
-- A driver heard only by whisper is asked once more before her row lapses
---------------------------------------------------------------------------
-- A driver listed from her own whispered D leaves the list NETK.DRIVER_TTL_WHISPER (660 s) after it (W.ExpireDrivers), and
-- nothing made sure she was asked again before that: a founder's client hears each driver's announce only every 15 min, a
-- closed window asks at most every 10 min in rounds that come every 5, a round can be full. So a driver who was open all
-- along dropped off at 11 min and came back at the next answer or announce, minutes later. Now, NETK.KEEP_ASK seconds
-- before such a row would lapse, she is asked ONE plain Q (the same three fields as any whispered Q, inside the same
-- per-minute cap and booked like one, so no round asks her again on top), if her row matters to somebody now: the window
-- is open, she is a favourite or at a watched place, or this is a founder's client. An open driver answers with her D and
-- stays; a closed one does not answer, and her row lapses when it always did: no row lives longer than before unless the
-- driver herself said she is open. A ring member (her row is the ring's) and a row told by another driver are not asked.
-- (2.9.20) While the window is open, a favourite who was heard on the channel is asked in the same way, before
-- the row lapses: a channel left behind, or a D that did not come, else left them to what other drivers' tables say.
NETK.KEEP_ASK = 90
NETK.KEEP_LOOK = 5 -- seconds between two looks for such rows
keepAlive = function(t)
	if not W.db or W.net.cantSend or (W.RideActive and W.RideActive()) then return end
	local ttl = NETK.DRIVER_TTL_WHISPER
	local due, lapsed = {}, nil
	if W.RINGS_ON then lapsed = uiShown() and W.Mod("Net.Rings").lapsed end -- rings
	for key, d in pairs(W.drivers) do
		local at = d.whisperAt
		if at and d.via == "WHISPER" and not d.told and t - at >= ttl - NETK.KEEP_ASK and t - at <= ttl
			and t - (d.heard or 0) >= ttl - NETK.KEEP_ASK then
			local q = fb.qAt[key]
			if not (q and q >= at) and not BaseMod.away(key, t) then due[#due + 1] = d end
		elseif lapsed and not d.told and d.via ~= "WHISPER" and d.heard and W.IsFav(key) and lapsed(d, t + NETK.KEEP_ASK) then
			local q = fb.qAt[key]
			if not (q and q >= d.heard) and not BaseMod.away(key, t) then due[#due + 1] = d end
		end
	end
	if #due == 0 then return end
	table.sort(due, function(a, b)
		local x, y = a.whisperAt or 0, b.whisperAt or 0 -- (those of the channel first)
		if x ~= y then return x < y end
		return a.key < b.key
	end)
	local looking, founder = uiShown(), amFounder()
	local sent = 0
	for _, d in ipairs(due) do
		if sent >= 2 then break end
		local matters = looking or founder or (db().favs[d.key] and W.FavHere(d.key))
			or (W.IsWatched and d.dest and W.IsWatched(d.dest) == true)
		local member = false
		if W.RINGS_ON then member = W.Mod("Net.Rings").ttl(d) ~= nil end -- rings
		local addr = address(d.addr or d.name)
		if matters and not member and addr then
			if not sendMentionQ(d.key, addr) then break end -- (the minute's questions are used up: the next look tries again)
			sent = sent + 1
		end
	end
end

-- (3.0.0) The rider picks a place: who took them somewhere today and is not heard on a channel of ours is asked once more. They may have
-- opened, or changed their price, since the last question, and nobody else might say so for minutes.
function Mod.placePicked(t, shown)
	local p = shown and riderPlaces() or nil
	local place = p and (p.picked or p.chosen) or nil
	if place == round.place then return end
	round.place = place
	if not place or W.net.cantSend or (W.RideActive and W.RideActive()) then return end
	local sent = 0
	for _, e in ipairs(W.KnownDrivers()) do
		if sent >= NETK.RODE_ASK then break end
		local d, q = W.drivers[e.key], fb.qAt[e.key]
		if e.rode and e.addr and not (d and not d.told and d.via ~= "WHISPER") and not (q and t - q < NETK.RODE_GAP) and not BaseMod.away(e.key, t) then
			if not sendMentionQ(e.key, e.addr) then break end
			sent = sent + 1
		end
	end
end

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.capLeft, Mod.goodName, Mod.heardGossip, Mod.maybeGossip, Mod.rememberPeer, Mod.round = capLeft, goodName, heardGossip, maybeGossip, rememberPeer, round
Mod.keepAlive = keepAlive
Mod.riderPlaces = riderPlaces -- (ring discovery: which places the rider looks at)
Mod.sendMentionQ = sendMentionQ
Mod.gossipNames = gossipNames -- (Net.GroupRoute: the names of its K)
Mod.tickWhisper = tickWhisper
Mod.loadHelperList = loadHelperList
