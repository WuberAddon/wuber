-- 2.6.6, the never-worse grid's network cells (14 Dec 2026): three kinds of rider were still worse than on 2.6.4.
-- (1) A rider with ONE free channel slot among 2.6.4 drivers waited 15 s on her empty faction name before she swapped
--     that slot to WuberNet (20 s to the first driver; 2.6.4: 2 s). Now her first cold ask that comes back with no
--     driver's answer starts the swap 6 s after it went, and WuberNet is joined the moment her faction name is left.
-- (2) A one-slot rider among mixed drivers listed only the 2.6.5 half for minutes: no 2.6.5 driver had heard a 2.6.4
--     client yet in that session, so none held WuberNet and no table named the 2.6.4 half. Now a 2.6.5 driver whose saved
--     world heard a 2.6.4 client in the last 7 days takes one look at WuberNet (60 s, listening only) at the start of
--     her first shift; a driver whose world never heard one takes none.
-- (3) A rider with NO free slot among 2.6.4 drivers listed 40-45% at 5 min (2.6.4: 100%): with turns on she asked no
--     driver for a list, and 2.6.4 drivers answer no table. Now, while nobody can be asked in turn, she asks one 2.6.4
--     driver for her list as 2.6.4 did.
-- The tests say both what must happen and what must not: no swap before her question came back, no home of old for a
-- rider with a free slot, one look a session, one leave after a fight.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local ANITA, TESTCHAR, BOB, ANA, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.ANA, T.BEA

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end

local function slotsWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function inName(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() and not ch.pending then return true end
	end
	return false
end

local function ours(c)
	local n, names = 0, {}
	for _, ch in ipairs(c.player.channels) do
		if chan(c).isName(ch.name) then n, names[#names + 1] = n + 1, ch.name end
	end
	return n, table.concat(names, ",")
end

local function lists(r, name) return r.W.drivers[r.W.Key(name)] ~= nil end

local function diag(r)
	local st = slots(r).status()
	local x = st.stats
	local log = r.W.channelLog or {}
	local tail = {}
	for i = math.max(1, #log - 12), #log do tail[#tail + 1] = log[i] end
	return string.format(" [swaps %d, looks %d, oldq %d; log: %s]", x.oneSlotSwaps or -1, x.driverLooks or -1, x.riderOldQ or -1,
		table.concat(tail, " | "))
end

-- A 2.6.4 driver: no walk, no slots, WuberNet as her one name (as released), driving with Net's plain beacon.
local function oldDriver(w, name, spot)
	local c = w:addClient(name, { spot = spot or "Ratchet", class = "WARLOCK", channelCycle = false, channelSlots = false,
		version = "2.6.4", lockEngine = true })
	if c.W and c.W.Char then c.W.Char().frontDoor = true end
	T.netOnly(c)
	return c
end

local DAY = 86400
local ADVERT = "[Wuber] Summons to Ratchet 50s - I'm a Wuber driver" -- (a driver's Trade line: the rider asks her by whisper)

local function stats(c) return slots(c).status().stats end

-- The times of the channel log's lines of one kind (and, with text, of exactly that word after it).
local function logTimes(c, kind, text)
	local out = {}
	for _, line in ipairs(c.W.channelLog or {}) do
		local at, k, rest = line:match("^([%d%.]+) (%S+) ?(.*)$")
		if k == kind and (text == nil or rest == text) then out[#out + 1] = tonumber(at) end
	end
	return out
end

local function waitFor(w, seconds, step, what)
	local t0 = w.time
	while w.time - t0 < seconds do
		if what() then return true end
		w:advance(step or 0.5)
	end
	return what() and true or false
end

-- A 2.6.4 rider (as released) asks each of these drivers by whisper, as 2.6.4 does, so each hears a 2.6.4 client for
-- real and her own saved world remembers it; then that rider logs out.
local function heardFromOld(w, drivers)
	local old = w:addClient("Orla Ashvale", { spot = "Orgrimmar", class = "MAGE", channelCycle = false, channelSlots = false,
		version = "2.6.4" })
	T.settle(w, 15)
	local B, Tr = old.W.Mod("Net.Beacons"), old.W.Mod("Net.Transport")
	for _, d in ipairs(drivers) do
		Tr.whisperKind(d.player.name, "Q", unpack(B.qArgs()))
		w:advance(3)
	end
	for _, d in ipairs(drivers) do ok(chan(d).state().oldHeardAt ~= nil, "she heard the 2.6.4 client and saved it") end
	w:logout(old)
end

-- A later login of a Net-only driver: secs of the server's time on, saved variables kept, everything else fresh.
local function laterSession(w, d, secs)
	w:skipRealClock(secs)
	local c = w:reload(d)
	T.netOnly(c)
	c.W.ChannelLogOn = true
	return c
end

local OLD_NAMES = {}
do
	local first = { "Gorn", "Hilt", "Iska", "Jory", "Kael", "Lira", "Mott" }
	local sur = { "Ashvale", "Embergate" }
	for _, s in ipairs(sur) do for _, f in ipairs(first) do OLD_NAMES[#OLD_NAMES + 1] = f .. " " .. s end end
end

test("network cells 2.6.6: a one-slot rider among 2.6.4 drivers lists one within 16 s", function()
	local w = slotsWorld(41)
	local olds = {}
	for i = 1, 3 do olds[i] = oldDriver(w, OLD_NAMES[i]) end
	local r = T.rider(w, TESTCHAR, { channels = 19 })
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	for _, d in ipairs(olds) do d.W.SetDriving(true) end
	w:advance(90)
	ok(inName(olds[1], "WuberNet"), "the 2.6.4 drivers sit on WuberNet")
	local t0, firstAt, most = w.time, nil, 0
	r.W.UI.Show("home")
	w:advance(3)
	eq(stats(r).oneSlotSwaps, 0, "no swap before her question came back and SWAP_NOD passed" .. diag(r))
	while w.time - t0 <= 60 do
		w:advance(0.5)
		local n = ours(r)
		if n > most then most = n end
		if not firstAt then
			for i = 1, 3 do if lists(r, OLD_NAMES[i]) then firstAt = w.time - t0 end end
		end
	end
	ok(firstAt ~= nil and firstAt <= 16, "she lists a 2.6.4 driver within 16 s (" .. tostring(firstAt) .. " s; 2.6.4: about 2 s; 2.6.5: 23-26 s)"
		.. diag(r))
	ok(inName(r, "WuberNet"), "her one slot holds WuberNet (" .. select(2, ours(r)) .. ")")
	ok(most <= 1, "never two Wuber names in one slot's room (" .. most .. ")")
	local K = slots(r).K
	local asked, swapped = logTimes(r, "cold_ask")[1], logTimes(r, "one_slot_swap")[1]
	ok(asked and swapped, "she asked, then swapped" .. diag(r))
	ok(swapped - asked >= K.SWAP_NOD - 0.2, "not sooner than SWAP_NOD after her first question (" .. (swapped - asked) .. " s)")
	ok(swapped - asked <= K.SWAP_NOD + 2, "counted from her FIRST question, not from a later one (" .. (swapped - asked) .. " s)")
	local left, joined = logTimes(r, "leave")[1], logTimes(r, "join", "wubernet")[1]
	ok(left and joined, "she left her faction name and joined WuberNet" .. diag(r))
	ok(joined - left <= 1.05, "WuberNet joined as soon as the old name is gone, not at the next slow look (" .. (joined - left) .. " s)")
	T.clean(w)
end)

test("network cells 2.6.6: a one-slot rider whose question never comes back does not swap sooner", function()
	local w = slotsWorld(51)
	local r = T.rider(w, TESTCHAR, { channels = 19 })
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	-- (the game throttles her sends on her faction name: her question is never taken and never comes back)
	w:muteChannel("WuberRideH", r, true, { result = 8 })
	r.W.UI.Show("home")
	w:advance(12)
	local K = slots(r).K
	ok(#logTimes(r, "cold_ask") >= 1, "she did ask" .. diag(r))
	eq(stats(r).oneSlotSwaps, 0, "no sooner swap without her question back" .. diag(r))
	ok(waitFor(w, 10, 0.5, function() return stats(r).oneSlotSwaps == 1 end), "the ordinary wait still swaps her" .. diag(r))
	ok(logTimes(r, "one_slot_swap")[1] - logTimes(r, "joined")[1] >= K.RIDER_OLD_WAIT - 0.2,
		"after RIDER_OLD_WAIT on her faction name")
	T.clean(w)
end)

test("network cells 2.6.6: a one-slot rider's wait counts from her first question, also when it comes back late", function()
	local w = slotsWorld(51)
	local r = T.rider(w, TESTCHAR, { channels = 19 })
	local other = T.rider(w, ANA)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	-- (a busy server: her own message comes back to her 8 s late; another rider's question keeps the name alive)
	w.echoDelay = function(c) if c == r then return 8 end end
	other.W.UI.Show("home") -- (asks, and asks again 6 s later: after our rider joined)
	w:advance(3)
	r.W.UI.Show("home")
	local K = slots(r).K
	ok(waitFor(w, 20, 0.5, function() return stats(r).oneSlotSwaps == 1 end), "she swaps" .. diag(r))
	eq(#logTimes(r, "cold_ask"), 2, "she had asked twice" .. diag(r))
	local first, swapped = logTimes(r, "cold_ask")[1], logTimes(r, "one_slot_swap")[1]
	ok(swapped - first <= K.SWAP_NOD + 3.5, "counted from the first question (" .. (swapped - first) .. " s)" .. diag(r))
	T.clean(w)
end)

test("network cells 2.6.6: the swap ends on a 2.6.5 driver's answer only after OLD_ECHO on WuberNet", function()
	local w = slotsWorld(53)
	local n1 = T.driver(w, ANA, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { channels = 19 })
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	r.W.UI.Show("home")
	ok(waitFor(w, 30, 0.2, function() return stats(r).oneSlotSwaps == 1 end), "nobody about: she swaps" .. diag(r))
	-- (now a 2.6.5 driver starts and says so in Trade: the rider asks her by whisper and lists her)
	n1.W.SetDriving(true)
	w:chatFrom(ANA, ADVERT, "CHANNEL", "Trade")
	ok(waitFor(w, 10, 0.2, function() return #logTimes(r, "join", "wubernet") == 1 end), "WuberNet joined" .. diag(r))
	local K, joined = slots(r).K, logTimes(r, "join", "wubernet")[1]
	local t0 = w.time
	ok(waitFor(w, K.OLD_ECHO - 3, 0.2, function() return lists(r, ANA) end), "she lists the 2.6.5 driver" .. diag(r))
	w:advance(math.max(0, t0 + K.OLD_ECHO - 2 - w.time))
	eq(stats(r).swapBacks, 0, "WuberNet has not had OLD_ECHO to answer yet: the swap holds (joined at " .. joined .. ")" .. diag(r))
	ok(waitFor(w, 2 + K.TICK + 2, 0.5, function() return stats(r).swapBacks == 1 end),
		"then only 2.6.5 answered: back to her faction name" .. diag(r))
	T.clean(w)
end)

test("network cells 2.6.6: a leave due in a fight waits for it and goes exactly once when it ends", function()
	local w = slotsWorld(55)
	local r = T.rider(w, TESTCHAR, { channels = 19 })
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	r.W.UI.Show("home")
	w:advance(3)
	ok(inName(r, "WuberRideH"), "on her faction name before the fight" .. diag(r))
	w:enterCombat(r)
	ok(waitFor(w, 30, 0.5, function() return stats(r).oneSlotSwaps == 1 end), "the swap falls due in the fight" .. diag(r))
	w:advance(18) -- (the fight ends well away from any 5 s look, so only the fight's end itself can be what acts)
	eq(#logTimes(r, "leave"), 0, "no channel is left during a fight" .. diag(r))
	ok(inName(r, "WuberRideH"), "still on her faction name")
	w:leaveCombat(r)
	w:advance(0.3)
	eq(#logTimes(r, "leave", "wuberrideh"), 1, "left the moment the fight ended" .. diag(r))
	w:advance(20)
	local left, joined = logTimes(r, "leave", "wuberrideh")[1], logTimes(r, "join", "wubernet")[1]
	ok(joined and joined - left <= 1.05, "WuberNet joined as soon as the old name is gone, not at the next slow look ("
		.. tostring(joined and joined - left) .. " s)" .. diag(r))
	eq(#logTimes(r, "leave", "wuberrideh"), 1, "and only once" .. diag(r))
	T.clean(w)
end)

test("network cells 2.6.6: a one-slot rider among mixed drivers lists the 2.6.4 half within 60 s", function()
	local w = slotsWorld(43)
	local olds = {}
	for i = 1, 3 do olds[i] = oldDriver(w, OLD_NAMES[i]) end
	local n1 = T.driver(w, ANITA, { netOnly = true })
	local n2 = T.driver(w, BOB, { netOnly = true, spot = "Crossroads" })
	local r = T.rider(w, TESTCHAR, { channels = 19 })
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	heardFromOld(w, { n1, n2 })
	n1 = laterSession(w, n1, DAY)
	n2 = laterSession(w, n2, 0)
	T.settle(w, 20)
	for _, d in ipairs(olds) do d.W.SetDriving(true) end
	n1.W.SetDriving(true)
	n2.W.SetDriving(true)
	w:advance(90)
	local t0, all = w.time, nil
	r.W.UI.Show("home")
	while w.time - t0 <= 60 do
		w:advance(1)
		if not all then
			local n = 0
			for i = 1, 3 do if lists(r, OLD_NAMES[i]) then n = n + 1 end end
			if n == 3 and lists(r, ANITA) and lists(r, BOB) then all = w.time - t0 end
		end
	end
	local n = 0
	for i = 1, 3 do if lists(r, OLD_NAMES[i]) then n = n + 1 end end
	ok(all ~= nil, "she lists all 5 drivers within 60 s (2.6.4 drivers listed: " .. n .. " of 3; 2.6.5: "
		.. tostring(lists(r, ANITA)) .. "/" .. tostring(lists(r, BOB)) .. "; driver looks " .. (slots(n1).status().stats.driverLooks or -1)
		.. ")" .. diag(r))
	ok(inName(n1, "WuberNet"), "a 2.6.5 driver who heard 2.6.4 drivers in her look holds WuberNet (the bridge)")
	T.clean(w)
end)

test("network cells 2.6.6: a driver's look at WuberNet: only when her world heard 2.6.4 lately; once, 60 s, listening only", function()
	local w = slotsWorld(45)
	local d = T.driver(w, ANITA, { netOnly = true })
	local f = T.driver(w, BOB, { netOnly = true, spot = "Crossroads" })
	d.W.ChannelLogOn = true
	T.settle(w, 40)
	heardFromOld(w, { d }) -- (f: a world that never heard a 2.6.4 client)
	d = laterSession(w, d, DAY)
	T.settle(w, 20)
	local sentOld = 0
	local send = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if chatType == "CHANNEL" and (client == d or client == f) then
			local nm = target
			local id = tonumber(target)
			if id and client.env.GetChannelName then nm = select(2, client.env.GetChannelName(id)) end
			if type(nm) == "string" and nm:lower() == "wubernet" then sentOld = sentOld + 1 end
		end
		return send(self, client, prefix, text, chatType, target)
	end
	d.W.SetDriving(true)
	f.W.SetDriving(true)
	local t0, onFrom, onTo, stays, fOn, most = w.time, nil, nil, 0, false, 0
	local was = false
	while w.time - t0 <= 400 do
		w:advance(1)
		local on = inName(d, "WuberNet")
		if on and not was then stays = stays + 1 onFrom = onFrom or (w.time - t0) end
		if was and not on and not onTo then onTo = w.time - t0 end
		was = on
		if inName(f, "WuberNet") then fOn = true end
		local n = ours(d)
		if n > most then most = n end
	end
	eq(stays, 1, "one look at WuberNet" .. diag(d))
	ok(onFrom ~= nil and onFrom <= 20, "at the start of her shift (" .. tostring(onFrom) .. ")")
	ok(onTo ~= nil and onTo - onFrom <= 70, "about 60 s (" .. tostring(onFrom) .. " -> " .. tostring(onTo) .. ")")
	eq(sentOld, 0, "nothing sent on WuberNet in the look (no 2.6.4 client there)")
	ok(most <= 2, "never a third Wuber name (" .. most .. ")")
	eq(slots(d).status().stats.driverLooks, 1, "one look counted")
	ok(not fOn, "a driver whose world never heard a 2.6.4 client takes no look")
	eq(slots(f).status().stats.driverLooks, 0, "no look counted for her")
	T.clean(w)
end)

test("network cells 2.6.6: a rider with no free slot among 14 2.6.4 drivers lists all of them within 2 minutes", function()
	local w = slotsWorld(47)
	local olds = {}
	for i = 1, #OLD_NAMES do olds[i] = oldDriver(w, OLD_NAMES[i]) end
	local r = T.rider(w, TESTCHAR, { channels = 20 })
	T.settle(w, 40)
	for _, d in ipairs(olds) do d.W.SetDriving(true) end
	w:advance(90)
	-- (she sees one of them advertise in Trade, and asks her by whisper: her one way in)
	w:chatFrom(OLD_NAMES[1], ADVERT, "CHANNEL", "Trade")
	w:advance(20)
	ok(lists(r, OLD_NAMES[1]), "she knows that one driver")
	local t0, all = w.time, nil
	r.W.UI.Show("home")
	while w.time - t0 <= 120 do
		w:advance(1)
		if r.W.UI.IsShown and not r.W.UI.IsShown() then r.W.UI.Show("home") end
		if not all then
			local n = 0
			for i = 1, #OLD_NAMES do if lists(r, OLD_NAMES[i]) then n = n + 1 end end
			if n == #OLD_NAMES then all = w.time - t0 end
		end
	end
	local n = 0
	for i = 1, #OLD_NAMES do if lists(r, OLD_NAMES[i]) then n = n + 1 end end
	eq(ours(r), 0, "no Wuber name (no free slot)")
	ok(all ~= nil, "she lists all " .. #OLD_NAMES .. " within 120 s (" .. n .. "; home " .. tostring(r.W.Mod("Net.RingRider").home()) .. ")")
	T.clean(w)
end)

test("network cells 2.6.6: a rider with a free channel slot never asks a 2.6.4 driver for her list", function()
	local w = slotsWorld(57)
	local olds = {}
	for i = 1, 3 do olds[i] = oldDriver(w, OLD_NAMES[i]) end
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	for _, d in ipairs(olds) do d.W.SetDriving(true) end
	w:advance(90)
	local ring = r.W.Mod("Net.RingRider")
	local t0, home, listed = w.time, nil, false
	r.W.UI.Show("home")
	while w.time - t0 <= 120 do
		w:advance(1)
		home = home or ring.home()
		listed = listed or lists(r, OLD_NAMES[1])
	end
	ok(listed, "she does list the 2.6.4 drivers, through the channel" .. diag(r))
	eq(home, nil, "a rider with room never takes a 2.6.4 driver as her home of old")
	eq(ring.listStats().homes, 0, "no 2.6.4 driver became her home")
	eq(ring.listStats().questions.l, 0, "no list question sent")
	T.clean(w)
end)

test("network cells 2.6.6: a rider with no free slot takes no home of old among 2.6.5 drivers", function()
	local w = slotsWorld(59)
	local n1 = T.driver(w, ANA, { netOnly = true })
	local n2 = T.driver(w, BOB, { netOnly = true, spot = "Crossroads" })
	local r = T.rider(w, TESTCHAR, { channels = 20 })
	T.settle(w, 40)
	n1.W.SetDriving(true)
	n2.W.SetDriving(true)
	w:advance(30)
	w:chatFrom(ANA, ADVERT, "CHANNEL", "Trade")
	w:advance(20)
	local ring = r.W.Mod("Net.RingRider")
	local t0, home = w.time, nil
	r.W.UI.Show("home")
	while w.time - t0 <= 120 do
		w:advance(1)
		home = home or ring.home()
	end
	ok(lists(r, ANA), "she lists a 2.6.5 driver" .. diag(r))
	eq(home, nil, "a 2.6.5 driver is never a home of old")
	T.clean(w)
end)

test("network cells 2.6.6: a 2.6.4 driver known only second-hand is no home of old", function()
	local w = slotsWorld(61)
	local old = oldDriver(w, OLD_NAMES[1])
	local n1 = T.driver(w, ANA, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { channels = 20 })
	T.settle(w, 40)
	heardFromOld(w, { n1 }) -- (so the 2.6.5 driver holds WuberNet and hears the 2.6.4 one there)
	old.W.SetDriving(true)
	n1.W.SetDriving(true)
	w:advance(150)
	ok(lists(n1, OLD_NAMES[1]), "the 2.6.5 driver knows her first-hand")
	-- (just after her next beacon her Wuber stops with no goodbye while her character stays online: the rider's whisper
	-- to her is not bounced and never answered, so the rider can only be told of her)
	ok(waitFor(w, 90, 1, function()
		local d = n1.W.drivers[n1.W.Key(OLD_NAMES[1])]
		return d ~= nil and n1.env.GetTime() - d.heard <= 2
	end), "a fresh beacon of hers")
	w:closeClient(old, false)
	w:chatFrom(ANA, ADVERT, "CHANNEL", "Trade")
	ok(waitFor(w, 20, 0.5, function() return lists(r, ANA) end), "the rider lists the 2.6.5 driver")
	local ring, key = r.W.Mod("Net.RingRider"), r.W.Key(OLD_NAMES[1])
	r.W.UI.Show("home")
	ok(waitFor(w, 120, 1, function() return r.W.drivers[key] ~= nil end), "the rider is told of her" .. diag(r))
	eq(r.W.drivers[key].told, true, "second-hand only")
	n1.W.SetDriving(false)
	local t0, home, held = w.time, nil, 0
	while w.time - t0 <= 140 do
		w:advance(1)
		home = home or ring.home()
		local d = r.W.drivers[key]
		if d and d.told then held = held + 1 end
	end
	ok(held >= 60, "the told row stayed a good while after her teller left (" .. held .. " s)")
	eq(home, nil, "never a home of old on hearsay")
	T.clean(w)
end)

test("network cells 2.6.6: a driver's look is decided once a session: none later, when her 2.6.4 client has gone quiet", function()
	local w = slotsWorld(63)
	local d = T.driver(w, ANITA, { netOnly = true })
	T.settle(w, 40)
	d.W.SetDriving(true)
	w:advance(30)
	eq(stats(d).driverLooks, 0, "a world that never heard 2.6.4: no look at the start of the shift")
	heardFromOld(w, { d })
	ok(waitFor(w, 30, 1, function() return inName(d, "WuberNet") end), "the bridge holds WuberNet for the 2.6.4 client")
	ok(waitFor(w, slots(d).K.OLD_KEEP + 120, 5, function() return not inName(d, "WuberNet") end), "and lets it go when quiet")
	w:advance(60)
	eq(stats(d).driverLooks, 0, "no look mid-session: hers was decided at the start of her shift")
	ok(not inName(d, "WuberNet"), "not back on WuberNet")
	T.clean(w)
end)

test("network cells 2.6.6: no driver's look when 2.6.4 was last heard longer ago than OLD_DAYS", function()
	local w = slotsWorld(65)
	local d = T.driver(w, ANITA, { netOnly = true })
	T.settle(w, 40)
	heardFromOld(w, { d })
	d = laterSession(w, d, slots(d).K.OLD_DAYS + 3600)
	T.settle(w, 20)
	d.W.SetDriving(true)
	w:advance(90)
	eq(stats(d).driverLooks, 0, "too long ago: no look" .. diag(d))
	ok(not inName(d, "WuberNet"), "never on WuberNet")
	T.clean(w)
end)

test("network cells 2.6.6: a rider looks at WuberNet again only while 2.6.4 was heard in the last OLD_DAYS", function()
	local w = slotsWorld(67)
	local r = T.rider(w, TESTCHAR)
	T.settle(w, 40)
	local function open(c)
		c.W.ChannelLogOn = true
		c.W.UI.Show("home")
		w:advance(30)
		return c
	end
	open(r)
	eq(stats(r).oldLooks, 1, "her first ever look" .. diag(r))
	local function later(c, secs)
		w:skipRealClock(secs)
		c = w:reload(c)
		T.settle(w, 20)
		return open(c)
	end
	r = later(r, DAY)
	eq(stats(r).oldLooks, 0, "looked before and never heard 2.6.4: no look" .. diag(r))
	heardFromOld(w, { r })
	r = later(r, DAY)
	eq(stats(r).oldLooks, 1, "2.6.4 heard yesterday, in another session: she looks" .. diag(r))
	r = later(r, slots(r).K.OLD_DAYS + 3600)
	eq(stats(r).oldLooks, 0, "heard longer ago than OLD_DAYS: no look" .. diag(r))
	T.clean(w)
end)
