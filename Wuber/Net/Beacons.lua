-- Module: Net.Beacons
-- Purpose: D/X/Q both ways: drivers heard by riders (heardBeacon, W.DriversSorted,
--   W.Prominence, W.Ping) and the driver side (provider/engine, W.SendBeacon, the
--   whisper push to riders, Q answers, W.SetDriving).
-- API: W.hiddenDrivers, W.ExpireDrivers, W.HiddenByMe, W.IsHidden, W.HeardDriver, W.DriversChanged, W.DriversSorted,
--   W.OwnWordFirst, W.LowerFare, W.OwnWordRows, W.RowStanding (2.9.6: a driver's own word counts before others'),
--   W.VigStanding, W.PickBefore (2.9.8: who goes before the price is compared),
--   NETK.{PLACE_FAR,PLACE_ZONE,PLACE_WINDOW,PLACE_RETURNS,PLACE_SETTLE,PLACE_MOVES,PLACE_NAMES} (2.9.9: a driver stays at one place),
--   W.EvenNumber, W.TieRank (2.9.6: who comes first at one price), W.OrderPrice (2.9.6: a lowered price settles before it
--   counts for the order),
--   W.Prominence, CX.ping, W.Ping, W.provider, W.engine, W.DriverImpl, W.SetEngine,
--   W.SetLocalDriver, W.Provider, W.DriverBeacon, W.BeaconFor, W.PriceOk, W.RealmHere,
--   W.CleanRealm, CX.isolated, CX.beacon, CX.found, W.SendBeacon, W.RiderBooked,
--   W.SetDriving, W.ChannelTestD (Net.Channels' test of a name: her unchanged D there),
--   W.RealmClaimTag, W.HeardRealmClaim, W.RealmClaims, W.ResetRealmClaims (2.9.0: realm type learned from other players, D field 32, Q field 9),
--   W.GlowTier, W.GlowOf (2.9.0 GLOW UP: a driver's tier as heard),
--   W.Unchecked, NETK.{REACH_AGAIN,REACH_SETTLE,REACH_SILENT,REACH_SAVED}, Mod.bounced, Mod.reached, Mod.restoreReach (2.9.14: whom my whispers get to),
--   Mod.list, Mod.waiting, Mod.waitsFor, Mod.takenBack, W.AskingDrivers, NETK.{REACH_GATE,REACH_HOLD,REACH_MOSTLY,REACH_TOLD,REACH_OPEN,REACH_QUEUE} (2.9.15: the one way onto the list), Mod.toldFirst, NETK.REACH_FIRST (2.9.21), Mod.checking (3.0.0), Mod.tooLow (3.0.1),
--   Mod.answeredClosed, Mod.sayClosed (3.0.3: "closed" as the answer to a request, heard and said), Mod.turnSigns (3.0.3), NETK.PAUSE_GAP,
--   W.InMyGuild, W.GuildRideWith (2.8.2: "Guild rides on the house", D field 31), NETK.{PRICE_SETTLE,PRICE_SLIP,PRICE_KEEP,RIDER_KEEP,PUSH_MAX,REPLY_QUIET,REPLY_CAP,STAGGER_MAX,BOOKED_FOR,DRIVER_TTL_WHISPER,PRICE_GRACE_WHISPER}
-- Internals: glowRow, otherType, askerBooked, beaconFor, chanFlag, dangerLevel, heardBeacon, heardPing, heardWhisperPing, impl, tickBeacon,
--   tickPass (the passphrase flag to whisper riders riding with us), whisperBeacon; hook slots noteOnline (set by Net.Favourites), noteDirectory (Net.Discovery),
--   noteWire (our D field 23, the driver's note) and noteHeard (field 23 of a heard D), both set by Net.DriverList; noteFull (set here: the note was left out, D too long),
--   Mod.Riding, Mod.OwnEcho, Mod.LastSaid, Mod.SpeakOn, Mod.RidesHere, Mod.RidesElsewhere, Mod.HereFor,
--   Mod.MayBeHere, Mod.HeardHere (2.9.9: for Drive.AutoReply and Net.Inbox);
--   noteInvite (nothing sets it since round 12, when community invites were forbidden; still
--   called when set), turnTable (2.6.5: the table of a table question, set by the list build; turnAnswer sends it);
--   priceHeard (2.9.6: a driver's own price goes into her record: called here, and for her own row in her own table);
--   standHeard (2.9.9: the same two callers: whether the driver keeps to one place; d.saidState is the state as said, on a row
--   shown as paused for it: every message to others reads that one), noteStand (tests: a place alone);
--   sentD, anyMarked (set by Net.Vig, 2.9.6: my D went to the channel; some driver is left out of the lists);
--   firstOwed (2.9.15, for Net.Vig: whether a rider without a row of mine waits for an answer);
--   scaleHold, scaleEvery, scaleWire, scaleHeard (set by Net.ChannelScale, 2.6.5: the LIVE channel's bounded traffic,
--   D field 27); scaleThere, scaleClosed, scaleNews, scalePass, scaleRead (the same, 2.9.11: both channel names, D field 35;
--   it calls dThere, dSoon)
-- Uses: Net.Base, Net.Community, Net.Transport
-- Later: Net.Counts (W.CountBelieved: D field 22), Net.Vig (fit: a D that takes a row), Net.DriverList (W.DriverList.Quiet), FX.Emblem (W.EmblemHeard: beacon D field 20, W.EmblemFlag: our D field 20 and Q field 2), Net.Channels (dirty, room,
--   dirtySent: a dropped D goes once when one would pass)
-- Events: listens On PLAYER_GUILD_UPDATE, On GUILD_ROSTER_UPDATE (W.GuildRideWith's kept answers), Listen SETTINGS
--   ("ruleset": the realm type was picked); fires ADVERT,
--   DRIVERS, ENGINE, SETTINGS; sets Net.Base.onJoined
-- Standalone: no
-- Test: tests/net/beacons_test.lua, tests/v299/one_place_test.lua
-- From: Net.lua 1174-1829 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Drivers (what a rider hears)
---------------------------------------------------------------------------

local _, W = ...
local Mod = W.Module("Net.Beacons", { "Net.Base", "Net.Community", "Net.Transport" })
local BaseMod = W.Mod("Net.Base")
local CommunityMod = W.Mod("Net.Community")
local TransportMod = W.Mod("Net.Transport")
local NETK, STATES, call, clamp, fb = BaseMod.NETK, BaseMod.STATES, BaseMod.call, BaseMod.clamp, BaseMod.fb
local localInt, netInt, now, rememberSeen = BaseMod.localInt, BaseMod.netInt, BaseMod.now, BaseMod.rememberSeen
local CX, comm = CommunityMod.CX, CommunityMod.comm
local whisperKind = TransportMod.whisperKind
local plain, str, num = W.Plain, W.Str, W.Num
local qArgs

W.hiddenDrivers = W.hiddenDrivers or {} -- beacons of hidden drivers (shown again at once if unhidden)

NETK.DRIVER_TTL_WHISPER = 660 -- whisper/guild/group drivers stay listed past one closed-window round (600 s) plus jitter
NETK.PRICE_GRACE_WHISPER = 360 -- how long a whispered price counts; not tied to how long a driver is listed
NETK.REACH_PING_GAP = 1800 -- 1-per-30m reachability ping whisper for channel drivers nothing vouches for (Reach, below)

local function driverTTL(d)
	return (d and d.via ~= nil and d.via ~= "CHANNEL") and NETK.DRIVER_TTL_WHISPER or NETK.DRIVER_TTL
end

-- Drops drivers not heard from for 150 s (and 660 s since whisperAt when heard by whisper). Fires "DRIVERS" if any went.
function W.ExpireDrivers()
	if W.RINGS_ON then return W.Mod("Net.Rings").expire() end -- rings
	local t, gone = now(), false
	for key, d in pairs(W.drivers) do
		if t - (d.heard or 0) > NETK.DRIVER_TTL and (d.whisperAt == nil or t - d.whisperAt > NETK.DRIVER_TTL_WHISPER) then
			W.drivers[key] = nil
			if W.FindLog then W.FindLog.Dropped(key) end
			gone = true
		end
	end
	for key, d in pairs(W.hiddenDrivers) do
		if t - (d.heard or 0) > NETK.DRIVER_TTL and (d.whisperAt == nil or t - d.whisperAt > NETK.DRIVER_TTL_WHISPER) then W.hiddenDrivers[key] = nil end
	end
	if gone then W.Fire("DRIVERS") end
	return gone
end

-- Whether the player hid this driver ("Hide this driver" on the card's menu).
function W.HiddenByMe(key)
	local h = W.db and W.db.hidden
	if type(h) ~= "table" or next(h) == nil then return false end -- (the usual: asked for every row of every list)
	key = W.Key(key)
	return key ~= nil and h[key] == true
end

-- (3.0.1) The lowest fare is W.MIN_PRICE for everybody: whether this row asks less. Never in WUBER HOUR, which has a lower fare of
-- its own. A row known from others' tables carries no mark of that hour: then the hour's price in that hour says enough.
function Mod.tooLow(d)
	local price = tonumber(d.price)
	if not price or price <= 0 or price >= W.MIN_PRICE or d.wuberHour == true then return false end
	return not (d.told and price <= W.WUBER_HOUR_PRICE and W.WuberHourHeard())
end
-- The same for a driver by key (d: their row, when it is not on the list yet). Not the driver of my ride: it goes on until it is cleared.
local function cheap(key, d)
	d = d or key and (W.drivers[key] or W.hiddenDrivers[key])
	if type(d) ~= "table" or not Mod.tooLow(d) then return false end
	local r = W.ride
	return not (type(r) == "table" and W.Key(r.driverKey) == key)
end

-- Whether this driver is not offered to the player: hidden by them, (3.0.1) a fare under the lowest one, or left out because their D
-- fits no version (Net.Vig fit). Every list, pin, card and suggestion asks this; what is no offer (a crew, a clicker, a rider) asks W.HiddenByMe.
function W.IsHidden(key)
	if W.HiddenByMe(key) then return true end
	key = W.Key(key)
	return cheap(key) or Mod.anyMarked == true and W.VigHides(key) == true
end

-- The row of a driver heard now, offered to me or not.
function W.HeardDriver(key)
	return key and (W.drivers[key] or W.hiddenDrivers[key]) or nil
end
local ownIsHidden = W.IsHidden
-- (speed) true when some driver may be hidden; false only when W.IsHidden is this file's own and nobody is in the list,
-- so the per-driver lookups can be skipped (a replaced W.IsHidden is always asked)
local function maybeHidden()
	if W.IsHidden ~= ownIsHidden or Mod.anyMarked then return true end
	local h = W.db and W.db.hidden
	return type(h) == "table" and next(h) ~= nil
end

-- "DRIVERS" once for a burst of beacons: 80 beacons in 2 s make
-- one map / list / nameplate pass, not 80. A tenth of a second later.
-- (2.6.5) Mod.firstSoon (a hook slot, set by UI.Window): true while the open window's list is empty and a driver has just
-- been listed. That first driver is told at the next frame instead: she is what the rider is waiting for, and there is no
-- burst to gather yet. Everything after her is gathered as before.
local driversSoon = false
function W.DriversChanged()
	if driversSoon then return end
	driversSoon = true
	local first, soon = Mod.firstSoon, false
	if first then
		local ok, yes = pcall(first)
		soon = ok and yes == true
	end
	W.After(soon and 0 or 0.1, function()
		driversSoon = false
		W.Fire("DRIVERS")
	end)
end

-- (2.9.6) A lowered price settles before it counts for the order. For the ORDER alone a driver stands at the highest price
-- heard from them in the last NETK.PRICE_SETTLE s: a lower one counts once that has passed, a raise at once. What is shown,
-- asked for, agreed and paid, and every price limit of the rider, is the present price (d.price) as ever. Every sort and every
-- pick by price asks W.OrderPrice; d.orderPrice is on a row only while it stands higher than its price.
-- What counts is a driver's own word to this client (a beacon, their own row in their own table: priceHeard), never what
-- another says of them. Nothing is saved, sent or asked for: a client that has just logged in knows no older price.
--   another place   the first change of place in PRICE_SETTLE s starts anew there: a driver who has travelled may have
--                   another price at once. A second change within that time: everything heard counts again, at any place.
--   a slip          a price up to PRICE_SLIP s old that is lowered again is forgotten, when the price had been steady before
--                   it (or nobody knew them here before): what was heard before the slip still counts.
--   WUBER HOUR      while a row wears the mark it has a record of its own (fb.hourPrices) that starts at the hour's price, or
--                   below when they already stood lower; the usual record waits as it was, so the hour leaves no trace.
--   the community   its channel crosses worlds, where somebody else may have the name: what is heard there changes no record of
--                   a driver heard here, and their first word here starts one anew.
-- A record: price, place, since (when that price came), calm (steady before it), changed, hop, free (what ended by then does
-- not count), at (last heard: the record goes PRICE_KEEP s after it, Net.Discovery), and from 1 on the older prices, oldest
-- first ({ price, from, till }), those of one minute as one: never more than about a dozen.
NETK.PRICE_SETTLE = 600
NETK.PRICE_SLIP = 60
NETK.PRICE_KEEP = 720 -- (longer than any row stays listed without a word from its driver)
fb.prices, fb.hourPrices = {}, {}

-- The price a record stands at, and when that changes by time alone (nil: it does not).
local function standsAt(r, t)
	local top, till = r.price, nil
	for i = 1, #r do
		local e = r[i]
		if e.price > top and t - e.till < NETK.PRICE_SETTLE and not (r.free and e.till <= r.free) then top, till = e.price, e.till end
	end
	return top, till and till + NETK.PRICE_SETTLE
end

local function recordOf(book, key, t)
	local r = book[key]
	if r and t - r.at > NETK.PRICE_KEEP then book[key], r = nil, nil end
	return r
end

-- A price heard now goes into the record.
local function sayPrice(r, price, place, t)
	local moved = place ~= r.place and not W.SamePlace(place, r.place)
	local fresh = moved and not (r.hop and t - r.hop < NETK.PRICE_SETTLE)
	if price ~= r.price or fresh then
		if not (price < r.price and not moved and r.calm and t - r.since <= NETK.PRICE_SLIP) then
			local last = r[#r]
			if last and t - last.from < 60 and not (r.free and last.from <= r.free) then
				last.price, last.till = math.max(last.price, r.price), t
			else
				while r[1] and t - r[1].till >= NETK.PRICE_SETTLE do table.remove(r, 1) end
				r[#r + 1] = { price = r.price, from = t, till = t }
			end
		end
		r.calm = fresh or not (r.changed and t - r.changed < NETK.PRICE_SETTLE)
		if price ~= r.price then r.changed = t end
		r.price, r.since = price, t
	end
	if moved then r.hop, r.free = t, fresh and t or nil end
	r.place, r.at = place, t
end

-- The book this row goes by now: the hour's while it wears the mark, at a price of the hour.
local function bookOf(d)
	return d.wuberHour == true and (d.price or 0) <= W.WUBER_HOUR_PRICE and fb.hourPrices or fb.prices
end

-- Writes d.orderPrice anew: whether it changed, and when it will by time alone (nil: not).
local function settle(d, t)
	local r = recordOf(bookOf(d), d.key, t)
	local was, top, at = d.orderPrice, nil, nil
	if r then top, at = standsAt(r, t) end
	d.orderPrice = top and top > (d.price or 0) and top or nil
	return d.orderPrice ~= was, at
end

-- One timer, set for the moment the next row moves: the lists are told once then, and never in between.
local priceDue, priceGen = nil, 0
local function priceLook(at)
	if priceDue and priceDue <= at then return end
	priceDue, priceGen = at, priceGen + 1
	local gen = priceGen
	W.After(math.max(1, at - now() + 0.1), function()
		if gen ~= priceGen then return end
		priceDue = nil
		local t, moved, soonest = now(), false, nil
		for _, rows in ipairs({ W.drivers, W.hiddenDrivers }) do
			for _, d in pairs(rows) do
				if d.orderPrice then
					local changed, later = settle(d, t)
					if changed and rows == W.drivers then moved = true end
					if later and not (soonest and soonest <= later) then soonest = later end
				end
			end
		end
		if soonest then priceLook(soonest) end
		if moved then W.DriversChanged() end
	end)
end

-- The driver of this row has just said d.price themselves (d.dest and d.wuberHour as they are now).
function Mod.priceHeard(d, viaComm)
	local t, book = now(), bookOf(d)
	local usual, r = recordOf(fb.prices, d.key, t), recordOf(book, d.key, t)
	if not viaComm then -- (their first word here itself: nothing from the community counts)
		if usual and usual.comm then usual = nil end
		if r and r.comm then r = nil end
	end
	if not r then
		local before = book == fb.hourPrices and usual or nil -- (the mark is new: where they stood until now, at most the hour's price)
		local from = before and math.max(d.price, math.min(W.WUBER_HOUR_PRICE, (standsAt(before, t)))) or d.price
		r = { price = from, place = d.dest, since = t, at = t, calm = not before, comm = viaComm or nil }
		book[d.key] = r
	end
	if r.comm or not viaComm then
		sayPrice(r, d.price, d.dest, t)
		if usual then usual.at = t end -- (in the hour the usual record waits)
	end
	local _, at = settle(d, t)
	if at then priceLook(at) end
end

-- The price a driver stands at in every order and pick: the present one, or the higher one it still settles from. Takes the
-- driver's table, or a screen's view of it (raw).
function W.OrderPrice(d)
	local row = type(d.raw) == "table" and d.raw or d
	local price, order = W.Num(d.price) or 0, row.orderPrice
	return order and order > price and order or price
end
local function orderPrice(d) -- (the same for a row, in the sorts)
	local price, order = d.price or 0, d.orderPrice
	return order and order > price and order or price
end

-- (2.9.9) A driver stays at one place. One who goes back and forth among places far apart, again and again within half an hour,
-- is shown as paused (so not offered, and at the end of the list) until they have stayed at one of them for PLACE_SETTLE s.
-- What counts is only the driver's own "open" to this client, kept under the sender the game names: never what another says of
-- them, never the community's channel, which crosses worlds. Nothing is saved, sent or asked for.
--   a move     from one place to another with at least PLACE_FAR yards of land between them, or on another continent. A zone counts
--              with all its land, so a border, an entrance beside its zone and two names of one spot are no move. Neither is a
--              place that cannot be put on the map.
--   a return   a move to a place these moves have named before (the same known place, by any of its names), PLACE_WINDOW s back at
--              most. Moving on is none, however far or often, nor is a place that only lies near an earlier one.
--   a round    trips from one place and back to it are a driver with a base, and a crew at three places is on the list at the first
--              one that is open just now (Drive/Net.lua). So whichever one place is left out, PLACE_RETURNS returns must be left,
--              between more than one pair of places. That takes four places and nine moves in half an hour; fewer never do.
-- The driver of my own ride and a favourite stand as they say. The record of a sender: dest, named (its
-- place), spot (where this stay began), node (the same among the moves: places near each other are one, so that a base stays one),
-- at (last heard), movedAt, roams (shown as paused), and from 1 on the moves, oldest first: { t, from, to (nodes), left, named (places) }.
NETK.PLACE_FAR = 3500
NETK.PLACE_ZONE = 3000 -- how far a zone reaches whose map is not known here
NETK.PLACE_WINDOW = 1800
NETK.PLACE_RETURNS = 3
NETK.PLACE_SETTLE = 900
NETK.PLACE_MOVES = 24 -- moves kept of one driver
NETK.PLACE_NAMES = 300 -- drivers kept
fb.stands = {}

-- Where a known place is: { continent, x, y, how far it reaches }, or nil. Kept once known.
local spots = {}
local function spotOf(name)
	local p = W.ExactPlace(name or "")
	if not p or spots[p] then return p and spots[p] end
	local reach, cont, x, y = 0, W.PlaceWorld(p)
	if p.kind == "zone" then
		local _, cx, cy = W.WorldPos(p.mapID, 0, 0)
		reach = cont and cx and math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2) or NETK.PLACE_ZONE
		if not cont then -- (a zone whose map this client does not give: one of its towns says where it is)
			for _, town in ipairs(W.PLACES) do
				if town.zone == p.name and not cont then cont, x, y = W.PlaceWorld(town) end
			end
		end
	end
	if cont then spots[p] = { cont, x, y, reach } end
	return spots[p]
end
local function farApart(a, b)
	return a[1] ~= b[1] or math.sqrt((a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) - a[4] - b[4] >= NETK.PLACE_FAR
end

-- Whether these moves are a round: whichever one place is taken for the base, PLACE_RETURNS returns do not touch it, and not all of
-- them between the same two places. (Judged by the moves kept alone: an earlier stay no longer among them makes nothing a return.)
local function isRound(r)
	local nodes, named, backs = { [r[1].from] = true }, {}, {}
	for _, m in ipairs(r) do
		named[m.left] = true
		if named[m.named] then backs[#backs + 1] = m end
		named[m.named], nodes[m.to] = true, true
	end
	for base in pairs(nodes) do
		local n, one, other = 0, nil, false
		for _, m in ipairs(backs) do
			if m.from ~= base and m.to ~= base then
				n, one = n + 1, one or m
				other = other or not (m.from == one.from and m.to == one.to or m.from == one.to and m.to == one.from)
			end
		end
		if n < NETK.PLACE_RETURNS or not other then return false end
	end
	return true
end

-- This sender is open at dest now. Returns their record (nil: none yet).
function Mod.noteStand(addr, dest, t)
	local r = fb.stands[addr]
	if r then r.at = t end
	local spot = not (r and r.dest == dest) and spotOf(dest)
	if not spot then return r end
	if not r then
		local n, oldest = 0, nil
		for k, o in pairs(fb.stands) do
			if t - o.at >= NETK.PLACE_WINDOW then
				fb.stands[k] = nil
			else
				n = n + 1
				if not oldest or o.at < fb.stands[oldest].at then oldest = k end
			end
		end
		if n >= NETK.PLACE_NAMES then fb.stands[oldest] = nil end
		r = { dest = dest, named = spot, spot = spot, node = spot, at = t }
		fb.stands[addr] = r
		return r
	end
	local left = r.named
	r.dest, r.named = dest, spot
	if not farApart(r.spot, spot) then return r end
	while r[1] and (t - r[1].t >= NETK.PLACE_WINDOW or #r >= NETK.PLACE_MOVES) do table.remove(r, 1) end
	if not r[1] then r.roams = nil end -- (no move for as long as moves count: nothing is left of it)
	local node
	for i = #r, 1, -1 do
		node = node or not farApart(r[i].from, spot) and r[i].from or not farApart(r[i].to, spot) and r[i].to or nil
	end
	r[#r + 1] = { t = t, from = r.node, to = node or spot, left = left, named = spot }
	r.spot, r.node, r.movedAt = spot, node or spot, t
	if isRound(r) then r.roams = true end
	return r
end

-- The driver of this row has just spoken themselves (d.state as they said it).
function Mod.standHeard(d, viaComm)
	d.saidState = nil
	local t = now()
	local addr = (d.addr or d.key):lower():gsub("[%s%-]+", "-") -- (one sender, also when the game writes a space as a "-")
	local r = fb.stands[addr]
	if d.state == "open" and not viaComm then r = Mod.noteStand(addr, d.dest, t) end
	if r and r.roams and t - r.movedAt >= NETK.PLACE_SETTLE then -- (they stayed: it starts from nothing)
		for i = #r, 1, -1 do r[i] = nil end
		r.roams = nil
	end
	if not (r and r.roams) or d.state == "paused" or W.IsFav(d.key) then return end
	if type(W.ride) == "table" and W.ride.driverKey == d.key then return end -- (my ride goes on as it is until it is cleared)
	d.saidState, d.state = d.state, "paused"
end

-- D: dest, mapID, x, y, price, service, state, team, seats, faction, ver, badge, queue
-- A driver table: { key, name, addr, dest (the name to show: a known place, the driver's
-- map name, the place at its position, or "Unknown"), destWire (the beaconed text, used in
-- R), destOk (destWire passed the whitelist: whisper it as is), mapID, x, y, price,
-- service (anti-spam filtered), serviceRefused, state, team, seats, faction, ver, badge
-- ("" none), queue (nil if not sent), creator (W.CREATOR, checked locally), proto, heard,
-- danger (2.3.0 field 18: 0, 1 enemy players seen, 2 a fight), dangerAt (GetTime() of it),
-- dangerSecs (how long before the beacon, as sent), avgSummon (2.3.4 field 21: the driver's average
-- summon in whole seconds, 20..900, or nil), rank (2.4 field 22: verified summons, 1..99999, or nil) }
-- via: "CHANNEL", or "WHISPER" (the whisper fallback: the driver answering our Q, or telling
-- us of a change). Field 14 (whisper fallback): "1" when the driver hears others on the channel.
-- 2.7.2 (Item 18): 1-letter wire code for W.Ruleset() in D field 29 (<= 2 bytes on the wire).
local RULESET_TO_CODE = {
	["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D", ["EU-HC"] = "E",
	["US-PvE"] = "F", ["US-PvP"] = "G", ["US-RP"] = "H", ["US-RPPvP"] = "I", ["US-HC"] = "J",
}
local CODE_TO_RULESET = {}
for rs, code in pairs(RULESET_TO_CODE) do CODE_TO_RULESET[code] = rs end

-- 2.8.2: learning the realm type from other Wuber players. A client whose own realm type is known (W.RulesetSure: the
-- game named it, the player picked it, or the founders' list holds the server; never a guess) adds "<code><server id>"
-- to its D (field 32; 30 is GLOW UP's, 31 the guild flag) and Q (field 9), as "B6939"; older clients read no such field. A client with no known type keeps,
-- for its own server id only, each other player's latest claim this session (never from the community channel, which
-- crosses worlds); once one type has CLAIM_NEED players and more than twice the players of any other, it is saved as
-- that server's heard type (W.db.serverRulesetHeard, a guess in W.Ruleset: never sent on, never above the player's own
-- pick). Returns the tag, or nil. (2.9.8) A client whose type is the player's own pick listens too: W.RulesetDoubt.
local CLAIM_NEED, CLAIM_MAX = 3, 200
local claims = { n = 0, by = {}, server = nil, at = {}, addr = {} }
function W.RealmClaimTag()
	local rs = type(W.RulesetSure) == "function" and W.RulesetSure() or nil
	local id = rs and type(W.ServerId) == "function" and W.ServerId() or nil
	local code = rs and RULESET_TO_CODE[rs]
	if not (code and id and id > 0 and id < 10000000) then return nil end
	return code .. string.format("%d", id)
end

function W.HeardRealmClaim(key, tag, addr)
	if type(key) ~= "string" or type(tag) ~= "string" or #tag > 9 then return false end
	local code, sid = tag:match("^(%u)(%d+)$")
	local rs, id = code and CODE_TO_RULESET[code], tonumber(sid)
	local mine = W.ServerId()
	if not (rs and id and mine and id == mine) then return false end
	local from = W.RulesetSource()
	local picked = from == "chosen"
	if from == "named" or from == "founders" or from == "servers" or from == "memory" then return false end -- (known here already: nothing to learn)
	if claims.server ~= mine then W.ResetRealmClaims() claims.server = mine end
	if claims.by[key] == nil then
		if claims.n >= CLAIM_MAX then return false end
		claims.n = claims.n + 1
	end
	claims.by[key], claims.at[key], claims.addr[key] = rs, now(), addr
	if picked then Mod.typeHeal(key) end
	local count = {}
	for _, v in pairs(claims.by) do count[v] = (count[v] or 0) + 1 end
	local top, topN, second = nil, 0, 0
	for v, c in pairs(count) do
		if c > topN or (c == topN and top and v < top) then
			if top then second = math.max(second, topN) end
			top, topN = v, c
		else
			second = math.max(second, c)
		end
	end
	if not top or topN < CLAIM_NEED or topN <= 2 * second then return false end
	local d0 = W.db
	if type(d0) ~= "table" then return false end
	if type(d0.serverRulesetHeard) ~= "table" then d0.serverRulesetHeard = {} end
	if d0.serverRulesetHeard[mine] == top then return false end
	local doubt = W.RulesetDoubt()
	d0.serverRulesetHeard[mine] = top
	if picked and W.RulesetDoubt() == doubt then return true end -- (they say what I picked: nothing changes)
	W.Fire("SETTINGS", "ruleset")
	W.Fire("DRIVERS")
	return true
end

-- Tests: what this session heard ({ [key] = ruleset }), and a fresh start.
function W.RealmClaims() return claims.by end
function W.ResetRealmClaims() claims.n, claims.by, claims.server, claims.at, claims.addr = 0, {}, nil, {}, {} end

-- (2.9.8) Whether my picked type stays out of a D because players of this very server say another one: their Wuber (every
-- version since 2.7.2) would leave me out for it, though one server has one type and one of us tapped wrong. to: the key of the
-- player it is whispered to, "" on this server's own channel: held back while more say another type than mine, and from
-- somebody who said another one in any case (most table questions tell no type, so a rider's own word is often not known).
-- nil: the community's channel, which crosses worlds: the type goes out unless W.RulesetDoubt holds it back everywhere.
local function typeHeldBack(to)
	if to == nil or claims.n == 0 or claims.server ~= W.ServerId() or W.RulesetSource() ~= "chosen" then return false end
	local mine = W.Ruleset()
	if claims.by[to] ~= nil and claims.by[to] ~= mine then return true end
	local same, other = 0, 0
	for _, rs in pairs(claims.by) do
		if rs == mine then same = same + 1 else other = other + 1 end
	end
	return other > same
end

-- Whether a claim (D field 32) names the server I play on.
local function fromMyServer(tag)
	local id = type(tag) == "string" and #tag <= 9 and tonumber(tag:match("^%u(%d+)$")) or nil
	return id ~= nil and id == W.ServerId()
end

-- (2.9.24) The realm type a claim names (nil: none, or one from my own server, where one of us picked the wrong type), and whether
-- it is another one than mine, which I must know. For the messages other than a D.
function Mod.claimType(tag)
	local code = type(tag) == "string" and #tag <= 9 and tag:match("^(%u)%d+$")
	if not code or fromMyServer(tag) then return nil, false end
	local theirs, ours = CODE_TO_RULESET[code], W.RulesetSure()
	return theirs, theirs ~= nil and ours ~= nil and theirs ~= ours
end
function Mod.fromMyServer(tag) return fromMyServer(tag) end

local function unlist(key)
	if W.drivers[key] then
		W.drivers[key] = nil
		W.Fire("DRIVERS")
	end
end

-- A driver whose own word names another realm type than mine (known, never a guess): no driver for us.
fb.saidOther = {} -- key -> { at, type }: left out for the type they said (fb.rejected[key] is that at)
local function otherType(key, theirs)
	fb.rejected[key] = now()
	W.LogState("driver.left-out", "other-server-type", key, theirs, "out:" .. key)
	fb.saidOther[key] = { at = fb.rejected[key], type = theirs }
	W.hiddenDrivers[key] = nil
	local saved = W.db and W.db.seenDrivers and W.db.seenDrivers[key]
	if saved then saved.ruleset, saved.heardOn = theirs, nil end -- (heard before: W.SeenHere now leaves it out)
	unlist(key)
end
-- (3.0.0) The realm type a D names: its letter (field 29), else its realm's name; the second result: whether by the letter.
local function typeOf(f)
	local raw = W.Str(f[29])
	local wire = raw and (CODE_TO_RULESET[raw] or W.RulesetOf(raw)) or nil
	return wire or W.RulesetOf(W.CleanRealm(f[15])), wire ~= nil
end
-- (3.0.0) A channel names a player without their server, and two servers may each have one of that name. Whether a D that would
-- take a listed driver off is the other one's: nobody changes faction, Wuber sends no fare below the lowest, and a driver of
-- another realm type on a realm of another name than the row's is somebody else. The row stays, by the listed driver's own word.
function Mod.namesake(key, f)
	local d = W.drivers[key] or W.hiddenDrivers[key]
	if not d or d.told then return false end
	local mine = W.Faction()
	if d.faction and d.faction == mine and (f[10] == "H" or f[10] == "A") and f[10] ~= mine then return true end
	if netInt(f[5], 0, NETK.MAX_PRICE, 0) < W.MIN_PRICE_HEARD then return true end
	local ours, realm = W.RulesetSure(), W.CleanRealm(f[15])
	local theirs = typeOf(f)
	return ours ~= nil and ours ~= "" and theirs ~= nil and theirs ~= ours and d.saidType == ours
		and d.realm ~= nil and realm ~= "" and realm ~= d.realm and not fromMyServer(f[32])
end
-- (3.0.0) A name left out for what a D of it said (fb.saidWrong: faction or fare; fb.saidOther: realm type) is heard again as
-- soon as a D of it says my faction, my realm type and a fare: only that driver's own word was against them. A name whose
-- whisper bounced stays out its time (Reach).
fb.saidWrong = {} -- key -> fb.rejected[key] of a D that named the other faction or a fare below the lowest
local function saysMine(key, f)
	local at, other = fb.rejected[key], fb.saidOther[key]
	local byType = other ~= nil and other.at == at
	if not byType and fb.saidWrong[key] ~= at then return false end
	local ours, theirs = W.RulesetSure(), typeOf(f)
	if f[10] ~= W.Faction() or netInt(f[5], 0, NETK.MAX_PRICE, 0) < W.MIN_PRICE_HEARD then return false end
	if theirs ~= ours and (byType or theirs ~= nil) then return false end
	fb.rejected[key], fb.saidOther[key], fb.saidWrong[key] = nil, nil, nil
	return true
end
-- (2.9.6) The player picked the realm type: the drivers listed until now who said another one go at once, not at their next word.
-- was: the type known before. When that was a wrong pick, what it did is undone: those it left out are heard again now, not
-- after 30 minutes, and whoever was saved under it with no word of their own gets the new type.
W.Listen("SETTINGS", function(what, was)
	if what ~= "ruleset" then return end
	local ours = W.RulesetSure()
	for key in pairs(claims.by) do Mod.typeHeal(key) end
	if not ours then -- (2.9.8: my pick is in doubt: whoever it left out is heard again now)
		for key, o in pairs(fb.saidOther) do
			if fb.rejected[key] == o.at then fb.rejected[key] = nil end
			fb.saidOther[key] = nil
		end
		return
	end
	for key, o in pairs(fb.saidOther) do
		if o.type == ours then
			if fb.rejected[key] == o.at then fb.rejected[key] = nil end
			fb.saidOther[key] = nil
		end
	end
	if was and was ~= ours then
		local id = W.ServerId()
		for _, name in ipairs({ "seenDrivers", "peers" }) do
			for _, s in pairs(id and type(W.db[name]) == "table" and W.db[name] or {}) do
				if type(s) == "table" and s.ruleset == was and s.heardOn == id then s.ruleset = ours end
			end
		end
		for _, rows in ipairs({ W.drivers, W.hiddenDrivers, fb.direct }) do
			for _, d in pairs(rows) do
				if d.ruleset == was and not (d.saidType or d.said) then d.ruleset = ours end
			end
		end
	end
	local go = {}
	for _, rows in ipairs({ W.drivers, W.hiddenDrivers }) do
		for key, d in pairs(rows) do
			if d.saidType and d.saidType ~= ours then go[key] = d.saidType end
		end
	end
	for key, theirs in pairs(go) do otherType(key, theirs) end
end)

-- (2.9.6) WUBER HOUR marks last as long as the hour: while a row wears one, a look every 10 s; past the hour they all go
-- (a driver who says so themselves is sooner).
local hourWatched = false
local function hourLook()
	if W.WuberHourHeard() then W.After(10, hourLook) return end
	hourWatched = false
	local any = false
	for _, rows in ipairs({ W.drivers, W.hiddenDrivers }) do
		for _, d in pairs(rows) do
			if d.wuberHour then
				d.wuberHour, any = nil, true
				local _, at = settle(d, now()) -- (from now on they stand where the usual record has them)
				if at then priceLook(at) end
			end
		end
	end
	if not any then return end
	for key, d in pairs(W.drivers) do -- (3.0.1: the hour's fare is under the lowest one again)
		if cheap(key, d) then
			W.hiddenDrivers[key] = d
			W.drivers[key] = nil
		end
	end
	W.DriversChanged()
end
local function watchHour()
	if hourWatched then return end
	hourWatched = true
	W.After(10, hourLook)
end

-- What a D says of where its driver is and how they stand. One reader for others' rows and for our own words as they came back
-- (2.9.9 Mod.OwnEcho), so that a driver never reads themselves otherwise than the others do.
local function readPlace(d, f)
	local mapID = W.Int(f[2])
	d.mapID = (mapID and mapID > 0) and mapID or nil
	local x, y = W.Int(f[3]), W.Int(f[4])
	d.x = x and clamp(x, 0, 1000) / 1000 or nil
	d.y = y and clamp(y, 0, 1000) / 1000 or nil
	local wire = W.CleanDest(f[1])
	d.destWire = wire ~= "" and wire or nil
	d.dest, d.destOk = W.ValidDest(wire, d.mapID, d.x, d.y)
	if not d.destWire then d.destWire = d.dest end
	-- (2.7.0) a zone said at a flight master's town of my side: that town (destWire stays as sent: the R names it back)
	if W.PlaceFromBeacon then d.dest = W.PlaceFromBeacon(d.dest, d.mapID, d.x, d.y) end
end
local function readStand(d, f)
	d.state = STATES[f[7] or ""] and f[7] or "paused"
	local ver = (f[11] or ""):gsub("%-.*$", ""):gsub("[^%d%.]", "") -- "2.3.3-rc1": 2.3.3, never 2.3.31
	d.ver = ver ~= "" and ver:sub(1, 12) or nil
	d.queue = netInt(f[13], 0, 40, nil)
	-- 2.7.2: field 28 = riders ahead while open (1 or 2; absent or out of range: nil)
	local ahead = (f[28] or ""):match("^%d+$") and W.Int(f[28]) or nil
	d.ahead = (d.state == "open" and ahead and ahead >= 1 and ahead <= 2) and ahead or nil
end

-- Whether a title is the name of somebody else who counts: another driver on the list, or a driver with a proven mark. (3.0.0) Also one that only
-- looks like it: "Bjorn" for Björn, a Cyrillic letter in a Latin name (W.SameLook).
local function posesAs(title, key)
	local titled = W.Key(title)
	if not titled or titled == key then return false end
	if W.HeardDriver(titled) or W.IsFounder(titled) or W.IsVig(titled) then return true end
	for _, all in ipairs({ W.drivers, W.hiddenDrivers }) do
		for k in pairs(all) do if k ~= key and W.SameLook(title, k) then return true end end
	end
	for k in pairs(W.CREATOR) do if k ~= key and W.SameLook(title, k) and W.IsFounder(k) then return true end end
	if W.myKey and W.myKey ~= key and W.SameLook(title, W.myKey) and W.IsVig(W.myKey) then return true end
	return W.VigLooks ~= nil and W.VigLooks(title, key)
end

---------------------------------------------------------------------------
-- (2.9.14) Reach: whom my whispers get to. A channel carries drivers of other server types too, and to them every whisper is
-- answered by the game as one to somebody offline: "No player named". Listed as open, they refused every request at once, one
-- after the other. Who is asked once, by whisper:
--   a driver who says no server type (since 2.7.2), or another than mine (listed only while mine is in doubt, W.RulesetDoubt: an
--   old servers table of the Helper is enough)
--   (2.9.24) a driver who says a type while mine is not known or in doubt
--   for 30 minutes after a driver bounced who had just been heard (Reach.doubt): everybody listed whom nothing vouches for
-- They are listed all the while; until that question went and brought no such line, the row stands behind the others in what Wuber
-- offers (W.Unchecked, Net.DriverList; never a favourite). A name that bounced is listed again when a whisper gets there:
-- their next word on the channel gets them asked, it lists nobody by itself, also after a /reload (W.db.unreached). Who was only
-- logged out answers at once; a driver of another type never does.
-- (2.9.15) A driver I know from another driver's word alone (their table, or their D for the other channel name) says neither a
-- type nor a server: Mod.list, the one way onto the list, keeps them off it until a whisper got there (Reach.admit). It is asked
-- after all those heard first-hand, out of what they leave (Reach.askTold). Nobody stays off for want of a question: after
-- NETK.REACH_HOLD seconds without one the row is listed all the same, below the others (W.Unchecked), and asked when there is room;
-- at once where whispers do get to nearly everybody I am told of (Reach.mostly): most servers.
---------------------------------------------------------------------------
NETK.REACH_AGAIN = { 45, 300, 1800 } -- seconds from the 1st, 2nd, 3rd (and any later) bounce of a name that speaks on to its next question
NETK.REACH_SETTLE = 3 -- seconds a question is given to bounce before the row counts as checked
NETK.REACH_SILENT = 660 -- seconds without a word after which a bounced name's next word is of somebody who may just be back (a driver on the
-- walk's names speaks every 300 s, at most 540 in a crowd: Net.ChannelScale K.EVERY, K.FLOOR_MAX)
NETK.REACH_SAVED = 100 -- names kept over a /reload
NETK.REACH_GATE = true -- (2.9.15) false: passed-on drivers are listed unasked, as before (the tests of the lists' own rules)
NETK.REACH_HOLD = 30 -- (2.9.15) seconds a passed-on driver waits off the list for a question that finds no room
NETK.REACH_MOSTLY = { 3, 4 } -- whispers got to that many of them in the last half hour, and to that many times as many as bounced
NETK.REACH_TOLD = 12 -- questions to passed-on drivers in any 70 s; in the minute of an opening round more, up to NETK.REACH_OPEN
NETK.REACH_OPEN = 28 -- (2.9.18) ... and there only while fewer than this many whispered Qs in all went in that minute
NETK.REACH_QUEUE = 4 -- (2.9.18) of these questions wait in the outbox at most: who speaks up on the channel meanwhile is not asked
NETK.REACH_MAP = 5 -- (3.0.0) so many of them for the world map alone, and none once whispers get to most (NETK.REACH_MOSTLY), nor after it closed
NETK.REACH_FIRST = 4 -- (2.9.21) the first of these questions in 70 s that go ahead of those to drivers of other days (one more than NETK.REACH_MOSTLY asks for)
local heardBeacon
-- wait: key -> { mark, back, due }: whose question is still to go or to settle. mark: a listed driver nothing vouches for; back: a
-- bounced one who spoke again and is not listed (Reach.out), asked from `due` on
-- (2.9.15) told: a passed-on driver: { told, at (since when), word (last told), by = { { teller, lists the row on that word }, ... in
-- the order they came }, shown (listed before the question settled) }
-- outs, thru: when names bounced, and when whispers got to those I was only told of
-- closed (3.0.3): key -> when they answered "closed", while a question about it is still to go (Mod.answeredClosed)
local Reach = { wait = {}, on = false, outs = {}, thru = {}, closed = {} }
-- (3.0.0: an open driver whose window is shown looks for drivers as a rider does, and is none here)
function Reach.driving()
	if W.RINGS_ON and W.Mod("Net.RingRider").looks() then return false end -- rings
	return W.DriverBeacon ~= nil and W.DriverBeacon() and true or false
end

-- Sends the one question if the budget has room: NETK.Q_CAP less 4, as ever (back, somebody who may be back: all of it); while an
-- opening round runs, that round's own NETK.OPEN_MAX, so its questions to known names no longer use up the room of these.
function Reach.ask(key, addr, t, back)
	if W.net.cantSend or not addr or (TransportMod.kRoom and not TransportMod.kRoom()) then return false end
	local D, sent = W.Mod("Net.Discovery"), fb.reachSent
	local left = D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) - (back and 0 or 4)
	D.capLeft(sent, t, 0, 70) -- (drops the old ones)
	local opening = left - #sent <= 0
	if opening and (t - D.round.lastOpen >= 60 or #fb.qSent + #sent >= NETK.OPEN_MAX) then return false end
	if not W.SendTo(addr, "Q", unpack(qArgs())) then return false end
	fb.reachPingAt[key], fb.qAt[key], fb.qAddr[key] = t, t, addr
	local list = opening and sent or fb.qSent
	list[#list + 1] = t
	return true
end

-- (2.9.18) Whether a question to key waits in the outbox (one that has not left after 20 s counts no longer).
function Reach.queued(key, t)
	local at = fb.reachPingAt[key]
	return at ~= nil and t - at < 20 and at > (fb.bounceAt[key] or -1) and at > (fb.whispered[key] or -1)
end

-- The same for a passed-on driver. Their times are kept apart (fb.toldSent) and count against these questions alone: no
-- question to somebody heard first-hand ever waits for them.
function Reach.askTold(key, t)
	if W.net.cantSend or (TransportMod.kRoom and not TransportMod.kRoom()) then return false end
	if Reach.queued(key, t) then return true end
	local n = 0
	for k, row in pairs(Reach.wait) do if row.told and Reach.queued(k, t) then n = n + 1 end end
	if n >= NETK.REACH_QUEUE then return false end
	local D, sent = W.Mod("Net.Discovery"), fb.toldSent
	D.capLeft(sent, t, 0, 70) -- (drops the old ones, as below)
	D.capLeft(fb.reachSent, t, 0, 70)
	if D.mapOnly() and (not D.mapHolds() or D.mapListens() or Reach.mostly(t) or #sent >= NETK.REACH_MAP) then return false end
	local left = math.min(D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) - 4, NETK.REACH_TOLD) - #sent
	if left <= 0 and (t - D.round.lastOpen >= 60 or #fb.qSent + #fb.reachSent + #sent >= NETK.REACH_OPEN) then return false end
	local addr = Reach.wait[key].addr
	Reach.wait[key].first = #sent < NETK.REACH_FIRST and not Reach.mostly(t)
	if not W.SendTo(addr, "Q", unpack(qArgs())) then return false end
	fb.reachPingAt[key], fb.qAt[key], fb.qAddr[key] = t, t, addr
	sent[#sent + 1] = t
	return true
end

-- HOOK (Net.Transport enqueue): where a whispered question to `target` goes into the outbox, `at` being where it would go. (2.9.21) Once
-- whispers got to three drivers I was told of, all the others are listed at once (Reach.mostly); those three waited behind the
-- questions to drivers of other days, one a second and most of them not online, with dozens of rows in hand. So did whoever bounced
-- on another day and was just heard on the channel again (row.back). These, and of the told ones the first NETK.REACH_FIRST, go ahead
-- of those now, and of nobody else: not of a favourite, or of anybody I heard myself (so of no table question: only a listed driver
-- gets one).
function Mod.toldFirst(target, queue, at)
	local row = Reach.wait[W.Key(target) or ""]
	if not (row and (row.back or row.told and row.first)) then return at end
	while at > 1 do
		local it = queue[at - 1]
		local key = it.kind == "Q" and it.chan == "WHISPER" and W.Key(it.target)
		if not key or W.drivers[key] or Reach.wait[key] or W.IsFav(key) then break end
		at = at - 1
	end
	return at
end

-- Whether a whisper of mine went to key after the last bounce and was not answered "No player named" for `secs`. (3.0.0) A question
-- for a VIG proof alone (Net.Vig) is none: it vouches for nobody.
function Reach.through(key, t, secs)
	local out = fb.whispered[key]
	if out and out == fb.proofOut[key] then out = fb.proofWas[key] end
	return out ~= nil and out > (fb.bounceAt[key] or -1) and t - out >= secs
end

function Reach.tick()
	Reach.on = false
	local t = now()
	local back, own, first, later, there = {}, {}, {}, {}, {} -- (who is back, a favourite, those nothing vouches for, the rest)
	local told, list, driving = {}, {}, Reach.driving() -- (passed on: to be asked; to be listed now)
	for key, row in pairs(Reach.wait) do
		local d, m = W.drivers[key], fb.unreached[key]
		if row.told then
			if d and not (d.told and row.shown) or not d and (row.shown or t - row.word >= NETK.DRIVER_TTL) or W.IsHidden(key) or driving then
				Reach.wait[key] = nil -- (heard first-hand meanwhile, or nobody says it any more; an open driver with the window closed keeps no such row)
			elseif Reach.through(key, t, NETK.REACH_SETTLE) then
				Reach.thru[#Reach.thru + 1] = t
				if d then Reach.wait[key] = nil else list[#list + 1] = key end
			elseif not Reach.through(key, t, 0) then
				told[#told + 1] = key
			end
		elseif row.back then
			if not (m and m.word) or t - m.spoke > NETK.DRIVER_TTL then -- (no room for the question all that time: their next word earns it anew)
				Reach.wait[key] = nil
				if m then m.word = nil end
			elseif Reach.through(key, t, NETK.REACH_SETTLE) then there[#there + 1] = m.word
			elseif not Reach.through(key, t, 0) and t >= (row.due or 0) then back[#back + 1] = { key = key, addr = m.word[1], m = m } end
		elseif not d or d.whisperAt or Reach.through(key, t, NETK.REACH_SETTLE) then Reach.wait[key] = nil
		elseif not Reach.through(key, t, 0) then
			local to = W.IsFav(key) and own or row.mark and first or later
			to[#to + 1] = d
		end
	end
	for _, word in ipairs(there) do
		Reach.wait[word[3]] = nil
		W.Safe("back", heardBeacon, unpack(word, 1, 7)) -- (one that fails never holds up those who still wait)
	end
	for _, list in ipairs({ back, own, first, later }) do
		for _, d in ipairs(list) do if Reach.ask(d.key, d.addr, t, list == back) and d.m then d.m.asked = t end end
	end
	if #told > 0 then
		-- (a name that bounced is never listed for want of a question: only a whisper that got there lists it again)
		local open = Reach.mostly(t)
		for _, key in ipairs(told) do
			local row = Reach.wait[key]
			if not row.shown and (W.net.cantSend or not fb.unreached[key] and (open or t - row.at >= NETK.REACH_HOLD)) then row.shown, list[#list + 1] = true, key end
		end
		-- (a favourite, then in an order of each player's own, so that not everybody asks the same few)
		table.sort(told, function(a, b)
			if W.IsFav(a) ~= W.IsFav(b) then return W.IsFav(a) == true end
			local ta, tb = W.TieRank(a), W.TieRank(b)
			if ta ~= tb then return ta < tb end
			return a < b
		end)
		for _, key in ipairs(told) do if not Reach.askTold(key, t) then break end end
	end
	if #list > 0 then
		table.sort(list)
		for _, key in ipairs(list) do Reach.show(key) end
		W.DriversChanged()
	end
	if next(Reach.wait) ~= nil then Reach.start() end
end
function Reach.start()
	if Reach.on then return end
	Reach.on = true
	W.After(1, Reach.tick)
end

-- A driver listed on a channel's word: 1 = nothing vouches for them, 2 = they say my type, but mine is no more than a pick or
-- theirs may be a wrong one (asked in the background, never set back for it), nil = no question.
function Reach.needs(key, d)
	local tag = (fb.lastBeacon[key] or {}).tag
	if d.via ~= "CHANNEL" or d.whisperAt or fromMyServer(tag) or (W.DriverBeacon and W.DriverBeacon()) then return nil end
	local mine = W.Ruleset()
	if mine and d.saidType ~= mine then return 1 end -- (another type: listed while mine is in doubt or a guess, see W.RulesetDoubt)
	if d.saidType and not W.RulesetSure() then return 1 end -- (2.9.24: a type I cannot judge, for mine is not known or in doubt)
	if not (Reach.doubt and now() - Reach.doubt < NETK.REACH_PING_GAP) then return nil end
	if not d.saidType or not W.RulesetSure() then return 1 end
	local from = W.RulesetSource()
	if from == "named" then return nil end
	local id = tonumber(tostring(tag or ""):match("^%u(%d+)$"))
	if (from == "founders" or from == "servers") and (not id or W.SERVER_TYPES[id] == mine) then return nil end
	return 2
end
function Reach.check(key, d)
	local told = Reach.wait[key] ~= nil and Reach.wait[key].told
	if told and d.told then return end
	local need = Reach.needs(key, d)
	if told then -- (2.9.15: their own word now; the question may be on its way already)
		Reach.wait[key] = nil
		if d.via == "WHISPER" then Reach.thru[#Reach.thru + 1] = now() end
	end
	if not need or Reach.wait[key] then return end
	local t, last = now(), fb.reachPingAt[key]
	if Reach.through(key, t, NETK.REACH_SETTLE) or last and not told and last > (fb.bounceAt[key] or -1) and t - last < NETK.REACH_PING_GAP then return end
	Reach.wait[key] = { mark = need == 1 }
	if not Reach.through(key, t, 0) then Reach.ask(key, d.addr, t) end
	Reach.start()
end

-- (2.9.15) A row on another driver's word (from): true when it may be listed now. Else it is not taken (their own word named
-- another type, or their name bounced lately), or it waits for its question: again() lists it.
function Reach.admit(key, addr, from, again)
	local t, row, out, other = now(), Reach.wait[key], fb.unreached[key], fb.saidOther[key]
	if row and row.pass or not NETK.REACH_GATE or W.net.cantSend or Reach.driving() or Reach.through(key, t, NETK.REACH_SETTLE) or fromMyServer((fb.lastBeacon[key] or {}).tag) then return true end
	if other and fb.rejected[key] == other.at and t - other.at < NETK.REACH_PING_GAP then return false end
	if out and (out.word or t - out.at < math.max(NETK.OFFLINE_FOR, NETK.REACH_AGAIN[math.min(math.max(out.n, 1), #NETK.REACH_AGAIN)])) then return false end
	if row and not row.told then return false end
	local new = not row
	if new then
		row = { told = true, at = t, addr = addr, by = {}, shown = not out and Reach.mostly(t) or nil }
		Reach.wait[key] = row
	end
	row.word = t
	if not again then row.shown = true end -- (nobody told of them just now: a hidden one shown again, who stood in the list a moment ago)
	if not row.shown then
		row.by[#row.by + 1] = { from, again }
		if #row.by > 12 then table.remove(row.by, 1) end
	end
	if new then
		if not Reach.through(key, t, 0) then Reach.askTold(key, t) end
		Reach.start()
		if next(W.drivers) == nil then W.DriversChanged() end -- (an empty list says that somebody is being asked)
	end
	return row.shown == true
end
-- Whether my whispers do get to nearly everybody I am told of: then they stand in the list while their questions go out.
function Reach.mostly(t)
	local D = W.Mod("Net.Discovery")
	D.capLeft(Reach.outs, t, 0, NETK.REACH_PING_GAP)
	D.capLeft(Reach.thru, t, 0, NETK.REACH_PING_GAP)
	return #Reach.thru >= NETK.REACH_MOSTLY[1] and #Reach.thru >= NETK.REACH_MOSTLY[2] * #Reach.outs
end
-- Lists a waiting row on every word that came of it meanwhile, as if they came now one after the other.
function Reach.show(key)
	local row = Reach.wait[key]
	row.pass = true
	for _, e in ipairs(row.by) do W.Safe("told", e[2]) end -- (one that fails never holds up the others)
	row.pass, row.by = nil, {}
	if not row.shown then Reach.wait[key] = nil end
end
-- How many wait off the list without this one: on one teller's word alone (from), or all of them; and that a teller (nil: the
-- driver) takes the word back.
function Mod.waiting(from, without)
	local n = 0
	for key, row in pairs(Reach.wait) do
		if row.told and not row.shown and key ~= without then
			local alone = true
			for _, e in ipairs(from and row.by or {}) do alone = alone and e[1] == from end
			if alone then n = n + 1 end
		end
	end
	return n
end
-- Whether a driver waits off the list on this one teller's word alone.
function Mod.waitsFor(key, from)
	local row = Reach.wait[key]
	if not (row and row.told) or row.shown or #row.by == 0 then return false end
	for _, e in ipairs(row.by) do if e[1] ~= from then return false end end
	return true
end
function Mod.takenBack(key, from)
	if not from then Reach.closed[key] = nil end
	local row = Reach.wait[key]
	if not (row and row.told) then return end
	for i = #row.by, 1, -1 do if not from or row.by[i][1] == from then table.remove(row.by, i) end end
	if #row.by == 0 and not row.shown then Reach.wait[key] = nil end
end
-- Whether a question to key is still to go or to settle (Net.Vig: no question for a proof until then).
function Mod.checking(key) return Reach.wait[key] ~= nil end
-- Whether drivers I was told of are being asked and not listed yet: an empty list is no "nobody" then.
function W.AskingDrivers()
	for _, row in pairs(Reach.wait) do if row.told and not row.shown then return true end end
	return false
end

-- The one way onto the list (2.9.15). d: the row; from, again: whose word it is when it is not the driver's own, and what lists
-- it later (nil: a row that was kept aside comes back). Whether it is listed now.
function Mod.list(key, d, from, again)
	if d.told and not Reach.admit(key, d.addr, from, again) then W.LogState("driver.left-out", "told-of-and-first-asked", key, nil, "out:" .. key) return false end
	W.drivers[key] = d
	if d.told then W.LogState("driver.left-out", false, nil, nil, "out:" .. key) W.Log("driver.on", "told-by-others", key, d.state) end
	if not d.told then Reach.check(key, d) end -- (2.7.2 Item 19: a driver with no realm type is asked once; 2.9.14: above)
	return true
end

-- (3.0.3) A driver answered "closed" to my request (Net.Rides): off the list until something newer is heard of them, as after their X.
-- What others heard before that answer lists nobody (their X is kept for that). Whispers cross: their D of the last NETK.CLOSED_CROSS s,
-- heard since I asked, may be the newer word, and the row stays. The same answer comes from a driver who is paused or summons
-- somewhere else by now, and older drivers say no more than that: with no X behind it they are asked, once more when nothing comes of
-- it (that whisper, or their answer, may be lost), and their D lists them.
NETK.CLOSED_CROSS = 6  -- seconds (Net.Inbox ORDER_KEEP: so long do whispers cross)
NETK.CLOSED_ASK = 3    -- seconds their X has to come before they are asked ...
NETK.CLOSED_AGAIN = 10 -- ... and to the next try while there is no room for a question, ...
NETK.CLOSED_TRY = 600  -- ... for so long
NETK.CLOSED_MORE = 17  -- seconds after that question to the second and last one
function Mod.answeredClosed(key, addr, askedAt)
	local t, d = now(), W.HeardDriver(key)
	if d and not d.told and (d.heard or 0) > math.max(askedAt or 0, t - NETK.CLOSED_CROSS) then return end
	local x
	if W.RINGS_ON then x = W.Mod("Net.RingList").saidXAt(key) end -- rings
	W.hiddenDrivers[key], fb.direct[key] = nil, nil
	Mod.takenBack(key)
	unlist(key)
	if x and x >= (askedAt or 0) then return end -- (their X was quicker than the answer)
	W.Log("driver.off", "says-closed", key)
	if W.RINGS_ON then W.Mod("Net.RingList").saidX(key, true) end -- rings
	Reach.closed[key] = t
	local asked = false
	local function ask()
		if Reach.closed[key] ~= t then return end -- (their X came, or a later answer)
		local u, last = now(), fb.lastBeacon[key]
		if last and last.at >= t or BaseMod.away(key, u) then Reach.closed[key] = nil return end
		if not Reach.ask(key, addr, u, true) then
			if u - t < NETK.CLOSED_TRY then W.After(NETK.CLOSED_AGAIN, ask) else Reach.closed[key] = nil end
			return
		end
		if asked then Reach.closed[key] = nil return end
		asked = true
		W.After(NETK.CLOSED_MORE, ask)
	end
	W.After(NETK.CLOSED_ASK, ask)
end

-- Somebody who is heard on the channel bounced: they are not offline, so the others may be out of reach as well.
function Reach.suspect(who, t)
	local was = Reach.doubt
	Reach.doubt = t
	if was and t - was < NETK.REACH_PING_GAP then return end
	for key, d in pairs(W.drivers) do if key ~= who then Reach.check(key, d) end end
end

-- Whether a listed driver nothing vouches for still waits for that question. Never a favourite; nobody while I can't whisper at all.
function W.Unchecked(key)
	local row = Reach.wait[key]
	return row ~= nil and (row.mark == true or row.told == true) and not (W.net.cantSend or W.IsFav(key))
end

-- A whisper of theirs came, or one of mine got there: every word of theirs counts again.
function Reach.back(key)
	if not fb.unreached[key] then return end
	fb.unreached[key], fb.rejected[key] = nil, nil
	if type(W.db) == "table" and type(W.db.unreached) == "table" then W.db.unreached[key] = nil end
end

-- A bounced name's word on the channel: true while it lists nobody. word: what heardBeacon was given, heard again when the
-- question brought neither an answer nor a bounce. The first word after a silence is of somebody who may just be back: asked at
-- once, before all others. Who speaks on and on and bounces is out of reach: NETK.REACH_AGAIN.
function Reach.out(key, addr, word)
	local m, t = fb.unreached[key], now()
	if not m then return false end
	if Reach.through(key, t, NETK.REACH_SETTLE) then Reach.back(key) return false end
	if W.net.cantSend or Reach.driving() then -- (nobody is asked then: the 30 minutes, as before)
		if t - m.at < NETK.REACH_PING_GAP then return true end
		Reach.back(key)
		return false
	end
	local silent = not m.spoke or t - m.spoke >= NETK.REACH_SILENT
	m.spoke = t
	if m.word then m.word = word return true end -- (waits for its question or for what comes of it)
	if t - fb.bounceAt[key] < 5 then return true end -- (their last word, overtaken by the bounce)
	local due = m.at + NETK.REACH_AGAIN[math.min(m.n, #NETK.REACH_AGAIN)]
	if silent and (m.n < 3 or t - m.at >= NETK.REACH_AGAIN[2]) then due = t end
	if t < due and m.n > 1 then return true end -- (after the first bounce this word is kept and asked about when it is time)
	m.word = word
	Reach.wait[key] = { back = true, due = due }
	if t >= due and Reach.ask(key, addr, t, true) then m.asked = t end
	Reach.start()
	return true
end

-- "No player named" for a whisper of mine (Net.Rides). d: the row it takes off the list, if any; name: it was one to take as a
-- driver. fb.unreached[key]: at, n (when, and the how manieth bounce in a row counted: the first, then only one of a question their own
-- word had just earned: a silent name is simply offline, however often others ask it), heard (listed by their own word, or such a question
-- bounced), spoke (their last word on a channel); word, asked: the earned question.
function Mod.bounced(key, d, name)
	local t, was = now(), fb.unreached[key]
	local late = was and t - fb.bounceAt[key] < 5
	fb.bounceAt[key] = t
	local told = Reach.wait[key] ~= nil and Reach.wait[key].told == true -- (2.9.15: passed on to me)
	if not (d or name or was or told) or late and not was.asked then return end -- (no driver to me, or one more line of the same burst)
	Reach.wait[key] = nil
	if d or told then Reach.outs[#Reach.outs + 1] = t end -- (a name out of a saved list says nothing: many of those are not on)
	if told then W.DriversChanged() end
	local own, again = d and not d.told, was and (was.asked or told)
	was = was or { at = t, n = 0, spoke = (fb.lastBeacon[key] or {}).at }
	local count = was.n == 0 or again and (told or was.asked - was.spoke < 10) -- (asked long after that word: off again meanwhile, it may be)
	local m = { at = count and t or was.at, n = was.n + (count and 1 or 0), spoke = was.spoke, heard = own or again or told or was.heard or nil,
		told = (told or was.told) and not own or nil }
	fb.unreached[key] = m
	if own or again then Reach.suspect(key, t) end
	if m.heard and type(W.db) == "table" then -- (a /reload or a new login brought them all back as open)
		if type(W.db.unreached) ~= "table" then W.db.unreached = {} end
		W.db.unreached[key] = { at = time() - (t - m.at), n = m.n, server = W.ServerId(), told = m.told }
	end
end
Mod.reached = Reach.back

-- At the login: whom no whisper got to in the last NETK.BOUNCE_KEEP seconds, on this server; at most NETK.REACH_SAVED, the latest.
function Mod.restoreReach()
	if type(W.db) ~= "table" then return end
	local list = type(W.db.unreached) == "table" and W.db.unreached or {}
	local t, wall, rows = now(), time(), {}
	for key, e in pairs(list) do
		local at = type(key) == "string" and type(e) == "table" and tonumber(e.at)
		if at and at <= wall and wall - at < NETK.BOUNCE_KEEP then rows[#rows + 1] = { key = key, at = at, e = e } end
	end
	table.sort(rows, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
	W.db.unreached = {}
	for i = 1, math.min(#rows, NETK.REACH_SAVED) do
		local key, e, at = rows[i].key, rows[i].e, t - (wall - rows[i].at)
		W.db.unreached[key] = e
		if e.server == W.ServerId() and not fb.unreached[key] then
			fb.bounceAt[key] = at
			fb.unreached[key] = { at = at, n = math.max(1, tonumber(e.n) or 1), heard = true, told = e.told == true or nil }
			if not e.told then Reach.doubt = math.max(Reach.doubt or at, at) end
		end
	end
end

function heardBeacon(addr, name, key, f, proto, via, viaComm)
	-- (3.0.0) A D that only answers my question for their VIG proof: what it says of the offer counts, but it lists nobody and is no newer word
	-- of theirs: a driver without a mark would not have been asked. since: the row's own times, put back below
	local vig, since = W.Mod("Net.Vig"), nil
	if via == "WHISPER" and vig.answers and vig.answers(key) then
		since = W.HeardDriver(key)
		if not since or since.told then return end
		since = { heard = since.heard, via = since.via, viaComm = since.viaComm }
	end
	fb.unconfirmed[key] = nil -- the driver himself: confirmed (or filtered out below)
	if via == "WHISPER" or fromMyServer(f[32]) then Reach.back(key)
	elseif Reach.out(key, addr, { addr, name, key, f, proto, via, viaComm }) then W.LogState("driver.left-out", "whispers-to-them-bounce", key, nil, "out:" .. key) return end
	-- (2.9.12: not a driver whose own word names my server: whispers reach them, so "No player named" only meant they were offline)
	if (via == "CHANNEL" or via == nil) and fb.rejected[key] and now() - fb.rejected[key] < (NETK.REACH_PING_GAP or 1800) and not fromMyServer(f[32])
		and not saysMine(key, f) then
		W.LogState("driver.left-out", "turned-away-in-the-last-half-hour", key, nil, "out:" .. key)
		return
	end
	local faction, mine = f[10], W.Faction()
	if (faction == "H" or faction == "A") and mine ~= "" and faction ~= mine then
		-- the other faction: not a driver for us
		fb.rejected[key] = now() -- and not taken from a K again for 30 min (no Q, D, Q... each K)
		W.LogState("driver.left-out", "other-faction", key, nil, "out:" .. key)
		fb.saidWrong[key] = fb.rejected[key]
		unlist(key)
		return
	end
	-- 2.7.1/2.7.2: a driver whose trailing ruleset (field 29, 1-letter code) or own realm name (field 15) reads as another ruleset is not a driver for us
	local theirs, wireRuleset = typeOf(f)
	local ours = theirs and W.RulesetSure() -- (2.9.6: never a guess: a driver is left out only on what I know)
	-- (2.9.8) a driver who names my own server plays where I do, so one of us tapped the wrong type: listed, as one who said none
	if ours and theirs ~= ours and wireRuleset and fromMyServer(f[32]) then theirs, ours = nil, nil end
	if ours and ours ~= "" and theirs ~= ours then otherType(key, theirs) return end
	local old = W.drivers[key] or W.hiddenDrivers[key]
	if W.RINGS_ON and old and old.told then old = W.Mod("Net.RingRider").firstHand(old) end -- rings
	local was = old and { state = old.state, dest = old.dest, listed = W.drivers[key] ~= nil }
	if via == "WHISPER" and not (was and was.listed) then
		-- asked by whisper only every few minutes (window closed): a driver who dropped off
		-- the list in between was online all along (no "is online" toast each time)
		local m = fb.lastBeacon[key]
		if m and now() - m.at < 330 then was = { state = m.state, dest = m.dest, listed = true } end
	end
	local d = old or {}
	d.key, d.name, d.addr = key, name, addr
	readPlace(d, f)
	d.price = netInt(f[5], 0, NETK.MAX_PRICE, 0)
	if d.price < W.MIN_PRICE_HEARD then
		-- below the lowest fare that is heard: not shown to riders at all
		W.LogState("driver.left-out", "price-below-the-lowest", key, d.price, "out:" .. key)
		fb.rejected[key] = now()
		fb.saidWrong[key] = fb.rejected[key]
		W.hiddenDrivers[key] = nil
		if W.drivers[key] then
			W.drivers[key] = nil
			W.Fire("DRIVERS")
		end
		return
	end
	d.service, d.serviceRefused = W.CleanService(f[6], name)
	-- (2.9.6) a row never carries the name of another driver on the list, or of one with a proven mark, as its title
	if posesAs(d.service, key) then d.service = W.CleanService("", name) end
	readStand(d, f)
	d.team = netInt(f[8], 1, 3, 1)
	d.seats = netInt(f[9], 0, 40, nil) -- (empty or garbled: unknown, never 0 = "Group full"; only her own 0 is full)
	d.faction = (faction == "H" or faction == "A") and faction or nil
	if W.HeardVersion then W.Safe("version", W.HeardVersion, key, f[11]) end -- round 11: "a newer Wuber is out" (Net.Update)
	d.badge = W.ValidBadge(f[12])
	d.creator = W.IsCreator(key)
	d.proto = proto
	d.heard = now()
	local realm = W.CleanRealm(f[15])
	d.realm = realm ~= "" and realm or nil -- the driver's internal realm (shown only)
	d.via = (via == "CHANNEL" or via == nil) and "CHANNEL" or via
	d.viaComm = (d.via == "CHANNEL" and viaComm) and true or nil -- last heard over the Wuber community
	if Mod.scaleHeard then Mod.scaleHeard(d, f, d.via) end -- (2.6.5 Net.ChannelScale: field 27, the row's channel life)
	if d.via == "WHISPER" then
		if not since then d.whisperAt, fb.answeredAt[key] = d.heard, d.heard end
		if f[14] == "1" then fb.peerOnChanAt = d.heard end
	end
	fb.lastBeacon[key] = { state = d.state, dest = d.dest, at = since and since.heard or d.heard, tag = f[32], hears = f[14] }
	-- heard from the driver himself: may go in a K (only a client that says its version: a test
	-- double or anything that doesn't is never passed on)
	d.unlisted = f[16] == "0" or nil -- opted out of the starter list (Settings)
	-- 2.1: the Warlock who summons for a runner of another class ("Summoned by Bea")
	-- (2.9.6: only what W.SaidName takes for a player's name is shown)
	local saidName = W.SaidName
	local summoner = f[17] and type(saidName) == "function" and saidName(f[17]) or nil
	d.summoner = (summoner and summoner ~= "" and W.Key(summoner)) and summoner or nil
	-- (2.9.6: a driver with a proven mark is named by themselves alone, never in somebody else's beacon)
	if d.summoner and W.Key(d.summoner) ~= key and (W.IsFounder(W.Key(d.summoner)) or W.IsVig(W.Key(d.summoner))) then d.summoner = nil end
	-- 2.3.0: field 18 "level:seconds" (PvP near the summon spot: 1 enemy players seen, 2 a
	-- fight); absent or garbled: 0
	local lvl, secs = (f[18] or ""):match("^(%d):(%d+)$")
	lvl, secs = W.Int(lvl), W.Int(secs)
	d.danger = lvl and clamp(lvl, 0, 2) or 0
	d.dangerAt = (d.danger > 0 and secs) and (d.heard - clamp(secs, 0, 3600)) or nil
	d.dangerSecs = d.dangerAt and clamp(secs, 0, 3600) or nil
	-- round 9: field 19 "1" = this driver shows riders the ride passphrase (absent, an older driver: off)
	d.showPass = f[19] == "1" or nil
	-- 2.3.2: field 20 "0" hides a listed Pioneer's emblem (it can never give one)
	if W.EmblemHeard then W.Safe("emblem", W.EmblemHeard, key, f[20]) end
	-- 2.3.4 (FEAT-01): field 21 = the driver's average summon, whole seconds request to arrival (3+ rides);
	-- absent (older drivers, fewer rides), not plain digits or outside 20..900: not sent, never clamped
	-- (2.9.9: under 20 s is too short to be a whole ride, request to arrival. This is the one place the time comes in)
	local avg = (f[21] or ""):match("^%d+$") and W.Int(f[21]) or nil
	d.avgSummon = (avg and avg >= 20 and avg <= 900) and avg or nil
	-- 2.4: field 22 = the driver's verified summons (1..99999); absent, not plain digits or out of range: nil
	-- (2.9.6: over the community's channel, which crosses worlds, somebody else may have this name: the row's count stays as it
	-- was; else no more than an honest driver can have by now)
	if not viaComm then
		local rank = (f[22] or ""):match("^%d+$") and W.Int(f[22]) or nil
		d.rank = (rank and rank >= 1 and rank <= 99999) and rank or nil
		if W.CountBelieved then d.rank = W.CountBelieved(key, d.rank) end
	end
	-- Build A of the driver list: field 23 = the driver's note (opt-in; absent, an older driver: none)
	if Mod.noteHeard then W.Safe("note", Mod.noteHeard, d, f) else d.note = nil end
	-- 2.6.2: field 24 "1" = this driver is open with their crew on call (absent, an older driver: off)
	d.onCall = f[24] == "1" or nil
	-- 2.6.3: field 25 "1" claims the VIG mark; 2.9.6: field 34 "1" says the driver holds the proof (Net.Vig)
	if W.VigHeard then W.Safe("vig", W.VigHeard, key, f[25], d, f[34]) end
	if since then d.heard, d.via, d.viaComm = since.heard, since.via, since.viaComm end
	-- 2.9.0: field 30 = GLOW UP, one character ("1".."9" bars, "X" SUPERNOVA, "0" switched off); absent (an older driver,
	-- nothing lit) or anything else: nil. The tier is worked out once here, not per repaint.
	local glow = f[30]
	local heldTier = (old and old.ver) and (old.glowTier or 0) or nil -- the tier this client held (nil: the first beacon heard)
	d.glow = type(glow) == "string" and glow:match("^[0-9X]$") or nil
	d.glowTier = d.glow and (d.glow == "0" and 0 or W.GlowTier(d.glow)) or nil
	-- when the tier rose against the held one (FX.Nameplates plays the burst on a holder made just after it, e.g. 0 to LIT)
	if heldTier ~= nil and (d.glowTier or 0) > heldTier then d.glowRoseAt = W.Now() end
	-- 2.8.2: field 31 "1" = this driver's guild rides on the house (absent, an older driver or off: nil)
	d.guildHouse = f[31] == "1" or nil
	-- 2.9.1: field 33 "1" = WUBER HOUR active (absent, an older driver or off: nil; never gated on W.VERSION)
	-- (2.9.6: it counts in that hour by the realm's clock and at its price; the marks go when the hour is over)
	d.wuberHour = f[33] == "1" and d.price <= W.WUBER_HOUR_PRICE and W.WuberHourHeard() or nil
	if d.wuberHour then watchHour() end
	Mod.priceHeard(d, viaComm)
	Mod.standHeard(d, viaComm)
	d.saidType = theirs -- (their own word alone)
	d.ruleset = theirs or W.RulesetSure() -- (2.8.2: a guess is never saved beside a driver: the Helper sends these on)
	if d.ver and not since then
		fb.direct[key] = { name = name, at = d.heard, ruleset = d.ruleset, said = theirs ~= nil or nil }
		rememberSeen(key, name, addr, d.ruleset, d.unlisted, d.destOk and d.dest or nil, theirs ~= nil)
		if d.state == "open" and W.HourLog then W.HourLog.HeardDriver(key) end
		if Mod.noteDirectory then Mod.noteDirectory(key, name, d) end
	end
	local adv = fb.advertHeard and fb.advertHeard[key]
	if adv and not adv.confirmed and not (was and was.listed) then
		adv.confirmed = true
		W.Fire("ADVERT", "confirmed", name)
	end
	-- round 9 (C10): the ride keeps its driver's passphrase flag, so the line doesn't vanish when
	-- this entry expires (whisper fallback) or the driver closes while finishing the group
	local ride = W.ride
	if type(ride) == "table" and ride.driverKey == key then ride.showPass = d.showPass == true or nil end
	-- (2.9.9: does it fit the version it names? Only a D that got this far is judged: it takes the row, W.IsHidden says which)
	if vig.fit then W.Safe("vig", vig.fit, key, addr, f, viaComm) end
	if cheap(key, d) or W.IsHidden(key) then
		-- kept aside: no card, pin, toast or nameplate badge
		W.LogState("driver.left-out", W.HiddenByMe(key) and "on-my-hidden-list" or "not-shown-here", W.HiddenByMe(key) and key or nil, nil, "out:" .. key)
		W.hiddenDrivers[key] = d
		if W.drivers[key] then
			W.drivers[key] = nil
			W.Fire("DRIVERS")
		end
		return
	end
	W.hiddenDrivers[key] = nil
	W.LogState("driver.left-out", false, nil, nil, "out:" .. key)
	if type(W.ride) == "table" and W.ride.driverKey == key then W.LogState("driver.now", d.state, key, d.price) end -- (the one I ride with)
	Mod.list(key, d)
	if Mod.scaleRead and f[35] then W.Safe("both names", Mod.scaleRead, d, f) end -- (2.9.11 Net.ChannelScale: field 35)
	if W.RINGS_ON and not viaComm then W.Safe("facts", W.Mod("Net.RingRider").keepFacts, d, f[32]) end -- rings
	-- (/wuber netreport: an open driver heard herself, by whisper or on a channel)
	if d.state ~= "paused" then W.NetHeard(d.via == "WHISPER" and "whisper" or d.via == "CHANNEL" and "channel" or "", key) end
	if W.FindLog then W.FindLog.Heard(key, d.via == "WHISPER" and "whisper" or "channel") end
	W.DriversChanged()
	if Mod.noteOnline then Mod.noteOnline(d, was) end
	if Mod.noteInvite then Mod.noteInvite(d) end
end

-- (2.9.6) A driver's own word counts before others': a driver I know only from other drivers' tables (told) never stands
-- above, and never names a price before, an open driver I heard myself. With told rows alone everything is as without this.
-- Each takes the driver's table, or a screen's view of it (raw).
local function isTold(d)
	return (type(d.raw) == "table" and d.raw or d).told == true
end

-- Whether a goes before b for this alone: true, false, or nil (no difference: compare on).
function W.OwnWordFirst(a, b)
	local ta, tb = isTold(a), isTold(b)
	if ta == tb then return nil end
	return tb
end

-- (2.9.8) A number that a comparison of two drivers reads before their price; the smaller goes first: 2 in WUBER HOUR, 4 everybody
-- else. (3.0.0) A VIG mark is a look and changes no order.
-- (3.0.0) 0: a driver who can take this rider now and gives them the ride on the house (W.GuildRideWith: nothing to pay).
-- Takes the driver's table, or a screen's view of it. shown: for the list a player looks through (W.DriverList "list"); whom a
-- booking asks is never worked out with it.
function W.VigStanding(d, shown)
	local hour = d.wuberHour == true
	local DL = W.DriverList
	if not shown and DL and W.GuildRideWith(d) and DL.FreeOnly(type(d.raw) == "table" and d.raw or d) then return 0 end
	return hour and 2 or 4
end

-- Whether a goes before b (both open) before their price is compared: true, false, or nil (no difference: compare on). Their
-- own word first, (3.0.0) a very low fare (W.DriverList.Quiet) after the others, one who let this player down (W.LetDown) after the
-- others, then W.VigStanding: as W.DriverList's "best", so whoever is named or picked by this is whom a booking asks first,
-- but for close fares at one place, which take turns ("offer").
function W.PickBefore(a, b)
	local own = W.OwnWordFirst(a, b)
	if own ~= nil then return own end
	local DL = W.DriverList
	if type(DL) == "table" and DL.Quiet then
		local qa, qb = DL.Quiet(a), DL.Quiet(b)
		if qa ~= qb then return qb end
	end
	local da, db = W.LetDown(a.key), W.LetDown(b.key)
	if da ~= db then return db end
	local va, vb = W.VigStanding(a), W.VigStanding(b)
	if va ~= vb then return va < vb end
	return nil
end

-- Whether a's fare is the one to name, not b's (both open): W.PickBefore, then the lower price as the order has it
-- (W.OrderPrice; its words show the present price). It names the lowest fare of a place: a booking may ask a driver close to it
-- first (W.DriverList.Sorted "offer"), and its button says that driver's own fare. No b: yes.
function W.LowerFare(a, b)
	if not b then return true end
	local first = W.PickBefore(a, b)
	if first ~= nil then return first end
	return W.OrderPrice(a) < W.OrderPrice(b)
end

-- The rows that count for a price: those heard themselves, or the list as it is when it has none.
function W.OwnWordRows(list)
	local own = {}
	for _, d in ipairs(list) do if not isTold(d) then own[#own + 1] = d end end
	return #own > 0 and own or list
end

-- Where a row stands against one of the other kind in the lists that put open before busy before paused (two rows of one
-- kind keep the list's own order): open, told open, busy, told busy, paused, told paused. (A mark changes nothing here.)
function W.RowStanding(d)
	local told = isTold(d)
	if d.state == "open" then return told and 4 or 2 end
	if d.state == "busy" then return told and 6 or 5 end
	return told and 8 or 7
end

-- (2.9.6) A number made from a text, spread evenly: one letter more, less or other gives quite another number (the three
-- rounds at the end do that for the last letters).
function W.EvenNumber(text)
	local h = 7
	for i = 1, #text do h = (h * (h % 9973 + 33) + text:byte(i)) % 2147483647 end
	for i = 1, 3 do h = (h * (h % 9973 + 33) + i) % 2147483647 end
	return h
end

-- (2.9.6) Who comes first at one price: a number from this player's name and the driver's. The order is steady for one
-- player and another one for the next, so no name is first for everybody (the alphabet was).
local ties = { me = false, n = 0 } -- driver key -> number, for this character
function W.TieRank(key)
	local me = W.myKey or ""
	if ties.me ~= me or ties.n >= 400 then ties = { me = me, n = 0, of = {} } end
	key = tostring(key)
	local v = ties.of[key]
	if not v then
		v = W.EvenNumber(me .. "|" .. key)
		ties.of[key], ties.n = v, ties.n + 1
	end
	return v
end

-- All known drivers in one order: whose own word was heard, then WUBER HOUR, the price (as W.OrderPrice has it), then W.TieRank
-- (the tables themselves: read only); drivers known only from others' tables last. Hidden drivers are never in the list.
-- (3.0.3, the memory and CPU hotfix) Every screen asks for it at every news of a driver, and little has moved since: so the list is
-- laid out in the order of the last answer and only what no longer fits is moved. What a comparison reads is looked up once a driver,
-- in tables kept from call to call; the list itself is a new one each time (the callers keep it).
local stand, fare, tie, lastOrder = {}, {}, {}, {}
local function sortedBefore(a, b)
	local sa, sb = stand[a], stand[b]
	if sa ~= sb then return sa < sb end
	local pa, pb = fare[a], fare[b]
	if pa ~= pb then return pa < pb end
	local wa, wb = a.wuberHour == true, b.wuberHour == true
	if wa ~= wb then return wa end
	local ca, cb = a.creator == true, b.creator == true
	if ca ~= cb then return ca end
	local ta, tb = tie[a], tie[b]
	if ta ~= tb then return ta < tb end
	return tostring(a.key) < tostring(b.key)
end
-- table.sort's answer for an order with no two alike, cheap when the list is nearly in it already.
local function sortNearly(list, before)
	local n, moves = #list, 0
	for i = 2, n do
		local d, j = list[i], i - 1
		while j >= 1 and before(d, list[j]) do
			list[j + 1] = list[j]
			j = j - 1
		end
		list[j + 1] = d
		moves = moves + i - 1 - j
		if moves > 4 * n then return table.sort(list, before) end
	end
end
-- plain: the same drivers in no order, for a caller that sorts them by a rule of its own (Net.DriverList).
function W.DriversSorted(plain)
	-- stand: own word before told, then WUBER HOUR. (That and the fare are looked up once, not at every comparison)
	local list = {}
	for d in pairs(stand) do stand[d], fare[d], tie[d] = nil, nil, nil end
	local anyHidden = maybeHidden() -- nobody hidden (the usual): no key needs looking up
	local ours = type(W.RulesetSure) == "function" and W.RulesetSure() or nil -- (never a guess)
	if ours == "" then ours = nil end
	local function take(key, d)
		local drs = type(d) == "table" and d.ruleset or nil
		if not (anyHidden and W.IsHidden(key)) and not cheap(key, d) and not (ours and drs and drs ~= "" and drs ~= ours) then
			list[#list + 1] = d
			if plain then return end
			stand[d] = (d.told == true and 2 or 0) + (d.wuberHour == true and d.state == "open" and 0 or 1)
			fare[d], tie[d] = orderPrice(d), W.TieRank(d.key)
		end
	end
	local rows = W.drivers
	if plain then
		for key, d in pairs(rows) do take(key, d) end
		return list
	end
	for i = 1, #lastOrder do
		local key = lastOrder[i]
		local d = rows[key]
		if d ~= nil and not stand[d] then take(key, d) end
	end
	for key, d in pairs(rows) do
		if not stand[d] then take(key, d) end
	end
	sortNearly(list, sortedBefore)
	for i = 1, math.max(#list, #lastOrder) do lastOrder[i] = list[i] and list[i].key end
	return list
end

-- How strongly a driver's card and pin glow: glow 0..1, isCreator. Open drivers are ranked
-- by price as W.OrderPrice has it (the cheapest 0.7 down to 0.2 for the dearest; a lone open driver 0.7); busy and
-- paused drivers 0.15; the founder always 1.0, brighter than anyone. (2.9.6) A driver known only from others' tables: 0.15
-- while an open driver I heard myself is listed, and never counted against one. (3.0.0) An open driver with a very low fare
-- (W.DriverList.Quiet) glows as little as a busy one and takes no glow from the others.
function W.Prominence(d)
	if type(d) ~= "table" then return 0, false end
	local founder = (d.creator or W.IsCreator(d.key)) and true or false
	if founder and not d.told then return 1, true end
	local DL = W.DriverList
	if not founder and (d.state ~= "open" or (DL and DL.Quiet(d))) then return 0.15, false end
	local n, cheaper, toldN, toldCheaper = 0, 0, 0, 0
	local price = orderPrice(d)
	local anyHidden = maybeHidden()
	for key, o in pairs(W.drivers) do
		if o.state == "open" and not (anyHidden and W.IsHidden(key)) and not cheap(key, o) and not (DL and DL.Quiet(o)) then
			local less = orderPrice(o) < price and 1 or 0
			if o.told then toldN, toldCheaper = toldN + 1, toldCheaper + less
			else n, cheaper = n + 1, cheaper + less end
		end
	end
	if d.told then
		if n > 0 then return 0.15, founder end
		if founder then return 1, true end
		n, cheaper = toldN, toldCheaper
	end
	if n <= 1 then return 0.7, false end
	return clamp(0.2 + 0.5 * (1 - cheaper / (n - 1)), 0.2, 0.7), false
end

local lastPing, lastQHeard = -1000, -1000
-- (qArgs is forward-declared at the top of the file, defined below after chanFlag)

-- Q over the channel. Not sent within 20 s of our own Q or of hearing someone else's (the
-- drivers are answering that one).
-- The community copy of a Q: at most once a minute, not within 20 s of a Q heard there.
function CX.ping(t)
	if t - comm.lastQ < CX.Q_GAP or t - comm.lastQHeard < NETK.PING_GAP then return false end
	local sent = CX.send("Q", unpack(qArgs(""))) -- (the fields of every question: qArgs)
	if not sent then return false end
	comm.lastQ = t
	return true
end

local function channelPing()
	local onNet, onComm = W.OnNetwork(), W.CommunityIndex() ~= nil
	if not onNet and not onComm then return false, "offline" end
	local t = now()
	local wait = NETK.PING_GAP - (t - lastPing)
	if wait > 0 then return false, math.ceil(wait) end
	local netRecent = not onNet or t - lastQHeard < NETK.PING_GAP
	local commRecent = not onComm or t - comm.lastQHeard < NETK.PING_GAP
	if netRecent and commRecent then return true, "recent" end
	lastPing = t
	if not netRecent then
		W.SendChannel("Q", unpack(qArgs(""))) -- (the fields of every question: qArgs)
		fb.pingAt = t
	end
	if not commRecent then CX.ping(t) end
	return true
end

-- Asks every driver to send a beacon now ("Ping drivers"): Q over the channel, and by
-- whisper to the drivers we know but haven't heard there lately (W.WhisperRound).
-- Returns true when sent; true, "recent" when someone else just asked; false, "offline"
-- off the network (unless a whispered Q went out); false, seconds to wait.
function W.Ping()
	local n = 0
	if W.WhisperRound then n = W.WhisperRound("full", true) or 0 end
	local sent, why = channelPing()
	if not sent and n > 0 then return true end -- asked by whisper at least
	return sent, why
end

---------------------------------------------------------------------------
-- Being a driver: beacons
---------------------------------------------------------------------------

W.provider = nil
W.engine = nil
local localDriver = nil

-- Who drives for this client, if anyone: an external provider (another addon, through
-- WuberAPI.SetDriver) wins over Wuber's own engine (W.Drive, set by W.SetEngine). With
-- either, Net leaves requests to it: no PriceOk check, no 30 s auto-decline, no chat-only
-- "WTB summon to" requests (the engine reads whispers itself).
local function impl()
	if type(W.provider) == "table" then return W.provider end
	if type(W.engine) == "table" then return W.engine end
	return nil
end
W.DriverImpl = impl

-- The built-in driver engine (Drive_Net.lua) attaches here, with the same table shape as a
-- provider: { name, beacon, onRequest, onCancel, onRating }. nil detaches it. W.Provider()
-- still names only an external provider. Fires "ENGINE". Returns true, or false.
function W.SetEngine(t)
	if t ~= nil and type(t) ~= "table" then return false end
	W.engine = t
	W.Fire("ENGINE", t)
	return true
end

-- Driver.lua hands over fn; fn() returns the beacon table (named keys, as a provider's
-- beacon) or nil while offline. nil removes it. Not used while a provider is set.
function W.SetLocalDriver(fn)
	if fn ~= nil and type(fn) ~= "function" then return false end
	localDriver = fn
	return true
end

-- The name of the driver addon in charge (its provider.name), or nil.
function W.Provider()
	local p = W.provider
	if type(p) ~= "table" then return nil end
	return str(p.name) or "another addon"
end

local function pick(t, key, index)
	local v = plain(t[key])
	if v == nil then v = plain(t[index]) end
	return v
end

-- An average summon in whole seconds (FEAT-01, D field 21), or nil outside 10..900: never clamped.
local function summonSecs(v)
	v = localInt(v)
	return (v and v >= 10 and v <= 900) and v or nil
end

-- Verified summons (2.4, D field 22), whole number 1..99999, else nil: never clamped.
local function rankCount(v)
	v = localInt(v)
	return (v and v >= 1 and v <= 99999) and v or nil
end

-- A beacon's PvP level (2.3.0, Drive.Danger through the engine's beacon): 0, 1 or 2.
local function dangerLevel(v)
	v = localInt(v)
	return v and clamp(v, 0, 2) or 0
end

-- A beacon table made safe. Named keys (the same nine in order are also read), plus
-- round two's badge (an id from W.BADGES; nil: this character's W.Char().badge) and queue
-- (riders waiting 0..40; nil: Wuber's own driver mode counts its requests, a provider's is
-- left out). The result also carries destShown (the dest as riders will show it) and
-- serviceRefused (why the service name was refused by the anti-spam filter, or nil).
local function normaliseBeacon(b, out)
	b = plain(b)
	if type(b) ~= "table" then return nil end
	local dest = W.CleanDest(pick(b, "dest", 1))
	if dest == "" then dest = W.DestHere() end
	local mapID, x, y = localInt(pick(b, "mapID", 2)), num(pick(b, "x", 3)), num(pick(b, "y", 4))
	if not (mapID and x and y) then
		local m, mx, my = W.MyPosition()
		mapID, x, y = mapID or m, x or mx, y or my
	end
	local state = str(pick(b, "state", 7))
	local service, refused = W.CleanService(pick(b, "service", 6), W.Me())
	local badge = plain(b.badge)
	if badge == nil then badge = W.Char().badge end
	local queue = localInt(plain(b.queue))
	if queue == nil and not impl() then queue = #W.incoming end
	local cleanMap = (mapID and mapID > 0) and mapID or nil
	-- opted out of the starter list: the beacon's own unlisted = true, else this character's setting
	local unlisted = plain(b.unlisted)
	if unlisted == nil then unlisted = W.Char().starter == false end
	out = out or {}
	out.only = type(b.only) == "table" and b.only or nil -- a private beacon: see beaconFor
	out.unlisted = unlisted == true or nil
	out.summoner = str(plain(b.summoner)) and W.CleanName(str(plain(b.summoner))) or nil
	out.danger = dangerLevel(plain(b.danger))
	out.dangerSecs = clamp(localInt(plain(b.dangerSecs)) or 0, 0, 3600)
	out.showPass = plain(b.showPass) == true or nil -- round 9: riders see the ride passphrase
	-- FEAT-01: the engine's average summon (D field 21); a provider addon's beacon never carries one
	out.avgSummon = (not W.provider) and summonSecs(plain(b.avgSummon)) or nil
	-- 2.4: the engine's verified summons (D field 22); a provider addon's beacon never carries one
	out.rank = (not W.provider) and rankCount(plain(b.rank)) or nil
	out.dest = dest
	out.destShown = (W.ValidDest(dest, cleanMap, x, y))
	out.serviceRefused = refused
	out.badge = W.ValidBadge(badge)
	out.queue = queue and clamp(queue, 0, 40) or nil
	out.mapID = (mapID and mapID > 0) and mapID or nil
	out.x = x and clamp(x, 0, 1) or nil
	out.y = y and clamp(y, 0, 1) or nil
	out.service = service
	out.state = STATES[state or ""] and state or "open"
	out.team = clamp(localInt(pick(b, "team", 8)) or 1, 1, 3)
	out.seats = localInt(pick(b, "seats", 9)) and clamp(localInt(pick(b, "seats", 9)), 0, 40) or nil -- (a driver addon that gives none: unknown, field 9 goes empty)
	out.onCall = b.onCall == true or nil
	local ahead = localInt(plain(b.ahead))
	out.ahead = (out.state == "open" and ahead and ahead >= 1 and ahead <= 2) and ahead or nil
	-- 2.9.0: GLOW UP's one character (D field 30, Drive.Glow); a provider addon's beacon never carries one
	local glow = plain(b.glow)
	out.glow = (not W.provider) and type(glow) == "string" and glow:match("^[0-9X]$") or nil
	out.guildHouse = plain(b.guildHouse) == true or nil -- (2.8.2) D field 31: "Guild rides on the house"
	out.wuberHour = plain(b.wuberHour) == true or nil -- (2.9.1) D field 33: WUBER HOUR active
	-- (3.0.0) the fare: Wuber's own engine has it sane (DR.char: 1g or more; WUBER HOUR's 67s; as a crew member the captain's) and
	-- it is said as it is; another addon's goes under 1g only in WUBER HOUR
	local least = (out.wuberHour or (W.engine ~= nil and impl() == W.engine)) and W.MIN_PRICE_HEARD or W.MIN_PRICE
	out.price = clamp(localInt(pick(b, "price", 5)) or 0, least, NETK.MAX_PRICE)
	return out
end

local tickNorm = {}
local function driverBeacon(out)
	local fn
	local p = impl()
	if p then fn = p.beacon else fn = localDriver end
	if type(fn) ~= "function" then return nil end
	local ok, b = pcall(fn)
	if not ok then
		W.Error("beacon", b)
		return nil
	end
	return normaliseBeacon(b, out)
end

-- What this client would beacon as a driver: { dest, mapID, x, y, price, service, state,
-- team, seats, badge, queue, destShown, serviceRefused } from the provider if one is set,
-- else from Driver.lua; nil when not driving.
function W.DriverBeacon()
	return driverBeacon()
end

-- The beacon a rider (key) may see, or nil (not driving, for them). A private beacon (b.only
-- = { [key] = name }: the test addon's test mode, review 2.2 #3) is off the public network:
-- no channel, community, answers, pushes or requests from anyone but the keys it names.
local tickBOn, tickB = false, nil
local function beaconFor(key)
	local b = tickBOn and tickB or W.DriverBeacon()
	if b and b.only and not (key and b.only[key]) then return nil end
	return b
end
W.BeaconFor = beaconFor

local beacon = { online = false, sig = nil, at = -1000, nextAt = 0, pending = false }
local beaconedPrices = {} -- price -> when last beaconed (channel/community: 150 s)
local whisperPrices = {}  -- price -> when last whispered (whisper/guild/group: NETK.PRICE_GRACE_WHISPER, 360 s)

local sigParts = {}
local function sigWith(b, price, state)
	sigParts[1] = b.dest
	sigParts[2] = tostring(b.mapID)
	sigParts[3] = price
	sigParts[4] = b.service
	sigParts[5] = state
	sigParts[6] = b.team
	sigParts[7] = tostring(b.seats)
	sigParts[8] = b.badge or ""
	sigParts[9] = tostring(b.queue)
	sigParts[10] = b.unlisted and "u" or ""
	sigParts[11] = b.summoner or ""
	sigParts[12] = b.danger or 0
	sigParts[13] = b.showPass and "s" or ""
	sigParts[14] = b.onCall and "c" or ""
	sigParts[15] = b.ahead or ""
	-- (2.9.0) GLOW UP's TIER, not its bars ("off" when switched off): a tier change is beaconed at once, a new bar inside a
	-- tier rides on the next ordinary beacon
	local glow = b.glow
	sigParts[16] = glow == nil and "" or glow == "0" and "off" or W.GlowTier(glow)
	-- (2.8.2) GUILD RIDES ON THE HOUSE: its own part, after the GLOW UP tier
	sigParts[17] = b.guildHouse and "g" or ""
	-- (2.9.1) WUBER HOUR: its own part, so toggling/crossing 16:20 or 17:20 beacons at once
	sigParts[18] = b.wuberHour and "wh" or ""
	return table.concat(sigParts, "|")
end
local function signature(b) -- position alone is not a change (a queue change is, within the 5 s gap)
	return sigWith(b, b.price, b.state)
	-- (2.4) the verified count (b.rank) is not part of it, like the average summon time: a new count rides the next
	-- regular beacon, it never sends one of its own
end

---------------------------------------------------------------------------
-- (2.8.2) Guild rides on the house
---------------------------------------------------------------------------

-- Whether key k is an online member of this character's own guild by the game's live guild roster: true, false,
-- or nil when the game lists nobody (not in a guild, or the roster not loaded yet). A roster entry that is offline
-- never matches: whoever asks under that name now is not that guild member. Second: true when it lists them offline.
local function rosterHas(k)
	if type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then return nil end
	local okN, n = pcall(GetNumGuildMembers)
	n = okN and tonumber(plain(n)) or 0
	if n <= 0 then return nil end
	for i = 1, math.min(n, 1000) do
		local r = { pcall(GetGuildRosterInfo, i) }
		local name = r[1] and str(r[2])
		if name and W.Key(name) == k then -- (online: true; nil, the game did not say)
			local online = plain(r[10]) ~= false
			return online, not online
		end
	end
	return false
end

-- (3.0.0) The game's guild roster is empty until something asks for it, and then stands still until it is asked again
-- (docs/FIELD-NOTES-WOW-FOREVER.md 12.6), so a guild member could read as a stranger until the guild window was opened.
-- Asked for, as that window does, only when it is empty or shows as offline somebody who is here now; the answer is
-- GUILD_ROSTER_UPDATE. At most every 15 s (the game itself answers about every 10). Nobody else hears of it.
local rosterAskedAt
local function askRoster()
	local ask = type(C_GuildInfo) == "table" and C_GuildInfo.GuildRoster or nil
	if type(ask) ~= "function" or rosterAskedAt and now() - rosterAskedAt < 15 then return end
	rosterAskedAt = now()
	pcall(ask)
end

-- The group unit of key k ("party2", "raid7"), or nil.
local function groupUnit(k)
	if type(UnitName) ~= "function" then return nil end
	local raid = type(IsInRaid) == "function" and plain(call(IsInRaid)) == true
	for i = 1, raid and 40 or 4 do
		local u = (raid and "raid" or "party") .. i
		local ok, n, realm = pcall(UnitName, u)
		n = ok and str(n)
		if n and W.Key(n) == k then return u end
		if n and str(realm) and W.Key(n .. "-" .. str(realm)) == k then return u end
	end
	return nil
end

-- Whether `name` belongs to this character's own guild, read live from the game every time: the guild roster
-- first; when the roster does not settle it, a group member's GetGuildInfo against our own (guild name and realm
-- both). No guild of our own, or a rider the game cannot place: false. The driver's check when it takes a ride.
-- Second (3.0.0), with false: true while the game can't say yet, as it has no guild list, or one that shows them offline.
function W.InMyGuild(name)
	local k = W.Key(str(name))
	if not k or k == W.myKey then return false end
	if type(IsInGuild) ~= "function" or plain(call(IsInGuild)) ~= true then return false end
	local listed, offline = rosterHas(k)
	if listed then return true end
	local unsure = listed == nil or offline
	if unsure then askRoster() end
	if type(GetGuildInfo) ~= "function" then return false, unsure end
	local u = groupUnit(k)
	if not u then return false, unsure end
	local okM, myGuild, _, _, myRealm = pcall(GetGuildInfo, "player")
	local okT, theirGuild, _, _, theirRealm = pcall(GetGuildInfo, u)
	myGuild, theirGuild = okM and str(myGuild), okT and str(theirGuild)
	if not (myGuild and theirGuild) then return false, unsure end
	if myGuild ~= theirGuild then return false end
	return (str(myRealm) or "") == (str(theirRealm) or "")
end

-- (rider) Whether driver d's rides are on the house for us: the driver says so (D field 31) and is in our own
-- guild. Only words on the rider's screens: the driver's own check when it takes the ride decides. The guild
-- answer is kept 30 s per driver (screens ask on every paint).
-- (3.0.0) Said only of a driver on PROMISED or later. One before it asks its game once, as it takes the ride, and never asks for the
-- guild list: it may charge the fare after all. Theirs is shown as the ordinary fare; their yes then says that the ride is free.
local PROMISED = "3.0.0"
local guildSeen = {}
function W.GuildRideWith(d)
	if type(d) == "table" and type(d.raw) == "table" then d = d.raw end -- a screen's driver view (UI.Driver): its heard row
	if type(d) ~= "table" or not d.guildHouse or not d.key or not W.VerAtLeast(d.ver, PROMISED) then return false end
	local t = now()
	local kept = guildSeen[d.key]
	if kept and t - kept.at < 30 then return kept.yes end
	local yes = W.InMyGuild(d.name or d.key) == true
	guildSeen[d.key] = { at = t, yes = yes }
	return yes
end
W.On("PLAYER_GUILD_UPDATE", function() guildSeen = {} end)
W.On("GUILD_ROSTER_UPDATE", function() guildSeen = {} end)

-- Whether a request at `price` is fair: at least our price now, or a price we beaconed in
-- the last 150 s on the channel (NETK.PRICE_GRACE_WHISPER, 360 s, by whisper).
function W.PriceOk(price, current)
	price = localInt(price) or 0
	if price >= (current or 0) then return true end
	local t = now()
	local at = beaconedPrices[price]
	if at ~= nil and t - at <= NETK.DRIVER_TTL then return true end
	local wat = whisperPrices[price]
	return wat ~= nil and t - wat <= NETK.PRICE_GRACE_WHISPER
end

-- Whether we hear anyone else on the channel (sent as D's field 14, for the whisper
-- fallback's rejoin check): "1" or "0".
local function chanFlag()
	local t = fb.chanOthersAt
	return (t ~= nil and now() - t < 180 and W.OnNetwork()) and "1" or "0"
end

-- The fields of every question this client sends (a whispered Q, the channel's and the community's copy, the guild and
-- group route, the ring check): 1 the channel flag (first; nil: chanFlag(), "" on the channel itself), 2 "0" for a hidden
-- Pioneer emblem, 3 "1" for the VIG flag, 4 to 6 EMPTY, 7 my version (2.6.5). Fields 4 to 6 stay empty on purpose: 2.6.4
-- reads field 5 as "a list question" (l, s, d) and field 6 as codes, so anything there would turn a plain question into a
-- list question on a 2.6.4 driver. No released version reads field 7 (2.5.3 reads 1 and 2, 2.6.3 1 to 3, 2.6.4 also 5 and
-- 6; the decoder has no field count); a 2.6.5 driver reads it as "this asker reads tables and needs no name lists".
-- Field 8 is a 2.6.5 cold ask's id (Net.ChannelSlots fills it); 9 (2.8.2) the realm claim (W.RealmClaimTag), only with a
-- version, field 8 then "" (a cold ask's id needs 4 letters or digits: an empty one is no cold ask). 11 (2.9.6) "1" asks a
-- driver for the proof of their VIG mark (Net.Vig adds it).
function qArgs(first)
	if first == nil then first = chanFlag() end
	local emblemOff = W.EmblemFlag and W.EmblemFlag() -- 2.3.2: field 2 "0" (a hidden Pioneer emblem)
	local vig = W.VigFlag and W.VigFlag() -- 2.6.3: field 3 "1" (cosmetic VIG flag)
	local ver = type(W.VERSION) == "string" and W.Clean(W.VERSION, 12) or ""
	if ver == "" then -- (no version to say: the question as 2.6.4 sent it)
		if vig then return { first, emblemOff or "", vig } end
		if emblemOff then return { first, emblemOff } end
		return { first }
	end
	local claim = W.RealmClaimTag and W.RealmClaimTag()
	if claim then return { first, emblemOff or "", vig or "", "", "", "", ver, "", claim } end
	return { first, emblemOff or "", vig or "", "", "", "", ver }
end

-- Our internal realm as the game names it ("CAMWOW EU4 Realm 7"; Forever runs several per
-- ruleset, and the channel reaches only our own), cleaned to letters, digits and spaces,
-- 32 bytes at most; "" when unknown. Sent as D's field 15, for /wuber status (no logic).
function W.RealmHere()
	local r = type(GetRealmName) == "function" and str(call(GetRealmName)) or nil
	return W.CleanRealm(r)
end

function W.CleanRealm(r)
	r = str(r)
	if not r then return "" end
	r = r:gsub("[^%w ]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return r:sub(1, 32)
end

-- The fields of a D for beacon table b. Fields 17-22 only up to the last one in use (each "" when
-- unused below it), so a beacon without them is as before: 17 the summoner, 18 (2.3.0, PvP
-- "level:seconds") only while there is danger, 19 (round 9) "1" = riders see the ride passphrase,
-- 20 (2.3.2) "0" = this Pioneer hid their emblem (FX.Emblem; hide-only), 21 (2.3.4, FEAT-01) the
-- driver's average summon in whole seconds (only with 3 or more whole rides), 22 (2.4) the
-- driver's verified summons (1..99999, omitted when 0), 23 (driver list) the driver's note (Net.DriverList; only while set, and
-- left out of a beacon that would pass 250 bytes with it: nothing else is shortened for it).
-- 2.9.0, the D past field 22 (tail[7] to tail[16]; each "" below the last one in use): 23 the note, 24 "1" on call, 25 "1"
-- VIG, 26 the order number (Net.Transport writes it; empty here), 27 the place of LIVE in the walk (Net.ChannelScale), 28
-- riders ahead (1 or 2), 29 the realm type's 1-letter code, 30 GLOW UP's one character ("1".."9", "X", "0"), 31 "1" guild
-- rides on the house, 32 the realm claim (code and server id, as "B6939"). A reader takes each by its place and reads an
-- absent or garbled one as nothing; 2.8.2 and older read nothing past 31 (tests/beacon290/fields_test.lua: a driver's D of
-- each release against a rider of each).
-- 2.9.11: 35 drivers of my other name, passed on (Net.ChannelScale), only in a D on a channel of the walk.
-- to: who it goes to, for the realm type (typeHeldBack). on: the channel name it goes on (lower letters; nil: a whisper).
local function beaconArgs(b, to, on)
	local x = b.x and math.floor(b.x * 1000 + 0.5) or nil
	local y = b.y and math.floor(b.y * 1000 + 0.5) or nil
	-- (2.7.0) a flight master's town older copies do not know goes as its zone, as a 2.6.5 driver there sends it (W.PlaceWire);
	-- a 2.7.0 rider gets the town back from the position (W.PlaceFromBeacon)
	local dest, mapID = b.dest, b.mapID
	if W.PlaceWire then dest = W.PlaceWire(dest, true) end
	-- (2.9.9) up in the Ruins of Lordaeron the game shows the Undercity's map: the entrance goes on the map above ground, so
	-- that nobody takes a driver in the halls below for one up there (W.PlaceFromBeacon). An older copy still reads Undercity.
	-- (3.0.0) So it goes for a driver inside one of those new dungeons, where the game gives no place on a zone's map.
	local up = W.ExactPlace(b.dest or "")
	if up and up.r and up.x and (up.under == mapID or W.DoorAt(mapID, b.x, b.y) ~= up) and (W.DestHere()) == up.name then
		mapID, x, y = up.mapID, math.floor(up.x * 1000 + 0.5), math.floor(up.y * 1000 + 0.5)
	end
	local t = { dest, mapID, x, y, b.price, W.ServiceWire(b.service), b.state, b.team, b.seats, W.Faction(),
		W.WireVersion(), b.badge, b.queue, chanFlag(), W.RealmHere(), b.unlisted and "0" or "1" }
	local tail = { b.summoner, (b.danger or 0) > 0 and (b.danger .. ":" .. (b.dangerSecs or 0)) or nil,
		b.showPass and "1" or nil, (W.EmblemFlag and W.EmblemFlag()) or nil, b.avgSummon, b.rank }
	local note = Mod.noteWire and Mod.noteWire() or nil
	if type(note) == "string" and note ~= "" then tail[7] = note end
	if b.onCall then tail[8] = "1" end
	if W.VigFlag and W.VigFlag() == "1" then tail[9] = "1" end
	-- (2.6.5 Net.ChannelScale: field 27, the place of LIVE in the walk; field 26 is the whisper order number of
	-- Net.Transport, left empty here)
	if Mod.scaleWire then tail[11] = Mod.scaleWire() end
	-- (2.7.2: field 28 = riders ahead while open, 1 or 2; nil when off or 0); field 29 (tail[13]) is the 1-letter code for
	-- W.RulesetSure() (2.9.0: never a guess), field 32 (tail[16]) the realm claim, code and server id (W.RealmClaimTag)
	if b.ahead then tail[12] = b.ahead end
	local rs = not typeHeldBack(to) and W.RulesetSure() or nil
	tail[16] = rs and W.RealmClaimTag() or nil -- (nil: no known type, nothing sent; never field 30, which 2.8.2 kept for GLOW UP)
	local rsCode = rs and RULESET_TO_CODE[rs] or nil
	if rsCode then tail[13] = rsCode end
	-- (2.9.0) field 30 (tail[14]) = GLOW UP, one character: "1".."9" bars, "X" SUPERNOVA, "0" switched off; not lit: absent,
	-- so the D is byte for byte the 2.8.2 one (b.glow from Drive.Net netBeacon, DR.GlowWire)
	local glow = b.glow
	if type(glow) == "string" and glow:match("^[0-9X]$") then tail[14] = glow end
	-- (2.8.2) field 31 "1" = this driver's guild rides on the house (no guild name is sent; absent: off). Field 30 (tail[14]) is GLOW UP's (above)
	if b.guildHouse then tail[15] = "1" end
	-- (2.9.1) field 33 (tail[17]) "1" = WUBER HOUR active (nil when off so non-WUBER-HOUR beacons stay 32 fields)
	if b.wuberHour == true then tail[17] = "1" end
	-- (2.9.6) field 34 (tail[18]) "1" = I hold the proof of the VIG mark (Net.Vig)
	if W.VigProof and W.VigProof() then tail[18] = "1" end
	local last = 16
	for i = 1, 18 do if tail[i] ~= nil then last = 16 + i end end
	Mod.noteFull = nil
	if tail[7] ~= nil then
		-- the D with the note must fit in 250 bytes (AGENTS.md): else the note stays out of this beacon, every other field whole
		local size = 1 + 1 + #tostring(W.PROTO)
		for i = 1, 16 do size = size + 1 + #tostring(t[i] == nil and "" or t[i]) end
		for i = 1, last - 16 do size = size + 1 + #tostring(tail[i] == nil and "" or tail[i]) end
		if size > 250 then
			tail[7], Mod.noteFull = nil, true
			last = 16
			for i = 1, 18 do if tail[i] ~= nil then last = 16 + i end end
		end
	end
	for i = 17, last do
		local v = tail[i - 16]
		if v == nil then v = "" end
		t[i] = v
	end
	if on and Mod.scalePass then
		-- (what the 250 bytes leave, less the order number the outbox writes into field 26)
		local size = 1 + 1 + #tostring(W.PROTO) + 10 + (35 - last)
		for i = 1, last do size = size + 1 + #tostring(t[i] == nil and "" or t[i]) end
		local pass = size < 220 and Mod.scalePass(on, 250 - size) or nil
		if pass then
			for i = last + 1, 34 do t[i] = "" end
			t[35], last = pass, 35
		end
	end
	return unpack(t, 1, last)
end

-- Whether WuberNet looks cut off: not joined, or joined a minute or more and nobody but
-- ourselves heard there for 3 min (the community then gets every beacon).
function CX.isolated()
	if not W.OnNetwork() then return true end
	local since = fb.joinedAt
	if not since or now() - since < 60 then return false end
	return fb.chanOthersAt == nil or now() - fb.chanOthersAt >= 180
end

-- The community copy of beacon b (see "The Wuber community" for when).
function CX.beacon(b, changed)
	if not b or not W.CommunityIndex() then return false end
	local t = now()
	if not (changed or comm.force or not comm.online or CX.isolated() or t - comm.lastD >= CX.EVERY) then return false end
	if not CX.send("D", beaconArgs(b)) then return false end
	comm.force, comm.online, comm.lastD = false, true, t
	return true
end

-- The community channel just became usable: ask the drivers there, and beacon there.
function CX.found()
	comm.online = false
	CX.ping(now())
	local b = beaconFor(nil)
	if b then
		beaconedPrices[b.price] = now()
		CX.beacon(b, true)
	end
end

-- (2.6.5) Our D waits delay s (the 5 s gap, or Net.ChannelScale's hold). A wait already running that ends sooner is kept;
-- one that ends later gives way, so a price or place change held by a "still here" wait of minutes still gets its own
-- short look (B7's lone change); the timer given way, and any timer once our D went, does nothing. sig: our beacon's
-- signature now (tickBeacon asks again only when it changes).
local function holdBeacon(delay, sig)
	local due = now() + delay
	beacon.pendSig = sig
	if beacon.pending and beacon.dueAt and beacon.dueAt <= due then return end
	beacon.gen = (beacon.gen or 0) + 1
	local gen = beacon.gen
	beacon.pending, beacon.dueAt = true, due
	W.After(delay, function()
		if beacon.gen ~= gen then return end
		beacon.pending, beacon.dueAt = false, nil
		W.SendBeacon()
	end)
end

-- (2.9.9) Whether a driver's row tells of a ride on the way: riders ahead (field 28, sent while open and taking the next
-- rider) beyond those who only wait in the queue (field 13). It is that driver's DR.Busy, as the others can read it.
function Mod.Riding(d)
	return d.state == "open" and (tonumber(d.ahead) or 0) > (tonumber(d.queue) or 0)
end

-- (2.9.9) What the others last heard of us (state, dest, ver, queue, ahead), read from our own D as it came back on the channel
-- (Net.Inbox), so it changes when their rows do; nil while no beacon of ours is out, or once a row they heard then is too old.
local said
local saidOn = {} -- [channel name, lower] = { from, at }: when our own D first and last came back there
function Mod.OwnEcho(f)
	local t, l = now(), W.Mod("Net.ChannelSlots").echoOn
	said = { at = t }
	if l then
		local e = saidOn[l]
		if not e or t - e.at > NETK.DRIVER_TTL_WHISPER then e = { from = t } saidOn[l] = e end
		e.at = t
	end
	readPlace(said, f)
	readStand(said, f)
end
-- (3.0.0, Net.Inbox) A D or X under my name on the channel that I did not send: another server has a player of this name, and
-- riders read it as my word. While I am open and it says something else (closed, not open, a fare below the lowest, or my own
-- realm, where this name is mine alone, or none, which every Wuber that knows its own names), I say my D again: as a change, once in NETK.AGAIN_GAP s, whatever came meanwhile.
-- Never for a namesake's open D: two of them would answer each other for good.
NETK.AGAIN_GAP = 30
local againAt, againDue = -1e9, false
function Mod.heardOther(kind, f)
	local b = beacon.online and beaconFor(nil)
	if againDue or not b or b.state ~= "open" then return end
	local mine, realm = W.CleanRealm(W.RealmHere()), W.CleanRealm(f[15])
	if kind == "D" and f[7] == "open" and netInt(f[5], 0, NETK.MAX_PRICE, 0) >= W.MIN_PRICE_HEARD
		and (mine == "" or realm ~= "" and realm ~= mine) then return end
	againDue = true
	W.After(math.max(1, againAt + NETK.AGAIN_GAP - now()) + math.random(), function()
		againDue = false
		if not beacon.online then return end -- (closed meanwhile)
		againAt, beacon.sig = now(), nil
		W.SendBeacon()
	end)
end
function Mod.LastSaid()
	return beacon.online and said and now() - said.at <= NETK.DRIVER_TTL_WHISPER and said or nil
end

-- (2.9.9) The name of the walk a driver speaks on, by its place: a row's d.speaksOn (Net.ChannelScale: from their own D; false:
-- on none, their own words do not come back; nil: not known) and mine here (nil on WuberNet, which has no place).
function Mod.SpeakOn()
	local Sl = W.Mod("Net.ChannelSlots")
	return Sl.on() and Sl.placeOf(W.CHANNEL) or nil
end

-- (2.9.9) Whether a driver has a ride on the way, as their D told it on the name I speak on now: there all of us, their driver
-- too, hear the same words at the same moment. nil: not heard there lately, or they speak on another name by now. What only a
-- whisper told can be minutes old, and the others need not know it: it counts only while I am new here and they have not spoken
-- since (what they told before I came is what the others go by).
function Mod.RidesHere(d)
	local mine, e = Mod.SpeakOn(), d.chanOn and d.chanOn[W.CHANNEL:lower()]
	if not d.chanOn and d.via ~= "WHISPER" and not d.viaComm then return Mod.Riding(d) end
	if mine and d.speaksOn ~= nil and d.speaksOn ~= mine then return nil end
	if e and now() - e.at <= NETK.DRIVER_TTL_WHISPER then return e.rides end
	if mine and d.speaksOn == mine and Mod.HereFor() < NETK.SPEAKS_AGAIN then return Mod.Riding(d) end
	return nil
end

-- (2.9.9) Of a driver I do not hear on my name (RidesHere is nil): whether a ride of theirs may have been told on another one,
-- so that somebody there stands in and I do not hear of it. Then whether that name is another one than mine for sure (nobody I
-- hear on mine stands in then).
function Mod.RidesElsewhere(d)
	local on, mine = d.speaksOn, Mod.SpeakOn()
	if on == false then -- (nobody hears them now: only what they told before)
		for _, e in pairs(d.chanOn or {}) do if e.rides and now() - e.at <= NETK.DRIVER_TTL_WHISPER then return true, false end end
		return false, false
	end
	local here = Mod.HereFor()
	-- (not on my name; or they said so once, and I have not heard them there for longer than anybody is silent: gone on)
	if on and mine and (on ~= mine or here >= NETK.SPEAKS_AGAIN) then return true, true end
	-- (on my name, or nobody knows: a ride told here before I came, or told on no channel yet)
	return Mod.Riding(d) and here < NETK.RIDE_TOLD, false
end

-- (2.9.9) For how long (s) the others who speak on my name have heard me there: my own D comes back. 0: not now.
NETK.RIDE_TOLD = 120 -- s in which a driver with rides on the way says something of them on the channel
NETK.SPEAKS_AGAIN = 330 -- s in which an open driver says "still here" there (Net.ChannelScale K.EVERY, moved a little)
function Mod.HereFor()
	local e, t = saidOn[W.CHANNEL:lower()], now()
	return e and t - e.at <= NETK.DRIVER_TTL_WHISPER and t - e.from or 0
end

-- (2.9.9) Whether a driver may speak on my name as far as I know: heard there lately, or I have not been there for as long as a
-- word of theirs counts.
function Mod.MayBeHere(d)
	return Mod.RidesHere(d) ~= nil or Mod.HereFor() < NETK.DRIVER_TTL_WHISPER
end

-- (2.9.9) Whether the others who speak on my name count on me: my own D comes back there, and has for NETK.STAND_AFTER s (by
-- then I know who else is open, who told it before I came: they answered my question).
NETK.STAND_AFTER = 15
function Mod.HeardHere()
	if Mod.HereFor() < NETK.STAND_AFTER then return false end
	return Mod.SpeakOn() == nil or W.Mod("Net.ChannelSlots").place() ~= nil
end

-- Sends our beacon (D) now, or once 5 s have passed since the last; or X once if we have
-- just stopped driving. Returns whether a D was sent or is on its way.
function W.SendBeacon()
	local b = beaconFor(nil)
	if not b then
		W.Safe("signs", Mod.turnSigns)
		if beacon.online then
			beacon.online, beacon.sig, said, saidOn = false, nil, nil, {}
			W.SendChannel("X")
			if Mod.scaleClosed then W.Safe("second name", Mod.scaleClosed) end
		end
		-- (2.6.5, faction first: her X on WuberNet too, where the bridge spoke for 2.6.4 riders)
		local CS = W.Mod("Net.ChannelSlots")
		if CS.bridgeX then W.Safe("bridge X", CS.bridgeX) end
		if comm.online then
			comm.online = false
			CX.send("X")
		end
		return false
	end
	if not beacon.online then W.Safe("signs", Mod.turnSigns, b) end
	if not (W.OnNetwork() or W.CommunityIndex()) then return false end
	local wait = NETK.BEACON_GAP - (now() - beacon.at)
	if beacon.online and wait > 0 then
		holdBeacon(wait, signature(b))
		return true
	end
	local changed = not beacon.online or signature(b) ~= beacon.sig
	-- (2.9.11: a D brought forward for news of another driver, which somebody else has passed on by now: not needed)
	local news = not changed and now() < (beacon.nextAt or 0) and Mod.scaleNews ~= nil
	if news and Mod.scaleNews() then
		beacon.forNews = true
	elseif news and beacon.forNews then
		beacon.forNews = nil
		return false
	else
		news = false
	end
	local hold = Mod.scaleHold and Mod.scaleHold(changed or news, not beacon.online) or 0 -- (2.6.5 Net.ChannelScale)
	if hold > 0 then
		holdBeacon(hold, signature(b))
		return true
	end
	beacon.gen, beacon.pending, beacon.dueAt, beacon.pendSig = (beacon.gen or 0) + 1, false, nil, nil -- (a timer still out is spent)
	beacon.forNews = nil
	if Mod.scaleThere then W.Safe("second name", Mod.scaleThere, changed) end -- (2.9.11: due on my second name as well)
	W.SendChannel("D", beaconArgs(b, "", (W.CHANNEL or ""):lower()))
	if not typeHeldBack("") then claims.told, claims.toldAt = W.RulesetSure(), now() end
	if Mod.sentD then W.Safe("vig", Mod.sentD) end
	CX.beacon(b, changed)
	-- (changed: this D, or one before it the channel budget dropped (Net.Channels' dirty mark), was a change)
	local CHd = W.CHANNEL_CYCLE_ON and W.Mod("Net.Channels")
	local unsent = beacon.changed == true and type(CHd) == "table" and CHd.dirty == true
	beacon.online, beacon.sig, beacon.at, beacon.changed = true, signature(b), now(), (changed or unsent) == true
	beacon.nextAt = now() + ((Mod.scaleEvery and Mod.scaleEvery()) or (NETK.BEACON_EVERY + (math.random() * 2 - 1) * NETK.BEACON_JITTER))
	beaconedPrices[b.price] = now()
	return true
end

---------------------------------------------------------------------------
-- Being a driver: the whisper fallback (riders who can't hear us on the channel)
---------------------------------------------------------------------------

local fallbackWaiting = TransportMod.answersWaiting -- (2.6.5: a waiting K, which goes last, no longer holds an answer back)

NETK.RIDER_KEEP = 330   -- a rider who whispered us a Q is told when we open or close for this long (5.5 min: riders ask a quiet driver every 5 min)
NETK.PUSH_MAX = 600     -- memory cap of fb.riders (oldest go first)
NETK.REPLY_QUIET = 5    -- (2.6.6) one whispered answer per rider per this many seconds: from then on her question gets my D again
NETK.BOOKED_FOR = 600   -- a rider who booked with us gets no answers or notices for this long
NETK.CLOSED_X = 660     -- (2.6.5) a table asker in this long after I closed gets my X (once each; 3.0.3: 300 before, and a row lives 660)
NETK.TURN_WAIT = 6      -- (2.6.5) ... one waiting this long goes before first questions (newest first, she would starve under load)
NETK.TURN_HELD = 13     -- (3.0.0) ... of one who holds my row: behind the first questions until it waited this long; then it goes before all, ...
NETK.TURN_HELD_GAP = 10 -- (3.0.0) ... the oldest one, once in this long: a table is up to four whispers
NETK.TURN_LATE = 20     -- (2.6.5) a table question not answered this long after it came gets a plain answer (the D)
NETK.TURN_BUSY = 4      -- (2.6.5) more askers than this waiting (open-notices do not count): a table asker who lacks my D gets the D alone (her next turn brings the table)
NETK.TURN_D_KEEP = 300  -- (2.6.5) a table asker whispered my D this lately holds it: her table goes alone (its own row has state, price)
NETK.TURN_D_SAME = 5    -- (2.6.6) ... and one whispered this same D this lately (still on its way) gets no second one

-- Our beacon by addon whisper to one rider. Returns whether it was queued. asked: she asked for it herself (2.6.6:
-- Net.Transport askedAgain).
local function whisperBeacon(addr, b, asked)
	if not b then return false end
	if asked then TransportMod.askedAgain(addr, NETK.REPLY_QUIET) end
	if not whisperKind(addr, "D", beaconArgs(b, W.Key(addr))) then return false end
	local t = now()
	beaconedPrices[b.price] = t
	whisperPrices[b.price] = t
	return true
end

-- Whether a rider has a ride with us: they asked us for a ride (R) or their ride with us ended
-- paid/done in the last 10 min (fb.booked), or we accepted their request.
local function hasRide(key)
	local at = fb.booked[key]
	if at and now() - at < NETK.BOOKED_FOR then return true end
	fb.booked[key] = nil
	for _, r in ipairs(W.incoming) do
		if r.buyerKey == key and r.state == "accepted" then return true end
	end
	return false
end

-- Whether a rider has booked already: a ride with us, or they are in our group.
local function booked(key)
	return hasRide(key) or W.InGroupWith(key)
end
W.RiderBooked = booked

-- Booked, unless that ride ended before this question: whether a rider who asked us gets no answer and no pushes
-- (the list questions use this too). asked: when the question arrived; without it, the rider's last whispered Q. Not the group
-- check: a rider with a ride under way never sends a Q (W.WhisperRound), so a group member who asks is not riding
-- with us (a player's own second account, grouped on another layer) and is answered like any rider.
local function askerBooked(key, asked)
	-- 2.6.5: a ride with us that ended (paid/done) holds back pushes, not the answer to a question the rider asks after it
	-- ended: they look for a driver again (the 12 Dec steps: six questions in the 10 minutes after a ride, none answered)
	local ended = fb.ended and fb.ended[key]
	asked = asked or (fb.riders[key] and fb.riders[key].at)
	if ended and asked and fb.booked[key] == ended and asked > ended then
		for _, x in ipairs(W.incoming) do
			if x.buyerKey == key and x.state == "accepted" then return true end
		end
		return false
	end
	return hasRide(key)
end

local owed = {} -- [key] = { key, addr, at, repeats, turn }: riders we owe our beacon (or X); turn: a table question's fields
local told = {} -- [key] = { sig, at, rest, paused }: beacon signature (or "X") we last whispered them, when, restSig of that D, and
-- whether that D (3.0.3: or the table after it) said that I take nobody for now
local closedAt -- (2.6.5) when I last closed
local heldAt = -1e9 -- (3.0.0) when a table last went before the first questions to one who holds my row (NETK.TURN_HELD_GAP)

-- What my D says that the own row of a table does not (the table's own row carries state and price): when it differs from
-- what an asker was told, her table goes with my D.
local function restSig(b)
	return sigWith(b, "", "")
end

-- (2.6.5) The answer to a table question: ONE whisper, my table (hook slot Mod.turnTable, my own row in it). My D goes before
-- it only when this asker does not hold my current one (none whispered her in NETK.TURN_D_KEEP s, or it changed beyond state
-- and price), and alone when the table would name nobody else; never the same D twice to one asker in NETK.TURN_D_SAME s. It goes on the footing of a plain answer (drainOwed: the same
-- order, watermark and outbox), never staged behind other work. Returns the whispers queued (0: nothing owed now; false: the
-- outbox refused all of it, so she stays owed) and whether my D went. The table's went() runs only when a table message left.
local function turnAnswer(r, rb, t, busy)
	local prev = told[r.key]
	local held = type(r.turn) == "table" and r.turn[10] == "1" -- (her question says she holds my row: a lost D is sent again)
	local same = prev and prev.sig == signature(rb) and t - prev.at < NETK.TURN_D_SAME -- (a repeated question costs no second D)
	local dDue = not same and not (held and prev and prev.sig ~= "X" and t - prev.at < NETK.TURN_D_KEEP and prev.rest == restSig(rb))
	local msgs, others, went
	if type(Mod.turnTable) == "function" then msgs, others, went = Mod.turnTable(r.key, r.turn, rb, t) end
	if dDue and (busy or not msgs or others == 0) then return whisperBeacon(r.addr, rb, true) and 1 or false, true end
	if not msgs then return 0, false end
	local n = 0
	if dDue then
		if not whisperBeacon(r.addr, rb, true) then return false end
		n = 1
	end
	local tabled = false
	for _, m in ipairs(msgs) do
		if W.SendTo(r.addr, m[1], unpack(m, 2, table.maxn(m))) ~= false then n, tabled = n + 1, true end
	end
	if tabled then went() elseif n == 0 then return false end
	return n, dDue
end

-- (2.9.8) A player of this server who says another type than my D on the channel named in the last NETK.REACH_PING_GAP s left me
-- out then, and passes over my D there for that long. My D as it is now, without that type, goes to them by whisper, which is
-- read at once: once each, as an open notice (after every answer), only while they were heard in the last NETK.RIDER_KEEP s.
local healed = {}
function Mod.typeHeal(key)
	local t, told0 = now(), claims.told
	local at, addr = claims.at[key], claims.addr[key]
	if not (told0 and addr) or claims.by[key] == told0 or healed[key] == told0 or owed[key] then return end
	if t - claims.toldAt > NETK.REACH_PING_GAP or t - at > NETK.RIDER_KEEP or askerBooked(key) then return end
	local b = beaconFor(nil)
	if not b then return end
	healed[key] = told0
	if told[key] and told[key].sig == signature(b) and t - told[key].at < NETK.RIDER_KEEP then return end -- (she has it)
	owed[key] = { key = key, addr = addr, at = t, repeats = 0, notice = true }
end

local function pruneRiders(t)
	local count = 0
	for key, r in pairs(fb.riders) do
		if t - r.at > NETK.RIDER_KEEP then
			fb.riders[key] = nil
		else
			count = count + 1
		end
	end
	if count > NETK.PUSH_MAX then
		local list = {}
		for _, r in pairs(fb.riders) do list[#list + 1] = r end
		table.sort(list, function(a, b)
			if a.at ~= b.at then return a.at < b.at end
			return a.key < b.key
		end)
		for i = 1, count - NETK.PUSH_MAX do
			fb.riders[list[i].key] = nil
		end
	end
	local toldKeep = math.max(NETK.RIDER_KEEP or 0, NETK.TURN_D_KEEP or 0)
	for key, v in pairs(told) do
		if t - v.at > toldKeep then told[key] = nil end
	end
end

-- (2.9.15) Whether anybody waits for an answer who has no row of mine: neither did I tell them one, nor do they say that they have one
-- (a table question's field 10, or r.holds). They wait here, outside the outbox, so whatever goes straight into it would overtake them:
-- Net.Vig asks before a proof goes.
function Mod.firstOwed()
	for key, r in pairs(owed) do
		if not (r.notice or r.holds or r.turn and r.turn[10] == "1" or told[key] and told[key].sig ~= "X") then return true end
	end
	return false
end

-- Drains owed riders at the outbox's own pace, topping up to a watermark of 2 waiting whispers.
-- Order: repeat askers (untold) newest first, first-time askers (untold) newest first, already-told newest first; then, only
-- when no question waits for its answer, the open and close notices (r.notice) newest first.
local function drainOwed(base)
	if not next(owed) then return end
	local slots = 2 - fallbackWaiting()
	if slots <= 0 then return end
	local t = now()
	local list, tiers, due = {}, {}, nil
	-- One beacon for the whole sorting pass, built when the first rider needs it: beaconFor(key) builds the same beacon
	-- again for every rider (hundreds a second while many are owed), and only who may see it differs by rider.
	local b0, sig0, built = base, base and signature(base) or nil, base ~= nil
	for key, r in pairs(owed) do
		if r.turn and t - r.at > NETK.TURN_LATE then r.turn, r.late = nil, true end -- (too late for my table: a plain answer, never none)
		-- (2.6.5: a "closed" notice still waiting for a driver I no longer hold is dropped: she closed too, or her row lapsed)
		if t - r.at > NETK.RIDER_KEEP or askerBooked(key, r.at) or (r.notice and r.driver and not (W.drivers[key] and not W.drivers[key].told)) then
			owed[key] = nil
		else
			list[#list + 1] = r
			if not built then
				built = true
				b0 = W.DriverBeacon()
				sig0 = b0 and signature(b0) or nil
			end
			local sig = (b0 and not (b0.only and not b0.only[key])) and sig0 or "X" -- (as beaconFor(key) and its signature)
			if r.notice then
				tiers[key] = r.driver and 0 or 4 -- (2.6.5: a driver I hold hears that I closed before any rider)
			elseif r.turn then
				-- (a table question ranks as a first question; one that has waited NETK.TURN_WAIT s goes before them: she fails over at 12 s)
				-- (3.0.0: not one who holds my row: any driver can tell them of the others, and my D comes from nobody else. But they
				-- may know no other driver: before it runs out, due goes first)
				local held = r.turn[10] == "1"
				tiers[key] = held and 2.5 or t - r.at >= NETK.TURN_WAIT and 1 or 2
				if held and t - r.at >= NETK.TURN_HELD and t - heldAt >= NETK.TURN_HELD_GAP
					and (not due or r.at < due.at or r.at == due.at and key < due.key) then due = r end
			elseif r.holds then
				tiers[key] = 2.5 -- (2.9.15: they have an older row of mine: after those who have none, before the already-told)
			elseif told[key] and told[key].sig == sig then
				tiers[key] = 3
			elseif (r.repeats or 0) > 0 then
				tiers[key] = 1
			else
				tiers[key] = 2
			end
		end
	end
	if #list == 0 then return end
	if due then tiers[due.key] = 0.5 end
	table.sort(list, function(a, b)
		local ta, tb = tiers[a.key], tiers[b.key]
		if ta ~= tb then return ta < tb end
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	local sentCount, asking = 0, 0
	for _, r in ipairs(list) do
		if not r.notice then asking = asking + 1 end -- (only askers make her busy: open-notices wait behind every question)
	end
	for _, r in ipairs(list) do
		if sentCount >= slots then break end
		t = now()
		if t - r.at > NETK.RIDER_KEEP or askerBooked(r.key, r.at) then
			owed[r.key] = nil
		else
			local rb = beaconFor(r.key)
			local sig = rb and signature(rb) or "X"
			local sent, n, dSent = false, 1, true
			if r.refused then TransportMod.askedAgain(r.addr, 0) end
			if rb and r.turn then
				n, dSent = turnAnswer(r, rb, t, r ~= due and asking > NETK.TURN_BUSY) -- (due: the table, not my row alone once more)
				sent = n ~= false
				if sent and n > 0 and r == due then heldAt = t end
			elseif rb and r.late and told[r.key] and told[r.key].sig == sig and told[r.key].at > r.at - NETK.TURN_D_SAME then
				sent, n, dSent = true, 0, false -- (a late table question: this same D went to her since she asked, or just before)
			elseif rb then
				sent = whisperBeacon(r.addr, rb, not r.notice)
			else
				sent = whisperKind(r.addr, "X")
			end
			if sent then
				owed[r.key] = nil
				if dSent then told[r.key] = { sig = sig, at = t, rest = rb and restSig(rb) or nil, paused = rb ~= nil and rb.state == "paused" }
				elseif rb and n > 0 and told[r.key] then told[r.key].paused = rb.state == "paused" end -- (my own row in the table)
				fb.replyAt[r.key] = t
				sentCount = sentCount + n
			elseif BaseMod.away(r.key, t) then
				owed[r.key] = nil -- (her name bounced: the send was held back, not the outbox full; the others behind her go on)
			else
				break
			end
		end
	end
end

-- Q by whisper: a rider who can't hear the channel asks us. Recorded in fb.riders (unless noPush
-- for guild/group) and owed our beacon if we are driving, drained at the outbox's pace. turn (2.6.5): the fields of a table
-- question (the list build's hook in Net.Inbox): she is owed my table instead (turnAnswer), never held back by the 15 s quiet.
-- holds (2.9.15): they say that they hold a row of mine, and it is another one by now (Net.Vig asked).
local function heardWhisperPing(addr, key, noPush, turn, holds)
	local t = now()
	if not noPush then fb.riders[key] = { key = key, addr = addr, at = t } end
	if askerBooked(key, t) then
		owed[key] = nil
		return
	end
	local b = beaconFor(key)
	if not b then
		-- (2.6.5) closed lately: a table asker gets my X, once, so the rows of me she holds go at once
		local prev = told[key]
		if turn and closedAt and t - closedAt < NETK.CLOSED_X and not (prev and prev.sig == "X" and prev.at >= closedAt) then
			owed[key] = { key = key, addr = addr, at = t, repeats = 0 }
			drainOwed()
		end
		return
	end
	local sig = signature(b)
	local prev = told[key]
	if not turn and prev and prev.sig == sig and t - prev.at < NETK.REPLY_QUIET then return end
	local cur = owed[key]
	if cur then
		cur.addr = addr
		cur.at = t
		cur.notice = nil -- (she asked: an answer now)
		cur.turn, cur.late = turn, nil
		cur.holds = holds and (cur.holds or (cur.repeats or 0) == 0 and prev ~= nil) or nil -- (2.9.15: who waits for a first answer keeps their place)
		if not (prev and prev.sig == sig) then
			cur.repeats = (cur.repeats or 0) + 1
		end
	else
		owed[key] = { key = key, addr = addr, at = t, repeats = 0, turn = turn, holds = holds }
	end
	drainOwed(b) -- (b: the whole beacon, just built)
end

-- (3.0.3) A rider was told "closed" (Net.Requests): I am closed, paused, or summon somewhere else than they think. They still list me as
-- I was, so my last word never reached them, and the refusal alone leaves that row in every Wuber before 3.0.3: my X or my D as it is
-- goes with it, from the queue of the notices below. And they are one of those who hear when I open again: a "closed" still waiting in
-- the outbox by then would be the last word they had of me.
function Mod.sayClosed(addr, key)
	fb.riders[key] = { key = key, addr = addr, at = now() }
	if not owed[key] then owed[key] = { key = key, addr = addr, at = now(), repeats = 0, notice = true } end
	owed[key].refused = true -- (what I whispered them before did not reach them: it goes with the same words too)
end

-- Every second: we went online or offline -> every rider who asked by whisper in the last 5.5 min
-- is owed our D (or X), once, behind every answer, drained at the outbox's pace up to a watermark of
-- 2 waiting whispers. A change while we are online (busy, price, dest) is not sent to them: nothing
-- unasked. She hears it when she asks again.
-- (3.0.3) But that we take nobody for now (a pause, no Soul Shards), and that we do again, is sent the same way, to those who were last
-- told otherwise: who hears no channel of ours kept us as open until their next question, 5 minutes on, and whispered us for a ride.
-- At once, then once in NETK.PAUSE_GAP s; a rider with a ride of ours hears nothing of it. Whom a round told of the pause is told of its
-- end too (push.held), also when their question is older than NETK.RIDER_KEEP by then: else a short pause would last for minutes there.
NETK.PAUSE_GAP = 30
NETK.PAUSE_GAP_MAX = 120
-- paused: as it was a second ago; due: it changed since the last round; at: when that was; held: [key] = { addr, at }
local push = { online = false, held = {} }
local function pushOver(t)
	for key, h in pairs(push.held) do
		local prev = told[key]
		if t - h.at < NETK.DRIVER_TTL_WHISPER and not (prev and prev.paused == false) and not owed[key] and not askerBooked(key) then
			owed[key] = { key = key, addr = h.addr, at = t, repeats = 0, notice = true }
		end
	end
	push.held = {}
end
local function pushPause(b, t)
	local paused = b.state == "paused"
	if paused ~= push.paused then push.paused, push.due = paused, true end
	if not push.due or push.at and t - push.at < (push.gap or NETK.PAUSE_GAP) then return end
	-- (who pauses and goes on again and again, short of Soul Shards say, tells it less and less often: every round is a whisper to each)
	local again = push.at and t - push.at < 2 * (push.gap or NETK.PAUSE_GAP)
	push.gap = again and math.min(2 * (push.gap or NETK.PAUSE_GAP), NETK.PAUSE_GAP_MAX) or NETK.PAUSE_GAP
	push.due, push.at = nil, t
	if not paused then pushOver(t) end
	for key, r in pairs(fb.riders) do
		local prev = told[key]
		if prev and prev.sig ~= "X" and prev.paused ~= paused and not owed[key] and not askerBooked(key) then
			owed[key] = { key = key, addr = r.addr, at = r.at, repeats = 0, notice = true }
			if paused then push.held[key] = { addr = r.addr, at = t } end
		end
	end
end
-- (3.0.3) I close (b: none) or open: my whispers that still wait for somebody and say otherwise leave as what is true now (Net.Transport
-- turnSigns), or who heard my X on the channel a moment ago has me as open again. Closed and open again within a second, the tick below
-- saw neither: whom my X was said to (push.turned) is told that I am open.
function Mod.turnSigns(b)
	TransportMod.turnSigns(b and "X" or "D", function(key, addr)
		local mine, t = beaconFor(key), now()
		if (mine ~= nil) ~= (b ~= nil) then return nil end
		if b then
			told[key] = { sig = signature(mine), at = t, rest = restSig(mine), paused = mine.state == "paused" }
			beaconedPrices[mine.price], whisperPrices[mine.price] = t, t
			return W.Encode("D", beaconArgs(mine, key))
		end
		told[key] = { sig = "X", at = t }
		push.turned = push.turned or {}
		push.turned[key] = addr
		return W.Encode("X")
	end)
end
local function tickPush(b)
	local t = now()
	pruneRiders(t)
	local turned = push.turned
	push.turned = nil
	for key, addr in pairs(b and turned or {}) do
		if told[key] and told[key].sig == "X" and not owed[key] and not askerBooked(key) then
			owed[key] = { key = key, addr = addr, at = t, repeats = 0, notice = true }
		end
	end
	if not b then
		if push.online then
			push.online, closedAt = false, t
			if Mod.turnTable then
				-- (2.6.5) the drivers I hold first-hand are told first: their tables tell everybody else
				for key, d in pairs(W.drivers) do
					-- (d.via: her own D reached me, by whisper or channel; it lives as long as her row. A row merely staged on
					-- screen, the test addon's Auto check, has none and is nobody to whisper)
					if not d.told and d.heard and d.via and not owed[key] then
						owed[key] = { key = key, addr = d.addr or d.name, at = t, repeats = 0, notice = true, driver = true }
					end
				end
			end
			for key, r in pairs(fb.riders) do
				if not askerBooked(key) and not owed[key] then
					owed[key] = { key = key, addr = r.addr, at = r.at, repeats = 0, notice = true }
				end
			end
		end
		drainOwed()
		return
	end
	if push.online then
		pushPause(b, t)
	else
		push.online, push.paused, push.due, push.at, push.gap = true, b.state == "paused", nil, nil, nil
		if not push.paused then pushOver(t) end
		local sig = signature(b)
		for key, r in pairs(fb.riders) do
			local prev = told[key]
			if not askerBooked(key) and not owed[key] and not (prev and prev.sig == sig) then
				owed[key] = { key = key, addr = r.addr, at = r.at, repeats = 0, notice = true }
			end
		end
	end
	drainOwed()
end

-- HUNT-112: a rider who asks us by whisper (another copy of the channel: no channel D reaches
-- them) and rides with us now gets no notices (booked), so a change of the passphrase flag (D
-- field 19) goes to such riders alone: our D by whisper, once per change (a refused send is
-- tried again after BEACON_GAP; HUNT-125: also a rider we only know from his booking, who never
-- heard a beacon and so starts as "told nothing"). A rider stays on this list while the ride lasts, also once
-- their last Q is older than RIDER_KEEP.
local passTold = {} -- [key] = { addr, on (the flag they last heard), at (last try) }
-- group: this tick's group (see tickPass). Every rider who whispered us in the last 5.5 minutes is asked about once a
-- second, hundreds on a busy evening: the group is walked once a tick (TransportMod.groupKeys), not once a rider. The
-- answer is W.InGroupWith's own; a W.InGroupWith somebody replaced is asked as before.
local function ridingWithUs(key, group)
	for _, r in ipairs(W.incoming) do
		if r.buyerKey == key and r.state == "accepted" then return true end
	end
	if W.InGroupWith ~= TransportMod.inGroupWith then return W.InGroupWith(key) end
	if not group.keys then group.keys = TransportMod.groupKeys() end
	if next(group.keys) == nil then return false end
	key = key and W.Key(key)
	return key ~= nil and group.keys[key] == true
end
local passGroup = {} -- reused across ticks (.keys: filled by the first rider asked about)
local function tickPass(b)
	local on, t = b and b.showPass == true or false, now()
	passGroup.keys = nil -- so a tick with nobody to ask walks nothing
	for key in pairs(passTold) do
		if not ridingWithUs(key, passGroup) then passTold[key] = nil end
	end
	for key, r in pairs(fb.riders) do
		if not passTold[key] and ridingWithUs(key, passGroup) then passTold[key] = { addr = r.addr, on = on, at = -1000 } end
	end
	-- HUNT-125: a rider who booked from our [Wuber] advert alone never asked (no fb.riders row) and
	-- never heard our beacon: he has heard nothing, so the flag goes to him once it is on
	for _, r in ipairs(W.incoming) do
		local key = r.buyerKey
		if key and r.state == "accepted" and not passTold[key] and r.buyer then passTold[key] = { addr = r.buyer, on = false, at = -1000 } end
	end
	if not b then return end
	for key, p in pairs(passTold) do
		if p.on ~= on and t - p.at >= NETK.BEACON_GAP then
			p.at = t
			if whisperBeacon(p.addr, beaconFor(key)) then p.on = on end
		end
	end
end

-- A private beacon (see beaconFor) by whisper to the riders it names: on a change, or every
-- BEACON_EVERY; one per rider per BEACON_GAP.
local privateSent = {} -- [key] = { at, sig }
local function tickPrivate(b)
	if not (b and b.only) then
		if next(privateSent) ~= nil then
			for k in pairs(privateSent) do privateSent[k] = nil end
		end
		return
	end
	local sig, t = signature(b), now()
	for key, name in pairs(b.only) do
		local last = privateSent[key]
		if type(name) == "string" and (not last or ((last.sig ~= sig or t - last.at >= NETK.BEACON_EVERY) and t - last.at >= NETK.BEACON_GAP)) then
			privateSent[key] = { at = t, sig = sig }
			whisperBeacon(name, b)
		end
	end
end

local function runTickBeacon(raw)
	tickPrivate(raw)
	local b = (raw and not raw.only) and raw or nil
	if W.RINGS_ON then W.Mod("Net.Rings").tick(b, signature, beaconArgs) end -- rings
	if W.RINGS_ON then W.Mod("Net.RingList").tick(b or false) end -- rings
	if W.RINGS_ON then W.Mod("Net.RingRider").tick() end -- rings
	tickPush(b)
	tickPass(b)
	if W.TickAnnounce then W.TickAnnounce(b) end
	return b
end

local function tickBeacon()
	local raw = driverBeacon(tickNorm)
	tickBOn, tickB = true, raw
	local ok, res = pcall(runTickBeacon, raw)
	tickBOn, tickB = false, nil
	if not ok then error(res, 0) end
	local b = res
	if not b then
		if beacon.online then W.SendBeacon() end
		return
	end
	local sig = signature(b)
	-- (a wait running for this same beacon: nothing new; a change while it runs is looked at at once, holdBeacon)
	if (beacon.pending and beacon.pendSig == sig) or not (W.OnNetwork() or W.CommunityIndex()) then return end
	-- (Net.Channels, B5 v2) a D of hers was dropped (budget, hold, an outage's rest): her newest D goes once, as soon as
	-- one would pass
	local CH = W.CHANNEL_CYCLE_ON and W.Mod("Net.Channels")
	if CH and CH.dirty and W.OnNetwork() and CH.room and CH.room() then
		CH.dirty = false
		if CH.dirtySent then CH.dirtySent() end
		-- (the dropped D was a change: it goes again as one, not as an unchanged "still here", Net.ChannelScale)
		if beacon.changed then beacon.sig = nil end
		W.SendBeacon()
		return
	end
	if not beacon.online or sig ~= beacon.sig or now() >= beacon.nextAt then
		W.SendBeacon()
		return
	end
end

-- (2.9.11, Net.ChannelScale) My D on the second name I hold (l: in lower letters). Returns whether it was queued.
function Mod.dThere(name, l)
	local b = beaconFor(nil)
	return b ~= nil and beacon.online == true and W.SendChannelOn(name, "D", beaconArgs(b, "", l)) == true
end

-- (2.9.11, Net.ChannelScale) My D on LIVE is due now: a copy has just gone on its own.
function Mod.dSoon()
	if beacon.online then beacon.nextAt = math.min(beacon.nextAt or 0, now()) end
end

-- Net.Channels' test of a name (B8 v2): her unchanged D on that name, past NETK.BEACON_GAP (it goes through the channel
-- budget like any). Returns whether it was queued (false: not an open driver, or not in that channel).
function W.ChannelTestD(name)
	local b = beaconFor(nil)
	if not b or type(W.SendChannelOn) ~= "function" then return false end
	return W.SendChannelOn(name, "D", beaconArgs(b, "")) == true
end

-- A rider asked "who's driving?". Every Q gets an answer (a rider who just arrived missed
-- the last beacon), but a driver answers at most one Q per Q_QUIET seconds: riders hold
-- their own Q for 20 s after hearing any, so this keeps a crowd from flooding the channel.
local replyPending, lastQReply = false, -1000
local function heardPing(viaComm, chanName, localID)
	-- (2.6.5, faction first) a Q heard on WuberNet is a 2.6.4 rider's: answered there by the bridge (Net.ChannelSlots), the
	-- old way, never on her LIVE
	local CS = not viaComm and W.Mod("Net.ChannelSlots")
	if CS and CS.bridgeAnswer and CS.bridgeAnswer(chanName, localID) then return end
	if viaComm then
		-- a Q over the community: answered there alone, with the same quiet time
		comm.lastQHeard = now()
		if comm.replyPending or not beaconFor(nil) or now() - comm.lastQReply < NETK.Q_QUIET then return end
		comm.replyPending, comm.lastQReply = true, now()
		W.After(0.5 + math.random() * 2.5, function()
			comm.replyPending = false
			local b = beaconFor(nil)
			if b and CX.beacon(b, true) then beaconedPrices[b.price] = now() end
		end)
		return
	end
	lastQHeard = now()
	local b = beaconFor(nil)
	if replyPending or not b then return end
	if now() - lastQReply < NETK.Q_QUIET then return end
	replyPending = true
	lastQReply = now()
	-- (our unchanged D went on the channel in the last 25 s: answer
	-- later and further apart, so one Q doesn't set off every driver's beacon at once)
	local recent = beacon.online and now() - beacon.at < 25 and signature(b) == beacon.sig
	local delay = recent and (1.5 + math.random() * 5.5) or (0.5 + math.random() * 2.5)
	W.After(delay, function()
		replyPending = false
		W.SendBeacon()
	end)
end

BaseMod.onJoined = function()
	if fb.pingLost then lastPing, fb.pingLost = -1000, nil end -- (a refused join: the question before it was lost)
	channelPing() -- just arrived: ask the drivers where they are
	-- (2.6.5: a rider's channel Q is held; a rider who lists nobody sends her cold ask instead, Net.ChannelSlots)
	local slots = W.Mod("Net.ChannelSlots")
	if slots and slots.coldAsk then W.Safe("cold ask", slots.coldAsk, true) end
	beacon.online = false -- a new channel session: the first beacon goes at once
	W.SendBeacon()
end

-- Driver mode on or off for a Warlock without a provider: sets W.Char().drive, fires
-- "SETTINGS" ("drive") and beacons (or sends X) at once. Returns true, or false and why
-- ("provider", "class").
function W.SetDriving(on)
	if W.Provider() then return false, "provider" end
	if on and not W.IsWarlock() then return false, "class" end
	W.Char().drive = on and true or false
	W.Fire("SETTINGS", "drive")
	W.SendBeacon()
	return true
end

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.qArgs = qArgs
Mod.askerBooked = askerBooked
Mod.beaconFor, Mod.chanFlag, Mod.driverTTL, Mod.heardBeacon, Mod.heardPing, Mod.heardWhisperPing, Mod.impl = beaconFor, chanFlag, driverTTL, heardBeacon, heardPing, heardWhisperPing, impl
Mod.tickBeacon, Mod.whisperBeacon = tickBeacon, whisperBeacon
Mod.signature = signature -- (2.6.5, Net.ChannelSlots' bridge: a change goes on WuberNet at once)
-- 2.9.0 GLOW UP: the bars-to-tier sum for both sides (0..4); "X" or 10 = SUPERNOVA
function W.GlowTier(bars)
	if bars == "X" then return 4 end
	bars = tonumber(bars) or 0
	local tiers = W.GLOW and W.GLOW.TIERS or { 1, 3, 6, 10 }
	for i = #tiers, 1, -1 do
		if bars >= tiers[i] then return i end
	end
	return 0
end

-- a heard driver's row, or nil (nobody, or hidden by this player)
local function glowRow(key)
	local d = W.drivers and W.drivers[key]
	if type(d) ~= "table" or W.IsHidden(key) then return nil end
	return d
end

-- W.GlowOf(key) -> tier 0..4, bars (nil when unknown): the own character from DR.GlowInfo, anyone else from
-- W.drivers[key].glow (field 30; nil, "0", hidden or a stale row: 0)
function W.GlowOf(key)
	if key == nil then return 0, nil end
	if key == W.myKey then
		local DR = W.Drive
		-- (DR.GlowTierNow makes no table: the over-head sweep asks this every 2 s; Drive.Glow missing: 0)
		if type(DR) ~= "table" or type(DR.GlowTierNow) ~= "function" then return 0, nil end
		local tier, bars = DR.GlowTierNow()
		return tonumber(tier) or 0, bars
	end
	local d = glowRow(key)
	if not d or d.glow == nil or d.glow == "0" then return 0, nil end
	if not W.VerAtLeast(d.ver, W.GLOW.VER) then return 0, nil end
	local bars = d.glow == "X" and 10 or tonumber(d.glow)
	return d.glowTier or W.GlowTier(bars), bars
end

Mod.glowRow = glowRow -- (Drive.Glow: is this driver known)

Mod.beaconArgs = beaconArgs -- (2.6.5, Net.ChannelSlots: a public D when her cold answers are spent)
