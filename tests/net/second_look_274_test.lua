-- 2.7.4 second look: a player who is worse off than on 2.7.3.
-- 2.7.3 (Net.Base, KEEP_FREE_WAIT) gives /1 and /2 back to General and Trade: for the first 75 s of a session a name of
-- Wuber's found there is left once, and no join goes into them. A /reload loads Net.Base again, so the session (and the
-- once-per-name memory) starts again. A player who left General and Trade on purpose (or logged in where the game lists
-- neither) has Wuber's channel at /1 after the first wait: every /reload then leaves it and stays off the network for
-- the whole wait again. On 2.7.3 the channel stayed through the /reload.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function describe(c)
	local parts = {}
	for _, ch in ipairs(c.player.channels) do parts[#parts + 1] = ch.index .. "." .. ch.name end
	return table.concat(parts, " ")
end

local function countLeaves(c)
	local n = { count = 0, names = {} }
	local orig = c.env.LeaveChannelByName
	c.env.LeaveChannelByName = function(name, ...)
		n.count = n.count + 1
		n.names[#n.names + 1] = tostring(name)
		return orig(name, ...)
	end
	return n
end

for _, who in ipairs({ "rider", "driver on shift" }) do
	test("second look 274: a " .. who .. " who left General and Trade stays on the network through a /reload", function()
		local w = T.newWorld()
		local c = who == "rider" and T.rider(w, TESTCHAR, { channels = 0 }) or T.driver(w, ANITA, { channels = 0 })
		c.player.channels = {} -- (left every channel of the game's on purpose)
		if who ~= "rider" then T.settle(w, 10); T.goOnline(c) end
		local t0 = w.time
		while w.time - t0 < 95 and not c.W.OnNetwork() do w:advance(5) end
		ok(c.W.OnNetwork(), "setup: on the network after the first wait (" .. describe(c) .. ")")
		ok((c.W.ChannelIndex() or 99) <= 2, "setup: Wuber's channel holds /1 or /2 (" .. describe(c) .. ")")
		w:advance(120)
		ok(c.W.OnNetwork(), "setup: still on the network before the /reload")
		local c2 = w:reload(c)
		local leaves = countLeaves(c2)
		local off = 0
		for _ = 1, 18 do
			w:advance(5)
			if not c2.W.OnNetwork() then off = off + 5 end
		end
		eq(leaves.count, 0, who .. ": no leave after the /reload (left: " .. table.concat(leaves.names, ", ") .. "; " .. describe(c2) .. ")")
		ok(off <= 10, who .. ": off the network " .. off .. " s of the 90 s after the /reload (2.7.3: 0 s)")
		T.clean(w)
	end)
end

-- (fix) A /reload inside the login's wait: a name of ours already on /1 is not left, and the wait keeps the login's clock
-- (a player who left General and Trade is on the network by ~95 s after the login, not 75 s after the /reload).
test("second look 274: a name of ours on /1 at a /reload inside the wait, no General or Trade: not left", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	r.player.channels = {}
	w:advance(20)
	r.env.JoinTemporaryChannel(r.W.Mod("Net.Channels").Name(1)) -- (the player, or the game, put the faction's name on /1)
	local B = r.W.Mod("Net.Base")
	local low
	for _, ch in ipairs(r.player.channels) do if B.isOurChannel(ch.name) then low = math.min(low or 99, ch.index) end end
	ok((low or 99) <= 2, "setup: a name of ours on /1 or /2 (" .. describe(r) .. ")")
	local r2 = w:reload(r)
	local leaves = countLeaves(r2)
	for _ = 1, 24 do w:advance(5) end
	eq(leaves.count, 0, "no leave after the /reload (left: " .. table.concat(leaves.names, ", ") .. "; " .. describe(r2) .. ")")
	ok(r2.W.OnNetwork(), "on the network (" .. describe(r2) .. ")")
	T.clean(w)
end)

test("second look 274: a /reload inside the wait keeps the login's clock: joined by ~95 s after the login", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	-- (two old channels of the player's, none of the game's: only the wait for /1 and /2 holds the join)
	r.player.channels = { { index = 7, name = "WuberSlotA" }, { index = 8, name = "WuberProbe8" } }
	local t0 = w.time
	w:advance(40)
	ok(not r.W.OnNetwork(), "setup: still waiting at 40 s (" .. describe(r) .. ")")
	local r2 = w:reload(r)
	while w.time - t0 < 95 and not r2.W.OnNetwork() do w:advance(5) end
	ok(r2.W.OnNetwork(), "on the network by 95 s after the login (" .. (w.time - t0) .. " s; " .. describe(r2) .. ")")
	T.clean(w)
end)

-- (stream night, 17 Dec 2026) What a /reload finds in the list decides.
local OLD2 = { { index = 7, name = "WuberSlotA" }, { index = 8, name = "WuberProbe8" } }
local function setList(c, first)
	c.player.channels = {}
	for i, n in ipairs(first or {}) do c.player.channels[i] = { index = i, name = n } end
	for _, ch in ipairs(OLD2) do c.player.channels[#c.player.channels + 1] = { index = ch.index, name = ch.name } end
end
local function oursLow(c)
	local B = c.W.Mod("Net.Base")
	for _, ch in ipairs(c.player.channels) do
		if ch.index <= 2 and B.isOurChannel(ch.name) then return ch.name .. " holds /" .. ch.index end
	end
	return nil
end

test("second look 274: a /reload long after the wait whose list lost Wuber's names: a join waits again, /1 and /2 stay free", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	setList(r)
	w:advance(200)
	ok(r.W.OnNetwork(), "setup: on the network after the first wait (" .. describe(r) .. ")")
	setList(r) -- (wiped: no name of ours, none of the game's)
	local r2 = w:reload(r)
	local t0 = w.time
	for _ = 1, 12 do
		w:advance(5)
		eq(oursLow(r2), nil, (w.time - t0) .. " s after the /reload (" .. describe(r2) .. ")")
	end
	while w.time - t0 < 95 and not r2.W.OnNetwork() do w:advance(5) end
	ok(r2.W.OnNetwork(), "the wait is bounded: on the network by 95 s (" .. describe(r2) .. ")")
	T.clean(w)
end)

test("second look 274: a /reload whose list shows only after 3 s keeps Wuber's name on /1", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	r.player.channels = {}
	w:advance(200)
	ok(r.W.OnNetwork(), "setup: on the network (" .. describe(r) .. ")")
	local name = r.W.CHANNEL
	r.player.channels = {} -- (not readable yet at the reload's first screen)
	local r2 = w:reload(r)
	local leaves = countLeaves(r2)
	w:advance(3)
	r2.env.JoinTemporaryChannel(name)
	w:advance(90)
	eq(leaves.count, 0, "no leave (left: " .. table.concat(leaves.names, ", ") .. "; " .. describe(r2) .. ")")
	ok(r2.W.OnNetwork(), "on the network (" .. describe(r2) .. ")")
	T.clean(w)
end)

test("second look 274: a list that lost the game's channels gives /1 back at one /reload a login, not at the next", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	setList(r)
	w:advance(200)
	ok(oursLow(r) ~= nil, "setup: ours on /1 after the first wait (" .. describe(r) .. ")")
	local r2 = w:reload(r)
	w:advance(20)
	eq(oursLow(r2), nil, "given back after the first /reload (" .. describe(r2) .. ")")
	w:advance(90)
	ok(r2.W.OnNetwork(), "back on the network after the wait (" .. describe(r2) .. ")")
	for i = 2, 3 do
		r2 = w:reload(r2)
		local leaves = countLeaves(r2)
		for _ = 1, 18 do
			w:advance(5)
			ok(r2.W.OnNetwork(), "/reload " .. i .. ": on the network (" .. describe(r2) .. ")")
		end
		eq(leaves.count, 0, "/reload " .. i .. ": no leave (" .. table.concat(leaves.names, ", ") .. ")")
	end
	T.clean(w)
end)
