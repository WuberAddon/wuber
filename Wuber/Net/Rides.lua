-- Module: Net.Rides
-- Purpose: Rider side of a ride: W.RequestRide/CancelRide/Rate/EndRide, stage tracking,
--   arrival, auto-accept of invites and summons, the fare and trade-window payment,
--   restoring a ride after /reload.
-- API: W.RideActive, W.AlreadyAt, W.RequestRide, W.CancelRide, W.EndRide, W.Rate, W.ClearRide,
--   W.RequestWhisper, W.RequestMacro, W.CancelWhisper, W.CancelMacro, W.CheckArrival,
--   CX.autoEnd, CX.driverHeard, W.CheckRide, W.GroupKeys, W.AutoLeave, W.tradeOpen, W.FareSteps, W.PayFare,
--   W.RideTrader, W.TradePartnerOK, W.OutsideRideGroup, W.SummonerMapOK, W.FareLeft, W.THANK_GAP, W.THANK_PER_HOUR, W.BALLER_TIP_WINDOW,
--   W.ValidateThankText, W.ThankDriver, W.Booking, W.Booking.ON, W.Booking.Plan, W.Booking.Start,
--   W.Booking.Cancel, W.Booking.State, W.LetDown (2.9.6), W.SeenWaiting (2.9.11), W.RidePlace (3.0.0), W.RideStalled (4.2.1: a wait that leads nowhere), W.GlowForecast, W.GlowDriverRow, W.GlowForecastFor (2.9.0 GLOW UP)
-- Internals: heardAccept, heardDecline, heardQueue, heardStage, restoreRide, requestArgs, noteLetDown, weighRide, moreToAsk,
--   rideWent, Mod.lookRow, Mod.SEEN (2.9.11), Mod.rideGlow (2.9.0: r.glow when the tip counts),
--   Mod.trade, Mod.lookAtTrade, Mod.othersTrade, Mod.othersGold (3.0.0: whose window the open trade is),
--   goesOn, leaveSoon, leaveLook, Mod.leaveCancelled, Mod.cancelled, Mod.leaving (3.0.0: a cancelled ride: said again, and out of the group),
--   Mod.backAgain (3.0.0: a ride taken up again after a login), Mod.driverOnline, decline (the one place where Wuber turns an invite down),
--   Mod.WAY, Mod.wayBegins, Mod.wayOut, Mod.wayPlace, Mod.wayOf, Mod.casting, Mod.sinceNext, Mod.waited, Mod.wayLeft, Mod.wayLook, reallyDid,
--   Mod.wasTogether, Mod.mayHaveLanded (4.2.1: how a ride's wait goes on, for W.RideStalled)
-- Marks on W.ride for the screens: r.otherDeclined (3.0.0: the last invite for the ride was turned down in the moment it came, and not by
--   the player nor by Wuber); r.inviteOver (3.0.0, saved: the ride's own invite was answered or taken back, or somebody else's came after it)
-- Uses: Net.Base, Net.Community, Net.Transport
-- Later: Net.Bounty (W.Bounty.Mine/Cancel),
--   Drive.Queue (DR.Classify), Net.Beacons (W.GlowTier), FX.Moments (FX.OnGlow, at run time)
-- Events: listens On CHAT_MSG_SYSTEM, On PARTY_INVITE_REQUEST, On GROUP_ROSTER_UPDATE, On
--   CONFIRM_SUMMON, On CANCEL_SUMMON, On GROUP_LEFT, On GROUP_JOINED, On ZONE_CHANGED_NEW_AREA, On PLAYER_REGEN_ENABLED,
--   On PLAYER_ENTERING_WORLD, On ZONE_CHANGED, On ZONE_CHANGED_INDOORS, On TRADE_SHOW, On
--   TRADE_CLOSED, On TRADE_REQUEST_CANCEL, On TRADE_SHOW, On TRADE_ACCEPT_UPDATE, On
--   UI_INFO_MESSAGE, On UI_ERROR_MESSAGE, On TRADE_CLOSED, On PLAYER_TRADE_MONEY, On PLAYER_MONEY; fires
--   DRIVERS, RIDE, RIDE_GLOW, RIDE_GOLD (r, copper, to whom: gold of a trade counts for this ride now), TRADE_STRANGER; listens RIDE (who may take the fare can change under an open trade)
-- Standalone: no
-- Test: tests/net/rides_test.lua
-- From: Net.lua 2132-2942 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Being a rider: the ride
---------------------------------------------------------------------------

-- Whether the rider has a ride under way (not ended).
local _, W = ...
local Mod = W.Module("Net.Rides", { "Net.Base", "Net.Community", "Net.Transport" })
local BaseMod = W.Mod("Net.Base")
local CommunityMod = W.Mod("Net.Community")
local TransportMod = W.Mod("Net.Transport")
local ENDED, NETK, RANK, REASONS, STAGES = BaseMod.ENDED, BaseMod.NETK, BaseMod.RANK, BaseMod.REASONS, BaseMod.STAGES
local STAGE_ALIAS, STATE_LIMIT, clamp, clock, fb = BaseMod.STAGE_ALIAS, BaseMod.STATE_LIMIT, BaseMod.clamp, BaseMod.clock, BaseMod.fb
local localInt, myKey, netInt, now, rideId = BaseMod.localInt, BaseMod.myKey, BaseMod.netInt, BaseMod.now, BaseMod.rideId
local whisperedRecently, junkReply = BaseMod.whisperedRecently, BaseMod.junkReply
local CX = CommunityMod.CX
local hideInvitePopup, money = TransportMod.hideInvitePopup, TransportMod.money
local plain, str, num = W.Plain, W.Str, W.Num

local booking = { active = false, list = {}, index = 0, declined = {}, declinedKeys = {}, movedOn = {}, lateInvite = false, token = 0 }
local function bookingStop(status)
	booking.active = false
	booking.asking = nil
	booking.status = status
	booking.rideId = nil
	booking.movedOn = {}
	booking.token = booking.token + 1
end
local function bookingAccept()
	if not booking.active then return end
	booking.active = false
	booking.accepted = booking.asking
	booking.asking = nil
	booking.status = "accepted"
	booking.rideId = nil
	booking.token = booking.token + 1
end
local bookingAdvanceOrEnd
local inviteSeq = 0

function W.RideActive()
	return W.ride ~= nil and not ENDED[W.ride.state]
end

local SAVED = { "id", "driver", "addr", "driverKey", "service", "dest", "price", "state", "stage",
	"eta", "rated", "stars", "paid", "from", "reason", "summonAccepted", "inviter",
	"destWire", "destOk", "saved", "savedHow", "fromZone", "position", "line", "tier", "rides",
	"origGroup", "mates", "mateGap", "wasGrouped", "waitingOut", "autoAccepted", "payClicked", "noAddon",
	"startedAt", "arrivedAt", "arrivedZone", "driverMap", "driverX", "driverY", "wasFar", "unpaid", "removed", "endedBy", "flightCost", "flightExact", "paidSoFar",
	"payee", "payto", "summoner", "summonedBy", "crew", "gifted", "finishing", "summonFailed", "crewRide",
	"paidAt", "endedAt", "showPass", "arrivalSent", "thankSent", "moneyBefore", "tradeComplete", "tradeCompleteAt", "baller", "glow", "guildRide", "ballerPaid", "ballerTipUntil", "wuberHour", "refused", "outOf", "handed", "fareToCome", "inviteOver", "way", "sawBox", "settled" } -- (round 9: showPass; 2.4: arrivalSent; 2.6.2: thankSent; 2.8.1: baller; 2.8.2: the BALLER tip window; 2.9.0: glow; 2.9.1: wuberHour; 4.2.1: way, sawBox, settled: what the wait has brought, whether a summon was seen, whether the driver called the fare settled)

-- Keeps the ride in W.db.ride (picked up again after a /reload).
local function persist(r)
	if not W.db then return end
	if not r then
		W.db.ride = nil
		return
	end
	local saved = { savedAt = clock(), owner = myKey() } -- (the saved table is the account's: another character must not take the ride over)
	for _, k in ipairs(SAVED) do saved[k] = r[k] end
	W.db.ride = saved
end

local function fireRide(r)
	if r == W.ride then persist(r) end
	W.Fire("RIDE", r)
end

-- The finished ride into the trip history (W.AddTrip), then the milestones (one
-- "MILESTONE" event at most).
local function saveTrip(r)
	if r.trip or r.crewRide then return end -- (2.7.0) a crew ride is no trip: it counts for nothing
	r.trip = { id = r.id, at = clock(), driver = r.driver, driverKey = r.driverKey, service = r.service,
		dest = r.dest, price = r.price, stars = r.stars, saved = r.saved,
		savedValue = r.saved and W.TimeValue(r.saved) or nil, fromZone = r.fromZone,
		flightCost = r.flightCost, flightExact = r.flightExact, unpaid = r.unpaid or nil, -- (ended by the rider or by itself, never paid through Wuber)
		gift = r.gifted or nil, -- (2.7.0) the driver gifted it: no fare
		wuberHour = r.wuberHour or nil, -- (2.9.1) locked to WUBER HOUR at accept time
		baller = r.ballerPaid and true or nil, -- (2.8.1) BALLER MODE ride (2.8.2: the tip paid, in the fare's trade or a second one)
		guild = r.guildRide or nil, -- (2.8.2) a guild ride on the house
		savedHow = r.saved and (r.savedHow == "own" or r.savedHow == "shared") and r.savedHow or nil } -- (2.3.0: none = about)
	W.AddTrip(r.trip)
	W.Safe("milestones", W.CheckMilestones)
end

-- The trip a finished ride was kept as; after a /reload it is found by its id.
local function tripOf(r)
	local list = W.db and W.db.rides or {}
	for i = r.trip and 0 or #list, 1, -1 do
		if list[i].id == r.id then return list[i] end
	end
	return r.trip
end

-- (3.0.0) A ride that ended unpaid (End ride pressed too soon, or it ended by itself) can still be paid for this long: the driver often
-- trades a moment later. Not one the rider was thrown out of the group for, and no crew ride. The trip knows whether it is paid.
local LATE_FARE = 600
local function lateFare(r)
	if type(r) ~= "table" or r.state ~= "done" or not r.unpaid or r.removed or r.crewRide then return false end
	local trip = tripOf(r)
	local age = trip and trip.unpaid and clock() - (num(trip.at) or 0)
	return age and age >= 0 and age < LATE_FARE or false
end

-- (2.6.5 review item 10) Whether key is someone the ride's driver named for it: the payee, the summoner or the crew
-- (S fields 3 on), so an invite from them is the ride's.
local function rideTeam(r, key)
	if not key then return false end
	if r.payee and W.Key(r.payee) == key then return true end
	if r.summoner and W.Key(r.summoner) == key then return true end
	for _, k in ipairs(type(r.crew) == "table" and r.crew or {}) do
		if k == key then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- (2.9.6) Drivers who brought this player nothing
---------------------------------------------------------------------------
-- For this session, on this PC only, never sent. It changes one thing: the order in which drivers are asked and listed
-- (Net.DriverList, UI.Kit): behind the others. Nobody disappears, and everybody can still be picked by hand.
--   no answer, or accepted and then no invite: behind the others for KEEP seconds;
--   a refusal, whatever the reason (full, in a fight, just closed): only until their own Wuber says "open" again, AGAIN
--     seconds later at the earliest. The same for a late answer, a place in line, and a driver who says they are busy;
--   the second time within KEEP seconds: KEEP seconds, whatever they say.
-- A ride they really invite for clears it. What may be this player's own doing never counts: being in a group, a request
-- that never left (an account that cannot send, the game's throttle), and no word from anybody since (a lost connection).
-- (4.2.1) The same for a ride that never got under way: firm, mild (noteLetDown); over: their invite came. LET.early: waits given up lately (Mod.waited).
local LET = { KEEP = 900, AGAIN = 60, WAIT = 180, early = {} }
local letDown = {} -- key -> { at, n (times), soft (the refusal's rule), heard (W.net.heard when the unanswered request went), firm, over (4.2.1) }

-- how (4.2.1): "firm", "mild" or nil, the rules of 2.9.6
local function noteLetDown(r, soft, how)
	local key, t = r.driverKey, now()
	if not key or not how and (W.InGroup() or (fb.whispered[key] or -1) < (r.at or 0)) then return end
	for k, row in pairs(letDown) do
		if t - row.at >= LET.KEEP then letDown[k] = nil end
	end
	local before = letDown[key]
	if before and before.over and how ~= "mild" then before = nil end -- (they invited since: for the rules of 2.9.6 that wipes it out, as before)
	local n = before and before.n + 1 or 1
	letDown[key] = { at = t, n = n, soft = soft and n == 1, heard = not soft and not how and r.heardCount or nil,
		firm = how == "firm" or before and before.firm or nil }
	LET.early[key] = nil
end

-- (4.2.1) The driver's invite came to this rider (summoned: their summon did).
local function reallyDid(r, summoned)
	local key = r.driverKey
	if not key then return end
	LET.early[key] = nil
	if summoned then letDown[key] = nil
	elseif letDown[key] then letDown[key].over = true end
end

-- (4.2.1) The seconds this rider has already waited as the next one for the same driver, in rides they gave up lately.
function Mod.waited(key)
	local e = LET.early[key or ""]
	return e and now() - e.at < LET.KEEP and e.secs or 0
end

-- Whether this driver stands behind the others now.
function W.LetDown(key)
	local row = key and letDown[key]
	if not row then return false end
	if now() - row.at >= LET.KEEP then
		letDown[key] = nil
		return false
	end
	if row.over then return false end -- (4.2.1)
	if row.heard and W.net.heard <= row.heard then return false end
	if row.soft then
		local d = W.HeardDriver(key)
		if d and d.state == "open" and not d.told and (num(d.heard) or 0) >= row.at + LET.AGAIN then return false end
	end
	return true
end

-- An answer that came after we had moved on: slow, not silent.
local function lateAnswer(key)
	local row = key and letDown[key]
	if row and row.n == 1 and not row.firm then row.soft, row.heard = true, nil end
end

-- Whether the game brought an invite from the ride's driver or somebody they named for it.
local function reallyInvited(r)
	return r.inviter ~= nil and (r.inviter == r.driverKey or rideTeam(r, r.inviter))
end

-- A ride that is about to end as `state`, or that a booking moves on from: does it count?
local function weighRide(r, state, reason)
	if now() - (r.at or now()) >= LET.AGAIN then W.Mod("Net.Beacons").newTurns() end -- (4.2.1: a new order for the next ride)
	if state == "timeout" then return noteLetDown(r) end
	if state == "declined" then
		if Mod.wayLeft(r) then return noteLetDown(r, true, "mild") end
		return reason ~= "group" and reason ~= "left" and noteLetDown(r, true) or nil
	end
	if state ~= "failed" and state ~= "cancelled" then return end
	-- (4.2.1) a ride that did not move (W.RideStalled): firm
	local led = W.RideStalled(r, state == "cancelled" and not reallyInvited(r))
	if led == "line" or led == "summon" then return noteLetDown(r, false, "firm") end
	-- the rule of 2.9.6: they said yes and never invited (somebody else's open invite kept theirs out: Mod.noteOther)
	local waited = r.acceptedAt and (RANK[r.state] or 0) < RANK.ingroup and not reallyInvited(r) and not r.otherInvite
	if waited and state == "cancelled" then
		-- the wait since they accepted, or since they first said "you are next"; an instance or a fight of the player's own is not theirs
		local held = (r.heldFor or 0) + (r.heldAt and now() - r.heldAt or 0)
		waited = now() - math.max(r.acceptedAt, r.nextAt or 0) - held >= LET.WAIT
	end
	if waited then
		local d = W.HeardDriver(r.driverKey)
		return noteLetDown(r, type(d) == "table" and d.state ~= "open" or (r.position or 1) > 1)
	end
	-- (4.2.1) given up sooner, or after an invite that led to no summon: mild
	if led == "next" or Mod.wayLeft(r) then return noteLetDown(r, true, "mild") end
	local secs = state == "cancelled" and Mod.sinceNext(r)
	if secs then LET.early[r.driverKey] = { at = now(), secs = secs + Mod.waited(r.driverKey) } end
end

---------------------------------------------------------------------------
-- (2.9.11) Waiting riders are judged by what the rider sees
---------------------------------------------------------------------------
-- A driver's row says how many riders wait (D field 13) and how many are ahead (field 28). While a driver holds my ride I am one
-- of them, and every release says so in each D: busy, a rider in the queue, or a rider ahead. A row that says less than I know
-- counts for me with the riders I know of, for KEEP seconds: one in their group is one, one in line is their own place. It changes
-- only the order in which drivers are asked and listed (3.0.0: the list goes by who can summon now too, unless the player sorts by
-- price) and who counts as free (Net.DriverList), for this player, on this PC, this session;
-- nothing is said, sent or saved. How long a ride takes is never judged: clickers are away, a rider is slow.
-- In doubt the row counts as it is (Mod.lookRow says when it is looked at), and it takes three things in this order: their word
-- that they took my ride, LATE seconds later a new D of theirs that says less, and then their next step with this same ride.
-- A ride in which their row says it right ends it.
local SEEN = { LATE = 60, KEEP = 3600 }
Mod.SEEN = SEEN -- (tests)
local seenWaiting = {} -- key -> { at, n }

-- How many riders this player saw waiting with a driver whose row said less (0: none, or long ago).
function W.SeenWaiting(key)
	local row = key and seenWaiting[key]
	if not row then return 0 end
	if now() - row.at >= SEEN.KEEP then
		seenWaiting[key] = nil
		return 0
	end
	return row.n
end

local function noteWaiting(key, n)
	for k, row in pairs(seenWaiting) do
		if now() - row.at >= SEEN.KEEP then seenWaiting[k] = nil end
	end
	seenWaiting[key] = { at = now(), n = n }
end

-- The driver's next step with this ride: in line it is my place, told again (place; at an invite my wait in line is over), in the
-- group the summon. r.saidLess: { queue, place }, what a D said while I was in line at that place; r.saidNone: one said nobody
-- waits while I waited in their group; r.saidWell: one said it right.
local function rideWent(r, state, place)
	local less = r.saidLess
	if place then
		if less then less.place = math.min(less.place, place) end
		if less and less.place > less.queue then
			r.saidLess, r.judged = nil, true
			noteWaiting(r.driverKey, less.place)
		end
		return
	end
	r.saidLess = nil
	if state ~= "summoning" and state ~= "portal" then return end
	if r.saidNone then
		r.saidNone, r.judged = nil, true
		noteWaiting(r.driverKey, math.max(1, W.SeenWaiting(r.driverKey)))
	elseif r.saidWell and not r.judged then
		seenWaiting[r.driverKey] = nil
	end
end

-- Moves the ride forward (never back). Fires "RIDE". Returns whether it moved.
local function advance(r, state)
	if r ~= W.ride or ENDED[r.state] then return false end
	if (RANK[state] or 0) <= (RANK[r.state] or 0) then return false end
	if booking.active and r.id == booking.rideId then bookingAccept() end
	W.Log("myride." .. state, "was-" .. r.state, r.driverKey, state == "done" and (r.endedBy or r.doneByTimeout and "timeout" or r.unpaid and "unpaid" or "ok") or state == "arrived" and r.price or nil)
	r.state, r.changed = state, now()
	rideWent(r, state)
	if (RANK[state] or 0) >= RANK.accepted then r.acceptedAt = r.acceptedAt or now() end
	if state == "accepted" or state == "ingroup" then Mod.wayBegins(r) end -- (4.2.1: the wait for the invite, then the one for the summon)
	r.heldAt = nil -- (time held in the old state must not be added to the new state's clock)
	if reallyInvited(r) or W.InGroupWith(r.driverKey) then reallyDid(r, (RANK[state] or 0) >= RANK.portal) end
	if (RANK[state] or 0) >= RANK.arrived then r.summonUp, r.summonNoName = false, nil end
	if state == "arrived" then
		r.arrivedAt = r.arrivedAt or clock() -- time(): the 10 min after arriving survive a /reload
		if not r.arrivalSent and str(r.id) and r.id ~= "" and str(r.addr) and r.addr ~= "" then
			r.arrivalSent = true
			W.SendTo(r.addr, "L", r.id) -- (2.4) landed: the driver's verified count (Drive.Rank) needs the rider's own word
		end
	end
	if state == "done" then
		booking.movedOn = {}
		saveTrip(r)
		if W.ThankDriver then W.ThankDriver(r) end
		if W.AutoLeave then W.AutoLeave(r) end
	end
	fireRide(r)
	return true
end

-- Whether the ride's driver, or whoever invited us for it, is in our group.
local function rideGroup(r)
	return W.InGroupWith(r.driverKey) or (r.inviter ~= nil and W.InGroupWith(r.inviter))
end

---------------------------------------------------------------------------
-- (4.2.1) A ride that does not move: the page offers another driver (W.RideStalled)
---------------------------------------------------------------------------
-- r.way is what the wait has brought so far (saved with the ride, all times in clock() seconds).
local WAY = { STILL = 720, FULL = 1800, BACKS = 3, STEP = 3, AFTER = 180, TOP = 40, NEXT = 130, LEAST = 45, FRESH = 30, AHEAD = 4,
	GROUP = 600, EACH = 60, MOST = 10, LEAVE = 240, HANDS = 3, CAST = 120, CASTS = 360, SAID = 20, LET = 300,
	casting = { t = true, c = true, h = true, s = true } } -- the driver's words for a summon under way (Net.Portal)
Mod.WAY = WAY -- (tests)

-- (4.2.1) The wait begins, for the invite or for the summon. anew: nothing from before counts (a summon came, or the player was away from the game).
function Mod.wayBegins(r, anew)
	local was = not anew and type(r.way) == "table" and not r.way.own and r.way or {}
	r.way = { at = clock(), backs = 0, sat = num(was.sat), most = num(was.most) }
end

-- (4.2.1) Out of the driver's group without a summon: waiting for the next invite.
function Mod.wayOut(r)
	local w = type(r.way) == "table" and r.way or {}
	local sat = (num(w.sat) or 0) + math.max(0, (num(w.held) or clock()) - (num(w.at) or clock()))
	Mod.wayBegins(r)
	r.way.sat, r.way.again = sat, true
end

-- (4.2.1) The driver told a place. place: among those outside the group; whole: in the whole line.
function Mod.wayPlace(r, place, whole)
	if type(r.way) ~= "table" then Mod.wayBegins(r) end
	local w = r.way
	if w.last and place >= w.last + WAY.STEP and whole > (w.whole or 0) then w.backs = (num(w.backs) or 0) + 1 end
	w.last, w.whole = place, whole
	if not w.low or place < w.low or whole < w.least then w.at = clock() end
	w.low, w.least = math.min(w.low or place, place), math.min(w.least or whole, whole)
end

-- (4.2.1) The ride's wait while it is the driver's turn, and whether the player is in their group. nil while something is under way (an invite, a
-- summon, a trade, a payment), in a group of the player's own, with the crew, and for a ride that began in the driver's group.
function Mod.wayOf(r)
	local w = type(r) == "table" and r == W.ride and W.RideActive() and r.way
	if type(w) ~= "table" or w.held or not num(w.at) then return nil end
	local rank, group = RANK[r.state] or 0, rideGroup(r) or r.state == "ingroup"
	if rank < RANK.accepted or rank > RANK.summoning then return nil end
	if group and rank < RANK.ingroup or not group and W.InGroup() then return nil end
	if r.summonUp or r.crewRide or r.wasGrouped or r.otherGroup or r.paid or (num(r.paidSoFar) or 0) > 0 or W.tradeOpen then return nil end
	if W.InviteBox(r) or r.state == "invited" and r.inviter then return nil end
	return w, group
end

-- (4.2.1) Whether the driver says that a summon is under way.
function Mod.casting(r)
	local g = r.ritual
	return r.state == "summoning" or type(g) == "table" and WAY.casting[g.phase or ""] == true and now() - (num(g.at) or 0) < WAY.CAST
end

-- (4.2.1) The seconds this rider has been next in line while the driver's own row says "open" with room. nil: the driver could not invite them just now, or did.
function Mod.sinceNext(r)
	local w, group = Mod.wayOf(r)
	if not w or group or not num(w.open) or (num(w.low) or 1) > 1 then return nil end
	if r.inviter and (not w.again or w.own) then return nil end
	local from = math.max(w.at, w.open)
	return (num(w.word) or 0) - from >= WAY.FRESH and clock() - from or nil
end

-- (4.2.1) Why the ride does not move: "line" (the place stays), "next" (no invite), "summon" (no summon); nil: it moves, or it is not the driver's turn.
-- soon: the player leaves it now.
function W.RideStalled(r, soon)
	r = r or W.ride
	local w, group = Mod.wayOf(r)
	if not w then return nil end
	local t, backs = clock(), num(w.backs) or 0
	local still, late = t - w.at, -1 -- (late: the seconds over the limit)
	if num(w.said) then late = t - w.said - WAY.SAID end
	if backs >= WAY.BACKS then late = math.max(late, still - WAY.AFTER) end
	if group then late = math.max(late, still + (num(w.sat) or 0) - WAY.GROUP - WAY.EACH * math.min(WAY.MOST, num(w.most) or 0)) end
	if late >= (group and Mod.casting(r) and WAY.CASTS or 0) then return (group or num(w.said)) and "summon" or "line" end
	if group then return nil end
	if soon and (still >= WAY.LET and num(w.open) or backs >= WAY.BACKS - 1 and still >= WAY.AFTER) then return "line" end
	local least = num(w.least) or 0
	if still >= (least >= WAY.TOP and WAY.FULL or WAY.STILL) then return "line" end
	local secs = Mod.sinceNext(r)
	return secs and secs >= WAY.LEAST and secs + Mod.waited(r.driverKey) >= WAY.NEXT + WAY.EACH * math.min(WAY.AHEAD, math.max(0, least - 1)) and "next" or nil
end

-- (4.2.1) Whether a player who gives the ride up now was in the driver's group for long without a summon.
function Mod.wayLeft(r)
	local w, group = Mod.wayOf(r)
	if not w or r.sawBox or r.summonAccepted or r.tookBox then return false end
	local sat = (num(w.sat) or 0) + (group and clock() - w.at or 0)
	return sat - WAY.LEAVE - WAY.EACH * math.max(0, (num(w.most) or 0) - WAY.HANDS) >= (group and Mod.casting(r) and WAY.CASTS or 0)
end

-- (4.2.1) Every second (W.CheckRide), and at each place: keeps r.way. It notes a summon box however it came up, and tells the page when the offer of another
-- driver comes or goes (r.stalled).
function Mod.wayLook(r)
	local rank, t = RANK[r.state] or 0, clock()
	if rank < RANK.accepted or rank > RANK.portal then return end
	if type(r.way) ~= "table" then Mod.wayBegins(r) end
	local w = r.way
	if W.InInstance() or W.InCombat() or r.otherGroup or W.InviteBox(r) == "other" or plain(BaseMod.call(rawget(_G, "UnitIsDeadOrGhost"), "player")) == true then
		if not w.held then
			w.held = t
			persist(r)
		end
	elseif w.held then
		local gone = math.max(0, t - (num(w.held) or t))
		for _, k in ipairs({ "at", "open" }) do w[k] = num(w[k]) and math.min(t, w[k] + gone) or nil end
		w.held = nil
		persist(r)
	end
	if rideGroup(r) then w.most = math.max(num(w.most) or 0, (num(BaseMod.call(rawget(_G, "GetNumGroupMembers"))) or 1) - 1) end
	-- could the driver invite? Their own row alone says so, no hearsay. (Nothing heard of them: for as long as a row stands, as before)
	local d = W.HeardDriver(r.driverKey)
	if type(d) == "table" and not d.told then
		local room = d.state == "open" and (num(d.seats) or 1) > 0
		w.open, w.word = room and (num(w.open) or t) or nil, room and math.floor(t - (now() - (num(d.heard) or now())) + 0.5) or nil
	elseif w.open and t - (num(w.word) or 0) > NETK.DRIVER_TTL then
		w.open = nil
	end
	if not r.sawBox and (r.summonUp or rideGroup(r) and (TransportMod.summonLeft() or 0) > 0) then
		r.sawBox = true
		persist(r)
	end
	local stalled = W.RideStalled(r)
	if stalled ~= r.stalled then
		r.stalled = stalled
		W.Log("myride.wait", stalled and "another-driver-offered" or "goes-on", r.driverKey, stalled)
		fireRide(r)
	end
end

-- (4.2.1) Whether the player was in the ride's group: no summon reaches anybody else.
function Mod.wasTogether(r)
	if rideGroup(r) or r.grouped or r.mateGap then return true end
	for k in pairs(type(r.mates) == "table" and r.mates or {}) do
		if k == r.driverKey or k == r.inviter or rideTeam(r, k) then return true end
	end
	return false
end

-- (4.2.1) Whether this player has landed, as far as their own Wuber can tell: a summon box was seen, or they were in the driver's group and are where the
-- ride was to end. A ride with the crew ends as it is told.
function Mod.mayHaveLanded(r)
	if r.crewRide or (RANK[r.state] or 0) >= RANK.portal then return true end
	if r.sawBox or r.summonUp or r.summonAccepted or r.tookBox or r.summonedBy then return true end
	if not Mod.wasTogether(r) then return false end
	if W.HereIs(r.dest) or not W.ExactPlace(r.dest or "") then return true end
	local d = W.drivers[r.driverKey] or W.hiddenDrivers and W.hiddenDrivers[r.driverKey]
	local yards = d and not d.told and W.YardsTo(d.mapID, d.x, d.y) or W.YardsTo(r.driverMap, r.driverX, r.driverY) -- (where they are by their own word, not by hearsay)
	return yards ~= nil and yards <= W.TOWN_YARDS
end

-- (2.8.2) The seconds of shades I still wear from an earlier paid BALLER ride (W.BallerShadesLeft: 3 days, the whole
-- account) that others may see: nil with "Show my BALLER shades" off or none left.
local function shownShadesLeft()
	if W.db and W.db.ballerShades == false then return nil end
	return type(W.BallerShadesLeft) == "function" and W.BallerShadesLeft() or nil
end

-- (2.8.2) The channel reminder of them follows docs/POLITE-SENDING.md: nothing in combat, in an instance or while this
-- account cannot send (Net.Transport's back-off); the next one comes at its time.
local function shadesQuiet()
	if type(W.InCombat) == "function" and W.InCombat() then return true end
	if type(W.InInstance) == "function" and W.InInstance() then return true end
	return W.net ~= nil and W.net.cantSend == true
end

-- (2.8.2) The ride id the shades' "3" and "4" carry: the paid BALLER ride's own, or a fresh one when none was kept (a U
-- with no well-formed ride id is dropped by those who hear it).
local function shadesRideId()
	return rideId(W.db and W.db.ballerShadesRide) or (type(W.NewRideId) == "function" and W.NewRideId()) or nil
end

-- (2.8.2) The shades I still wear, marked here (over my own head) and told to the channel with the seconds left:
-- U <ride id> "4" <seconds>. Only with "Show my BALLER shades" on (off: nothing is sent about them), never while a
-- BALLER ride of mine is under way (its "1" stands), and the channel part only when not quiet (above).
-- Returns whether it was sent.
local function announceShades()
	local left = shownShadesLeft()
	if not left then return false end
	local r = W.ride
	if type(r) == "table" and r.baller and not r.paid and W.RideActive() then return false end
	local t = type(W.WallNow) == "function" and W.WallNow() or nil
	if t and type(W.BallerMark) == "function" then W.BallerMark(myKey(), "4", t + left) end
	if shadesQuiet() then return false end
	local id = shadesRideId()
	if id and type(W.SendChannel) == "function" then W.SendChannel("U", id, "4", tostring(left)) end
	return true
end
W.BallerAnnounce = announceShades

-- (2.8.2) BALLER undone on this ride (pressed again, or the ride ended unpaid): "0" to the driver (the +5g leaves the row)
-- and the channel, carrying the seconds left on the shades of an earlier paid BALLER ride when I still wear them and show
-- them, so nobody (me included) loses those 3 days; a 2.8.1 copy drops the extra field. My own mark goes the same way.
local function undoBaller(r)
	local left = shownShadesLeft()
	local t = type(W.WallNow) == "function" and W.WallNow() or nil
	if not t then left = nil end
	if type(W.BallerMark) == "function" then
		if left then W.BallerMark(myKey(), "4", t + left) else W.BallerMark(myKey(), "0") end
	end
	local secs = left and tostring(left) or nil
	if str(r.addr) and r.addr ~= "" and str(r.id) and r.id ~= "" then
		if secs then W.SendTo(r.addr, "U", r.id, "0", secs) else W.SendTo(r.addr, "U", r.id, "0") end
	end
	if type(W.SendChannel) == "function" and str(r.id) and r.id ~= "" then
		if secs then W.SendChannel("U", r.id, "0", secs) else W.SendChannel("U", r.id, "0") end
	end
end

-- Clears BALLER MODE state locally and notifies both driver and channel observers.
local function clearBaller(r)
	if not (r and r.baller) then return end
	r.baller = nil
	undoBaller(r)
end

-- (2.8.2) A guild ride on the house (r.guildRide: the driver's gift said "g") has nothing to pay, yet the rider may
-- still tip with BALLER MODE: on landing it waits on the pay card for GUILD_TIP_WAIT seconds, then is done by itself.
-- With BALLER MODE on it waits for that trade (or End ride), and looks again each GUILD_TIP_WAIT. Returns true while
-- the ride waits (the caller does not end it).
local GUILD_TIP_WAIT = 90
-- landed and not done: on the pay card ("arrived"), or a trade opened there ("paying": it stays so after a cancel)
local function landed(r) return r.state == "arrived" or r.state == "paying" end
local function guildWait(r)
	if not (r and r.guildRide) or r.paid or r ~= W.ride or ENDED[r.state] then return false end
	r.guildWaitGen = (r.guildWaitGen or 0) + 1
	local gen = r.guildWaitGen
	W.After(GUILD_TIP_WAIT, function()
		if W.ride ~= r or r.guildWaitGen ~= gen or r.paid or ENDED[r.state] or not landed(r) then return end
		if r.baller then guildWait(r) return end
		advance(r, "done")
	end)
	return true
end
Mod.guildWait = guildWait

-- Ends the ride (declined, cancelled, timeout, failed). Fires "RIDE".
local function finish(r, state, reason)
	if r ~= W.ride or ENDED[r.state] then return false end
	if r.baller and not r.paid then clearBaller(r) end
	weighRide(r, state, reason)
	W.Log("myride." .. state, r.unreached and "no-player-of-that-name" or reason or state == "cancelled" and "by-me" or "no-reason-given", r.driverKey, "was-" .. r.state)
	r.state, r.reason, r.changed = state, reason, now()
	r.endedInGroup = rideGroup(r) or nil
	r.summonUp, r.summonNoName = false, nil
	if r.paid then r.endedAt = clock() end -- (Net.Notes: when a paid ride failed, also after a /reload)
	if not booking.active then booking.movedOn = {} end
	fireRide(r)
	return true
end

-- Removed from the group (the game's own line) while the summon box is up: the ride is over, unpaid, and the
-- ended page says why (r.removed). Leaving by oneself says another line and changes nothing here.
W.On("CHAT_MSG_SYSTEM", function(text)
	text = W.Str(text) -- (a line the client keeps secret, as in every dungeon, says nothing: comparing it would be an error)
	local r = W.ride
	if not text or text ~= rawget(_G, "ERR_UNINVITE_YOU") then return end
	if not (W.RideActive() and r.state == "portal" and r.summonUp) then return end
	r.removed = true
	r.unpaid = not r.paid or nil
	if not r.paid then clearBaller(r) end
	r.endedBy = "removed"
	advance(r, "done")
end)

-- (3.0.0) How the player came out of the ride's group before the summon, by the game's own line. The driver only answers that the ride is
-- over ("busy"), so the page says this instead: heardDecline. In their group again it is forgotten: GROUP_ROSTER_UPDATE.
local OUT = { left = "ERR_LEFT_GROUP_YOU", removed = "ERR_UNINVITE_YOU", disbanded = "ERR_GROUP_DISBANDED" }
W.On("CHAT_MSG_SYSTEM", function(text)
	local r = W.ride
	text = W.Str(text)
	if not text or not W.RideActive() or not r.grouped or (RANK[r.state] or 0) >= RANK.arrived then return end
	for why, line in pairs(OUT) do
		if text == rawget(_G, line) then
			r.outOf = why
			if why == "left" and type(r.way) == "table" then r.way.own = true end -- (4.2.1: the player's own doing: the next wait begins anew)
			W.Log("myride.out-of-group", why, r.driverKey)
		end
	end
end)

-- A driver who logged off without saying so: the game answers our whisper with "No player
-- named ...". Drop the driver at once, and end a ride still waiting on them (no resend, no C).
W.On("CHAT_MSG_SYSTEM", function(text)
	local key = W.NotFoundKey(text)
	if not key then return end
	if W.RINGS_ON then W.Mod("Net.Rings").bounced(key, whisperedRecently(key)) end -- rings
	if whisperedRecently(key) then
		W.Log("msg.bounced", W.drivers[key] and "driver-on-the-list" or W.ride and W.ride.driverKey == key and "driver-of-my-ride" or "somebody-else", key)
		if not W.net.telling then W.NetCount("b") end
		-- our whisper fallback asked someone offline: not again for 5 min (rider), and no
		-- more of our changes to a rider who left (driver). A name that bounces again is left alone longer each time
		-- (row.till: NETK.OFFLINE_FOR, OFFLINE_FOUNDER, OFFLINE_AGAIN: 5 min, 30 min, an hour), until a sign that player is on again (Net.Base Mod.backOnline):
		-- the outbox and the rounds go by that (Net.Base Mod.away). fb.offlineUntil keeps its old length: it is also read as
		-- "her name bounced just now" by code that asks a name again on purpose to see whether it is real.
		local row = fb.bounced[key]
		if not row then
			row = { n = 0 }
			fb.bounced[key] = row
		end
		row.n, row.at = row.n + 1, now()
		local seed = W.IsSeed(key) and not W.IsFounder(key) -- (2.6.5: the founders' names are on the seed list but back off like anyone)
		local step = row.n + ((seed or BaseMod.longGone(key)) and 1 or 0) -- built-in names, drivers not heard for a day: often not on
		row.till = now() + (step <= 1 and NETK.OFFLINE_FOR or step == 2 and NETK.OFFLINE_FOUNDER or NETK.OFFLINE_AGAIN)
		fb.offlineUntil[key] = now() + (seed and NETK.OFFLINE_FOUNDER or NETK.OFFLINE_FOR)
		fb.riders[key] = nil
		if fb.direct then fb.direct[key] = nil end -- (her name is in no K of ours until she is heard herself)
		W.Mod("Net.Beacons").bounced(key, W.drivers[key] or W.hiddenDrivers[key], fb.unconfirmed[key] ~= nil)
		if fb.unconfirmed and fb.unconfirmed[key] then
			-- a name from gossip nobody plays: dropped, not taken again for 30 min
			fb.unconfirmed[key] = nil
			fb.rejected[key] = now()
		end
	end
	local removed = false
	if W.drivers[key] then
		W.drivers[key] = nil
		removed = true
	end
	if W.hiddenDrivers and W.hiddenDrivers[key] then
		W.hiddenDrivers[key] = nil
		removed = true
	end
	if removed then
		W.Log("driver.off", "game-says-no-player-of-that-name", key)
		if fb.rejected then fb.rejected[key] = now() end
		W.Fire("DRIVERS")
	end
	local r = W.ride
	if r and r.driverKey == key and (r.state == "requesting" or r.state == "accepted") then
		if r.state == "requesting" and r.askedOver then -- (3.0.0) they lost the connection too: waiting as before, until they are heard
			r.state, r.changed, r.loginAt, r.awayAt = "accepted", now(), now(), now()
			return fireRide(r)
		end
		r.unreached = true -- (2.9.14: the driver never got it and closed nothing; the screen says so)
		if booking.active and r.id == booking.rideId then
			bookingAdvanceOrEnd(r, "declined", "closed")
			return
		end
		finish(r, "declined", "closed")
	end
end)

-- A ride that ended only because its driver went quiet or offline (timeout, failed, "closed") comes back
-- when we are in that driver's group within 120 s; never a paid, cancelled, rider-ended,
-- already-grouped, or ended-in-group ride.
local function revive(r)
	if not r or not ENDED[r.state] or r.paid or r.endedBy or r.wasGrouped or r.endedInGroup or r.fareToCome then return false end
	if W.HiddenByMe(r.driverKey) then return false end -- (3.0.0: a driver the rider has blocked since brings nothing back)
	if not (r.state == "timeout" or r.state == "failed" or (r.state == "declined" and r.reason == "closed")) then return false end
	if now() - (r.changed or 0) > 120 or not rideGroup(r) then return false end
	r.state, r.reason, r.unreached, r.changed, r.heldAt = "ingroup", nil, nil, now(), nil
	r.acceptedAt, r.askedRow = r.acceptedAt or now(), nil
	reallyDid(r)
	return true
end

local function reviveRide(key, id, state)
	local r = W.ride
	if not r or not id or r.id ~= id or r.driverKey ~= key or booking.active or r.paid or r.endedBy or r.wasGrouped or r.endedInGroup then return nil end
	if W.HiddenByMe(key) then return nil end -- (as in revive)
	if not (r.state == "timeout" or r.state == "failed" or (r.state == "declined" and r.reason == "closed")) then return nil end
	local limit = r.state == "declined" and 120 or 600
	if r.changed and now() - r.changed > limit then return nil end
	r.state = r.acceptedAt and "accepted" or state or "requesting"
	if r.state == "accepted" then r.acceptedAt = r.acceptedAt or now() end
	r.reason, r.unreached, r.heldAt, r.changed, r.askedRow = nil, nil, nil, now(), nil
	lateAnswer(key)
	return r
end

-- The place's name when the rider already stands in dest (the same place by name, or the
-- city of dest on the rider's own map), else nil: no ride is booked there.
-- (3.0.0) d: the driver it is about (a row of W.drivers), or true for any open driver there. A driver out in a zone says only the zone,
-- and that is miles wide: a rider of the same zone who is far from that driver (W.FarFrom) is not there yet. Not known how far: as
-- before. Without d the name alone counts (what Wuber suggests by itself: nobody is offered the zone they stand in).
local function farDriver(d)
	return type(d) == "table" and W.FarFrom(d.mapID, d.x, d.y)
end
local function farOpen(dest)
	for _, d in pairs(W.drivers) do
		if d.state == "open" and not d.told and d.dest and d.key ~= myKey() and W.SamePlace(d.dest, dest) and not (W.IsHidden and W.IsHidden(d.key)) and farDriver(d) then return true end
	end
	return false
end
local function wholeZone(dest)
	local p = W.ExactPlace(dest)
	return not p or p.kind == "zone"
end
function W.AlreadyAt(dest, d)
	dest = str(dest)
	if not dest or dest == "" then return nil end
	local p = W.FindPlace and W.FindPlace(dest) or nil
	local name = (p and str(p.name)) or dest
	local here = W.DestHere()
	if here and W.HereIs(dest) then
		if d and wholeZone(dest) and (d == true and farOpen(dest) or d ~= true and farDriver(d)) then return nil end
		return name
	end
	if p and p.kind == "city" and W.MyPosition then
		local okp, mapID = pcall(W.MyPosition)
		if okp and num(mapID) and num(mapID) == p.mapID then return name end
	end
	return nil
end

-- Asks a driver for a ride: sets up W.ride (state "requesting") and sends R (with our
-- level and ride count). Works in combat and inside an instance (addon messages aren't
-- protected; the UI skips the chat whisper in combat): inside, r.waitingOut is true and the
-- R's fields: rideId, dest, price, tier, rides, (2.3.0) field 6 this client's version; 7 (up to 2.9 a raincheck's id) stays empty.
local function requestArgs(r)
	return r.id, r.destWire or r.dest, r.askedOver or r.price, r.tier or 0, r.rides, W.WireVersion()
end

-- accepted / invited timeouts wait until we are out (and out of combat). The flying time saved is worked out now, from where we stand:
-- r.saved (seconds or nil), r.savedHow (2.3.0: "own" | "shared" measured, else an estimate), r.fromZone. The chat whisper is the UI's secure
-- button (W.RequestWhisper). Returns the ride, or nil and why:
-- "gone" (no such driver), "self", "active" (another ride is under way), "paused",
-- "group" (we are in a group without that driver: "Leave your group first"),
-- "purse" (less gold than the fare that would be due: W.DriverList.Lacks).
-- Asking the same driver again while still requesting returns the same ride.
-- most (3.0.0): the most the rider has read, when that is less than this driver's usual fare (0: "On the house"). It is r.fareToCome until
-- the driver's yes at or under it, or their word that the ride is a gift. Nothing else takes such a ride: no step, no place in the queue, no group.
function W.RequestRide(driverKey, most)
	local d = W.drivers[driverKey] or W.drivers[W.Key(driverKey) or ""]
	if not d then W.Log("myride.not-asked", "driver-gone-from-the-list", driverKey) return nil, "gone" end
	if d.key == myKey() then return nil, "self" end
	if W.RideActive() then
		if W.ride.state == "requesting" and W.ride.driverKey == d.key then return W.ride end
		W.Log("myride.not-asked", "another-ride-is-under-way", d.key)
		return nil, "active"
	end
	if d.state == "paused" then W.Log("myride.not-asked", "driver-paused", d.key) return nil, "paused" end
	local here = W.AlreadyAt(d.dest, d)
	if here then W.Log("myride.not-asked", "i-am-there-already", d.key) return nil, "here", here end
	if W.InGroup() and not W.InGroupWith(d.key) then W.Log("myride.not-asked", "i-am-in-another-group", d.key) return nil, "group" end
	if W.DriverList and W.DriverList.Lacks(d) then W.Log("myride.not-asked", "not-enough-gold", d.key, d.price) return nil, "purse" end -- (3.0.0) nobody is asked for a ride that can't be paid
	local okT, saved, how, measured = pcall(W.TravelSaved, d.dest)
	if not okT then saved, how, measured = nil, nil, nil end
	-- (round 13, I14) by zeppelin or boat: Confirm compared against that (free), so the pay card does too
	local crossing = how == "by zeppelin" or how == "by boat"
	if measured then local okF, _, src = pcall(W.FlightTime, nil, d.dest) how = okF and src or how end -- (2.3.0: own | shared)
	-- what flying there would cost (SPEC5 flight costs): only what a flight master showed (exact 1)
	local fly = W.FlightInfo and W.FlightInfo(d.dest) or nil
	if crossing and type(fly) == "table" and fly.via ~= "boat" then fly = nil end
	local stats = W.Stats()
	local r = {
		id = W.NewRideId(), driver = d.name, addr = d.addr or d.name, driverKey = d.key,
		service = d.service, dest = d.dest, destWire = d.destWire or d.dest, destOk = d.destOk,
		price = d.price, state = "requesting", summoner = d.summoner,
		at = now(), changed = now(), from = (W.DestHere()), startedAt = clock(), heardCount = W.net.heard,
		saved = saved, savedHow = how, fromZone = W.ZoneHere(),
		flightCost = fly and fly.cost or nil, flightExact = fly and fly.exact or nil,
		tier = W.Tier(stats.rides), rides = clamp(stats.rides, 0, 9999),
		origGroup = W.GroupKeys(d.key), wasGrouped = W.InGroup() or nil, waitingOut = W.InInstance() or nil,
		-- this account can't send addon messages: the request goes only as the chat whisper
		noAddon = W.net.cantSend or W.ListenOnly() or nil,
		fareToCome = num(most) and (num(d.price) or 0) > most and most or nil,
		showPass = d.showPass == true or nil, -- round 9 (C10): the driver's passphrase flag, cached (Net.Beacons refreshes it)
		askedRow = not d.told and { realm = d.realm, ver = d.ver, service = d.service, rank = d.rank } or nil, -- (2.9.11 Mod.lookRow)
	}
	W.ride = r
	W.Log("myride.asked", d.told and "told-of-by-others" or "heard-myself", d.key, r.price)
	W.Log("myride.place", r.noAddon and "by-chat-only" or "by-wuber", d.key, W.LogPlace(d.dest))
	if Mod.noteOther then Mod.noteOther(r) end -- (somebody's group invite was open already)
	W.SendTo(r.addr, "R", requestArgs(r))
	fireRide(r)
	-- 2.3.0: booking any ride ends the rider's bounty
	local B = W.Bounty
	if type(B) == "table" and type(B.Mine) == "function" and B.Mine() then W.Safe("bounty", B.Cancel, "booked") end
	W.After(NETK.RESEND_AFTER, function() W.Safe("resend", W.CheckRide) end)
	W.After(NETK.RIDE_TIMEOUT, function() W.Safe("timeout", W.CheckRide) end)
	return r
end

-- Cancels the ride before arrival: whispers C to the driver; state "cancelled". The chat
-- line is an optional extra (W.CancelWhisper). Returns whether it cancelled.
function W.CancelRide()
	if booking.active then bookingStop("cancelled") end
	booking.movedOn = {}
	local r = W.ride
	if not W.RideActive() or (RANK[r.state] or 0) >= RANK.arrived then return false end
	if r.baller and not r.paid then clearBaller(r) end
	Mod.cancelled = { id = r.id, key = r.driverKey, addr = r.addr, at = now(), told = 1 }
	Mod.leaveCancelled(r, (RANK[r.state] or 0) >= RANK.summoning)
	W.SendTo(r.addr, "C", r.id)
	return finish(r, "cancelled")
end

-- (3.0.0) The driver goes on with a ride that was cancelled here (S or P for it): the C never reached them, so it is said again, a few
-- times at most. One who has it already drops a second one.
local OFF = { KEEP = 600, GAP = 5, TIMES = 4 }
local function goesOn(key, id, stage)
	local x, t = Mod.cancelled, now()
	if not x or x.id ~= id or x.key ~= key or t - x.at > OFF.KEEP then return end
	if x.leave then x.leave.begun = (stage == "summoning" or stage == "portal") and t or nil end
	if stage and stage ~= "invited" and stage ~= "summoning" and stage ~= "portal" then return end -- (failed; or they took it and landed)
	if x.told >= OFF.TIMES or t - (x.toldAt or x.at) < OFF.GAP then return end
	x.told, x.toldAt = x.told + 1, t
	W.Log("myride.cancelled", "said-again-the-driver-goes-on", key)
	W.SendTo(x.addr, "C", id)
end

-- Ends the rider's ride here after arriving (no trade came, the fare was paid another way
-- or waived): done, kept as a trip, marked unpaid if Wuber never saw the fare go, nothing
-- sent to the driver. reason: "rider" (the End ride button) or "auto" (W.CheckRide). Fires
-- "RIDE" as any finished ride. Returns whether it ended.
function W.EndRide(reason)
	local r = W.ride
	if not W.RideActive() or (RANK[r.state] or 0) < RANK.arrived then return false end
	r.endedBy = (reason == "auto") and "auto" or "rider"
	if not r.paid then
		r.unpaid = not r.guildRide or nil -- (2.8.2) a guild ride owed nothing: never unpaid
		if r.baller then clearBaller(r) end
	end
	return advance(r, "done")
end

-- 2.8.1 BALLER MODE: per-ride +5g flat tip toggle (off until pressed; undoable before trade).
function W.BallerOn(ride)
	local r = ride or W.ride
	if type(r) ~= "table" then return false end
	if type(r.raw) == "table" then r = r.raw end
	return r.baller == true
end

function W.SetBaller(on)
	local r = W.ride
	if not W.RideActive() or r.paid or r.unpaid then return false, false end
	if (num(r.price) or 0) <= 0 and not r.guildRide then return false, false end -- (2.8.2: a guild ride may still tip)
	local want = on and true or nil
	if (r.baller == true) == (want == true) then return true, want == true end
	r.baller = want
	if not want then
		undoBaller(r)
	else
		-- (2.8.2) "Show my BALLER shades" off: the driver still gets the +5g, with "0" seconds of shades (hidden: a 2.8.2
		-- driver neither draws nor keeps them); nothing goes to the channel
		local shadesOn = not (W.db and W.db.ballerShades == false)
		if shadesOn and type(W.BallerMark) == "function" then W.BallerMark(myKey(), "1") end
		if str(r.addr) and r.addr ~= "" and str(r.id) and r.id ~= "" then
			if r.wuberHour then
				if shadesOn then W.SendTo(r.addr, "U", r.id, "1", tostring(W.BALLER_HOUR_TIP or 25000))
				else W.SendTo(r.addr, "U", r.id, "1", "0", tostring(W.BALLER_HOUR_TIP or 25000)) end
			else
				if shadesOn then W.SendTo(r.addr, "U", r.id, "1") else W.SendTo(r.addr, "U", r.id, "1", "0") end
			end
		end
		if shadesOn and type(W.SendChannel) == "function" and str(r.id) and r.id ~= "" then
			if r.wuberHour then W.SendChannel("U", r.id, "1", tostring(W.BALLER_HOUR_TIP or 25000))
			else W.SendChannel("U", r.id, "1") end
		end
	end
	if not want and r.guildRide and landed(r) then guildWait(r) end -- (2.8.2) undone: the wait starts again
	fireRide(r)
	return true, want == true
end

function W.ToggleBaller()
	return W.SetBaller(not W.BallerOn())
end

-- (2.8.2) The shades I still wear are told to the channel a little after login (time to join it) and every
-- W.BALLER_SHADES_EVERY (Core.Base), so players who come by later, or /reload, see them too; my own mark is set at once (my own
-- shades over my head after a /reload). "Show my BALLER shades" off sends "3" once (theirs go at once); on again
-- sends them again.
local function ballerRiding()
	local r = W.ride
	return type(r) == "table" and r.baller and not r.paid and W.RideActive() and str(r.id) and r.id ~= "" and r or nil
end
W.OnLogin(function()
	local left = type(W.BallerShadesLeft) == "function" and W.BallerShadesLeft() or nil
	local t = type(W.WallNow) == "function" and W.WallNow() or nil
	if left and t and not (W.db and W.db.ballerShades == false) and type(W.BallerMark) == "function" then
		W.BallerMark(myKey(), "4", t + left)
	end
	W.After(30, function() W.Safe("baller shades", announceShades) end)
	W.Every(W.BALLER_SHADES_EVERY or 1200, function() W.Safe("baller shades", announceShades) end)
end)
W.Listen("SETTINGS", function(key)
	if key ~= "ballerShades" then return end
	local riding = ballerRiding()
	if W.db and W.db.ballerShades == false then
		local left = type(W.BallerShadesLeft) == "function" and W.BallerShadesLeft() or nil
		local id = (riding and riding.id) or ((left and true) and shadesRideId()) or nil
		if id and type(W.SendChannel) == "function" then W.SendChannel("U", id, "3") end
		if riding and str(riding.addr) and riding.addr ~= "" then W.SendTo(riding.addr, "U", riding.id, "3") end -- (the driver too)
	elseif riding then
		if type(W.BallerMark) == "function" then W.BallerMark(myKey(), "1") end
		if type(W.SendChannel) == "function" then
			if riding.wuberHour then W.SendChannel("U", riding.id, "1", tostring(W.BALLER_HOUR_TIP or 25000))
			else W.SendChannel("U", riding.id, "1") end
		end
		if str(riding.addr) and riding.addr ~= "" then
			if riding.wuberHour then W.SendTo(riding.addr, "U", riding.id, "1", tostring(W.BALLER_HOUR_TIP or 25000))
			else W.SendTo(riding.addr, "U", riding.id, "1") end
		end
	else
		announceShades()
	end
end)

-- Kind U (2.8.1 BALLER MODE): fields[1] = rideId, fields[2] = "1" (active), "0" (undone), "2" (paid: the shades;
-- 2.8.2: fields[3] = their seconds, none from a 2.8.1 copy = its 10 minutes). 2.8.2 adds, for the shades only (the
-- driver's row never reads them; a 2.8.1 copy drops an unknown flag): "4" (still wearing them, fields[3] = seconds
-- left: sent at login and every W.BALLER_SHADES_EVERY) and "3" (their owner turned "Show my BALLER shades" off).
-- 2.8.2 also reads fields[3] on "1" and "2" as the seconds of shades to show ("0": the owner hides them; the driver's
-- row still gets the +5g) and on "0" as the seconds left on the shades of an earlier paid ride (they stay).
-- Fields come off the wire as text. Trusts ONLY the event's sender key. Old drivers who do not know kind U drop it.
-- (2.8.2) a U with no well-formed ride id (six letters, W.NewRideId) is dropped: it marks nobody.
function Mod.heardBaller(addr, name, key, fields)
	key = W.Key(str(key))
	if not key or key == "" then return false end
	local id = type(fields) == "table" and rideId(fields[1]) or nil
	if not id then return false end
	local flag = type(fields) == "table" and str(fields[2]) or nil
	if flag ~= "0" and flag ~= "1" and flag ~= "2" and flag ~= "3" and flag ~= "4" then return false end
	local raw3 = type(fields) == "table" and str(fields[3]) or nil
	local raw4 = type(fields) == "table" and str(fields[4]) or nil
	local whTipStr = tostring(W.BALLER_HOUR_TIP or 25000)
	local tipArg = nil
	if flag == "1" and raw3 == whTipStr then
		tipArg = raw3
		raw3 = nil
	elseif (flag == "1" or flag == "2") and raw4 == whTipStr then
		tipArg = raw4
	end
	local secs = tonumber(raw3 or "")
	if secs and secs ~= secs then secs = nil end -- (not a number)
	if secs then secs = math.max(0, math.min(W.BALLER_SHADES_SECS or 259200, math.floor(secs))) end
	local mark, untilAt = flag, nil
	if flag == "2" or flag == "4" then
		if not secs and flag == "4" then return false end
		secs = secs or W.BALLER_OLD_SECS or 600
		if secs <= 0 then mark = "3" end
	elseif flag == "1" then
		if secs and secs <= 0 then mark, secs = "3", nil else secs = nil end
	elseif flag == "0" then
		if secs and secs > 0 then mark = "4" else secs = nil end
	else
		secs = nil
	end
	if secs then
		local t = type(W.WallNow) == "function" and W.WallNow() or nil
		untilAt = t and (t + secs) or nil
		if not untilAt and mark == "4" then mark = "0" end
	end
	if type(W.BallerMark) == "function" then W.BallerMark(key, mark, untilAt) end
	if flag == "3" or flag == "4" then return true end -- shades only: the driver's row is not touched
	local qMod = type(W.Mod) == "function" and W.Mod("Drive.Queue") or nil
	if type(qMod) == "table" and type(qMod.heardBaller) == "function" then
		qMod.heardBaller(addr, name, key, id, flag, tipArg)
	end
	return true
end

-- Rates the ride 1-5 stars (once, after arrival): whispers T and keeps the stars with the
-- saved trip. Returns whether it was sent.
function W.Rate(stars)
	local r = W.ride
	stars = localInt(stars)
	if not r or r.rated or not stars or r.unpaid or r.crewRide then return false end -- unpaid or crew: nothing to rate
	local rank = RANK[r.state]
	if not rank or rank < RANK.arrived then return false end
	-- a rating is for a ride that is paid (or over and not unpaid): not before paying
	if not r.paid and r.state ~= "done" then return false end
	stars = clamp(stars, 1, 5)
	r.rated, r.stars = true, stars
	local trip = r.trip
	if not trip and r.id then -- after a /reload the trip is only in the saved history: find it by id
		local list = W.db and W.db.rides
		for i = list and #list or 0, 1, -1 do
			if list[i].id == r.id then trip = list[i] break end
		end
	end
	if trip then trip.stars = stars end
	W.SendTo(r.addr, "T", r.id, stars)
	fireRide(r)
	return true
end

-- (2.8.2) A finished BALLER ride whose tip window is still open when the rider forgets it (Done, or another screen):
-- the +5g tip may still come in a second trade with the driver or the crew until the window ends (payRide below).
-- (3.0.0) So may the whole fare of a ride that ended unpaid (lateFare), also after a /reload.
local tipRide

-- Forgets the ride (after "Done" or "Try another driver"), cancelling it first if it is
-- still under way. Does not fire "RIDE".
function W.ClearRide()
	if W.RideActive() then W.CancelRide()
	elseif booking.active then bookingStop("cancelled") end
	booking.movedOn = {}
	local r = W.ride
	if type(r) == "table" and r.baller == true and not r.ballerPaid and r.ballerTipUntil or lateFare(r) then tipRide = r end
	W.ride = nil
	persist(nil)
end

-- The chat line the Request button whispers, and the name to whisper (with a hyphen):
-- "WTB summon to Ratchet for 50s", "Anita-Lift". The dest is the driver's beaconed text when
-- it passed the whitelist, else the name riders are shown. nil if the driver is unknown.
-- (3.0.0) A guild ride on the house: "for 0g". With a number, because every Wuber knows the line by it (DR.WuberLine).
function W.RequestWhisper(driverKey)
	local key = W.Key(driverKey)
	local d = W.drivers[driverKey] or (key and W.drivers[key])
	local r = W.ride
	if not d and r and key and r.driverKey == key then
		d = { name = r.driver, dest = r.dest, destWire = r.destWire, destOk = r.destOk, price = r.price }
	end
	if not d then return nil end
	local dest = (d.destOk and d.destWire) or d.dest
	return "WTB summon to " .. tostring(dest) .. " for " .. (W.GuildRideWith(d) and "0g" or W.Money(d.price)), W.MacroName(d.name)
end

-- The Request button's whole macro: "/w Anita-Lift WTB summon to Ratchet for 50s", or nil.
function W.RequestMacro(driverKey)
	local text, to = W.RequestWhisper(driverKey)
	if not (text and to) then return nil end
	return "/w " .. to .. " " .. text
end

-- The chat line the (optional) Cancel whisper sends and the name to whisper (with a
-- hyphen), for the current ride; nil without one.
function W.CancelWhisper()
	local r = W.ride
	if not r or not r.driver then return nil end
	return "Sorry, I have to cancel - thanks anyway", W.MacroName(r.driver)
end

-- The Cancel whisper's whole macro, or nil.
function W.CancelMacro()
	local text, to = W.CancelWhisper()
	if not (text and to) then return nil end
	return "/w " .. to .. " " .. text
end

local STAGE_ORDER = { invited = 1, summoning = 2, portal = 3, arrived = 4, paid = 5, done = 6 }
local STAGE_STATE = { invited = "invited", summoning = "summoning", portal = "portal", arrived = "arrived", paid = "done", done = "done" }

local function rideFrom(key, id)
	local r = W.ride
	if r and id and r.id == id and r.driverKey == key and not ENDED[r.state] then return r end
	return nil
end

-- Arrival: at the dest (and paid, or free) -> arrived / done.
-- (4.2.1) r.settled: the driver called the fare settled before the summon (a friend paid for both). It is kept until the player has landed, so nobody is
-- asked for it again.
local function arrive(r)
	local moved = advance(r, "arrived")
	if r.paid or r.settled or ((r.price or 0) <= 0 and not guildWait(r)) then moved = advance(r, "done") or moved end
	return moved
end

-- (3.0.0) The rider is where the ride goes, by the place's name (W.HereIs). Has the summon brought them there?
-- When the driver is out in a zone, or the ride began in that same zone (or in a dungeon of it), the name says little: a zone is miles
-- wide, and coming out of Dire Maul one is soon near enough to Camp Mojache for its name. There the yards to the driver count: who is
-- far from the driver and has taken no summon has not landed. One taken in that zone gets a few seconds for the landing: another
-- of the crew may have cast it, further off. The driver's own word (S "arrived") still counts at once. Any other ride, a city, and a
-- driver whose spot is not known: as before.
local LAND_WAIT = 10
local function zoneOf(name)
	local p = W.ExactPlace(name or "")
	return W.NormPlace(p and p.kind ~= "zone" and p.zone or p and p.name or name)
end
local function landedThere(r)
	local took, whole, zone = r.summonAccepted or r.tookBox, wholeZone(r.dest), zoneOf(r.dest)
	local p = W.ExactPlace(r.dest)
	local began = zoneOf(r.from) == zone or zoneOf(r.fromZone) == zone
	if (whole or began) and not (p and p.kind == "city") then
		local d = W.drivers[r.driverKey] or W.hiddenDrivers and W.hiddenDrivers[r.driverKey]
		if d and d.mapID and d.x and d.y then r.driverMap, r.driverX, r.driverY = d.mapID, d.x, d.y end -- (kept for a /reload)
		local yards = W.YardsTo(r.driverMap, r.driverX, r.driverY)
		if yards and yards > W.TOWN_YARDS then
			r.wasFar = true
			if not began then return took end
			if not (r.tookBox or r.summonAccepted and r.state == "portal") then return false end -- (a yes to an earlier summon that came to nothing is none)
			r.tookSeen = r.tookSeen or now()
			return now() - r.tookSeen >= LAND_WAIT
		end
		if yards and r.wasFar and whole then return true end
	end
	-- standing there all along is not arriving: only after accepting a summon, or if we came from elsewhere
	return took or not W.SamePlace(r.from, r.dest)
end
-- The player said yes to a summon box, Wuber's button or the game's own (Net.Heard's hook on ConfirmSummon).
function Mod.tookBox()
	W.Mod("Net.Beacons").newTurns() -- (4.2.1: a new order for the next ride)
	local r = W.ride
	-- (after a /reload the game shows the same box again without an event, so nothing says that it is up but the ride itself)
	if W.RideActive() and (r.summonUp or r.restored and r.state == "portal") then r.tookBox = true end
	-- (3.0.0) cancelled, and taken all the same: they stay, to pay. The driver hears of the yes once the game takes the click
	local x = Mod.leaving
	if x and x.cancelled and (not x.stop or x.noYes) then
		x.stop, x.noYes = true, not TransportMod.canTake() or nil
		if not x.noYes then W.SendTo(x.r.addr, "Y", x.r.id) end
	end
end

-- Checks whether the rider stands at the ride's destination now.
function W.CheckArrival()
	Mod.closeTaken()
	local r = W.ride
	if not W.RideActive() then return end
	local rank = RANK[r.state] or 0
	if rank < RANK.ingroup or rank >= RANK.arrived then return end
	if not W.HereIs(r.dest) then return end
	-- (4.2.1) A landing only after a summon that was seen or taken, or for somebody who was in the driver's group: who gets there by themselves owes nothing.
	if (r.sawBox or r.summonAccepted or r.tookBox or Mod.wasTogether(r)) and landedThere(r) then arrive(r) end
end

-- (review 2.2 #14) Booked: the other drivers we whispered a Q in the last 5.5 min used to hear B, so they stopped pushing
-- us their D. 2.6.5: no B any more. A 2.6.5 driver pushes nothing, and a released driver (2.6.4 and older) that hears B
-- answers none of our questions for 10 minutes, also after this ride ends or is cancelled (the pre-mortem's booked
-- silence). The addresses are still dropped, as before.
local function tellBooked()
	for k in pairs(fb.qAddr) do fb.qAddr[k] = nil end
end

-- When the ride's driver was last heard: a ride message (A, S, P: r.heardAt), the driver's
-- beacon (also a private one), or the ride's last change, whichever is latest.
function CX.driverHeard(r)
	local at = math.max(r.heardAt or 0, r.changed or r.at or 0)
	local d = r.driverKey and ((W.drivers and W.drivers[r.driverKey]) or (W.hiddenDrivers and W.hiddenDrivers[r.driverKey]))
	local heard = type(d) == "table" and tonumber(d.heard)
	if heard and heard > at then at = heard end
	return at
end

-- A: rideId, price, eta. GIFT_WAIT: s in which the word that it is a guild ride may still follow a yes at a fare (their game gets the
-- guild list only as it is asked for), before the next driver is asked
local GIFT_WAIT = 2
local function heardAccept(addr, key, f)
	local id = rideId(f[1])
	if not id then return end
	local w = W.ride
	-- (3.0.0) a ride that is over comes back only with a yes that can be taken
	local dear = w and w.fareToCome and (W.Int(f[2]) or localInt(w.price) or 0) > w.fareToCome
	local r = rideFrom(key, id) or not dear and reviveRide(key, id) or nil
	if not r and w and w.noAddon and w.state == "requesting" and w.driverKey == key then
		-- our request went by chat only: the driver's ride id is the one to use
		w.id = id
		r = w
	end
	if not r then
		lateAnswer(key)
		W.Log("myride.late", "yes-for-a-ride-i-do-not-wait-for", key)
		if junkReply(key) then W.SendTo(addr, "C", id) end -- not a ride we are waiting for: let the driver drop it
		return
	end
	local price = W.Int(f[2])
	local most = not (r.gifted or r.crewRide) and (r.fareToCome or booking.active and r.id == booking.rideId and booking.maxCopper) or nil
	if most and (price or localInt(r.price) or 0) > most then
		if W.GuildRideWith(W.drivers[key]) then
			if most == 0 then return end -- (their game may still get the guild list: asked again after 8 s, over after 20)
			if r.fareToCome and not r.giftWait then
				r.giftWait = true
				W.After(GIFT_WAIT, function()
					if W.ride == r and r.state == "requesting" and r.fareToCome then heardAccept(addr, key, f) end
				end)
				return
			end
		end
		W.Log("myride.no", most == 0 and "yes-but-not-on-the-house-any-more" or "yes-but-dearer-than-i-asked-for", key, price)
		W.SendTo(addr, "C", id)
		if booking.active and r.id == booking.rideId and not rideGroup(r) then
			bookingAdvanceOrEnd(r, "declined", "price")
		else -- (in their group already, by the player's own click: nobody else can invite now, so the page says why and offers to leave)
			if booking.active and r.id == booking.rideId then bookingStop("cancelled") end
			Mod.turnDown(key)
			finish(r, "declined", "price")
		end
		return
	end
	r.fareToCome = nil
	-- the fare may come down (the driver cut the price), never up past what the rider asked
	-- at. Less than the lowest fare is what is left of one paid in part before. After the first A a later one (an answer to a request sent again, or
	-- the driver's own) may only lower what is due: a ride without a fare and the WUBER HOUR lock stay
	local again = r.acceptedAt ~= nil
	local due, hour = localInt(r.price), again and r.wuberHour == true
	local gave = again and localInt(r.paidSoFar) or 0
	if r.gifted or r.crewRide then r.price = 0 -- (2.7.0) a gifted or crew ride stays without a fare
	elseif price and due and gave > 0 and price <= due - gave and (price > 0 or r.paid) then
		-- (3.0.0) asked again after a lost connection: their yes names the rest, less the gold this ride has had. r.paidSoFar counts that gold
		-- here, so the fare stays whole (a row they still had names the whole fare)
		r.price = price + gave
	elseif price == 0 then r.price = 0 -- a ride the driver covers: nothing to pay
	elseif price then r.price = clamp(price, 1, math.max(W.MIN_PRICE_HEARD, localInt(r.price) or W.MIN_PRICE_HEARD)) end
	if again and due and (localInt(r.price) or 0) > due then r.price = due end
	-- 2.9.1: A field 5 "1" = locked to WUBER HOUR at accept time (never read live clock or W.drivers during trade/pay)
	r.wuberHour = (not r.crewRide and (f[5] == "1" or hour)) or nil
	r.eta = netInt(f[3], 0, 3600, 0)
	r.etaAt = now() + r.eta
	r.heardAt = now()
	r.tookAt, r.askedOver = now(), nil
	if again then r.saidLess, r.saidNone = nil, nil end -- (they took it anew: what their row said before may have been right)
	Mod.tookIt(r)
end

-- The driver has taken the ride: their yes, or their word that it is a gift.
function Mod.tookIt(r)
	if not r.acceptedAt then tellBooked() end
	r.acceptedAt = r.acceptedAt or now()
	if booking.active and r.id == booking.rideId then bookingAccept() end
	if not advance(r, "accepted") then fireRide(r) end
	if rideGroup(r) then advance(r, "ingroup") end
	Mod.takeBox(r)
end

-- N: rideId, reason, (3.0.3) "closed" when the driver pressed Stop after inviting this rider (reason is "busy" then, for older versions)
-- (rideFrom: only this ride's driver; in the group still counts, as the driver's rideGone
-- sends N up to the summon; once it is cast a late N is not believed)
local function heardDecline(key, f)
	local r = rideFrom(key, rideId(f[1]))
	if not r then lateAnswer(key) end
	if not r or (RANK[r.state] or 0) >= RANK.summoning then return end
	-- (3.0.3) the driver pressed Stop with their invite at mine: the ride is over, but never one that is paid. Their box would keep the next
	-- driver's invite away, so it goes; taken already, the ride comes back with their group (revive)
	local stop = f[3] == "closed"
	if stop and (r.paid or (num(r.paidSoFar) or 0) > 0) then return end
	local reason = stop and "closed" or f[2]
	W.Log("myride.no", REASONS[reason] and reason or "other", key)
	-- a driver who closes or pauses keeps the riders it has already invited or has in its group (closing tells only the
	-- queue): "closed" or "paused" for a ride that far on is a late answer to a request, never the ride's end
	if stop and rideGroup(r) then return end
	if not stop and (reason == "closed" or reason == "paused") and ((RANK[r.state] or 0) >= RANK.invited or rideGroup(r)) then return end
	-- (3.0.3) their own word: not offered or asked again until something newer is heard of them
	if reason == "closed" then W.Mod("Net.Beacons").answeredClosed(key, r.addr or r.driver, r.changed or r.at) end
	-- one this version does not know: the plain words, never another reason's
	-- (3.0.0) nor "their price has just changed" to a ride asked again: its own fare was an old one, a rest, or none
	if not (reason and REASONS[reason]) or reason == "price" and r.askedOver then reason = "other" end
	-- (2.7.0) a driver before 2.7.0 answers "blocked" to a helper in their group too
	if reason == "blocked" and W.InGroupWith(r.driverKey) then
		local d = W.drivers[r.driverKey]
		if not (d and d.ver and W.VerAtLeast(d.ver, "2.7.0")) then reason = "helper" end
	end
	-- told busy (or words we don't know) while we are in a group without the driver: no invite can reach us, so that is
	-- what the rider reads (an older driver says busy when the game told it we are in a group)
	if (reason == "busy" or reason == "other") and r.outOf and not rideGroup(r) then reason = r.outOf
	elseif (reason == "busy" or reason == "other") and W.InGroup() and not rideGroup(r) then reason = "group" end
	if stop then Mod.turnDownRide(r) end
	if booking.active and r.id == booking.rideId then
		bookingAdvanceOrEnd(r, "declined", reason)
		return
	end
	finish(r, "declined", reason)
end

-- Whether a trade window is open.
local function tradeShown()
	if W.tradeOpen then return true end
	local f = TradeFrame
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
	local ok, shown = pcall(f.IsShown, f)
	return ok and W.Plain(shown) == true
end

-- (2.7.0) S with the stage "gift": the driver gives us this ride. No fare from now on: a trade open for it is
-- closed (else, say there is nothing to pay), a landed ride is done, and the screen says who gave it.
-- (2.8.2) note "g" (S's third field): a guild ride on the house (the driver's "Guild rides on the house").
local function heardGift(key, id, note)
	local r = W.ride
	if not (r and id and r.id == id and r.driverKey == key) or r.crewRide then return end
	if r.gifted and note == "g" and not r.guildRide and not r.paid and not ENDED[r.state] then
		r.guildRide = true
		return fireRide(r)
	end
	if r.gifted or r.paid or r.removed or r.state == "cancelled" or r.state == "declined" or r.state == "failed" then return end
	r.heardAt = now()
	local waited = r.fareToCome and r.state == "requesting"
	r.gifted, r.price, r.unpaid, r.moneyBefore, r.fareToCome = true, 0, nil, nil, nil
	r.guildRide = note == "g" or nil
	if not r.guildRide then clearBaller(r) end -- (3.0.0: no trade is to come, as W.SetBaller has it)
	local trip = r.trip
	for i = not trip and W.db and W.db.rides and #W.db.rides or 0, 1, -1 do -- after a /reload: find it by id
		if W.db.rides[i].id == r.id then trip = W.db.rides[i] break end
	end
	if trip then
		trip.price, trip.gift, trip.guild = 0, true, r.guildRide
		if W.CountLateTrip(trip) then W.Safe("milestones", W.CheckMilestones) end -- (3.0.0: it was kept as unpaid)
	end
	if tradeShown() then
		local partner = W.Key(W.UnitName("npc"))
		if (partner and W.RideTrader(r, partner)) or (not partner and rideGroup(r)) then
			if W.InCombat() or not W.Try("trade-close", CloseTrade) then W.Fire("GIFT_NOPAY", r) end
		end
	end
	if (RANK[r.state] or 0) >= RANK.arrived and not (landed(r) and guildWait(r)) then advance(r, "done") end
	W.Fire("GIFTED", r)
	fireRide(r)
	if waited then Mod.tookIt(r) end -- (3.0.0: their yes named a fare, as their game had no guild list yet, or was lost: this is it)
end

-- (2.7.0) A summon note with no summon box: after NETK.OFFER_WAIT the driver is told once per note that nothing
-- came. A later note starts the wait afresh.
local function watchOffer(r, stage)
	if r.summonUp or r.toldNoSummon == stage then return end
	r.offerWatch = (r.offerWatch or 0) + 1
	local watch = r.offerWatch
	W.After(NETK.OFFER_WAIT, function()
		if W.ride ~= r or r.offerWatch ~= watch or r.summonUp or r.summonAccepted or r.stage ~= stage or r.state ~= "summoning" then return end
		r.toldNoSummon = stage
		W.Log("myride.summon", "said-to-come-but-no-box", r.driverKey, stage)
		W.SendTo(r.addr, "V", "nosummon", r.id) -- (a V word, not a new kind: an older Wuber drops it)
		fireRide(r)
	end)
end

-- S: rideId, stage
-- (2.7.0) S with the stage "crew": we are the driver's crew, so this ride has no fare, no rating and no history.
local function heardCrew(key, id)
	local r = W.ride
	if not (r and id and r.id == id and r.driverKey == key) or r.crewRide then return end
	if r.paid or r.state == "cancelled" or r.state == "declined" or r.state == "failed" then return end
	r.heardAt = now()
	local waited = r.fareToCome and r.state == "requesting"
	r.crewRide, r.price, r.unpaid, r.moneyBefore, r.fareToCome = true, 0, nil, nil, nil
	clearBaller(r)
	if (RANK[r.state] or 0) >= RANK.arrived then advance(r, "done") end
	fireRide(r)
	if waited then Mod.tookIt(r) end -- (3.0.0: as in heardGift)
end

local function heardStage(key, f)
	if f[2] == "gift" then return heardGift(key, rideId(f[1]), f[3]) end
	if f[2] == "crew" then return heardCrew(key, rideId(f[1])) end
	local id = rideId(f[1])
	local stage = f[2] and (STAGE_ALIAS[f[2]] or f[2])
	if not (id and stage and STAGES[stage]) then return end
	local r = rideFrom(key, id)
	-- (4.2.1) "Landed", "paid" and "done" count once this player has landed (Mod.mayHaveLanded). A fare that the driver settles before the summon stays settled
	-- (arrive), and the wait goes on: a friend may have paid for this rider, whose own summon comes in its turn.
	local mine = r or W.ride and W.ride.id == id and W.ride.driverKey == key and W.ride or nil
	if mine and (stage == "arrived" or stage == "done" or stage == "paid" and not mine.paid) and mine.state ~= "requesting" and not Mod.mayHaveLanded(mine) then
		W.Log("myride.no-landing", "said-but-no-summon-seen", key, stage)
		if r then
			r.heardAt = now()
			if stage ~= "arrived" then r.settled = true end
			local group = rideGroup(r) or r.state == "ingroup"
			if (stage == "arrived" or not group) and type(r.way) == "table" then r.way.said = r.way.said or clock() end
		end
		return
	end
	if not r and stage ~= "done" and stage ~= "paid" and not (W.ride and (W.ride.fareToCome or stage == "invited" and W.ride.state == "declined")) then
		r = reviveRide(key, id)
		if r then r.acceptedAt = r.acceptedAt or now() end
	end
	if not r then goesOn(key, id, stage) end
	if not r or r.fareToCome then return end
	r.heardAt = now()
	if stage == "failed" then
		-- the summon did not go through: back to waiting in the group. A summon box the game has put up stands.
		if r.summonUp or (RANK[r.state] or 0) >= RANK.arrived then return end
		r.stage, r.stageSeen = "invited", STAGE_ORDER.invited
		r.finishing, r.toldNoSummon, r.offerWatch = nil, nil, (r.offerWatch or 0) + 1
		r.summonFailed = true
		W.Log("myride.summon", "driver-says-it-failed", key)
		if r.ritual and r.ritual.phase == "s" then r.ritual = nil end -- (no "summon sent" card for it any more)
		if r.state == "summoning" or r.state == "portal" then
			r.state, r.changed = (W.InGroup() and "ingroup" or "accepted"), now()
		end
		return fireRide(r)
	end
	-- a step that arrives after a later one (whispers can cross): it does not move the label, the payee or the crew back
	local order = STAGE_ORDER[stage]
	if r.stageSeen and order < r.stageSeen then return end
	r.stageSeen = order
	r.stage = stage
	-- 2.1: whom to pay (the summoner who casts), shown as "Pay Bea"
	local payee = f[3] and W.SaidName(f[3])
	-- (3.0.0) a step that names nobody means the driver: another Warlock named before broke their cast off
	if payee and payee ~= "" and W.Key(payee) then r.payee, r.payto = payee, W.Short(payee) else r.payee, r.payto = nil, nil end
	-- 2.2: the rest of the driver's crew (fields 4 on), the only others a fare may go to
	if f[4] then
		local crew = {}
		for i = 4, math.min(#f, 9) do
			local k = W.Key(W.CleanName(f[i] or ""))
			if k then crew[#crew + 1] = k end
		end
		r.crew = crew
	end
	if stage == "arrived" then
		if not arrive(r) then fireRide(r) end
		return
	end
	-- 2.3.0: paid by trade before the summon: the driver's "paid" isn't arriving
	if stage == "paid" and r.paid and (RANK[r.state] or 0) < RANK.arrived then return fireRide(r) end
	local state = STAGE_STATE[stage]
	if stage == "summoning" or stage == "portal" then
		r.summonFailed = nil
		-- the driver's ritual is over, but only the game's own box says the summon is here
		r.finishing = stage == "portal" and not r.summonUp or nil
		if r.finishing then state = "summoning" end
	end
	if not advance(r, state) then fireRide(r) end
	if stage == "summoning" or stage == "portal" then watchOffer(r, stage) end
	Mod.takeBox(r) -- (the crew it names may have invited us a moment ago)
end

-- (3.0.0) The rider's place in the whole line (1 = next), or nil: nothing to say. r.position is the place among those who wait outside
-- the group, r.line the one with the riders inside it too, who are summoned first. Once this rider is invited as well, a line that was told
-- outside is old: the driver tells the place among those inside when it is a lower one, and until then none is shown.
function W.RidePlace(r)
	if type(r) ~= "table" then return nil end
	local place, line = num(r.position), num(r.line)
	if not place or not line or line <= place then return place end
	if (RANK[r.state] or 0) >= RANK.invited or r.stage == "invited" or W.InGroupWith(r.driverKey) then return nil end
	return line
end

-- P: rideId, position, eta (only from our ride's driver). Sets r.position (1 = next), r.line, r.heardAt,
-- r.eta and r.etaAt (GetTime() when the eta runs out: the UI counts down). The driver sends the same place again
-- every 60 s as a keep-alive: a repeat of the place the ride already has leaves a running countdown alone
-- (r.heardAt still renews). Fires "RIDE".
local function heardQueue(key, f)
	local id = rideId(f[1])
	local position = W.Int(f[2])
	if not id or not position or position < 1 then return end
	local r = rideFrom(key, id) or not (W.ride and W.ride.fareToCome) and reviveRide(key, id, "accepted")
	if not r then return goesOn(key, id) end
	local place = clamp(position, 1, 40)
	local eta = netInt(f[3], 0, 3600, 0)
	local line = math.max(place, math.min(40, math.floor(eta / 60) + 1)) -- (a minute for each summon before mine)
	local same = r.position == place and (r.line or place) == line and r.etaAt
	if r.position and r.position ~= place then -- (2.9.11: another place, so what a row said beside the old one is no word on this one)
		r.saidLess = nil
		if place > r.position then r.tookAt = now() end -- (their next row may still be the one from before)
	end
	r.position, r.line = place, line
	rideWent(r, nil, place)
	if place == 1 then r.nextAt = r.nextAt or now() end
	Mod.wayPlace(r, place, line) -- (4.2.1: is it a step forward?)
	if not same then
		r.eta = eta
		r.etaAt = now() + r.eta
	end
	r.heardAt = now()
	Mod.wayLook(r) -- (4.2.1: a step forward takes the offer of another driver away at once)
	fireRide(r)
end

-- An arrived (or paying) ride ends by itself (W.EndRide "auto") when the rider has been out
-- of the driver's group for 60 s, has left the destination's zone, or 10 min after arriving
-- (time(), so a /reload doesn't restart it). Returns whether it ended.
function CX.autoEnd(r, t)
	if W.InCombat() then return false end -- a fight at the portal is not leaving
	if rideGroup(r) then
		r.groupGoneAt = nil
		if r.state == "paying" then r.paySeenInGroup = true end
	else
		r.groupGoneAt = r.groupGoneAt or t
	end
	local arrivedAt = num(r.arrivedAt)
	if arrivedAt and clock() - arrivedAt >= 600 then return W.EndRide("auto") end
	-- a rider at the pay step whom the driver took out of the group (marked paid by hand, trade cancelled) isn't
	-- going to trade: that ends in 5 s, not 60 (run 1 item 7)
	-- (only a rider seen in the group at the pay step: one who was never grouped keeps the 60 s)
	local goneLimit = (r.state == "paying" and r.paySeenInGroup) and 5 or 60
	if r.groupGoneAt and t - r.groupGoneAt >= goneLimit then return W.EndRide("auto") end
	-- the zone we stood in at the destination; leaving it (a hearthstone, a flight) ends the ride
	local zone = W.ZoneHere()
	if W.HereIs(r.dest) then
		r.arrivedZone = zone
	elseif r.arrivedZone and zone and zone ~= r.arrivedZone and not W.InInstance() then
		return W.EndRide("auto")
	end
	return false
end

-- The ride's clock: resends R once, times out a state that has lasted too long, and notices
-- the group and arrival. Run every second (and by timers).
function W.CheckRide()
	local r = W.ride
	if not W.RideActive() then return end
	if not r.mates or r.mateGap == "open" then Mod.noteGroup() end
	local t = now()
	-- (3.0.0) also behind an invite that was quicker than the answer: the request may be lost and the driver know them by their whisper only
	local unheard = r.state == "requesting"
		or (r.state == "invited" or r.state == "ingroup") and not (r.heardAt or r.noAddon or r.summonAccepted)
	if unheard and not r.resent and t - (r.at or t) >= NETK.RESEND_AFTER then
		r.resent = true
		W.Log("myride.asked", "no-answer-yet-once-more", r.driverKey)
		W.SendTo(r.addr, "R", requestArgs(r))
	end
	-- in combat or in an instance the accepted / invited clocks stand still
	local inside = W.InInstance()
	if (r.waitingOut == true) ~= inside then
		r.waitingOut = inside or nil
		fireRide(r)
	end
	local held = (r.state == "accepted" or r.state == "invited") and (inside or W.InCombat())
	if held then
		if not r.heldAt then W.Log("myride.clock", inside and "stands-still-in-an-instance" or "stands-still-in-a-fight", r.driverKey) end
		r.heldAt = r.heldAt or t
	elseif r.heldAt then
		r.changed = (r.changed or t) + (t - r.heldAt)
		r.heldFor = (r.heldFor or 0) + (t - r.heldAt)
		r.heldAt = nil
	end
	if (r.state == "arrived" or r.state == "paying") and CX.autoEnd(r, t) then return end
	local limit = STATE_LIMIT[r.state]
	if r.noAddon and r.state == "requesting" then limit = { 120, "timeout" } end -- a chat request waits longer
	-- in line (a place was heard): the rider waits while the driver keeps him, and gives up only
	-- when nothing was heard from that driver for NETK.QUEUE_SILENCE
	local since = r.changed or r.at or t
	if r.state == "accepted" and r.position then limit, since = { NETK.QUEUE_SILENCE, "failed" }, CX.driverHeard(r) end
	-- (3.0.0) in the group: a clicker who is late is no driver who has gone. It counts from when the driver was last heard, or last seen
	-- online in the group (one who has closed sends no row)
	if r.state == "ingroup" then
		if W.InGroupWith(r.driverKey) and Mod.driverOnline(r) then r.withAt = t end
		since = math.max(CX.driverHeard(r), r.withAt or 0)
	end
	if limit and not held and t - since >= limit[1] - 0.01 then
		if limit[2] == "done" then
			r.doneByTimeout = true
			if not r.paid then -- as W.EndRide: no paid trip, no milestone, no rating
				r.unpaid = not (r.guildRide or r.gifted or r.crewRide) or nil -- (3.0.0: a ride without a fare owed nothing)
				clearBaller(r)
			end
			advance(r, "done")
		else
			W.SendTo(r.addr, "C", r.id, "t") -- the driver's card goes too ("t", 2.9.31: out of time, nobody called it off; older ones read the id alone)
			finish(r, limit[2])
		end
		return
	end
	if (RANK[r.state] or 0) >= RANK.accepted and (RANK[r.state] or 0) < RANK.ingroup and rideGroup(r) then
		advance(r, "ingroup")
	elseif r.state == "requesting" and r.restored and (r.noAddon or not r.fareToCome) and not r.wasGrouped and rideGroup(r) then
		advance(r, "ingroup")
	end
	Mod.watchGroup(r, t)
	if r.state == "portal" then Mod.noteBox(r, true) end -- (a box from before a /reload)
	Mod.backAgain(r, t)
	W.CheckArrival()
	W.Safe("row", Mod.lookRow, r, t)
	if W.RideActive() and W.ride == r then W.Safe("way", Mod.wayLook, r) end -- (4.2.1)
end

-- Accepts the invite that is up for the rider, the way a click on the game's
-- box would: AcceptGroup through W.Try("accept"), then the box is marked accepted and hidden
-- (now, and again as it may open after this). If the game refuses it, that is remembered for
-- this build and the UI's "Accept invite" button is used instead, without a message.
-- Returns whether it accepted.
local function acceptInvite(r)
	if W.IsBlocked("accept") or W.InGroup() then
		W.Log("group.not-accepted", W.InGroup() and "i-am-in-a-group" or "switched-off-after-a-refusal", r.driverKey)
		return false
	end
	if not W.Try("accept", AcceptGroup) then return false end
	W.Log("group.accepted", "by-itself", r.driverKey)
	r.autoAccepted = true
	hideInvitePopup()
	-- (2.6.5 review item 11) the late hides are for this invite's box only: a newer invite's box is left alone
	local seq = inviteSeq
	W.After(0.2, function() if inviteSeq == seq then hideInvitePopup() end end)
	W.After(1, function() if inviteSeq == seq then hideInvitePopup() end end)
	return true
end

-- The booked driver's invite (W.db.autoAccept, "Auto-accept my driver's invite").
local function autoAcceptInvite(r)
	if not (W.db and W.db.autoAccept) then
		W.Log("group.not-accepted", "accepting-by-itself-is-off", r.driverKey)
		return false
	end
	return acceptInvite(r)
end

-- The same for an invite that belongs to no ride (Net.Heard, behind its own setting acceptSeller): the same refusals, never while
-- in a group. W.db.autoAccept is the booked driver's alone and is not asked. Returns whether it accepted.
function Mod.acceptInvite() return acceptInvite({}) end

-- Invited: any invite while we wait for one (a teammate of the driver may send it). Only
-- the driver's own invite is accepted for us automatically (a stranger could time an invite
-- to the same moment); a teammate's leaves the "Accept invite" button to the rider.
-- (2.9.6) It is the ride's only from the driver or from somebody the driver named (rideTeam). Any other invite is the
-- rider's own business: it moves nothing, Wuber's button never answers it, and Wuber never declines it by itself (but for the
-- Mage of the rider's own food order, whose Wuber invites by itself: below). But the game
-- turns the driver's invite away while another one is open, so the rider is told whose it is, and once it is gone the driver
-- hears the request again (a 2.9.6 driver then invites again at once).
local BOX = { KEPT = 120, OLD = 60, NAMED = 3, NO = 2, AGAIN = 4, TIMES = 8 }
local box -- the game's invite box: { key, name, at, taken, old }
-- (3.0.0) old: the driver's invite was open when the player typed /reload. The game opens its box on PARTY_INVITE_REQUEST only and asks for no
-- waiting invite after a /reload, as it does for a summon (71037: Blizzard_Game/Classic/EventRouting.lua:19, Vanilla/EventImplementation.lua:123),
-- and nothing says whether one waits. A player has one invite open at a time, and a new one or one taken back has its event: so it is
-- still the driver's, for as long as the game's box would stand (StaticPopupTimeoutSec, 60 s), for this ride alone and for one click.

Mod.rideTeam = rideTeam
local function ofRide(r, key) return key ~= nil and (key == r.driverKey or rideTeam(r, key)) end

-- Turns the open invite down: the one place where Wuber does. Returns whether the game took it.
local noByWuber = false
local function decline()
	local fn = rawget(_G, "DeclineGroup")
	if W.IsBlocked("decline") or type(fn) ~= "function" then return false end
	noByWuber = true
	local took = W.Try("decline", fn)
	noByWuber = false
	return took == true
end

-- (3.0.0) An invite for the ride turned down in the very moment it came, and not by Wuber: no player is that quick, so another addon (or the
-- game) did it, and it will do so again. r.otherDeclined says so, for the page that tells why the ride ended. Their part may run before
-- ours or after it, so the two moments are compared (GetTime stands still within a frame).
local quick = {} -- { ride, at: the last invite for it, no: the last no that was not Wuber's }
local function sameMoment()
	local r = quick.ride
	if r and r == W.ride and quick.at == quick.no and not r.otherDeclined then r.otherDeclined = true fireRide(r) end
end

local function openBox()
	if not box then return nil end
	local age = now() - box.at
	if age > (box.old and BOX.OLD or BOX.KEPT) or W.InGroup() or box.old and box.taken ~= W.ride then
		box = nil
	elseif age > 1 and not box.old and type(StaticPopup_FindVisible) == "function" then
		local okF, shown = pcall(StaticPopup_FindVisible, "PARTY_INVITE")
		if okF and not shown then box = nil end
	end
	return box
end

-- Whose invite box is open: "ride" (the driver's or a named teammate's) or "other", and the name; nil when none is open or
-- the game did not say whose it is. Third: true for the driver's invite from before a /reload, which has no box on the screen.
function W.InviteBox(r)
	local b = openBox()
	r = r or W.ride
	if not (b and b.key and type(r) == "table") then return nil end
	return ofRide(r, b.key) and "ride" or "other", b.name, b.old
end

-- The driver's invite that was open before the /reload (restoreRide).
function Mod.oldInvite(r)
	if r.state ~= "invited" or r.inviter ~= r.driverKey or r.autoAccepted or r.inviteOver then return end
	box = { key = r.driverKey, name = r.driver, at = now(), taken = r, old = true }
end

local function waits(r) return r ~= nil and r == W.ride and W.RideActive() and (RANK[r.state] or 0) < RANK.ingroup and not W.InGroup() end

-- The open box is the ride's: the ride is "invited". Returns whether it is.
function Mod.takeBox(r)
	local b = openBox()
	if not (b and waits(r) and ofRide(r, b.key)) then return false end
	local fromDriver = b.key == r.driverKey
	-- (3.0.0) fareToCome: their usual fare, which the rider has not read, falls away only with their yes: it is waited for, as before a crew's
	if b.taken == r or (not fromDriver or r.fareToCome) and not r.noAddon and (RANK[r.state] or 0) < RANK.accepted then return true end
	b.taken, r.inviter, r.otherInvite, r.inviteOver = r, b.key, nil, nil
	-- accepted first, so the "invited" toast already knows Wuber joined the rider (no "Accept the invite.")
	local accepted = fromDriver and autoAcceptInvite(r)
	if accepted then box = nil else r.autoAccepted = false end
	if not advance(r, "invited") or accepted then fireRide(r) end
	return true
end

-- (3.0.0) Turns down the open invite of a driver whose yes was not taken (heardAccept), as the handler below does for one who comes late.
function Mod.turnDown(key)
	if box and box.key == key and decline() then hideInvitePopup() end
end

-- (3.0.3) The same for the ride's invite, whoever of the driver's crew sent it (heardDecline)
function Mod.turnDownRide(r)
	if box and ofRide(r, box.key) then Mod.turnDown(box.key) end
end

-- Somebody else's box while the ride waits: r.otherInvite, for the screens. Returns whether that is new. (Not for a request
-- by chat only: that driver's Wuber never tells us who else invites for them.)
function Mod.noteOther(r)
	local whose, name = W.InviteBox(r)
	if whose ~= "other" or r.noAddon or r.otherInvite == name then return false end
	r.otherInvite = name
	W.Log("group.other-invite", "stands-in-the-way-of-my-driver", W.Key(name))
	if not r.inviter then r.autoAccepted = false end
	return true
end

-- The same request once more, for a ride still waiting: a 2.9.6 driver then invites again.
local function askAgain(r)
	W.After(0.2 + math.random() * 0.6, function()
		if not waits(r) or openBox() or (r.askedTimes or 0) >= BOX.TIMES or now() - (r.askedAt or -100) < BOX.AGAIN then return end
		r.askedTimes, r.askedAt = (r.askedTimes or 0) + 1, now()
		W.SendTo(r.addr, "R", requestArgs(r))
		fireRide(r)
	end)
end

-- The ride's own invite is no longer open: a /reload from now on finds none.
local function inviteOver(r)
	if r and not r.inviteOver and r.inviter and waits(r) then
		r.inviteOver = true
		persist(r)
	end
end

-- The rider said yes with Wuber's button. An invite from before a /reload has that one click: if no group comes of it, the page waits again.
function Mod.tookInvite()
	inviteOver(W.ride)
	if box and box.old then box = nil end
end

-- Somebody else's box is gone (answered, taken back or run out): the driver's invite can come now.
local function boxGone(no)
	local b, r = box, W.ride
	box = nil
	if b and r and ofRide(r, b.key) then inviteOver(r) end
	if not b or not waits(r) or not b.key or ofRide(r, b.key) then return end
	if no then r.saidNo, r.saidNoAt = b.key, now() end
	if (RANK[r.state] or 0) >= RANK.accepted and not r.noAddon then askAgain(r) end
end

-- In another group than the ride's nobody can invite us, and the driver's game says the same words as for an open box. The
-- screens tell the rider at once (r.otherGroup), and a 2.9.6 driver hears it (the request once more, with "g" in field 9: no
-- more invites). Once we have left that group the request goes out again, for the invite. Every second (W.CheckRide); SURE: in
-- a group just joined the names can come a moment later.
local GROUPED = { SURE = 1, AGAIN = 5, TIMES = 6 }
local function inOther(r)
	if not W.InGroup() or W.InInstance() then return false end
	local named = 0
	for k in pairs(W.GroupKeys()) do
		if ofRide(r, k) or k == r.inviter then return false end
		named = named + 1
	end
	-- (somebody the game has no name for yet may be the driver)
	return named > 0 and named + 1 >= (type(GetNumGroupMembers) == "function" and W.Num(GetNumGroupMembers()) or 0)
end
function Mod.watchGroup(r, t)
	local rank = RANK[r.state] or 0
	if r.noAddon or rank < RANK.accepted or rank >= RANK.ingroup or not inOther(r) then
		local left = r.otherGroup and not W.InGroup()
		r.otherGroupAt = nil
		if left and r.state == "invited" then r.state, r.changed = "accepted", now() end -- (waiting for the invite again)
		if r.otherGroup then r.otherGroup = nil fireRide(r) end
		if left then askAgain(r) end
		return
	end
	r.otherGroupAt = r.otherGroupAt or t
	if t - r.otherGroupAt < GROUPED.SURE then return end
	if not r.otherGroup then
		r.otherGroup = true
		W.Log("group.other-group", "nobody-can-invite-me", r.driverKey)
		fireRide(r)
	end
	-- (in line there is no invite yet to stop)
	if r.stage ~= "invited" and r.position or (r.groupTimes or 0) >= GROUPED.TIMES or t - (r.groupTold or -100) < GROUPED.AGAIN then return end
	local d = W.drivers[r.driverKey]
	if d and d.ver and not W.VerAtLeast(d.ver, "2.9.6") then return end -- (an older driver goes by the game's words alone)
	r.groupTimes, r.groupTold = (r.groupTimes or 0) + 1, t
	local id, dest, price, tier, rides, ver = requestArgs(r)
	W.SendTo(r.addr, "R", id, dest, price, tier, rides, ver, "", "", "g")
end
W.On("PARTY_INVITE_CANCEL", function()
	local r = W.ride
	if r and r.saidNoAt == now() then r.saidNo = nil end -- (the game hid the box first: nobody said no)
	boxGone(false)
end)
if type(hooksecurefunc) == "function" and type(rawget(_G, "DeclineGroup")) == "function" then
	-- (the box's own Decline, and its time running out: 60 s)
	pcall(hooksecurefunc, "DeclineGroup", function()
		if not noByWuber then
			quick.no = now()
			W.Safe("invite declined at once", sameMoment)
		end
		W.Safe("invite declined", boxGone, box ~= nil and now() - box.at < 55)
	end)
end

W.On("PARTY_INVITE_REQUEST", function(inviter)
	inviteSeq = inviteSeq + 1
	local seq = inviteSeq
	local key = W.Key(W.CleanName(inviter))
	box = { key = key, name = W.CleanName(inviter), at = now() }
	local movedAt = key and booking.movedOn and booking.movedOn[key]
	W.Log("group.invite", not W.RideActive() and "no-ride-waits" or key == W.ride.driverKey and "from-my-driver" or ofRide(W.ride, key) and "from-their-crew" or "from-somebody-else", key)
	local function turnDown()
		if not decline() then return false end
		W.Log("group.declined", "by-itself", key)
		hideInvitePopup()
		W.After(0.2, function() if inviteSeq == seq then hideInvitePopup() end end)
		W.After(1, function() if inviteSeq == seq then hideInvitePopup() end end)
		return true
	end
	if movedAt and now() - movedAt <= 120 and (not W.ride or W.ride.driverKey ~= key) then
		if not turnDown() then booking.lateInvite = true end
		return
	elseif movedAt and now() - movedAt > 120 then
		booking.movedOn[key] = nil
	end
	local r = W.ride
	if not W.RideActive() then
		r = key and r and r.state ~= "declined" and reviveRide(key, r.id) or nil
	end
	if not r or (RANK[r.state] or 0) >= RANK.ingroup then return end
	if not ofRide(r, key) then inviteOver(r) end -- (one invite at a time: the driver's is gone)
	if ofRide(r, key) then
		quick.ride, quick.at, r.otherDeclined = r, now(), nil
		sameMoment()
	end
	-- the Mage of the player's food order invites by itself (Eats.Track): never this ride's invite, and turned down, or the driver's
	-- own could not come through (one open group invite at a time). Where the game does not let us, the rider is told whose it is
	local Ea = W.Eats
	if not ofRide(r, key) and type(Ea) == "table" and type(Ea.IsOrderMage) == "function" and Ea.IsOrderMage(key) then
		if W.InGroup() or turnDown() then return end
	end
	if Mod.takeBox(r) or not key then return end
	-- the player has just declined this player: the next one, faster than a person can click, is that no once more
	if r.saidNo == key and now() - (r.saidNoAt or -100) <= BOX.NO and decline() then
		hideInvitePopup()
		W.After(0.2, function() if inviteSeq == seq then hideInvitePopup() end end)
		return
	end
	-- a crew's own invite can come a moment before the driver's S names who sent it
	W.After(BOX.NAMED, function()
		if inviteSeq == seq and waits(r) and Mod.noteOther(r) then fireRide(r) end
	end)
end)

W.On("GROUP_ROSTER_UPDATE", function()
	local r = W.ride
	Mod.noteGroup()
	if not W.RideActive() then
		if revive(r) then fireRide(r) end
		return
	end
	if r.summonAccepted and not r.summonAcceptedSent and str(r.id) and r.id ~= "" and str(r.addr) and r.addr ~= "" then
		r.summonAcceptedSent = true
		W.SendTo(r.addr, "Y", r.id)
	end
	local rank = RANK[r.state] or 0
	if rideGroup(r) then r.grouped, r.outOf = true, nil end
	if rank >= RANK.accepted and rank < RANK.ingroup and rideGroup(r) then
		advance(r, "ingroup")
	elseif r.state == "requesting" and (r.restored and not r.fareToCome or r.noAddon) and not r.wasGrouped and rideGroup(r) then
		advance(r, "ingroup") -- (a request by chat only: no A, and the invite may have been a teammate's)
	end
	-- the way back: "in the group" with no group (the summon ran out in the group and the rider left later) is waiting for the invite again
	if r.state == "ingroup" and not W.InGroup() then
		r.state, r.changed = "accepted", now()
		Mod.wayOut(r) -- (4.2.1)
		fireRide(r)
	end
end)

-- The key of the player the game's summon box names, or nil while the game has no name yet (Net.Heard asks it too).
local function askSummoner()
	local SI = rawget(_G, "C_SummonInfo")
	local fn = type(SI) == "table" and SI.GetSummonConfirmSummoner or rawget(_G, "GetSummonConfirmSummoner")
	if type(fn) ~= "function" then return nil end
	local okS, who = pcall(fn)
	who = okS and str(who) or nil
	-- (the game's own words for "not known yet" are no name)
	if who == "" or who == "Unknown" or who == rawget(_G, "UNKNOWNOBJECT") or who == rawget(_G, "UNKNOWN") then who = nil end
	return who and W.Key(W.CleanName(who)) or nil
end
Mod.askSummoner = askSummoner

-- (2.9.6) Whether a summon by k can be the ride's: from the driver, somebody they named, or whoever casts in their group.
-- In another group than the ride's it is not: it does not move the ride, and who cast it may not take the fare.
local function forRide(r, k) return ofRide(r, k) or rideGroup(r) or not W.InGroup() end

-- The summon is up: from any of the driver's Warlocks.
local summonSeq = 0
local function summonShown(r, seq, looks)
	-- who really cast it (a Warlock of the driver's): may take the fare (review 2.2 #1)
	-- (the game may not have filled the name yet: askSummoner looks again each second for about 5 s)
	local k = askSummoner()
	if (RANK[r.state] or 0) < RANK.ingroup and not forRide(r, k) then
		if looks == 0 then W.Log("myride.summon", "box-is-not-of-my-ride", k) end
		if not k and looks < 5 then
			W.After(1, function()
				if W.ride == r and summonSeq == seq and W.RideActive() then summonShown(r, seq, looks + 1) end
			end)
		end
		return
	end
	if not r.summonUp then W.Log("myride.summon", k and "box-is-up" or "box-is-up-no-name-yet", k) end
	r.summonUp, r.sawBox = true, true -- (4.2.1: sawBox stays when the box goes)
	r.finishing, r.summonFailed = nil, nil
	if k and forRide(r, k) then
		r.summonedBy = k
		r.summonNoName = nil
	else
		r.summonNoName = true
	end
	if not advance(r, "portal") then fireRide(r) end
	if not k then
		local function again(n)
			W.After(1, function()
				if W.ride ~= r or not r.summonUp or r.summonedBy or ENDED[r.state] then return end
				local late = askSummoner()
				if late then
					if not forRide(r, late) then return end
					r.summonedBy = late
					r.summonNoName = nil
					fireRide(r) -- (the same state an immediate name gives; screens look again)
				elseif n < 5 then
					again(n + 1)
				end
			end)
		end
		again(1)
	end
end
W.On("CONFIRM_SUMMON", function()
	summonSeq = summonSeq + 1
	local r = W.ride
	if not W.RideActive() then
		r = r and rideGroup(r) and reviveRide(r.driverKey, r.id, "accepted") or nil
	end
	if r and (RANK[r.state] or 0) < RANK.accepted and forRide(r, askSummoner()) then r.sawBox = true end -- (4.2.1: their yes was lost, the summon is here all the same)
	if not r or (RANK[r.state] or 0) < RANK.accepted then return end
	summonShown(r, summonSeq, 0)
	Mod.noteBox(r)
end)

-- (3.0.0) A no to the summon (the box's own Decline) ends the ride on both sides at once, and nothing is owed. The game calls the same
-- function when the box runs out by itself and when a newer summon takes the box over: neither is a no, and the ride goes on waiting.
-- A ride that is paid already does not end either: its driver hears that no summon came through and summons again.
-- LOCKED: the box takes no click for its first half second; ENDS: this close to its end it ran out; WAIT: a newer box shows itself by then;
-- TELL: the driver's game has stopped showing the box as open.
local NO = { LOCKED = 0.4, ENDS = 2, WAIT = 0.1, TELL = 2.5, LASTS = 120 }
local asked -- the summon box of my ride: { ride, at, ends }
function Mod.noteBox(r, up)
	if r ~= W.ride or not r.summonUp and r.state ~= "portal" then return end
	local left = TransportMod.summonLeft() or 0
	if up and (asked or left <= 0) then return end -- (looked at later: known already, or no box is up)
	asked = { ride = r, at = now() - (up and NO.LOCKED or 0), ends = now() + (left > 0 and left or NO.LASTS) }
end

local function saidNo(r)
	if W.ride ~= r or ENDED[r.state] or (RANK[r.state] or 0) >= RANK.arrived or r.summonAccepted then return end
	if r.paid or (num(r.paidSoFar) or 0) > 0 then
		if r.summonUp or r.state == "portal" then
			r.summonUp, r.summonNoName = false, nil
			r.stage, r.stageSeen = "invited", STAGE_ORDER.invited
			r.state, r.changed = (W.InGroup() and "ingroup" or "accepted"), now()
		end
		W.After(NO.TELL, function()
			if W.ride == r and not r.summonUp and r.state == "ingroup" then W.SendTo(r.addr, "V", "nosummon", r.id) end
		end)
		return fireRide(r)
	end
	r.refused = true
	W.SendTo(r.addr, "C", r.id, "n") -- ("n", from 3.0.0: said no to the summon; an older driver reads a cancel)
	finish(r, "cancelled", "refused")
end

-- (3.0.0) A summon taken with Wuber's button leaves the game's own box open: nothing closes it but its two buttons and the summon's
-- end, and after a loading screen the game shows it again while time is left (71037: Blizzard_Game/Vanilla/EventImplementation.lua:123).
-- It is closed when the rider stands at the place, not at the click: a summon that did not take still has the box as the way in.
-- StaticPopup_Hide runs neither of its buttons. seq: a newer summon has a box of its own, and that one stays. away: they stood somewhere
-- else at the click, so being there now is the summon's work.
local taken
function Mod.tookSummon(r)
	local here = W.HereIs(r.dest)
	taken = { seq = summonSeq, dest = r.dest, away = not here, map = r.driverMap, x = r.driverX, y = r.driverY }
	taken.far = here and W.FarFrom(taken.map, taken.x, taken.y) -- (in the zone already, but far from the driver)
end
function Mod.closeTaken()
	local b = taken
	if not b then return end
	if b.seq ~= summonSeq then taken = nil return end
	b.landed = b.landed or (b.away or b.far and not W.FarFrom(b.map, b.x, b.y)) and W.HereIs(b.dest)
	if not b.landed then return end
	if W.InCombat() then
		if not b.held then
			b.held = true
			W.AfterCombat(function() b.held = nil Mod.closeTaken() end)
		end
		return
	end
	W.LogState("myride.summon", "box-closed-i-am-there", nil, nil, "taken" .. summonSeq)
	if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "CONFIRM_SUMMON") end
end

local function boxAnswered()
	local b, t = asked, now()
	local x = Mod.leaving -- (3.0.0) of a ride that is cancelled already (not a newer box that takes this one over)
	if x and t - (x.boxAt or 0) >= NO.LOCKED then x.answered = true end
	if not b or t - b.at < NO.LOCKED then return end
	asked = nil
	if b.goneAt and b.goneAt < t then return end -- (the game took it away earlier: nobody answered it)
	if t > b.ends - NO.ENDS then return end
	W.After(NO.WAIT, function()
		if not asked then W.Safe("summon declined", saidNo, b.ride) end
	end)
end
if type(hooksecurefunc) == "function" and type(rawget(_G, "C_SummonInfo")) == "table" and type(C_SummonInfo.CancelSummon) == "function" then
	pcall(hooksecurefunc, C_SummonInfo, "CancelSummon", function() W.Safe("summon answered", boxAnswered) end)
end

-- (3.0.0) Accept in the game's own box is as good as Wuber's button: the driver hears it. Only for the box of this ride while it is open,
-- and only where the game takes the click.
local function boxAccepted()
	local r, b = W.ride, asked
	if TransportMod.taking or not b or b.ride ~= r or not W.RideActive() or not r.summonUp or (RANK[r.state] or 0) >= RANK.arrived then return end
	if b.goneAt or now() > b.ends or not TransportMod.canTake() then return end
	TransportMod.summonTaken(r)
	fireRide(r)
end
if type(hooksecurefunc) == "function" and type(rawget(_G, "C_SummonInfo")) == "table" and type(C_SummonInfo.ConfirmSummon) == "function" then
	pcall(hooksecurefunc, C_SummonInfo, "ConfirmSummon", function() W.Safe("summon accepted", boxAccepted) end)
end

-- The summon ran out or was cancelled: back to waiting in the group. Every group exit fires it
-- too: out of the group there is nothing to wait in, so back to waiting for the invite.
local function boxWentAway(r)
	W.Log("myride.summon", "box-went-away", r.driverKey)
	r.summonUp, r.summonNoName, r.tookBox, r.tookSeen = false, nil, nil, nil
	r.stage, r.stageSeen = "invited", STAGE_ORDER.invited
	r.offerWatch = (r.offerWatch or 0) + 1
	if r.ritual and r.ritual.phase == "s" then r.ritual = nil end
	r.state, r.changed = (W.InGroup() and "ingroup" or "accepted"), now()
	Mod.wayBegins(r, true) -- (4.2.1: a summon was here, so the wait for the next one begins anew)
	fireRide(r)
	-- the game's roster update follows the group exit a moment later: if the group still counted
	-- just now, look once more
	if r.state == "ingroup" then
		W.After(0.3, function()
			if W.ride == r and r.state == "ingroup" and not W.InGroup() then
				r.state, r.changed = "accepted", now()
				fireRide(r)
			end
		end)
	end
end
W.On("CANCEL_SUMMON", function()
	summonSeq = summonSeq + 1
	if asked then asked.goneAt = asked.goneAt or now() end
	if W.RideActive() and W.ride.state == "portal" then boxWentAway(W.ride) end
end)

-- (3.0.0) A ride taken up again (restoreRide), looked at once BACK seconds later, when the game knows the group and the summon again.
--   oldBox   the box was up when the game closed. A real 0 of the game says that it ran out while nobody was there to hear it: as for
--            CANCEL_SUMMON, and the driver hears that no summon came through.
--   loginAt  a login, not a /reload: the driver saw the rider gone, and may have taken them off the list or out of the group. That word went
--            to nobody, so the same request goes out once more. A driver who still has the row only says yes again; one who has been heard
--            since has it, and nothing is asked. Outside the group it has the clock of a first request. In their group the ride stands as it
--            is, and it waits until no summon box is up and the driver is online
--   awayAt   that request found no player of that name: it goes out again when the driver is heard
local BACK, KNOWN = 4, 20
function Mod.backAgain(r, t)
	if not (r.oldBox or r.loginAt) or t - (r.loginAt or r.at or t) < BACK then return end
	local box, login = r.oldBox, r.loginAt
	r.oldBox = nil
	if box and r.state == "portal" and not r.summonUp and not r.summonAccepted and not r.tookBox and (TransportMod.summonLeft() or 1) <= 0 then
		W.CheckArrival()
		if r.state ~= "portal" then return end
		boxWentAway(r)
		if rideGroup(r) then W.SendTo(r.addr, "V", "nosummon", r.id) end
	end
	if not login then return end
	local rank, group = RANK[r.state] or 0, rideGroup(r)
	if r.noAddon or r.summonAccepted or rank < RANK.accepted or rank >= RANK.arrived or (r.heardAt or -1) >= login
		or not group and (W.InGroup() or W.InviteBox(r) == "ride") then
		r.loginAt, r.awayAt = nil, nil
		return
	end
	if group and (r.state == "portal" or not Mod.driverOnline(r)) or r.awayAt and CX.driverHeard(r) <= r.awayAt then return end
	-- a guild ride of a driver who still gives them is asked for at the usual fare, as the first time (none at all is refused), and is free
	-- again by their yes. KNOWN: so long it waits to hear that driver
	local d, fare = W.HeardDriver(r.driverKey), nil
	if r.guildRide and (r.price or 0) <= 0 then
		if d and d.told then d = nil end -- (hearsay)
		if not d and t - login < KNOWN then return end
		fare = d and d.guildHouse and d.price or nil
	end
	r.loginAt, r.awayAt, r.askedOver = nil, nil, fare or r.price or 0 -- (until their yes: the fare it asks for)
	W.Log("myride.asked", "no-answer-yet-once-more", r.driverKey)
	if not group then
		r.state, r.at, r.changed, r.resent = "requesting", t, t, false
		r.stage, r.stageSeen, r.inviter, r.heldAt = nil, nil, nil, nil -- (of the row they may have lost)
	end
	W.SendTo(r.addr, "R", requestArgs(r))
	fireRide(r)
end

W.On("ZONE_CHANGED_NEW_AREA", function() W.CheckArrival() end)
W.On("PLAYER_REGEN_ENABLED", function() W.CheckRide() end) -- held clocks run again
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
	if not W.loggedIn then return end
	if W.ride and W.ride.restored and plain(isInitialLogin) == true then
		W.ride.loginAt = now()
		if type(W.ride.way) == "table" then Mod.wayBegins(W.ride, true) end -- (4.2.1: the player was away from the game: the driver could do nothing)
		if box and box.old then box = nil end -- (a login, not a /reload: no invite outlives it)
	end
	W.CheckRide()
end)
W.On("PLAYER_ENTERING_WORLD", function() if taken then W.After(1, Mod.closeTaken) end end) -- (the game's own look comes first)
W.On("ZONE_CHANGED", function() W.CheckArrival() end)
W.On("ZONE_CHANGED_INDOORS", function() W.CheckArrival() end)

-- The keys of everyone in our group now, as a set (without `except`).
function W.GroupKeys(except)
	local out = {}
	for i = 1, 4 do
		local k = W.Key(W.UnitName("party" .. i))
		if k and k ~= except then out[k] = true end
	end
	for i = 1, 40 do
		local k = W.Key(W.UnitName("raid" .. i))
		if k and k ~= except and k ~= myKey() then out[k] = true end
	end
	return out
end

-- (2.9.23) Who is, or was, in the rider's group during the ride. The driver names only the crew who may take the fare, so
-- somebody who clicked the portal can open the trade unnamed, also after the group is over: UI.Rider.Pay's red strip is
-- for a partner who was surely never in it. On the ride, saved over a /reload:
--   r.mates    { [key] = true }: everybody seen in the group since the ride began, and in the minute before
--   r.mateGap  true: somebody without a name may have been in it and gone (nobody is surely a stranger any more);
--              "open": somebody in it has no name yet (looked at again every second)
local GROUP = { MINUTE = 60, MOST = 120 }
local groupNow = { here = {}, left = {}, whole = false } -- (this session: who is in it, who left it when, every name known)

-- How many are in the group with me (0: no group), or nil when the game does not say.
local function groupSize()
	if type(IsInGroup) ~= "function" or type(GetNumGroupMembers) ~= "function" then return nil end
	local v = plain(IsInGroup())
	if v == nil then return nil end
	return v and num(GetNumGroupMembers()) or not v and 0 or nil
end

function Mod.noteGroup()
	local t, size, keys, named = now(), groupSize(), W.GroupKeys(myKey()), 0
	for _ in pairs(keys) do named = named + 1 end
	for k in pairs(groupNow.here) do if not keys[k] then groupNow.left[k] = t end end
	for k, at in pairs(groupNow.left) do if keys[k] or t - at > GROUP.MINUTE then groupNow.left[k] = nil end end
	-- one without a name was in it and somebody left: it may have been that one
	if not size or not groupNow.whole and size < (groupNow.size or 0) then groupNow.lostAt = t end
	groupNow.here, groupNow.size = keys, size
	groupNow.whole = size ~= nil and (size == 0 and named == 0 or size > 0 and named + 1 >= size)
	local r = W.ride
	if not W.RideActive() then return end
	local changed, gap, count = false, r.mateGap, 0
	if type(r.mates) ~= "table" then
		r.mates, changed = {}, true
		for k in pairs(groupNow.left) do r.mates[k] = true end
	end
	for k in pairs(keys) do if not r.mates[k] then r.mates[k], changed = true, true end end
	for _ in pairs(r.mates) do count = count + 1 end
	if gap ~= true then
		gap = (count > GROUP.MOST or groupNow.lostAt ~= nil and t - groupNow.lostAt <= GROUP.MINUTE) or not groupNow.whole and "open" or nil
	end
	if gap ~= r.mateGap then r.mateGap, changed = gap, true end
	if changed then persist(r) end
end

-- Two keys that can be one player: the same, or one of them came without its second part (or with a server in its place).
local function maybeSame(a, b)
	if a == b then return true end
	local a1, a2 = a:match("^(%S+) (.+)$")
	local b1, b2 = b:match("^(%S+) (.+)$")
	return (a1 or a) == (b1 or b) and (not a2 or not b2 or W.IsRealmTail(a2) or W.IsRealmTail(b2))
end

-- Whether the partner of the trade open now is surely somebody from outside: not in the rider's group, and not in it since
-- the ride began or in the last minute. Anything the game does not say is a no; so is a ride whose driver was not seen in
-- the group (yet): who else is of that crew nobody can know.
function W.OutsideRideGroup(r)
	local partner = W.Key(W.UnitName("npc"))
	if type(r) ~= "table" or not partner then return false end
	Mod.noteGroup() -- (as it is this moment)
	if type(r.mates) ~= "table" or r.mateGap or not groupNow.whole then return false end
	local seen = false
	for _, set in ipairs({ r.mates, groupNow.here, groupNow.left }) do
		for k in pairs(set) do
			if maybeSame(k, partner) then return false end
			seen = seen or k == r.driverKey or k == r.inviter or rideTeam(r, k)
		end
	end
	return seen
end

-- Thank-you whisper limits (polestar 19: docs/POLITE-SENDING.md).
W.THANK_GAP = 600
W.THANK_PER_HOUR = 6

local THANK_KEYWORDS = { summon = true, summons = true, summ = true, sum = true, inv = true, invite = true, ride = true, taxi = true }
local thankLog = {}

local function cleanThankText(s)
	if type(s) ~= "string" then return "" end
	s = s:gsub("|", ""):gsub("%c", "")
	s = s:gsub("^[%s/]+", ""):gsub("%s+$", "")
	return s
end

local function isThankRequest(text)
	local sample = text:gsub("{driver}", "Driver")
	local lower = sample:lower()
	for w in lower:gmatch("[%a%d]+") do
		if THANK_KEYWORDS[w] then return true end
	end
	if type(W.Drive) == "table" and type(W.Drive.Classify) == "function" then
		if W.Drive.Classify(sample) == "request" then return true end
	end
	return false
end

function W.ValidateThankText(text)
	local cleaned = cleanThankText(text)
	if cleaned == "" then return true, "" end
	local sample = cleaned:gsub("{driver}", "Driver")
	if #sample > 255 then
		return false, W.L["That message is too long (at most 255 bytes)."]
	end
	if isThankRequest(cleaned) then
		return false, W.L["A driver's Wuber would read this as a new request. Try other words."]
	end
	return true, cleaned
end

local function driverOnline(r)
	local dkey = W.Key(r.driverKey or r.driver or r.addr)
	if not dkey then return false end
	if fb.offlineUntil[dkey] and fb.offlineUntil[dkey] > now() then return false end
	if type(UnitIsConnected) == "function" then
		for i = 1, 4 do
			local u = "party" .. i
			if W.Key(W.UnitName(u)) == dkey then
				local ok, conn = pcall(UnitIsConnected, u)
				if ok and W.Plain(conn) == false then return false end
			end
		end
		for i = 1, 40 do
			local u = "raid" .. i
			if W.Key(W.UnitName(u)) == dkey then
				local ok, conn = pcall(UnitIsConnected, u)
				if ok and W.Plain(conn) == false then return false end
			end
		end
	end
	return true
end
Mod.driverOnline = driverOnline

-- (2.9.11) A new D of my ride's driver, looked at once (every second, W.CheckRide), against what I know of their waiting riders:
-- in line at the place they gave me, or in their group before they began my summon. Not looked at, because their Wuber may not
-- have my ride any more or the words may not be theirs:
--   one that comes within SEEN.LATE s of the yes (sent before it, and late); a row told by others or by the community's channel
--   another place, realm, version, title or a quite different count of summons than when I asked (somebody else of that name)
--   no number at all (an older or another addon)
--   a ride picked up again after a /reload or after it had ended, a gift, a crew's ride, one with a payment
--   me at the destination, in another group or with somebody else's invite open
--   the rest of a ride whose driver went offline, or told me nothing for SEEN.SILENT s while I was in line (started again)
SEEN.SILENT, SEEN.COUNT = 90, 5
function Mod.lookRow(r, t)
	local row = r.askedRow
	if not row or r.noAddon or r.crewRide or r.gifted or r.paid or (r.paidSoFar or 0) > 0 then return end
	local line = r.state == "accepted" and r.position and r.stage ~= "invited" and not r.inviter and not W.InGroup()
	local group = r.state == "ingroup" and W.InGroupWith(r.driverKey)
	if (group and not driverOnline(r)) or (line and t - (r.heardAt or t) > SEEN.SILENT) then
		r.askedRow = nil
		return
	end
	if r.state == "accepted" then r.saidNone = nil end -- (out of their group again)
	local heard = fb.lastBeacon[r.driverKey]
	if not heard or heard == r.rowSeen then return end
	r.rowSeen = heard
	local d = W.HeardDriver(r.driverKey)
	if not (line or group) or not d or d.told or d.viaComm or heard.state == "paused" then return end
	if heard.at - (r.tookAt or r.acceptedAt or t) < SEEN.LATE then return end
	if d.dest ~= r.dest or d.realm ~= row.realm or d.ver ~= row.ver or d.service ~= row.service then return end
	if math.abs((d.rank or 0) - (row.rank or 0)) > SEEN.COUNT then return end
	if W.AlreadyAt(r.dest, d) or W.InviteBox(r) == "other" or not num(d.queue) then return end
	if heard.state == "open" and line and d.queue < r.position then
		local less = r.saidLess
		if not less or d.queue < less.queue then r.saidLess = { queue = d.queue, place = r.position } end
	elseif heard.state == "open" and group and d.queue + (d.ahead or 0) < 1 then
		r.saidNone = true
	else
		r.saidWell = true
	end
end

local function inRaidNow()
	return type(IsInRaid) == "function" and W.Plain(IsInRaid()) == true
end

local function sendThankWhisper(line, target)
	local ci = rawget(_G, "C_ChatInfo")
	if type(ci) ~= "table" then return false end
	ci.SendChatMessage(line, "WHISPER", nil, target)
	return true
end

local function trySendThank(r)
	if not (W.db and W.db.thankWhisper) then return false end
	if not r or r.doneByTimeout or r.endedBy or r.unpaid or r.thankSent then return false end
	if not ((type(r.paid) == "number" and r.paid > 0) or (r.price or 0) <= 0) then return false end
	if W.IsBlocked and W.IsBlocked("chat") then return false end
	if (W.InInstance and W.InInstance()) or inRaidNow() then return false end
	if not driverOnline(r) then return false end
	local valid, tmpl = W.ValidateThankText(W.db.thankText)
	if not valid or tmpl == "" then return false end
	local target = W.Tell(r.addr or r.driver)
	if target == "" then return false end
	local name = str(r.driver) or str(r.addr) or ""
	local short = name:match("^([^%-]+)") or name
	local line = cleanThankText(tmpl:gsub("{driver}", short))
	if line == "" or #line > 255 then return false end
	local t = clock()
	local i = 1
	while i <= #thankLog do
		if t - thankLog[i].at >= 3600 then table.remove(thankLog, i) else i = i + 1 end
	end
	if #thankLog >= W.THANK_PER_HOUR then return false end
	local dkey = W.Key(r.driverKey or r.driver or r.addr)
	for _, entry in ipairs(thankLog) do
		if entry.key == dkey and t - entry.at < W.THANK_GAP then return false end
	end
	local ok, went = W.Try("chat", sendThankWhisper, line, target)
	if not (ok and went) then return false end
	r.thankSent = true
	thankLog[#thankLog + 1] = { key = dkey, at = t }
	if r == W.ride then fireRide(r) end
	return true
end

-- Whispers the driver a thank-you once after a paid or free ride, before Wuber leaves the group.
function W.ThankDriver(r)
	if not (W.db and W.db.thankWhisper) then return false end
	if not r or r.doneByTimeout or r.endedBy or r.unpaid or r.crewRide or r.thankSent or r.thankQueued then return false end
	if not ((type(r.paid) == "number" and r.paid > 0) or (r.price or 0) <= 0) then return false end
	if W.IsBlocked and W.IsBlocked("chat") then return false end
	if (W.InInstance and W.InInstance()) or inRaidNow() then return false end
	local valid, tmpl = W.ValidateThankText(W.db.thankText)
	if not valid or tmpl == "" then return false end
	if not W.InCombat() then
		return trySendThank(r)
	end
	r.thankQueued = true
	W.AfterCombat(function()
		r.thankQueued = nil
		trySendThank(r)
	end)
	return true
end

-- (3.0.0) Out of the driver's group, looked at every LEAVE.EVERY seconds until the game says we are out (GROUP_LEFT) or LEAVE.PAID /
-- LEAVE.CANCELLED seconds are over: in a loading screen the game has no names for the group, or lets the call go by. Never in combat, never
-- with a new ride under way, never with somebody of the group we were in before.
-- After a cancel only while no summon is about: with the box up the player answers it first (who takes it stays, to pay), and one
-- that had begun gets LEAVE.RITUAL seconds to bring its box.
-- Mod.leaving: { r, at, till, cancelled, begun = when a summon was last known to be under way, box, boxAt, answered, summoned, stop, noYes }
local LEAVE = { EVERY = 3, PAID = 60, CANCELLED = 600, RITUAL = 60 }
local function leaveNow(x)
	local r = x.r
	local fn = type(C_PartyInfo) == "table" and C_PartyInfo.LeaveParty or nil
	if type(fn) ~= "function" then fn = LeaveParty end
	if not W.Try("leave", fn) then return false end
	if not r.autoLeft then
		r.autoLeft = true
		W.Log("group.left", x.cancelled and "by-itself-after-the-cancel" or "by-itself-after-the-ride", r.driverKey)
		if r == W.ride then fireRide(r) end
	end
	return true
end
-- Whether every window that may have cast for this ride is one that knows a declined summon (2.9.31). An older one lists a rider who goes
-- soon after the box as gone without paying.
local function knowsNo(r)
	local DR, d = W.Drive, W.HeardDriver(r.driverKey) or r.askedRow
	local apps = type(DR) == "table" and DR.apps or {}
	local function new(k) return apps[k] ~= nil and W.VerAtLeast(apps[k].version, "2.9.31") end
	if not (d and not d.told and d.ver and W.VerAtLeast(d.ver, "2.9.31") or new(r.driverKey)) then return false end
	for k in pairs(W.GroupKeys(r.driverKey)) do
		if (rideTeam(r, k) or r.summonedBy and W.Key(r.summonedBy) == k) and not new(k) then return false end
	end
	return true
end
local leaveLook
local function leaveNext(x)
	W.After(LEAVE.EVERY, function()
		local t = now()
		W.AfterCombat(function()
			x.till = x.till + now() - t -- (a fight is no part of the time)
			leaveLook(x)
		end)
	end)
end
function leaveLook(x)
	if Mod.leaving ~= x or x.stop or now() > x.till or booking.active or W.RideActive() and W.ride ~= x.r then return end
	leaveNext(x)
	if x.cancelled then
		x.summoned = x.summoned or x.begun ~= nil or x.box
		if W.InInstance() then return end
		if (TransportMod.summonLeft() or 0) > 0 and not x.answered then x.box = true return end
		if x.box then x.box, x.begun = nil, nil return end -- (just gone: the driver's window sees the answer first)
		if x.begun and now() - x.begun < LEAVE.RITUAL then return end
	end
	if not W.InGroup() or not rideGroup(x.r) then return end
	if x.summoned and not knowsNo(x.r) then return end
	if type(x.r.origGroup) == "table" then
		for k in pairs(W.GroupKeys()) do
			if x.r.origGroup[k] then
				x.stop = true
				W.Log("group.stay", "a-friend-from-before-is-here", x.r.driverKey)
				return
			end
		end
	end
	if not leaveNow(x) then x.stop = true end
end
local function leaveSoon(x)
	x.at = now()
	x.till = x.at + LEAVE.EVERY + (x.cancelled and LEAVE.CANCELLED or LEAVE.PAID)
	Mod.leaving = x
	leaveNext(x)
	return x
end
W.On("GROUP_LEFT", function(category)
	if num(category) ~= 2 then Mod.leaving = nil end -- (2: a battleground's own group)
end)
W.On("GROUP_JOINED", function(category)
	-- (the invite taken as the ride was cancelled counts; a group joined later is the player's own wish)
	local x = Mod.leaving
	if x and num(category) ~= 2 and now() - x.at > LEAVE.EVERY then Mod.leaving = nil end
end)
W.On("CONFIRM_SUMMON", function()
	local x = Mod.leaving
	if x then x.box, x.boxAt, x.answered = true, now(), nil end
end)
function Mod.leaveCancelled(r, begun)
	if not (W.db and W.db.autoLeave) or r.crewRide or r.wasGrouped or r.paid or (num(r.paidSoFar) or 0) > 0 or r.tookBox or r.summonAccepted then return end
	if not W.InGroup() then
		if not r.inviter then return end
	elseif not rideGroup(r) and not (r.grouped and W.InInstance()) then return end -- (a group of the player's own)
	Mod.cancelled.leave = leaveSoon({ r = r, cancelled = true, begun = begun and now() or nil, box = (TransportMod.summonLeft() or 0) > 0 or nil })
end

-- Leaves the driver's group 3 s after a paid ride (W.db.autoLeave), never in combat (it
-- waits), and only when nobody from the group we were in before the ride is with us.
function W.AutoLeave(r)
	if not (W.db and W.db.autoLeave) or not r or r.crewRide or r.doneByTimeout or r.endedBy or r.leaveQueued then return false end -- (crew stay: they click)
	-- already in a group (even the driver's own) when booking: that group is the rider's to keep
	if r.wasGrouped then W.Log("group.stay", "was-in-a-group-before-the-ride", r.driverKey) return false end
	r.leaveQueued = true
	if W.InGroup() then leaveSoon({ r = r }) end
	return true
end

W.tradeOpen = false
W.On("TRADE_SHOW", function() W.tradeOpen = true end)
W.On("TRADE_CLOSED", function() W.tradeOpen = false end)
W.On("TRADE_REQUEST_CANCEL", function() W.tradeOpen = false end)


-- How to pay (WoW Forever lets only the game's own interface put gold in a trade, and only
-- the player's click on Trade accepts it, so Wuber never touches the money): the exact words
-- to type, e.g. "Type 50 in silver, then click Trade." W.FareSteps(copper) -> that line.
function W.FareSteps(fare)
	fare = math.max(0, math.floor(tonumber(fare) or 0))
	local g, sv, c = math.floor(fare / 10000), math.floor(fare % 10000 / 100), fare % 100
	-- one whole sentence for each mix of coins (no piece of a translation is glued to another)
	if g > 0 and sv > 0 and c > 0 then return W.Lf("Type %s in gold, %s in silver, %s in copper, then click Trade.", g, sv, c) end
	if g > 0 and sv > 0 then return W.Lf("Type %s in gold, %s in silver, then click Trade.", g, sv) end
	if g > 0 and c > 0 then return W.Lf("Type %s in gold, %s in copper, then click Trade.", g, c) end
	if sv > 0 and c > 0 then return W.Lf("Type %s in silver, %s in copper, then click Trade.", sv, c) end
	if g > 0 then return W.Lf("Type %s in gold, then click Trade.", g) end
	if sv > 0 then return W.Lf("Type %s in silver, then click Trade.", sv) end
	if c > 0 then return W.Lf("Type %s in copper, then click Trade.", c) end
	return W.L["Nothing to pay."]
end

-- W.PayFare(): kept for the UI and old callers; checks the ride and the trade and returns
-- ok and the line saying what to type. It puts nothing in the trade and accepts nothing.
function W.PayFare()
	local r = W.ride
	if not W.RideActive() then return false, W.L["There's no ride to pay for."] end
	if (RANK[r.state] or 0) < RANK.arrived then return false, W.L["Pay once you've arrived."] end
	if not tradeShown() then return false, W.L["Wait for your driver to open a trade."] end
	local partner = W.Key(W.UnitName("npc"))
	if partner then
		if not W.RideTrader(r, partner) then return false, W.L["That trade isn't with your driver."] end
	elseif not rideGroup(r) then
		return false, W.L["That trade isn't with your driver."]
	end
	local fare = clamp(localInt(r.price) or 0, 0, NETK.MAX_PRICE)
	if fare <= 0 and r.guildRide and r.baller then fare = W.BallerTipFor(r) end -- (2.8.2) a guild ride: only the tip
	if fare <= 0 then return false, W.L["This ride costs nothing, so there is nothing to pay."] end
	-- part of it may be paid already (a trade that took only some): what is left is what the purse must cover
	local left = fare - (localInt(r.paidSoFar) or 0)
	if left <= 0 then left = fare end
	local m = money()
	if m and m < left then return false, W.Lf("You need %s.", W.Money(left)) end
	if W.InCombat() then return false, W.L["Leave combat first."] end
	r.moneyBefore = r.moneyBefore or m
	return true, W.FareSteps(left)
end

-- Whether `key` may take this ride's fare (SPEC5 tradecheck; review 2.2 #1): the driver, the
-- summoner to pay, the beacon's summoner, or a crew member the driver named in its S. Never
-- just anyone in the group: a group full of riders is not the driver's crew.
function W.RideTrader(r, key)
	key = key and W.Key(key)
	if type(r) ~= "table" or not key then return false end
	for _, f in ipairs({ "driverKey", "driver", "payee", "summoner", "summonedBy" }) do
		local k = str(r[f])
		if k and W.Key(k) == key then return true end
	end
	for _, k in ipairs(type(r.crew) == "table" and r.crew or {}) do
		if k == key then return true end
	end
	return false
end

-- Whether the trade open now is with our driver or the driver's crew (
-- review #3, 2.2 #1): true; false = anyone else (never pay them); nil = no ride, no trade, or
-- the game didn't say who.
function W.TradePartnerOK()
	local r = W.ride
	if not W.RideActive() or not tradeShown() then return nil end
	local partner = W.Key(W.UnitName("npc"))
	if not partner then return nil end
	return W.RideTrader(r, partner)
end

-- (2.8.2) BALLER MODE paid: the badge, the shades and the U messages. The same whether the tip came in the fare's own
-- trade or in a second trade inside the tip window.
local function ballerAward(r)
	r.ballerPaid, r.ballerTipUntil = true, nil
	if tipRide == r then tipRide = nil end
	local trip = r.trip
	for i = not trip and W.db and W.db.rides and #W.db.rides or 0, 1, -1 do -- after a /reload: find it by id
		if W.db.rides[i].id == r.id then trip = W.db.rides[i] break end
	end
	if trip then trip.baller = true end -- (the tip came after the ride was kept as a trip)
	if type(W.AwardBallerBadge) == "function" then W.Safe("baller badge", W.AwardBallerBadge) end
	-- the shades for 3 days of real time from now (a new BALLER ride starts the 3 days again), saved for the whole
	-- account; "2" carries the seconds (a 2.8.1 copy reads its own 10 minutes)
	local secs = W.BALLER_SHADES_SECS or 259200
	local t = type(W.WallNow) == "function" and W.WallNow() or nil
	if t and W.db then W.db.ballerShadesUntil, W.db.ballerShadesRide = t + secs, str(r.id) end
	local shadesOn = not (W.db and W.db.ballerShades == false)
	if shadesOn and type(W.BallerMark) == "function" then W.BallerMark(myKey(), "2", t and (t + secs) or nil) end
	if str(r.addr) and r.addr ~= "" and str(r.id) and r.id ~= "" then
		if r.wuberHour then
			W.SendTo(r.addr, "U", r.id, "2", shadesOn and tostring(secs) or "0", tostring(W.BALLER_HOUR_TIP or 25000))
		else
			W.SendTo(r.addr, "U", r.id, "2", shadesOn and tostring(secs) or "0") -- ("0": the +5g, no shades: hidden)
		end
	end
	if shadesOn and type(W.SendChannel) == "function" and str(r.id) and r.id ~= "" then
		if r.wuberHour then W.SendChannel("U", r.id, "2", tostring(secs), tostring(W.BALLER_HOUR_TIP or 25000))
		else W.SendChannel("U", r.id, "2", tostring(secs)) end
	end
end

-- (2.8.2) the fare is paid, the BALLER tip not yet: it may still come in a second trade with the driver or the crew for
-- W.BALLER_TIP_WINDOW seconds. BALLER is cleared only when that time ends without it.
W.BALLER_TIP_WINDOW = 180
local function tipOpen(r)
	return type(r) == "table" and r.baller == true and not r.ballerPaid and r.ballerTipUntil ~= nil and now() <= r.ballerTipUntil
end

-- (also after a /reload: the saved window's end, never later than a whole window from now)
local function armTipWindow(r, untilAt)
	untilAt = math.min(untilAt, now() + (num(W.BALLER_TIP_WINDOW) or 180))
	r.ballerTipUntil = untilAt
	W.After(math.max(0, untilAt - now()) + 0.5, function()
		if r.ballerTipUntil ~= untilAt or r.ballerPaid or not r.baller then return end
		r.ballerTipUntil = nil
		if tipRide == r then tipRide = nil end
		if W.ride == r or not (W.ride and W.ride.baller) then
			clearBaller(r)
		else
			r.baller = nil -- (a new BALLER ride is on: its own mark stays)
		end
		if r == W.ride then fireRide(r) end
	end)
end

local function openTipWindow(r)
	armTipWindow(r, now() + (num(W.BALLER_TIP_WINDOW) or 180))
end

-- The ride a trade may pay: the active ride, or (2.8.2) a finished one whose BALLER tip window is open, also when
-- the rider has already pressed Done (tipRide: forgotten, never saved or shown again, only its tip still counts), or (3.0.0) one
-- that ended unpaid a moment ago, or one the driver called paid while its trade was open here or its gold not gone yet (goldToCome: a few
-- seconds). A ride under way always comes first.
local function goldToCome(r)
	return type(r) == "table" and r.state == "done" and not r.paid and not r.unpaid and r.moneyBefore ~= nil
end
local function payRide()
	local r = W.ride
	if W.RideActive() or tipOpen(r) or lateFare(r) then return r end
	if goldToCome(r) then return r end
	if tipOpen(tipRide) or lateFare(tipRide) then return tipRide end
	tipRide = nil
	return nil
end

-- Paying (SPEC5 full + complete, review #3): only a trade with the driver or the driver's crew
-- (W.RideTrader), and only one that completed (both accepted, "Trade complete."), counts.
-- Part payments add up; the ride is paid at the whole (locked) fare. A trade that closed
-- without completing forgets the purse it saw, so a repair or a flight afterwards is never
-- taken for the fare.
-- Review 2.2 #2: on the real client TRADE_CLOSED can come before "Trade complete." (both from
-- one status packet) and the last one to accept never sees TRADE_ACCEPT_UPDATE(1,1); the
-- purse changes a moment later. So a close keeps the purse it saw for 5 s: "Trade complete."
-- in that time counts it (now, or the purse change within 3 s); a failure line, a new trade
-- or 5 s without the line forget it.
local function tradeCompleted(r)
	local t = now()
	return (r.tradeBothAt and t - r.tradeBothAt <= 2) or (r.tradeDoneAt and t - r.tradeDoneAt <= 2)
end

-- (3.0.0) A trade of this ride went through, another is open already and the gold of the first is still on its way (3 s at most).
function W.PayOnItsWay(r)
	return type(r) == "table" and r.moneyBefore ~= nil and r.moneyUntil ~= nil and now() <= r.moneyUntil
end

-- (3.0.0) A trade went through: its gold may still go for 3 s. None went by then (it was a trade without gold) and no other is open: the purse
-- it saw is forgotten, so that a /reload takes nothing bought later for the fare.
local function waitForGold(r)
	local untilAt = now() + 3
	r.moneyUntil = untilAt
	W.After(3.1, function()
		if r.moneyUntil ~= untilAt then return end
		if tradeShown() then -- (the open one counts for itself from here on: what is bought after it is no second payment)
			if r.nextTrade == "ours" then r.nextTrade = nil end
			if r == W.ride then persist(r) end
			return
		end
		r.moneyBefore, r.moneyUntil, r.tradeComplete, r.tradeCompleteAt, r.nextTrade = nil, nil, nil, nil, nil
		if r == W.ride then persist(r) end
	end)
end

-- (3.0.0) The trade that is open: Mod.trade = { r = the ride it may pay, ours = true, false or nil (the game has not said who it is with), at,
-- over = it went through or was shut }. Who may take the fare can change while it stands open: the driver's message names another of the
-- crew, or the game says only now whose window it is. The purse is seen at that moment, before any gold of this trade can have gone. It
-- counts for the driver's side from then on, and a trade that is over stays what it was, whoever is named afterwards. (Not saved: after a
-- /reload no gold given to somebody unnamed can turn into a fare.)
function Mod.lookAtTrade()
	local t = Mod.trade
	if not t or t.over or t.ours then return end
	local r, who = t.r, W.UnitName("npc")
	if r ~= payRide() or not W.Key(who) then return end
	local ours = W.RideTrader(r, who)
	t.who = who
	if ours == t.ours then return end
	t.ours = ours
	if ours then
		r.stranger = nil
		if r.nextTrade == "other" and W.PayOnItsWay(r) then
			r.nextTrade = "ours" -- (the trade before is still waiting for its gold: this one counts from there on)
		elseif r.nextTrade == "other" or not r.moneyBefore then
			r.moneyBefore, r.moneyUntil, r.nextTrade = money(), nil, nil
		end
		if (RANK[r.state] or 0) >= RANK.arrived and advance(r, "paying") then return end
	else
		if r.nextTrade == "ours" and W.PayOnItsWay(r) then r.nextTrade = "other" else r.moneyBefore, r.moneyUntil, r.nextTrade = nil, nil, nil end
		if W.RideActive() then
			r.stranger = who
			W.Fire("TRADE_STRANGER", who, r)
		end
	end
	if r == W.ride then persist(r) end
end
W.Listen("RIDE", function() Mod.lookAtTrade() end)

-- (3.0.0) The open trade is with nobody of this ride, and it went through: nothing of it is a fare. What an earlier trade of the ride may
-- still have to bring came long ago (a third of a second), so after a second what goes now is this one's. True: it is such a trade.
function Mod.othersTrade(r)
	local t = Mod.trade
	if not t or t.r ~= r or t.ours ~= false then return false end
	t.over, Mod.othersGold = true, now() + 3
	if r.nextTrade == "other" and now() - t.at >= 1 then
		r.moneyBefore, r.moneyUntil, r.nextTrade = nil, nil, nil
		if r == W.ride then persist(r) end
	end
	return true
end

-- (3.0.0) The most gold of this rider's that the game has shown in the open trade: Mod.trade.put (nil: it told nothing). over: the trade went
-- through. r.noGold: none was shown in it, nor in one before it whose gold is awaited, so what goes next is no part of the fare (countPaid).
function Mod.lookAtGold(r, over)
	local t, fn = Mod.trade, rawget(_G, "GetPlayerTradeMoney")
	if not t or t.r ~= r or t.ours == false then return end
	if not t.over and type(fn) == "function" then
		local good, m = pcall(fn)
		m = good and num(m) or nil
		if m then t.put = math.max(t.put or 0, m) end
		-- what each side has in it now, for a fare handed back (Mod.wentThrough; every change of it asks both for a new yes, so the last yes
		-- has seen it); as it goes through the game may read 0 already
		if not (over and t.got) then
			local theirs, fine, g = rawget(_G, "GetTargetTradeMoney"), nil, nil
			if type(theirs) == "function" then fine, g = pcall(theirs) end
			t.mine, t.got = m or 0, fine and num(g) or 0
		end
	end
	if over then r.noGold = t.put == 0 and (not r.nextTrade or r.noGold) or nil end
end
-- (3.0.0) the open trade is one of this ride's and it went through: whom its gold went to
function Mod.wentThrough()
	local t = Mod.trade
	if not t then return end
	t.over, Mod.goldTo = true, str(t.who)
	-- r.handed: what the crew gave the rider in it, by the trade's own sums, until that gold is in the purse (countPaid)
	local back = (t.got or 0) - (t.mine or 0)
	if t.ours and not t.back and back > 0 then t.back, t.r.handed = back, (t.r.handed or 0) + back end
end
W.On("PLAYER_TRADE_MONEY", function() if Mod.trade then Mod.lookAtGold(Mod.trade.r) end end)

W.On("TRADE_SHOW", function()
	Mod.trade = nil
	local r = payRide()
	if not r then return end
	-- (3.0.0) the trade before went through and its gold is still on the way (another Warlock of the crew opens a trade at once): that
	-- purse stays, so the gold counts when it goes, and nothing is asked in between (UI.Rider.Pay). So it is whoever trades next
	-- (r.nextTrade: "ours", or "other": nothing of that trade is this ride's), also while that gold is still awaited in a third
	local kept = (tradeCompleted(r) or r.nextTrade and W.PayOnItsWay(r)) and r.moneyBefore or nil
	local rank = RANK[r.state] or 0
	if W.RideActive() and (rank < RANK.ingroup or rank >= RANK.done) then return end
	r.tradeBothAt, r.tradeDoneAt, r.moneyUntil, r.tradeClosedAt, r.tradeComplete, r.tradeCompleteAt = nil, nil, nil, nil, nil, nil
	r.nextTrade = nil
	if not kept then r.noGold, r.handed = nil, nil end
	local who = W.UnitName("npc")
	local t = { r = r, at = now(), who = who }
	if W.Key(who) then t.ours = W.RideTrader(r, who) end
	Mod.trade = t
	if not W.RideActive() then
		-- (2.8.2) the BALLER tip's own trade, after the ride (3.0.0: or a late fare's): only with the driver or the driver's crew, never anyone else
		-- (nor a trade the game does not say who it is with)
		r.moneyBefore = t.ours and money() or nil
		if kept then
			r.nextTrade, r.moneyBefore = r.moneyBefore and "ours" or "other", kept
			waitForGold(r)
		end
		if r == W.ride then persist(r) end -- (a ride the rider already forgot is never saved again)
		return
	end
	if t.ours == false then
		W.Log("mypay.trade", "with-nobody-of-my-ride", W.Key(who))
		r.moneyBefore, r.nextTrade = kept, kept and "other" or nil
		if kept then waitForGold(r) end
		r.stranger = who
		persist(r)
		W.Fire("TRADE_STRANGER", who, r)
		return
	end
	r.stranger = nil
	r.moneyBefore, r.nextTrade = kept or money(), kept and "ours" or nil
	if kept then waitForGold(r) end
	if rank >= RANK.arrived and rank < RANK.paying then
		advance(r, "paying")
	else
		persist(r)
	end
end)

W.On("TRADE_ACCEPT_UPDATE", function(mine, theirs)
	Mod.lookAtTrade()
	local r = payRide()
	if not r then return end
	local both = num(mine) == 1 and num(theirs) == 1
	Mod.lookAtGold(r, both and r.nextTrade ~= "other")
	if both and Mod.othersTrade(r) or r.nextTrade == "other" then return end
	if both then
		Mod.wentThrough()
		r.tradeBothAt = now()
		r.tradeComplete = true
		r.tradeCompleteAt = clock()
		if r == W.ride then persist(r) end
	end
end)

-- 2.9.0 GLOW UP, the rider's side. W.GlowForecast(bars, fare, tip) -> nil when the tip does not count (under W.GLOW.MIN_PCT
-- of the fare, rounded up to a copper, and at least 1 copper), else the driver's tier after it, up (true: a higher tier
-- than before) and baller (true: the tip is W.BALLER_TIP or more). The sums of Drive.Glow (brief section 2) on the bars
-- last heard ("1".."9", "X" or 10 = SUPERNOVA, where a counted ride keeps the tier). A forecast: nothing is sent.
function W.GlowForecast(bars, fare, tip, ballerTip)
	local G = W.GLOW
	fare, tip = tonumber(fare) or 0, tonumber(tip) or 0
	if type(G) ~= "table" or fare <= 0 then return nil end
	if tip < math.max(1, math.ceil(fare * G.MIN_PCT / 100 - 1e-9)) then return nil end
	if bars == "X" then bars = G.MAX else bars = math.max(0, math.min(G.MAX, math.floor(tonumber(bars) or 0))) end
	local was = W.GlowTier(bars)
	local need = tonumber(ballerTip) or W.BALLER_TIP or 50000
	local baller = tip >= need
	local after = bars
	if bars < G.MAX then
		after = bars + (baller and G.BALLER_BARS or 1)
		-- a BALLER tip always lifts at least one whole tier
		if baller and G.TIERS[was + 1] and after < G.TIERS[was + 1] then after = G.TIERS[was + 1] end
		after = math.min(G.MAX, after)
	end
	local tier = W.GlowTier(after)
	return tier, (tier > was) or nil, baller or nil
end

-- W.GlowDriverRow(key) -> the heard row of a driver whose GLOW UP riders see (Wuber W.GLOW.VER or newer, not switched
-- off), else nil: an older driver, field 30 "0" or a row never heard, and every glow piece on the rider's screens is absent.
function W.GlowDriverRow(key)
	local d = key and type(W.drivers) == "table" and W.drivers[key] or nil
	if type(d) ~= "table" or type(W.GLOW) ~= "table" or d.glow == "0" then return nil end
	if not W.VerAtLeast(d.ver, W.GLOW.VER) then return nil end
	return d
end

-- W.GlowForecastFor(key, fare, tip, ballerTip): W.GlowForecast on that driver's bars last heard (nil for a driver with no glow)
function W.GlowForecastFor(key, fare, tip, ballerTip)
	local d = W.GlowDriverRow(key)
	if not d then return nil end
	return W.GlowForecast(d.glow, fare, tip, ballerTip)
end

-- (2.9.0) the ride is paid in full: when its tip counts, r.glow = { tier, up, baller } (saved with the ride, so the Done
-- row outlives a /reload), RIDE_GLOW once, and the moment (FX.OnGlow, Moments; looked up at run time). A ride whose tip
-- does not count changes nothing and nothing is said.
function Mod.rideGlow(r, fare)
	if r.glow or r.crewRide then return end
	local key = str(r.driverKey) or (str(r.driver) and W.Key(r.driver))
	if not key or key == myKey() then return end
	local tier, up, baller = W.GlowForecastFor(key, fare, (num(r.paidSoFar) or 0) - fare, W.BallerTipFor(r))
	if not tier or tier < 1 then return end
	r.glow = { tier = tier, up = up, baller = baller }
	W.Fire("RIDE_GLOW", r)
	local FX = W.FX
	if type(FX) == "table" and type(FX.OnGlow) == "function" then
		W.Safe("glow moment", FX.OnGlow, { side = "rider", tier = tier, up = up, baller = baller }, W.ShowName(str(r.driver) or "?", "driver"))
	end
end

-- The gold of a trade is in, or gone: the purse it saw is forgotten.
local function goldDone(r, m)
	local nextOurs = r.nextTrade == "ours"
	r.moneyBefore, r.moneyUntil, r.tradeClosedAt, r.tradeComplete, r.tradeCompleteAt = nil, nil, nil, nil, nil
	r.nextTrade = nil
	if nextOurs then -- (3.0.0) the trade that opened meanwhile counts from here on
		r.moneyBefore = m
		if tradeCompleted(r) then waitForGold(r) end
	else
		r.handed = nil
	end
end

-- (3.0.0) The crew handed gold back before the summon (r.handed), and it is in the purse: that much less is paid, as in the crew's windows
-- (Drive.Queue, BACK). Once they have landed, or with nothing paid, it is no part of the fare.
local function handedBack(r, m, fare)
	local back, had = r.handed, r.paidSoFar or 0
	r.handed = nil
	if had <= 0 or ENDED[r.state] or (RANK[r.state] or 0) >= RANK.arrived then return false end
	r.paidSoFar = math.max(0, had - back)
	if r.paidSoFar >= fare then r.paid = r.paidSoFar else r.paid, r.paidAt = nil, nil end
	W.Log("mypay.back", r.paid and "the-fare-stays-paid" or "the-fare-is-open-again", r.driverKey, back)
	goldDone(r, m)
	fireRide(r)
	return true
end

-- The purse against the one seen when the trade opened: what went counts toward the fare.
-- Returns whether a payment was counted.
local function countPaid(r)
	local m = money()
	local fare = num(r.price) or 0
	if not r.moneyBefore or not m or (fare <= 0 and not (r.guildRide and r.baller)) then return false end -- (2.8.2: a guild ride's tip)
	local spent = r.moneyBefore - m
	if r.handed and -spent >= r.handed then return handedBack(r, m, fare) end
	if spent <= 0 then return false end
	-- (3.0.0) No gold was in that trade: this was spent on something else. Never when it is all that is open (the fare, then the BALLER
	-- tip): gold for that counts, whatever the game showed. Nor while a trade stands open with gold in it.
	local open = fare - (r.paidSoFar or 0)
	if open <= 0 and r.baller and not r.ballerPaid then open = open + W.BallerTipFor(r) end
	if r.noGold and spent < open and not (Mod.trade and (Mod.trade.put or 0) > 0) then
		r.moneyBefore = m
		return false
	end
	r.noGold = nil
	W.Log("mypay.went", (r.paidSoFar or 0) + spent >= fare and "whole-fare" or "part-of-the-fare", r.driverKey, spent)
	-- (3.0.0) UI.Overpay looks whether that was far too much, with the ride as it stood before. Never more than the game showed in the trade: the
	-- purse may have paid for something else as well (unknown: after a /reload, or with a second trade open already)
	local put = not r.nextTrade and Mod.trade and Mod.trade.r == r and Mod.trade.put or spent
	W.Fire("RIDE_GOLD", r, math.min(spent, put), Mod.goldTo)
	Mod.goldTo = nil
	r.paidSoFar = (r.paidSoFar or 0) + spent
	goldDone(r, m)
	if r.paidSoFar >= fare then
		local late = lateFare(r) -- (3.0.0) the ride was over and not paid: now it is, and its trip counts
		local called = fare > 0 and r.state == "done" and not r.paid and not late -- (3.0.0) the driver called it paid before its gold was gone: this is the fare's trade
		local tipTrade = ENDED[r.state] and not late and not called -- (2.8.2) a second trade after the fare: the tip's own
		r.paid = r.paidSoFar -- (r.paid: paid in full)
		if not tipTrade then r.paidAt = clock() end -- (in full, by a completed trade: restoreRide)
		if r.baller and not r.ballerPaid then
			if r.paidSoFar >= fare + W.BallerTipFor(r) then
				ballerAward(r)
			elseif not tipTrade and not r.ballerTipUntil then
				openTipWindow(r)
			end
		end
		W.Safe("glow forecast", Mod.rideGlow, r, fare) -- (2.9.0) GLOW UP: before the ride is saved below
		if late then
			r.unpaid = nil
			W.CountLateTrip(tripOf(r))
			W.Safe("milestones", W.CheckMilestones)
		end
		if tipTrade or late then
			if r == W.ride then fireRide(r) end -- (a forgotten ride stays forgotten: no "RIDE" for it, here and for a part of its fare)
		elseif called then
			if W.ThankDriver then W.ThankDriver(r) end -- (at "done" no gold had been seen yet)
			if r == W.ride then fireRide(r) end
		elseif (RANK[r.state] or 0) >= RANK.arrived then advance(r, "done") else fireRide(r) end
	elseif r == W.ride then
		fireRide(r) -- part paid: the pay strip shows what is left
	end
	return true
end

local TRADE_FAILS = { "ERR_TRADE_CANCELLED", "ERR_TRADE_BAG_FULL", "ERR_TRADE_TARGET_BAG_FULL", "ERR_TRADE_TOO_FAR",
	"ERR_TRADE_TARGET_DEAD", "ERR_TRADE_MAX_COUNT_EXCEEDED", "ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED",
	"ERR_TRADE_NOT_ON_TAPLIST", "ERR_TRADE_QUEST_ITEM", "ERR_TRADE_SELF", "ERR_TRADE_WRONG_REALM",
	"ERR_TRADE_EQUIPPED_BAG", "ERR_TRADE_GROUND_ITEM", "ERR_TRADE_BOUND_ITEM", "ERR_TRADE_TEMP_ENCHANT_BOUND" }

-- (messageType, message); an older client sends the message alone
local function riderTradeLine(a, b)
	local r = payRide()
	if not r then return end
	local message = str(b) or (type(a) == "string" and str(a)) or nil
	if not message then return end
	local done = rawget(_G, "ERR_TRADE_COMPLETE")
	if (done and message == done) or message == "Trade complete." then
		-- (3.0.0: said after the window has shut, so under a trade that still stands open it is the last word on the one before)
		if Mod.trade and not Mod.trade.over and now() <= (Mod.othersGold or 0) then return end
		if Mod.othersTrade(r) or r.nextTrade == "other" then return end
		Mod.lookAtGold(r, true)
		Mod.wentThrough()
		r.tradeDoneAt = now()
		r.tradeComplete = true
		r.tradeCompleteAt = clock()
		if r == W.ride then persist(r) end
		if r.moneyBefore and r.tradeClosedAt and now() - r.tradeClosedAt <= 5 then
			-- the window closed first: count it now, or when the purse changes (3 s)
			if not countPaid(r) then waitForGold(r) end
		end
		return
	end
	for _, k in ipairs(TRADE_FAILS) do
		local v = rawget(_G, k)
		if type(v) == "string" and v ~= "" and message == v then
			r.tradeBothAt, r.tradeDoneAt, r.tradeComplete, r.tradeCompleteAt = nil, nil, nil, nil
			local t = Mod.trade
			if t and t.back then -- (nothing was handed back in this one after all)
				r.handed = (r.handed or 0) > t.back and r.handed - t.back or nil
				t.back, t.got = nil, nil
			end
			if r.nextTrade and W.PayOnItsWay(r) then
				r.nextTrade = "other" -- (3.0.0) this one did not go through, the one before did: its gold is still awaited
			elseif r.tradeClosedAt or not tradeShown() then r.moneyBefore, r.moneyUntil, r.tradeClosedAt = nil, nil, nil end
			if r == W.ride then persist(r) end
			return
		end
	end
end
W.On("UI_INFO_MESSAGE", riderTradeLine)
W.On("UI_ERROR_MESSAGE", riderTradeLine)

W.On("TRADE_CLOSED", function()
	local t = Mod.trade
	if t then
		t.over = true
		if t.ours == false then Mod.othersGold = now() + 3 end -- (whether it went through is said only after this)
	end
	local r = payRide()
	if not r or not r.moneyBefore or r.nextTrade == "other" then return end
	if tradeCompleted(r) then
		waitForGold(r) -- the purse may change just after the window closes
		countPaid(r)
		return
	end
	if r.tradeClosedAt then return end -- (the game sends TRADE_CLOSED twice)
	local closedAt = now()
	r.tradeClosedAt = closedAt
	W.After(5, function()
		-- no "Trade complete." in 5 s: it didn't go through
		if r.tradeClosedAt == closedAt and not tradeCompleted(r) and not (r.moneyUntil and now() <= r.moneyUntil) then
			W.Log("mypay.trade", "closed-and-not-completed", r.driverKey)
			r.moneyBefore, r.moneyUntil, r.tradeClosedAt, r.tradeComplete, r.tradeCompleteAt = nil, nil, nil, nil, nil
			if r == W.ride then persist(r) end
		end
	end)
end)

W.On("PLAYER_MONEY", function()
	local r = payRide()
	if not r or not r.moneyBefore then return end
	if not (tradeCompleted(r) or (r.moneyUntil and now() <= r.moneyUntil)) then
		-- (3.0.0) the trade before this one was with nobody of the ride, and its gold goes only now: this trade counts from here on
		local t, m = Mod.trade, money()
		if m and t and not t.over and now() <= (Mod.othersGold or 0) and m < r.moneyBefore then
			r.moneyBefore = m
			if r == W.ride then persist(r) end
		end
		return
	end
	countPaid(r)
end)

-- Before "Accept summon": whether the group really stands where
-- the ride goes. The game's own map of each party/raid member (server-side, not the driver's
-- beacon) against the booked place's map (or its zone's). Returns true (someone of the group
-- - the summoner first - is there), false (readable, and nobody is: the screen warns, never
-- blocks), or nil (can't tell: say nothing); then the summoner's (or driver's) map name.
function W.SummonerMapOK(ride)
	ride = ride or W.ride
	if type(ride) ~= "table" or not W.InGroup() then return nil end
	local place = W.ExactPlace and (W.ExactPlace(ride.dest or "") or W.FindPlace(ride.dest or ""))
	if not place or not place.mapID then return nil end
	local okMaps = { [place.mapID] = true }
	local zone = place.zone and W.ExactPlace(place.zone)
	if zone and zone.mapID then okMaps[zone.mapID] = true end
	local CM = C_Map
	if type(CM) ~= "table" or type(CM.GetBestMapForUnit) ~= "function" then return nil end
	-- whose map counts (review 2.2 #7): who the game says cast it (summonedBy, AUD-16), else the beacon's
	-- summoner, else the payee, else the driver (a runner may stand elsewhere: the driver only when none is known)
	local want = {}
	for rank, f in ipairs({ "summonedBy", "summoner", "payee", "driverKey" }) do
		local k = ride[f] and W.Key(ride[f])
		if k and not want[k] then want[k] = rank end
	end
	local me = myKey()
	local readable, anyOk, sumMap, sumRank = false, false, nil, 99
	local function look(unit)
		local k = W.Key(W.UnitName(unit))
		if not k or k == me then return end
		local okM, m = pcall(CM.GetBestMapForUnit, unit)
		m = okM and num(m) or nil
		if not m then return end
		readable = true
		if okMaps[m] then anyOk = true end
		if want[k] and want[k] < sumRank then sumMap, sumRank = m, want[k] end
	end
	for i = 1, 4 do look("party" .. i) end
	for i = 1, 40 do look("raid" .. i) end
	if not readable then return nil end
	local where
	if sumMap and type(CM.GetMapInfo) == "function" then
		local okI, info = pcall(CM.GetMapInfo, sumMap)
		info = okI and plain(info) or nil
		where = type(info) == "table" and str(info.name) or nil
	end
	-- the summoner himself elsewhere: false, even if someone else of the group is there
	if sumMap and not okMaps[sumMap] then return false, where end
	return anyOk, where
end

-- What is left to pay of the fare (copper), and what was paid so far.
function W.FareLeft()
	local r = W.ride
	if not W.RideActive() then return 0, 0 end
	local fare = num(r.price) or 0
	local paid = num(r.paidSoFar) or 0
	return math.max(0, fare - paid), paid
end

-- After a /reload: the ride saved in W.db.ride, if under way and under 10 min old (or paid, failed, within 30 min of paying).
-- A request nobody has accepted yet only within NETK.ASK_MAX_AGE: a later login asks for nothing by itself.
local function restoreRide()
	local s = W.db and W.db.ride
	if type(s) ~= "table" then return end
	if s.owner ~= nil and s.owner ~= myKey() then return end -- another character of this account booked it: it stays theirs
	local age = clock() - (num(s.savedAt) or 0)
	local state = str(s.state)
	local started = num(s.startedAt)
	if state and not ENDED[state] and started and clock() - started > 7200 then
		W.db.ride = nil -- a ride left open for over 2 hours: gone, silently
		return
	end
	local since = clock() - (num(s.paidAt) or -1e9) -- (a paid ride that failed is remembered for 30 min: the gold was given)
	local keep = state ~= nil and rideId(s.id) and str(s.driverKey) and ((ENDED[state] and state ~= "done" and s.paid and since >= 0 and since < 1800)
		or (age >= 0 and age < (state == "requesting" and NETK.ASK_MAX_AGE or NETK.RESTORE_MAX_AGE) and ((RANK[state] ~= nil and state ~= "done") or (state == "done" and not s.rated and not s.unpaid))))
	-- (3.0.0) over and unpaid: the rider is done with it and sees nothing of it, but its fare may still come
	local late = not keep and lateFare(s)
	if not keep and not late then
		W.db.ride = nil
		return
	end
	local r = {}
	for _, k in ipairs(SAVED) do r[k] = s[k] end
	if late then
		tipRide = r
		return
	end
	r.at, r.changed, r.resent, r.addr = now(), now(), r.state ~= "requesting", r.addr or r.driver
	r.restored, r.oldBox = true, r.state == "portal" or nil
	if type(r.mates) ~= "table" or r.mateGap then r.mateGap = true end -- (2.9.23: nobody can say any more who was in the group)
	if (RANK[r.state] or 0) >= RANK.accepted then r.acceptedAt = now() end -- (acceptedAt is not saved: the driver's live G is believed again after a reload)
	W.ride = r
	if r.inviter and r.inviter ~= r.driverKey and not Mod.rideTeam(r, r.inviter) then r.inviter = nil end -- (2.9.6: saved by an older Wuber)
	Mod.oldInvite(r)
	if r.guildRide and landed(r) then guildWait(r) end -- (2.8.2) the guild ride's wait on the pay card starts again
	if r.baller and not r.ballerPaid and num(r.ballerTipUntil) then armTipWindow(r, num(r.ballerTipUntil)) end -- (2.8.2) and the BALLER tip's
	if r.moneyBefore and r.tradeComplete and (not r.paid or r.handed) then
		local completeAge = clock() - (num(r.tradeCompleteAt) or 0)
		if completeAge >= 0 and completeAge <= 120 then
			if not countPaid(r) then waitForGold(r) end
		end
	end
	fireRide(r)
end

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
do
	W.Booking = { ON = true }

	local function stepTimeout(token, id)
		if not booking.active or booking.token ~= token then return end
		local r = W.ride
		if not r or r.id ~= id or r.state ~= "requesting" then return end
		W.SendTo(r.addr, "C", r.id)
		bookingAdvanceOrEnd(r, "timeout", nil)
	end

	-- (2.6.5 review item 1) whether the driver still offers this booking as heard now: open or busy (a busy driver queues
	-- new riders; a paused one is skipped), for the booked place, at or under the rider's cap (the plan was made up to a
	-- minute ago; a later driver may have moved or raised the price since)
	-- (the one reader of the driver table here: Net.DriverList's open list, which already leaves out a told row)
	-- (3.0.0) and only whom the rider can pay; second the least that one of the others costs
	local function openFor(place, cap, busyToo, houseMax)
		if not (W.DriverList and W.DriverList.OpenFor) then return {} end
		local all, far = W.DriverList.OpenFor(place, cap, busyToo, houseMax), {}
		if all[1] and W.AlreadyAt(place) then -- (3.0.0) a rider in that zone already: the drivers who are not beside them
			for _, d in ipairs(all) do if not W.AlreadyAt(d.dest, d) then far[#far + 1] = d end end
		end
		return W.DriverList.WithinPurse(far[1] and far or all)
	end

	-- the same for the booking under way. (3.0.0) One that began with a click on "On the house" (booking.house) asks only the drivers who give
	-- this rider a guild ride at that moment: what anybody else asks for, the rider has not read.
	local function openNow(busyToo)
		local all = openFor(booking.place, booking.maxCopper, busyToo, booking.houseMax)
		if not booking.house then return all end
		local out = {}
		for _, d in ipairs(all) do if W.GuildRideWith(d) then out[#out + 1] = d end end
		return out
	end

	local function pickOf(d)
		return { key = d.key, name = d.name, price = d.price, addr = d.addr or d.name, fav = (W.IsFav and W.IsFav(d.key)) == true,
			quiet = (W.DriverList and W.DriverList.Quiet and W.DriverList.Quiet(d)) or nil, -- (3.0.0) a very low fare: in no headline
			driver = d }
	end

	local function stillOffered(key)
		for _, d in ipairs(openNow(true)) do
			if d.key == key then return true end
		end
		return false
	end

	-- (2.9.6) The drivers of the plan brought nothing: up to three more who are open for the same place now, at or under
	-- the same price limit, each asked once. Nobody more when no other is open, or when nothing at all was heard since the
	-- booking began (then it is this player's own connection).
	local function moreToAsk()
		if booking.index < #booking.list then return true end
		if W.net.heard <= (booking.heardCount or 0) then return false end
		local asked = {}
		for _, e in ipairs(booking.list) do asked[e.key] = true end
		for _, d in ipairs(openNow()) do
			if booking.more >= NETK.BOOK_MAX then break end
			if not asked[d.key] then
				booking.list[#booking.list + 1] = pickOf(d)
				booking.more = booking.more + 1
			end
		end
		return booking.index < #booking.list
	end

	local function askNext(token)
		if not booking.active or booking.token ~= token then return nil end
		while moreToAsk() do
			booking.index = booking.index + 1
			local entry = booking.list[booking.index]
			booking.asking = entry
			W.ride = nil
			local r = stillOffered(entry.key) and W.RequestRide(entry.key, booking.house and 0 or booking.maxCopper) or nil
			if r then
				booking.rideId = r.id
				local myToken, myId = token, r.id
				W.After(NETK.BOOK_STEP, function()
					W.Safe("book step", function() stepTimeout(myToken, myId) end)
				end)
				return r
			end
			booking.movedOn[entry.key] = now()
			booking.declined[#booking.declined + 1] = { key = entry.key, name = entry.name, reason = "gone" }
			booking.declinedKeys[entry.key] = "gone"
		end
		bookingStop("nobody")
		W.ride = nil
		fireRide(nil)
		return nil
	end

	bookingAdvanceOrEnd = function(r, endState, reason)
		if r and r.driverKey then
			booking.movedOn[r.driverKey] = now()
			Mod.turnDown(r.driverKey)
			if endState == "declined" then
				booking.declined[#booking.declined + 1] = { key = r.driverKey, name = r.driver, reason = reason }
				booking.declinedKeys[r.driverKey] = reason
			end
		end
		if moreToAsk() then
			if r then weighRide(r, endState, reason) end -- (the last one is weighed by finish)
			W.ride = nil
			if askNext(booking.token) then return end
			return
		end
		bookingStop("nobody")
		finish(r, endState, reason)
	end

	-- houseMax (3.0.0): the limit for the usual fare of who gives this rider the ride on the house (DL.OpenFor); nobody pays it. A yes
	-- of theirs at a fare over maxCopper is not taken either (heardAccept).
	function W.Booking.Plan(place, maxCopper, houseMax)
		local cap = maxCopper ~= nil and num(maxCopper) or nil
		local all, need = openFor(place, cap, nil, houseMax)
		local picks = {}
		local limit = math.min(#all, NETK.BOOK_MAX)
		for i = 1, limit do
			picks[i] = pickOf(all[i])
		end
		return { place = place, maxCopper = cap, drivers = picks, count = #all, need = need }
	end

	-- (3.0.0) the drivers of a booking on the house: the one the button named (by whom the click's whisper went), then the others there
	local function houseList(first)
		local list = {}
		for _, d in ipairs(openNow(true)) do if d.key == first then list[1] = pickOf(d) end end
		for _, d in ipairs(openNow()) do
			if d.key ~= first and #list < NETK.BOOK_MAX then list[#list + 1] = pickOf(d) end
		end
		return list
	end

	-- house (3.0.0): the driver whom a button "On the house" named; then no fare and no limit counts (openNow)
	function W.Booking.Start(place, maxCopper, house, houseMax)
		if W.net and W.net.cantSend or W.ListenOnly() then return nil, "nonet" end
		if W.RideActive() or booking.active then return nil, "active" end
		local here = W.AlreadyAt(place, true)
		if here then return nil, "here", here end
		local plan = W.Booking.Plan(place, maxCopper, houseMax)
		booking.place, booking.houseMax = place, houseMax
		booking.maxCopper = plan.maxCopper
		booking.house = house ~= nil
		booking.list = house and houseList(house) or plan.drivers
		booking.index, booking.more, booking.heardCount = 0, 0, W.net.heard
		booking.asking = nil
		booking.declined = {}
		booking.declinedKeys = {}
		booking.movedOn = {}
		booking.accepted = nil
		booking.lateInvite = false
		booking.rideId = nil
		if #booking.list == 0 then
			bookingStop("nobody")
			return nil, plan.need and not booking.house and "purse" or "nobody"
		end
		booking.active = true
		booking.status = "asking"
		booking.token = booking.token + 1
		local r = askNext(booking.token)
		if not r then return nil, "nobody" end
		return r
	end

	function W.Booking.Cancel()
		local was = booking.active or W.RideActive()
		if W.RideActive() then W.CancelRide() end
		if booking.active then bookingStop("cancelled") end
		return was
	end

	function W.Booking.State()
		return {
			active = booking.active,
			place = booking.place,
			maxCopper = booking.maxCopper,
			list = booking.list,
			asking = booking.asking,
			declined = booking.declined,
			accepted = booking.accepted,
			lateInvite = booking.lateInvite,
			status = booking.status,
		}
	end
end

Mod.heardAccept, Mod.heardDecline, Mod.heardQueue, Mod.heardStage, Mod.restoreRide = heardAccept, heardDecline, heardQueue, heardStage, restoreRide
