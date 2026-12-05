-- 2.6.0: Wuber's hidden channel never takes a number below the game's own channels. A player wrote (CurseForge,
-- 5 Dec 2026): "it always trys to take over the /1 channel slot so my trade and general slide down to /2 and /3".
-- The cause: a fresh login has no channel at all for a while (REC login.channels.fresh: about 3 s after
-- PLAYER_ENTERING_WORLD on our PCs), and Wuber joined after 10 s whatever happened, so a slow loading screen let it
-- take /1. The game channels that come later (Trade on entering a city, everything after a disconnect) took the
-- numbers after it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GAME = { general = true, trade = true, localdefense = true, lookingforgroup = true }

local function slots(c)
	local out = {}
	for _, ch in ipairs(c.player.channels) do out[ch.name:lower()] = ch.index end
	return out
end

local function describe(c)
	local parts = {}
	for _, ch in ipairs(c.player.channels) do parts[#parts + 1] = ch.index .. "." .. ch.name end
	return table.concat(parts, " ")
end

-- Wuber's channel is joined and comes after every game channel in the list.
local function afterGame(c, what)
	local s = slots(c)
	ok(s.wubernet, what .. ": Wuber's channel joined (" .. describe(c) .. ")")
	for name, index in pairs(s) do
		if GAME[name] then ok(index < (s.wubernet or 0), what .. ": " .. name .. " /" .. index .. " before WuberNet (" .. describe(c) .. ")") end
	end
end

test("look260 channel slot: the fake game gives a game channel whose number is taken the lowest free one", function()
	local w = T.newWorld({ loginDelay = 3 })
	local r = T.rider(w, T.TESTCHAR)
	r.player.channels[1] = { index = 1, name = "Other" } -- someone took /1 before the game's channels came
	w:advance(4)
	local s = slots(r)
	eq(s.other, 1, "the early channel keeps /1")
	eq(s.general, 2, "General slides to /2")
	eq(s.trade, 3, "Trade to /3")
	T.clean(w)
end)

test("look260 channel slot: an ordinary login: General /1, Trade /2, Wuber after the game's channels, nothing swapped", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(30)
	local s = slots(r)
	eq(s.general, 1, "General /1")
	eq(s.trade, 2, "Trade /2")
	eq(s.wubernet, 6, "Wuber's channel /6")
	eq(r.chanSwaps, nil, "no channel moved")
	T.clean(w)
end)

test("look260 channel slot: a slow login where the game's channels come 15 s after the loading screen", function()
	local w = T.newWorld({ loginDelay = 15 })
	local r = T.rider(w, T.TESTCHAR)
	w:advance(12)
	eq(r.W.ChannelIndex(), nil, "not joined before the game's channels are in")
	w:advance(40)
	local s = slots(r)
	eq(s.general, 1, "General keeps /1")
	eq(s.trade, 2, "Trade keeps /2")
	afterGame(r, "slow login")
	T.clean(w)
end)

test("look260 channel slot: a very slow login (no game channel for a minute) still joins, then moves after them", function()
	local w = T.newWorld({ loginDelay = 90 })
	local r = T.rider(w, T.TESTCHAR)
	w:advance(30)
	eq(r.W.ChannelIndex(), nil, "still waiting at 30 s")
	w:advance(45)
	ok(r.W.ChannelIndex(), "joined after the long fallback")
	w:advance(40)
	local s = slots(r)
	eq(s.general, 1, "General back at /1")
	eq(s.trade, 2, "Trade back at /2")
	afterGame(r, "very slow login")
	T.clean(w)
end)

test("look260 channel slot: in a city, Trade comes in after Wuber joined and Wuber moves after it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { channels = 1 }) -- only General at login
	w:advance(20)
	eq(slots(r).wubernet, 2, "setup: Wuber's channel at /2 behind General")
	w:gameChannelArrives(r, "Trade", 2)
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(15)
	local s = slots(r)
	eq(s.general, 1, "General /1")
	eq(s.trade, 2, "Trade gets /2")
	eq(s.wubernet, 3, "Wuber's channel /3")
	ok(r.W.OnNetwork(), "still on the network")
	T.clean(w)
end)

test("look260 channel slot: after every channel drops, Wuber does not rejoin ahead of the game's", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(30)
	eq(slots(r).wubernet, 6, "setup: /6")
	w:dropAllChannels(r)
	w:advance(25) -- the every-10-s check comes twice while the list is empty
	eq(r.W.ChannelIndex(), nil, "no rejoin into an empty list")
	for i, n in ipairs({ "General", "Trade", "LocalDefense", "LookingForGroup", "Custom5" }) do w:gameChannelArrives(r, n, i) end
	w:advance(30)
	local s = slots(r)
	eq(s.general, 1, "General /1")
	eq(s.trade, 2, "Trade /2")
	eq(s.wubernet, 6, "Wuber's channel /6 again")
	T.clean(w)
end)

test("look260 channel slot: the player's own channel joined after Wuber's is never moved", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(30)
	r.env.JoinTemporaryChannel("MyGuildChat")
	w:advance(30)
	local s = slots(r)
	eq(s.wubernet, 6, "Wuber's channel stays /6")
	eq(s.myguildchat, 7, "the player's channel stays /7")
	eq(r.chanSwaps, nil, "nothing swapped")
	T.clean(w)
end)

test("look260 channel slot: the player's channel between Wuber's and a later Trade moves down one place with Trade", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { channels = 1 }) -- only General at login
	w:advance(20)
	eq(slots(r).wubernet, 2, "setup: Wuber's channel at /2 behind General")
	r.env.JoinTemporaryChannel("MyGuildChat")
	w:advance(5)
	eq(slots(r).myguildchat, 3, "setup: the player's channel at /3")
	eq(w:gameChannelArrives(r, "Trade", 2), 4, "setup: Trade takes the lowest free number, /4")
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(15)
	local s = slots(r)
	eq(s.general, 1, "General /1")
	eq(s.myguildchat, 2, "the player's channel one place lower, /2 (where it would be without Wuber)")
	eq(s.trade, 3, "Trade one place lower, /3")
	eq(s.wubernet, 4, "Wuber's channel last, /4")
	ok(r.W.OnNetwork(), "still on the network")
	T.clean(w)
end)

-- (Leaving and joining again is not built: a join takes the lowest free number, the same hole.)
test("look260 channel slot: with no swap on the client, nothing is moved or left and Wuber stays on the network", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { channels = 1 })
	r.env.C_ChatInfo.SwapChatChannelsByChannelIndex = nil
	w:advance(20)
	eq(slots(r).wubernet, 2, "setup: /2")
	eq(w:gameChannelArrives(r, "Trade", 2), 3, "setup: Trade takes the lowest free number")
	w:advance(30)
	local s = slots(r)
	eq(s.general, 1, "General /1")
	eq(s.trade, 3, "Trade left where the game put it")
	eq(s.wubernet, 2, "Wuber's channel not left")
	eq(r.leftChannels, nil, "no channel left")
	ok(r.W.OnNetwork(), "on the network")
	T.clean(w)
end)

-- The zone handler was put in for the channel number only: the community check stays on CHANNEL_UI_UPDATE, as before.
test("look260 channel slot: CHANNEL_UI_UPDATE still runs the community check for a member past the start time; a new zone does not", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(30)
	local comm, n = r.W.community, 0
	r.W.CommunityCheck = function() n = n + 1 end
	comm.state, comm.startAt = "member", r.W.Mod("Net.Base").now() - 1
	r:fire("CHANNEL_UI_UPDATE")
	eq(n, 1, "CHANNEL_UI_UPDATE ran the community check")
	r:fire("ZONE_CHANGED_NEW_AREA")
	eq(n, 1, "ZONE_CHANGED_NEW_AREA did not")
	comm.startAt = r.W.Mod("Net.Base").now() + 100
	r:fire("CHANNEL_UI_UPDATE")
	eq(n, 1, "not before the start time")
	T.clean(w)
end)
