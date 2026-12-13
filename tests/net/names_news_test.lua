-- Tests for "a K only when it tells the peer something". A recording of a busy evening (11 December 2026) showed a founder's
-- driver among about 300 clients of older releases with her outbox at its limit (1 message a second): answers to riders
-- left, and half of her names for peers (K) were given up. Every client that whispered her was owed the same few names
-- again every 10 minutes. What these pin:
--   1. a K goes to a peer only when it holds a name she has not had from us in the last 30 minutes (noted when the K leaves);
--   2. nor one she told us herself in her own K;
--   3. a new driver is still told at the peer's next question, and after 30 minutes the old names count as new again;
--   4. a founder's directory offers only the drivers heard in the last 10 minutes (a name from days ago only brings the
--      asker "No player named"); with none heard that lately, no directory names;
--   5. one age for everybody: an open driver asks a "seen N minutes ago" name like any rider, only while N is under 10;
--   6. a rider on the released 2.6.3, deaf to the channel, still learns every open driver from the founder's driver and keeps
--      them listed without a gap, and learns a driver who comes on later. Needs the v2.6.3 tag: a clone without it prints SKIP.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local ANITA = T.ANITA

-- The whispers of one kind that left a client for one player, in order.
local function left(w, from, kind, to)
	local out, pat = {}, "^" .. kind .. "~"
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.text and e.text:find(pat)
			and (not to or H.key(e.target) == H.key(to)) then
			out[#out + 1] = e
		end
	end
	return out
end

local function names(e)
	local out, i = {}, 0
	for f in (e.text .. "~"):gmatch("([^~]*)~") do
		i = i + 1
		if i > 2 and f ~= "" then out[#out + 1] = f end
	end
	return out
end

local function has(list, name)
	for _, n in ipairs(list) do
		if n == name then return true end
	end
	return false
end

-- A founder's client (not driving: a question gets her names and nothing else) and its directory: { { name, seconds ago } }.
local function founder(w)
	local f = T.rider(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	ok(f.W.AmFounder(), "setup: a founder's client")
	return f
end
local function directory(f, list)
	local dir = {}
	f.W.db.directory = dir
	for _, e in ipairs(list) do
		dir[f.W.Key(e[1])] = { name = e[1], lastSeen = f.env.time() - e[2] }
	end
end
local function ask(w, f, who)
	w:inject(who, "Q~1~0", "WHISPER", f)
	w:advance(8)
end

test("names for peers: the same names are not whispered to the same player again; a new driver is, and after 30 minutes all are", function()
	local w = T.newWorld()
	local f = founder(w)
	local NETK = f.W.Mod("Net.Base").NETK
	local live = { { "Lock Aone", 30 }, { "Lock Bone", 60 }, { "Lock Cone", 90 } }
	directory(f, live)
	w:addBot("Old Rider")
	ask(w, f, "Old Rider")
	local K = left(w, ANITA, "K", "Old Rider")
	eq(#K, 1, "the first question gets the names")
	eq(#names(K[1]), 3, "all three (" .. K[1].text .. ")")
	-- ten minutes on she asks again: she holds every name already
	w:advance(NETK.GOSSIP_PEER_GAP + 5)
	directory(f, live)
	ask(w, f, "Old Rider")
	eq(#left(w, ANITA, "K", "Old Rider"), 1, "no second K with nothing new in it")
	-- somebody else has had nothing yet
	w:addBot("Other Rider")
	ask(w, f, "Other Rider")
	eq(#left(w, ANITA, "K", "Other Rider"), 1, "another player still gets them")
	-- a driver comes on: told at her next question
	w:advance(NETK.GOSSIP_PEER_GAP + 5)
	live[#live + 1] = { "Lock Done", 20 }
	directory(f, live)
	ask(w, f, "Old Rider")
	K = left(w, ANITA, "K", "Old Rider")
	eq(#K, 2, "a K once there is a new name")
	ok(has(names(K[2]), "Lock Done"), "the new driver is in it (" .. K[2].text .. ")")
	-- and when the names have not been told for 30 minutes they count as new again
	w:advance(NETK.GOSSIP_TOLD_KEEP + 5)
	directory(f, live)
	ask(w, f, "Old Rider")
	eq(#left(w, ANITA, "K", "Old Rider"), 3, "told again after 30 minutes")
	T.clean(w)
end)

test("names for peers: the names a player told us herself are not told back to her", function()
	local w = T.newWorld()
	local f = founder(w)
	local NETK = f.W.Mod("Net.Base").NETK
	for _, n in ipairs({ "Lock Aone", "Lock Bone", "Lock Cone" }) do w:addBot(n) end
	directory(f, { { "Lock Aone", 30 }, { "Lock Bone", 60 } })
	w:addBot("Old Rider")
	w:inject("Old Rider", "K~1~Lock Bone~Lock Aone:12", "WHISPER", f)
	w:advance(3)
	ask(w, f, "Old Rider")
	eq(#left(w, ANITA, "K", "Old Rider"), 0, "she knows both: no K")
	ok(f.W.Mod("Net.Discovery").held.heard[H.key("Old Rider")][H.key("Lock Aone")], "a 'seen N minutes ago' name counts by its name")
	w:advance(NETK.GOSSIP_PEER_GAP + 5)
	directory(f, { { "Lock Aone", 30 }, { "Lock Bone", 60 }, { "Lock Cone", 10 } })
	ask(w, f, "Old Rider")
	local K = left(w, ANITA, "K", "Old Rider")
	eq(#K, 1, "a K once we know a driver she did not name")
	ok(has(names(K[1]), "Lock Cone"), "with that driver in it (" .. K[1].text .. ")")
	T.clean(w)
end)

test("names for peers: a founder's directory offers the drivers heard in the last 10 minutes and nothing older", function()
	local w = T.newWorld()
	local f = founder(w)
	local list = { { "Live Lockone", 60 }, { "Live Locktwo", 540 }, { "Late Lock", 700 } }
	for i = 1, 10 do list[#list + 1] = { "Gone Lock" .. string.char(96 + i), 3600 * i * 20 } end
	directory(f, list)
	for round = 1, 2 do
		local got = f.W.DirectoryNames("some rider")
		table.sort(got)
		eq(table.concat(got, ", "), "Live Lockone, Live Locktwo", "only the two heard lately (call " .. round .. ")")
	end
	-- nobody heard lately (just logged in): no names from the directory
	list = {}
	for i = 1, 10 do list[#list + 1] = { "Gone Lock" .. string.char(96 + i), 3600 * i * 20 } end
	directory(f, list)
	eq(#f.W.DirectoryNames("some rider"), 0, "none of the older names")
	T.clean(w)
end)

test("names for peers: an open driver asks a 'seen N minutes ago' name like a rider, only while N is under 10", function()
	local w = T.newWorld()
	local d = T.driver(w, "Bob Stone", { spot = "Gadgetzan" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	for _, n in ipairs({ "Old Rider", "Live Lock", "Young Lock", "Gone Lock" }) do w:addBot(n) end
	local un = d.W.fallback.unconfirmed
	w:inject("Old Rider", "K~1~Live Lock~Young Lock:9~Gone Lock:10", "WHISPER", d)
	w:advance(1)
	ok(un[H.key("Live Lock")], "the name told as live is taken up")
	ok(un[H.key("Young Lock")], "and the one seen 9 minutes ago")
	eq(un[H.key("Gone Lock")], nil, "the one seen 10 minutes ago is not")
	w:advance(30)
	eq(#left(w, "Bob Stone", "Q", "Live Lock"), 1, "she asks the live one")
	eq(#left(w, "Bob Stone", "Q", "Young Lock"), 1, "and the young one")
	eq(#left(w, "Bob Stone", "Q", "Gone Lock"), 0, "and never whispers the other")
	T.clean(w)
end)

test("names for peers: a rider on 2.6.3 learns every open driver from a founder's driver, keeps them listed, and learns a later one", function()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local RL = dofile(T.dir .. "/lib/real_load.lua")(H, Swarm)
	local old, why = RL.release(T.dir .. "/..", "v2.6.3")
	if not old then
		print("SKIP names for peers, the 2.6.3 rider: " .. tostring(why))
		return
	end
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local anita = T.driver(w, ANITA, { spot = "Ratchet" })
	local bob = T.driver(w, "Bob Stone", { spot = "Gadgetzan" })
	T.settle(w)
	T.goOnline(anita)
	T.goOnline(bob)
	w:advance(20)
	local r = Swarm.addClient(w, "Old Rider", { light = true, addonDirs = { Wuber = old } })
	eq(tostring(r.W.VERSION), "2.6.3", "the rider runs the release")
	w:splitChannel(r, "alone") -- she hears nothing on the channel: every driver comes to her by whisper
	local keys = { anita = r.W.Key(ANITA), bob = r.W.Key("Bob Stone"), cara = r.W.Key("Cara Lock") }
	local seen, gaps = {}, 0
	local function watch(seconds)
		for _ = 1, seconds / 5 do
			w:advance(5)
			for id, key in pairs(keys) do
				local on = r.W.drivers[key] ~= nil
				if seen[id] and not on then gaps = gaps + 1 end
				seen[id] = seen[id] or on
				if seen[id] and not on then seen[id] = false end
			end
		end
	end
	watch(120)
	ok(r.W.drivers[keys.anita], "she lists the founder's driver")
	ok(r.W.drivers[keys.bob], "and the driver the founder's K named")
	watch(25 * 60)
	eq(gaps, 0, "neither dropped off her list in 25 minutes")
	ok(r.W.drivers[keys.anita] and r.W.drivers[keys.bob], "both still listed")
	local K = left(w, ANITA, "K", "Old Rider")
	ok(#K >= 1 and #K <= 1, "the founder's driver told her the names once, not at every question (" .. #K .. " Ks)")
	ok(#left(w, ANITA, "D", "Old Rider") >= 3, "while every question of hers got its answer")
	-- a third driver comes on
	local cara = T.driver(w, "Cara Lock", { spot = "Everlook" })
	w:advance(5)
	T.goOnline(cara)
	watch(13 * 60)
	ok(r.W.drivers[keys.cara], "she learns the driver who came on later")
	eq(gaps, 0, "and still nobody dropped off")
	eq(#left(w, ANITA, "K", "Old Rider"), 2, "one more K, for the new name")
	eq(#w.errors, 0, "no Lua error (" .. tostring(w.errors[1]) .. ")")
	T.clean(w)
end)
