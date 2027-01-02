-- Module: Drive.Book
-- Purpose: the driver's customer book (round 9, Y1 and Y3): one note per rider, the Gifted stamp and the
--   "Get Wuber" stamp, the facts the earnings log already has (rides, last ride, last place), and the
--   book's sync between this driver's OWN crew windows (addon whispers to trusted crew members only).
-- API: DR.BOOK, DR.BookEntry, DR.SetNote, DR.SetGifted, DR.CanGift, DR.GiftRide, DR.GiftUndo, DR.GiftSettle, DR.GiftSaid (4.2.1), DR.GiftPaid, DR.GiftDue (3.0.0), DR.GuildHouseRide, DR.GuildHouseLabel (2.8.2), DR.GuildHouseCheck, DR.GuildHouseSweep, DR.GuildHouseOn, DR.GuildHouseFree, DR.GuildHouseUnknown, DR.GuildHouseBooked, DR.GuildHouseLook, DR.GuildHouseWaits, DR.GuildHouseHint (3.0.0), DR.CustomerFacts, DR.Customers, DR.GetAppState,
--   DR.ServeHold, DR.SetServeHold, DR.OopsHold, DR.OopsMigrate, DR.LiftOopsHold, DR.OwesFare, DR.HasWuber, DR.AskGetApp, DR.GetAppOwed, DR.GetAppSent, DR.BookShareOn, DR.BookOwn, DR.SetBookOwn, DR.BookPeers,
--   DR.BookHeard, DR.BookTick, DR.BookBacklog, DR.Regulars, DR.SetRegulars, DR.SetRegularsPart, DR.RegularPrice, DR.RideTimes (3.0.0: when a player paid, for Drive.Log's count of rides)
-- Internals: book, noteWuber, ensure, touch, apply, newer, recordMessages, parts, pump (the sync's own paced queue),
--   ask (my open BKQ per crew window), ownList, appHeard (who sent a Wuber addon message this session)
-- Uses: (none)
-- Later: Drive.Net (DR.NetGift), Drive.AutoLines (DR.TellGift), Drive.Trade (DR.GiftTrade, DR.TradeWith, DR.TradePaying: the trade that is open with the rider), Drive.Mail (DR.MailNote, DR.MailList: DR.Customers lists a rider whose mail was seen; DR.MailRecord: OwesFare),
--   (Drive.Core, Drive.Team, Drive.Chat and Drive.Log load earlier: reached through DR at run
--   time: DR.Crew, DR.TrustKey, DR.peers, DR.Whisper, DR.CommBacklog, DR.ChatMode, DR.Log, DR.Opt,
--   DR.IsCrewKey, DR.WuberLine, DR.TPREFIX)
-- Events: listens On CHAT_MSG_ADDON (round 12: notes who runs Wuber, nothing else), On CHAT_MSG_SYSTEM ("No player named" after a sync whisper; a chat filter added at login
--   hides that line), Listen DRIVE_STATE (3.0: a rider in my queue who runs Wuber is noted; guild rides on the house), On GUILD_ROSTER_UPDATE (those too), login; Drive.Ready's DR.Tick calls DR.BookTick once a second; Drive.Team's whisper
--   handler hands BKH / BKQ / BKR to DR.BookHeard; Drive.Chat's DR.Pending / DR.MarkSent call
--   DR.GetAppOwed / DR.GetAppSent; fires (none: DR.Changed after an edit)
-- Standalone: no
-- Test: tests/drive/book_test.lua
-- From: new in Wuber 2.3.0 round 9 (FIXROUND-2.3.0 items 1 and 3)
--
-- The book is the driver's own: W.db.drive.book (made the first time something is written, so a driver
-- without notes saves exactly what 2.3.0 saved). Keyed by W.Key of the rider's full name:
--   book = { v = 1, seq = n, list = { [key] = rec }, seen = { [crew key] = their seq } }
--   rec  = { name, note (at most 200 bytes), noteAt (epoch of the last note edit), gift (epoch of the
--            last Gifted stamp), app (epoch the "Get Wuber" whisper last went), seq (this window's count),
--            wuber (round 12: epoch this window first knew they run Wuber; this window's own, never synced) }
--
-- Who sees it: nobody but this driver and the crew windows it marked "My own account" (a crew can
-- hold friends too, so trust in the crew is not enough). Never in a beacon, a group or channel message,
-- gossip, or anything a rider receives. The marks are this character's (W.Char().bookOwn[key] = true,
-- set on that member's Crew card, on each window for each of the others). The sync goes only by addon
-- WHISPER (prefix WUBERT, through Drive.Team's outbox and token bucket) to a member that is marked
-- here, that DR.TrustKey still trusts (my captain, or a member of my crew that runs Wuber) and that was
-- heard in the last 45 s; anything from anyone else is dropped. Nobody marked: nothing is sent. Off
-- with Settings "Share notes with my own accounts" (DR.Opt("shareNotes"), on by default).
--   BKH~1~top~seenYou[~r]  "my book's counter is at top; of yours I have everything up to seenYou"
--                      (to each marked window when it is first heard or newly marked (round 12: even
--                      with an empty book), then every 5 min; answered with
--                      my own BKH, marked r, when I have more than they have seen; an r is not answered)
--   BKQ~1~since        "send me your records after since" (one open question per window at a time)
--   BKR~1~seq~name~noteAt~gift~app~i/n~text~by[~ans]   one record (the note in up to 4 parts, 250 bytes
--                      each; by = the window that wrote the note; ans = the since of the answer it is part
--                      of, none for a live push: only records marked so count toward that answer)
--   BKE~1~since~upto~n~top   the end of an answer: n records with seq in (since, upto] went out
-- 'seen' (what I have of a window's book) moves only on a BKE whose n records all arrived, so a record
-- lost on the way (a reload, a dropped send, the queue's cap) is asked for again; a live push never
-- moves it. An answer stops at 400 records: the asker asks again from upto at once. A BKH whose top is
-- below what I have seen (their book started again) resets seen and asks from 0.
-- A marked window outside my group that logs off: the first "No player named" line after a sync whisper
-- drops its waiting messages and keeps it off the list until it is heard again (the line is hidden).
-- The queue's cap drops the oldest message to the same window first.
-- A record is sent at once to every marked window when it changes. Merge: per customer the newest note
-- edit wins (an emptied note too; the same second: the writer's key, then the text, so two windows
-- agree); a Gifted stamp is never removed by a sync (the latest is kept); the newest "Get Wuber" stamp
-- is kept. The sync's queue hands Drive.Team one message a second, only while its outbox is empty (so a
-- rider's PAID, CAST, END or ST never waits behind a sync) and only to a window still online and marked;
-- the windows take turns (the one whispered longest ago first), so no answer waits behind another's.
--
-- "Get Wuber" (Y1): for a rider who came by whisper or public chat (not through the app), the row
-- menu asks for it (DR.AskGetApp). It is then one of the whispers this window owes (DR.Pending): the
-- big button's click sends it (or the chat box and the driver's Enter), never by itself, and at
-- most once a day per customer (the stamp is shared with the crew).
-- Round 12 (TEST-FINDINGS-1119 item 4: it went to an app rider who had whispered by hand): never to
-- anyone Wuber knows runs Wuber (DR.HasWuber): a ride booked through the app (also a crew window's
-- ride id), the Wuber request line or a [Wuber] line, me or my crew, a driver heard, any Wuber addon
-- message from them this session, a saved Wuber contact (W.db.peers, W.db.seenDrivers), a rider who
-- pinged or booked on the network, or a book record marked so (rec.wuber, set the first time one of
-- the others said so while the rider has a record: it outlives a reload). (3.0) That is written when Wuber learns it
-- (noteWuber: an addon message from them, a ride of theirs moving on, a record made), not when a menu is opened; and never for the
-- request line or a [Wuber] line alone: they are words that anybody can type, so they count while the row stands and no longer.

local _, W = ...
local Mod = W.Module("Drive.Book", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local S = W.Str

local BOOK = {
	NOTE_MAX = 200,    -- bytes in one note
	NAME_MAX = 48,
	PEER_FRESH = 45,   -- a crew window heard (HI) this recently is online: it may be whispered
	HELLO_EVERY = 300, -- BKH again to a crew window this often (it may have reloaded)
	SYNC_MAX = 400,    -- records in one answer to a BKQ
	QUEUE_MAX = 1200,  -- messages waiting in the sync's queue (the oldest go first)
	MAX_BYTES = 250,
	FUTURE = 86400,    -- a time from a crew window more than a day ahead of mine is not believed
	HELLO_AGAIN = 10,  -- my BKH in answer to theirs, at most this often per window
	ASK_QUIET = 90,    -- an open BKQ with no answer for this long is given up (asked again on a BKH)
	KINDS = { BKH = true, BKQ = true, BKR = true, BKE = true, BKG = true },
	HEARD_MAX = 2000,  -- players kept in appHeard (then it starts again)
	HOLD_DAYS = 30,    -- "don't serve again until": this many days from the click
}
DR.BOOK = BOOK

local outq = {}    -- { to, key, kind, args }: the sync's messages, one a second
local replyAt = {} -- [crew key] = GetTime() of my last BKH answer to it (kept apart so an own-mark hello never holds it back)
local helloAt = {} -- [crew key] = GetTime() of my last BKH to it (this session)
local pend = {}    -- [sender|name|noteAt] = { n, parts, at }: a note arriving in parts
local sentAt = {}  -- [crew key] = GetTime() of the sync's last whisper to it
local turn, turnN = {}, 0 -- [crew key] = turnN at the sync's last whisper to it (the pump takes turns)
local goneAt = {}  -- [crew key] = GetTime() the game said it is not online (not whispered until heard again)
local ask = {}     -- [crew key] = { since, at, got = { [seq] = true } }: my open BKQ to that window
local newMark = {} -- [crew key] = true: marked "My own account" just now (a BKH goes on the next tick)
local ruleSent = {} -- [crew key] = { at, when }: the Regulars rule that window has from me (BKG)
local appHeard, appHeardN = {}, 0 -- [key] = true: a Wuber addon message came from them (this session)

local function stamp() return (type(time) == "function" and time()) or 0 end
local function now() return (type(GetTime) == "function" and GetTime()) or 0 end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
end

-- an epoch from the wire or saved data ("1795000000"; W.Int stops at 999999999), or nil
local function epoch(v)
	if type(v) == "number" then return (v == v and v > 0 and v % 1 == 0) and v or nil end
	if type(v) ~= "string" or not v:match("^%d+$") or #v > 10 then return nil end
	local n = tonumber(v)
	return (n and n > 0) and n or nil
end

-- (2.9.9) a count from the wire (a record's number, 0 too), digits only, or nil
local function count(v) return v == "0" and 0 or epoch(v) end

local function dayOf(t) return (type(date) == "function" and t and date("%Y%m%d", t)) or nil end

-- the saved book; made only for a write (make)
local function book(make)
	local d = W.db and W.db.drive
	if type(d) ~= "table" then return nil end
	local b = d.book
	if type(b) ~= "table" then
		if not make then return nil end
		b = { v = 1, seq = 0, list = {}, seen = {} }
		d.book = b
	end
	if type(b.list) ~= "table" then b.list = {} end
	if type(b.seen) ~= "table" then b.seen = {} end
	b.seq = tonumber(b.seq) or 0
	return b
end

local function keyOf(name)
	name = S(name)
	return name and W.Key(name) or nil
end

-- The record of a rider (by name or key), or nil. Read only.
function DR.BookEntry(name)
	local b, k = book(false), keyOf(name)
	local rec = b and k and b.list[k]
	return type(rec) == "table" and rec or nil
end

-- c (a queue customer or a name) has a record and Wuber knows they run Wuber: the record remembers it past a /reload. This
-- window's own mark: no record is made for it and nothing is sent. What they typed ("line") is no proof: then only what is known
-- of the name counts.
local function noteWuber(c)
	local name = type(c) == "table" and c.name or c
	local rec = DR.BookEntry(name)
	if not rec or rec.wuber then return end
	local why = DR.HasWuber(c)
	if why == "line" then why = DR.HasWuber(name) end
	if why and why ~= "crew" then rec.wuber = stamp() end
end

local function ensure(b, name)
	local k = keyOf(name)
	if not k then return nil end
	local rec = b.list[k]
	if type(rec) ~= "table" then
		rec = {}
		b.list[k] = rec
	end
	rec.name = W.Clean(S(name) or rec.name or k, BOOK.NAME_MAX)
	noteWuber(k)
	return rec, k
end

local function touch(b, rec)
	b.seq = b.seq + 1
	rec.seq = b.seq
end

---------------------------------------------------------------------------
-- The sync's wire (whispers to my own crew windows only)
---------------------------------------------------------------------------

function DR.BookShareOn()
	local v = call("Opt", "shareNotes")
	return v ~= false
end

-- this character's "My own account" marks: { [key] = true } (made only for a mark)
local function ownList(make)
	local ch = type(W.Char) == "function" and W.Char() or nil
	if type(ch) ~= "table" then return nil end
	if type(ch.bookOwn) ~= "table" then
		if not make then return nil end
		ch.bookOwn = {}
	end
	return ch.bookOwn
end

-- Whether this character marked the crew member key as one of the player's own accounts.
function DR.BookOwn(key)
	local l, k = ownList(false), S(key)
	return (l and k and l[k] == true) and true or false
end

-- The Crew card's "My own account" switch. Returns true when it changed.
function DR.SetBookOwn(key, on)
	local k = S(key)
	if not k or k == W.myKey then return false end
	on = on and true or false
	if DR.BookOwn(k) == on then return false end
	local l = ownList(on)
	if not l then return false end
	l[k] = on or nil
	if not on and next(l) == nil then
		local ch = W.Char()
		ch.bookOwn = nil
	end
	helloAt[k], replyAt[k], ask[k], ruleSent[k] = nil, nil, nil, nil
	-- round 12: newly marked: my BKH on the next tick (even with an empty book), so a window that has
	-- notes for me answers at once instead of at its next 5-minute hello
	newMark[k] = on or nil
	call("Changed")
	return true
end

-- The crew windows I may whisper now: { { key, name } } (marked as my own here, trusted, run Wuber,
-- heard in the last 45 s).
function DR.BookPeers()
	local out = {}
	if not DR.BookShareOn() or not ownList(false) then return out end
	local list = call("Crew")
	local t = now()
	for _, m in ipairs(type(list) == "table" and list or {}) do
		local k = type(m) == "table" and m.key
		local peer = k and DR.peers and DR.peers[k]
		if k and k ~= W.myKey and m.app ~= false and DR.BookOwn(k) and call("TrustKey", k) == true and peer
			and t - (tonumber(peer.at) or -1000) <= BOOK.PEER_FRESH then
			-- in my group but logged off (the game says so at once; "heard" lags 45 s): not whispered
			local unit = DR.units and DR.units[k]
			-- the game said "No player named" after our last whisper, and it was not heard since
			local gone = goneAt[k] and (tonumber(peer.at) or 0) <= goneAt[k]
			if not gone then goneAt[k] = nil end
			if not gone and not (unit and call("Online", unit) == false) then
				out[#out + 1] = { key = k, name = S(peer.name) or S(m.name) or k }
			end
		end
	end
	return out
end

-- full: the oldest message to the same window goes (so one window's backlog never eats another's
-- answer), else the oldest of all
local function queue(to, key, kind, ...)
	if #outq >= BOOK.QUEUE_MAX then
		local drop = 1
		for i, it in ipairs(outq) do
			if it.key == key then
				drop = i
				break
			end
		end
		table.remove(outq, drop)
	end
	outq[#outq + 1] = { to = to, key = key, kind = kind, args = { ... } }
end

-- drops what waits for one window (kinds: { BKR = true, ... }; nil: everything)
local function unqueue(key, kinds)
	for i = #outq, 1, -1 do
		local it = outq[i]
		if it.key == key and (not kinds or kinds[it.kind]) then table.remove(outq, i) end
	end
end

-- (tests) how many sync messages wait
function DR.BookBacklog() return #outq end

-- one message to Drive.Team, only when its own outbox and bulk lane are empty
-- (a window that went offline, or is no longer marked, gets nothing: what waited for it is dropped,
-- so no whisper goes to someone who is not there). Windows take turns (AUD-140): the next message is
-- the oldest one to the window whispered longest ago, so a second window's answer never waits behind
-- a first window's whole book (its open ask would give up after BOOK.ASK_QUIET and ask it all again).
local function pump()
	if #outq == 0 then return end
	local a, b = call("CommBacklog")
	if (tonumber(a) or 0) > 0 or (tonumber(b) or 0) > 0 then return end
	local live = {}
	for _, p in ipairs(DR.BookPeers()) do live[p.key] = true end
	local pick, best
	for i, it in ipairs(outq) do
		if live[it.key] and (not best or (turn[it.key] or 0) < best) then pick, best = i, turn[it.key] or 0 end
	end
	if not pick then
		for i = #outq, 1, -1 do outq[i] = nil end
		return
	end
	local item = outq[pick]
	-- what waited ahead of it for a window that is not there goes (as when it reached the front)
	for i = pick, 1, -1 do
		if i == pick or not live[outq[i].key] then table.remove(outq, i) end
	end
	turnN = turnN + 1
	turn[item.key] = turnN
	sentAt[item.key] = now()
	if type(W.ExpectNotFound) == "function" then W.ExpectNotFound(item.key, 5) end -- the game's line about this whisper is ours (one)
	call("Whisper", item.to, item.kind, unpack(item.args))
end

-- a note cut into parts that fit next to the header: { { text, space } }, never through a UTF-8 letter.
-- W.Clean trims a part's edges, so a part never ends in a space and a space that would start the next
-- part is left out and marked on this one (space = true: "i/n+" on the wire, put back on arrival).
local function parts(text, room)
	local out = {}
	room = math.max(20, room)
	while #text > room do
		local cut = room
		while cut > 1 do
			local b = text:byte(cut + 1)
			if not (b and b >= 128 and b < 192) and text:sub(cut, cut) ~= " " then break end
			cut = cut - 1
		end
		local rest = text:sub(cut + 1)
		local space = rest:sub(1, 1) == " "
		out[#out + 1] = { text:sub(1, cut), space }
		text = space and rest:sub(2) or rest
	end
	out[#out + 1] = { text, false }
	return out
end

-- the BKR messages of one record: { { args } } (ans: the since of the answer they belong to; nil for a
-- live push)
local function recordMessages(rec, ans)
	local seq, name = tostring(rec.seq or 0), W.Clean(rec.name or "", BOOK.NAME_MAX)
	local noteAt, gift, app = tostring(rec.noteAt or ""), tostring(rec.gift or ""), tostring(rec.app or "")
	local by = S(rec.noteBy) or ""
	ans = ans and tostring(ans) or nil
	local head = #("BKR~1~") + #seq + #name + #noteAt + #gift + #app + #by + 7 + 6 + (ans and #ans + 1 or 0)
	local list = parts(rec.note or "", BOOK.MAX_BYTES - head)
	local out = {}
	for i, part in ipairs(list) do
		out[#out + 1] = { seq, name, noteAt, gift, app, i .. "/" .. #list .. (part[2] and "+" or ""), part[1], by, ans }
	end
	return out
end

local function sendRecord(to, key, rec, ans)
	for _, args in ipairs(recordMessages(rec, ans)) do queue(to, key, "BKR", unpack(args, 1, ans and 9 or 8)) end
end

-- a changed record goes to every marked window now
local function pushAll(rec)
	for _, p in ipairs(DR.BookPeers()) do sendRecord(p.name, p.key, rec) end
end

-- whether a note (noteAt, by, text) beats the record's: the later edit; the same second: the
-- writer's key, then the text (both windows compare the same three things, so they agree; a record's
-- seq is not used: each window counts its own)
local function newer(rec, noteAt, by, note)
	local mine = tonumber(rec.noteAt) or 0
	if noteAt ~= mine then return noteAt > mine end
	by, note = by or "", note or ""
	local myBy, myNote = S(rec.noteBy) or "", rec.note or ""
	if by ~= myBy then return by > myBy end
	return note > myNote
end

-- A record from a crew window, merged. Returns whether mine changed.
local function apply(b, name, noteAt, gift, app, note, by)
	local rec = ensure(b, name)
	if not rec then return false end
	local changed = false
	local cap = stamp() + BOOK.FUTURE
	noteAt = (noteAt and noteAt <= cap) and noteAt or nil
	note = W.Clean(note or "", BOOK.NOTE_MAX)
	by = S(by) and W.Key(S(by)) or nil
	if noteAt and newer(rec, noteAt, by, note) then
		rec.note = note ~= "" and note or nil
		rec.noteAt = noteAt
		rec.noteBy = by
		changed = true
	end
	gift = (gift and gift <= cap) and gift or nil
	if gift and gift > (tonumber(rec.gift) or 0) then -- (3.0.0: the last gift counts, no more the first)
		rec.gift = gift
		changed = true
	end
	app = (app and app <= cap) and app or nil
	if app and app > (tonumber(rec.app) or 0) then
		rec.app = app
		changed = true
	end
	if changed then touch(b, rec) end
	return changed
end

-- (3.0.2) The Regulars rule is one rule for the player's own windows (marked in both, as the notes): BKG~at~rides~percent,
-- 0 for an empty box. The last change wins (ch.regularsAt, its time; a rule from 2.9 has none and is older than any
-- change). A window that is not marked here never changes it.
local function ruleAt()
	local ch = DR.char()
	return epoch(ch.regularsAt) or (type(ch.regulars) == "table" and 1 or 0)
end

local function ruleTouched(ch) ch.regularsAt = math.max(stamp(), ruleAt() + 1) end

local function sendRule()
	local at, t, here = ruleAt(), now(), {}
	if at == 0 then return end
	local r = type(DR.char().regulars) == "table" and DR.char().regulars or {}
	for _, p in ipairs(DR.BookPeers()) do
		here[p.key] = true
		local sent = ruleSent[p.key]
		if not sent or sent.at ~= at or t - sent.when >= BOOK.HELLO_EVERY then
			ruleSent[p.key] = { at = at, when = t }
			unqueue(p.key, { BKG = true })
			queue(p.name, p.key, "BKG", at, r.after or 0, r.off or 0)
		end
	end
	for k in pairs(ruleSent) do if not here[k] then ruleSent[k] = nil end end
end

local function heardRule(key, at, after, off)
	if not at or not after or not off or at > stamp() + BOOK.FUTURE then return end
	local mine = ruleAt()
	if at < mine then ruleSent[key] = nil end -- theirs is the older one: they get mine on the next tick
	if at <= mine then return end
	local ch = DR.char()
	after, off = math.min(99, after), math.min(DR.REGULAR_MAX_OFF, off)
	ch.regulars = (after > 0 or off > 0) and { after = after > 0 and after or nil, off = off > 0 and off or nil } or nil
	ch.regularsAt = at
	ruleSent[key] = { at = at, when = now() }
	call("Changed")
	W.Fire("SETTINGS", "drive.regulars")
end

-- BKH / BKQ / BKR / BKE / BKG from a whisper (Drive.Team): true when it was one of the book's kinds.
function DR.BookHeard(kind, key, sender, p)
	if not BOOK.KINDS[kind] then return false end
	if kind == "BKG" and key and key ~= W.myKey and not DR.BookOwn(key) then call("SteerRefused", key) end
	-- only windows marked here as my own accounts (and still trusted crew), only while sharing is on
	if not DR.BookShareOn() or not key or key == W.myKey or not DR.BookOwn(key)
		or call("TrustKey", key) ~= true then return true end
	p = type(p) == "table" and p or {}
	if kind == "BKG" then
		heardRule(key, epoch(p[3]), count(p[4]), count(p[5]))
	elseif kind == "BKH" then
		local top, seenYou = epoch(p[3]) or 0, count(p[4]) or 0
		local b = book(false)
		local seen = b and tonumber(b.seen[key]) or 0
		-- their book started again (a new SavedVariables, a wipe): what I have seen of it means nothing
		if b and top < seen then
			b.seen[key] = nil
			seen = 0
			ask[key] = nil
		end
		local open = ask[key]
		if top > seen and not open then
			ask[key] = { since = seen, at = now(), got = {} }
			queue(sender, key, "BKQ", seen)
		end
		-- they have not seen all of mine (a reload, a lost answer): my BKH, so they ask (never an
		-- answer to an answer)
		if p[5] ~= "r" and b and b.seq > seenYou and now() - (replyAt[key] or -1000) >= BOOK.HELLO_AGAIN then
			replyAt[key] = now()
			queue(sender, key, "BKH", b.seq, seen, "r")
		end
	elseif kind == "BKQ" then
		-- one answer at a time: what still waits of an older answer to them is dropped first
		unqueue(key, { BKR = true, BKE = true })
		local b = book(false)
		local since = count(p[3]) or 0
		local list = {}
		for _, rec in pairs(b and b.list or {}) do
			if type(rec) == "table" and (tonumber(rec.seq) or 0) > since then list[#list + 1] = rec end
		end
		table.sort(list, function(x, y) return (x.seq or 0) < (y.seq or 0) end)
		local n = math.min(#list, BOOK.SYNC_MAX)
		for i = 1, n do sendRecord(sender, key, list[i], since) end
		local top = b and b.seq or 0
		local upto = n < #list and (tonumber(list[n].seq) or since) or math.max(since, top)
		queue(sender, key, "BKE", since, upto, n, top)
	elseif kind == "BKE" then
		local a = ask[key]
		local since, upto = count(p[3]), count(p[4])
		local n, top = count(p[5]), count(p[6]) or 0
		if not a or since ~= a.since or not upto or not n then return true end
		ask[key] = nil
		local got = 0
		for s in pairs(a.got) do if s > since and s <= upto then got = got + 1 end end
		if got ~= n then return true end -- something was lost: asked again on their next BKH
		local b = book(n > 0 or upto > since)
		if b and upto > (tonumber(b.seen[key]) or 0) then b.seen[key] = upto end
		if upto < top then
			ask[key] = { since = upto, at = now(), got = {} }
			queue(sender, key, "BKQ", upto)
		end
	else
		local seq, name = epoch(p[3]) or 0, W.Clean(p[4] or "", BOOK.NAME_MAX)
		local noteAt, gift, app = epoch(p[5]), epoch(p[6]), epoch(p[7])
		local i, n, plus = (p[8] or ""):match("^(%d+)/(%d+)(%+?)$")
		i, n = tonumber(i), tonumber(n)
		if not keyOf(name) or not i or not n or n < 1 or n > 4 or i > n then return true end
		local text = (p[9] or "") .. ((plus == "+" and i < n) and " " or "")
		if n > 1 then
			local id = key .. "|" .. name .. "|" .. tostring(noteAt)
			local e = pend[id]
			if not e or e.n ~= n then
				e = { n = n, parts = {}, at = now() }
				pend[id] = e
			end
			e.parts[i] = text
			for j = 1, n do if not e.parts[j] then return true end end
			pend[id] = nil
			text = table.concat(e.parts)
		end
		local b = book(true)
		if not b then return true end
		-- only a record marked as part of the open answer counts toward it (a live push's seq may be stale)
		local a = ask[key]
		if a and p[11] == tostring(a.since) and seq > a.since then
			a.got[seq] = true
			a.at = now()
		end
		if apply(b, name, noteAt, gift, app, text, p[10]) then call("Changed") end
	end
	return true
end

-- Round 12: anyone a Wuber addon message comes from (any prefix of ours, any channel) runs Wuber, so
-- "Get Wuber" is never offered to them. Only the key is kept; the message is not read.
W.On("CHAT_MSG_ADDON", function(prefix, _, _, sender)
	prefix = S(prefix)
	if not prefix or (prefix ~= W.PREFIX and prefix ~= DR.TPREFIX) then return end
	local k = keyOf(sender)
	if not k or k == W.myKey or appHeard[k] then return end
	if appHeardN >= BOOK.HEARD_MAX then appHeard, appHeardN = {}, 0 end
	appHeard[k] = true
	appHeardN = appHeardN + 1
	noteWuber(k)
end)

W.Listen("DRIVE_STATE", function(c)
	if type(c) == "table" and S(c.name) and not S(c.helperOf) then noteWuber(c) end
end)

-- "No player named X is currently playing." just after the sync whispered X (a marked window outside my
-- group that logged off): X's waiting messages go, and X is not whispered again until it is heard.
-- Returns X's key when the line is about such a window. (What the chat shows is Net.Base's W.OwnNotFound: one line for each
-- whisper, the claim made where the sync whispers.)
local function notFound(text)
	local k = type(W.NotFoundKey) == "function" and W.NotFoundKey(text) or nil
	if k and sentAt[k] and now() - sentAt[k] <= 5 then return k end
	return nil
end

W.On("CHAT_MSG_SYSTEM", function(text)
	local k = notFound(text)
	if not k then return end
	goneAt[k] = now()
	unqueue(k)
	ask[k], helloAt[k], replyAt[k], ruleSent[k] = nil, nil, nil, nil
end)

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

-- Once a second (Drive.Ready's DR.Tick): a BKH to each crew window newly heard (or every 5 min),
-- the Regulars rule to those that do not have it, then one waiting message. Nothing at all while the book is empty and the
-- rule was never set.
function DR.BookTick()
	local b = book(false)
	local t = now()
	if next(newMark) then
		for _, p in ipairs(DR.BookPeers()) do
			if newMark[p.key] then
				helloAt[p.key] = t
				queue(p.name, p.key, "BKH", b and b.seq or 0, b and tonumber(b.seen[p.key]) or 0)
				newMark[p.key] = nil -- (2.3.2, C8) kept until that window is heard (not yet grouped: it waits)
			end
		end
	end
	if b and b.seq > 0 then
		local here = {}
		for _, p in ipairs(DR.BookPeers()) do
			here[p.key] = true
			if t - (helloAt[p.key] or -1000) >= BOOK.HELLO_EVERY then
				helloAt[p.key] = t
				queue(p.name, p.key, "BKH", b.seq, tonumber(b.seen[p.key]) or 0)
			end
		end
		-- a crew window that went quiet gets a BKH again as soon as it is back
		for k in pairs(helloAt) do if not here[k] then helloAt[k] = nil end end
		for k in pairs(replyAt) do if not here[k] then replyAt[k] = nil end end
	end
	sendRule()
	for id, e in pairs(pend) do
		if t - (e.at or 0) > 60 then pend[id] = nil end
	end
	for k, a in pairs(ask) do
		if t - (a.at or 0) > BOOK.ASK_QUIET then ask[k] = nil end
	end
	pump()
end

---------------------------------------------------------------------------
-- Editing (this window)
---------------------------------------------------------------------------

-- One note per customer (200 bytes; "" or nil clears it). Returns true.
function DR.SetNote(name, text)
	if not keyOf(name) then return false end
	text = W.Clean(S(text) or "", BOOK.NOTE_MAX)
	local old = DR.BookEntry(name)
	if (old and old.note or "") == text then return true end
	local b = book(true)
	if not b then return false end
	local rec = ensure(b, name)
	rec.note = text ~= "" and text or nil
	rec.noteAt = math.max(stamp(), (tonumber(rec.noteAt) or 0) + 1)
	rec.noteBy = W.myKey
	touch(b, rec)
	pushAll(rec)
	call("Changed")
	return true
end

-- "Gifted <date>": the day of the last ride that was a gift to them (3.0.0: a new gift, a new date). Only the book: DR.GiftRide
-- takes the fare off. Returns true and the date.
function DR.SetGifted(name)
	if not keyOf(name) then return false end
	local b = book(true)
	if not b then return false end
	local rec = ensure(b, name)
	rec.gift = math.max(stamp(), (tonumber(rec.gift) or 0) + 1)
	touch(b, rec)
	pushAll(rec)
	call("Changed")
	return true, rec.gift
end

-- Whether a gift given in this window counts in the whole crew: the captain's, one of the captain's own, or a Warlock's (DR.GoldKey, as
-- the other windows see this one). A friend who only clicks the portal gives nobody's fare away.
local function giftCounts()
	local captain = DR.char().captain
	return captain == "" or call("IsWarlock") == true or DR.BookOwn(W.Key(captain)) == true
end

-- (2.7.0) Whether c's ride can still be made a gift: a listed ride, not yet paid or finished, not already one.
function DR.CanGift(c)
	return type(c) == "table" and not c.gifted and not c.prepaid and c.state ~= "lead" and c.state ~= "done" and c.state ~= "paid"
		and DR.customers ~= nil and DR.customers[c.key] == c and giftCounts()
		and call("TradePaying", c.key) ~= true -- (3.0.0: both sides have accepted, their gold is on its way)
end

-- (2.7.0) "Gift ride": no fare for this one ride, at any point of it. The mark is the ride's own: the book's
-- date is no limit. Returns true when the ride became a gift.
-- (3.0.0) undo: the driver's click, which they can take back for DR.GIFT_UNDO seconds. This window asks for nothing from the click on;
-- the rider, the crew and the book hear of the gift when that time is over (DR.GiftSettle), as a gift can't be unsaid. Sooner when it
-- would be too late for them: they land, they leave after the summon, a trade with them opens, a whisper says that the ride is free,
-- they book again, this window logs out. With a trade open they could pay in those seconds: it stands at once, and that trade is closed
-- (DR.GiftTrade). c.giftMine: given with a click in this window. c.giftHeld: what was
-- there before the click; book: the driver gave it, so the book gets the date (a guild ride's gift is no present of theirs).
DR.GIFT_UNDO = 5
function DR.GiftRide(c, undo)
	if not DR.CanGift(c) then return false end
	local held = { short = c.short, shortTold = c.shortTold, book = undo and true or nil }
	c.gifted, c.giftHeld, c.giftMine = true, held, held.book
	c.short, c.shortTold = nil, nil
	if not undo or call("TradeWith", c.key) == true then return DR.GiftSettle(c) end
	W.After(DR.GIFT_UNDO, function() if c.giftHeld == held then DR.GiftSettle(c) end end)
	call("Changed")
	return true
end

-- The gift stands: everybody is told, and the book has the date. False when nothing was held.
-- (4.2.1) A rider who asked by whisper has no page in Wuber that says "nothing to pay", and did not know that the ride was a present. Now a rider whose
-- Wuber is not told gets one whisper (DR.TellGift), and the driver a line in the chat. how: "heard", the rider hears of it in this same moment;
-- "later", this window logs out: told after the /reload, if they are still here.
function DR.GiftSettle(c, how)
	local held = type(c) == "table" and c.giftHeld
	if not held then return false end
	c.giftHeld = nil
	if held.book then DR.SetGifted(c.name) end
	if W.InGroup() then call("SendState", c) end -- the crew windows bill this ride too
	local told = call("NetGift", c) == true or how == "heard" -- (their own Wuber; 4.2.1: told, whether the rider knows of it now)
	if held.book then call("GiftTrade", c) end -- (nobody pays for a present)
	if held.book and not c.crewRide then -- (4.2.1: the driver's own present: the rider is told in one way or the other, then the driver)
		if not told then told = call("TellGift", c, how == "later") == true end
		if how ~= "later" then DR.GiftSaid(c, told) end
	end
	call("Changed")
	return true
end

-- (4.2.1) The driver's own line in the chat, once the gift is final: they see that the click worked. told: a message went to the rider; the line never
-- says so on a guess.
function DR.GiftSaid(c, told)
	local who = W.ShowName(c.name, "rider", "as")
	W.Print("|cffffd100" .. (told and W.Lf("Gift given: %s pays nothing for this ride, and has been told.", who) or W.Lf("Gift given: %s pays nothing for this ride.", who)) .. "|r")
end

-- The click is taken back: the ride costs what it did. False when the gift stands already.
function DR.GiftUndo(c)
	local held = type(c) == "table" and c.giftHeld
	if not held then return false end
	c.gifted, c.giftHeld, c.giftMine, c.short, c.shortTold = nil, nil, nil, held.short, held.shortTold
	call("Changed")
	return true
end

-- They paid in another window while the gift was held: there was none, and the driver who gave it is told
local function missed(c)
	W.Log("pay.gift", "paid-before-they-heard-of-it", c.key)
	DR.GiftUndo(c)
	W.Print(W.Lf("%s paid before the gift reached them, so it was not given.", W.ShowName(c.name, "rider", "as")))
end

-- Gold came from a rider whose ride is the driver's gift (Drive.Queue, c.paid counts it already). All of the fare while the gift was held: no
-- gift. Else the gift stands, the ride shows as paid, and the driver hears it: in the window that has the gold and in the one that gave
-- the ride. Returns true when the gift stands.
function DR.GiftPaid(c, copper, mine)
	if type(c) ~= "table" or not c.gifted or c.crewRide or c.guildHouse or c.guildGift then return false end
	if c.giftHeld and (c.paid or 0) >= (c.price or 0) then missed(c) return false end
	DR.GiftSettle(c)
	if mine or c.giftMine then
		W.Log("pay.gift", "gold-for-a-ride-given-away", c.key, copper)
		W.Print(W.Lf("%s gave you %s, though the ride was a gift.", W.ShowName(c.name, "rider", "as"), W.Money(copper)))
	end
	return true
end

-- as they land or the ride ends
W.Listen("DRIVE_STATE", function(c)
	if type(c) ~= "table" or not c.giftHeld then return end
	if c.state == "arrived" then DR.GiftSettle(c) elseif c.state == "paid" then missed(c) end
end)

-- (3.0.0) The Gift button glows for a rider worth one: their rides with a fare since the last gift, from DR.GIFT_GLOW_AT on.
-- DR.GiftDue(c) -> how many, and whether they ever had a gift; nil: no glow
DR.GIFT_GLOW_AT = 10
function DR.GiftDue(c)
	if not DR.CanGift(c) then return nil end
	local rec = DR.BookEntry(c.name)
	local n = DR.FaresSince(c.name, rec and tonumber(rec.gift))
	if n < DR.GIFT_GLOW_AT then return nil end
	return n, rec ~= nil and rec.gift ~= nil
end

-- (3.0.0) Whether "Guild rides on the house" counts in this window: the captain's word. A crew member's own switch promises nobody the
-- captain's fare, also while their window is the one riders ask.
function DR.GuildHouseOn()
	return DR.Opt("guildHouse") == true and call("IsCaptain") == true
end

-- (2.8.2) "Guild rides on the house" (Settings, Driving; DR.Opt("guildHouse"), off by default): a Wuber request from
-- a rider in this character's own guild becomes a gift ride the moment it is taken (Drive.Net), the row marked
-- c.guildHouse. The check is the game's live guild roster (W.InMyGuild), here and now, never what the rider says.
-- Once taken it stands: a guild change or the setting switched off later does not bring the fare back (the rider was
-- told nothing is owed). Returns true when nothing is owed for this ride any more.
-- (3.0.0) A rider who paid part of the fare before they booked gets the driver's plain "Gift ride"
-- (their log lines stand).
function DR.GuildHouseRide(c, buyer)
	if type(c) ~= "table" or c.crewRide or c.prepaid or c.helperOf then return false end
	if c.guildHouse then return true end
	if not DR.GuildHouseOn() or c.gifted then return false end
	local mate, unsure
	if type(W.InMyGuild) == "function" then mate, unsure = W.InMyGuild(buyer or c.name) end
	if mate ~= true then
		if c.key then W.LogState("pay.guild-ride", unsure and "no-the-game-has-no-guild-list-yet" or "no-not-in-my-guild", c.key, nil, "guild:" .. c.key) end
		return false
	end
	W.Log("pay.nothing-owed", "guild-rides-are-free", c.key)
	if (tonumber(c.paid) or 0) > 0 then
		c.guildGift = true -- (the rider is told that it is a guild ride, no present of the driver's: Drive.Net)
		if DR.customers[c.key] == c and DR.CanGift(c) then return DR.GiftRide(c) end
		c.gifted = true -- (they have left)
		return true
	end
	c.guildHouse, c.gifted, c.price = true, true, 0
	c.wuberHour, c.agreedPrice = nil, nil
	c.short, c.shortTold = nil, nil
	if W.InGroup() then call("SendState", c) end -- the crew windows bill this ride as a gift too
	call("Changed")
	return true
end

-- (3.0.0) Whether this row's ride was booked through Wuber: the request came to this window (c.booked, Drive.Net's onRequest), or to
-- another one of the crew, which passes the ride's id on (c.rideId). Only such a ride can be a guild ride on the house: a guild member who
-- whispers, asks in a chat, is added by hand or is simply in the group is a customer like any other.
function DR.GuildHouseBooked(c)
	return type(c) == "table" and not c.scrollHop and (c.booked == true or c.wuberRide ~= nil or c.rideId ~= nil)
end

-- (3.0.0) A booking taken before the game listed its rider as a guild member still becomes free: the check is made again as the row
-- moves on, in the first seconds after landing and when the rider leaves (Drive.Queue), when the guild roster arrives and when the
-- setting is switched on. Only the window that runs the service checks: a crew member's own switch does not waive the captain's
-- fare. The game alone says who is in the guild (W.InMyGuild), nobody's message. Returns true when nothing is owed for this ride.
function DR.GuildHouseCheck(c)
	if type(c) ~= "table" then return false end
	if c.guildHouse then return true end
	if not DR.GuildHouseBooked(c) or not DR.GuildHouseOn() or c.gifted or c.prepaid or c.walked or c.helperOf or c.cameWith then return false end
	if c.state == "lead" or c.state == "paid" or c.state == "done" then return false end
	if call("Mode") == "raid" or call("NeverRider", c.key) or call("CrewRideKey", c.key) then return false end
	if not DR.GuildHouseRide(c) then return false end
	if c.guildHouse then
		if c.wuberPrice then c.wuberPrice = 0 end
		call("LogGuildLanded", c) -- known only after landing: the ride's 0g line is still due
	end
	return true
end

-- (3.0.0) What the game says of this rider, while the setting is on, kept on the row (the captain's window alone looks).
-- c.mate: true, in my guild; false, not; nil, the game can't say yet.
-- c.spared: true, or the game can't say yet: Wuber never blocks them by itself for leaving unpaid, the driver decides (DR.NonPayer).
-- The crew's windows hear that with the row (ST flag m): the one that summoned the rider is the one that would block.
function DR.GuildHouseLook(c)
	if type(c) ~= "table" or call("IsCaptain") ~= true then return end
	local on = DR.GuildHouseOn() and not c.crewRide
	local was = c.mate
	if on and type(W.InMyGuild) == "function" then
		local yes, unsure = W.InMyGuild(c.name)
		if yes or not unsure then c.mate = yes == true end
	else
		c.mate = nil
	end
	local spared = on and c.mate ~= false or nil
	local told = spared ~= c.spared
	c.spared = spared
	if told and not c.gifted and DR.customers[c.key] == c and call("Rank", c.state) >= call("Rank", "joined") and W.InGroup() then call("SendState", c) end
	if told or was ~= c.mate then call("Changed") end
end

-- (3.0.0) Seconds a leaver's row waits for the game's guild list before it is decided on without it (DR.OwingTick).
DR.GUILD_WAIT = 30
function DR.GuildHouseWaits(c, waited)
	return waited < DR.GUILD_WAIT and c.spared == true and c.mate == nil and DR.GuildHouseOn()
end

-- (3.0.0) The words on the row of a guild member who did not book through Wuber: they would ride free if they did. Else nil.
function DR.GuildHouseHint(c)
	if type(c) ~= "table" or c.mate ~= true or not DR.GuildHouseOn() or DR.GuildHouseBooked(c) then return nil end
	if c.gifted or c.crewRide or c.prepaid or c.walked or c.helperOf or c.cameWith or c.state == "paid" or c.state == "done" then return nil end
	return W.L["Guildie: free with Wuber"]
end

-- (3.0.0) Every rider is looked at anew. One who left with the fare of a booking open and is known as a guild member only now, in the
-- two minutes a leaver is kept in sight (DR.recentLeft): the ride they had becomes a guild ride too, and what Wuber noted against them for
-- it goes (DR.OwesNothing).
function DR.GuildHouseSweep()
	for _, c in ipairs(call("Sorted") or {}) do
		DR.GuildHouseLook(c)
		DR.GuildHouseCheck(c)
	end
	if not DR.GuildHouseOn() then return end
	for _, e in pairs(DR.recentLeft or {}) do
		if (e.c.tries or 0) > 0 and DR.GuildHouseCheck(e.c) then call("OwesNothing", e.c) end
	end
end

W.Listen("DRIVE_STATE", function(c)
	DR.GuildHouseLook(c)
	DR.GuildHouseCheck(c)
end)
local sweepDue = false
W.On("GUILD_ROSTER_UPDATE", function()
	if sweepDue or not DR.GuildHouseOn() then return end
	sweepDue = true -- (a big guild's roster changes in bursts: looked at once)
	W.After(0.3, function()
		sweepDue = false
		DR.GuildHouseSweep()
		call("AnswerZero")
	end)
end)

-- (3.0.0) Whether a ride that this player books through Wuber is one on the house: the row says so, or (before it is booked) the setting
-- is on and the game lists them in the guild now. It says nothing about a ride asked for in any other way. A ride that has landed
-- says nothing about the next one: that is a new question.
function DR.GuildHouseFree(name)
	local k = W.Key(name)
	if not k then return false end
	local c = DR.customers and DR.customers[k]
	if type(c) == "table" and c.state ~= "arrived" and c.state ~= "paid" and c.state ~= "done" then
		if c.guildHouse then return true end
		if c.gifted or c.crewRide then return false end
	end
	return DR.GuildHouseOn() and type(W.InMyGuild) == "function" and W.InMyGuild(name) == true
end

-- (3.0.0) Whether that can't be said yet: the game has no guild list, or one that shows them offline (W.InMyGuild asks it for a new one).
function DR.GuildHouseUnknown(name)
	if not DR.GuildHouseOn() then return false end
	local yes, unsure = W.InMyGuild(name)
	return not yes and unsure == true
end

-- (2.8.2) The words for it on the driver's own screens: "Guildie: on the house", else nil.
function DR.GuildHouseLabel(name)
	return DR.GuildHouseFree(name) and W.L["Guildie: on the house"] or nil
end

-- Whether this rider left owing (Drive.Mail's list: it goes when they pay, or after 30 days).
function DR.OwesFare(name)
	local rec = call("MailRecord", name)
	return type(rec) == "table" and (tonumber(rec.due) or 0) > 0
end

-- "Don't serve again until <date>" (the driver's own, never sent, never shown to the rider): book.hold[key] =
-- the epoch it ends. It is not in a record, so no note sync, beacon, whisper or line ever carries it. Checked
-- when used: past its date it is gone (and tidied away here), nobody is told.
function DR.ServeHold(name)
	local b, k = book(false), keyOf(name)
	local t = b and k and type(b.hold) == "table" and tonumber(b.hold[k]) or nil
	if not t then return nil end
	if t <= stamp() then
		b.hold[k] = nil
		if type(b.oopsHold) == "table" then b.oopsHold[k] = nil end
		call("OopsForget", k)
		return nil
	end
	return t
end

-- on: HOLD_DAYS from now (returns the epoch); off: takes it away (returns nil)
function DR.SetServeHold(name, on)
	local k = keyOf(name)
	if not k then return nil end
	if on ~= true then call("OopsForget", k) end -- a lifted hold blocks nothing, Oops's mark included
	local b = book(on == true)
	if not b then return nil end
	if type(b.hold) ~= "table" then
		if on ~= true then return nil end
		b.hold = {}
	end
	b.hold[k] = on == true and (stamp() + BOOK.HOLD_DAYS * 86400) or nil
	-- a hold the driver set or lifted themselves is theirs, not an Oops's
	if type(b.oopsHold) == "table" then b.oopsHold[k] = nil end
	call("Changed")
	return b.hold[k]
end

-- "Oops, wrong invite" (Drive.Careful) holds the player the same way; only that hold is marked, so the driver's
-- invite by hand (Drive.Queue) lifts it and leaves a hold they set themselves.
function DR.OopsHold(name)
	local k = keyOf(name)
	if not k or DR.ServeHold(name) then return end
	if not DR.SetServeHold(name, true) then return end
	local b = book(false)
	if type(b.oopsHold) ~= "table" then b.oopsHold = {} end
	b.oopsHold[k] = true
end

-- 2.6.5 saved an Oops as a mark alone (Drive.Careful). At login a mark with no hold gets one: HOLD_DAYS from the
-- mark's date, else from now (2.6.5 stamped the game's uptime clock, which is no date). Run out already: unmarked.
function DR.OopsMigrate()
	local d = W.db and W.db.drive
	local marks = type(d) == "table" and type(d.oops) == "table" and d.oops.players
	if type(marks) ~= "table" or not next(marks) then return end
	local b = book(true)
	if type(b.hold) ~= "table" then b.hold = {} end
	if type(b.oopsHold) ~= "table" then b.oopsHold = {} end
	local now = stamp()
	for k, at in pairs(marks) do
		if not b.hold[k] then
			at = tonumber(at)
			if not at or at < 1e9 or at > now then at = now end
			local till = at + BOOK.HOLD_DAYS * 86400
			if till > now then
				b.hold[k], b.oopsHold[k] = till, true
			else
				marks[k] = nil
			end
		end
	end
end

function DR.LiftOopsHold(name)
	local b, k = book(false), keyOf(name)
	if b and k and type(b.oopsHold) == "table" and b.oopsHold[k] then
		DR.SetServeHold(name, false)
		if DR.leftEarly then DR.leftEarly[k] = nil end -- declining or leaving the wrong invite was no "left early"
	end
end

---------------------------------------------------------------------------
-- Facts from the earnings log (nothing new is recorded for them)
---------------------------------------------------------------------------

local EMPTY_LIST = {}

-- (3.0.2) What the log says of one player, worked out from that player's own lines (DR.RiderLines) the first time it is asked, and kept
-- until a line of the log changes: { name, times = { sorted, DR.RideAt }, fares = { the same, without the rides on the house }, last,
-- place }, from my rides and the crew's; nil: no line. (It was an index of everybody, made anew from the whole log at every payment:
-- with 9,000 rides 4 MB kept and 5 MB of garbage each time.)
local known, knownOf = {}, {}
local function logEntry(k)
	local l = call("Log")
	if type(l) ~= "table" or not k then return nil end
	local rides = type(l.rides) == "table" and l.rides or EMPTY_LIST
	local team = type(l.team) == "table" and l.team or EMPTY_LIST
	local nr, nt = #rides, #team
	local lr, lt = rides[nr], team[nt]
	local reset = type(l.earningsReset) == "table" and l.earningsReset or nil
	local rn = reset and tonumber(reset.ridesN) or nil
	local rat = reset and tonumber(reset.at) or nil
	local edits, cut, o = call("RidesEdits"), call("RidesCut"), knownOf
	if not (o.rides == rides and o.team == team and o.nr == nr and o.nt == nt and o.lr == lr and o.lt == lt and o.rn == rn and o.rat == rat and o.edits == edits and o.cut == cut) then
		known = {}
		o.rides, o.team, o.nr, o.nt, o.lr, o.lt, o.rn, o.rat, o.edits, o.cut = rides, team, nr, nt, lr, lt, rn, rat, edits, cut
	end
	if known[k] ~= nil then return known[k] or nil end
	local e
	local ridesAt, teamAt = DR.RiderLines(k)
	for _, list in ipairs({ rides, team }) do
		for _, lineIdx in ipairs(list == rides and ridesAt or teamAt) do
			local at, copper, name, dest, how, price, mark = tostring(list[lineIdx]):match("^([^,]*),([^,]*),([^,]*),([^,]*),?([^,]*),?([^,]*),?([^,]*)")
			at = tonumber(at)
			if at then
				e = e or { name = name, times = {}, fares = {} }
				local t = DR.RideAt(at, mark)
				e.times[#e.times + 1] = t
				-- (2.9.13) a ride on the house, and gold from somebody who was not on the list (a fare of 0), is no ride with a
				-- fare; a line from before 2.0 says none and counts
				if not (mark == "h" or mark == "0" or list == rides and (how == "g" or tonumber(price) == 0)) then e.fares[#e.fares + 1] = t end
				-- (playtest) tips come from the logged payments: gold paid minus the price (own payments only: a
				-- crew line has no price), nothing new is saved
				price, copper = tonumber(price), tonumber(copper)
				local preReset = false
				if list == rides and reset then
					if rn ~= nil then preReset = lineIdx <= rn elseif rat ~= nil then preReset = at <= rat end
				end
				if preReset then price, copper = nil, 0 end
				local tip = nil
				if list == rides and copper and (mark == "h" or how == "g") then -- (3.0.0) a ride on the house: all gold on it is a tip
					e.tipTotal = (e.tipTotal or 0) + copper
					price = nil
				end
				if list == rides and price and price > 0 and copper then
					-- payments this close together are one ride (a tip may come in a second trade, a fare in two): its tip is
					-- what all of them paid over the price
					if DR.RideBegins(t, e.payAt) then e.payGot, e.payTip = 0, 0 end
					e.payAt, e.payGot = t, e.payGot + copper
					local over = math.max(0, e.payGot - price)
					e.tipTotal = (e.tipTotal or 0) + (over - e.payTip)
					e.payTip, tip = over, over
				end
				if not e.last or at >= e.last then
					e.lastTip, e.lastPrice = tip, tip and price or nil
					e.last = at
					e.place = (dest and dest ~= "") and dest or e.place
					e.name = name
				end
			end
		end
	end
	if e then table.sort(e.times) table.sort(e.fares) end
	known[k] = e or false
	return e
end

-- When the player of this key paid me or my crew: { sorted, DR.RideAt }, or nil (Drive.Log counts the rides from it).
function DR.RideTimes(k)
	local e = logEntry(k)
	return e and e.times or nil
end

local function rideCount(times)
	local n, last = 0, nil
	for _, at in ipairs(times or {}) do
		if DR.RideBegins(at, last) then n = n + 1 end
		last = at
	end
	return n
end

-- How many rides with a fare they had after that moment (nil: ever).
function DR.FaresSince(name, at)
	local k = keyOf(name)
	local e = k and logEntry(k)
	if not e then return 0 end
	if not at then return rideCount(e.fares) end
	local after = {}
	for i = #e.fares, 1, -1 do
		if e.fares[i] <= at then break end
		table.insert(after, 1, e.fares[i])
	end
	return rideCount(after)
end

-- { rides, fares (of those, the ones with a fare), last (epoch or nil), place (or nil), lastTip / lastPrice (copper, nil when the last ride's price was not logged),
-- tipTotal (copper, nil when no ride had a price) } for a customer.
function DR.CustomerFacts(name)
	local k = keyOf(name)
	local e = k and logEntry(k)
	if not e then return { rides = 0, fares = 0 } end
	return { rides = rideCount(e.times), fares = rideCount(e.fares), last = e.last, place = e.place, lastTip = e.lastTip, lastPrice = e.lastPrice, tipTotal = e.tipTotal }
end

-- When this rider's last ride was (DR.CustomerFacts' own .last), or nil: for a caller that asks it of many riders, no table is made.
function DR.LastRideOf(name)
	local k = keyOf(name)
	local e = k and logEntry(k)
	return e and e.last or nil
end

-- Everyone in the book or the log: { { key, name, rides, last, place, note, gift } }, the latest ride
-- first. filter: part of a name (any case).
function DR.Customers(filter)
	filter = S(filter) and S(filter):lower() or nil
	local out, seen = {}, {}
	local b = book(false)
	local function add(k, name)
		if seen[k] then return end
		if filter and not (tostring(name):lower():find(filter, 1, true) or k:find(filter, 1, true)) then return end
		seen[k] = true
		local f = DR.CustomerFacts(name)
		local rec = b and b.list[k]
		rec = type(rec) == "table" and rec or {}
		-- (payment by mail, Drive.Mail, which loads later) "Mail seen: 5g from Dan, 21 Nov.": listed for that alone too
		local mail = DR.MailNote and DR.MailNote(name) or nil
		if not (f.rides > 0 or rec.note or rec.gift or mail) then return end
		out[#out + 1] = { key = k, name = S(rec.name) or name, rides = f.rides, last = f.last, place = f.place,
			note = rec.note, gift = rec.gift, noteAt = rec.noteAt, mail = mail }
	end
	for k in pairs(DR.RiderKeys and DR.RiderKeys() or EMPTY_LIST) do
		local e = logEntry(k)
		if e then add(k, e.name) end
	end
	local owedList = DR.MailList and DR.MailList() or nil
	for k, m in pairs(type(owedList) == "table" and owedList or {}) do
		if type(m) == "table" and S(m.name) then add(k, m.name) end
	end
	if b then
		for k, rec in pairs(b.list) do
			if type(rec) == "table" then add(k, rec.name or k) end
		end
	end
	table.sort(out, function(x, y)
		local a1, b1 = x.last or 0, y.last or 0
		if a1 ~= b1 then return a1 > b1 end
		local n1, n2 = tostring(x.name):lower(), tostring(y.name):lower()
		if n1 ~= n2 then return n1 < n2 end
		return x.key < y.key
	end)
	return out
end

---------------------------------------------------------------------------
-- Regulars (step 1): a rider who has already had enough rides from THIS driver gets a lower price. The driver's own rule,
-- off unless set, read from the driver's own earnings log (DR.CustomerFacts); no new line is sent to the rider (the lower price just appears in the normal price message) and nothing about the rider is saved.
-- ch.regulars = { after = rides needed, off = percent off the driver's price }; ch.regularsAt: when it was changed, for the
-- player's own windows (BKG, above).
---------------------------------------------------------------------------

DR.REGULAR_MAX_OFF = 50

-- { after, off } while the rule is on, else nil.
function DR.Regulars()
	local ch = DR.char and DR.char()
	local r = type(ch) == "table" and ch.regulars or nil
	if type(r) ~= "table" then return nil end
	local after, off = tonumber(r.after), tonumber(r.off)
	if not after or not off or after ~= after or off ~= off or after < 1 or off < 1 then return nil end
	return { after = math.floor(after), off = math.min(DR.REGULAR_MAX_OFF, math.floor(off)) }
end

-- Sets the rule; nil, or either number under 1, switches it off.
function DR.SetRegulars(after, off)
	local ch = DR.char and DR.char()
	if type(ch) ~= "table" then return nil end
	after, off = tonumber(after), tonumber(off)
	ruleTouched(ch)
	if not after or not off or after ~= after or off ~= off or after < 1 or off < 1 then
		ch.regulars = nil
	else
		ch.regulars = { after = math.min(99, math.floor(after)), off = math.min(DR.REGULAR_MAX_OFF, math.floor(off)) }
	end
	if DR.Changed then DR.Changed() end
	return DR.Regulars()
end

-- Sets one number ("after" rides needed 1 to 99, "off" percent 1 to 50); empty or under 1 clears it. The settings row uses
-- this so a half-typed rule is kept but stays off. Returns the rule while it is on, else nil.
function DR.SetRegularsPart(which, v)
	local ch = DR.char and DR.char()
	if type(ch) ~= "table" or (which ~= "after" and which ~= "off") then return nil end
	local r = type(ch.regulars) == "table" and ch.regulars or {}
	v = tonumber(v)
	v = v and v >= 1 and math.min(which == "after" and 99 or DR.REGULAR_MAX_OFF, math.floor(v)) or nil
	if r[which] ~= v then ruleTouched(ch) end -- (clicking through a box changes nothing for the other windows)
	r[which] = v
	ch.regulars = (r.after or r.off) and r or nil
	if DR.Changed then DR.Changed() end
	return DR.Regulars()
end

-- The price (copper) a regular pays for a ride to place, or nil: the rule is off, they are not yet a regular, or the lower
-- price would not be under the driver's own. (3.0.2) Never under the lowest fare a driver can set (1g).
function DR.RegularPrice(name, place)
	local r = DR.Regulars()
	if not r or not name then return nil end
	if DR.CustomerFacts(name).fares < r.after then return nil end
	local mine = DR.PriceFor and DR.PriceFor(place) or tonumber(DR.char().price) or 0
	local price = math.max(W.MIN_PRICE or 10000, math.floor(mine * (100 - r.off) / 100))
	if price >= mine then return nil end
	return price
end

---------------------------------------------------------------------------
-- "Get Wuber" (Y1)
---------------------------------------------------------------------------

local function tbl(t, k) return type(t) == "table" and k and t[k] or nil end

-- Why Wuber knows this rider (a queue customer { name, key, source, msg, ... }, or a name) runs
-- Wuber: "app" (booked through it), "line" (the Wuber request line or a [Wuber] line), "crew" (me or
-- my crew), "driver", "heard" (an addon message or a network ping this session), "contact" (a saved
-- Wuber contact or driver), "book" (their record says so); nil when nothing says so.
function DR.HasWuber(c)
	if type(c) ~= "table" then c = { name = c } end
	if c.source == "wuber" or S(c.wuberRide) or S(c.wuberVer) or S(c.wuberBuyer) or S(c.rideId) then return "app" end
	local msg = S(c.msg)
	if msg and (call("WuberLine", msg) or msg:find("[Wuber]", 1, true)) then return "line" end
	local k = keyOf(c.name) or S(c.key)
	if not k then return nil end
	if k == W.myKey or call("IsCrewKey", k) or tbl(DR.peers, k) then return "crew" end
	if tbl(W.drivers, k) or tbl(W.hiddenDrivers, k) then return "driver" end
	local fb = W.fallback
	if appHeard[k] or tbl(fb and fb.riders, k) or tbl(fb and fb.booked, k) then return "heard" end
	local d = W.db
	if tbl(d and d.peers, k) or tbl(d and d.seenDrivers, k) then return "contact" end
	local b = book(false)
	if tbl(tbl(b and b.list, k), "wuber") then return "book" end
	return nil
end

-- "ok" (may be asked), "queued" (the next click sends it), "sent" (today already), "app" (Wuber
-- knows they run Wuber: DR.HasWuber), "crew", "off" (whispers are off), "raid", or "none".
-- peek = true: the same answer, read only (painting a row or a pane writes nothing; without
-- it an "app" answer stamps the rider's book record, by the same rule as everywhere: noteWuber. (3.0) No screen has to ask for that).
function DR.GetAppState(c, peek)
	if type(c) ~= "table" or not S(c.name) or S(c.helperOf) then return "none" end
	local why = DR.HasWuber(c)
	if why == "crew" then return "crew" end
	if why then
		if not peek then noteWuber(c) end
		return "app"
	end
	if call("ModeNow") == "raid" then return "raid" end
	if call("ChatMode") == "off" then return "off" end
	-- the template turned into nothing (W.Clean of the driver's own text): nothing to send
	local text = call("Template", "getapp")
	if W.Clean(type(text) == "string" and text or "", 255) == "" then return "off" end
	local rec = DR.BookEntry(c.name)
	if rec and rec.app and dayOf(rec.app) == dayOf(stamp()) then return "sent" end
	if c.getapp then return "queued" end
	return "ok"
end

-- The driver's pick in the row menu: owed from now on (on = false: not any more). Returns true
-- when it changed.
function DR.AskGetApp(c, on)
	if on == false then
		if type(c) ~= "table" or not c.getapp then return false end
		c.getapp = nil
	elseif DR.GetAppState(c) == "ok" then
		c.getapp = true
	else
		return false
	end
	call("Changed")
	return true
end

-- (Drive.Chat's DR.Pending) the "Get Wuber" whispers asked for, after the ride's own.
function DR.GetAppOwed(out)
	if type(DR.customers) ~= "table" or next(DR.customers) == nil then return out end
	local list = call("Sorted")
	for _, c in ipairs(type(list) == "table" and list or {}) do
		if type(c) == "table" and c.getapp and DR.GetAppState(c) == "queued" then out[#out + 1] = { c = c, kind = "getapp" } end
	end
	return out
end

-- (Drive.Chat's DR.MarkSent) it went out: stamped for today, shared with the crew.
function DR.GetAppSent(c)
	if type(c) ~= "table" then return end
	c.getapp = nil
	local b = book(true)
	local rec = b and ensure(b, c.name)
	if not rec then return end
	rec.app = stamp()
	touch(b, rec)
	pushAll(rec)
end

-- (tests) my open BKQ to a window, or nil
function Mod.asking(key) return ask[key] end

-- for other modules (REFACTOR-MAP section 2)
Mod.parts = parts
Mod.recordMessages = recordMessages
