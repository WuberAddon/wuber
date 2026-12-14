-- 2.6.5: a fresh rider with no names to whisper lists the open driver within the Lab bar's 60 s (its Auto test case
-- "A fresh rider with no names to whisper lists the driver"). As the Lab case does it: the rider has just found the
-- driver (the case before it), then forgets everything (saved drivers, channel names, the built-in names, founders,
-- community and Helper hints), her channel modules are reset, she leaves her Wuber names and opens the window.
-- 14 Dec 2026: after the faction-first network this took about 130 s: the driver had answered her cold ask a few seconds
-- before, so her new cold Qs fell inside K.COLD_RIDER_GAP and were dropped, and her next ask was K.COLD_COOL (120 s)
-- away. The driver now looks at such a Q again when the gap ends.
-- Seeds: WUBER_FRESH_SEEDS (default 1,2,3); run it with tests/lib's glibc random numbers too before a push.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local H = T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local FORGET = { "seenDrivers", "peers", "directory", "chanCycle", "favs", "rides" } -- (NetFull.lua's FORGET)
local BAR = 60 -- s (NetFull.lua's NO_SEED_WITHIN)

local function lists(r, name)
	local key = r.W.Key(name)
	return r.W.drivers[key] ~= nil and not r.W.IsHidden(key)
end

-- Seconds from the window opening until the fresh rider lists the driver (at most 300).
local function freshRider(seed, faction)
	local w = T.newWorld({ seed = seed, realm = H.FOUNDER_REALM })
	w.channelCycle, w.channelSlots = true, true
	local spot = faction == "Horde" and "Orgrimmar" or "Stormwind"
	local d = T.driver(w, ANITA, { faction = faction, spot = spot })
	local r = T.rider(w, TESTCHAR, { faction = faction, spot = spot, class = "PRIEST" })
	T.settle(w, 40)
	d.W.SetDriving(true)
	r.W.UI.Show("home")
	local t1 = w.time
	while not lists(r, ANITA) and w.time - t1 < 120 do w:advance(0.5) end
	ok(lists(r, ANITA), faction .. " seed " .. seed .. ": the case before (she finds the driver)")
	local C = r.W.Mod("Net.Channels")
	local function out()
		local list = { r.env.GetChannelList() }
		for i = 1, #list, 3 do
			local n = list[i + 1]
			if type(n) == "string" and C.isName(n) then r.env.LeaveChannelByName(n) end
		end
		for _, m in ipairs({ "Net.ChannelSlots", "Net.Channels" }) do
			local mod = r.W.Mod(m)
			if mod and mod.reset then mod.reset() end
		end
		r.W.drivers[r.W.Key(ANITA)] = nil
		if r.W.Fire then r.W.Fire("DRIVERS") end
	end
	pcall(r.W.UI.Toggle, false)
	for _, k in ipairs(FORGET) do
		r.W.db[k] = nil
		if k == "favs" or k == "rides" then r.W.db[k] = {} end
	end
	for rs in pairs(r.W.SEEDS or {}) do r.W.SEEDS[rs] = {} end
	r.W.SEED_FOUNDERS = {}
	r.W.CommunitySeeds = function() return {} end
	r.W.HelperChannelHint = nil
	out()
	w:advance(5)
	out() -- (again, as the Lab case does)
	local t0 = w.time
	r.W.UI.Show("home")
	while not lists(r, ANITA) and w.time - t0 < 300 do w:advance(0.5) end
	local took = w.time - t0
	T.clean(w)
	return took
end

test("fresh rider 2.6.5: with no names to whisper she lists the open driver within 60 s on both factions", function()
	local seeds = os.getenv("WUBER_FRESH_SEEDS") or "1,2,3"
	for _, faction in ipairs({ "Alliance", "Horde" }) do
		for s in seeds:gmatch("%d+") do
			local took = freshRider(tonumber(s), faction)
			ok(took < BAR, ("%s seed %s: listed after %.1f s (bar %d s)"):format(faction, s, took, BAR))
		end
	end
end)

test("fresh rider 2.6.5: a cold Q inside the rider gap is answered once the gap ends, once, and never after a reset", function()
	local w = T.newWorld({ seed = 1 })
	w.channelCycle, w.channelSlots = true, true
	local d = T.driver(w, ANITA, { faction = "Alliance", spot = "Stormwind" })
	T.settle(w, 40)
	d.W.SetDriving(true)
	w:advance(5)
	local S = d.W.Mod("Net.ChannelSlots")
	local gap = S.K.COLD_RIDER_GAP
	local answers = {}
	local B = d.W.Mod("Net.Beacons")
	local real = B.heardWhisperPing
	B.heardWhisperPing = function(addr, key, a, f)
		if type(f) == "table" and f.cold then answers[#answers + 1] = { id = f.cold, at = w.time } end
		return real(addr, key, a, f)
	end
	local chanName = d.W.CHANNEL
	-- (fields as Net.Inbox hands them: f[7] the version, f[8] the id)
	local function fields(id)
		local f = {}
		for i = 1, 6 do f[i] = "" end
		f[1], f[7], f[8] = "1", "2.6.5", id
		return f
	end
	S.coldHeard("Rider-One", "rider one", fields("aaaa"), chanName)
	w:advance(5)
	eq(#answers, 1, "her first cold ask is answered")
	S.coldHeard("Rider-One", "rider one", fields("bbbb"), chanName)
	S.coldHeard("Rider-One", "rider one", fields("bbbb"), chanName) -- (her second try: the same id)
	S.coldHeard("Rider-One", "rider one", fields("cccc"), chanName) -- (and another id: still one)
	w:advance(1)
	eq(#answers, 1, "no second answer inside the gap")
	w:advance(gap)
	eq(#answers, 2, "one answer once the gap ends")
	eq(answers[2].id, "bbbb", "to the Q heard first")
	ok(answers[2].at - answers[1].at <= gap + 1.5, "at the gap's end: " .. (answers[2].at - answers[1].at) .. " s")
	w:advance(60)
	eq(#answers, 2, "nothing more")
	-- a reset drops a Q waiting for the gap
	S.coldHeard("Rider-One", "rider one", fields("dddd"), chanName)
	w:advance(5)
	eq(#answers, 3, "her next ask after the gap is answered as usual")
	S.coldHeard("Rider-One", "rider one", fields("eeee"), chanName)
	local n = #answers
	S.reset()
	w:advance(gap + 5)
	eq(#answers, n, "a reset drops the waiting Q")
	T.clean(w)
end)
