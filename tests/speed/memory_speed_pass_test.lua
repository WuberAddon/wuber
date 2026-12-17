-- tests/speed/memory_speed_pass_test.lua: the memory and speed pass over every screen (December 2026), held to budgets.
-- Measured with tools/perf-audit.lua (--role driver|rider|actions, --where) in the fake game; each test below fails on the
-- code before the pass and names what it was then.
--   1. The driver console's "busy soon" hint read the hour of every ask in the driver's log (up to 2,000) with date() on
--      every redraw, about 130 date() calls a second while driving. The date of a time is now kept by its quarter hour.
--   2. One chat line was read for places by three or four rules in turn, each holding the line against the whole place list
--      and asking the client where the driver stands. The last line's answer is kept with what it came from.
--   3. nil was handed to the client's secret check (the second answer of a call that gave one): never secret, never asked.
--   4. The Stowaways timetable (a pure function of the day and the side) was built again on every look: about a fifth of a
--      rider's garbage. The last one of each side is kept.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Scenes = dofile(T.dir .. "/speed/scenes.lua")

local function counting(env, name)
	local real = env[name]
	local box = { n = 0 }
	env[name] = function(...) box.n = box.n + 1 return real(...) end
	function box.restore() env[name] = real end
	return box
end

test("speed: the busy-soon hint asks date() once a quarter hour, not once for every ask in the log", function()
	local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
	local DR = c.W.Drive
	DR.BusySoon() -- makes the log
	local l = c.W.db.drive.log
	local t = c.env.time()
	for i = 1, 2000 do l.asks[#l.asks + 1] = tostring(t - i * 300) .. ",rider" .. i end
	local first = DR.BusySoon()
	local d = counting(c.env, "date")
	local second = DR.BusySoon()
	d.restore()
	eq(second, first, "the same answer the second time")
	ok(d.n <= 20, "a redraw's second look asks date() at most 20 times (was about 2,000): " .. d.n)
	T.clean(w)
end)

test("speed: the hour keys kept by the quarter hour are the ones date() gives", function()
	local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
	local DR = c.W.Drive
	local t = c.env.time()
	-- asks spread over two days, some in the same minute and some a second either side of an hour: the hours table counts
	-- each in the hour date() names
	DR.Hours(30, "me") -- makes the log
	local l = c.W.db.drive.log
	local want, n = {}, 0
	local top = t - t % 3600
	for i = 0, 95 do
		local at = (i % 4 == 0) and (top - i * 3600 - 1) or (i % 4 == 1) and (top - (i - 1) * 3600)
			or (i % 4 == 2) and (top - i * 3600 + 1799) or (t - i * 1777 - (i % 3))
		l.asks[#l.asks + 1] = tostring(at) .. ",rider" .. i
		local h = tonumber(c.env.date("%H", at))
		want[h] = (want[h] or 0) + 1
		n = n + 1
	end
	local hours = DR.Hours(30, "me")
	local all = 0
	for h = 0, 23 do
		eq(hours[h].asks, want[h] or 0, "hour " .. h)
		all = all + hours[h].asks
	end
	eq(all, n, "every ask counted once")
	-- the weekday is worked out from the date: the weekday-and-hour slots match date("%w") for asks on every day of a fortnight
	local wantSlot = {}
	for i = 0, 13 do
		local at = t - i * 86400 - (i * 997) % 3600
		l.asks[#l.asks + 1] = tostring(at) .. ",weekday" .. i
	end
	for _, line in ipairs(l.asks) do
		local at = tonumber(line:match("^(%d+),"))
		local key = tonumber(c.env.date("%w", at)) * 24 + tonumber(c.env.date("%H", at))
		wantSlot[key] = (wantSlot[key] or 0) + 1
	end
	local grid, got = DR.Heatmap(30, "me"), 0
	for wd = 0, 6 do
		for h = 0, 23 do
			eq(grid[wd][h].asks, wantSlot[wd * 24 + h] or 0, "weekday " .. wd .. " hour " .. h)
			got = got + grid[wd][h].asks
		end
	end
	eq(got, #l.asks, "every ask in its weekday and hour")
	T.clean(w)
end)

test("speed: one chat line's places are worked out once for every rule that reads it", function()
	local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
	local DR = c.W.Drive
	local words = { "wtb", "summon", "to", "booty", "bay", "or", "ratchet", "pls" }
	local entries = 0
	local realEntry = DR.PlaceEntry
	DR.PlaceEntry = function(...) entries = entries + 1 return realEntry(...) end
	local m1, o1 = DR.Mentions(words)
	local afterFirst = entries
	local m2, o2 = DR.Mentions(words)
	local m3, o3 = DR.Mentions(words)
	DR.PlaceEntry = realEntry
	ok(#o1 > 0, "the line names places: " .. #o1)
	eq(entries - afterFirst, 0, "the second and third reads do not hold the line against the place list again (was once each)")
	eq(#m2, #m1, "the same places of mine")
	eq(#o2, #o1, "the same other places")
	for i, m in ipairs(o1) do
		eq(o2[i].at, m.at, "place " .. i .. " at the same word")
		eq(o2[i].name, m.name, "place " .. i .. " by the same name")
	end
	ok(m2 ~= m1 and o2 ~= o1 and o3 ~= o2, "each read gets lists of its own")
	m3[#m3 + 1] = { at = 99, name = "added by a caller" }
	local m4 = DR.Mentions(words)
	eq(#m4, #m1, "what a caller adds to its list is not in the next answer")
	T.clean(w)
end)

test("speed: a line read again after the driver's place changed is worked out again", function()
	local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
	local DR = c.W.Drive
	local words = { "summon", "to", "booty", "bay", "pls" }
	DR.char().dest = "Orgrimmar"
	local mine1, others1 = DR.Mentions(words)
	eq(#mine1, 0, "Booty Bay is not mine while I serve Orgrimmar")
	ok(#others1 > 0, "it is another place")
	DR.char().dest = "Booty Bay"
	local mine2 = DR.Mentions(words)
	ok(#mine2 > 0, "the same words are mine once I serve Booty Bay")
	DR.char().destWords = "the bay"
	local mine3 = DR.Mentions({ "summon", "to", "the", "bay" })
	ok(#mine3 > 0, "an Also called word counts at once")
	T.clean(w)
end)

test("speed: nil is never handed to the client's secret check; a value still is", function()
	local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
	local W = c.W
	local s = counting(c.env, "issecretvalue")
	eq(W.Plain(nil), nil, "W.Plain(nil)")
	eq(W.Num(nil), nil, "W.Num(nil)")
	eq(W.Str(nil), nil, "W.Str(nil)")
	local asked = s.n
	eq(W.Str("Orgrimmar"), "Orgrimmar", "a plain string")
	eq(W.Plain(12), 12, "a plain number")
	s.restore()
	eq(asked, 0, "nil is not asked about (W.Plain(nil) asked before)")
	eq(s.n - asked, 2, "a string and a number are still asked about")
	T.clean(w)
end)

test("speed: today's Stowaways timetable is worked out once and kept", function()
	local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
	local Stow = c.W.Stow
	ok(type(Stow) == "table" and type(Stow.Spots) == "function", "Stowaways is built in")
	local day = 20440
	local a = Stow.Spots(day, "H")
	ok(a and #a.slots > 0, "a timetable")
	ok(Stow.Spots(day, "H") == a, "the same day and side again: the kept one, not a new one")
	local other = Stow.Spots(day, "A")
	ok(other ~= a and other.side == "A", "the other side has its own")
	ok(Stow.Spots(day, "H") == a, "and the first side's is still kept")
	local nextDay = Stow.Spots(day + 1, "H")
	ok(nextDay ~= a and nextDay.day == day + 1, "a new day is worked out")
	local again = Stow.Spots(day, "H")
	eq(#again.slots, #a.slots, "the old day worked out again has the same slots")
	for i, s in ipairs(a.slots) do
		eq(again.slots[i].id .. "@" .. again.slots[i].place .. "@" .. again.slots[i].from, s.id .. "@" .. s.place .. "@" .. s.from, "slot " .. i)
	end
	collectgarbage("collect")
	collectgarbage("stop")
	local k0 = collectgarbage("count")
	for _ = 1, 200 do Stow.Spots(day, "H") end
	local kb = collectgarbage("count") - k0
	collectgarbage("restart")
	ok(kb < 20, "200 looks at today's timetable allocate under 20 KB (was about 1 MB): " .. math.floor(kb))
	T.clean(w)
end)
