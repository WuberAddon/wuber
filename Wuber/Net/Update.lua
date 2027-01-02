-- Module: Net.Update
-- Purpose: what versions of Wuber say: reading and comparing them ("2.10.0" is newer than "2.9.0").
--   (4.2.1) "A newer Wuber is out" is gone. What was saved for it is cleared at login.
--   The one line in the player's own chat window at Christmas (WuberDB.xmasSaid: when it was last said).
--   And (2.9.9) which driver is left out of my lists: one whose own D does not fit the version it names, or names none
--   (tests/v299/version_fit_test.lua).
-- API: W.ParseVersion, W.CompareVersions, W.UPDATE_URL, W.LeftOut, Mod.Christmas, NETK.{FIT_GAP,FIT_SAME,FIT_KEEP}
-- Internals: parse, parseCompare, splitChunks, comparePre;
--   Mod.fit (every D that takes a row: Net.Beacons heardBeacon), Mod.tick (from Net.Inbox, every second); for
--   tests: Mod.unfit, Mod.resetFit
-- Uses: Net.Base
-- Later: Net.Beacons (list)
-- Events: login; sets Net.Beacons.anyLeftOut
-- Standalone: no
-- Test: tests/net/update_test.lua
-- From: new in round 11
--
-- Release rule: a copy names its own W.VERSION to every other one, so bump W.VERSION to a plain number only in the build that goes up on
-- CurseForge; a test build says "a.b.c-dev", which parse() rejects.
-- Test installs: the build the maintainer looks at in the game keeps the plain number (Leylines reads it), so it is
-- marked instead (W.IsTestBuild, Core.Base): such a build sends W.WireVersion ("a.b.c-dev").

local _, W = ...
local Mod = W.Module("Net.Update", { "Net.Base" })
local BaseMod, BeaconsMod = W.Mod("Net.Base"), W.Mod("Net.Beacons")
local NETK, now = BaseMod.NETK, BaseMod.now

NETK.FIT_GAP = 20  -- (2.9.9) seconds between the first D that does not fit its version and one that counts as the second
NETK.FIT_SAME = 60 -- ... and, for one without an order number, as long as the same text may be the first one repeated
NETK.FIT_KEEP = 700 -- ... and how long the last of them counts (a row lives 660 s at most: it is gone before)

W.UPDATE_URL = "curseforge.com/wow/addons/wuber" -- (Settings, Help)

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

W.OnLogin(function()
	local d = W.db
	if type(d) == "table" then d.newer = nil end -- (4.2.1: what older releases kept for the line that is gone)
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

---------------------------------------------------------------------------
-- (2.9.9) A D that does not fit the version it names
---------------------------------------------------------------------------
-- Two pairs are judged, because neither can come from any release:
--   field 34 "1" beside a version from before 2.9.6. The D of those releases ends at field 33 or earlier. Those that may write a
--   "1" there (2.9.6 to 4.2.0) make it in the same file as W.VERSION, so an update caught half way cannot mix the two.
--   (Field 33 is not judged: for some days copies existed that sent it and still said 2.9.0.)
--   field 11 (the version) empty beside a field 26 or 27 (its number, its place on the channels; both new in 2.6.5). Every
--   release names itself in every D, a fixed text. Only W.Encode could take it out, by cutting every text to nothing: then the
--   state (field 7) is empty too. A version that is strange, cut or unknown is not "none": listed.
-- Both halves are read from one and the same message, never from the row, which may hold older words.
-- Left out is a driver whose newest D does not fit when an earlier one did not either: another message by its order number
-- (one without a number: by its text, and the same text again after NETK.FIT_SAME s), NETK.FIT_GAP s or more before, and none
-- that fits in between. Any D that fits, or that leaves a doubt, ends it at once, and so does an error here. Only the driver's
-- own D counts, under a name that can be nobody else's; not the community's channel, which crosses worlds, and not a D that
-- takes no row (the other faction, another server type, a fare below the lowest: somebody else of that name). My own ride
-- stays as it is. Nothing is saved, sent or said.

-- the releases it is certain for, by their exact text: each numbers its D (field 26), none has a field 34
local ENDS_SOONER = {}
for ver in ("2.6.5 2.7.0 2.7.1 2.7.2 2.7.3 2.7.4 2.7.5 2.7.6 2.8.0 2.8.1 2.8.2 2.9.0 2.9.1 2.9.2 2.9.3 2.9.4 2.9.5"):gmatch("%S+") do ENDS_SOONER[ver] = true end
local unfit = {} -- key -> { n (order number), text (instead of one), first, at (when the first and the last one came), out }: only who sent such a D

local function number(v) return v ~= nil and v:find("^%d+$") ~= nil and (W.Int(v) or 0) > 0 end

local function misfits(f)
	if #f > 34 then return false end -- (more than any release sends: newer than this copy)
	local ver = f[11]
	if ver == "" then return (f[7] or "") ~= "" and (number(f[26]) or number(f[27])) end
	return f[34] == "1" and ENDS_SOONER[ver] == true and number(f[26])
end

function Mod.fit(key, addr, f, viaComm)
	local o = unfit[key]
	unfit[key] = nil -- (whatever happens below: listed)
	if not misfits(f) then return end
	if viaComm or not addr:find("^[A-Za-z]+ [A-Za-z]+$") then unfit[key] = o return end -- (perhaps somebody else of that name: no word either way)
	local n, t = number(f[26]) and W.Int(f[26]) or 0, now()
	local text = n == 0 and table.concat(f, "~") or nil
	if not o then
		o = { n = n, text = text, first = t }
	else
		local another = n > o.n
		if text then another = text ~= o.text or t - o.first >= NETK.FIT_SAME end
		if another and t - o.first >= NETK.FIT_GAP then o.out, BeaconsMod.anyLeftOut = true, true end
	end
	o.at = t
	unfit[key] = o
end

-- Whether this driver is left out of what offers drivers to a rider. Asked by W.IsHidden, which every list asks.
function W.LeftOut(key)
	key = W.Key(key)
	local o = unfit[key]
	if not (o and o.out == true and now() - o.at <= NETK.FIT_KEEP) then return false end
	local r = W.ride
	return not (type(r) == "table" and W.Key(r.driverKey) == key) -- (my ride goes on as it is until it is cleared)
end

-- The row lies where W.IsHidden says: among the drivers, or aside with the hidden ones.
local function settle(key)
	local from, to = W.hiddenDrivers, W.drivers
	if W.IsHidden(key) then from, to = to, from end
	local d = from[key]
	if not d then return end
	from[key] = nil
	if to == W.hiddenDrivers then to[key] = to[key] or d elseif not to[key] then BeaconsMod.list(key, d) end -- (2.9.15: asked like any other)
	W.DriversChanged()
end

function Mod.tick()
	for key, o in pairs(unfit) do
		if o.out then settle(key) end -- (my ride with them ended)
	end
end

-- for tests
function Mod.unfit() return unfit end
function Mod.resetFit() unfit = {} end
