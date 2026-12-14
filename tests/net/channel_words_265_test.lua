-- The game's exact words about the hidden channel (2.6.5): the last notice it gave on our channel and the last answer to
-- a channel send are kept with their time, in the session only (never in saved data).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function notice(c, event, kind, name)
	local idx = c.W.ChannelIndex() or 6
	name = name or c.W.CHANNEL
	c:fire(event, kind, "", "", idx .. ". " .. name, "", "", 0, idx, name)
end

test("channel words 265: every kind of notice on our channel is kept with its time", function()
	for _, kind in ipairs({ "BANNED", "NOT_ALLOWED_IN_CHANNEL", "WRONG_PASSWORD", "THROTTLED", "MUTED", "NOT_MEMBER", "NOT_MODERATED" }) do
		local w = T.newWorld()
		local r = T.rider(w, TESTCHAR)
		w:advance(30)
		notice(r, "CHAT_MSG_CHANNEL_NOTICE", kind)
		local kept = r.W.net.chanNotice
		eq(kept and kept.name, kind, kind .. " is kept")
		eq(kept and kept.at, r.env.GetTime(), kind .. " with its time")
		w:advance(30)
		eq(r.W.net.chanNotice.name, kind, kind .. " is still there after leaving (a leave's own notice does not replace it)")
		T.clean(w)
	end
end)

test("channel words 265: routine notices and other channels' notices do not replace it; the owner's kind of notice too is kept", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	notice(r, "CHAT_MSG_CHANNEL_NOTICE", "THROTTLED")
	notice(r, "CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED")
	notice(r, "CHAT_MSG_CHANNEL_NOTICE_USER", "OWNER_CHANGED")
	notice(r, "CHAT_MSG_CHANNEL_NOTICE", "BANNED", "General")
	eq(r.W.net.chanNotice.name, "THROTTLED", "still the last word on our channel")
	notice(r, "CHAT_MSG_CHANNEL_NOTICE_USER", "PLAYER_KICKED")
	eq(r.W.net.chanNotice.name, "PLAYER_KICKED", "a notice about a player on our channel is kept")
	T.clean(w)
end)

test("channel words 265: the last channel send's answer is kept with its time, and nothing is saved", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	local kept = d.W.net.chanSend
	eq(kept and kept.result, "0", "a send the game took")
	ok(kept and kept.at > 0, "with its time")
	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		if client == d and chatType == "CHANNEL" then return 7 end
		return realSend(self, client, prefix, text, chatType, target)
	end
	w:advance(200)
	eq(d.W.net.chanSend.result, "7", "a refused send")
	eq(d.W.db.chanSend, nil, "not in saved data")
	eq(d.W.db.chanNotice, nil, "not in saved data")
	T.clean(w)
end)
