-- Tests of ScrollHop wire protocol (kind J + backwards-compatible D fields):
-- Wuber-to-Wuber handshake, non-Wuber rejection, closed/blocked/low-fee rejection,
-- stale hop expiry, and 2.6.0 client safety.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SCROLL_ITEM = 213548

test("net.scrollhop: Wuber-to-Wuber hop handshake works behind W.SCROLL_HOP_ON", function()
	local w = T.newWorld()
	local d = w:addClient("Keldorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local m = w:addClient("Jaina", { spot = "Stormwind", class = "MAGE" })
	d.env.IsResting = function() return true end
	m.env.IsResting = function() return true end
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	m:setBag(SCROLL_ITEM, 1)

	d.W.SCROLL_HOP_ON = true
	m.W.SCROLL_HOP_ON = true
	d.W.Drive.SetOpen(true)
	d.W.Drive.SetOpt("allowScrollHop", true)
	d.W.Drive.SetOpt("scrollHopFee", 5000)
	T.settle(w)

	-- Mage sends hop ask over Wuber addon wire (kind J)
	local sent = m.W.RequestScrollHop("Keldorn", 5000)
	eq(sent, true, "Mage sent J hop ask")
	w:advance(1)

	local hopReq = d.W.Drive.hops and d.W.Drive.hops["jaina"]
	ok(hopReq, "Driver received Wuber-to-Wuber hop ask")
	eq(hopReq.fee, 5000, "agreed fee carried")
	eq(hopReq.wuberVerified, true, "verified Wuber-to-Wuber via addon wire")
	eq(d.W.drivers["keldorn"], nil, "never mixed into W.drivers")

	-- Low/zero/negative fee is declined (and does not overwrite or create entry)
	d.W.Drive.hops["jaina"] = nil
	m.W.RequestScrollHop("Keldorn", 0)
	w:advance(1)
	eq(d.W.Drive.hops["jaina"], nil, "zero fee rejected")

	-- Blacklisted sender is declined
	d.W.Drive.Blacklist("Blockedhop", "test")
	local bm = w:addClient("Blockedhop", { spot = "Stormwind", class = "MAGE" })
	bm.env.IsResting = function() return true end
	bm.env.GetItemCooldown = function() return 0, 0, 1 end
	bm:setBag(SCROLL_ITEM, 1)
	bm.W.SCROLL_HOP_ON = true
	bm.W.RequestScrollHop("Keldorn", 5000)
	w:advance(1)
	eq(d.W.Drive.hops["blockedhop"], nil, "blacklisted sender rejected")

	-- Closed driver is declined
	d.W.Drive.SetOpen(false)
	m.W.RequestScrollHop("Keldorn", 5000)
	w:advance(1)
	eq(d.W.Drive.hops["jaina"], nil, "closed driver rejects hop ask")

	-- Stale hops expire via DR.Tick -> DR.ScrollHopTick
	d.W.Drive.SetOpen(true)
	d.W.Drive.hops["stale"] = { key = "stale", name = "Stale", at = d.W.Now() - 200 }
	w:advance(2)
	eq(d.W.Drive.hops["stale"], nil, "stale hop expired by DR.Tick")
	T.clean(w)
end)

test("net.scrollhop: non-Wuber customers cannot use the hop route", function()
	local w = T.newWorld()
	local d = w:addClient("Keldorn", { spot = "Orgrimmar", class = "WARLOCK" })
	d.env.IsResting = function() return true end
	d.W.SCROLL_HOP_ON = true
	d.W.Drive.SetOpen(true)
	d.W.Drive.SetOpt("allowScrollHop", true)
	w:advance(1)

	-- Public chat or plain whisper cannot book a hop
	d:fire("CHAT_MSG_WHISPER", "wtb scroll hop to org for 50s", "Plainmage")
	w:advance(1)
	eq(d.W.Drive.hops and d.W.Drive.hops["plainmage"], nil, "plain whisper cannot book hop")
	T.clean(w)
end)

test("net.scrollhop: 2.6.0 clients safely ignore hop wire messages and extra fields", function()
	local w = T.newWorld()
	local d = w:addClient("Keldorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local oldClient = w:addClient("Oldrider", { spot = "Stormwind", class = "WARRIOR" })
	d.env.IsResting = function() return true end
	d.W.SCROLL_HOP_ON = true
	-- Simulate 2.6.0 client where SCROLL_HOP_ON is false/nil
	oldClient.W.SCROLL_HOP_ON = false

	-- Sending a J message to oldClient must not error or pollute W.drivers / W.ride
	local wire = d.W.Encode("J", "ask", "rAbCdE", 5000, "MAGE")
	ok(type(wire) == "string" and #wire > 0, "J message encoded")
	oldClient:fire("CHAT_MSG_ADDON", oldClient.W.PREFIX, wire, "WHISPER", "Keldorn")
	w:advance(0.5)
	eq(oldClient.W.ride, nil, "2.6.0 client ignores J without creating a ride")
	T.clean(w)
end)
