-- tests/perf/long_history_test.lua: a driver with thousands of rides in the log pays nothing for them at every payment, buyer's ask and
-- minute's tick (3.0.2): the log's readers keep what they read and look at the new lines only.
--   1. the garbage of one payment, and of one ask heard in chat, with 9,000 rides in the log (before: 7 MB and more each);
--   2. what the log's readers say after hundreds of random changes is what they say when they read all of it anew;
--   3. the same over one long session, with the old addon's log merged in too.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)

local SYL = { "ka", "ro", "min", "tha", "lor", "ven", "dra", "su", "bel", "gar", "nym", "ost", "qui", "fen", "wyr", "zul" }
local function nameOf(i)
	local x, a = i + 40000, ""
	for _ = 1, 4 do a, x = a .. SYL[x % 16 + 1], math.floor(x / 16) end
	return a:sub(1, 1):upper() .. a:sub(2) .. " Rid" .. SYL[i % 16 + 1]
end

-- a driver's window with n rides in the saved log, over 60 days, by n * 0.45 riders; every tenth line is a tip in a second trade
local function driver(n)
	local rides, asks = {}, {}
	for i = 1, n do
		local at = H.EPOCH - math.floor((n - i + 1) * 60 * 86400 / n)
		if i % 10 == 0 then rides[i] = rides[i - 1]:gsub("^%d+,%d+,", at .. ",5000,"):gsub(",1$", ",0")
		else rides[i] = ("%d,20000,%s,Undercity,t,20000,1"):format(at, nameOf(i * 7 % math.floor(n * 0.45))) end
	end
	for i = 1, math.min(2500, n) do asks[i] = ("%d,match,%s,m,Undercity,LF summon"):format(H.EPOCH - (2501 - i) * 700, nameOf(i)) end
	local w = T.newWorld({ frameStep = 1 })
	local c = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK",
		saved = { Wuber = { drive = { v = 1, log = { v = 1, rides = rides, asks = asks }, stats = { rides = n, copper = n * 20000, tips = 0 } } } } })
	w:advance(5)
	return w, c, c.W.Drive
end

-- what the console, its rows and the medals ask of the log
local function askAll(DR, name)
	DR.CustomerFacts(name) DR.RecentRides(name) DR.Streak() DR.TonightRides() DR.RidersHelped() DR.MedalStats() DR.MoreGold()
	DR.LogTotals(DR.LogSince("today"))
end

test("long history: a payment and an ask heard cost no more with 9,000 rides in the log than their own line", function()
	local w, _, DR = driver(9000)
	eq(#DR.Log().rides, 9000, "setup: the log is read")
	askAll(DR, nameOf(7))
	local i = 0
	local function mean(fn) return allocKB(function() for _ = 1, 5 do i = i + 1 fn(i) askAll(DR, nameOf(7)) end end) / 5 end
	local paid = mean(function(k) DR.LogRide(20000 + k, nameOf(5000 + k), "t", 20000, "1") end)
	ok(paid < 250, ("one payment, and everything that is read after it: %.0f KB of garbage"):format(paid))
	local tip = mean(function(k) DR.LogRide(5000 + k, nameOf(5000 + k - 1), "t", 20000, "0") end)
	ok(tip < 250, ("one tip in a second trade: %.0f KB of garbage"):format(tip))
	local ask = mean(function(k) DR.LogAsk("match", nameOf(6000 + k), "lf summon", true) end)
	ok(ask < 250, ("one ask heard in public chat: %.0f KB of garbage"):format(ask))
	T.clean(w)
end)

local function text(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. text(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

for seed = 1, 6 do
	test("long history: the kept answers are those of a log read anew, random changes " .. seed, function()
		local s = seed * 7919 + 1
		local function r(a, b) s = (s * 16807) % 2147483647 return a + s % (b - a + 1) end
		local w, c, DR = driver(0)
		local names = { "Bo Ash", "Cy Bee", "Di Coe", "Ed Doe", "Fi Eve", "Gus Fox", "Hal Gil", "Ida Hu" }
		local clock = H.EPOCH + 1000
		c.env.time = function(t) if t then return os.time(t) end return clock end
		c.env.GetServerTime = function() return clock end
		c.env.date = function(f, t) return os.date(f, t or clock) end
		DR.LOG_MAX_LINES.rides, DR.LOG_MAX_LINES.team, DR.LOG_MAX_LINES.asks = r(20, 60), r(8, 30), r(10, 40) -- (full early: lines go off the front)
		local MARK = { "1", "0", "h", "0" } -- (and none)
		local changes = {
			function() DR.LogRide(r(0, 5) * 10000, names[r(1, #names)], r(1, 4) == 1 and "m" or "t", r(0, 3) * 10000, MARK[r(1, 5)]) end,
			function() DR.LogRide(r(1, 5) * 5000, names[r(1, 3)], "t", 10000, "0") end,
			function() DR.LogTeamRide(r(0, 5) * 10000, names[r(1, #names)], "bea jones", "bea jones", MARK[r(1, 5)]) end,
			function() DR.LogAsk("match", names[r(1, #names)], "lf summon", true) end,
		}
		local rare = {
			function() c.W.Fire("DRIVE_BACK", names[r(1, #names)]:lower(), r(1, 3) * 5000) end, -- gold goes back: a line changes or goes
			function() DR.Log().shift = { start = clock - r(0, 5000), stop = r(1, 2) == 1 and clock or nil } end,
			function() DR.ResetEarnings() end,
			function() local g = { name = names[r(1, #names)], guildHouse = true } DR.LogGuildRide(g, 0) DR.LogGuildRide(g, 5000) end,
			function() DR.Log().open[os.date("%Y%m%d%H", clock - r(0, 40) * 3600)] = 30 end,
			function() clock = clock + 86400 * r(1, 2) end,
		}
		local function answers()
			local l, out = DR.Log(), {}
			out[1], out[2] = DR.Streak()
			out[3], out[4], out[5] = DR.RidersHelped(), DR.TonightRides(), DR.MedalStats()
			local more = DR.MoreGold()
			out[6], out[7] = more[l.rides], more[l.team]
			out[8], out[9] = DR.LogTotals(DR.LogSince("today")), DR.LogTotals(DR.LogSince(3), "crew")
			for i, n in ipairs(names) do out[10 + i] = { DR.CustomerFacts(n), DR.RecentRides(n), DR.RideCount(n) } end
			out[30] = DR.Customers()
			return text(out)
		end
		for step = 1, 150 do
			if r(1, 3) > 1 then clock = clock + r(1, 1500) end
			if r(1, 12) == 1 then rare[r(1, #rare)]() else changes[r(1, #changes)]() end
			if r(1, 3) == 1 then
				local kept = answers()
				-- the same lines in new lists: every reader starts at the first line again
				local l = DR.Log()
				for _, k in ipairs({ "rides", "team", "asks" }) do
					local copy = {}
					for i, line in ipairs(l[k]) do copy[i] = line end
					l[k] = copy
				end
				if step % 2 == 0 then eq(kept, answers(), "step " .. step) end
			end
		end
		T.clean(w)
	end)
end

-- 3. the same over one long session: the test above puts new lists in every few steps, so no reader there keeps much. Here one window
--    keeps all it read from the first line to the last, and another window is given the same lines in new lists at every look.
for seed = 1, 3 do
	test("long history: a window that kept its answers all session says what a new one says " .. seed, function()
		local s = seed * 104729 + 17
		local function r(a, b) s = (s * 16807) % 2147483647 return a + s % (b - a + 1) end
		local w, c, DR = driver(0)
		local cold = w:addClient("Bea Jones", { spot = "Undercity", class = "WARLOCK" })
		w:advance(3)
		local clock = H.EPOCH + 1000
		for _, x in ipairs({ c, cold }) do
			x.env.time = function(t) if t then return os.time(t) end return clock end
			x.env.GetServerTime = function() return clock end
			x.env.date = function(f, t) return os.date(f, t or clock) end
			x.W.Drive.LOG_MAX_LINES.rides, x.W.Drive.LOG_MAX_LINES.team = 60, 25
		end
		local names = { "Bo Ash", "Cy Bee", "Di Coe", "Ed Doe", "Fi Eve" }
		local MARK = { "1", "0", "h", "0" } -- (and none)
		local guild
		local changes = {
			function() DR.LogRide(r(0, 5) * 10000, names[r(1, 5)], r(1, 4) == 1 and "m" or "t", r(0, 3) * 10000, MARK[r(1, 5)]) end,
			function() for _ = 1, 2 do DR.LogRide(20000, names[r(1, 2)], "t", 20000, "1") end end,
			function() DR.LogRide(r(1, 5) * 5000, names[r(1, 3)], "t", 10000, "0") end,
			function() DR.LogTeamRide(r(0, 5) * 10000, names[r(1, 5)], "bea jones", "bea jones", MARK[r(1, 5)]) end,
			function() c.W.Fire("DRIVE_BACK", names[r(1, 5)]:lower(), r(1, 3) * 5000, r(1, 4) == 1 and "bea jones" or nil) end,
			function() guild = { name = names[r(1, 5)], guildHouse = true } DR.LogGuildRide(guild, 0) end,
			function() if guild then DR.LogGuildRide(guild, 5000) end end,
			function() DR.Log().shift = { start = clock - r(0, 5000), stop = r(1, 2) == 1 and clock or nil } end,
			function() clock = clock + r(1, 3) * 40000 end,
			function() if r(1, 4) == 1 then DR.ResetEarnings() end end,
			function() -- the old addon's log comes in
				local rides = {}
				for i = 1, r(1, 5) do rides[i] = ("%d,%d,%s,Undercity,t"):format(clock - r(1, 200000), r(1, 4) * 5000, names[r(1, 5)]) end
				c.env.RitualRidesDB, DR.db.imported = { log = { rides = rides } }, { at = 1 }
				ok(DR.MergeRetired(), "setup: merged")
				c.env.RitualRidesDB = nil
			end,
		}
		local function answers(D)
			local l, out = D.Log(), {}
			out[1], out[2] = { D.Streak() }, { D.RidersHelped() }
			out[3], out[4] = D.TonightRides(), D.MedalStats()
			local more = D.MoreGold()
			out[5], out[6] = more[l.rides], more[l.team]
			out[7], out[8] = D.LogTotals(D.LogSince("today")), D.LogTotals(D.LogSince(7), "crew")
			for i, n in ipairs(names) do out[10 + i] = { D.CustomerFacts(n), D.RecentRides(n), (D.RideCount(n)) } end
			out[20] = D.Customers()
			return text(out)
		end
		for step = 1, 600 do
			if r(1, 3) > 1 then clock = clock + r(1, 900) end
			changes[r(1, #changes)]()
			if r(1, 3) == 1 then
				local from, to = DR.Log(), {}
				for k, v in pairs(from) do
					local copy = v
					if type(v) == "table" then copy = {} for i, x in pairs(v) do copy[i] = x end end
					to[k] = copy
				end
				cold.W.db.drive.log = to
				eq(answers(DR), answers(cold.W.Drive), "step " .. step)
			end
		end
		T.clean(w)
	end)
end

test("long history: the old addon's log merged in is seen when a doubled line goes and the length and the last line stay", function()
	local w, c, DR = driver(0)
	local at = H.EPOCH - 5000
	local l = DR.Log()
	local bo, cy = at .. ",20000,Bo Ash,Undercity,t,20000,1", (at + 100) .. ",30000,Cy Bee,Undercity,t,30000,1"
	l.rides[1], l.rides[2], l.rides[3] = bo, bo, cy
	eq(DR.CustomerFacts("Di Coe").rides, 0, "setup: a stranger so far")
	eq((DR.RidersHelped()), 3, "setup: three paid lines are read")
	c.env.RitualRidesDB, DR.db.imported = { log = { rides = { (at - 90000) .. ",50000,Di Coe,Orgrimmar,t" } } }, { at = 1 }
	ok(DR.MergeRetired(), "setup: merged")
	eq(#l.rides, 3, "setup: as long as before")
	eq(l.rides[3], cy, "setup: and the same last line")
	eq(DR.CustomerFacts("Di Coe").rides, 1, "the merged rider's ride counts")
	eq(DR.CustomerFacts("Bo Ash").rides, 1, "and the doubled line no more")
	eq(DR.EarningsRecords().copper, 100000, "all gold of the merged log")
	T.clean(w)
end)

test("long history: an old line that ends with the rider's name is one of that rider's lines", function()
	local w, _, DR = driver(0)
	local l, at = DR.Log(), H.EPOCH - 90000
	l.rides[1], l.rides[2] = at .. ",20000,Bo Ash", (at + 7200) .. ",30000,Bo Ash"
	eq(DR.RecentRides("Bo Ash").total, 2, "both rides are listed")
	eq(DR.MedalStats().riders, 1, "and are one rider's")
	T.clean(w)
end)
