-- "Can riders see you?" (plan section 3): Net.Inbox stamps W.net.riderAskAt when another player's Q (on the
-- channel or whispered) or an R reaches this driver; the driver's own echo does not. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(30)
	d.W.net.riderAskAt = nil
	return w, d, d.W
end

local Q = "Q~1~~~"

test("rider ask: a rider's channel Q is stamped", function()
	local w, d, W = world()
	d:fire("CHAT_MSG_ADDON", W.PREFIX, Q, "CHANNEL", "Dan Rider", nil, nil, W.ChannelIndex(), "WuberRideH") -- (a faction channel: WuberNet is no proof)
	ok(W.net.riderAskAt ~= nil, "stamped")
	T.clean(w)
end)

test("rider ask: a whispered Q from another player is stamped", function()
	local w, d, W = world()
	d:fire("CHAT_MSG_ADDON", W.PREFIX, Q, "WHISPER", "Dan Rider")
	ok(W.net.riderAskAt ~= nil, "stamped")
	T.clean(w)
end)

test("rider ask: the driver's own echo of its own message is not a rider asking", function()
	local w, d, W = world()
	d:fire("CHAT_MSG_ADDON", W.PREFIX, Q, "CHANNEL", d.player.name, nil, nil, W.ChannelIndex(), W.CHANNEL)
	eq(W.net.riderAskAt, nil, "not stamped")
	T.clean(w)
end)

test("rider ask: an R (a request) is stamped", function()
	local w, d, W = world()
	d:fire("CHAT_MSG_ADDON", W.PREFIX, "R~1~Orgrimmar~1~~~", "WHISPER", "Dan Rider")
	ok(W.net.riderAskAt ~= nil, "stamped")
	T.clean(w)
end)

test("rider ask: a D from another driver is not a rider asking", function()
	local w, d, W = world()
	d:fire("CHAT_MSG_ADDON", W.PREFIX, "D~1~Orgrimmar~85~500~500~5000~~open~1~2~H~2.6.1~~1~Realm~1", "CHANNEL", "Bob Helper", nil, nil, W.ChannelIndex(), W.CHANNEL)
	eq(W.net.riderAskAt, nil, "not stamped")
	T.clean(w)
end)
