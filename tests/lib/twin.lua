-- tests/lib/twin.lua: scripted rides played with two Wubers: this tree's, and the one of the last main commit merged in
-- (tests/lib/baseline.lua). Used by tests/oldnew/.
--
--   local X = dofile(T.dir .. "/lib/twin.lua")(T)
--   X.same(name, script, want)   a test: the script played by old windows only and by new windows only must send the same
--                                bytes, in the same order, and leave the same game behind (X.differ says what is compared)
--   X.world(sides, opts)         a world whose windows load either Wuber: sides[player name] or sides.all = "old" | "new"
--   X.play(side, script)         one run; X.differ(a, b): nil, or the first difference in words
--   WUBER_TWIN_SHOW=1 prints everything each run sent (to look at, never needed).
--   X.sent(w, from, prefix)      a player's addon messages; X.kinds(w, prefix, from): their kinds, counted
--
-- A script is function(w, X): it adds its windows (T.driver, T.rider, w:addClient) and acts only through what a player or the
-- game does: a click where a button is drawn, a trade, a summon, or a name that never changes (CODE-RULES.md "Module rules").
-- It must not read a screen's own tables: those are what version 3 rebuilds.
--
-- What is held still, so that a difference can only come from the code:
--   the clock      the fake game's own (tests/harness.lua)
--   random numbers every folder of the addon (Net, Drive, UI...) of every player draws from a row of its own, decided by the
--                  player, the folder and the seed. With one row for all (math.random), one new sparkle on a screen would
--                  move every later network delay; with one a file, a file cut in two would.
--                  Net/ChannelScale.lua has its own: since 2.9.11 it also says a driver's row on the second channel name, and
--                  one draw for that must not move the moment a driver answers a rider
--   the stops      (3.0.0) an open driver waits on three stops from the start of the shift (Net.ChannelSpread), main's after twenty
--                  minutes without a ride: off on both sides of a "same bytes" run, for their questions move other messages by
--                  parts of a second. That nothing else changes with them: tests/v297/spread_test.lua. To go once main has them
--   the version    both sides say the same one in a "same bytes" run: X.NEXT, version 3.0.0 or this tree's own when that is
--                  later, so that code which waits for "from 3.0.0 on" runs here before players get it; a mixed ride keeps
--                  each side's own
--
-- As in the shipped addon, not as most older tests have it (their switches are in tests/harness.lua): riders and drivers are in
-- Simple mode (opts.advanced: Advanced), Open needs a crew of three, channel names are walked and slotted. Still the harness's
-- own: the window stays folded (opts.wide: the room to unfold), and the questions before a character's first Open are not asked
-- (tests/youdecide/ is about them).
return function(T)
	local X = {}
	local H, eq, ok = T.H, T.eq, T.ok
	local Base = dofile(T.dir .. "/lib/baseline.lua")(T)
	X.Base = Base
	X.allowed = dofile(T.dir .. "/oldnew/allowed.lua")

	-- what every window of a "same bytes" run says it is
	X.OWN = (T.readFile(H.ADDONS.Wuber .. "/Core/Base.lua") or ""):match('\nW%.VERSION = "(%d+%.%d+%.%d+)') or error("no W.VERSION in this tree", 0)
	do
		local major = tonumber(X.OWN:match("^%d+"))
		X.NEXT = major >= 3 and X.OWN or "3.0.0"
	end

	-- how much later or sooner a message may leave and still be the same message (seconds)
	X.SLACK = 0.25

	---------------------------------------------------------------------------
	-- Random numbers
	---------------------------------------------------------------------------

	local function generator(seedText)
		local x = 7
		for i = 1, #seedText do x = (x * 131 + seedText:byte(i)) % 2147483646 end
		x = x + 1
		for _ = 1, 5 do x = (x * 16807) % 2147483647 end
		return function(a, b)
			x = (x * 16807) % 2147483647
			local r = (x - 1) / 2147483646
			if a == nil then return r end
			if b == nil then a, b = 1, a end
			if a > b then error("bad argument to 'random' (interval is empty)", 3) end
			return a + math.floor(r * (b - a + 1))
		end
	end

	local function ownRandom(env, client, seed)
		local rows = {}
		local function random(...)
			local part
			for level = 2, 5 do -- (a tail call hides one level)
				local info = debug.getinfo(level, "S")
				if not info then break end
				local file = info.source:gsub("\\", "/")
				part = file:match("/Wuber/(Net/ChannelScale)%.lua") or file:match("/Wuber/([%w_]+)/")
				if part then break end
			end
			part = part or "?"
			local row = rows[part]
			if not row then
				row = generator(client.player.name .. "|" .. part .. "|" .. seed)
				rows[part] = row
			end
			return row(...)
		end
		rawset(env, "math", setmetatable({ random = random }, { __index = math }))
		rawset(env, "random", random)
		rawset(env, "fastrandom", random)
	end

	---------------------------------------------------------------------------
	-- Worlds
	---------------------------------------------------------------------------

	-- A window really runs the Wuber it is meant to: every file of its own list loaded, from its own folder
	local PROBES = { { "RequestRide" }, { "CancelRide" }, { "Booking", "Start" }, { "Bounty", "Pin" }, { "Drive", "Plan" }, { "Drive", "Send" },
		{ "UI", "SyncSecure" }, { "Eats", "PlaceOrder" } }
	local function proveSide(c, side, oldDir)
		local who = c.player.name .. " (" .. side .. ")"
		if not c.W then error(who .. ": no Wuber loaded", 0) end
		if c.skipped and #c.skipped > 0 then error(who .. ": files left out while loading: " .. table.concat(c.skipped, ", "), 0) end
		local want = (side == "old" and oldDir or H.ADDONS.Wuber):gsub("\\", "/") .. "/"
		for _, path in ipairs(PROBES) do
			local v = c.W
			for _, k in ipairs(path) do v = type(v) == "table" and v[k] or nil end
			if type(v) ~= "function" then error(who .. ": W." .. table.concat(path, ".") .. " is no function", 0) end
			local src = debug.getinfo(v, "S").source:gsub("\\", "/"):gsub("^@", "")
			if src:sub(1, #want) ~= want then error(who .. ": W." .. table.concat(path, ".") .. " comes from " .. src .. ", not from " .. want, 0) end
		end
	end

	-- opts: tradeOrder and clubs (H.NewWorld), seed, advanced, wide, locale (World:setLocale: every window's language), and
	-- version, what every window says it is: "own" (what it was built as), a version, { old =, new = } of these; left out: X.NEXT.
	-- rewrite: World:addClient's, for every window.
	function X.world(sides, opts)
		opts = opts or {}
		local oldDir = Base.dir()
		local w = T.newWorld({ seed = 42, helperEvents = true, tradeOrder = opts.tradeOrder, clubs = opts.clubs })
		local function versionOf(side)
			local v = opts.version
			if type(v) == "table" then v = v[side] or "own" end
			if v == nil then v = X.NEXT end
			return v ~= "own" and v or nil
		end
		if opts.locale then w:setLocale(opts.locale) end
		-- the trade window's steps, which the fake game does not keep: opened by whom, accepted over which money, closed
		w.tradeSteps = {}
		local function step(p, words) w.tradeSteps[#w.tradeSteps + 1] = { at = w.time, by = p.name, words = words } end
		local open, accept, cancel = w.openTrade, w.tradeAccept, w.tradeCancel
		function w:openTrade(a, b)
			local done = open(self, a, b)
			step(a.player or a, "opens with " .. (b.player or b).name .. (done and "" or ": refused"))
			return done
		end
		function w:tradeAccept(p, ...)
			p = p.player or p
			local t, sums = p.trade, {}
			for name, copper in pairs(t and t.money or {}) do sums[#sums + 1] = name .. " gives " .. copper end
			table.sort(sums)
			step(p, "accepts: " .. table.concat(sums, ", "))
			return accept(self, p, ...)
		end
		function w:tradeCancel(p, ...)
			p = p.player or p
			if p.trade then step(p, "closes") end
			return cancel(self, p, ...)
		end
		local add = w.addClient
		w.sideOf = {}
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		w.addClient = function(self, name, o)
			local own = {}
			for k, v in pairs(o or {}) do own[k] = v end
			local side = sides[name] or sides.all
			if side ~= "old" and side ~= "new" then error("X.world: which Wuber does " .. name .. " run?", 2) end
			own.addonDirs = side == "old" and { Wuber = oldDir } or nil
			own.version = versionOf(side)
			own.allowMissing = false
			own.simple = not opts.advanced
			own.crewRule = true
			own.wide = opts.wide or own.wide
			own.rewrite = opts.rewrite or own.rewrite
			local prepare = own.prepare
			own.prepare = function(env, client)
				ownRandom(env, client, opts.seed or 1)
				if prepare then prepare(env, client) end
			end
			local c = add(self, name, own)
			proveSide(c, side, oldDir)
			c.W.db.firstOpen = nil -- (3.0.0: the window opens by itself at a new player's first login and asks who drives; tests/v3_first_open/)
			c.side = side
			self.sideOf[name] = side
			-- (3.0.0: see "the stops" above; a mixed ride keeps them)
			local stops = sides.all and c.W.Mod("Net.ChannelSpread")
			if stops then stops.on = function() return false end end
			return c
		end
		return w
	end

	-- While old windows run, the fake game must know their files as an addon's (its rules for lines sent without a click name
	-- the file that sent them), and must not look for their pictures, which are not unpacked.
	local function withOld(fn)
		local before, check = H.ADDONS.WuberBefore, H.checkFile
		local oldDir = Base.dir()
		H.ADDONS.WuberBefore = oldDir
		H.checkFile = function(client, ...)
			if client.addonDirs and client.addonDirs.Wuber == oldDir then return true end
			return check(client, ...)
		end
		local good, err = xpcall(fn, function(e) return type(e) == "string" and debug.traceback(e, 2) or e end)
		H.ADDONS.WuberBefore, H.checkFile = before, check
		if not good then error(err, 0) end
	end
	X.withOld = withOld

	---------------------------------------------------------------------------
	-- What a run did
	---------------------------------------------------------------------------

	local function show(v) return v == nil and "-" or tostring(v) end
	local function printable(s) return (tostring(s):gsub("[%c\127-\255]", function(c) return ("\\%03d"):format(c:byte()) end)) end

	-- Everything that left a window, one list per player and kind of road, each { at, words }: addon messages (road, target,
	-- channel, the game's answer), whispers, chat lines, the clicks' macros, invites, summons, trades. And how the game ended: who is
	-- in which group, everybody's money and shards, trades, casts, each rider's ride, and what each window wrote in its books
	-- (rides driven, takings, tips, stars got; trips ridden and what they cost).
	function X.record(w)
		local rows, order = {}, {}
		local function put(who, road, at, words)
			local id = show(who) .. ", " .. road
			if not rows[id] then rows[id] = {} order[#order + 1] = id end
			rows[id][#rows[id] + 1] = { at = at, words = printable(words) }
		end
		for _, e in ipairs(w.addonLog) do
			put(e.from, "addon messages", e.at, table.concat({ e.prefix, e.chatType, "to " .. show(e.target), "channel " .. show(e.channel),
				"answer " .. show(e.result), e.text }, " | "))
		end
		for _, e in ipairs(w.whispers) do put(e.from, "whispers", e.at, "to " .. e.to .. " (" .. show(e.how) .. ") | " .. e.text) end
		for _, e in ipairs(w.chatPosts or {}) do put(e.from, "chat lines", e.at, show(e.kind) .. " " .. show(e.channel) .. " (" .. show(e.how) .. ") | " .. e.text) end
		for _, e in ipairs(w.macros) do put(e.by, "clicked macros", e.at, e.text) end
		for _, e in ipairs(w.invites) do put(e.from, "invites", e.at, e.to) end
		for _, e in ipairs(w.summons) do put(e.by, "summons", e.at, e.to) end
		for _, e in ipairs(w.tradeSteps) do put(e.by, "trades", e.at, e.words) end
		local names = {}
		for _, p in pairs(w.players) do names[#names + 1] = p.name end
		table.sort(names)
		local last = {}
		for _, n in ipairs(names) do
			local p = w:player(n)
			local g = p.group
			local members = {}
			for i, m in ipairs(g and g.members or {}) do members[i] = tostring(type(m) == "table" and m.name or m) end
			last[#last + 1] = ("%s: %s, %d copper, %s shards, group %s, led by %s"):format(n, show(p.zone), p.money or 0, show(p.shards), table.concat(members, "+"), show(g and g.leader))
			local W = p.client and p.client.W
			if W then
				local all, shift = W.Drive.Stats()
				last[#last + 1] = ("%s's books: driven %d for %d copper, tips %d; this session %d for %d, tips %d; %d ratings"):format(n, all.rides, all.copper,
					all.tips or 0, shift.rides, shift.copper, shift.tips or 0, #W.Drive.Log().ratings)
				local trips = {}
				for i, t in ipairs(W.db.rides or {}) do trips[i] = show(t.dest) .. " with " .. show(t.driver) .. " for " .. show(t.price) .. (t.stars and ", " .. t.stars .. " stars" or "") end
				last[#last + 1] = n .. "'s trips: " .. (#trips > 0 and table.concat(trips, "; ") or "none")
			end
			local r = W and W.ride
			if r then last[#last + 1] = ("%s's ride: %s with %s, price %s, paid %s, stars %s"):format(n, show(r.state), show(r.driver), show(r.price), show(r.paid), show(r.stars)) end
		end
		last[#last + 1] = ("trades %d, casts %d, failed casts %d, failed whispers %d"):format(w.trades, w.casts, w.failedCasts or 0, w.failedWhispers or 0)
		return { rows = rows, order = order, last = last }
	end

	-- a record in the order things left (the last n of them) and how it ended, one per line
	function X.tell(rec, n)
		local all, out = {}, {}
		for _, id in ipairs(rec.order) do
			for _, e in ipairs(rec.rows[id]) do all[#all + 1] = { at = e.at, n = #all, s = ("%8.2f s  %s: %s"):format(e.at, id, e.words) } end
		end
		table.sort(all, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
		for i = n and math.max(1, #all - n + 1) or 1, #all do out[#out + 1] = all[i].s end
		for _, l in ipairs(rec.last) do out[#out + 1] = l end
		return table.concat(out, "\n")
	end

	-- nil when the two runs are the same, else where they first part (a = the old Wuber's run, b = this tree's)
	function X.differ(a, b)
		local ids, seen, first = {}, {}, nil
		for _, r in ipairs({ a, b }) do for _, id in ipairs(r.order) do if not seen[id] then seen[id] = true ids[#ids + 1] = id end end end
		for _, id in ipairs(ids) do
			local x, y = a.rows[id] or {}, b.rows[id] or {}
			for i = 1, math.max(#x, #y) do
				local p, q = x[i], y[i]
				if not p or not q or p.words ~= q.words or math.abs(p.at - q.at) > X.SLACK then
					local at = math.min(p and p.at or math.huge, q and q.at or math.huge)
					if not first or at < first.at then first = { at = at, id = id, i = i, p = p, q = q, x = #x, y = #y } end
					break
				end
			end
		end
		if first then
			local function line(e) return e and ("%.2f s  %s"):format(e.at, e.words) or "(nothing more)" end
			return ("%s, number %d (old %d, new %d in all)\n  old: %s\n  new: %s"):format(first.id, first.i, first.x, first.y, line(first.p), line(first.q))
		end
		for i = 1, math.max(#a.last, #b.last) do
			if a.last[i] ~= b.last[i] then return "how it ended\n  old: " .. show(a.last[i]) .. "\n  new: " .. show(b.last[i]) end
		end
		return nil
	end

	-- a player's addon messages that left (prefix WUBER or WUBERT, any kind or one)
	function X.sent(w, from, prefix, kind)
		local out = {}
		for _, e in ipairs(w.addonLog) do
			if (not from or e.from == from) and e.prefix == prefix and e.result == 0 and (not kind or e.text:match("^([^~]*)") == kind) then out[#out + 1] = e end
		end
		return out
	end

	-- "R", "S:paid" (the word after the ride's id), "WUBERT.CFG" ... of a finished run, as a set with counts
	function X.kinds(w)
		local out = {}
		local function add(k) out[k] = (out[k] or 0) + 1 end
		for _, e in ipairs(w.addonLog) do
			if e.result == 0 then
				local f = T.fields(e)
				if e.prefix == "WUBER" then
					add(f[1])
					for i = 3, #f do if f[i]:match("^%l%l+$") or (f[1] == "O" and i == 3) then add(f[1] .. ":" .. f[i]) end end
				else add(e.prefix .. "." .. f[1]) end
			end
		end
		return out
	end

	-- runs a script; when it stops, the last things that left the windows are told with the error
	function X.act(w, script, who)
		local good, err = xpcall(function() script(w, X) end, function(e) return type(e) == "string" and debug.traceback(e, 2) or e end)
		if good then return end
		error(("%s Wuber, at %.2f s: %s\nwhat was sent last:\n%s"):format(who, w.time, tostring(err), X.tell(X.record(w), 25)), 0)
	end

	-- What this tree has and main has not yet, kept quiet while the messages are compared: it would add its own questions to every
	-- script. { file, its text, what it becomes }. Once main has the file the line goes (a test in a_allowed_test.lua says so). Old and new
	-- in one ride (m_mixed_test.lua) play with it.
	-- rule = true: main has the file, but not this rule of it, one that only moves messages by a moment, in every script. Why it is there
	-- and the test it has of its own are said here; the line goes once main has the text.
	-- PLAINLY: the two Drive/Queue.lua lines below switch the new guild rule OFF in this comparison (a whisper of a guild member books again,
	-- and every ride counts as booked), so nothing in tests/oldnew/ says that "free only when booked through Wuber" works. That is tested in
	-- tests/v3_guild_rides/driver_test.lua, crew_test.lua and rider_test.lua, and how such a ride ends in the last test of
	-- tests/oldnew/g_free_test.lua.
	X.LATER = {
		-- (3.0.0) while a rider's request waits, three of the four turns stay free for ride messages, so a driver's row goes a second
		-- later and a yes at once (tests/v300/whole_rows_test.lua, "a rider's ride never waits behind the answers")
		{ "Net/Transport.lua", "NETK.RIDE_ROOM = 3", "NETK.RIDE_ROOM = 0", rule = true },
		-- (3.0.0) the word that a ride is free goes beside the ride's step, never in its place, so a free ride's steps all arrive and what
		-- follows them comes up to a second later (tests/v300/mends_c_net_test.lua; with a rider of main's: mends_c_mixed_test.lua)
		{ "Net/Transport.lua", 'if word == "gift" or word == "crew" then', "if false then", rule = true },
		-- (3.0.0) the second a rider listens before her first question counts from when she is in the channel, not from the first look at it
		-- (tests/net/cold_ask_test.lua, "the second a rider listens")
		{ "Net/ChannelSlots.lua", "at = math.max(t - K.COLD_LISTEN, math.min(t, S.inSince[l] or t))", "at = t", rule = true },
		-- (3.0.0) a guild member's whisper alone books nothing any more, the request beside it does, a moment later, and only a ride booked
		-- through Wuber is free (tests/v3_guild_rides/driver_test.lua; how such a ride ends: the last test of tests/oldnew/g_free_test.lua)
		{ "Drive/Queue.lua", "local line = DR.WuberLine(text) and not DR.CrewRideKey(key)",
			"local line = DR.WuberLine(text) and not DR.CrewRideKey(key) and not DR.GuildHouseFree(sender)", rule = true },
		{ "Drive/Queue.lua", "booked = booked,", "booked = true,", rule = true },
		{ "Net/Rides.lua", "(not fromDriver or r.fareToCome)", "(not fromDriver)", rule = true }, -- (they join with the driver's yes: tests/v300/fare_as_read_test.lua)
		-- (3.0.0) an open driver whose window is shown asks for the list as a rider does (tests/v300/driver_sees_list_test.lua)
		{ "Net/RingRider.lua", "if not Mod.listsOn() or not uiShown() then return false end", "if not Mod.listsOn() or amOpen() or not uiShown() then return false end", rule = true },
		-- (3.0.0) riders in the group hear their place in the order of the summons; each such whisper takes a turn of the second
		-- (tests/v300/place_and_trade_test.lua)
		{ "Drive/Net.lua", "if n > 0 or r.posAt then", "if false then", rule = true },
		-- (3.0.0) "Remove riders after the thanks" is "At once" by default, main's "When full": a crew hears that in the settings, and who is
		-- thanked leaves the group (tests/v3_remove_now/default_test.lua). Here both have main's
		{ "Drive/Core.lua", "kickAfter = true, kickNow = true,", "kickAfter = true, kickNow = false,", rule = true },
		{ "Drive/Core.lua", "if d.removeV ~= 1 then", "if false then", rule = true },
		-- (3.0.0) crew members who stand here and whose window said nothing (these scripts have some without Wuber) get the crew question by
		-- itself once, and the group the crew list and the settings (tests/crew/clicker_window_300_test.lua: how often, to whom, and when not)
		{ "Drive/Team.lua", "W.After(after == LOOK_STEP and after or LOOK_AFTER, silentLook)", "lookDue = true", rule = true },
	}
	local function quietLater(before)
		return function(addon, name, text)
			if before then text = before(addon, name, text) end
			for _, l in ipairs(addon == "Wuber" and X.LATER or {}) do
				if name:gsub("\\", "/") == l[1] then
					local a, z = text:find(l[2], 1, true)
					if not a then error(l[1] .. ": the text that keeps it quiet is not there any more: " .. l[2], 0) end
					text = text:sub(1, a - 1) .. l[3] .. text:sub(z + 1)
				end
			end
			return text
		end
	end

	function X.play(side, script, opts)
		if side == "new" then
			local own = {}
			for k, v in pairs(opts or {}) do own[k] = v end
			own.rewrite = quietLater(own.rewrite)
			opts = own
		end
		local w = X.world({ all = side }, opts)
		X.act(w, script, side)
		T.clean(w)
		return w
	end

	-- the message kinds a finished run lacks of want ("R 3, N, S:paid": at least that many of each), in words, or nil
	local function lacks(w, want)
		local got = X.kinds(w)
		for kind, n in want:gmatch("([%w:%.]+) ?(%d*)") do
			local need = tonumber(n) or 1
			if (got[kind] or 0) < need then
				local all = {}
				for k, m in pairs(got) do all[#all + 1] = k .. " " .. m end
				table.sort(all)
				return ("%d of %s, the script wants %d (it sent: %s)"):format(got[kind] or 0, kind, need, table.concat(all, ", "))
			end
		end
	end

	-- the changes to messages made on purpose (tests/oldnew/allowed.lua) for this script, put into the records. A line of the
	-- list that finds nothing to change is a failure: it is over once main has the change too.
	function X.allow(name, rec, list)
		for _, a in ipairs(list or X.allowed) do
			if a.script == name then
				local found = 0
				for id, rows in pairs(rec[a.side].rows) do
					if id:find(a.road, 1, true) then
						for i = #rows, 1, -1 do
							local words, n = rows[i].words:gsub(a.words, a.to or "")
							local at -- (behind: the first row after this one with these words, in the same moment)
							for j = i + 1, a.behind and n > 0 and #rows or 0 do
								if not at and rows[j].words:find(a.behind) and rows[j].at - rows[i].at < 0.1 then at = j end
							end
							if a.behind and not at then n = 0 end
							if n > 0 then
								found = found + 1
								if at then table.insert(rows, at, table.remove(rows, i)) elseif a.to then rows[i].words = words else table.remove(rows, i) end
							end
						end
					end
				end
				-- (ended: what follows from it in how the game ended, { a Lua pattern, what it becomes } each)
				for _, e in ipairs(a.ended or {}) do
					for i, l in ipairs(rec[a.side].last) do rec[a.side].last[i] = l:gsub(e[1], e[2]) end
				end
				if found == 0 then error(("tests/oldnew/allowed.lua: no message of the %s side is \"%s\" any more in this script; take the line out (%s)"):format(a.side, a.words, a.why), 0) end
			end
		end
	end

	-- broken: lines of main's Wuber to break, one run each: { what, file, its text, what it becomes, times (how often the text is
	-- there; left out: once) }. The script must see each: it stops, a kind of message is missing, or the records part. A text that is
	-- not there any more is a failure: main changed the line, put the new one here.
	-- where: words the difference must have, when the break is about one message
	function X.breaks(b, times)
		local what, file, was, now = unpack(b)
		times = b.times or 1
		return function(addon, name, text)
			if addon ~= "Wuber" or name:gsub("\\", "/") ~= file then return text end
			local parts, at = {}, 1
			while true do
				local a, z = text:find(was, at, true)
				if not a then break end
				parts[#parts + 1] = text:sub(at, a - 1)
				at = z + 1
			end
			if #parts ~= times then error(("%s: the text to break (%s) is there %d times, not %d: %s"):format(file, what, #parts, times, was), 0) end
			local out = table.concat(parts, now) .. now .. text:sub(at)
			local good, err = loadstring(out, file)
			if not good then error("the text to break (" .. what .. ") does not load once broken: " .. tostring(err), 0) end
			return out
		end
	end

	-- want: the message kinds the script is about. Both runs must have sent them, or a script that quietly stopped halfway would
	-- compare two silences. broken: see X.breaks.
	function X.same(name, script, want, opts, broken)
		local whole -- main's run, for the broken ones
		assert(type(want) == "string" and want ~= "", "X.same: say which messages the script must send")
		T.test("same messages: " .. name, function()
			withOld(function()
				local rec = {}
				for _, side in ipairs({ "old", "new" }) do
					local w = X.play(side, script, opts)
					local no = lacks(w, want)
					if no then error(("the %s Wuber sent %s"):format(side, no), 0) end
					rec[side] = X.record(w)
					if side == "old" then whole = X.record(w) end
					if os.getenv("WUBER_TWIN_SHOW") then print(("==== %s, %s Wuber\n%s"):format(name, side, X.tell(rec[side]))) end
				end
				X.allow(name, rec)
				local d = X.differ(rec.old, rec.new)
				if d then error("this tree does not send what main (" .. Base.sha:sub(1, 7) .. ") sends: " .. d, 0) end
			end)
		end)
		for _, b in ipairs(broken or {}) do
			T.test("same messages, a broken Wuber is seen: " .. b[1], function()
				withOld(function()
					local own = {}
					for k, v in pairs(opts or {}) do own[k] = v end
					local change, touched = X.breaks(b), 0
					own.rewrite = function(addon, file, text)
						local out = change(addon, file, text)
						if out ~= text then touched = touched + 1 end
						return out
					end
					local w = X.world({ all = "old" }, own)
					local went, why = pcall(script, w, X)
					-- (a script that stops because the line to break is gone proves nothing)
					if not went and tostring(why):find("the text to break", 1, true) then error(why, 0) end
					ok(touched > 0, b[2] .. " was not broken: " .. tostring(why))
					if not went then
						if os.getenv("WUBER_TWIN_SHOW") then print("broken, " .. b[1] .. ": " .. tostring(why)) end
						return
					end
					local d = lacks(w, want)
					if not d then
						whole = whole or X.record(X.play("old", script, opts))
						d = X.differ(whole, X.record(w))
					end
					ok(d, "nobody would notice")
					if os.getenv("WUBER_TWIN_SHOW") then print("broken, " .. b[1] .. ": " .. d) end
				end)
			end)
		end
	end

	return X
end
