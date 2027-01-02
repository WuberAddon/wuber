-- Module: Drive.Queue
-- Purpose: Riders and their states (was Drive_Queue.lua).
-- API: W.Drive, DR.customers, DR.units, DR.ignored, DR.helpers, DR.session, DR.requestFilters, DR.RANK,
--   DR.Rank, DR.LEAD_TTL, DR.QUEUE_TTL, DR.WAIT_TTL, DR.CAST_TTL, DR.AWAY_AFTER, DR.ResolveKey,
--   DR.Find, DR.CleanName, DR.Create, DR.SetState, DR.Remove, DR.Sorted, DR.Count, DR.Due,
--   DR.NeverRider, DR.WuberLine, DR.Classify, DR.Wanted, DR.ResetRide, DR.Lead, DR.Request, DR.Invite,
--   DR.ClickInvites (r30: whisper invites off, a queued rider's row click invites when the timer would),
--   DR.SetPriority, DR.MarkPaid, DR.NotRider, DR.Market, DR.PublicLine, DR.Busy, DR.LeaderOf,
--   DR.CanInvite, DR.LeadTarget, DR.HandLead, DR.LeadFix, DR.NextWaiting, DR.PumpInvites, DR.owing, DR.OWING_GRACE, DR.recentLeft, DR.LEFT_KEEP (riders who left in the last 120 s: a late PAID still counts),
--   DR.leftEarly, DR.LEFT_EARLY_KEEP (riders who left or declined before the summon: a Block row for 30 minutes),
--   DR.STOP_KEEP, DR.StopWaiting, DR.StopBack, DR.StopSave, DR.StopLoad, DR.StayedNext (3.0.3: the driver pressed Stop: who only waits goes, who has paid stays),
--   DR.DecidesNonPayer, DR.PaidRow, DR.LeftOwing, DR.OwingTick, DR.SyncRoster, DR.LockPrice, DR.AppDeal, DR.OFFER_GAP, DR.offerRefused, DR.Apply, DR.QueueTick,
--   DR.PLACE_SETTLE, DR.BACK_AFTER, DR.MOVED_TTL, DR.moved, DR.ServedPlaces, DR.PlaceOK, DR.WhyNoInvite, DR.PlaceStale, DR.PlaceSweep,
--   DR.Travelling (a request's place; riders for a place the driver left), DR.AskedFor,
--   DR.AskOK (a request naming a place we don't serve is a lead, never invited),
--   DR.WantsElsewhere (3.0.0: the place a rider on the list has named since, where we do not go: no summon is offered for them),
--   DR.DEAL_KEEP, DR.AgreedPrice (accept lower price: a public asker's own price, kept on their record),
--   DR.FareFor (2.9.15: what a player is charged when they ask now, for the whisper back),
--   DR.KeepEarly, DR.EarlyPaid, DR.TakeEarly, DR.GaveBack (3.0.0: gold paid before a summon that never brought them, W.db.drive.paidEarly),
--   DR.SamePlace (2.9.2 A1: same place, or a town and the zone it stands in),
--   DR.missed, DR.MISS_KEEP, DR.MISS_HOLD, DR.InviteHeld (2.9.6: two of Wuber's own invites unanswered: a lead for ten minutes),
--   DR.AGAIN, DR.cameNot, DR.CameNot, DR.AskLater, DR.InvitedSeats, DR.SeatLost, DR.StillGrouped (4.2.1: riders who book again and again and never join
--   wait behind the others; the seats that open invites keep; who is in line again),
--   DR.CREW_ASKS (2.9.8: riders a minute that one crew window hears and this one invites by itself),
--   DR.AskOrder, DR.Later, DR.CREW_INVITES, DR.CREW_TURN (3.0.0: riders who asked you themselves come first; how often one the crew
--   heard is invited; after how many seconds behind them one gets a turn),
--   DR.HeldForPrice, DR.FareHeard (3.0.0: a lead who offered less than the ride costs hears the price before any invite),
--   DR.LedByOther (3.0.0: who leads the group while nobody of us can invite),
--   DR.FriendAway (3.0.0: who came along with a rider and is far away, for the big button to offer),
--   DR.AnswerZero (3.0.0: a whisper "for 0g" from before the game had the guild list)
-- Internals: (none)
-- Uses: Drive.Careful, Drive.AutoReply
-- Later: Drive.Trade (DR.JustTraded, DR.GiftTrade), Drive.Service
--   (DR.SendConfig, DR.Summoners: a Warlock who left a typed place), Drive.Chat (DR.PlacesText),
--   Drive.Book (DR.ServeHold: a held rider's request is a lead, never queued by itself; DR.GiftSettle: a gift that can no longer be taken back; DR.GiftPaid: gold for a ride given away),
--   Drive.Log (DR.CountRide: the lifetime count of a fare paid just after the rider left), Drive.Leads (RaidJoinSound)
-- Events: listens On CHAT_MSG_WHISPER, On CHAT_MSG_CHANNEL, On CHAT_MSG_SAY, On CHAT_MSG_YELL, On
--   CHAT_MSG_SYSTEM, On GROUP_ROSTER_UPDATE, On GROUP_JOINED, On GROUP_LEFT, On PARTY_LEADER_CHANGED,
--   On PARTY_INVITE_REQUEST; fires DRIVE_MODE, DRIVE_PAID, DRIVE_BACK, DRIVE_RAID, DRIVE_REMOVED, DRIVE_REQUEST, DRIVE_STATE,
--   DRIVE_STATIONS, SETTINGS, DRIVE_RITUAL (2.3.0: name, phase c|h|s|f|t, data, from the CAST, HELP
--   (field 2: a helper without Wuber), END and GR facts)
-- Standalone: no
-- Test: tests/drive/queue_test.lua
-- From: Drive_Queue.lua 1-1123 (Wuber 2.2.1)
--
-- Drive_Queue: the riders and what happens to them (Ritual Rides' Queue.lua).
--
--   lead       wrote something that is not a clear request (listed, never invited unasked)
--   queued     asked for a summon; waits for a free place in the group
--   invited    the invite is out
--   joined     in the group, not here yet: ready to be summoned
--   summoning  a crew Warlock is casting the ritual for them
--   waiting    the ritual is done: they have the summon window (Wuber stage "portal")
--   arrived    stands next to us; pays now
--   paid       the price is in (2.3.0: a 2.3.0 app rider who paid by trade before arriving keeps
--              their state, c.prepaid, and is still summoned; paid once here)
--   done       thanked (and, with "kick", about to be removed)
--
-- The group says who joined, who left and who stands here; the other steps come from facts
-- (DR.Apply) that each crew window tells the others.

local _, W = ...
local Mod = W.Module("Drive.Queue", { "Drive.Careful", "Drive.AutoReply" })
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str = W.Plain, W.Str

DR.customers = DR.customers or {}
DR.units = DR.units or {}
DR.ignored = DR.ignored or {}
DR.helpers = DR.helpers or {}
DR.session = DR.session or { rides = 0, copper = 0 }
DR.requestFilters = DR.requestFilters or {} -- fn(name, source, msg) -> true to refuse
local function lastRideFilter(_, source)
	return source ~= "manual" and DR.LastRide and DR.LastRide()
end
table.insert(DR.requestFilters, lastRideFilter)

local RANK = { lead = 1, queued = 2, invited = 3, joined = 4, summoning = 5, waiting = 6, arrived = 7, paid = 8, done = 9 }
DR.RANK = RANK
function DR.Rank(state) return RANK[state] or 0 end

local order = 0
local crewAt, crewSince = 0, 0 -- (DR.CREW_TURN) the last invite on the crew's word, and how many since a rider came on one

DR.LEAD_TTL = 60
DR.QUEUE_TTL = 900
DR.OFFER_GAP = 900 -- an app offer from a rider that was not taken: every further app offer from them is refused for this long
DR.offerRefused = {} -- rider key -> GetTime() of the refusal (memory only; pruned in DR.QueueTick)
DR.WAIT_TTL = 130
DR.CAST_TTL = 330
DR.AWAY_AFTER = 240
DR.OFFLINE_GRACE = 60
local MAX_LEADS = 6
-- (accept lower price) a deal not taken up as a ride within this many seconds is forgotten
DR.DEAL_KEEP = 900

-- (accept lower price) the deal of the public line being handled now: { key, price, place }
local dealNow = nil

-- The price agreed with this rider (copper) while it is lower than the driver's own price now, else nil.
-- c.agreed is what they offered in public chat and the driver's lowest price allowed; c.agreedFor its place.
function DR.AgreedPrice(c)
	if type(c) ~= "table" then return nil end
	local ap = tonumber(c.agreedPrice)
	if ap and ap == ap and ap > 0 then
		return math.max(W.MIN_PRICE_HEARD or 5000, math.floor(ap))
	end
	local a = tonumber(c.agreed)
	if not a or a ~= a then return nil end
	local mine = DR.PriceFor and DR.PriceFor(c.agreedFor) or tonumber(DR.char().price) or 0
	if DR.EffectivePrice then mine = math.min(mine, DR.EffectivePrice()) end -- (WUBER HOUR: never more than the hour's fare)
	a = math.max(W.MIN_PRICE_HEARD or 5000, math.floor(a))
	if a >= mine then return nil end
	return a
end

-- Another window of my crew with Wuber leads the group.
local function crewLeads()
	local k = DR.LeaderOf()
	return k ~= nil and DR.TrustKey(k) and DR.peers[k] ~= nil
end

-- The fare of a new ride for c: the deal heard just now (the first accepted price wins), else a deal kept on the
-- record, else the driver's effective price.
local function rideFare(c)
	if c.crewRide or c.guildHouse then return 0 end
	if dealNow and c and dealNow.key == c.key and not c.agreed then
		c.agreed, c.agreedFor, c.agreedAt = dealNow.price, dealNow.place, GetTime()
	end
	-- (regulars, off unless set) a returning rider's lower price is kept like a deal: the first price set wins
	-- (2.9.13) by the rule of the crew window that takes the riders: the others hear the fare from it
	if c and not c.agreed and DR.RegularPrice and not crewLeads() then
		local reg = DR.RegularPrice(c.name, c.forPlace or c.askedFor)
		if reg then c.agreed, c.agreedFor, c.agreedAt = reg, c.forPlace or c.askedFor, GetTime() end
	end
	return DR.AgreedPrice(c) or (DR.EffectivePrice and DR.EffectivePrice()) or DR.char().price
end

-- (2.9.15) The fare the whisper back told this player (Drive.AutoReply, DR.ToldFare) and its place, while we take riders for that
-- place: not after we moved, whatever they say.
local function toldHere(key, place)
	if not DR.ToldFare then return nil end
	local fare, at = DR.ToldFare(key, place)
	if not fare then return nil end
	for _, p in ipairs(DR.ServedPlaces() or { at }) do if DR.SamePlace(at, p) then return fare, at end end
	return nil
end

-- (3.0.0) Nobody is invited at more than they offered before they heard the price. c.lowOffer: the most this lead is known to go
-- along with, kept when they named less than the ride costs and the driver takes no lower price (DR.OfferVerdict's "tell").
-- DR.HeldForPrice(c): what the ride costs them, while it is more than that; nil otherwise. DR.FareHeard(c): they were told.
function DR.HeldForPrice(c)
	local most = type(c) == "table" and c.state == "lead" and tonumber(c.lowOffer) or nil
	if not most or c.crewRide then return nil end
	local fare = DR.EffectivePrice and DR.EffectivePrice() or DR.char().price
	local own = DR.AgreedPrice(c) or (DR.RegularPrice and DR.RegularPrice(c.name, c.forPlace or c.askedFor))
	if own then fare = math.min(fare, own) end
	fare = math.min(fare, toldHere(c.key, c.forPlace or c.askedFor) or fare)
	return most < fare and fare or nil
end
function DR.FareHeard(c)
	local fare = DR.HeldForPrice(c)
	if fare then c.lowOffer = fare end
end
-- The next click of the big button whispers this lead the price (DR.Pending).
local function tellFare(c)
	if not c or c.state ~= "lead" then return end
	c.wantsPrice, c.priceTold, c.heardBy = true, nil, W.myKey
	DR.Changed()
end

-- (2.9.15) They are asked for no more than the whisper back told them. When theirs is more by now, the told one becomes their deal.
local function keepTold(c, place)
	if c.crewRide or c.gifted or DR.relayFare then return end -- (relayFare: the window they asked names it)
	local fare, at = toldHere(c.key, place)
	if not fare or fare >= (c.price or 0) then return end
	c.agreed, c.agreedFor, c.agreedAt, c.price = fare, at, GetTime(), fare
	if c.agreedPrice then c.agreedPrice = fare end
end

local function dropDeal(c)
	if c then c.agreed, c.agreedFor, c.agreedAt = nil, nil, nil end
end

local function o() return DR.opts() end
-- selling summons now (raid mode has no riders, invites or whispers of this kind)
local function open() return DR.Selling and DR.Selling() or false end
local function myKey() return W.myKey end

---------------------------------------------------------------------------
-- Finding and making riders
---------------------------------------------------------------------------

-- The key of a player as some event spelled the name: exact, or the one group member or
-- rider whose name it starts (or is started by).
function DR.ResolveKey(name)
	local k = W.Key(name)
	if not k then return nil end
	if k == myKey() or DR.customers[k] or DR.units[k] then return k end
	local found, many = nil, false
	local function scan(t)
		for key in pairs(t) do
			if key ~= found and (key:sub(1, #k + 1) == k .. " " or k:sub(1, #key + 1) == key .. " ") then
				if found then many = true end
				found = key
			end
		end
	end
	scan(DR.units)
	scan(DR.customers)
	if found and not many then return found end
	return k
end

function DR.Find(name)
	local k = DR.ResolveKey(name)
	return k and DR.customers[k] or nil, k
end

-- A player's name as invites and whispers take it: "First Surname" (a "-Realm" after both
-- parts is dropped: on Forever the realm is a server node, and the name alone reaches them).
function DR.CleanName(name)
	name = str(name)
	if not name then return nil end
	local person = name:match("^(%S+ %S+)%-.+$")
	if person then return person end
	-- a one-part name (or "First-Surname") with a realm tail (W.IsRealmTail: 
	-- "Dan-CAMWOWEU4Realm7PvE" too): the realm goes; "Jean-Luc Picard" stays whole
	local base, tail = name:match("^(.-)%-([^%-]+)$")
	if base and base ~= "" and W.IsRealmTail(tail) then return base end
	return name
end

-- (v2.4) sender GUID (chat arg 12) kept in memory on c.guid (never saved, shown or sent) so another spelling matches GUID first.
local hearing, hearingKey

local function realGuid(v)
	v = str(v)
	return v and v:find("^Player%-") and v or nil
end

function DR.KeyOfGuid(guid)
	if not guid then return nil end
	for k, c in pairs(DR.customers) do
		if c.guid == guid then return k end
	end
	return nil
end

-- Key and name of the sender: a GUID hit keeps the record's existing key and name spelling until DR.SyncRoster refreshes it.
local function heardKey(sender)
	local k = hearing and DR.KeyOfGuid(hearing)
	if k then return k, DR.customers[k].name or sender end
	return W.Key(sender), sender
end

DR.leftEarly = DR.leftEarly or {}
DR.LEFT_EARLY_KEEP = 1800
-- (2.7.0) [key] = when a ride of theirs was last finished (landed, paid or done), memory only: no hold after that
-- (rows older than DR.LEFT_EARLY_KEEP go when the next one is written, DR.SetState)
DR.finished = DR.finished or {}
-- (3.0.0) Who left the group or declined the invite once and asks again, in the app or by whisper, is a rider again: it may have been a slip.
-- A second time within DR.LEFT_EARLY_KEEP waits as before, and so does a line in a public chat. [key] = when that was, memory only.
DR.slipped = DR.slipped or {}
local function slip(k)
	local e, at = DR.leftEarly[k], DR.slipped[k]
	return e ~= nil and (e.why == "left" or e.why == "declined") and not (at and GetTime() - at <= DR.LEFT_EARLY_KEEP)
end
-- (whom the driver threw out by hand did not slip: the game's own function, however it was reached)
local Party = rawget(_G, "C_PartyInfo")
if type(hooksecurefunc) == "function" and type(Party) == "table" and type(Party.UninviteUnit) == "function" then
	hooksecurefunc(Party, "UninviteUnit", function(who)
		who = W.Str(who)
		local k = who and W.Key(W.CleanName(who))
		if k then DR.slipped[k] = GetTime() end
	end)
end
-- (3.0.0) [key] = when a rider cancelled with my invite still open at theirs. The box stays on their screen for a minute: a yes to it
-- in that time is no ride (DR.SyncRoster), unless they ask again or the driver invites them once more.
DR.lateYes = DR.lateYes or {}
DR.LATE_YES = 60
if type(hooksecurefunc) == "function" and type(Party) == "table" and type(Party.InviteUnit) == "function" then
	hooksecurefunc(Party, "InviteUnit", function(who)
		who = W.Str(who)
		local k = who and W.Key(W.CleanName(who))
		if k then DR.lateYes[k] = nil end
	end)
end
local function leftEarly(k)
	local e = k and DR.leftEarly and DR.leftEarly[k]
	if not e then return false end
	-- someone invited by hand who never asked: the Block row stays, their own first request is not held
	if GetTime() - (e.at or 0) <= DR.LEFT_EARLY_KEEP then return e.asked ~= false end
	DR.leftEarly[k] = nil
	return false
end

-- (2.9.6) invites Wuber sent by itself that ran out unanswered: [key] = { at = the last one, till }, memory only. The second
-- within DR.MISS_KEEP seconds holds that player off such invites for DR.MISS_HOLD: they stay listed as a lead, and the
-- driver's own invite (or their joining the group) ends it.
DR.missed = DR.missed or {}
DR.MISS_KEEP, DR.MISS_HOLD = 1800, 600
function DR.InviteHeld(k)
	local e = k and DR.missed[k]
	return e ~= nil and e.till ~= nil and GetTime() < e.till
end

local function noteMissed(c)
	if not c.autoInvited or c.crewRide or not c.key then return end
	local now, e = GetTime(), DR.missed[c.key]
	local again = e ~= nil and now - e.at <= DR.MISS_KEEP
	DR.missed[c.key] = { at = now, till = again and now + DR.MISS_HOLD or nil }
end

-- (4.2.1) Riders who book again and again and never join wait behind the others.
DR.AGAIN = { AFTER = 4, LATER = 6, KEEP = 1800, HOLD = 120, MOST = 900, WAITED = 120, LEFT = 4, SEAT = 20, SLOW = 45, MANY = 3, SPAN = 300,
	BOX = 60, GROUPED = 2, FRIEND = 60, ANSWER = 1.5 }
DR.cameNot = DR.cameNot or {}
local ranOut = {} -- (4.2.1) the invites that ended with nobody joining
-- (4.2.1) What is remembered of this rider, or nil.
local function askedOften(k)
	local e = k and DR.cameNot[k]
	return e and GetTime() - e.at <= DR.AGAIN.KEEP and e or nil
end
-- (4.2.1) Whether this rider waits behind the others now.
local function waitsBehind(k)
	local e = askedOften(k)
	return e ~= nil and e.n >= DR.AGAIN.AFTER
end
-- (4.2.1) Whether this rider's next request hears "later" now.
function DR.AskLater(k)
	local e = askedOften(k)
	return e ~= nil and e.till ~= nil and GetTime() < e.till
end
-- (4.2.1) A rider's ride has ended, and they never joined. late: their app says that the ride ran out of time.
function DR.CameNot(c, late)
	if not c.key or c.crewRide or DR.units[c.key] then return end
	local A, now = DR.AGAIN, GetTime()
	if c.state == "invited" then
		if not c.autoInvited or c.noSeat and not c.seatBack then return end
		if not c.turnedKey then ranOut[#ranOut + 1] = now end
	elseif c.state == "lead" then
		if not (c.busy and c.autoInvited) then return end
	elseif c.state ~= "queued" or late or c.seatBack or now - (c.at or now) >= A.WAITED and not DR.StillGrouped(c) then
		return
	end
	if not c.wuberRide then return end
	local e = askedOften(c.key) or { n = 0 }
	e.n, e.at = e.n + 1, now
	if e.n >= A.LATER then e.till = now + math.min(A.HOLD * 2 ^ math.min(e.n - A.LATER, 10), A.MOST) end
	DR.cameNot[c.key] = e
	W.Log("ask.ended", "before-they-joined", c.key, e.n)
end

-- (4.2.1) A rider who sits in another group when their turn comes. saidGrouped and inDoubt are memory only.
local saidGrouped, inDoubt = {}, nil
local function firstMinute(k)
	local e = k and saidGrouped[k]
	return e ~= nil and GetTime() - e.since < DR.AGAIN.FRIEND
end
local function noteGrouped(k)
	local e, now = saidGrouped[k], GetTime()
	if not e or now - e.at > DR.AGAIN.KEEP then
		e = { n = 0, since = now }
		saidGrouped[k] = e
	end
	e.n, e.at = e.n + 1, now
	if e.n ~= DR.AGAIN.GROUPED then return end
	if firstMinute(k) and not (firstMinute(inDoubt) and DR.customers[inDoubt]) then inDoubt = k end
	DR.Changed()
end
-- (4.2.1) Their own Wuber says that they have left that group (Drive.Net onAgain).
local function saidLeft(k)
	local e = saidGrouped[k]
	if not e or e.left then return end
	e.n, e.left = math.min(e.n, DR.AGAIN.GROUPED - 1), true
	DR.Changed()
end
-- (4.2.1) Whether this rider still sits in another group, and no invite of mine is open at them.
function DR.StillGrouped(c)
	local A, e = DR.AGAIN, c.key and saidGrouped[c.key]
	if not e or e.n < A.GROUPED or c.stayed or (c.paid or 0) > 0 or DR.units[c.key] or c.key == inDoubt and firstMinute(inDoubt) then return false end
	return c.state == "queued" or c.state == "invited" and c.autoInvited == true and (c.turnedKey ~= nil or GetTime() - (c.lastInvite or 0) < A.ANSWER)
end

-- (4.2.1) How many seats my open invites keep.
function DR.InvitedSeats()
	local A, now, n = DR.AGAIN, GetTime(), 0
	while ranOut[1] and now - ranOut[1] > A.SPAN do table.remove(ranOut, 1) end
	local none = #ranOut
	for _, c in pairs(DR.customers) do
		if c.state == "invited" and not c.turnedKey and now - (c.invitedAt or c.at or now) >= A.SLOW then none = none + 1 end
	end
	for _, c in pairs(DR.customers) do
		if c.state == "invited" and not DR.StillGrouped(c) and (not c.autoInvited or c.stayed or (c.paid or 0) > 0 or not (c.asksAgain or none >= A.MANY)
			or now - (c.invitedAt or c.at or now) < (c.seatBack and not c.asksAgain and A.SLOW or A.SEAT)) then n = n + 1 end
	end
	return n
end

-- (4.2.1) A rider whose invite found the party full is in line again: at their old place, with their fare, once in a ride (c.seatBack). c.noSeat: the party
-- was full while the invite was open. said: the game itself says that the group is full. Returns whether they are in line again.
local function noSeat(c)
	return c.state == "invited" and not c.turnedKey and not DR.InRaid() and DR.GroupSize() >= 5
end
function DR.SeatLost(c, said)
	if c.state ~= "invited" or not said and (c.seatBack or not open() or not (c.noSeat or noSeat(c))) then return false end
	if said then c.lastInvite = nil else W.Log("invite.failed", "somebody-else-has-the-seat", c.key) end
	c.invitedAt, c.noSeat, c.seatBack, c.lineAgain = nil, nil, true, true
	DR.SetState(c, "queued")
	if DR.IsLeader() then DR.Send("ASK", c.name, "queued", c.station, c.price) end
	return true
end

local stopped = {} -- (3.0.3) [key] = { c, at }: turned away by my Stop with the invite still open (DR.StopWaiting)
local function create(name, state, source, booked)
	name = DR.CleanName(name)
	local k = W.Key(name)
	if not k then return nil end
	order = order + 1
	local c = {
		key = k, name = name, state = state, source = source, order = order, at = GetTime(),
		paid = 0, price = DR.char().price, tries = 0,
		guid = (hearing and k == hearingKey) and hearing or nil, -- the sender's own record only, never one made for somebody else meanwhile
		booked = booked, -- (3.0.0) through Wuber: only such a ride can be a guild ride on the house (DR.GuildHouseBooked)
	}
	c.price = rideFare(c)
	if state == "joined" then keepTold(c) end
	DR.customers[k], stopped[k] = c, nil
	if state ~= "lead" and DR.leftEarly then DR.leftEarly[k] = nil end -- back as a rider: the old row goes
	if state == "joined" then DR.missed[k], DR.cameNot[k], saidGrouped[k] = nil, nil, nil end
	W.Log("ride." .. state, source, k, c.price)
	W.Fire("DRIVE_STATE", c, nil)
	DR.Changed()
	return c
end
DR.Create = create

function DR.SetState(c, state)
	if not c or c.state == state then return end
	local was = c.state
	c.state = state
	c.at = GetTime()
	c.offlineAt = nil
	if state ~= "lead" and c.key and DR.leftEarly then DR.leftEarly[c.key] = nil end
	if state == "joined" and c.key then DR.missed[c.key], DR.cameNot[c.key], saidGrouped[c.key] = nil, nil, nil end
	if state == "joined" and (c.crewOnly or c.asksAgain) then crewSince = 0 end
	-- the driver at work: summoning, waiting, landing or finishing a ride is the driver's doing (AU24-01)
	if state == "summoning" or state == "waiting" or state == "arrived" or state == "paid" or state == "done" then
		DR.driverActAt = c.at
	end
	if (state == "arrived" or state == "paid" or state == "done") and c.key then
		-- (long session) a finished ride is only read for DR.LEFT_EARLY_KEEP (noteLeftEarly): older rows go here, so a long
		-- shift keeps no row for every rider it ever drove
		for key, at in pairs(DR.finished) do
			if c.at - (at or 0) > DR.LEFT_EARLY_KEEP then DR.finished[key] = nil end
		end
		DR.finished[c.key] = c.at
	end
	-- (3.0.0) They left with a summon on their screen, came back, and this one has brought them and is paid: nothing is left to decide
	-- about them. What they did take before and never paid stays.
	local u = state == "paid" and (c.tries or 0) > 0 and not c.walked and DR.leftUnpaid[c.key]
	if u and u.c and u.c ~= c and u.c.state ~= "arrived" and not u.c.summonAccepted then DR.leftUnpaid[c.key] = nil end
	W.Log("ride." .. state, "was-" .. was, c.key, state == "summoning" and c.caster and "@" .. c.caster or state == "invited" and (c.autoInvited and "by-itself" or "click-or-crew")
		or state == "arrived" and (c.walked and "came-without-my-summon" or DR.Due(c)) or state == "paid" and (c.paid or 0) or state == "joined" and c.price or nil)
	W.Fire("DRIVE_STATE", c, was)
	DR.Changed()
end

local function crewHere()
	for k in pairs(DR.units) do
		if DR.TrustKey(k) and DR.peers[k] then return true end
	end
	return false
end

local TOLD = { timeout = true, expired = true, declined = true, missing = true, left = true }

-- (H24-13) riders who just left the group: [key] = { c, at }, kept DR.LEFT_KEEP seconds so a late PAID counts
DR.recentLeft = DR.recentLeft or {}
DR.LEFT_KEEP = 120
-- (H24-12) END and HELP of a summon are still counted this long after it ended (or, for END, after its CAST)
local LATE_END, LATE_HELP = 120, 20

-- (2.9.13) A rider who paid early and left before their summon is still owed it: W.db.drive.paidEarly[key] = { paid, at, by = who has
-- the gold }. Back within PAID_EARLY seconds, their next row has that gold on it, once: it is taken off the book as it goes on the row.
-- (3.0.0) So is one with a Wuber ride, also when they call it off (until 2.9 they could ask for a raincheck instead), and one who had
-- paid a part.
local PAID_EARLY = 1800

-- quiet: the caller says it
local function keepEarly(c, quiet)
	-- (3.0.0) also while a summon is on its way, until they accept it
	if not c.prepaid and c.gifted or RANK[c.state] < RANK.joined or RANK[c.state] >= RANK.arrived or c.summonAccepted
		or DR.SummonSeen(c) == "accepted" or (c.paid or 0) <= 0 then return false end
	local book, t = DR.db.paidEarly or {}, time()
	for k, e in pairs(book) do if t - (e.at or 0) > PAID_EARLY then book[k] = nil end end
	book[c.key] = { paid = c.paid, at = t, by = c.cashier }
	DR.db.paidEarly = book
	W.Log("pay.kept", "left-before-the-summon", c.key, c.paid)
	if quiet then return true end
	W.Print(W.ShowName(c.name, "rider", "as") .. " " .. W.L["left the group before the summon"] .. " · " .. W.L["paid"] .. " " .. W.Money(c.paid))
	return true
end
DR.KeepEarly = keepEarly

-- The gold noted for this player that still counts, or 0. promise: their Wuber is told so now, so it counts for half an hour from here.
function DR.EarlyPaid(key, promise)
	local e = key and (DR.db or {}).paidEarly and DR.db.paidEarly[key]
	if not e or time() - (e.at or 0) > PAID_EARLY then return 0 end
	if promise then e.at = time() end
	return e.paid or 0
end

-- This much gold went back to a player: that much less is owed to them, in every window of the crew.
-- traded: by a trade just now, so it may also be the gold on their row, of a ride that is not paid and over.
function DR.GaveBack(key, copper, traded)
	local c = traded and DR.customers[key]
	if DR.EarlyPaid(key) > 0 or c and (c.paid or 0) > 0 or crewHere() then DR.Do("BACK", key, copper, traded and "t" or nil) end
end

local function takeEarly(c)
	local e = DR.db.paidEarly and DR.db.paidEarly[c.key]
	if not e or c.gifted or (c.paid or 0) > 0 or (c.tries or 0) > 0 then return end
	DR.db.paidEarly[c.key] = nil
	if time() - (e.at or 0) > PAID_EARLY then return end
	c.paid, c.cashier = e.paid, c.cashier or e.by
	W.Log("pay.came", "paid-before-they-left-and-came-back", c.key, e.paid)
	if DR.Due(c) <= 0 then c.prepaid, c.greeted = true, true end
	if W.InGroup() then DR.SendState(c) end -- (3.0.0: a crew window that was not there when they paid)
	DR.Changed()
end
DR.TakeEarly = takeEarly

-- (3.0.0) A rider who lost the connection for DR.OFFLINE_GRACE is off the list, and still in the group: their row is kept, and is
-- theirs again when they are back. [key] = { c, early = their gold went on the book, took = they had taken my summon }
local lostLine = {}
local function lineLost(c)
	local took = (c.tries or 0) > 0 and (c.summonAccepted or DR.SummonTaken(c.key)) or nil
	DR.ignored[c.key] = "offline" -- (a /reload forgets this one: Drive.Core)
	DR.Remove(c, "missing")
	lostLine[c.key] = { c = c, early = (c.paid or 0) > 0 and DR.EarlyPaid(c.key) > 0, took = took }
end
local function lineBack(key)
	local e = DR.ignored[key] == "offline" and not DR.customers[key] and not DR.db.blocklist[key] and lostLine[key]
	if not e or DR.Online(DR.units[key]) == false then return nil end
	local c = e.c
	lostLine[key], DR.ignored[key] = nil, nil
	if e.early then -- (what is left of it by now)
		c.paid = DR.EarlyPaid(key)
		DR.db.paidEarly[key] = nil
		if DR.Due(c) > 0 then c.prepaid = nil end
	end
	local now = GetTime()
	c.offlineAt, c.hereSince, c.awayAt, c.placeOffAt = nil, nil, nil, nil
	if c.state == "joined" then c.at, c.joinedAt = now, now end
	DR.customers[key] = c
	-- (how that cast ended was not heard meanwhile: a portal that is still up says so itself, CU)
	if c.state == "summoning" and not c.summonAccepted and not (DR.cast and W.Key(DR.cast.name or "") == key) then DR.SetState(c, "joined") end
	W.Log("ride.joined", "group", key, c.price)
	DR.Changed()
	return c
end
-- Off the list for a lost connection, and not back yet: what another window says of the ride waits until they are.
local function stillAway(key)
	return key ~= nil and DR.ignored[key] == "offline" and lostLine[key] ~= nil and DR.Online(DR.units[key]) == false
end

function DR.Remove(c, why)
	if not c then return end
	if DR.customers[c.key] == c then
		-- (3.0.0) a gift not told yet: they may have landed, so their Wuber hears that nothing is owed; else it never was one
		if c.giftHeld and not ((c.tries or 0) > 0 and (c.state == "arrived" or why == "left" or why == "missing") and DR.GiftSettle(c)) then DR.GiftUndo(c) end
		if why == "declined" or why == "timeout" or why == "rebook" or why == "expired" and c.busy then DR.CameNot(c) end
		W.Log("ride.gone", type(why) == "string" and (#why <= 24 and why:find("^%l[%l%-]*$") and why or "other") or "drop", c.key, c.state) -- (a crew window may say why)
		DR.customers[c.key] = nil
		-- (3.0.3) paid, kept at the Stop, and never came into the group: the gold counts for their next ride
		if c.stayed and RANK[c.state] < RANK.joined and (c.paid or 0) > 0 and not c.gifted and why ~= "drop" and why ~= "blocked" then
			DR.db.paidEarly = DR.db.paidEarly or {}
			DR.db.paidEarly[c.key] = { paid = c.paid, at = time(), by = c.cashier }
			W.Log("pay.kept", "never-took-the-invite", c.key, c.paid)
		end
		if why == "left" or why == "missing" then keepEarly(c) elseif why == "rebook" and c.state == "joined" then keepEarly(c, true) end
		if why == "left" then
			-- (H24-13) a PAID can come after the rider left: remember them a while so it still shows
			local now = GetTime()
			for k, e in pairs(DR.recentLeft) do
				if now - e.at > DR.LEFT_KEEP then DR.recentLeft[k] = nil end
			end
			DR.recentLeft[c.key] = { c = c, at = now }
		end
		-- a rider the leader listed in the crew windows (ASK) and never got: off theirs too, and so is one who whispered a crew
		-- window and was only listed here
		local heard = c.state == "lead" and c.source == "relay" and c.relayFrom == "whisper"
		if TOLD[why or ""] and (c.state == "queued" or c.state == "invited" or heard) and DR.IsLeader() and W.InGroup() then
			DR.Send("DROP", c.name)
		end
		W.Fire("DRIVE_REMOVED", c, why or "drop")
	end
	DR.Changed()
end

-- (3.0.0) Riders who asked you themselves (in Wuber, by whisper, in a chat this window reads) come first: c.crewOnly marks one
-- whom only another window of the crew has heard. It ends when they ask here; with their first invite ("invited") they have the
-- place they came at, and nobody who comes later takes it. They do not stand behind for ever: DR.CREW_TURN.
-- (4.2.1) c.asksAgain: a rider who books again and again and never joins stands behind in the same way.
function DR.Later(c) return (c.crewOnly == true or c.asksAgain == true) and c.state == "queued" end
function DR.AskOrder(a, b)
	local late = DR.Later(a)
	if late ~= DR.Later(b) then return not late end
	return a.order < b.order
end
local byOrder = DR.AskOrder

-- (3.0.3) The driver pressed Stop. Who only waits outside the group and has paid nothing goes at that click, in every window of the crew
-- (DROP with "stop"), and their Wuber hears that the driver closed (Drive.Net). Who has paid stays on the list and still gets the ride:
-- c.stayed, the only ones a closed window invites. An open invite cannot be taken back, and the game keeps it on the rider's screen for a
-- minute: whoever takes it by then has their row back, at its fare, and the ride is finished.
DR.STOP_KEEP = 70
local function hasPaid(c) return (c.paid or 0) > 0 or c.prepaid == true or DR.EarlyPaid(c.key) > 0 end
local function onlyWaits(c)
	return not DR.units[c.key] and not c.cameWith and (c.state == "queued" or c.state == "invited" or c.state == "lead" and c.busy and c.wuberRide ~= nil)
end
local function turnAway(c)
	if hasPaid(c) then c.stayed = true return end
	stopped[c.key] = { c = c, at = GetTime() } -- (not the invited alone: gold in a trade that is open at the click is a ride too)
	c.turnedKey = nil
	DR.Remove(c, "closed")
end
-- all: false after the Stop of a crew's Warlock who is not my own window: it closes the crew, and the invited riders keep their ride as ever
-- tell: the click was here, so the crew's other windows hear of each one
function DR.StopWaiting(all, tell)
	for _, c in ipairs(DR.Sorted()) do
		if onlyWaits(c) then
			if hasPaid(c) then c.stayed = true
			elseif all then
				if tell and W.InGroup() then DR.Send("DROP", c.name, "stop") end
				turnAway(c)
			end
		end
	end
end
-- The row of a rider who was turned away with my invite still open, for they took it after all (paid: or gave gold); or nil
local function stopBack(key, paid)
	local e = key and stopped[key]
	if not e then return nil end
	stopped[key] = nil
	if DR.customers[key] or GetTime() - e.at > DR.STOP_KEEP or DR.db.blocklist[key] then return nil end
	if not e.c then -- (kept over a /reload, DR.StopLoad)
		e.c = create(e.s.name, RANK[e.s.state] and e.s.state or "invited", e.s.source)
		if not e.c then return nil end
		for f, v in pairs(e.s) do if f ~= "key" and f ~= "order" and f ~= "stopAge" then e.c[f] = v end end
	end
	DR.customers[key] = e.c
	W.Log("ride.back", paid and "paid-as-i-stopped" or "took-the-invite-from-before-i-stopped", key)
	if paid then e.c.stayed, e.c.invitedAt = true, GetTime() DR.Changed() end
	return e.c
end
DR.StopBack = stopBack
-- Over a /reload (Drive.Core, DR.Snapshot): the rows of those turned away in the last DR.STOP_KEEP seconds, each as old as it is.
-- saved: a row as Drive.Core saves it. away: seconds without a window
function DR.StopSave(saved)
	local list, now = nil, GetTime()
	for _, e in pairs(stopped) do
		if now - e.at <= DR.STOP_KEEP then
			local s = e.s or saved(e.c)
			s.stopAge = now - e.at
			list = list or {}
			list[#list + 1] = s
		end
	end
	return list
end
function DR.StopLoad(list, away)
	for _, s in ipairs(type(list) == "table" and list or {}) do
		local key = type(s) == "table" and type(s.name) == "string" and W.Key(s.key)
		local age = (tonumber(type(s) == "table" and s.stopAge) or DR.STOP_KEEP) + math.max(0, tonumber(away) or 0)
		if key and age <= DR.STOP_KEEP and not DR.customers[key] then stopped[key] = { s = s, at = GetTime() - age } end
	end
end
local function mayServe(c) return open() or c.stayed == true and DR.Mode() ~= "raid" end

-- (3.0.0) They want it after all: asked again after calling off as the summon was on its way. The crew's windows hear it too.
local function stillWants(c)
	local told = c.cancelled == "app" and W.InGroup()
	c.cancelled = nil
	if told then DR.SendState(c) end
end

local function askedHere(c)
	if not DR.IsLeader() then
		-- (the leader's window took them for one the crew heard: told once that they asked here)
		if c.state == "queued" and c.source == "relay" and c.crewOnly == nil then
			c.crewOnly = false
			DR.Send("ASK", c.name, "", c.station, c.price)
		end
	elseif c.crewOnly then
		c.crewOnly = nil
		DR.Changed()
	end
end

-- Riders in the order they came, the waiting ones only the crew heard last.
function DR.Sorted()
	local list = {}
	for _, c in pairs(DR.customers) do list[#list + 1] = c end
	if #list > 1 then table.sort(list, byOrder) end
	return list
end

function DR.Count(state)
	local n = 0
	for _, c in pairs(DR.customers) do
		if c.state == state then n = n + 1 end
	end
	return n
end

function DR.Due(c) if c and c.gifted then return 0 end return math.max(0, (c and c.price or 0) - (c and c.paid or 0)) end

-- (2.7.0) My crew or my alert character, who may be summoned too: a "crew ride" (no fare, counts for nothing).
function DR.CrewRideKey(k)
	return k ~= nil and k ~= myKey() and not DR.helpers[k] and (DR.IsCrewKey(k) or DR.IsBellKey(k)) and true or false
end

-- Marks a row as a crew ride: no money changes hands (the same paths as a gifted ride).
local function crewRide(c) c.crewRide, c.gifted, c.price = true, true, 0 end
DR.MakeCrewRide = crewRide

-- Never a rider: crew, the alert character, a group member marked "Not a rider".
-- (2.7.0) While one of the crew has a crew ride on the list, they are its rider.
function DR.NeverRider(k)
	local c = k and DR.customers[k]
	if c and c.crewRide and not DR.helpers[k] then return false end
	return k == nil or k == myKey() or DR.IsCrewKey(k) or DR.IsBellKey(k) or DR.helpers[k] == true
end

-- (2.9.15) What this player is charged when they ask for a ride to place now (copper): rideFare's own answer, for the whisper
-- back to name. nil when they owe nothing: a guild ride on the house, a crew ride, a gift, or gold they paid before.
-- (3.0.0) A guild member who has not booked through Wuber is named the fare like anybody.
function DR.FareFor(name, place)
	name = DR.CleanName(name)
	local k = W.Key(name)
	if not k then return nil end
	local c = DR.customers[k]
	if c and c.state ~= "lead" and c.state ~= "done" then return DR.Due(c) > 0 and DR.Due(c) or nil end
	if DR.CrewRideKey(k) or DR.EarlyPaid(k) > 0 then return nil end
	local ask = { key = k, name = name, forPlace = place }
	if c and c.state == "lead" then ask.agreed, ask.agreedFor, ask.agreedAt = c.agreed, c.agreedFor, c.agreedAt end
	ask.price = rideFare(ask)
	keepTold(ask, place)
	return ask.price
end

-- (2.7.0) Why a request of theirs was not taken, where the cause is known: "helper" (marked "Not a rider"), "crew"
-- (my crew, or the alert character) or "hold" ("Don't serve again until", left before the summon, or DR.AskLater); else nil.
function DR.WhyNot(k)
	if not k then return nil end
	if DR.helpers[k] then return "helper" end
	if DR.IsCrewKey(k) or DR.IsBellKey(k) then return (DR.ServeHold and DR.ServeHold(k)) and "hold" or "crew" end
	if (DR.ServeHold and DR.ServeHold(k)) or leftEarly(k) or DR.InviteHeld(k) or DR.AskLater(k) then return "hold" end
	return nil
end

---------------------------------------------------------------------------
-- Reading whispers
---------------------------------------------------------------------------

local PRICE_WORDS = { "how much", "price", "cost", "fee", "charge" }

-- The line a Wuber rider's Request click whispers: "WTB summon to Ratchet for 50s".
function DR.WuberLine(msg)
	if type(msg) ~= "string" then return false end
	return msg:lower():find("^%s*wtb%s+summons?%s+to%s+.-%s+for%s+%d") ~= nil
end

-- "request", "price", "cancel" or "other".
function DR.Classify(msg)
	if type(msg) ~= "string" then return "other" end
	if DR.WuberLine(msg) then return "request" end
	local lower = msg:lower()
	if lower:find("cancel%a*%s+my%s+summ") or lower:find("have%s+to%s+cancel") then return "cancel" end
	-- whole words only: "feel", "feet", "costume", "recharge" are not price questions (AU24-09)
	for _, p in ipairs(PRICE_WORDS) do
		if lower:find("%f[%a]" .. p .. "s?%f[%A]") or (p == "charge" and lower:find("%f[%a]charged%f[%A]")) then return "price" end
	end
	if #msg > 80 then return "other" end
	local words = {}
	for w in lower:gmatch("[%a%d]+") do words[w] = true end
	for _, kw in ipairs(o().keywords or DR.KEYWORDS) do
		if words[tostring(kw):lower()] then return "request" end
	end
	if DR.Summonish then
		for w in pairs(words) do
			if DR.Summonish(w) then return "request" end
		end
	end
	return "other"
end

local TOPIC = { summon = true, summons = true, summ = true, summoner = true, summoning = true, warlock = true, lock = true }
local WANT = {
	lf = true, lfs = true, wtb = true, need = true, looking = true, any = true, anyone = true,
	buying = true, paying = true, pls = true, plz = true, please = true, can = true,
}
local SELL = { wts = true, selling = true, sell = true, lfm = true, guild = true, recruiting = true }

-- Does a public chat line look like somebody who wants to buy a summon? (RR 1.0's test)
function DR.Wanted(msg)
	if type(msg) ~= "string" or #msg > 120 then return false end
	local topic, want = false, false
	for w in msg:lower():gmatch("%a+") do
		if SELL[w] then return false end
		if TOPIC[w] then topic = true end
		if WANT[w] then want = true end
	end
	return topic and want
end

-- a ride's own fields (also 2.1-2.3's); after "|" its Wuber ride, kept on a lead put back (Drive.Net ends it)
-- (4.2.1) giftTell, "the rider has still to be told of their gift", ends with the ride too. So do lastInvite (when my last invite to them went out),
-- lineAgain (they are in line again: they have left another group, DR.InviteAgain, or had no seat, DR.SeatLost), noSeat and seatBack (DR.SeatLost)
local RIDE_KEYS = "caster cashier castAt castFrom heldOver endAt arrivedAt paidAt joinedAt invitedAt greeted greetBy thanked reminded short shortTold toldPaidAt walked priority gone goneAt busy "
	.. "stayed busyTold busyLife listed busyWuber busyWuberAt turned turnedAt turnedKey lastInvite lineAgain noSeat seatBack farSeen hereSince wantsPrice lowOffer kicks kickedAt boxed tradeTries tradeAt tradeMiss offer offerTold cameWith helperOf awayAt summonAccepted summonFailed rideId prepaid payeeBlind askWhere whereTold "
	.. "elsewhere elsewhereTold dest forPlace askFor askedFor placeOffAt station priceTold doneAt helps called calledAt auto autoMsg portalAsk relayFrom crewOnly chats wants "
	.. "scrollHop hopFee scrollCastSeen scrollCastAt scrollKickPending scrollHopped hopFeeDue arrivedWithoutSummon arrivedWarn arrivedWarnSent gifted giftHeld giftMine giftTell guildGift crewRide guildHouse guildLine guildCounted wuberHour agreedPrice baller ballerTip ballerSaid crewSays cancelled calledOff saidNo openHere refused asksAgain wantsTold wantsBlind zeroAsked | groupBack booked wuberRide wuberBuyer wuberPrice wuberLabel wuberVer"
local function resetRide(c)
	-- (accept lower price) a deal is for one ride: a finished ride, or one never taken up in time, takes no deal along
	if c.agreed and (c.state == "paid" or c.state == "done" or GetTime() - (tonumber(c.agreedAt) or 0) > DR.DEAL_KEEP) then dropDeal(c) end
	if c.state == "paid" or c.state == "done" then c.heardVia, c.heardKind = nil, nil end
	c.agreedPrice, c.wuberHour = nil, nil -- (2.9.6) the last ride's WUBER HOUR fare is no fare of this one
	c.guildHouse = nil -- (the last ride's: this one is checked anew, Drive.Book's DR.GuildHouseCheck)
	c.paid, c.price, c.tries = 0, rideFare(c), 0
	for k in RIDE_KEYS:gmatch("%S+") do if k == "|" and c.state == "lead" and c.wuberRide then break end c[k] = nil end
end
DR.ResetRide = resetRide

-- The same place for a summon: the same name, "the X" / "X", or a town and the zone it stands in (a step outside).
local function normMatch(a, b)
	if a == "" or b == "" then return false end
	return a == b or a == "the " .. b or b == "the " .. a
end
local function samePlace(a, b)
	if W.SamePlace(a, b) then return true end
	local na, nb = W.NormPlace(a), W.NormPlace(b)
	if normMatch(na, nb) then return true end
	local pa, pb = W.PlaceNamed(a), W.PlaceNamed(b) -- (3.0.0: also typed in another language, or with more words around it)
	if pa and pa == pb then return true end
	-- (the zone a place stands in counts by its name, so Orgrimmar and Durotar, or Auberdine and
	-- Darkshore, match though those zones are no listed places)
	local za, zb = pa and W.NormPlace(pa.zone) or "", pb and W.NormPlace(pb.zone) or ""
	if normMatch(za, nb) or normMatch(zb, na) then return true end
	if not (pa and pb) then return false end
	return (pb.kind == "zone" and pa.zone == pb.name) or (pa.kind == "zone" and pb.zone == pa.name)
end
DR.SamePlace = samePlace

-- Whether a place is one of these (DR.ServedPlaces' list).
local function inPlaces(place, list)
	for _, p in ipairs(list or {}) do
		if samePlace(place, p) then return true end
	end
	return false
end

-- Where we take riders now, for reading a request: DR.ServedPlaces, else the place DR.Dest names
-- when it is a real one; nil while neither is known.
local function servedNow()
	local list = DR.ServedPlaces()
	if list then return list end
	local d = str(DR.Dest and DR.Dest())
	if d and W.ExactPlace(d) then return { d } end
	return nil
end

local function multi() return DR.MultiStation and DR.MultiStation() or false end

-- What a request's words ask for, against where we take riders now: "match" (a
-- place we serve), "elsewhere" (only places we don't: "do you do UC summ?" while serving
-- Orgrimmar), "unclear" (ours and another, no "to" to tell which), "noplace" (none named, or we
-- don't know where we are yet); and the place: the one asked for (elsewhere, unclear: the other one).
local function askedFor(msg)
	local list = DR.AskedPlaces and DR.AskedPlaces(msg) or {}
	if #list == 0 then
		if W.Mod("Drive.Careful").IsWhisperIf(msg) then list = { { name = "Ironforge" } } else return "noplace", nil end
	end
	local to = {}
	for _, p in ipairs(list) do if p.to then to[#to + 1] = p end end
	if #to > 0 then list = to end
	local now = servedNow()
	if not now then return "noplace", list[1].name end
	local hit, miss
	for _, p in ipairs(list) do
		if inPlaces(p.name, now) then hit = hit or p.name else miss = miss or p.name end
	end
	if hit and miss then return "unclear", miss end
	if miss then return "elsewhere", miss end
	return "match", hit
end
DR.AskedFor = askedFor

-- The invite's own guard: a rider who asked for a place is invited only while we
-- serve it (and not while we can't tell).
local function askOK(c)
	if not c.askFor or multi() then return true end
	local now = servedNow()
	return now ~= nil and inPlaces(c.askFor, now)
end
DR.AskOK = askOK

-- (3.0.0) "summon", then "to org": the place a rider already on the list wants (c.wants), while we do not go there; else nil. Their
-- row and the big button say it, and no summon is offered for them until the driver clicks the row, or they name ours.
function DR.WantsElsewhere(c)
	if type(c) ~= "table" or not c.wants or c.wuberRide or c.rideId or c.crewRide then return nil end -- (booked for a place, here or in another window of the crew)
	local now = servedNow()
	if not now or inPlaces(c.wants, now) then return nil end
	return c.wants
end
local BEFORE_SUMMON = { queued = true, invited = true, joined = true, summoning = true, waiting = true }
-- (the crew's other Warlocks may be the ones who summon them: the rider's ST has it, "-" for ours again)
local function tellWants(c)
	c.wantsTold = true
	if W.InGroup() and RANK[c.state] >= RANK.joined then DR.SendState(c) end
end
-- The place was named before this window could tell where they stand (after the invite, before they joined): looked at now that it can.
function DR.WantsLook(c)
	local at = c.wantsBlind and RANK[c.state] >= RANK.joined and DR.PlaceOf(c.key)
	if not at then return end
	c.wantsBlind = nil
	if not W.SamePlace(c.wants, at) then return end
	c.wants = nil
	tellWants(c)
	DR.Changed()
end
local function wantsNow(c, text)
	if not BEFORE_SUMMON[c.state] or c.wuberRide or c.rideId or c.crewRide then return end
	local want, place = DR.WantsNow(text)
	if want == "elsewhere" then
		local at = DR.PlaceOf(c.key)
		if W.SamePlace(place, at) then return end -- ("org", said in Orgrimmar: where they are, not a wish)
		c.wantsBlind = not at or nil -- (not in the group yet: DR.WantsLook)
	end
	local was = c.wants
	if want == "match" then c.wants = nil elseif want == "elsewhere" then c.wants = place end
	if c.wants ~= was then tellWants(c) end
	if want ~= "elsewhere" then return end
	if not DR.WantsElsewhere(c) then return end
	c.priority = nil
	-- not invited yet: no invite for a place we do not go to, unless the driver put them there
	if c.state == "queued" and c.source ~= "manual" and (not W.InGroup() or DR.IsLeader()) then
		c.askedFor, c.askFor, c.heardBy = place, nil, c.heardBy or myKey()
		if W.InGroup() then DR.Send("DROP", c.name) end
		DR.SetState(c, "lead")
	end
end

-- A player who did not clearly ask: listed, so one click can invite or answer them.
function DR.Lead(name, msg, source)
	local k = W.Key(name)
	if k and DR.db.blocklist[k] then W.Log("ask.refused", "on-my-blocked-list", k, source) end
	if not k or DR.db.blocklist[k] or DR.NeverRider(k) then return nil end
	local c = DR.customers[k]
	if c then
		c.msg = msg
		if c.state == "done" then
			c.name, c.source, c.heardBy = DR.CleanName(name) or c.name, source, myKey()
			resetRide(c)
			c.crewOnly = DR.relayCrew
			DR.SetState(c, "lead")
		elseif c.state == "lead" then
			c.portalAsk = nil
			if not DR.relayCrew then c.crewOnly = nil end
			if DR.LeadAgain then DR.LeadAgain(c, source) end
		end
		DR.Changed()
		return c
	end
	local leads = {}
	for _, other in pairs(DR.customers) do
		if other.state == "lead" and not other.cameWith then leads[#leads + 1] = other end
	end
	if #leads >= MAX_LEADS then
		table.sort(leads, function(a, b) return a.order < b.order end)
		DR.Remove(leads[1], "expired")
	end
	c = create(name, "lead", source)
	c.msg, c.heardBy, c.crewOnly = msg, myKey(), DR.relayCrew
	return c
end

-- A player asked for a summon.
function DR.Request(name, source, msg)
	if not DR.db then return nil end
	for _, f in ipairs(DR.requestFilters) do
		local ok, refuse = pcall(f, name, source, msg)
		if ok and refuse then
			W.Log("ask.refused", f == lastRideFilter and "last-ride-is-on" or "cancelled-or-declined-a-moment-ago", name, source)
			return nil
		end
	end
	local k = W.Key(name)
	if k and DR.db.blocklist[k] then W.Log("ask.refused", "on-my-blocked-list", k, source) end
	if not k or DR.db.blocklist[k] then return nil end
	-- (2.7.0) crew and the alert character ask through Wuber (or a crew window), or are added by hand
	local crew = DR.CrewRideKey(k)
	if DR.NeverRider(k) and not (crew and (source == "wuber" or source == "manual" or source == "relay")) then
		W.Log("ask.refused", "my-crew-or-marked-not-a-rider", k, source)
		return nil
	end
	DR.lateYes[k] = nil
	DR.ignored[k] = nil; if (source == "manual" or source == "wuber" or (source == "whisper" and DR.WuberLine(msg))) and DR.LiftOopsHold then DR.LiftOopsHold(name) end
	local c = DR.customers[k]
	if c and c.crewRide and c.state == "arrived" and not c.walked then DR.Remove(c, "rebook") c = nil end -- landed: over
	if c then
		if c.state ~= "lead" and c.state ~= "done" then -- already being served
			if source ~= "relay" then askedHere(c) end
			if c.cancelled == "app" then stillWants(c) end
			return c
		end
	end
	if source == "manual" then DR.missed[k], DR.cameNot[k], saidGrouped[k] = nil, nil, nil end -- (2.9.6) the driver's own invite
	-- (4.2.1) booking: their Wuber asks, on either road
	local booking = source == "wuber" or source == "whisper" and DR.WuberLine(msg)
	if booking and DR.AskLater(k) then
		W.Log("ask.refused", "asked-again-and-again-and-never-joined", k, source)
		return nil
	end
	if (source == "wuber" or source == "whisper") and slip(k) then DR.leftEarly[k], DR.slipped[k] = nil, GetTime() end
	-- "Don't serve again until" (Drive.Book), left early within 30m or two invites unanswered: listed as a lead so the driver decides by hand
	if source ~= "manual" and ((DR.ServeHold and DR.ServeHold(k)) or (not crew and (leftEarly(k) or DR.InviteHeld(k)))) then
		W.Log("ask.only-listed", DR.ServeHold and DR.ServeHold(k) and "do-not-serve-until-is-set" or leftEarly(k) and "left-early-in-the-last-half-hour" or "two-invites-unanswered", k, source)
		if c then
			c.msg = msg or c.msg
			resetRide(c)
			DR.SetState(c, "lead")
		elseif not (booking and waitsBehind(k)) then
			DR.Lead(name, msg, source)
		end
		DR.Changed()
		return nil
	end
	-- (3.0.0) a lead who named less than the ride costs is told the price first, also when the driver adds them by hand
	if source ~= "wuber" and not crew and DR.HeldForPrice(c) and not ((dealNow and dealNow.key == k) or (tonumber(DR.relayFare) or math.huge) <= c.lowOffer) then
		c.msg = msg or c.msg
		W.Log("ask.only-listed", "offers-less-than-my-price", k, c.lowOffer)
		tellFare(c)
		if source == "manual" then DR.Alert(W.Lf("%s offers %s", W.ShowName(c.name, "rider"), W.Money(c.lowOffer)), "info") end
		return nil
	end
	-- (BRIEF18 00:53) words naming only a place we don't serve (or ours and another without "to") wait as a lead; manual keeps them.
	local want, place = askedFor(msg)
	-- (accept lower price) a deal holds only for the place it was made for: asking for another place is the normal price
	if c and c.agreed and place and c.agreedFor and not samePlace(place, c.agreedFor) then dropDeal(c) end
	local named = (want == "elsewhere" or want == "unclear") and not multi()
	if named and source ~= "manual" and source ~= "relay" then
		local l = DR.Lead(name, msg, source)
		W.Log("ask.only-listed", want == "elsewhere" and "asks-for-another-place" or "names-two-places", k, W.LogPlace(place))
		if l then
			l.askedFor, l.heardBy = place, l.heardBy or myKey()
			DR.Changed()
		end
		return nil
	end
	-- a lead who asked for another place and now names none ("summon pls"): still that place
	if c and c.state == "lead" and c.askedFor and want == "noplace" and source ~= "manual" and source ~= "relay"
		and not inPlaces(c.askedFor, servedNow()) then
		W.Log("ask.only-listed", "asked-for-another-place-before", k, W.LogPlace(c.askedFor))
		c.msg = msg or c.msg
		DR.Changed()
		return nil
	end
	if c then
		c.name, c.source = DR.CleanName(name) or c.name, source
		resetRide(c)
		if source == "wuber" then c.booked = true end -- (3.0.0: before the crew or the rider hears of a fare)
		DR.SetState(c, "queued")
	else
		c = create(name, "queued", source, source == "wuber" or nil)
	end
	if crew then crewRide(c) end
	c.crewOnly = not crew and DR.relayCrew or nil
	c.asksAgain = not crew and booking and waitsBehind(k) or nil -- (4.2.1: behind the others, DR.Later)
	if not c.crewRide and not c.guildHouse and (not DR.Mode or DR.Mode() ~= "raid") and DR.WuberHourActive and DR.WuberHourActive() then
		c.wuberHour = true
		local eff = DR.EffectivePrice and DR.EffectivePrice(c.price) or math.min(tonumber(c.price) or W.MIN_PRICE or 5000, W.WUBER_HOUR_PRICE or 6700)
		c.agreedPrice = eff
		c.price = eff
	elseif c.guildHouse then
		c.wuberHour = nil
		c.agreedPrice = nil
	end
	keepTold(c, place)
	c.msg = msg or c.msg
	DR.moved[k] = nil -- asked again: for the place we serve now
	if not multi() and not named then c.askFor = place end
	if named and source == "manual" then
		c.askedFor = place
		local now = servedNow()
		if now then DR.Alert(W.Lf("%s asked for %s, not %s: on your list because you added them.", W.ShowName(c.name, "rider"), place, now[1]), "info")
		else DR.Alert(W.Lf("%s asked for %s: on your list because you added them.", W.ShowName(c.name, "rider"), place), "info") end
	end
	-- several stations: the rider goes where they asked to go
	if DR.Route then
		local how = DR.Route(c, msg)
		-- the request remembers its place: the station (several), else where we summon to now
		local served = DR.ServedPlaces()
		local multi = DR.MultiStation and DR.MultiStation()
		-- (c.dest, from Route, is the place the words named: often where the rider stands, "I'm in
		-- Ironforge", so it never refuses a request by itself)
		c.forPlace = (multi and c.station) or (served and served[1]) or nil
		W.Log("ride.place", how or "ok", k, W.LogPlace(c.forPlace) or "not-known-yet")
		if how == "elsewhere" and source ~= "manual" then
			-- no station of ours summons there: told where we do, not queued
			c.state, c.elsewhere, c.elsewhereTold, c.heardBy = "lead", true, nil, myKey()
			W.Log("ask.only-listed", "no-station-of-mine-goes-there", k)
			W.Fire("DRIVE_STATE", c, "queued")
			DR.Changed()
			return nil
		elseif how == "elsewhere" then
			-- (r27 AUD-03) a lead the driver clicked: the driver's choice, to an open station
			c.station, c.elsewhere = c.station or c.forPlace, nil
			c.forPlace = c.station
		end
	end
	if source ~= "manual" and source ~= "relay" and not c.asksAgain then W.Fire("DRIVE_REQUEST", c) end
	if source == "relay" and DR.relayFare then DR.LockPrice(c, DR.relayFare) end -- (before the crew is told: every window the same fare)
	if DR.units[k] then
		c.joinedAt = GetTime()
		DR.SetState(c, "joined")
		DR.Send("ADD", name, c.station)
	elseif not DR.IsLeader() then
		if source ~= "relay" then DR.Send("ASK", name, source == "public" and "public" or "", c.station, c.price, source == "public" and DR.ReplyPlace and (DR.ReplyPlace(msg)) or nil) end -- only the leader invites
	else
		-- the leader lists the rider in every crew window (the queues stay identical)
		DR.Send("ASK", name, "queued", c.station, c.price)
	end
	DR.PumpInvites()
	return c
end

function DR.SetPriority(c)
	if not c then return end
	for _, other in pairs(DR.customers) do other.priority = nil end
	local had = c.wants ~= nil
	c.priority, c.wants = true, nil
	if had then tellWants(c) end
	if c.state == "waiting" then DR.SetState(c, "joined") end
	DR.Changed()
end

function DR.MarkPaid(c)
	if c and not c.crewRide then DR.Do("PAID", c.name, 0, "m") end
end

-- "Not a rider": a helper in the group (the rider's friend who clicks).
function DR.NotRider(c)
	if not c then return end
	DR.helpers[c.key] = true
	DR.Do("DROP", c.name)
end

-- (2.9.15) The words of an answer that names the fare our whisper back told them (DR.AskAtFare), without it; nil when it names
-- less, when we told them none for this place, or when they have ridden since (DR.ToldFare).
local function fareNamed(key, name, text)
	local _, place = askedFor(text)
	place = place or not multi() and (servedNow() or {})[1] or nil
	if not (DR.AskAtFare and DR.ToldFare and DR.ToldFare(key, place)) then return nil end
	return DR.AskAtFare(text, name, DR.FareFor(name, place))
end

-- (3.0.0) A rider who stood beside us as they joined counts as here ("walked"). They name another place of ours after that: they
-- still wait for their summon.
local function waitsAfterAll(c)
	if c.state ~= "arrived" or not c.walked or (c.tries or 0) > 0 or (c.paid or 0) > 0 or c.gifted then return end
	c.walked, c.arrivedAt, c.hereSince, c.farSeen = nil, nil, nil, nil
	c.joinedAt = GetTime()
	DR.SetState(c, "joined")
end

-- (3.0.0) Words of somebody on the waiting list that take the ride back. Only plain ones: in doubt they stay on it.
local NO_SUMMON = { " no longer need $", " no longer need it ", " no longer need a? ?summ", " no longer need the summ", " dont need a? ?summ", " dont need the summ",
	" dont need it any ?more ", " got a? ?summ%a* already ", " already got a? ?summ", " already have a? ?summ" }
local function takesBack(text, said)
	if said == "cancel" then return true end
	local norm = DR.Norm(text)
	if #norm <= 24 and said ~= "request" and (norm:find("^ nvm ") or norm:find("^ never ?mind ") or norm:find("^ cancel ")) then return true end
	if norm:find(" yet ", 1, true) then return false end
	for _, p in ipairs(NO_SUMMON) do if norm:find(p) then return true end end
	return false
end

local onWhisper
local zeroDue = false
-- (3.0.0) "WTB summon to X for 0g": their own Wuber says that it is a guild ride on the house. The booking beside the whisper is what
-- takes them, for nothing. The line alone books nothing, anybody can type it: a guild member stands on the list then as one who offers
-- too little, and hears the fare before any invite. While this game has no guild list yet to see that by (c.zeroAsked = { text, new:
-- the whisper made the row }), it is asked for again; as soon as it is here (Drive.Book, GUILD_ROSTER_UPDATE) anybody else gets the answer
-- that such an offer gets.
function DR.AnswerZero()
	local wait = false
	for _, c in ipairs(DR.Sorted()) do
		local z = c.state == "lead" and c.zeroAsked
		if z and DR.GuildHouseUnknown(c.name) then
			wait = true
		elseif z then
			c.zeroAsked = nil
			if not DR.GuildHouseFree(c.name) then
				c.lowOffer = z.low
				if z.new then DR.Remove(c, "expired") end
				onWhisper(z.text, c.name)
			end
		end
	end
	if not wait or zeroDue then return end
	zeroDue = true
	W.After(16, function()
		zeroDue = false
		DR.AnswerZero()
	end)
end

function onWhisper(text, sender)
	if not DR.on or DR.Role() ~= "driver" then return end
	text, sender = str(text), str(sender)
	if not text or not sender then return end
	local key
	key, sender = heardKey(sender)
	if not key or DR.NeverRider(key) then return end
	if not open() then
		if DR.Classify(text) == "request" then W.Log("ask.refused", "i-am-closed", key, "whisper") end
		return DR.HeardClosed(key, text)
	end
	if DR.db.blocklist[key] then
		if DR.Classify(text) == "request" then W.Log("ask.refused", "on-my-blocked-list", key, "whisper") end
		if DR.Classify(text) == "request" and DR.BlockedAskToast then DR.BlockedAskToast(sender) end
		if DR.Refuse then DR.Refuse(sender, text) end
		return
	end
	local c = DR.customers[key]
	-- (2.7.0) paid and still in the group, clearly asking again (not a thank-you, nor one word alone): a new ride
	-- (3.0.0) or paid and gone from the group before the thanks; words that are not all clear make a row to decide on (DR.AsksAgain)
	-- (3.0.0) or landed on a ride that was a gift: as over as a paid one, and they would be taken out of the group
	local gift = c and c.state == "arrived" and c.gifted and not c.giftHeld and not c.walked and not c.crewRide and DR.units[key] ~= nil
	local again = c and (c.state == "paid" and (DR.units[key] or c.gone) or c.state == "done" or gift) and DR.AsksAgain(text, sender)
	-- (2.9.25) once they have left, one word alone ("summon") counts too, and is judged below like anybody's
	if c and (c.state == "paid" or gift) and (again or c.gone and DR.Classify(text) == "request" and DR.BareAsk(text)) then
		DR.Remove(c, "rebook")
		c = nil
	end
	if again == "lead" then
		DR.Lead(sender, text, "whisper")
		return
	end
	if c and hearing and not c.guid then c.guid = hearing end
	-- (2.9.15) this crew window's own row of their public line, which the leader only keeps as a lead: now they ask, as the whisper
	-- back told them to. A lead here too, so the request below reaches the leader, who invites.
	if c and c.state == "queued" and c.auto == "public" and not c.listed and not DR.IsLeader() and DR.Classify(text) == "request" then
		c.state = "lead"
	end
	if c and c.state ~= "lead" and c.state ~= "done" then
		c.msg = text
		local said = DR.Classify(text)
		if said == "cancel" then c.cancelled = c.cancelled or "said" elseif said == "request" then stillWants(c) end
		if said ~= "other" or DR.BareAsk and DR.BareAsk(text) then c.wished = true end -- (4.2.1) about a ride, whatever they say next: a rider is never offered as a clicker (Drive.Service cameAlong)
		if c.state == "queued" and not (c.wuberRide or c.rideId or c.crewRide) and takesBack(text, said) then
			-- (3.0.0) not invited any more: a row the driver can still click
			W.Log("ask.only-listed", "words-not-clear-enough", key, "whisper")
			c.state, c.cancelled, c.auto, c.askWhere, c.heardBy = "lead", nil, nil, nil, c.heardBy or myKey()
			c.at = GetTime()
			W.Fire("DRIVE_STATE", c, "queued")
			if W.InGroup() then DR.Send("DROP", c.name) end
			DR.Changed()
			return
		end
		askedHere(c)
		wantsNow(c, text)
		-- the answer to "Where to?": the rider goes to that station
		if c.askWhere and DR.Route and DR.WishIn and DR.WishIn(text) then
			local was = c.station
			DR.Route(c, text)
			if c.station ~= was then
				-- (r32 AUD-14) the answer is where they asked to go now: the request remembers that place
				if DR.MultiStation and DR.MultiStation() and c.station then c.forPlace = c.station end
				DR.Send("ASK", c.name, "", c.station or "", c.price)
				waitsAfterAll(c)
			end
		end
		DR.Changed()
		return
	end
	local kind = DR.Classify(text)
	-- (3.0.0) nothing but the place we serve ("uc") asks too, but not from a rider brought there in the last five minutes, who may be
	-- chatting, nor from a friend or somebody who has been talking (DR.PlaceIsChat); the answer to "Where would you like to go?" has
	-- its own road below
	if kind == "other" and not (c and (c.elsewhere or c.state == "done")) and GetTime() - (DR.finished[key] or -300) >= 300
		and DR.BareAsk(text) and not DR.PlaceIsChat(text, sender, c) then kind = "request" end
	if c and kind ~= "other" then c.chats = nil end
	if kind == "request" then
		-- a whisper naming a place we don't serve becomes a lead in DR.Request
		-- (3.0.0) Wuber's own line names the fare the rider's button showed: one riders were shown a moment ago holds, as it does
		-- for the request beside it (Drive.Net); a lower one follows the price rules like any other whisper
		local line = DR.WuberLine(text) and not DR.CrewRideKey(key)
		if DR.WuberLine(text) then
			local what, offered, mine
			if line then what, offered, mine = DR.OfferVerdict(W.ParseMoney(text:lower():match("%s+for%s+(%d.*)$")) or DR.OfferedPrice(text)) end
			if what and DR.PriceShown and DR.PriceShown(offered) then what = "deal" end
			local unknown = what and offered == 0 and DR.GuildHouseUnknown(sender)
			if unknown or what and offered == 0 and DR.GuildHouseFree(sender) then
				local new, low = not c or c.state ~= "lead", c and c.state == "lead" and c.lowOffer or nil
				c = DR.Lead(sender, text, "whisper")
				if c and c.state == "lead" then
					W.Log("ask.held", unknown and "for-0g-and-no-guild-list-yet" or "for-0g-and-no-booking-yet", key)
					c.lowOffer = 0
					if unknown then
						c.zeroAsked = { text = text, new = new, low = low }
						DR.AnswerZero()
					end
				end
				return
			end
			if what == "skip" then
				DR.lastLowSkip = { name = sender, offered = offered, price = mine }
				W.Log("ask.refused", "offers-less-than-my-price", key, offered)
				return
			elseif what == "deal" then
				dealNow = { key = key, price = offered }
			elseif what == "tell" then
				if DR.NetHeldBack and DR.NetHeldBack(sender, "whisper", text) then return end -- (3.0.0: Wuber's answer to their request named the price)
				c = DR.Lead(sender, text, "whisper")
				if c and c.state == "lead" then c.lowOffer = offered tellFare(c) end
				return
			elseif line and c then
				c.lowOffer = nil
			end
			DR.Request(sender, "whisper", text)
			return
		end
		-- whisper naming a price: skipped below our floor, or taken at their price (dealNow) when allowed
		local verdict, why = "lead", nil
		if DR.Careful then verdict, why = DR.Careful(text, "whisper", sender) end
		-- (2.9.15) they name the price they were told: read as if they had only asked
		local plain = fareNamed(key, sender, text)
		if plain then
			verdict, why = "invite", nil
			if c then c.lowOffer = nil end
		end
		-- (one word alone from a rider whose ride has just ended, or who still stands in the group, starts no second ride and no
		-- second fare: they are listed for a click. A rider who left has no row any more: DR.finished knows them)
		if verdict == "invite" and (not c or c.state == "done" or c.state == "lead") and (c and c.state == "done" and DR.units[key]
			or c and c.paidAt and W.Now() - c.paidAt < 300 or GetTime() - (DR.finished[key] or -300) < 300) and DR.BareAsk(plain or text) then verdict = "lead" end
		local low
		-- (2.9.15: nor from another driver's Wuber, whose whisper back names a price: 'Whisper me "summon Org"')
		if DR.OfferDeal and not plain and not (why and tostring(why):find("^seller")) and not (verdict ~= "invite" and text:find('"summon ', 1, true)) then
			local what, offered, mine = DR.OfferDeal(text, nil)
			if what == "skip" then
				DR.lastLowSkip = { name = sender, offered = offered, price = mine }
				W.Log("ask.refused", "offers-less-than-my-price", key, offered)
				return
			elseif what == "deal" then
				local how, named = askedFor(text)
				dealNow = { key = key, price = offered, place = (how == "match" and named) or nil }
			elseif what == "tell" then
				low = offered
			end
			if c and c.lowOffer and what ~= "tell" and DR.OfferedPrice(text) then c.lowOffer = nil end -- (they named what it costs)
		end
		if low and verdict == "invite" then
			c = DR.Lead(sender, text, "whisper")
			if c and c.state == "lead" then c.lowOffer = low tellFare(c) end
			return
		end
		if verdict == "invite" then
			local made = DR.Request(sender, "whisper", text)
			if made and dealNow and not made.agreed and (made.state == "queued" or made.state == "invited") then
				made.price = rideFare(made)
			end
			if made and (made.state == "queued" or made.state == "invited") then
				made.auto, made.autoMsg = "whisper", text
				-- (HUNT-123) counted only when the timer will invite them (switch on); off, they only wait for a click
				if o().autoInvite and DR.CountAuto then DR.CountAuto(made) end -- (Drive.Log: the careful record)
			end
			return
		end
		if c and c.state == "done" and (why == "thanks about the past" or (c.paidAt and W.Now() - c.paidAt < 300)) then
			c.msg = text
			DR.Changed()
			return
		end
		W.Log("ask.only-listed", "words-not-clear-enough", key, "whisper")
		local l = DR.Lead(sender, text, "whisper")
		if l and low and l.state == "lead" then l.lowOffer = low end
		if l and dealNow and not l.agreed and l.state == "lead" then
			l.price = rideFare(l)
			DR.Changed()
		end
		if l and l.state == "lead" and not multi() then
			local want, place = askedFor(text)
			if (want == "elsewhere" or want == "unclear") and place then
				l.askedFor, l.heardBy = place, l.heardBy or myKey()
				DR.Changed()
			end
		end
		return
	end
	if kind == "cancel" then
		if c then c.zeroAsked = nil end -- (nor are they invited once the guild list is here)
		return
	end
	-- (r27 AUD-02) the answer to "Where would you like to go?": just a place we serve ("Orgrimmar")
	if kind == "other" and c and c.state == "lead" and c.elsewhere and not text:find("[Wuber]", 1, true)
		and DR.DestIn and inPlaces(DR.DestIn(text), servedNow()) and DR.Norm(text) ~= " bb " then -- ("bb" is "bye bye" at any place)
		DR.Request(sender, "whisper", text)
		return
	end
	if c and c.state == "done" then
		c.msg = text
		return
	end
	-- (3.0.0) the thanks of a rider whose ride was a gift, after they left: no row for it (who paid still has theirs)
	local left = not c and kind == "other" and DR.recentLeft[key]
	if left and left.c.gifted and GetTime() - left.at <= DR.LEFT_KEEP and DR.OnlyTalk(text) then return end
	c = DR.Lead(sender, text, "whisper")
	if c and kind == "other" and c.state == "lead" and DR.OnlyTalk(text) then c.chats = true end
	if c and kind == "price" then
		c.wantsPrice, c.priceTold, c.heardBy = true, nil, myKey()
	end
end
W.On("CHAT_MSG_WHISPER", function(text, sender, _, _, _, _, _, _, _, _, _, guid)
	hearing = realGuid(guid)
	hearingKey = hearing and W.Key(str(sender)) or nil
	local key = str(sender) and heardKey(str(sender))
	local before = key and DR.customers[key]
	local was = before and before.state
	local ok, err = pcall(onWhisper, text, sender)
	hearing, hearingKey, dealNow = nil, nil, nil
	if not ok then error(err, 0) end
	local c = key and DR.customers[key]
	if c and DR.WhisperRing then DR.WhisperRing(c, c == before and was or nil, str(text)) end
end)

-- A channel where buyers are invited from (opts.watchChannels).
local function market(channel)
	channel = tostring(channel or ""):lower():gsub("%s+", "")
	if channel == "" then return false end
	local watch = tostring(o().watchChannels or "")
	for entry in watch:lower():gmatch("[^,]+") do
		entry = entry:gsub("%s+", "")
		if entry ~= "" and channel:find(entry, 1, true) then return true end
	end
	return channel:find("lfg", 1, true) ~= nil and watch:lower():find("lookingforgroup", 1, true) ~= nil
end
DR.Market = market

local function publicLine(text, sender, inMarket)
	dealNow = nil
	local helper = W.InGroup and W.InGroup() and not DR.IsLeader()
	if not DR.on or (DR.Role() ~= "driver" and not (helper and DR.Role() == "helper")) then return end
	text, sender = str(text), str(sender)
	if not text or not sender then return end
	local key
	key, sender = heardKey(sender)
	if not key or DR.NeverRider(key) then return end
	if W.HeardDriver and W.HeardDriver(key) then return end -- another Wuber driver
	-- (buyers are read only while selling with "watch public chat" on;
	-- a closed driver's chat costs nothing here. Net still reads "[Wuber]" adverts for discovery.)
	local opts = o()
	if not open() then return DR.HeardClosed(key, text, true) end
	if not opts.watchPublic then return end
	-- (driver auto pause) away, in an instance or on a flight: no invite, no whisper, nothing passed to the leader,
	-- and no lead kept (the same as a skipped low price). (2.8.2) In a battleground with "Alerts in battlegrounds" on
	-- (W.NewsHeldInside) the buyer is still kept as a lead, for its sound and the list: only that, nothing goes out,
	-- whatever the pause's reason (the crew too). A battleground always pauses (DR.AutoPauseReason), so nothing is invited there.
	local pausedWhy = DR.AutoPauseReason and DR.AutoPauseReason() or nil
	local leadOnly = pausedWhy ~= nil and W.InBattleground and W.InBattleground() and W.NewsHeldInside and not W.NewsHeldInside()
	if pausedWhy and not leadOnly then return end
	if DR.HasGameLink and DR.HasGameLink(text) then return end -- (LRN-06) a linked item or spell is no request
	if DR.FalseLead and DR.FalseLead(sender, text) then W.Log("ask.refused", "marked-as-a-false-lead", key, "public") return end -- (#1131) the driver marked these words a false lead
	local verdict, why, want = "ignore", nil, nil
	if DR.Careful then verdict, why, want = DR.Careful(text, "public", sender) end
	-- the demand log hears a buyer for a place we don't serve (never listed); a seller or bare place name is no demand
	if want and DR.LogAsk and (verdict ~= "ignore" or why == "another place" or why == "no place named" or why == "unclear destination") then DR.LogAsk(want, sender, text, inMarket) end
	local portalPlace = (opts.answerPortals ~= false and DR.PortalAsk) and DR.PortalAsk(text) or nil
	verdict, why, portalPlace = DR.OopsPortal(text, sender, verdict, why, portalPlace) -- (#862)
	if verdict == "ignore" and not portalPlace then return end
	if DR.db.blocklist[key] then W.Log("ask.refused", "on-my-blocked-list", key, "public") return end
	if verdict == "lead" and DR.RecordUnsure then DR.RecordUnsure(text, why, sender) end
	-- (skip below price) the line names a price under mine (skip switch on), or under my lowest price (switch off):
	-- no invite, no whisper, nothing passed to the leader. (accept lower price) At or above my lowest price and under
	-- mine: the ride is at their price (dealNow), and the whisper back says so.
	local deal, low
	if DR.OfferDeal then
		local what, offered, mine = DR.OfferDeal(text, want or portalPlace)
		if what == "skip" then
			DR.lastLowSkip = { name = sender, offered = offered, price = mine }
			W.Log("ask.refused", "offers-less-than-my-price", key, offered)
			if (verdict == "invite" or portalPlace) and DR.NoteAsk then DR.NoteAsk(sender, text) end -- (2.9.9: whose turn it was)
			return
		elseif what == "deal" then
			deal = offered
			local how, named = askedFor(text)
			dealNow = { key = key, price = offered, place = (how == "match" and named) or portalPlace or nil }
		elseif what == "tell" then
			low = offered
		end
		local had = DR.customers[key]
		if had and had.lowOffer and what ~= "tell" and DR.OfferedPrice(text) then had.lowOffer = nil end
	end
	if leadOnly then -- (2.8.2) a battleground with "Alerts in battlegrounds" on: a lead and its sound, no invite, no whisper, nothing passed on
		local had = DR.customers[key]
		if had and had.state ~= "lead" and had.state ~= "done" then return end
		local made = DR.Lead(sender, text, "public") or had
		if made and portalPlace then made.portalAsk = portalPlace end
		if made and made.state == "lead" and low then made.lowOffer = low end
		return
	end
	if portalPlace and verdict ~= "invite" and W.Mod("Drive.AutoReply").NeedsMageSupplies(text) then if helper and DR.Forward then DR.Forward(sender, text, "lead", nil) end; local c = DR.customers[key]; if not c or c.state == "lead" then c = DR.Lead(sender, text, "public"); if c then c.portalAsk, c.lowOffer = portalPlace, low or c.lowOffer end end; return end
	if helper and DR.Forward then DR.Forward(sender, text, low and "lead" or verdict, not low and portalPlace or nil) end
	local c = DR.customers[key]
	if c and c.state ~= "lead" and c.state ~= "done" then askedHere(c) return end -- already a rider: a second price changes nothing
	-- (3.0.0) less than the price, and no lower price is taken: no invite before they heard it. The whisper back names it; when
	-- none goes out and riders from chat are invited by themselves, the next click of the big button tells them
	if low then
		c = DR.Lead(sender, text, "public") or c
		if not c or c.state ~= "lead" then return end
		if portalPlace then c.portalAsk = portalPlace end
		if c.lowOffer and not DR.HeldForPrice(c) then return end -- (told already)
		c.lowOffer = low
		local told = DR.TryReply and DR.TryReply(sender, text, portalPlace and "portal" or verdict)
		if not told and opts.autoPublic and inMarket and (portalPlace or verdict == "invite") then tellFare(c) end
		return
	end
	-- a lead heard again with a price: the first accepted price is theirs
	local function keepDeal(rec)
		if deal and rec and not rec.agreed and (rec.state == "lead" or rec.state == "queued" or rec.state == "invited") then
			rec.price = rideFare(rec)
			DR.Changed()
		end
		return rec
	end
	if not DR.IsLeader() and DR.CanInvite and DR.CanInvite() and portalPlace and inMarket then
		if not c then
			c = DR.Lead(sender, text, "public")
			if c then c.portalAsk = portalPlace end
		end
		keepDeal(c)
		DR.Send("ASK", sender, "port", portalPlace, (c and DR.AgreedPrice(c)) or DR.EffectivePrice())
		return
	end
	local invitedNow, justRequested = false, false
	if (verdict == "invite" or portalPlace) and inMarket and (opts.autoPublic or (verdict == "invite" and helper)) then
		if helper and not opts.autoPublic and DR.TryReply then DR.TryReply(sender, text, verdict, nil, nil, nil, deal) end
		local wasBusy = DR.Busy and DR.Busy() or false
		c = keepDeal(DR.Request(sender, "public", text))
		if c and (c.state == "queued" or c.state == "invited") then
			c.offer = true
			c.auto, c.autoMsg = "public", text
			if portalPlace then c.portalAsk = portalPlace end
			if o().autoInvite and DR.CountAuto then DR.CountAuto(c) end
			invitedNow = (c.state == "invited")
			justRequested = not wasBusy
		end
		if not portalPlace then return end
	end
	c = DR.Lead(sender, text, "public") or c
	keepDeal(c)
	if c and portalPlace then c.portalAsk = portalPlace end
	-- (accept lower price) the whisper back names their price only when the deal is on their record
	local dealPrice = c and DR.AgreedPrice(c) or nil
	if DR.TryReply then DR.TryReply(sender, text, portalPlace and "portal" or verdict, invitedNow, justRequested, nil, dealPrice) end
end
DR.PublicLine = publicLine

-- a public line, with its GUID (argument 12) known while it is handled
local function heardPublic(guid, text, sender, inMarket)
	hearing = realGuid(guid)
	hearingKey = hearing and W.Key(str(sender)) or nil
	local ok, err = pcall(publicLine, text, sender, inMarket)
	hearing, hearingKey, dealNow = nil, nil, nil
	if not ok then error(err, 0) end
end

W.On("CHAT_MSG_CHANNEL", function(text, sender, _, channelName, _, _, _, index, baseName, _, _, guid)
	-- (2.9.9) words typed on Wuber's own channel are hidden in every chat window (Net.Base): nobody asks for a summon there
	if W.ChannelFilter and W.ChannelFilter(nil, nil, nil, nil, nil, channelName, nil, nil, nil, index, baseName) then return end
	heardPublic(guid, text, sender, market(str(baseName) or str(channelName)))
end)
W.On("CHAT_MSG_SAY", function(text, sender, _, _, _, _, _, _, _, _, _, guid) heardPublic(guid, text, sender, false) end)
W.On("CHAT_MSG_YELL", function(text, sender, _, _, _, _, _, _, _, _, _, guid) heardPublic(guid, text, sender, false) end)

---------------------------------------------------------------------------
-- Invites (the leader's window)
---------------------------------------------------------------------------

local inviteLog = {}

DR.MAX_AHEAD = 2

-- Riders currently ahead of a new booking (queued or mid-ride; one only the crew heard waits behind it).
-- (4.2.1) Not one who sits in another group (DR.StillGrouped).
function DR.AheadCount()
	local n = 0
	for _, c in pairs(DR.customers) do
		local s = c.state
		if (s == "queued" and not DR.Later(c) or s == "invited") and not DR.StillGrouped(c) or s == "joined" or s == "summoning" or s == "waiting"
			or (s == "arrived" and not c.walked and not c.gifted) then
			n = n + 1
		end
	end
	return n
end

-- A ride in progress: invited, in the group, being summoned, or landed and not yet paid (a gifted one is finished).
-- (4.2.1) Not one who sits in another group (DR.StillGrouped).
function DR.Busy()
	for _, c in pairs(DR.customers) do
		local s = c.state
		if s == "invited" and not DR.StillGrouped(c) or s == "joined" or s == "summoning" or s == "waiting" or (s == "arrived" and not c.walked and not c.gifted) then
			return true
		end
	end
	return false
end

-- The group's leader: key and name (nil when I lead, or am not in a group).
function DR.LeaderOf()
	if not W.InGroup() or DR.IsLeader() then return nil end
	for k, unit in pairs(DR.units) do
		if DR.IsLeaderKey(k) then return k, W.UnitName(unit) or k end
	end
	return nil
end

-- Whether a window of this crew can invite riders: alone or leading as a Warlock, or the
-- leader is a crew Warlock running Wuber (it invites the riders we ASK about). A helper, a
-- stranger or a Warlock who is closed (DR.LeadClosed) leading the group invites nobody: the beacon then says paused.
function DR.CanInvite()
	if not W.InGroup() or DR.IsLeader() then return DR.Role() == "driver" end
	local k = DR.LeaderOf()
	if not k or not DR.TrustKey(k) then return false end
	local peer = DR.peers[k]
	-- a non-Warlock runner is the captain (setting it up makes it so) and invites its own riders
	return peer ~= nil and (peer.role == "L" and not DR.LeadClosed() or (peer.role == "H" and k == DR.CaptainKey()))
end

-- (3.0.0) The key of who leads the group while nobody of us can invite: no rider comes (the button and the status word say so). nil:
-- somebody can, or it is not known yet (a crew Warlock with Wuber whose window has said nothing so far).
function DR.LedByOther()
	local closed = DR.LeadClosed()
	if closed then return closed end
	if DR.Role() ~= "driver" or DR.Mode() == "raid" or not W.InGroup() or DR.CanInvite() then return nil end
	local k = DR.LeaderOf()
	local e = k and DR.CrewEntry(k)
	if e and e.role ~= "helper" and e.app ~= false and not DR.peers[k] then return nil end
	return k
end

-- A helper's window that leads the group hands the lead to a crew Warlock (the captain
-- first), so somebody can invite. Returns the name it went to, or nil.
function DR.LeadTarget()
	if DR.Role() ~= "helper" or not W.InGroup() or not DR.IsLeader() then return nil end
	-- (review 2.2 #6: only while selling - raid summons invite nobody, and the raid's lead stays put)
	if DR.Selling and not DR.Selling() then return nil end
	local pick, pickKey
	local cap = DR.CaptainKey()
	for k, unit in pairs(DR.units) do
		local peer = DR.peers[k]
		if DR.TrustKey(k) and peer and peer.role == "L" and DR.Online(unit) ~= false then -- (3.0.0: one who is offline invites nobody)
			if k == cap then return unit, W.UnitName(unit) or peer.name end
			if not pickKey or k < pickKey then pick, pickKey = unit, k end
		end
	end
	if not pick then return nil end
	return pick, W.UnitName(pick) or pickKey
end

function DR.HandLead(force)
	if not DR.on then return nil end
	if not force and not DR.IsOpen() then return nil end
	if W.InCombat() or W.Restricted() then return nil end -- (3.0.0: the game refuses it there; the step waits)
	local now = GetTime()
	if not force and now - (DR.handLeadAt or -100) < 5 then return nil end
	local unit, name = DR.LeadTarget()
	if not unit then return nil end
	DR.handLeadAt = now
	-- C_PartyInfo.PromoteToLeader(name) on Forever 1.60.1 (not a protected call); the name as invites take it
	local promote = (C_PartyInfo and C_PartyInfo.PromoteToLeader) or rawget(_G, "PromoteToLeader")
	if not name or not W.Try("promote", promote, DR.CleanName(name) or name) then W.Log("crew.lead", "could-not-be-handed-over", name) return nil end
	W.Log("crew.lead", "handed-over", name)
	return name
end

-- The lead handover as a step for a click (PromoteToLeader only from a hardware
-- click, the Readiness pill or the big button): nil, or { unit, name, short, title, run }.
function DR.LeadFix()
	local unit, name = DR.LeadTarget()
	if not unit or not name then return nil end
	local short = W.ShowName(name, "rider")
	return { unit = unit, name = name, short = short, title = W.Lf("Give lead to %s", short),
		run = function() return DR.HandLead(true) end }
end

-- A rider in the line whom a free place could go to.
local function mayInvite(c)
	return c.state == "queued" and not W.LabStranger(c.name) and DR.PlaceOK(c) and askOK(c)
		and not (c.source ~= "manual" and ((DR.ServeHold and DR.ServeHold(c.key)) or leftEarly(c.key)))
		and not (c.seatBack and c.lastInvite and GetTime() - c.lastInvite < DR.AGAIN.BOX + 5) -- (4.2.1: the last one may still be open at them: DR.SeatLost)
end

local function raidQuestion()
	local q = rawget(_G, "CONVERT_TO_RAID")
	if type(q) == "string" and q ~= "" then return q end
	return W.L["Convert to raid"]
end

-- (3.0.0) A rider only the crew's windows heard is invited by itself DR.CREW_INVITES times in five minutes (sent again
-- after "already in a group" counts too); after that they are a row for one click (crewAsk) until they ask here themselves.
DR.CREW_INVITES = 2
local CREW_SPAN = 300
local crewSent = {} -- rider key -> { when, ... }

local function crewSpent(key)
	local list, now = crewSent[key], GetTime()
	while list and list[1] and now - list[1] >= CREW_SPAN do table.remove(list, 1) end
	if list and not list[1] then crewSent[key], list = nil, nil end
	return list ~= nil and #list >= DR.CREW_INVITES
end

-- (3.0.0) A rider only the crew heard who has waited DR.CREW_TURN seconds is not passed by one who came later any more: the
-- next free place is theirs, the longest waiting first. While nobody comes on such an invite the next turn is that long
-- after it, after a second and a third in a row twice and three times as long. Once one came: no wait between turns.
DR.CREW_TURN = 120
local function crewTurn(pick, now)
	if now - crewAt < DR.CREW_TURN * math.min(crewSince, 3) then return nil end
	for _, c in ipairs(DR.Sorted()) do
		if DR.Later(c) and mayInvite(c) then return c.order < pick.order and now - c.at >= DR.CREW_TURN and c or nil end
	end
end

local function crewNoted(c)
	if c.asksAgain then crewAt, crewSince = GetTime(), crewSince + 1 end -- (4.2.1: the same turns for who waits behind the others)
	if not c.crewOnly then return end
	c.crewOnly, crewAt, crewSince = "invited", GetTime(), crewSince + 1
	for k in pairs(crewSent) do crewSpent(k) end
	local list = crewSent[c.key] or {}
	crewSent[c.key] = list
	list[#list + 1] = GetTime()
end

-- The invite itself (DR.PumpInvites, and DR.Invite's row click): marks them invited, tells the crew.
local function inviteOne(pick, now, converts, byHand)
	if W.LabStranger(pick.name) then return end -- (test builds only: a private test driver)
	local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or rawget(_G, "InviteUnit")
	if not W.Try("invite", invite, pick.name) then
		W.Log("invite.failed", W.IsBlocked("invite") and "switched-off-after-a-refusal" or "call-failed", pick.key)
		return
	end
	W.LogState("invite.held", false)
	DR.lastInviteAt = now
	inviteLog[#inviteLog + 1] = now
	if DR.customers[pick.key] ~= pick or pick.state ~= "queued" then return end
	pick.invitedAt, pick.lastInvite = now, now
	pick.turned, pick.turnedAt, pick.turnedKey, pick.noSeat = nil, nil, nil, nil
	pick.autoInvited = not byHand or nil
	if not byHand then crewNoted(pick) end
	DR.SetState(pick, "invited")
	DR.Send("ASK", pick.name, "invited", pick.station, pick.price)
	if converts and not DR.raidHint then
		DR.raidHint = true
		DR.Alert(W.Lf("The game asks \"%s\" - say yes so %s can join.", raidQuestion(), W.ShowName(pick.name, "rider")), "info")
	end
end

-- (r30) Room for an invite now, the timer's and a click's alike: false, or true and converts (to a raid).
local function inviteRoom(opts, now, sweep)
	if DR.IsPaused and DR.IsPaused() and open() then return false, nil, "i-am-paused" end
	local why = DR.AutoPauseReason and DR.AutoPauseReason() -- (driver auto pause)
	if why then return false, nil, "waits-" .. why end
	if DR.inviteHold and now < DR.inviteHold then return false, nil, "game-said-group-full" end
	if now - (DR.lastInviteAt or -100) < 1.5 then return false end
	-- a hearth or teleport on its way: nobody is invited to the place we leave
	if DR.Travelling() then return false, nil, "i-am-casting-a-way-out" end
	if sweep then DR.PlaceSweep() end
	while inviteLog[1] and now - inviteLog[1] > 60 do table.remove(inviteLog, 1) end
	local cap = opts.inviteCap or 12
	if DR.MultiStation and DR.MultiStation() then cap = math.max(cap, 12) end -- SPEC4 2.3
	if #inviteLog >= cap then return false, nil, "my-invites-for-this-minute-are-used" end
	local size, pending = DR.GroupSize(), DR.InvitedSeats() -- (4.2.1: the seats that open invites keep)
	if size + pending >= DR.MaxGroup() then return false, nil, "my-group-is-at-its-largest" end
	if not DR.InRaid() and size + pending >= 5 then return pending == 0, true, "party-full-and-an-invite-is-out" end
	return true, false
end

-- (3.0.0, for the log) Why nobody is invited just now, said once while the first in the line waits for it.
local function heldUp(why)
	local first
	for _, c in pairs(DR.customers) do
		if c.state == "queued" and (not first or c.order < first.order) then first = c end
	end
	if why and first then W.LogState("invite.held", why, first.key) end
end

-- (r30 HUNT-12) Whisper invites off: a queued rider's row click invites them when the timer would (switch on).
function DR.ClickInvites(c)
	if type(c) ~= "table" or c.state ~= "queued" or o().autoInvite or not DR.on then return false end
	if not (DR.Role() == "driver" and mayServe(c) and DR.IsLeader() and not W.IsBlocked("invite")) then return false end
	return DR.PlaceOK(c) and askOK(c) and inviteRoom(o(), GetTime()) and true or false
end

-- Invite a lead now, or a queued rider (DR.ClickInvites), from the driver's click (never a timer).
function DR.Invite(c)
	if not c then return nil end
	if not DR.ClickInvites(c) then
		-- (HUNT-122) one tap on a lead invites too: it is queued, then invited when the click may invite
		local made = DR.Request(c.name, "manual", c.msg)
		if not (made and DR.ClickInvites(made)) then
			if not made then W.Log("invite.held", "click-but-the-request-was-not-taken", c.key) else heldUp(select(3, inviteRoom(o(), GetTime()))) end
			return made
		end
		c = made
	end
	DR.missed[c.key] = nil
	inviteOne(c, GetTime(), select(2, inviteRoom(o(), GetTime())), true)
	return c
end

-- (2.9.6) "X is already in a group." The game says it of a rider who joined somebody, and also while anybody else's invite is
-- still open at the rider (60 s at most). The invite goes out again after these waits, within its own time (inviteTimeout,
-- from the first one), or at once when the rider's Wuber asks again (Drive.Net onAgain). A rider's Wuber from 2.9.6 says when
-- they sit in another group (DR.InOtherGroup), so for them all the waits run while nothing says so; an older one cannot tell
-- the two apart: the first two. Without Wuber, or with one that names no version: none. After the last one the row goes back
-- to the leads. c.turned: how many were turned away, since c.turnedAt; c.turnedKey: the wait that runs now.
-- (4.2.1) Whether a seat is kept for them meanwhile: DR.StillGrouped.
DR.INVITE_AGAIN = { 4, 8, 12, 18, 22 }
local function againTimes(c)
	if W.VerAtLeast(c.wuberVer, "2.9.6") then return #DR.INVITE_AGAIN end
	return (c.wuberVer or not c.wuberRide and DR.HasWuber and DR.HasWuber(c)) and math.min(2, #DR.INVITE_AGAIN) or 0
end
function DR.TurnedAway(c)
	local n = (c.turned or 0) + 1
	if c.state ~= "invited" or DR.units[c.key] or n > againTimes(c) or c.crewOnly and crewSpent(c.key) then return false end
	W.Log("invite.failed", "game-says-already-in-a-group", c.key, "asked-again-soon")
	local wait, run = DR.INVITE_AGAIN[n], {}
	c.turned, c.turnedAt, c.turnedKey = n, c.turnedAt or GetTime(), run
	W.After(wait, function()
		if DR.customers[c.key] == c and c.turnedKey == run then DR.InviteAgain(c.key) end
	end)
	return true
end

-- The rider is in another group: the row goes back to the leads, "already in a group", and expires DR.LEAD_TTL_BUSY after the
-- first invite that was turned away (their Wuber then hears why).
local function toLeads(c)
	W.Log("invite.failed", "in-another-group", c.key)
	c.busy, c.busyTold, c.heardBy = true, nil, myKey()
	c.busyLife = math.max(5, (DR.LEAD_TTL_BUSY or 30) - (GetTime() - (c.turnedAt or GetTime())))
	c.turnedKey = nil
	local wasInvited = c.state == "invited"
	DR.SetState(c, "lead")
	-- the crew's other windows hear it, or they keep him invited and Busy for the invite timeout
	if wasInvited and W.InGroup() then DR.Send("DROP", c.name) end
end

-- (2.9.6) The rider's own Wuber says that they sit in another group: no more invites until they have left it.
function DR.InOtherGroup(key)
	local c = DR.customers[key]
	if not c or c.state ~= "invited" or DR.units[key] then return false end
	if not c.turnedKey then noteGrouped(key) end -- (4.2.1: their word came before the game's)
	toLeads(c)
	return true
end

-- Whether this minute's invites are used up, but for the last ones (keep), which are left for other riders.
local function usedUp(opts, keep) return #inviteLog >= math.max(1, (opts.inviteCap or 12) - keep) end
-- (4.2.1) Whether one of this minute's invites may go to this rider.
local function inviteLeft(c, opts)
	local e = saidGrouped[c.key]
	return not usedUp(opts, DR.AGAIN.LEFT) or not c.asksAgain and not (e and e.n >= DR.AGAIN.GROUPED)
end

-- Whether a turned-away invite may go out again now: true; "wait" (a pause, a hearth on its way, no room: at the next try); or
-- "over": this window invites nobody any more (closed, raid summons, somebody else leads, my own switch is off), or not them.
-- (4.2.1) seatless: no seat was kept for this rider.
local function mayAgain(c, opts, now, seatless)
	if not (DR.on and mayServe(c)) or DR.Role() ~= "driver" or not DR.IsLeader() or W.IsBlocked("invite") or c.autoInvited and not opts.autoInvite then return "over" end
	if DR.db.blocklist[c.key] or not DR.PlaceOK(c) or c.source ~= "manual" and DR.ServeHold and DR.ServeHold(c.key) then return "over" end
	-- ("shards": this rider is among those the last ones are kept for)
	if DR.IsPaused() and open() or (DR.AutoPauseReason() or "shards") ~= "shards" or DR.Travelling() or c.offlineAt or (DR.inviteHold and now < DR.inviteHold) then return "wait" end
	-- (some of the minute's invites are left for the other riders)
	local size, most = DR.GroupSize(), seatless and not DR.InRaid() and math.min(5, DR.MaxGroup()) or DR.MaxGroup()
	if size >= most or size + DR.InvitedSeats() > most or usedUp(opts, seatless and DR.AGAIN.LEFT or 2) then return "wait" end
	return true
end

-- The invite once more, for a rider whose last one was turned away. Returns whether it went out.
-- (4.2.1) said: their own Wuber asks for it, because nothing is in the way any more.
DR.GROUP_BACK = 3 -- times in one ride
function DR.InviteAgain(key, said)
	local c = DR.customers[key]
	if said then saidLeft(key) end
	if c and c.state == "lead" and c.busy and c.wuberRide and (c.groupBack or 0) < DR.GROUP_BACK and DR.on and open() then
		-- they have left the other group and still want this ride: in the queue again, at their old place and fare
		c.groupBack, c.busy, c.busyTold, c.invitedAt = (c.groupBack or 0) + 1, nil, nil, nil
		c.lineAgain = true -- (4.2.1: still the same ride, however long ago they asked: Drive.Net stateChanged)
		DR.SetState(c, "queued")
		if W.InGroup() then DR.Send("ASK", c.name, DR.IsLeader() and "queued" or "", c.station, c.price) end
		return false
	end
	if not (c and c.turnedKey) then return false end
	local seatless = DR.StillGrouped(c)
	c.turnedKey, c.lastInvite = nil, nil
	if c.state ~= "invited" or DR.units[key] then return false end
	local opts, now = o(), GetTime()
	while inviteLog[1] and now - inviteLog[1] > 60 do table.remove(inviteLog, 1) end
	local may = mayAgain(c, opts, now, seatless)
	if may ~= true then
		W.Log("invite.held", may == "over" and "no-second-try-any-more" or "second-try-waits", key)
		if may == "over" or not DR.TurnedAway(c) then toLeads(c) end
		return false
	end
	local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or rawget(_G, "InviteUnit")
	if not W.Try("invite", invite, c.name) then toLeads(c) return false end
	W.Log("invite.again", "turned-away-before", key)
	DR.lastInviteAt, c.lastInvite = now, now
	inviteLog[#inviteLog + 1] = now
	crewNoted(c)
	return true
end

-- Next queued rider who would be invited when there is room (shared with Drive.Plan step 3), but for a turn of the crew's (crewTurn).
function DR.NextWaiting()
	for _, c in ipairs(DR.Sorted()) do
		if mayInvite(c) then return c end
	end
end

-- (3.0.0) What stops every invite until somebody does something about it, or nil
-- (served: closed, but there is a rider who has paid, stayedNext)
local function shut(opts, served)
	return not open() and not served and "i-am-closed" or not opts.autoInvite and "inviting-by-itself-is-off" or W.IsBlocked("invite") and "switched-off-after-a-refusal"
		or not DR.IsLeader() and "i-do-not-lead-the-group" or nil
end

-- (3.0.0) Why the next rider is not invited this moment, for the big button and the log (Drive.Plan): the pump's own answer, nothing is sent
function DR.WhyNoInvite()
	local why = shut(o(), DR.StayedNext())
	if why then return why end
	local room, _, full = inviteRoom(o(), GetTime())
	if not room then return full or "an-invite-went-out-a-moment-ago" end
	return DR.NextWaiting() and "the-invite-goes-out-in-a-moment" or "wants-another-place-or-is-on-hold"
end

-- (3.0.3) Closed: the first in the line who had paid by then, or nil
local function stayedNext()
	if open() or DR.Mode() == "raid" then return nil end
	local first
	for _, c in pairs(DR.customers) do
		if c.stayed and mayInvite(c) and (not first or byOrder(c, first)) then first = c end
	end
	return first
end
DR.StayedNext = stayedNext

function DR.PumpInvites()
	local opts, now = o(), GetTime()
	if not DR.on or DR.Role() ~= "driver" then return end
	local owed = stayedNext()
	local stop = shut(opts, owed)
	if stop then heldUp(stop) return end
	local room, converts, why = inviteRoom(opts, now, true)
	if not room then heldUp(why) return end
	local pick = owed or DR.NextWaiting()
	if not pick then heldUp("wants-another-place-or-is-on-hold") return end
	pick = not owed and crewTurn(pick, now) or pick
	-- (4.2.1) no invite of this minute is left for this rider (inviteLeft): the next one in line who may have one
	if not owed and not inviteLeft(pick, opts) then
		pick = nil
		for _, c in ipairs(DR.Sorted()) do if not pick and mayInvite(c) and inviteLeft(c, opts) then pick = c end end
		if not pick then heldUp("my-invites-for-this-minute-are-used") return end
	end
	inviteOne(pick, now, converts)
end

-- (left before the summon) unpaid riders who left or declined before the summon: [key] = { key, name, at, why }, memory only (30m).
local EARLY = { invited = true, joined = true, summoning = true }

local function noteLeftEarly(c, why)
	if type(c) ~= "table" or not c.key or not EARLY[c.state] then return end
	if (c.paid or 0) > 0 or c.prepaid or c.gifted or c.cameWith or c.helperOf then return end
	if DR.BlockEntry and DR.BlockEntry(c.key) then return end
	-- (2.7.0) a ride they took up (accepted summon) or finished a short while ago: leaving is no walk-out
	local done = DR.finished[c.key]
	if c.summonAccepted or (done and GetTime() - done <= DR.LEFT_EARLY_KEEP) then return end
	-- (2.7.0) their summon did not go through: leaving after that is no walk-out
	if c.summonFailed or c.cancelled then return end -- (nor after calling off)
	local asked = c.source ~= "group" or c.wuberRide ~= nil or c.msg ~= nil
	W.Log("ride.left-early", why, c.key, asked and "next-ask-is-only-listed" or nil)
	DR.leftEarly[c.key] = { key = c.key, name = c.name, at = GetTime(), why = why, asked = asked }
end

local function toPattern(fmt)
	if type(fmt) ~= "string" or fmt == "" then return nil end
	local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
	p = p:gsub("%%%d+%%%$s", "(.+)"):gsub("%%s", "(.+)")
	return "^" .. p .. "$"
end

local SYSTEM = {
	{ global = "ERR_DECLINE_GROUP_S", what = "declined" },
	{ global = "ERR_ALREADY_IN_GROUP_S", what = "grouped" },
	{ global = "ERR_BAD_PLAYER_NAME_S", what = "missing" },
	{ global = "ERR_IGNORING_YOU_S", what = "declined" },
}
local systemPatterns

local function bouncedRow(key) return (W.fallback and W.fallback.bounced and W.fallback.bounced[key]) ~= nil end

W.On("CHAT_MSG_SYSTEM", function(text)
	if not DR.on then return end
	text = str(text)
	if not text then return end
	local nf = type(W.NotFoundName) == "function" and W.NotFoundName(text)
	if nf then
		local c = not W.OddSpelling(nf) and DR.Find(nf)
		if c and (c.state == "queued" or c.state == "invited") then
			c.offlineAt = c.offlineAt or GetTime()
			W.Log("ride.not-found", "game-says-no-player-of-that-name", c.key, c.state)
			c.bounced = bouncedRow(c.key) -- (a whisper of ours: Net.Rides, before this one, wrote it down)
		end
		return
	end
	if not open() then return end
	if text == rawget(_G, "ERR_GROUP_FULL") then
		local t = GetTime()
		DR.inviteHold = t + 15
		W.Log("invite.failed", "game-says-group-full")
		local recent, latest, latestAt = {}, nil, -1
		for k, c in pairs(DR.customers) do
			if c.state == "invited" and not DR.units[k] then
				local invAt = tonumber(c.invitedAt) or 0
				if (t - invAt) <= 5 then
					recent[#recent + 1] = c
				elseif invAt > latestAt then
					latest, latestAt = c, invAt
				end
			end
		end
		if #recent == 0 and latest then recent[1] = latest end
		for _, c in ipairs(recent) do
			if c.crewOnly and c.autoInvited and crewSent[c.key] then table.remove(crewSent[c.key]) end -- (it never reached them)
			DR.SeatLost(c, true) -- (4.2.1: in line again as before, and now their ride stays theirs also when they asked more than ten minutes ago)
		end
		return
	end
	if not systemPatterns then
		systemPatterns = {}
		for _, s in ipairs(SYSTEM) do
			local p = toPattern(rawget(_G, s.global))
			if p then systemPatterns[#systemPatterns + 1] = { pattern = p, what = s.what } end
		end
	end
	for _, s in ipairs(systemPatterns) do
		local who = text:match(s.pattern)
		if who then
			local c = DR.Find(who)
			DR.inviteMisses = 0
			if c and (c.state == "invited" or c.state == "queued") then
				if s.what == "grouped" then
					noteGrouped(c.key)
					if not DR.TurnedAway(c) then toLeads(c) end -- (else asked again in a moment)
				else
					-- (4.2.1) The game's box closes by itself when nobody answers it, and the game may say "declines" then too. That was not their
					-- answer when they had no seat (DR.SeatLost), or are in line again by now. No box is open any more, so the next invite need not wait
					local over = s.what == "declined" and c.lastInvite and GetTime() - c.lastInvite >= DR.AGAIN.BOX - 5
					if over and (c.state == "queued" and c.lineAgain or DR.SeatLost(c)) then c.lastInvite = nil return end
					if s.what == "declined" and c.state == "invited" then noteLeftEarly(c, "declined") end
					DR.Remove(c, s.what)
				end
			end
			return
		end
	end
end)

---------------------------------------------------------------------------
-- The group
---------------------------------------------------------------------------

-- Who decides that a rider who left owed the fare: one window only (the others learn it from
-- its BLK). The caster's; with the caster gone, the leader's when it is crew, else the captain.
DR.owing = DR.owing or {} -- [key] = { c, at, grace, look }: left owing, decided after DR.OWING_GRACE (look: by another window, a row here)
DR.OWING_GRACE = 10
DR.leftUnpaid = DR.leftUnpaid or {} -- [key] = { key, name, due, at, c }: left within 30s after summon, unpaid (unaccepted)
DR.LEFT_UNPAID_WINDOW = 30

function DR.DecidesNonPayer(c)
	local caster = c and c.caster
	if caster == myKey() then return true end
	if caster and DR.units[caster] and DR.peers[caster] then return false end
	if DR.IsLeader() then return true end
	for k in pairs(DR.units) do
		if DR.IsLeaderKey(k) and DR.TrustKey(k) and DR.peers[k] then return false end
	end
	return DR.IsCaptain()
end

-- (AUD-20) set by DR.SyncRoster: this window left its group itself (it is out of a group now and more than
-- one other member was there), so the riders it no longer sees are still there, not walk-outs. With one
-- other member it is that member who left (a rider walking out of a two-person party).
local selfLeft, unread = false, false

local function left(c)
	if DR.GuildHouseCheck then DR.GuildHouseCheck(c) end -- (3.0.0) a booked guild ride on the house: leaving is no walk-out
	if c.state == "done" then
		DR.Remove(c, "done")
	elseif c.state == "paid" then
		-- (this window left, or a name could not be read: they did not go, so being seen again is no new ride)
		c.gone, c.goneAt = true, (selfLeft or unread) and math.huge or GetTime() -- the thanks can still go out
	else
		local now = GetTime()
		-- (AUD-20) this window left the group itself: the rider is still there, not a walk-out
		if c.state == "arrived" and (c.tries or 0) > 0 and not c.walked and not c.gifted and not selfLeft and DR.DecidesNonPayer(c) then
			-- with crew windows about, a PAID may still be on its way: decided in a moment; a solo driver waits 2 s for the trade timers
			-- (4.2.1) a row to decide on too, when the crew Warlock who summoned them has gone and is no window of my own
			local by = c.caster ~= myKey() and DR.SummonerHasApp(c.caster) and not DR.SteerKey(c.caster) or nil
			DR.owing[c.key] = { c = c, at = now, grace = crewHere() and DR.OWING_GRACE or 2, look = by }
			W.Log("pay.owing", "left-after-landing", c.key, DR.Due(c))
		elseif (c.state == "summoning" or c.state == "waiting") and (c.tries or 0) > 0 and not c.walked and not c.saidNo and not selfLeft and DR.DecidesNonPayer(c) and DR.Due(c) > 0 then
			if c.summonAccepted then
				DR.SetState(c, "arrived")
				DR.owing[c.key] = { c = c, at = now, grace = crewHere() and DR.OWING_GRACE or 2 }
			else
				local ref = c.endAt or (c.state == "summoning" and (c.castAt or c.at)) or c.at
				-- (called off, and no word from the game that they took the summon: they owe nothing)
				if ref and not (c.cancelled and DR.SummonTaken(c.key) ~= true) and now - ref <= DR.LEFT_UNPAID_WINDOW and not DR.owing[c.key] and not (DR.BlockEntry and DR.BlockEntry(c.key)) then
					DR.leftUnpaid[c.key] = DR.leftUnpaid[c.key] or { key = c.key, name = c.name, due = DR.Due(c), at = now, c = c }
				end
			end
		end
		-- (2.9.6) another window of the crew decides (a hired Warlock who summoned them): the captain gets the row too, once
		-- that window has decided and unless its block counts here
		if c.state == "arrived" and (c.tries or 0) > 0 and not c.walked and not c.gifted and not selfLeft and not DR.owing[c.key]
			and DR.IsCaptain() and o().autoBlock then
			DR.owing[c.key] = { c = c, at = now, grace = DR.OWING_GRACE + 3, look = true }
		end
		-- (left before the summon) kept a while so the driver can still block them
		if not selfLeft and not DR.owing[c.key] and not DR.leftUnpaid[c.key] then noteLeftEarly(c, "left") end
		DR.Remove(c, "left")
		DR.OwingTick(now)
	end
end

-- A rider who left owing, for the driver to decide (Block, or let it go): the row of DR.LeftUnpaidList.
local function listUnpaid(c, now)
	if c.lookedAt or DR.Due(c) <= 0 or DR.leftUnpaid[c.key] or DR.BlockEntry and DR.BlockEntry(c.key) then return end
	DR.leftUnpaid[c.key] = { key = c.key, name = c.name, due = DR.Due(c), at = now, c = c }
	DR.Changed()
end

function DR.LeftUnpaidList()
	local out = {}
	for _, e in pairs(DR.leftUnpaid) do out[#out + 1] = e end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return (a.key or "") < (b.key or "")
	end)
	return out
end

function DR.BlockLeftUnpaid(key)
	local e = key and DR.leftUnpaid[key]
	if not e then return false end
	DR.leftUnpaid[key] = nil
	if DR.Blacklist then
		local reason = (DR.NONPAY_REASON or "left without paying") .. " (" .. W.Money(e.due or 0) .. ")"
		DR.Blacklist(e.name, reason, false, nil, true, true)
	end
	DR.Changed()
	return true
end

function DR.DismissLeftUnpaid(key)
	local e = key and DR.leftUnpaid[key]
	if not e then return false end
	if e.c then e.c.lookedAt = true end -- (another window's word about this ride does not bring the row back)
	DR.leftUnpaid[key] = nil
	DR.Changed()
	return true
end

-- Summon-accepted report (kind Y, 1 field: rideId) from the rider's own Wuber.
function Mod.heard(_, _, key, fields)
	key = W.Key(str(key))
	if not key or key == "" or key == myKey() then return false end
	local id = type(fields) == "table" and str(fields[1]) or nil
	if not id or id == "" then return false end
	local c = DR.customers[key]
	if c and (not c.wuberRide or c.wuberRide == id) then
		c.summonAccepted = true
		return true
	end
	local now = GetTime()
	local u = DR.leftUnpaid[key]
	local rc = (u and u.c) or (DR.recentLeft[key] and DR.recentLeft[key].c)
	-- (3.0.0) gone with the summon on their screen, and they took it after all: what they had paid was for that one
	if rc and (not rc.wuberRide or rc.wuberRide == id) and (rc.tries or 0) > 0 and (rc.paid or 0) > 0 and DR.EarlyPaid(key) > 0 then DR.GaveBack(key, rc.paid) end
	if rc and (not rc.wuberRide or rc.wuberRide == id) and (rc.tries or 0) > 0 and not rc.walked and DR.DecidesNonPayer(rc) and DR.Due(rc) > 0 then
		DR.leftUnpaid[key] = nil
		rc.summonAccepted = true
		if rc.state ~= "arrived" then DR.SetState(rc, "arrived") end
		if not DR.owing[key] and not (DR.BlockEntry and DR.BlockEntry(key)) then
			DR.owing[key] = { c = rc, at = now, grace = crewHere() and DR.OWING_GRACE or 2 }
			DR.OwingTick(now)
		end
		DR.Changed()
		return true
	end
	return false
end

-- (2.7.0) "No summon here" (V nosummon, handed on by Net.Requests; 1 field: rideId) from the rider's own Wuber: the game never asked them. Not
-- believed while the ritual for them is still running (their clickers may be slow), here or in a crew window.
function Mod.unheard(_, _, key, fields)
	key = W.Key(str(key))
	local c = key and DR.customers[key]
	local id = type(fields) == "table" and str(fields[1]) or nil
	if not c or not id or c.wuberRide ~= id or c.summonAccepted then return false end
	if c.state ~= "waiting" and not (c.state == "summoning" and c.caster == myKey()) then return false end
	if DR.cast and W.Key(DR.cast.name or "") == key then return false end
	if DR.SummonPending and DR.SummonPending(c) then return false end
	-- (3.0.0) nor when the game itself shows that they took it
	DR.SummonLook()
	if DR.SummonTaken(key) then return false end
	DR.Do("FAIL", c.name)
	return true
end

-- 2.8.1 BALLER MODE: driver-side text "<rider> went BALLER: +5g" (or "+2g 50s" during WUBER HOUR) and kind U receiver.
function DR.BallerLine(c)
	local who = type(c) == "table" and str(c.name) or str(c)
	if not who or who == "" then return nil end
	local shown = type(W.ShowName) == "function" and W.ShowName(who, "rider") or who
	local tip = type(W.BallerTipFor) == "function" and W.BallerTipFor(type(c) == "table" and c or nil) or (W.BALLER_TIP or 50000)
	if tip ~= (W.BALLER_TIP or 50000) then
		return W.Lf("%s went BALLER: +%s", shown, W.Money(tip))
	end
	return W.Lf("%s went BALLER: +5g", shown)
end

function Mod.heardBaller(_, _, key, id, flag, arg4)
	key = W.Key(str(key))
	if not key or key == "" or key == myKey() then return false end
	local c = DR.customers[key]
	if not c then return false end
	-- (2.8.2) only the customer's own ride: both ids present and equal (c.rideId: the ride id learned for a customer who
	-- did not come by a Wuber request, as kind Y matches it)
	local mine = c.wuberRide or c.rideId
	if not mine or not id or id == "" or mine ~= id then return false end
	if flag == "1" or flag == "2" then
		local was = c.baller == true
		c.baller = true
		local whTip = W.BALLER_HOUR_TIP or 25000
		if c.wuberHour and tonumber(arg4) == whTip then
			c.ballerTip = whTip
		elseif not was or not c.ballerTip then
			c.ballerTip = W.BALLER_TIP or 50000
		end
		if not was and not c.ballerSaid then -- (once a ride)
			c.ballerSaid = true
			local line = DR.BallerLine(c)
			W.Fire("DRIVE_BALLER", c.name, c.ballerTip, c, line)
			if type(W.UI) == "table" and type(W.UI.Toast) == "function" and line then
				W.Safe("baller toast", W.UI.Toast, line, "gold")
			end
		end
		DR.Changed()
		return true
	elseif flag == "0" then
		if c.baller then
			c.baller = nil
			c.ballerTip = nil
			DR.Changed()
		end
		return true
	end
	return false
end

-- Riders who left owing: blocked (or reported) once the grace is over and they still owe. Not while their gold lies in the open trade
-- here, or in one that closed and is not counted yet.
function DR.OwingTick(now)
	for k, e in pairs(DR.owing) do
		if now - e.at >= (e.grace or 0) and not (DR.trade and DR.trade.key == k and (DR.trade.money or 0) > 0 or DR.JustTraded and DR.JustTraded(k)) then
			-- (3.0.0) asked once more: the guild roster may have come since they left. While it is on its way nothing is decided
			DR.GuildHouseLook(e.c)
			if DR.GuildHouseCheck(e.c) or not DR.GuildHouseWaits(e.c, now - e.at) then
				DR.owing[k] = nil
				W.Log("pay.owing", DR.Due(e.c) <= 0 and "paid-after-all" or (e.c.crewSays or e.c.calledOff or e.look or e.c.spared) and "row-for-me-to-decide" or "left-without-paying", k, DR.Due(e.c))
				if e.c.crewSays or e.c.calledOff or e.look then listUnpaid(e.c, now) -- (a crew window says it is settled, or decides it: a row for the driver, no block by itself)
				elseif DR.Due(e.c) > 0 and DR.NonPayer then DR.NonPayer(e.c) end
			end
		end
	end
end

-- The rider a hand-invited stranger most likely came with (someone waiting for a summon).
local function waitingRider()
	local best
	for _, c in pairs(DR.customers) do
		if (c.state == "joined" or c.state == "summoning" or c.state == "waiting") and not c.cameWith then
			if not best or c.order > best.order then best = c end
		end
	end
	return best
end

-- (AUD-28) a group member whose name reads "Unknown" for a moment (loading screen, party to raid) is
-- missing from DR.Roster: while the roster is short, nobody is dropped, and the roster is looked at
-- again in a few seconds (a name coming back fires no roster event of its own). For RECHECK_FOR seconds
-- at most: a name that stays unreadable must not hold the list for good (then: as before AUD-28).
local RECHECK_SECS, RECHECK_FOR = 3, 15
local recheckDue = false
local shortSince -- GetTime() when the roster was first seen short (nil: it is whole)
local function recheckRoster()
	recheckDue = false
	if DR.on then DR.SyncRoster() DR.Changed() end
end

function DR.SyncRoster()
	if not DR.db then return end
	if not DR.InRaid() and not W.InGroup() and next(DR.units) == nil and not shortSince and not recheckDue then
		local need = false
		for _, c in pairs(DR.customers) do
			if type(c) == "table" and RANK[c.state] and RANK[c.state] >= RANK.joined then
				need = true
				break
			end
		end
		if not need then return end
	end
	local now = GetTime()
	local units = {}
	local roster = DR.Roster()
	local isOpen = open()
	local short = W.InGroup() and #roster < DR.GroupSize() - 1
	unread = short
	if not short then
		shortSince = nil
	elseif not shortSince then
		shortSince = now
	elseif now - shortSince > RECHECK_FOR then
		short = false
	end
	if short and not recheckDue then
		recheckDue = true
		W.After(RECHECK_SECS, recheckRoster)
	end
	DR.rosterShort = short -- (Drive.Raid: who is missing now may be there)
	-- the group member is the record's person when the GUID says so, whatever the spelling of the name
	local claimed = {}
	for _, m in ipairs(roster) do claimed[m.key] = true end
	for _, m in ipairs(roster) do
		local unitGuid = rawget(_G, "UnitGUID")
		local ok, g = false, nil
		if type(unitGuid) == "function" then ok, g = pcall(unitGuid, m.unit) end
		m.guid = ok and realGuid(g) or nil
		if m.guid then
			local own = DR.customers[m.key]
			if own then
				own.guid = own.guid or m.guid
			else
				local k = DR.KeyOfGuid(m.guid)
				if k and not claimed[k] then claimed[k], m.key = true, k end
			end
		end
	end
	for _, m in ipairs(roster) do units[m.key] = m.unit end
	local ld = W.Mod and W.Mod("Drive.Leads"); if ld and ld.RaidJoinSound then ld.RaidJoinSound(roster, isOpen, now) end
	local fresh = {}
	for _, m in ipairs(roster) do
		if not DR.NeverRider(m.key) then
			local c = DR.customers[m.key] or isOpen and DR.Online(m.unit) ~= false and lineBack(m.key) or nil
			if not c then
				c = DR.Mode() ~= "raid" and stopBack(m.key) or nil -- (3.0.3) they took the invite from before my Stop
				if c and (DR.IsLeader() or DR.IsCaptain()) then DR.Send("ADD", c.name, c.station) end -- (an older window of the crew forgot them, also one that leads)
			end
			if c then
				-- (3.0.0) a ride nobody paid for (a gift, a guild ride, a crew member's) never comes back as one with a fare: they ask anew
				local back = c.gone and c.state == "paid" and not (c.gifted or c.crewRide or c.guildHouse or c.guildGift)
					and (not c.goneAt or now - c.goneAt >= DR.BACK_AFTER)
				c.name, c.gone, c.goneAt = m.name, nil, nil
				if back and isOpen and DR.Role() == "driver" then
					-- (2.9.25) paid, left, and in the group again while the thank-you was still open: a new ride, not a finished rider to remove
					resetRide(c)
					c.joinedAt = now
					-- (3.0.0) a clicker's window decides nothing: told by the captain's alone, or it would take the second fare for a tip.
					-- Before the row's own news (DRIVE_STATE), which that window then keeps
					if DR.IsCaptain() then DR.Send("ADD", c.name, c.station) end
					DR.SetState(c, "joined")
				end
				if DR.Online(m.unit) ~= false then c.offlineAt = nil end
				if RANK[c.state] < RANK.joined and not c.cameWith then
					if c.state == "invited" then DR.inviteMisses = 0 end
					-- (the fare stays the one locked when they asked)
					c.joinedAt = now
					if c.wuberPrice then c.price = c.wuberPrice end
					-- a lead who asked for another place, invited by hand: the driver's choice, said
					if c.state == "lead" and c.askedFor then
						DR.Alert(W.Lf("%s joined, but asked for %s.", W.ShowName(c.name, "rider"), c.askedFor), "info")
					end
					DR.SetState(c, "joined")				end
			elseif DR.moved[m.key] and DR.moved[m.key].invited and now - (DR.moved[m.key].at or now) < DR.MOVED_TTL then
				-- the invite for a place we left, accepted late: not a rider (owed the sorry whisper)
				DR.ignored[m.key] = true
				W.Log("ride.ignored", "joined-late-for-a-place-i-left", m.key)
			elseif DR.lateYes[m.key] and now - DR.lateYes[m.key] <= DR.LATE_YES then
				DR.ignored[m.key] = true
				W.Log("ride.ignored", "joined-after-they-cancelled", m.key)
				if DR.IsLeader() then DR.Send("DROP", m.name) end -- (the crew windows list whoever joins)
			elseif not isOpen and DR.Role() == "driver" and DR.Mode() ~= "raid" then
				W.LogState("ride.ignored", "joined-while-i-am-closed", m.key, nil, "join" .. m.key)
			elseif isOpen and not DR.ignored[m.key] and DR.Role() == "driver" and DR.Online(m.unit) ~= false then
				fresh[#fresh + 1] = m
			end
		end
	end
	local hadOthers = 0
	for _ in pairs(DR.units) do hadOthers = hadOthers + 1 end
	selfLeft = hadOthers >= 2 and not W.InGroup()
	DR.units = units
	-- invited by hand: a rider all the same, unless they came along while a rider waits for
	-- a summon (a friend who clicks): then a "came with" row the driver can mark "Helper".
	-- Only the leader knows whom it invited, so only the leader decides; the other crew
	-- windows are told (DROP: not billed there either).
	local leads = DR.IsLeader()
	for _, m in ipairs(fresh) do
		local with = leads and waitingRider() or nil
		if with and not DR.units[with.key] then with = nil end
		if with then
			local c = create(m.name, "lead", "group")
			c.guid = m.guid
			c.cameWith, c.helperOf, c.heardBy, c.msg = with.name, with.name, myKey(), nil
			DR.Send("DROP", m.name)
		else
			local c = create(m.name, "joined", "group")
			c.guid = m.guid
			c.joinedAt = now
			-- (3.0.0) given away, and out of the group for a moment before the summon: still given away (each crew window has it in its own row)
			local was = DR.recentLeft[m.key]
			if was and now - was.at <= DR.LEFT_KEEP and was.c.gifted and not was.c.crewRide and RANK[was.c.state] < RANK.arrived then
				c.gifted, c.guildGift = true, was.c.guildHouse or was.c.guildGift
				if DR.IsCaptain() then DR.SendState(c) end -- (a clicker's window has no row of its own for them)
			end
		end
	end
	if short then return end -- (AUD-28) a name reads Unknown: who left is decided on the next look
	for key in pairs(DR.peers) do
		if not units[key] then DR.peers[key] = nil end
	end
	for key in pairs(DR.told or {}) do
		if not units[key] then DR.told[key] = nil end
	end
	for key in pairs(DR.apps) do
		if not units[key] then DR.apps[key] = nil end
	end
	for key in pairs(DR.ignored) do
		if not units[key] then
			-- (3.0.0) lost the connection with my summon taken, and is out of the group now: the driver decides about the fare
			local lost = lostLine[key]
			local c = lost and lost.took and lost.c
			if c and not c.walked and not c.gifted and not selfLeft and DR.DecidesNonPayer(c) then listUnpaid(c, now) end
			DR.ignored[key], lostLine[key] = nil, nil
		end
	end
	for key in pairs(DR.helpers) do
		if not units[key] then DR.helpers[key] = nil end
	end
	for key, c in pairs(DR.customers) do
		if not units[key] and not c.gone then
			if RANK[c.state] >= RANK.joined then
				left(c)
			elseif c.cameWith then
				DR.Remove(c, "left")
			end
		end
	end
end

W.On("GROUP_ROSTER_UPDATE", function()
	if not DR.on then return end
	DR.SyncRoster()
	DR.PumpInvites()
	DR.Changed()
end)

W.On("GROUP_JOINED", function()
	if not DR.on then return end
	DR.SyncRoster()
	if DR.Active() then DR.Hello(true) end
end)

W.On("GROUP_LEFT", function()
	if not DR.on then return end
	DR.SyncRoster()
	DR.Changed()
end)

W.On("PARTY_LEADER_CHANGED", function() if DR.on then DR.Changed() end end)

-- My captain's group invite, or one from my own window (DR.SteerKey), is accepted for you; any other crew member's waits for a click.
local inviteSeq = 0
W.On("PARTY_INVITE_REQUEST", function(sender)
	inviteSeq = inviteSeq + 1
	local seq = inviteSeq
	if not DR.on or not DR.Active() or not o().autoAccept then return end
	sender = str(sender)
	local k = sender and W.Key(sender)
	if not k or k == myKey() or not DR.TrustKey(k) or W.LabStranger(sender) then return end
	W.Log("crew.invite", DR.SteerKey(k) and "accepted-by-itself" or "waits-for-a-click", k)
	if not DR.SteerKey(k) then DR.SteerRefused(k) return end
	local accept = rawget(_G, "AcceptGroup")
	if type(accept) ~= "function" then return end
	-- (3.0.0) not while they wait for a ride of their own with another driver, whose invite could not come any more: that one waits for a click
	local r = W.RideActive() and W.ride
	if r and (W.RIDE_RANK[r.state] or 0) < W.RIDE_RANK.ingroup and W.InviteBox(r) == "other" then return end
	if not W.Try("accept", accept) then return end
	local function close()
		if inviteSeq ~= seq then return end -- (a newer invite has the box now)
		local find = rawget(_G, "StaticPopup_FindVisible")
		local dialog = type(find) == "function" and find("PARTY_INVITE")
		if not dialog then return end
		dialog.inviteAccepted = 1
		local hide = rawget(_G, "StaticPopup_Hide")
		if type(hide) == "function" then hide("PARTY_INVITE") end
	end
	close()
	W.After(0.2, close)
end)

---------------------------------------------------------------------------
-- Facts
---------------------------------------------------------------------------

local function blank(v)
	if v == "" then return nil end
	return v
end

local function applyConfig(mine, a, b, c3, d, e, f, g, h, i, j, k)
	if mine then return end
	local ch, opts = DR.char(), o()
	local on = a == "1"
	local crewOpenChanged
	if DR.Role() == "driver" and ch.captain == "" and not DR.IsWarlock() then
		-- a runner of my own (any class) never mirrors another window's open
	elseif DR.Role() == "driver" then
		if (ch.drive == true) ~= on then W.Log(on and "drive.open" or "drive.closed", "crew-settings-say-so", ch.captain) end
		if ch.drive ~= on then ch.drive, ch.shut, DR.openedBy = on, nil, nil W.Fire("SETTINGS", "drive") end
	else
		local was = DR.crewOpen == true
		if was ~= on then W.Log(on and "drive.open" or "drive.closed", "crew-settings-say-so", ch.captain) end
		DR.crewOpen = on
		crewOpenChanged = (was ~= on)
	end
	-- 2.1: the runner's stations (on/off), mode and raid summons
	if g ~= nil or h ~= nil then
		local stations = {}
		for pair in tostring(g or ""):gmatch("[^,]+") do
			local place, flag = pair:match("^%s*(.-)%s*:%s*([01])%s*$")
			if place and place ~= "" and flag == "0" then stations[W.Clean(place, 32)] = false end
		end
		DR.crewStations = stations
		W.Fire("DRIVE_STATIONS")
		local mode = h == "raid" and "raid" or "sell"
		local run = i == "1"
		-- the runner's raid message toggles (B's raidsum whisper, raidclick line)
		if j == "0" or j == "1" then opts.raidsum = j == "1" end
		if k == "0" or k == "1" then opts.raidclick = k == "1" end
		local modeFired
		if DR.crewMode ~= mode or DR.crewRaidRun ~= run then
			DR.crewMode, DR.crewRaidRun = mode, run
			-- (AUD-76) the runner stopped raid summons: its queue went with it, so a restart lists only the new run
			if not (mode == "raid" and run) then for rk in pairs(DR.raidRows or {}) do DR.raidRows[rk] = nil end end
			W.Fire("DRIVE_MODE", mode)
			W.Fire("DRIVE_RAID")
			W.Fire("SETTINGS", "drive")
			modeFired = true
		end
		if crewOpenChanged and not modeFired then W.Fire("SETTINGS", "drive") end
	elseif crewOpenChanged then W.Fire("SETTINGS", "drive") end
	-- (FAB-03) a crew member's own values are kept aside before the captain's replace them (Drive.Team puts them back)
	if ch.captain ~= "" and DR.KeepOwnConfig then DR.KeepOwnConfig() end
	local price = W.Int(b)
	if price and price ~= ch.price then W.Log("price.changed", "crew-settings-say-so", ch.captain, price) end
	if price then ch.price = math.max(W.MIN_PRICE_HEARD or 5000, math.min(99999999, price)) end -- (the captain's, who may have an older Wuber)
	local mg = W.Int(c3)
	if mg then opts.maxGroup = math.max(3, math.min(40, mg)) end
	opts.kickAfter, opts.kickNow = (d == "1" or d == "2"), d == "2"
	if e == "auto" or e == "macro" or e == "box" or e == "off" then opts.whisperMode = e end
	if ch.dest ~= W.Clean(f or "", 32) then W.Log("place.changed", "crew-settings-say-so", ch.captain, W.LogPlace(f) or "where-i-stand") end
	ch.dest = W.Clean(f or "", 32)
	DR.SyncRoster()
	DR.Changed()
end

local function applyService(mine, a, b, c3, d, e)
	if mine then return end
	-- 2.1: the runner's summoners in cast order
	local list = {}
	for n in tostring(d or ""):gmatch("[^,]+") do
		n = W.Clean(n, 48)
		if W.Key(n) and #list < 8 then list[#list + 1] = n end
	end
	DR.crewSummoners, DR.crewChooses = list, e == "1" or nil -- (3.0.0) the captain chooses who summons: DR.ChoosesCaster
	local ch, opts = DR.char(), o()
	if a then
		local name, why = W.CleanService(a, W.myName)
		if not why then ch.service = name end
	end
	if b then
		local list = {}
		for w in b:lower():gmatch("[%a%d]+") do if #list < 20 then list[#list + 1] = w end end
		if #list > 0 then opts.keywords = list end
	end
	if c3 then
		-- "-" = whoever clicks; else the main caster's name ("" never travels)
		if c3 == "-" or W.Key(c3) ~= W.myKey then ch.caster = (c3 == "-") and "-" or W.Clean(c3, 48)
		else ch.caster = W.myName or "" end
	end
	DR.Changed()
end

local TEMPLATE_KINDS = { advert = true, greet = true, price = true, offer = true, pay = true, thanks = true,
	tip = true, short = true, busy = true, refuse = true,
	where = true, callsum = true, raidsum = true, raidclick = true, getapp = true } -- 2.1; getapp: round 9

-- Whose row a payment from this player is for: c, or the ride they left owing a moment ago. A word they whisper after leaving makes a
-- new row, and the gold is still for the old ride, until the new one is summoned. A row that waits for the driver to decide
-- (DR.leftUnpaid) takes nothing any more from a rider who is back in the group for another ride.
function DR.PaidRow(c, key)
	if not key or c and (c.tries or 0) > 0 then return c end
	local e = DR.owing[key]
	if not e and (not c or c.walked or DR.Rank(c.state) < DR.Rank("joined")) then e = DR.leftUnpaid[key] end
	return e and e.c or c
end

-- The ride that a player who left a moment ago landed with and still owes for: every window of the crew knows it, whoever decides.
function DR.LeftOwing(key)
	local e = key and DR.recentLeft[key]
	local c = e and GetTime() - e.at <= DR.LEFT_KEEP and e.c
	return c and c.state == "arrived" and (c.tries or 0) > 0 and not c.walked and DR.Due(c) > 0 and c or nil
end

-- (3.0.0) The rides whose gold this window took: [rider key] = the row, kept TOOK_KEEP seconds, also when it is off the list. Another window
-- of the crew that still has such a ride as not paid never heard of it (a lost PAID): it is told the row again, at most every 5 s.
local TOOK_KEEP = 300
local took = {}
local function tookGold(c, now)
	for k, o in pairs(took) do if now - (o.paidAt or 0) > TOOK_KEEP then took[k] = nil end end
	took[c.key] = c
end
local function tellPaid(key, state, paid, ride)
	local c, now = took[key], GetTime()
	local newer = DR.customers[key] or DR.recentLeft[key] and DR.recentLeft[key].c
	if not c or newer and newer ~= c or (RANK[state or ""] or RANK.paid) >= RANK.paid or RANK[c.state] < RANK.paid then return end
	local mine = c.wuberRide or c.rideId
	if now - (c.paidAt or 0) > TOOK_KEEP or paid >= (c.paid or 0) or ride and mine and ride ~= mine or now - (c.toldPaidAt or -10) < 5 then return end
	c.toldPaidAt = now
	DR.SendState(c)
	return true
end

local function applyPaid(c, key, from, mine, a, b, c3, now)
	local copper = math.max(0, math.min(99999999, W.Int(b) or 0))
	local byHand = c3 == "m"
	c = DR.PaidRow(c, key)
	if not c and copper > 0 and not DR.recentLeft[key or ""] then c = stopBack(key, true) end -- (3.0.3)
	-- (H24-13) a rider who left the group a moment ago: the PAID still counts for them
	local gone = key and DR.recentLeft[key]
	if not c and gone and GetTime() - gone.at <= DR.LEFT_KEEP then c = gone.c end
	if c and c.crewRide then return end -- (2.7.0) a crew ride is never paid: nothing to count
	-- (2.9.6) no gold seen: it settles the ride only from DR.GoldKey; from another crew window the driver decides
	if not mine and (byHand or copper == 0) and not DR.GoldKey(from) then
		W.Log("pay.ignored", "crew-window-that-only-clicks-says-settled", key, "@" .. from)
		if c and DR.Due(c) > 0 then
			c.crewSays = true
			DR.SteerRefused(from)
			DR.Changed()
		end
		return
	end
	if not byHand then DR.session.copper = DR.session.copper + copper end
	local before = c and (c.paid or 0) or 0
	local price = c and (c.price or 0) or 0
	if c then c.paid = before + copper end
	W.Log("pay.came", not c and "nobody-on-my-list" or byHand and "marked-by-hand" or mine and "traded-here" or "traded-with-the-crew", key, copper)
	if c and c.paid < price and not byHand then W.Log("pay.short", "still-due", key, price - c.paid) end
	local tip = 0
	if c and not byHand then tip = math.max(0, c.paid - price) - math.max(0, before - price) end
	W.Fire("DRIVE_PAID", c and c.name or a, copper, tip, from, mine, byHand and "m" or "t", price, c)
	if not c then DR.Changed() return end -- a gift from somebody not on the list
	if DR.customers[c.key] ~= c then
		-- a rider who left a moment ago (DR.owing): the fare counts, they are not blocked
		if c.paid >= price or byHand or o().acceptUnder then
			if not c.guildCounted then DR.session.rides = DR.session.rides + 1 end -- (2.8.2) a guild ride counted when it landed
			c.cashier = from
			if DR.CountRide then DR.CountRide(c) end -- the lifetime rides, as for a ride that reaches "paid"
			DR.owing[c.key] = nil
			DR.leftUnpaid[c.key] = nil
			DR.recentLeft[c.key] = nil -- counted: a second PAID is no second ride
			-- left owing and blocked for it, then paid: the reason is no longer true
			local e = not byHand and c.paid >= price and DR.BlockEntry and DR.BlockEntry(c.key)
			if e and DR.NONPAY_REASON and tostring(e.reason):find(DR.NONPAY_REASON, 1, true) and DR.Unblacklist then
				DR.Unblacklist(c.key, not mine)
			end
		end
		DR.Changed()
		return
	end
	c.cashier, c.paidAt = from, now
	if mine and copper > 0 then tookGold(c, now) end
	-- (3.0.0) gold for a ride given away, or the rest of one: nothing is short. Before they landed they are still summoned
	if copper > 0 and not byHand and DR.GiftPaid and DR.GiftPaid(c, copper, mine) and c.paid < price then
		if RANK[c.state] >= RANK.arrived then DR.Settle(c) end
		DR.Changed()
		return
	end
	if c.paid >= price or byHand or o().acceptUnder then
		DR.Settle(c, byHand)
	elseif c.gifted then -- (3.0.0) a guild ride on the house: this gold is a present, nothing is short
		if RANK[c.state] >= RANK.arrived then DR.Settle(c) end
	else
		c.short, c.shortTold = true, nil
	end
	DR.Changed()
end

-- A crew window's locked fare for a rider (ASK / ST, ): every window bills the same fare, whatever the price is now.
local function lockPrice(c, price)
	price = W.Int(price)
	if not c or c.guildHouse or not price or price < (W.MIN_PRICE_HEARD or 5000) then return end -- (a guild ride has no fare)
	price = math.min(99999999, price)
	if c.price ~= price then
		c.price = price
		DR.Changed()
	end
end
DR.LockPrice = lockPrice

-- (accept lower price) a crew window heard this rider offer their own price and accepted it (ASK's fare under my
-- price): the deal is kept on my record too, so their ride stays at that price when it starts here.
local function crewDeal(c, fare)
	fare = W.Int(fare)
	if not c or c.guildHouse or c.agreed or not fare or fare < (W.MIN_PRICE_HEARD or 5000) then return end
	if fare >= (DR.PriceFor and DR.PriceFor(c.station) or tonumber(DR.char().price) or 0) then return end
	c.agreed, c.agreedFor, c.agreedAt = fare, c.station, GetTime()
	c.price = fare
	DR.Changed()
end

DR.AppDeal = crewDeal -- (offers in the app) an offer the driver's rules took: the same record a chat deal keeps

-- (2.9.8) A rider a window of my crew heard ("My own window" or not: a clicker reads a chat I am not in): taken as if this window
-- had heard them, by my own switches and limits. Only from a crew member the game shows in my group, and for DR.CREW_ASKS
-- riders a minute from each of them; the others are listed for one click. The number is the most invites a minute a driver
-- can choose (opts.inviteCap, 1 to 20), so it never holds back a rider this window could have invited in that minute.
DR.CREW_ASKS = 20
local crewAsks = {} -- crew key -> { rider key -> when }
local function crewAsk(from, key, b, now)
	if not key or DR.Role() ~= "driver" or DR.NeverRider(key) or not DR.TrustKey(from) or not DR.units[from] then return false end
	if (b == "public" or b == "pub" or b == "port") and not o().autoPublic then return true end -- (only listed and whispered back)
	if not o().autoInvite or crewSpent(key) then return false end
	local list, n = crewAsks[from] or {}, 0
	crewAsks[from] = list
	for k, at in pairs(list) do
		if now - at >= 60 then list[k] = nil elseif k ~= key then n = n + 1 end
	end
	if n >= DR.CREW_ASKS then return false end
	list[key] = now
	return true
end

local BACK_HOLDS = 30 -- seconds
local function applyState(c, key, mine, a, b, c3, d, e, f, price, ride, from, wants)
	-- (2.7.0) flag C: the sending window summons one of its crew
	-- (2.9.6) what the ride costs, a gift and "settled with no gold seen" count only from DR.GoldKey
	local gold = DR.GoldKey(from)
	local crew = (f or ""):find("C", 1, true) ~= nil and key ~= myKey() and not DR.helpers[key or ""] and (gold or DR.CrewRideKey(key))
	-- (3.0.0) a gift said as they leave or later: the captain's window knew only then that they are in the guild
	local gone = not mine and gold and key and not DR.units[key] and (f or ""):find("G", 1, true) and DR.recentLeft[key]
	if gone and GetTime() - gone.at <= DR.LEFT_KEEP then
		gone.c.gifted = true
		DR.OwesNothing(gone.c)
	end
	-- (3.0.0) nor is their gold: this window has it, or the other one does and its PAID never came here
	if not mine and key then tellPaid(key, b, W.Int(d) or 0, ride) end
	local owed = not mine and gold and key and not DR.units[key] and (b == "paid" or b == "done") and DR.LeftOwing(key)
	if owed and (W.Int(d) or 0) > (owed.paid or 0) and (not ride or not (owed.wuberRide or owed.rideId) or ride == (owed.wuberRide or owed.rideId)) then
		applyPaid(nil, key, from, false, a, W.Int(d) - (owed.paid or 0), nil, GetTime())
	end
	if mine or not key or not DR.units[key] or (DR.NeverRider(key) and not crew) or stillAway(key) then return end
	-- (2.9.9) a crew window that only clicks the portal tells who is in the group and who was whispered. Which ride it is, who summoned
	-- them, who holds the gold and how far the ride is count from DR.GoldKey: this window sees the summons (CAST, END), the landing
	-- and the trades (PAID) itself, and keeps its rows over a /reload.
	local clicks = not gold and not crew
	if clicks then ride, c3, e = nil, nil, nil end
	-- 2.3.0: another ride id for a listed rider (they booked again): the old row's ride is over
	if c and ride and ride:match("^%a%a%a%a%a%a$") and (c.wuberRide or c.rideId) and (c.wuberRide or c.rideId) ~= ride then
		DR.Remove(c, "rebook")
		c = nil
	end
	if not c then c = lineBack(key) or create(W.UnitName(DR.units[key]) or a, "joined", "group") end
	if not c then return end
	-- (3.0.0) flag m: my captain spares this rider (DR.GuildHouseLook), so this window does not block them by itself either
	if from == DR.CaptainKey() then c.spared = (f or ""):find("m", 1, true) and true or nil end
	if gold then lockPrice(c, price) end
	if gold and wants and BEFORE_SUMMON[c.state] then c.wants = wants ~= "-" and W.Clean(wants, 32) or nil end
	-- 2.3.0: the ride id (field 9); flag v: a fare an older Wuber's coupon or raincheck lowered (any amount; field 11, which one, is not read)
	if ride and not c.wuberRide and ride:match("^%a%a%a%a%a%a$") and c.rideId ~= ride then
		c.rideId = ride
		DR.GuildHouseCheck(c) -- (3.0.0) booked in another window of the crew: a guild member's ride is free all the same
	end
	if gold and price and (f or ""):find("v", 1, true) then
		c.price = math.max(0, math.min(99999999, price))
	end
	if clicks then
		local settled = (b == "paid" or b == "done") and RANK[c.state] < RANK.paid and not ((c.paid or 0) > 0 and o().acceptUnder)
		if DR.Due(c) > 0 and (settled or (f or ""):find("[Gv]")) then
			c.crewSays = true -- (the driver decides)
			DR.SteerRefused(from)
		end
		if (RANK[b or ""] or 0) > RANK.joined then b = nil end
		d = nil
		if f and (c.tries or 0) == 0 then f = f:gsub("s", "") end -- (summoned: by a CAST heard here)
	end
	if RANK[b or ""] and RANK[b] > RANK[c.state] then
		DR.SetState(c, b)
		-- a window that came back after the rider landed: they landed by now (the trade 3 s and
		-- the pay reminder 25 s after it, as when this window sees them arrive itself)
		if c.state == "arrived" then c.arrivedAt = c.arrivedAt or GetTime() end
	end
	-- (3.0.0) that summon failed while this window was away (a /reload): the crew's first answer says so
	if gold and b == "joined" and c.state == "summoning" and (f or ""):find("s", 1, true) and GetTime() - (c.heldOver or -1e9) < 15 then DR.SummonFailed(c, "crew-says-so-after-a-reload") end
	c.caster = c.caster or (c3 and W.Key(c3)) or nil
	local told = math.min(99999999, W.Int(d) or 0)
	-- (3.0.0) gold went back to them a moment ago (BACK): more than is left was said before that. What they pay anew comes as PAID
	if told > (c.paid or 0) and GetTime() - (c.backAt or -1e9) < BACK_HOLDS then told = 0 end
	c.paid = math.max(c.paid or 0, told)
	c.cashier = c.cashier or (e and W.Key(e)) or nil
	-- (3.0.0) that gold may be what this window noted when they left: it is on their row now, not owed a second time
	if gold and told > 0 and DR.db.paidEarly then DR.db.paidEarly[key] = nil end
	-- (2.9.13; 3.0.0: also while a summon is on its way) paid before they landed, told to a window that did not see it
	if gold and RANK[c.state] >= RANK.joined and RANK[c.state] < RANK.arrived
		and c.paid > 0 and not c.giftHeld and DR.Due(c) <= 0 and not (f or ""):find("[Gv]") then c.prepaid = true end
	local flags = f or ""
	if flags:find("g", 1, true) then c.greeted = true end
	if flags:find("t", 1, true) then c.thanked = true end
	if flags:find("r", 1, true) then c.reminded = true end
	if gold and flags:find("G", 1, true) then -- (#792) a crew window stamped this ride as a gift
		local news = not c.gifted or c.giftHeld
		c.gifted, c.giftHeld = true, nil
		if flags:find("h", 1, true) and not c.guildHouse then c.guildGift = true end
		if news and not crew and not c.guildHouse and not c.guildGift and DR.GiftTrade then W.Safe("gift trade", DR.GiftTrade, c) end -- (3.0.0) they may be about to pay here
	end
	if crew then crewRide(c) end
	-- (3.0.0) flag x: called off as the summon was on its way. The captain's window heard it, and hears when they ask again
	if gold and flags:find("x", 1, true) then
		-- (the window that casts them says it too: its driver looks at the portal)
		if c.cancelled ~= "app" and c.caster == W.myKey and (c.state == "summoning" or c.state == "waiting") and DR.CancelledLate then DR.CancelAlert(key, DR.CancelledLate(c)) end
		c.cancelled = "app"
	elseif from == DR.CaptainKey() and c.cancelled == "app" then c.cancelled = nil end
	-- 2.3.0: flag n = a 2.3.0 app rider (the window that took the request knows from R field 6)
	if flags:find("n", 1, true) and not c.wuberVer then c.wuberVer = "2.3.0" end
	if flags:find("s", 1, true) then
		if (c.tries or 0) == 0 then c.tries = 1 end
		c.walked = c.saidNo and c.state == "arrived" or nil
	end
	DR.Changed()
end

-- A summoner key a crew window names for a cast (CAST b / END c3): a crew Warlock, else nil.
local function namedCaster(v)
	local k = v and W.Key(v)
	if not k then return nil end
	if k == myKey() then return DR.IsWarlock() and k or nil end
	local m = DR.CrewEntry(k)
	return (m and m.role == "lock" and not DR.NoWarlock(k)) and k or nil
end

-- DRIVE_RITUAL (2.3.0): a step of a rider's summon, in every crew window, from the
-- facts: t greeted, c casting, h a helper clicked (data.helper, data.tapped), s summoned, f failed
local function ritual(c, phase, data)
	data.key, data.rider, data.caster, data.ride = c.key, c.name, c.caster, c.wuberRide or c.rideId
	W.Fire("DRIVE_RITUAL", c.name, phase, data)
end

-- (2.7.0) A summon that did not go through (a dropped ritual, an offer that ran out or never reached the rider):
-- the row is ready to summon again, this rider first on the next click, the driver told, and no hold if they leave
-- (noteLeftEarly). Set before the state changes: Net tells the rider as it hears the change.
local function summonFailed(c, why)
	if not c or (c.state ~= "summoning" and c.state ~= "waiting") or c.summonAccepted then return false end
	W.Log("summon.failed", why or "not-seen-to-arrive", c.key, c.caster and "@" .. c.caster or nil)
	c.summonFailed = true
	local first = true
	for _, other in pairs(DR.customers) do if other.priority then first = false end end
	if first then c.priority = true end
	DR.SetState(c, "joined")
	if DR.Alert and open() then DR.Alert(W.Lf("Summon for %s didn't go through: summon again", W.ShowName(c.name, "rider")), "info") end
	return true
end
DR.SummonFailed = summonFailed

-- kind and fields as in Drive_Team.lua; `from` is the key of the crew window that saw it.
function DR.Apply(kind, from, a, b, c3, d, e, f, g, h, i, j, k)
	if not DR.db then return end
	local now = GetTime()
	a, b, c3, d, e, f, g = blank(a), blank(b), blank(c3), blank(d), blank(e), blank(f), blank(g)
	local mine = from == myKey()
	-- (2.9.6) only a Warlock casts a summon: said by a group member the game shows as another class, it counts only when it
	-- names the crew Warlock who does
	if (kind == "CAST" or kind == "CU") and not mine and DR.NoWarlock(from) and not namedCaster(b) then W.Log("crew.ignored", "a-cast-said-by-no-warlock", from) return end
	if DR.RaidApply and DR.RaidApply(kind, from, mine, a, b, c3, now) then return end

	if kind == "CFG" then
		applyConfig(mine, a, b, c3, d, e, f, g, h, i, j, k)
		return
	elseif kind == "PAU" then
		if not mine then
			local was = DR.char().paused == true
			DR.char().paused = a == "1"
			if was ~= DR.char().paused then
				W.Log(was and "drive.resumed" or "drive.paused", "crew-window", from)
				DR.pausedBy = not was and from or nil
			end
			-- a crew mate's Resume does what a local one does: the
			-- away guard's marks go, the queue is invited, the screens hear it
			if was and not DR.char().paused then
				DR.driverActAt = GetTime() -- a crew Resume restarts the away clock too (as DR.SetPaused does)
				for _, c in pairs(DR.customers) do c.awayAt = nil end
				if DR.PumpInvites then DR.PumpInvites() end
			end
			if was ~= DR.char().paused then W.Fire("SETTINGS", "paused") end
			DR.Changed()
		end
		return
	elseif kind == "SVC" then
		applyService(mine, a, b, c3, d, e)
		return
	elseif kind == "CU" and not a then
		if not mine and b == "1" and DR.BackToOne then DR.BackToOne(true) end -- (two Warlocks) one portal at a time
		return
	elseif kind == "STAY" then
		if not mine and DR.ApplyStay then DR.ApplyStay(from, a, now) end
		return
	elseif kind == "TPL" then
		if mine then return end
		if a and (TEMPLATE_KINDS[a] or (type(DR.TEMPLATES) == "table" and DR.TEMPLATES[a] ~= nil)) and b then
			-- the advert line may be longer than a whisper (DR.ADVERT_MAX); the default text clears the entry
			local t = W.Clean(b, a == "advert" and DR.ADVERT_MAX or DR.TEXT_MAX)
			local spam = DR.TemplateSpam or W.SentenceSpam
			local okS, why = pcall(spam, t)
			if okS and not why then
				DR.TakeTemplate(a, t, from, c3) -- (3.0.0) the player's own words stay (Drive.Chat)
			end
		end
		return
	elseif kind == "ASK" then
		if not mine and a and not open() then W.Log("ask.refused", "i-am-closed", a, "@" .. from) end
		if mine or not a or not open() then return end
		-- (ASK's fourth field is the fare the hearing window locked)
		local fare = W.Int(d)
		-- the station a crew window routed the rider to (ASK's third field)
		local function station(c)
			if c and c3 and c.station ~= c3 then
				c.station = c3
				c.askWhere = nil
				waitsAfterAll(c)
				DR.Changed()
			end
		end
		local crewOnly
		local function named(fn, ...)
			DR.relayCrew = crewOnly
			local fine, made = pcall(fn, ...)
			DR.relayCrew = nil
			if not fine then error(made, 0) end
			return made
		end
		local function relayRequest(isPort, isPub, fareOnly)
			local prev = DR.Find(a)
			local leadMsg = (prev and prev.state == "lead" and type(prev.msg) == "string" and prev.msg ~= "") and prev.msg or nil
			DR.relayStation, DR.relayFare = c3, fare; local made = named(DR.Request, a, "relay"); DR.relayStation, DR.relayFare = nil, nil
			if type(made) == "table" then
				lockPrice(made, fare)
				if not fareOnly then crewDeal(made, fare) end
				if isPort then made.portalAsk = c3 else made.portalAsk = nil end
				if isPub then
					made.offer, made.relayFrom = true, "public"
					if made.state == "queued" or made.state == "invited" then
						made.auto, made.autoMsg = "public", leadMsg
						if o().autoInvite and DR.CountAuto then DR.CountAuto(made) end
					end
				else made.relayFrom = "whisper" end
				W.Fire("DRIVE_REQUEST", made)
			end
			return made
		end
		if DR.IsLeader() then
			local known = DR.Find(a)
			-- (3.0.0) paid, gone, and asking again in another window of the crew: a new ride here too
			if known and known.state == "paid" and known.gone then
				DR.Remove(known, "rebook")
				known = nil
			end
			local steer = DR.SteerKey(from)
			-- (3.0.0) named by a window that is not mine or my captain's, and never heard here: DR.Later
			crewOnly = not steer and not (known and known.state == "lead" and not known.crewOnly) or nil
			if not DR.GoldKey(from) then fare = nil end -- (a window that only clicks: the fare is mine)
			if known and known.state ~= "lead" and known.state ~= "done" then
				station(known)
				if steer then
					lockPrice(known, fare)
					askedHere(known)
				end
			elseif (b == "public" or b == "pub" or b == "port") and DR.AutoPauseReason and DR.AutoPauseReason() then
				W.Log("ask.refused", "waits-" .. DR.AutoPauseReason(), a, "@" .. from)
				return -- (driver auto pause) public buyer heard by a crew window: ignored while auto-paused
			elseif not steer and not crewAsk(from, W.Key(a), b, now) then
				-- my invite switch is off, or this window passed on too many: listed, so one click invites them, at my fare
				if DR.Role() ~= "driver" or b == "port" and o().answerPortals == false then return end
				W.Log("ask.only-listed", not o().autoInvite and "inviting-by-itself-is-off" or crewSpent(W.Key(a)) and "invited-twice-in-5-minutes" or "heard-by-a-crew-window-only", a, "@" .. from)
				local again = known ~= nil and known.state == "lead"
				if crewSpent(W.Key(a)) then DR.Send("DROP", a) end -- (that window has them waiting: off, so it tells me when they ask again)
				local l = named(DR.Lead, a, again and known.msg or nil, b == "public" and "public" or "relay")
				if l then
					if c3 then l.station = c3 end
					l.portalAsk = b == "port" and c3 or nil
					if not again then l.relayFrom = b and "public" or "whisper" end
					if not again and not b then W.Fire("DRIVE_REQUEST", l) end -- (they whispered that window: "Dan asked for a summon")
				end
			elseif b == "public" and not o().autoPublic then
				if not known then
					local made = named(DR.Lead, a, nil, "public")
					if made and c3 then made.station = c3 end
					if steer then crewDeal(made, fare) end
				elseif known.state == "lead" then
					known.portalAsk = nil
					if steer then crewDeal(known, fare) end
				end
				if DR.RelayReply then DR.RelayReply(a, e, from) end
			elseif DR.Role() == "driver" then
				if b == "pub" or b == "port" then
					local isPort = (b == "port")
					if isPort and o().answerPortals == false then return end
					if o().autoPublic then
						local wasBusy = DR.Busy and DR.Busy() or false
						local made = relayRequest(isPort, true, not steer)
						if isPort and DR.TryReply then DR.TryReply(a, nil, "portal", made ~= nil and made.state == "invited", not wasBusy, c3) end
					else
						local l = named(DR.Lead, a, known and known.state == "lead" and known.msg or nil, "relay") -- (the words I read myself stay)
						if l then l.relayFrom = "public"; if isPort then l.portalAsk = c3 else l.portalAsk = nil end end
						if isPort and DR.TryReply then DR.TryReply(a, nil, "portal", false, false, c3) end
					end
				else
					-- routed by the window that heard them (a crew Warlock's fare counts as in every row of theirs, but makes no deal)
					relayRequest(false, b == "public", not steer)
				end
			end
		elseif DR.IsLeaderKey(from) or (b == nil and DR.Find(a)) then
			if b == nil then station(DR.Find(a)) return end
			-- the leader's list: queued (or invited) in this window too
			local k = W.Key(a)
			if not k or (DR.NeverRider(k) and not DR.CrewRideKey(k)) or DR.db.blocklist[k] or DR.units[k] then return end
			local c = DR.customers[k]
			if not c then
				c = create(a, "queued", "relay")
				if not c then return end
			elseif c.state == "lead" or c.state == "done" or c.state == "paid" and c.gone then -- (3.0.0: paid and gone: they asked again)
				resetRide(c)
				DR.SetState(c, "queued")
			end
			if DR.CrewRideKey(k) then crewRide(c) end
			c.listed = true -- (the leader's window has them in its queue: Drive.Plan)
			if b == "invited" and c.state == "queued" then
				c.invitedAt = now
				DR.SetState(c, "invited")
			end
			station(c)
			if DR.GoldKey(from) then lockPrice(c, fare) end -- (2.9.9: as in their row, applyState)
		end
		return
	end

	if not a then return end
	local c, key = DR.Find(a)

	if kind == "TURN" then
		-- (2.9.13) that window's button says I summon this rider, and no cast comes (askTurn). c3: how many seconds they have waited
		-- there. What is older than that here is their last ride: listed again. What is newer is news to that window: told.
		if mine or not key or not DR.units[key] or W.Key(b or "") ~= myKey() then return end
		if c and RANK[c.state] >= RANK.arrived then
			if now - (c.paidAt or c.arrivedAt or c.at or 0) < (W.Int(c3) or 0) or not DR.GoldKey(from) then DR.SendState(c) return end
			resetRide(c)
			c.joinedAt = now
			DR.SetState(c, "joined")
		end
		if DR.CrewHeard then DR.CrewHeard(from) end -- (closed here, or the crew's settings never came: asked for)
		return DR.Apply("ADD", from, a, d)
	end

	-- a crew window serves a group member this window does not list: listed again
	if not c and stillAway(key) then return end
	if not c and (kind == "ADD" or kind == "CAST" or kind == "CU") and key and DR.units[key] and not DR.NeverRider(key) then
		c = lineBack(key)
		DR.ignored[key] = nil
		c = c or create(W.UnitName(DR.units[key]) or a, "joined", "group")
		if c then takeEarly(c) end -- (3.0.0) called off, and summoned by hand all the same
		if c then c.joinedAt, c.byCrew = now, true end -- (byCrew: they asked in that window, so they are no friend who came along: Drive.Service)
	end
	if kind == "ADD" then
		-- (2.9.13: "paid" too. They asked again before this window's thank-you, and nobody else may be the one who summons them)
		if c and key and DR.units[key] and (c.state == "done" or c.state == "paid" or (c.state == "lead" and c.cameWith)) then
			resetRide(c)
			c.joinedAt = now
			DR.SetState(c, "joined")
		end
		if c and b then c.station = b end
		return
	end

	-- (3.0.0) a crew window blocks them by itself for the fare, and this one has their gold: it is told so, takes the block off again (as with
	-- any late PAID), and here there is none. By itself: as below, never a click on Block
	local out = kind == "BLK" and not mine and key and (c and c.gone and c.goneAt or DR.recentLeft[key] and DR.recentLeft[key].at)
	if out and out <= now and now - out <= DR.OWING_GRACE + 3 and tostring(b):find(DR.NONPAY_REASON, 1, true) and tellPaid(key, "arrived", 0) then
		if DR.SteerKey(from) then DR.Send("UBL", key) end
		return
	end
	if (kind == "BLK" or kind == "UBL") and not mine and not DR.SteerKey(from) then
		-- (2.9.6) my block list changes only from my own windows. A rider who just left owing stays in sight here
		local blocked = key ~= nil and DR.BlockEntry ~= nil and DR.BlockEntry(key) ~= nil
		if blocked ~= (kind == "BLK") then W.Log("blocked.ignored", "not-marked-as-my-own-window", key, "@" .. from) DR.SteerRefused(from) end
		local gone = kind == "BLK" and key and DR.recentLeft[key]
		if gone and now - gone.at <= DR.LEFT_KEEP and (gone.c.tries or 0) > 0 and not gone.c.walked then listUnpaid(gone.c, now) end
		return
	elseif kind == "BLK" then
		-- (3.0.0) my other window blocks them by itself for a fare that was not owed (it can be an older Wuber): not here, and there no
		-- more. Its message does not say who blocked, and a block by the driver's own click stays. So only what can't be a click: Wuber
		-- itself blocks one who landed, as the time for a late PAID is over; for anybody else, or when friends who click were about,
		-- that window has a row with a button. (3.0.0) Nor for a guild member's fare while the setting is on: the row here has the button.
		-- (A window from 3.0.0 on blocks no such rider by itself: from there it is the driver's click.)
		local gone = not mine and key and DR.recentLeft[key]
		if gone then DR.GuildHouseLook(gone.c) end
		local app = DR.apps[from]
		local spared = gone and (gone.c.guildHouse or gone.c.spared and not W.VerAtLeast(app and app.version, "3.0.0"))
		if spared and gone.c.state == "arrived" and now - gone.at <= DR.OWING_GRACE + 3 and not DR.DriverDecides(gone.c)
			and tostring(b):find(DR.NONPAY_REASON, 1, true) then
			DR.Send("UBL", key)
			listUnpaid(gone.c, now)
			return
		end
		if not mine and DR.Blacklist then DR.Blacklist(a, b or "", true, c3) end
		return
	elseif kind == "UBL" then
		if not mine and DR.Unblacklist then DR.Unblacklist(a, true) end
		return
	elseif kind == "DROP" then
		if not mine and not DR.GoldKey(from) then W.Log("crew.ignored", "takes-a-rider-off-but-only-clicks", from) return end -- (2.9.6) a crew window that only clicks takes no rider off my list
		if b == "stop" and not mine then -- (3.0.3) that window pressed Stop. In the group here already, or paid: their ride goes on
			if c and onlyWaits(c) then turnAway(c) end
			return
		end
		if key and DR.units[key] then DR.ignored[key] = true end
		if c then DR.Remove(c, "drop") end
		return
	elseif kind == "ST" then
		applyState(c, key, mine, a, b, c3, d, e, f, W.Int(h), blank(i), from, blank(j))
		if g and not mine then
			c = DR.Find(a)
			if c then c.station = g end
		end
		return
	elseif kind == "BACK" then
		local e, left = key and DR.db.paidEarly and DR.db.paidEarly[key], math.max(0, W.Int(b) or 0)
		if e and time() - (e.at or 0) > PAID_EARLY then DR.db.paidEarly[key], e = nil, nil end -- (it counts no more)
		-- said by a window that only clicks: it counts when that one has the gold
		if not mine and not DR.GoldKey(from) and from ~= (c and c.cashier or e and e.by) then W.Log("crew.ignored", "gold-back-from-one-who-has-none", from) return end
		local held = (e and e.paid or 0) + (c and RANK[c.state] < RANK.paid and c.paid or 0)
		if c3 == "t" and held > 0 and left > 0 then W.Fire("DRIVE_BACK", key, math.min(held, left), from) end -- (Drive.Log, Drive.Cut)
		if e then
			local had = e.paid or 0
			e.paid, left = had - left, left - had
			W.Log("pay.back", "gold-they-paid-early", key, math.max(0, e.paid))
			if e.paid <= 0 then DR.db.paidEarly[key] = nil end
		end
		if key and DR.CallOffBack then DR.CallOffBack(key, math.max(0, W.Int(b) or 0)) end -- (3.0.0: called off, the summon still up)
		if c3 == "t" and c and RANK[c.state] < RANK.paid then -- (on the list, and the ride is not paid and over)
			c.backAt = now
			if left > 0 and (c.paid or 0) > 0 then
				c.paid = math.max(0, c.paid - left)
				if DR.Due(c) > 0 then c.prepaid = nil end
				if c.paid <= 0 then c.short, c.shortTold = nil, nil end
				W.Log("pay.back", "gold-on-their-row", key, c.paid)
				DR.Changed()
			end
		end
		return
	elseif kind == "PAID" then
		applyPaid(c, key, from, mine, a, b, c3, now)
		return
	end

	if not c then return end

	if (kind == "CU" or kind == "END" and d == "r") and not mine and DR.CrewHeard then DR.CrewHeard(from) end
	if kind == "CU" then
		-- "my portal is up for this rider" (said every few seconds): news only to a window that missed the CAST
		if mine or RANK[c.state] >= RANK.arrived or c.state == "summoning" and (c.caster == from or now - (c.castAt or 0) < 8) then return end
		if c.caster == from and c.endSeen and now - c.endSeen < 4 then return end -- (an older one, overtaken by the END)
		return DR.Apply("CAST", from, a)
	end
	if kind == "CAST" then
		if not mine and DR.CastHeard then DR.CastHeard(from) end
		-- two Warlocks pressed on this rider in the same moment: every window keeps the same one (the first by name)
		if DR.SameRider and not b and DR.SameRider(c, from, mine, now) then return end
		-- (one portal a Warlock: whoever else this one was summoning is done with, though the END is late or lost)
		if not mine and DR.CastOther then DR.CastOther(from, c) end
		takeEarly(c) -- (3.0.0) before this summon is counted: what they paid before is for it
		-- b: the summoner without Wuber whose cast a crew window saw
		c.caster, c.castAt, c.endSeen, c.endAt, c.summonAccepted = namedCaster(b) or from, now, nil, nil, nil
		c.summonFailed, c.saidNo, c.castFrom, c.heldOver = nil, nil, nil, nil
		if DR.units[c.key] and not DR.HereFor(c, DR.units[c.key]) then c.castFrom = DR.PlaceOf(DR.units[c.key]) end -- (3.0.0: DR.HereFor)
		c.tries = (c.tries or 0) + 1
		c.priority, c.helps, c.awayAt, c.called, c.calledAt = nil, nil, nil, nil, nil
		if RANK[c.state] < RANK.arrived then DR.SetState(c, "summoning") end
		ritual(c, "c", { mine = mine })
		if DR.GiveWay and DR.GiveWay(now, mine) and mine then return end -- (3.0.0) two in one moment: mine is the one too many
		-- the portal call only at the station the summon is cast at (several stations)
		local here = not (c.station and DR.MultiStation and DR.MultiStation() and DR.MyStation)
			or W.SamePlace(DR.MyStation() or "", c.station)
		-- (3.0.3: closed too, for the riders who are still in the group)
		if (not mine or c.caster ~= myKey()) and DR.Mode() ~= "raid" and here and c.caster ~= myKey() then
			DR.Alert(W.Lf("Click the summoning portal - %s is on the way!", W.ShowName(c.name, "rider")), "portal")
		end
	elseif kind == "END" then
		-- d "r": an END said again (Drive.Cast): only for the summon it belongs to
		if (d == "r" or d == "y") and c.caster ~= from then return end
		-- (3.0.0) "y": two Warlocks pressed in one moment and this one gave way (Drive.Cast): the rider is next again
		if d == "y" then
			W.Log("summon.failed", "two-warlocks-at-once", key, "@" .. from)
			c.endSeen = now
			c.tries = math.max(0, (c.tries or 0) - 1) -- (it was no try)
			if c.tries == 0 then c.caster = nil end
			if c.state == "summoning" then DR.SetState(c, "joined") end
			if not mine then DR.CastLost(from) end
			ritual(c, "f", { mine = mine })
			DR.Changed()
			return
		end
		-- (H24-12) a late END (the rider's state already moved on) is still counted, once per cast
		local live = c.state == "summoning"
		local late = not live and c.castAt and not c.endSeen and now - c.castAt <= LATE_END
		if live or late then
			c.endSeen = now
			if late then
				if b == "1" then c.endAt = c.endAt or now end
			elseif b == "1" then
				c.endAt = now
				DR.SetState(c, "waiting")
			else
				-- (3.0.0) they took the summon: they are on their way, whatever the portal does
				if not c.summonAccepted and not summonFailed(c, "portal-ended-early") then DR.SetState(c, "joined") end
			end
			ritual(c, b == "1" and "s" or "f", { mine = mine })
			if b ~= "1" and DR.PortalEnded then DR.PortalEnded(from) end
		end
	elseif kind == "FAIL" then
		-- (2.7.0) a crew window knows the summon did not reach the rider
		summonFailed(c, "a-window-says-it-did-not-reach-them")
	elseif kind == "HELP" then
		-- b (2.3.0): a helper without Wuber the caster's (or the network driver's)
		-- window saw hold the portal; believed only during that rider's summon, for a group member
		local hk = from
		-- (H24-12) still this summon for a few seconds after its END, so a late HELP counts in every window
		local inSummon = c.state == "summoning" or (c.castAt ~= nil and c.endSeen ~= nil and now - c.endSeen <= LATE_HELP)
		if b then
			hk = W.Key(b)
			if not (hk and inSummon and (from == c.caster or DR.IsLeaderKey(from)) and (DR.units[hk] or hk == myKey())
				and hk ~= c.key and hk ~= c.caster) then return end
		end
		local fresh = not (c.helps and c.helps[hk])
		c.helps = c.helps or {}
		c.helps[hk] = true
		if not b then
			DR.helpSeen = true
			o().helpSeen = W.Build()
		end
		if fresh and inSummon and hk ~= c.caster then
			local n = 0
			for k in pairs(c.helps) do if k ~= c.caster then n = n + 1 end end
			ritual(c, "h", { mine = mine, helper = hk, helperName = b or (DR.units[hk] and W.UnitName(DR.units[hk])) or nil, tapped = n })
		end
	elseif kind == "GR" then
		c.greeted = true
		c.greetBy = c.state == "summoning" and c.caster or from -- (3.0.0) whom its words name as the one who is paid (DR.GreetAgain)
		ritual(c, "t", { mine = mine })
	elseif kind == "THX" then
		c.thanked = true
		if c.state == "paid" then
			c.doneAt = now
			DR.SetState(c, "done")
		end
	end
	DR.Changed()
end

---------------------------------------------------------------------------
-- The place a rider asked for (the author hearthed from Undercity to Orgrimmar
-- while open; two riders for Undercity stayed queued and were invited, to be summoned to Orgrimmar)
---------------------------------------------------------------------------

DR.BACK_AFTER = 3 -- seconds out of the group after which a paid rider who joins again starts a new ride
DR.PLACE_SETTLE = 3 -- seconds a new place must hold before riders for the old one go (a zone line, a loading screen)
DR.MOVED_TTL = 300  -- how long a rider dropped for a place we left is no rider when they join (their invite was out)
-- [key] = { name, key, from, to, movedTo, at, told }: riders dropped for a place we left; told = false: the
-- sorry whisper is owed (Drive.Chat's DR.Pending, kind "moved"; only the big button's click sends it)
DR.moved = DR.moved or {}

-- Hearthstone, Astral Recall and the Mage teleports: casting one, this window is about to leave.
local TRAVEL = { [8690] = true, [556] = true, [3561] = true, [3562] = true, [3563] = true, [3565] = true, [3566] = true,
	[3567] = true }

-- Whether this window is casting a hearth or a teleport (UnitCastingInfo; a secret value counts as no).
function DR.Travelling()
	if type(UnitCastingInfo) ~= "function" then return false end
	local ok, name, _, _, _, _, _, _, a8, a9 = pcall(UnitCastingInfo, "player")
	if not ok then return false end
	local id = W.Num(a9) or W.Num(a8)
	if id and TRAVEL[id] then return true end
	name = str(name)
	name = name and name:lower()
	return name ~= nil and (name == "hearthstone" or name == "astral recall" or name:find("^teleport:") ~= nil)
end

-- Where this window takes riders now: { place names }, or nil while it is not known (a loading
-- screen). Several stations: the open ones; else the place set by hand, else the station.
function DR.ServedPlaces()
	local list = DR.Stations and DR.Stations() or {}
	if DR.MultiStation and DR.MultiStation() then
		local out = {}
		for _, st in ipairs(list) do if st.open and str(st.place) then out[#out + 1] = st.place end end
		return #out > 0 and out or nil
	end
	-- (no station yet - a crew Warlock's HI on its way - is "not known", never "somewhere else")
	local first
	for _, st in ipairs(list) do if st.open then first = st break end end
	local here = first and str(first.place)
	if here == "Unknown" then here = nil end
	local d = str(DR.char().dest)
	if d and d ~= "" then
		if here then
			if not samePlace(here, d) and not W.ZoneSaid(d) then d = here end
		elseif DR.ChosenMismatch then
			local miss, h = DR.ChosenMismatch()
			if miss ~= nil then d = str(h) end
		end
	else
		d = here
	end
	if not d or d == "Unknown" then return nil end
	return { d }
end

-- Whether a rider's request is for a place this window serves (a rider without one: yes).
-- served: DR.ServedPlaces() (nil: not known, yes); want: the place to test (else the rider's).
function DR.PlaceOK(c, served, want)
	if type(c) ~= "table" then return true end
	want = want or (DR.MultiStation and DR.MultiStation() and c.station) or c.forPlace
	if not want then return true end
	served = served or DR.ServedPlaces()
	if not served then return true end
	for _, p in ipairs(served) do
		if samePlace(want, p) then return true end
	end
	return false
end

-- A rider for a place we left who was neither summoned nor paid (those are never dropped).
function DR.PlaceStale(c, served)
	if type(c) ~= "table" or not c.forPlace then return false end
	local s = c.state
	-- (a joined rider whose summon failed, tries >= 1, was not summoned either)
	if not (s == "queued" or s == "invited" or s == "joined") then return false end
	if (c.paid or 0) > 0 or c.prepaid or c.cameWith then return false end
	if DR.PlaceOK(c, served) then return false end
	-- (2.9.2 A2) A booked rider whose station summoner is temporarily away is kept, never silently dropped.
	local stWant, fpWant = str(c.station), str(c.forPlace)
	if (stWant or fpWant) and DR.Stations then
		for _, st in ipairs(DR.Stations()) do
			if st.away and not st.off then
				if (stWant and samePlace(stWant, st.place)) or (fpWant and samePlace(fpWant, st.place)) then
					return false
				end
			end
		end
	end
	return true
end

-- A Warlock who typed a place (Settings, /wuber drive dest) and stood there,
-- then left it (a hearth, a flight): they summon where they stand now, not to the typed place, and
-- the console says so. Not with several stations or another chosen summoner (the place is theirs).
local follow = { at = nil }
local function followMe()
	local ch = DR.char()
	local d = str(ch.dest)
	if not d or d == "" or not DR.IsWarlock() or multi() then
		follow.at = nil
		return false
	end
	local here = DR.PlaceOf("player")
	if not here then return false end -- a loading screen
	if samePlace(here, d) then
		follow.at = d
		return false
	end
	if follow.at ~= d then return false end
	follow.at = nil
	for _, k in ipairs(DR.Summoners and DR.Summoners() or {}) do
		if k ~= myKey() then return false end
	end
	if not DR.ChoosesCaster() then -- (3.0.0) every Warlock summons: another one here still does, at the place that is set
		for _, k in ipairs(DR.CastOrder()) do
			if k ~= myKey() then return false end
		end
	end
	ch.dest = ""
	W.Log("place.changed", "i-left-the-typed-place", nil, W.LogPlace(here))
	DR.Alert(W.Lf("You left %s: you summon to %s now, where you stand.", d, here), "info")
	if DR.SendConfig then DR.SendConfig() end
	W.Fire("SETTINGS", "dest")
	DR.Changed()
	return true
end

-- Riders for a place we left go, once the new place has held DR.PLACE_SETTLE seconds
-- (force: at once - Close/Open, a place set by hand). Only the window that invites decides (the
-- others hear DROP). A rider we told something (an invite, a whisper) is owed the sorry whisper;
-- one in the group stays there, ignored. Returns how many went.
function DR.PlaceSweep(force)
	if not DR.db or not DR.on or DR.Role() ~= "driver" then return 0 end
	if W.InGroup() and not DR.IsLeader() then return 0 end
	if DR.Mode and DR.Mode() == "raid" then return 0 end
	followMe()
	local served = DR.ServedPlaces()
	if not served then return 0 end
	local t, n = GetTime(), 0
	local several = multi()
	for _, c in ipairs(DR.Sorted()) do
		local s = c.state
		-- a request made while the place was not known: for the place we serve now
		if not c.forPlace and (s == "queued" or s == "invited" or s == "joined") then
			c.forPlace = (several and c.station) or served[1]
		end
		if s == "queued" and not askOK(c) then
			-- (00:53) asked for a place we don't serve (read before we knew ours): a lead, not invited
			W.Log("ask.only-listed", "asked-for-another-place", c.key, W.LogPlace(c.askFor))
			c.state, c.askedFor, c.askFor, c.heardBy = "lead", c.askFor, nil, c.heardBy or myKey()
			W.Fire("DRIVE_STATE", c, "queued")
			if W.InGroup() then DR.Send("DROP", c.name) end
			DR.Changed()
		elseif DR.PlaceStale(c, served) then
			c.placeOffAt = c.placeOffAt or t
			if force or t - c.placeOffAt >= DR.PLACE_SETTLE then
				local told = c.state ~= "queued" or c.greeted or c.priceTold or c.offerTold or c.whereTold or c.busyTold
				local speaks = c.heardBy == nil or c.heardBy == myKey()
				local from = (DR.MultiStation and DR.MultiStation() and c.station) or c.forPlace
				-- several stations: "Undercity and Orgrimmar", not one picked at random
				local to = several and DR.PlacesText and DR.PlacesText() or served[1]
				DR.moved[c.key] = { name = c.name, key = c.key, from = from, to = served[1], movedTo = to, at = t,
					told = not (told and speaks), invited = c.state == "invited" }
				if DR.units[c.key] then DR.ignored[c.key] = true end
				if W.InGroup() then DR.Send("DROP", c.name) end
				DR.Remove(c, "moved")
				n = n + 1
			end
		else
			c.placeOffAt = nil
		end
	end
	for k, m in pairs(DR.moved) do
		if t - (m.at or t) > DR.MOVED_TTL then DR.moved[k] = nil end
	end
	return n
end

---------------------------------------------------------------------------
-- Once a second: the riders' clocks (DR.Tick in Drive_Service calls this)
---------------------------------------------------------------------------

-- (d4 g) A rider still waiting (joined, never summoned by us, nothing paid, no trade) who was seen away
-- and now stands here: arrived another way. Starts the hold clock (c.hereSince). Only the window that
-- leads decides. One who was already beside us when listed (a test summon, a friend) is left be: that
-- row says "is here (no ride)" as before.
DR.WALK_HOLD = 4
-- (3.0.0) A Warlock without Wuber at the station I am away from: no message and perhaps no event tells this window of their summons.
local function unseenSummons(c)
	local _, _, st = DR.AwayStation(c)
	for _, k in ipairs(st and st.summoners or {}) do
		if DR.IsPlainSummoner(k) then return true end
	end
	return false
end
-- (2.9.26) Seen away: on another map than mine, or still out of sight SIGHT_SETTLE seconds after they joined. Somebody who joins
-- beside me may come to my copy of the world a moment later (another layer), and the game may not know their map yet.
-- (3.0.0) Never while they stand beside me, whatever station they wait for.
DR.SIGHT_SETTLE = 15
local function seenAway(c, unit, now)
	if DR.Here(unit) then return false end
	local mine, theirs = DR.MapOf("player"), DR.MapOf(unit)
	if mine and theirs and mine ~= theirs then return true end
	return now - (c.joinedAt or c.cameWith and c.at or 0) >= DR.SIGHT_SETTLE
end
-- (3.0.0) The first friend who came along (c.cameWith) and is far away: perhaps a customer the driver invited by hand, for the big button
-- to offer (Drive.Plan). Who stands here, or at another place of ours, came to click.
function DR.FriendAway()
	local best
	for key, c in pairs(DR.customers) do
		local unit = c.cameWith and c.state == "lead" and DR.units[key]
		if unit and not (best and best.order < c.order) and DR.Online(unit) ~= false and not DR.Dead(unit) and not DR.HereFor(c, unit) and seenAway(c, unit, GetTime()) then
			local place, ours = DR.PlaceOf(key), false
			for _, p in ipairs(place and DR.ServedPlaces() or {}) do ours = ours or samePlace(p, place) end
			if not ours then best = c end
		end
	end
	return best
end
function DR.ArrivedAnotherWay(c, now)
	if c.state ~= "joined" or not c.farSeen or (c.tries or 0) > 0 or c.caster or c.prepaid or c.cameWith then return false end
	if c.gifted and not (c.guildHouse and not c.wuberRide) then return false end -- (3.0.0) a guild member in the group who walks up: as any other
	if (c.paid or 0) > 0 or c.tradeAt or c.boxed or c.priority then return false end
	if DR.Role() ~= "driver" or (W.InGroup() and not DR.IsLeader()) then return false end
	if unseenSummons(c) then return false end
	c.hereSince = c.hereSince or now
	return true
end

-- (2.9.13) "Bea summons Kim" on this window's button (DR.turnLine, Drive.Plan) stands no longer than its reason: when no cast comes,
-- Bea's window is asked whether it has Kim to summon too (TURN). TURN_ASK seconds after the line came, and each time twice as long after.
DR.TURN_ASK = 10
local function askTurn(now)
	local l = DR.turnLine
	local c = l and l.c
	if not c or DR.customers[c.key] ~= c or c.state ~= "joined" or not DR.peers[l.who] or now - l.at < l.wait then return end
	if DR.CasterBusy and DR.CasterBusy(l.who) then return end
	l.at, l.wait = now, l.wait * 2
	DR.Send("TURN", c.name, l.who, math.floor(now - (c.joinedAt or c.at or now)), c.station or "")
	if (c.paid or 0) > 0 then DR.SendState(c) end
end

-- (3.0.0) Called off during the cast (c.cancelled), and that summon brought nobody: off the list, and not offered again. As soon as the
-- game says they declined it, or it failed and the game shows no box; else once a box would have run out. While one can still be
-- taken the row stays with its fare.
DR.OFF_SURE = 3
local function calledOff(c, now)
	if c.cancelled ~= "app" or c.state == "summoning" or DR.Role() ~= "driver" then return false end
	if W.InGroup() and not (DR.IsLeader() or DR.IsCaptain()) then return false end
	if c.saidNo then return true end
	local noBox = DR.NoSummonBox ~= nil and DR.NoSummonBox(c)
	if c.state == "waiting" then return noBox and now - (c.endAt or c.at or now) > DR.WAIT_TTL - 2 end -- (before a crew window has them to summon again)
	return now - (c.castAt or 0) > DR.WAIT_TTL or noBox and now - (c.at or now) > DR.OFF_SURE
end

-- Called off, here, and the game says their summon box is still open: they did not come by that summon. A yes to it still lands (and
-- owes); when the box goes without one, that was a no.
local function cameWithBox(c)
	if c.cancelled ~= "app" or c.summonAccepted or not DR.SummonPending then return false end
	if DR.SummonPending(c) then
		c.openHere = true
	elseif c.openHere and DR.NoSummonBox(c) then
		c.saidNo = true
	else
		return false
	end
	return true
end

-- underWay (3.0.0): nobody is taken any more (closed, or raid summons run), and a rider was already being summoned: only who is
-- on the way is followed until they land, so their fare is asked for and counted.
function DR.QueueTick(now, underWay)
	local opts = o()
	if underWay then
		local sell = DR.Mode() ~= "raid"
		if sell then askTurn(now) end -- (3.0.3) closed: the riders in the group are still summoned (Drive.Plan)
		for key, c in pairs(DR.customers) do
			local again = sell and c.state == "joined" and (c.tries or 0) > 0 and not c.cancelled -- (that summon was taken for lost, and may have brought them)
				and DR.units[key] and DR.Online(DR.units[key]) ~= false and DR.ArrivedAt(c, DR.units[key])
			local unit = (c.state == "summoning" or c.state == "waiting" or again) and DR.units[key]
			if unit then
				-- (3.0.3) the two times below run out for a rider who has lost the connection as well: such a summon stayed under way for good
				if DR.Online(unit) ~= false and DR.ArrivedAt(c, unit) then
					c.hereSince, c.arrivedAt = nil, now
					DR.SetState(c, "arrived")
					if c.prepaid then
						c.prepaid = nil
						if not c.guildCounted then DR.session.rides = DR.session.rides + 1 end
						DR.SetState(c, "paid")
						if c.thanked then c.doneAt = now DR.SetState(c, "done") end
					end
				elseif c.state == "summoning" and now - (c.castAt or c.at or now) > DR.CAST_TTL or c.state == "waiting" and now - (c.endAt or c.at or now) > DR.WAIT_TTL then
					summonFailed(c, c.state == "waiting" and "not-accepted-in-time" or "no-end-of-the-cast-seen")
					DR.SetState(c, "joined")
				end
			elseif c.state == "arrived" and now - (c.arrivedAt or now) <= 10 and DR.GuildHouseCheck then
				DR.GuildHouseCheck(c) -- (as below)
			elseif c.state == "joined" and sell then
				takeEarly(c)
				c.offlineAt = DR.units[key] and DR.Online(DR.units[key]) == false and (c.offlineAt or now) or nil
			elseif c.stayed and c.state == "queued" and now - (c.at or now) > DR.QUEUE_TTL then
				DR.Remove(c, "expired")
			elseif c.stayed and c.state == "invited" and now - (c.invitedAt or c.at) > (opts.inviteTimeout or 90) then
				DR.Remove(c, "timeout")
			end
		end
		return
	end
	askTurn(now)
	for key, at in pairs(DR.offerRefused) do
		if now - at >= DR.OFFER_GAP then DR.offerRefused[key] = nil end
	end
	for key, e in pairs(DR.leftEarly) do
		if now - (e.at or 0) > DR.LEFT_EARLY_KEEP then
			DR.leftEarly[key] = nil
			DR.Changed()
		end
	end
	for key, at in pairs(DR.slipped) do
		if now - at > DR.LEFT_EARLY_KEEP then DR.slipped[key] = nil end
	end
	for key, e in pairs(DR.missed) do
		if now - e.at > DR.MISS_KEEP then DR.missed[key] = nil end
	end
	for key, e in pairs(DR.cameNot) do
		if now - e.at > DR.AGAIN.KEEP then DR.cameNot[key] = nil end
	end
	for key, e in pairs(saidGrouped) do
		if now - e.at > DR.AGAIN.KEEP then saidGrouped[key] = nil end
	end
	if DR.AutoPauseCheck then DR.AutoPauseCheck() end -- (driver auto pause) a flight has no event of its own at landing
	if DR.CheckLastRide then DR.CheckLastRide() end
	DR.PlaceSweep()
	DR.SettleShort()
	for key, c in pairs(DR.customers) do
		local unit = DR.units[key]
		local state, age = c.state, now - (c.at or now)
		-- a rider in the queue whose name bounced and who has said something since is on after all
		if c.bounced and not bouncedRow(key) then
			c.bounced = nil
			if state == "queued" or state == "invited" then c.offlineAt = nil end
		end
		if state == "lead" then
			if c.cameWith then
				if not unit then DR.Remove(c, "left") end
			elseif age > (DR.LeadLife and DR.LeadLife(c) or DR.LEAD_TTL) then
				DR.Remove(c, "expired")
			end
		elseif state == "queued" then
			if c.offlineAt and now - c.offlineAt >= DR.OFFLINE_GRACE then
				DR.Remove(c, "missing")
			elseif age > DR.QUEUE_TTL then
				DR.Remove(c, "expired")
			end
		elseif state == "invited" then
			if noSeat(c) then c.noSeat = true end -- (4.2.1: the party is full while their invite is open: DR.SeatLost)
			if c.offlineAt and now - c.offlineAt >= DR.OFFLINE_GRACE then
				DR.Remove(c, "missing")
			elseif now - (c.invitedAt or c.at) > (opts.inviteTimeout or 90) and not DR.SeatLost(c) then -- (4.2.1, SeatLost: in line again)
				noteMissed(c)
				DR.Remove(c, "timeout")
				if not c.asksAgain then DR.inviteMisses = (DR.inviteMisses or 0) + 1 end
				if DR.inviteMisses == 3 and not c.asksAgain then
					DR.Alert(W.L["Three invites in a row went unanswered. If those players never saw one, invite by hand (/invite Name): they still become riders."], "info")
				end
			end
		elseif state == "joined" or state == "summoning" or state == "waiting" then
			local dropped = false
			if state == "joined" then takeEarly(c) end
			DR.WantsLook(c)
			if unit and DR.Online(unit) == false then
				c.offlineAt = c.offlineAt or now
				if now - c.offlineAt >= DR.OFFLINE_GRACE then
					lineLost(c)
					dropped = true
				end
			else
				c.offlineAt = nil
				if state == "joined" and unit and DR.Dead(unit) then c.at, age = now, 0 end -- (3.0.0) no summon reaches the dead: they wait for one from when they live
			end
			if not dropped and calledOff(c, now) then
				W.Log("ride.cancelled", "and-no-summon-brought-them", key)
				keepEarly(c, true) -- (3.0.0) what they had paid counts for their next ride
				DR.CallOff(c)
				DR.Do("DROP", c.name)
				dropped = true
			end
			local hereNow = not dropped and unit and (DR.ArrivedAt and DR.ArrivedAt(c, unit) or (not DR.ArrivedAt and DR.Here(unit)))
			if hereNow and cameWithBox(c) then hereNow, dropped = nil, true end
			if not dropped and unit and not hereNow then
				c.hereSince = nil
				if not c.farSeen and seenAway(c, unit, now) then c.farSeen = true end
			end
			if not dropped and hereNow and DR.ArrivedAnotherWay(c, now) then
				-- (d4 g) came by foot or another summon: held for DR.WALK_HOLD, then the row goes as a hand removal does
				-- (2.6.1) arrival without summon and without seen scroll cast: warn-only, never auto-block
				if DR.OnArrivalWithoutSummon then DR.OnArrivalWithoutSummon(c) end
				if now - c.hereSince >= DR.WALK_HOLD then W.Log("ride.here", "came-without-my-summon", key) DR.Do("DROP", c.name) end
			elseif not dropped and hereNow then
				c.hereSince = nil
				if (c.tries or 0) == 0 and not (c.calledAt and unseenSummons(c)) or c.saidNo then c.walked = true end -- (asked for: summoned; 3.0.0: who declined the summon came another way)
				c.arrivedAt = now
				DR.SetState(c, "arrived")
				if c.prepaid and c.state == "arrived" then
					-- 2.3.0: paid by trade before arriving: paid now
					c.prepaid = nil
					if not c.guildCounted then DR.session.rides = DR.session.rides + 1 end -- (2.8.2) counted when it landed
					DR.SetState(c, "paid")
					if c.thanked then c.doneAt = now DR.SetState(c, "done") end -- (3.0.0) another window has thanked them already
				end
			elseif not dropped and state == "summoning" and (now - (c.castAt or c.at or now) > DR.CAST_TTL
				or (not c.summonAccepted and DR.ClaimGone and DR.ClaimGone(c.caster, now))) then
				summonFailed(c, now - (c.castAt or c.at or now) > DR.CAST_TTL and "no-end-of-the-cast-seen" or "summoner-left-or-went-silent") -- (review 2.2 #4: also when the caster left or went silent)
				DR.SetState(c, "joined")
			elseif not dropped and state == "waiting" and now - (c.endAt or c.at or now) > DR.WAIT_TTL then
				summonFailed(c, "not-accepted-in-time")
				DR.SetState(c, "joined")
			elseif not dropped and state == "joined" and opts.awayGuard and not c.awayAt and age > DR.AWAY_AFTER
				and now - (DR.driverActAt or 0) > DR.AWAY_AFTER and (not unit or DR.Online(unit))
				and DR.IsLeader() and DR.Role() == "driver" and not (DR.IsPaused and DR.IsPaused()) then
				-- a rider waits 4 minutes and nobody summons: the driver is away
				c.awayAt = now
				if DR.SetPaused then DR.SetPaused(true, "a-rider-waited-4-minutes", key) end
				DR.Alert(W.Lf("Paused: %s waited 4 minutes for a summon. Resume when you're back.", W.ShowName(c.name, "rider")), "away")
			end
		elseif state == "arrived" then
			-- (3.0.0) the game tells a guild only once it shows the player: a moment after landing, before the trade opens
			if now - (c.arrivedAt or now) <= 10 and DR.GuildHouseCheck then DR.GuildHouseCheck(c) end
		elseif state == "paid" then
			if c.gone and (c.thanked or age > 120) then DR.Remove(c, "done") end
		elseif state == "done" then
			if not unit or c.refused and age > DR.NO_SHOWN then DR.Remove(c, "done") end
		end
	end
end
