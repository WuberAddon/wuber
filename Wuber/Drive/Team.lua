-- Module: Drive.Team
-- Purpose: Crew windows on the WUBERT prefix (was Drive_Team.lua).
-- API: W.Drive, DR.TPREFIX, DR.TPROTO, DR.comm, DR.offers, DR.pendingOffers, DR.FlushComm,
--   DR.WantedBy (3.0.0: the driver in my group whose clicker I am, though I have not said Yes yet),
--   DR.CommBacklog, DR.Send, DR.Whisper, DR.Do, DR.Hello, DR.SyncStates, DR.StationsWire,
--   DR.SendConfig, DR.SendService, DR.SendBlocklist, DR.SendCrew, DR.CrewList, DR.SyncAnswerer,
--   DR.SyncOut, DR.SyncNow, DR.OfferCrew, DR.AnswerOffer, DR.RemoveCrew, DR.LeaveCrew, DR.OnTeamAddon,
--   DR.GroupChannel, DR.OfferTick, DR.OFFERS, DR.KnownOffline, DR.KnownFriend (3.0.0), DR.Bounced (3.0.0), DR.CrewWhisper, DR.StartTeam, DR.SendState, DR.SendBulk, DR.CaptainToo, DR.KeepOwnConfig, DR.RestoreOwnConfig (a crew member's
--   own price, typed place, largest group, kick and whisper mode: kept aside in W.Char().crewOwn while the captain's
--   CFG rules, put back once on every way out of the crew)
-- Internals: (none)
-- Uses: (none)
-- Later: Drive.AutoReply (DR.ReplyHeard for RPL: an asker a crew window whispered), Drive.Leads (DR.Heard for HRD: a chat line a clicker on my own window heard), Drive.Danger (DR.DangerWire for HI field 11, DR.DangerHeard),
--   Drive.Raid (DR.RaidSync: the raid rows to a window that joins or reloads, and back to
--   an order keeper that reloads)
-- Events: listens On CHAT_MSG_ADDON, On GROUP_LEFT, login; fires DRIVE_CREW, DRIVE_OFFER, DRIVE_RAID, DRIVE_REMOVED,
--   DRIVE_STATIONS
-- Standalone: no
-- Test: tests/drive/team_test.lua
-- From: Drive_Team.lua 1-672 (Wuber 2.2.1)
--
-- Drive_Team: the crew's windows talk on the addon prefix WUBERT (Ritual Rides' Comm.lua).
--
-- Group facts (PARTY / RAID): `KIND~1~field~...`. A fact is something one window saw ("I
-- began the summon for Dan", "Dan paid 5g"); every window runs the same reducer over the same
-- facts (DR.Apply, Drive_Queue.lua), so all show the same queue.
--   HI  version, shards (-1), leader 0/1, needSync 0/1, ritual cooldown s, role L/H, class
--   CFG open, price, maxGroup, kick, whisperMode, dest    PAU 0/1
--       also: stations, mode, raid running, raidsum, raidclick, passphrase, clickers offline / crew on call, last ride,
--       take the next rider "1" (2.7.5, field 15), take turns "1" (2.9.1, field 16), WUBER HOUR (field 17),
--       a captain's window "1", when Open or Close was last clicked, when the price was last typed (3.0.0, fields 18 to 20:
--       DR.HeardSign); a window that does not know a field ignores it, a missing one is off
--   SVC service, keywords, caster|-     TPL kind, text
--   ASK ADD DROP GR THX HELP CAST name   END name, ok   PAID name, copper, m
--   BACK name, copper, t|- (3.0.0: gold paid before a summon that never came was handed back, t: by a trade just now; an older window skips it)
--   ST name, state, caster, paid, cashier, flags, station, price, rideId (2.3.0)
--   TURN name, the Warlock whose turn it is, seconds the rider has waited, station (3.0.0: "you summon them, do you know?")
--   BLK key, reason, date   UBL key
--   IOU (2.3.0 to 2.9: a raincheck; not read any more)
--   HRD name, kind i|l|p, text (2.6.3, what a clicker on my own window heard in chat; bulk lane, info only)
--   CU name (a caster's portal is up, said every 5 s in a crew of two Warlocks: mends a lost CAST)   END also: d "r", said again
--   STAY seconds (2.6.4, clicker asks to stay up to 120 s or 0 to cancel/leave)
--   HI also: place, map, mode, danger "level:seconds:zone" (2.3.0), ritual: a Warlock's "1" knows the summoning spell, "0" does not
--       ("": no Warlock, or not sure yet; an older Wuber sends none: DR.CantSummon goes by the level)
--   CRW name:L,name:H,name:P,...  (the captain's crew list; P = an "Add anyway" helper
--       without Wuber: never a rider, never trusted, never asked)
-- Whispers: TO service (crew offer), TY, TN, TL (left / removed); BH, BE belong to Drive_Bell.
--
-- Who is believed: who is speaking is always the event's sender, resolved against the group
-- roster (never a name in the payload). Group facts count only from a sender in my group AND
-- in my crew; CFG/PAU/SVC/TPL only from the group leader or the captain, and at the captain's own window only from a crew
-- window marked as their own (DR.SteerKey; so are BLK and UBL; an ASK counts from every crew window; what a ride costs, a PAID by
-- hand and DROP: DR.GoldKey; of a CFG the open sign also from any Warlock of the crew, the newest click: DR.HeardSign; an older Wuber's
-- only while it leads: DR.LeadOpen); HI from any group
-- member (to learn they run Wuber). Own token bucket: burst 8, +1/s, retry on 3; an answer of 11
-- (the game's chat lock, a boss fight) holds both lanes for 2 s and tries again, as Net.Transport does.
-- Two lanes: everything goes out before the bulk of a sync (the blocklist and the messages,
-- BULK_MAX at most, the oldest dropped first), so a rider's PAID, CAST, END or ST never waits
-- behind (or is dropped for) a sync. Nothing but bulk is ever dropped.

local _, W = ...
W.Module("Drive.Team", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str = W.Plain, W.Str

DR.TPREFIX = "WUBERT"
DR.TPROTO = 1
DR.comm = DR.comm or { sent = 0, failed = 0, heard = 0 }
DR.offers = DR.offers or {}          -- captain side: [key] = { name, at, state }
DR.pendingOffers = DR.pendingOffers or {} -- member side: [key] = { name, service, at, joined (they are in my crew since) }

local outbox = {} -- facts, config and whispers: in order, never dropped
local bulk = {}   -- a sync's blocklist and messages: after the outbox, capped
local tokens, lastFill = 8, 0
local MAX_BYTES = 250
local BULK_MAX = 50
-- The game's chat lock (a raid or boss fight) refuses every addon message with 11: "later", never a failure.
-- Both lanes are held (nothing counted, nothing dropped, the budget stays) and tried again, as in Net.Transport.
local CHAT_LOCKED = 11
local holdUntil = 0

local function groupChannel()
	if DR.InRaid and DR.InRaid() then return "RAID" end
	if W.InGroup() then return "PARTY" end
	return nil
end
DR.GroupChannel = groupChannel -- (Net.GroupRoute asks Team's own pick: RAID in a raid, else PARTY, else nil)

-- (3.0.0, for the log) a message's kind: CFG, TO...
local function kindOf(item) return item.text:match("^%u+") end

-- (2.9.15) A crew offer, a yes, a no or "you are out" the game did not take (answer 9 around a loading screen, a refusal) is tried
-- again, AGAIN seconds later. After the last try the captain hears that the offer did not go: it never "waits" for nothing.
local AGAIN = { 3, 10 }
local HOLD_MAX = 60 -- refused for longer than this (W.IsBlocked): dropped, nothing piles up; for less: all wait in line
local ASKS = { TO = true, TY = true, TN = true, TL = true }
local notSent -- (below the offers) what the captain hears

local function unsent(item)
	local kind = item.ch == "WHISPER" and item.text:match("^([^~]*)")
	if kind == "TO" and notSent then notSent(item.target) end
end

local function again(item)
	local kind = item.text:match("^([^~]*)")
	if not ASKS[kind] then return end
	item.tried = (item.tried or 0) + 1
	local wait = AGAIN[item.tried]
	if not wait then W.Log("crew.unsent", "given-up-after-3-tries", item.target, kindOf(item)) return unsent(item) end
	W.After(wait, function()
		local k = W.Key(item.target)
		local o = DR.offers[k]
		if kind == "TO" and not (o and o.state == "waiting") or kind == "TY" and DR.CaptainKey() ~= k then return end -- (no longer so)
		outbox[#outbox + 1] = item
		DR.FlushComm()
	end)
end

-- the game refuses the crew's messages just now: true when this one is given up, false when it waits
local function refused(item)
	local on, left = W.IsBlocked("comm")
	if left and left < HOLD_MAX then
		holdUntil = GetTime() + 2
		W.Log("crew.wait", "the-refusal-rests")
		return false
	end
	DR.comm.failed = DR.comm.failed + 1
	W.Log("crew.unsent", on and "the-game-refuses-crew-messages" or "call-failed", item.target, kindOf(item))
	unsent(item)
	return true
end

-- true when dealt with (sent or not sendable), false to try again later
local function transmit(item)
	local ch, target = item.ch, item.target
	if W.LabPrivate() and (ch ~= "WHISPER" or W.LabStranger(target)) then return true end -- (test builds only)
	if ch ~= "WHISPER" then
		ch = groupChannel()
		if not ch then W.Log("crew.unsent", "no-group", nil, kindOf(item)) return true end
	end
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
	if type(send) ~= "function" then return true end
	if W.IsBlocked("comm") then return refused(item) end
	local ok, result = W.Try("comm", send, DR.TPREFIX, item.text, ch, target)
	if not ok then return refused(item) end
	result = plain(result)
	DR.comm.last = result
	if result == CHAT_LOCKED then
		holdUntil = GetTime() + 2
		W.Log("crew.wait", "game-chat-lock")
		return false
	end
	if result == 3 then W.Log("crew.wait", "game-throttle") return false end
	if result == nil or result == 0 or result == true then
		DR.comm.sent = DR.comm.sent + 1
		if target then W.Log("crew.sent", kindOf(item), target) end
	else
		DR.comm.failed = DR.comm.failed + 1
		W.Log("crew.unsent", "game-code-" .. tostring(W.Num(result) or "other"), target, kindOf(item))
		if ch == "WHISPER" then again(item) end
	end
	return true
end

function DR.FlushComm()
	local now = GetTime()
	if now - lastFill >= 1 then
		tokens = math.min(8, tokens + math.floor(now - lastFill))
		lastFill = now
	end
	if now < holdUntil then return end -- (the chat lock: asked again by the next tick)
	while tokens > 0 and (#outbox > 0 or #bulk > 0) do
		local lane = #outbox > 0 and outbox or bulk
		if not transmit(lane[1]) then
			if GetTime() < holdUntil then return end -- (locked: the budget stays)
			tokens = 0
			return
		end
		local item = table.remove(lane, 1)
		tokens = tokens - 1
		if item.onSent then item.onSent(item) end
	end
end

-- How many messages could leave right now (what waits already taken off)
local function room() return math.min(8, tokens + math.floor(GetTime() - lastFill)) - #outbox end

-- (tests) how many items wait in each lane
function DR.CommBacklog() return #outbox, #bulk end

local function pack(kind, ...)
	local n = select("#", ...)
	local parts = { kind, tostring(DR.TPROTO) }
	for i = 1, n do
		local v = select(i, ...)
		parts[#parts + 1] = W.Clean(v == nil and "" or tostring(v), MAX_BYTES)
	end
	while #parts > 2 and parts[#parts] == "" do parts[#parts] = nil end
	local text = table.concat(parts, "~")
	if #text > MAX_BYTES then
		-- cut, never through a UTF-8 letter (W.Clean would turn the ~ separators into spaces)
		local cut = MAX_BYTES
		while cut > 0 do
			local b = text:byte(cut + 1)
			if not b or b < 128 or b >= 192 then break end
			cut = cut - 1
		end
		text = text:sub(1, cut)
	end
	return text
end

-- Kinds whose newer message makes a queued older one stale: it is replaced in place.
local URGENT = { CAST = true, END = true, CU = true }
local LATEST = { HI = true, CFG = true, SVC = true, PAU = true, CRW = true, STAY = true }

local function queue(item)
	local kind = item.ch ~= "WHISPER" and item.text:match("^([^~]*)") or nil
	if kind and LATEST[kind] then
		for i, old in ipairs(outbox) do
			if old.ch ~= "WHISPER" and old.text:match("^([^~]*)") == kind then
				outbox[i] = item
				DR.FlushComm()
				return
			end
		end
	elseif kind == "ST" then
		local who = item.text:match("^ST~%d+~([^~]*)")
		for i, old in ipairs(outbox) do
			if old.ch ~= "WHISPER" and old.text:match("^ST~%d+~([^~]*)") == who then
				-- a payment for this rider queued after the older state: the new state (which already
				-- counts it) goes behind the payment, or the other windows would add it a second time
				local behind = false
				for j = i + 1, #outbox do
					local p = outbox[j]
					if p.ch ~= "WHISPER" and p.text:match("^PAID~%d+~([^~]*)") == who then behind = true break end
				end
				if behind then
					table.remove(outbox, i)
					break
				end
				outbox[i] = item
				DR.FlushComm()
				return
			end
		end
	end
	-- two Warlocks: who casts on whom, and that it is over, goes ahead of a sync that waits (it can take ten seconds):
	-- only behind its own kind and behind what must come first for the same rider
	if kind and URGENT[kind] and #outbox > 0 and DR.Crewed and DR.Crewed() then
		local who = item.text:match("^%u+~%d+~([^~]*)")
		local at = 1
		for i, old in ipairs(outbox) do
			local k, name = old.text:match("^(%u+)~%d+~?([^~]*)")
			if old.ch ~= "WHISPER" and (URGENT[k] or (name == who and (k == "ADD" or k == "DROP" or k == "PAID" or k == "GR"))) then at = i + 1 end
		end
		table.insert(outbox, at, item)
		DR.FlushComm()
		return
	end
	outbox[#outbox + 1] = item
	DR.FlushComm()
end

-- Bulk (a sync): the same text queued once; over BULK_MAX the oldest bulk item goes (never a BLK or TPL).
local function queueBulk(item)
	for _, old in ipairs(bulk) do
		if old.text == item.text then return end
	end
	if #bulk >= BULK_MAX then
		W.Log("crew.unsent", "sync-queue-full")
		-- (r52 #6) the blocklist (BLK) and the messages (TPL) are never the ones dropped: the oldest of the
		-- rest (raids, states: the next sync sends them again) goes; a lane of nothing else drops
		-- the newcomer, unless that is a BLK or TPL (then the oldest BLK or TPL goes; the lane never passes BULK_MAX)
		local function keep(it) local k = it.text:sub(1, 4) return k == "BLK~" or k == "TPL~" end
		local at
		for i, it in ipairs(bulk) do
			if not keep(it) then at = i break end
		end
		if at then table.remove(bulk, at)
		elseif keep(item) then table.remove(bulk, 1) -- a lane of only BLK/TPL: the oldest of those goes, 50 is a cap
		else return end
	end
	bulk[#bulk + 1] = item
	DR.FlushComm()
end

-- A group fact to the crew windows (nothing out of a group).
function DR.Send(kind, ...)
	if not DR.on or not groupChannel() then return end
	queue({ text = pack(kind, ...) })
end

local function sendBulk(kind, ...)
	if not DR.on or not groupChannel() then return end
	queueBulk({ text = pack(kind, ...) })
end

-- A group fact on the low-priority bulk lane (a sync, e.g. the raid queue to a window that joins).
function DR.SendBulk(kind, ...) sendBulk(kind, ...) end

local meta -- set while a crew whisper is queued (crewWhisper): what to note when it leaves

-- One WUBERT addon whisper (crew offers, the alert character).
function DR.Whisper(target, kind, ...)
	if DR.Lock and DR.Lock() == "rr" then W.Log("crew.unsent", "other-addon-drives", target, kind) return false end
	target = str(target)
	if not target then return false end
	local m = meta
	queue({ text = pack(kind, ...), ch = "WHISPER", target = target, onSent = m and m.sent or nil, click = m and m.click })
	return true
end

-- A fact of my own: applied here, then told to the others (as text, so this window reads
-- exactly what the others read).
local function field(v)
	if v == nil then return nil end
	return W.Clean(tostring(v), MAX_BYTES)
end

function DR.Do(kind, a, b, c, d, e, f, g)
	a, b, c, d, e, f, g = field(a), field(b), field(c), field(d), field(e), field(f), field(g)
	if DR.Apply then DR.Apply(kind, W.myKey, a, b, c, d, e, f, g) end
	DR.Send(kind, a, b, c, d, e, f, g)
	if kind == "CAST" and DR.SayGaveWay then DR.SayGaveWay() end
end

---------------------------------------------------------------------------
-- Who is here
---------------------------------------------------------------------------

-- (2.9.9) A crew window older than 2.9.9 would take the name of a new place for
-- another station than its own: while one is here, a HI names the place as that copy reads it (W.PlaceWire), and a mate's word for where I stand is my place.
-- (3.0.0) So would one older than 3.0.0 on a client that is not in English, or at a second way into a dungeon (W.PlaceBefore).
local PLACES_VER, NAMES_VER = "2.9.9", "3.0.0"
local function olderCopyHere(ver)
	for _, peer in pairs(DR.peers) do
		if not W.VerAtLeast(peer.version, ver or PLACES_VER) then return true end
	end
	return false
end

-- My HI once more, 2 s from now, unless one goes out until then. It can wait: it leaves room for two others, so that no rider's row
-- comes a second later because of it (the game takes one message a second).
local function answerSoon()
	local at = DR.lastHi
	local function look()
		if DR.lastHi ~= at or not W.InGroup() then return end
		if room() >= 3 then DR.Hello() else W.After(1, look) end
	end
	W.After(2, look)
end

local ringSays -- (below the offers) my window's word when my captain follows me
function DR.Hello(needSync)
	DR.lastHi = GetTime()
	local lock = DR.IsWarlock and DR.IsWarlock()
	local cd = (lock and DR.RitualCooldown) and DR.RitualCooldown() or 0
	DR.lastCd = cd > 0
	local shards = lock and DR.Shards and DR.Shards() or nil
	DR.lastHiShards = shards
	-- 2.1: where I stand (stations) and "R" (the runner) / "r" (a summoner) while raid summons run
	local place, map
	if DR.PlaceOf then place, map = DR.PlaceOf("player", "") end -- (as the game reads it: each window puts the chosen place in itself)
	if place and olderCopyHere(NAMES_VER) then place = W.PlaceBefore(olderCopyHere()) end
	local mode = ""
	-- (review 2.2 #9: paused raid summons don't advertise themselves)
	if DR.RaidOn and DR.RaidOn() and not (DR.IsPaused and DR.IsPaused()) then mode = DR.char().captain == "" and "R" or "r" end
	local ritual = ""
	if lock then
		local _, knows, doubt = DR.Ritual()
		ritual = knows and "1" or (doubt and "" or "0")
	end
	-- 2.3.0: field 11, my PvP danger "level:seconds:zone" (only when there is some)
	-- 3.0.0: field 13, the captain I follow: "-": nobody. Who no longer has me in their crew tells me so (heardFollows)
	-- 3.0.0: field 14, only while that captain follows me: "1": one of us may become the captain by itself now, "0": not now (settle)
	local captain = DR.char().captain
	DR.Send("HI", W.WireVersion(), shards or -1, DR.IsLeader() and 1 or 0, needSync and 1 or 0, math.ceil(cd),
		lock and "L" or "H", (DR.Class and DR.Class()) or "", place or "", map or "", mode,
		DR.DangerWire and DR.DangerWire() or "", ritual, captain ~= "" and captain or "-", ringSays())
end

-- Where every rider in the group stands.
function DR.SyncStates()
	for _, c in pairs(DR.customers) do
		if DR.Rank(c.state) >= DR.Rank("joined") then
			local flags = (c.greeted and "g" or "") .. (c.thanked and "t" or "") .. (c.reminded and "r" or "") .. ((c.tries or 0) > 0 and "s" or "")
			DR.SendState(c, flags)
		end
	end
end

-- One rider's ST. 2.3.0: field 9 the Wuber ride id; flag v (up to 2.9) = a fare a raincheck
-- or a coupon lowered (any amount, even under the minimum); flag n = a 2.3.0 app rider (paid before arriving:
-- still summoned, see DR.Apply's PAID); flag G = this ride is a gift (#792: no window asks them for gold), with h (3.0.0) by the guild rule, so that the
-- window that took the booking tells the rider so; flag m (3.0.0, the captain's
-- window) = no window blocks them by itself for leaving unpaid (DR.GuildHouseLook). Field 9 and flag n only for a 2.3.0 rider:
-- for older riders the ST is the 2.2 one, byte for byte.
function DR.SendState(c, flags)
	flags = flags or ((c.greeted and "g" or "") .. (c.thanked and "t" or "") .. (c.reminded and "r" or "") .. ((c.tries or 0) > 0 and "s" or ""))
	if c.gifted and not c.giftHeld then flags = flags .. "G" .. ((c.guildHouse or c.guildGift) and "h" or "") end -- (3.0.0: not while the driver can take it back)
	if c.crewRide then flags = flags .. "C" end
	local spared = c.spared and not c.gifted and DR.IsCaptain()
	if spared then flags = flags .. "m" end
	if c.cancelled == "app" then flags = flags .. "x" end -- (2.9.31) called off as the summon was on its way
	local new = W.VerAtLeast and W.VerAtLeast(c.wuberVer, "2.3.0")
	if new then flags = flags .. "n" end
	-- (3.0.0) field 10, only when they named another place on the way here ("-": ours again)
	local wants = not c.crewRide and (c.wants or c.wantsTold and "-") or nil
	if new then
		DR.Send("ST", c.name, c.state, c.caster or "", c.paid or 0, c.cashier or "", flags, c.station or "", c.price or "",
			c.wuberRide or c.rideId or "", wants)
	else
		-- a rider before 2.3.0: the 2.2 ST, exactly (no passphrase for them), but for field 10
		DR.Send("ST", c.name, c.state, c.caster or "", c.paid or 0, c.cashier or "", flags, c.station or "", c.price or "", wants and "" or nil, wants)
	end
end

-- The stations switched on and off: "Undercity:1,Orgrimmar:0" (the runner's list).
function DR.StationsWire()
	local parts = {}
	local seen = {}
	for _, st in ipairs(DR.Stations and DR.Stations() or {}) do
		local name = st.place:gsub("[,:~]", "")
		seen[W.NormPlace(name)] = true
		local closed = st.off or (not st.open and not st.away)
		parts[#parts + 1] = name .. ":" .. (closed and "0" or "1")
	end
	local ch = DR.char()
	for place, on in pairs(ch.captain == "" and ch.stations or DR.crewStations or {}) do
		local name = tostring(place):gsub("[,:~]", "")
		if on == false and not seen[W.NormPlace(name)] and #parts < 8 then parts[#parts + 1] = name .. ":0" end
	end
	return table.concat(parts, ",")
end

-- (#792) a rider stamped Gifted before they joined: the crew windows can hear it now
W.Listen("DRIVE_STATE", function(c, was)
	if type(c) == "table" and c.state == "joined" then DR.WantsLook(c) end
	if type(c) == "table" and (c.gifted or c.wants) and c.state == "joined" and was ~= "joined" then DR.SendState(c) end
	if type(c) == "table" and c.spared and not c.gifted and c.state ~= was and (c.state == "joined" or c.state == "summoning") and W.InGroup() and DR.IsCaptain() then DR.SendState(c) end
	-- (2.9.13) a lower fare agreed here for a rider the crew did not hear of: every window asks for the same.
	-- Again at the cast: at the join another window may not see them in the group yet
	if type(c) == "table" and c.agreed and c.state ~= was and (c.state == "joined" or c.state == "summoning") and W.InGroup() and DR.IsLeader() then
		DR.SendState(c)
	end
end)

-- CFG: open (selling), price, maxGroup, kick, whisperMode, dest; 2.1: stations, mode, raid running;
-- round 9: field 12 "1" = riders see the ride passphrase (DR.PassWire; "" when off, so the CFG is as before);
-- 2.5.1: field 13 "1" = "Keep driving with clickers offline" (DR.ClickersOfflineWire; "" when off, as before)
-- 2.7.5: field 15 "1" = "Take the next rider while one is on the way" (DR.TakeNextWire; "" when off, as before)
-- 2.9.1: field 16 "1" = "Take turns" (DR.TakeTurnsWire; "" when off, as before; an older Wuber reads no further than 15)
-- 2.9.1: field 17 "1" = WUBER HOUR active (DR.WuberHourWire; "" when off; never writes 6700 into field 2)
-- 3.0.0: field 18 "1" = this window is a captain's; 19 and 20 = when Open or Close was last clicked, and the price last typed, in any
-- window of the crew (server time, 0 = never: DR.HeardSign). Only in a crew with another Warlock's window, and not in raid summons:
-- everybody else's CFG is as before.
local function sharedSign()
	local ch = DR.char()
	if DR.Mode() ~= "sell" then return false end
	if ch.captain ~= "" then return true end
	for _, m in ipairs(ch.crew) do
		if m.app ~= false and (m.role == "lock" or DR.UnitClassKey(W.Key(m.name)) == "WARLOCK") then return true end
	end
	return false
end
function DR.SendConfig()
	local ch, o = DR.char(), DR.opts()
	-- a helper who leads after the captain left answers with the crew's copy (DR.Selling/Mode/RaidOn follow the CFG)
	local selling = DR.Selling()
	local raid = DR.Mode() == "raid"
	local takeNext = DR.TakeNextWire and DR.TakeNextWire() or ""
	local turns = DR.TakeTurnsWire and DR.TakeTurnsWire() or ""
	local wh = DR.WuberHourWire and DR.WuberHourWire() or ""
	local f = { selling and 1 or 0, ch.price, DR.MaxGroup(), o.kickAfter and (o.kickNow and 2 or 1) or 0, o.whisperMode, ch.dest or "",
		DR.StationsWire(), raid and "raid" or "sell", DR.RaidOn() and 1 or 0,
		o.raidsum == false and 0 or 1, o.raidclick == false and 0 or 1, DR.PassWire and DR.PassWire() or "",
		DR.ClickersOfflineWire and DR.ClickersOfflineWire() or "", DR.LastRideWire and DR.LastRideWire() or "", takeNext, turns, wh,
		DR.IsCaptain() and "1" or "", DR.OpenClickAt(), DR.PriceClickAt() }
	local shared = sharedSign()
	local nFields = shared and 20 or wh ~= "" and 17 or 16
	if takeNext ~= "" or turns ~= "" or wh ~= "" or shared then
		-- too long for one message (many stations): the open ones stay out (a window reads only the closed ones), so the
		-- last fields are not cut off. Still too long: they are cut, and what is not heard is off.
		local len = 5 -- "CFG~1"
		for i = 1, nFields do len = len + 1 + #tostring(f[i] == nil and "" or f[i]) end
		if len > MAX_BYTES then
			local closed = {}
			for pair in f[7]:gmatch("[^,]+") do
				if pair:sub(-2) == ":0" then closed[#closed + 1] = pair end
			end
			f[7] = table.concat(closed, ",")
		end
	end
	DR.Send("CFG", unpack(f, 1, nFields))
	if selling and DR.IsCaptain() then DR.OpenSaid() end
end

-- SVC: service, keywords, caster or -; 2.1: the summoners in cast order (full names)
function DR.SendService()
	local ch, o = DR.char(), DR.opts()
	-- (3.0.0) nobody chose: "-" and no names, so a crew window before 3.0.0 lets whoever clicks cast too
	local caster, chosen = "-", {}
	if DR.Mode() == "raid" or DR.ChoosesCaster() then caster, chosen = ch.caster or "", DR.Summoners() end
	if caster == "" then
		if chosen[1] then caster = DR.NameOf(chosen[1]) or "-"
		else caster = DR.IsWarlock() and (W.myName or "-") or "-" end
	end
	local names = {}
	for _, k in ipairs(chosen) do names[#names + 1] = (DR.NameOf(k) or k):gsub(",", "") end
	local list = table.concat(names, ",")
	local rules = DR.ChoosesCaster() and "1" or ""
	-- (one message holds MAX_BYTES and is cut at its end, where the names are) too many request words: the last ones stay
	-- out, never a summoner, who could not cast without a name on this list
	local words = table.concat(o.keywords or {}, " ")
	local room = MAX_BYTES - #table.concat({ "SVC", tostring(DR.TPROTO), ch.service or "", "", caster, list, rules }, "~")
	while #words > math.max(0, room) do words = words:match("^(.*) %S+$") or "" end
	DR.Send("SVC", ch.service or "", words, caster, list, rules)
end

-- The whole blocked list, as bulk (after every fact, never ahead of one): 40 names per batch, one BLK
-- each (an older window reads each as before); the next batch goes once the bulk lane has drained (checked
-- every 2 s, for at most 3 minutes), so the lane never overflows and drops a name. A newer call (a second
-- window asking for the sync) takes over from an older run, so two runs never fill the lane together.
local blockRun = 0
local function sendBlockBatch(keys, from, waited, run)
	if not DR.on or run ~= blockRun then return end
	local backlog = 0
	if from > 1 and DR.CommBacklog then local _, nb = DR.CommBacklog() backlog = nb or 0 end
	if backlog > 0 and (waited or 0) < 90 then
		W.After(2, function() sendBlockBatch(keys, from, (waited or 0) + 1, run) end)
		return
	end
	local last = math.min(#keys, from + 39)
	for i = from, last do
		local e = DR.BlockEntry and DR.BlockEntry(keys[i])
		if e then sendBulk("BLK", keys[i], e.reason or "", e.at or "") end
	end
	if last < #keys then W.After(2, function() sendBlockBatch(keys, last + 1, 0, run) end) end
end

function DR.SendBlocklist()
	local keys = {}
	for k in pairs((DR.db or {}).blocklist or {}) do keys[#keys + 1] = k end
	table.sort(keys)
	blockRun = blockRun + 1
	sendBlockBatch(keys, 1, 0, blockRun)
end

-- The captain's crew list: the captain first, then up to 8 name:role pairs. Plain helpers ("Add
-- anyway", no Wuber) go as P, so no member window takes them for riders.
function DR.SendCrew()
	if not DR.IsCaptain() then return end
	local list = DR.CrewList()
	DR.Send("CRW", list)
	return list
end

function DR.CrewList()
	local pairsOut = { W.Clean((W.myName or W.Me()):gsub("[,:]", ""), 48) .. ":" .. ((DR.IsWarlock and DR.IsWarlock()) and "L" or "H") }
	for _, m in ipairs(DR.char().crew) do
		if #pairsOut < 9 then
			-- P: a helper without Wuber; S: a summoner without Wuber (2.1)
			local role = (m.app == false and (m.role == "lock" and "S" or "P")) or (m.role == "lock" and "L") or "H"
			pairsOut[#pairsOut + 1] = W.Clean(tostring(m.name):gsub("[,:]", ""), 48) .. ":" .. role
		end
	end
	return table.concat(pairsOut, ",")
end

-- Which window answers a crew window's "I need a sync": the captain when it is in my group,
-- else the leader. One answer, not two floods.
function DR.SyncAnswerer()
	if DR.IsCaptain() then return true end
	local cap = DR.CaptainKey()
	if cap and DR.units[cap] then return false end
	return DR.IsLeader()
end

-- Everything a window that just arrived (or reloaded) needs. Several windows arriving at
-- once get one sync.
local syncDue = false
function DR.SyncOut()
	if syncDue then return end
	syncDue = true
	W.After(0.5, function()
		syncDue = false
		DR.SyncNow()
	end)
end

-- The crew's settings (CFG and SVC) for a crew window that was here before its captain: it asked for a sync when nobody could
-- answer, and never asks again. The captain's window sends them once, SETTINGS_WAIT s after that window's hello (hellos that
-- come together get one answer, and nothing is added to the first seconds after a login). One group message reaches everybody,
-- so every crew member in the group is told then; a name is forgotten when it leaves the group (Drive.Queue, DR.SyncRoster).
local SETTINGS_WAIT = 5
DR.told = DR.told or {} -- crew keys in my group that were sent my settings
local settingsDue = false

local function noteTold()
	for _, m in ipairs(DR.char().crew) do
		local k = W.Key(m.name)
		if k and DR.units[k] then DR.told[k] = true end
	end
end

local function settingsFor(key)
	if settingsDue or DR.told[key] or not DR.IsCaptain() or not DR.CrewEntry(key) then return end
	settingsDue = true
	W.After(SETTINGS_WAIT, function()
		settingsDue = false
		if not DR.on or not DR.IsCaptain() then return end
		local wanted = false
		for _, m in ipairs(DR.char().crew) do
			local k = W.Key(m.name)
			if k and DR.peers[k] and DR.units[k] and not DR.told[k] then wanted = true break end
		end
		if not wanted then return end -- (a whole sync went meanwhile, or they left)
		DR.SendConfig()
		DR.SendService()
		noteTold()
	end)
end

function DR.SyncNow()
	DR.SendConfig()
	DR.SendService()
	noteTold()
	-- (a reloading captain who doesn't lead never sends its stale pause
	-- over the leading Warlock's)
	local leaderKey = DR.LeaderOf and DR.LeaderOf()
	local lockLeads = leaderKey and leaderKey ~= W.myKey and DR.peers[leaderKey] and DR.peers[leaderKey].role == "L"
	if DR.IsLeader() or not lockLeads then DR.Send("PAU", DR.IsPaused and DR.IsPaused() and 1 or 0) end
	if DR.IsCaptain() and #DR.char().crew > 0 then DR.SendCrew() end
	DR.SendBlocklist()
	local d = DR.db
	local order = DR.TEMPLATE_ORDER or { "advert", "greet", "price", "offer", "pay", "thanks", "tip", "short", "busy", "refuse" }
	for _, kind in ipairs(order) do
		local text = d and d.templates[kind]
		if type(text) == "string" and text ~= "" then sendBulk("TPL", kind, text, DR.TemplateTime(kind)) end
	end
	DR.SyncStates()
	-- (AU24-04) the raid queue, from the window that keeps its order
	if DR.RaidSync then DR.RaidSync() end
end

-- (AUD-76) the last window heard running raid summons (HI "R"): a raider's own window forgets its
-- mirrored queue when that runner's CFG says raid summons stopped (a pause keeps the queue)
local raidRunner = nil
local askPlain -- (2.9.5, below the offers) one offer to an "Add anyway" member whose Wuber speaks up after all
local lateYes -- (below the offers) tells a window that it is not in my crew
local settleSoon -- (below the offers) two windows that follow each other

-- (2.9.15) Whose crew a window says it is in: [key] = that captain's key, false (nobody's); nil: an older Wuber, or not heard yet.
DR.follows = DR.follows or {}
local joinedAt = {} -- [key] = when they said yes to me

-- Somebody on my crew list whose own window says it is not in my crew: they said no yes, or left while I was away. They stay on
-- the list and count as a clicker; the Crew page says so and asks them again.
function DR.NotLinked(k)
	if not k or DR.follows[k] == nil or DR.follows[k] == W.myKey then return false end
	return DR.IsCaptain() and DR.CrewEntry(k) ~= nil
end

-- Whether that Warlock is reached for a turn: their window is in my crew, or (two captains, 2.9.6) the crew it is in has me on its
-- list. One I added without Wuber is asked in chat, their window does not matter.
function DR.HearsMe(k)
	if not DR.NotLinked(k) or DR.CrewEntry(k).app == false then return true end
	local set = DR.CrewSaid(DR.follows[k] or k)
	return set ~= nil and set[W.myKey] == true
end

-- (3.0.0) A crew member with Wuber counts as linked once their own window has said so in this session. Until then: here in my group, on my
-- list, and either not a word from them yet or a word that they follow somebody else or nobody. What they are asked for meanwhile is what
-- any clicker is asked for. (An older Wuber that is heard says nothing about it: that one is taken at its word.)
function DR.Unlinked(k)
	local m = DR.IsCaptain() and k and DR.units[k] and DR.CrewEntry(k)
	if not m or m.app == false then return false end
	return DR.NotLinked(k) or DR.follows[k] == nil and DR.peers[k] == nil
end

-- (3.0.0) Asked, and after 20 s not a word: nothing their Wuber says gets here (a trial account can send nothing), or they have none.
-- Asking again helps nobody, "Add anyway" takes them in. Not while their Wuber is heard, and not while they are offline.
-- One whose ask came back (DR.Bounced) counts at once, also while their Wuber is heard in the group: the ask cannot reach them.
function DR.NoWord(k)
	local o = DR.offers[k]
	return o ~= nil and o.state == "noapp" and not o.quiet and (o.bounced or not DR.apps[k]) and not DR.CrewOffline(k)
end

-- (3.0.0) The game found nobody of that name for my ask, and they stand in my group, online.
function DR.Bounced(k)
	local o = k and DR.offers[k]
	return o ~= nil and o.state == "noapp" and o.bounced == true
end

-- Who of my crew here is to be asked (again): not linked, and no ask of mine still on its way to them or without an answer. says -> how
-- many were asked
function DR.MayAsk(k)
	local o = DR.offers[k]
	return DR.Unlinked(k) and not DR.NoWord(k) and not (o and o.state == "waiting" and not o.late and not o.quiet)
end
function DR.AskUnlinked()
	local n = 0
	for _, m in ipairs(DR.char().crew) do
		if DR.MayAsk(W.Key(m.name)) and DR.OfferCrew(m.name) then n = n + 1 end
	end
	return n
end

-- (3.0.0) The captains in this group whose crew list names me: W.Char().listedBy[key] = the last settings heard from them ("": none yet), or
-- false: this player said No to them, or left them. Saved, because a window whose game sends nothing can't ask for it again after a /reload.
local function listNamesMe(cap, list)
	local ch, me = DR.char(), false
	for name in tostring(list or ""):gmatch("([^,:]+):%u") do me = me or W.Key(name) == W.myKey end
	local by = type(ch.listedBy) == "table" and ch.listedBy or {}
	local was = by[cap]
	if not me then by[cap] = nil elseif was == nil then by[cap] = "" end
	ch.listedBy = next(by) ~= nil and by or nil
	if by[cap] ~= was then DR.Changed() end
end
local function saidNo(cap)
	local ch = DR.char()
	if not cap or not W.InGroup() then return end
	if type(ch.listedBy) ~= "table" then ch.listedBy = {} end
	ch.listedBy[cap] = false
end
local function keepSettings(cap, text)
	local by = DR.char().listedBy
	if type(by) == "table" and by[cap] then by[cap] = text end
end
-- My captain's settings as they were last heard, for who only clicks: said before the Yes, or before a /reload.
local function lastSettings(joined)
	local by, cap = DR.char().listedBy, DR.CaptainKey()
	local text = type(by) == "table" and cap and by[cap]
	if type(text) == "string" and text ~= "" and DR.units[cap] and (joined or DR.Role() == "helper" and DR.crewOpen == nil) then
		DR.OnTeamAddon(DR.TPREFIX, text, "PARTY", W.UnitName(DR.units[cap]) or cap)
	end
end
W.OnLogin(function() W.After(1, lastSettings) end) -- (a Warlock's window saves whether it is open)
W.On("GROUP_LEFT", function() if not W.InGroup() then DR.char().listedBy = nil end end)
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
	if W.Plain(isInitialLogin) == true then DR.char().listedBy = nil end
end)

-- The driver in my group whose clicker I am, though I have not said Yes: their question waits here, or (for who can't drive by themselves:
-- a Warlock of old standing is on many an old list) their list names me. Their key and name; nil: none, or this player said No, hid or
-- blocked them, is open, or has a crew of their own here.
function DR.WantedBy()
	local ch = DR.char()
	local by = type(ch.listedBy) == "table" and ch.listedBy or nil
	if ch.captain ~= "" or not by and next(DR.pendingOffers) == nil then return nil end
	if not DR.on or not W.InGroup() or DR.Mode() ~= "sell" or ch.drive == true then return nil end
	local function may(k)
		return DR.units[k] ~= nil and DR.Online(DR.units[k]) ~= false and (not DR.BlockEntry(k) or DR.BlockedMayAsk(k))
			and not (W.HiddenByMe and W.HiddenByMe(k))
	end
	local cap, asked
	for k, p in pairs(DR.pendingOffers) do -- (whoever asked first)
		if p.service ~= "raid" and may(k) and (not asked or p.at < asked.at or p.at == asked.at and k < cap) then cap, asked = k, p end
	end
	-- (who cannot summon drives nobody with that driver, nor with people taken by a click who never said Yes)
	local clicks = DR.CantSummon(W.myKey)
	if not cap and (clicks or DR.Role() ~= "driver") then
		for k, said in pairs(by or {}) do if said and may(k) and (not cap or k < cap) then cap = k end end
	end
	if not cap then return nil end
	for _, m in ipairs(ch.crew) do
		local k = W.Key(m.name)
		if k and DR.units[k] and not (clicks and (k == cap or m.app == false)) then return nil end
	end
	return cap, asked and asked.name or W.UnitName(DR.units[cap]) or cap
end

local heardFollows -- (below the offers) what a window's word about its crew means for mine

-- (2.9.9) The version a hello names: digits and dots, and a test build's word ("2.9.6", "2.9.6-dev"). Anything else is no version.
local function helloVersion(v)
	local rest = type(v) == "string" and #v <= 16 and v:match("^%d+%.[%d%.]*(.*)$")
	return rest and (rest == "" or rest:find("^%-%a[%w%.]*$")) and v or nil
end

local function heardHello(key, name, p)
	p[3] = helloVersion(p[3])
	local was = DR.apps[key]
	local map = W.Int(p[11])
	if p[10] and p[10] ~= "" then -- (3.0.0) an older window says a zone in its own language: the place by its one name
		local place = W.ValidDest(p[10], map)
		if place ~= "Unknown" then p[10] = place end
	end
	if p[10] and p[10] ~= "" and (olderCopyHere() or not W.VerAtLeast(p[3], PLACES_VER)) then p[10] = W.PlaceFromWire(p[10], (W.DestHere())) end
	if p[12] == "R" and not DR.MayRun(key) then p[12] = nil end
	DR.apps[key] = { name = name, version = p[3] or "?", role = p[8], class = p[9], at = GetTime(),
		place = (p[10] and p[10] ~= "") and W.Clean(p[10], 32) or nil, map = (map and map > 0) and map or nil,
		mode = (p[12] == "R" or p[12] == "r") and p[12] or nil, shards = W.Int(p[4]) }
	if (was and was.mode) ~= DR.apps[key].mode then W.Fire("DRIVE_RAID") end
	if DR.apps[key].mode == "R" then raidRunner = key end
	if p[15] and p[15] ~= "" then heardFollows(key, name, p) end
	if p[6] == "1" and DR.askedAgain then DR.askedAgain(key) end
	if not DR.TrustKey(key) then
		W.LogState("crew.link", "hello-but-not-in-my-crew", key, p[3], "hi" .. key)
		-- (just joined my crew: their hello is here before my captain's list with their name. By the time I answer they are on it)
		if p[6] == "1" and p[15] and DR.CaptainKey() and W.Key(p[15]) == DR.CaptainKey() then answerSoon() end
		askPlain(key)
		return
	end
	local known = DR.peers[key] ~= nil
	if not known then
		W.Log("crew.link", "linked", key, p[3])
		DR.ClearStay(key) -- (3.0.0: in the group again: how long they would stay the last time is over)
	end
	local wantsSync = p[6] == "1"
	local shards = W.Int(p[4])
	if p[4] == "-1" then shards = -1 end
	if p[8] == "L" and shards and shards >= 0 then W.LogState("shards.now", shards == 0 and "none" or "some", key, nil, "shards" .. key) end
	local cd = W.Int(p[7]) or 0
	local oldPeer = DR.peers[key]
	local role = (p[8] == "L" or p[8] == "H") and p[8] or nil
	if role == "L" and DR.NoWarlock(key) then role = "H" end -- (2.9.6) the class the game gives counts
	DR.peers[key] = {
		name = name, version = p[3] or "?", shards = shards or -1, leader = p[5] == "1", at = GetTime(),
		cdUntil = GetTime() + math.min(cd, 7200), role = role,
		class = p[9], place = DR.apps[key].place, map = DR.apps[key].map,
	}
	if p[14] == "0" then DR.peers[key].ritual = false elseif p[14] == "1" then DR.peers[key].ritual = true end
	-- one on my "Who summons?" list who turns out to only click, or who learned the spell: the crew hears the list again
	local cant = role == "L" and DR.CantSummon(key)
	DR.peers[key].cant = cant
	if cant ~= (oldPeer ~= nil and oldPeer.cant == true) and DR.IsCaptain() and #DR.char().summoners > 0 then DR.SendService() end
	if DR.DangerHeard then DR.DangerHeard(key, p[13]) end
	if oldPeer and (oldPeer.place ~= DR.peers[key].place or oldPeer.map ~= DR.peers[key].map) then
		W.Fire("DRIVE_STATIONS")
	end
	local m = DR.CrewEntry(key)
	local roleWas = m and m.role
	if m and role == "L" and m.role ~= "lock" then m.role = "lock" end
	if m and role == "H" and m.role ~= "helper" then m.role = "helper" end
	-- (a member's role learned late - an offer taken out of the group -
	-- reaches the other windows at once)
	if m and m.role ~= roleWas and DR.IsCaptain() then DR.SendCrew() end
	-- a crew member is never a customer (2.7.0: except for a crew ride)
	local c = DR.customers[key]
	if c and not c.crewRide then
		DR.customers[key] = nil
		W.Fire("DRIVE_REMOVED", c, "crew")
	end
	if (not known or wantsSync) and GetTime() - (DR.lastHi or -100) >= 2 then
		DR.Hello()
	elseif wantsSync and GetTime() - DR.lastHi > 0.25 then
		-- (they came back a moment after my last HI and did not hear it: without this I am "not linked yet" there for 20 s. When the two
		-- crossed, as all windows logged in together, they were there to hear it)
		answerSoon()
	elseif not known and olderCopyHere(NAMES_VER) and W.PlaceBefore(olderCopyHere()) ~= (W.DestHere()) then
		W.After(2, DR.Hello) -- (2.9.9: my HI crossed an older window's and named the new place)
	end
	-- (a test install's "-dev" after the number is the same version)
	local theirs = p[3] and (tostring(p[3]):gsub("%-%a[%w%.]*$", ""))
	local mine = tostring(W.VERSION or ""):gsub("%-%a[%w%.]*$", "")
	if not known and p[3] and theirs ~= mine and not DR.versionHint then
		DR.versionHint = true
		W.Print(W.Lf("%s runs Wuber %s, this window %s - update the older one.", W.ShowName(name, "driver", "full"), theirs, W.VERSION))
	end
	if wantsSync then
		if DR.SyncAnswerer() then
			DR.SyncOut()
		elseif p[5] == "1" or key == DR.CaptainKey() then -- (3.0.0: my captain is back, though another player leads the group now)
			DR.SyncStates()
		end
		-- (AU24-05) the raid queue's order keeper reloaded: the rows this window holds go back to it
		if DR.RaidSync then DR.RaidSync(key) end
	else
		settingsFor(key)
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
end

---------------------------------------------------------------------------
-- Crew offers (consent per member)
---------------------------------------------------------------------------

local OFFER_TTL = 300 -- a TY counts only for an offer made in the last 5 minutes
local OFFER_SHOWN = 60 -- one offer card per sender per minute
local NOAPP_AFTER = 20
local REJOIN_AFTER = 1 -- my own captain asks: my yes goes out this many seconds later (a "removed" of the same moment may come after the ask)
local LATE_EVERY = 10 -- a yes I can't use is answered at most once in this many seconds for each player

-- (2.9.15) An offer lives for OFFER_TTL on both sides, also over a /reload: kept with the character at logout. Its time by the
-- server's clock (wall) is read when it is made; nothing is asked of the game at logout.
-- offersIn: what I was asked and have not answered; offersOut: whom I asked. { [key] = { name, at, service or kind, quiet } }
local function wall()
	local fn = rawget(_G, "GetServerTime") or rawget(_G, "time")
	local ok, t = pcall(fn)
	return ok and tonumber(plain(t)) or 0
end

local function keepOffers()
	local ch = DR.char()
	local asks, asked
	for k, p in pairs(DR.pendingOffers) do
		asks = asks or {}
		asks[k] = { name = p.name, service = p.service, at = p.wall }
	end
	for k, o in pairs(DR.offers) do
		if o.state == "waiting" or o.state == "noapp" then
			asked = asked or {}
			asked[k] = { name = o.name, kind = o.kind, quiet = o.quiet, at = o.wall, bounced = o.bounced }
		end
	end
	ch.offersIn, ch.offersOut = asks, asked
end
W.On("PLAYER_LOGOUT", function() W.Safe("crew offers", keepOffers) end)

local function readOffers(list, fn)
	if type(list) ~= "table" then return end
	local now, t = GetTime(), wall()
	for k, e in pairs(list) do
		local at = type(e) == "table" and tonumber(e.at)
		local age = at and t - at
		if type(k) == "string" and type(e.name) == "string" and W.Key(e.name) == k and age and age >= 0 and age < OFFER_TTL then
			fn(k, W.Clean(e.name, 48), now - age, e)
		end
	end
end

W.OnLogin(function()
	local ch = DR.char()
	readOffers(ch.offersOut, function(k, name, at, e)
		if not DR.IsCaptain() then return end
		local bounced = e.bounced == true or nil
		DR.offers[k] = { name = name, at = at, wall = e.at, state = bounced and "noapp" or "waiting", bounced = bounced,
			kind = e.kind == "raid" and "raid" or nil, quiet = e.quiet == true or nil }
	end)
	readOffers(ch.offersIn, function(k, name, at, e)
		DR.pendingOffers[k] = { name = name, service = e.service == "raid" and "raid" or "", at = at, wall = e.at }
		W.Fire("DRIVE_OFFER", name, DR.pendingOffers[k].service)
	end)
	ch.offersIn, ch.offersOut = nil, nil
end)

local function isContact(k)
	if type(W.Contacts) ~= "function" then return false end
	local ok, list = pcall(W.Contacts)
	if not ok or type(list) ~= "table" then return false end
	for _, e in ipairs(list) do
		if type(e) == "table" and e.key == k then return true end
	end
	return false
end

-- The captain asks one player to join the crew (one name per tap). `kind` "raid": a raid
-- summoner pick (the card reads "Summon for X's raid?"), who then summons; one already
-- in my crew gets no card and summons at once (returns true, "crew").
-- Can this be a character's name? One word of letters only, or "First Surname" (two such words, one space),
-- 2 to 12 letters each (accented Latin letters count as one; one Chinese or Korean sign is enough), then an optional -Realm of letters. Nothing is sent for anything else.
local function letters(s)
	if s:find("[^%a\128-\255]") then return nil end
	local n = 0
	for i = 1, #s do
		local b = s:byte(i)
		if b < 128 or b >= 192 then n = n + 1 end
	end
	return n
end

-- The shortest a word of a name may be: two letters, but one Chinese or Korean sign is a whole word ("First Surname" there: refused before).
local function shortest(word)
	local b = word:byte(1)
	return b and b >= 227 and 1 or 2
end

function DR.ValidName(name, loose)
	name = tostring(name or "")
	-- (strict) the text as typed: no space at either end, no double space (W.Clean would quietly tidy them away)
	if not loose and (name:find("^%s") or name:find("%s$") or name:find("%s%s")) then return false end
	name = W.Clean(name, 48)
	if loose then
		-- what the game's own fakes and old saved names may hold: words of letters, a space between
		for word in (name .. " "):gmatch("(%S*) ") do
			local n = letters((word:gsub("%-", "")))
			if not n or n < shortest(word) or n > 24 then return false end
		end
		return name ~= ""
	end
	local who, realm = name:match("^([^%-]+)%-([^%-]+)$")
	if not who then who = name end
	-- WoW Forever names are "First Surname": one word, or two words with one plain space between them
	local first, second = who:match("^(%S+) (%S+)$")
	for _, word in ipairs(first and { first, second } or { who }) do
		local n = letters(word)
		if not n or n < shortest(word) or n > 12 then return false end
	end
	if realm then
		local r = letters((realm:gsub("'", ""))) -- a realm name may hold an apostrophe
		if not r or r < 2 or r > 24 then return false end
	end
	return true
end

-- A crew of many characters is mostly offline (several game accounts, a few logged in). Crew offers leave at the polite
-- pace (docs/POLITE-SENDING.md), nobody Wuber already knows is offline is whispered, the game's "No player named" line
-- is hidden for these whispers only, and the offers of one click that reached nobody are told in one line.
DR.OFFERS = { BURST = 4, EVERY = 1 } -- offers at once, then one each EVERY seconds
local SETTLE = 4   -- s after the last offer left or was refused: the click's answer is in
local QUIET = 5    -- s after a crew whisper left: the game's line about that name is ours

local function clock() return GetTime() end
local asks = {}    -- key -> the click that asked them
local click        -- the offers of this frame
local offerWait = {}
local offerTokens, offerFill, pumping = DR.OFFERS.BURST, 0, false

local crewWhisper -- (below)

local function pumpOffers()
	local now = clock()
	if now - offerFill >= DR.OFFERS.EVERY then
		offerTokens = math.min(DR.OFFERS.BURST, offerTokens + math.floor((now - offerFill) / DR.OFFERS.EVERY))
		offerFill = now
	end
	while offerTokens > 0 and offerWait[1] do
		offerTokens = offerTokens - 1
		local o = table.remove(offerWait, 1)
		crewWhisper(o.target, o.click, "TO", o.service)
	end
	if offerWait[1] and not pumping then
		pumping = true
		W.After(DR.OFFERS.EVERY, function()
			pumping = false
			pumpOffers()
		end)
	end
end

local function left(item)
	local k = W.Key(item.target)
	if k and type(W.ExpectNotFound) == "function" then W.ExpectNotFound(k, QUIET) end
	local b = item.click
	if b then b.unsent, b.last = b.unsent - 1, clock() end
end

function crewWhisper(target, b, kind, ...)
	meta = { sent = left, click = b }
	local queued = DR.Whisper(target, kind, ...)
	meta = nil
	if not queued and b then b.unsent, b.last = b.unsent - 1, clock() end
end

-- (the CRW after a yes is one of my crew whispers too: heardWhisper sits above this)
function DR.CrewWhisper(target, kind, ...) crewWhisper(target, nil, kind, ...) end

local function report(b)
	b.done = true
	if b.offN == 0 then return end
	if b.offN == 1 then
		W.Print(W.Lf("Nobody called %s is online, so that crew offer is gone.", W.ShowName(b.offName, "driver", "full")))
	else
		W.Print(W.Lf("%d of your crew got the offer; %d are not online", b.n - b.offN, b.offN))
	end
end

local function watch(b)
	W.After(1, function()
		if b.done then return end
		if b.unsent <= 0 and clock() - b.last >= SETTLE then report(b) else watch(b) end
	end)
end

local function asked(k)
	local now = clock()
	if not click or click.at ~= now or click.done then
		click = { at = now, last = now, n = 0, offN = 0, unsent = 0, off = {}, keys = {} }
		watch(click)
	end
	if not click.keys[k] then click.keys[k], click.n = true, click.n + 1 end
	asks[k] = click
	return click
end

local function notOnline(b, k, name)
	if b.off[k] then return end
	b.off[k], b.offN, b.offName, b.last = true, b.offN + 1, name, clock()
end

local function guildOffline(k)
	if type(IsInGuild) ~= "function" or type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then return nil end
	local okG, inG = pcall(IsInGuild)
	if not okG or plain(inG) ~= true then return nil end
	local okN, n = pcall(GetNumGuildMembers)
	n = okN and tonumber(plain(n)) or 0
	for i = 1, math.min(n, 1000) do
		local r = { pcall(GetGuildRosterInfo, i) }
		local name = r[1] and str(r[2])
		if name and W.Key(W.SplitName(name)) == k then return plain(r[10]) == false end
	end
	return nil
end

local function friendOffline(k)
	local F = C_FriendList
	if type(F) ~= "table" or type(F.GetNumFriends) ~= "function" or type(F.GetFriendInfoByIndex) ~= "function" then return nil end
	local okN, n = pcall(F.GetNumFriends)
	n = okN and tonumber(plain(n)) or 0
	for i = 1, math.min(n, 200) do
		local ok, info = pcall(F.GetFriendInfoByIndex, i)
		local name = ok and type(info) == "table" and str(info.name)
		if name and W.Key(W.SplitName(name)) == k then return plain(info.connected) == false end
	end
	return nil
end

-- (3.0.0) Whether this character is on the player's friends list (the game's list, read now and not kept).
function DR.KnownFriend(name)
	local k = W.Key(name)
	return k ~= nil and friendOffline(k) ~= nil
end

-- True only when Wuber can tell cheaply that this character is offline: the group says so, or (not heard lately) the
-- friends list or the guild roster does. Nothing is remembered: the next click looks again.
function DR.KnownOffline(name)
	local k = W.Key(name)
	if not k then return false end
	local unit = DR.units and DR.units[k]
	if unit then return DR.Online(unit) == false end
	local now = clock()
	local peer = DR.peers and DR.peers[k]
	if peer and now - (peer.at or -1000) <= 45 then return false end
	local Net = W.Mod and W.Mod("Net.Base")
	local heard = Net and Net.fb and Net.fb.chanHeard[k]
	if heard and now - heard <= 90 then return false end
	local off = friendOffline(k)
	if off == nil then off = guildOffline(k) end
	return off == true
end

-- quiet: Wuber's own offer (askPlain below), not a click: nothing about it is ever printed
function DR.OfferCrew(name, kind, quiet)
	name = W.Clean(name, 48)
	local k = W.Key(name)
	if not k or k == W.myKey then return false, "name" end
	if not DR.ValidName(name, true) then W.Log("offer.unsent", "not-a-name") return false, "badname" end
	if not DR.IsCaptain() then W.Log("offer.unsent", "i-am-not-captain", k) return false, "member" end
	-- a raid pick of a Warlock already in my crew: his window drops a card from its own captain
	-- (heardWhisper TO), so he joins the summoners at once
	local m = kind == "raid" and DR.HearsMe(k) and DR.CrewEntry(k)
	if m and DR.AddSummoner then
		DR.offers[k] = nil
		return DR.AddSummoner(m.name or name) ~= false, "crew"
	end
	local ch = DR.char()
	local service = (ch.service ~= "" and ch.service) or W.myName or ""
	if kind == "raid" then service = "raid" end
	if DR.Lock and DR.Lock() == "rr" then W.Log("offer.unsent", "other-addon-drives", k) return false, "offline" end
	local b = not quiet and asked(k) or nil
	if DR.KnownOffline(name) then
		DR.offers[k] = nil
		W.Log("offer.unsent", "known-offline", k)
		if b then notOnline(b, k, name) end
		W.Fire("DRIVE_CREW")
		DR.Changed()
		return false, "offline"
	end
	if not quiet then W.Rested("comm") end -- (the player's click: tried now, whatever was refused before)
	DR.offers[k] = { name = name, at = clock(), wall = wall(), state = "waiting", kind = kind == "raid" and "raid" or nil, quiet = quiet and true or nil }
	W.Log("offer.made", quiet and "by-itself" or "click", k, kind)
	if b then b.unsent = b.unsent + 1 end
	offerWait[#offerWait + 1] = { target = name, click = b, service = service }
	pumpOffers()
	W.Fire("DRIVE_CREW")
	DR.Changed()
	return true
end

-- (2.9.15) That window did a /reload while my offer waits there: what was sent meanwhile is lost, and an older Wuber forgets its
-- card. The same offer goes once more.
function DR.askedAgain(k)
	local o = DR.offers[k]
	if not o or o.state ~= "waiting" or GetTime() - o.at > OFFER_TTL or not DR.IsCaptain() then return end
	o.at, o.wall = GetTime(), wall()
	crewWhisper(o.name, nil, "TO", o.kind == "raid" and "raid" or DR.char().service ~= "" and DR.char().service or W.myName or "")
end

function notSent(name)
	local k = W.Key(name)
	local o = k and DR.offers[k]
	if not o or o.state ~= "waiting" then return end
	DR.offers[k] = nil
	if not o.quiet then W.Print(W.Lf("Couldn't send the offer to %s", W.ShowName(o.name or name, "driver", "full"))) end
	W.Fire("DRIVE_CREW")
	DR.Changed()
end

-- (2.9.5) A member taken with "Add anyway" whose Wuber says hello in the group has Wuber after all (one player with three
-- windows cannot reach the next one in NOAPP_AFTER s). They get the normal crew offer, once a session each (kept with the
-- character, so a /reload does not ask again); only their own Yes makes them more than a plain helper. Not while the last
-- card for them may still count (their window shows one card a minute), not in raid summons, not to another captain's crew.
local otherCrews = {} -- [captain's key] = { [member's key] = true }: the other crews in my group, from their CRW
local askDue = {}     -- [key] = true: an offer waits for that minute to end

-- Somebody in my group who said they are the captain of a crew of their own.
function DR.CaptainToo(k) return otherCrews[k] ~= nil end
function DR.CrewSaid(cap) return otherCrews[cap] end -- (2.9.15) that captain's list, { [member's key] = true }

local function inOtherCrew(k)
	for cap, set in pairs(otherCrews) do
		if set[k] and DR.units[cap] then return true end
	end
	return false
end

-- taken: they were just taken as a helper with a click. Then they are asked though their Wuber was not heard: a trial account hears
-- everything and can say nothing. (Who has no Wuber notices nothing of it.) Also when they are in another crew, or have one of their own:
-- one click on the setup is all it takes, and their own Yes decides. The click asks again whatever was asked before: who was taken out of
-- the crew, or was in another one meanwhile, gets no call to the portal without it.
-- silent (silentLook): on my list from another evening, with Wuber or without, and not a word from them: asked once, and not after any other ask.
function askPlain(k, taken, silent)
	local m = DR.CrewEntry(k)
	local app = DR.apps[k]
	if not m or not DR.units[k] or not DR.IsCaptain() then return end
	if silent then
		if app or DR.peers[k] or DR.follows[k] ~= nil or DR.offers[k] then return end
	elseif m.app ~= false or not (app or taken) then return end
	if not taken and DR.BlockEntry(k) and not DR.BlockedMayAsk(k) then return end -- (3.0.0) blocked by the player: not asked by itself
	if app and app.mode or DR.Mode() == "raid" or (DR.Lock and DR.Lock() == "rr") or not taken and inOtherCrew(k) then return end
	local ch = DR.char()
	if not taken and type(ch.crewAsked) == "table" and ch.crewAsked[k] then W.LogState("offer.unsent", "asked-once-this-session", k, nil, "asked" .. k) return end
	local o = DR.offers[k]
	local wait = o and OFFER_SHOWN + 1 - (clock() - o.at) or 0
	if wait > 0 then
		if askDue[k] then return end
		askDue[k] = true
		W.After(wait, function()
			askDue[k] = nil
			askPlain(k, taken)
		end)
		return
	end
	if DR.OfferCrew(m.name, nil, true) then
		if type(ch.crewAsked) ~= "table" then ch.crewAsked = {} end
		ch.crewAsked[k] = true
	end
end
DR.AskPlain = askPlain -- Drive.Service: somebody just taken as a helper

-- (3.0.0) Crew members who stand here and whose window has said nothing: it may be one whose game sends nothing (it hears everything). The group
-- hears my crew list once for each of them (and that I am open), so their window knows whose clicker they are, and while I am open they get
-- the ordinary question once by itself. Nothing on this window says so, and they count as before.
-- One message at a time, and only while there is room for a ride's own (room): those never wait for these.
local LOOK_AFTER = 5 -- s: a window that can speak has said hello by then
local LOOK_STEP, LOOK_ROOM = 1, 6 -- s between two of these messages; so many must be able to leave at once
local listTold, tellOpen, lookDue = {}, false, false
local lookSoon
-- One step: true when it said something (there may be more). The list and the settings first, so that a Yes finds them there
local function lookStep()
	local news, ask, open = false, nil, DR.Role() == "driver" and DR.Selling()
	for _, m in ipairs(DR.char().crew) do
		local k = W.Key(m.name)
		if k and (not DR.units[k] or DR.Online(DR.units[k]) == false) then
			listTold[k] = nil
		elseif k and not DR.apps[k] and not DR.peers[k] and DR.follows[k] == nil then -- (who speaks asks for it: heardOtherCrew, the hellos)
			ask = ask or {}
			ask[#ask + 1] = k
			if not listTold[k] then listTold[k], news = true, true end
		end
	end
	if news then
		DR.SendCrew()
		tellOpen = open
		return true
	end
	if tellOpen then
		tellOpen = false
		if open then DR.SendConfig() return true end
	end
	for _, k in ipairs(open and ask or {}) do
		if not DR.offers[k] then
			askPlain(k, nil, true)
			if DR.offers[k] then return true end
		end
	end
end
local function silentLook()
	lookDue = false
	if not DR.on or not W.InGroup() or not DR.IsCaptain() or DR.Mode() ~= "sell" or DR.Lock and DR.Lock() or DR.WantedBy() then return end
	if room() < LOOK_ROOM or lookStep() then lookSoon(LOOK_STEP) end
end
function lookSoon(after)
	if lookDue or not DR.on or not W.InGroup() or not DR.IsCaptain() or #DR.char().crew == 0 then return end
	lookDue = true
	W.After(after == LOOK_STEP and after or LOOK_AFTER, silentLook)
end
W.On("GROUP_ROSTER_UPDATE", lookSoon)
W.Listen("DRIVE_CREW", lookSoon)
W.Listen("SETTINGS", function(what) if what == "drive" then lookSoon() end end) -- (I opened)
W.OnLogin(function() W.After(1, lookSoon) end)

W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
	if W.Plain(isInitialLogin) == true then DR.char().crewAsked = nil end -- (a new session; a /reload is not one)
end)

-- Another captain's crew list. When it has me as a helper without Wuber, my window says hello once, so that captain's
-- window can ask me (a window in no crew says nothing in the group by itself).
local saidHere = {} -- [captain's key] = true
local function heardOtherCrew(cap, list)
	listNamesMe(cap, list)
	local set, n, plainMe = {}, 0, false
	for pair in tostring(list or ""):gmatch("[^,]+") do
		local name, role = pair:match("^%s*(.-)%s*:%s*([LHPS])%s*$")
		local k = name and W.Key(name)
		if k and (role == "P" or role == "S") then
			if k == W.myKey then plainMe = true end
		elseif k then
			set[k], n = true, n + 1
		end
	end
	otherCrews[cap] = n > 1 and set or nil -- (a captain alone has no crew)
	if plainMe and not saidHere[cap] and DR.IsCaptain() and not (W.HiddenByMe and W.HiddenByMe(cap))
		and not (DR.db and DR.db.blocklist[cap]) and GetTime() - (DR.lastHi or -100) >= 2 then
		saidHere[cap] = true
		DR.Hello()
	end
end

-- (3.0.0) The other crews are those of this group: a captain met in the last one may follow somebody by now, or nobody.
W.On("GROUP_LEFT", function()
	if W.InGroup() then return end -- (a battleground's group ended, my own goes on)
	for cap in pairs(otherCrews) do otherCrews[cap] = nil end
	for cap in pairs(saidHere) do saidHere[cap] = nil end
end)

-- Forget what the old captain's crew said (open, mode, run, stations, summoners).
local function forgetCrewState()
	DR.crewOpen, DR.crewMode, DR.crewRaidRun, DR.crewStations, DR.crewSummoners, DR.crewChooses, DR.openedBy = nil, nil, nil, nil, nil, nil, nil
	if DR.ClearStay then DR.ClearStay() end
	if DR.ClearLastRideFrom then DR.ClearLastRideFrom() end
	if DR.ClearTakeNext then DR.ClearTakeNext() end
	if DR.ClearTakeTurns then DR.ClearTakeTurns() end
	if DR.ClearWuberHour then DR.ClearWuberHour() end
end

-- A crew member's own settings, which the captain's CFG overwrites (Drive.Queue applyConfig): kept aside, in the
-- character's saved settings so a reload inside a crew does not lose them, when the first CFG of a crew arrives.
-- "Largest group automatic" is 0 (or nothing) and comes back as that.
function DR.KeepOwnConfig()
	local ch = DR.char()
	if ch.captain == "" or type(ch.crewOwn) == "table" then return false end
	local opts = DR.opts()
	ch.crewOwn = { price = ch.price, dest = ch.dest, maxGroup = opts.maxGroup, kickAfter = opts.kickAfter, kickNow = opts.kickNow,
		whisperMode = opts.whisperMode, service = ch.service, paused = ch.paused == true, caster = ch.caster,
		raidsum = opts.raidsum, raidclick = opts.raidclick }
	W.Log("settings.own", "kept-aside", nil, ch.price)
	if type(opts.keywords) == "table" then
		ch.crewOwn.keywords = {}
		for i, w in ipairs(opts.keywords) do ch.crewOwn.keywords[i] = w end
	end
	return true
end

-- Every way out of a crew (left, removed, the crew ended, another crew joined) puts them back, once.
function DR.RestoreOwnConfig()
	local ch = DR.char()
	local own = ch.crewOwn
	ch.crewOwn = nil
	if type(own) ~= "table" then return false end
	local opts = DR.opts()
	W.Log("settings.own", "put-back", nil, own.price)
	local price = tonumber(own.price)
	if price and price == price then ch.price = math.max(W.MIN_PRICE or 5000, math.min(99999999, math.floor(price))) end
	ch.dest = type(own.dest) == "string" and W.Clean(own.dest, 32) or ""
	-- (a value that was not set comes back as not set: the setting's default)
	local mg = tonumber(own.maxGroup)
	if own.maxGroup == nil then opts.maxGroup = nil
	else opts.maxGroup = (mg and mg == mg and mg >= 3) and math.min(40, math.floor(mg)) or 0 end
	if type(own.kickAfter) == "boolean" then opts.kickAfter = own.kickAfter else opts.kickAfter = nil end
	if type(own.kickNow) == "boolean" then opts.kickNow = own.kickNow else opts.kickNow = nil end
	local mode = own.whisperMode
	if mode == "auto" or mode == "macro" or mode == "box" or mode == "off" then opts.whisperMode = mode else opts.whisperMode = nil end
	-- (AU24-31) what the captain's SVC and PAU overwrote: service name, invite words, pause, who casts
	if type(own.service) == "string" then ch.service = own.service end
	if type(own.keywords) == "table" then
		local kw = {}
		for i, w in ipairs(own.keywords) do kw[i] = w end
		opts.keywords = kw
	end
	-- (3.0.0) the two raid messages (a copy before 3.0.0 kept none of theirs: then they stay)
	for _, k in ipairs({ "raidsum", "raidclick" }) do if type(own[k]) == "boolean" then opts[k] = own[k] end end
	if own.paused ~= nil then ch.paused = own.paused == true end
	if type(own.caster) == "string" then ch.caster = own.caster end
	W.Fire("SETTINGS", "drive")
	return true
end

-- TY says what this window is, L or H, so a Warlock invited out of the group is a Warlock in the crew list at once; one who
-- cannot summon only clicks: H
local function sayYes(name)
	DR.Whisper(name, "TY", (DR.IsWarlock and DR.IsWarlock() and not DR.CantSummon(W.myKey)) and "L" or "H")
end

-- The invited side answers the card: Yes joins this captain's crew.
function DR.AnswerOffer(fromName, yes)
	local k = W.Key(fromName)
	if not k then return false end
	local p = DR.pendingOffers[k]
	if yes and not p and DR.WantedBy() ~= k then -- (3.0.0) answered or over already: nobody leaves another crew, or their own, for it. (Without one the captain answers)
		local ch = DR.char()
		if ch.captain ~= "" and W.Key(ch.captain) ~= k or #ch.crew > 0 then return false end
	end
	local name = (p and p.name) or fromName
	DR.pendingOffers[k] = nil
	W.Log("offer.answer", yes and "i-say-yes" or "i-say-no", k)
	W.Rested("comm")
	if not yes then
		DR.Whisper(name, "TN")
		DR.BlockedSaidNo(k)
		saidNo(k)
	end
	if yes then
		local ch = DR.char()
		-- (3.0.0) one of my own crew asked me: they leave my crew first, or each of us would be in the other's. Only one who joined me
		-- after they asked: who asks is a captain, whatever my list still says, and a copy before 3.0.0 forgets its ask at this TL
		local mine = ch.captain == "" and p and p.joined and DR.CrewEntry(k)
		if mine and mine.app ~= false then DR.Whisper(name, "TL") end
		sayYes(name)
		-- (3.0.0) whoever followed me is told below that they are free: what they say from now on counts, and not what they said before
		for f, whom in pairs(DR.follows) do if whom == W.myKey then DR.follows[f], joinedAt[f] = nil, nil end end
		if DR.BlockEntry(k) then DR.Unblacklist(name) end -- (2.9.15) the card said they are blocked (DR.BlockedMayAsk)
		DR.WasCrew(k, "seen")
		-- (3.0.0) the minute without a second card is for a player who gave no yes: taken out again and asked again, they get one
		if DR.offerShownAt then DR.offerShownAt[k] = nil end
		-- leaving an earlier crew: the old captain (or, if I was a captain, my crew) is told with TL
		-- (the same message LeaveCrew sends; an old window treats it as that member leaving)
		if ch.captain ~= "" then
			if W.Key(ch.captain) ~= k then
				DR.Whisper(ch.captain, "TL")
				DR.peers[W.Key(ch.captain) or "?"] = nil
				DR.RestoreOwnConfig() -- (the new captain's CFG keeps my own values aside afresh)
			end
		else
			for _, m in ipairs(ch.crew) do
				if W.Key(m.name) ~= k and m.app ~= false then DR.Whisper(m.name, "TL") end
			end
		end
		for _, m in ipairs(ch.crew) do
			if W.Key(m.name) ~= k then DR.peers[W.Key(m.name) or "?"] = nil end
		end
		DR.StopFollowing()
		ch.crew = {}
		ch.captain = W.Clean(name, 48)
		ch.openAt, ch.priceAt = 0, 0 -- (what I clicked before is no word in this crew)
		ch.wizard = true
		DR.KeepOwnConfig() -- (before any CFG, SVC or PAU of the new captain can overwrite my own)
		forgetCrewState()
		-- (the captain's crew list replaces mine once its CRW comes)
		DR.on = DR.on or (DR.Lock and DR.Lock() ~= "rr")
		if W.InGroup() then DR.Hello(true) end
		lastSettings(true)
	end
	-- (2.9.15) somebody else asked too: told no when I joined this crew, their card comes when I did not
	for k2, p2 in pairs(DR.pendingOffers) do
		if yes then
			DR.pendingOffers[k2] = nil
			DR.Whisper(p2.name, "TN")
		else
			W.After(1, function()
				if DR.pendingOffers[k2] == p2 then W.Fire("DRIVE_OFFER", p2.name, p2.service) end
			end)
			break
		end
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
	return true
end

-- The captain takes a member off the crew (they are told).
function DR.RemoveCrew(name)
	local k = W.Key(name)
	if not k then return false end
	local m = DR.CrewEntry(k)
	local who = m and m.name or name
	W.Log("crew.out", DR.IsCaptain() and "i-removed-them" or "i-took-them-off-my-copy", k)
	if DR.IsCaptain() then
		DR.WasCrew(k, "out")
		DR.DropCrewMember(k)
		DR.offers[k] = nil
		if not m or m.app ~= false then DR.Whisper(who, "TL") end
		DR.SendCrew()
		return true
	end
	-- a member edits only its own copy
	return DR.DropCrewMember(k)
end

-- Leave the crew I am in (a member), or break up mine (a captain).
function DR.LeaveCrew()
	local ch = DR.char()
	W.Log("crew.out", ch.captain ~= "" and "i-left" or "i-ended-my-crew", ch.captain ~= "" and ch.captain or nil)
	if ch.captain ~= "" then
		DR.Whisper(ch.captain, "TL")
		DR.peers[W.Key(ch.captain) or "?"] = nil
		DR.StopFollowing()
		saidNo(W.Key(ch.captain))
		ch.captain = ""
		DR.RestoreOwnConfig()
	else
		for _, m in ipairs(ch.crew) do
			if m.app ~= false then DR.Whisper(m.name, "TL") end
			DR.WasCrew(W.Key(m.name), "out")
		end
	end
	for _, m in ipairs(ch.crew) do DR.peers[W.Key(m.name) or "?"] = nil end
	ch.crew = {}
	forgetCrewState()
	for k in pairs(DR.offers) do DR.offers[k] = nil end
	W.Fire("DRIVE_CREW")
	DR.Changed()
	return true
end

-- The captain's CRW: my crew is the list (without me).
local function applyCrew(list)
	local ch = DR.char()
	local crew = {}
	local seen = {}
	for pair in tostring(list or ""):gmatch("[^,]+") do
		local name, role = pair:match("^%s*(.-)%s*:%s*([LHPS])%s*$")
		local k = name and W.Key(name)
		if k and k ~= W.myKey and not seen[k] and #crew < 8 then
			seen[k] = true
			crew[#crew + 1] = { name = W.Clean(name, 48), role = (role == "L" or role == "S") and "lock" or "helper",
				app = role ~= "P" and role ~= "S" }
		end
	end
	ch.crew = crew
	W.LogState("crew.list", "from-captain", ch.captain, #crew)
	for k in pairs(seen) do DR.WasCrew(k, "seen") end
	-- a Warlock the captain removed who stays in the party is no longer a crew peer (her shards, her line)
	local capKey = ch.captain ~= "" and W.Key(ch.captain) or nil
	for k in pairs(DR.peers) do
		if not seen[k] and k ~= capKey then DR.peers[k] = nil end
	end
	for _, m in ipairs(crew) do
		local k = W.Key(m.name)
		local c = k and DR.customers[k]
		if c and not c.crewRide then
			DR.customers[k] = nil
			W.Fire("DRIVE_REMOVED", c, "crew")
		end
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
end

-- The card for an offer. (2.9.15) Asked again while it waits: the same one, five minutes more. After a No: a new one, but one card a
-- minute for each captain; it comes by itself when the minute is over.
local function showOffer(key, sender, raid)
	local now = GetTime()
	-- (2.9.9) the card shows Wuber's own words only: "raid" picks the raid card, any other text is not shown
	local service = raid and "raid" or ""
	local waits = DR.pendingOffers[key]
	DR.pendingOffers[key] = { name = sender, service = service, at = now, wall = wall(), joined = waits and waits.joined or nil }
	if waits and waits.service == service then W.Log("offer.heard", "card-stands-already", key) DR.Changed() return end
	DR.offerShownAt = DR.offerShownAt or {}
	local shownAt = DR.offerShownAt[key]
	local rest = shownAt and math.max(0, OFFER_SHOWN - (now - shownAt)) or 0
	DR.offerShownAt[key] = now + rest
	W.Log("offer.heard", rest > 0 and "card-when-the-minute-is-over" or "card", key, raid and "raid" or nil)
	if rest <= 0 then
		W.Fire("DRIVE_OFFER", sender, service)
	else
		W.After(rest, function()
			local o = DR.pendingOffers[key]
			if o then W.Fire("DRIVE_OFFER", o.name, o.service) end
		end)
	end
	DR.Changed()
end

local function inCrewOf(key) return DR.CaptainKey() == key and not DR.IsCaptain() end

-- (3.0.0) My own captain asks me: their list lost me while my window was closed (a "removed" reaches nobody who is logged out).
-- I said yes to this captain before and never left, so the yes goes back by itself. The settings my window keeps for the crew
-- stay: the captain may only be asking twice.
local function rejoin(key, sender, raid)
	W.Log("offer.heard", "my-own-captain", key)
	W.After(REJOIN_AFTER, function()
		if not inCrewOf(key) then showOffer(key, sender, raid) return end
		sayYes(sender)
		if W.InGroup() then DR.Hello(true) end
	end)
end

-- (3.0.0) A yes I can't use: my offer ran out, was taken back or was forgotten by a /reload, or I am no captain any more. That
-- window believes it is in my crew, so it is told that it is not (the TL a removed member gets).
local lateTold = {}
function lateYes(key, sender)
	local now = GetTime()
	if lateTold[key] and now - lateTold[key] < LATE_EVERY then return end
	local m = DR.IsCaptain() and DR.CrewEntry(key)
	if m and m.app ~= false then return end -- (they are in it)
	lateTold[key] = now
	W.Log("offer.answer", DR.IsCaptain() and "yes-without-an-open-offer" or "yes-but-i-am-no-captain", key)
	crewWhisper(sender, nil, "TL")
end

-- (3.0.0) A captain who is no Warlock runs the service as soon as one who can summon is in the crew (as DR.AddPlainHelper has it)
local function runsNow()
	local ch = DR.char()
	local choose = DR.ChoosesCaster()
	if DR.IsWarlock() or not DR.IsCaptain() or DR.Mode() == "raid" or choose and #ch.summoners > 0 then return end
	for _, m in ipairs(ch.crew) do
		if m.role == "lock" and not DR.CantSummon(W.Key(m.name)) then
			if not choose then ch.runner = true return end
			DR.AddSummoner(m.name) -- (the driver chooses who summons: nobody is on that list yet)
		end
	end
end

-- They said yes. says: "L" or "H", what their window is; o: my offer
local function joined(key, sender, says, o)
	local app = DR.apps[key]
	local class = (app and app.class) or (DR.UnitClassKey and DR.UnitClassKey(key))
	local role = (class == "WARLOCK" or (app and app.role == "L") or says == "L") and "lock" or "helper"
	if DR.NoWarlock(key) then role = "helper" end -- (2.9.6) the class the game gives counts
	local fresh = DR.CrewEntry(key) == nil
	if not DR.SetCrewMember(o.name or sender, role, true) then
		-- the crew is full (8 beside the captain): she is not in the list, so tell her, and the captain
		o.state = "no"
		W.Log("offer.answer", "crew-full", key)
		DR.Whisper(sender, "TL")
		DR.Alert(W.Lf("Crew is full (%d players)", DR.CREW_MAX), "warn")
		W.Fire("DRIVE_CREW")
		DR.Changed()
		return
	end
	o.state, otherCrews[key] = "yes", nil -- (no captain of their own any more)
	W.Log("crew.link", "joined-me", key, role)
	local card = DR.pendingOffers[key] -- (they had asked me as well: DR.AnswerOffer)
	if card then card.joined = true end
	DR.follows[key], joinedAt[key] = W.myKey, GetTime()
	if DR.BlockEntry(key) then DR.Unblacklist(o.name or sender) end -- (2.9.15) I asked them into my crew
	-- a raid pick summons; so does a Warlock who joins a runner that is no Warlock, and one who joins after the setup
	-- wrote down who summons (with nobody there yet: the driver alone): last in the order. One already in the crew
	-- stays as the driver ticked them. One who cannot summon is never put on it. (3.0.0) Nobody chooses: there is no list.
	local chosen = DR.char().summoners
	if (o.kind == "raid" or DR.Mode() == "raid" or DR.ChoosesCaster()) and role == "lock" and says ~= "H" and not DR.CantSummon(key) and DR.AddSummoner and (o.kind == "raid" or (DR.Role() == "driver" and not DR.IsWarlock())
		or (fresh and type(chosen) == "table" and #chosen > 0)) then
		DR.AddSummoner(o.name or sender)
	end
	if o.kind ~= "raid" then runsNow() end
	local list = DR.CrewList()
	DR.Send("CRW", list)
	for _, m in ipairs(DR.char().crew) do
		if m.app ~= false and not (DR.units[W.Key(m.name) or "?"]) and not DR.KnownOffline(m.name) then
			DR.CrewWhisper(m.name, "CRW", list)
		end
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
end

-- (2.9.15) Their hello says whose crew they are in. Mine, though I have no yes from them: the yes got lost, and this one counts
-- while my offer waits, or they stood on my list, I did not take them off it and they did not leave (the list was lost); never of
-- somebody on the block list. (3.0.0) I took them off while
-- their window was closed, or left them for another captain's crew: they are told, or no other crew could have them. Mine, and nothing
-- is known here: it is only their word, so they are no crew here; nobody puts them out either. My own captain: settle, below.
local ringWord = {} -- [key] = the word of their last hello on that (ringSays): "1", "0", nil (none)
function heardFollows(key, name, p)
	local cap = p[15] ~= "-" and W.Key(p[15]) or false
	if cap ~= W.myKey and joinedAt[key] and GetTime() - joinedAt[key] < 5 then return end -- (sent before their yes, come behind it)
	local was = DR.follows[key]
	DR.follows[key], ringWord[key] = cap, p[16]
	if cap == W.myKey then
		local m, o = nil, nil
		if DR.IsCaptain() then m, o = DR.CrewEntry(key), DR.offers[key] end
		if o and GetTime() - o.at > OFFER_TTL then o = nil end
		if m and m.app ~= false then
			if o and o.state == "waiting" then o.state = "yes" end
		elseif o and (o.state == "waiting" or o.state == "noapp") or (m or DR.IsCaptain() and DR.WasMine(key)) and not DR.BlockEntry(key) then
			joined(key, name, p[8], o or {})
			return
		elseif DR.WasCrew(key) == "out" or not DR.IsCaptain() and DR.CaptainKey() ~= key then
			lateYes(key, name)
		elseif not DR.IsCaptain() then
			settleSoon()
		end
	end
	if was ~= cap then
		W.Fire("DRIVE_CREW")
		DR.Changed()
	end
end

-- (3.0.0) Two windows that follow each other: both asked and both said yes, and an older Wuber saves them like that. No window is the
-- captain, so one of the two becomes it by itself and keeps the list, the price and the settings: whoever leads the group, else the first
-- by name. The other window stays as it is: it follows that one already.
-- Only when their own window says that it follows me (2.9.15 and later; an older one says nothing about it, and nobody guesses), and only
-- when both windows say that they may ("1" in the hello): no rider on the list, nobody blocked or hidden, no own ride, and no second time
-- within ten minutes. While one of them may not, all stays as it is. A window before 3.0.0 can't say it, nor become the captain: then I do,
-- once it has answered my hello without that word, and only while nobody else is in the group but my crew list: anybody else may be a rider
-- in its car that my window does not know of, and my settings would close that car.
-- Nothing makes a captain follow somebody by itself, so this can never go to and fro. Everybody else who follows somebody of this crew (a
-- chain, a ring of three) is told that they are in no crew, and the captain's window has the button that asks them.
local SETTLE_AFTER, OLDER_WAIT, NO_SECOND = 1, 6, 600
local ringWith, ringAt, tookAt = nil, nil, nil -- who I am in a ring with, since when; when I last became the captain by myself
local bothSaid = {} -- [key] = what their window is, "L" or "H": their yes to me, just after mine to them
local tied = {} -- [key] = when we both said yes and I became the captain

local function here(k) return k ~= nil and DR.units[k] ~= nil end
local function nameOf(k) return DR.apps[k] and DR.apps[k].name or DR.units[k] and W.UnitName(DR.units[k]) end
local function barred(k) return DR.IsRider(k) == "rider" or DR.BlockEntry(k) ~= nil or W.HiddenByMe ~= nil and W.HiddenByMe(k) end

-- My captain, when they follow me and are here
local function ring()
	local k = not DR.IsCaptain() and DR.CaptainKey() or nil
	return k and DR.follows[k] == W.myKey and here(k) and DR.apps[k] and DR.WasCrew(k) ~= "out" and k or nil
end

local function maySettle(k)
	if barred(k) or W.RideActive() or tookAt and GetTime() - tookAt < NO_SECOND then return false end
	for _, c in pairs(DR.customers) do if not c.crewRide and c.state ~= "done" then return false end end
	return true
end

-- An older window (no word in its hello), and somebody in the group who is neither of us nor on my list
local function mayHaveRider(k)
	if W.VerAtLeast(DR.apps[k] and DR.apps[k].version, NAMES_VER) or ringWord[k] then return false end
	for _, p in ipairs(DR.Roster()) do
		if p.key ~= k and p.key ~= W.myKey and not DR.CrewEntry(p.key) then return true end
	end
	return false
end

function ringSays()
	local k = ring()
	return k and (maySettle(k) and "1" or "0") or nil
end

-- I am the captain from now on. k: who follows me (nil: their yes comes next)
local function takeOver(k)
	local ch = DR.char()
	local open, crew, name, app = DR.Selling(), ch.crew, k and nameOf(k), DR.apps[k or ""]
	ch.crewOwn = nil -- (there was no captain: what this window shows is what the two drove with)
	ch.captain, ch.crew, ch.drive, ch.followsOpen = "", {}, open, nil
	forgetCrewState()
	for _, m in ipairs(crew) do
		local e = W.Key(m.name)
		if e and not barred(e) then DR.SetCrewMember(m.name, m.role, m.app) end
	end
	if name then
		tookAt, bothSaid[k] = GetTime(), nil
		DR.SetCrewMember(name, app and app.role == "L" and not DR.NoWarlock(k) and "lock" or "helper", true)
	end
	runsNow()
	DR.Hello()
	DR.SyncOut()
	W.Fire("DRIVE_CREW")
	DR.Changed()
end

local function settle()
	local k = ring()
	if k ~= ringWith then
		ringWith, ringAt = k, GetTime()
		if k then DR.Hello(true) end -- (my word for it; they answer)
	end
	if not k or not maySettle(k) or ringWord[k] == "0" then return end -- (their next hello looks again)
	if ringWord[k] == "1" then
		local mine, theirs = DR.IsLeader(), DR.IsLeaderKey(k)
		if mine and not theirs or mine == theirs and W.myKey < k then takeOver(k) end
	elseif (bothSaid[k] or DR.apps[k].at - ringAt > 1) and not W.VerAtLeast(DR.apps[k].version, NAMES_VER) then
		local wait = ringAt + OLDER_WAIT - GetTime()
		if wait > 0 then settleSoon(wait)
		elseif not mayHaveRider(k) then takeOver(k)
		elseif bothSaid[k] then -- (no saved pair but a Yes of just now: as with any Yes that comes too late)
			bothSaid[k], DR.follows[k] = nil, nil
			lateYes(k, nameOf(k))
		end
	end
end

-- (one look is due at a time, the earliest)
local lookAt = nil
function settleSoon(s)
	local at = GetTime() + (s or SETTLE_AFTER)
	if lookAt and lookAt <= at then return end
	lookAt = at
	W.After(s or SETTLE_AFTER, function()
		if lookAt ~= at then return end
		lookAt = nil
		if DR.on and W.InGroup() then settle() end
	end)
end

-- Both of us asked and both clicked Yes just now. In a group the hellos settle it, as above. In none, the first by name becomes the captain
-- at once, with the other's yes in hand, and the list goes to them. An older Wuber can't do that: when it is the first one, I do it after
-- OLDER_WAIT. It may also tell me that I am not in its crew (TL), and stays in mine: then I do it right then. A window with a rider on its
-- list does not, nor one beside an older window that may have one: it tells the other one so (TL).
local function bothYes(key, name)
	local says = bothSaid[key]
	if not says or DR.follows[key] ~= W.myKey then return end
	bothSaid[key] = nil
	if here(key) and mayHaveRider(key) then DR.follows[key] = nil lateYes(key, name) return end
	if DR.CaptainKey() == key then takeOver() end
	tied[key] = GetTime()
	if DR.IsCaptain() and not DR.CrewEntry(key) then joined(key, name, says, {}) end
end
local function bothSaidYes(key, name, says)
	tookAt = nil -- (the players' own clicks)
	if not here(key) and not maySettle(key) then lateYes(key, name) return end
	DR.follows[key], bothSaid[key] = W.myKey, says or "H"
	if here(key) then settleSoon() return end
	W.After(W.myKey < key and 0 or OLDER_WAIT, function() -- (no leader counts here: whoever is alone leads themselves)
		if not here(key) then bothYes(key, name) end
	end)
end

-- My captain's list. (3.0.0) Who sends one is a captain and follows nobody, whatever I heard before
local function heardList(key, list)
	listNamesMe(key, list)
	if DR.follows[key] == W.myKey then DR.follows[key], bothSaid[key] = nil, nil end
	applyCrew(list)
end

local function heardWhisper(kind, key, sender, p)
	-- round 9: the customer book (BKH, BKQ, BKR: Drive.Book checks it is my own crew)
	if DR.BookHeard and DR.BookHeard(kind, key, sender, p) then return end
	local now = GetTime()
	if kind == "TO" then
		if W.HiddenByMe and W.HiddenByMe(key) then W.Log("offer.heard", "on-my-hidden-list", key) return end
		if DR.BlockEntry(key) and not DR.BlockedMayAsk(key) then W.Log("offer.heard", "on-my-blocked-list", key) return end
		if inCrewOf(key) then rejoin(key, sender, p[3] == "raid") else showOffer(key, sender, p[3] == "raid") end
		return
	end
	if kind == "TY" or kind == "TN" then
		local o = DR.offers[key]
		if not o or now - o.at > OFFER_TTL or not DR.IsCaptain() then
			W.Log("offer.answer", not DR.IsCaptain() and "i-am-no-captain" or o and "offer-too-old" or "no-open-offer", key, kind)
			if kind == "TN" then return end
			local m = DR.IsCaptain() and DR.CrewEntry(key)
			-- (3.0.0) blocked or hidden, and never asked: no answer goes out
			if (DR.BlockEntry(key) or W.HiddenByMe and W.HiddenByMe(key)) and not o and not DR.WasCrew(key) then return end
			if m and m.app == false and not DR.BlockEntry(key) then joined(key, sender, p[3], {})
			elseif inCrewOf(key) then -- (3.0.0) both asked and both said yes: we follow each other now
				bothSaidYes(key, sender, p[3])
			else lateYes(key, sender) end
			return
		end
		W.Log("offer.answer", kind == "TY" and "they-say-yes" or "they-say-no", key, o.state)
		if o.state == "yes" or o.state == "no" then return end -- (2.9.9) one offer, one answer: the same one again changes nothing
		if kind == "TN" then
			o.state = "no"
		else
			joined(key, sender, p[3], o)
			return
		end
		W.Fire("DRIVE_CREW")
		DR.Changed()
		return
	end
	if kind == "TL" then
		local ch = DR.char()
		if ch.captain ~= "" and W.Key(ch.captain) == key then
			-- my captain removed me
			W.Log("crew.out", "captain-removed-me", key)
			DR.StopFollowing()
			listNamesMe(key, "")
			ch.captain, ch.crew = "", {}
			DR.RestoreOwnConfig()
			forgetCrewState()
			DR.peers = DR.peers or {}
			for k in pairs(DR.peers) do DR.peers[k] = nil end
			W.Print(W.Lf("you are no longer in %s's crew.", W.ShowName(sender, "driver", "full")))
			bothYes(key, sender)
		elseif tied[key] and now - tied[key] < 3 then return -- (an older Wuber's answer to my yes, come behind their own yes: bothYes)
		elseif DR.IsCaptain() and DR.CrewEntry(key) then
			W.Log("crew.out", "member-left", key)
			DR.DropCrewMember(key)
			DR.WasCrew(key, "left") -- (back by an ask and a yes, not by their hello)
			-- (3.0.0) an ask that still waits stays: their yes may come right behind this
			if DR.offers[key] and DR.offers[key].state ~= "waiting" then DR.offers[key] = nil end
			DR.follows[key] = nil
			DR.SendCrew()
		end
		W.Fire("DRIVE_CREW")
		DR.Changed()
		return
	end
	if kind == "CRW" then
		local ch = DR.char()
		if ch.captain ~= "" and W.Key(ch.captain) == key then heardList(key, p[3]) else W.Log("crew.list", "not-from-my-captain", key) end
		return
	end
	if kind == "STAY" then
		local rk = DR.ResolveKey and DR.ResolveKey(sender) or key
		if rk and rk ~= W.myKey and DR.TrustKey(rk) and DR.units[rk] and DR.Apply then
			DR.Apply("STAY", rk, p[3])
		end
		return
	end
end

---------------------------------------------------------------------------
-- Hearing
---------------------------------------------------------------------------

local GROUP_KINDS = { CFG = true, PAU = true, SVC = true, TPL = true, ASK = true, ADD = true, TURN = true, DROP = true, GR = true, FAIL = true,
	THX = true, HELP = true, CAST = true, ["END"] = true, PAID = true, BACK = true, ST = true, BLK = true, UBL = true,
	-- 2.1 raid summons: queue add, drop, move to top, channel started
	RA = true, RD = true, RT = true, CH = true,
	-- (#72) a crew window whispered an asker (Drive.AutoReply): the one hour holds on every own window
	RPL = true,
	-- (2.6.3 14c) what a clicker on my own window heard in public chat (Drive.Leads): info only
	HRD = true, STAY = true,
	-- two Warlocks: "my portal is up for <name>", every few seconds while it is (an older Wuber skips it)
	CU = true }
local LEAD_KINDS = { CFG = true, PAU = true, SVC = true, TPL = true }
local CREW_WORDS = { TO = true, TY = true, TN = true, TL = true, CRW = true, STAY = true, BKH = true, BKQ = true, BKR = true } -- (for the log)

-- (2.9.6) Settings that do not count here (a leading crew window that is not marked as my own): only the open sign of a CFG
-- does (DR.LeadOpen). The player hears why when something would have changed: a leader's window says the crew's settings again
-- whenever somebody joins. LEFT_WAIT s later, because a captain's own crew list comes after their settings.
local LEFT_WAIT = 5
local function settingsLeft(kind, key, p)
	local ch, opts = DR.char(), DR.opts()
	local same = false
	if kind == "CFG" then
		same = DR.LeadOpen(key, p[3] == "1") and W.Int(p[4]) == ch.price and W.Int(p[5]) == DR.MaxGroup()
			and p[6] == (opts.kickAfter and (opts.kickNow and "2" or "1") or "0") and p[7] == opts.whisperMode and (p[8] or "") == (ch.dest or "")
	elseif kind == "SVC" then
		same = (p[3] or "") == (ch.service or "") and (p[4] or "") == table.concat(opts.keywords or {}, " ")
	end
	if not same and DR.Role() == "driver" then W.After(LEFT_WAIT, function() DR.SteerRefused(key) end) end
end

local function onAddon(prefix, text, ch, sender)
	prefix, text, ch, sender = plain(prefix), plain(text), plain(ch), plain(sender)
	if prefix ~= DR.TPREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
	if DR.Lock and DR.Lock() == "rr" then W.LogState("crew.drop", "other-addon-drives") return end
	if #text > 255 then W.Log("crew.drop", "too-long", sender) return end
	local p = W.Split(text)
	local kind = p[1]
	local v = W.Int(p[2])
	if not kind or not v or v > DR.TPROTO then W.Log("crew.drop", "not-this-protocol", sender, v) return end
	for i = 3, #p do p[i] = W.Clean(p[i], MAX_BYTES) end
	if ch == "WHISPER" then
		local key = W.Key(sender)
		if not key or key == W.myKey then return end
		DR.comm.heard = DR.comm.heard + 1
		W.Log("crew.got", CREW_WORDS[kind] and kind or "other", key)
		heardWhisper(kind, key, sender, p)
		return
	end
	if ch ~= "PARTY" and ch ~= "RAID" then return end
	if not DR.on then W.LogState("crew.drop", "driving-is-off") return end
	local key = DR.ResolveKey and DR.ResolveKey(sender) or W.Key(sender)
	if not key or key == W.myKey then return end
	if not DR.units[key] then
		if DR.SyncRoster then DR.SyncRoster() end
		if not DR.units[key] then W.Log("crew.drop", "not-in-my-group", key) return end -- not in my group
	end
	DR.comm.heard = DR.comm.heard + 1
	local name = W.UnitName(DR.units[key]) or sender
	if kind == "HI" then
		-- round 11: "a newer Wuber is out" (Net.Update), under the game's own sender key (not ResolveKey's match)
		if W.HeardVersion then W.Safe("version", W.HeardVersion, W.Key(sender), p[3]) end
		heardHello(key, name, p)
		return
	end
	if kind == "CRW" then
		local chr = DR.char()
		if chr.captain ~= "" and W.Key(chr.captain) == key then heardList(key, p[3]) else heardOtherCrew(key, p[3]) end
		return
	end
	if kind == "CFG" then keepSettings(key, text) end
	if kind == "RQ" or kind == "RN" then
		-- a raider's own "Summon me" (or cancel): only ever about the sender
		if DR.RaidHeard then DR.RaidHeard(kind, key, name) end
		return
	end
	if kind == "IOU" then return end -- (3.0.0) an older Wuber's raincheck
	if not GROUP_KINDS[kind] then W.Log("crew.drop", "unknown-kind", key) return end
	if not DR.TrustKey(key) then
		W.LogState("crew.drop", "not-in-my-crew", key, nil, "drop" .. key)
		-- a raider's own window follows the raid queue of the raid's runner (display only)
		if DR.RaidMirror then DR.RaidMirror(kind, key, p[3], p[4], p[5]) end
		if kind == "CFG" and key == raidRunner and not (p[10] == "raid" and p[11] == "1") then
			raidRunner = nil
			if DR.raidRows and next(DR.raidRows) ~= nil and not (DR.RaidOn and DR.RaidOn()) then
				for rk in pairs(DR.raidRows) do DR.raidRows[rk] = nil end
				W.Fire("DRIVE_RAID")
				DR.Changed()
			end
		end
		return
	end
	if LEAD_KINDS[kind] then
		-- a pause from a crew Warlock counts too (any window's Pause stops the invites, as in
		-- Ritual Rides); a helper can't pause, and nobody else changes price or messages
		local m = DR.CrewEntry(key)
		local pauses = kind == "PAU" and m ~= nil and m.role == "lock" and m.app ~= false
		if kind == "CFG" then DR.HeardSign(key, p) end -- (3.0.0)
		if kind == "CFG" then DR.LeadSign(key, p[3] == "1", p[10] ~= "raid" and p[18] ~= "1") end
		if kind == "SVC" then DR.LeadCasts(key, p[5]) end
		if not (DR.IsLeaderKey(key) or DR.CaptainKey() == key) and not pauses then W.Log("settings.refused", "not-captain-or-leader", key, kind) return end
		-- (2.9.6) my own crew: settings come only from my own windows. A crew Warlock's Pause still stops the invites (one
		-- click resumes), and their Resume ends only the pause they made.
		if DR.IsCaptain() and not DR.SteerKey(key) then
			local paused = DR.char().paused == true
			if kind == "PAU" and (p[3] == "1") == paused then return end -- (nothing would change)
			if not (pauses and (p[3] == "1" or DR.pausedBy == key)) then
				W.Log("settings.refused", "not-marked-as-my-own-window", key, kind)
				settingsLeft(kind, key, p)
				return
			end
		end
	end
	if kind == "RPL" then
		if DR.ReplyHeard then DR.ReplyHeard(p[3]) end
		return
	end
	if kind == "HRD" then
		if DR.Heard then DR.Heard(key, p[3], p[4], p[5]) end
		return
	end
	-- round 9: the captain's passphrase setting (CFG field 12) for this window (Drive.Net)
	if kind == "CFG" and DR.PassHeard then DR.PassHeard(key, p[14]) end
	-- 2.5.1: the captain's "Keep driving with clickers offline" (CFG field 13), so this window holds as the runner's does
	if kind == "CFG" and DR.ClickersOfflineHeard then DR.ClickersOfflineHeard(key, p[15]) end
	-- 2.6.4: the captain's Last Ride state (CFG field 14)
	if kind == "CFG" and DR.LastRideHeard then DR.LastRideHeard(key, p[16]) end
	-- 2.7.5: the captain's "Take the next rider while one is on the way" (CFG field 15)
	if kind == "CFG" and DR.TakeNextHeard then DR.TakeNextHeard(key, p[17]) end
	-- 2.9.1: the captain's "Take turns" (CFG field 16), so every window sorts the summoners by shards alike
	if kind == "CFG" and DR.TakeTurnsHeard then DR.TakeTurnsHeard(key, p[18]) end
	-- 2.9.1: the captain's WUBER HOUR active state (CFG field 17)
	if kind == "CFG" and DR.WuberHourHeard then DR.WuberHourHeard(key, p[19]) end
	local was = DR.char().drive == true
	if DR.Apply then DR.Apply(kind, key, p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13]) end
	if kind == "CFG" and (DR.char().drive == true) ~= was then DR.FollowOpen(not was) end -- (3.0.0: an older captain's window)
end

W.On("CHAT_MSG_ADDON", onAddon)

-- In my group and online, by the group as the game has it now (the first seconds after a /reload too).
local function standsHere(k)
	for _, p in ipairs(DR.Roster()) do
		if p.key == k then return DR.Online(p.unit) ~= false end
	end
	return false
end

-- The game says nobody of that name is playing: a crew offer still waiting for that name is dropped. (3.0.0) Not when they stand in
-- my group, online: the offer stays, their row has "Add anyway" at once, and nothing says that they are offline.
W.On("CHAT_MSG_SYSTEM", function(text)
	local who = type(W.NotFoundName) == "function" and W.NotFoundName(text)
	local k = who and W.NotFoundKey(text)
	local o = k and DR.offers[k]
	if not o or o.state ~= "waiting" then return end
	local b = asks[k]
	if not o.quiet and standsHere(k) then
		W.Log("offer.unsent", "bounced-but-in-my-group", k)
		o.state, o.bounced = "noapp", true
		if b and not b.done then b.n, b.last = b.n - 1, clock() end -- (neither reached nor offline: not in the click's count)
		W.Fire("DRIVE_CREW")
		DR.Changed()
		return
	end
	W.Log("offer.unsent", "bounced-no-player-of-that-name", k)
	DR.offers[k] = nil
	if o.quiet then -- (2.9.5) nobody clicked for this one: nothing is said
	elseif b and not b.done then
		notOnline(b, k, o.name or who)
		if b.n == 1 then report(b) end
	else
		W.Print(W.Lf("Nobody called %s is online, so that crew offer is gone.", W.ShowName(o.name or who, "driver", "full")))
	end
	W.Fire("DRIVE_CREW")
	DR.Changed()
end)

-- The game's "No player named" line for a crew whisper of mine is hidden: one line for each whisper that left (W.ExpectNotFound
-- above, spent by W.OwnNotFound in Net.Base, shared with Drive.Book's sync), so a second line about that name (the player's
-- own /w) stays.

W.OnLogin(function()
	local add = (type(ChatFrame_AddMessageEventFilter) == "function" and ChatFrame_AddMessageEventFilter)
		or (type(ChatFrameUtil) == "table" and type(ChatFrameUtil.AddMessageEventFilter) == "function"
			and function(event, fn) return ChatFrameUtil.AddMessageEventFilter(event, fn) end) or nil
	if add then
		pcall(add, "CHAT_MSG_SYSTEM", function(frame, _, msg)
			local ok, hide = pcall(W.OwnNotFound, frame, msg)
			return ok and hide == true
		end)
	end
end)
DR.OnTeamAddon = onAddon -- tests

-- "No answer in 20 s and not a Wuber contact": the wizard offers "Add anyway".
function DR.OfferTick()
	local now = GetTime()
	for k, p in pairs(DR.pendingOffers) do -- (2.9.15) the card goes too (UI.Driver.Mini)
		if now - p.at > OFFER_TTL then
			DR.pendingOffers[k] = nil
			W.Log("offer.card", "offer-over", k)
			W.Fire("DRIVE_CREW")
			DR.Changed()
		end
	end
	for k, o in pairs(DR.offers) do
		if not o.late and not o.quiet and (o.state == "waiting" or o.state == "noapp") and now - o.at > NOAPP_AFTER then -- (the Crew page says what to look at)
			o.late = true
			W.Fire("DRIVE_CREW")
			DR.Changed()
		end
		if o.state == "waiting" and now - o.at > NOAPP_AFTER and not isContact(k) and not DR.apps[k] then
			o.state = "noapp"
			W.Log("offer.answer", "none-in-20-seconds", k)
			W.Fire("DRIVE_CREW")
			DR.Changed()
		elseif o.state == "waiting" and now - o.at > OFFER_TTL then
			-- a Yes would now be ignored (see OFFER_TTL): stop saying "Waiting for X to tap Yes"
			W.Log("offer.answer", "none-in-5-minutes", k)
			DR.offers[k] = nil
			W.Fire("DRIVE_CREW")
			DR.Changed()
		elseif now - o.at > OFFER_TTL * 4 and o.state ~= "waiting" then
			DR.offers[k] = nil
		end
	end
end

local registered = false
function DR.StartTeam()
	if registered then return end
	registered = true
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, DR.TPREFIX)
	end
end

-- The prefix is registered at login for every character (the alert character and helpers
-- hear offers and alerts too), unless an old Ritual Rides drives.
W.OnLogin(function()
	if DR.Lock and DR.Lock() == "rr" then return end
	DR.StartTeam()
	-- characters the engine doesn't run on still answer offers on a slow tick
	if not DR.on then
		W.Every(1, function()
			DR.FlushComm()
			DR.OfferTick()
		end)
	end
end)
