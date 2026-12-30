-- Module: Net.RingTrust
-- Purpose: The anti-liar rules of the rings build (the design's section on abuse): strikes against a driver who passes on invented
--   drivers or false "she is gone" news, the checks that settle a "gone" report, the rider's second opinion of a home
--   lighthouse, the limits on told (second-hand) rows, and the switch-off of lists for the session when a faulty version
--   is in the field. First-hand and told marks are internal fields only; nothing here is shown, printed or saved.
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off) and does nothing at load but define
--   functions and its constants table.
-- API: Mod.provisional, Mod.checked, Mod.goneSaid, Mod.askedAt, Mod.malformed, Mod.listsOk, Mod.distrusted, Mod.audit, Mod.marked,
--   Mod.toldRow, Mod.toldGone, Mod.stats, Mod.reset, Mod.K; for the list module's clock: Mod.tick
-- Internals: K (the constants table), S (the state), entry, judge, distrust, credit, sendCheck, removeNow, close, resolve, count
-- Uses: Core.Base (looked up when called: Net.Base, Net.Discovery, Net.Rings, Net.RingBudget, Net.RingGuard, Net.RingList)
-- Later: Net.RingList calls provisional, checked, goneSaid and malformed (all optional on its side) and tick once a second;
--   Net.RingRider calls audit, toldRow, toldGone, marked, distrusted, malformed and listsOk
-- Events: none (the one-second clock of Net.RingList drives it; no timer of its own)
-- Standalone: no
-- Test: tests/net/rings_trust_test.lua
-- From: new in Wuber 2.6.4
--
-- Who gets the blame: a list reaches a client from the driver who made it, one hop, so the one who handed over a fake row
-- is the one who gets the strike. Rows go no further than that hop (Net.RingList and Net.RingRider hold that: a told row
-- is never passed to a driver, never in a K, never a ring member), so an honest driver is not blamed for a lie she was told.
-- A DISTRUSTED sender (this module's own session set, never the guard's ignore list): her rows ABOUT OTHERS are refused
-- (provisional is false and her provisional rows are dropped, her "g" rows start nothing, toldRow is false, marked is true so
-- she is not chosen as home or second opinion). Her own D, X, Q and ride messages are handled exactly as before: a driver
-- always vouches for herself, so an honest driver with bad luck never vanishes from this client's list. Net.RingGuard.ignore
-- is not called for strikes (the guard keeps its own flood and malformed limits).
--   1. Invented drivers (driver side). A pulled row is taken on provisionally (provisional); this client's own whisper
--      checks it (checked). A bounce, or no answer by the time the row dies, is one strike for the informant; an answer is
--      nothing (a reward could be farmed) but counts as a row checked. Distrusted when she has K.STRIKES strikes AND at
--      least K.STRIKE_SHARE of the rows checked of hers were dead.
--   2. "She is gone" (driver side). One voice (goneSaid) is a suspicion, never a removal: this client checks with its own
--      plain Q (a few seconds apart, at most K.VERIFY_QUEUE waiting). She answers: the report was false, one strike of its
--      own kind for each voice; K.FALSE_GONE of them AND at least K.STRIKE_SHARE of the reports checked false: distrusted.
--      The whisper bounces: she is gone, seen by this client itself, no strike (the report counts as true). A second,
--      different driver saying it before the check finished removes her at once. Her own first-hand D always wins: it
--      clears the suspicion and the row is back (a D makes a row as it always did). A suspicion is forgotten after
--      K.SUSPECT_KEEP seconds.
--   4. The rider's second opinion (rider side, called by Net.RingRider): audit(home, second, added, unknown, homeRows) says
--      "rehome" when the second driver knew K.HIDDEN_MIN open drivers the home did not give although her first list was short
--      (fewer than K.FIRST_FULL rows), or K.UNKNOWN_MIN of the home's rows are unknown to the second. The home is then marked
--      for the session (marked): not asked as home again; she is still listed and bookable, she may simply be new. toldRow
--      says whether a told row may be taken: not from a distrusted or flood-ignored sender, not more than K.TOLD_PER_MESSAGE
--      to a message, not more than K.TOLD_PER_SENDER live ones from one sender.
--   5. A faulty version in the field: malformed lists from K.BAD_SENDERS_MIN different senders inside K.BAD_WINDOW seconds
--      switch the lists off for the session (listsOk is false and Net.RingList.on answers false: today's questions go on).
--      One sender never can: she is the guard's business.
--   7. Strikes, marks and the switch-off last for the session only and are kept in memory only: a /reload (a new session
--      of the addon) clears them. That is the design's choice: nothing is saved, so a bad list can never lock a player out
--      for good.

local _, W = ...
local Mod = W.Module("Net.RingTrust", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	AUDIT_CHECKS = 4,      -- rows the second driver did not know that this client asks itself, at most
	STRIKES = 6,           -- dead rows (with DEAD_SHARE) that make an informant distrusted for the session (was 4 and half)
	DEAD_SHARE = 0.8,      -- ... and the share of the rows I checked of hers that were dead (the unambiguous case: nearly none lived)
	FALSE_GONE = 2,        -- false "she is gone" reports (with STRIKE_SHARE) that make a reporter distrusted
	VERIFY_QUEUE = 8,      -- checks of "gone" reports waiting at most
	VERIFY_GAP = 4,        -- seconds between two such checks
	VERIFY_WAIT = 20,      -- a check with no answer and no bounce after this long is left open (no strike, no removal)
	SUSPECT_KEEP = 150,    -- a suspicion is forgotten after this long
	SUSPECT_MAX = 40,      -- suspicions held at most
	VOICES = 2,            -- different drivers who say "gone" before a driver is removed without a check
	HIDDEN_MIN = 3,        -- open drivers the second knew and the home hid (from a short list): rehome
	UNKNOWN_MIN = 3,       -- rows of the home that the second does not know: rehome
	FIRST_FULL = 12,       -- rows of a full first list
	TOLD_PER_MESSAGE = 6,  -- told rows taken from one message
	TOLD_PER_SENDER = 40,  -- live told rows from one sender
	TOLD_LIFE = 150,       -- a told row lives this long unless the driver herself speaks
	TOLD_MAX = 400,        -- told rows held at most
	BAD_WINDOW = 600,      -- malformed lists are counted over this long
	BAD_SENDERS_MIN = 3,   -- different senders of malformed lists inside BAD_WINDOW that switch the lists off (one never does)
	STRIKE_SHARE = 0.5,    -- a sender is distrusted only if at least this share of what I checked of hers was dead (or false)
	SENDERS_MAX = 300,     -- senders, homes and bursts remembered at most
	SELF_DEAD = 2,         -- rows of a home that no second opinion could check, checked by my own whisper and dead (bounced): she is caught
}
Mod.K = K

local S

local function fresh()
	return {
		strikes = {}, nStrikes = 0,   -- key -> { invented = n, falseGone = n }
		out = {}, nOut = 0,           -- key -> true: distrusted for the session
		suspects = {}, nSuspects = 0, -- key -> { key, name, addr, voices = { from -> at }, nVoices, at, removed, sentAt, sending }
		queue = {}, lastSend = -1000, -- keys of suspects whose check has not gone yet
		homes = {}, nHomes = 0,       -- key -> true: a home that failed the second opinion
		told = {}, nTold = 0,         -- key -> { from, at }
		bad = {},                     -- from -> when: senders of malformed lists inside the window
		off = false,
		twoVoices = 0, confirmed = 0, checksSent = 0,
	}
end
S = fresh()

local function base() return W.Mod("Net.Base") end
local function now() return base().now() end
local function guard() return W.Mod("Net.RingGuard") end

local function rowOf(key)
	return W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key])
end

local function stage(class, key, suffix, addr, kind, argsFn, done)
	local rb = W.Mod("Net.RingBudget")
	if rb and type(rb.offer) == "function" then
		return rb.offer(class, key .. suffix, addr, kind, argsFn, done) ~= false
	end
	local args = argsFn()
	if args == nil then
		if done then done("cancelled") end
		return false
	end
	local sent = W.SendTo(addr, kind, unpack(args, 1, table.maxn(args))) ~= false
	if done then done(sent and "sent" or "refused") end
	return sent
end

local function goodKey(key)
	return type(key) == "string" and key ~= ""
end

---------------------------------------------------------------------------
-- Strikes
---------------------------------------------------------------------------

-- The sender with the fewest strikes (and not distrusted) makes room when the table is full.
local function makeRoom()
	local worst, worstN
	for key, s in pairs(S.strikes) do
		local n = s.invented + s.falseGone
		if not S.out[key] and (not worstN or n < worstN) then worst, worstN = key, n end
	end
	if worst then
		S.strikes[worst] = nil
		S.nStrikes = S.nStrikes - 1
	end
end

local function entry(key)
	local s = S.strikes[key]
	if not s then
		if S.nStrikes >= K.SENDERS_MAX then makeRoom() end
		s = { invented = 0, falseGone = 0, checked = 0, goneChecked = 0 }
		S.strikes[key] = s
		S.nStrikes = S.nStrikes + 1
	end
	return s
end

-- Distrusts the sender for the session: her rows ABOUT OTHERS are refused, her provisional rows dropped, her voices
-- forgotten. Her own D, X, Q and ride messages are handled exactly as before (a driver always vouches for herself):
-- the guard is never asked to ignore her.
local function distrust(key)
	if S.out[key] then return end
	S.out[key] = true
	S.nOut = S.nOut + 1
	local rl = W.Mod("Net.RingList")
	if rl and type(rl.dropFrom) == "function" then rl.dropFrom(key) end
	for _, s in pairs(S.suspects) do
		if s.voices[key] then
			s.voices[key] = nil
			s.nVoices = s.nVoices - 1
		end
	end
end

-- Enough strikes AND at least K.STRIKE_SHARE of what this client checked of hers was dead (or false, for "gone" reports).
local function judge(key, s)
	if s.invented >= K.STRIKES and s.invented >= K.DEAD_SHARE * s.checked then distrust(key)
	elseif s.falseGone >= K.FALSE_GONE and s.falseGone >= K.STRIKE_SHARE * s.goneChecked then distrust(key) end
end

---------------------------------------------------------------------------
-- Rule 1: invented drivers (called by Net.RingList)
---------------------------------------------------------------------------

-- A pulled row is about to be taken on provisionally: false refuses it (the informant is distrusted).
function Mod.provisional(fromKey, _row)
	if not goodKey(fromKey) then return false end
	return not S.out[fromKey]
end

-- This client's own whisper to a provisional row's driver has an outcome. Every outcome counts as a row checked; not alive is
-- also one strike for the informant who gave the row. An answer is never a reward and never a strike.
function Mod.checked(fromKey, _key, alive)
	if not goodKey(fromKey) or (alive ~= true and alive ~= false) then return end
	local s = entry(fromKey)
	s.checked = s.checked + 1
	if alive == false then s.invented = s.invented + 1 end
	judge(fromKey, s)
end

-- Whether this client distrusts the sender's word about others for the session.
function Mod.distrusted(key)
	return S.out[key] == true
end

---------------------------------------------------------------------------
-- Rule 2: "she is gone" (called by Net.RingList when a g row arrives about a driver held first-hand)
---------------------------------------------------------------------------

local function dequeue(key)
	for i = #S.queue, 1, -1 do
		if S.queue[i] == key then table.remove(S.queue, i) end
	end
end

local function close(s)
	if S.suspects[s.key] == s then
		S.suspects[s.key] = nil
		S.nSuspects = S.nSuspects - 1
	end
	dequeue(s.key)
end

-- Two voices: she is removed without waiting, as a bounce removes her (the addon's own removal of a driver).
local function removeNow(s)
	s.removed = true
	W.drivers[s.key] = nil
	if W.hiddenDrivers then W.hiddenDrivers[s.key] = nil end
	if W.Fire then W.Fire("DRIVERS") end
	S.twoVoices = S.twoVoices + 1
end

-- voiceOnly (2.6.5, a table read in turn): the report starts my own check and counts as a voice, never removes her by itself.
function Mod.goneSaid(fromKey, key, voiceOnly)
	if not (goodKey(fromKey) and goodKey(key)) or fromKey == key or S.out[fromKey] then return end -- (a distrusted driver's report starts nothing)
	local row = rowOf(key)
	if not row then return end -- nothing held first-hand: nothing to doubt
	local t = now()
	local s = S.suspects[key]
	if s and t - s.at > K.SUSPECT_KEEP then
		close(s)
		s = nil
	end
	if not s then
		if S.nSuspects >= K.SUSPECT_MAX then return end
		s = { key = key, name = row.name, addr = row.addr or row.name, voices = {}, nVoices = 0, at = t }
		S.suspects[key] = s
		S.nSuspects = S.nSuspects + 1
		if #S.queue < K.VERIFY_QUEUE then S.queue[#S.queue + 1] = key end
	end
	if not s.voices[fromKey] then
		s.voices[fromKey] = t
		s.nVoices = s.nVoices + 1
	end
	if s.nVoices >= K.VOICES and not s.removed and not voiceOnly then removeNow(s) end
end

-- This client's own plain Q to the suspect (booked like any whispered Q, so nothing asks her again inside today's gap).
-- False when it cannot go now.
local function sendCheck(s, t)
	local b = base()
	local fb, NETK = b.fb, b.NETK
	if W.RideActive and W.RideActive() then return false end
	local q = fb.qAt[s.key]
	if q and t - q < NETK.Q_GAP then return false end
	local D = W.Mod("Net.Discovery")
	if D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) <= 0 then return false end
	local prevAt, prevAddr = fb.qAt[s.key], fb.qAddr[s.key]
	local undone = false
	local function undo() -- nothing went out: the booking (which keeps every other question to her away for Q_GAP) is given back
		if undone then return end
		undone = true
		if fb.qAt[s.key] == t then fb.qAt[s.key], fb.qAddr[s.key] = prevAt, prevAddr end
		for i = #fb.qSent, 1, -1 do
			if fb.qSent[i] == t then table.remove(fb.qSent, i) break end
		end
	end
	fb.qAt[s.key], fb.qAddr[s.key] = t, s.addr
	fb.qSent[#fb.qSent + 1] = t
	s.sending = true
	S.checksSent = S.checksSent + 1 -- (checks handed to the outbox, one per VERIFY_GAP; a lost one is handed over again)
	-- sentAt only from the outbox's word that the whisper left; any other outcome sends the check back to the queue
	local staged = stage("check", s.key, ":v", s.addr, "Q", function()
		return W.Mod("Net.Rings").qArgs()
	end, function(outcome)
		s.sending = nil
		if outcome == "sent" then
			s.sentAt = now()
		else
			undo()
			local queued = false
			for _, k in ipairs(S.queue) do if k == s.key then queued = true end end
			if not queued and S.suspects[s.key] == s and #S.queue < K.VERIFY_QUEUE then S.queue[#S.queue + 1] = s.key end
		end
	end)
	if not staged then undo() s.sending = nil return false end -- (not staged at all: done is never called)
	return true
end

-- When my last question to this driver left (3.0.0). The booking (fb.qAt) is made when the question is handed to the outbox, where it
-- may wait: nil while my check of a report still does, and never earlier than the moment the check went.
function Mod.askedAt(key)
	local s, q = S.suspects[key], base().fb.qAt[key]
	if s and s.sending then return nil end
	return s and s.sentAt and math.max(s.sentAt, q or 0) or q
end

-- The check of a suspicion has an outcome: every voice's report was true (she is gone) or false (she answered).
local function credit(s, wasTrue)
	for from in pairs(s.voices) do
		local e = entry(from)
		e.goneChecked = e.goneChecked + 1
		if not wasTrue then e.falseGone = e.falseGone + 1 end
		judge(from, e)
	end
end

local markHome -- (the second opinion's part, below)

-- One look at a suspicion: settled by her own word, by the check, or by time.
local function resolve(s, t)
	local row = rowOf(s.key)
	if t - s.at > K.SUSPECT_KEEP then return close(s) end
	if s.nVoices == 0 and not s.audit then return close(s) end -- (3.0.0: whoever said it is distrusted by now: nobody's report, no question for it)
	if s.audit then
		-- a row the second driver did not know, asked by my own whisper: her word after it (alive) or a bounce (dead)
		if row and not row.told and row.heard and row.heard > (s.sentAt or s.at) then
			close(s)
			return Mod.checked(s.audit, s.key, true)
		end
		local off = s.sentAt and base().fb.offlineUntil[s.key]
		if off and t < off then
			close(s)
			if s.self then
				-- a row of a home no second opinion could check: a dead one is her word against the game's
				S.selfDead = S.selfDead or {}
				S.selfDead[s.audit] = (S.selfDead[s.audit] or 0) + 1
				if S.selfDead[s.audit] >= K.SELF_DEAD then markHome(s.audit) end
			end
			return Mod.checked(s.audit, s.key, false)
		end
		if not row then close(s) end
		return
	end
	if row and not row.told and row.heard and row.heard > (s.sentAt or s.at) then
		-- her own word (a told row's is another driver's), after the check went (alive: the report was false) or after the report (it clears the suspicion)
		if s.sentAt then credit(s, false) end
		return close(s)
	end
	if not row and not s.removed then
		-- gone by her own X, or by a bounce of somebody's whisper (ours, or a ride's): seen first-hand here
		S.confirmed = S.confirmed + 1
		credit(s, true)
		return close(s)
	end
	if s.removed and s.sentAt then
		local off = base().fb.offlineUntil[s.key]
		if off and t < off then
			-- the check bounced: she was gone, the two voices were right
			S.confirmed = S.confirmed + 1
			credit(s, true)
			return close(s)
		end
	end
end

-- The one-second clock (Net.RingList.tick calls it, only with the lists on): settles suspicions, sends the next check.
function Mod.tick()
	if not W.RINGS_ON then return end
	if S.nSuspects == 0 then return end
	local ok = pcall(function()
		local t = now()
		for _, s in pairs(S.suspects) do resolve(s, t) end
		-- a suspicion that found the queue full, or whose check never left, goes in again when there is room
		for key, s in pairs(S.suspects) do
			if not s.sentAt and not s.sending and #S.queue < K.VERIFY_QUEUE then
				local queued = false
				for _, k in ipairs(S.queue) do if k == key then queued = true end end
				if not queued then S.queue[#S.queue + 1] = key end
			end
		end
		if #S.queue > 0 and t - S.lastSend >= K.VERIFY_GAP then
			for i, key in ipairs(S.queue) do
				local s = S.suspects[key]
				if not s or s.sending then
					table.remove(S.queue, i)
					break
				end
				if sendCheck(s, t) then
					table.remove(S.queue, i)
					S.lastSend = t
					break
				end
			end
		end
	end)
	if not ok then S.suspects, S.nSuspects, S.queue = {}, 0, {} end
end

---------------------------------------------------------------------------
-- Rule 5: a faulty version in the field
---------------------------------------------------------------------------

-- A list that decoded but made no sense came from fromKey. Malformed lists from K.BAD_SENDERS_MIN different senders inside
-- K.BAD_WINDOW seconds (each sender counted once) switch the lists off for the session. One sender can never do it: she is
-- the guard's business (it ignores her after three).
function Mod.malformed(fromKey)
	if S.off then return end
	local t = now()
	local who, n = S.bad, 0
	who[tostring(fromKey)] = t
	for from, at in pairs(who) do
		if t - at >= K.BAD_WINDOW then who[from] = nil else n = n + 1 end
	end
	if n > K.SENDERS_MAX then S.bad = {} end
	if n >= K.BAD_SENDERS_MIN then
		S.off = true
		S.bad = {}
	end
end

-- Whether this client still uses lists (false for the rest of the session once a faulty version is seen).
function Mod.listsOk()
	return not S.off
end

---------------------------------------------------------------------------
-- Rule 4: the rider's second opinion and told rows (called by Net.RingRider)
---------------------------------------------------------------------------

-- A count from a number or a list; anything else is nothing.
local function count(x)
	if type(x) == "table" then return #x end
	if type(x) == "number" and x == x and x > 0 then return math.min(math.floor(x), 1000000) end
	return 0
end

markHome = function(key)
	if S.homes[key] then return end
	if S.nHomes >= K.SENDERS_MAX then S.homes, S.nHomes = {}, 0 end
	S.homes[key] = true
	S.nHomes = S.nHomes + 1
end

-- "Not known to the second driver" is no proof that a row is dead (her ring may simply be another one), so it is not a
-- strike. Up to K.AUDIT_CHECKS of the rows the second did not know (flagged: key -> true, rows only the home vouches for) get
-- a plain question of this client's own, as a suspicion does; the outcome counts as a row checked, and a dead one as a strike,
-- for the home: the same share rule judges her (4 dead rows and half of those checked).
local function verifyRows(homeKey, flagged, self)
	if type(flagged) ~= "table" then return end
	local n = 0
	for key in pairs(flagged) do
		if n >= K.AUDIT_CHECKS then break end
		local row = rowOf(key)
		if row and not S.suspects[key] and S.nSuspects < K.SUSPECT_MAX then
			S.suspects[key] = { key = key, name = row.name, addr = row.addr or row.name, voices = {}, nVoices = 0, at = now(), audit = homeKey, self = self or nil }
			S.nSuspects = S.nSuspects + 1
			if #S.queue < K.VERIFY_QUEUE then S.queue[#S.queue + 1] = key end
			n = n + 1
		end
	end
end

-- The second opinion of a rider about her home lighthouse. added: the open drivers the second knew and the home did not
-- give (a number or a list), unknown: the home's rows the second does not know (a number or a list), homeRows: the rows
-- of the home's first list (a number or a list; when left out the caller says the list was short). "rehome" or nil.
function Mod.audit(homeKey, secondKey, added, unknown, homeRows, flagged)
	if not goodKey(homeKey) or not goodKey(secondKey) or homeKey == secondKey then return nil end
	local full = homeRows ~= nil and count(homeRows) >= K.FIRST_FULL
	local u = count(unknown)
	if u > 0 and not S.out[homeKey] then verifyRows(homeKey, flagged) end
	if (count(added) >= K.HIDDEN_MIN and not full) or count(unknown) >= K.UNKNOWN_MIN then
		markHome(homeKey)
		return "rehome"
	end
	return nil
end

-- A home with no second opinion to be had: up to K.AUDIT_CHECKS of the rows she gave as heard first-hand (flagged: key ->
-- true) get this client's own plain question; K.SELF_DEAD of them bounced marks her (Mod.marked), as a failed second opinion does.
function Mod.selfAudit(homeKey, flagged)
	if not goodKey(homeKey) or S.out[homeKey] or S.homes[homeKey] then return end
	verifyRows(homeKey, flagged, true)
end

-- Whether a home was marked this session (not asked as home again; still shown and bookable).
function Mod.marked(key)
	return S.homes[key] == true or S.out[key] == true
end

local function liveTold(from, t)
	local n = 0
	for _, e in pairs(S.told) do
		if e.from == from and t - e.at < K.TOLD_LIFE then n = n + 1 end
	end
	return n
end

local function pruneTold(t)
	for key, e in pairs(S.told) do
		if t - e.at >= K.TOLD_LIFE then
			S.told[key] = nil
			S.nTold = S.nTold - 1
		end
	end
end

-- May this told row (second-hand, from fromKey) be taken? index is the row's place in its message (1 to 6); without it
-- the rows of one sender in one instant count as one message.
function Mod.toldRow(fromKey, row, index)
	if not goodKey(fromKey) or type(row) ~= "table" then return false end
	if S.out[fromKey] then return false end
	-- (the guard's cut-offs for the channel and for the guild, party and raid roads say nothing about her whispered lists: only the
	-- ignore list and a cut-off of whispers, lists or everything do)
	local g = guard()
	if g and type(g.cutOff) == "function" then
		local cut = g.cutOff(fromKey)
		if cut.ignore or cut.whisper or cut.list or cut.all then return false end
	end
	local key = row.key or (row.name and W.Key(row.name))
	if not goodKey(key) then return false end
	local t = now()
	if index ~= nil then
		if type(index) ~= "number" or index < 1 or index > K.TOLD_PER_MESSAGE then return false end
	end -- (without a position the codec's own limit holds: Net.RingList.parseM drops a message of more than six rows, parseZ (the packed list, 2.6.5) one of more than twelve)
	local e = S.told[key]
	if e and t - e.at < K.TOLD_LIFE then return true end -- already told and alive: not a new row (and no longer life for it)
	if S.nTold >= K.TOLD_MAX then pruneTold(t) end
	if S.nTold >= K.TOLD_MAX then return false end
	if liveTold(fromKey, t) >= K.TOLD_PER_SENDER then return false end
	if not S.told[key] then S.nTold = S.nTold + 1 end
	S.told[key] = { from = fromKey, at = t }
	return true
end

-- A told row is no longer told (the driver spoke, or the row was dropped): it stops counting for its sender.
function Mod.toldGone(key)
	if S.told[key] then
		S.told[key] = nil
		S.nTold = S.nTold - 1
	end
end

---------------------------------------------------------------------------
-- Rule 8: the numbers
---------------------------------------------------------------------------

-- Plain numbers: strikes by sender (the count only; invented and falseGone apart), distrusted now, suspicions
-- open, removals by two voices, reports confirmed by a bounce, checks sent and waiting, homes marked, told rows alive, and
-- whether the lists are switched off.
function Mod.stats()
	local strikes, invented, falseGone = {}, {}, {}
	for key, s in pairs(S.strikes) do
		strikes[key] = s.invented + s.falseGone
		if s.invented > 0 then invented[key] = s.invented end
		if s.falseGone > 0 then falseGone[key] = s.falseGone end
		if s.invented + s.falseGone == 0 then strikes[key] = nil end
	end
	local keys = {}
	for key in pairs(S.out) do keys[key] = true end
	local t = now()
	local told = 0
	for _, e in pairs(S.told) do
		if t - e.at < K.TOLD_LIFE then told = told + 1 end
	end
	return { strikes = strikes, invented = invented, falseGone = falseGone, distrusted = S.nOut, distrustedKeys = keys, suspicions = S.nSuspects,
		twoVoices = S.twoVoices, confirmed = S.confirmed, checksSent = S.checksSent, queued = #S.queue,
		homesMarked = S.nHomes, told = told, listsOff = S.off }
end

-- For tests: forget everything (a /reload does the same: nothing here is saved).
function Mod.reset()
	S = fresh()
end
