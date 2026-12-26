-- 2.6.5, faction first (the maintainer's question of 13 Dec 2026, Claude's pick; the network spec's Walk, LIVE and B4):
-- place 1 is the faction's own first name and WuberNet is no place of a 2.6.5 walk. Never three Wuber names; Horde and
-- Alliance never share a name.
-- 2.9.20, a new rule (the maintainer, 25 Dec 2026): 2.6.4 and older are not looked after any more, so nobody joins WuberNet.
-- Until 2.9.19 a driver who heard a 2.6.4 client held it in NEXT's slot for 30 minutes (the bridge), and these tests asked for
-- that. It cost the seat on the second name, where many riders are: nobody there heard such a driver on the channel, and a
-- WuberNet that refused the driver kept the seat until logout. The scenes are the same; the driver now holds LIVE and NEXT.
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
		eq(joins[TESTCHAR] or 0, 0, tag .. ": nor the rider (2.9.20; until then her one look a session could)")
		T.clean(w)
	end
end)

-- One scene for all below: a driver, a 2.6.4 rider who whispers her (until 2.9.19 that began the bridge), a rider.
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

test("faction first: a driver who heard a 2.6.4 rider holds her two faction names and never WuberNet, and both riders list her", function()
	local w, d, old, r, joins = bridgeScene(5)
	local C = chan(d)
	local t0, bothAt, oldAt = w.time, nil, nil
	local most, mostNames = 0, ""
	local function look()
		local n, names = ours(d)
		if n > most then most, mostNames = n, names end
	end
	while w.time - t0 <= 60 do
		w:advance(0.5)
		look()
		if not bothAt and inName(d, C.Name(1)) and inName(d, C.Name(2)) then bothAt = w.time - t0 end
		if not oldAt and lists(old, ANITA) then oldAt = w.time - t0 end
	end
	ok(bothAt ~= nil and bothAt <= 20, "she holds " .. C.Name(1) .. " and " .. C.Name(2) .. " within 20 s of the whisper (" .. tostring(bothAt) .. ")")
	eq(d.W.CHANNEL, C.Name(1), "she speaks on her faction's name")
	ok(oldAt ~= nil and oldAt <= 30, "the 2.6.4 rider who whispered her has her answer within 30 s (" .. tostring(oldAt) .. ")")
	-- ten minutes: nothing brings WuberNet back, whoever asks
	local askAt = w.time
	for _ = 1, 60 do
		w:advance(10)
		if w.time - askAt >= 30 then askAt = w.time; oldAsks(old, ANITA) end
		look()
		ok(inName(d, C.Name(2)), "NEXT is hers all the time (" .. select(2, ours(d)) .. ")")
	end
	ok(lists(r, ANITA), "the rider lists her")
	eq(joins[ANITA] or 0, 0, "the driver never joined WuberNet")
	eq(joins[TESTCHAR] or 0, 0, "nor did the rider")
	ok(most <= 2, "never three Wuber names (" .. most .. ": " .. mostNames .. ")")
	eq(d.W.Mod("Net.ChannelSlots").status().stats.oldD, 0, "no D of hers on WuberNet")
	T.clean(w)
end)

test("faction first: a driver whose list still holds WuberNet from before leaves it, answers no question there and holds NEXT", function()
	local w, d, old = bridgeScene(5)
	w:advance(30)
	local C, S = chan(d), d.W.Mod("Net.ChannelSlots")
	w:joinChannel(d, "WuberNet") -- (as after an update in the middle of a session)
	local q = old.W.Encode("Q", unpack(old.W.Mod("Net.Beacons").qArgs()))
	w:advance(1)
	local id = d.env.GetChannelName("WuberNet")
	ok((tonumber(id) or 0) > 0, "WuberNet has a number (" .. tostring(id) .. ")")
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, q, "CHANNEL", BOB, "", 0, id, nil, 0)
	w:advance(30)
	eq(S.status().stats.oldAnswers, 0, "no answer on WuberNet")
	ok(not inName(d, "WuberNet"), "left (" .. select(2, ours(d)) .. ")")
	ok(inName(d, C.Name(1)) and inName(d, C.Name(2)), "LIVE and NEXT (" .. select(2, ours(d)) .. ")")
	T.clean(w)
end)

test("faction first: a WuberNet that refused her and stays in the game's list takes no seat: she holds NEXT within a minute", function()
	local w = slotsWorld(7)
	local d = T.driver(w, ANITA, { netOnly = true })
	local C = chan(d)
	T.settle(w, 40)
	-- (from before the update: the game had refused her WuberNet, and a leave of such a name can do nothing until she logs out.
	-- Until 2.9.19 it counted as one of her two names for good, so she never got into the second one)
	w:disableChannel("WuberNet", function(c) return c == d end)
	local real = w.leaveChannel
	w.leaveChannel = function(self, client, name, ...)
		if client == d and tostring(name):lower() == "wubernet" then return end
		return real(self, client, name, ...)
	end
	w:joinChannel(d, "WuberNet")
	w:advance(2)
	d.W.SetDriving(true)
	w:advance(60)
	ok(select(2, ours(d)):find("WuberNet", 1, true), "the scene: WuberNet is still in the list (" .. select(2, ours(d)) .. ")")
	ok(inName(d, C.Name(1)) and inName(d, C.Name(2)), "LIVE and NEXT (" .. select(2, ours(d)) .. ")")
	eq(d.W.CHANNEL, C.Name(1), "she speaks on her LIVE")
	T.clean(w)
end)

test("faction first: a driver who heard a 2.6.4 rider and whose LIVE is refused speaks on the next name, never in three names", function()
	local w, d, _, _, joins = bridgeScene(9)
	local C = chan(d)
	w:advance(60)
	ok(inName(d, C.Name(1)) and inName(d, C.Name(2)), "LIVE and NEXT (" .. select(2, ours(d)) .. ")")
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
	eq(joins[ANITA] or 0, 0, "WuberNet never joined")
	T.clean(w)
end)

test("faction first: a muted WuberNet is nothing to her: LIVE and NEXT all the time, nothing skipped, nothing dead", function()
	local w, d, _, _, joins = bridgeScene(11)
	local C = chan(d)
	w:advance(30)
	w:muteChannel("WuberNet", d, true)
	local t0, most, lost = w.time, 0, 0
	while w.time - t0 <= 240 do
		w:advance(1)
		local n = ours(d)
		if n > most then most = n end
		if not (inName(d, C.Name(1)) and inName(d, C.Name(2))) then lost = lost + 1 end
	end
	eq(lost, 0, "seconds without LIVE and NEXT")
	eq(joins[ANITA] or 0, 0, "WuberNet never joined")
	ok(not C.skipped("WuberNet"), "so it is not skipped either")
	eq(d.W.CHANNEL, C.Name(1), "her LIVE untouched")
	eq(#(C.state().dead or {}), 0, "nothing dead")
	ok(most <= 2, "never three Wuber names (" .. most .. ")")
	T.clean(w)
end)

-- 2.9.20: what the seat on the second name is for. Riders whom the first name refuses are on the second one; a rider whose whispers
-- reach nobody hears a driver there or nowhere. Until 2.9.19 one question of a 2.6.4 client took the driver off that name.
test("faction first: a driver a 2.6.4 client asked is listed, by the driver's own word, by a rider of the second name whose whispers are lost", function()
	local w = slotsWorld(13)
	local d = T.driver(w, ANITA, { netOnly = true })
	local other = T.driver(w, T.BEA, { netOnly = true })
	local old = oldRider(w, BOB)
	local r = T.rider(w, TESTCHAR)
	local C = chan(d)
	w:disableChannel(C.Name(1), function(c) return c == other or c == r end)
	local send = w.sendAddon
	w.sendAddon = function(self, client, prefix, text, chatType, target, ...)
		if chatType == "WHISPER" and (client == r or target == TESTCHAR) then return 0 end -- (taken by the game, and gone)
		return send(self, client, prefix, text, chatType, target, ...)
	end
	T.settle(w, 40)
	chan(r).state().oldLookAt = r.env.GetServerTime() - 86400 -- (not new: the one look at WuberNet was yesterday)
	d.W.SetDriving(true)
	other.W.SetDriving(true)
	w:advance(10)
	oldAsks(old, ANITA)
	w:advance(60)
	r.W.UI.Show("home")
	local t0, at = w.time, nil
	while w.time - t0 <= 300 and not at do
		w:advance(1)
		if not r.W.UI.IsShown() then r.W.UI.Show("home") end
		oldAsks(old, ANITA)
		local x = r.W.drivers[r.W.Key(ANITA)]
		if x and not x.told then at = w.time - t0 end
	end
	eq(r.W.CHANNEL, C.Name(2), "the scene: the rider is on the second name")
	ok(at ~= nil, "listed with the driver's own word within 5 minutes (" .. tostring(at) .. " s; driver in " .. select(2, ours(d)) .. ")")
	T.clean(w)
end)
