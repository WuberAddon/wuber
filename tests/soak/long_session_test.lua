-- tests/soak/long_session_test.lua: a streamer's long session (6-10 hours) in the fake game, checked hour by hour.
--
-- One session, seeded (the same code gives the same run), on the fake game's clock: Ana, a Warlock driver, opens at
-- Undercity with auto-invite on and stays open; a rider with Wuber sits in Orgrimmar; riders without Wuber come and go
-- (they whisper or ask in Trade; Ana invites, summons, they pay and leave); Trade spam every few seconds; Bea, a second
-- driver, opens and closes. 3 zone changes, 2 /reloads and a disconnect:
--   1:30 Ana /reloads; 2:20 the rider goes to Thunder Bluff; 2:30 Ana disconnects (back 90 s later with her saved data:
--   her last window lives 7.5 hours); 4:40 Ana steps to Orgrimmar and back; 5:00 the rider goes back; 7:00 the rider
--   /reloads.
-- Checked every game hour, and hour 1 against the last:
--   * beacons on time: Ana's D leaves on the channel at least every NETK.BEACON_EVERY + NETK.BEACON_JITTER + 10 s;
--   * the rider's client lists her as open, heard in the last 2 minutes, and under "Open now" (W.DriverList.Sorted with
--     free = true; the look waits up to 3 minutes for her queue to empty);
--   * booking works: the rider's W.RequestRide reaches her and she invites within 30 s (cancelled again at once);
--   * timers and tickers do not multiply, no OnUpdate script is added, the chat filters stay as many;
--   * tables stay bounded: the drive's customers, finished rides and recent payments, the heard drivers, and every table
--     reachable from W apart from saved data (entries, hour 2 against the last hour);
--   * CPU a game minute (os.clock of the whole fake world) does not climb: hours 8-10 against hours 1-3 (medians);
--   * no Lua error and no rule violation.
-- 10 game hours of a full game window cost minutes of CPU in the fake, so the session runs as parts of under a minute,
-- each the whole 10 hours with one window in full (the suite shards by test, so the parts run side by side):
--   (a) the driver: Ana loads Core, Net and Drive (her engine: queue, invites, summons, payments, beacons, the drive
--       log), the rider Core and Net (the driver list, booking), Trade spam, all the breaks above;
--   (b) the rider's window: the rider in full (every module, the window opened and shut every hour), Ana and Bea as
--       Net-only drivers (booking: her row hears the rider's request), the rider's breaks;
--   (c) WUBER_LONG_FULL=1 only (about 4 CPU minutes): (a) with Ana in full (her big button floating, the mini console).
-- The fake's clock: OnUpdate scripts step twice a second and a ticker of under a second runs once a second (each still
-- counted), so a part fits.
-- WUBER_LONG_HOURS (default 10), WUBER_LONG_SEED (default 5330), WUBER_LONG_PRINT=1 prints the hourly table.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

local HOURS = tonumber(os.getenv("WUBER_LONG_HOURS") or "") or 10
local SEED = tonumber(os.getenv("WUBER_LONG_SEED") or "") or 5330
local PRINT = os.getenv("WUBER_LONG_PRINT") ~= nil

local ANA, BEA, RIDER = "Ana Smith", "Bea Jones", "Wuber TestCharacter"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the soak's own random numbers (Park-Miller), one stream each, apart from the addon's math.random
local function rng(seed)
	local s = seed % 2147483646 + 1
	local r = {}
	function r.next() s = (s * 16807) % 2147483647 return s / 2147483647 end
	function r.chance(p) return r.next() < p end
	function r.range(a, b) return a + math.floor(r.next() * (b - a + 1)) end
	return r
end

local function count(t)
	local n = 0
	if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
	return n
end

local function upvalue(fn, name)
	local i = 1
	while type(fn) == "function" do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v end
		i = i + 1
	end
end

-- every table reachable from the addon's namespace by a stable path, with its entries (widgets are not walked; functions
-- written in Wuber/ are walked through their upvalues: each module's local tables). Saved data (W.db, WuberDB) is left
-- out: it grows by design, each list with its own cap.
local function addonFn(f)
	local info = debug.getinfo(f, "S")
	return (info and info.source or ""):find("[/\\@]Wuber[/\\]%u%w*[/\\]") ~= nil
end
-- a table's keys in a fixed order: strings, then numbers, each sorted, then the rest. Walked in pairs() order, a table
-- reached by two paths took whichever the walk met first, and that order changes with the table addresses: after the
-- rider's /reload the same 315 Settings search rows were named W.UI.settings.index at hour 10 and another path at hour 2,
-- and looked like growth on a hosted run (the total stayed level).
local KEY_RANK = { string = 1, number = 2, boolean = 3 }
local function keyBefore(a, b)
	local ta, tb = type(a), type(b)
	if ta ~= tb then return (KEY_RANK[ta] or 9) < (KEY_RANK[tb] or 9) end
	if ta == "string" or ta == "number" then return a < b end
	return false
end
local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	if #keys > 1 then table.sort(keys, keyBefore) end
	return keys
end
local function tableMap(W, db)
	local seen, out, total = {}, {}, 0
	-- saved data first: every table in it is left out, however the walk reaches it (W.db, W.Drive.db ...)
	local saved = { db, W.db }
	while #saved > 0 do
		local t = table.remove(saved)
		if type(t) == "table" and not seen[t] then
			seen[t] = true
			for k, v in pairs(t) do
				if type(v) == "table" then saved[#saved + 1] = v end
				if type(k) == "table" then saved[#saved + 1] = k end
			end
		end
	end
	-- the shipped lists first (flight masters, places): their rows keep one name however a lookup table reaches them. Walked in
	-- pairs() order alone, the same 68 flight masters had another path at hour 10 than at hour 2 and looked like growth.
	-- a FIFO with its own tail count: the walk sets queue[head] = nil as it goes, and # of a table with nils at its front
	-- may be any border (0 included), so queue[#queue + 1] could land behind head and the walk dropped whole subtrees,
	-- a different set each hour (the settings search rows were counted at hour 10 and lost at hour 2 on a hosted run)
	-- (the queue's end is counted, never #queue: the walk sets each slot it took to nil, and # of a table with holes may
	-- give any border, so an entry could land in a slot already passed and its table go uncounted that hour: Theme.Tokens'
	-- regSeq was left out at some hours and looked like 384 new entries at the last)
	local queue, head, tail = { { W.TAXI, "W.TAXI" }, { W.PLACES, "W.PLACES" }, { W, "W" } }, 1, 3
	local function push(v, path) tail = tail + 1 queue[tail] = { v, path } end
	while queue[head] do
		local t, path = queue[head][1], queue[head][2]
		queue[head] = nil
		head = head + 1
		if not seen[t] then
			seen[t] = true
			if type(t) == "function" then
				if addonFn(t) then
					local info = debug.getinfo(t, "S")
					local where = (info.short_src or "?"):match("([^/\\]+)$") .. ":" .. tostring(info.linedefined)
					local i = 1
					while true do
						local n, v = debug.getupvalue(t, i)
						if not n then break end
						if (type(v) == "table" or type(v) == "function") and not seen[v] then push(v, where .. "^" .. n) end
						i = i + 1
					end
				end
			elseif not S[t] then
				-- keys in a fixed order (sortedKeys): a table reached by two paths is named by the same one every hour
				local keys = sortedKeys(t)
				local n = #keys
				for i = 1, n do
					local k = keys[i]
					local v = t[k]
					local kp = type(k) == "string" and k or (type(k) == "number" and "#" or "<key>")
					if (type(v) == "table" or type(v) == "function") and not seen[v] then push(v, path .. "." .. kp) end
					if (type(k) == "table" or type(k) == "function") and not seen[k] then push(k, path .. ".<key>") end
				end
				total = total + n
				out[path] = (out[path] or 0) + n
			end
		end
	end
	return out, total
end

-- Tables that grow through a long session by design, each to a cap of its own (or made once, at first use, from a fixed
-- list): left out of the growth check, named here with the cap.
local CAPPED = {
	{ "^W%.net%.minutes", "Net.Base's netreport rows: one a minute, NETK.COUNT_MINUTES (24 h) at most" },
	{ "%^keyOf$", "Core.Runtime's W.Key cache: 4000 spellings, then it starts again" },
	{ "%^askedAt$", "Drive.AutoReply: DR.REPLY_MAX askers" },
	{ "%^unsureSeen", "Drive.Careful: 400 lines" },
	{ "%^NAME_INFO$", "Drive.Places: one row a place name, made at first use" },
	{ "%^NOT_PLACE$", "Drive.Places: a fixed word list, made at first use" },
	{ "%^SINGLES$", "Drive.Places: the one-word place names, made at first use" },
	{ "%^FILLER$", "Drive.Careful: a fixed word list, made at first use" },
}
local function capped(path)
	for _, c in ipairs(CAPPED) do if path:find(c[1]) then return true end end
	return false
end
local function uncapped(map)
	local t = 0
	for p, n in pairs(map) do if not capped(p) then t = t + n end end
	return t
end

-- the biggest growths between two maps (the capped tables apart), for a failure message
local function grew(a, b, top)
	local list = {}
	for p, n in pairs(b) do if n > (a[p] or 0) and not capped(p) then list[#list + 1] = { p, a[p] or 0, n } end end
	table.sort(list, function(x, y) return (x[3] - x[2]) > (y[3] - y[2]) end)
	local parts = {}
	for i = 1, math.min(top, #list) do parts[#parts + 1] = ("%s %d->%d"):format(list[i][1], list[i][2], list[i][3]) end
	return table.concat(parts, ", ")
end

-- a closed window's widgets are freed (the game frees the old UI; the fake keeps every window it made)
local function retire(old)
	for i = #H.made, 1, -1 do if H.made[i] == old then table.remove(H.made, i) end end
	for _, obj in ipairs(old.widgets or {}) do S[obj] = nil end
	old.widgets, old.frames, old.animGroups, old.updaters, old.fired = {}, {}, {}, {}, {}
end

-- a timer's own function (through C_Timer's and W.After's / W.Every's wrappers) as "file:line/every"
local function timerLabel(t)
	local fn, every = t.fn, t.every
	for _ = 1, 3 do
		local inner = upvalue(fn, "fn")
		local d = upvalue(fn, "delay")
		if type(d) == "number" then every = d end
		if type(inner) ~= "function" then break end
		fn = inner
	end
	local info = type(fn) == "function" and debug.getinfo(fn, "S")
	return (info and ((info.short_src or "?"):match("[^/\\]*$") .. ":" .. tostring(info.linedefined)) or "?") .. (every and ("/" .. every) or "")
end
local function timersOf(w, c)
	local n, kinds = 0, {}
	for _, t in ipairs(w.timers) do
		if t.client == c and not t.cancelled then
			n = n + 1
			local k = timerLabel(t)
			kinds[k] = (kinds[k] or 0) + 1
		end
	end
	return n, kinds
end
local function kindsGrew(a, b)
	local parts = {}
	for k, n in pairs(b) do if n > (a[k] or 0) then parts[#parts + 1] = k .. " " .. (a[k] or 0) .. "->" .. n end end
	table.sort(parts)
	return table.concat(parts, ", ")
end
local function runningUpdates(c)
	local n = 0
	for _, f in ipairs(c.updaters or {}) do
		local s = S[f]
		local okV, v = pcall(f.IsVisible, f)
		if s and s.scripts and s.scripts.OnUpdate and okV and v then n = n + 1 end
	end
	return n
end
local function filtersOf(c)
	local n = 0
	for _, list in pairs(c.chatFilters or {}) do n = n + #list end
	return n
end

local function noErrors(w, where)
	eq(#w.errors, 0, where .. ": Lua errors (" .. T.list(w.errors, "\n") .. ")")
	eq(#w.violations, 0, where .. ": violations (" .. T.list(w.violations, "\n") .. ")")
end

local SPAM = {
	"WTS [Runecloth] x20 cheap", "LF healer for Strat", "WTB [Black Lotus] pst", "LF2M BRD", "selling ports to TB pst",
	"anyone summon UC?", "WTS summons to UC 5g", "LFM ZG need tank", "LF enchanter crusader", "guild recruiting pst",
}

local function median(list)
	local s = {}
	for i, v in ipairs(list) do s[i] = v end
	table.sort(s)
	return s[math.floor((#s + 1) / 2)] or 0
end

-- o.ana: "engine" (Core, Net, Drive), "net" (Core and Net, a Net-only driver) or "full"; o.rider: "light" or "full";
-- o.bea: a second driver; o.bots: riders without Wuber and Trade spam; o.anaBreaks / o.riderBreaks: the breaks
local ENGINE_FOLDERS = { Core = true, Net = true, Drive = true }
local function engineRewrite(addon, file, text)
	if addon ~= "Wuber" then return text end
	local top = file:match("^([^\\/]+)[\\/]")
	return (top and ENGINE_FOLDERS[top]) and text or ""
end

local function session(o)
	local Swarm = dofile((T.dir or "tests") .. "/lib/swarm.lua")(H)
	local RIDERS, SPAMR, BEAR = rng(SEED), rng(SEED + 1), rng(SEED + 2)
	math.randomseed(SEED)
	local w = T.newWorld({ frameStep = 0.5 })
	local clock0 = os.clock()
	local win = {}
	-- each window as its mode makes it (also after a disconnect: saved data kept)
	local function makeAna(saved)
		local c
		if o.ana == "net" then
			c = Swarm.addClient(w, ANA, { light = true, driver = true, spot = SPOT, saved = saved })
		elseif o.ana == "engine" then
			c = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", rewrite = engineRewrite, allowMissing = true, saved = saved })
		else
			c = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = saved })
		end
		c.W.UI = c.W.UI or {}
		return c
	end
	local function makeRider(saved)
		if o.rider == "light" then return Swarm.addClient(w, RIDER, { light = true, spot = "Orgrimmar", class = "MAGE", money = 5000000, saved = saved }) end
		return w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 5000000, saved = saved })
	end
	win[ANA] = makeAna()
	win[RIDER] = makeRider()
	if o.bea then win[BEA] = Swarm.addClient(w, BEA, { light = true, driver = true, spot = "Orgrimmar" }) end
	T.settle(w)
	local faction = win[ANA].player.faction or "Horde"
	local NETK = win[ANA].W.NETK or {}
	local BEACON_MAX = (NETK.BEACON_EVERY or 60) + (NETK.BEACON_JITTER or 10) + 10
	local function openAna()
		local W = win[ANA].W
		if o.ana == "net" then
			W.SetDriving(true)
			return true
		end
		W.Char().wizard = true
		local D = W.Drive
		D.SetDest(SPOT)
		D.opts().autoInvite = true
		return D.SetOpen(true)
	end
	local function anaOpen()
		local W = win[ANA].W
		if o.ana == "net" then return W.Char().drive == true end
		return W.Drive.IsOpen()
	end
	ok(openAna(), "setup: Ana opens")
	w:advance(5)
	noErrors(w, "setup")

	-- the fake's clock: a ticker of under a second runs once a second (looked at every minute: new tickers too)
	local function coarse()
		for _, t in ipairs(w.timers) do
			if t.every and t.every < 1 then t.every = 1 end
		end
	end

	local counts = { asked = 0, invited = 0, summoned = 0, paid = 0, gaveUp = 0, spam = 0, beaOpen = 0, beaClose = 0, reopened = 0, windowOpens = 0 }
	local riders, nRider = {}, 0
	local function inDriverGroup(name)
		local g, p = w:player(ANA).group, w:player(name)
		return g ~= nil and p ~= nil and p.group == g
	end
	local function newRider()
		nRider = nRider + 1
		local name = ("Rider%sx%d"):format(string.char(65 + (nRider % 26)), nRider)
		w:addBot(name, { spot = "Orgrimmar", acceptsInvites = true, faction = faction })
		riders[#riders + 1] = { name = name, at = w.time, state = "asked" }
		if RIDERS.chance(0.5) then w:botWhisper(name, win[ANA], "summon to uc pls")
		else w:chatFrom(name, "lf summon uc", "CHANNEL", "Trade", faction) end
		counts.asked = counts.asked + 1
	end
	local function stepRider(r)
		local age = w.time - r.at
		if r.state == "asked" then
			if inDriverGroup(r.name) then r.state, r.at = "grouped", w.time counts.invited = counts.invited + 1
			elseif age > 600 then r.state = "done" counts.gaveUp = counts.gaveUp + 1 end
		elseif r.state == "grouped" and age >= 10 then
			local D = win[ANA].W.Drive
			D.Do("CAST", r.name) w:advance(2) D.Do("END", r.name, 1)
			w:move(r.name, SPOT)
			r.state, r.at = "arrived", w.time counts.summoned = counts.summoned + 1
		elseif r.state == "arrived" and age >= 6 then
			local bot, me = w:player(r.name), w:player(ANA)
			if not bot.trade and not me.trade then w:openTrade(bot, me) end
			if bot.trade and bot.trade == me.trade then
				w:typeTradeMoney(bot, 0, 60, 0) w:tradeAccept(bot) w:tradeAccept(me)
				if bot.trade then w:tradeCancel(bot) else counts.paid = counts.paid + 1 end
			end
			r.state, r.at = "leaving", w.time
		elseif r.state == "leaving" and age >= 8 then
			r.state = "done"
		end
		if r.state == "done" and not r.gone then
			r.gone = true
			local bp = w:player(r.name)
			if bp and bp.trade then w:tradeCancel(bp) end
			if bp then bp.acceptsInvites = false end
			if inDriverGroup(r.name) then w:leave(r.name) end
			w:after(120, function()
				local p = w:player(r.name)
				if p and not p.group and not p.trade then p.online = false w.players[key(r.name)] = nil end
			end, nil, "long session: rider logs off")
		end
	end

	-- Ana's D on the channel: the longest gap of the hour (a reload or the disconnect starts it again)
	local beacon = { last = nil, maxGap = 0, n = 0 }
	local function readSends()
		for _, e in ipairs(w.addonLog) do
			if e.from == ANA and e.result == 0 and e.chatType == "CHANNEL" and e.text:sub(1, 2) == "D~" then
				if beacon.last then beacon.maxGap = math.max(beacon.maxGap, e.at - beacon.last) end
				beacon.last, beacon.n = e.at, beacon.n + 1
			end
		end
		-- the fake's own records are emptied (they would otherwise be most of the heap by hour 10)
		w.addonLog, w.chatPosts, w.whispers, w.invites = {}, {}, {}, {}
		for _, c in ipairs(w.clients) do
			for _, k in ipairs({ "fired", "removedChannels", "chatShown", "chatLines" }) do
				if type(c[k]) == "table" then for x in pairs(c[k]) do c[k][x] = nil end end
			end
		end
	end
	local function reload(name)
		readSends()
		local old = win[name]
		win[name] = w:reload(old)
		retire(old)
		if name == ANA then
			if o.ana == "net" then Swarm.netOnly(win[ANA]) end
			win[ANA].W.UI = win[ANA].W.UI or {}
			beacon.last = nil
		end
	end
	local function disconnect(name, secs)
		readSends()
		local old = win[name]
		w:logout(old)
		retire(old)
		w:advance(secs)
		local saved = w.savedOf[name]
		win[name] = name == ANA and makeAna(saved) or makeRider(saved)
		w:advance(10)
		if name == ANA then beacon.last = nil end
	end

	-- the hourly look: booking from the rider's window. A driver with the drive engine invites; a Net-only driver's
	-- client hears the request (W.incoming).
	local function book()
		local W = win[RIDER].W
		if not W.RequestRide(key(ANA)) then return nil end
		local t0, g0 = w.time, win[ANA].env.GetTime()
		local function reached()
			if o.ana == "net" then
				for _, x in ipairs(win[ANA].W.incoming or {}) do
					if x.buyerKey == key(RIDER) and (tonumber(x.at) or g0) >= g0 then return true end
				end
				return false
			end
			return inDriverGroup(RIDER)
		end
		while w.time - t0 < 30 and not reached() do w:advance(5) end
		local secs = reached() and (w.time - t0) or nil
		W.CancelRide()
		w:advance(3)
		if inDriverGroup(RIDER) then w:leave(RIDER) end
		w:advance(5)
		return secs
	end

	local events = {}
	if o.anaBreaks then
		events[90] = function() reload(ANA) end                     -- /reload 1
		events[150] = function() disconnect(ANA, 90) end            -- the disconnect
		events[280] = function() w:move(ANA, "Orgrimmar") end       -- zone change 2: Ana steps away ...
		events[285] = function() w:move(ANA, SPOT) end              -- ... and back
	end
	if o.riderBreaks then
		events[140] = function() w:move(RIDER, "Thunder Bluff") end -- zone change 1
		events[300] = function() w:move(RIDER, "Orgrimmar") end     -- zone change 3
		events[420] = function() reload(RIDER) end                  -- /reload 2
	end
	local hours, cpu, spamN = {}, 0, 0
	local minutes = math.floor(HOURS * 60 + 0.5)
	for minute = 1, minutes do
		local c0 = os.clock()
		if events[minute] then events[minute]() end
		coarse()
		for _ = 1, 4 do
			if o.bots then
				if RIDERS.chance(0.08) then newRider() end
				for _, r in ipairs(riders) do if r.state ~= "done" then stepRider(r) end end
				for _ = 1, o.spam or 2 do
					spamN = spamN + 1
					w:chatFrom(("Trader%d"):format(spamN % 150), SPAM[SPAMR.range(1, #SPAM)], "CHANNEL", "Trade", faction)
					counts.spam = counts.spam + 1
				end
			end
			w:advance(15)
		end
		-- Bea opens about every 40 minutes for about 20
		if o.bea then
			local BW = win[BEA].W
			if BW.Char().drive then
				if BEAR.chance(0.05) then BW.SetDriving(false) counts.beaClose = counts.beaClose + 1 end
			elseif BEAR.chance(0.025) then
				BW.SetDriving(true) counts.beaOpen = counts.beaOpen + 1
			end
		end
		-- the rider in full opens the window for a minute every hour (the Home page with the driver list)
		if o.rider == "full" and minute % 60 == 30 then
			win[RIDER].W.UI.Toggle(true) counts.windowOpens = counts.windowOpens + 1
			w:advance(60)
			win[RIDER].W.UI.Toggle(false)
		end
		-- Ana stays open: a player clicks Open again only if it closed
		if not anaOpen() then
			if openAna() then counts.reopened = counts.reopened + 1 end
		end
		if minute % 10 == 0 then
			local keep = {}
			for _, r in ipairs(riders) do if r.state ~= "done" then keep[#keep + 1] = r end end
			riders = keep
		end
		readSends()
		cpu = cpu + (os.clock() - c0)
		if #w.errors > 0 or #w.violations > 0 then noErrors(w, "minute " .. minute) break end
		if minute % 60 == 0 then
			local h = minute / 60
			-- the look waits (up to 3 minutes, no new rider) until Ana has nobody waiting, so she can be under Open now
			for _ = 1, 12 do
				local busy = false
				for _, cu in pairs((win[ANA].W.Drive or {}).customers or {}) do
					if cu.state ~= "done" and cu.state ~= "paid" and cu.state ~= "lead" then busy = true end
				end
				if not busy then break end
				for _, r in ipairs(riders) do if r.state ~= "done" then stepRider(r) end end
				w:advance(15)
			end
			w:advance(5)
			readSends()
			local rc, ac = win[RIDER], win[ANA]
			local d = rc.W.drivers and rc.W.drivers[key(ANA)]
			local openNow = false
			for _, x in ipairs(rc.W.DriverList.Sorted("best", { free = true })) do if x.key == key(ANA) then openNow = true end end
			local AD = ac.W.Drive or {}
			local x = {
				cpuMs = cpu * 1000 / 60, beaconGap = beacon.maxGap, beacons = beacon.n,
				listed = d ~= nil and (d.state == "open" or d.state == "busy"), openNow = openNow,
				heardAge = d and d.heard and (rc.env.GetTime() - d.heard) or -1, queue = d and d.queue,
				book = book(),
				updA = runningUpdates(ac), updR = runningUpdates(rc), filtersA = filtersOf(ac), filtersR = filtersOf(rc),
				customers = count(AD.customers), finished = count(AD.finished),
				recentPaid = AD.HearThank and count(upvalue(AD.HearThank, "recentPaid")) or 0, driversR = count(rc.W.drivers),
			}
			x.timersA, x.kindsA = timersOf(w, ac)
			x.timersR, x.kindsR = timersOf(w, rc)
			collectgarbage("collect")
			x.mapA, x.entriesA = tableMap(ac.W, rawget(ac.env, "WuberDB"))
			x.mapR, x.entriesR = tableMap(rc.W, rawget(rc.env, "WuberDB"))
			x.kb = collectgarbage("count")
			hours[h] = x
			if PRINT then
				print(("LONG %s h%d cpu/min=%.1fms beaconGap=%.0fs D=%d listed=%s openNow=%s heardAge=%.0f book=%s timers A/R=%d/%d upd A/R=%d/%d filters A/R=%d/%d customers=%d finished=%d recentPaid=%d drivers R=%d entries A/R=%d/%d kb=%.0f"):format(
					o.name, h, x.cpuMs, x.beaconGap, x.beacons, tostring(x.listed), tostring(x.openNow), x.heardAge, tostring(x.book),
					x.timersA, x.timersR, x.updA, x.updR, x.filtersA, x.filtersR, x.customers, x.finished, x.recentPaid, x.driversR, uncapped(x.mapA), uncapped(x.mapR), x.kb))
			end
			-- checked inside every hour
			ok(x.beacons > 0 and x.beaconGap <= BEACON_MAX, ("hour %d: Ana's D on the channel at most every %d s (longest gap %.0f s, %d sent)"):format(h, BEACON_MAX, x.beaconGap, x.beacons))
			ok(x.listed and x.heardAge >= 0 and x.heardAge <= 120, ("hour %d: the rider lists Ana as open, heard %.0f s ago"):format(h, x.heardAge))
			ok(x.openNow, ("hour %d: Ana is under Open now on the rider's list (queue %s)"):format(h, tostring(x.queue)))
			ok(x.book ~= nil, ("hour %d: the rider books Ana and the request reaches her within 30 s"):format(h))
			cpu = 0
			beacon.maxGap, beacon.n = 0, 0
		end
	end
	noErrors(w, "end")
	local last = math.floor(HOURS)
	if last >= 3 then
		local h1, h2, hl = hours[1], hours[2], hours[last]
		-- timers and OnUpdate scripts: the last windows against hour 1's
		ok(hl.timersA <= h1.timersA + 3, ("Ana's pending timers: %d at hour 1, %d at hour %d (grew: %s)"):format(h1.timersA, hl.timersA, last, kindsGrew(h1.kindsA, hl.kindsA)))
		ok(hl.timersR <= h1.timersR + 3, ("the rider's pending timers: %d at hour 1, %d at hour %d (grew: %s)"):format(h1.timersR, hl.timersR, last, kindsGrew(h1.kindsR, hl.kindsR)))
		ok(hl.updA <= h1.updA and hl.updR <= h1.updR, ("running OnUpdate scripts (Ana/rider): %d/%d at hour 1, %d/%d at hour %d"):format(h1.updA, h1.updR, hl.updA, hl.updR, last))
		eq(hl.filtersA, h1.filtersA, "Ana's chat filters, hour 1 against the last")
		eq(hl.filtersR, h1.filtersR, "the rider's chat filters, hour 1 against the last")
		-- the named tables
		ok(hl.customers <= 12, ("Ana's customer rows at hour %d: %d"):format(last, hl.customers))
		ok(hl.finished <= 60, ("Ana's finished rides kept at hour %d: %d (only the last 30 minutes are read)"):format(last, hl.finished))
		ok(hl.recentPaid <= 10, ("Ana's recent payments kept at hour %d: %d (only the last 2 minutes are read)"):format(last, hl.recentPaid))
		ok(hl.driversR <= 4, ("drivers the rider holds at hour %d: %d"):format(last, hl.driversR))
		-- everything reachable from W (saved data and the capped tables apart): hour 2 (caches warm) against the last, in
		-- all and table by table
		for _, who in ipairs({ { "Ana", "mapA" }, { "the rider", "mapR" } }) do
			local a, b = h2[who[2]], hl[who[2]]
			local base, now = math.max(uncapped(h1[who[2]]), uncapped(a)), uncapped(b)
			ok(now <= base * 1.05 + 1000, ("%s's tables: %d entries at hour 2, %d at hour %d (grew: %s)"):format(who[1], base, now, last, grew(a, b, 8)))
			local big = {}
			for p, n in pairs(b) do
				if not capped(p) and n - (a[p] or 0) > 300 then big[#big + 1] = ("%s %d->%d"):format(p, a[p] or 0, n) end
			end
			table.sort(big)
			eq(#big, 0, ("%s: tables that grew by more than 300 entries from hour 2 to hour %d (%s)"):format(who[1], last, table.concat(big, ", ")))
		end
		-- CPU: the last three hours against the first three (medians: one busy hour is not a climb)
		local first, lastThree = {}, {}
		for h = 1, 3 do first[#first + 1] = hours[h].cpuMs end
		for h = last - 2, last do lastThree[#lastThree + 1] = hours[h].cpuMs end
		ok(median(lastThree) <= median(first) * 1.5 + 5, ("CPU a game minute: %.0f ms in hours 1-3, %.0f ms in hours %d-%d"):format(median(first), median(lastThree), last - 2, last))
	end
	if PRINT then
		local cs = {}
		for k, v in pairs(counts) do cs[#cs + 1] = k .. "=" .. v end
		table.sort(cs)
		print(("LONG %s counts %s cpuTotal=%.1fs"):format(o.name, table.concat(cs, " "), os.clock() - clock0))
		if last >= 2 then
			print(("LONG %s grew A %s"):format(o.name, grew(hours[2].mapA, hours[last].mapA, 12)))
			print(("LONG %s grew R %s"):format(o.name, grew(hours[2].mapR, hours[last].mapR, 12)))
		end
	end
	if o.bots then ok(counts.invited >= 10 and counts.paid >= 10, ("the session had rides: %d invited, %d paid"):format(counts.invited, counts.paid)) end
	T.clean(w)
end

test("long session soak (a): the driver's engine under traffic, " .. HOURS .. " h (seed " .. SEED .. ")", function()
	session({ name = "a", ana = "engine", rider = "light", bots = true, spam = 2, anaBreaks = true, riderBreaks = true })
end)

test("long session soak (b): the rider's window, " .. HOURS .. " h (seed " .. SEED .. ")", function()
	session({ name = "b", ana = "net", rider = "full", bea = true, riderBreaks = true, anaBreaks = true })
end)

if os.getenv("WUBER_LONG_FULL") then
	test("long session soak (c): the driver's full window under traffic, " .. HOURS .. " h (seed " .. SEED .. ")", function()
		session({ name = "c", ana = "full", rider = "light", bea = true, bots = true, spam = 3, anaBreaks = true, riderBreaks = true })
	end)
end
