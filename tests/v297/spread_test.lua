-- 2.9.9, the stops (Net.ChannelSpread): hundreds of names more on which riders and drivers meet while the first channel names cannot
-- be used. Every open driver holds three of them (3.0.0); apart from those a day with no trouble is the same as without them, message
-- for message. The player's own channels, the ordinary channel name,
-- fights, instances and loading screens come first.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 spread"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local RIDER = T.TESTCHAR

local function chan(c) return c.W.Mod("Net.Channels") end
local function spread(c) return c.W.Mod("Net.ChannelSpread") end
local function stats(c) return spread(c).status().stats end
local function world(seed)
	local w = T.newWorld({ seed = seed or 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
local function until_(w, limit, fn)
	for s = 1, limit do
		w:advance(1)
		if fn() then return s end
	end
end
local function lists(r, list)
	local n = 0
	for _, d in ipairs(list) do if r.W.drivers[r.W.Key(d.player.name)] then n = n + 1 end end
	return n
end
-- a name nobody can use: the game asks for a password
local function shut(w, name) w.channels[name:lower()] = { name = name, members = {}, password = "x" } end
-- the first count names of the walk (and the bridge's) cannot be used
local function shutFirst(w, c, count)
	for i = 1, count do shut(w, chan(c).Name(i)) end
	shut(w, "WuberNet")
end
local function open(w, c)
	w.channels = {}
	for _, x in ipairs(w.clients) do
		for _, e in ipairs(x.player.channels) do
			if e.index > 4 then
				local l = e.name:lower()
				w.channels[l] = w.channels[l] or { name = e.name, members = {} }
				w.channels[l].members[x] = true
			end
		end
	end
end
local function drivers(w, count, opts)
	local out = {}
	for i = 1, count do
		out[i] = T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale", opts)
		if opts and opts.off then spread(out[i]).on = function() return false end end
		T.goOnline(out[i], { price = 20000 + i * 100, wait = 1 })
	end
	return out
end
local function mine(c) -- the stops this client is in
	local n = 0
	for _, e in ipairs(c.player.channels) do if spread(c).isName(e.name) then n = n + 1 end end
	return n
end
-- the player's own channels: { [name] = number }
local function own(c)
	local out = {}
	for _, e in ipairs(c.player.channels) do if not e.name:lower():find("^wuber") then out[#out + 1] = e.index .. " " .. e.name end end
	table.sort(out)
	return table.concat(out, ", ")
end

test("297 spread: the names: hundreds a day, other ones each day, none that an older version takes for its own", function()
	local w = world()
	local c = T.rider(w, RIDER)
	T.settle(w, 10)
	local sp, seen = spread(c), {}
	local day = sp.day()
	for d = day, day + 1 do
		for i = 1, sp.K.RINGS[3] do
			local n = sp.Name(i, d)
			ok(not seen[n], n .. " only once in two days")
			seen[n] = true
			ok(sp.isName(n) and sp.placeOf("7. " .. n:upper()) == i, n .. " is place " .. i)
			ok(not chan(c).isName(n), n .. " is no name of the walk")
			ok(#n <= 31, n .. " is short enough")
		end
	end
	eq(sp.Name(1, day + sp.K.DAYS), sp.Name(1, day), "the numbers come round again after " .. sp.K.DAYS .. " days")
	for _, n in ipairs({ "WuberStop", "WuberStopH", "WuberStopX1", "WuberStopH0", "WuberStopH40001", "WuberStopH1a", "MyWuberStopH1", chan(c).Name(1), "WuberNet", "Trade" }) do
		eq(sp.isName(n), false, n .. " is none")
	end
	T.clean(w)
end)

test("297 spread: a day with no trouble: a driver holds three stops, the rider joins none, and all the rest is the same as without them, to the second", function()
	local function run(on)
		local w = world(11)
		local log = {}
		local real = w.joinChannel
		local stops, onStops = {}, 0
		w.joinChannel = function(self, c, name)
			if spread(c).isName(name) then stops[name:lower()] = (stops[name:lower()] or 0) + 1
			else log[#log + 1] = ("%.1f join %s %s"):format(self.time, c.player.name, name) end
			return real(self, c, name)
		end
		local all = {}
		local function add(c) all[#all + 1] = c if not on then spread(c).on = function() return false end end return c end
		local ds = {}
		for i = 1, 4 do
			ds[i] = add(T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale"))
			T.goOnline(ds[i], { price = 20000 + i * 100, wait = 2 + i * 0.7 }) -- (a stop is drawn by the clock: not all at one beat)
		end
		w:advance(240)
		local r = add(T.rider(w, RIDER))
		r.W.UI.Show("home")
		w:advance(80)
		eq(lists(r, ds), 4, "she lists all four")
		r.W.UI.Toggle()
		w:advance(200)
		r.W.UI.Show("home")
		w:advance(20)
		ok(r.W.RequestRide(r.W.Key(ds[1].player.name)), "requested")
		w:advance(300)
		for _, m in ipairs(w.addonLog) do
			if m.channel and spread(r).isName(m.channel) then onStops = onStops + 1
			else log[#log + 1] = ("%.1f %s %s %s %s"):format(m.at, m.from, m.chatType, tostring(m.channel or m.target), m.text) end
		end
		for _, c in ipairs(all) do
			local posts = on and c ~= r and spread(c).K.POSTS_OPEN or 0
			eq(stats(c).joins, posts, c.player.name .. "'s joins of stops")
			eq(mine(c), posts, c.player.name .. "'s stops")
			eq(stats(c).leaves, 0, c.player.name .. " left none")
		end
		for name, n in pairs(stops) do eq(n, 1, "setup: no two drivers on one stop (they would answer each other): " .. name) end
		if on then ok(onStops >= 12 and onStops <= 4 * 25, "questions on the stops in ten minutes, all four drivers: " .. onStops) else eq(onStops, 0, "and nothing was said on one") end
		T.clean(w)
		return log
	end
	local with, without = run(true), run(false)
	eq(#with, #without, "as many messages and joins")
	for i = 1, #with do if with[i] ~= without[i] then error("line " .. i .. ": " .. with[i] .. " / " .. without[i]) end end
	ok(#with > 30, "and there was traffic: " .. #with)
end)

test("297 spread: eighteen first names cannot be used: a new rider lists every driver in minutes, not one without the stops", function()
	for _, c in ipairs({ { on = true, n = 1 }, { on = true, n = 3 }, { on = false, n = 3 } }) do
		local w = world(5)
		local first = T.driver(w, "Zed Quiet")
		shutFirst(w, first, 18)
		local ds = drivers(w, c.n, { off = not c.on })
		w:advance(600)
		for _, d in ipairs(ds) do eq(mine(d), c.on and spread(d).K.POSTS or 0, d.player.name .. "'s stops") end
		local r = T.rider(w, RIDER)
		if not c.on then spread(r).on = function() return false end end
		r.W.UI.Show("home")
		local s = until_(w, c.n == 1 and 360 or 240, function() return lists(r, ds) == c.n end)
		if c.on then
			ok(s, c.n .. " drivers: all listed, not " .. lists(r, ds))
			w:advance(20)
			eq(mine(r), 0, "she left every stop once she had her drivers")
		else
			eq(lists(r, ds), 0, "without the stops she lists nobody (this is what 2.9.6 does)")
		end
		T.clean(w)
	end
end)

test("297 spread: her name works for her and not for new players: she waits on three stops from the start of the shift, a ride changes nothing, closing ends it", function()
	local w = world(5)
	local ds = drivers(w, 1)
	local d = ds[1]
	ok(until_(w, 60, function() return mine(d) == spread(d).K.POSTS_OPEN end), "three within a minute, not " .. mine(d))
	w:advance(1260)
	eq(mine(d), spread(d).K.POSTS_OPEN, "and three after twenty minutes")
	eq(d.W.CHANNEL, chan(d).Name(1), "and she still speaks on the first name")
	for i = 1, 18 do w.channels[chan(d).Name(i):lower()] = w.channels[chan(d).Name(i):lower()] or { name = chan(d).Name(i), members = {} } end
	for i = 1, 18 do w.channels[chan(d).Name(i):lower()].password = "x" end
	local r = T.rider(w, RIDER)
	r.W.UI.Show("home")
	ok(until_(w, 900, function() return lists(r, ds) == 1 end), "a new rider who cannot get in finds her")
	d.W.Fire("DRIVE_PAID")
	d.W.Fire("DRIVE_RAID_DONE")
	w:advance(60)
	eq(mine(d), spread(d).K.POSTS_OPEN, "a paid ride: she keeps them")
	T.goOffline(d)
	ok(until_(w, 60, function() return mine(d) == 0 end), "closed: she leaves them, not " .. mine(d) .. " held")
	T.clean(w)
end)

test("297 spread: a rider with drivers and no ride looks at ten stops after 90 s, once in ten minutes, only while her window is open", function()
	local w = world(5)
	local ds = drivers(w, 6)
	w:advance(60)
	local r = T.rider(w, RIDER)
	r.W.UI.Show("home")
	w:advance(85)
	eq(lists(r, ds), 6, "setup")
	eq(stats(r).joins, 0, "none in the first 85 s")
	local most = 0
	for _ = 1, 110 do w:advance(1) most = math.max(most, mine(r)) end
	eq(stats(r).joins, 10, "then ten")
	eq(most, 1, "one at a time")
	w:advance(430)
	eq(stats(r).joins, 10, "and no more for ten minutes")
	eq(mine(r), 0, "she is in none")
	r.W.UI.Toggle()
	w:advance(1500)
	eq(stats(r).joins, 10, "none with the window closed")
	T.clean(w)
end)

test("297 spread: the player's own channels: their numbers never move, four of the twenty places stay free, and with fewer free nothing is joined", function()
	for _, c in ipairs({ { 5, true }, { 10, true }, { 15, true }, { 16, false }, { 17, false } }) do
		local w = world(5)
		local r = T.rider(w, RIDER, { channels = c[1] })
		w:advance(6) -- (the game's own channels are there)
		local before = own(r)
		shutFirst(w, r, 40)
		r.W.UI.Show("home")
		local most = 0
		for _ = 1, 240 do
			w:advance(1)
			eq(own(r), before, c[1] .. " channels of her own: the numbers")
			if mine(r) > 0 then most = math.max(most, #r.player.channels) end
		end
		eq(stats(r).joins > 0, c[2], c[1] .. " channels of her own: whether stops were joined (" .. stats(r).joins .. ")")
		ok(most <= 16, "never more than sixteen listed with a stop of ours, not " .. most)
		T.clean(w)
	end
end)

test("297 spread: with /1 or /2 free (the game's own channel is still missing) no stop is joined", function()
	local w = world(5)
	local r = T.rider(w, RIDER)
	w:advance(6)
	shutFirst(w, r, 40)
	for i = #r.player.channels, 1, -1 do if r.player.channels[i].index == 2 then table.remove(r.player.channels, i) end end
	r.W.UI.Show("home")
	w:advance(120)
	eq(stats(r).joins, 0, "no stop while number 2 is free")
	eq(w:gameChannelArrives(r, "Trade"), 2, "Trade comes back to its number")
	w:advance(30)
	ok(stats(r).joins > 0, "then she looks")
	T.clean(w)
end)

test("297 spread: the player sees no line and no password box of a stop, and keeps those of other channels", function()
	local w = world(5)
	local r = T.rider(w, RIDER)
	w:advance(6)
	local n = spread(r).Name(17)
	local lines = #r.chatShown
	for _, kind in ipairs({ "YOU_CHANGED", "YOU_LEFT", "WRONG_PASSWORD", "BANNED", "NOT_ALLOWED_IN_CHANNEL", "MUTED" }) do
		r:chatEvent("CHAT_MSG_CHANNEL_NOTICE", kind, "", "", "7. " .. n, "", "", 0, 7, n)
	end
	r:chatEvent("CHAT_MSG_CHANNEL_NOTICE_USER", "OWNER_CHANGED", "", "", "7. " .. n, "Somebody", "", "", 0, 7, n)
	r:chatEvent("CHAT_MSG_CHANNEL_JOIN", "", "Somebody", "", "7. " .. n, "", "", 0, 7, n)
	r:chatEvent("CHAT_MSG_CHANNEL_LEAVE", "", "Somebody", "", "7. " .. n, "", "", 0, 7, n)
	eq(#r.chatShown, lines, "no line of a stop")
	r:chatEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "8. MyGuildChat", "", "", 0, 8, "MyGuildChat")
	eq(#r.chatShown, lines + 1, "the player's own channel's line is shown")
	-- the box, as the game does it: asked, shown, and shown once more after our handler
	r.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, n)
	r:fire("CHANNEL_PASSWORD_REQUEST", n)
	w:advance(0.2)
	eq(r.popups["CHAT_CHANNEL_PASSWORD"], nil, "closed at the next frame")
	r.env.StaticPopup_Show("CHAT_CHANNEL_PASSWORD", nil, nil, "MyGuildChat")
	r:fire("CHANNEL_PASSWORD_REQUEST", "MyGuildChat")
	w:advance(0.2)
	ok(r.popups["CHAT_CHANNEL_PASSWORD"] ~= nil, "the box of the player's own channel stays")
	T.clean(w)
end)

test("297 spread: nothing in a fight, in an instance or for 30 s after a loading screen, and no name is judged by it", function()
	for _, how in ipairs({ "fight", "instance", "loading" }) do
		local w = world(5)
		local r = T.rider(w, RIDER)
		w:advance(6)
		shutFirst(w, r, 40)
		r.W.UI.Show("home")
		ok(until_(w, 40, function() return stats(r).joins >= 3 end), "setup: she looks")
		if how == "fight" then w:enterCombat(r)
		elseif how == "instance" then r.player.instance = true
		else r:fire("PLAYER_ENTERING_WORLD", false, false) end
		w:advance(1.5)
		local calls, joins, s = r.joinCalls, stats(r).joins, stats(r)
		local bad, leaves, asks = s.silent + s.refused + s.nojoin, s.leaves, s.asks
		w:advance(how == "loading" and 26 or 60)
		eq(s.joins, joins, how .. ": no join")
		eq(s.leaves, leaves, how .. ": no leave")
		eq(s.asks, asks, how .. ": no question")
		eq(s.silent + s.refused + s.nojoin, bad, how .. ": no name judged")
		if how == "fight" then r.player.combat = false r:fire("PLAYER_REGEN_ENABLED") elseif how == "instance" then r.player.instance = nil end
		w:advance(40)
		ok(s.joins > joins, how .. ": she goes on afterwards")
		eq(s.silent + s.refused + s.nojoin, bad, how .. ": and still none judged")
		ok(calls ~= nil, "the harness counts joins")
		T.clean(w)
	end
end)

test("297 spread: the game takes no joins of stops: slower and slower by itself, and the ordinary channel stays", function()
	local w = world(5)
	local ds = drivers(w, 1)
	local r = T.rider(w, RIDER)
	w:advance(30)
	eq(lists(r, ds), 0, "setup: she has not looked yet")
	-- she is alone on her name: its driver goes, and every join of a stop does nothing
	T.goOffline(ds[1])
	local tries = {}
	for _, fn in ipairs({ "JoinTemporaryChannel", "JoinChannelByName" }) do
		local real = r.env[fn]
		r.env[fn] = function(name, ...)
			if spread(r).isName(name) then tries[#tries + 1] = w.time return 0 end
			return real(name, ...)
		end
	end
	r.W.UI.Show("home")
	w:advance(3600)
	local gap = 0
	for i = 2, #tries do gap = math.max(gap, tries[i] - tries[i - 1]) end
	ok(#tries >= 5 and #tries <= 60, "a few tries in an hour, not " .. #tries)
	ok(gap >= 300, "with long rests, the longest " .. gap .. " s")
	eq(r.W.CHANNEL:lower(), chan(r).Name(1):lower(), "her channel is the first name")
	ok(r.W.OnNetwork(), "and she is in it")
	T.clean(w)
end)

test("297 spread: every channel is dead: a bounded number of joins, and whispers alone fill the list", function()
	local w = world(5)
	w.wuberNamesDead = true
	local ds = drivers(w, 6)
	-- (the drivers know each other from before, as after any earlier evening)
	for _, a in ipairs(ds) do for _, b in ipairs(ds) do if a ~= b then a.W.Mod("Net.Discovery").rememberPeer(b.player.name, a.W.Key(b.player.name)) end end end
	w:advance(900)
	local r = T.rider(w, RIDER)
	r.W.Mod("Net.Discovery").rememberPeer(ds[1].player.name, r.W.Key(ds[1].player.name))
	r.W.UI.Show("home")
	local one = until_(w, 120, function() return lists(r, ds) >= 1 end)
	ok(one, "the driver she knew answers by whisper")
	local all = until_(w, 600, function() return lists(r, ds) == 6 end)
	ok(all, "and the list fills by whisper, not " .. lists(r, ds) .. " of 6")
	w:advance(3600 - (all or 0))
	ok(stats(r).joins <= 120, "joins in an hour: " .. stats(r).joins)
	for _, d in ipairs(ds) do ok(stats(d).joins <= 200, d.player.name .. "'s joins in all: " .. stats(d).joins) end
	T.clean(w)
end)

test("297 spread: the trouble is over: every driver is back on the first name within 70 minutes, also those who met more of it", function()
	local w = world(5)
	local ds = drivers(w, 3)
	w:advance(60)
	local names = { chan(ds[1]).Name(1), chan(ds[1]).Name(2) }
	-- one never sees any; one is put out of the first name; one of the first two, twice
	local out = {}
	for _, n in ipairs(names) do w:disableChannel(n, function(c) return out[c] == true end) end
	for _, c in ipairs({ ds[2], ds[3] }) do out[c] = true w:kickFromChannel(names[1], c, { stuck = 40 }) end
	w:advance(3 * 3600)
	eq(ds[1].W.CHANNEL, names[1], "setup: the first is where she was")
	ok(ds[2].W.CHANNEL ~= names[1] and ds[3].W.CHANNEL ~= names[1], "setup: the others speak elsewhere")
	out = {}
	local s = until_(w, 4200, function()
		for _, d in ipairs(ds) do if d.W.CHANNEL:lower() ~= names[1]:lower() then return false end end
		return true
	end)
	ok(s, "all three on the first name within 70 minutes")
	w:advance(1500)
	for i, d in ipairs(ds) do ok(mine(d) <= spread(d).K.POSTS_OPEN, "driver " .. i .. " holds only what a driver in no trouble holds, not " .. mine(d)) end
	T.clean(w)
end)

test("297 spread: a join of the first name that does nothing (a full channel) leads driver and rider to the next name, and they meet", function()
	local w = world(5)
	local function full(c)
		local first = chan(c).Name(1):lower()
		for _, fn in ipairs({ "JoinTemporaryChannel", "JoinChannelByName", "JoinPermanentChannel" }) do
			local real = c.env[fn]
			if real then c.env[fn] = function(name, ...) if tostring(name):lower() == first then return 0 end return real(name, ...) end end
		end
	end
	local ds = {}
	for i = 1, 2 do
		ds[i] = T.driver(w, "Dri" .. string.char(96 + i) .. " Ashvale")
		full(ds[i])
		T.goOnline(ds[i], { price = 20000, wait = 1 })
	end
	w:advance(600)
	for _, d in ipairs(ds) do ok(d.W.OnNetwork() and d.W.CHANNEL ~= chan(d).Name(1), d.player.name .. " speaks on another name") end
	local r = T.rider(w, RIDER)
	full(r)
	r.W.UI.Show("home")
	ok(until_(w, 300, function() return lists(r, ds) == 2 end), "a new rider lists both, not " .. lists(r, ds))
	T.clean(w)
end)

test("297 spread: what others say on a stop moves nobody: only a question is answered, once a minute for each player", function()
	local w = world(5)
	local ds = drivers(w, 1)
	local d = ds[1]
	shutFirst(w, d, 5)
	w:advance(1300)
	local stop
	for _, e in ipairs(d.player.channels) do if spread(d).isName(e.name) then stop = e.name end end
	ok(stop, "setup: she waits on a stop")
	w:addBot("Bob Loud", { spot = "Orgrimmar", class = "MAGE" })
	local before, known = d.W.CHANNEL, 0
	for _ in pairs(d.W.drivers) do known = known + 1 end
	for _, text in ipairs({ "D~1~Ratchet~1413~500~500~90000~~open~1~4", "X~1", "K~1~Some Body~Other Body", "C~1~x" }) do w:inject("Bob Loud", text, "CHANNEL", d, nil, stop) end
	w:advance(5)
	eq(d.W.CHANNEL, before, "her name is the same")
	local after = 0
	for _ in pairs(d.W.drivers) do after = after + 1 end
	eq(after, known, "and so is her list")
	local mark = #w.addonLog
	for i = 1, 10 do w:inject("Bob Loud", "Q~1~~~~~~~" .. d.W.VERSION .. "~ab" .. (i + 9), "CHANNEL", d, nil, stop) w:advance(2) end
	local n = 0
	for i = mark + 1, #w.addonLog do local m = w.addonLog[i] if m.from == d.player.name and m.chatType == "WHISPER" and m.text:find("^D~") then n = n + 1 end end
	eq(n, 1, "ten questions in 20 s: one answer")
	T.clean(w)
end)

test("297 spread: a rider who met her drivers on a stop tells the next new rider their names", function()
	local w = world(5)
	-- (the first eighteen names work for riders and for no driver)
	local first = T.driver(w, "Zed Quiet")
	local r
	for i = 1, 18 do w:disableChannel(chan(first).Name(i), function(c) return c ~= r end) end
	local ds = drivers(w, 2)
	w:advance(600)
	r = T.rider(w, RIDER)
	r.W.UI.Show("home")
	ok(until_(w, 420, function() return lists(r, ds) == 2 end), "setup: she met them")
	ok(until_(w, 60, function() return r.W.OnNetwork() end), "setup: she is on a name of the walk")
	w:addBot("Bea Newer", { spot = "Orgrimmar", class = "MAGE" })
	local mark = #w.addonLog
	-- (a question of a new rider on the name she is on)
	w:inject("Bea Newer", "Q~1~~~~~~~" .. r.W.VERSION .. "~ab12", "CHANNEL", r, nil, r.W.CHANNEL)
	w:advance(8)
	local told
	for i = mark + 1, #w.addonLog do local m = w.addonLog[i] if m.from == RIDER and m.chatType == "WHISPER" and m.text:find("^K~") then told = m.text end end
	ok(told and told:find("Ashvale"), "a K with a driver's name, not " .. tostring(told))
	T.clean(w)
end)

test("297 spread: updated and only /reload typed (the new file is not loaded yet): no Lua error, the driver is found, and the game names the missing part", function()
	local w = world(41)
	local function old(addon, file, text) if addon == "Wuber" and file:gsub("\\", "/") == "Net/ChannelSpread.lua" then return "" end return text end -- (as the game does it: the old file list)
	local d = w:addClient("Dria Ashvale", { spot = "Ratchet", class = "WARLOCK", rewrite = old })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 100000, rewrite = old })
	d.W.Char().frontDoor, r.W.Char().frontDoor = true, true
	T.settle(w, 10)
	ok(d.W.modules["Net.ChannelSpread"] == nil, "setup: not loaded")
	T.goOnline(d, { price = 20000 })
	w:advance(30)
	r.W.UI.Show("home")
	ok(until_(w, 60, function() return lists(r, { d }) == 1 end), "she lists the driver")
	w:advance(120)
	for _, c in ipairs({ d, r }) do
		eq(c.W.lastError, nil, c.player.name .. ": no Lua error")
		ok(table.concat(c.W.MissingParts(), ","):find("Net_ChannelSpread", 1, true), c.player.name .. ": the missing part is named")
	end
	T.clean(w)
end)
