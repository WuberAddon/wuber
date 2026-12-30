-- 3.0.0: every open driver waits on three stops (Net.ChannelSpread) for the whole shift. A rider whom the first channel names do not let in
-- goes to the stops within seconds; before, the drivers sat in the first name, saw no trouble themselves, and were on none.
-- Crowds of light clients (tests/lib/swarm.lua), the channel walk and slots on, joins answered as the game's logs show them.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 spread open"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)

local function chan(c) return c.W.Mod("Net.Channels") end
local function spread(c) return c.W.Mod("Net.ChannelSpread") end
local function stops(c) -- the stops this client is in, by name
	local out = {}
	for _, e in ipairs(c.player.channels) do if spread(c).isName(e.name) then out[#out + 1] = e.name:lower() end end
	table.sort(out)
	return out
end
local function world(seed)
	local w = T.newWorld({ seed = seed, frameStep = 0.5 })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly, w.refusedStays = true, true
	return w
end
local function lists(r)
	for _, d in pairs(r.W.drivers) do if type(d) == "table" then return true end end
	return false
end

-- count drivers open for a minute and a half, in no trouble: all of them on the first name. seed moves the moments things happen at,
-- so other stops are drawn each time.
local function crowd(seed, count, o)
	local w = world(seed)
	local ds = {}
	for i = 1, count do
		local d = Swarm.addClient(w, "Dri" .. string.char(96 + i) .. " Lock", { light = true, driver = true, channels = o and o.channels })
		if o and o.off then spread(d).on = function() return false end end
		ds[i] = d
		w:advance(0.7)
		w:after(12, function() d.W.SetDriving(true) end, d, "drive")
	end
	w:advance(90 + seed * 1.37)
	for _, d in ipairs(ds) do eq(chan(d).indexOf(d.W.CHANNEL), 1, d.player.name .. " speaks on the first name") end
	return w, ds
end
-- A rider who knows nobody and whom the first `refused` names do not let in opens the window: s until a driver is listed, or nil
local function firstDriver(w, ds, seed, refused, limit, dir)
	local name = "Rid" .. string.char(96 + seed) .. " Er"
	for i = 1, refused do w:disableChannel(chan(ds[1]).Name(i), function(c) return c.player.name == name end) end
	local r = Swarm.addClient(w, name, { light = true, addonDirs = dir and { Wuber = dir } or nil })
	w:advance(40)
	eq(lists(r), false, "setup: she knows nobody")
	Swarm.setWindow(r, true)
	for s = 1, limit * 2 do
		w:advance(0.5)
		if lists(r) then return s / 2, r end
	end
	return nil, r
end
local function done(w)
	eq(#w.errors, 0, "no Lua error: " .. tostring(w.errors[1]))
	T.clean(w)
end

-- count worlds of 20 drivers, the first three names refusing a new rider: soon of the riders or more list a driver within 15 s, every
-- one within 60 s
local function found(count, soon, dir)
	local n, said, never = 0, {}, 0
	for seed = 1, count do
		local w, ds = crowd(seed, 20)
		local s, r = firstDriver(w, ds, seed, 3, 60, dir)
		if dir then ok(r.W.VERSION ~= ds[1].W.VERSION, "setup: the rider's Wuber is an older one: " .. r.W.VERSION) end
		said[#said + 1] = s and ("%.1f"):format(s) or "never"
		if not s then never = never + 1 elseif s <= 15 then n = n + 1 end
		done(w)
	end
	said = table.concat(said, " ")
	eq(never, 0, "riders with nobody listed after a minute: " .. said)
	ok(n >= soon, n .. " of " .. count .. " within 15 s: " .. said)
end

test("297 spread open: the first three names do not let a new rider in: twenty drivers who see no trouble are found on the stops", function()
	found(12, 9)
end)

test("297 spread open: a rider with 2.9.30 finds them there too", function()
	found(6, 4, dofile(T.dir .. "/lib/baseline.lua")(T, { sha = "da365835cc75feee388088e0f3b72cd37177ddc9" }).dir()) -- (the tag v2.9.30)
end)

test("297 spread open: one name does not let her in: a driver within ten seconds, no later than without the stops", function()
	for seed = 1, 3 do
		local took = {}
		for _, off in ipairs({ false, true }) do
			local w, ds = crowd(seed, 5, { off = off })
			took[off] = firstDriver(w, ds, seed, 1, 60)
			done(w)
		end
		ok(took[true], "setup: without the stops too")
		ok(took[false] and took[false] <= 10, "seed " .. seed .. ": within ten seconds, not " .. tostring(took[false]))
		ok(took[false] <= took[true], "seed " .. seed .. ": " .. took[false] .. " s with the stops, " .. took[true] .. " s without")
	end
end)

test("297 spread open: a driver's own channels come first: two stops with twelve in the list, none with fourteen or sixteen, and a stop goes when the player joins more", function()
	for _, x in ipairs({ { 5, 3 }, { 12, 2 }, { 14, 0 }, { 16, 0 } }) do
		local w, ds = crowd(1, 1, { channels = x[1] })
		local d, longest, held = ds[1], 0, 0
		for _ = 1, 180 do
			w:advance(1)
			local n = #stops(d)
			held = math.max(held, n)
			if n > 0 then longest = math.max(longest, #d.player.channels) end
			ok(#d.player.channels <= 18, x[1] .. " of her own: the list is " .. #d.player.channels .. " long")
		end
		eq(held, x[2], x[1] .. " of her own: stops held")
		ok(longest <= 16, x[1] .. " of her own: four places stay free while a stop is held, the list was " .. longest .. " long")
		if x[1] == 12 then
			w:joinChannel(d, "MyFriends")
			w:joinChannel(d, "MyFriendsToo")
			w:advance(5)
			eq(#stops(d), 0, "two more channels of her own: both stops gave their places back")
			eq(#d.player.channels, 16, "and nothing of hers was left")
		end
		done(w)
	end
end)

test("297 spread open: a driver in no trouble for fifteen minutes: three stops, twenty messages on them at most, none held back by the game", function()
	local w, ds = crowd(2, 3)
	local before, from = {}, w.time
	for i, d in ipairs(ds) do before[i] = table.concat(stops(d), " ") eq(#stops(d), 3, d.player.name .. "'s stops") end
	w:advance(900 - 90)
	for i, d in ipairs(ds) do
		eq(table.concat(stops(d), " "), before[i], d.player.name .. ": the same three")
		eq(spread(d).status().stats.joins, 3, d.player.name .. "'s joins of stops in the whole shift")
		local n, late = 0, 0
		for _, m in ipairs(w.addonLog) do
			if m.from == d.player.name then
				if m.channel and spread(d).isName(m.channel) then n = n + 1 if m.at > from then late = late + 1 end end
				ok(m.result == nil or m.result == 0, d.player.name .. ": the game took every message, not " .. tostring(m.result))
			end
		end
		ok(late > 0 and n <= 20, d.player.name .. ": " .. n .. " messages on the stops")
	end
	done(w)
end)

-- everything a client asks of the game about stops, from now on: joins and leaves
local function watched(w)
	local out, join, left = {}, w.joinChannel, w.leaveChannel
	function w.joinChannel(self, c, n, ...)
		if spread(c).isName(n) then out[#out + 1] = "join " .. n end
		return join(self, c, n, ...)
	end
	function w.leaveChannel(self, c, n, ...)
		if spread(c).isName(n) then out[#out + 1] = "leave " .. n:lower() end
		return left(self, c, n, ...)
	end
	return out
end
local function shift(open) -- one driver, open that long
	local w = T.newWorld({ seed = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.refusedStays = true
	local d = T.driver(w, T.ANITA)
	T.settle(w, 40)
	T.goOnline(d)
	w:advance(open)
	return w, d
end

test("297 spread open: an open driver's /reload: no stop is joined or left, and each of the three is asked once at first", function()
	for _, open in ipairs({ 20, 60 }) do
		local w, d = shift(open)
		local before = table.concat(stops(d), " ")
		eq(#stops(d), 3, "setup: three stops")
		local said = watched(w)
		d = w:reload(d)
		local mark = #w.addonLog
		w:advance(60)
		local asked = {}
		for i = mark + 1, #w.addonLog do
			local m = w.addonLog[i]
			if m.from == T.ANITA and m.channel and spread(d).isName(m.channel) then asked[#asked + 1] = m.channel:lower() end
		end
		table.sort(asked)
		eq(table.concat(asked, " "), before, "one question on each in the first minute")
		w:advance(60)
		eq(table.concat(said, ", "), "", "joins and leaves of stops in two minutes")
		eq(table.concat(stops(d), " "), before, "the same three")
		eq(spread(d).status().posts, 3, "and they count as hers")
		T.clean(w)
	end
end)

test("297 spread open: after a /reload a stop of another day, one too many, and every stop of a driver who has closed are left", function()
	local w, d = shift(60)
	local mine, sp = stops(d), spread(d)
	local old = sp.Name(7, sp.day() - 1)
	w:joinChannel(d, old)
	w:leaveChannel(d, mine[1])
	w:advance(1)
	d = w:reload(d)
	w:advance(60)
	local now_ = " " .. table.concat(stops(d), " ") .. " "
	eq(#stops(d), 3, "three again: " .. now_)
	ok(not now_:find(" " .. old:lower() .. " ", 1, true), "yesterday's is left")
	for i = 2, 3 do ok(now_:find(" " .. mine[i] .. " ", 1, true), mine[i] .. " is kept") end
	-- (a fourth one of today, as a driver in trouble has)
	for i = 1, 9 do if #stops(d) < 4 then w:joinChannel(d, spread(d).Name(i)) end end
	w:advance(1)
	eq(#stops(d), 4, "setup: four")
	d = w:reload(d)
	w:advance(60)
	eq(#stops(d), 3, "one too many is left")
	T.goOffline(d)
	d = w:reload(d)
	w:advance(90)
	eq(#stops(d), 0, "closed: none is kept")
	T.clean(w)
end)
