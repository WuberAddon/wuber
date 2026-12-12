-- The hidden channel at login (2.6.5): how soon a fresh login is on WuberNet and hearing drivers.
-- Real sessions 9-11 Dec 2026 (the maintainer's four accounts): the join itself went 9-10 s after login, at /6 after the
-- game's channels; but a join the game answered with NOT_ALLOWED_IN_CHANNEL (instead of YOU_CHANGED) was deaf until the
-- rider's silence check left and joined again, about 85 s after login. Net.Base joinRefused mends it at once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- Steps the world in short steps until fn() is true or limit seconds pass; returns the seconds it took (nil: never).
local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.25)
	end
	return nil
end

local function gameMax(c)
	local top = 0
	for _, ch in ipairs(c.player.channels) do
		if ch.name ~= c.W.CHANNEL and ch.index > top then top = ch.index end
	end
	return top
end

for _, after in ipairs({ 3, 8, 20 }) do
	test("channel join 265: fresh login, the game's channels come " .. after .. " s after login: WuberNet within a few seconds of them, after them", function()
		local w = T.newWorld({ loginDelay = after })
		local r = T.rider(w, TESTCHAR)
		local arrived = until_(w, after + 2, function() return gameMax(r) > 0 end)
		ok(arrived ~= nil, "the game's channels came")
		eq(r.W.OnNetwork(), false, "not on WuberNet before them")
		local joined = until_(w, 30, function() return r.W.OnNetwork() end)
		ok(joined ~= nil and joined <= 7, "on WuberNet within a few seconds of the game's channels (took " .. tostring(joined) .. " s)")
		ok(r.W.ChannelIndex() > gameMax(r), "WuberNet's number is after the game's (got /" .. tostring(r.W.ChannelIndex()) .. ")")
		T.clean(w)
	end)
end

test("channel join 265: no game channel at all: WuberNet joins after the fallback wait", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	local joined = until_(w, 90, function() return r.W.OnNetwork() end)
	ok(joined ~= nil, "joined in the end")
	ok(joined >= 60 and joined <= 75, "after the minute's wait, not before (took " .. tostring(joined) .. " s)")
	eq(r.W.ChannelIndex(), 1, "the lowest free number")
	T.clean(w)
end)

-- (failing first: before the fix the rider heard the driver only after its silence check, ~85 s after login)
test("channel join 265: a join refused with NOT_ALLOWED_IN_CHANNEL is mended within seconds: the rider hears the driver, seeds 1-12", function()
	for seed = 1, 12 do
		local w = T.newWorld({ seed = seed })
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		r.refuseJoins = 1
		T.settle(w, 10)
		T.goOnline(d)
		local login = w.time - 13 -- (settle 10 + goOnline 3)
		local heard = until_(w, 60, function() return r.W.drivers["anita lift"] ~= nil end)
		eq(r.refusedJoins, 1, "seed " .. seed .. ": the game refused the first join")
		ok(heard ~= nil, "seed " .. seed .. ": the rider hears the driver")
		local since = heard and (w.time - login) or nil
		ok(since ~= nil and since <= 25, "seed " .. seed .. ": within 25 s of login, not ~85 s (took " .. tostring(since) .. " s)")
		eq(r.leftChannels, 1, "seed " .. seed .. ": left and joined again once")
		eq(r.W.net.rejoined, false, "seed " .. seed .. ": the silence check's own rejoin is still there")
		ok(r.W.ChannelIndex() > gameMax(r), "seed " .. seed .. ": still after the game's channels")
		ok(not r.W.net.warned, "seed " .. seed .. ": no failed-join line")
		T.clean(w)
	end
end)

-- (12 Dec 2026, the maintainer's test: the game refused WuberNet on every join, the repair's too) a refusal of the repair's
-- own join gives the channel up (Net.Base barChannel): left, and no new join for 10 min. Before: three refused joins and
-- then listed but deaf for the rest of the session.
test("channel join 265: a join refused every time: one repair, then the channel is given up (left, not listed), no failed-join line", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	r.refuseJoins = 99
	w:advance(45)
	eq(r.refusedJoins, 2, "the first join and the repair's were refused, nothing more")
	eq(r.leftChannels, 2, "two leaves: the repair and giving it up")
	eq(r.W.OnNetwork(), false, "not left listed in a channel that hears nothing")
	eq(r.W.Mod("Net.Base").barred(), true, "waiting before the next try")
	ok(not r.W.net.warned, "no failed-join line")
	T.clean(w)
end)

test("channel join 265: a join the game answers as usual never leaves", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(60)
	eq(r.W.OnNetwork(), true, "on WuberNet")
	eq(r.leftChannels, nil, "never left")
	eq(r.refusedJoins, nil, "nothing refused")
	T.clean(w)
end)

-- (2.6.5, the two repairs together) A refused join is mended by its NOT_ALLOWED_IN_CHANNEL notice (Net.Base joinRefused)
-- and also by refused channel sends (Net.Base channelSent): both go through the one repair, so one broken join gives
-- exactly one leave and one new join, whichever sign comes first.
local function countJoins(w, c)
	local n = { 0 }
	local realJoin = w.joinChannel
	function w.joinChannel(self, client, cname)
		if client == c and type(cname) == "string" and cname:lower() == c.W.CHANNEL:lower() then n[1] = n[1] + 1 end
		return realJoin(self, client, cname)
	end
	return n
end

local function rejoinLines(c)
	local n = 0
	for _, e in ipairs(c.W.db.findLog or {}) do
		if type(e) == "table" and e.e == "rejoin" then n = n + 1 end
	end
	return n
end

-- the refused (deaf) join also answers every channel send with 7, as the real driver's did (11 Dec 2026)
local function refuseSendsWhileDeaf(w, c)
	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if client == c and chatType == "CHANNEL" then
			for _, ch in ipairs(c.player.channels) do
				if ch.deaf and ch.index == tonumber(target) and ch.name:lower() == c.W.CHANNEL:lower() then
					self.addonLog[#self.addonLog + 1] = { from = c.player.name, prefix = prefix, text = text, chatType = chatType,
						target = target, at = self.time, result = 7 }
					return 7
				end
			end
		end
		return realSend(self, client, prefix, text, chatType, target)
	end
end

test("channel join 265: one refused join, notice AND refused sends: exactly one leave and one new join, seeds 1-12", function()
	for seed = 1, 12 do
		local w = T.newWorld({ seed = seed })
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		r.refuseJoins = 1
		refuseSendsWhileDeaf(w, r)
		local joins = countJoins(w, r)
		T.settle(w, 10)
		T.goOnline(d)
		local heard = until_(w, 60, function() return r.W.drivers["anita lift"] ~= nil end)
		w:advance(120)
		eq(r.refusedJoins, 1, "seed " .. seed .. ": the game refused the first join")
		ok((r.W.net.chanRefused or 0) >= 1, "seed " .. seed .. ": sends to it were refused too (" .. tostring(r.W.net.chanRefused) .. ")")
		eq(r.leftChannels, 1, "seed " .. seed .. ": exactly one leave")
		eq(joins[1], 2, "seed " .. seed .. ": the first join and exactly one new join")
		eq(r.W.net.chanRejoins, 1, "seed " .. seed .. ": one repair counted")
		eq(rejoinLines(r), 1, "seed " .. seed .. ": one rejoin line in the find log")
		ok(heard ~= nil, "seed " .. seed .. ": the rider hears the driver")
		ok(r.W.ChannelIndex() > gameMax(r), "seed " .. seed .. ": still after the game's channels")
		ok(not r.W.net.warned, "seed " .. seed .. ": no failed-join line")
		T.clean(w)
	end
end)

test("channel join 265: refused sends first, then the old join's notice: still one leave and one new join", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	eq(r.W.OnNetwork(), true, "on WuberNet")
	local Base = r.W.Mod("Net.Base")
	local joins = countJoins(w, r)
	local left0, lines0 = r.leftChannels or 0, rejoinLines(r)
	local idx = r.W.ChannelIndex() -- (the old join's number: the repair below leaves at once)
	Base.channelSent(false)
	Base.channelSent(false) -- the "lost" repair starts
	eq(Base.repairing(), true, "a repair runs")
	r:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", idx .. ". " .. r.W.CHANNEL, "", "", 0, idx, r.W.CHANNEL)
	Base.channelSent(false)
	Base.channelSent(false)
	w:advance(30)
	eq((r.leftChannels or 0) - left0, 1, "exactly one leave")
	eq(joins[1], 1, "exactly one new join")
	eq(rejoinLines(r) - lines0, 1, "one rejoin line")
	eq(r.W.OnNetwork(), true, "back on WuberNet")
	ok(r.W.ChannelIndex() > gameMax(r), "after the game's channels")
	T.clean(w)
end)

test("channel join 265: refused again right after a repair (notice, then sends): the channel is given up, not left again and again", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	local Base = r.W.Mod("Net.Base")
	Base.NETK.LOST_WAITS = { 0, 0, 0, 0 }
	local left0 = r.leftChannels or 0
	for _ = 1, 10 do
		local idx = r.W.ChannelIndex()
		if idx and idx > 0 then
			r:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", idx .. ". " .. r.W.CHANNEL, "", "", 0, idx, r.W.CHANNEL)
		end
		w:advance(20)
		Base.channelSent(false)
		Base.channelSent(false)
		w:advance(20)
	end
	eq((r.leftChannels or 0) - left0, 2, "two leaves in all: the repair, then giving it up")
	eq(r.W.OnNetwork(), false, "off the channel at the end (the next try comes after 10 min)")
	eq(r.W.net.chanRejoins, 1, "one repair counted")
	T.clean(w)
end)
