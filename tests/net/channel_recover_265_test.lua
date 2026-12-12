-- Tests for 2.6.5: the hidden channel is recovered when the game refuses our sends to it.
-- Real traffic (11 Dec 2026): a driver's every channel message was answered "not in that channel" (result 7) for the
-- rest of the session, 109 in a row, while the game's own list still showed the channel (so nothing noticed). Now two
-- refused sends in a row make Wuber leave the channel and join it again the usual way (after the game's own channels,
-- which keep their numbers), with a growing wait between tries, and the find log says so.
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

local function rejoinLines(c)
	local n = 0
	for _, e in ipairs(c.W.db.findLog or {}) do
		if type(e) == "table" and e.e == "rejoin" and e.why == "lost" then n = n + 1 end
	end
	return n
end

test("channel 2.6.5: sends refused with 'not in that channel' -> the channel is left and joined again, the find log says so", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ok(member(w, d), "in the channel to start with")
	local before = entry(d)
	ok(ghostChannel(w, d), "the server drops her from the channel; the game's list still shows it")
	eq(d.W.ChannelIndex(), before.index, "Wuber still sees a channel number")
	local mark = #w.addonLog
	w:advance(400)
	local took, refused = channelSends(w, ANITA, mark)
	ok(refused >= 2, "sends were refused first (" .. refused .. ")")
	ok(refused <= 4, "but only a few: " .. refused .. " refused before the channel was back")
	ok(took >= 1, "channel messages leave again (" .. took .. " taken)")
	ok(member(w, d), "she is in the channel again")
	local now_ = entry(d)
	ok(now_ and not now_.pending, "the channel is in the game's list")
	eq(d.W.net.chanRejoins or 0, 1, "one rejoin")
	eq(rejoinLines(d), 1, "the find log has the rejoin and why")
	-- the 2.6.0 rule: never a number below the game's own channels
	for _, ch in ipairs(d.player.channels) do
		if ch ~= now_ then ok(ch.index < now_.index, "the game's channel " .. ch.name .. " keeps a lower number (" .. ch.index .. " < " .. now_.index .. ")") end
	end
	ok(#d.player.channels >= 2, "(the game's own channels are there)")
	T.clean(w)
end)

-- (12 Dec 2026: a channel the game refuses for good) a rejoin that does not help gives the channel up (Net.Base barChannel):
-- left, then one join after 10 min, then 30 min, never a leave-and-join loop.
test("channel 2.6.5: a rejoin that does not help: the channel is given up and tried again later and later, not every few seconds", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ghostChannel(w, d, true) -- and it is lost again as soon as she is back in
	local leaves0 = d.leftChannels or 0
	local mark = #w.addonLog
	local at = {}
	local t0 = w.time
	local last = leaves0
	for _ = 1, 1500 do
		w:advance(1)
		local n = d.leftChannels or 0
		if n > last then at[#at + 1] = w.time - t0; last = n end
	end
	local shown = {}
	for i, s in ipairs(at) do shown[i] = string.format("%.0f", s) end
	local list = table.concat(shown, ", ")
	ok(#at >= 3, "it keeps trying (leaves at " .. list .. " s)")
	ok(#at <= 4, "but not often: " .. #at .. " leaves in 25 min (at " .. list .. " s)")
	if #at >= 3 then ok(at[3] - at[2] >= 590, "10 min before the try after giving it up (" .. list .. ")") end
	eq(d.W.net.chanRejoins or 0, 1, "one repair, then given up")
	local _, refused = channelSends(w, ANITA, mark)
	ok(refused <= 10, "few sends into the lost channel (" .. refused .. ")")
	T.clean(w)
end)

test("channel 2.6.5: guard - a healthy channel is never left", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	local leaves0 = d.leftChannels or 0
	w:advance(900)
	eq(d.W.net.chanRejoins or 0, 0, "no rejoin")
	eq((d.leftChannels or 0) - leaves0, 0, "the channel was not left")
	T.clean(w)
end)
