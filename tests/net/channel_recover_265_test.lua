-- Tests for 2.6.5: the hidden channel is recovered when the game refuses our sends to it.
-- Real traffic (11 Dec 2026): a driver's every channel message was answered "not in that channel" (result 7) for the
-- rest of the session, 109 in a row, while the game's own list still showed the channel (so nothing noticed). Now two
-- refused sends in a row make Wuber leave the channel and join it again the usual way (after the game's own channels,
-- which keep their numbers), with a growing wait between tries, and the find log says so.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA = T.ANITA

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
		if type(e) == "table" and e.e == "rejoin" and e.why == "refused" then n = n + 1 end
	end
	return n
end

test("channel 2.6.5: sends refused with 'not in that channel' -> the channel is left and joined again, the find log says so", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ok(member(w, d), "in the channel to start with")
	local before = entry(d)
	ok(w:ghostChannel(d, d.W.CHANNEL), "the server drops her from the channel; the game's list still shows it")
	eq(d.W.ChannelIndex(), before.index, "Wuber still sees a channel number")
	local mark = #w.addonLog
	w:advance(400)
	local took, refused = channelSends(w, ANITA, mark)
	ok(refused >= 2, "sends were refused first (" .. refused .. ")")
	ok(refused <= 4, "but only a few: " .. refused .. " refused before the channel was back")
	ok(took >= 1, "channel messages leave again (" .. took .. " taken)")
	ok(member(w, d), "she is in the channel again")
	local now_ = entry(d)
	ok(now_ and not now_.ghost and not now_.pending, "the channel in the game's list is a real one again")
	eq(d.W.net.chanRejoins or 0, 1, "one rejoin")
	eq(rejoinLines(d), 1, "the find log has the rejoin and why")
	-- the 2.6.0 rule: never a number below the game's own channels
	for _, ch in ipairs(d.player.channels) do
		if ch ~= now_ then ok(ch.index < now_.index, "the game's channel " .. ch.name .. " keeps a lower number (" .. ch.index .. " < " .. now_.index .. ")") end
	end
	ok(#d.player.channels >= 2, "(the game's own channels are there)")
	T.clean(w)
end)

test("channel 2.6.5: a rejoin that does not help is tried again later and later, not every few seconds", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	w:ghostChannel(d, d.W.CHANNEL)
	local leaves0 = d.leftChannels or 0
	local at = {}
	local t0 = w.time
	for _ = 1, 1500 do
		w:advance(1)
		local e = entry(d)
		if e and not e.ghost and not e.pending then w:ghostChannel(d, d.W.CHANNEL) end -- it is lost again at once
		local n = d.W.net.chanRejoins or 0
		if n > #at then at[#at + 1] = w.time - t0 end
	end
	local shown = {}
	for i, s in ipairs(at) do shown[i] = string.format("%.0f", s) end
	local list = table.concat(shown, ", ")
	ok(#at >= 3, "it keeps trying (tries at " .. list .. " s)")
	ok(#at <= 5, "but not often: " .. #at .. " tries in 25 min (at " .. list .. " s)")
	for i = 2, #at do
		ok(at[i] - at[i - 1] >= 60, "at least a minute between two tries (" .. list .. ")")
	end
	if #at >= 3 then ok(at[3] - at[2] >= 300, "the wait grows (" .. list .. ")") end
	eq((d.leftChannels or 0) - leaves0, #at, "one leave per try")
	T.clean(w)
end)

test("channel 2.6.5: guard - a healthy channel is never left", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d)
	local leaves0 = d.leftChannels or 0
	w:advance(900)
	eq(d.W.net.chanRejoins or 0, 0, "no rejoin")
	eq((d.leftChannels or 0) - leaves0, 0, "the channel was not left")
	T.clean(w)
end)
