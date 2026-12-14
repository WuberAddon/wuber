-- 2.6.5, faction first (the maintainer's question of 13 Dec 2026, Claude's pick; the network spec's Walk, LIVE and B4):
-- place 1 is the faction's own first name and WuberNet is no place of a 2.6.5 walk. A 2.6.5 driver who heard a 2.6.4
-- client in the last 30 minutes holds WuberNet beside her LIVE as the bridge, in NEXT's slot, and speaks there as 2.6.4
-- did; with none heard for 30 minutes she leaves it and holds NEXT again. Riders on 2.6.5 join WuberNet only as their own
-- bridge (rider_bridge_265_test). Never
-- three Wuber names; Horde and Alliance never share a name.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local function chan(c) return c.W.Mod("Net.Channels") end

local function slotsWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

-- Whether name is in her list and joined (not a join still on its way).
local function inName(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() and not ch.pending then return true end
	end
	return false
end

-- How many of Wuber's names are in her list (joined or on their way), and which.
local function ours(c)
	local n, names = 0, {}
	for _, ch in ipairs(c.player.channels) do
		if chan(c).isName(ch.name) then n, names[#names + 1] = n + 1, ch.name end
	end
	return n, table.concat(names, ",")
end

local function lists(r, name) return r.W.drivers[r.W.Key(name)] ~= nil end

-- Counts the joins of WuberNet each client makes (by name); silent = true: a Horde-style WuberNet the game kills
-- silently (13 Dec 2026: the join does nothing, no notice, id 0).
local function watchOld(w, silent)
	local joins = {}
	local real = w.joinChannel
	function w.joinChannel(self, client, name)
		if type(name) == "string" and name:lower() == "wubernet" then
			joins[client.player.name] = (joins[client.player.name] or 0) + 1
			if silent then
				client.joinCalls = (client.joinCalls or 0) + 1
				return
			end
		end
		return real(self, client, name)
	end
	return joins
end

-- A 2.6.4 rider: no walk, no slots, the one name WuberNet (as released).
local function oldRider(w, name)
	return w:addClient(name, { spot = "Orgrimmar", class = "MAGE", channelCycle = false, channelSlots = false,
		version = "2.6.4" })
end

-- The 2.6.4 rider asks a driver she knows by whisper (as 2.6.4 does): her question says 2.6.4.
local function oldAsks(old, driverName)
	local B, Tr = old.W.Mod("Net.Beacons"), old.W.Mod("Net.Transport")
	Tr.whisperKind(driverName, "Q", unpack(B.qArgs()))
end

test("faction first: the walk is the faction's own from place 1, Horde and Alliance never share a name, WuberNet is none", function()
	local w = slotsWorld(1)
	local d = T.driver(w, ANITA, { netOnly = true })
	local C = chan(d)
	eq(C.Name(1, "H"), "WuberRideH", "place 1 of the Horde walk")
	eq(C.Name(1, "A"), "WuberRideA", "place 1 of the Alliance walk")
	eq(C.Name(2, "H"), "WuberLiftH", "place 2 of the Horde walk")
	local horde, shared, old = {}, 0, 0
	for i = 1, C.CHK.PLACES do
		local h = C.Name(i, "H")
		horde[h:lower()] = true
		if h:lower() == "wubernet" then old = old + 1 end
	end
	for i = 1, C.CHK.PLACES do
		local a = C.Name(i, "A")
		if horde[a:lower()] then shared = shared + 1 end
		if a:lower() == "wubernet" then old = old + 1 end
	end
	eq(shared, 0, "names both factions' walks hold")
	eq(old, 0, "places that are WuberNet")
	eq(C.indexOf("WuberNet"), nil, "WuberNet has no place")
	ok(C.isName("WuberNet"), "WuberNet is still one of ours (hidden, filtered, left when not in use)")
	eq(d.W.Mod("Net.ChannelSlots").placeOf("WuberNet"), nil, "no place for a voice or field 27")
	-- a client whose faction is not known yet has no name at all
	local realFaction = d.W.Faction
	d.W.Faction = function() return nil end
	local cur = C.current()
	d.W.Faction = realFaction
	eq(cur, nil, "no faction: no name")
	T.clean(w)
end)

test("faction first: a 2.6.5 rider and driver meet on the faction name within 10 s while WuberNet is dead, passworded or silently killed", function()
	for _, case in ipairs({ "refused", "password", "silent" }) do
		local w = slotsWorld(3)
		local joins = watchOld(w, case == "silent")
		if case == "refused" then w:disableChannel("WuberNet") end
		if case == "password" then
			w:setChannelOwner("WuberNet", nil)
			w:setChannelPassword("WuberNet", "x", "Somebody")
		end
		local d = T.driver(w, ANITA, { netOnly = true })
		local r = T.rider(w, TESTCHAR)
		T.settle(w, 40)
		local t0 = w.time
		d.W.SetDriving(true)
		r.W.UI.Show("home")
		local metAt
		while w.time - t0 <= 30 do
			w:advance(0.5)
			if not metAt and lists(r, ANITA) and inName(r, chan(d).Name(1)) and d.W.CHANNEL == chan(d).Name(1) then
				metAt = w.time - t0
			end
		end
		local tag = "WuberNet " .. case
		ok(metAt ~= nil and metAt <= 10, tag .. ": they meet on " .. tostring(chan(d).Name(1)) .. " within 10 s ("
			.. tostring(metAt) .. " s; driver on " .. tostring(d.W.CHANNEL) .. ", rider on " .. tostring(r.W.CHANNEL) .. ")")
		eq(joins[ANITA] or 0, 0, tag .. ": the driver never joined WuberNet")
		-- (the rider's bridge, 14 Dec: her one look a session may try WuberNet once; never again while it fails)
		ok((joins[TESTCHAR] or 0) <= 1, tag .. ": the rider tried WuberNet at most once, her look (" .. tostring(joins[TESTCHAR]) .. ")")
		T.clean(w)
	end
end)

-- One scene for the bridge: a 2.6.5 driver, a 2.6.4 rider who whispers her, a 2.6.5 rider.
local function bridgeScene(seed)
	local w = slotsWorld(seed)
	local joins = watchOld(w, false)
	local d = T.driver(w, ANITA, { netOnly = true })
	local old = oldRider(w, BOB)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	ok(inName(old, "WuberNet"), "the 2.6.4 rider sits on WuberNet")
	old.W.UI.Show("home")
	d.W.SetDriving(true)
	w:advance(10)
	oldAsks(old, ANITA)
	r.W.UI.Show("home")
	return w, d, old, r, joins
end

test("faction first: a 2.6.5 driver who heard a 2.6.4 rider holds her faction name and WuberNet, and the 2.6.4 rider lists her", function()
	local w, d, old, r, joins = bridgeScene(5)
	local C = chan(d)
	local t0, bothAt, oldAt = w.time, nil, nil
	local most, mostNames = 0, ""
	while w.time - t0 <= 60 do
		w:advance(0.5)
		local n, names = ours(d)
		if n > most then most, mostNames = n, names end
		if not bothAt and inName(d, C.Name(1)) and inName(d, "WuberNet") then bothAt = w.time - t0 end
		if not oldAt and lists(old, ANITA) then oldAt = w.time - t0 end
	end
	ok(bothAt ~= nil and bothAt <= 20, "she holds " .. C.Name(1) .. " and WuberNet within 20 s of the whisper (" .. tostring(bothAt) .. ")")
	eq(d.W.CHANNEL, C.Name(1), "she speaks on her faction's name")
	ok(not inName(d, C.Name(2)), "no NEXT while the bridge holds its slot")
	ok(oldAt ~= nil and oldAt <= 30, "the 2.6.4 rider lists her within 30 s (" .. tostring(oldAt) .. ")")
	ok(most <= 2, "never three Wuber names (" .. most .. ": " .. mostNames .. ")")
	-- ten minutes: the 2.6.4 rider (asking on WuberNet every 30 s, as 2.6.4) never loses her; the 2.6.5 rider never joins WuberNet
	local gaps, askAt = 0, w.time
	for _ = 1, 60 do
		w:advance(10)
		if w.time - askAt >= 30 then askAt = w.time; old.W.Ping() end
		if not lists(old, ANITA) then gaps = gaps + 1 end
		local n, names = ours(d)
		if n > most then most, mostNames = n, names end
	end
	eq(gaps, 0, "looks in ten minutes at which the 2.6.4 rider did not list her")
	ok(most <= 2, "never three Wuber names in ten minutes (" .. most .. ": " .. mostNames .. ")")
	ok(lists(r, ANITA), "the 2.6.5 rider lists her")
	-- (the rider's bridge, 14 Dec: she heard the 2.6.4 rider, so she may hold WuberNet beside her faction name, never as LIVE)
	ok(r.W.CHANNEL ~= nil and r.W.CHANNEL:lower() ~= "wubernet", "the 2.6.5 rider's LIVE is never WuberNet (" .. tostring(r.W.CHANNEL) .. ")")
	ok((ours(r)) <= 2, "the 2.6.5 rider never in three Wuber names (" .. select(2, ours(r)) .. ")")
	local st = d.W.Mod("Net.ChannelSlots").status().stats
	ok(st.oldD >= 9, "her D on WuberNet about every minute (" .. st.oldD .. ")")
	T.clean(w)
end)

test("faction first: a 2.6.4 rider's Q on WuberNet is answered there when the client keeps the channel's name secret", function()
	local w, d, old = bridgeScene(5)
	w:advance(60)
	ok(inName(d, "WuberNet"), "bridging (" .. select(2, ours(d)) .. ")")
	local q = old.W.Encode("Q", unpack(old.W.Mod("Net.Beacons").qArgs()))
	w:logout(old)
	w:advance(120)
	local S = d.W.Mod("Net.ChannelSlots")
	local id = d.env.GetChannelName("WuberNet")
	ok((tonumber(id) or 0) > 0, "WuberNet has a number (" .. tostring(id) .. ")")
	local before = S.status().stats.oldAnswers
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, q, "CHANNEL", BOB, "", 0, id, nil, 0)
	w:advance(5)
	eq(S.status().stats.oldAnswers - before, 1, "her answer on WuberNet")
	T.clean(w)
end)

test("faction first: no 2.6.4 client heard for 30 minutes: she leaves WuberNet and holds NEXT again", function()
	local w, d, old = bridgeScene(7)
	local C = chan(d)
	w:advance(60)
	ok(inName(d, "WuberNet"), "on WuberNet while the 2.6.4 rider is about")
	w:logout(old)
	local t0 = w.time
	local stillAt25, most = nil, 0
	while w.time - t0 <= 32 * 60 do
		w:advance(5)
		local n = ours(d)
		if n > most then most = n end
		if not stillAt25 and w.time - t0 >= 25 * 60 then stillAt25 = inName(d, "WuberNet") end
	end
	ok(stillAt25 == true, "still on WuberNet 25 minutes after the last 2.6.4 word")
	ok(not inName(d, "WuberNet"), "off WuberNet after 30 minutes")
	ok(inName(d, C.Name(1)) and inName(d, C.Name(2)), "LIVE and NEXT again (" .. select(2, ours(d)) .. ")")
	eq(d.W.CHANNEL, C.Name(1), "she still speaks on her faction's name")
	ok(most <= 2, "never three Wuber names (" .. most .. ")")
	T.clean(w)
end)

test("faction first: a bridging driver whose LIVE is refused runs her control in the bridge's slot, never in three names", function()
	local w, d = bridgeScene(9)
	local C = chan(d)
	w:advance(60)
	ok(inName(d, "WuberNet") and inName(d, C.Name(1)), "bridging (" .. select(2, ours(d)) .. ")")
	local first = C.Name(1)
	w:disableChannel(first)
	-- (her next D there is what finds it: a price change sends one at once)
	d.W.Char().price = (d.W.Char().price or d.W.MIN_PRICE) + 1
	d.W.SendBeacon()
	local t0, movedAt, most, mostNames = w.time, nil, 0, ""
	while w.time - t0 <= 400 do
		w:advance(0.5)
		local n, names = ours(d)
		if n > most then most, mostNames = n, names end
		if not movedAt and d.W.CHANNEL == C.Name(2) and inName(d, C.Name(2)) then movedAt = w.time - t0 end
	end
	ok(movedAt ~= nil and movedAt <= 15, "speaking on " .. C.Name(2) .. " within 15 s of her D on the refused name (" .. tostring(movedAt) .. ")")
	ok(most <= 2, "never three Wuber names (" .. most .. ": " .. mostNames .. ")")
	ok(inName(d, "WuberNet"), "the bridge holds WuberNet again after the verdict (" .. select(2, ours(d)) .. ")")
	T.clean(w)
end)

test("faction first: a bridge whose WuberNet takes her D and never echoes it (muted) is skipped, and NEXT is held again", function()
	local w, d = bridgeScene(11)
	local C = chan(d)
	w:advance(30)
	ok(inName(d, "WuberNet"), "bridging (" .. select(2, ours(d)) .. ")")
	w:muteChannel("WuberNet", d, true)
	local t0, offAt, most = w.time, nil, 0
	while w.time - t0 <= 240 do
		w:advance(1)
		local n = ours(d)
		if n > most then most = n end
		if not offAt and not inName(d, "WuberNet") and inName(d, C.Name(2)) then offAt = w.time - t0 end
	end
	ok(offAt ~= nil and offAt <= 150, "off WuberNet and on NEXT within two of her minutely D (" .. tostring(offAt) .. ")")
	ok(C.skipped("WuberNet"), "WuberNet skipped by the ladder")
	eq(d.W.CHANNEL, C.Name(1), "her LIVE untouched")
	eq(#(C.state().dead or {}), 0, "nothing dead")
	ok(most <= 2, "never three Wuber names (" .. most .. ")")
	T.clean(w)
end)
