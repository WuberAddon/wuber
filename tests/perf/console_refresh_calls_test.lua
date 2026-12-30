-- From the efficiency search (2.8.2): the driver console's refresh (Wuber/UI/Driver/Rows.lua PaintRow, State.lua drawStatus, Draw.lua
-- drawQueue and DrawConsoleSide) writes again only what changed: a row that was not touched says its height to the list,
-- the Riders heading, the status strip's words and colours, the "more" and tip lines, and the side pane's cards keep what they were
-- given. What must not change: after any change of the list, the window width, open / paused / closed, raid mode, the rank,
-- record and summons lines, the console looks exactly as it does when every cache is dropped (the font refresh drops them all)
-- and refreshed from scratch; a text written by something else is put right. What must change: the game calls and the garbage a
-- refresh of a 20-rider screen makes, in the steady state and on a tick where only the stopwatch words change.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local CC = dofile(T.dir .. "/lib/callcount.lua")
local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local STATES = { "lead", "queued", "invited", "waiting", "joined" }

local function open(wide)
	local list = {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	Daylight.attach(H, w, a, { flightTimer = true, unitFrames = true })
	local flags = { open = true, paused = false, mode = nil }
	DR.Shards = function() return 12 end
	DR.Sorted = function() return list end
	DR.IsOpen = function() return flags.open end
	DR.IsPaused = function() return flags.paused end
	DR.LeftEarlyList = function() return {} end
	local realMode = DR.Mode
	DR.Mode = function(...) return flags.mode or realMode(...) end
	a.wide = wide
	W.db.coach = true
	W.UI.WindowWide(wide)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	local D = W.Driver
	D.RefreshNow()
	local function fill(n, at)
		for i = #list, 1, -1 do list[i] = nil end
		for i = 1, n do
			list[i] = { name = "Rider" .. i, key = "rider " .. i, state = STATES[i % 5 + 1], source = "whisper", at = at - 5 - i,
				invitedAt = at - 5 - i, price = 5000, paid = 0 }
		end
		DR.customers = {}
		for _, c in ipairs(list) do DR.customers[c.key] = c end
	end
	return w, a, W, DR, D, list, fill, flags
end

-- every frame and region of the console, its rows and the side pane (the side pane's parts are in Draw.lua's "sides")
local function parts(D)
	local v = D.ui.console
	local objs, seen = { path = {} }, {}
	local function add(root, prefix)
		local list = CC.collect(root)
		for _, x in ipairs(list) do
			if not seen[x] then
				seen[x] = true
				objs[#objs + 1] = x
				objs.path[x] = prefix .. list.path[x]
			end
		end
	end
	add(D.ui.root, "root")
	add(v, "console")
	for i, r in ipairs(v.rows) do add(r, "row" .. i) end
	for i = 1, 60 do
		local name, val = debug.getupvalue(D.DrawConsoleSide, i)
		if not name then break end
		if name == "sides" and val.console then
			for k, x in pairs(val.console) do
				if type(x) == "table" and type(x.GetObjectType) == "function" then add(x, "side." .. tostring(k)) end
			end
		end
	end
	return objs, v
end

local function look(D)
	return CC.look((parts(D)))
end

-- the status strip sizes its words over a refresh or two (the code before this change too): refresh until two looks agree
local function settle(D)
	D.RefreshNow()
	local last = look(D)
	for _ = 1, 6 do
		D.RefreshNow()
		local now = look(D)
		if now == last then return now end
		last = now
	end
	return last
end

-- the lines that differ between two looks (a failure names them, not the whole page)
-- (the status strip's boxes are sized by State.lua's layStatus from measures a font refresh changes by itself, with the code before this
-- change too: for its lines the sizes are left out and the words, colours, places and shown state are compared)
-- (and the hourglass after the count: made when a rider is first waiting, and left shown by raid mode, which never draws the queue; a
-- console that was never in the queue state has none to compare)
local function strip(text)
	return (text:gsub("[^\n]+", function(line)
		if line:find("qglass", 1, true) then return "" end
		-- (3.0: the portal over an empty list breathes while the driver is open, and stands still where the breath was when they close)
		if line:find("^consoleroot%.empty%.portal") then return (line:gsub(" a%d+%.%d+", "")) end
		if line:find("^consoleroot%.status") or line:find("^consoleroot%.fare") or line:find("^consoleroot%.today") then
			return (line:gsub(" %d+%.%d+x%d+%.%d+", ""))
		end
	end))
end
local function same(a, b, what, noSide)
	if noSide then
		-- (after raid mode the side pane's holder is left hidden by the fold, with the code before this change too: not these files' part)
		local function noside(text) return (text:gsub("[^\n]+", function(line) if line:find("^side%.") then return "" end end)) end
		a, b = noside(a), noside(b)
	end
	a, b = strip(a):gsub("\n+", "\n"):gsub("^\n", ""), strip(b):gsub("\n+", "\n"):gsub("^\n", "")
	a, b = a:gsub("\n$", ""), b:gsub("\n$", "")
	-- (3.0.0: a small button that has come to mean something else rests for 0.6 s under a frame of its own, and so does the part of the page
	-- that has just moved (still); a console painted once has neither)
	local function calm(s) return (("\n" .. s .. "\n"):gsub("\n[^\n]*%.wuberRest [^\n]*", ""):gsub("\nconsoleroot%.still Frame [^\n]*", "")) end
	a, b = calm(a), calm(b)
	if a == b then return end
	local inA, inB, out = {}, {}, {}
	for line in a:gmatch("[^\n]+") do inA[line] = true end
	for line in b:gmatch("[^\n]+") do inB[line] = true end
	for line in a:gmatch("[^\n]+") do if not inB[line] then out[#out + 1] = "was  " .. line end end
	for line in b:gmatch("[^\n]+") do if not inA[line] then out[#out + 1] = "now  " .. line end end
	error(what .. ":\n" .. table.concat(out, "\n"), 0)
end

-- one world put in a state: the list, open / paused / raid, the lines of the side pane, the window width, the clock
local function world(wide)
	local w, a, W, DR, D, list, fill, flags = open(wide)
	local env = { w = w, a = a, W = W, DR = DR, D = D, list = list, flags = flags, t0 = D.ui.at, ticks = 0, cur = {} }
	DR.RankInfo = function()
		if env.cur.rank then return { title = W.RANKS and W.RANKS[1] and W.RANKS[1].title or "Rookie", n = env.cur.rankN or 12, rung = 1, nextAt = 20, toNext = 20 - (env.cur.rankN or 12) } end
	end
	DR.AutoRecordText = function() return env.cur.rec end
	D.RidersHelpedText = function() return env.cur.helped end -- stub: the real one words the riders helped from saved rides; the test steps the line through set values
	DR.SummonAvg = function() if env.cur.avg then return 60, 40, 5 end end
	function env.put(s)
		env.cur = s
		W.UI.WindowWide(s.wide ~= false)
		if (s.ticks or 0) > env.ticks then w:advance(60 * (s.ticks - env.ticks)) env.ticks = s.ticks end
		w:advance(0.5) -- a window that changes width settles over a moment
		flags.open, flags.paused, flags.mode = s.open ~= false, s.paused == true, s.raid and "raid" or nil
		-- (the tip under the heading counts its refreshes: the clock's own refreshes used it up, so it is counted again from here)
		W.db.holdTip = s.holdTip == true or nil
		D.ui.console.coachShown = 0
		fill(s.n, env.t0 - 3000) -- waiting for 50 minutes and more: the words change by the minute, not by half a second
		if s.drop3 then
			table.remove(list, 3)
			DR.customers = {}
			for _, c in ipairs(list) do DR.customers[c.key] = c end
		end
	end
	return env
end

local STEPS = {
	-- (the tip line under the heading shows until holdTip is set, or after 40 refreshes: only the first steps and the one that
	-- comes back from raid mode have it, so no world gets near 40)
	{ "20 riders", { n = 20 } },
	{ "28 riders, more than the rows made at first", { n = 28 } },
	{ "a tick", { n = 28, ticks = 1 } },
	{ "a rider leaves", { n = 20, drop3 = true, ticks = 1, holdTip = true } },
	{ "nobody, open", { n = 0, ticks = 1, holdTip = true } },
	{ "nobody, paused", { n = 0, paused = true, ticks = 1, holdTip = true } },
	{ "nobody, closed", { n = 0, open = false, ticks = 1, holdTip = true } },
	{ "20 again, open", { n = 20, ticks = 1, holdTip = true } },
	{ "20 again after a minute", { n = 20, ticks = 2, holdTip = true } },
	{ "the summons line, record, helped and rank appear", { n = 20, holdTip = true, ticks = 2, avg = true, rec = "3 auto-invites, 0 wrong", helped = "Riders you helped: 12", rank = true } },
	{ "a longer record line", { n = 20, holdTip = true, ticks = 2, avg = true, rec = "3 auto-invites, 0 wrong, and a long line of more words that wraps to a second line of the card", helped = "Riders you helped: 12", rank = true } },
	{ "the rank moves on", { n = 20, holdTip = true, ticks = 2, avg = true, rec = "3 auto-invites, 0 wrong", helped = "Riders you helped: 12", rank = true, rankN = 18 } },
	{ "the lines go again", { n = 20, holdTip = true, ticks = 3 } },
	{ "raid mode", { n = 20, ticks = 3, raid = true } },
	{ "back to the queue (the tip line is back)", { n = 20, ticks = 3 } },
	{ "the window narrow", { n = 20, holdTip = true, ticks = 3, wide = false } },
	{ "the window wide again", { n = 20, holdTip = true, ticks = 4 } },
}

test("perf console refresh: after many changes the console looks as a console painted once in that state", function()
	for _, wide in ipairs({ true, false }) do
		local used = world(wide)
		for i, step in ipairs(STEPS) do
		  local NARROW = { [1] = true, [2] = true, [5] = true, [6] = true, [7] = true, [8] = true, [14] = true, [15] = true, [10] = true }
		  if wide or NARROW[i] then
			local s = {}
			for k, v in pairs(step[2]) do s[k] = v end
			if wide == false and s.wide == nil then s.wide = false end
			if wide == false and step[1] == "the window wide again" then s.wide = false end
			used.put(s)
			settle(used.D)
			used.w:advance(0.05) -- (the empty page's portal comes a frame after its words)
			local got = settle(used.D)
			-- the same state in a new world, painted once (a few refreshes only for the strip to settle)
			local fresh = world(s.wide ~= false)
			fresh.put(s)
			settle(fresh.D)
			fresh.w:advance(0.05)
			same(settle(fresh.D), got, ("step %d (%s), %s"):format(i, step[1], wide and "wide" or "narrow"), i >= 14)
			fresh.w:advance(0) -- (the other world is dropped here)
			T.clean(fresh.w)
		  end
		end
		-- something else writes the heading and the count: the next refresh puts the words right
		local v = used.D.ui.console
		local want = settle(used.D)
		v.qhead:SetText("Somebody else's words")
		v.qcount:SetText("and these")
		same(want, settle(used.D), "words written by something else are put right")
		eq(#used.w.errors, 0, "no Lua errors: " .. table.concat(used.w.errors, "; "))
		T.clean(used.w)
	end
end)

test("perf console refresh: a row the paint leaves alone gives its height to the list, a repainted one is read", function()
	local w, a, W, DR, D, list, fill = open(true)
	fill(6, D.ui.at)
	D.RefreshNow() D.RefreshNow()
	local v = D.ui.console
	for i, r in ipairs(v.rows) do
		if i <= #list then
			D.PaintRow(r, list[i], D.ui.at)
			eq(r.paintH, r:GetHeight(), "an unchanged row says its height, row " .. i)
		end
	end
	-- a new look for one row: it is repainted and says its new height (3.0.0: it said nothing and the list read it)
	list[2].state = "arrived"
	D.PaintRow(v.rows[2], list[2], D.ui.at)
	eq(v.rows[2].paintH, v.rows[2]:GetHeight(), "a repainted row says its new height")
	T.clean(w)
end)

local function counts(D, w, tick)
	local objs, v = parts(D)
	v.scroll.Snap = function() end -- stub: the real Snap (Theme/Forms.lua) rounds the scroll to a row; it reads the rows back: not these files' calls
	local n = CC.count(objs)
	if tick then w:advance(1) end
	n.on = true
	D.RefreshNow()
	n.on = false
	return n
end

test("perf console refresh: a refresh of 20 riders makes far fewer game calls and less garbage", function()
	local w, a, W, DR, D, list, fill = open(true)
	fill(20, D.ui.at)
	D.RefreshNow() w:advance(1) D.RefreshNow() w:advance(1) D.RefreshNow()
	-- the garbage first, before any counting wrapper is on the widgets (the stopwatch words change each second)
	local steadyKB = allocKB(function() D.RefreshNow() end)
	local tickKB
	w:advance(1)
	tickKB = allocKB(function() D.RefreshNow() end)
	local steady = counts(D, w, false)
	local tick = counts(D, w, true)
	print(("perf console refresh: steady %d calls, %.1f KB; tick %d calls, %.1f KB (GetHeight %d, SetPoint %d, ClearAllPoints %d, SetText %d, Show %d, Hide %d)")
		:format(steady.all, steadyKB, tick.all, tickKB, steady.GetHeight or 0, steady.SetPoint or 0, steady.ClearAllPoints or 0,
			steady.SetText or 0, steady.Show or 0, steady.Hide or 0))
	-- before this change: steady 302 calls and 284.7 KB, tick 334 calls and 288.3 KB (the same screen, this test's count)
	ok(steady.all <= 235, "calls in a steady refresh: " .. steady.all)
	ok(tick.all <= 270, "calls in a refresh where the stopwatch words change: " .. tick.all)
	ok((steady.SetPoint or 0) + (steady.ClearAllPoints or 0) <= 8, "nothing is placed again: " .. ((steady.SetPoint or 0) + (steady.ClearAllPoints or 0)))
	-- (the garbage of the screen is mostly the fake game's and the other files': it moves by a few KB with the tests loaded before
	-- this one, so it is only held from growing, not pinned)
	ok(steadyKB <= 330, "KB in a steady refresh: " .. steadyKB)
	ok(tickKB <= 335, "KB in a tick refresh: " .. tickKB)
	T.clean(w)
end)
