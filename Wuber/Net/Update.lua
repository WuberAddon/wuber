-- Module: Net.Update
-- Purpose: "A newer Wuber is out" (round 11). Learns other players' Wuber versions from
--   messages that already arrive (driver beacons D field 11, ride requests R field 6, crew HI field
--   3: no new traffic), trusts a newer one when the founder says it (W.IsFounder on the message's
--   real sender key, never a name in a payload) or when a third of the players who said a newer one in the last 24 h (2 at
--   least) said it or higher (2.9.6: that may lower a saved one too; never one more than U.AHEAD above ours in its first
--   number; the founder's word goes before others'), keeps it in WuberDB.newer = { ver, at, sure, told }, and says so in one
--   line in the player's own chat window once the player is idle (2.9.19: no toast): once per session, and at most once a day
--   per account (told = { ver, at }, the last line; a still newer version may be told the same day). /wuber updates off
--   (WuberDB.updateNotes, nil = on) turns the line off. A saved version not heard again for 14 days is forgotten.
--   And the one line in the player's own chat window at Christmas (WuberDB.xmasSaid: when it was last said).
-- API: W.ParseVersion, W.CompareVersions, W.HeardVersion, W.NewerVersion, W.UPDATE_URL, Mod.Why, Mod.Christmas
--   Why(): nil, or the line /wuber why prints while a known newer version's notice is held back; read-only.
-- Internals: U, parse, parseCompare, splitChunks, comparePre, mine, news, saved, trust, agreed, prune, forgetAbove, busy, noticeOn, toldToday, tryNotice, schedule; for
--   tests: Mod.count, Mod.shown, Mod.tryNotice, Mod.U
-- Uses: (none)
-- Later: UI.Toasts (UI.ToastShowing), Net.Rides (W.RideActive), Drive.Queue (DR.Busy)
-- Events: listens Listen SETTINGS (updateNotes), login; fires NEWER_VERSION
-- Standalone: no
-- Test: tests/net/update_test.lua
-- From: new in round 11
--
-- Who is believed: Net.Inbox, Net.Requests and Drive.Team pass the key of the message's sender (the
-- game's own sender field). A version newer than ours from one ordinary player is only remembered
-- (at most U.MAX players, each for U.KEEP seconds); a second player saying it (or higher) makes it
-- trusted. With more than six such players a third of them must say it or higher (2.9.6), and what they say now stands in
-- for what is saved, higher or lower. What the founder said (sure = when) others never lower, nor raise for U.KEEP
-- seconds. Nothing is sent, nothing plays a sound, and the saved part is one small table.
-- Crew windows are usually one person's own characters: two of them count as two players (the brief
-- allows it; the founder's word or two senders is the rule).
-- Release rule: the founder's characters announce their own W.VERSION to every EU-PvE player, so bump
-- W.VERSION to a plain number only in the build that goes up on CurseForge; a test build says
-- "a.b.c-dev", which parse() rejects: nothing here runs for it, and a peer's "-dev" is never heard.
-- Test installs: the build the maintainer looks at in the game keeps the plain number (Leylines reads it), so it is
-- marked instead (W.IsTestBuild, Core.Base): such a build sends W.WireVersion ("a.b.c-dev", ignored above by older
-- copies) and, while marked, does not take the founder's word alone: two different players are needed.

local _, W = ...
local Mod = W.Module("Net.Update", {})

local U = {
	KEEP = 86400,  -- a player's report counts for 24 h
	MAX = 50,      -- at most 50 players remembered (a new one pushes out the oldest report)
	NEED = 2,      -- different players needed (the founder alone is enough) ...
	SHARE = 1 / 3, -- ... and this share of those who said a newer version than ours
	FIRST = 20,    -- seconds after login before a saved notice may show
	SOON = 5,      -- seconds after a newer version is first trusted
	FORGET = 14 * 86400, -- a saved version nobody repeated for 14 days is dropped (a forged one dies out)
	DAY = 86400,   -- the line comes at most once in this long, on all of the account's characters
	RETRY = 15,    -- while in combat, on a ride or summoning: look again this often
	AHEAD = 1,     -- a version is believed up to this many above ours in its first number
	URL = "curseforge.com/wow/addons/wuber",
}
Mod.U = U
W.UPDATE_URL = U.URL

-- "2.3.1" -> "2.3.1", 20301. Only three parts of digits, each 0..99 ("2.10.0" > "2.9.0");
-- anything else (letters, two or four parts, "100.0.0", spaces) -> nil.
local function parse(v)
	v = W.Str(v)
	if type(v) ~= "string" or #v > 8 then return nil end
	local a, b, c = v:match("^(%d%d?)%.(%d%d?)%.(%d%d?)$")
	if not a then return nil end
	a, b, c = tonumber(a), tonumber(b), tonumber(c)
	return a .. "." .. b .. "." .. c, a * 10000 + b * 100 + c
end

function W.ParseVersion(v) return parse(v) end

-- Parse "a.b.c" or "a.b.c-pre" (each numeric part 0..99) for W.CompareVersions.
local function parseCompare(v)
	v = W.Str(v)
	if type(v) ~= "string" or #v > 32 then return nil end
	local a, b, c, pre = v:match("^(%d%d?)%.(%d%d?)%.(%d%d?)%-(%a[%w%.]*)$")
	if not a then
		a, b, c = v:match("^(%d%d?)%.(%d%d?)%.(%d%d?)$")
	elseif pre:find("..", 1, true) or pre:sub(-1) == "." then
		return nil
	end
	if not a then return nil end
	return tonumber(a) * 10000 + tonumber(b) * 100 + tonumber(c), pre
end

local function splitChunks(s)
	local out = {}
	local i, len = 1, #s
	while i <= len do
		local j = s:find("%d", i)
		if j == i then
			local _, e = s:find("^%d+", i)
			out[#out + 1] = tonumber(s:sub(i, e))
			i = e + 1
		else
			local e = j and (j - 1) or len
			out[#out + 1] = s:sub(i, e)
			i = e + 1
		end
	end
	return out
end

local function comparePre(pa, pb)
	if pa == pb then return 0 end
	if pa == nil then return 1 end
	if pb == nil then return -1 end
	local aParts, bParts = {}, {}
	for part in (pa .. "."):gmatch("([^.]*)%.") do aParts[#aParts + 1] = part end
	for part in (pb .. "."):gmatch("([^.]*)%.") do bParts[#bParts + 1] = part end
	for i = 1, math.max(#aParts, #bParts) do
		local sa, sb = aParts[i], bParts[i]
		if sa == nil then return -1 end
		if sb == nil then return 1 end
		local ca, cb = splitChunks(sa), splitChunks(sb)
		for j = 1, math.max(#ca, #cb) do
			local xa, xb = ca[j], cb[j]
			if xa == nil then return -1 end
			if xb == nil then return 1 end
			if type(xa) == type(xb) then
				if xa ~= xb then return xa > xb and 1 or -1 end
			else
				return type(xa) == "string" and 1 or -1
			end
		end
	end
	return 0
end

-- -1, 0 or 1 (a older, the same, newer than b); nil when either isn't a version.
-- Handles optional prerelease suffixes ("2.9.10" > "2.9.10-rc10" > "2.9.10-rc2" > "2.9.10-rc1" > "2.9.9").
function W.CompareVersions(a, b)
	local x, pa = parseCompare(a)
	local y, pb = parseCompare(b)
	if not (x and y) then return nil end
	if x ~= y then return x > y and 1 or -1 end
	return comparePre(pa, pb)
end

-- this copy's version as a number (nil: W.VERSION isn't one, and nothing here runs)
local function mine()
	local _, n = parse(W.VERSION)
	return n
end

-- Whether version n is newer than ours (my) and may exist: 3.x is news to a 2.x copy, 9.x is nobody's release.
local function news(n, my)
	return n > my and math.floor(n / 10000) <= math.floor(my / 10000) + U.AHEAD
end

local function clock() return W.Now() end
local function wall()
	local ok, t = pcall(time)
	return ok and W.Num(t) or 0
end

-- The saved newer version, while it is still news to this copy (updated, or one that cannot be: it is cleared).
local function saved()
	local d = W.db
	if type(d) ~= "table" or d.newer == nil then return nil end
	local s, v, n = d.newer, nil, nil
	if type(s) == "table" then v, n = parse(s.ver) end
	local my = mine()
	local at = type(s) == "table" and W.Num(s.at) or nil
	local t = wall()
	if not (v and my and news(n, my)) or not at or (t > 0 and t - at > U.FORGET) then
		d.newer = nil
		return nil
	end
	return v, n
end

-- The newer version to tell the player about, or nil.
function W.NewerVersion() return (saved()) end

local function noticeOn()
	local d = W.db
	return type(d) == "table" and d.updateNotes ~= false
end

-- Busy: in combat, on a ride (rider), summoning / serving riders (driver), or another toast is up.
local function busy()
	if W.InCombat() then return "combat" end
	local UI = W.UI
	if type(UI) == "table" and type(UI.ToastShowing) == "function" and UI.ToastShowing() == true then return "toast" end
	if type(W.RideActive) == "function" and W.RideActive() == true then return "ride" end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Busy) == "function" and DR.Busy() == true then return "summoning" end
	if type(W.incoming) == "table" and #W.incoming > 0 then return "summoning" end
	return nil
end

local shown, waiting = false, false
local told -- the last line, { ver, at }: WuberDB.newer.told, read at login and saved again with every newer version
local schedule

-- version n was told less than a day ago, here or on another character (a newer one than was told may come)
local function toldToday(n)
	local at, _, was = type(told) == "table" and W.Num(told.at) or nil, nil, nil
	if at then _, was = parse(told.ver) end
	return was ~= nil and n <= was and math.abs(wall() - at) < U.DAY
end

-- The line in the player's own chat window: no toast, no sound, nothing sent. Once per session, once a day, only when idle
-- and the setting is on.
local function tryNotice()
	if shown or not noticeOn() then return false end
	local v, n = saved()
	if not v or toldToday(n) then return false end
	if busy() then
		schedule(U.RETRY)
		return false
	end
	W.Print(W.Lf("Wuber %s is out. Get it on CurseForge.", v))
	told = { ver = v, at = wall() }
	W.db.newer.told = told
	shown = true
	return true
end

schedule = function(secs)
	if waiting or shown then return end
	waiting = true
	W.After(secs, function()
		waiting = false
		tryNotice()
	end)
end

-- What the players agree on now (or, founder: the founder's word) stands in for what is saved, higher or lower; only the
-- founder's own word is never lowered by others, nor raised for U.KEEP seconds.
local function trust(v, n, founder)
	local d = W.db
	if type(d) ~= "table" then return end
	local t = wall()
	local _, have = saved()
	if have == n then
		d.newer.at = t -- heard again: kept another 14 days
		if founder then d.newer.sure = t end
		return
	end
	local sure = have and not founder and W.Num(d.newer.sure)
	if sure and (n < have or math.abs(t - sure) < U.KEEP) then return end
	d.newer = { ver = v, at = t, sure = founder and t or nil, told = told }
	W.Fire("NEWER_VERSION", v)
	schedule(U.SOON)
end

-- the reports: heard[key] = { v, n, at, seq }; count of them; arrived counts the reports in order, so two heard in
-- the same clock tick still have an order (the oldest is never picked by table walk order)
local heard, count, arrived = {}, 0, 0

local function prune()
	local cut = clock() - U.KEEP
	for k, e in pairs(heard) do
		if e.at < cut then
			heard[k] = nil
			count = count - 1
		end
	end
end

-- the newest version that U.SHARE of the players heard, and U.NEED at least, said (it or higher)
local function agreed()
	local list = {}
	for _, e in pairs(heard) do list[#list + 1] = e end
	if #list < U.NEED then return nil end
	table.sort(list, function(a, b) return a.n > b.n end)
	local e = list[math.max(U.NEED, math.ceil(#list * U.SHARE))]
	return e.v, e.n
end

-- The founder's version is the newest there is: reports of a higher one are forgotten (they count again when said again).
local function forgetAbove(n)
	for k, e in pairs(heard) do
		if e.n > n then
			heard[k] = nil
			count = count - 1
		end
	end
end

-- W.HeardVersion(key, ver): a message from the player with this key (the game's sender) said this
-- version. true when it was newer than ours and counted.
function W.HeardVersion(key, ver)
	local v, n = parse(ver)
	local my = mine()
	if not (v and my) or n < my or not (n == my or news(n, my)) then return false end
	key = W.Str(key)
	if not key or key == "" or key == W.myKey then return false end
	if W.IsFounder(key) and not W.IsTestBuild() then
		forgetAbove(n)
		if n == my then -- (the founder has what I have: a newer one saved from others is none)
			if saved() then W.db.newer = nil end
			return false
		end
		trust(v, n, true)
		return true
	end
	if n == my then return false end
	prune()
	if not heard[key] then
		if count >= U.MAX then
			local oldK, oldAt, oldSeq
			for k, e in pairs(heard) do
				if not oldAt or e.at < oldAt or (e.at == oldAt and e.seq < oldSeq) then
					oldK, oldAt, oldSeq = k, e.at, e.seq
				end
			end
			if oldK then
				heard[oldK] = nil
				count = count - 1
			end
		end
		count = count + 1
	end
	arrived = arrived + 1
	heard[key] = { v = v, n = n, at = clock(), seq = arrived }
	local av, an = agreed()
	if av then trust(av, an) end
	return true
end

-- after a relog: a saved notice shows once more, a day after the last line at the soonest (updated since: it is cleared)
W.OnLogin(function()
	local d = W.db
	told = type(d) == "table" and type(d.newer) == "table" and d.newer.told or nil
	if saved() then schedule(U.FIRST) end
	W.After(8, function() W.Safe("christmas", Mod.Christmas) end)
end)

-- (2.9.10) one line in the player's own chat window on 24 or 25 December, once a year: no card, no sound, nothing is sent
function Mod.Christmas()
	local d, ok, t = W.db, pcall(GetServerTime) -- (the clock W.IsXmasDay goes by)
	t = ok and W.Num(t)
	if type(d) ~= "table" or not t or not W.IsXmasDay() then return end
	local last = W.Num(d.xmasSaid)
	if last and math.abs(t - last) < 30 * 86400 then return end
	d.xmasSaid = t
	W.Print(W.L["Happy Christmas from Wuber! Thank you for every ride."])
end

-- the setting turned back on: the line may still come this session
W.Listen("SETTINGS", function(key)
	if key == "updateNotes" and noticeOn() and saved() then schedule(U.SOON) end
end)

-- /wuber why: nil when no newer version is known (or the notice is due to show), else one line naming
-- the first of tryNotice's rules that holds it back. Read-only (saved() would clear a stale field).
function Mod.Why()
	local d = W.db
	local s = type(d) == "table" and d.newer or nil
	if type(s) ~= "table" then return nil end
	local v, n = parse(s.ver)
	local my, at, t = mine(), W.Num(s.at), wall()
	if not (v and my and news(n, my)) or not at or (t > 0 and t - at > U.FORGET) then return nil end
	if shown then return W.Lf("Update notice: already shown this session (Wuber %s is out).", v) end
	if not noticeOn() then return W.L["Update notice: off (type /wuber updates on)."] end
	if toldToday(n) then return W.Lf("Update notice: already shown today (Wuber %s is out).", v) end
	local why = busy()
	if why == "combat" then return W.L["Update notice: not in combat."] end
	if why == "toast" then return W.L["Update notice: waits for another message to close."] end
	if why == "ride" then return W.L["Update notice: not during a ride."] end
	if why == "summoning" then return W.L["Update notice: not while you are summoning."] end
	return nil
end

-- for tests
function Mod.count() return count end
function Mod.shown() return shown end
Mod.tryNotice = tryNotice
