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

-- (her saved world: a 2.6.4 client was heard on it a day ago; nothing in this session)
local function heardOldYesterday(d)
	local st = chan(d).state()
	st.oldHeardAt = (d.env.GetServerTime and d.env.GetServerTime() or d.env.time()) - 86400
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
	heardOldYesterday(n1)
	heardOldYesterday(n2)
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
	heardOldYesterday(d) -- (f: a world that never heard a 2.6.4 client)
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
	-- (she knows one of them from an earlier ride: her saved list)
	r.W.db.seenDrivers = r.W.db.seenDrivers or {}
	r.W.db.seenDrivers[r.W.Key(OLD_NAMES[1])] = { name = OLD_NAMES[1], addr = OLD_NAMES[1], at = r.env.time() - 60, place = "Ratchet" }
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
