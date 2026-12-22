-- The hidden channel at login (2.6.5): how soon a fresh login is on WuberNet and hearing drivers.
-- Real sessions 9-11 Dec 2026 (the maintainer's four accounts): the join itself went 9-10 s after login, at /6 after the
-- game's channels; a join the game answers with NOT_ALLOWED_IN_CHANNEL (instead of YOU_CHANGED) gives the channel up at
-- once (Net.Base joinRefused: no repair), with whispers carrying the network until the next quiet try.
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

-- (2.7.3) Never into /1 or /2 (tests/net/channels_keep_general_trade_test.lua): no join into an empty list, even
-- after the minute's wait; once General and Trade come, the join goes after them.
test("channel join 265: no game channel at all: WuberNet never takes /1, and joins after General and Trade once they come", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	-- (2.7.3: the wait for /1 and /2 is bounded, Net.Base KEEP_FREE_WAIT 75 s; after it a player who left them still joins)
	eq(until_(w, 60, function() return r.W.OnNetwork() end), nil, "no join while /1 and /2 are free inside the wait")
	w:gameChannelArrives(r, "General", 1)
	w:gameChannelArrives(r, "Trade", 2)
	local joined = until_(w, 20, function() return r.W.OnNetwork() end)
	ok(joined ~= nil, "joined once they came (took " .. tostring(joined) .. " s)")
	eq(r.W.ChannelIndex(), 3, "the lowest free number after them")
	T.clean(w)
end)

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

local function countJoins(w, c)
	local n = { 0 }
	local realJoin = w.joinChannel
	function w.joinChannel(self, client, cname)
		if client == c and type(cname) == "string" and cname:lower() == c.W.CHANNEL:lower() then n[1] = n[1] + 1 end
		return realJoin(self, client, cname)
	end
	return n
end

local function barredLines(c)
	local n = 0
	for _, e in ipairs(c.W.db.findLog or {}) do
		if type(e) == "table" and e.e == "barred" then n = n + 1 end
	end
	return n
end

-- (the notice and the refused sends both say the same thing: one leave, whichever comes first)
test("channel join 265: a refused join is given up at once: one leave, no second join for 10 min, seeds 1-12", function()
	for seed = 1, 12 do
		local w = T.newWorld({ seed = seed })
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		r.refuseJoins = 1
		refuseSendsWhileDeaf(w, r)
		local joins = countJoins(w, r)
		T.settle(w, 10)
		T.goOnline(d)
		local prevStep = w.frameStep
		w.frameStep = 5
		w:advance(300)
		w.frameStep = prevStep
		eq(r.refusedJoins, 1, "seed " .. seed .. ": the game refused the first join")
		eq(r.leftChannels, 1, "seed " .. seed .. ": exactly one leave")
		eq(joins[1], 1, "seed " .. seed .. ": no second join yet")
		eq(r.W.OnNetwork(), false, "seed " .. seed .. ": not left listed in a channel that hears nothing")
		eq(barredLines(r), 1, "seed " .. seed .. ": one line in the find log")
		ok(not r.W.net.warned, "seed " .. seed .. ": no failed-join line")
		prevStep = w.frameStep
		w.frameStep = 5
		w:advance(360)
		w.frameStep = prevStep
		eq(joins[1], 2, "seed " .. seed .. ": one quiet try after 10 min")
		eq(r.W.OnNetwork(), true, "seed " .. seed .. ": the game takes it: back on WuberNet")
		ok(r.W.ChannelIndex() > gameMax(r), "seed " .. seed .. ": still after the game's channels")
		T.clean(w)
	end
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

test("channel join 265: a banned notice on our channel gives it up as well", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	eq(r.W.OnNetwork(), true, "on WuberNet")
	local idx = r.W.ChannelIndex()
	r:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", idx .. ". " .. r.W.CHANNEL, "", "", 0, idx, r.W.CHANNEL)
	w:advance(10)
	eq(r.leftChannels, 1, "left once")
	eq(r.W.Mod("Net.Base").barred(), true, "given up")
	eq(r.W.OnNetwork(), false, "off the channel")
	T.clean(w)
end)

-- Net.Discovery's silence check asks for a leave-and-join ("isolated"): refused.
test("channel join 265: the silence check's rejoin is refused", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	eq(r.W.Mod("Net.Base").rejoin("isolated", 0), false, "refused")
	w:advance(10)
	eq(r.leftChannels, nil, "never left")
	T.clean(w)
end)
