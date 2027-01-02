-- Module: Net.Transport
-- Purpose: The one outgoing queue: token bucket, priorities, transmit, W.SendChannel / W.SendTo
--   / W.FlushQueue; groups, invites and summons (W.Invite, W.AcceptInvite,
--   W.AcceptSummon...).
-- API: W.FlushQueue, W.QueueLength, W.SendChannel, W.SendChannelOn (Net.Channels' tests: a D on one named channel), CX.send, W.SendTo, W.InGroupWith, W.Invite,
--   W.LeaveGroup, W.ListenOnly (3.0.0), W.AcceptInvite, W.AcceptSummon, W.IsWarlock,
--   NETK.{CANT_SEND_PROBE,RIDE_ROOM,MAX_LOW,FLY_QUEUED,SAME_QUIET,FIRST_GAP,ROW_WAIT}, W.SendRoute / Mod.sendRoute (the guild and group route's Q or K),
--   Mod.dropped(kind) (one message given up, counted in W.net.dropped and by kind in W.net.droppedBy), Mod.answersWaiting()
--   (Net.Beacons: the waiting whispers that are not a K), Mod.flyRoom(), Mod.kRoom() (Net.Discovery: whether the outbox has room for a whispered K), and
--   Mod.summonLeft() (3.0.0: the seconds of the open summon), Mod.canTake(), Mod.summonTaken(r) and Mod.taking (3.0.0, for Net.Rides: a
--   summon taken in the game's own box),
--   Mod.turnSigns (3.0.3, Net.Beacons), Mod.queuedFor(kind, key) (Net.Flights: is there room for a flight price, is one still waiting for this player),
--   Mod.namesLeft(key, text) (set by Net.Discovery: called when a whispered K has left for that player),
--   Mod.hereNow(key) (Net.Base: a word from that player, so a remembered "offline" is over)
-- Internals: COALESCE, ROUTE, transmitRoute, enqueue, hideInvitePopup, money, whisperKind, ASK / ask (the "can this player be whispered?"
--   check before a hidden whisper; Mod.ASK holds its numbers, Mod.ask its state; counters W.net.notSent, W.net.askSilent),
--   evict, order, SAME / lastOut (the same words to the same player are not sent twice in a row: W.net.merged, W.net.mergedBy),
--   HELD_BACK (kinds not whispered to a name inside its "No player named" back-off)
-- Uses: Net.Base, Net.Community
-- Later: Drive.Queue (W.Drive.customers[key].guid, read at run time: the GUID of a whisper target), Net.Channels (mayTransmit,
--   throttled: the channel's own budget; loads before, named here because it is reached through W.Mod), Net.ChannelSpread (isName,
--   maySend, throttled: the stops' budget). A channel message
--   dropped before the game is asked (not in the channel, the budget) takes no turn of the outbox (A12 v2).
-- Events: listens ENCOUNTER_START, ENCOUNTER_END, PLAYER_ENTERING_WORLD; from the first whisper check only (never at
--   load): CAN_LOCAL_WHISPER_TARGET_RESPONSE, CHAT_MSG_SYSTEM; fires NETWORK
-- Standalone: no
-- Test: tests/net/transport_test.lua
-- From: Net.lua 819-1173 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Sending: one queue, rate-limited
---------------------------------------------------------------------------

local _, W = ...
local Mod = W.Module("Net.Transport", { "Net.Base", "Net.Community" })
local BaseMod = W.Mod("Net.Base")
local CommunityMod = W.Mod("Net.Community")
local ChanMod = W.modules["Net.Channels"] and W.Mod("Net.Channels") or {} -- (the name walk's own channel budget; loads after Net.Base; none after a /reload with the old file list)
local function stopOf(name) -- (2.9.9: Net.ChannelSpread when name is one of its stops, else nil)
	local sp = name and W.modules["Net.ChannelSpread"] and W.Mod("Net.ChannelSpread") or nil
	return sp and sp.isName(name) and sp or nil
end
local CHANNEL_KINDS, KINDS, NETK, WHISPER_TOO, address = BaseMod.CHANNEL_KINDS, BaseMod.KINDS, BaseMod.NETK, BaseMod.WHISPER_TOO, BaseMod.address
local call, fb, myKey, now = BaseMod.call, BaseMod.fb, BaseMod.myKey, BaseMod.now
local CX, comm = CommunityMod.CX, CommunityMod.comm
local plain, str, num = W.Plain, W.Str, W.Num

local queue = {}

-- One message given up unsent: counted in all (W.net.dropped) and by kind (W.net.droppedBy), so a busy driver's figures say
-- what was lost (a flight price, names for a peer) and what was not (an answer to a rider).
-- What the messages between two players' Wubers are called in the log. The others (who drives where, who knows whom) come by the hundred:
-- only what goes wrong with them is noted; how many went and came is in the figures of the last minutes.
local WORDS = { R = "ride-request", A = "ride-yes", N = "ride-no", C = "ride-cancel", S = "ride-step", P = "place-in-line", T = "rating",
	G = "portal-clicks", V = "no-summon-here", L = "landed", Y = "summon-accepted", J = "scroll", O = "food-order", W = "want-to-go" }
Mod.WORDS = WORDS
local function wordOf(kind) return WORDS[kind] or "kind-" .. tostring(kind) end
local function dropped(kind, why, target)
	W.Log("msg.unsent", why, target, wordOf(kind))
	W.net.dropped = W.net.dropped + 1
	local by = W.net.droppedBy
	if type(by) ~= "table" then
		by = {}
		W.net.droppedBy = by
	end
	kind = type(kind) == "string" and kind or "?"
	by[kind] = (by[kind] or 0) + 1
end
-- (2.9.17) The same for a channel message: a rider's question that never went is asked again (Net.ChannelSlots).
local function unsent(item, why)
	dropped(item.kind, why)
	local slots = item.kind == "Q" and W.Mod("Net.ChannelSlots")
	if slots and slots.returned then slots.returned(item.onName or W.CHANNEL) end
end

-- A waiting message leaves the queue unsent: counted, and whoever queued it with a done function is told (done(true)).
local function evict(i)
	local item = table.remove(queue, i)
	if not item then return end
	dropped(item.kind, "gave-way-too-many-waiting", item.target)
	if item.done then W.Safe("lost", item.done, true) end
end

-- The same words to the same player twice in a row: a D or an X (one family: an X between two equal Ds is news) or a K whose
-- text is exactly what last left for that player less than SAME_QUIET seconds ago is not sent again. She already holds it;
-- the second copy would only take the place of somebody's answer. Counted in W.net.merged and W.net.mergedBy[kind].
NETK.SAME_QUIET = 15
local SAME = { D = "b", X = "b", K = "k" }
local lastOut, lastOutN = {}, 0 -- key -> { b = { text, at }, k = { text, at } }
local function noteOut(item)
	local fam = SAME[item.kind]
	if not fam then return end
	local key = W.Key(item.target)
	if not key then return end
	-- (Net.Discovery keeps the names a peer has had from us: counted when the K leaves, never when it is only queued)
	if item.kind == "K" and Mod.namesLeft then W.Safe("names told", Mod.namesLeft, key, item.text) end
	local t = now()
	if lastOutN > 300 then
		lastOutN = 0
		for k, e in pairs(lastOut) do
			local keep = false
			for _, f in pairs(e) do
				if t - f.at < NETK.SAME_QUIET then keep = true end
			end
			if keep then lastOutN = lastOutN + 1 else lastOut[k] = nil end
		end
	end
	local e = lastOut[key]
	if not e then
		e = {}
		lastOut[key] = e
		lastOutN = lastOutN + 1
	end
	e[fam] = { text = item.text, at = t }
end
local function sameAsLast(key, kind, text)
	local fam = SAME[kind]
	local e = fam and lastOut[key]
	local f = e and e[fam]
	if not (f and f.text == text and now() - f.at < NETK.SAME_QUIET) then return false end
	W.net.merged = (W.net.merged or 0) + 1
	local by = W.net.mergedBy
	if type(by) ~= "table" then
		by = {}
		W.net.mergedBy = by
	end
	by[kind] = (by[kind] or 0) + 1
	return true
end

-- (2.6.6) name asked me herself, so she does not hold what I told her before, unless it left less than gap s ago (still
-- on its way to her): the next D to her goes even with the same words. SAME_QUIET stays for everything she did not ask for.
function Mod.askedAgain(name, gap)
	local key = W.Key(name)
	local e = key and lastOut[key]
	if e and e.b and now() - e.b.at >= gap then e.b = nil end
end

local tokens, lastRefill = NETK.BURST, nil
local flushPending = false
local flushWake = 0 -- when the pending flush timer fires

-- The whisper check (see "Asking the game" above W.SendTo). ASK: WAIT seconds a held whisper waits for the game's answer;
-- KEEP seconds an answer counts as fresh; SILENT_MAX unanswered waits in a session before asking is given up for good;
-- TEST_KEEP seconds a marked test whisper may wait in the queue before it stops being the test.
local ASK = { WAIT = 1, KEEP = 10, SILENT_MAX = 2, TEST_KEEP = 60, EVENT = "CAN_LOCAL_WHISPER_TARGET_RESPONSE" }
local ask = {
	held = {},        -- key -> { guid, target, items = { { target, kind, text, coalesce } } } waiting for the answer
	heldN = 0,        -- messages held (W.QueueLength counts them)
	fresh = {},       -- guid -> { offline, at } the game's last answers
	pendingTest = {}, -- key -> the time until which our next whisper to them is the test of an "offline" answer
	tests = {},       -- key -> { at } a test whisper went out; waiting for the game's "No player named" line
	silent = 0,       -- waits that ended with no answer
	answered = false, -- the game has answered at least once
	proven = false,   -- an "offline" answer was followed by the game's not-found line: offline answers are believed
	gaveUp = false,   -- asking is off for the rest of the session
	listening = false, -- the two events are wired (at the first ask)
}

-- The game's chat lock (a raid or boss fight) refuses every addon message with the number 11.
-- That is "later", never the account's fault: the outbox is held (nothing counted) and sent when
-- the lock ends. inFight follows ENCOUNTER_START/END; holdUntil is set by an answer of 11;
-- InChatMessagingLockdown is asked too, where this client has it.
local CHAT_LOCKED = 11
local inFight, fightAt, FIGHT_MAX = false, 0, 900
local holdUntil = 0
-- Just after a loading screen the game may be touchy about a burst of addon messages. So the budget is cut to
-- LOAD_BURST there: two messages may go at once (a summoned rider's "arrived" is never late), the rest follow at
-- the usual one a second, where NETK.BURST (four) could go at once before. A message the game refuses then is kept and tried again (the
-- throttle answers below), so nothing is lost either way. A quiet time (QUIET seconds of nothing) and a slow
-- phase (SLOW seconds at SLOW_FACTOR of the speed) are possible too; both are off (0) until the game is seen to
-- need them: a quiet time delays the ride's own messages at its most delicate moment, and a message waiting in it
-- is lost when the player reloads just then.
local QUIET, SLOW, SLOW_FACTOR, LOAD_BURST = 0, 0, 0.1, 2
local quietUntil, slowUntil = 0, 0

local THROTTLED = { [3] = true, [8] = true } -- AddonMessageThrottle, ChannelThrottle
local NOT_IN_CHANNEL = 7 -- InvalidChannel: the game's answer to a send on a channel this character is not in
local TARGET_OFFLINE = 12 -- TargetOffline: the player it was whispered to is not there
do
	local E = type(Enum) == "table" and Enum.SendAddonMessageResult
	if type(E) == "table" then
		if num(E.AddonMessageThrottle) then THROTTLED[E.AddonMessageThrottle] = true end
		if num(E.ChannelThrottle) then THROTTLED[E.ChannelThrottle] = true end
		if num(E.InvalidChannel) then NOT_IN_CHANNEL = E.InvalidChannel end
		if num(E.TargetOffline) then TARGET_OFFLINE = E.TargetOffline end
	end
end

-- Trial and veteran accounts on Forever can't send addon messages at all: three failed
-- sends in a row and none ever sent -> W.net.cantSend. Wuber then only listens (drivers are
-- still seen over the channel) and books by the chat whisper alone; one message is still
-- tried every 5 min in case it was something else. Said once in chat.
NETK.CANT_SEND_PROBE = 300
-- (3.0.0) W.ListenOnly() -> true for an account that hears Wuber's channels while its hidden messages reach nobody, though the game takes
-- them without a word: the game says so itself, and only its plain true counts. Such a rider asks by the chat whisper alone (Net.Rides,
-- UI.Secure), as with W.net.cantSend. Nothing else changes: every message still goes out as before, should one get through after all.
local listens = false
local function says(fn)
	if type(fn) ~= "function" then return false end
	local done, v = pcall(fn)
	return done and plain(v) == true
end
function W.ListenOnly()
	listens = listens or says(rawget(_G, "IsTrialAccount")) or says(rawget(_G, "IsRestrictedAccount"))
		or says(rawget(_G, "IsVeteranTrialAccount"))
	return listens
end
local function noteHardFail(onStop) -- (2.9.9: on a stop it may be the name's fault, so those count half)
	W.net.hardFails = (W.net.hardFails or 0) + (onStop and 0.5 or 1)
	if W.net.cantSend or W.net.hardFails < 3 or W.net.sent > 0 then return end
	W.net.cantSend = true
	W.Log("msg.unsent", "this-account-can-not-send-addon-messages")
	W.net.probeAt = now() + NETK.CANT_SEND_PROBE
	W.Fire("NETWORK", W.OnNetwork())
	if not W.net.cantSendSaid and not W.ListenOnly() then -- (3.0.0: there the Ride page says it, UI.Kit)
		W.net.cantSendSaid = true
		W.Print(W.L["This account can't send addon messages. You can still see drivers and book: your request goes as a whisper."])
	end
end

-- The guild and group route (Net.GroupRoute): a Q or K on GUILD, PARTY or RAID. Its refusals (not in a guild, not in a
-- group, a locked chat) are never the account's fault: nothing here counts towards W.net.cantSend or hardFails.
local ROUTE = { GUILD = true, PARTY = true, RAID = true }
local function transmitRoute(item)
	local out = { pcall(C_ChatInfo.SendAddonMessage, W.PREFIX, item.text, item.chan) }
	if not out[1] then
		W.net.routeRefused = (W.net.routeRefused or 0) + 1
		return true
	end
	local n = table.maxn(out)
	local res = nil -- (false is a valid return, so no "and/or")
	if n >= 2 then res = plain(out[n]) end
	if res == CHAT_LOCKED then
		holdUntil = now() + 2 -- locked: keep it, count nothing, try again when the lock ends
		return false
	end
	if type(res) == "number" and THROTTLED[res] then
		item.tries = (item.tries or 0) + 1
		if item.tries < 10 then return false end
		W.net.routeRefused = (W.net.routeRefused or 0) + 1
		return true
	end
	if res == nil or res == true or res == 0 then
		W.net.sent = W.net.sent + 1
		W.NetCount("s", item.kind)
	else
		W.net.routeRefused = (W.net.routeRefused or 0) + 1
	end
	return true
end

-- (2.6.5) Whispers arrive out of order, and a channel message races the whispers, so every D and X this client sends
-- (by whisper or on a channel) carries its number as field 26, past every field a released reader reads: Net.Inbox drops
-- one that a later one overtook. One counter for all of them (the network spec v3, A6): n = the larger of the last + 1
-- and the SERVER's seconds since ORDER.DAY0 (GetServerTime; the PC clock only where the client lacks it), and the last
-- number is saved with the character (W.Char().orderLast), so a /reload, a relog, a crash, a corrected PC clock or another
-- PC never sends it backwards; a saved number more than ORDER.AHEAD s ahead of the server clock is dropped. The number is
-- never left out to fit: text gives way instead, the note first (D field 23), then the summoner (17), the place (1) and
-- the realm (15, shown only); last of all the place in the walk (27, may be empty): never longer than ORDER.MAX bytes.
local ORDER = { OWN = 64, mine = {}, list = {}, old = 0, -- (my own numbers on the channel: ORDER.foreign)
	KEEP = 10, FIELD = 26, CUT = { 23, 17, 1, 15 }, MAX = 250, out = {}, last = 0, loaded = false, AHEAD = 86400,
	DAY0 = 1793491200 } -- MAX: bytes (AGENTS.md: we stay at 250); out: key -> { n, at }; DAY0: 1 Nov 2026 00:00 UTC, a fixed day (the numbers stay 7 digits for months)
function ORDER.clock()
	local fn = rawget(_G, "GetServerTime")
	if type(fn) ~= "function" then fn = rawget(_G, "time") end
	if type(fn) ~= "function" then return 0 end
	local ok, v = pcall(fn)
	return ok and math.floor(tonumber(v) or 0) or 0
end
local function charTable()
	if type(W.Char) ~= "function" then return nil end
	local ok, c = pcall(W.Char)
	return (ok and type(c) == "table") and c or nil
end
local function loadLast(now0)
	if not ORDER.loaded then
		local c = charTable()
		if c then
			ORDER.loaded = true
			local saved = tonumber(c.orderLast)
			if saved and saved <= math.max(0, now0) + ORDER.AHEAD then
				ORDER.last = math.max(ORDER.last, math.floor(saved))
				ORDER.old = math.max(ORDER.old, math.floor(saved))
			end
		end
	end
end
function ORDER.next()
	local now0 = ORDER.clock() - ORDER.DAY0
	loadLast(now0)
	local n = math.max(ORDER.last + 1, now0)
	ORDER.last = n
	local c = charTable()
	if c then c.orderLast = n end
	return n
end
-- (3.0.0) Whether a D or X under my own name on the channel with the number n is not mine: every one of mine is numbered, and the
-- last ORDER.OWN numbers I said there are known (ORDER.mine; any up to ORDER.old counts as mine). My next number goes above it
-- then (never above most: a number further ahead is kept by nobody, Net.Inbox), or whoever read it would put my own words aside
-- as older ones.
function ORDER.foreign(n, most)
	loadLast(ORDER.clock() - ORDER.DAY0)
	if n > 0 and (n <= ORDER.old or ORDER.mine[n]) then return false end
	if n > ORDER.last and n <= most then ORDER.last = n end
	return true
end
-- (4.2.1) Whether a D under my own name on the channel is my own row come back (Net.Beacons OwnEcho).
function ORDER.own(n, text)
	local m, back = ORDER.mine[n], ORDER.back
	if type(m) ~= "string" then return not back end
	if n < (back or 0) or (n == back and m ~= text) then return false end
	ORDER.back = n
	return true
end
Mod.ORDER = ORDER -- (Net.Inbox, tests)
-- (v4) A cut text never ends in half a letter: a trailing UTF-8 lead byte, or a lead byte whose continuation bytes were cut
-- away, goes with them (a German or Russian note cut to the byte count ends on a whole character).
function ORDER.whole(s)
	local n = #s
	local i = n
	while i > 0 and i > n - 4 do
		local b = s:byte(i)
		if b < 0x80 then return s end -- (ASCII: whole)
		if b >= 0xC0 then -- (a lead byte: how long its letter is)
			local len = (b >= 0xF0 and 4) or (b >= 0xE0 and 3) or 2
			if n - i + 1 >= len then return s end
			return s:sub(1, i - 1)
		end
		i = i - 1
	end
	return s
end
function ORDER.fit(text)
	local over = #text - ORDER.MAX
	if over <= 0 then return text end
	local parts = W.Split(text) -- kind, protocol, then the fields: field i is parts[i + 2]
	for _, i in ipairs(ORDER.CUT) do
		local v = parts[i + 2] or ""
		local cut = math.max(0, math.min(over, #v))
		if cut > 0 then
			local s = ORDER.whole(v:sub(1, #v - cut))
			parts[i + 2], over = s, over - (#v - #s)
		end
	end
	if over > 0 and parts[ORDER.FIELD + 3] and parts[ORDER.FIELD + 3] ~= "" then -- (the place in the walk: may be empty)
		over = over - #parts[ORDER.FIELD + 3]
		parts[ORDER.FIELD + 3] = ""
		while #parts > ORDER.FIELD + 2 and parts[#parts] == "" do parts[#parts] = nil end
	end
	return table.concat(parts, "~")
end
function ORDER.text(item)
	if (item.chan ~= "WHISPER" and item.chan ~= "CHANNEL") or (item.kind ~= "D" and item.kind ~= "X") then return item.text end
	local key = item.chan == "WHISPER" and W.Key(item.target) or nil
	local n = ORDER.next()
	if not key then -- (on the channel: my own word comes back to me with this number, ORDER.foreign)
		ORDER.mine[n], ORDER.list[#ORDER.list + 1] = true, n
		if #ORDER.list > ORDER.OWN then
			local first = table.remove(ORDER.list, 1)
			ORDER.old, ORDER.mine[first] = math.max(ORDER.old, first), nil
		end
	end
	local text = item.text
	if n > 0 then
		local _, tildes = text:gsub("~", "~") -- the kind, the protocol, then one "~" before each field
		local numbered = text .. ("~"):rep(ORDER.FIELD - (tildes - 1)) .. n
		if tildes - 1 < ORDER.FIELD then
			text = ORDER.fit(numbered)
		else -- (a D with fields past 26, Net.ChannelScale's 27 and 28: the number goes into its empty field 26)
			local parts = W.Split(text)
			if (parts[ORDER.FIELD + 2] or "") == "" then
				parts[ORDER.FIELD + 2] = tostring(n)
				text = ORDER.fit(table.concat(parts, "~"))
			end
		end
	end
	if not key and item.kind == "D" then ORDER.mine[n] = text end -- (4.2.1: a D's own words, ORDER.own)
	return text, key, n
end

-- (3.0.3) [channel name] = true: my last word that left there is an X. The first D after it takes the X's place at the front (seat), unless I
-- opened less than FIRST_GAP s before (openAt): who presses Stop and Open again and again sends no more than before. A rider whose refusal is
-- still behind that D takes the driver off their list when it comes, so the same D goes once more behind the refusals (signAgain).
-- (4.2.1) FIRST_GAP is 2 s, no longer 10: after a second Stop and Open right behind the first, a driver with a long line was open again, but riders saw
-- them closed for half a minute.
NETK.FIRST_GAP = 2
-- (4.2.1) How many seconds my own row as a driver (the D: where I am, my price, whether I am open) waits behind ride messages at most. They go first,
-- one a second. With very many riders that could take so long that the riders' lists dropped a driver who was open: a list keeps a row from a
-- channel for 150 s where one is due every minute (660 s where every five).
-- After this time the row goes ahead (rowUp). No more messages are sent for it: a ride message waits a second longer, once a minute at most on each
-- channel, and in an ordinary shift nothing is different. (Found in our tests; nobody has reported it from the game.)
-- rowSince[channel name]: since when a row of mine has been waiting for its turn there. Memory only.
NETK.ROW_WAIT = 60
local closedOn, openAt, rowSince = {}, {}, {}
local function saidWhere(onName) return tostring(onName or W.CHANNEL):lower() end
local function rowLate(where) return rowSince[where] ~= nil and now() - rowSince[where] >= NETK.ROW_WAIT end
local signAgain, rowUp -- (defined with the line)

-- true: done with (sent, or can never be sent); false: the game said "too fast", later
local function transmit(item)
	local CI = C_ChatInfo
	if type(CI) ~= "table" or type(CI.SendAddonMessage) ~= "function" then
		W.net.failed = W.net.failed + 1
		return true
	end
	-- (TEST BUILDS ONLY, W.LabPrivate) a private test driver: nothing to a stranger, nothing over the guild, group or
	-- community routes, and her channel message goes wrapped (below)
	local private = W.LabPrivate()
	if private and (item.route or item.target == CX.TARGET
		or (item.chan == "WHISPER" and W.LabStranger(item.target))) then
		dropped(item.kind, "private-test", item.target)
		return true, true
	end
	if item.route then return transmitRoute(item) end
	local target = item.target
	if item.target == CX.TARGET then
		-- a copy for the community channel: its own failures, never the account's
		target = W.CommunityIndex()
		if not target then
			comm.dropped = comm.dropped + 1
			return true
		end
		local res = { pcall(CI.SendAddonMessage, W.PREFIX, item.text, "CHANNEL", target) }
		local n = table.maxn(res)
		local r = nil -- (false is a result here, so no "and/or")
		if res[1] and n >= 2 then r = plain(res[n]) end
		if not res[1] then
			CX.fail("error")
		elseif r == CHAT_LOCKED then
			holdUntil = now() + 2 -- locked: later, not a failure
			return false
		elseif r == 3 or (r ~= 8 and type(r) == "number" and THROTTLED[r]) then
			item.tries = (item.tries or 0) + 1 -- the prefix's own throttle: later
			if item.tries < 10 then return false end
			comm.dropped = comm.dropped + 1
		elseif r == false or r == 7 or r == 8 or r == 9 or (type(r) == "number" and r ~= 0) then
			CX.fail(r)
		else
			comm.fails = 0
			comm.sent = comm.sent + 1
			W.NetCount("s", item.kind)
			if comm.firstResult == nil then
				comm.firstResult = "ok (" .. tostring(r) .. ")"
				CX.note("first send: " .. comm.firstResult .. " on channel " .. target)
			end
		end
		return true
	end
	if item.chan == "CHANNEL" then
		-- read again: the index can change (a test of Net.Channels goes on its own name, beside W.CHANNEL)
		if item.onName then
			local ok, id = pcall(GetChannelName, item.onName)
			target = (ok and type(id) == "number" and id > 0 and BaseMod.answered(item.onName)) and id or nil
		else
			target = W.ChannelIndex()
		end
		-- (A12 v2) a channel message dropped before the game is asked takes no turn of the outbox: true, true (with the
		-- name walk on, the game's default; tests without it keep their transcripts)
		if not target then
			unsent(item, "not-in-the-channel")
			return true, W.CHANNEL_CYCLE_ON == true
		end
		-- (Net.Channels) over Wuber's own channel budget: dropped, never held in front of a whisper
		-- (a stop has a budget of its own: Net.ChannelSpread maySend)
		local stop = stopOf(item.onName)
		if stop and not stop.maySend(item.onName)
			or not stop and ChanMod.mayTransmit and not ChanMod.mayTransmit(item.kind, item.onName ~= nil, item.onName) then
			unsent(item, "channel-budget-used")
			return true, true
		end
	end
	local text, orderKey, order = ORDER.text(item)
	if private and item.chan == "CHANNEL" then text = W.TEST_WRAP .. text end
	local out = { pcall(CI.SendAddonMessage, W.PREFIX, text, item.chan, target) }
	-- Send-result counter (read by the tests and by diagnostics; never alters send behaviour)
	local results = W.net.results
	if type(results) ~= "table" then
		results = { CHANNEL = {}, WHISPER = {} }
		W.net.results = results
	end
	local row = results[item.chan]
	if type(row) ~= "table" then
		row = {}
		results[item.chan] = row
	end
	if not out[1] then
		if item.chan == "CHANNEL" then W.net.chanSend = { result = "error", at = now() } end
		row["error"] = (row["error"] or 0) + 1
		W.Log("msg.unsent", "call-failed", item.target, wordOf(item.kind))
		W.net.failed = W.net.failed + 1
		noteHardFail()
		item.done = nil
		return true
	end
	-- the result is the last value returned (its place moved between client versions;
	-- older clients return a boolean, newer a number: 0 is success)
	local n = table.maxn(out)
	local res = nil -- (false is a valid return, so no "and/or")
	if n >= 2 then res = plain(out[n]) end
	local rkey = tostring(res)
	row[rkey] = (row[rkey] or 0) + 1
	if item.chan == "CHANNEL" then W.net.chanSend = { result = rkey, at = now() } end -- (this session only)
	-- (a plain false counts as sent: this client's answers can't be trusted, see Theme's
	-- SetFont, and a false alarm here would switch the account to listen-only)
	if res == CHAT_LOCKED then
		W.Log("msg.wait", "game-chat-lock", item.target, wordOf(item.kind))
		holdUntil = now() + 2 -- locked: keep it, count nothing, try again when the lock ends
		return false
	end
	-- (4.2.1) A row of mine, or an X, has had its turn on that name, whatever the game says to it: the next row waits like any other (NETK.ROW_WAIT).
	if item.chan == "CHANNEL" and (item.kind == "D" or item.kind == "X") then rowSince[saidWhere(item.onName)] = nil end
	if type(res) == "number" and THROTTLED[res] then
		W.Log("msg.wait", "game-throttle", item.target, wordOf(item.kind))
		-- 2.6.5: a channel message the game throttles is dropped at once (the next beacon says it again) and Net.Channels
		-- slows the channel down: retried at the head of the queue it held every whisper behind it (answers in 23 s, not 5 s)
		if item.chan == "CHANNEL" then
			W.net.chanThrottled = (W.net.chanThrottled or 0) + 1
			item.done = nil -- (not sent: nothing to count as sent)
			local stop = stopOf(item.onName)
			if stop then stop.throttled(item.onName) -- (the stops rest; the first names are not held back for it)
			elseif W.CHANNEL_CYCLE_ON and ChanMod.throttled then ChanMod.throttled() end
			unsent(item, "game-throttle")
			return true
		end
		item.tries = (item.tries or 0) + 1
		if item.tries < 10 then return false end
		W.Log("msg.unsent", "game-throttle-ten-times", item.target, wordOf(item.kind))
		W.net.failed = W.net.failed + 1
		item.done = nil
		return true
	end
	if item.chan == "WHISPER" then
		-- even a refused whisper may still bring "No player named" back
		local key = W.Key(target)
		if key then
			fb.whispered[key] = now()
			if ask.pendingTest[key] and ask.noteTest then ask.noteTest(key) end
		end
	end
	if res == nil or res == true or res == 0 then
		if WORDS[item.kind] then W.Log("msg.sent", WORDS[item.kind], item.target) end
		W.net.sent = W.net.sent + 1
		W.NetCount("s", item.kind)
		W.net.hardFails = 0
		if W.net.cantSend then
			W.net.cantSend = false
			W.Fire("NETWORK", W.OnNetwork())
		end
		if item.chan == "CHANNEL" and (item.kind == "X" or item.kind == "D") then closedOn[saidWhere(item.onName)] = item.kind == "X" or nil end
		if item.front then item.done = function() signAgain(item) end end
		if item.chan == "WHISPER" then noteOut(item) end
		if orderKey then ORDER.out[orderKey] = { n = order, at = now() } end
		if item.chan == "CHANNEL" and BaseMod.channelSent then BaseMod.channelSent(true, item.onName or W.CHANNEL, item.onName ~= nil, item.kind) end
	else
		local on = item.chan == "CHANNEL" and BaseMod.ownName(item.onName or W.CHANNEL)
		W.Log("msg.unsent", "game-code-" .. rkey, item.target, wordOf(item.kind) .. (on and "-on-" .. on or ""))
		W.net.failed = W.net.failed + 1
		item.done = nil
		-- not in the channel any more, not in a group, or the other player is offline: not the account's fault
		local stop = stopOf(item.onName)
		if stop then stop.refused(item.onName) end -- (2.9.9: that stop is left)
		if not (res == NOT_IN_CHANNEL or res == 5 or res == TARGET_OFFLINE) then noteHardFail(stop ~= nil) end
		-- "not in that channel" although the game's list still shows ours: Net.Base gives the channel up (with a back-off)
		if item.chan == "CHANNEL" and res == NOT_IN_CHANNEL and BaseMod.channelSent then BaseMod.channelSent(false, item.onName or W.CHANNEL, item.onName ~= nil) end
	end
	return true
end

-- Whether the game's chat is locked just now. An answer of 11 always holds for a moment. Where the game has its own
-- call for the lock, that call decides (a boss fight on a client that does not lock chat then holds nothing); where it
-- has none, a boss fight (ENCOUNTER_START to ENCOUNTER_END) counts as locked, for FIGHT_MAX seconds at most in case
-- the end is never told.
local function locked()
	if now() < holdUntil then return true end
	local CI = C_ChatInfo
	if type(CI) == "table" and type(CI.InChatMessagingLockdown) == "function" then
		local ok, res = pcall(CI.InChatMessagingLockdown)
		if ok then return plain(res) == true end
	end
	return inFight and now() - fightAt < FIGHT_MAX
end

-- the seconds of [a, b] that run from lo up to hi
local function overlap(a, b, lo, hi)
	local s, e = math.max(a, lo), math.min(b, hi)
	return e > s and (e - s) or 0
end

local function refill()
	local t = now()
	if not lastRefill then lastRefill = t end
	if t > lastRefill then
		local a = lastRefill
		local quiet = overlap(a, t, -math.huge, quietUntil)
		local slow = overlap(a, t, quietUntil, slowUntil)
		local gain = (t - a - quiet - slow) * NETK.RATE + slow * NETK.RATE * SLOW_FACTOR
		tokens = math.min(NETK.BURST, tokens + gain)
	end
	lastRefill = t
end

local function armFlush(wait)
	-- a timer already waiting stays unless this one is due earlier: then an earlier one is armed as well
	if not flushPending or now() + wait < flushWake - 0.05 then
		flushPending = true
		flushWake = now() + wait
		local mine = flushWake
		W.After(wait, function()
			if flushWake == mine then flushPending = false end
			W.FlushQueue()
		end)
	end
end

-- Sends what the rate allows now; the rest waits for a timer. A shared-flight-price item (the
-- lowest priority, 4) goes only when the whole burst allowance is back: whatever comes next
-- (a ride message) still goes at once.
-- (3.0.0) A driver somebody has asked for a ride keeps NETK.RIDE_ROOM of the four turns ready for ride messages (a yes, a summon,
-- a payment): rows and answers go at the same pace as ever, only their burst is smaller, and a ride message finds a turn.
NETK.RIDE_ROOM = 3
local function needed()
	local head = queue[1]
	if head and head.prio == 4 then return NETK.BURST end
	if head and (head.ord or head.prio or 1) > 1 and type(W.incoming) == "table" and #W.incoming > 0 then return 1 + NETK.RIDE_ROOM end
	return 1
end

function W.FlushQueue()
	refill()
	if #queue > 0 then
		if locked() then
			armFlush(math.max(1, holdUntil - now())) -- held: asked again every second or so
			return
		end
		if now() < quietUntil then
			armFlush(quietUntil - now() + 0.05) -- the quiet time after a loading screen
			return
		end
	end
	if next(rowSince) then rowUp() end -- (4.2.1: NETK.ROW_WAIT)
	while #queue > 0 and tokens >= needed() do
		if W.RINGS_ON and W.Mod("Net.RingBudget").arrange(queue) then break end -- rings
		local head = queue[1]
		local done, free = transmit(head)
		if not done then
			if now() < holdUntil then break end -- (locked: the budget stays)
			tokens = 0
			break
		end
		-- (a flush started inside transmit, e.g. by a dropped D's dirty mark, may have taken the head already: remove this
		-- item, never the one behind it)
		local item
		for i, q in ipairs(queue) do
			if q == head then item = table.remove(queue, i) break end
		end
		item = item or head
		if not free then -- (A12 v2: a channel message dropped unasked costs no turn and was never sent)
			tokens = tokens - 1
			if W.RINGS_ON then W.Mod("Net.RingBudget").sent(item, queue) end -- rings
			if item.done then W.Safe("sent", item.done) end -- (shared flight prices count what went)
		end
	end
	if #queue > 0 then
		local rate = NETK.RATE
		if now() < slowUntil then rate = rate * SLOW_FACTOR end
		local wait = math.max(0.1, (needed() - tokens) / rate)
		if now() < slowUntil then wait = math.min(wait, slowUntil - now() + 0.05) end
		if now() < holdUntil then wait = math.max(wait, holdUntil - now()) end
		if W.RINGS_ON then wait = W.Mod("Net.RingBudget").wait(wait, queue) end -- rings
		-- a timer already waiting stays unless the head now needs less wait (a ride message
		-- queued behind a shared flight price): then an earlier one is armed as well
		armFlush(wait)
	end
end

W.On("ENCOUNTER_START", function() inFight, fightAt = true, now() end)
W.On("ENCOUNTER_END", function()
	inFight = false
	holdUntil = 0
	W.FlushQueue()
end)
-- a loading screen: no fight goes on across it; the budget is cut to LOAD_BURST (and a quiet time starts, if one is set)
-- (A login or a /reload is left alone: Wuber has nothing to send then yet, and it starts its own
-- first beacon and whisper round on timers; it is the zoning and summon loading screens that count.)
W.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	inFight = false
	if isLogin == true or isReload == true then return end
	local t = now()
	refill()
	tokens = math.min(tokens, QUIET > 0 and 0 or LOAD_BURST)
	quietUntil, slowUntil = t + QUIET, t + QUIET + SLOW
	if #queue > 0 then W.FlushQueue() end
end)

-- How many messages are waiting to go out.
function W.QueueLength() return #queue + ask.heldN end

NETK.MAX_LOW = 12 -- whisper-fallback messages (D, X, Q, K by whisper) waiting at most

-- Order in the queue: ride whispers (1), then channel beacons (D, X) ahead of waiting
-- whisper-fallback messages (2, where only whispers count toward MAX_LOW), then the channel (3),
-- then shared flight prices (4). Among the whispers of priority 2 a K (names for a peer to try) waits behind the rest:
-- a rider is waiting on an answer (D, X, a list) or a question, nobody on a K (order). 2.9.20: a rider's question on the channel (Q)
-- goes ahead of her waiting whispers too, as a beacon does: one question reaches every driver there, and it waited 13 to 22 s behind
-- her questions to the drivers of other days, one a second, most of them not online.
NETK.FLY_QUEUED = 3 -- shared-flight-price messages waiting at most
local function priority(chan, kind, urgent, route)
	if kind == "F" then return 4 end
	if W.RINGS_ON and (kind == "M" or kind == "Z" or kind == "I") then return 2 end -- rings
	if route then return 3 end -- the guild and group route waits with the channel
	if chan == "CHANNEL" then
		if kind == "X" then return 1 end -- (3.0.3: seat)
		local slots = W.Mod("Net.ChannelSlots") -- (no such function: updated, and only /reload typed so far)
		return (kind == "D" or kind == "X" or kind == "Q" and slots.tester and not slots.tester()) and 2 or 3
	end
	if WHISPER_TOO[kind] or kind == "K" then return 2 end
	return 1
end

-- Where a message stands among those waiting: its priority, a whispered K half a step later (with Leylines on, a K that
-- answers a rider who asked about another place gets its full priority back: the hook line in enqueue).
local function order(prio, chan, kind)
	return prio + ((chan == "WHISPER" and kind == "K") and 0.5 or 0)
end

-- How many whisper-fallback messages (priority 2, chat type WHISPER, held ones included) wait now.
local function fallbackWaiting()
	local n = 0
	for _, item in ipairs(queue) do
		if item.prio == 2 and item.chan == "WHISPER" then n = n + 1 end
	end
	for _, h in pairs(ask.held) do
		for _, it in ipairs(h.items) do
			if priority("WHISPER", it.kind) == 2 then n = n + 1 end
		end
	end
	return n
end

-- The same count without the Ks: they wait behind every answer and question (order), so they must not hold back a
-- driver's answers, which Net.Beacons tops up to two waiting.
local function answersWaiting()
	local n = fallbackWaiting()
	for _, item in ipairs(queue) do
		if item.prio == 2 and item.chan == "WHISPER" and (item.ord or 2) > 2 then n = n - 1 end
	end
	for _, h in pairs(ask.held) do
		for _, it in ipairs(h.items) do
			if it.kind == "K" then n = n - 1 end
		end
	end
	return n
end

-- An item's place in the line: ahead of every message of a lower priority still waiting (a K by whisper counts as half a step
-- lower), and for channel beacons and a rider's question on the channel ahead of waiting whispers at priority 2.
-- (3.0.3) An X on the channel goes ahead of everything (behind another X, for my other name): one message tells everybody that I closed.
-- Behind the refusals to those who waited, a second each, the others went on asking me for a ride. So does the first D after an X that has
-- left on that name (item.front): behind the refusals, I stayed closed for the others long after I had opened again.
local function goesFirst(item) return item.chan == "CHANNEL" and (item.kind == "X" or item.front == true) end
-- (4.2.1) Behind those two, and ahead of everything else, goes a row of mine that has waited for NETK.ROW_WAIT s (item.overdue).
local function goesNext(item) return goesFirst(item) or item.overdue == true end
local function seat(item, urgent)
	local at, chan, kind = #queue + 1, item.chan, item.kind
	local isFirst, isNext = goesFirst(item), goesNext(item)
	local first = chan == "CHANNEL" and item.prio == 2 and (kind == "D" or kind == "Q")
	for i, other in ipairs(queue) do
		local op = other.prio or 3
		if isFirst and not goesFirst(other)
			or isNext and not goesNext(other)
			or (other.ord or op) > item.ord
			or (first and op == item.prio and other.chan == "WHISPER")
			or (urgent and op == item.prio and other.kind ~= "D") then
			at = i
			break
		end
	end
	return at
end

-- (4.2.1) Looks whether a row of mine has waited for NETK.ROW_WAIT s, and moves it up (seat), once. A newer row still takes its place there.
function rowUp()
	for i, item in ipairs(queue) do
		if item.kind == "D" and item.chan == "CHANNEL" and not item.target and not item.front and not item.overdue and rowLate(saidWhere(item.onName)) then
			item.overdue, item.prio, item.ord = true, 1, 1
			table.remove(queue, i)
			table.insert(queue, seat(item), item)
			return
		end
	end
end

local function enqueue(chan, target, kind, text, coalesce, done, urgent, route, onName)
	local where = chan == "CHANNEL" and kind == "D" and target == nil and saidWhere(onName)
	local front = where and closedOn[where] and now() - (openAt[where] or -1e9) >= NETK.FIRST_GAP or nil
	if where then rowSince[where] = rowSince[where] or now() end -- (4.2.1: NETK.ROW_WAIT)
	local overdue = where and rowLate(where) or nil -- (4.2.1: a line that is full has room for such a row, as for an X)
	local stale -- a waiting beacon that an urgent newer one replaces: it goes only once the new one is really queued
	if coalesce then
		for i, item in ipairs(queue) do
			if item.coalesce == coalesce and item.chan == chan then
				if urgent and (item.prio or 3) > 2 then
					stale = item
				else
					local turned = chan == "CHANNEL" and (item.kind == "X") ~= (kind == "X")
					item.text, item.kind, item.target, item.tries = text, kind, target, 0
					if turned then -- (3.0.3: the X to the front; a D in the place of an X that has not left goes where a D goes now)
						item.front, item.overdue, item.prio = front, overdue, (front or overdue) and 1 or priority(chan, kind) -- (4.2.1, overdue)
						if where then openAt[where] = now() end
						item.ord = Mod.callNow and item.prio == 2 and 1.5 or item.prio
						table.remove(queue, i)
						table.insert(queue, seat(item, urgent), item)
						if item.prio == 1 then W.FlushQueue() end
					end
					return true
				end
				break
			end
		end
	end
	if W.net.cantSend then
		-- this account can't send: drop it, but let one through every 5 min (a probe)
		if now() < (W.net.probeAt or 0) then
			dropped(kind, "this-account-can-not-send-addon-messages", target)
			return false
		end
		W.net.probeAt = now() + NETK.CANT_SEND_PROBE
	end
	local isBeacon = chan == "CHANNEL" and (kind == "D" or kind == "X")
	local prio = (front or overdue) and 1 or priority(chan, kind, urgent, route) -- (4.2.1, overdue)
	local item = { chan = chan, target = target, kind = kind, text = text, coalesce = coalesce, prio = prio, done = done, route = route,
		onName = onName, front = front, overdue = overdue } -- (4.2.1, overdue)
	if where and closedOn[where] then openAt[where] = now() end
	item.ord = order(prio, chan, kind)
	if W.RINGS_ON then item.ord = W.Mod("Net.RingBudget").order(item) end -- rings
	if Mod.callNow and prio == 2 then item.ord = prio - 0.5 end -- (3.0.0 Net.Call: who called waits for this one; the news for others goes behind it)
	local ord = item.ord
	local late = ord > prio -- (names for a peer: the first thing to wait and to give way)
	if prio == 4 then
		local low = 0
		for _, item in ipairs(queue) do if item.prio == 4 then low = low + 1 end end
		if low >= NETK.FLY_QUEUED then
			dropped(kind, "gave-way-too-many-waiting", target)
			return false
		end
	end
	if prio == 2 and not urgent and not isBeacon and chan ~= "CHANNEL" then
		-- the fallback never crowds the queue: past 12 waiting whispers one gives way. A K (names for a peer to try) is the first
		-- thing given up: a new K is dropped, and anything else (an answer, a question) takes the place of the newest waiting K;
		-- with no K waiting the new one is dropped, as before.
		local low, newestK = 0, nil
		for i, other in ipairs(queue) do
			if other.prio == 2 and other.chan == "WHISPER" then
				low = low + 1
				if (other.ord or 2) > 2 and i > 1 then newestK = i end
			end
		end
		if low >= NETK.MAX_LOW then
			if late or not newestK then
				dropped(kind, "gave-way-too-many-waiting", target)
				return false
			end
			evict(newestK)
		end
	end
	-- full: the lowest-priority item waiting goes (the newest of the
	-- lowest kind), never the head; a new item worse than everything waiting is dropped
	-- itself. Ride messages may run 20 over the cap before one of them goes.
	if #queue >= NETK.MAX_QUEUE then
		local worst
		for i = #queue, 1, -1 do
			if not worst or (queue[i].prio or 3) > (queue[worst].prio or 3) then worst = i end
		end
		local wp = worst and (queue[worst].prio or 3) or 1
		if prio > wp then
			dropped(kind, "gave-way-too-many-waiting", target)
			return false
		end
		if wp > 1 or prio > 1 or #queue >= NETK.MAX_QUEUE + 20 and not isBeacon then evict(worst) end -- (3.0.3: no refusal is lost for an X)
	end
	if stale then
		for i, other in ipairs(queue) do
			if other == stale then table.remove(queue, i) break end
		end
	end
	local at = seat(item, urgent)
	-- (3.0.0) a driver's yes goes ahead of the places in the queue (P) that wait for other riders just before it: who hears no yes in time asks
	-- another driver, and with a few riders at once every P cost the next yes a second. Nothing overtakes another message to the same player.
	-- The same for a step of somebody's ride (S, G): "we summon you now" went out a second late, or not at all, behind somebody's place.
	if (kind == "A" or kind == "S" or kind == "G") and chan == "WHISPER" then
		while at > 1 and queue[at - 1].kind == "P" and queue[at - 1].target ~= target do at = at - 1 end
	end
	if kind == "Q" and chan == "WHISPER" then at = W.Mod("Net.Beacons").toldFirst(target, queue, at) end -- (2.9.21)
	table.insert(queue, at, item)
	W.FlushQueue()
	return true
end

function signAgain(item)
	for _, other in ipairs(queue) do
		if other.kind == "N" and other.chan == "WHISPER" then enqueue(item.chan, nil, item.kind, item.text, item.coalesce, nil, nil, nil, item.onName) return end
	end
end

-- What a queued channel message of a kind is replaced by: a newer one of the same group
-- (a beacon by a beacon, a Q is not doubled, a bounty by the rider's newer bounty).
local COALESCE = { Q = "ping", W = "bounty", H = "clickers", E = "eats", U = "baller" } -- (2.5.0) H: clickers wanted, never the beacon's key; (2.6.0) E: Wuber Eats courier beacon, never a driver's D; (2.8.2) U: BALLER shades, the newest state wins
local lastBeaconState -- the state of the last channel beacon handed to the queue (#19)

-- Sends a message to everyone on the channel: W.SendChannel("D", dest, mapID, ...).
-- A queued D or X is replaced by the newer one, a queued Q is not doubled. Returns false
-- when not on the network.
function W.SendChannel(kind, ...)
	if CHANNEL_KINDS[kind] and not W.OnNetwork() then W.Log("msg.unsent", "not-in-the-channel", nil, wordOf(kind)) end
	if not CHANNEL_KINDS[kind] or not W.OnNetwork() then return false end
	local slots = W.Mod("Net.ChannelSlots") -- (2.6.5: only drivers send on the channel)
	if slots.maySend and not slots.maySend(kind, ...) then return false end
	local coalesce = COALESCE[kind] or "beacon"
	local urgent = false
	if kind == "D" then
		local state = select(7, ...) -- the beacon's state field
		urgent = lastBeaconState ~= nil and state ~= lastBeaconState
		local queued = enqueue("CHANNEL", nil, kind, W.Encode(kind, ...), coalesce, nil, urgent)
		if queued then lastBeaconState = state end -- (a dropped beacon never told its state)
		return queued
	end
	return enqueue("CHANNEL", nil, kind, W.Encode(kind, ...), coalesce)
end

-- One of Net.Channels' tests (B8 v2): her D on one channel name of ours, which may not be W.CHANNEL; it goes like any
-- channel message (the same queue, budget and outbox turn) and a newer test of the same name replaces a waiting one.
-- Returns whether it was queued (false: not in that channel).
function W.SendChannelOn(name, kind, ...)
	if not CHANNEL_KINDS[kind] or type(name) ~= "string" or type(GetChannelName) ~= "function" then return false end
	local ok, id = pcall(GetChannelName, name)
	if not (ok and type(id) == "number" and id > 0 and BaseMod.answered(name)) then return false end -- (2.9.17: nothing before the game has let her in)
	return enqueue("CHANNEL", nil, kind, W.Encode(kind, ...), "test:" .. name:lower(), nil, nil, nil, name)
end

-- The guild and group route's one send (Net.GroupRoute; E: Wuber Eats' ask, Eats.Mage): a Q, K or E on GUILD, PARTY or RAID, at the channel's priority and
-- in the same queue and budget; a waiting one of the same route and kind is replaced by the newer. Not while this account
-- can't send (it never uses the probe). Returns whether it was queued.
function Mod.sendRoute(chan, kind, ...)
	if not ROUTE[chan] or (kind ~= "Q" and kind ~= "K" and kind ~= "E") or W.net.cantSend then return false end
	local text = W.Encode(kind, ...)
	if not text or #text > 250 then return false end
	return enqueue(chan, nil, kind, text, "route:" .. chan .. ":" .. kind, nil, nil, true)
end
W.SendRoute = Mod.sendRoute -- (a W name, so the test addon's photo tour can hold it like the other senders)

-- The same, as a copy on the community channel (see "The Wuber community"); false when it
-- isn't usable. A queued copy is replaced by a newer one, as on WuberNet.
function CX.send(kind, ...)
	if not CHANNEL_KINDS[kind] or not W.CommunityIndex() then return false end
	local coalesce = "c:" .. (COALESCE[kind] or "beacon")
	return enqueue("CHANNEL", CX.TARGET, kind, W.Encode(kind, ...), coalesce)
end

---------------------------------------------------------------------------
-- Asking the game before a hidden whisper
---------------------------------------------------------------------------
-- An addon whisper to someone who is offline makes the game print "No player named ..." (Net.Base hides that line, and
-- that stays as the fall-back). Where we know the player's GUID, W.SendTo first asks the game
-- C_ChatInfo.RequestCanLocalWhisperTarget(guid); the answer is the event CAN_LOCAL_WHISPER_TARGET_RESPONSE (guid, status):
-- 0 can, 1 can (guild), 2 offline, 3 wrong faction. Wuber has not yet seen this call in the real game, so nothing is trusted:
--  * The GUID is the Drive customer record's, else the party or raid unit with the same name key. No GUID, no such call,
--    a locked chat, a trial account or asking given up: W.SendTo does what it always did.
--  * Messages for a player we are asking about are held (in order; the same coalesce key replaces the held one) until
--    the answer, or ASK.WAIT seconds, then go as always. An answer stays fresh for ASK.KEEP seconds.
--  * "Can" (any status but offline): the message goes as always. "Offline": the first time it still goes as always, and
--    that whisper is a test: if the game's "No player named" line for that player comes back within
--    NETK.NOT_FOUND_WINDOW seconds, offline answers are PROVEN. If it does not, the answer was wrong and asking is given up.
--    Once proven, an "offline" answer means the message is not sent at all (W.net.notSent); Wuber's own CHAT_MSG_SYSTEM
--    handlers are told the game's not-found line (never the chat frame), so they react as they do today and no line prints.
--  * ASK.SILENT_MAX waits with never an answer: asking is given up. A late answer is only remembered. Giving up beats proven.
local function guidFor(key)
	local D = W.Drive
	local rec = type(D) == "table" and type(D.customers) == "table" and D.customers[key] or nil
	local g = type(rec) == "table" and plain(rec.guid) or nil
	if type(g) == "string" and g ~= "" then return g end
	local unitGuid = rawget(_G, "UnitGUID")
	if type(unitGuid) ~= "function" then return nil end
	for i = 1, 44 do
		local unit = i <= 4 and ("party" .. i) or ("raid" .. (i - 4))
		if W.Key(W.UnitName(unit)) == key then
			local okG, id = pcall(unitGuid, unit)
			id = okG and plain(id) or nil
			if type(id) == "string" and id ~= "" then return id end
		end
	end
	return nil
end

local function canAsk()
	if ask.gaveUp or W.net.cantSend then return false end
	local CI = C_ChatInfo
	return type(CI) == "table" and type(CI.RequestCanLocalWhisperTarget) == "function"
end

local function offlineStatus()
	local E = type(Enum) == "table" and Enum.ChatWhisperTargetStatus
	return (type(E) == "table" and num(E.Offline)) or 2
end

-- Tells Wuber's own handlers what the game would print for a whisper to someone offline (they never reach the chat frame).
local function tellNotFound(target)
	local fmt = (type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" and ERR_CHAT_PLAYER_NOT_FOUND_S)
		or "No player named '%s' is currently playing."
	local okF, line = pcall(string.format, fmt, target)
	local onEvent = W.frame and W.frame.GetScript and select(2, pcall(W.frame.GetScript, W.frame, "OnEvent"))
	if okF and type(onEvent) == "function" then
		W.net.telling = true -- (no bounce of the game's: /wuber netreport does not count it)
		pcall(onEvent, W.frame, "CHAT_MSG_SYSTEM", line)
		W.net.telling = nil
	end
end

local function release(key, h)
	ask.held[key] = nil
	ask.heldN = ask.heldN - #h.items
end

-- The held messages leave: sent as always, or (an offline answer already proven) not at all.
local function deliver(key, target, items, offline)
	if offline and not ask.gaveUp then
		if ask.proven then
			fb.whispered[key] = now()
			W.net.notSent = (W.net.notSent or 0) + #items
			W.Log("msg.unsent", "game-says-they-are-offline", key, items[1] and wordOf(items[1].kind))
			tellNotFound(target)
			return
		end
		ask.pendingTest[key] = now() + ASK.TEST_KEEP
	end
	for i, it in ipairs(items) do
		if not enqueue("WHISPER", it.target, it.kind, it.text, it.coalesce) and i == 1 then ask.pendingTest[key] = nil end
	end
end

-- Our first whisper to a player the game called offline has gone out: the game's line must follow soon.
function ask.noteTest(key)
	local until_ = ask.pendingTest[key]
	ask.pendingTest[key] = nil
	if not until_ or now() > until_ then return end
	local t = { at = now() }
	ask.tests[key] = t
	W.After(NETK.NOT_FOUND_WINDOW + 0.5, function()
		if ask.tests[key] == t then
			ask.tests[key] = nil
			ask.gaveUp = true -- the line never came: the game's answer was wrong
		end
	end)
end

-- A word from her (Net.Base backOnline): a remembered "offline" of the last ASK.KEEP seconds is over, or a booking to a driver who is
-- just back would not be sent.
function Mod.hereNow(key)
	for g, f in pairs(ask.fresh) do
		if f.offline and now() - f.at <= ASK.KEEP and guidFor(key) == g then ask.fresh[g] = nil end
	end
end

-- The game's "No player named" line after a test whisper: offline answers are proven.
local function onSystem(text)
	local key = W.NotFoundKey(text)
	local t = key and ask.tests[key]
	if t and now() - t.at <= NETK.NOT_FOUND_WINDOW then
		ask.tests[key] = nil
		ask.proven = true
	end
end

-- The game's answer: remembered, and everything held for that player leaves.
local function onAnswer(guid, status)
	guid, status = plain(guid), num(status)
	if type(guid) ~= "string" or not status then return end
	ask.answered = true
	local offline = status == offlineStatus()
	local t = now()
	for g, f in pairs(ask.fresh) do
		if t - f.at > ASK.KEEP then ask.fresh[g] = nil end
	end
	ask.fresh[guid] = { offline = offline, at = t }
	-- (the keys first: a handler told "not found" may send again, and a table must not gain keys while it is walked)
	local keys = {}
	for key, h in pairs(ask.held) do
		if h.guid == guid then keys[#keys + 1] = key end
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local h = ask.held[key]
		if h and h.guid == guid then
			release(key, h)
			deliver(key, h.target, h.items, offline)
		end
	end
end

-- The two events are wired at the first ask, never at load: a client without the call (and the fake game, until the call
-- is seen in the real game) registers nothing new and runs exactly as before.
-- (The answer's event is named in ASK.EVENT, not written into the W.On call: the flight recorder's event list and the fake
-- game's are made from the literal names, and both learn this event only once it has been seen in the real game.)
local function listen()
	if ask.listening then return end
	ask.listening = true
	W.On("CHAT_MSG_SYSTEM", onSystem)
	W.On(ASK.EVENT, onAnswer)
end

-- The kinds that are not whispered to a player whose name has just bounced, for as long as Net.Rides' back-off for her
-- runs (Net.Base Mod.away; any whisper from her ends it): the questions, answers, names and lists of finding each other, and
-- the two that go to every driver asked lately (B "booked", W a bounty), and Wuber Eats' ask and whispered beacon (E). A ride's own messages always go, and so does a
-- whisper Leylines hands over (its own rules decide who is asked again: asking a name once more is how it tells a real
-- driver from an invented one).
local HELD_BACK = { Q = true, K = true, D = true, X = true, M = true, Z = true, B = true, W = true, E = true }

-- Sends a message by addon whisper to one player: W.SendTo("Anita Lift", "R", id, ...).
-- A queued S (or P, or G, or A) for the same ride and player is replaced by the newer one. Returns
-- false for a bad name, or ourselves.
-- The whisper fallback's kinds go this way too (D, X, Q, K): a queued D or X to the same
-- player is replaced by the newer one, a queued Q or K is not doubled (nor a W, 2.3.0: the
-- newer bounty replaces it).
function W.SendTo(name, kind, ...)
	local target = address(name)
	local key = W.Key(target)
	if not KINDS[kind] or (CHANNEL_KINDS[kind] and not WHISPER_TOO[kind]) or not key or key == myKey() then return false end
	local coalesce = nil
	if kind == "S" or kind == "P" or kind == "G" or kind == "A" then coalesce = kind .. ":" .. tostring((...)) .. ":" .. key end
	local word = kind == "S" and select(2, ...)
	if word == "gift" or word == "crew" then coalesce = coalesce .. ":free" end -- (3.0.0: said beside the ride's step, never in its place)
	if kind == "D" or kind == "X" then coalesce = "wD:" .. key end
	if kind == "Q" or kind == "K" or kind == "W" then coalesce = "w" .. kind .. ":" .. key end
	if kind == "Q" and select(5, ...) == "w" then coalesce = coalesce .. ":" .. tostring(select(8, ...)) end -- (3.0.0 Net.Call: two riders' calls are two)
	local text = W.Encode(kind, ...)
	-- her name bounced ("No player named") and the back-off still runs: nothing but a ride's own messages is whispered to her
	local off = HELD_BACK[kind] and BaseMod.away(key, now())
	if W.RINGS_ON and off then off = not W.Mod("Net.RingBudget").handingTo(key) end -- rings
	if off then
		W.Log("msg.unsent", "their-name-bounced-a-moment-ago", key, wordOf(kind))
		W.net.notSent = (W.net.notSent or 0) + 1
		return false
	end
	-- exactly what last left for her a moment ago: she holds it already (true: nothing more to do for the caller)
	if sameAsLast(key, kind, text) then return true end
	-- messages already held for this player: the new one joins them (the same coalesce key replaces the held one)
	local h = ask.held[key]
	if h then
		for _, it in ipairs(h.items) do
			if coalesce and it.coalesce == coalesce then
				it.text, it.kind, it.target = text, kind, target
				return true
			end
		end
		h.items[#h.items + 1] = { target = target, kind = kind, text = text, coalesce = coalesce }
		ask.heldN = ask.heldN + 1
		return true
	end
	local guid = canAsk() and not locked() and guidFor(key) or nil
	if not guid then return enqueue("WHISPER", target, kind, text, coalesce) end
	local f = ask.fresh[guid]
	if f and now() - f.at <= ASK.KEEP then
		if not f.offline then return enqueue("WHISPER", target, kind, text, coalesce) end
		deliver(key, target, { { target = target, kind = kind, text = text, coalesce = coalesce } }, true)
		return true
	end
	h = { guid = guid, target = target, items = { { target = target, kind = kind, text = text, coalesce = coalesce } } }
	ask.held[key] = h
	ask.heldN = ask.heldN + 1
	listen()
	if not pcall(C_ChatInfo.RequestCanLocalWhisperTarget, guid) then
		if ask.held[key] == h then release(key, h) end
		return enqueue("WHISPER", target, kind, text, coalesce)
	end
	W.After(ASK.WAIT, function()
		if ask.held[key] ~= h then return end
		release(key, h)
		ask.silent = ask.silent + 1
		W.net.askSilent = (W.net.askSilent or 0) + 1
		if ask.silent >= ASK.SILENT_MAX and not ask.answered then ask.gaveUp = true end
		deliver(key, h.target, h.items, false)
	end)
	return true
end

-- A channel kind (D, X or Q) by addon whisper to one player, for the whisper fallback.
local function whisperKind(name, kind, ...)
	if not WHISPER_TOO[kind] then return false end
	return W.SendTo(name, kind, ...)
end

---------------------------------------------------------------------------
-- Groups, invites, summons (each call guarded)
---------------------------------------------------------------------------

-- The party and raid units by name (made once: they are asked about every second).
local GROUP_UNITS = {}
for i = 1, 4 do GROUP_UNITS[#GROUP_UNITS + 1] = "party" .. i end
for i = 1, 40 do GROUP_UNITS[#GROUP_UNITS + 1] = "raid" .. i end

-- Whether the player with this name or key is in our party or raid. (An empty slot has no name and so no key: it is
-- skipped, not spelled out.)
function W.InGroupWith(key)
	key = key and W.Key(key)
	if not key then return false end
	for i = 1, #GROUP_UNITS do
		local name = W.UnitName(GROUP_UNITS[i])
		if name and W.Key(name) == key then return true end
	end
	return false
end
local inGroupWith = W.InGroupWith

-- The keys of everybody in our party or raid now, { [key] = true } (empty outside a group): for a caller that asks about
-- many players at once (Net.Beacons' tickPass, every second), one walk of the units instead of one a player.
local function groupKeys()
	local set = {}
	for i = 1, #GROUP_UNITS do
		local name = W.UnitName(GROUP_UNITS[i])
		local k = name and W.Key(name)
		if k then set[k] = true end
	end
	return set
end

-- Invites a player to our group (no click needed). Returns whether the call went through.
function W.Invite(name)
	name = address(name)
	if not name or W.LabStranger(name) then return false end
	local fn = type(C_PartyInfo) == "table" and C_PartyInfo.InviteUnit or nil
	if type(fn) ~= "function" then fn = InviteUnit end
	if type(fn) ~= "function" then return false end
	return (pcall(fn, name))
end

-- Leaves the group (for "Leave your group first"). Returns whether the call went through.
function W.LeaveGroup()
	local fn = type(C_PartyInfo) == "table" and C_PartyInfo.LeaveParty or nil
	if type(fn) ~= "function" then fn = LeaveParty end
	if type(fn) ~= "function" then return false end
	return (pcall(fn))
end

-- Marks the visible party invite box as accepted and hides it. Hiding it without the mark
-- would decline the invite, so it is only hidden when found.
local function hideInvitePopup()
	if type(StaticPopup_FindVisible) ~= "function" then return end
	local dialog = plain(call(StaticPopup_FindVisible, "PARTY_INVITE"))
	if type(dialog) ~= "table" then return end
	pcall(function() dialog.inviteAccepted = 1 end)
	if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "PARTY_INVITE") end
end

-- Accepts the ride's party invite (only from a button click). Returns whether AcceptGroup ran.
function W.AcceptInvite()
	if type(AcceptGroup) ~= "function" then return false end
	if W.InviteBox and W.InviteBox() == "other" then W.Log("group.not-accepted", "the-open-invite-is-somebody-elses") return false end -- (2.9.6: another player's box came up under the click)
	local ok = pcall(AcceptGroup)
	if ok then -- a refused accept leaves the game's box up: it is the rider's only way left
		W.Mod("Net.Rides").tookInvite()
		hideInvitePopup()
		W.After(0.2, hideInvitePopup)
	end
	return ok
end

-- The seconds the open summon has left, 0 with none; nil when the game does not say.
function Mod.summonLeft()
	local fn = type(C_SummonInfo) == "table" and C_SummonInfo.GetSummonConfirmTimeLeft
	if type(fn) ~= "function" then return nil end
	local ok, left = pcall(fn)
	return ok and W.Num(left) or nil
end

-- (3.0.0) Whether the game lets the player take a summon now. Its own box has no Accept while it does not (GameDialogDefs.lua:2469).
function Mod.canTake()
	return not W.InCombat() and plain(call(rawget(_G, "PlayerCanTeleport"))) ~= false and plain(call(rawget(_G, "UnitIsDeadOrGhost"), "player")) ~= true
end

-- The ride's summon is accepted: the driver hears it once.
function Mod.summonTaken(r)
	r.summonAccepted = true
	r.summonNoName = nil
	if str(r.id) and r.id ~= "" and str(r.addr) and r.addr ~= "" and not r.summonAcceptedSent then
		r.summonAcceptedSent = true
		W.SendTo(r.addr, "Y", r.id)
	end
end

-- Accepts the summon (only from a button click). Returns true, or false and a short line
-- for the player. (3.0.0) The game answers no click it did not take. With no summon left, or while the player is dead, the call still goes to
-- the game, but the driver is not told that the summon was accepted: they would wait, and hold the fare due, for somebody who is not coming.
function W.AcceptSummon()
	W.Log("summon.my-click", W.InCombat() and "i-am-in-a-fight" or "accept")
	if W.InCombat() then return false, W.L["Leave combat first."] end -- toast (Ride.lua:1520)
	local fn = type(C_SummonInfo) == "table" and C_SummonInfo.ConfirmSummon or nil
	if type(fn) ~= "function" then fn = ConfirmSummon end
	local left = Mod.summonLeft()
	local can = Mod.canTake()
	Mod.taking = true -- (Net.Rides hears the same call: this click is told of below)
	local went = type(fn) == "function" and pcall(fn)
	Mod.taking = nil
	if not went then
		return false, W.L["Click Accept on the game's summon box."] -- toast (Ride.lua:1520)
	end
	local r = W.ride
	if r then W.Mod("Net.Rides").tookSummon(r) end
	if left and left <= 0 then return false, W.L["Summon didn't go through, the driver is trying again"] end
	if plain(call(rawget(_G, "UnitIsDeadOrGhost"), "player")) == true then
		return false, str(rawget(_G, "ERR_PLAYER_DEAD")) -- (the game's own words, in the player's language)
	end
	if not can then -- (3.0.0: on a flight, say: it is taken once they are down)
		return false, W.L["Click Accept on the game's summon box."] -- toast (Ride.lua:1520)
	end
	if r then
		Mod.summonTaken(r)
		W.After(2, function() if W.CheckArrival then W.CheckArrival() end end)
		W.After(5, function() if W.CheckArrival then W.CheckArrival() end end)
	end
	return true
end

-- Whether the player is a Warlock.
function W.IsWarlock()
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Class) == "function" then
		return DR.Class() == "WARLOCK"
	end
	if type(UnitClass) ~= "function" then return false end
	local ok, _, class = pcall(UnitClass, "player")
	return ok and str(class) == "WARLOCK"
end

local function money()
	return num(call(GetMoney))
end

-- Net.Flights: whether the outbox still takes a shared flight price (FLY_QUEUED wait at most), so a full line is not offered
-- one more at every whisper heard; and whether a message of a kind still waits for a player.
function Mod.flyRoom()
	local low = 0
	for _, item in ipairs(queue) do
		if item.prio == 4 then low = low + 1 end
	end
	return low < NETK.FLY_QUEUED
end
-- Net.Discovery: whether the outbox still has room for a whispered K (fewer than MAX_LOW whisper-fallback messages
-- waiting and queue below MAX_QUEUE), so a full line is not queued only to be dropped at once.
function Mod.kRoom()
	if #queue >= NETK.MAX_QUEUE then return false end
	local low = 0
	for _, item in ipairs(queue) do
		if item.prio == 2 and item.chan == "WHISPER" then low = low + 1 end
	end
	return low < NETK.MAX_LOW
end
-- (3.0.3) Net.Beacons, when I close or open: each sign of mine (from: "D", or "X") that still waits for one player keeps its place and
-- leaves as what is true now: the text says(key, name) gives (nil: as it is).
function Mod.turnSigns(from, says)
	local function turn(it)
		local key = it.kind == from and it.chan ~= "CHANNEL" and W.Key(it.target)
		local text = key and says(key, it.target)
		if text then it.kind, it.text = text:sub(1, 1), text end
	end
	for _, item in ipairs(queue) do turn(item) end
	for _, h in pairs(ask.held) do for _, it in ipairs(h.items) do turn(it) end end
end
function Mod.queuedFor(kind, key)
	for _, item in ipairs(queue) do
		if item.kind == kind and item.chan == "WHISPER" and W.Key(item.target) == key then return true end
	end
	return false
end

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.dropped, Mod.answersWaiting = dropped, answersWaiting
Mod.enqueue, Mod.fallbackWaiting, Mod.hideInvitePopup, Mod.money, Mod.whisperKind = enqueue, fallbackWaiting, hideInvitePopup, money, whisperKind
Mod.ASK, Mod.ask = ASK, ask -- (the tests read the whisper check's numbers and state)
Mod.groupKeys, Mod.inGroupWith = groupKeys, inGroupWith
