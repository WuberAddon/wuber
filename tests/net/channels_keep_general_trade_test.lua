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

-- (PR review, 17 Dec 2026) The wait for General and Trade is bounded (Net.Base KEEP_FREE_WAIT, 75 s): inside it no name
-- of ours takes /1 or /2; after it a player who left them on purpose is not cut off from the network.
local WAIT = 60 -- s of the session that are surely inside the wait

test("keep general trade: a login whose game channels have not come: no name of ours takes /1 or /2 during the wait", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	leftovers(r)
	for _ = 1, WAIT / 5 do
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
	for _ = 1, (WAIT - 10) / 5 do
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


-- 2.7.3 (job of 17 Dec 2026, the maintainer's second report): Services was lost too. Every channel of the game's the player
-- has (General, Trade, Services, LocalDefense, LookingForGroup) keeps its place in the list through Wuber's joins, its
-- moves (keepAfterGame: C_ChatInfo.SwapChatChannelsByChannelIndex swaps two numbers, it never takes a channel out) and
-- its leaves (Net.Base.leaveOurs: Wuber's own names only).
local FIVE = { "General", "Trade", "LocalDefense", "LookingForGroup", "Services" }

local function gameNames(c)
	local s = {}
	for _, ch in ipairs(c.player.channels) do
		for _, g in ipairs(FIVE) do if ch.name == g then s[g] = ch.index end end
	end
	return s
end

local function allFive(c, what)
	local s = gameNames(c)
	for _, g in ipairs(FIVE) do ok(s[g] ~= nil, what .. ": " .. g .. " is still in the list (" .. describe(c) .. ")") end
	return s
end

-- Every LeaveChannelByName Wuber makes, by name.
local function spyLeaves(c)
	local names = {}
	local orig = c.env.LeaveChannelByName
	c.env.LeaveChannelByName = function(n, ...)
		names[#names + 1] = tostring(n)
		return orig(n, ...)
	end
	return names
end

local function onlyOurs(names, what)
	for _, n in ipairs(names) do
		ok(n:lower():find("^wuber") ~= nil, what .. ": Wuber left " .. n)
	end
end

local function fiveAtLogin(c)
	c.player.channels = {}
	for i, g in ipairs(FIVE) do c.player.channels[i] = { index = i, name = g } end
end

for _, who in ipairs({ "rider", "driver on shift" }) do
	test("keep general trade: Services and the other four game channels keep their numbers through a " .. who .. "'s session and a /reload", function()
		local w = T.newWorld({ seed = 3 })
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		-- (channels = 0: the fake's own login list does not come; the five are the list, as the game brings them back)
		local c = who == "rider" and T.rider(w, TESTCHAR, { channels = 0 }) or T.driver(w, ANITA, { channels = 0 })
		fiveAtLogin(c)
		local left = spyLeaves(c)
		if who ~= "rider" then T.settle(w, 10); T.goOnline(c) else c.W.UI.Show("home") end
		for _ = 1, 12 do
			w:advance(5)
			local s = allFive(c, who .. ", " .. w.time .. " s")
			for i, g in ipairs(FIVE) do eq(s[g], i, g .. " keeps /" .. i) end
		end
		ok(c.W.OnNetwork(), who .. " is on the network (" .. describe(c) .. ")")
		ok((c.W.ChannelIndex() or 0) > 5, "Wuber after the five (" .. describe(c) .. ")")
		onlyOurs(left, who)
		local c2 = w:reload(c)
		local left2 = spyLeaves(c2)
		for _ = 1, 12 do
			w:advance(5)
			local s = allFive(c2, who .. " after the /reload, " .. w.time .. " s")
			for i, g in ipairs(FIVE) do eq(s[g], i, g .. " keeps /" .. i .. " after the /reload") end
		end
		onlyOurs(left2, who .. " after the /reload")
		T.clean(w)
	end)
end

test("keep general trade: Services, LocalDefense and LookingForGroup arriving above Wuber are moved before it, none is lost", function()
	local w = T.newWorld({ seed = 3 })
	local r = T.rider(w, TESTCHAR, { channels = 2 }) -- (General /1, Trade /2 only at first)
	local left = spyLeaves(r)
	w:advance(30)
	ok(r.W.OnNetwork(), "on the network with General and Trade in (" .. describe(r) .. ")")
	for _, g in ipairs({ "LocalDefense", "LookingForGroup", "Services" }) do
		w:gameChannelArrives(r, g)
		w:advance(12)
	end
	local s = allFive(r, "after the late three")
	local top = 0
	for _, i in pairs(s) do if i > top then top = i end end
	ok((r.W.ChannelIndex() or 0) > top, "Wuber after every game channel (" .. describe(r) .. ")")
	eq(s.General, 1, "General /1")
	eq(s.Trade, 2, "Trade /2")
	ok((r.chanSwaps or 0) > 0, "Wuber moved its channel by swapping numbers")
	onlyOurs(left, "late game channels")
	T.clean(w)
end)

test("keep general trade: Net.Base.leaveOurs refuses every name of the game's or the player's, sends Wuber's own", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(30)
	local B = r.W.Mod("Net.Base")
	local left = spyLeaves(r)
	for _, n in ipairs({ "General", "General - Thunder Bluff", "Trade", "Trade - City", "Trade (Services) - City", "Services",
		"Services - City", "LocalDefense - Thunder Bluff", "LookingForGroup", "WorldDefense", "1. General", "2. Trade - City",
		"world", "MyGuildChat", "zzSlot1", "Wuber", "WuberSlotA", "WuberProbe8", "", "   " }) do
		eq(B.leaveOurs(n), false, "refused: '" .. n .. "'")
	end
	eq(B.leaveOurs(nil), false, "refused: nil")
	eq(#left, 0, "no LeaveChannelByName for any of them")
	ok((r.W.net.leaveRefused or 0) >= 18, "counted (" .. tostring(r.W.net.leaveRefused) .. ")")
	eq(B.leaveOurs("WuberNet"), true, "WuberNet: sent")
	eq(B.leaveOurs(r.W.Mod("Net.Channels").Name(1)), true, "the faction's first name: sent")
	eq(B.leaveOurs(r.W.Mod("Net.Channels").Name(3, "A")), true, "the other faction's third name: sent")
	eq(#left, 3, "three leaves sent")
	T.clean(w)
end)

test("keep general trade: Net.Base.leaveOurs is the only LeaveChannelByName call in Wuber", function()
	local toc = assert(io.open("Wuber/Wuber.toc", "r"))
	local calls = {}
	for line in toc:lines() do
		local f = line:match("^%s*([%w_/\\%.]+%.lua)%s*$")
		if f then
			local h = io.open("Wuber/" .. f:gsub("\\", "/"), "r")
			if h then
				local src = h:read("*a")
				h:close()
				-- (a call: pcall(LeaveChannelByName, ...) or LeaveChannelByName(...); a type() look is no call)
				for call in src:gmatch("pcall%(%s*LeaveChannelByName%s*,") do calls[#calls + 1] = f .. ": " .. call end
				for call in src:gmatch("[^%w_]LeaveChannelByName%s*%(") do calls[#calls + 1] = f .. ": " .. call end
			end
		end
	end
	toc:close()
	eq(#calls, 1, "one call site: " .. table.concat(calls, "; "))
	ok(calls[1] and calls[1]:find("^Net[/\\]Base%.lua") ~= nil, "in Net/Base.lua (" .. tostring(calls[1]) .. ")")
end)


-- PR review, 17 Dec 2026: many players /leave General or Trade on purpose. A wait for /1 and /2 with no end kept those
-- players off every channel of Wuber's for good (as a driver never found by riders, as a rider never hearing channel
-- drivers), and a give-back without a limit would leave and rejoin /1 every 10 s. The wait is bounded and the give-back
-- happens at most once per name a session.
local JOINED_BY = 95 -- s after login: the wait (75 s) and one join try (every 10 s)

-- Every leave of a name of ours, counted through the fake's LeaveChannelByName.
local function countLeaves(c)
	local n = { count = 0 }
	local orig = c.env.LeaveChannelByName
	c.env.LeaveChannelByName = function(name, ...)
		n.count = n.count + 1
		return orig(name, ...)
	end
	return n
end

-- Ten minutes on the network with no leave and no second join.
local function staysTenMinutes(w, c, leaves, what)
	local joins = c.W.net.joins or 0
	local before = leaves.count
	for _ = 1, 60 do
		w:advance(10)
		ok(c.W.OnNetwork(), what .. ": still on the network at " .. w.time .. " s (" .. describe(c) .. ")")
	end
	eq(leaves.count, before, what .. ": no leave in ten minutes")
	eq(c.W.net.joins or 0, joins, what .. ": no second join in ten minutes")
end

local LEFT = {
	{ "left General and Trade, two old channels kept", function(c) leftovers(c) end },
	{ "left every channel", function(c) c.player.channels = {} end },
	{ "left only Trade, outside a city", function(c)
		c.player.channels = { { index = 1, name = "General" }, { index = 3, name = "LocalDefense" } }
	end },
}

for _, case in ipairs(LEFT) do
	for _, who in ipairs({ "rider", "driver on shift" }) do
		test("keep general trade: a " .. who .. " who " .. case[1] .. " joins within ~90 s and stays with no churn", function()
			local w = T.newWorld()
			local c = who == "rider" and T.rider(w, TESTCHAR, { channels = 0 }) or T.driver(w, ANITA, { channels = 0 })
			case[2](c)
			local leaves = countLeaves(c)
			if who ~= "rider" then T.settle(w, 10); T.goOnline(c) end
			local t0 = w.time
			while w.time - t0 < JOINED_BY and not c.W.OnNetwork() do w:advance(5) end
			ok(c.W.OnNetwork(), who .. " on the network by " .. JOINED_BY .. " s (" .. describe(c) .. ")")
			eq(leaves.count, 0, "no leave on the way in")
			staysTenMinutes(w, c, leaves, who)
			T.clean(w)
		end)
	end
end

test("keep general trade: a /reload of a player who left General and Trade gives /1 back at most once, then stays", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	leftovers(r)
	-- (as the game brings back a session's own channels: ours at the lowest free numbers)
	r.env.JoinTemporaryChannel(r.W.CHANNEL)
	ok(ours(r)[1] and ours(r)[1].index == 1, "setup: ours at /1 (" .. describe(r) .. ")")
	local leaves = countLeaves(r)
	local t0 = w.time
	while w.time - t0 < JOINED_BY + 10 and not (w.time - t0 > 80 and r.W.OnNetwork()) do w:advance(5) end
	ok(r.W.OnNetwork(), "on the network after the wait (" .. describe(r) .. ")")
	ok(leaves.count <= 1, "at most one give-back (" .. leaves.count .. ")")
	staysTenMinutes(w, r, leaves, "after the give-back")
	ok((r.W.net.gaveBack or 0) <= 1, "gaveBack counted at most once (" .. tostring(r.W.net.gaveBack) .. ")")
	T.clean(w)
end)

test("keep general trade: General and Trade arriving inside the wait still get /1 and /2, Wuber lands after them", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	leftovers(r)
	w:advance(25)
	keepsGameNumbers(r, "before General")
	eq(w:gameChannelArrives(r, "General", 1), 1, "General takes /1")
	w:advance(20)
	keepsGameNumbers(r, "before Trade")
	eq(w:gameChannelArrives(r, "Trade", 2), 2, "Trade takes /2")
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(40)
	keepsGameNumbers(r, "after General and Trade")
	ok(r.W.OnNetwork(), "on the network (" .. describe(r) .. ")")
	local s = {}
	for _, ch in ipairs(r.player.channels) do s[ch.name:lower()] = ch.index end
	eq(s.general, 1, "General /1")
	eq(s.trade, 2, "Trade /2")
	ok((r.W.ChannelIndex() or 0) > 2, "Wuber after them (" .. describe(r) .. ")")
	T.clean(w)
end)
