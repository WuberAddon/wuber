-- Tests for 2.6.5: what Wuber does when the game refuses our sends to the hidden channel.
-- Real traffic (11 Dec 2026): a driver's every channel message was answered "not in that channel" (result 7) for the
-- rest of the session, 109 in a row, while the game's own list still showed the channel (so nothing noticed). Two refused
-- sends in a row give the channel up: left once, then one quiet join after 10 min, 30 min, then hourly, and the find log
-- says so. No repair in between.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA = T.ANITA
-- WUBER_LIST_SEED=n runs the file with another seed for the world's random numbers (a sweep before a push: the hosted
-- runners draw other numbers).
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

local function entry(c)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == c.W.CHANNEL:lower() then return ch end
	end
	return nil
end

local function member(w, c)
	for _, m in ipairs(w:channelMembers(c.W.CHANNEL)) do
		if m == c then return true end
	end
	return false
end

-- The server no longer has this character in the channel, but the game's own list still shows it (seen in the real game on
-- 11 Dec 2026: GetChannelName kept giving the channel's number while every addon message to it was answered with 7,
-- InvalidChannel). On this world: she hears nothing on the channel, every send of hers to it is refused with 7, and
-- leaving it (LeaveChannelByName) ends that, so a new join is a real one. again = true: a new join ends the same way.
local function ghostChannel(w, c, again)
	local name = c.W.CHANNEL:lower()
	local st = { ghost = true }
	local function mute()
		local ch = w.channels[name]
		if ch then ch.members[c] = nil end
	end
	mute()
	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		local e = client == c and st.ghost and chatType == "CHANNEL" and entry(c)
		if e and tonumber(target) == e.index then
			self.addonLog[#self.addonLog + 1] = { from = c.player.name, prefix = prefix, text = text, chatType = chatType, target = target,
				at = self.time, result = H.SEND_RESULT.InvalidChannel }
			return H.SEND_RESULT.InvalidChannel
		end
		return realSend(self, client, prefix, text, chatType, target)
	end
	local realLeave = w.leaveChannel
	function w.leaveChannel(self, client, cname)
		if client == c and type(cname) == "string" and cname:lower() == name then st.ghost = again and true or false end
		return realLeave(self, client, cname)
	end
	if again then
		local realJoin = w.joinChannel
		function w.joinChannel(self, client, cname)
			local a, b = realJoin(self, client, cname)
			if client == c and type(cname) == "string" and cname:lower() == name then self:after(self.joinDelay + 0.01, mute, c, "ghost channel") end
			return a, b
		end
	end
	return true
end

-- channel sends of a client since a place in the log: how many the game took, how many it refused with 7
local function channelSends(w, from, since)
	local took, refused = 0, 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "CHANNEL" then
			if e.result == 0 then took = took + 1 elseif e.result == 7 then refused = refused + 1 end
		end
	end
	return took, refused
end

local function barredLines(c)
	local n = 0
	for _, e in ipairs(c.W.db.findLog or {}) do
		if type(e) == "table" and e.e == "barred" and e.why == "lost" then n = n + 1 end
	end
	return n
end

test("channel 2.6.5: sends refused with 'not in that channel' -> given up after two, back after 10 min", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ok(member(w, d), "in the channel to start with")
	local before = entry(d)
	ok(ghostChannel(w, d), "the server drops her from the channel; the game's list still shows it")
	eq(d.W.ChannelIndex(), before.index, "Wuber still sees a channel number")
	local left0 = d.leftChannels or 0
	local mark = #w.addonLog
	w:advance(400)
	local _, refused = channelSends(w, ANITA, mark)
	ok(refused >= 2, "sends were refused first (" .. refused .. ")")
	ok(refused <= 4, "but only a few: " .. refused)
	eq((d.leftChannels or 0) - left0, 1, "left once")
	ok(entry(d) == nil, "not listed: given up")
	eq(d.W.Mod("Net.Base").barred(), true, "waiting")
	eq(barredLines(d), 1, "the find log says given up, and why")
	mark = #w.addonLog
	w:advance(400)
	local took = channelSends(w, ANITA, mark)
	ok(member(w, d), "back in the channel after the wait")
	ok(took >= 1, "channel messages leave again (" .. took .. " taken)")
	local now_ = entry(d)
	-- the 2.6.0 rule: never a number below the game's own channels
	for _, ch in ipairs(d.player.channels) do
		if ch ~= now_ then ok(ch.index < now_.index, "the game's channel " .. ch.name .. " keeps a lower number (" .. ch.index .. " < " .. now_.index .. ")") end
	end
	ok(#d.player.channels >= 2, "(the game's own channels are there)")
	T.clean(w)
end)

test("channel 2.6.5: sends refused after every join: tried again after 10, 30 and 60 min, never repaired", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ghostChannel(w, d, true) -- and it is lost again as soon as she is back in
	local last = d.leftChannels or 0
	local mark = #w.addonLog
	local at = {}
	local t0 = w.time
	local prevLeave = w.leaveChannel
	function w.leaveChannel(self, client, cname, now_)
		local r1, r2 = prevLeave(self, client, cname, now_)
		local n = d.leftChannels or 0
		if n > last then at[#at + 1] = w.time - t0; last = n end
		return r1, r2
	end
	w:advance(6600)
	w.leaveChannel = prevLeave
	local shown = {}
	for i, s in ipairs(at) do shown[i] = string.format("%.0f", s) end
	local list = table.concat(shown, ", ")
	eq(#at, 4, "given up four times in 110 min (leaves at " .. list .. " s)")
	if #at == 4 then
		ok(at[2] - at[1] >= 590 and at[2] - at[1] <= 800, "about 10 min (" .. list .. ")")
		ok(at[3] - at[2] >= 1790 and at[3] - at[2] <= 2000, "about 30 min (" .. list .. ")")
		ok(at[4] - at[3] >= 3590 and at[4] - at[3] <= 3800, "about an hour (" .. list .. ")")
	end
	eq(d.W.net.chanRejoins, nil, "never repaired")
	local _, refused = channelSends(w, ANITA, mark)
	ok(refused <= 16, "few sends into the lost channel (" .. refused .. ")")
	T.clean(w)
end)

test("channel 2.6.5: guard - a healthy channel is never left", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	local leaves0 = d.leftChannels or 0
	w:advance(900)
	eq(d.W.net.chanBarred, nil, "never given up")
	eq((d.leftChannels or 0) - leaves0, 0, "the channel was not left")
	T.clean(w)
end)
