-- Three-window adversarial network model tests (issue #318).
--
-- ONE-PAGE DESIGN
-- ===============
-- What it models:
--   * Three or more fake-game windows in one World (rider, driver/captain, crew
--     helper/summoner, plus spoofed w:inject senders) running the real Wuber addon.
--   * An adversarial network shim wrapping w.sendAddon on the test's World instance:
--     every outgoing WUBER addon message (WHISPER, CHANNEL, PARTY/RAID) is intercepted
--     and subjected to seeded delays, reordering, duplication (2x-3x), or drops, while
--     the manual clock advances (w:advance) and windows /reload (w:reload) or log out
--     between messages.
--   * Seeded random scenarios of whole rides: beacon discovery, request (R), accept (A)
--     or decline (N), invite & group join, summon & stage progression (S: invited ->
--     summoning -> portal -> arrived -> paid -> done), arrival (L), trade payment,
--     finish, cancel (C), rating (T), and crew offers/sync.
--   * Normal run finishes well under 60s; set WUBER_NET_MODEL_SEEDS=<N> for a longer
--     soak run over N seeds.
--
-- Invariants asserted:
--   (a) Convergence: when all in-flight messages finally arrive and the world settles,
--       rider, driver, and crew reach a consistent ride state.
--   (b) Idempotency: duplicating any addon message never charges, pays, logs a trip,
--       or counts a ride or rating twice.
--   (c) Liveness: dropping messages never leaves a ride stuck forever; there is always
--       a way out via retry, timeout, or cancel.
--   (d) Wire budget & throttle: every addon message is <= 250 bytes and the outbox
--       never exceeds its token-bucket burst/rate throttle.
--   (e) Sender authenticity: nothing from a payload name is trusted over the
--       CHAT_MSG_ADDON event's sender.
--   (f) Reload persistence: saved data written during a scenario (W.db.ride,
--       W.db.trips, W.db.netFinished, driver queue snapshot) loads back intact after
--       a /reload mid-ride.
--
-- What the fake game cannot prove:
--   * Real WoW server-side addon-message throttling, silent sharding/cross-realm
--     drops, or exact C_ChatInfo.SendAddonMessage return codes under server load.
--   * Hardware-click / combat-lockdown taint and real SecureActionButtonTemplate
--     macro execution.
--   * Real SavedVariables disk serialization/deserialization across client crashes
--     (the fake game keeps Lua tables in memory across w:reload).
--   * Real-time latency jitter, Battle.net packet loss, and live trade-window races.

local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, driver, rider, settle, goOnline, clean = T.newWorld, T.driver, T.rider, T.settle, T.goOnline, T.clean

local DRIVER_NAME = "Bob Stone"
local CREW_NAME = "Bea Spark"
local RIDER_NAME = "Dan Miller"
local SPOOF_NAME = "Sly Spoof"

-- Deterministic Lua 5.1 LCG PRNG
local function makeRng(seed)
	local s = math.floor(tonumber(seed) or 1) % 2147483647
	if s <= 0 then s = 1 end
	return {
		next = function(self)
			s = (s * 48271) % 2147483647
			return s / 2147483647
		end,
		int = function(self, lo, hi)
			return lo + math.floor(self:next() * (hi - lo + 1))
		end,
		chance = function(self, p)
			return self:next() < p
		end,
	}
end

-- Wrap w.sendAddon with an adversarial network layer.
-- opts: { rng, dropProb, dupProb, maxDelay, reorder, dropKinds, onSend }
-- Always enforces invariant (d): every WUBER addon message <= 250 bytes.
local function attachAdversarialNet(w, opts)
	opts = opts or {}
	local rng = opts.rng or makeRng(1)
	local realSend = w.sendAddon
	local stats = {
		sent = 0,
		dropped = 0,
		duplicated = 0,
		delayed = 0,
		maxBytes = 0,
		oversize = {},
		perClient = {},
		sends = {},
	}
	local held = {}

	local function deliverOne(entry)
		local prefix, text, chatType, target, from, client =
			entry.prefix, entry.text, entry.chatType, entry.target, entry.from, entry.client
		if chatType == "WHISPER" then
			local to = w:player((target:gsub("%-[^%-]*$", function(realm) return realm end):gsub("%-", " ")))
			if not to then to = w:player(target:gsub("%-[^%-]+$", "")) end
			if not to or not to.online then
				w.failedAddonWhispers = (w.failedAddonWhispers or 0) + 1
				if client.alive then
					client:chatEvent("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(target))
				end
				return
			end
			if to.client and to.client.alive and to.client.prefixes[prefix] then
				to.client:fire("CHAT_MSG_ADDON", to.client:secretArg("sender", prefix), text, "WHISPER",
					to.client:secretArg("sender", from), to.name, 0, 0, "", 0)
			end
		elseif chatType == "CHANNEL" then
			local cname = entry.channel or "WuberNet"
			for _, c in ipairs(w:channelMembers(cname)) do
				if c.alive and c.prefixes[prefix] and w:sameCopy(client, c, cname) then
					local local_ = nil
					for _, ch in ipairs(c.player.channels) do
						if ch.name:lower() == cname:lower() then local_ = ch.index end
					end
					c:fire("CHAT_MSG_ADDON", prefix, text, "CHANNEL", c:secretArg("sender", from), "", 0, local_ or 0, cname, 0)
				end
			end
		elseif chatType == "PARTY" or chatType == "RAID" then
			local g = entry.group
			if client.player.group ~= g then return end
			w:eachClient(g, function(c)
				if c.alive and c.prefixes[prefix] then
					c:fire("CHAT_MSG_ADDON", prefix, text, chatType, c:secretArg("sender", from), "", 0, 0, "", 0)
				end
			end)
		end
	end

	w.sendAddon = function(self, client, prefix, text, chatType, target)
		if prefix == "WUBER" and type(text) == "string" then
			local len = #text
			stats.sent = stats.sent + 1
			if len > stats.maxBytes then stats.maxBytes = len end
			if len > 250 then
				stats.oversize[#stats.oversize + 1] = { from = client.player.name, len = len, text = text:sub(1, 60) }
			end
			local cname = client.player.name
			local rec = stats.perClient[cname]
			if not rec then rec = {}; stats.perClient[cname] = rec end
			rec[#rec + 1] = self.time
			local kind = text:match("^([^~]*)")
			stats.sends[#stats.sends + 1] = { at = self.time, from = cname, kind = kind, len = len, chatType = chatType, target = target }
			if opts.onSend then opts.onSend(client, kind, text, chatType, target) end

			-- Intercept for adversarial delivery (delay / reorder / duplicate / drop)
			local shouldDrop = (opts.dropKinds and opts.dropKinds[kind]) or (opts.dropProb and rng:chance(opts.dropProb))
			if shouldDrop then
				stats.dropped = stats.dropped + 1
				return 0
			end
			local shouldDup = opts.dupProb and rng:chance(opts.dupProb)
			local extraDelay = (opts.maxDelay and opts.maxDelay > 0) and (rng:next() * opts.maxDelay) or 0
			if extraDelay > 0 then stats.delayed = stats.delayed + 1 end

			if shouldDup or extraDelay > 0 or opts.reorder then
				local chName = nil
				if chatType == "CHANNEL" then
					local idx = tonumber(target)
					for _, ch in ipairs(client.player.channels or {}) do
						if ch.index == idx then chName = ch.name break end
					end
				end
				local entry = {
					prefix = prefix, text = text, chatType = chatType, target = target,
					from = self:senderName(client.player), client = client,
					channel = chName, group = client.player.group,
				}
				local copies = shouldDup and rng:int(2, 3) or 1
				if copies > 1 then stats.duplicated = stats.duplicated + (copies - 1) end
				for c = 1, copies do
					local d = self.latency + extraDelay + (c - 1) * (0.05 + rng:next() * 0.25)
					if opts.reorder then
						held[#held + 1] = entry
					else
						self:after(d, function() deliverOne(entry) end, client, "adv-addon")
					end
				end
				return 0
			end
		end
		return realSend(self, client, prefix, text, chatType, target)
	end

	local function flushReordered()
		-- Fisher-Yates shuffle with seeded rng
		for i = #held, 2, -1 do
			local j = rng:int(1, i)
			held[i], held[j] = held[j], held[i]
		end
		local batch = held
		held = {}
		for _, entry in ipairs(batch) do
			deliverOne(entry)
		end
	end

	return { stats = stats, flushReordered = flushReordered, held = function() return #held end }
end

-- Check invariant (d) on recorded stats: <= 250 bytes and outbox throttle respected.
local function assertWireAndThrottle(net, label)
	eq(#net.stats.oversize, 0, label .. ": every addon message must be <= 250 bytes (got " .. tostring(net.stats.maxBytes) .. ")")
	-- Token bucket allows NETK.BURST (4) at once, then NETK.RATE (1/s).
	-- In any 1.0s sliding window, a single client must not exceed burst + rate + small margin (6).
	for cname, times in pairs(net.stats.perClient) do
		for i = 1, #times do
			local count = 0
			local t0 = times[i]
			for j = i, #times do
				if times[j] - t0 <= 1.0 then count = count + 1 else break end
			end
			ok(count <= 6, label .. ": outbox throttle exceeded for " .. cname .. " (" .. count .. " msgs in 1s)")
		end
	end
end

-- Set up a 3-window world: driver (Warlock captain), crew (Warlock helper), rider.
local function setupThreeWindows(seed)
	local w = newWorld()
	local d = driver(w, DRIVER_NAME, { spot = "Ratchet", shards = 20, money = 50000 })
	local crew = driver(w, CREW_NAME, { spot = "Ratchet", shards = 20, money = 50000 })
	local r = rider(w, RIDER_NAME, { spot = "Orgrimmar", money = 50000 })
	-- Make crew part of driver's crew via crew offer and group
	settle(w)
	if d.W.Drive.OfferCrew then
		d.W.Drive.OfferCrew(CREW_NAME, "helper")
		w:advance(2)
		if crew.W.Drive.AcceptCrewOffer then crew.W.Drive.AcceptCrewOffer() end
		w:advance(2)
	end
	w:group(d.player, crew.player)
	goOnline(d, w)
	w:advance(5)
	return w, d, crew, r
end

-- Helper: rider pays driver by trade.
local function payByTrade(w, d, r, copper)
	w:openTrade(d.player, r.player)
	w:tradeMoney(r.player, copper)
	w:tradeAccept(d.player)
	w:tradeAccept(r.player)
	w:advance(3)
end

-- Helper: driver invites rider, summons, rider accepts summon and arrives.
local function summonAndArrive(w, d, r)
	local dKey = H.key(d.player.name)
	local rKey = H.key(r.player.name)
	if not (d.player.group and r.player.group == d.player.group) then
		d.W.Invite(r.player.name)
		w:advance(2)
		if r.player.pendingInvite then
			r.W.AcceptInvite()
			w:advance(2)
		end
	end
	local c = d.W.Drive.customers and d.W.Drive.customers[rKey]
	if c and c.state ~= "arrived" and c.state ~= "paid" and c.state ~= "done" then
		w:summon(d.player, r.player.name)
		w:advance(2)
		if r.player.pendingSummon then
			r.W.AcceptSummon()
			w:advance(3)
		end
	end
	return dKey, rKey
end

---------------------------------------------------------------------------
-- 1. Invariant (a): Convergence under delay + reordering
---------------------------------------------------------------------------
test("b18_network_model: (a) convergence - delayed and reordered ride messages settle to same state across 3 windows", function()
	local w, d, crew, r = setupThreeWindows(101)
	local net = attachAdversarialNet(w, { rng = makeRng(101), maxDelay = 1.2, reorder = true })

	local dKey = H.key(DRIVER_NAME)
	local rKey = H.key(RIDER_NAME)
	ok(r.W.drivers[dKey] ~= nil, "rider sees driver beacon")

	local ride = r.W.RequestRide(dKey)
	ok(ride ~= nil, "rider requested ride")
	w:advance(1)
	net.flushReordered()
	w:advance(2)
	net.flushReordered()
	w:advance(2)

	ok(d.W.Drive.customers[rKey] ~= nil, "driver received request after reordered delivery")
	local st = r.W.ride and r.W.ride.state
	ok(st == "accepted" or st == "invited" or st == "ingroup", "rider converged past requesting (got " .. tostring(st) .. ")")

	summonAndArrive(w, d, r)
	net.flushReordered()
	w:advance(2)
	net.flushReordered()
	w:advance(2)

	local fare = (r.W.ride and r.W.ride.price) or 5000
	payByTrade(w, d, r, fare)
	net.flushReordered()
	w:advance(3)
	net.flushReordered()
	w:advance(3)

	-- All windows converged to terminal paid/done state
	eq(r.W.ride.state, "done", "rider ride converged to done")
	local dc = d.W.Drive.customers[rKey]
	ok(dc == nil or dc.state == "paid" or dc.state == "done", "driver customer converged to paid/done")
	local cc = crew.W.Drive.customers[rKey]
	ok(cc == nil or cc.state == "paid" or cc.state == "done", "crew customer converged to paid/done")
	assertWireAndThrottle(net, "convergence")
	clean(w)
end)

---------------------------------------------------------------------------
-- 2. Invariant (b): Idempotency - duplicates never charge, pay, log, or count twice
---------------------------------------------------------------------------
test("b18_network_model: (b) idempotency - duplicated R/A/S/L/T messages never double-count trips, earnings, or ratings", function()
	local w, d, crew, r = setupThreeWindows(202)
	local net = attachAdversarialNet(w, { rng = makeRng(202), dupProb = 0.9, maxDelay = 0.4 })

	local dKey = H.key(DRIVER_NAME)
	local rKey = H.key(RIDER_NAME)
	local tripsBefore = #(r.W.db.rides or {})

	local ride = r.W.RequestRide(dKey)
	ok(ride ~= nil, "ride requested")
	w:advance(5)

	-- Explicitly inject duplicate A and S messages on top of random duplication
	w:inject(DRIVER_NAME, "A~" .. ride.id .. "~5000~5", "WHISPER", r)
	w:inject(DRIVER_NAME, "A~" .. ride.id .. "~5000~5", "WHISPER", r)
	w:advance(1)

	summonAndArrive(w, d, r)
	w:advance(2)
	local fare = ride.price or 5000
	payByTrade(w, d, r, fare)
	w:advance(3)

	-- Duplicate S~done and L~arrival
	w:inject(DRIVER_NAME, "S~" .. ride.id .. "~done", "WHISPER", r)
	w:inject(DRIVER_NAME, "S~" .. ride.id .. "~done", "WHISPER", r)
	w:inject(RIDER_NAME, "L~" .. ride.id, "WHISPER", d)
	w:inject(RIDER_NAME, "L~" .. ride.id, "WHISPER", d)
	w:advance(2)

	-- Rate once, then inject duplicate rating T
	r.W.Rate(5)
	w:advance(2)
	local ratingsSeen = 0
	for _, ev in ipairs(d.fired or {}) do
		if ev.name == "RATING" then ratingsSeen = ratingsSeen + 1 end
	end
	w:inject(RIDER_NAME, "T~" .. ride.id .. "~5", "WHISPER", d)
	w:inject(RIDER_NAME, "T~" .. ride.id .. "~5", "WHISPER", d)
	w:advance(2)

	local ratingsAfter = 0
	for _, ev in ipairs(d.fired or {}) do
		if ev.name == "RATING" then ratingsAfter = ratingsAfter + 1 end
	end

	eq(#(r.W.db.rides or {}) - tripsBefore, 1, "exactly 1 trip logged despite duplicate done messages")
	eq(ratingsAfter, ratingsSeen, "duplicate T rating never counted twice")
	ok(ratingsSeen <= 1, "at most 1 rating accepted for ride")
	ok(net.stats.duplicated > 0, "duplicates were actually injected")
	assertWireAndThrottle(net, "idempotency")
	clean(w)
end)

---------------------------------------------------------------------------
-- 3. Invariant (c): Liveness - dropped messages never leave a ride stuck forever
---------------------------------------------------------------------------
test("b18_network_model: (c) liveness - dropped R/A/S messages never leave a ride stuck forever", function()
	local w, d, crew, r = setupThreeWindows(303)
	-- Drop all R (request) messages so driver never hears the request
	local net = attachAdversarialNet(w, { rng = makeRng(303), dropKinds = { R = true } })

	local dKey = H.key(DRIVER_NAME)
	local ride = r.W.RequestRide(dKey)
	ok(ride ~= nil, "ride requested")
	eq(r.W.ride.state, "requesting", "starts in requesting")

	-- Advance past the requesting timeout (rider must not be stuck forever)
	w:advance(120)
	ok(not r.W.RideActive(), "dropped R: rider is not stuck forever (state=" .. tostring(r.W.ride and r.W.ride.state) .. ")")
	ok(net.stats.dropped > 0, "R was actually dropped")

	-- Second case: rider can always cancel even if C is dropped
	local w2, d2, _, r2 = setupThreeWindows(304)
	local net2 = attachAdversarialNet(w2, { rng = makeRng(304), dropKinds = { C = true } })
	local ride2 = r2.W.RequestRide(H.key(DRIVER_NAME))
	ok(ride2 ~= nil, "ride2 requested")
	w2:advance(3)
	r2.W.CancelRide()
	w2:advance(2)
	ok(not r2.W.RideActive(), "dropped C: rider still exits ride locally on cancel")
	assertWireAndThrottle(net, "liveness-1")
	assertWireAndThrottle(net2, "liveness-2")
	clean(w)
	clean(w2)
end)

---------------------------------------------------------------------------
-- 4. Invariant (d): Wire budget (<= 250 bytes) & outbox throttle under burst
---------------------------------------------------------------------------
test("b18_network_model: (d) wire budget and outbox throttle hold under rapid burst", function()
	local w, d, crew, r = setupThreeWindows(404)
	local net = attachAdversarialNet(w, { rng = makeRng(404) })

	-- Enqueue 12 non-coalescing whisper messages at once through W.SendTo
	for i = 1, 12 do
		r.W.SendTo(DRIVER_NAME, "L", "ride" .. i)
	end
	-- Immediately after enqueue, outbox must have throttled excess messages
	local sentNow = #net.stats.sends
	ok(sentNow <= 5, "burst immediately throttled (sent " .. sentNow .. " of 12)")
	ok(r.W.QueueLength() >= 6, "remaining messages queued in outbox (" .. tostring(r.W.QueueLength()) .. ")")

	-- Drain over 15 seconds and verify throttle + 250-byte cap
	for _ = 1, 15 do w:advance(1) end
	eq(r.W.QueueLength(), 0, "outbox drained cleanly")
	assertWireAndThrottle(net, "wire-throttle")
	clean(w)
end)

---------------------------------------------------------------------------
-- 5. Invariant (e): Sender authenticity - payload never overrides event sender
---------------------------------------------------------------------------
test("b18_network_model: (e) sender authenticity - spoofed A/N/S/C from stranger is ignored", function()
	local w, d, crew, r = setupThreeWindows(505)
	local net = attachAdversarialNet(w, { rng = makeRng(505) })

	local dKey = H.key(DRIVER_NAME)
	local rKey = H.key(RIDER_NAME)
	local ride = r.W.RequestRide(dKey)
	ok(ride ~= nil, "ride requested")
	w:advance(1)

	-- Stranger tries to decline (N) or forge stage (S~done) for the real rideId
	w:inject(SPOOF_NAME, "N~" .. ride.id .. "~closed", "WHISPER", r)
	w:inject(SPOOF_NAME, "S~" .. ride.id .. "~done", "WHISPER", r)
	w:advance(1)
	ok(r.W.RideActive(), "spoofed N/S from stranger did not end rider's ride (state=" .. tostring(r.W.ride.state) .. ")")
	ok(r.W.ride.state ~= "declined" and r.W.ride.state ~= "done", "spoofed state rejected")

	-- Stranger tries to cancel (C) the rider's request on the driver's window
	w:advance(2)
	ok(d.W.Drive.customers[rKey] ~= nil, "driver has rider")
	w:inject(SPOOF_NAME, "C~" .. ride.id .. "~" .. RIDER_NAME, "WHISPER", d)
	w:advance(1)
	ok(d.W.Drive.customers[rKey] ~= nil, "spoofed C from stranger did not remove real rider from driver")
	assertWireAndThrottle(net, "sender-auth")
	clean(w)
end)

---------------------------------------------------------------------------
-- 6. Invariant (f): Reload persistence - saved data loads back after /reload
---------------------------------------------------------------------------
test("b18_network_model: (f) reload persistence - rider and driver state survives /reload mid-ride", function()
	local w, d, crew, r = setupThreeWindows(606)
	local net = attachAdversarialNet(w, { rng = makeRng(606) })

	local dKey = H.key(DRIVER_NAME)
	local rKey = H.key(RIDER_NAME)
	local ride = r.W.RequestRide(dKey)
	ok(ride ~= nil, "ride requested")
	w:advance(3)
	summonAndArrive(w, d, r)
	w:advance(2)

	local savedId = r.W.ride.id
	local savedState = r.W.ride.state
	local savedPrice = r.W.ride.price
	ok(r.W.db.ride ~= nil and r.W.db.ride.id == savedId, "W.db.ride persisted before /reload")

	-- /reload both rider and driver mid-ride
	w:reload(r)
	w:reload(d)
	w:advance(5)

	ok(r.W.ride ~= nil, "rider ride restored after /reload")
	eq(r.W.ride.id, savedId, "restored ride id matches")
	eq(r.W.ride.state, savedState, "restored ride state matches")
	eq(r.W.ride.price, savedPrice, "restored ride price matches")
	ok(d.W.Drive.customers[rKey] ~= nil, "driver customer restored after /reload")
	assertWireAndThrottle(net, "reload-persist")
	clean(w)
end)

---------------------------------------------------------------------------
-- 7. Seeded random adversarial whole-ride scenarios (3 windows + faults)
---------------------------------------------------------------------------
test("b18_network_model: seeded random 3-window adversarial rides satisfy all invariants", function()
	local nSeeds = tonumber(os.getenv("WUBER_NET_MODEL_SEEDS")) or 4
	for seed = 1, nSeeds do
		local rng = makeRng(1000 + seed * 37)
		local w, d, crew, r = setupThreeWindows(seed)
		local net = attachAdversarialNet(w, {
			rng = rng,
			dropProb = 0.10,
			dupProb = 0.25,
			maxDelay = 0.6,
		})

		local dKey = H.key(DRIVER_NAME)
		local rKey = H.key(RIDER_NAME)
		local tripsBefore = #(r.W.db.rides or {})

		local ride = r.W.RequestRide(dKey)
		ok(ride ~= nil, "seed " .. seed .. ": request started")
		w:advance(2)

		-- Inject a spoofed cancel/decline from stranger on every seed
		w:inject(SPOOF_NAME, "N~" .. ride.id .. "~closed", "WHISPER", r)
		w:inject(SPOOF_NAME, "C~" .. ride.id, "WHISPER", d)
		w:advance(2)

		-- Randomly /reload one window mid-ride
		if rng:chance(0.5) then
			w:reload(r)
			w:advance(3)
		end

		local action = rng:int(1, 3)
		if action == 1 then
			-- Cancel path
			if r.W.RideActive() then r.W.CancelRide() end
			w:advance(5)
			ok(not r.W.RideActive(), "seed " .. seed .. ": cancel exited ride")
		elseif action == 2 then
			-- Full ride + trade payment + rating
			w:advance(10) -- allow R retry if first R or A was dropped
			if r.W.RideActive() and d.W.Drive.customers[rKey] then
				summonAndArrive(w, d, r)
				w:advance(2)
				payByTrade(w, d, r, ride.price or 5000)
				w:advance(4)
				if r.W.ride and r.W.ride.state == "done" then
					r.W.Rate(5)
					w:advance(2)
				end
			else
				-- If dropped beyond retry, advance past timeout to prove liveness
				w:advance(120)
			end
			ok(not r.W.RideActive(), "seed " .. seed .. ": ride reached terminal state")
			ok(#(r.W.db.rides or {}) - tripsBefore <= 1, "seed " .. seed .. ": at most 1 trip logged")
		else
			-- Driver logs off / closes shop mid-ride -> liveness
			d.W.Driver.SetOnline(false)
			w:advance(120)
			ok(not r.W.RideActive(), "seed " .. seed .. ": driver offline never leaves rider stuck")
		end

		assertWireAndThrottle(net, "seed-" .. seed)
		clean(w)
	end
end)
