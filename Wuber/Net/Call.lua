-- Module: Net.Call
-- Purpose: the driver's half of the call (3.0.0): a question that names the place a rider wants. Only drivers who can take the rider
--   there answer, by whisper, with their ordinary D; each works out alone whose turn it is, so that not all answer at once. No
--   released Wuber calls yet: a rider asks as before (Net.ChannelSlots), and without a call this module sends nothing.
-- API: (none)
-- Internals: heard (Net.Inbox), standing, turnOf, passOn, K, stats, reset; the test's caller (off): on, start, callsNow, callOut, offer, calls, tally
-- Uses: Net.Base, Net.Transport, Net.Beacons, Net.DriverList, Net.Discovery
-- Later: Net.Vig (asked; without it no proof goes along), Net.Channels, Net.ChannelSlots (few, openThere, coldId, quick)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/net/call_test.lua
-- From: new in Wuber 3.0.0
--
-- THE WIRE. A call is a Q with these fields. They are fixed: a later rider must send them so, as drivers of 3.0.0 read them so.
--   1 to 3  as in every question (Net.Beacons qArgs)
--   4       the place, by its travelling name (W.PlaceMatch), at most K.PLACE bytes
--   5       "w" (wanted). Older drivers know l, s and d here and take anything else for an ordinary question
--   6       which try this is: "1", "2" or "3" (older drivers read field 6 only after l, s or d)
--   7       the caller's version, K.SINCE or newer
--   8       the call's id, 4 letters or digits, the same for all its tries: older drivers take the whole for a first question (their
--           "cold ask") and answer it as ever, once
--   9       the realm claim, as in every question
--   10      "" on one of the first two names. "+": pass it on (the caller is where few drivers are, or whispers to a driver they know).
--           In a call that was passed on: the caller's name
--   11      "1": the offer should bring the proof of the VIG mark along (Net.Vig), as in a whispered question
--   12 on   free. Whoever reads a call skips what they don't know
-- A question with "w" that lacks any of 4 to 8 is no call: it is answered as the ordinary question it is to older drivers.
-- The answer is a D by whisper, the same as to every question, so a caller has nothing new to read.
--
-- WHO ANSWERS. The drivers hear each other on the channel. Each puts the free drivers of that place whom they heard themselves in the
-- order in which a rider's booking takes them (Net.DriverList "offer": marks and WUBER HOUR, a very low fare last, close fares as one,
-- then the rider's own steady number) and answers the n-th try when they are among the first K.TOP[n]. Who has riders waiting answers
-- from the second try on. A rider's favourites, and who let them down, only the rider knows: they whisper the call to a favourite, who
-- answers whatever their place in the order, and sort the offers. A guild ride on the house is always offered: nobody else knows of it.
-- Only drivers from K.SINCE on count in that order: nobody is silent for one who can't answer.
--
-- NOISE. K.OFFERS offers a minute at most (then one D for all on the channel, as for ordinary questions), K.EACH a minute to one
-- rider, K.CALLS calls a minute read from one and K.LOOKS from all; K.PASSES calls-to-others a minute, and K.FROM a minute read from one who passes them on.
-- The name in a call that was passed on is the one name here that is not the sender's: it opens nothing. It is somebody to
-- whisper one D to, as a name in a K is, and each such whisper costs the sender one of their own.

local _, W = ...
local Mod = W.Module("Net.Call", { "Net.Base", "Net.Transport", "Net.Beacons", "Net.DriverList", "Net.Discovery" })
local BaseMod, B = W.Mod("Net.Base"), W.Mod("Net.Beacons")
local now = BaseMod.now

local K = {
	SINCE = "3.0.0",      -- the first version whose drivers answer a call
	PLACE = 40,           -- bytes of a place read at most
	TOP = { 3, 8, 99 },   -- how many answer the first, second and third try
	OFFERS = 12,          -- offers a minute, all riders together
	EACH = 3,             -- ... and to one rider
	CALLS = 6,            -- calls a minute read from one player (as many as the channel lets one client send)
	PASS = 3,             -- a call goes on to this many drivers
	PASSES = 9,           -- ... and this many whispers of that kind a minute
	FROM = 6,             -- passed-on calls a minute read from one player
	LOOKS = 120,          -- calls worked out a minute, all callers together (each one sorts the drivers of the place)
	KNOWN_MAX = 200,      -- callers remembered at once
	KEEP = 120,           -- s a caller is remembered
}
Mod.K = K

local callers, nCallers = {}, 0 -- [key] = { at, calls = times, named = times of the calls passed on under that name, offers = times, said = { [id] = signature }, passed = { [id..try] = true } }
local senders, nSenders = {}, 0 -- [key] = times: who passed calls on to me
local offered, passes, looks = {}, {}, {} -- times of my offers, of my whispers to other drivers, and of the calls I worked out
Mod.stats = { heard = 0, offers = 0, silent = 0, passed = 0, full = 0 }

-- A whisper of a call, ahead of what waits for somebody who did not ask just now (behind the messages of rides).
local function ahead(send, ...)
	local TransportMod = W.Mod("Net.Transport")
	TransportMod.callNow = true
	local fine, sent = pcall(send, ...)
	TransportMod.callNow = nil
	return fine and sent
end

local function left(list, t, cap)
	return W.Mod("Net.Discovery").capLeft(list, t, cap, 60)
end

-- The row of a caller, or nil while K.KNOWN_MAX others called in the last K.KEEP s.
local function callerOf(key, t)
	local c = callers[key]
	if not c then
		if nCallers >= K.KNOWN_MAX then
			for k, e in pairs(callers) do if t - e.at >= K.KEEP then callers[k], nCallers = nil, nCallers - 1 end end
			if nCallers >= K.KNOWN_MAX then return nil end
		end
		c = { calls = {}, named = {}, offers = {} }
		callers[key], nCallers = c, nCallers + 1
	end
	if not c.said or t - c.at >= K.KEEP or c.n >= 40 then c.said, c.passed, c.n = {}, {}, 0 end
	c.at, c.n = t, c.n + 1
	return c
end

local function mayRead(key, t)
	local list = senders[key]
	if not list then
		if nSenders >= K.KNOWN_MAX then senders, nSenders = {}, 0 end
		list = {}
		senders[key], nSenders = list, nSenders + 1
	end
	if left(list, t, K.FROM) <= 0 then return false end
	list[#list + 1] = t
	return true
end

-- What a rider's booking compares before the price (W.VigStanding and the quiet fares of Net.DriverList), as another driver can know it:
-- the smaller goes first. The rider's own price limit is not known here: the one everybody starts with.
local function standing(price, hour)
	if hour then return 2 end
	return price < W.MIN_PRICE and 20 or 4
end

-- The free drivers of this place whom I heard myself and who can answer a call, best first for this rider; me: my own row, or nil.
-- Close fares count as the lowest of their standing. One who is offered to nobody here, or is of another realm type, takes no place in it.
local function order(rider, place, me)
	local DL, list, low, ours = W.DriverList, {}, {}, W.RulesetSure()
	for k, d in pairs(W.drivers) do
		if d.dest and not d.told and k ~= rider and k ~= W.myKey and not W.IsHidden(k)
			and not (ours and (d.ruleset or "") ~= "" and d.ruleset ~= ours) and DL.FreeOnly(d) and W.VerAtLeast(d.ver, K.SINCE) and W.GoesTo(d.dest, place) then
			local price = W.OrderPrice(d)
			list[#list + 1] = { key = k, d = d, price = price, lead = standing(price, d.wuberHour == true) }
		end
	end
	list[#list + 1] = me
	for _, e in ipairs(list) do if not low[e.lead] or e.price < low[e.lead] then low[e.lead] = e.price end end
	for _, e in ipairs(list) do
		e.cost = DL.CloseTo(low[e.lead], e.price) and low[e.lead] or e.price
		e.tie = W.EvenNumber(rider .. "|" .. e.key)
	end
	table.sort(list, function(a, b)
		if a.lead ~= b.lead then return a.lead < b.lead end
		if a.cost ~= b.cost then return a.cost < b.cost end
		if a.tie ~= b.tie then return a.tie < b.tie end
		return a.key < b.key
	end)
	return list
end

-- Which place in that order is mine (1: first). Who is not free comes after everybody who is.
local function turnOf(rider, place, b, free)
	local me = free and { key = W.myKey, price = b.price, lead = standing(b.price, b.wuberHour == true) } or nil
	local list = order(rider, place, me)
	for i, e in ipairs(list) do if e == me then return i end end
	return #list + 1
end

-- The call goes on by whisper to the best drivers I know for it, but not to those who heard it as I did (there: that channel name).
local function passOn(addr, key, c)
	local t, there, n = now(), {}, 0
	local CS = W.Mod("Net.ChannelSlots")
	if c.on then for _, k in ipairs(CS.openThere(c.on)) do there[k] = true end end
	for i, e in ipairs(order(key, c.place)) do
		if i > K.PASS or left(passes, t, K.PASSES) <= 0 then break end
		if not there[e.key] and not BaseMod.away(e.key, t)
			and ahead(W.SendTo, e.d.addr or e.d.name, "Q", "", "", "", c.place, "w", tostring(c.try), c.ver, c.id, "", addr, c.proof and "1" or "") then
			passes[#passes + 1], n = t, n + 1
		end
	end
	Mod.stats.passed = Mod.stats.passed + n
end

local function offer(addr, key, row, c, b)
	local t = now()
	if left(offered, t, K.OFFERS) <= 0 then return false end
	if left(row.offers, t, K.EACH) <= 0 or not ahead(B.whisperBeacon, addr, b, true) then return true end
	offered[#offered + 1], row.offers[#row.offers + 1] = t, t
	row.said[c.id] = B.signature(b)
	Mod.stats.offers = Mod.stats.offers + 1
	local vig = W.Mod("Net.Vig")
	if c.proof and vig.asked then vig.asked(addr, key, { [5] = "w", [11] = "1" }, true) end
	return true
end

-- A call read from the fields of a Q, or nil: an ordinary question.
local function read(f)
	if f[5] ~= "w" then return nil end
	local place, id = f[4], type(f[8]) == "string" and f[8]:match("^%w%w%w%w$")
	local try = type(f[6]) == "string" and f[6]:match("^[123]$")
	local ver = type(f[7]) == "string" and W.Clean(f[7], 12) or ""
	if not (id and try) or type(place) ~= "string" or #place > K.PLACE or not W.VerAtLeast(ver, K.SINCE) then return nil end
	place = W.Clean(place, K.PLACE)
	if place == "" then return nil end
	return { place = place, id = id, try = tonumber(try), ver = ver, proof = f[11] == "1", ten = type(f[10]) == "string" and f[10] or "" }
end

-- Net.Inbox: a Q from key, on the channel name on (lower letters), or by whisper (on nil). Returns whether it was a call: then nothing
-- else answers it. "public": it was, but there are too many of them this minute, so an ordinary D on the channel is in place.
function Mod.heard(addr, key, f, on)
	if type(f) ~= "table" or type(key) ~= "string" then return false end
	local c = read(f)
	local b = c and B.beaconFor(nil)
	if not b then return false end -- (no driver: as any question)
	if select(2, B.claimType(f[9])) then return true end -- (another realm type: no whisper of mine gets there)
	local t, passed = now(), false
	if c.ten ~= "" and c.ten ~= "+" then
		if on then return true end -- (a name is said only by a driver who passes a call on, by whisper)
		if not mayRead(key, t) then return true end
		local from, rider = key, #c.ten <= 64 and W.Clean(c.ten, 64) or ""
		if not W.Mod("Net.Discovery").goodName(rider) or W.LabStranger(rider) then return true end
		addr, key, passed = rider, W.Key(rider), true
		if not key or key == W.myKey or key == from then return true end
	end
	local row = callerOf(key, t)
	local calls = row and (passed and row.named or row.calls) -- (what others pass on under a name leaves that player's own calls alone)
	if row and left(calls, t, K.CALLS) <= 0 then return true end
	if not row or left(looks, t, K.LOOKS) <= 0 then
		Mod.stats.full = Mod.stats.full + 1
		return true, on and "public" or nil
	end
	calls[#calls + 1], looks[#looks + 1] = t, t
	Mod.stats.heard = Mod.stats.heard + 1
	c.on = on
	local nth = c.id .. c.try
	if c.ten == "+" and not row.passed[nth] and (not on or W.Mod("Net.ChannelSlots").few(on, key)) then
		row.passed[nth] = true
		passOn(addr, key, c)
	end
	if b.state ~= "open" or not W.GoesTo(b.dest, c.place) or B.askerBooked(key) then return true end
	if row.said[c.id] == B.signature(b) then return true end -- (they have it)
	local free = (b.ahead or 0) == 0 and (b.queue or 0) == 0 and b.seats ~= 0
	local asked = passed or not on -- (by whisper: somebody chose me, by name or as one of the best)
	if not asked and not (free and b.guildHouse and W.InMyGuild(addr)) then
		if not free and c.try < 2 or turnOf(key, c.place, b, free) > K.TOP[c.try] then
			Mod.stats.silent = Mod.stats.silent + 1
			return true
		end
	end
	if offer(addr, key, row, c, b) then return true end
	Mod.stats.full = Mod.stats.full + 1
	return true, on and "public" or nil
end

function Mod.reset() -- (tests)
	callers, nCallers, senders, nSenders, offered, passes, looks = {}, 0, {}, 0, {}, {}, {}
	Mod.stats = { heard = 0, offers = 0, silent = 0, passed = 0, full = 0 }
	Mod.calls = {}
end

---------------------------------------------------------------------------
-- The caller for a test in the real game. Off in every build: it needs a marked test install (W.IsTestBuild) AND the switch below, which
-- nothing in Wuber ever sets. start(place) calls out as a later rider will and notes what comes back; it asks nobody for a ride.
---------------------------------------------------------------------------
W.CALL_TEST = false

local T = { TRIES = 3, AGAIN = 1.25, LATE = 1.5, ASK = 2, OVER = 15 } -- s between tries without an offer, s without a name before known drivers are whispered to, how many, s a call lasts
Mod.T = T
local run -- the call under way: { place, id, at, tries, last, name, offers, first, by = { key -> true } }
Mod.calls = {} -- the calls of this session, oldest first: the same rows

function Mod.on() return W.CALL_TEST == true and W.IsTestBuild() == true end
-- (Net.ChannelSlots maySend: a rider's question goes on the channel only as one of its own or as this one, and none of its own meanwhile)
function Mod.callsNow() return run ~= nil end
function Mod.callOut() return run ~= nil and run.out == true end

local function far()
	local C, l = W.Mod("Net.Channels"), tostring(W.CHANNEL):lower()
	return not W.OnNetwork() or l ~= C.Name(1):lower() and l ~= C.Name(2):lower()
end

local function fields(c, try, ten)
	local q = B.qArgs("")
	for i = 1, 11 do q[i] = q[i] or "" end
	q[4], q[5], q[6], q[8], q[10], q[11] = W.PlaceMatch(c.place), "w", tostring(try), c.id, ten, "1"
	return q
end

local function askKnown(c)
	c.known = true
	local list, n = {}, 0
	for _, e in ipairs(W.KnownDrivers()) do
		if (e.fav or e.seen) and (e.addr or e.name) and not BaseMod.away(e.key, now()) then list[#list + 1] = e end
	end
	table.sort(list, function(a, b)
		if (a.fav == true) ~= (b.fav == true) then return a.fav == true end
		if (a.seen or 0) ~= (b.seen or 0) then return (a.seen or 0) > (b.seen or 0) end
		return a.key < b.key
	end)
	for i = 1, math.min(#list, T.ASK) do
		if W.SendTo(list[i].addr or list[i].name, "Q", unpack(fields(c, math.max(1, c.tries), "+"), 1, 11)) then n = n + 1 end
	end
	c.whispered = n
end

local function step(c)
	if run ~= c then return end
	local t = now()
	if t - c.at >= T.OVER or not Mod.on() then
		run = nil
		W.Log("call.over", c.first and "answered" or "nobody", nil, c.offers)
		return
	end
	W.After(0.25, function() step(c) end)
	if not c.known and t - c.at >= T.LATE and far() then askKnown(c) end
	if c.tries >= T.TRIES or c.offers > 0 or c.last and t - c.last < T.AGAIN or not W.OnNetwork() then return end
	c.out = true
	local fine, sent = pcall(W.SendChannel, "Q", unpack(fields(c, c.tries + 1, far() and "+" or ""), 1, 11))
	c.out = nil
	if fine and sent then
		c.tries, c.last, c.sent, c.name = c.tries + 1, t, c.sent or t - c.at, W.CHANNEL
		W.Log("call.sent", "try-" .. c.tries, nil, c.sent)
	end
end

-- Calls out for this place. Returns the row that fills as the answers come, or nil and why.
function Mod.start(place)
	if not Mod.on() then return nil, "off" end
	place = W.Str(place)
	if not place or place == "" then return nil, "place" end
	if run or B.beaconFor(nil) then return nil, run and "calling-now" or "driving" end
	local CS = W.Mod("Net.ChannelSlots")
	run = { place = place, id = CS.coldId(), at = now(), tries = 0, offers = 0, by = {} }
	Mod.calls[#Mod.calls + 1] = run
	CS.quick() -- (the channel name joined now, not at the next second)
	step(run)
	return run
end

-- The calls of this session that are over, and how many of them had an offer within s seconds (5).
function Mod.tally(s)
	local all, good = 0, 0
	for _, c in ipairs(Mod.calls) do
		if c ~= run then all, good = all + 1, good + (c.first and c.first <= (s or 5) and 1 or 0) end
	end
	return all, good
end

-- Net.Inbox: a driver's D by whisper. An offer when it is for this place and today's questions did not ask that driver meanwhile.
function Mod.offer(key)
	local c, d = run, W.drivers[key]
	if not c or c.by[key] or not d or d.told or not d.dest or not W.GoesTo(d.dest, c.place) or (BaseMod.fb.qAt[key] or -1e9) >= c.at then return end
	c.by[key], c.offers, c.first = true, c.offers + 1, c.first or now() - c.at
	W.Log("call.offer", "came", key, now() - c.at)
end
