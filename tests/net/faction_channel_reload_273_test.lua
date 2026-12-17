-- 2.7.3: a joined faction channel is the one Wuber speaks on, also right after a /reload.
-- Seen live on 17 Dec 2026 (the maintainer's main window, 2.7.2): the chat list read 1.WuberRideH, 2.WuberNet, yet Wuber ran
-- on WuberNet. The Lab's log of that window: after every /reload Wuber's channel was "WuberNet" at index 2 ("NETWORK true"
-- on it) while WuberRideH sat at /1. Core starts W.CHANNEL as "WuberNet" (the 2.6.4 name); Net.Channels.sync moved it to
-- the faction's name only when the old name was NOT in the list, and after a /reload the game keeps the list, so the
-- bridge's WuberNet (Net.ChannelSlots) was still there and W.CHANNEL stayed on it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function describe(c)
	local parts = {}
	for _, ch in ipairs(c.player.channels) do parts[#parts + 1] = ch.index .. "." .. ch.name end
	return table.concat(parts, " ")
end

local function indexIn(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() then return ch.index end
	end
	return nil
end

-- The faction's first name (WuberRideH for a Horde character).
local function faction(c) return c.W.Mod("Net.Channels").Name(1) end

-- The window before the /reload: the game's channels, the faction's name and the bridge's WuberNet both joined.
local function bothJoined(w, c)
	c.env.JoinTemporaryChannel(faction(c))
	c.env.JoinTemporaryChannel("WuberNet")
	w:advance(2)
	ok(indexIn(c, faction(c)) ~= nil and indexIn(c, "WuberNet") ~= nil, "setup: both names joined (" .. describe(c) .. ")")
end

-- Wuber never speaks on WuberNet: right after the /reload and every half second for secs.
local function neverOnOld(w, c, secs, what)
	local bad
	local function look()
		if not bad and c.W.CHANNEL == "WuberNet" then bad = string.format("%s: W.CHANNEL is WuberNet at %.1f s (%s)", what, w.time, describe(c)) end
		local i, old = c.W.ChannelIndex(), indexIn(c, "WuberNet")
		if not bad and i and old and i == old then bad = string.format("%s: Wuber's channel number is WuberNet's /%d (%s)", what, old, describe(c)) end
	end
	look()
	local stop = w.time + secs
	while w.time < stop do
		w:advance(0.5)
		look()
	end
	ok(bad == nil, bad or what)
end

for _, who in ipairs({ "rider", "closed driver" }) do
	test("faction channel 273: after a /reload with WuberNet still listed, a " .. who .. " is on the faction's name, never on WuberNet", function()
		local w = slotWorld(2)
		local c = who == "rider" and T.rider(w, TESTCHAR) or T.driver(w, ANITA)
		w:advance(40)
		bothJoined(w, c)
		local c2 = w:reload(c)
		eq(c2.W.CHANNEL, faction(c2), "right after the /reload: the faction's name")
		neverOnOld(w, c2, 60, who .. " after the /reload")
		T.clean(w)
	end)
end

test("faction channel 273: a driver who opens after a /reload speaks on the faction's name while WuberNet is listed", function()
	local w = slotWorld(2)
	local d = T.driver(w, ANITA)
	w:advance(40)
	bothJoined(w, d)
	local d2 = w:reload(d)
	eq(d2.W.CHANNEL, faction(d2), "right after the /reload")
	T.goOnline(d2)
	neverOnOld(w, d2, 60, "open driver after the /reload")
	ok(d2.W.OnNetwork(), "on the network (" .. describe(d2) .. ")")
	eq(d2.W.ChannelIndex(), indexIn(d2, faction(d2)), "the number Wuber speaks on is the faction name's")
	T.clean(w)
end)

-- The same with the game's General and Trade lost from the saved list (the maintainer's window): only the two old test
-- channels at /7 and /8, ours brought back at /1 and /2 by the game. (Net.Base gives /1 and /2 back once, inside KEEP_FREE_WAIT.)
test("faction channel 273: the maintainer's list (no General, no Trade, WuberRideH /1, WuberNet /2): never on WuberNet after a /reload", function()
	local w = slotWorld(2)
	local c = T.driver(w, ANITA, { channels = 0 })
	w:advance(40)
	-- (as the game kept them through the /reload)
	c.player.channels = { { index = 1, name = faction(c) }, { index = 2, name = "WuberNet" }, { index = 7, name = "WuberSlotA" },
		{ index = 8, name = "WuberProbe8" } }
	for _, n in ipairs({ faction(c), "WuberNet" }) do w:setChannelOwner(n, nil) end -- (the channels exist: the reload's window is in them)
	w.leaveLag = 0.5 -- (as in the game: a leave shows a moment later, so Net.Base giving /1 and /2 back is not done yet)
	local c2 = w:reload(c)
	eq(c2.W.CHANNEL, faction(c2), "right after the /reload")
	neverOnOld(w, c2, 60, "after the /reload")
	T.clean(w)
end)
