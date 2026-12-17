-- Tests of ScrollHop wire protocol (kind J):
-- Wuber-to-Wuber handshake, immediate BookScrollHop on ask, Mage-side accept/decline state & events,
-- eligibility checks (class, resting, scroll item & cooldown), rate limiting, non-Wuber rejection,
-- stale hop expiry, and 2.6.0 client safety.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SCROLL_ITEM = 213548
local SCROLL_SPELL = 434752

local function readyMage(w, name, spot)
	local m = w:addClient(name or "Jaina", { spot = spot or "Stormwind", class = "MAGE" })
	m.env.IsResting = function() return true end
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	m:setBag(SCROLL_ITEM, 1)
	m.W.SCROLL_HOP_ON = true
	return m
end

local function readyDriver(w, name, spot)
	local d = w:addClient(name or "Keldorn", { spot = spot or "Orgrimmar", class = "WARLOCK" })
	d.env.IsResting = function() return true end
	d.W.SCROLL_HOP_ON = true
	d.W.Drive.SetOpen(true)
	d.W.Drive.SetOpt("allowScrollHop", true)
	d.W.Drive.SetOpt("scrollHopFee", 5000)
	return d
end

test("net.scrollhop: Wuber-to-Wuber handshake books immediately on ask and updates Mage accept state", function()
	local w = T.newWorld()
	local d = readyDriver(w, "Keldorn", "Orgrimmar")
	local m = readyMage(w, "Jaina", "Stormwind")
	T.settle(w)

	local mageEvents = {}
	m.W.Listen("SCROLL_HOP", function(h, ev, reason)
		mageEvents[#mageEvents + 1] = { state = h and h.state, ev = ev, reason = reason, fee = h and h.fee }
	end)
	local driverEvents = {}
	d.W.Listen("DRIVE_SCROLL_HOP", function(who, ev, fee, id)
		local cur = d.W.Drive.customers and d.W.Drive.customers["jaina"]
		driverEvents[#driverEvents + 1] = { who = who, ev = ev, fee = fee, id = id, state = cur and cur.state }
	end)

	-- Mage sends hop ask over Wuber addon wire (kind J)
	local sent, rideId = m.W.RequestScrollHop("Keldorn", 5000)
	eq(sent, true, "Mage sent J hop ask")
	ok(type(rideId) == "string" and rideId ~= "", "returned rideId")
	ok(m.W.scrollHop and m.W.scrollHop.state == "pending", "Mage recorded pending hop state")

	w:advance(2)

	-- Driver immediately booked Jaina via BookScrollHop before replying J|accept
	local hopReq = d.W.Drive.hops and d.W.Drive.hops["jaina"]
	ok(hopReq, "Driver received Wuber-to-Wuber hop ask")
	eq(hopReq.fee, 5000, "agreed fee carried")
	eq(hopReq.wuberVerified, true, "verified Wuber-to-Wuber via addon wire")
	eq(hopReq.booked, true, "hop immediately booked on ask")
	local c = d.W.Drive.customers["jaina"]
	ok(c, "BookScrollHop created customer immediately on ask")
	ok(c.state == "queued" or c.state == "invited", "customer queued (or invited by PumpInvites)")
	eq(c.scrollHop, true, "customer marked scrollHop = true")
	eq(c.price, 5000, "customer price set to agreed fee")
	eq(d.W.drivers["keldorn"], nil, "never mixed into W.drivers")
	eq(#driverEvents, 1, "driver fired DRIVE_SCROLL_HOP")
	eq(driverEvents[1].ev, "booked", "driver event is booked")
	eq(driverEvents[1].state, "queued", "customer was queued immediately when booked on ask")

	-- Mage received J|accept and updated state + fired SCROLL_HOP
	ok(m.W.scrollHop, "Mage still tracks hop")
	eq(m.W.scrollHop.state, "accepted", "Mage state transitioned to accepted")
	eq(m.W.scrollHop.fee, 5000, "Mage recorded accepted fee")
	eq(m.W.scrollHop.rideId, rideId, "rideId matches")
	eq(#mageEvents, 2, "Mage fired SCROLL_HOP on ask and accept")
	eq(mageEvents[1].ev, "ask", "first event is ask")
	eq(mageEvents[2].ev, "accept", "second event is accept")

	-- Because BookScrollHop ran immediately on ask, casting scroll after joining never triggers abuse
	w:group({ d.player.name, m.player.name })
	w:advance(1)
	local unit = d.W.Drive.units["jaina"] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-hop", SCROLL_SPELL)
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-hop", SCROLL_SPELL)
	w:advance(0.2)
	eq(d.W.Drive.BlockEntry("jaina"), nil, "accepted hop Mage never blacklisted for scroll cast")
	eq(d.W.Drive.scrollAbuse["jaina"], nil, "no abuse entry for accepted hop Mage")

	-- W.ClearScrollHop resets Mage state
	m.W.ClearScrollHop()
	eq(m.W.scrollHop, nil, "ClearScrollHop clears Mage hop state")
	T.clean(w)
end)

test("net.scrollhop: decline handling on Mage side for low fee, blocked, closed, opt-out, not resting", function()
	local w = T.newWorld()
	local d = readyDriver(w, "Keldorn", "Orgrimmar")
	local m = readyMage(w, "Jaina", "Stormwind")
	T.settle(w)

	local declines = {}
	m.W.Listen("SCROLL_HOP", function(h, ev, reason)
		if ev == "decline" then declines[#declines + 1] = { state = h.state, reason = reason } end
	end)

	-- 1. Low/zero fee declined with reason "price"
	local sent = m.W.RequestScrollHop("Keldorn", 0)
	eq(sent, true, "ask sent")
	w:advance(2)
	eq(d.W.Drive.hops["jaina"], nil, "zero fee rejected")
	eq(d.W.Drive.customers["jaina"], nil, "zero fee not booked")
	eq(m.W.scrollHop.state, "declined", "Mage state declined")
	eq(m.W.scrollHop.reason, "price", "decline reason is price")
	eq(#declines, 1, "decline event fired")

	-- 2. Rate limit blocks immediate retry within W.SCROLL_HOP_GAP
	local ok2, why2 = m.W.RequestScrollHop("Keldorn", 5000)
	eq(ok2, false, "immediate retry blocked by rate limit")
	eq(why2, "rate limit", "rate limit reason returned")

	-- 3. Closed driver declines with reason "closed" after gap passes
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	d.W.Drive.SetOpen(false)
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "ask sent after gap")
	w:advance(2)
	eq(d.W.Drive.hops["jaina"], nil, "closed driver rejects hop ask")
	eq(m.W.scrollHop.state, "declined", "Mage state declined on closed")
	eq(m.W.scrollHop.reason, "closed", "decline reason is closed")

	-- 4. Opt-out driver declines with "closed"
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	d.W.Drive.SetOpen(true)
	d.W.Drive.SetOpt("allowScrollHop", false)
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "ask sent")
	w:advance(2)
	eq(m.W.scrollHop.state, "declined", "opt-out driver declines")
	eq(m.W.scrollHop.reason, "closed", "opt-out decline reason")

	-- 5. Driver not resting declines with "closed"
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	d.W.Drive.SetOpt("allowScrollHop", true)
	d.env.IsResting = function() return false end
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "ask sent")
	w:advance(2)
	eq(m.W.scrollHop.state, "declined", "non-resting driver declines")
	eq(m.W.scrollHop.reason, "closed", "non-resting decline reason")

	-- 6. Blacklisted sender declined with "blocked"
	d.env.IsResting = function() return true end
	d.W.Drive.Blacklist("Blockedhop", "test")
	local bm = readyMage(w, "Blockedhop", "Stormwind")
	eq(bm.W.RequestScrollHop("Keldorn", 5000), true, "blocked Mage sends ask")
	w:advance(2)
	eq(d.W.Drive.hops["blockedhop"], nil, "blacklisted sender rejected")
	eq(bm.W.scrollHop.state, "declined", "blocked Mage sees declined")
	eq(bm.W.scrollHop.reason, "blocked", "decline reason is blocked")

	-- 7. Forged accept from wrong sender or wrong rideId is ignored on Mage side
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	d.W.Drive.SetOpen(false) -- keep driver from answering so Mage stays pending if we test before advance
	local m2 = readyMage(w, "Honestmage", "Stormwind")
	local s2, id2 = m2.W.RequestScrollHop("Keldorn", 5000)
	eq(s2, true, "m2 sent ask")
	local badSenderWire = d.W.Encode("J", "accept", id2, 5000)
	m2:fire("CHAT_MSG_ADDON", m2.W.PREFIX, badSenderWire, "WHISPER", "Spoofer")
	eq(m2.W.scrollHop.state, "pending", "forged accept from wrong sender ignored")
	local badIdWire = d.W.Encode("J", "accept", "wrongid", 5000)
	m2:fire("CHAT_MSG_ADDON", m2.W.PREFIX, badIdWire, "WHISPER", "Keldorn")
	eq(m2.W.scrollHop.state, "pending", "forged accept with wrong rideId ignored")

	-- 8. Stale hops expire via DR.Tick -> DR.ScrollHopTick
	d.W.Drive.SetOpen(true)
	d.W.Drive.hops["stale"] = { key = "stale", name = "Stale", at = d.W.Now() - 200 }
	w:advance(2)
	eq(d.W.Drive.hops["stale"], nil, "stale hop expired by DR.Tick")
	T.clean(w)
end)

test("net.scrollhop: Mage eligibility checks (class, resting, scroll count, C_Container & C_Item cooldown)", function()
	local w = T.newWorld()
	local war = w:addClient("Warriorhop", { spot = "Stormwind", class = "WARRIOR" })
	war.env.IsResting = function() return true end
	war:setBag(SCROLL_ITEM, 1)
	war.W.SCROLL_HOP_ON = true
	local okW, whyW = war.W.RequestScrollHop("Keldorn", 5000)
	eq(okW, false, "non-Mage rejected")
	eq(whyW, "not mage", "reason: not mage")

	local m = w:addClient("Tiredmage", { spot = "Stormwind", class = "MAGE" })
	m.W.SCROLL_HOP_ON = true
	m.env.IsResting = function() return false end
	m:setBag(SCROLL_ITEM, 1)
	local okR, whyR = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okR, false, "non-resting Mage rejected")
	eq(whyR, "not resting", "reason: not resting")

	m.env.IsResting = function() return true end
	m:setBag(SCROLL_ITEM, 0)
	local okS, whyS = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okS, false, "Mage without scroll rejected")
	eq(whyS, "no scroll", "reason: no scroll")

	-- Cooldown via C_Container.GetItemCooldown (active cooldown > 1.5s)
	m:setBag(SCROLL_ITEM, 1)
	m.env.GetItemCooldown = false -- (false, not nil: nil leaves harness api.GetItemCooldown reachable via __index)
	local nowT = m.W.Now()
	m.env.C_Container = { GetItemCooldown = function() return nowT, 300, 1 end }
	local okC1, whyC1 = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okC1, false, "C_Container cooldown blocks hop")
	eq(whyC1, "cooldown", "reason: cooldown (C_Container)")

	-- Cooldown via C_Item.GetItemCooldown (active cooldown > 1.5s)
	m.env.C_Container = false -- (false, as above: the harness has a C_Container too)
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return nowT, 300, 1 end }
	local okC2, whyC2 = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okC2, false, "C_Item cooldown blocks hop")
	eq(whyC2, "cooldown", "reason: cooldown (C_Item)")

	-- 1.5s GCD must NOT falsely block hop
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return nowT, 1.5, 1 end }
	local okGcd = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okGcd, true, "1.5s GCD does not block RequestScrollHop")

	-- Expired cooldown (start + dur <= GetTime()) must NOT falsely block hop
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	local laterT = m.W.Now()
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return laterT - 400, 300, 1 end }
	local okExp = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okExp, true, "expired cooldown does not block RequestScrollHop")
	T.clean(w)
end)

test("net.scrollhop: active summon rider or crew sending J|ask is declined without overwriting ride", function()
	local w = T.newWorld()
	local d = readyDriver(w, "Keldorn", "Orgrimmar")
	local m = readyMage(w, "Sneakymage", "Stormwind")
	T.settle(w)

	-- Sneakymage is already an active joined summon rider for 15000c
	local c = d.W.Drive.Request("Sneakymage", "Orgrimmar", 15000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)
	eq(c.state, "joined", "Sneakymage is active joined summon rider")
	c.price = 15000

	-- Sending J|ask for 5000c must be declined with "busy" and never overwrite fare/state/scrollHop
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "Sneakymage sends J|ask")
	w:advance(2)
	eq(c.state, "joined", "active rider state preserved")
	eq(c.price, 15000, "active rider higher fare preserved")
	eq(c.scrollHop, nil, "active rider scrollHop remains nil")
	eq(d.W.Drive.hops["sneakymage"], nil, "no hop recorded for active rider")
	eq(m.W.scrollHop.state, "declined", "Sneakymage receives decline")
	eq(m.W.scrollHop.reason, "busy", "decline reason is busy")

	-- Crew/helper sending J|ask is declined with "closed"
	local cm = readyMage(w, "Crewhelper", "Stormwind")
	d.W.Drive.helpers["crewhelper"] = true
	eq(cm.W.RequestScrollHop("Keldorn", 5000), true, "crew helper sends J|ask")
	w:advance(2)
	eq(d.W.Drive.hops["crewhelper"], nil, "no hop recorded for crew helper")
	eq(cm.W.scrollHop.state, "declined", "crew helper receives decline")
	eq(cm.W.scrollHop.reason, "closed", "decline reason is closed")

	-- Crafted "1e309" (inf) wire payload is declined with "price" (never sets inf price),
	-- and repeated spam asks from the same sender are rate-limited on J|decline replies
	local spamSent = 0
	local origSendTo = d.W.SendTo
	d.W.SendTo = function(target, kind, op, ...)
		if kind == "J" and op == "decline" then spamSent = spamSent + 1 end
		return origSendTo(target, kind, op, ...)
	end
	local infWire = d.W.Encode("J", "ask", "InfOne", "1e309", "MAGE")
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, infWire, "WHISPER", "Spammage")
	eq(d.W.Drive.hops["spammage"], nil, "1e309 wire payload rejected")
	eq(d.W.Drive.customers["spammage"], nil, "1e309 never creates customer")
	eq(spamSent, 1, "first decline sent")
	local infWire2 = d.W.Encode("J", "ask", "InfTwo", "1e309", "MAGE")
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, infWire2, "WHISPER", "Spammage")
	eq(spamSent, 1, "second immediate decline from same sender throttled by W.SCROLL_HOP_GAP")

	-- Oversized / invalid rideId is silently dropped without storing or echoing back
	local beforeBadId = spamSent
	local longIdWire = d.W.Encode("J", "ask", "oversizedRideId1234567890", 5000, "MAGE")
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, longIdWire, "WHISPER", "Badidmage")
	eq(d.W.Drive.hops["badidmage"], nil, "oversized rideId ignored")
	eq(spamSent, beforeBadId, "oversized rideId never echoed in J|decline")
	T.clean(w)
end)

test("net.scrollhop: driver readiness (paused/raid/CanInvite) and Mage accept fee-cap checks", function()
	local w = T.newWorld()
	local d = readyDriver(w, "Keldorn", "Orgrimmar")
	local m = readyMage(w, "Jaina", "Stormwind")
	T.settle(w)

	-- 1. Paused driver declines with "closed"
	d.W.Drive.SetPaused(true)
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "ask sent to paused driver")
	w:advance(2)
	eq(d.W.Drive.hops["jaina"], nil, "paused driver does not book hop")
	eq(m.W.scrollHop.state, "declined", "Mage receives decline from paused driver")
	eq(m.W.scrollHop.reason, "closed", "paused decline reason is closed")

	-- 2. Driver not selling (e.g. raid mode: DR.Selling() == false while DR.IsOpen() == true) declines with "closed"
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	d.W.Drive.SetPaused(false)
	local origSelling, origIsOpen = d.W.Drive.Selling, d.W.Drive.IsOpen
	d.W.Drive.Selling = function() return false end
	d.W.Drive.IsOpen = function() return true end
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "ask sent to raid-mode driver")
	w:advance(2)
	eq(d.W.Drive.hops["jaina"], nil, "raid-mode driver does not book hop")
	eq(m.W.scrollHop.state, "declined", "Mage receives decline from raid-mode driver")
	eq(m.W.scrollHop.reason, "closed", "raid-mode decline reason is closed")
	d.W.Drive.Selling, d.W.Drive.IsOpen = origSelling, origIsOpen

	-- 3. Crew clicker who cannot invite declines with "busy"
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	local origCanInvite = d.W.Drive.CanInvite
	d.W.Drive.CanInvite = function() return false end
	eq(m.W.RequestScrollHop("Keldorn", 5000), true, "ask sent to non-inviter")
	w:advance(2)
	eq(d.W.Drive.hops["jaina"], nil, "non-inviter does not book hop")
	eq(m.W.scrollHop.state, "declined", "Mage receives decline from non-inviter")
	eq(m.W.scrollHop.reason, "busy", "non-inviter decline reason is busy")
	d.W.Drive.CanInvite = origCanInvite

	-- 4. Mage rejects J|accept if driver tries to raise fee above offered h.fee
	w:advance(m.W.SCROLL_HOP_GAP + 1)
	d.W.Drive.SetOpen(false) -- keep driver from auto-answering so we can inject forged accept
	local okAsk, rid = m.W.RequestScrollHop("Keldorn", 5000)
	eq(okAsk, true, "ask sent")
	local baitWire = d.W.Encode("J", "accept", rid, 90000)
	m:fire("CHAT_MSG_ADDON", m.W.PREFIX, baitWire, "WHISPER", "Keldorn")
	eq(m.W.scrollHop.state, "pending", "J|accept with higher fee than offered is rejected")
	eq(m.W.scrollHop.fee, 5000, "offered fee preserved")
	T.clean(w)
end)

test("net.scrollhop: non-Wuber customers cannot use the hop route", function()
	local w = T.newWorld()
	local d = readyDriver(w, "Keldorn", "Orgrimmar")
	w:advance(1)

	-- Public chat or plain whisper cannot book a hop
	d:fire("CHAT_MSG_WHISPER", "wtb scroll hop to org for 50s", "Plainmage")
	w:advance(1)
	eq(d.W.Drive.hops and d.W.Drive.hops["plainmage"], nil, "plain whisper cannot book hop")
	T.clean(w)
end)

test("net.scrollhop: 2.6.0 clients safely ignore hop wire messages and W.PROTO stays 1", function()
	local w = T.newWorld()
	local d = readyDriver(w, "Keldorn", "Orgrimmar")
	local oldClient = w:addClient("Oldrider", { spot = "Stormwind", class = "WARRIOR" })
	eq(d.W.PROTO, 1, "W.PROTO stays unchanged at 1")
	-- Simulate 2.6.0 client where SCROLL_HOP_ON is false/nil
	oldClient.W.SCROLL_HOP_ON = false

	-- Sending a J message to oldClient must not error or pollute W.drivers / W.ride / W.scrollHop
	local wire = d.W.Encode("J", "ask", "rAbCdE", 5000, "MAGE")
	ok(type(wire) == "string" and #wire > 0, "J message encoded")
	oldClient:fire("CHAT_MSG_ADDON", oldClient.W.PREFIX, wire, "WHISPER", "Keldorn")
	w:advance(0.5)
	eq(oldClient.W.ride, nil, "2.6.0 client ignores J without creating a ride")
	eq(oldClient.W.scrollHop, nil, "2.6.0 client ignores J without setting scrollHop")
	T.clean(w)
end)
