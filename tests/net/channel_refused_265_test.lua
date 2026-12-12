-- A channel the game refuses (2.6.5). The maintainer's in-game test, 12 Dec 2026, four accounts: every join of WuberNet was
-- answered NOT_ALLOWED_IN_CHANNEL (the repair's new join too, on every login), every channel send with 7 (the driver: 23
-- refused, 4 rejoins), while a Lab test channel joined as usual. Leaving and joining again cannot mend that. Now the channel
-- is given up after the one repair (left: it no longer holds one of the player's ten channels, no more refused sends, no
-- leave-and-join loop), tried once more after 10 min, then 30, then hourly, and whispers carry the network meanwhile.
-- W.SPARE_CHANNEL_ON (off): move to the next spare name instead.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function listed(c)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == c.W.CHANNEL:lower() then return ch end
	end
	return nil
end

-- every channel send of c to a refused (deaf) join is answered 7, as in the game
local function refuseSendsWhileDeaf(w, c)
	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if client == c and chatType == "CHANNEL" then
			for _, ch in ipairs(c.player.channels) do
				if ch.deaf and ch.index == tonumber(target) then
					self.addonLog[#self.addonLog + 1] = { from = c.player.name, prefix = prefix, text = text, chatType = chatType,
						target = target, at = self.time, result = 7 }
					return 7
				end
			end
		end
		return realSend(self, client, prefix, text, chatType, target)
	end
end

-- joins of c to any of our channel names, with the times
local function countJoins(w, c)
	local n = { 0, at = {} }
	local realJoin = w.joinChannel
	function w.joinChannel(self, client, cname)
		if client == c and type(cname) == "string" and cname:lower():find("^wubernet") then
			n[1] = n[1] + 1
			n.at[#n.at + 1] = self.time
		end
		return realJoin(self, client, cname)
	end
	return n
end

local function refused(w, from)
	local k = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.chatType == "CHANNEL" and e.result == 7 then k = k + 1 end
	end
	return k
end

local function barredLines(c)
	local n = 0
	for _, e in ipairs(c.W.db.findLog or {}) do
		if type(e) == "table" and e.e == "barred" then n = n + 1 end
	end
	return n
end

-- (failing first: before the fix both stayed listed in the deaf channel, the driver left and joined it again and again and
-- kept sending into it)
test("channel refused 265: the game refuses WuberNet on every join: given up after one repair, no loop, few refused sends, seeds 1-4", function()
	for seed = 1, 4 do
		local w = T.newWorld({ seed = seed })
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		d.refuseJoins, r.refuseJoins = 99, 99
		refuseSendsWhileDeaf(w, d)
		refuseSendsWhileDeaf(w, r)
		local dj, rj = countJoins(w, d), countJoins(w, r)
		T.settle(w, 10)
		T.goOnline(d)
		w:advance(1200) -- (20 min: the session of the test was 18 min)
		for _, c in ipairs({ d, r }) do
			local who = (c == d) and "driver" or "rider"
			local jn = (c == d) and dj or rj
			ok(listed(c) == nil, "seed " .. seed .. ": the " .. who .. " is not left listed in the refused channel")
			eq(c.W.OnNetwork(), false, "seed " .. seed .. ": the " .. who .. " knows it is off the channel")
			ok(jn[1] <= 3, "seed " .. seed .. ": the " .. who .. " joined at most 3 times in 20 min: the first, the repair, one try after 10 min (" .. jn[1] .. ")")
			ok((c.leftChannels or 0) <= 3, "seed " .. seed .. ": the " .. who .. " left at most 3 times (" .. tostring(c.leftChannels) .. ")")
			ok(barredLines(c) >= 1, "seed " .. seed .. ": the find log says the channel was given up")
			ok(not c.W.net.warned, "seed " .. seed .. ": no line in chat")
			ok(c.W.Mod("Net.Base").barred(), "seed " .. seed .. ": the " .. who .. " waits before the next try")
		end
		ok(#dj.at < 3 or dj.at[3] - dj.at[2] >= 590, "seed " .. seed .. ": the try after the repair waits 10 min")
		ok(refused(w, ANITA) <= 6, "seed " .. seed .. ": the driver sent few messages into the refused channel (" .. refused(w, ANITA) .. ", 23 in the test)")
		T.clean(w)
	end
end)

test("channel refused 265: the waits between tries grow: 10 min, 30 min, an hour", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	d.refuseJoins = 99
	refuseSendsWhileDeaf(w, d)
	local dj = countJoins(w, d)
	T.settle(w, 10)
	T.goOnline(d)
	w:advance(6600)
	local gaps = {}
	for i = 3, #dj.at do gaps[#gaps + 1] = string.format("%.0f", dj.at[i] - dj.at[i - 1]) end
	local list = table.concat(gaps, ", ")
	eq(#dj.at, 5, "the first join, the repair and three tries in 110 min (gaps " .. list .. ")")
	ok(dj.at[3] - dj.at[2] >= 590 and dj.at[3] - dj.at[2] <= 640, "about 10 min (" .. list .. ")")
	ok(dj.at[4] - dj.at[3] >= 1790 and dj.at[4] - dj.at[3] <= 1840, "about 30 min (" .. list .. ")")
	ok(dj.at[5] - dj.at[4] >= 3590 and dj.at[5] - dj.at[4] <= 3640, "about an hour (" .. list .. ")")
	ok(listed(d) == nil, "not listed at the end")
	T.clean(w)
end)

test("channel refused 265: the try after the wait gets in: back on WuberNet, the rider hears the driver there", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	d.refuseJoins, r.refuseJoins = 2, 2 -- (the first join and the repair's refused, the try after the wait taken)
	refuseSendsWhileDeaf(w, d)
	refuseSendsWhileDeaf(w, r)
	T.settle(w, 10)
	T.goOnline(d)
	w:advance(60)
	eq(d.W.OnNetwork(), false, "the driver gave the channel up")
	eq(r.W.OnNetwork(), false, "the rider gave the channel up")
	w:advance(640)
	eq(d.W.OnNetwork(), true, "the driver is back on WuberNet")
	eq(r.W.OnNetwork(), true, "the rider is back on WuberNet")
	ok(listed(d) and not listed(d).deaf, "a real join this time")
	eq(d.W.Mod("Net.Base").barred(), false, "no longer waiting")
	w:advance(60)
	local seen = r.W.drivers["anita lift"]
	ok(seen ~= nil, "the rider lists the driver")
	T.clean(w)
end)

test("channel refused 265: one refused join is still mended at once and the channel kept (never given up)", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	r.refuseJoins = 1
	refuseSendsWhileDeaf(w, r)
	T.settle(w, 10)
	T.goOnline(d)
	w:advance(600)
	eq(r.W.OnNetwork(), true, "on WuberNet")
	eq(r.leftChannels, 1, "left once, for the repair")
	eq(barredLines(r), 0, "never given up")
	ok(r.W.drivers["anita lift"] ~= nil, "the rider hears the driver")
	T.clean(w)
end)

test("channel refused 265: switch on (W.SPARE_CHANNEL_ON): both move to WuberNet2 at once and meet there", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	local r = T.rider(w, TESTCHAR)
	d.W.SPARE_CHANNEL_ON, r.W.SPARE_CHANNEL_ON = true, true
	d.refuseJoins, r.refuseJoins = 2, 2 -- (WuberNet refused twice: the first join and the repair's)
	refuseSendsWhileDeaf(w, d)
	refuseSendsWhileDeaf(w, r)
	T.settle(w, 10)
	T.goOnline(d)
	local start = w.time
	while w.time - start < 120 and not r.W.drivers["anita lift"] do w:advance(0.5) end
	eq(d.W.CHANNEL, "WuberNet2", "the driver moved to the first spare name")
	eq(r.W.CHANNEL, "WuberNet2", "the rider moved to the same name")
	ok(r.W.OnNetwork() and d.W.OnNetwork(), "both on it")
	ok(r.W.drivers["anita lift"] ~= nil, "the rider hears the driver (" .. string.format("%.0f", w.time - start) .. " s)")
	ok(w.time - start <= 60, "within a minute of going online")
	for _, ch in ipairs(r.player.channels) do
		ok(ch.name:lower() ~= "wubernet", "the refused name is no longer in the rider's list")
	end
	T.clean(w)
end)

test("channel refused 265: switch off (the default): nobody ever joins a spare name", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	d.refuseJoins = 99
	local names = {}
	local realJoin = w.joinChannel
	function w.joinChannel(self, client, cname)
		if client == d and type(cname) == "string" then names[cname:lower()] = true end
		return realJoin(self, client, cname)
	end
	T.settle(w, 10)
	T.goOnline(d)
	w:advance(900)
	eq(d.W.SPARE_CHANNEL_ON, false, "off by default")
	ok(names["wubernet"], "WuberNet was tried")
	ok(not names["wubernet2"] and not names["wubernet3"], "no spare name was joined")
	eq(d.W.CHANNEL, "WuberNet", "the name never changed")
	T.clean(w)
end)
