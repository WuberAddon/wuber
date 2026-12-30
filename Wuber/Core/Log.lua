-- Module: Core.Log
-- Purpose: NEW (3.0.0). The one log behind "Bug report": a ring of short events that says what Wuber did, and why it did not do something.
--   W.Log(ev, why, who, val) keeps small values only; the words are made when the report is opened (UI.BugText).
-- API: W.Log, W.LogState, W.LogPlace, W.LogRefused
-- Internals: Mod.rows, Mod.marks, Mod.stamp, Mod.LIVE, Mod.OWN, Mod.OTHERS
-- Uses: Core.Runtime
-- Later: Core.Places (W.PlaceNamed)
-- Events: listens login, BLOCKED, On PLAYER_ENTERING_WORLD, On PLAYER_LEAVING_WORLD
-- Standalone: yes (Core.Runtime has a W.Log that does nothing, for a /reload with the old file list)
-- Test: tests/v3_shell/log_test.lua
-- From: new
--
-- How to write a line:
--   W.Log("invite.held", "paused", c.key)          what, why (both short fixed words in the code), who (a player's name or key), a value
--   W.LogState("drive.pause", reason, by)          the same, but only when it is another answer than last time (for what is asked at every look)
-- ev and why are ALWAYS literals or a value out of a fixed list in the code. val is a number, a version, a place (W.LogPlace) or such a word.
-- Never chat text, a guild, a word a player typed, a code. What Wuber thinks of a player (trust, badges, the order of the list) has one
-- word only: "not shown here".
--
-- Saved in WuberDB.log = { v, chars = { [key] = { at, n, live, old } }, marks }:
--   live  the last rows, LIVE at most, as one flat list of plain values: written over again and again, so a row costs no new table
--   old   full lists before that, each packed into one text; the oldest goes when all of them are over OWN bytes
-- It is in the saved table from the start: a /reload, a logout or a crash of the addon needs no last save.
local _, W = ...
local Mod = W.Module("Core.Log", { "Core.Runtime" })

local LIVE = 64          -- rows before a list is packed
local OWN = 64 * 1024    -- bytes of packed rows for this character (about 1,500 rows: two evenings of driving)
local OTHERS = 64 * 1024 -- and for all the other characters of the account together
local F = 7              -- values in a row: time, ev, why, who, val, times, seconds from the first to the last
local NEAR = 8           -- a row said again is looked for in this many rows
local JOIN = 600         -- seconds after which it is a new row all the same
local WORD = 90          -- bytes of one word
local RATE = 12          -- different rows of one kind in a minute; what is more is counted in one row
Mod.LIVE, Mod.OWN, Mod.OTHERS = LIVE, OWN, OTHERS

local early = {}         -- rows from before the name is known (at most LIVE)
local me                 -- this character's part of the saved log
local rate = {}
local said = setmetatable({}, { __mode = "k" }) -- (a rider's row may be a slot: it goes with the row)
local packs = 0          -- counts the lists packed: an index into `live` from before is worth nothing any more
local busy = false

-- The server's clock in whole seconds: two windows on two PCs write the same time.
local function stamp()
	if type(GetServerTime) == "function" then
		local ok, t = pcall(GetServerTime)
		t = ok and W.Num(t) or nil
		if t and t > 0 then return math.floor(t) end
	end
	return type(time) == "function" and time() or 0
end
Mod.stamp = stamp

local function isInt(v) return type(v) == "number" and v == v and v >= 0 and v < 1e11 and v % 1 == 0 end

-- The saved log, whatever the file holds.
local function saved()
	local db = W.db
	if type(db) ~= "table" then return nil end
	local log = db.log
	if type(log) ~= "table" or log.v ~= 1 or type(log.chars) ~= "table" then
		log = { v = 1, chars = {} }
		db.log = log
	end
	if type(log.marks) ~= "table" then log.marks = {} end
	for cap, m in pairs(log.marks) do
		if type(cap) ~= "string" or type(m) ~= "table" or not isInt(m.at) or type(m.func) ~= "string" then log.marks[cap] = nil end -- (damaged)
	end
	return log
end

-- One character's part, made whole: a damaged list is empty again, a damaged text goes.
local function part(c)
	if type(c) ~= "table" then c = {} end
	if type(c.old) ~= "table" then c.old = {} end
	local old = {}
	for i = 1, #c.old do
		if type(c.old[i]) == "string" and #c.old[i] <= 16384 then old[#old + 1] = c.old[i] end
	end
	c.old = old
	local fine = type(c.live) == "table" and isInt(c.n) and c.n <= LIVE
	for i = 1, fine and c.n * F or 0 do
		local v, k = c.live[i], (i - 1) % F + 1
		if (k == 1 or k > 5) and not isInt(v) or (k > 1 and k < 5) and type(v) ~= "string" or k == 5 and type(v) ~= "string" and type(v) ~= "number" then
			fine = false
			break
		end
	end
	if not fine then c.live, c.n = {}, 0 end
	if not isInt(c.at) then c.at = 0 end
	return c
end

-- Whether a cut between these two words would leave half a player's name: both written like one, or together a player this log or Wuber knows.
local function halves(a, b)
	a, b = a:match("[%w\128-\255'%-]+$"), b:match("^[%w\128-\255'%-]+")
	if not a or not b then return false end
	if a:find("^[%u\195-\244]") and b:find("^[%u\195-\244]") then return true end
	local pair = (a .. " " .. b):lower()
	for i = 0, me and me.n - 1 or -1 do if me.live[i * F + 4] == pair then return true end end
	for _, text in ipairs(me and me.old or {}) do if text:find("\t" .. pair .. "\t", 1, true) then return true end end
	return W.ScrubNames(pair) ~= pair
end
-- A long text, cut at the end of a word and never inside a name: half a name is not known for one any more.
local function cut(v)
	local head = v:sub(1, WORD)
	if v:find("^%S", WORD + 1) then head = head:match("^(.*%S)%s+%S*$") or head end
	head = head:gsub("%s+$", "")
	for _ = 1, 4 do
		local last, after = head:match("(%S+)$"), v:match("^%s+(%S+)", #head + 1)
		if not last or not after or not halves(last, after) then break end
		head = head:match("^(.*%S)%s+%S+$") or "?"
	end
	return head
end

local function word(v)
	v = tostring(v)
	if v:find("[%c]") then v = v:gsub("[%c]+", " ") end
	return #v > WORD and cut(v) or v
end

-- One list as text: its first time, then a line a row (seconds since that, ev, why, who, value, and times and span when it was said again)
local function packed(c)
	local live, out = c.live, { "@" .. (c.live[1] or 0) }
	local t0 = c.live[1] or 0
	for i = 0, c.n - 1 do
		local b = i * F
		local line = math.max(0, live[b + 1] - t0) .. "\t" .. live[b + 2] .. "\t" .. live[b + 3] .. "\t" .. live[b + 4] .. "\t" .. tostring(live[b + 5])
		if live[b + 6] > 1 then line = line .. "\t" .. live[b + 6] .. "\t" .. live[b + 7] end
		out[#out + 1] = line
	end
	return table.concat(out, "\n")
end

local function trim(old, most)
	local size = 0
	for i = #old, 1, -1 do
		size = size + #old[i]
		if size > most then
			for _ = 1, i do table.remove(old, 1) end
			return
		end
	end
end

local function put(t, ev, why, who, val)
	local live, n = me.live, me.n
	-- the same once more: counted
	for i = n - 1, math.max(0, n - NEAR), -1 do
		local b = i * F
		if live[b + 2] == ev and live[b + 3] == why and live[b + 4] == who and live[b + 5] == val then
			local last = live[b + 1] + live[b + 7]
			if t - last > JOIN or t < live[b + 1] then break end
			live[b + 6], live[b + 7] = live[b + 6] + 1, t - live[b + 1]
			return
		end
	end
	-- a flood of one kind: one row counts the rest of the minute
	local kinds = rate[ev]
	if not kinds then kinds = {} rate[ev] = kinds end
	local r = kinds[why]
	if not r then r = { at = t, n = 0 } kinds[why] = r end
	if t - r.at >= 60 or t < r.at then r.at, r.n, r.row = t, 0, nil end
	r.n = r.n + 1
	if r.n > RATE then
		if r.row and r.packs == packs and r.row < n then
			local b = r.row * F
			live[b + 6], live[b + 7] = live[b + 6] + 1, math.max(0, t - live[b + 1])
			return
		end
		r.row, r.packs, who, val = n, packs, "", "more"
	end
	local b = n * F
	live[b + 1], live[b + 2], live[b + 3], live[b + 4], live[b + 5], live[b + 6], live[b + 7] = t, ev, why, who, val, 1, 0
	me.n, me.at = n + 1, t
	if me.n >= LIVE then
		me.old[#me.old + 1] = packed(me)
		me.n = 0
		packs = packs + 1
		trim(me.old, OWN)
	end
end

local function write(ev, why, who, val)
	who = who ~= nil and W.Key(who) or ""
	local num = W.Num(val)
	if num then val = num % 1 == 0 and num or math.floor(num * 100 + 0.5) / 100
	else val = val ~= nil and word(W.Str(val) or (val == true and "yes") or (val == false and "no") or "?") or "" end
	ev, why = word(ev), why ~= nil and word(why) or ""
	if #who > 64 then who = who:sub(1, 64) end
	local t = stamp()
	if me then put(t, ev, why, who, val)
	elseif #early < LIVE then early[#early + 1] = { t, ev, why, who, val } end
end

-- One event. ev: what it is about ("invite.held"); why: the reason word; who: a player (name or key) or nil; val: a number or a fixed word.
function W.Log(ev, why, who, val)
	if busy then return end
	busy = true
	local ok = pcall(write, ev, why, who, val)
	busy = false
	return ok
end

-- The same for an answer that is asked for again and again: written only when it is not the one of last time. slot: whose answer (several
-- drivers, say; a name of its own or that player's row), nil: the event's own. why false: forget it (what held something up is over), nothing is written.
function W.LogState(ev, why, who, val, slot)
	slot = slot or ev
	local s = said[slot]
	if why == false then
		said[slot] = nil
		return
	end
	if s and s[1] == why and s[2] == who and s[3] == val and s[4] == ev then return end
	if not s then
		if why == nil and who == nil and val == nil then return end
		s = {}
		said[slot] = s
	end
	s[1], s[2], s[3], s[4] = why, who, val, ev
	return W.Log(ev, why or "none", who, val)
end

-- A place as the log may keep it: the English name of a place Wuber knows; anything else a player typed is "other-place".
function W.LogPlace(place)
	place = W.Str(place)
	if not place or place == "" then return nil end
	local ok, p = pcall(W.PlaceNamed or type, place)
	local name = ok and type(p) == "table" and type(p.name) == "string" and p.name or nil
	return name or "other-place"
end

-- What the game refused (W.Try, Core.Runtime): marks[cap] = { at, func, how, n }, kept beside W.db.blockedBuild, which only says true.
-- how: "named" (the game said which call), "while-it-ran", "a-guess" (it said nothing: the call just before is taken for it).
local how = {} -- cap -> { func, how, at }: the last refusal, for whichever comes first
function Mod.marks()
	local log = saved()
	return log and log.marks or {}
end
function W.LogRefused(cap, func, by)
	local at = W.blockedAt[#W.blockedAt]
	func = word(func)
	W.Log("refused.now", cap or "nothing-switched-off", nil, by .. " " .. func .. (at and at.where and " " .. at.where or ""))
	if not cap then return end
	how[cap] = { func = func, how = by, at = stamp() }
	local m = Mod.marks()[cap]
	if m and stamp() - m.at <= 1 then m.func, m.how = func, by end
end
W.Listen("BLOCKED", function(cap, func)
	local log = saved()
	if not log then return end
	if not cap then
		if next(log.marks) then W.Log("refused.cleared", "try-again") end
		log.marks = {}
		return
	end
	local _, left = W.IsBlocked(cap) -- (left: it only rests, for so many seconds)
	local was, h = log.marks[cap], how[cap]
	local fresh = h and stamp() - h.at <= 1
	log.marks[cap] = { at = stamp(), func = word(func or "?"), how = fresh and h.how or nil, n = (was and tonumber(was.n) or 0) + 1 }
	W.Log(left and "refused.rests" or "refused.saved", cap, nil, left and (left < 86400 and math.ceil(left) or "until-the-next-login") or "until-the-next-game-update")
end)

---------------------------------------------------------------------------
-- Reading it back (UI.BugText; the tests)
---------------------------------------------------------------------------

local function readText(text, char, out)
	local t0
	for line in text:gmatch("[^\n]+") do
		if not t0 then
			t0 = tonumber(line:match("^@(%d+)$"))
			if not t0 then return end
		else
			local dt, ev, why, who, val, rest = line:match("^(%d+)\t([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)(.*)$")
			if dt then
				local n, span = rest:match("^\t(%d+)\t(%d+)$")
				out[#out + 1] = { at = t0 + tonumber(dt), ev = ev, why = why, who = who, val = tonumber(val) or val,
					n = tonumber(n) or 1, span = tonumber(span) or 0, char = char, seq = #out }
			end
		end
	end
end

-- Every row there is, the newest first: { at, ev, why, who, val, n, span, char }. char: the character's key.
function Mod.rows()
	local out, log = {}, saved()
	for key, c in pairs(log and log.chars or {}) do
		if type(c) == "table" and type(key) == "string" then
			c = part(c)
			for _, text in ipairs(c.old) do readText(text, key, out) end
			for i = 0, c.n - 1 do
				local b, l = i * F, c.live
				out[#out + 1] = { at = l[b + 1], ev = l[b + 2], why = l[b + 3], who = l[b + 4], val = l[b + 5], n = l[b + 6], span = l[b + 7],
					char = key, seq = #out }
			end
		end
	end
	table.sort(out, function(a, b)
		local ta, tb = a.at + a.span, b.at + b.span
		if ta ~= tb then return ta > tb end
		return a.seq > b.seq
	end)
	return out
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

-- The other characters' lists: packed, and the oldest texts of them all go first when there are too many.
local function trimOthers(log, own)
	local texts, size = {}, 0
	for key, c in pairs(log.chars) do
		if key ~= own then
			c = part(c)
			log.chars[key] = c
			if c.n > 0 then c.old[#c.old + 1] = packed(c) end
			c.live, c.n = {}, 0
			for _, text in ipairs(c.old) do
				texts[#texts + 1] = { at = tonumber(text:match("^@(%d+)")) or 0, text = text, c = c }
				size = size + #text
			end
			c.old = {}
		end
	end
	table.sort(texts, function(a, b) return a.at < b.at end)
	local first = 1
	while size > OTHERS and texts[first] do
		size = size - #texts[first].text
		first = first + 1
	end
	for i = first, #texts do
		local t = texts[i]
		t.c.old[#t.c.old + 1] = t.text
	end
	for key, c in pairs(log.chars) do
		if key ~= own and #c.old == 0 then log.chars[key] = nil end
	end
end

local function start()
	local key = W.myKey
	local log = saved()
	if me or not log or type(key) ~= "string" or key == "?" then return end
	me = part(log.chars[key])
	log.chars[key] = me
	trim(me.old, OWN)
	trimOthers(log, key)
	local build = W.Build()
	local b = type(W.db.blockedBuild) == "table" and W.db.blockedBuild[build]
	for cap in pairs(log.marks) do
		if type(b) ~= "table" or not b[cap] then
			log.marks[cap] = nil
			W.Log("refused.cleared", "new-game-update-or-login", nil, cap)
		end
	end
	for _, r in ipairs(early) do pcall(put, unpack(r)) end
	early = {}
end
W.OnLogin(start)

local leftAt
W.On("PLAYER_LEAVING_WORLD", function() leftAt = stamp() end)
W.On("PLAYER_ENTERING_WORLD", function(login, reload)
	start() -- (the name was not known at login)
	if W.Plain(login) == true then W.Log("game.start", "login", nil, W.VERSION)
	elseif W.Plain(reload) == true then W.Log("game.start", "reload", nil, W.VERSION)
	else W.Log("game.start", "loading-screen", nil, leftAt and stamp() - leftAt or nil) end
	leftAt = nil
end)
