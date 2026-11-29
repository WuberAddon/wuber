-- Guard tests for Wuber/Net/Outreach.lua and Wuber/Net/Flights.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W
end

---------------------------------------------------------------------------
-- Net.Outreach
---------------------------------------------------------------------------

-- guards Wuber/Net/Outreach.lua:69 (swap and->or: AdvertText omits destination when dest is empty or Unknown)
test("mutation b10 net: AdvertText omits destination phrase when dest is Unknown or empty", function()
	local w, _, W = setupClient()
	local known = W.AdvertText("Orgrimmar", 5000)
	ok(known:find("Selling summons to Orgrimmar, ", 1, true) ~= nil, "known dest includes 'to Orgrimmar'")
	local unk = W.AdvertText("Unknown", 5000)
	ok(unk:find("Selling summons, ", 1, true) ~= nil, "Unknown dest omits 'to Unknown'")
	ok(unk:find("to Unknown", 1, true) == nil, "no 'to Unknown' in advert")
	local emp = W.AdvertText("", 5000)
	ok(emp:find("Selling summons, ", 1, true) ~= nil, "empty dest omits 'to'")
	T.clean(w)
end)

-- guards Wuber/Net/Outreach.lua:109 (swap and->or: AdvertChannel falls back to GetChannelName when GetChannelList fails)
-- guards Wuber/Net/Outreach.lua:118 (swap and->or: AdvertChannel requires city place.kind for Services channel)
-- guards Wuber/Net/Outreach.lua:122 (cmp ~=->==: AdvertChannel skips Services outside capital and picks Trade)
test("mutation b10 net: AdvertChannel picks Services only in a capital and falls back to GetChannelName", function()
	local w, c, W = setupClient({ spot = "Crossroads", class = "WARLOCK", faction = "Horde" })
	local origList, origName, origDestHere = c.env.GetChannelList, c.env.GetChannelName, W.DestHere

	c.env.GetChannelList = function()
		return 1, "Trade (Services) - City", false, 2, "Trade - City", false
	end
	W.DestHere = function() return "The Barrens", { name = "Crossroads", kind = "town" } end
	local idx, _, base = W.AdvertChannel()
	eq(idx, 2, "non-capital falls back to Trade channel")
	eq(base, "trade", "non-capital base is trade")

	W.DestHere = function() return "Orgrimmar", { name = "Orgrimmar", kind = "city" } end
	local cidx, _, cbase = W.AdvertChannel()
	eq(cidx, 1, "capital picks Services channel")
	eq(cbase, "services", "capital base is services")

	c.env.GetChannelList = function() error("list unavailable") end
	c.env.GetChannelName = function(i)
		if i == 3 then return 3, "LookingForGroup" end
		return 0, nil
	end
	local fidx, _, fbase = W.AdvertChannel()
	eq(fidx, 3, "falls back to GetChannelName when GetChannelList errors")
	eq(fbase, "lookingforgroup", "fallback base is lookingforgroup")

	c.env.GetChannelList = function() return end
	eq(W.AdvertChannel(), nil, "does not fall back to GetChannelName when GetChannelList succeeded empty")

	c.env.GetChannelList, c.env.GetChannelName, W.DestHere = origList, origName, origDestHere
	T.clean(w)
end)

-- guards Wuber/Net/Outreach.lua:161 (cmp >=->==: AdvertWords strips guild and service names of length >= 2)
-- guards Wuber/Net/Outreach.lua:175 (cmp ==->~=: AdvertOwnText strips repeated leading [Wuber] tags)
-- guards Wuber/Net/Outreach.lua:179 (cmp ==->~=: AdvertOwnText rejects empty text after stripping tag)
test("mutation b10 net: AdvertWords strips guild/service names and AdvertOwnText strips tag and rejects empty", function()
	local w, c, W = setupClient()
	local origGuild = c.env.GetGuildInfo
	c.env.GetGuildInfo = function() return "Gold Diggers" end
	local stripped = W.AdvertWords("Join Gold Diggers for 50s summons")
	ok(stripped:lower():find("gold diggers", 1, true) == nil, "guild name stripped case-insensitively")
	ok(stripped:find("50s", 1, true) == nil, "money amount stripped")
	c.env.GetGuildInfo = origGuild

	local emptyLine, emptyWhy = W.AdvertOwnText("[wuber] [WUBER]   ")
	eq(emptyLine, nil, "tag-only text returns nil")
	eq(emptyWhy, "text", "tag-only text returns 'text' reason")

	local cleanLine = W.AdvertOwnText("[wuber] Summons to Orgrimmar, 50s")
	ok(type(cleanLine) == "string" and cleanLine:find("^%[Wuber%] Summons") ~= nil, "leading tag normalized once")
	ok(cleanLine:lower():find("[wuber] [wuber]", 1, true) == nil, "no duplicate tag")
	T.clean(w)
end)

-- guards Wuber/Net/Outreach.lua:214 (if cond negated: AdvertPlan blocks in combat)
-- guards Wuber/Net/Outreach.lua:216 (swap and->or: AdvertPlan blocks in test mode)
-- guards Wuber/Net/Outreach.lua:222 (if cond negated: AdvertPlan falls back when opts.channel is not joined)
-- guards Wuber/Net/Outreach.lua:239 (cmp ~=->==: AdvertPosted rejects non-table plan)
test("mutation b10 net: AdvertPlan enforces combat/test blocks and channel fallback; AdvertPosted validates plan", function()
	local w, c, W = setupClient()
	local origCombat, origBeacon, origChan = W.InCombat, W.DriverBeacon, W.AdvertChannel
	local origName = c.env.GetChannelName

	W.InCombat = function() return true end
	local p, why = W.AdvertPlan("Orgrimmar", 5000)
	eq(p, nil, "blocked in combat")
	eq(why, "combat", "combat reason")
	W.InCombat = function() return false end

	W.DriverBeacon = function() return { only = true } end
	p, why = W.AdvertPlan("Orgrimmar", 5000)
	eq(p, nil, "blocked in test mode")
	eq(why, "test", "test reason")
	W.DriverBeacon = origBeacon

	c.env.GetChannelName = function() return 0, nil end
	W.AdvertChannel = function() return 2, "Trade - City", "trade" end
	p = W.AdvertPlan("Orgrimmar", 5000, { channel = 9 })
	ok(p ~= nil and p.index == 2, "unjoined opts.channel falls back to AdvertChannel")
	eq(p.macro:sub(1, 3), "/2 ", "macro uses fallback channel index")

	eq(W.AdvertPosted(nil), false, "AdvertPosted rejects nil")
	eq(W.AdvertPosted("bad"), false, "AdvertPosted rejects string")

	W.InCombat, W.AdvertChannel, c.env.GetChannelName = origCombat, origChan, origName
	T.clean(w)
end)

-- guards Wuber/Net/Outreach.lua:394 (swap or->and: HeardChatLine ignores our own Wuber channel)
-- guards Wuber/Net/Outreach.lua:398 (swap and->or: HeardChatLine ignores creator off founder ruleset)
-- guards Wuber/Net/Outreach.lua:408 (drop statement: HeardChatLine clears offlineUntil for heard driver)
test("mutation b10 net: HeardChatLine ignores Wuber channel and clears offlineUntil on public advert", function()
	local w, _, W = setupClient()
	local netMod = W.Mod("Net.Base")
	local fb = netMod.fb

	local ignored = W.HeardChatLine("[Wuber] Selling summons to Orgrimmar, 50s", "Bea Jones", W.CHANNEL, "channel")
	eq(ignored, nil, "our own channel is ignored")

	local origRuleset, origCreator = W.OnFounderRuleset, W.IsCreator
	W.OnFounderRuleset = function() return false end
	W.CREATOR["creator one"] = true
	local creatorIgnored = W.HeardChatLine("[Wuber] Selling summons to Orgrimmar, 50s", "Creator One", "2. Trade - City", "trade")
	eq(creatorIgnored, nil, "creator ignored off founder ruleset")
	W.CREATOR["creator one"] = nil
	W.OnFounderRuleset, W.IsCreator = origRuleset, origCreator

	local key = W.Key("Bea Jones")
	fb.offlineUntil[key] = netMod.now() + 300
	local heard = W.HeardChatLine("[Wuber] Selling summons to Orgrimmar, 50s", "Bea Jones", "2. Trade - City", "trade")
	eq(heard, key, "public advert accepted")
	eq(fb.offlineUntil[key], nil, "offlineUntil cleared when driver advertises")
	T.clean(w)
end)

-- guards Wuber/Net/Outreach.lua:432 (cmp ==->~=: NetStatus singular vs plural whisper driver text)
-- guards Wuber/Net/Outreach.lua:446 (if cond negated: NetStatusLines notes cantSend listening-only)
-- guards Wuber/Net/Outreach.lua:449 (cmp >->==: NetStatusLines caps driver list at 6 with ellipsis)
test("mutation b10 net: NetStatus singular/plural and NetStatusLines cantSend and 6-driver cap", function()
	local w, _, W = setupClient()
	local origChanIdx, origDrivers, origCant = W.ChannelIndex, W.DriversSorted, W.net.cantSend
	W.ChannelIndex = function() return nil end
	W.net.byWhisper = 1
	eq(W.NetStatus(), "Network: channel not joined, 1 driver by whisper.", "singular 1 driver by whisper")
	W.net.byWhisper = 2
	eq(W.NetStatus(), "Network: channel not joined, 2 drivers by whisper.", "plural 2 drivers by whisper")

	W.net.cantSend = true
	local list = {}
	for i = 1, 7 do
		list[i] = { name = "Driver " .. i, realm = "Realm", via = "WHISPER" }
	end
	W.DriversSorted = function() return list end
	local lines = W.NetStatusLines()
	ok(lines[1]:find("listening only", 1, true) ~= nil, "cantSend note included on network line")
	ok(lines[2]:find("Driver 6:", 1, true) ~= nil, "6th driver listed")
	ok(lines[2]:find("Driver 7:", 1, true) == nil, "7th driver omitted")
	ok(lines[2]:find("...", 1, true) ~= nil, "ellipsis shown after 6 drivers")

	W.ChannelIndex, W.DriversSorted, W.net.cantSend = origChanIdx, origDrivers, origCant
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Net.Flights
---------------------------------------------------------------------------

-- guards Wuber/Net/Flights.lua:164 (if cond negated: flyMaybe returns false when W.Faction() is neutral/unknown)
-- guards Wuber/Net/Flights.lua:178 (cmp >=->==: flyMaybe stops after NETK.FLY_PEER_MAX sends to peer)
-- guards Wuber/Net/Flights.lua:200 (drop statement: flyMaybe restores sentTo when enqueue fails)
test("mutation b10 net: flyMaybe checks faction, peer cap, and rolls back sentTo when enqueue fails", function()
	local w, _, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	local CX = W.Mod("Net.Community").CX
	local NETK = W.Mod("Net.Base").NETK
	local peerKey = W.Key("Peer One")
	W.FlyNet.capable[peerKey] = true

	local origFaction = W.Faction
	W.Faction = function() return nil end
	eq(CX.flyMaybe("Peer One", peerKey), false, "flyMaybe false when faction unknown")
	W.Faction = origFaction

	local origShare, origCant = W.FlightShareList, W.net.cantSend
	W.FlightShareList = function()
		return { { k = "H|orgrimmar|ratchet", from = "orgrimmar", to = "ratchet", c = 500, at = W.Mod("Net.Base").clock(), own = true } }
	end

	W.FlyNet.count[peerKey] = NETK.FLY_PEER_MAX + 1
	eq(CX.flyMaybe("Peer One", peerKey), false, "flyMaybe false past FLY_PEER_MAX")
	W.FlyNet.count[peerKey] = 0

	-- Hold queue flush so the first NETK.FLY_QUEUED (3) F messages stay queued (roomLeft=1>0) and the 4th fails enqueue
	local origFlush = W.FlushQueue
	W.FlushQueue = function() end
	for i = 1, NETK.FLY_QUEUED do
		local fk = W.Key("Peer Fill " .. i)
		W.FlyNet.capable[fk] = true
		CX.flyMaybe("Peer Fill " .. i, fk)
	end
	eq(CX.flyMaybe("Peer One", peerKey), false, "flyMaybe false when enqueue rejects full F queue")
	local st = W.FlyNet.sentTo[peerKey]
	eq(st and st["H|orgrimmar|ratchet"], nil, "sentTo rolled back when flySend fails")
	W.FlushQueue = origFlush
	W.FlushQueue()
	w:advance(5)

	local peerOk = W.Key("Peer Ok")
	W.FlyNet.capable[peerOk] = true
	W.FlyNet.sent = {}
	W.FlyNet.queued = {}
	eq(CX.flyMaybe("Peer Ok", peerOk), true, "flyMaybe succeeds when faction is valid and queue has room")

	W.FlightShareList, W.net.cantSend = origShare, origCant
	T.clean(w)
end)

-- guards Wuber/Net/Flights.lua:215 (if cond negated: AskFlight returns false when FlightCost already knows a price)
-- guards Wuber/Net/Flights.lua:222 (swap or->and: AskFlight enforces per-route cooldown)
test("mutation b10 net: AskFlight skips when FlightCost exists and enforces per-route cooldown", function()
	local w, _, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	local dKey = W.Key("Driver One")
	W.drivers[dKey] = { key = dKey, name = "Driver One", dest = "Ratchet", ver = "2.4.0" }

	local origCost, origPlaces = W.FlightCost, W.FLY.places
	W.FlightCost = function() return 500 end
	eq(W.AskFlight(dKey), false, "AskFlight false when FlightCost already known")

	W.FlightCost = function() return nil end
	W.FLY.places = function() return "orgrimmar", "ratchet" end
	W.FlyNet.queued[dKey] = W.Mod("Net.Base").now()
	eq(W.AskFlight(dKey), false, "AskFlight blocked while another F to driver is queued")
	W.FlyNet.queued[dKey] = nil
	eq(W.AskFlight(dKey), true, "AskFlight succeeds when no FlightCost")
	eq(W.AskFlight(dKey), false, "AskFlight blocked on immediate repeat by cooldown")

	W.FlightCost, W.FLY.places = origCost, origPlaces
	T.clean(w)
end)

-- guards Wuber/Net/Flights.lua:235 (cmp <=->==: flyHeard enforces NETK.FLY_IN_CAP per peer per minute)
-- guards Wuber/Net/Flights.lua:240 (swap or->and: flyHeard rejects wrong-faction F message)
-- guards Wuber/Net/Flights.lua:264 (swap and->or: flyHeard rejects out-of-range copper and keeps valid secs)
-- guards Wuber/Net/Flights.lua:265 (swap and->or: flyHeard rejects out-of-range secs and keeps valid copper)
test("mutation b10 net: flyHeard enforces faction, rate cap, and copper/secs bounds", function()
	local w, _, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	local CX = W.Mod("Net.Community").CX
	local NETK = W.Mod("Net.Base").NETK
	local pKey = W.Key("Peer Two")

	local merged = {}
	local origMerge, origPlaces = W.FlightMerge, W.FLY.places
	W.FLY.places = function(s, a, b) return a, b end
	W.FlightMerge = function(s, a, b, cn, sn)
		merged[#merged + 1] = { s = s, a = a, b = b, cn = cn, sn = sn }
		return true
	end

	-- Wrong faction ('A' for Horde client) is ignored
	CX.flyHeard("Peer Two", pKey, { "A", "orgrimmar:ratchet:500:1:90" })
	eq(#merged, 0, "wrong faction F ignored")

	-- Out-of-range copper (0) with valid secs (90) -> cn nil, sn 90
	-- Valid copper (500) with out-of-range secs (1) -> cn 500, sn nil
	CX.flyHeard("Peer Two", pKey, { "H", "orgrimmar:ratchet:0:1:90", "orgrimmar:crossroads:500:1:1" })
	eq(#merged, 2, "two bounded entries merged")
	eq(merged[1].cn, nil, "zero copper rejected")
	eq(merged[1].sn, 90, "valid secs kept")
	eq(merged[2].cn, 500, "valid copper kept")
	eq(merged[2].sn, nil, "too-short secs rejected")

	-- Exceeding FLY_IN_CAP (3 per minute) drops incoming message
	W.FlyNet.inAt[pKey][#W.FlyNet.inAt[pKey] + 1] = W.Mod("Net.Base").now()
	W.FlyNet.inAt[pKey][#W.FlyNet.inAt[pKey] + 1] = W.Mod("Net.Base").now()
	W.FlyNet.inAt[pKey][#W.FlyNet.inAt[pKey] + 1] = W.Mod("Net.Base").now()
	CX.flyHeard("Peer Two", pKey, { "H", "orgrimmar:ratchet:500:1:90" })
	eq(#merged, 2, "incoming F over FLY_IN_CAP (" .. tostring(NETK.FLY_IN_CAP) .. ") dropped")

	W.FlightMerge, W.FLY.places = origMerge, origPlaces
	T.clean(w)
end)
