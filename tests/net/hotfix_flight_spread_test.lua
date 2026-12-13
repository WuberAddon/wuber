-- Tests of 2.6.3 fix step 05: flight-price replies to a channel beacon are spread out,
-- and an incoming F whisper no longer triggers a K gossip reply.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local clean, settle, rider, TESTCHAR = T.clean, T.settle, T.rider, T.TESTCHAR

local RATCHET = {
	{ name = "Ratchet, The Barrens", type = "CURRENT", cost = 0 },
	{ name = "Gadgetzan, Tanaris", type = "REACHABLE", cost = 2345 },
	{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 610 },
	{ name = "Crossroads, The Barrens", type = "REACHABLE", cost = 150 },
	{ name = "Everlook, Winterspring", type = "REACHABLE", cost = 3800 },
}

-- (2.6.5: an open driver gets no unasked price, so the spread is tested with a busy one)
local D_221 = "D~1~Gadgetzan~1446~515~285~5000~Rides~busy~1~1~H~2.2.1"

local function sent(w, from, pattern, target)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.prefix == "WUBER" and e.result == 0 and e.text:find(pattern)
			and (not target or e.target == target) then
			out[#out + 1] = e
		end
	end
	return out
end

local function setupRider(w)
	local a = rider(w, TESTCHAR, { spot = "Ratchet" })
	settle(w)
	w:openTaxi(a, RATCHET)
	w:addBot("New Lock", { spot = "Gadgetzan" })
	return a
end

test("hotfix flight spread: channel D waits at least 10 s and sends one F by 181 s", function()
	local w = H.NewWorld({})
	setupRider(w)
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(9)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 0, "no F in the first 9 s")
	w:advance(172)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "one F by 181 s")
	clean(w)
end)

test("hotfix flight spread: ten channel beacons with new prices send at most one F per session", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	local towns = { "orgrimmar", "undercity", "thunder bluff", "crossroads", "camp mojache",
		"brackenwall village", "splintertree post", "sun rock retreat", "shadowprey village", "freewind post" }
	for i = 1, 10 do
		ok(W.FlightMerge("H", "booty bay", towns[i], 500 + i, nil, a.env.time() - i * 60, "p"), "merged " .. towns[i])
		w:inject("New Lock", D_221, "CHANNEL")
		w:advance(60)
	end
	w:advance(200)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "at most 1 channel-triggered F per driver per session")
	clean(w)
end)

test("hotfix flight spread: guard - whisper D still shares at once", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	w:inject("New Lock", D_221, "WHISPER", a)
	w:advance(1)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "whisper D shares within 1 s")
	clean(w)
end)

test("hotfix flight spread: guard - pending price ask answers channel D at once and is not counted", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	local dkey = W.Key("New Lock")
	W.FlyNet.wants[dkey] = { ["ratchet|gadgetzan"] = true }
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(1)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "asked price goes within 1 s")
	eq(W.FlyNet.chanSent[dkey] or 0, 0, "answered ask is not counted in chanSent")
	clean(w)
end)

test("hotfix flight spread: second channel D while timer pending does not add a second timer", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	local dkey = W.Key("New Lock")
	w:inject("New Lock", D_221, "CHANNEL")
	ok(W.FlyNet.later[dkey], "timer pending after first D")
	w:advance(1)
	w:inject("New Lock", D_221, "CHANNEL")
	ok(W.FlyNet.later[dkey], "timer still pending after second D")
	w:advance(180)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "only one F by 181 s")
	clean(w)
end)

test("hotfix flight spread: delay bounds are 10 s to 180 s", function()
	local w = H.NewWorld({})
	setupRider(w)
	local realRand = math.random
	math.random = function() return 0 end
	w:inject("New Lock", D_221, "CHANNEL")
	math.random = realRand
	w:advance(9.9)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 0, "min bound: not out at 9.9 s")
	w:advance(0.6)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "min bound: out by 10.5 s")
	clean(w)

	local w2 = H.NewWorld({})
	setupRider(w2)
	math.random = function() return 0.999999 end
	w2:inject("New Lock", D_221, "CHANNEL")
	math.random = realRand
	w2:advance(179.5)
	eq(#sent(w2, TESTCHAR, "^F~", "New Lock"), 0, "max bound: not out at 179.5 s")
	w2:advance(1.0)
	eq(#sent(w2, TESTCHAR, "^F~", "New Lock"), 1, "max bound: out by 180.5 s")
	clean(w2)
end)

test("hotfix flight spread: cap stops further channel timers while uncounted allows sending", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	local dkey = W.Key("New Lock")
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(181)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "first counted F sent")
	eq(W.FlyNet.chanSent[dkey], 1, "chanSent is 1")
	W.FlightMerge("H", "booty bay", "orgrimmar", 777, nil, a.env.time(), "p")
	w:inject("New Lock", D_221, "CHANNEL")
	eq(W.FlyNet.later[dkey], nil, "after cap: no timer set")
	w:advance(181)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "after cap: no second F sent")
	clean(w)
end)

test("hotfix flight spread: only a queued F counts toward chanSent", function()
	local w = H.NewWorld({})
	local a = rider(w, TESTCHAR, { spot = "Ratchet" })
	settle(w)
	local W = a.W
	w:addBot("New Lock", { spot = "Gadgetzan" })
	local dkey = W.Key("New Lock")
	-- nothing to share yet: two beacons
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(181)
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(181)
	eq(W.FlyNet.chanSent[dkey] or 0, 0, "nothing shared -> chanSent stays 0")
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 0, "no F sent")
	-- now we learn prices: next beacon still sends
	w:openTaxi(a, RATCHET)
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(181)
	eq(#sent(w, TESTCHAR, "^F~", "New Lock"), 1, "later beacon with prices still sends")
	eq(W.FlyNet.chanSent[dkey], 1, "chanSent is now 1")
	clean(w)
end)

test("hotfix flight spread: incoming F whisper never sends K, while Q still does and offline/peer clear", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	-- hear a driver so gossipNames is non-empty
	w:inject("New Lock", D_221, "CHANNEL")
	w:addBot("Peer One", { spot = "Ratchet" })
	w:addBot("Peer Two", { spot = "Ratchet" })
	local p1Key = W.Key("Peer One")
	W.fallback.offlineUntil[p1Key] = a.env.time() + 600
	w:inject("Peer One", "F~1~H~orgrimmar:crossroads:150:0:", "WHISPER", a)
	w:advance(5)
	eq(#sent(w, TESTCHAR, "^K~", "Peer One"), 0, "no K sent for incoming F")
	eq(W.fallback.offlineUntil[p1Key], nil, "offlineUntil cleared on incoming F")
	ok(W.db.peers[p1Key] ~= nil, "rememberPeer still recorded Peer One")
	-- guard: incoming Q from a new peer under the same conditions still gets a K
	w:inject("Peer Two", "Q~1~1", "WHISPER", a)
	w:advance(5)
	eq(#sent(w, TESTCHAR, "^K~", "Peer Two"), 1, "incoming Q still triggers a K")
	clean(w)
end)

test("hotfix flight spread: channel D from driver not in W.drivers sets no timer and sends no F", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	w:addBot("Cheap Lock", { spot = "Gadgetzan" })
	local ckey = W.Key("Cheap Lock")
	-- price 100 is below W.MIN_PRICE, so heardBeacon rejects and leaves W.drivers[ckey] nil
	w:inject("Cheap Lock", "D~1~Gadgetzan~1446~515~285~100~Rides~open~1~1~H~2.2.1", "CHANNEL")
	eq(W.drivers[ckey], nil, "driver not in W.drivers")
	eq(W.FlyNet.later[ckey], nil, "no timer set")
	w:advance(181)
	eq(#sent(w, TESTCHAR, "^F~", "Cheap Lock"), 0, "no F sent")
	clean(w)
end)

test("hotfix flight spread: later and chanSent rows are forgotten after 1800 s", function()
	local w = H.NewWorld({})
	local a = setupRider(w)
	local W = a.W
	local dkey = W.Key("New Lock")
	w:inject("New Lock", D_221, "CHANNEL")
	w:advance(181)
	eq(W.FlyNet.chanSent[dkey], 1, "chanSent recorded")
	W.drivers[dkey] = nil
	w:advance(3600)
	-- run an F path for another peer so forget() runs
	w:addBot("Other Peer", { spot = "Ratchet" })
	w:inject("Other Peer", "F~1~H~orgrimmar:crossroads:150:0:", "WHISPER", a)
	eq(W.FlyNet.later[dkey], nil, "later row forgotten")
	eq(W.FlyNet.chanSent[dkey], nil, "chanSent row forgotten")
	clean(w)
end)
