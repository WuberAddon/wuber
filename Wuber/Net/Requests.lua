-- Module: Net.Requests
-- Purpose: Driver side of a ride: incoming R, accept/decline, stages, queue places, cancels and
--   ratings (W.AcceptRequest, W.SendStage, W.SendQueue...).
-- API: W.RestoreFinished, W.RestoreIncoming, W.AcceptRequest, W.DeclineRequest, W.SendStage, W.SendGift,
--   W.SendQueue
-- Internals: heardCancel, heardRating, heardRequest, tickIncoming, lastR, verByRide (2.3.0:
--   rideId -> { key, ver } from R field 6, or W.RestoreIncoming's ver after a /reload), acceptArgs,
--   noteVersion, cleanVer, mayAsk, heard (kind V)
-- Uses: Net.Base, Net.Beacons
-- Later: Net.BusyZones (W.BusyZones.Heard: an R's place, run time), Drive.Queue (unheard: "no summon here", run time)
-- Events: listens (none); fires RATING, REQUESTS, RIDER_ASKED
-- Standalone: no
-- R's fields (read in heardRequest): rideId, dest, price, tier, rides, version, field 7 (up to 2.9 a raincheck's id: not read, such a
--   ride has the usual fare), and (offers in the app) field 8 = the rider's own offer in copper, kept as ride.offer; nothing sends it yet.
-- Test: tests/net/requests_test.lua
-- From: Net.lua 1830-2131 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Being a driver: requests coming in
---------------------------------------------------------------------------

local _, W = ...
local Mod = W.Module("Net.Requests", { "Net.Base", "Net.Beacons" })
local BaseMod = W.Mod("Net.Base")
local BeaconsMod = W.Mod("Net.Beacons")
local NETK, REASONS, STAGES, STAGE_ALIAS, address = BaseMod.NETK, BaseMod.REASONS, BaseMod.STAGES, BaseMod.STAGE_ALIAS, BaseMod.address
local clamp, clock, copy, fb, localInt = BaseMod.clamp, BaseMod.clock, BaseMod.copy, BaseMod.fb, BaseMod.localInt
local netInt, now, rideId = BaseMod.netInt, BaseMod.now, BaseMod.rideId
local junkReply = BaseMod.junkReply
local beaconFor, impl = BeaconsMod.beaconFor, BeaconsMod.impl
local str = W.Str

local finished = {}       -- rideId -> buyer key, for rides that ended (a rating comes later)
local finishedOrder = {}
local rated = {}          -- rideId -> true once a rating was taken
local closedReply = {}    -- buyer key -> when we last said "closed" (no floods)

-- The request with this id (and from this buyer key, if given).
local function findIncoming(id, key)
	for i, r in ipairs(W.incoming) do
		if r.id == id and (not key or r.buyerKey == key) then return r, i end
	end
	return nil
end

-- A ride that ended paid or done (never a declined, cancelled
-- or timed-out one): its rating may come later, also after a /reload (W.db.netFinished
-- keeps the last 40 for 30 min).
local function remember(id, key)
	if not id or finished[id] then return end
	finished[id] = key or true
	if type(key) == "string" then
		fb.booked[key] = now()
		-- (Net.Beacons askerBooked: a question the rider asks after this is answered)
		fb.ended = fb.ended or {}
		fb.ended[key] = fb.booked[key]
	end
	finishedOrder[#finishedOrder + 1] = id
	if #finishedOrder > 40 then finished[table.remove(finishedOrder, 1)] = nil end
	if W.db then
		local list, at = {}, clock()
		for _, fid in ipairs(finishedOrder) do
			local k = finished[fid]
			list[#list + 1] = { id = fid, key = type(k) == "string" and k or nil, at = at }
		end
		W.db.netFinished = list
	end
end

function W.RestoreFinished()
	local list = W.db and W.db.netFinished
	if type(list) ~= "table" then return end
	local t = clock()
	for _, e in ipairs(list) do
		if type(e) == "table" and rideId(e.id) and tonumber(e.at) and t - e.at < 1800 and not finished[e.id] then
			finished[e.id] = str(e.key) or true
			finishedOrder[#finishedOrder + 1] = e.id
		end
	end
end

local function removeIncoming(r, done)
	for i, other in ipairs(W.incoming) do
		if other == r then
			table.remove(W.incoming, i)
			if done then remember(r.id, r.buyerKey) end
			-- 2.6.5: an accepted ride that goes without ending paid/done (cancelled, declined, timed out) ends its booking like
			-- one that ended: the rider's next question is answered (Net.Beacons askerBooked), not ignored for 10 minutes
			local bk = r.buyerKey
			if not done and r.state == "accepted" and type(bk) == "string" and fb.booked[bk] then
				fb.ended = fb.ended or {}
				fb.ended[bk] = fb.booked[bk]
			end
			return true
		end
	end
	return false
end

-- 2.3.0: the rider's version from R field 6, per ride id (kept after the request is gone, for
-- Net.Portal's G: only riders on 2.3.0 or later get it). At most 40 rides.
local verByRide, verOrder = {}, {}
local function noteVersion(id, key, ver)
	if not verByRide[id] then
		verOrder[#verOrder + 1] = id
		if #verOrder > 40 then
			-- (4.2.1) The oldest of the 40 goes, but one that is no longer on the list goes before one that still is, however many were asked for after it:
			-- without its version the rider's Wuber counted as too old, and was not told how their portal is getting on. (Only with more than 40 rides on
			-- the list at once does the oldest of those go.)
			local at = 1
			for i = 1, #verOrder - 1 do
				if not findIncoming(verOrder[i]) then at = i break end
			end
			verByRide[table.remove(verOrder, at)] = nil
		end
	end
	verByRide[id] = { key = key, ver = ver }
end

-- A rider's version as R field 6 carries it ("2.3.3-rc1": 2.3.3), or "".
local function cleanVer(v)
	return (str(v) or ""):gsub("%-.*$", ""):gsub("[^%d%.]", ""):sub(1, 12)
end

-- A Wuber ride the driver's engine still has after a /reload:
-- back in W.incoming as accepted, so the rider's cancel and rating still count. ver (2.3.2,
-- optional): the rider's version the engine kept (c.wuberVer), so Net.Portal's G still goes.
function W.RestoreIncoming(id, buyer, dest, price, stage, ver, noCharge, wuberHour)
	id = rideId(id)
	local addr = address(buyer)
	local key = addr and W.Key(addr)
	if not id or not key or findIncoming(id, key) then return false end
	ver = cleanVer(ver)
	if ver ~= "" then noteVersion(id, key, ver) end
	if stage == "paid" or stage == "done" then
		remember(id, key)
		return false
	end
	local entry = {
		id = id, buyer = addr, name = W.CleanName(addr) or addr, buyerKey = key,
		dest = W.CleanDest(dest or ""), price = localInt(price) or 0, at = now(), acceptedAt = now(),
		state = "accepted", stage = str(stage), eta = 5, restored = true, riderVer = ver ~= "" and ver or nil,
		noCharge = noCharge and true or nil, wuberHour = wuberHour and true or nil,
	}
	W.incoming[#W.incoming + 1] = entry
	W.Fire("REQUESTS", W.incoming)
	return true
end

local function providerCall(name, ...)
	local p = impl()
	local fn = type(p) == "table" and p[name] or nil
	if type(fn) ~= "function" then return end
	local ok, err = pcall(fn, ...)
	if not ok then W.Error("provider " .. name, err) end
end

-- Whether this rider is already past the queue with me: in my group, or my engine's row says invited or later.
local function servedHere(key)
	if W.InGroupWith(key) then return true end
	local DR = W.Drive
	local c = type(DR) == "table" and type(DR.customers) == "table" and DR.customers[key] or nil
	return type(c) == "table" and c.state ~= "lead" and c.state ~= "queued" and c.state ~= "done"
end

local function sayClosed(addr, key, id)
	local t = closedReply[key]
	if t and now() - t < 10 then return end
	closedReply[key] = now()
	W.Log("ask.refused", "i-am-closed", key, "wuber")
	W.SendTo(addr, "N", id, "closed")
	BeaconsMod.sayClosed(addr, key) -- (3.0.3)
end

-- A's fields: rideId, price, eta, field 4 (up to 2.9 whether a raincheck was taken: none ever is), and (2.9.1) field 5 "1" when the ride is locked to WUBER HOUR (old riders ignore it).
local function acceptArgs(id, price, eta, r)
	if r and r.noCharge then price = 0 end -- (a fare the driver covers: every A, also a repeated one, names 0)
	if r and r.wuberHour == true then return id, price, eta, "", "1" end
	return id, price, eta
end

-- R: rideId, dest, price, tier, rides (the last two self-reported, clamped: 0..3, 0..9999;
-- missing from round-one riders: tier 0, rides nil), (2.3.0) rider version, field 7 (not read), the rider's own price (offers),
-- (2.9.6) "g" when an accepted request is sent once more because the rider sits in another group
local lastR = {} -- buyer key -> when their last R came
local lastN = {} -- id, reason: the last N this window sent (W.DeclineRequest)

-- (2.9.9) How often one rider is answered: AT_ONCE times, then once every EVERY s (the driver's window sends one message a second,
-- to everybody together). "again": an answer said once more for the same ride; a rider's Wuber asks twice, 8 s apart (once more
-- after a /reload). "ride": a new ride id; each is a click of the rider's.
local ASKS = { again = { AT_ONCE = 3, EVERY = 8, by = {} }, ride = { AT_ONCE = 4, EVERY = 15, by = {} } }
local function mayAsk(what, key)
	local p, t = ASKS[what], now()
	local a = p.by[key]
	local left = a and math.min(p.AT_ONCE, a.left + (t - a.at) / p.EVERY) or p.AT_ONCE
	if left < 1 then return false end
	p.by[key] = { left = left - 1, at = t }
	return true
end

-- Takes every request from this buyer key off W.incoming (but keep, if given); returns whether
-- any went.
local function dropOlder(key, keep)
	local gone = false
	for i = #W.incoming, 1, -1 do
		local r = W.incoming[i]
		if r.buyerKey == key and r ~= keep then table.remove(W.incoming, i) gone = true end
	end
	return gone
end

local function heardRequest(addr, name, key, f, byChat)
	local id = rideId(f[1])
	if not id then return end
	-- 2.6.0: a rider asking (Net.BusyZones: the place the R names, never where the rider stands)
	if W.BusyZones then W.Safe("busy zones", W.BusyZones.Heard, key, f[2]) end
	if not byChat and lastR then lastR[key] = now() end
	W.Fire("RIDER_ASKED", key) -- (3.0.0 Drive.Service: never taken for a helper)
	-- the same request again (the rider resends after 8 s): answer A again if accepted
	for _, r in ipairs(W.incoming) do
		if r.buyerKey == key and r.id == id then
			if r.state == "accepted" then
				local again = copy(r)
				again.grouped = f[9] == "g" or nil
				if not again.grouped and mayAsk("again", key) then W.SendTo(r.buyer, "A", acceptArgs(r.id, r.price, r.eta or 5, r)) end
				providerCall("onAgain", again) -- (2.9.6: an invite that was turned away goes out again, or none does)
			end
			return
		end
	end
	if f[9] == "g" then return end -- (about a ride that is over: no new request)
	local b = beaconFor(key)
	if not b or (not impl() and b.state == "paused") then
		-- a rider I already invited or have in my group (taken from their chat line before this request came) stays:
		-- closing or pausing keeps them, so no "closed" that would end their ride on their screen
		if servedHere(key) then W.Log("ask.kept", "invited-before-i-closed", key) return end
		sayClosed(addr, key, id)
		return
	end
	local price = netInt(f[3], 0, NETK.MAX_PRICE, 0)
	if price < W.MIN_PRICE_HEARD or (not impl() and not W.PriceOk(price, b.price)) then
		W.Log("ask.refused", "offers-less-than-my-price", key, price)
		if junkReply(key) then W.SendTo(addr, "N", id, "price") end
		return
	end
	-- one request per rider: a new one replaces the old. With a driver engine (impl) the old one
	-- goes only once the engine has not declined the new one: a ride it holds (a
	-- summon under way) answers the new id N busy and keeps the old ride, so its cancel, paid/done
	-- and rating still count (AUD-30)
	local others = 0
	for _, r in ipairs(W.incoming) do
		if r.buyerKey ~= key then others = others + 1 end
	end
	if others >= NETK.MAX_INCOMING then
		W.Log("ask.refused", "too-many-requests-at-once", key, others)
		if junkReply(key) then W.SendTo(addr, "N", id, "full") end
		return
	end
	-- (2.9.9) too many new rides in a row: the ride this rider has stays, and they are told to try again a little later (a rider
	-- before 2.7.0 does not know that word: busy). A request by chat has its own limit (Net.Inbox)
	if not byChat and not mayAsk("ride", key) then
		W.Log("ask.refused", "asked-too-often", key)
		if mayAsk("again", key) then W.SendTo(addr, "N", id, W.VerAtLeast(cleanVer(f[6]), "2.7.0") and "hold" or "busy") end
		return
	end
	if not impl() then dropOlder(key) end
	local dest = W.CleanDest(f[2])
	local tier = netInt(f[4], 0, 3, 0)
	local rides = netInt(f[5], 0, 9999, nil)
	local ver = cleanVer(f[6]) -- "2.3.3-rc1": 2.3.3
	local offer = netInt(f[8], 0, NETK.MAX_PRICE, nil) -- (offers in the app) the rider's own price; nil when absent or not a number
	if ver ~= "" then noteVersion(id, key, ver) end
	if ver ~= "" and W.FlyNet then W.FlyNet.heardVer(key, ver) end
	local ride = {
		id = id, buyer = addr, name = name, buyerKey = key,
		-- (2.7.0) my beacon's town sent as its zone (W.PlaceWire): the R names it back as that zone, it is my town
		dest = dest ~= "" and (W.PlaceFromWire and W.PlaceFromWire(dest, b.dest) or dest) or b.dest,
		price = price, at = now(), state = "new",
		tier = tier, rides = rides, label = W.RiderLabel(tier, rides),
		chat = byChat or nil, -- asked by chat only (the rider can't send addon messages)
		riderVer = ver ~= "" and ver or nil, -- (2.3.0)
		offer = offer,
	}
	W.incoming[#W.incoming + 1] = ride
	W.Fire("REQUESTS", W.incoming)
	if impl() then
		providerCall("onRequest", copy(ride))
		local stays = false
		for _, r in ipairs(W.incoming) do
			if r == ride then stays = true end
		end
		-- not declined: the new request replaces the old. Declined for another reason than a ride the
		-- engine holds ("busy"): the old one goes too, as it always did (a blocked rider, a closed driver)
		local gone = false
		if stays then
			gone = dropOlder(key, ride)
		elseif lastN.id == id and lastN.reason ~= "busy" then
			gone = dropOlder(key)
		end
		if gone then W.Fire("REQUESTS", W.incoming) end
	end
end

local function target(r, buyer)
	return (r and r.buyer) or address(buyer)
end

-- Accepts a request: whispers A (price, eta = seconds until the invite) to the rider.
-- buyer (optional) picks the rider when ids could clash, and is the address used for a ride
-- this client no longer lists. price (optional, copper): the fare the driver will really
-- charge, when it differs from the request's (e.g. after a price change); it replaces the
-- ride's price. The invite is up to the caller (W.Invite). Returns whether A was sent.
-- noCharge (optional): the driver covers the whole fare (a gift, a guild or crew ride); A then names 0, which a rider
-- of this version shows as a free ride (an older rider keeps the lowest fare it clamps to).
function W.AcceptRequest(id, eta, buyer, price, noCharge, wuberHour)
	id = rideId(id)
	if not id then return false end
	local r = findIncoming(id, W.Key(buyer))
	local to = target(r, buyer)
	if not to then return false end
	eta = clamp(localInt(eta) or 5, 0, 3600)
	local charged = localInt(price)
	if r then
		r.noCharge = (noCharge and charged == 0) or nil
		r.wuberHour = wuberHour and true or nil
	end
	if charged and noCharge and charged == 0 then
		-- (the request keeps its asked price)
	elseif charged then
		-- (3.0.0) under the lowest fare: what is left of one paid in part before
		charged = clamp(charged, charged > 0 and 1 or W.MIN_PRICE_HEARD, NETK.MAX_PRICE)
		if r then r.price = charged end
	end
	price = charged or (r and r.price)
	if not price then
		local b = W.DriverBeacon()
		price = b and b.price or 0
	end
	local sendRec = r or (wuberHour and { wuberHour = true, noCharge = (noCharge and charged == 0) or nil } or nil)
	if not W.SendTo(to, "A", acceptArgs(id, price, eta, sendRec)) then return false end
	local bk = (r and r.buyerKey) or W.Key(to)
	if bk then fb.booked[bk] = now() end -- (no more D answers or pushes to them)
	if r then
		r.state, r.eta, r.acceptedAt = "accepted", eta, now()
		W.Fire("REQUESTS", W.incoming)
	end
	return true
end

-- Declines a request: whispers N with a reason (busy, full, closed, blocked, price, helper, crew, hold; any
-- other is sent as busy) and drops it from W.incoming. Returns whether N was sent.
-- invited (3.0.3): the driver closed and this rider has the invite already. Every Wuber takes a "closed" for that ride as a late answer and
-- goes on waiting, so the word is "busy", which ends it there too, and a third field says "closed", which this version shows.
function W.DeclineRequest(id, reason, buyer, invited)
	id = rideId(id)
	if not id then return false end
	local r = findIncoming(id, W.Key(buyer))
	local to = target(r, buyer)
	if not to then return false end
	reason = str(reason)
	if not (reason and REASONS[reason]) then reason = "busy" end
	lastN.id, lastN.reason = id, reason
	local sent
	if invited and reason == "closed" then sent = W.SendTo(to, "N", id, "busy", "closed")
	else sent = W.SendTo(to, "N", id, reason) end
	if sent and reason == "closed" then BeaconsMod.sayClosed(to, W.Key(to)) end -- (3.0.3)
	if r and removeIncoming(r) then W.Fire("REQUESTS", W.incoming) end
	return sent
end

-- Tells the rider how the ride is going: stage invited, summoning (ritual being cast),
-- portal (the summon is up; "waiting" is taken as portal), arrived, paid or done. After
-- paid or done the ride leaves W.incoming. Returns whether S was sent.
-- payee (2.1, optional): the full name of whom the rider pays (the summoner who casts them),
-- sent as S's third field; old riders ignore it. crew (2.2, optional): the full names of the
-- rest of the crew, S's fields 4 on (as many as fit): the rider's app trusts a trade only with
-- the driver, the payee, the summoner or one of these (review 2.2 #1), never any group member.
function W.SendStage(id, stage, buyer, payee, crew)
	id = rideId(id)
	stage = str(stage)
	stage = stage and (STAGE_ALIAS[stage] or stage)
	if not id or not (stage and STAGES[stage]) then return false end
	local r = findIncoming(id, W.Key(buyer))
	local to = target(r, buyer)
	if not to then return false end
	payee = str(payee)
	payee = payee and W.CleanName(payee) or nil
	local args = { id, stage, payee or "" }
	for _, n in ipairs(type(crew) == "table" and crew or {}) do
		n = str(n) and W.CleanName(str(n))
		if n and n ~= "" and #args < 9 then
			args[#args + 1] = n
			if #W.Encode("S", unpack(args)) > NETK.MAX_BYTES - 8 then args[#args] = nil break end
		end
	end
	if #args == 3 and not payee then args[3] = nil end
	local sent = W.SendTo(to, "S", unpack(args))
	if r then
		r.stage = stage ~= "failed" and stage or "invited" -- ("failed" is a note, not a step the ride stands at)
		if stage == "paid" or stage == "done" then removeIncoming(r, true) end
		W.Fire("REQUESTS", W.incoming)
	elseif sent and (stage == "paid" or stage == "done") then
		remember(id, W.Key(to)) -- the ride is no longer listed: its rating may still come
	end
	return sent
end

-- (2.7.0) Tells the rider this ride is a gift: S with the stage "gift". A rider's Wuber before 2.7.0 knows no such
-- stage and drops it. Returns whether it was sent. stage "crew": the gift is a ride for one of the driver's crew.
-- note (2.8.2, optional): S's third field; "g" = a guild ride on the house (the driver's "Guild rides on the house").
-- A rider's Wuber from 2.7.0 to 2.8.1 reads only the first two fields of a gift, so to it this is a plain gift.
function W.SendGift(id, buyer, stage, note)
	id = rideId(id)
	if not id then return false end
	local to = target(findIncoming(id, W.Key(buyer)), buyer)
	if not to then return false end
	if note == "g" then return W.SendTo(to, "S", id, stage or "gift", "g") end
	return W.SendTo(to, "S", id, stage or "gift")
end

-- Tells the rider their place in the queue: whispers P (rideId, position 1 = next, eta
-- seconds). Sent only when the position changed since the last P for that ride (the rider
-- counts the eta down). buyer: as for W.SendStage. Driver.lua and WuberAPI.Queue both use
-- this. Returns whether P was sent.
function W.SendQueue(id, position, eta, buyer)
	id = rideId(id)
	position = localInt(position)
	if not id or not position then return false end
	position = clamp(position, 1, 40)
	eta = clamp(localInt(eta) or 0, 0, 3600)
	local r = findIncoming(id, W.Key(buyer))
	local to = target(r, buyer)
	if not to then return false end
	if r and r.position == position then return false end
	local sent = W.SendTo(to, "P", id, position, eta)
	if r and sent then
		r.position, r.queueEta = position, eta
		W.Fire("REQUESTS", W.incoming)
	end
	return sent
end

-- C: rideId, why (only from that ride's buyer; why "n", from 3.0.0: they said no to the summon itself; "t", from 2.9.31: only out of time)
-- (3.0.0) A ride this window never heard the request of (it was lost, their chat line came): the engine looks whether that line's row is it.
local function heardCancel(key, f)
	local id = rideId(f[1])
	local r = id and findIncoming(id, key)
	if not r then
		if id and key and impl() then providerCall("onCancel", id, key, f[2] == "n" or nil, f[2] == "t" or nil, true) end
		return
	end
	removeIncoming(r)
	W.Fire("REQUESTS", W.incoming)
	if impl() then providerCall("onCancel", id, r.buyer, f[2] == "n" or nil, f[2] == "t" or nil) end
end

-- T: rideId, stars (only from that ride's buyer, once)
local function heardRating(addr, name, key, f)
	local id = rideId(f[1])
	local stars = W.Int(f[2])
	if not id or not stars or rated[id] then return end
	stars = clamp(stars, 1, 5)
	-- (only a ride that ended paid/done, or one the rider has landed on; never
	-- from a player the driver blocked)
	local r = findIncoming(id, key)
	if r and r.stage ~= "arrived" then r = nil end
	if not r and finished[id] ~= key then return end
	local DRv = W.Drive
	if type(DRv) == "table" and type(DRv.BlockEntry) == "function" then
		local okB, e = pcall(DRv.BlockEntry, key)
		if okB and e then return end
	end
	rated[id] = true
	if impl() then
		providerCall("onRating", id, r and r.buyer or addr, stars)
		W.Fire("RATING", id, name, stars) -- the driver's screen still celebrates (coin shower)
		return
	end
	W.Fire("RATING", id, name, stars)
	W.Print(W.Lf("%s rated your ride %s out of 5.", W.ShowName(name, "rider"), stars))
end

-- V nosummon, rideId (2.7.0): "no summon here", once per summon note, from the rider's own Wuber (Drive.Queue's unheard decides). The
-- other words of V were the raincheck's (ask, give, ok, no, void; up to 2.9): not read.
local NO_SUMMON = { MAX = 3, KEEP = 400, n = 0, by = {} } -- taken for one ride at most; senders and rides remembered, then it starts afresh
Mod.NO_SUMMON = NO_SUMMON
function Mod.heard(addr, name, key, f, chan)
	if chan ~= "WHISPER" or f[1] ~= "nosummon" then return end
	local id, m = rideId(f[2]), W.Mod("Drive.Queue")
	if not (id and key and m and type(m.unheard) == "function") then return end
	local what = key .. "|" .. id
	if not NO_SUMMON.by[what] then
		if NO_SUMMON.n >= NO_SUMMON.KEEP then NO_SUMMON.by, NO_SUMMON.n = {}, 0 end
		NO_SUMMON.n = NO_SUMMON.n + 1
	end
	local times = (NO_SUMMON.by[what] or 0) + 1
	if times > NO_SUMMON.MAX then return end
	NO_SUMMON.by[what] = times
	m.unheard(addr, name, key, { id })
end

local function tickIncoming()
	local t, changed = now(), false
	for i = #W.incoming, 1, -1 do
		local r = W.incoming[i]
		local age = t - (r.at or 0)
		if r.state == "new" and not impl() and age >= NETK.ACCEPT_WINDOW then
			W.DeclineRequest(r.id, "busy", r.buyer) -- removes it
			changed = true
		elseif (r.state == "new" and age >= NETK.RIDE_TIMEOUT) or age >= NETK.INCOMING_MAX_AGE then
			removeIncoming(r)
			changed = true
		end
	end
	-- (read for 10 s and 30 s at most: older marks are only memory)
	for k, at in pairs(closedReply) do if t - at >= 60 then closedReply[k] = nil end end
	for k, at in pairs(lastR) do if t - at >= 60 then lastR[k] = nil end end
	for _, p in pairs(ASKS) do
		for k, a in pairs(p.by) do if t - a.at >= p.AT_ONCE * p.EVERY then p.by[k] = nil end end
	end
	if changed then W.Fire("REQUESTS", W.incoming) end
end

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.verByRide = verByRide
Mod.heardCancel, Mod.heardRating, Mod.heardRequest, Mod.tickIncoming, Mod.lastR = heardCancel, heardRating, heardRequest, tickIncoming, lastR
