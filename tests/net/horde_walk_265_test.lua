-- Horde's silently killed first name (WuberRideH, once WuberNet) (the maintainer's in-game check, 13 Dec 2026, tests 9 and 9b): /join of it does
-- nothing at all. GetChannelName stays 0, a send to id 0 answers 7, and the game prints no notice. GetChannelList may
-- still list the name, or may not. The unit harness's w:disableChannel is the other kind (listed, deaf, NOT_ALLOWED_IN_CHANNEL),
-- so this file fakes the silent kind itself. Spec v4 B8 (the control steps on past a name that does not let her in; no sign within
-- 30 s of a loading screen) and B13 (riders hold the place their drivers name).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok = T.test, T.ok
local ANITA, BEA, TESTCHAR, BOB = T.ANITA, T.BEA, T.TESTCHAR, T.BOB

local EU = "CAMWOW EU5 Realm 5 PvE"

local function chan(c) return c.W.Mod("Net.Channels") end

-- The game of 13 Dec: a Horde join of the first name (WuberRideH) silently does nothing. listed: the name still shows in GetChannelList
-- with id 0 (as in test 9); else it is not listed at all.
local function silentKill(w, listed)
	local real = w.joinChannel
	function w.joinChannel(self, client, name)
		if type(name) == "string" and name:lower() == "wuberrideh" and (client.player.faction or "Horde") == "Horde" then
			client.joinCalls = (client.joinCalls or 0) + 1
			if listed then
				for _, c in ipairs(client.player.channels) do if c.name:lower() == "wuberrideh" then return end end
				local used = {}
				for _, c in ipairs(client.player.channels) do used[c.index] = true end
				local i = 1
				while used[i] do i = i + 1 end
				-- (pending for good: listed, but GetChannelName gives 0)
				table.insert(client.player.channels, { index = i, name = "WuberRideH", pending = true, deaf = true })
				table.sort(client.player.channels, function(a, b) return a.index < b.index end)
			end
			return
		end
		return real(self, client, name)
	end
end

local function speaking(c)
	return c.W.OnNetwork() and type(c.W.CHANNEL) == "string" and c.W.CHANNEL:lower() ~= "wuberrideh"
end

test("Horde: a first-name join that gives id 0 and no notice moves to the next name within 45 s, and riders follow", function()
	for _, case in ipairs({
		{ settle = 40, listed = false }, { settle = 40, listed = true },
		-- (the shift opened 3 s after login, inside the loading screen's quiet: the sign that is dropped there must be
		-- looked at again when the quiet ends, not at the next minute's join)
		{ settle = 3, listed = false }, { settle = 3, listed = true },
	}) do
		local tag = ("opened %d s after login, the first name %s"):format(case.settle, case.listed and "listed with id 0" or "not listed")
		local w = T.newWorld({ seed = 5 })
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		silentKill(w, case.listed)
		local d1 = T.driver(w, ANITA, { realm = EU })
		local d2 = T.driver(w, BEA, { realm = EU, spot = "Orgrimmar" })
		local r1 = T.rider(w, TESTCHAR, { realm = EU })
		local r2 = T.rider(w, BOB, { realm = EU })
		T.settle(w, case.settle)
		local t0 = w.time
		T.goOnline(d1)
		T.goOnline(d2)
		r1.W.UI.Show("home")
		r2.W.UI.Show("home")
		local dAt, rAt = {}, {}
		local asked = -1e9
		while w.time - t0 <= 240 do
			if w.time - asked >= 30 then
				asked = w.time
				for _, r in ipairs({ r1, r2 }) do if r.W.Ping then r.W.Ping() end end
			end
			for i, d in ipairs({ d1, d2 }) do if not dAt[i] and speaking(d) then dAt[i] = w.time - t0 end end
			for i, r in ipairs({ r1, r2 }) do if not rAt[i] and speaking(r) then rAt[i] = w.time - t0 end end
			w:advance(0.5)
		end
		for i, d in ipairs({ d1, d2 }) do
			ok(dAt[i] ~= nil and dAt[i] <= 45, tag .. ": driver " .. i .. " speaks on the next name within 45 s ("
				.. tostring(dAt[i]) .. " s; on " .. tostring(d.W.CHANNEL) .. ")")
			ok(d.W.CHANNEL == chan(d).Name(2), tag .. ": driver " .. i .. " is on name 2 (" .. tostring(d.W.CHANNEL) .. ")")
		end
		local driverAt = math.max(dAt[1] or 1e9, dAt[2] or 1e9)
		for i, r in ipairs({ r1, r2 }) do
			-- (a rider follows within one answer from her drivers: she asks every 30 s)
			ok(rAt[i] ~= nil and rAt[i] - driverAt <= 45, tag .. ": rider " .. i .. " follows within 45 s of her drivers ("
				.. tostring(rAt[i]) .. " s; drivers " .. tostring(driverAt) .. " s)")
			ok(r.W.CHANNEL == d1.W.CHANNEL and r.W.OnNetwork(), tag .. ": rider " .. i .. " is in her drivers' name at the end ("
				.. tostring(r.W.CHANNEL) .. ")")
		end
		T.clean(w)
	end
end)

-- (Gemini's review of 13 Dec, item 10b) A join that did not take is not the only sign the loading-screen quiet drops: the
-- game can take her send and echo nothing ("noecho"), refuse the send ("lost") or answer the join with its notice
-- ("refused"). Each is looked at again when the quiet ends, so a shift opened 3 s after login is on the next name too.
local function hordeClient(client) return (client.player.faction or "Horde") == "Horde" end

local KINDS = {
	-- the join takes, every send is taken and nothing ever comes back
	noecho = function(w)
		local real = w.joinChannel
		function w.joinChannel(self, client, name)
			real(self, client, name)
			if hordeClient(client) then
				for _, c in ipairs(client.player.channels) do if c.name:lower() == "wuberrideh" then c.deaf = true end end
			end
		end
	end,
	-- the join takes with no notice, every send there is answered 7
	lost = function(w)
		local realJoin, realOff, joining = w.joinChannel, w.channelDisabledFor, false
		function w.joinChannel(self, client, name)
			joining = true
			realJoin(self, client, name)
			joining = false
		end
		function w.channelDisabledFor(self, client, name)
			if not joining and tostring(name):lower() == "wuberrideh" and hordeClient(client) then return true end
			return realOff(self, client, name)
		end
	end,
	-- every join is answered NOT_ALLOWED_IN_CHANNEL, every send 7
	refused = function(w) w:disableChannel("WuberRideH", hordeClient) end,
}

local function cold(kind)
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	KINDS[kind](w)
	local d1 = T.driver(w, ANITA, { realm = EU })
	local d2 = T.driver(w, BEA, { realm = EU, spot = "Orgrimmar" })
	T.settle(w, 3)
	local t0 = w.time
	T.goOnline(d1)
	T.goOnline(d2)
	local dAt = {}
	while w.time - t0 <= 120 do
		for i, d in ipairs({ d1, d2 }) do if not dAt[i] and speaking(d) then dAt[i] = w.time - t0 end end
		w:advance(0.5)
	end
	for i, d in ipairs({ d1, d2 }) do
		ok(dAt[i] ~= nil and dAt[i] <= 45, kind .. ": driver " .. i .. " speaks on the next name within 45 s ("
			.. tostring(dAt[i]) .. " s; on " .. tostring(d.W.CHANNEL) .. ")")
		ok(d.W.CHANNEL == chan(d).Name(2), kind .. ": driver " .. i .. " is on name 2 (" .. tostring(d.W.CHANNEL) .. ")")
	end
	T.clean(w)
end

test("Horde: opened 3 s after login, the first name takes her messages and echoes nothing: on the next name within 45 s", function()
	cold("noecho")
end)

test("Horde: opened 3 s after login, the first name lets her join and refuses every send: on the next name within 45 s", function()
	cold("lost")
end)

test("Horde: opened 3 s after login, the first name refuses her join with a notice: on the next name within 45 s", function()
	cold("refused")
end)

test("Horde: a look left over from before a reset does nothing", function()
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	silentKill(w, false)
	local d = T.driver(w, ANITA, { realm = EU })
	T.settle(w, 3)
	T.goOnline(d)
	w:advance(5) -- (the failed join fell inside the quiet: a look is due)
	chan(d).reset()
	-- (a reset also ends the quiet: a later join that fails would be a sign and join on its own, so signs are silenced here)
	chan(d).sign = function() return false end
	-- (faction first: the slots' own tick joins a missing LIVE at once, a path of its own with the same reset: it is held back
	-- here so that only the old look can be what the count sees)
	d.W.Mod("Net.ChannelSlots").tick = function() end
	local base, looks = d.W.Mod("Net.Base"), 0
	local real = base.resetJoinTry
	base.resetJoinTry = function(...) looks = looks + 1 return real(...) end
	w:advance(35)
	ok(looks == 0, "nothing of the old look runs after a reset (" .. looks .. ")")
	T.clean(w)
end)
