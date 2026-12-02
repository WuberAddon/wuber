-- tests/soak/soak_longrun_test.lua: a long seeded soak of a driver's day and a rider's long wait in the fake game.
--
-- OPT-IN, not part of the normal suite (without WUBER_SOAK only the soak's own quick check of its budget model runs):
--   WUBER_SOAK=1 lua5.1 tests/run.lua "soak:"                    8 game hours, seed 2481
--   WUBER_SOAK=1 WUBER_SOAK_HOURS=12 WUBER_SOAK_SEED=7 lua5.1 tests/run.lua "soak:"
--   WUBER_SOAK=1 WUBER_SOAK_HOURS=0.5 ...                         a short smoke of the same script
--
-- (a) "soak: driver day": a Warlock driver open all day in sell mode with the crew rule on (2.4.8: 3 in the group),
--     a crew of 2 helpers with Wuber who leave, come back, go AFK, change group and disconnect at random; riders ask
--     by whisper and in public chat, are invited, summoned, pay (or not) and cancel; a Wuber rider window books with
--     the app and cancels; /reload and relog of every window with the saved variables carried over.
-- (b) "soak: rider wait <fx>": a rider with the ride page open waiting for hours with the arcane effects on Full,
--     Light and Off, the window opened and shut, reloads and relogs in between.
-- Measured every game hour and asserted: no Lua error or rule violation; the addon's frames, widgets, animation
-- groups, playing groups, its pending timers and its OnUpdate scripts that still run while the Wuber window is shut
-- do not grow; WuberDB grows only in history rows; the tables reachable from W and the Lua heap after a full
-- collect are flat (hour 1 against the last hour); every window's addon sends keep to the documented budget
-- (docs/POLITE-SENDING.md: NETK.BURST at once, NETK.RATE a second after that); no public chat line is posted without a
-- click and the only whispers sent by addon code are the documented ones (the public reply and the own-rider lines).
-- WUBER_SOAK_PRINT=1 prints the hourly figures (and where the fake game's own records grew, apart from the addon's).
-- Run time on a desktop PC: about 8 minutes for the four tests at 8 game hours.
-- The windows are measured with the Wuber window shut, after it was drawn once. Animation groups made by A.Pulse
-- (Theme/Anim.lua) keep "playing" inside the shut window; that is old (pre-2.4.8) and flat, so the count is held,
-- not zeroed.
local T = ...
local LONG = os.getenv("WUBER_SOAK") ~= nil
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

local HOURS = tonumber(os.getenv("WUBER_SOAK_HOURS") or "") or 8
local SEED = tonumber(os.getenv("WUBER_SOAK_SEED") or "") or 2481
local PRINT = os.getenv("WUBER_SOAK_PRINT") ~= nil
local function say(...) if PRINT then print(...) end end

local ANA, BEA, CAL, RIDER = "Ana Smith", "Bea Jones", "Cal Brown", "Wuber TestCharacter"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the soak's own random numbers (Park-Miller), apart from the addon's math.random
local function rng(seed)
	local s = seed % 2147483646 + 1
	local r = {}
	function r.next() s = (s * 16807) % 2147483647 return s / 2147483647 end
	function r.chance(p) return r.next() < p end
	function r.range(a, b) return a + math.floor(r.next() * (b - a + 1)) end
	return r
end

---------------------------------------------------------------------------
-- measuring
---------------------------------------------------------------------------

-- a stable text of a saved table (sorted keys), for its byte size
local function ser(v, seen)
	local t = type(v)
	if t == "string" then return string.format("%q", v) end
	if t ~= "table" then return tostring(v) end
	seen = seen or {}
	if seen[v] then return "<cycle>" end
	seen[v] = true
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b)
		local ta, tb = type(a), type(b)
		if ta ~= tb then return ta < tb end
		if ta == "number" or ta == "string" then return a < b end
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = "[" .. ser(k) .. "]=" .. ser(v[k], seen) end
	seen[v] = nil
	return "{" .. table.concat(parts, ",") .. "}"
end

-- byte size of every saved branch down to depth 3 (WuberDB.chars.<char>.<key>), and of the whole
local function dbSizes(db)
	local out = { ["*"] = #ser(db) }
	local function walk(v, path, depth)
		if type(v) ~= "table" or depth > 3 then return end
		for k, x in pairs(v) do
			local p = path .. "." .. tostring(k)
			out[p] = #ser(x)
			walk(x, p, depth + 1)
		end
	end
	walk(db, "WuberDB", 1)
	return out
end

-- tables and entries reachable from the addon's namespace (widgets are counted apart, not walked)
-- (functions written in Wuber/ are walked too: their upvalues hold each module's local tables; the fake's own
-- functions are not, so the walk stays inside the addon)
local function addonFn(f)
	local info = debug.getinfo(f, "S")
	local src = info and info.source or ""
	return src:find("[/\\@]Wuber[/\\]%u%w*[/\\]") ~= nil
end
local function reach(root)
	local seen, tables, entries, widgets = {}, 0, 0, 0
	local stack = { root }
	while #stack > 0 do
		local t = table.remove(stack)
		if not seen[t] then
			seen[t] = true
			if type(t) == "function" then
				if addonFn(t) then
					local i = 1
					while true do
						local n, v = debug.getupvalue(t, i)
						if not n then break end
						if (type(v) == "table" or type(v) == "function") and not seen[v] then stack[#stack + 1] = v end
						i = i + 1
					end
				end
			elseif S[t] then
				widgets = widgets + 1
			else
				tables = tables + 1
				for k, v in pairs(t) do
					entries = entries + 1
					if (type(k) == "table" or type(k) == "function") and not seen[k] then stack[#stack + 1] = k end
					if (type(v) == "table" or type(v) == "function") and not seen[v] then stack[#stack + 1] = v end
				end
				local mt = getmetatable(t)
				if type(mt) == "table" and not seen[mt] then stack[#stack + 1] = mt end
			end
		end
	end
	return tables, entries, widgets
end

-- a widget's name, or its nearest named ancestor's with the steps below it
local function label(obj)
	local steps, o = 0, obj
	while o and S[o] do
		if S[o].name then return S[o].name .. (steps > 0 and ("+" .. steps) or "") end
		o, steps = S[o].parent, steps + 1
	end
	return "?" .. steps
end

-- where each animation group was made (the first addon line on the stack), to name the ones that keep playing
-- (only in a soak run: the normal suite's fake game stays as it is)
if LONG then
	local made = H.newAnimGroup
	H.newAnimGroup = function(client, owner, name)
		local g = made(client, owner, name)
		for level = 2, 14 do
			local info = debug.getinfo(level, "Sl")
			if not info then break end
			local src = info.source or ""
			if src:find("[/\\@]Wuber[/\\]%u%w*[/\\]") then
				S[g].soakMadeAt = src:match("([^/\\]+)$") .. ":" .. tostring(info.currentline)
				break
			end
		end
		return g
	end
end

local function stats(w, c, earlier)
	local playing = 0
	local playNames = {}
	for _, g in ipairs(c.animGroups or {}) do
		local okP, p = pcall(g.IsPlaying, g)
		if okP and p then
			playing = playing + 1
			local owner = S[g] and S[g].parent
			local okV, v = pcall(owner and owner.IsVisible or function() return false end, owner)
			playNames[#playNames + 1] = label(g) .. "@" .. tostring(S[g].soakMadeAt) .. ((okV and v) and "" or "(hidden)") .. (S[g].looping ~= "NONE" and ("/" .. tostring(S[g].looping)) or "")
		end
	end
	table.sort(playNames)
	-- an OnUpdate that runs now (the window is shut when this is read)
	local upd, updNames = 0, {}
	for _, f in ipairs(c.updaters or {}) do
		local s = S[f]
		local okV, v = pcall(f.IsVisible, f)
		if s and s.scripts and s.scripts.OnUpdate and okV and v and (not earlier or earlier[f]) then
			upd = upd + 1
			local okN, n = pcall(f.GetName, f)
			local info = debug.getinfo(s.scripts.OnUpdate, "S")
			updNames[#updNames + 1] = ((okN and n) or label(f)) .. "@" .. tostring(info and info.short_src or "?"):match("[^/\\]*$") .. ":" .. tostring(info and info.linedefined)
		end
	end
	table.sort(updNames)
	local timers = 0
	for _, t in ipairs(w.timers) do
		if t.client == c and not t.cancelled then timers = timers + 1 end
	end
	local tabs, ents = reach(c.W)
	local db = rawget(c.env, "WuberDB")
	return { frames = #(c.frames or {}), widgets = #(c.widgets or {}), groups = #(c.animGroups or {}), playing = playing,
		upd = upd, updNames = table.concat(updNames, ","), playNames = table.concat(playNames, ","), timers = timers, tables = tabs, entries = ents,
		db = db and #ser(db) or 0, fx = c.W.FX and c.W.FX.Stats and c.W.FX.Stats().live or -1 }
end

-- the frames whose OnUpdate runs now (a second sample keeps only those still running: a toast fading is not left running)
local function running(c)
	local set = {}
	for _, f in ipairs(c.updaters or {}) do
		local s = S[f]
		local okV, v = pcall(f.IsVisible, f)
		if s and s.scripts and s.scripts.OnUpdate and okV and v then set[f] = true end
	end
	return set
end

local function fmt(s)
	return ("frames=%d widgets=%d groups=%d playing=%d onupdate=%d timers=%d tables=%d entries=%d db=%d fxlive=%d upd[%s] play[%s]"):format(
		s.frames, s.widgets, s.groups, s.playing, s.upd, s.timers, s.tables, s.entries, s.db, s.fx, s.updNames, s.playNames)
end

---------------------------------------------------------------------------
-- what leaves the addon: the send budget, chat posts, whispers
---------------------------------------------------------------------------

local function newAudit(w, names)
	local A = { names = {}, bucket = {}, over = {}, sent = {}, posts = {}, whispers = {}, throttled = 0, fresh = {}, restarts = 0 }
	for _, n in ipairs(names) do A.names[n] = true end
	return A
end

-- reads the fake's logs since the last call, then empties them (the soak would otherwise measure the fake's own
-- memory): the documented budget (BURST at once, RATE a second) for every window's sends, in order of time
-- budgets: the prefix's own outbox. WUBER: docs/POLITE-SENDING.md "the shared send budget" (NETK.BURST, NETK.RATE);
-- WUBERT, the crew windows' party prefix: its own outbox in Wuber/Drive/Team.lua (8 at once, one a second), which
-- the polite-sending page does not list.
-- The crew outbox refills lazily (whole seconds since the last refill, counted even while it was full), so one
-- more can follow a full burst within the second: 9 is its real burst, still under the game's 10 a prefix.
local BUDGET = { WUBERT = { 9, 1 } }
local function audit(A, w, burst, rate)
	for _, e in ipairs(w.addonLog) do
		if A.names[e.from] then
			if e.result == 0 then
				local bk = e.from .. "|" .. tostring(e.prefix)
				local bu = BUDGET[e.prefix] or { burst, rate }
				local b = A.bucket[bk]
				-- a reload or relog starts a fresh outbox (Wuber cannot know what the last window sent; whether the game's
				-- own throttle starts again too is not measured): a fresh bucket, counted apart
				if b and A.fresh[e.from] and b.at < A.fresh[e.from] and e.at >= A.fresh[e.from] then b = nil A.restarts = A.restarts + 1 end
				if not b then b = { tokens = bu[1], at = e.at } A.bucket[bk] = b end
				b.tokens = math.min(bu[1], b.tokens + (e.at - b.at) * bu[2])
				b.at = e.at
				A.ring = A.ring or {}
				local ring = A.ring[bk] or {}
				A.ring[bk] = ring
				ring[#ring + 1] = ("%.1f %s"):format(e.at, e.text:sub(1, 24))
				if #ring > 24 then table.remove(ring, 1) end
				if b.tokens < 1 - 1e-9 then
					if #A.over == 0 then
						local fr = {}
						for n, t in pairs(A.fresh) do fr[#fr + 1] = n .. "@" .. t end
						print("SOAK first-over ring " .. bk .. " fresh[" .. table.concat(fr, ",") .. "]: " .. table.concat(ring, " | "))
					end
					A.over[#A.over + 1] = ("%s %.1f %s %s %s"):format(e.from, e.at, tostring(e.prefix), tostring(e.chatType), e.text:sub(1, 40))
				end
				b.tokens = b.tokens - 1
				A.sent[bk] = (A.sent[bk] or 0) + 1
			elseif e.result == H.SEND_RESULT.AddonMessageThrottle then
				A.throttled = A.throttled + 1
			end
		end
	end
	for _, p in ipairs(w.chatPosts or {}) do
		if A.names[p.from] then A.posts[#A.posts + 1] = ("%s %s %s %s"):format(p.from, tostring(p.kind), tostring(p.how), tostring(p.text)) end
	end
	for _, x in ipairs(w.whispers or {}) do
		if A.names[x.from] and x.how ~= "user" then A.whispers[#A.whispers + 1] = x end
	end
	w.addonLog, w.chatPosts, w.whispers, w.invites = {}, {}, {}, {}
end

---------------------------------------------------------------------------
-- windows: reload, relog, retire
---------------------------------------------------------------------------

-- a closed window's widgets are freed (the game frees the old UI; the fake keeps every window it made)
local function retire(old)
	for i = #H.made, 1, -1 do if H.made[i] == old then table.remove(H.made, i) end end
	for _, obj in ipairs(old.widgets or {}) do S[obj] = nil end
	old.widgets, old.frames, old.animGroups, old.updaters, old.fired = {}, {}, {}, {}, {}
end

-- the fake's own records that grow all day (every W.Fire, every ChatFrame_RemoveChannel call, the hunt's API-use
-- log): emptied before the heap is measured, so the figure is the addon's
local function empty(t) if type(t) == "table" then for k in pairs(t) do t[k] = nil end end end
local function trimFake(w)
	for _, c in ipairs(w.clients) do
		empty(c.fired)
		empty(c.removedChannels)
		empty(c.chatShown)
	end
	if type(w.huntU) == "table" then empty(w.huntU.sends) w.huntU.cursor = 0 end
end

local CURRENT_AUDIT = nil
local function reload(w, c, crewRule)
	if CURRENT_AUDIT then audit(CURRENT_AUDIT, w, 4, 1) CURRENT_AUDIT.fresh[c.player.name] = w.time end
	local n = w:reload(c)
	n.crewRule = crewRule
	retire(c)
	return n
end

local function relog(w, c, opts, crewRule)
	if CURRENT_AUDIT then audit(CURRENT_AUDIT, w, 4, 1) CURRENT_AUDIT.fresh[c.player.name] = w.time + 1 end
	w:logout(c)
	retire(c)
	w:advance(30)
	local n = w:addClient(c.player.name, { spot = opts.spot, class = opts.class, money = opts.money, saved = w.savedOf[c.player.name] })
	n.crewRule = crewRule
	return n
end

-- entries held by the fake's own tables (depth-limited; windows, widgets and players are not entered), to tell
-- the fake's growth from the addon's
local function deepCount(v, depth, seen)
	if type(v) ~= "table" or seen[v] or S[v] or depth == 0 then return 0 end
	if rawget(v, "env") and rawget(v, "W") then return 0 end
	seen[v] = true
	local n = 0
	for k, x in pairs(v) do n = n + 1 + deepCount(x, depth - 1, seen) end
	return n
end
local function fakeSizes(w)
	local out, seen = {}, {}
	for k, v in pairs(w) do if type(v) == "table" then out["w." .. tostring(k)] = deepCount(v, 4, seen) end end
	for k, v in pairs(H) do if type(v) == "table" and v ~= S then out["H." .. tostring(k)] = deepCount(v, 3, seen) end end
	for _, c in ipairs(w.clients) do
		for k, v in pairs(c) do
			if type(v) == "table" and k ~= "env" and k ~= "W" then
				local kk = "c." .. tostring(k)
				out[kk] = (out[kk] or 0) + deepCount(v, 3, seen)
			end
		end
	end
	local ns = 0
	for _ in pairs(S) do ns = ns + 1 end
	out["S(widgets known)"] = ns
	return out
end
local function growth(a, b, top)
	local list = {}
	for k, v in pairs(b) do
		local d = v - (a[k] or 0)
		if d > 0 then list[#list + 1] = { k, d, a[k] or 0, v } end
	end
	table.sort(list, function(x, y) return x[2] > y[2] end)
	local parts = {}
	for i = 1, math.min(top, #list) do parts[#parts + 1] = ("%s %d->%d"):format(list[i][1], list[i][3], list[i][4]) end
	return table.concat(parts, " | ")
end

local function memKB(w)
	audit({ names = {}, bucket = {}, over = {}, sent = {}, posts = {}, whispers = {}, throttled = 0, fresh = {}, restarts = 0 }, w, 4, 1)
	trimFake(w)
	collectgarbage("collect")
	collectgarbage("collect")
	return collectgarbage("count")
end

local function noErrors(w, where)
	eq(#w.errors, 0, where .. ": Lua errors (" .. T.list(w.errors, "\n") .. ")")
	eq(#w.violations, 0, where .. ": violations (" .. T.list(w.violations, "\n") .. ")")
end

-- hour 1 against the last hour: a count that grew by more than the slack (absolute and fraction) is a leak
local PLAY_CAP = 10
local function flat(first, last, field, slackAbs, slackFrac, label, second)
	local a, b = first[field], last[field]
	if second and second[field] and second[field] > a then a = second[field] end
	local limit = a + math.max(slackAbs, math.floor(a * slackFrac))
	ok(b <= limit, ("%s: %s grew from %d to %d (limit %d)"):format(label, field, a, b, limit))
end

---------------------------------------------------------------------------
-- The soak's own checks, in the normal suite (milliseconds, no game world): the seeded numbers repeat, and the
-- send-budget model counts a burst over the budget, the crew prefix's own budget and a fresh window after a reload.
---------------------------------------------------------------------------

test("soak: the seeded numbers repeat and the send-budget model counts what it should", function()
	local a, b = rng(2481), rng(2481)
	for _ = 1, 20 do eq(a.next(), b.next(), "same seed, same numbers") end
	local function log(list)
		local w = { addonLog = {}, chatPosts = {}, whispers = {}, invites = {} }
		for _, e in ipairs(list) do
			w.addonLog[#w.addonLog + 1] = { from = e[1], prefix = e[2], at = e[3], text = "X~1", chatType = "PARTY", result = 0 }
		end
		return w
	end
	-- WUBER: 4 at once, then 1 a second
	local A = newAudit(nil, { "Ana Smith" })
	audit(A, log({ { "Ana Smith", "WUBER", 0 }, { "Ana Smith", "WUBER", 0 }, { "Ana Smith", "WUBER", 0 }, { "Ana Smith", "WUBER", 0 },
		{ "Ana Smith", "WUBER", 1 }, { "Ana Smith", "WUBER", 1.5 } }), 4, 1)
	eq(#A.over, 1, "the 6th message, half a second after the 5th, is over the budget")
	-- WUBERT: its own outbox, 9 within the second
	A = newAudit(nil, { "Ana Smith" })
	local nine = {}
	for i = 1, 10 do nine[i] = { "Ana Smith", "WUBERT", 0 } end
	audit(A, log(nine), 4, 1)
	eq(#A.over, 1, "9 crew messages at once are within the crew outbox, the 10th is not")
	-- a reload starts a fresh outbox
	A = newAudit(nil, { "Ana Smith" })
	audit(A, log({ { "Ana Smith", "WUBER", 0 }, { "Ana Smith", "WUBER", 0 }, { "Ana Smith", "WUBER", 0 }, { "Ana Smith", "WUBER", 0 } }), 4, 1)
	A.fresh["Ana Smith"] = 0.5
	audit(A, log({ { "Ana Smith", "WUBER", 0.6 }, { "Ana Smith", "WUBER", 0.6 }, { "Ana Smith", "WUBER", 0.6 }, { "Ana Smith", "WUBER", 0.6 } }), 4, 1)
	eq(#A.over, 0, "after a reload the new window's 4 are within its own budget")
	eq(A.restarts, 1, "and the restart is counted")
	-- other players' sends are not ours
	A = newAudit(nil, { "Ana Smith" })
	audit(A, log({ { "Bob Stone", "WUBER", 0 }, { "Bob Stone", "WUBER", 0 }, { "Bob Stone", "WUBER", 0 }, { "Bob Stone", "WUBER", 0 }, { "Bob Stone", "WUBER", 0 } }), 4, 1)
	eq(#A.over, 0, "only the soak's own windows are counted")
end)

-- the long runs: only with WUBER_SOAK
if not LONG then return end

---------------------------------------------------------------------------
-- (a) the driver's day
---------------------------------------------------------------------------

test("soak: driver day (" .. HOURS .. " h, seed " .. SEED .. ")", function()
	local R = rng(SEED)
	math.randomseed(SEED)
	local w = T.newWorld()
	local OPT = {
		[ANA] = { spot = SPOT, class = "WARLOCK" },
		[BEA] = { spot = SPOT, class = "MAGE" },
		[CAL] = { spot = SPOT, class = "PRIEST" },
		[RIDER] = { spot = "Orgrimmar", class = "MAGE", money = 5000000 },
	}
	local win = {}
	for _, n in ipairs({ ANA, BEA, CAL, RIDER }) do
		win[n] = w:addClient(n, { spot = OPT[n].spot, class = OPT[n].class, money = OPT[n].money })
	end
	win[ANA].crewRule = true
	w:group({ ANA, BEA, CAL })
	T.settle(w)
	local A = win[ANA].W.Drive
	win[ANA].W.Char().wizard = true
	for _, h in ipairs({ BEA, CAL }) do
		ok(A.OfferCrew(h), "setup: crew offer to " .. h)
		w:advance(3)
		win[h].W.Drive.AnswerOffer(ANA, true)
		w:advance(3)
		ok(win[h].W.Drive.char().captain ~= "", "setup: " .. h .. " is in the crew")
	end
	A.SetDest(SPOT)
	A.opts().autoInvite, A.opts().watchPublic, A.opts().autoPublic = true, true, true
	local opened, why = A.SetOpen(true)
	ok(opened, "setup: the driver opens with the crew (" .. tostring(why) .. ")")
	w:advance(5)
	noErrors(w, "setup")

	local NETK = win[ANA].W.NETK or {}
	local BURST, RATE = NETK.BURST or 4, NETK.RATE or 1
	local AU = newAudit(w, { ANA, BEA, CAL, RIDER })
	CURRENT_AUDIT = AU
	local faction = win[ANA].player.faction or "Horde"

	-- helpers: where each one is
	local helper = { [BEA] = { state = "in" }, [CAL] = { state = "in" } }
	local riders, nRider = {}, 0
	local counts = { asked = 0, invited = 0, summoned = 0, paid = 0, unpaid = 0, cancelled = 0, gaveUp = 0, appBook = 0, appCancel = 0,
		reloads = 0, relogs = 0, helperLeave = 0, helperBack = 0, helperAfk = 0, helperGone = 0, helperOther = 0, opens = 0 }
	local appRide = nil
	local otherGroupN = 0

	local function driverGroup() return w:player(ANA).group end
	local function inDriverGroup(name)
		local g = driverGroup()
		local p = w:player(name)
		return g ~= nil and p ~= nil and p.group == g
	end
	local function joinDriver(name)
		w:join(w:player(ANA), w:player(name))
	end

	local function stepHelper(name, minute)
		local h, c = helper[name], win[name]
		local p = w:player(name)
		if h.state == "in" then
			local roll = R.next()
			if roll < 0.010 then
				w:leave(name) h.state = "out" counts.helperLeave = counts.helperLeave + 1
			elseif roll < 0.016 then
				-- a disconnect: the window goes, the player stays in the group, offline
				audit(AU, w, BURST, RATE) AU.fresh[name] = w.time + 1 w:logout(c) retire(c) win[name] = nil h.state = "offline" counts.helperGone = counts.helperGone + 1
				w:rosterChanged(driverGroup())
			elseif roll < 0.022 then
				w:leave(name)
				otherGroupN = otherGroupN + 1
				local other = "Grp Mate" .. string.char(64 + (otherGroupN % 26) + 1)
				if not w:player(other) then w:addBot(other, { spot = SPOT }) end
				w:group({ other, name })
				h.state = "other" h.other = other counts.helperOther = counts.helperOther + 1
			elseif roll < 0.040 then
				p.afk = not p.afk
				if c and c.alive then c:fire("PLAYER_FLAGS_CHANGED", "player") end
				counts.helperAfk = counts.helperAfk + 1
			elseif roll < 0.046 and c then
				win[name] = reload(w, c, false) counts.reloads = counts.reloads + 1
			end
		elseif h.state == "out" then
			if R.chance(0.08) then joinDriver(name) h.state = "in" counts.helperBack = counts.helperBack + 1 end
		elseif h.state == "other" then
			if R.chance(0.06) then
				w:leave(name)
				w:advance(1)
				joinDriver(name) h.state = "in" counts.helperBack = counts.helperBack + 1
			end
		elseif h.state == "offline" then
			if R.chance(0.07) then
				local n = w:addClient(name, { spot = OPT[name].spot, class = OPT[name].class, saved = w.savedOf[name] })
				win[name] = n
				h.state = inDriverGroup(name) and "in" or "out"
				if h.state == "in" then w:rosterChanged(driverGroup()) end
				counts.helperBack = counts.helperBack + 1
			end
		end
	end

	local function newRider()
		nRider = nRider + 1
		local name = ("Rider%s %s"):format(string.char(65 + (nRider % 26)), string.char(65 + (math.floor(nRider / 26) % 26)) .. "x" .. nRider)
		w:addBot(name, { spot = "Orgrimmar", acceptsInvites = true, faction = faction })
		local r = { name = name, at = w.time, state = "asked", plan = R.next() }
		riders[#riders + 1] = r
		if R.chance(0.5) then
			w:botWhisper(name, win[ANA], "summon to uc pls")
		else
			w:chatFrom(name, "lf summon uc", "CHANNEL", "Trade", faction)
		end
		counts.asked = counts.asked + 1
	end

	local function stepRider(r)
		local age = w.time - r.at
		if r.state == "asked" then
			if inDriverGroup(r.name) then
				r.state, r.at = "grouped", w.time counts.invited = counts.invited + 1
			elseif age > 600 then
				r.state = "done" counts.gaveUp = counts.gaveUp + 1
			end
		elseif r.state == "grouped" then
			if age < 10 then return end
			if r.plan < 0.15 then
				w:leave(r.name) r.state = "done" counts.cancelled = counts.cancelled + 1
			elseif r.plan < 0.22 then
				w:botWhisper(r.name, win[ANA], "nvm cancel") r.state = "cancelwait" r.at = w.time
			else
				local D = win[ANA].W.Drive
				D.Do("CAST", r.name)
				w:advance(2)
				D.Do("END", r.name, 1)
				w:move(r.name, SPOT)
				r.state, r.at = "arrived", w.time counts.summoned = counts.summoned + 1
			end
		elseif r.state == "cancelwait" then
			if age > 20 then
				if inDriverGroup(r.name) then w:leave(r.name) end
				r.state = "done" counts.cancelled = counts.cancelled + 1
			end
		elseif r.state == "arrived" then
			if age < 6 then return end
			local bot, me = w:player(r.name), w:player(ANA)
			if r.plan >= 0.85 or age > 120 then
				-- leaves without paying (or never got a trade): walks off, any open trade closes
				if bot.trade then w:tradeCancel(bot) end
				counts.unpaid = counts.unpaid + 1
				r.state, r.at = "leaving", w.time
				return
			end
			-- Wuber opens the trade for a landed rider (Drive.Trade, autoTrade); the rider may also open it
			if not bot.trade and not me.trade and age > 20 then w:openTrade(bot, me) end
			if bot.trade and bot.trade == me.trade then
				w:typeTradeMoney(bot, 0, 50 + R.range(0, 50), 0)
				w:tradeAccept(bot)
				w:tradeAccept(me) -- the driver's click
				if bot.trade then w:tradeCancel(bot) counts.tradeStuck = (counts.tradeStuck or 0) + 1
				else counts.paid = counts.paid + 1 end
				r.state, r.at = "leaving", w.time
			end
		elseif r.state == "leaving" then
			if age > 5 + (r.plan * 20) then
				if inDriverGroup(r.name) then w:leave(r.name) end
				r.state = "done"
			end
		end
		if r.state == "done" and not r.gone then
			-- walking off closes any trade window with them (the game's trade range); a rider who is done takes no
			-- later invite and leaves the group
			local bp = w:player(r.name)
			if bp and bp.trade then w:tradeCancel(bp) end
			if bp then bp.acceptsInvites = false end
			if inDriverGroup(r.name) then w:leave(r.name) end
			-- the rider logs off a while later (the fake would otherwise keep every bot of the day)
			r.gone = true
			w:after(300, function()
				local p = w:player(r.name)
				if p and not p.group and not p.trade then p.online = false w.players[key(r.name)] = nil end
			end, nil, "soak rider logs off")
		end
	end

	local function stepApp()
		local c = win[RIDER]
		local W = c.W
		if not appRide then
			if R.chance(0.04) then
				local okR = W.RequestRide(key(ANA))
				if okR then appRide = { at = w.time, cancel = R.chance(0.5) } counts.appBook = counts.appBook + 1 end
			end
			return
		end
		local age = w.time - appRide.at
		if appRide.cancel and age > 30 then
			W.CancelRide() counts.appCancel = counts.appCancel + 1
			if inDriverGroup(RIDER) then w:leave(RIDER) end
			appRide = nil
		elseif not appRide.cancel and inDriverGroup(RIDER) and not appRide.summoned and age > 20 then
			win[ANA].W.Drive.Do("CAST", RIDER) w:advance(2) win[ANA].W.Drive.Do("END", RIDER, 1)
			w:move(RIDER, SPOT)
			appRide.summoned = w.time
		elseif appRide.summoned and w.time - appRide.summoned > 15 then
			local me, d = w:player(RIDER), w:player(ANA)
			if not appRide.paid and not me.trade and not d.trade then w:openTrade(me, d) end
			if not appRide.paid and me.trade and me.trade == d.trade then
				w:typeTradeMoney(me, 1, 0, 0) w:tradeAccept(me) w:tradeAccept(d)
				if d.trade then w:tradeCancel(d) counts.tradeStuck = (counts.tradeStuck or 0) + 1 end
				appRide.paid = true counts.appPaid = (counts.appPaid or 0) + 1
			end
			if w.time - appRide.summoned > 60 then
				if me.trade then w:tradeCancel(me) end
				if inDriverGroup(RIDER) then w:leave(RIDER) end
				w:move(RIDER, "Orgrimmar")
				appRide = nil
			end
		elseif age > 300 then
			W.CancelRide()
			if inDriverGroup(RIDER) then w:leave(RIDER) end
			appRide = nil
		end
	end

	local hourly, mem = {}, {}
	local nextReload = R.range(35, 80)
	local minutes = math.floor(HOURS * 60 + 0.5)
	for minute = 1, minutes do
		-- the minute in 4 steps of 15 s
		for _ = 1, 4 do
			if R.chance(0.10) then newRider() end
			for _, r in ipairs(riders) do if r.state ~= "done" then stepRider(r) end end
			w:advance(15)
		end
		for _, n in ipairs({ BEA, CAL }) do stepHelper(n, minute) end
		stepApp()
		-- the driver stays open (a player clicks Open again after a crew pause only if it closed)
		if not win[ANA].W.Drive.IsOpen() then
			if win[ANA].W.Drive.SetOpen(true) then counts.opens = counts.opens + 1 end
		end
		if minute == nextReload then
			if R.chance(0.3) then
				win[ANA] = relog(w, win[ANA], OPT[ANA], true) counts.relogs = counts.relogs + 1
			else
				win[ANA] = reload(w, win[ANA], true) counts.reloads = counts.reloads + 1
			end
			if R.chance(0.5) and not appRide then
				win[RIDER] = R.chance(0.5) and reload(w, win[RIDER], false) or relog(w, win[RIDER], OPT[RIDER], false)
			end
			nextReload = minute + R.range(35, 80)
		end
		-- drop riders who are done (the soak's own list)
		if minute % 10 == 0 then
			local keep = {}
			for _, r in ipairs(riders) do if r.state ~= "done" then keep[#keep + 1] = r end end
			riders = keep
		end
		if #w.errors > 0 or #w.violations > 0 then noErrors(w, "minute " .. minute) break end
		if minute % 60 == 0 then
			audit(AU, w, BURST, RATE)
			-- every window has drawn its UI once before it is counted (a fresh relog has built nothing yet)
			win[ANA].W.UI.Toggle(true)
			win[RIDER].W.UI.Toggle(true)
			w:advance(3)
			win[ANA].W.UI.Toggle(false)
			win[RIDER].W.UI.Toggle(false)
			w:advance(1)
			local ra, rr = running(win[ANA]), running(win[RIDER])
			w:advance(120)
			local h = minute / 60
			hourly[h] = { ana = stats(w, win[ANA], ra), rider = stats(w, win[RIDER], rr), dbAna = dbSizes(rawget(win[ANA].env, "WuberDB")) }
			mem[h] = memKB(w)
			hourly[h].fake = fakeSizes(w)
			if h > 1 then say(("SOAK driver h%d fake growth since h1: %s"):format(h, growth(hourly[1].fake, hourly[h].fake, 8))) end
			say(("SOAK driver h%d mem=%.0fKB ana %s"):format(h, mem[h], fmt(hourly[h].ana)))
			do
				local D = win[ANA].W.Drive
				local byState = {}
				for _, cu in pairs(D.customers or {}) do byState[cu.state or "?"] = (byState[cu.state or "?"] or 0) + 1 end
				local bs = {}
				for k, v in pairs(byState) do bs[#bs + 1] = k .. "=" .. v end
				table.sort(bs)
				local g = driverGroup()
				local t = w:player(ANA).trade
				local nb = 0
				for _ in pairs((D.db and D.db.blocked) or (D.char and D.char().blocked) or {}) do nb = nb + 1 end
				local np = 0
				for _ in pairs(w.players) do np = np + 1 end
				say(("SOAK driver h%d state open=%s pause=%s crewHere=%d group=%d customers[%s] trade=%s players=%d helpers=%s/%s"):format(h,
					tostring(D.IsOpen()), tostring(D.AutoPauseReason()), D.CrewHere(), g and #g.members or 0, table.concat(bs, ","),
					t and (t.a.name .. "/" .. t.b.name) or "-", np, helper[BEA].state, helper[CAL].state))
			end
			say(("SOAK driver h%d rider %s"):format(h, fmt(hourly[h].rider)))
		end
	end
	audit(AU, w, BURST, RATE)
	local cs = {}
	for k, v in pairs(counts) do cs[#cs + 1] = k .. "=" .. v end
	table.sort(cs)
	print("SOAK driver counts " .. table.concat(cs, " "))
	local sent = {}
	for n, v in pairs(AU.sent) do sent[#sent + 1] = n .. "=" .. v end
	table.sort(sent)
	print("SOAK driver sends " .. table.concat(sent, " ") .. " over-budget=" .. #AU.over .. " throttled=" .. AU.throttled
		.. " posts=" .. #AU.posts .. " addonWhispers=" .. #AU.whispers .. " restarts=" .. AU.restarts)
	for i = 1, math.min(12, #AU.over) do print("SOAK over " .. AU.over[i]) end
	for i = 1, math.min(5, #AU.posts) do print("SOAK post " .. AU.posts[i]) end
	local wk = {}
	for _, x in ipairs(AU.whispers) do
		local k = x.from .. " " .. tostring(x.how) .. " " .. (x.text:sub(1, 30))
		wk[k] = (wk[k] or 0) + 1
	end
	for k, v in pairs(wk) do print("SOAK whisper " .. v .. "x " .. k) end
	noErrors(w, "end")
	eq(#AU.over, 0, "every window keeps to the documented send budget (" .. T.list(AU.over, "; ") .. ")")
	eq(AU.throttled, 0, "no addon message refused as throttled")
	eq(#AU.posts, 0, "no public chat line without a click (" .. T.list(AU.posts, "; ") .. ")")
	local last = math.floor(HOURS)
	if last >= 2 then
		local f, l, f2 = hourly[1], hourly[last], hourly[2]
		for _, who in ipairs({ "ana", "rider" }) do
			flat(f[who], l[who], "frames", 8, 0, who, f2[who])
			flat(f[who], l[who], "widgets", 40, 0, who, f2[who])
			flat(f[who], l[who], "groups", 4, 0, who, f2[who])
			-- (playing depends on the ride state at that minute, 0 to 7 seen: A.Pulse rings; held under a cap, the groups count holds the leak)
			for h = 1, last do ok(hourly[h][who].playing <= PLAY_CAP, ("%s: %d animation groups playing in a shut window at hour %d (cap %d)"):format(who, hourly[h][who].playing, h, PLAY_CAP)) end
			flat(f[who], l[who], "upd", 0, 0, who)
			flat(f[who], l[who], "timers", 3, 0, who)
			flat(f[who], l[who], "tables", 50, 0.05, who, f2[who])
		end
		-- saved data: report every branch that grew
		local grew = {}
		for p, v in pairs(l.dbAna) do
			local was = f.dbAna[p] or 0
			if v > was + 200 then grew[#grew + 1] = ("%s %d->%d"):format(p, was, v) end
		end
		table.sort(grew)
		print("SOAK driver db grew: " .. table.concat(grew, " | "))
		ok(mem[last] <= mem[1] * 1.05 + 256, ("Lua heap after a full collect: hour 1 %.0f KB, hour %d %.0f KB"):format(mem[1], last, mem[last]))
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (b) a rider waiting for hours with the arcane effects on Full, Light and Off
---------------------------------------------------------------------------

local WAIT_STATES = { "accepted", "invited", "ingroup", "summoning" }
for _, fx in ipairs({ "full", "light", "off" }) do
	test("soak: rider wait fx " .. fx .. " (" .. HOURS .. " h, seed " .. SEED .. ")", function()
		local R = rng(SEED + #fx)
		math.randomseed(SEED)
		local w = T.newWorld()
		local OPT = { spot = "Orgrimmar", class = "MAGE", money = 500000 }
		local c = w:addClient(RIDER, { spot = OPT.spot, class = OPT.class, money = OPT.money, screenW = 1920, screenH = 1080 })
		local d = w:addClient(BEA, { spot = SPOT, class = "WARLOCK" })
		T.settle(w)
		d.W.Char().wizard = true
		ok(d.W.Drive.SetOpen(true), "setup: a driver nearby is open (the crew rule is off for this window)")
		w:advance(5)
		local AU = newAudit(w, { RIDER })
		CURRENT_AUDIT = AU
		local function setUp(cl)
			local W = cl.W
			W.db.fx, W.db.reduceMotion = fx, false
			W.Fire("SETTINGS", "fx")
			W.ride = W.ride or { id = "soakride", driver = BEA, driverKey = key(BEA), dest = SPOT, price = 5000, at = cl.env.GetTime(), service = "Bea's Rides" }
			W.ride.state = WAIT_STATES[R.range(1, #WAIT_STATES)]
			W.Fire("RIDE")
			W.UI.Toggle(true)
			W.UI.SelectTab("Ride")
			W.UI.RefreshNow()
		end
		setUp(c)
		w:advance(2)
		local hourly, mem = {}, {}
		local counts = { reloads = 0, relogs = 0, toggles = 0, states = 0, motion = 0 }
		local nextReload = R.range(35, 80)
		local minutes = math.floor(HOURS * 60 + 0.5)
		for minute = 1, minutes do
			for _ = 1, 4 do
				local roll = R.next()
				local W = c.W
				if roll < 0.05 then
					W.UI.Toggle(not (W.UI.IsShown and W.UI.IsShown()))
					counts.toggles = counts.toggles + 1
				elseif roll < 0.08 and W.ride then
					W.ride.state = WAIT_STATES[R.range(1, #WAIT_STATES)]
					W.Fire("RIDE")
					counts.states = counts.states + 1
				elseif roll < 0.085 then
					W.db.reduceMotion = not W.db.reduceMotion
					W.Fire("SETTINGS", "reduceMotion")
					counts.motion = counts.motion + 1
				end
				w:advance(15)
			end
			if minute == nextReload then
				if R.chance(0.3) then c = relog(w, c, OPT, false) counts.relogs = counts.relogs + 1
				else c = reload(w, c, false) counts.reloads = counts.reloads + 1 end
				w:advance(15)
				setUp(c)
				nextReload = minute + R.range(35, 80)
			end
			if #w.errors > 0 or #w.violations > 0 then noErrors(w, "minute " .. minute) break end
			if minute % 60 == 0 then
				audit(AU, w, 4, 1)
				c.W.UI.Toggle(false)
				w:advance(1)
				local rc = running(c)
				w:advance(120)
				local h = minute / 60
				hourly[h] = stats(w, c, rc)
				mem[h] = memKB(w)
				hourly[h].fake = fakeSizes(w)
				if h > 1 then say(("SOAK wait %s h%d fake growth since h1: %s"):format(fx, h, growth(hourly[1].fake, hourly[h].fake, 8))) end
				say(("SOAK wait %s h%d mem=%.0fKB %s"):format(fx, h, mem[h], fmt(hourly[h])))
				c.W.UI.Toggle(true)
				c.W.UI.SelectTab("Ride")
			end
		end
		audit(AU, w, 4, 1)
		local cs = {}
		for k, v in pairs(counts) do cs[#cs + 1] = k .. "=" .. v end
		table.sort(cs)
		print("SOAK wait " .. fx .. " counts " .. table.concat(cs, " ") .. " sends=" .. tostring(AU.sent[RIDER .. "|WUBER"]) .. " over=" .. #AU.over
			.. " posts=" .. #AU.posts .. " addonWhispers=" .. #AU.whispers)
		noErrors(w, "end")
		eq(#AU.over, 0, "the rider keeps to the documented send budget (" .. T.list(AU.over, "; ") .. ")")
		eq(#AU.posts, 0, "no public chat line")
		eq(#AU.whispers, 0, "no whisper from the rider's addon")
		local last = math.floor(HOURS)
		if last >= 2 then
			local f, l, f2 = hourly[1], hourly[last], hourly[2]
			flat(f, l, "frames", 8, 0, "rider " .. fx, f2)
			flat(f, l, "widgets", 40, 0, "rider " .. fx, f2)
			flat(f, l, "groups", 4, 0, "rider " .. fx, f2)
			for h = 1, last do ok(hourly[h].playing <= PLAY_CAP, ("rider %s: %d animation groups playing in a shut window at hour %d (cap %d)"):format(fx, hourly[h].playing, h, PLAY_CAP)) end
			flat(f, l, "upd", 0, 0, "rider " .. fx)
			flat(f, l, "timers", 3, 0, "rider " .. fx)
			flat(f, l, "tables", 50, 0.05, "rider " .. fx)
			flat(f, l, "db", 200, 0, "rider " .. fx)
			ok(mem[last] <= mem[1] * 1.05 + 256, ("Lua heap after a full collect: hour 1 %.0f KB, hour %d %.0f KB"):format(mem[1], last, mem[last]))
		end
		T.clean(w)
	end)
end
