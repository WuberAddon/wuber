-- Module: Net.RingBudget
-- Purpose: The outbox budget and fair turns of the rings build: at most 120 discovery whispers leave in any rolling
--   minute (ride messages and channel, guild and group messages are outside it and never held up), the first minute
--   after a driver opens may use the outbox's own pace, and staged whispers take fair turns (answers and checks, then
--   changes, then "closed" news) so no target is starved or favoured.
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off) and does nothing at load but define
--   functions and its constants table. The outbox reaches it through three one-line hooks in Net.Transport.
-- API: Mod.offer(class, key, addr, kind, argsFn[, done]), Mod.opened(), Mod.room(t), Mod.stats(); for the outbox hooks:
--   Mod.arrange(queue), Mod.sent(item, queue), Mod.wait(wait, queue), Mod.order(item)
-- Internals: K (the constants table), S (the state: the rolling minute, the staged items, the turns), budgeted, room,
--   untilRoom, waiting, pick, pump, arm
-- Uses: Core.Base
-- Later: Net.Transport (W.SendTo for the hand-over, W.FlushQueue, the whisper check's held count Mod.ask.heldN)
-- Events: none (one timer, armed only while something is staged)
-- Standalone: no
-- Test: tests/net/rings_outbox_test.lua
-- From: new in Wuber 2.6.4

local _, W = ...
local Mod = W.Module("Net.RingBudget", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	PER_MIN = 120,     -- budgeted whispers that may leave in any rolling WINDOW seconds (2/s)
	WINDOW = 60,       -- the rolling minute
	EDGE = 0.05,       -- a send counts a little longer than WINDOW, so a window closed at either end never holds 31
	OPEN_FREE = 60,    -- seconds after a driver opens that the limit is lifted to the outbox's own pace
	OPEN_GAP = 300,    -- seconds before the next such first minute may be given
	CLOSE_WAIT = 45,   -- a "close" may wait this long behind other work, then it goes before the changes
	AHEAD = 4,         -- budgeted items already waiting in the outbox at most when the next staged one is handed over
	STAGED_MAX = 120,  -- staged items at most
	TICK = 1,          -- seconds between looks while something is staged and only whispers held for the game's answer may block it
	SERVED_MAX = 300,  -- remembered turns at most (older ones are forgotten first)
	SERVED_KEEP = 600, -- seconds a turn is remembered
	RESERVE = 1,       -- slots of the rolling minute kept for answers to plain questions while ring or list work could use them (used
	                   -- at most this many times a minute): a burst of list work leaves PER_MIN - RESERVE, so a plain asker who comes
	                   -- after the burst still has a slot instead of waiting for the window to open again
	LONG_RUN = 10,     -- and ring work with lists for riders at most this many in a row: then one plain answer goes, so a client of
	                   -- an older version gets her D within about 11 sends (22 s at 30 a minute; 8 made a rider's lost rows too slow)
	RING_RUN = 3,      -- ring work goes first at most this many sends in a row; then one answer to a plain question goes (so they keep
	                   -- at least a quarter of a full budget)
	HELD_WAIT = 2,     -- a hand-over held for the whisper check is waited for this long (the check gives its answer within 1 s)
	LOW_MAX = 12,      -- whispers the outbox keeps waiting at most (its own NETK.MAX_LOW): past it an answer to a plain question
	                   -- is given up so that ring work (a list, a check, a change for the ring or a subscribed rider) still fits
}
Mod.K = K

-- The state. sentAt: when the last budgeted whispers left, oldest first. staged / byId: the staged items (one per key and
-- group). served: per group and key the turn number and time of the last hand-over. queue: the outbox's own list, seen
-- through the hooks (never copied). armed / gen: the one wake-up timer.
local S = {
	sentAt = {}, staged = {}, byId = {}, n = 0, seq = 0, turn = 0, served = { a = {}, p = {} }, servedN = 0,
	dropped = 0, handed = 0, cancelled = 0, failed = 0, freeUntil = 0, lastOpen = nil,
	queue = nil, armed = nil, gen = 0, pumping = false,
	held = {},  -- key -> until: ring work handed over and held for the whisper check, not yet in the outbox
}
local GROUP = { answer = "a", check = "a", push = "p", close = "p" }

local function now() return W.Now() end

-- A budgeted whisper: an addon whisper that is not a ride message.
local function budgeted(item)
	return type(item) == "table" and item.chan == "WHISPER" and item.prio ~= 1
end

-- Ring work in the outbox: an item this budget handed over (a list, a check, a change, a close), or a beacon (D or X) for a
-- ring member or a rider who asked me for a list. Everything else budgeted is an answer to a plain question (or the
-- client's own round), which waits behind ring work and is the first thing given up when the outbox is full.
local function ringWork(item)
	if item.ringWork then return true end
	local hd = S.handing
	if hd and item.kind == hd.kind then
		local okK, key = pcall(W.Key, item.target)
		if okK and key == hd.key then
			item.ringWork = true
			return true
		end
	end
	if next(S.held) then
		local okK, key = pcall(W.Key, item.target)
		if okK and S.held[key] then
			S.held[key] = nil
			item.ringWork = true
			return true
		end
	end
	if item.kind ~= "D" and item.kind ~= "X" then return false end
	local ok, key = pcall(W.Key, item.target)
	if not ok or type(key) ~= "string" then return false end
	local rings, list = W.Mod("Net.Rings"), W.Mod("Net.RingList")
	if rings and type(rings.isMember) == "function" and rings.isMember(key) then return true end
	return list and type(list.subscribed) == "function" and list.subscribed(key) == true or false
end

-- A list for a rider: an M, or a whisper to a rider subscribed to my list. Never held back by the plain answers' turn.
local function listWork(item)
	if item.kind == "M" or item.kind == "Z" or item.kind == "I" then return true end -- (Z: the packed list of 2.6.5; I: its code list)
	local ok, key = pcall(W.Key, item.target)
	local list = W.Mod("Net.RingList")
	return ok and type(key) == "string" and list and type(list.subscribed) == "function" and list.subscribed(key) == true or false
end

-- An item that may jump held whispers: not budgeted, and never a shared flight price (priority 4: it goes only when the
-- whole burst is back, which the outbox's loop checked for the old head, not for this one).
local function movable(item)
	return type(item) == "table" and not budgeted(item) and item.prio ~= 4
end

local function prune(t)
	local list = S.sentAt
	local drop = 0
	while drop < #list and t - list[drop + 1] >= K.WINDOW + K.EDGE do drop = drop + 1 end
	if drop > 0 then
		for i = 1, #list - drop do list[i] = list[i + drop] end
		for i = #list, #list - drop + 1, -1 do list[i] = nil end
	end
	return #list
end

-- How many budgeted whispers may still go in this rolling minute (the first minute after opening: no limit but the
-- outbox's own pace).
function Mod.room(t)
	t = t or now()
	if t < S.freeUntil then return math.huge end
	return math.max(0, K.PER_MIN - prune(t))
end
local room = Mod.room

-- Seconds until one more whisper may go (0 when one may now).
local function untilRoom(t)
	if room(t) > 0 then return 0 end
	local c = #S.sentAt
	local oldest = S.sentAt[c - K.PER_MIN + 1]
	return math.max(0, oldest + K.WINDOW + K.EDGE - t)
end

-- Reserved slots still usable this rolling minute (each use is a plain answer that took one).
local function reserveLeft(t)
	local uses, n = S.reserveUses or {}, 0
	for i = #uses, 1, -1 do
		if t - uses[i] >= K.WINDOW + K.EDGE then table.remove(uses, i) else n = n + 1 end
	end
	S.reserveUses = uses
	return math.max(0, K.RESERVE - n)
end

-- Messages held for the whisper check (they reach the outbox within a second, or are never sent).
local function heldForCheck()
	local TM = W.Mod("Net.Transport")
	local ask = TM and TM.ask
	if type(ask) == "table" and type(ask.heldN) == "number" then return ask.heldN end
	return 0
end

-- Budgeted items waiting in the outbox (or held for the whisper check). ringOnly: only ring work counts (answers to plain
-- questions wait behind it and never hold it back).
local function waiting(ringOnly)
	local n = 0
	local queue = S.queue
	if queue then
		for i = 1, #queue do
			if budgeted(queue[i]) and (not ringOnly or ringWork(queue[i])) then n = n + 1 end
		end
	end
	if ringOnly then return n end -- (whispers held for the whisper check are not ring work: they never hold it back)
	return n + heldForCheck()
end

-- The budget is the limit: more budgeted whispers wait than the rolling minute still lets go. Only then does ring work go
-- before answers to plain questions (with room to spare everything keeps the outbox's own order).
local function tight(t)
	local r = room(t)
	return r ~= math.huge and r <= waiting()
end

-- HOOK (Net.Transport enqueue): where a new whisper stands among those waiting. A K handed over by this budget is an answer
-- (names for a rider who asked about another place than my ring's): it keeps its priority. Any other K is names for a peer
-- to try, which the outbox lets wait behind the answers and questions.
-- Net.Transport, the hold-back of a name that bounced: true while a ring whisper to this player is being handed over (the
-- ring modules decide for themselves who is asked again: a second question to a bounced name is how an invented one is told).
function Mod.handingTo(key)
	local hd = S.handing
	return hd ~= nil and hd.key == key
end

function Mod.order(item)
	if item.kind ~= "K" then return item.ord end
	local hd = S.handing
	local okK, key = pcall(W.Key, item.target)
	if okK and key and ((hd and hd.kind == "K" and hd.key == key) or S.held[key]) then return item.prio end -- (S.held: handed over, held for the whisper check)
	return item.ord
end

-- The outbox keeps at most LOW_MAX whispers of its low kind waiting and drops a new one past that. Before ring work is handed
-- over, the newest waiting plain question is given up instead (counted as dropped, as the outbox counts its own); a ride message
-- is never touched (it is not budgeted), and neither is a D or an X: Net.Beacons marked her asker as told when it queued it and
-- would not answer her again, so the one thing she asked for would be lost without a word.
local function makeRoom()
	local queue = S.queue
	if not queue then return end
	local low, victim = 0, nil
	for i = 1, #queue do
		local it = queue[i]
		if it.chan == "WHISPER" and it.prio == 2 then
			low = low + 1
			if i > 1 and budgeted(it) and not ringWork(it) and it.kind ~= "D" and it.kind ~= "X" then victim = i end -- (the newest: the older ones keep their turn)
		end
	end
	if low >= K.LOW_MAX and victim then
		local gone = table.remove(queue, victim)
		local TM = W.Mod("Net.Transport")
		if TM and type(TM.dropped) == "function" then TM.dropped(gone and gone.kind) -- (counted by kind too)
		elseif W.net then W.net.dropped = (W.net.dropped or 0) + 1 end
		S.gaveUp = (S.gaveUp or 0) + 1
	end
end

-- The one wake-up timer: only while something is staged; a newer, earlier one replaces a later one.
local pump
local function arm(delay)
	if S.n == 0 then return end
	local at = now() + delay
	if S.armed and S.armed <= at + 0.01 then return end
	S.armed = at
	S.gen = S.gen + 1
	local mine = S.gen
	W.After(delay, function()
		if mine ~= S.gen then return end
		S.armed = nil
		pump()
	end)
end

local function remove(it)
	S.byId[it.id] = nil
	for i = 1, #S.staged do
		if S.staged[i] == it then table.remove(S.staged, i) break end
	end
	S.n = S.n - 1
end

-- The next item to serve: answers and checks, then changes (a "close" that has waited out CLOSE_WAIT counts as a change),
-- then the other closes. Within one kind of service the target served longest ago goes first (never served: by arrival).
local BIG = 1e9
local function rank(it, t)
	if it.group == "a" then return 1 end
	if it.class == "close" and t - it.closeAt < K.CLOSE_WAIT then return 4 end
	return 3
end

local function pick(t)
	local best, bestRank, bestVal
	for i = 1, #S.staged do
		local it = S.staged[i]
		local r = rank(it, t)
		local turn = S.served[it.group][it.key]
		local v = turn and (BIG + turn.n) or it.seq
		if not best or r < bestRank or (r == bestRank and v < bestVal) then best, bestRank, bestVal = it, r, v end
	end
	return best
end

local function forget(t)
	if S.servedN <= K.SERVED_MAX then return end
	local n = 0
	for _, g in ipairs({ "a", "p" }) do
		for key, turn in pairs(S.served[g]) do
			if t - turn.at > K.SERVED_KEEP then S.served[g][key] = nil else n = n + 1 end
		end
	end
	S.servedN = n
end

-- What became of an offer, told to the part that made it (its done function, if it gave one): "sent" (taken by the outbox),
-- "refused" (the outbox would not take it), "cancelled" (argsFn gave nil), "replaced" (a newer offer for the same target
-- and group took its place) or "dropped" (evicted for lack of room). Exactly one of them, once.
local function finish(it, outcome)
	local done = it.done
	it.done = nil
	if done then pcall(done, outcome) end
end

local function handOver(it, t)
	local ok, args = pcall(it.argsFn)
	if not ok or type(args) ~= "table" then
		S.cancelled = S.cancelled + 1
		finish(it, "cancelled")
		return
	end
	local turns = S.served[it.group]
	if not turns[it.key] then S.servedN = S.servedN + 1 end
	S.turn = S.turn + 1
	turns[it.key] = { n = S.turn, at = t }
	makeRoom()
	local queue, before = S.queue, {}
	if queue then
		for i = 1, #queue do before[queue[i]] = true end
	end
	local okH, hkey = pcall(W.Key, it.addr)
	local hd = okH and type(hkey) == "string" and { key = hkey, kind = it.kind } or nil -- (the outbox may send at once, inside W.SendTo)
	S.handing = hd
	local ok2, taken = pcall(function() return W.SendTo(it.addr, it.kind, unpack(args, 1, table.maxn(args))) end)
	S.handing = nil
	local found = false
	if queue then
		for i = 1, #queue do
			if not before[queue[i]] then queue[i].ringWork, found = true, true end -- (what this hand-over put in the outbox)
		end
	end
	if not found and not (hd and hd.sent) and ok2 and taken then
		-- held for the whisper check (the game is asked whether she is there): it reaches the outbox within HELD_WAIT and is
		-- known there by its target
		local okK, key = pcall(W.Key, it.addr)
		if okK and type(key) == "string" then S.held[key] = t + K.HELD_WAIT end
	end
	if ok2 and taken then S.handed = S.handed + 1 else S.failed = S.failed + 1 end
	finish(it, (ok2 and taken) and "sent" or "refused")
end

function pump()
	if S.pumping then return end
	S.pumping = true
	local ok, err = pcall(function()
		local t = now()
		while S.n > 0 do
			local ringOnly = tight(t)
			local free = room(t) - waiting(ringOnly)
			if ringOnly and free ~= math.huge then free = free - reserveLeft(t) end -- (the reserved slot is not handed to ring work)
			if free <= 0 or waiting(ringOnly) >= K.AHEAD then break end
			local it = pick(t)
			remove(it)
			handOver(it, t)
		end
		forget(t)
		if S.n > 0 then
			-- Something wakes the pump again: the edge of the minute when the budget is the limit, and every budgeted item
			-- that leaves the outbox (Mod.sent). Only whispers held for the game's answer (the whisper check) may end
			-- without leaving, so only then is a look every TICK seconds kept.
			if room(t) <= 0 then arm(math.max(untilRoom(t), 0.05))
			elseif heldForCheck() > 0 then arm(K.TICK) end
		end
	end)
	S.pumping = false
	if not ok then S.lastError = err end -- (kept, never shown)
end

-- Stages ONE whisper for a target. class: "answer" (to somebody's first question), "check" (the ring check), "push" (a
-- change told to a ring member or a subscribed rider) or "close" (the only news is that somebody closed). key: who gets it
-- (one staged item per key and group; a newer offer replaces the older). addr: where to whisper. kind: the message kind.
-- argsFn(): the message fields (a list) at the moment of hand-over, or nil to cancel. done(outcome), optional: told once what
-- became of the offer (see finish). Returns whether it was staged.
function Mod.offer(class, key, addr, kind, argsFn, done)
	local g = GROUP[class]
	if not g or type(key) ~= "string" or key == "" or type(addr) ~= "string" or addr == ""
		or type(kind) ~= "string" or type(argsFn) ~= "function" or (done ~= nil and type(done) ~= "function") then return false end
	local t = now()
	local id = g .. "|" .. key
	local it = S.byId[id]
	if it then
		finish(it, "replaced")
		it.class, it.addr, it.kind, it.argsFn, it.done = class, addr, kind, argsFn, done
		if class == "close" then it.closeAt = it.closeAt or t else it.closeAt = nil end
	else
		if S.n >= K.STAGED_MAX then
			local victim
			for _, which in ipairs({ "close", "push" }) do
				for i = 1, #S.staged do
					local o = S.staged[i]
					if o.class == which and (not victim or o.seq < victim.seq) then victim = o end
				end
				if victim then break end
			end
			if not victim then
				S.dropped = S.dropped + 1 -- nothing of lower worth to give up: the newcomer is the one dropped
				return false
			end
			remove(victim)
			S.dropped = S.dropped + 1
			finish(victim, "dropped")
		end
		S.seq = S.seq + 1
		it = { id = id, key = key, group = g, class = class, addr = addr, kind = kind, argsFn = argsFn, done = done, seq = S.seq,
			closeAt = class == "close" and t or nil }
		S.byId[id] = it
		S.staged[#S.staged + 1] = it
		S.n = S.n + 1
	end
	pump()
	return true
end

-- The local driver went open: the limit is lifted to the outbox's own pace for OPEN_FREE seconds, at most once per
-- OPEN_GAP. Returns whether the first minute was given.
function Mod.opened()
	local t = now()
	if S.lastOpen and t - S.lastOpen < K.OPEN_GAP then return false end
	S.lastOpen = t
	S.freeUntil = t + K.OPEN_FREE
	if W.FlushQueue then W.FlushQueue() end -- held whispers may go now
	pump()
	return true
end

-- Plain numbers for tests and the many-clients harness.
function Mod.stats()
	local t = now()
	local r = room(t)
	local w = waiting()
	local held = r == math.huge and 0 or math.max(0, w - r)
	return {
		sent = prune(t), held = held, staged = S.n, dropped = S.dropped, handed = S.handed, cancelled = S.cancelled,
		failed = S.failed, first = math.max(0, S.freeUntil - t), timer = S.armed and 1 or 0, gaveUp = S.gaveUp or 0,
	}
end

-- HOOK (the top of the send loop): make the head of the queue an item that may go now. Returns true when every waiting item
-- is held by the budget (the loop stops). A held budgeted item is jumped by the first ride or channel item behind it.
function Mod.arrange(queue)
	S.queue = queue
	local head = queue[1]
	local t = now()
	local binds = budgeted(head) and tight(t)
	local capped = (S.ringRun or 0) >= K.RING_RUN
	local held = (S.longRun or 0) >= K.LONG_RUN -- (after LONG_RUN ring or list sends in a row ahead of plain answers, one goes)
	binds = binds and not held
	-- the reserved last slot of the rolling minute (K.RESERVE) goes to a waiting answer to a plain question: ring and list work
	-- were handed only the other 29 (they go in bursts, at the outbox's pace), so she need not wait for the window to open again.
	-- It is used at most RESERVE times a minute: at the cap a slot also frees each time the oldest send ages out, and those keep
	-- the usual order (ring and list work first), or plain answers would take every slot
	local r0 = room(t)
	local lastSlot = binds and r0 ~= math.huge and r0 >= 1 and r0 <= reserveLeft(t)
	if lastSlot and ringWork(head) then
		for i = 2, #queue do
			local it = queue[i]
			if budgeted(it) and not ringWork(it) then
				table.insert(queue, 1, table.remove(queue, i))
				head = it
				S.jumped = false
				break
			end
		end
	end
	S.reserveTaken = (lastSlot and budgeted(head) and not ringWork(head)) or nil -- (counted in Mod.sent if she goes)
	local isTight = binds and not capped and not (lastSlot and not ringWork(head))
	if binds and not ringWork(head) and not lastSlot then
		-- the budget is the limit: ring work goes before answers to plain questions (and before the client's own rounds); past
		-- RING_RUN in a row one plain answer goes, but a list for a rider (owed rows included) is never held back by that turn
		for i = 2, #queue do
			local it = queue[i]
			if budgeted(it) and ringWork(it) and (not capped or listWork(it)) then
				table.insert(queue, 1, table.remove(queue, i))
				head = it
				S.jumped = true
				break
			end
		end
	end
	for key, until_ in pairs(S.held) do
		if t >= until_ then S.held[key] = nil end
	end
	if isTight and budgeted(head) and not ringWork(head) and (S.n > 0 or next(S.held)) and room(t) > 0 and waiting(true) < K.AHEAD then
		-- staged ring work and room for it: it is handed over first (a moment later, never inside the outbox's own loop), and
		-- the answers to plain questions wait for it
		S.jumped = true
		arm(0) -- (only while something is staged; work held for the check: the outbox's own next look finds it)
		return true
	end
	if not budgeted(head) or room(now()) > 0 then return false end
	for i = 2, #queue do
		if movable(queue[i]) then
			table.insert(queue, 1, table.remove(queue, i))
			return false
		end
	end
	return true
end

-- HOOK (after an item went): a budgeted one is counted; staged items get their next look a moment later (never inside the
-- outbox's own loop).
function Mod.sent(item, queue)
	S.queue = queue
	if not budgeted(item) then return end
	local hd = S.handing
	if hd and item.kind == hd.kind then
		local okK, key = pcall(W.Key, item.target)
		if okK and key == hd.key then hd.sent = true end
	end
	if not ringWork(item) then S.longRun = 0
	elseif S.jumped then S.longRun = (S.longRun or 0) + 1 end
	if not ringWork(item) then S.ringRun = 0
	elseif S.jumped and not listWork(item) then S.ringRun = (S.ringRun or 0) + 1 end -- (counted only when it went ahead of a
	-- waiting plain answer; a list for a rider never counts)
	S.jumped = false
	S.sentAt[#S.sentAt + 1] = now()
	if S.reserveTaken and not ringWork(item) then
		-- a plain answer took a reserved slot (Mod.arrange): one use of the reserve this minute
		S.reserveTaken = nil
		S.reserveUses = S.reserveUses or {}
		S.reserveUses[#S.reserveUses + 1] = now()
	end
	if S.n > 0 and not S.pumping then arm(0) end
end

-- HOOK (the wait for the next flush): when every waiting item is held by the budget, wait until the oldest counted whisper
-- leaves the minute (never a short polling loop).
function Mod.wait(wait, queue)
	S.queue = queue
	local t = now()
	if room(t) > 0 then return wait end
	for i = 1, #queue do
		if movable(queue[i]) then return wait end
	end
	return math.max(wait, untilRoom(t))
end