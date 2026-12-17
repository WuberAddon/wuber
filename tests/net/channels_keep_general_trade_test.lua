-- 2.7.3: Wuber never holds /1 or /2 while the game's General and Trade are not in the list, and gives those numbers back.
-- Seen live on 17 Dec 2026 (the maintainer's main window, Thunder Bluff, 2.7.2): the chat list read 1.WuberRideH,
-- 2.WuberNet, 7.WuberSlotA, 8.WuberProbe8, with no General and no Trade at all, so no public chat and no "LF summon" line
-- reached the driver side. The game had dropped General and Trade from that character's saved channel list (a Lab probe
-- asked the game about them by their full names: tests/lab/lab265_chan_probe_test.lua), so they never came back at
-- login; the list then held only two old test channels at /7 and /8, which Net.Base read as "the game's list has come",
-- and Wuber's names took the lowest free numbers, /1 and /2.
-- In game (Lab notices, 13-16 Dec 2026) General is /1 and Trade /2 on every login, Trade kept there (SUSPENDED) outside
-- a city: a free /1 or /2 means one of them is missing, and that number is theirs.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function describe(c)
	local parts = {}
	for _, ch in ipairs(c.player.channels) do parts[#parts + 1] = ch.index .. "." .. ch.name end
	return table.concat(parts, " ")
end

local function ours(c)
	local B = c.W.Mod("Net.Base")
	local out = {}
	for _, ch in ipairs(c.player.channels) do
		if B.isOurChannel(ch.name) then out[#out + 1] = ch end
	end
	return out
end

-- No name of ours at /1 or /2.
local function keepsGameNumbers(c, what)
	for _, ch in ipairs(ours(c)) do
		ok(ch.index > 2, what .. ": " .. ch.name .. " holds /" .. ch.index .. " (" .. describe(c) .. ")")
	end
end

-- The maintainer's saved list on 17 Dec 2026: two old test channels, nothing of the game's.
local function leftovers(c)
	c.player.channels = { { index = 7, name = "WuberSlotA" }, { index = 8, name = "WuberProbe8" } }
end

test("keep general trade: a login whose game channels never come: no name of ours takes /1 or /2", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	leftovers(r)
	for _ = 1, 24 do
		w:advance(5)
		keepsGameNumbers(r, "rider, " .. w.time .. " s")
	end
	T.clean(w)
end)

test("keep general trade: a driver on shift whose game channels never come: neither LIVE nor NEXT takes /1 or /2", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { channels = 0 })
	leftovers(d)
	T.settle(w, 10)
	T.goOnline(d)
	for _ = 1, 24 do
		w:advance(5)
		keepsGameNumbers(d, "driver, " .. w.time .. " s")
	end
	T.clean(w)
end)

test("keep general trade: names of ours found at /1 and /2 are given back, and joined again after General and Trade", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	leftovers(r)
	-- (as the game brings back a session's own channels at login: ours first, at the lowest numbers)
	r.env.JoinTemporaryChannel(r.W.CHANNEL)
	r.env.JoinTemporaryChannel("WuberNet")
	ok(#ours(r) >= 1 and ours(r)[1].index == 1, "setup: a name of ours at /1 (" .. describe(r) .. ")")
	w:advance(30)
	keepsGameNumbers(r, "after 30 s")
	-- the player joins General and Trade again (or the game brings them back): they get /1 and /2
	eq(w:gameChannelArrives(r, "General", 1), 1, "General takes /1 again")
	eq(w:gameChannelArrives(r, "Trade", 2), 2, "Trade takes /2 again")
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(40)
	keepsGameNumbers(r, "after General and Trade")
	ok(r.W.OnNetwork(), "back on the network after them (" .. describe(r) .. ")")
	T.clean(w)
end)

test("keep general trade: an ordinary login is untouched: General /1, Trade /2, Wuber after the game's channels", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	local s = {}
	for _, ch in ipairs(r.player.channels) do s[ch.name:lower()] = ch.index end
	eq(s.general, 1, "General /1")
	eq(s.trade, 2, "Trade /2")
	ok(r.W.ChannelIndex() and r.W.ChannelIndex() > 4, "Wuber after the game's channels (" .. describe(r) .. ")")
	eq(r.leftChannels, nil, "nothing left")
	T.clean(w)
end)
