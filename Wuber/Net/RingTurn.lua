-- Module: Net.RingTurn
-- Purpose: Section C of the rider side of the rings build (2.6.5): ask in turn. A rider with the window open asks ONE open
--   driver for her table every K.POLL seconds, a different one each time, and hears every open driver from it; the told rows
--   under section C's rules. Moved out of Net.RingRider whole (no behaviour change); its constants stay in RingRider's K.
-- API: Mod.passed (Net.ChannelScale: drivers passed on in a D); for Net.RingRider only: Mod.on, Mod.TT, Mod.min, Mod.old,
--   Mod.candidates, Mod.active, Mod.step, Mod.heard, Mod.expire; for Net.Rings: Mod.keepFar; for tests: Mod.pickHint
-- Internals: TT (the state of the turns), updated, turnActive, openCandidates, pollPool, recheckOrder, pickNext, pickHint, askTurn, recheckSoon,
--   askUnknown, askOldAgain, openBurst, failover, passAsk, turnStep, applyTurnRow, turnHeard, turnAudit, expireTurn, shuffleRank
-- Uses: Core.Base; at call time Net.RingRider (K, L, Mod.inner: its helpers), Net.Base (fb, NETK, now), Net.RingList (the
--   codec, K.TURN_ON), Net.RingTrust (through RingRider's trust)
-- Later: (nothing)
-- Events: none; runs from Net.RingRider's one-second step and its M hook
-- Standalone: no
-- Test: tests/net/all_for_one_265_test.lua, tests/net/both_names_2911_test.lua
-- From: Net.RingRider section C (2.6.5)
-- The rules, in sentences with their constants: docs/POLITE-SENDING.md "Asking in turn"; docs/MODULE-GUIDE.md "Net.RingRider".

local _, W = ...
local Mod = W.Module("Net.RingTurn", { "Core.Base", "Net.RingRider" })

local RR = W.Mod("Net.RingRider")
local K, L = RR.K, RR.L -- RingRider's constants (section C's are there too) and its section B state: the same tables
local function I() return RR.inner end -- RingRider's helpers, at call time

local function base() return W.Mod("Net.Base") end
local function now() return base().now() end
local function listCodec() return W.Mod("Net.RingList") end
local function trust(...) return I().trust(...) end
local function spread(...) return I().spread(...) end
local function toldCount() return I().toldCount() end
local function setPlace(...) return I().setPlace(...) end
local function buildRow(...) return I().buildRow(...) end
local function dropTold(...) return I().dropTold(...) end
local function usable(...) return I().usable(...) end
local function ask(...) return I().ask(...) end
local function selfCheck(...) return I().selfCheck(...) end

local turnOn, openCandidates, turnAudit, oldDriver, askUnknown, askOldAgain, turnMin, expireTurn, probeQ, recheckSoon, fillSoon, passAsk -- (defined below; some are used above their place)
---------------------------------------------------------------------------
-- Section C (2.6.5): ask in turn. All for one, and one for all: a rider with the window open asks ONE open driver for her
-- table every K.POLL seconds, a different one each time, and hears every open driver from it.
---------------------------------------------------------------------------
-- The rules, in sentences with their constants: docs/POLITE-SENDING.md "Asking in turn" (the driver's side is Net.RingList
-- turnTable and hintAsk, sent by Net.Beacons turnAnswer). Old drivers are asked by the rounds on their own schedule.
local TT = {
	on = false,       -- the window was open at the last step
	asked = {},       -- key -> { at, rec, told, tellers, why, done, got, alive, rows }: my table questions
	last = nil, lastTold = false, -- who the last question went to, and whether she was a told row
	lastRecheck = false, -- whether that question went to her because a table said otherwise of her
	nextAt = 0,       -- the next turn
	openAt = nil, thirdAt = nil, rest = nil, -- the opening: when, when the third may go, who is left to be the third
	gotAt = nil,      -- when the last table came
	tableQ = {},      -- when my table questions left (ownRoom)
	alone = 0,        -- how often since the last turn (or the opening) the D alone answered
	farAt = nil,      -- when a driver heard on WuberNet was last asked (K.FAR_ASK)
	fullAt = nil,     -- (3.0.3) when a table last came with as many messages as one may have: there may be more drivers than it told
	placeAt = nil, placeAsked = nil, placeTry = nil, placeMiss = 0, -- the last question for one place, which, not again before, and the misses (askPlace)
	far = {},         -- key -> { from, at, heard }: another driver named that one open last (Mod.keepFar)
	failAt = -1000,   -- the last failover
	said = {},        -- key -> { driver key -> true }: what each driver's last table carried
	ban = {},         -- "teller|key" -> until: a sole row of hers that nobody confirmed, not taken from her again
	audits = {},      -- key -> true: drivers whose table gave rows, their rows not yet checked by my own questions
	auditAt = -1000,  -- the last such check
	caught = {},      -- key -> true: drivers my checks marked, their rows dropped
	st = { asked = 0, opening = 0, third = 0, poll = 0, failover = 0, tables = 0, old = 0, rows = 0, cut = 0, banned = 0,
		toldAsked = 0, bounced = 0, opens = 0, audits = 0, caught = 0, unknown = 0 },
	rodeLast = false, -- whether the last such question went to the driver of a ride today (askUnknown: every second one may)
	turns = 0,        -- polls so far (every K.UNKNOWN_EVERY-th asks a name of unknown version)
	miss = {},        -- key -> { prev, last }: when her last two turn questions left (both unanswered: a saved name rests)
	named = {},       -- key -> when a table last named her open (an older driver it names is asked herself less often)
	shuf = {},        -- key -> her per-client place in "the rest" of the opening (spec A2 v2; a hash, kept for the session)
	recheck = {},     -- key -> when a table said otherwise of a driver I hold first-hand (she is asked herself: recheckSoon, or a turn)
	doubt = {},       -- key -> { from, at }: a driver I hold on a channel's word alone, whom a table called closed (settleDoubts)
	rechecks = {},    -- when the plain questions about it left (the last K.POLL s)
	freed = {},       -- key -> when a table said a busy driver is open again (shown so; she is asked at the next turn, not at once)
	denied = {},      -- key -> when she answered that she is busy all the same: no table's "open again" of her for K.ROW_LIFE s
	waiting = {},     -- key -> { from, at }: a row one teller's K.TOLD_PER_TELLER refused, taken when another teller gives it too
	waitN = 0,        -- rows set waiting so far; confirms = times the next turn was brought forward for them
	confirms = {}, fills = {},
	passAsks = {},    -- when the questions about them left (the last K.POLL s)
	passed = {},      -- key -> { at, due, row, from, was }: passed on otherwise than I show them (Mod.passed); the driver is asked
	passCheck = {},   -- key -> the same, once asked: the answer says who was right
	passWrong = {},   -- driver key -> { n, at }: how often what they passed on was wrong
}
Mod.TT = TT -- (Net.RingRider reads it: the opening, the closed window's rest, the stats)

function turnMin()
	local codec = listCodec()
	return codec and codec.K and codec.K.TURN_MIN_VER or "2.6.5"
end

-- Is this rider asking in turn? The list switch of the codec, and my questions say a version (the packed list on).
function turnOn()
	local codec = listCodec()
	if not (codec and type(codec.K) == "table" and codec.K.TURN_ON == true) then return false end
	return type(codec.verFor) == "function" and codec.verFor(nil) ~= nil
end
Mod.on = turnOn

-- A driver I hold first-hand whose own D shows a version that answers with a table (and who has not answered one in the
-- old form).
local function updated(key, d)
	return type(d) == "table" and not d.told and not L.old[key] and d.ver ~= nil and W.VerAtLeast(d.ver, turnMin()) == true
end

-- A driver of an older version: one who answered a table question in 2.6.4's list form, or whose own D shows an older
-- version or none. The rounds ask her on their old schedule while turns run (Mod.skip).
function oldDriver(key)
	if L.old[key] then return true end
	local d = W.drivers[key]
	if type(d) == "table" and not d.told and not (d.ver ~= nil and W.VerAtLeast(d.ver, turnMin()) == true) then
		L.old[key] = true -- (for the session: when her row lapses the rounds still know her as an older driver)
		return true
	end
	return false
end

-- Is there anybody to ask in turn (a driver of this version listed first-hand, or a table lately)? Else the rounds do it all.
local function turnActive(t)
	if TT.gotAt and t - TT.gotAt < K.ROW_LIFE and next(W.drivers) ~= nil then return true end -- (a table lately, only while somebody is listed)
	for key, d in pairs(W.drivers) do
		if updated(key, d) and d.state ~= "paused" then return true end
	end
	return false
end

-- (spec A2 v2) A per-client place for each driver: the order of "the rest" in the opening. A hash of my own name and hers, so
-- every rider has her own order (twenty riders who hear the same channel do not all ask the same two) and the order is the
-- same on every machine (no random stream: a test passes alike everywhere).
local function shuffleRank(key)
	local r = TT.shuf[key]
	if not r then
		local s, h = tostring(base().myKey and base().myKey() or "") .. "|" .. tostring(key), 5381
		for i = 1, #s do h = (h * (h % 9973 + 33) + s:byte(i)) % 2147483647 end -- (the step depends on h: a real mix, not a shift)
		r = h
		TT.shuf[key] = r
	end
	return r
end

-- Whom the opening asks (spec A2 v2): first-hand open drivers of this version, favourites first, then those who answered HER by
-- whisper (fb.answeredAt: a whispered D, the latest first), then the rest in a per-client random order; nothing a channel sets
-- alike in every client (d.heard) ranks anybody. Then the names of my saved list (the latest seen first). recentToo: also those
-- asked in the last K.OPEN_SKIP s.
function openCandidates(t, recentToo)
	local fb, out, have = base().fb, {}, {}
	for key, d in pairs(W.drivers) do
		have[key] = true
		if updated(key, d) and d.state ~= "paused" and usable(key, t) then
			local answered = fb.answeredAt[key] -- (a whispered D; d.whisperAt also counts her table's own row, a whispered answer)
			if d.whisperAt and (not answered or d.whisperAt > answered) then answered = d.whisperAt end
			local tier = (W.IsFav and W.IsFav(key)) and 0 or (answered and 1 or 2)
			out[#out + 1] = { key = key, name = d.name, addr = d.addr or d.name, at = answered or 0, first = true, tier = tier,
				shuf = shuffleRank(key) }
		end
	end
	local listedAny = false -- (a saved name below is never listed: another driver is)
	for _, d in pairs(W.drivers) do
		if d.state ~= "paused" then listedAny = true break end
	end
	for key, s in pairs(base().seenList()) do
		-- (a saved name whose last two turn questions went unanswered rests K.UNKNOWN_GAP s, as the rounds let her rest)
		local m = TT.miss[key]
		local resting = m ~= nil and m.prev ~= nil and t - m.last < K.UNKNOWN_GAP and (fb.answeredAt[key] or -1) < m.prev
			and listedAny -- (only while another driver is listed: never the only one I could ask)
		local xAt = listCodec().saidXAt and listCodec().saidXAt(key) -- (she said X since her last D: closed, not asked in turn)
		if not have[key] and not L.old[key] and not resting and not (xAt and t - xAt < K.X_REST and xAt > (fb.answeredAt[key] or -1)) and type(s) == "table"
			and s.name and usable(key, t) and W.SeenHere(s) then
			out[#out + 1] = { key = key, name = s.name, addr = s.addr or s.name, at = tonumber(s.at) or 0, first = false }
		end
	end
	local keep = {}
	for _, e in ipairs(out) do
		local q = fb.qAt[e.key]
		if recentToo or not (q and t - q < K.OPEN_SKIP) then keep[#keep + 1] = e end
	end
	table.sort(keep, function(a, b)
		if a.first ~= b.first then return a.first end
		if a.first then
			if a.tier ~= b.tier then return a.tier < b.tier end
			if a.tier == 2 then
				if a.shuf ~= b.shuf then return a.shuf < b.shuf end
				return a.key < b.key
			end
		end
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return keep
end

-- The drivers a turn may ask: first-hand ones of this version, and told rows, open or busy, not hidden, not caught, not
-- bounced; without except and without those asked in the last K.OPEN_SKIP s while that leaves somebody.
local function pollPool(t, except, recentToo)
	local fb, first, told = base().fb, {}, {}
	for key, d in pairs(W.drivers) do
		local q = fb.qAt[key]
		if key ~= except and d.state ~= "paused" and usable(key, t) and (recentToo or not (q and t - q < K.OPEN_SKIP)) then
			local e = { key = key, name = d.name, addr = d.addr or d.name }
			if d.told then
				if L.told[key] and not L.old[key] then e.told = true told[#told + 1] = e end
			elseif updated(key, d) then
				first[#first + 1] = e
			end
		end
	end
	local function byKey(a, b) return a.key < b.key end
	table.sort(first, byKey)
	table.sort(told, byKey)
	return first, told
end

-- The drivers a table said otherwise of, the one whose own word is oldest first: with more of them than questions each has
-- her turn, and nobody's row stays as it was for minutes.
local function recheckOrder()
	local list = {}
	for key in pairs(TT.recheck) do list[#list + 1] = key end
	table.sort(list, function(a, b)
		local ha, hb = W.drivers[a] and W.drivers[a].heard or 0, W.drivers[b] and W.drivers[b].heard or 0
		if ha ~= hb then return ha < hb end
		return a < b
	end)
	return list
end

-- (2.9.20) Whether that driver speaks where this rider is not: heard in a visit to WuberNet.
-- since (2.9.21): only one heard there at least that long ago.
local function farDriver(key, since)
	local slots = W.Mod("Net.ChannelSlots")
	return slots.farDriver ~= nil and slots.farDriver(key, since)
end

-- The next driver of a turn (nil: nobody to ask).
-- Second value: when the turn may ask again, when the only one left is the driver asked last under K.SAME_GAP s ago.
local function pickNext(t, except)
	-- (a table said otherwise of her: her own word is asked for, once, at the next turn; never the driver just asked, and
	-- not two turns in a row while told rows wait for their question)
	if not (TT.lastRecheck and next(L.told) ~= nil) then
		for _, key in ipairs(recheckOrder()) do
			if key ~= except then
				local at, d = TT.recheck[key], W.drivers[key]
				TT.recheck[key] = nil
				if t - at < K.ROW_LIFE and d and not d.told and (d.heard or 0) <= at and d.state ~= "paused" and updated(key, d) and usable(key, t) then
					return { key = key, name = d.name, addr = d.addr or d.name, recheck = true }
				end
			end
		end
	end
	for key, meta in pairs(L.told) do
		-- (spec B6 v2) a row a table called closed is asked herself at the next turn, whoever was asked last
		local d = W.drivers[key]
		if meta.goneAt and not meta.goneAsked and d and d.told and usable(key, t) then
			meta.goneAsked = true
			return { key = key, name = d.name, addr = d.addr or d.name, told = true }
		end
	end
	local first, told = pollPool(t, except, false)
	if #first + #told == 0 then first, told = pollPool(t, except, true) end
	local la = except and TT.asked[except]
	local same = la and la.alive and t - la.at < K.SAME_GAP -- (an unanswered one is asked again at the next turn)
	if #first + #told == 0 and except and not same then first, told = pollPool(t, nil, true) end
	if not TT.farAt or t - TT.farAt >= K.FAR_ASK then
		local far = {}
		for _, list in ipairs({ first, told }) do
			-- (2.9.21: not in the first K.FAR_ASK s: everybody who visits hears the same few there, and asked by all of them at
			-- once they had no table left to give)
			for _, e in ipairs(list) do if farDriver(e.key, K.FAR_ASK) then far[#far + 1] = e end end
		end
		if #far > 0 then return far[math.random(1, #far)] end
	end
	if #told > 0 and not TT.lastTold then
		-- a told row is asked herself before her K.ROW_LIFE runs out: one held a third of it (her own word, or her row goes);
		-- a row one teller alone gives first (it goes at K.ROW_LIFE unless she answers herself), then the oldest
		local best, bestAt, bestSole
		for _, e in ipairs(told) do
			local meta = L.told[e.key]
			local at, n = meta.since or t, 0
			for _ in pairs(meta.tellers or meta.vouchers) do n = n + 1 end
			local sole = n <= 1 or meta.goneAt ~= nil -- (spec B6 v2: a row a table called closed is asked herself first, at once)
			if (t - at >= K.ROW_LIFE / 3 or meta.goneAt) and (not best or (sole and not bestSole) or (sole == bestSole and at < bestAt)) then
				best, bestAt, bestSole = e, at, sole
			end
		end
		if best then return best end
	end
	local pool
	if #told == 0 or (TT.lastTold and #first > 0) then pool = first
	elseif #first == 0 then pool = told
	else
		pool = {}
		for _, e in ipairs(first) do pool[#pool + 1] = e end
		for _, e in ipairs(told) do pool[#pool + 1] = e end
	end
	if #pool == 0 then
		-- nobody heard yet (her answer lost, or none came): the opening's names again, one a turn, none asked in the last
		-- K.OPEN_SKIP s, so the one driver of a quiet realm is not left unasked after one lost answer
		local again = openCandidates(t, false)
		for _, e in ipairs(again) do
			if e.key ~= except or (#again == 1 and not same) then return e end
		end
		if same and (#again > 0 or W.drivers[except]) then return nil, la.at + K.SAME_GAP end
		return nil
	end
	return pool[math.random(1, #pool)]
end

-- The one name a question to target may carry: an open driver I heard myself lately whom her last table lacked.
local function pickHint(target, t)
	local said = TT.said[target] or {}
	local pool, wonly = {}, {}
	for key, d in pairs(W.drivers) do
		if key ~= target and not d.told and d.state ~= "paused" and d.heard and t - d.heard <= K.HINT_FRESH and not said[key]
			and not W.IsHidden(key) and type(d.name) == "string" then
			pool[#pool + 1] = d.name
			-- (spec A4 v3) one I hold by whisper only: the asked driver hears channel drivers herself
			if not d.chanAt or (d.whisperAt and d.whisperAt > d.chanAt) then wonly[#wonly + 1] = d.name end
		end
	end
	if #wonly > 0 then pool = wonly end
	if #pool == 0 then return nil end
	table.sort(pool)
	return pool[math.random(1, #pool)]
end

-- A plain question (fields 4 to 6 empty, my version in field 7) to e through the outbox budget, booked like any whispered Q.
-- rec gets sentAt when the outbox hands it over. False when it could not be staged now.
function probeQ(e, t, rec)
	local B, D, fb = base(), W.Mod("Net.Discovery"), base().fb
	if W.RideActive and W.RideActive() then return false end
	if D.capLeft(fb.qSent, t, B.NETK.Q_CAP, 70) <= 0 then return false end
	local args = function()
		rec.sentAt = now()
		return W.Mod("Net.Rings").qArgs()
	end
	local rb, staged = W.Mod("Net.RingBudget"), nil
	if rb and type(rb.offer) == "function" then
		staged = rb.offer("check", e.key .. ":u", e.addr, "Q", args) ~= false
	else
		staged = W.Mod("Net.Transport").whisperKind(e.addr, "Q", unpack(args())) ~= false
	end
	if not staged then return false end
	fb.qAt[e.key], fb.qAddr[e.key] = t, e.addr
	fb.qSent[#fb.qSent + 1] = t
	TT.st.probes = (TT.st.probes or 0) + 1
	return true
end

-- (2.9.21) K.OWN_ROOM table questions in 70 s go whatever else has left: one brings up to 36 drivers, a plain one the driver asked, and
-- the plain ones of an opening alone used up the room of the whole minute (NETK.Q_CAP counts both), so that a list stood still.
local function ownRoom(t)
	return W.Mod("Net.Discovery").capLeft(TT.tableQ, t, K.OWN_ROOM, 70) > 0
end

-- (2.9.21) A driver with many askers says the D alone (Net.Beacons NETK.TURN_BUSY). How often another one heard first-hand may then be
-- asked at once, as at a cold opening, before the next turn: K.ALONE_MAX times in the first K.ALONE_FOR s while no table has come,
-- once a turn when one has, and not at all from K.ALONE_END s on, however many tables come: a window may stand open for hours, and the
-- turns alone go on then.
local function aloneMax(t)
	local open = TT.openAt and t - TT.openAt or K.ALONE_END
	if open >= K.ALONE_END then return 0 end
	if TT.gotAt and TT.gotAt >= TT.openAt then return 1 end
	return open < K.ALONE_FOR and K.ALONE_MAX or 0
end

-- (3.0.3) The place the rider looks at now: the one the driver list is narrowed to, else the one chosen on "Where to?"; nil: none.
local function lookedAt()
	local p = W.Mod("Net.Discovery").riderPlaces()
	local place = p.picked or p.chosen
	return type(place) == "string" and place ~= "" and place or nil
end

-- One table question to e; why is "opening", "third", "poll", "failover" or "place" (then place: askPlace). False when it could not be staged now.
local function askTurn(e, t, why, place)
	local D = W.Mod("Net.Discovery")
	if not D.mapMay() then return false end -- (3.0.0: the world map alone asks few)
	local d = W.drivers[e.key]
	local isTold = type(d) == "table" and d.told == true
	local rec, own = {}, place ~= nil or ownRoom(t) -- (3.0.3: askPlace has its own pace, and takes none of the turns' room)
	if d == nil then
		-- a saved name I hold no row of: her version is not known, and a 2.6.4 driver reads a table question as a list request
		-- (a subscription of 260 s, one of her 20 places). She gets a plain question; her D says her version, and an updated
		-- driver is asked for her table as soon as it lands (turnStep, a.probe)
		if not probeQ(e, t, rec) then return false end
	elseif not ask(e, "l", place or "", {}, rec, { hint = not place and pickHint(e.key, t) or nil, held = type(d) == "table" and not d.told and d.heard ~= nil,
		reserve = own and base().NETK.OPEN_MAX or why == "confirm" and K.CONFIRM_MAX or nil }) then return false end
	if d ~= nil then
		if not place then TT.tableQ[#TT.tableQ + 1] = t end
		D.mapMay(true)
	end
	local tellers
	if isTold and L.told[e.key] then
		tellers = {}
		for v in pairs(L.told[e.key].firsts or {}) do tellers[v] = true end
	end
	TT.asked[e.key] = { at = t, rec = rec, told = isTold, tellers = tellers, why = why, probe = d == nil or nil }
	TT.miss[e.key] = { prev = TT.miss[e.key] and TT.miss[e.key].last or nil, last = t }
	TT.last, TT.lastTold, TT.lastRecheck = e.key, isTold, e.recheck == true
	if farDriver(e.key) then TT.farAt = t end
	TT.st.asked = TT.st.asked + 1
	TT.st[why] = (TT.st[why] or 0) + 1
	if isTold then TT.st.toldAsked = TT.st.toldAsked + 1 end
	return true
end

-- (3.0.3) A table holds a part of the drivers when there are many, each time others: of eight at one place a new rider was told of some, and
-- somebody else of others. So once a table came full, one question more in K.POLL s names the place the rider looks at: its answer is all
-- of that place, and short. The turns go on beside it as if it had not gone, each for every place: only they find a driver somewhere else.
-- Never when no table was full (the turns bring everybody then). Every driver who answers tables answers this (2.6.5 on).
local function askPlace(t)
	if not TT.fullAt or t - TT.fullAt >= K.FULL_KEEP or t < (TT.placeTry or 0) then return end
	local place = lookedAt()
	local gap = place and TT.placeAsked and W.SamePlace(place, TT.placeAsked) and K.POLL or K.PICK_GAP
	if not place or TT.placeAt and t - TT.placeAt < gap then return end
	TT.placeTry = t + 2
	-- (somebody not asked lately, else whoever owes me no answer and gave me no table in the last K.PICK_GAP s: Net.RingList K.LIST_GAP)
	local first = pollPool(t, nil, false)
	if #first == 0 then
		for _, e in ipairs((pollPool(t, nil, true))) do
			local a = TT.asked[e.key]
			if not a or a.done and t - a.at > K.PICK_GAP then first[#first + 1] = e end
		end
	end
	if #first == 0 then return end
	local last, lastTold, lastRecheck, farAt = TT.last, TT.lastTold, TT.lastRecheck, TT.farAt
	if not askTurn(first[math.random(1, #first)], t, "place", place) then return end
	TT.placeAt, TT.placeAsked, TT.placeTry = t, place, nil
	TT.last, TT.lastTold, TT.lastRecheck, TT.farAt = last, lastTold, lastRecheck, farAt
end
-- No table came for it: another driver is asked K.PICK_GAP s after that question.
local function placeMissed()
	TT.placeMiss = (TT.placeMiss or 0) + 1
	if TT.placeMiss <= K.PLACE_MISS then TT.placeAsked = nil else TT.placeMiss = 0 end
end

-- A turn's plain question to a name whose version I do not know: a name of my saved list I hold no row of, or a name waiting
-- to be confirmed (those first); the one seen or named last (the likeliest to drive now), each at most once in
-- K.UNKNOWN_GAP. Her D, if she drives, says her version: an updated driver joins the turns, an older one the rounds' old
-- schedule. False: nobody to ask now.
function askUnknown(t)
	local fb = base().fb
	local best, bestAt
	local bestPri
	local function consider(key, name, addr, at, pri)
		if type(key) ~= "string" or type(name) ~= "string" or W.drivers[key] or L.old[key] or not usable(key, t) then return end
		local q = fb.qAt[key]
		if q and t - q < K.UNKNOWN_GAP then return end
		at = tonumber(at) or 0
		if best == nil or pri > bestPri or (pri == bestPri and (at > bestAt or (at == bestAt and key < best.key))) then
			best, bestAt, bestPri = { key = key, name = name, addr = addr or name }, at, pri
		end
	end
	-- (the freshest first: a name seen lately is the likeliest to be driving now)
	for key, s in pairs(base().seenList()) do
		if type(s) == "table" and W.SeenHere(s) then consider(key, s.name, s.addr, s.at, 0) end
	end
	-- (3.0.0) every second time first of all who took them somewhere today, the one asked longest ago: in a crowd everybody else is a
	-- fresher name, and this driver may speak where the rider does not hear (Net.Discovery NETK.RODE_FOR)
	if not TT.rodeLast then
		for _, e in ipairs(W.KnownDrivers()) do
			if e.rode then consider(e.key, e.name, e.addr, -(fb.qAt[e.key] or 0), 2) end
		end
	end
	-- (names to confirm first: a driver named them lately, so they are the likeliest to be driving now)
	for key, u in pairs(fb.unconfirmed or {}) do
		if type(u) == "table" then consider(key, u.name, u.addr, u.at, 1) end
	end
	if not best then return false end
	if W.RideActive and W.RideActive() then return false end
	local B, D = base(), W.Mod("Net.Discovery")
	if D.capLeft(fb.qSent, t, B.NETK.Q_CAP, 70) <= 0 then return false end
	local rb = W.Mod("Net.RingBudget")
	local args = function() return W.Mod("Net.Rings").qArgs() end
	local staged
	if rb and type(rb.offer) == "function" then
		staged = rb.offer("check", best.key .. ":u", best.addr, "Q", args) ~= false
	else
		staged = W.Mod("Net.Transport").whisperKind(best.addr, "Q", unpack(args())) ~= false
	end
	if not staged then return false end
	fb.qAt[best.key], fb.qAddr[best.key] = t, best.addr
	fb.qSent[#fb.qSent + 1] = t
	TT.st.unknown = TT.st.unknown + 1
	TT.rodeLast = bestPri == 2
	return true
end

-- (pre-mortem T1) a 2.6.4 driver whose list came without her D (it was lost): her plain question once more, unless she is
-- listed first-hand by now, bounced, or was asked by a round meanwhile. When it cannot go now (window shut, a ride, the
-- cap), the rounds ask her again within 30 s instead of their 300 s for no answer.
function askOldAgain(key, addr)
	local t, fb = now(), base().fb
	local d = W.drivers[key]
	if (d and not d.told) or not usable(key, t) then return false end
	local q = fb.qAt[key]
	if q and q > t - K.OLD_LOST + 1 then return false end
	local B, D = base(), W.Mod("Net.Discovery")
	local staged = false
	if TT.on and not (W.RideActive and W.RideActive()) and D.capLeft(fb.qSent, t, B.NETK.Q_CAP, 70) > 0 then
		local args = function() return W.Mod("Net.Rings").qArgs() end
		local rb = W.Mod("Net.RingBudget")
		if rb and type(rb.offer) == "function" then
			staged = rb.offer("check", key .. ":o", addr, "Q", args) ~= false
		else
			staged = W.Mod("Net.Transport").whisperKind(addr, "Q", unpack(args())) ~= false
		end
	end
	if not staged then
		if q then fb.qAt[key] = math.min(q, t - 270) end
		return false
	end
	fb.qAt[key], fb.qAddr[key] = t, addr
	fb.qSent[#fb.qSent + 1] = t
	TT.st.oldAgain = (TT.st.oldAgain or 0) + 1
	return true
end

local function openBurst(t)
	TT.openAt, TT.alone, TT.thirdAt, TT.rest, TT.pollAt, TT.emptyAt, TT.noneListed = t, 0, nil, nil, t, nil, nil -- (nothing left over from the last look)
	TT.st.opens = TT.st.opens + 1
	local list = openCandidates(t, false)
	local n, i = 0, 1
	local most = W.Mod("Net.Discovery").mapLooks() and 1 or K.OPEN_ASK -- (3.0.0: the map alone asks one)
	while n < most and i <= #list do
		if askTurn(list[i], t, "opening") then n = n + 1 end
		i = i + 1
	end
	if n > 0 then
		TT.thirdAt, TT.rest = t + K.OPEN_THIRD, {}
		for j = i, #list do TT.rest[#TT.rest + 1] = list[j] end
	end
	TT.nextAt = t + spread(K.POLL, K.POLL_SPREAD)
	if n == 0 and #openCandidates(t, true) > 0 then
		-- every one was asked in the last K.OPEN_SKIP s (she looks again right after a ride): the first turn after half a poll
		TT.nextAt, TT.last = t + K.POLL / 2, nil
	elseif n == 0 then
		TT.emptyAt = t -- (nobody to ask at all: the first updated driver who lands is asked at once, turnStep)
	end
end

local function failover(t, failed)
	if t - TT.failAt < K.FAILOVER then return end
	if TT.pollAt and TT.failAt >= TT.pollAt then return end -- (one failover per turn at most: a slow driver starts no storm)
	if farDriver(failed) then TT.farAt = nil end -- (no table came: another of them)
	local e = pickNext(t, failed)
	if e and e.key ~= failed and askTurn(e, t, "failover") then TT.failAt = t end
end

-- Every second while the window is open and turns are on.
local function turnStep(t)
	local fb = base().fb
	if not TT.on then
		TT.on = true
		-- (3.0.0: a map open for long asks one driver, no opening; and a window opened just after a table came for the map goes on from there)
		local D = W.Mod("Net.Discovery")
		local _, keep = D.mapLooks()
		if keep then TT.nextAt = t
		elseif not (TT.openAt and TT.openAt >= D.mapLookAt() and (TT.gotAt or -1) >= TT.openAt and t - D.mapLookAt() < base().NETK.MAP_GAP) then openBurst(t) end
	end
	if TT.emptyAt or TT.noneListed then
		-- (a cold opening: nobody to ask; or the last step listed nobody, the opening's saved names silent) the first updated
		-- driver I hold first-hand (a seed's answer, her whisper) is asked for her table now, not a whole K.POLL later: with one
		-- plain answer the window would list her alone until then. One a turn asked lately is waited for instead, and the one who
		-- answered the last question gets the next one K.SAME_GAP s after it, as at a turn (2.9.21).
		for _, e in ipairs(openCandidates(t, true)) do
			local a = TT.asked[e.key]
			local gap = a and a.alive and e.key == TT.last and K.SAME_GAP or K.OPEN_SKIP
			if e.first and not (a and t - a.at < gap) and askTurn(e, t, "landed") then
				TT.emptyAt, TT.pollAt, TT.nextAt = nil, t, t + spread(K.POLL, K.POLL_SPREAD)
				break
			end
		end
	end
	local failed = {} -- (2.9.21: seen to after the loop: asking another driver writes a new row into TT.asked, and some of its rows were left out)
	for key, a in pairs(TT.asked) do
		if not a.done then
			local sent = a.rec.sentAt
			local off = fb.offlineUntil[key]
			local dAt = fb.answeredAt[key] or -1
			if a.probe and sent and dAt >= sent then
				-- (her D answered my plain question: an updated driver is asked for her table now; an older one stays with the rounds)
				a.done, a.alive = true, true
				-- (the opening is answered: said here, as the table question below takes this record's place)
				if a.why == "opening" then TT.thirdAt, TT.rest = nil, nil end
				local d, recent = W.drivers[key], 0
				for _, q in ipairs(fb.qSent) do
					if t - q < 60 then recent = recent + 1 end
				end
				-- (2.9.20: the opening's own, K.OPEN_ASK at most, whatever else has left: the plain questions to drivers of other days
				-- used the cap up within two seconds, and the first list came only with the next turn)
				if updated(key, d) and d.state ~= "paused" and (a.why == "opening" or recent < K.LANDED_CAP) then
					askTurn({ key = key, name = d.name, addr = d.addr or d.name, first = true }, t, "landed")
				end
			elseif a.got or (sent and dAt >= sent and t - dAt >= K.D_ALONE) then -- (a D with her table close behind waits for it)
				a.done, a.alive = true, true
				if a.why == "place" then if not a.got then placeMissed() end
				elseif not a.got and TT.alone < aloneMax(t) then TT.alone, TT.emptyAt = TT.alone + 1, t end
			elseif sent and off and off > t then
				-- her whisper bounced: a told row was a driver who is not there; each who gave her as heard first-hand gets a strike
				a.done = true
				TT.st.bounced = TT.st.bounced + 1
				for v in pairs(a.tellers or {}) do
					trust("checked", v, key, false)
					TT.ban[v .. "|" .. key] = t + K.SOLE_BAN -- (and her row is not taken from that teller again for a while)
				end
				failed[#failed + 1] = key
			elseif sent and t - sent >= K.FAILOVER then
				a.done = true
				failed[#failed + 1] = key
			elseif not sent and t - a.at >= K.SEND_WAIT then
				a.done = true
			end
		end
		if t - a.at > K.TURN_KEEP then TT.asked[key] = nil end
	end
	for _, key in ipairs(failed) do
		if TT.asked[key] and TT.asked[key].why == "place" then placeMissed() else failover(t, key) end
	end
	if TT.thirdAt and t >= TT.thirdAt then
		TT.thirdAt = nil
		local answered = false
		for _, a in pairs(TT.asked) do
			if a.why == "opening" and (a.got or a.alive) then answered = true end
		end
		if not answered then
			for _, e in ipairs(TT.rest or {}) do
				local q = fb.qAt[e.key]
				if not (q and t - q < K.OPEN_SKIP) and usable(e.key, t) and askTurn(e, t, "third") then break end
			end
		end
		TT.rest = nil
	end
	if TT.freshAt then fillSoon(t) end
	askPlace(t)
	if t >= TT.nextAt then
		-- every K.UNKNOWN_EVERY-th turn asks a name of unknown version instead (and any turn with nobody else to ask); a
		-- confirm turn is no such turn and is not counted: rows are waiting for a table
		local sent = false
		if not TT.confirmDue then
			TT.turns = TT.turns + 1
			sent = not W.Mod("Net.Discovery").mapOnly() and TT.turns % K.UNKNOWN_EVERY == 0 and askUnknown(t)
		end
		local e, waitTo
		if not sent then
			e, waitTo = pickNext(t, TT.last)
			sent = (e and askTurn(e, t, TT.confirmDue and "confirm" or "poll")) or (not waitTo and askUnknown(t))
			if sent and e and next(W.drivers) == nil then
				-- (pre-mortem T1) while she lists nobody, a turn asks two of the opening's names, as the opening does: two drivers
				-- whose first answers were both lost are not asked a turn (K.POLL) apart
				for _, e2 in ipairs(openCandidates(t, false)) do
					if e2.key ~= e.key and askTurn(e2, t, "poll") then break end
				end
			end
		end
		TT.confirmDue = nil
		if sent then
			TT.pollAt, TT.emptyAt, TT.alone = t, nil, 0
			TT.nextAt = t + spread(K.POLL, K.POLL_SPREAD)
		else TT.nextAt = waitTo or t + 5 end
	end
	for k, until_ in pairs(TT.ban) do
		if t >= until_ then TT.ban[k] = nil end
	end
	for k, w in pairs(TT.waiting) do
		if t - w.at > K.TURN_KEEP then TT.waiting[k] = nil end
	end
	for k, at in pairs(TT.freed) do
		local d = W.drivers[k]
		if not d or d.told or (d.heard or 0) > at then -- (she has spoken since: her own word stands)
			TT.freed[k] = nil
			if d and d.state == "busy" then TT.denied[k] = t end
		end
	end
	for k, at in pairs(TT.denied) do
		if t - at >= K.ROW_LIFE then TT.denied[k] = nil end
	end
	TT.noneListed = next(W.drivers) == nil
	if next(TT.recheck) ~= nil then recheckSoon(t) end
	if next(TT.passed) ~= nil or next(TT.passCheck) ~= nil then passAsk(t) end
	turnAudit(t)
end

-- The told rows I hold on this teller's word alone (no second teller gave them): at most K.TOLD_PER_TELLER. Names of real
-- players who run no Wuber never bounce, so one account's invented rows are never caught; a row another teller confirms is
-- no longer hers alone.
local function soleRows(from)
	local n = 0
	for _, meta in pairs(L.told) do
		local first = meta.tellers and next(meta.tellers)
		if first == from and next(meta.tellers, first) == nil then n = n + 1 end
	end
	return n
end

-- (2.9.20, Net.Rings expire) The row of a driver heard in a visit to WuberNet, where this rider does not listen, has run out. When another
-- driver named that one in a table since, it goes on as that table's row (told: asked before a booking, and gone K.ROW_LIFE s
-- after the last table that names it), instead of going until the next one comes: whoever closes is in no table any more, however
-- long ago the teller heard that driver (a "still here" comes every nine minutes). Returns whether it stays.
function Mod.keepFar(d, t)
	local v = type(d) == "table" and not d.told and TT.far[d.key]
	if not v or t - v.at >= K.ROW_LIFE or v.at < (d.heard or 0) then return false end
	TT.far[d.key] = nil
	if d.state == "paused" or not farDriver(d.key) or TT.caught[v.from] or not usable(d.key, t) then return false end
	d.told, d.toldBy, d.toldAt, d.toldAge = true, v.from, v.at, v.at - v.heard
	d.heard = math.max(v.heard, d.heard or 0)
	d.whisperAt = d.heard
	d.state, d.saidState = d.saidState or d.state, nil
	L.told[d.key] = { vouchers = { [v.from] = v.at }, firsts = {}, tellers = { [v.from] = true }, since = v.at }
	TT.st.farKept = (TT.st.farKept or 0) + 1
	L.changed = true
	return true
end

-- Whether my own checks have proven this driver's word about others wrong (this session).
local function untrusted(from)
	return TT.caught[from] or trust("distrusted", from) == true
end

-- One row of a table from driver "from" (rules in the header of this section).
-- waited (2.9.15): it was taken before and waited for the question of Net.Beacons Mod.list ({ w }: who else had vouched for it).
local applyTurnRow
function applyTurnRow(row, from, place, t, me, askedAt, waited)
	local key = row.key
	if type(key) ~= "string" or key == me or W.IsHidden(key) then return end
	local d = W.drivers[key]
	if key == from then
		-- her own row (2.6.5): it refreshes the row I hold of her first-hand (her word, as a D would), never builds one. A row
		-- has no order number: a D of hers heard since my question (numbered, or as new) is her newer word and stands; a late
		-- table may have been built before it (her price changed in between)
		local st = I().STATE[row.state]
		local lb = base().fb.lastBeacon[key]
		local dSince = lb ~= nil and askedAt ~= nil and (lb.at or -1) >= askedAt
		if d and not d.told and st and st ~= "paused" and not dSince then
			d.state, d.price, d.heard, d.whisperAt = st, row.price, math.max(d.heard or 0, t - row.age), t
			if row.price > W.WUBER_HOUR_PRICE then d.wuberHour = nil end -- (2.9.6: a row carries no mark, and above the hour's price none counts)
			W.Mod("Net.Beacons").priceHeard(d) -- (her own word, as a D: the order goes by it the same way)
			W.Mod("Net.Beacons").standHeard(d) -- (2.9.9)
			L.changed = true
		end
		return
	end
	if row.state == "g" then
		if not d then W.Mod("Net.Beacons").takenBack(key, from) end
		if untrusted(from) then return end -- (3.0.0: my own checks marked her: no row on her word, and none off on it)
		-- (3.0.0: closed before I last heard of this driver, who has opened again since. K.TELL_LAG: a word may reach two players some
		-- seconds apart. A driver of 2.9 says no age here: always news)
		if d and t - (row.age or 0) < (d.heard or 0) - K.TELL_LAG then return end
		if d and d.told and L.told[key] and L.told[key].goneAt then return end -- (spec B6 v2: already "closed"; goes at its 150 s, or hers)
		if d and d.told then
			local meta = L.told[key]
			if meta then meta.vouchers[from] = nil end
			if not meta or next(meta.vouchers) == nil then dropTold(key, "g")
			elseif row.mark == 1 then meta.goneAt = t end -- (3.0.0: others vouch for her: asked herself at the next turn; her word, or gone in K.ROW_LIFE s)
		elseif d and row.mark == 1 then
			trust("goneSaid", from, key, true) -- (a voice, never a removal: a driver I heard myself stays)
			-- (spec B6 v3, A5: no ghosts; 3.0.0: not before she had time to answer my own question) expireTurn looks again
			if d.chanAt and not TT.doubt[key] then TT.doubt[key] = { from = from, at = t } end
		end
		return
	end
	if d and not d.told then
		-- she has spoken herself: her own word counts before another driver's (2.9.6), however new theirs is. A table that says
		-- otherwise only gets her asked herself (TT.recheck: at once by recheckSoon, else at a turn); her answer brings the
		-- change. Her clock is not moved (only she keeps herself listed), and "paused" asks nothing (a table cannot hide her).
		-- One change is shown before her answer: a busy driver who is open again, at the price she gave herself. It puts nobody
		-- behind, so no question of its own leaves for it: she is asked at the next turn, in another driver's place
		local st = I().STATE[row.state]
		if st and st ~= "paused" and farDriver(key) then TT.far[key] = { from = from, at = t, heard = t - row.age } end
		-- (3.0.0) so too when it puts her somewhere else: places compare as they travel (W.PlaceMatch), and a text that names none says nothing
		local moved = row.mark == 1 and W.ExactPlace(place) ~= nil and not W.SamePlace(W.PlaceMatch(d.dest or ""), W.PlaceMatch(place))
		if row.mark == 1 and st and st ~= "paused" and ((d.saidState or d.state) ~= st or d.price ~= row.price or moved) then
			TT.recheck[key] = t
			TT.st.conflicts = (TT.st.conflicts or 0) + 1
			local no = TT.denied[key]
			if st == "open" and d.state == "busy" and d.price == row.price and not moved and not (no and t - no < K.ROW_LIFE)
				and askedAt and askedAt - row.age - K.TELL_LAG > (d.heard or 0) then
				d.state, TT.freed[key] = st, t
				TT.st.freed = (TT.st.freed or 0) + 1
				L.changed = true
			else
				TT.freed[key] = nil
			end
		end
		return
	end
	if d and d.told then
		local meta = L.told[key]
		if not meta then return end
		if t - row.age >= (d.heard or 0) and not untrusted(from) then -- (a newer word replaces an older one)
			d.state, d.price = I().STATE[row.state], row.price
			setPlace(d, place)
			d.heard, d.whisperAt = t - row.age, t - row.age
		end
		meta.vouchers[from] = t
		meta.tellers = meta.tellers or {}
		meta.tellers[from] = true
		if row.mark == 1 then
			meta.firsts = meta.firsts or {}
			meta.firsts[from] = true
		end
		L.changed = true
		return
	end
	if W.Mod("Net.Beacons").tooLow({ price = row.price, told = true }) then return end -- (3.0.1: under the lowest fare: not listed, so nobody is asked)
	local ban = TT.ban[from .. "|" .. key]
	if ban and t < ban then L.st.refused = L.st.refused + 1 return end
	if TT.caught[from] then L.st.refused = L.st.refused + 1 return end -- (my own checks marked her: no new row on her word)
	if base().away(key, t) then L.st.refused = L.st.refused + 1 return end -- (her name bounced lately: no row on anybody's word)
	local xAt = listCodec().saidXAt and listCodec().saidXAt(key)
	if xAt and t - row.age <= xAt then L.st.refused = L.st.refused + 1 return end -- (she said X to me after that word)
	local B = W.Mod("Net.Beacons")
	-- (3.0.3: the place the rider looks at has K.TOLD_PER_TELLER rows of its own above that: sixty drivers of other places kept it out)
	local held = waited and 0 or toldCount() + B.waiting(nil, key)
	if held >= K.TOLD_MAX then
		local looks = lookedAt()
		if held < K.TOLD_MAX + K.TOLD_PER_TELLER and looks and W.SamePlace(place, looks) then held = 0 end
	end
	if held >= K.TOLD_MAX then L.st.refused = L.st.refused + 1 return end -- (2.9.15: those who wait for their question count as well)
	-- (one teller cannot fill my told rows. 14 Dec 2026, the still-here cadence: a cold ask's answers carry up to 36 rows each,
	-- so a row her cap refused waits K.TURN_KEEP s; another teller who gives it too confirms it: no longer one teller's word)
	local w = waited and waited.w or TT.waiting[key]
	if w and (w.from == from or t - w.at > K.TURN_KEEP or TT.caught[w.from]) then w = nil end
	if not w and not waited and soleRows(from) + B.waiting(from, key) >= K.TOLD_PER_TELLER then
		TT.waiting[key], TT.waitN = { from = from, at = t }, TT.waitN + 1
		L.st.refused = L.st.refused + 1 return
	end
	if trust("toldRow", from, row) == false then L.st.refused = L.st.refused + 1 return end
	TT.waiting[key] = nil
	if not B.list(key, buildRow(row, place, from, t), from, function() applyTurnRow(row, from, place, t, me, askedAt, { w = w }) end) then return end
	L.told[key] = { vouchers = { [from] = t }, firsts = row.mark == 1 and { [from] = true } or {}, tellers = { [from] = true }, since = t }
	if w then -- (both vouch for it)
		L.told[key].vouchers[w.from], L.told[key].tellers[w.from] = w.at, true
		TT.st.confirmed = (TT.st.confirmed or 0) + 1
	end
	L.st.toldTotal = L.st.toldTotal + 1
	L.changed = true
end

-- (the cold ask) A table tagged with the id of my open cold request (Net.ChannelSlots coldMatch: within its K.COLD_KEEP s,
-- K.COLD_SENDERS drivers at most) is taken as the answer of a question I asked that driver: under the same rules (its
-- K.TABLES and rows, the trust of a turn's rows). Anything else unasked stays ignored. Returns the asked entry, or nil.
local SLOTS, SPREAD = "Net.ChannelSlots", "Net.ChannelSpread"
local function coldAsked(key, id, t)
	local cs = W.modules and W.modules[SLOTS] and W.Mod(SLOTS)
	if not (cs and type(cs.coldMatch) == "function" and cs.coldMatch(key, id)) then
		local sp = W.modules and W.modules[SPREAD] and W.Mod(SPREAD) -- (2.9.9: a question of mine on a stop)
		if not (sp and sp.match(key, id)) then return nil end
	end
	local a = { at = t, rec = {}, why = "cold", done = true }
	TT.asked[key] = a
	TT.st.cold = (TT.st.cold or 0) + 1
	return a
end

-- (14 Dec 2026, the still-here cadence) A table left rows waiting for a second teller: the next turn K.CONFIRM_WAIT s from
-- now, not a whole K.POLL (a reloaded rider whose one table told 12 of 36), at most K.CONFIRM_MAX times in K.POLL s.
local function confirmSoon(t)
	local keep = {}
	for _, at in ipairs(TT.confirms) do
		if t - at < K.POLL then keep[#keep + 1] = at end
	end
	TT.confirms = keep
	local soon = TT.nextAt <= t + K.CONFIRM_WAIT -- (a turn is due by then anyway: it is the confirm turn, with its reserve)
	if (soon and TT.confirmDue) or #keep >= K.CONFIRM_MAX then return end
	keep[#keep + 1] = t
	TT.confirmDue = true
	if not soon then TT.nextAt = t + K.CONFIRM_WAIT end
	TT.st.confirmTurns = (TT.st.confirmTurns or 0) + 1
end

-- (2.9.9) While the channel names fail her (Net.ChannelSpread's trouble, her own signs) whispers alone fill her list: a table that
-- brought drivers she did not list brings the next turn K.FILL_WAIT s from now, at most K.FILL_MAX times in K.POLL s; the turn
-- itself stays inside NETK.Q_CAP. The trouble may show a few seconds after the table (TT.freshAt). On a day with no trouble
-- nothing changes.
function fillSoon(t)
	local sp = W.modules[SPREAD] and W.Mod(SPREAD)
	if not sp or t - TT.freshAt >= K.POLL then TT.freshAt = nil return end
	if not sp.trouble() then return end
	TT.freshAt = nil
	if TT.nextAt <= t + K.FILL_WAIT then return end
	local keep = {}
	for _, at in ipairs(TT.fills) do if t - at < K.POLL then keep[#keep + 1] = at end end
	TT.fills = keep
	if #keep >= K.FILL_MAX then return end
	keep[#keep + 1] = t
	TT.nextAt = t + K.FILL_WAIT
end

-- (2.9.6) Drivers a table said otherwise of are asked themselves now, by a plain question (their D is the answer): never one asked
-- in the last K.OPEN_SKIP s, at most K.RECHECK_MAX in K.POLL s. The others, one who does not answer and one shown as open again
-- (TT.freed) wait for a turn (pickNext).
function recheckSoon(t)
	local keep, fb = {}, base().fb
	for _, at in ipairs(TT.rechecks) do
		if t - at < K.POLL then keep[#keep + 1] = at end
	end
	TT.rechecks = keep
	for _, key in ipairs(recheckOrder()) do
		if #keep >= K.RECHECK_MAX then return end
		local at, d, q = TT.recheck[key], W.drivers[key], fb.qAt[key]
		if not d or d.told or (d.heard or 0) > at or t - at >= K.ROW_LIFE then
			TT.recheck[key] = nil -- (gone, or she has spoken since)
		elseif not TT.freed[key] and usable(key, t) and not (q and t - q < K.OPEN_SKIP) and probeQ({ key = key, addr = d.addr or d.name }, t, {}) then
			keep[#keep + 1] = t
		end
	end
end

-- (2.9.11) Drivers of the other channel name, passed on in the D of an open driver I hear on mine (D field 35, Net.ChannelScale).
-- Nobody asked for it, so it does less than a table's row: it adds a driver I do not list (as a told row, under the same rules
-- and limits: shown under those I heard myself, not to be booked before they answer), and renews one it says the same of.
-- Whatever it says otherwise of a driver I list (also "closed") changes nothing here: that driver is asked, within
-- K.PASS_SPREAD s so that a whole channel does not ask at once, at most K.PASS_ASKS of them in K.POLL s. Wrong is what an
-- answer proves never to have been so (the driver says just what I showed before); whoever is wrong K.PASS_WRONG times is not
-- listened to any more, so that nobody can have a driver asked again and again.
local function shown(d)
	return table.concat({ tostring(d.saidState or d.state), tostring(d.price), tostring(d.told and d.toldPlace or d.dest or "") }, "|")
end
local function otherwise(row, d)
	return (d.saidState or d.state) ~= I().STATE[row.state] or d.price ~= row.price
		-- (both as they travel: a door goes out as its city, a new town as its zone or as "Unknown")
		or not W.SamePlace(W.PlaceWireText(d.told and d.toldPlace or d.dest or ""), W.PlaceWireText(row.place or ""))
end
function Mod.passed(from, rows)
	local t, by, me = now(), W.drivers[from], base().myKey()
	if not TT.on or not turnOn() or not (updated(from, by) and by.state ~= "paused") or TT.caught[from] then return end
	local bad = TT.passWrong[from]
	if bad and t - bad.at >= K.SOLE_BAN then TT.passWrong[from], bad = nil, nil end
	if bad and bad.n >= K.PASS_WRONG then return end
	for _, row in ipairs(rows) do
		local d = W.drivers[row.key]
		if row.key ~= from and row.key ~= me and row.state ~= "p" then
			if d and otherwise(row, d) then
				TT.passed[row.key] = TT.passed[row.key] or { due = t + math.random() * K.PASS_SPREAD }
				local p = TT.passed[row.key]
				p.at, p.row, p.from, p.was = t, row, from, shown(d)
			elseif row.state ~= "g" and (not d or d.told) then
				TT.st.passed = (TT.st.passed or 0) + 1
				applyTurnRow(row, from, row.place, t, me)
			elseif not d then
				W.Mod("Net.Beacons").takenBack(row.key, from) -- (2.9.15: closed, before anybody was listed)
			end
		end
	end
end
function passAsk(t)
	local fb, keep = base().fb, {}
	for _, at in ipairs(TT.passAsks) do if t - at < K.POLL then keep[#keep + 1] = at end end
	TT.passAsks = keep
	for key, p in pairs(TT.passCheck) do
		local d = W.drivers[key]
		if d and not d.told and (d.heard or 0) > p.at then
			if otherwise(p.row, d) and shown(d) == p.was then
				local bad = TT.passWrong[p.from] or { n = 0 }
				bad.n, bad.at, TT.passWrong[p.from] = bad.n + 1, t, bad
			end
			TT.passCheck[key] = nil
		elseif not d or t - p.at >= K.POLL then
			TT.passCheck[key] = nil
		end
	end
	for key, p in pairs(TT.passed) do
		local d, q = W.drivers[key], fb.qAt[key]
		if not d or t - p.at >= K.ROW_LIFE or (not d.told and (d.heard or 0) > p.at) or not otherwise(p.row, d) then
			TT.passed[key] = nil -- (gone, or the driver has spoken since, or a table brought it)
		elseif t >= p.due and #keep < K.PASS_ASKS and usable(key, t) and not (q and t - q < K.OPEN_SKIP)
			and probeQ({ key = key, addr = d.addr or d.name }, t, {}) then
			p.at = t
			TT.passCheck[key], TT.passed[key], keep[#keep + 1] = p, nil, t
		end
	end
end

-- A table (an M, Z or I of kind f or c) from a driver I asked in turn.
local function turnHeard(key, m)
	local t, a = now(), TT.asked[key]
	-- (a driver asked a plain question only owes no table, but her tagged answer to my cold ask still counts)
	if m.cold and (not a or a.probe or t - a.at > K.TURN_KEEP) then a = coldAsked(key, m.cold, t) or a end
	if not a or a.probe or t - a.at > K.TURN_KEEP or (m.what ~= "f" and m.what ~= "c") then L.st.ignored = L.st.ignored + 1 return end -- (a plain question asks no table)
	-- one question takes K.TABLES packed tables and K.ANSWER_ROWS rows of them (2.6.5 riders are ready for a driver of a later
	-- version who sends more than one); any other form keeps K.TABLE_ROWS
	local cap = K.TABLE_ROWS
	if m.form == "Z" then
		if (a.tables or 0) >= K.TABLES then L.st.ignored = L.st.ignored + 1 return end
		a.tables, cap = (a.tables or 0) + 1, K.ANSWER_ROWS
	end
	a.part = (a.part or 0) + 1 -- (which message of this answer)
	a.seen = a.seen or {}      -- driver key -> the message that first carried her row (at most cap entries)
	if m.form == "M" and not L.old[key] then
		-- a 2.6.4 driver (her list form): her rows are read this once; from now on the rounds ask her the old way
		L.old[key] = true
		TT.st.old = TT.st.old + 1
		local fb, d = base().fb, W.drivers[key]
		if not (d and not d.told) and (fb.answeredAt[key] or -1) < a.at and fb.qAt[key] then -- (her list without her D: it was lost)
			-- (pre-mortem T1, a 2.6.4 driver: her plain question goes K.OLD_LOST s on by itself, not at the next round up to 60 s later)
			local addr = fb.qAddr[key] or key
			W.After(K.OLD_LOST, function() askOldAgain(key, addr) end)
		end
	end
	if not a.got then TT.said[key] = a.why == "place" and TT.said[key] or {} end -- (3.0.3: a table of one place says nothing of who is missing elsewhere)
	if a.why == "place" then TT.placeMiss = 0 end
	a.got, a.done, a.alive = true, true, true
	a.rows = a.rows or 0
	TT.gotAt = t
	TT.st.tables = TT.st.tables + 1
	L.st.lists[m.what] = L.st.lists[m.what] + 1
	local me, said, waitN, fresh = base().myKey(), TT.said[key], TT.waitN, false
	for _, row in ipairs(m.rows) do
		local rk = type(row.key) == "string" and row.key or nil
		-- (a row an earlier table of this answer carried counts once; it is still merged: the newer word stands)
		local again = rk ~= nil and a.seen[rk] ~= nil and a.seen[rk] ~= a.part
		if not again and a.rows >= cap then
			TT.st.cut = TT.st.cut + 1
		else
			if not again then
				a.rows, TT.st.rows = a.rows + 1, TT.st.rows + 1
				if rk then a.seen[rk] = a.part end
			end
			if row.state ~= "g" and rk then said[rk], TT.named[rk] = true, t end
			local had = rk == nil or W.drivers[rk] ~= nil
			applyTurnRow(row, key, row.place ~= nil and row.place or m.place, t, me, a.at)
			-- (2.9.15: one who waits for my question on this table's word is new as well)
			fresh = fresh or not had and (W.drivers[rk] ~= nil or W.Mod("Net.Beacons").waitsFor(rk, key))
			local d = rk and row.state ~= "g" and row.state ~= "p" and W.drivers[rk]
			if d and d.state ~= "paused" then W.NetHeard("table", rk) end
		end
	end
	a.fresh = a.fresh or fresh
	-- (3.0.0) as many messages as one answer has, and drivers in them I did not know: it may have had no room for all (Net.RingList
	-- turnTable leaves out others each time), so somebody else is asked soon as well, until a table names nobody new
	local teller, list = W.drivers[key], listCodec().K
	local most = list.TABLE_Z + (teller and W.VerAtLeast(teller.ver, list.TABLE_LONG) == true and 1 or 0)
	local full = m.form == "Z" and a.tables == most
	if full then TT.fullAt = t end
	local cut = full and a.fresh
	if TT.waitN > waitN or cut then confirmSoon(t) end
	if fresh then TT.freshAt = t fillSoon(t) end
	if next(TT.recheck) ~= nil then recheckSoon(t) end
	if K.SELF_AUDIT and a.rows > 0 and not L.selfAudited[key] then TT.audits[key] = true end
	if L.changed then
		L.changed = false
		W.DriversChanged()
	end
	return true -- (taken: an answer to my question)
end

-- The rider's own checks under turns (header of this section): one driver's rows at a time, and the rows of a driver they marked.
function turnAudit(t)
	for key in pairs(TT.audits) do
		if L.selfAudited[key] then TT.audits[key] = nil end
	end
	if t - (TT.openAt or -1000) >= K.AUDIT_AFTER and t - TT.auditAt >= K.AUDIT_GAP then
		-- only rows she alone has given for K.SOLE_WAIT s (an honest driver's rows are soon given by another table too, or
		-- the driver answers herself), and only when two at least are such
		for key in pairs(TT.audits) do
			local function sole(_, _, meta)
				if not meta.vouchers[key] or t - (meta.since or t) < K.SOLE_WAIT then return false end
				for v in pairs(meta.vouchers) do if v ~= key then return false end end
				return true
			end
			local n, any = 0, false
			for rk, meta in pairs(L.told) do
				if meta.vouchers[key] then
					any = true
					if sole(rk, nil, meta) then n = n + 1 end
				end
			end
			if not any then
				TT.audits[key] = nil
			elseif n >= 2 then
				TT.audits[key] = nil
				if selfCheck({ key = key }, t, sole) then
					TT.auditAt = t
					TT.st.audits = TT.st.audits + 1
					break
				end
			end
		end
	end
	for key in pairs(L.selfAudited) do
		if not TT.caught[key] and trust("marked", key) == true then
			TT.caught[key] = true
			TT.st.caught = TT.st.caught + 1
			for rk, meta in pairs(L.told) do
				if meta.vouchers[key] then
					meta.vouchers[key] = nil
					if meta.tellers then meta.tellers[key] = nil end
					TT.ban[key .. "|" .. rk] = t + K.SOLE_BAN
					if next(meta.vouchers) == nil then dropTold(rk, "rehome") end
				end
			end
		end
	end
end

-- The told rows under section C's rules: a row lives K.ROW_LIFE s after the last table that carried it; a row one teller
-- alone gave, whose owner did not answer herself in K.ROW_LIFE s, goes and is not taken from that teller for K.SOLE_BAN s.
-- (3.0.0) A driver I hold on a channel's word alone (the whisper rule by itself would no longer keep her row: no whisper of her own
-- in the last NETK.DRIVER_TTL_WHISPER s), whom a table called closed: her X may have been lost. She was asked at once (Net.RingTrust);
-- any word of hers ends the doubt. With none K.DOUBT_WAIT s after a question of mine, or K.ROW_LIFE s after the table where none
-- could go, her row becomes a told row (shown, not bookable), asked herself at the next turn and gone K.ROW_LIFE s later unless
-- she speaks (Net.Beacons hands her word to RingRider.firstHand). One table's word alone takes nobody's place.
local function settleDoubts(t)
	for key, o in pairs(TT.doubt) do
		local d, q = W.drivers[key], trust("askedAt", key) -- (3.0.0: from the moment the question left)
		if not d or d.told or untrusted(o.from) or (d.heard or 0) > o.at or d.whisperAt and t - d.whisperAt <= base().NETK.DRIVER_TTL_WHISPER then
			TT.doubt[key] = nil
		elseif q and q >= o.at and t - q >= K.DOUBT_WAIT or t - o.at >= K.ROW_LIFE then
			TT.doubt[key] = nil
			d.told, d.toldBy, d.toldAt, d.toldAge = true, o.from, t, 0
			d.state, d.saidState = d.saidState or d.state, nil -- (2.9.9: a told row is never offered; its state is as told)
			L.told[key] = { vouchers = { [o.from] = t }, firsts = {}, tellers = {}, since = t, goneAt = t }
			TT.st.demoted = (TT.st.demoted or 0) + 1
			L.changed = true
		end
	end
end

function expireTurn(t)
	settleDoubts(t)
	for key, meta in pairs(L.told) do
		local d = W.drivers[key]
		if not d or not d.told then
			L.told[key] = nil
		elseif W.IsHidden(key) then
			dropTold(key, "hidden")
		else
			local live = false
			for _, at in pairs(meta.vouchers) do
				if t - at < K.ROW_LIFE then live = true break end
			end
			if meta.goneAt and t - meta.goneAt >= K.ROW_LIFE then live = false end -- (spec B6 v2: "closed" said; no table keeps her)
			local n, only = 0, nil
			for v in pairs(meta.tellers or meta.vouchers) do n, only = n + 1, v end
			if not live then
				dropTold(key, "keep")
			elseif n == 1 and only and t - (meta.since or t) >= K.ROW_LIFE then
				-- (3.0.0: an open driver asked nobody meanwhile: that nobody else gave the row says nothing about who gave it)
				if not (W.BeaconFor and W.BeaconFor(nil)) then
					TT.ban[only .. "|" .. key] = t + K.SOLE_BAN
					TT.st.banned = TT.st.banned + 1
				end
				dropTold(key, "sole")
			end
		end
	end
end

-- What Net.RingRider calls.
Mod.TT, Mod.min, Mod.old, Mod.candidates, Mod.active = TT, turnMin, oldDriver, openCandidates, turnActive
Mod.step, Mod.heard, Mod.expire = turnStep, turnHeard, expireTurn
Mod.pickHint = pickHint -- (tests: spec A4 v3)
