-- 2.6.6: a rider's own question gets a full answer. In the 2.6.5 game test the driver had whispered the rider its D 13 s
-- before she asked again with nothing saved; the no-repeat rule (15 s) left her the table alone, which lists no driver,
-- and her next ask was 120 s away. Unasked repeats keep the 15 s rule.
-- Seeds: WUBER_ASKED_SEEDS (default 1,2,3).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local H = T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local FORGET = { "seenDrivers", "peers", "directory", "chanCycle", "favs", "rides" } -- (NetFull.lua's FORGET)

local function lists(r)
	local key = r.W.Key(ANITA)
	return r.W.drivers[key] ~= nil and not r.W.IsHidden(key)
end

-- The driver whispers her D (a plain question from the rider, answered). The rider forgets everything, leaves her Wuber
-- names and opens the window ago s after that question (5 or more). Seconds from then until she lists the driver.
local function forgetful(seed, faction, ago)
	local w = T.newWorld({ seed = seed, realm = H.FOUNDER_REALM })
	w.channelCycle, w.channelSlots = true, true
	local spot = faction == "Horde" and "Orgrimmar" or "Stormwind"
	local d = T.driver(w, ANITA, { faction = faction, spot = spot })
	local r = T.rider(w, TESTCHAR, { faction = faction, spot = spot, class = "PRIEST" })
	T.settle(w, 40)
	d.W.SetDriving(true)
	r.W.UI.Show("home")
	w:advance(120)
	ok(lists(r), faction .. " seed " .. seed .. ": she finds the driver first")
	pcall(r.W.UI.Toggle, false)
	-- (her question as her own client words it: one with no version would read as a 2.6.4 client and start the bridge)
	r.W.SendTo(ANITA, "Q", unpack(r.W.Mod("Net.Beacons").qArgs("")))
	w:advance(ago - 5)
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
	out()
	local t0 = w.time
	r.W.UI.Show("home")
	while not lists(r) and w.time - t0 < 300 do w:advance(0.5) end
	local took = w.time - t0
	T.clean(w)
	return took
end

test("full answer 2.6.6: a rider who lost everything 13 s after a D lists the driver within 60 s on both factions", function()
	local seeds = os.getenv("WUBER_ASKED_SEEDS") or "1,2,3"
	for _, faction in ipairs({ "Alliance", "Horde" }) do
		for s in seeds:gmatch("%d+") do
			local took = forgetful(tonumber(s), faction, 6) -- (join and cold Q take about 7 s more: 13 s after the D)
			ok(took < 60, ("%s seed %s: listed after %.1f s"):format(faction, s, took))
		end
	end
end)

test("full answer 2.6.6: her own question gets the D again after 5 s; an unasked repeat still waits 15 s", function()
	local w = T.newWorld({ seed = 1 })
	local d = T.driver(w, ANITA, { faction = "Alliance", spot = "Stormwind" })
	local r = T.rider(w, TESTCHAR, { faction = "Alliance", spot = "Stormwind", class = "PRIEST" })
	T.settle(w, 40)
	d.W.SetDriving(true)
	w:advance(60)
	local B = d.W.Mod("Net.Beacons")
	local key = d.W.Key(TESTCHAR)
	local function got()
		local n = 0
		for _, m in ipairs(w.addonLog) do
			if m.from == ANITA and m.chatType == "WHISPER" and m.text:find("^D") and d.W.Key(m.target) == key then n = n + 1 end
		end
		return n
	end
	-- a table question as Net.Inbox hands it (field 10 empty: she does not hold my row)
	local function ask(turn)
		B.heardWhisperPing(TESTCHAR, key, nil, turn and { "", "", "", "", "l", "", "2.6.6" } or nil)
		w:advance(2)
	end
	for _, turn in ipairs({ false, true }) do
		local what = turn and "table question" or "plain question"
		w:advance(30)
		local n = got()
		ask(turn)
		eq(got() - n, 1, what .. ": the first answer has the D")
		ask(turn)
		eq(got() - n, 1, what .. ": no second copy of a D still on its way")
		w:advance(9) -- (13 s after the first)
		ask(turn)
		eq(got() - n, 2, what .. ": asked again 13 s later, the D goes again")
		local b = B.beaconFor(key)
		B.whisperBeacon(TESTCHAR, b)
		w:advance(2)
		eq(got() - n, 2, what .. ": the same D unasked, under 15 s, is not sent")
	end
	T.clean(w)
end)
