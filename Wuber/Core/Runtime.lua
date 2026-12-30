-- Module: Core.Runtime
-- Purpose: Print/Error/Safe/Debug, timers, the event bus (W.On, W.Listen, W.Fire, W.OnLogin), names, money
--   and text helpers, sounds, combat/group facts, the blocked-action guard, and start-up (ADDON_LOADED ->
--   InitDB, PLAYER_LOGIN -> W.CheckModules, then the login functions).
-- API: W.Print, W.Error, W.Safe, W.errorLog, W.eventLog, W.debugLog, W.Debug, W.After, W.Every, W.Now, W.frame, W.On, W.Listen,
--   W.Fire, W.Sep, W.IsRealmTail, W.SplitName, W.Key, W.Tell, W.Short, W.Full, W.StreamOn, W.ShowName, W.ShowService, W.streamAlias, W.UnitName, W.Me, W.Int, W.Split,
--   W.Money, W.MoneyIcons, W.ParseMoney, W.NoCodes, W.Clean, W.Ago, W.SOUND, W.SOUND_ELSE, W.Sound, W.QuietWhy, W.InBattleground, W.NewsHeldInside, W.InCombat, W.InGroup, W.AfterCombat,
--   W.InInstance, W.Restricted, W.blocked, W.blockedAt, W.crumbs, W.Log (none until Core.Log is loaded), W.Crumb, W.Build, W.IsBlocked, W.IsProven, W.Try, W.RetryBlocked, W.OnLogin, W.GamepadUI
-- Internals: (none)
-- Uses: (none)
-- Later: Core.Perf, Core.Log (W.Log, W.LogState, W.LogPlace, W.LogRefused)
-- Events: listens On PLAYER_REGEN_ENABLED, On ADDON_ACTION_BLOCKED, On ADDON_ACTION_FORBIDDEN, On
--   ADDON_LOADED, On PLAYER_LEAVING_WORLD, On PLAYER_ENTERING_WORLD, On PLAYER_LOGIN, On PLAYER_LOGOUT; fires BLOCKED
-- Standalone: no
-- Test: tests/core/runtime_test.lua
-- From: Core.lua 530-984 (Wuber 2.2.1 + restructure step 0's W.CheckModules line)
--
local ADDON, W = ...
local Mod = W.Module("Core.Runtime", {})

---------------------------------------------------------------------------
-- Chat output and errors
---------------------------------------------------------------------------

function W.Print(...)
	local parts = { ... }
	for i = 1, #parts do parts[i] = tostring(parts[i]) end
	local text = "|cffffffffWuber|r: " .. table.concat(parts, " ")
	local f = DEFAULT_CHAT_FRAME
	if f and f.AddMessage then
		if not pcall(f.AddMessage, f, text) then print(text) end
	else
		print(text)
	end
end

-- (3.0.0) The one log behind "Bug report" is Core.Log. Until it is loaded (and after a /reload with the old file list) its calls do nothing.
W.Log, W.LogState = function() end, function() end
function W.LogPlace() return nil end
function W.LogRefused() end

local seenErrors, errorCount = {}, 0
-- (2.3.2, R3) the last 10 errors, for /wuber bug (UI.Bug): { at, where, text, n }, oldest
-- first; the same error again only counts (n) and moves its time. Session only, never sent.
W.errorLog = W.errorLog or {}
local function remember(log, cap, same, entry)
	local last = log[#log]
	if last and same(last, entry) then
		last.n, last.at = (last.n or 1) + 1, entry.at
		return
	end
	log[#log + 1] = entry
	while #log > cap do table.remove(log, 1) end
end
local function sameError(a, b) return a.where == b.where and a.text == b.text end
function W.Error(where, err)
	err = tostring(err)
	W.lastError = tostring(where) .. ": " .. err
	remember(W.errorLog, 10, sameError, { at = type(GetTime) == "function" and GetTime() or 0, where = tostring(where), text = err, n = 1 })
	local file, rest = err:match("([%w_]+[/\\][%w_/\\%.]*%.lua:%d+): ?(.*)$")
	file = file and file:gsub("\\", "/")
	if file and not file:find("Wuber/", 1, true) and not file:find("AddOns/", 1, true) then file = file:match("[^/]+$") end -- (a folder of this PC)
	W.Log("error", (file or tostring(where)):gsub("^.*Wuber/", ""), nil, rest or err)
	if seenErrors[err] or errorCount >= 5 then return end
	seenErrors[err] = true
	errorCount = errorCount + 1
	W.Print("|cffff5050error|r in " .. tostring(where) .. ": " .. err)
end

-- Runs fn(...) and reports an error instead of raising it. Returns ok, results.
local function report(where, ok, ...)
	if not ok then W.Error(where, (...)) end
	return ok, ...
end
function W.Safe(where, fn, ...)
	return report(where, pcall(fn, ...))
end

-- Developer notes that never reach chat: W.Debug(kind, text) keeps the last 40 in
-- W.debugLog ({ at, kind, text }). the test addon hooks this to log them.
W.debugLog = W.debugLog or {}
function W.Debug(kind, text)
	local log = W.debugLog
	log[#log + 1] = { at = type(GetTime) == "function" and GetTime() or 0, kind = tostring(kind), text = tostring(text) }
	while #log > 40 do table.remove(log, 1) end
end

---------------------------------------------------------------------------
-- Timers
---------------------------------------------------------------------------

-- Per-dispatch scratch cache for W.UnitName/InCombat/InGroup/InInstance; cleared on exit, W.Try, or nested OnEvent.
-- unitCache is bounded to UNIT_CACHE_MAX (64) entries.
local UNIT_CACHE_MAX = 64
local unitCache, unitCacheN, cacheDepth = {}, 0, 0
local inCombatCache, inGroupCache, inInstanceCache
local function clearCache()
	if unitCacheN > 0 then for k in pairs(unitCache) do unitCache[k] = nil end; unitCacheN = 0 end
	inCombatCache, inGroupCache, inInstanceCache = nil, nil, nil
end
local function endCache()
	cacheDepth = cacheDepth - 1
	if cacheDepth <= 0 then cacheDepth = 0; clearCache() end
end

local function runTimer(kind, delay, fn)
	cacheDepth = cacheDepth + 1
	local p = W.Perf
	local ok, err
	if p and p.on and p.Run then
		ok, err = p.Run(kind .. ":" .. tostring(delay), fn)
	else
		ok, err = pcall(fn)
	end
	endCache()
	if not ok then W.Error(kind, err) end
end

function W.After(delay, fn)
	C_Timer.After(delay, function() runTimer("timer", delay, fn) end)
end

-- A repeating timer; returns the ticker (ticker:Cancel() stops it).
function W.Every(delay, fn)
	return C_Timer.NewTicker(delay, function() runTimer("ticker", delay, fn) end)
end

function W.Now() return GetTime() end

---------------------------------------------------------------------------
-- Events: W.On(event, fn(...)) - many handlers per event, each run under pcall
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}
W.frame = frame

function W.On(event, fn)
	local list = handlers[event]
	if not list then
		list = {}
		handlers[event] = list
		pcall(frame.RegisterEvent, frame, event) -- an event this client does not know is skipped
	end
	list[#list + 1] = fn
end

-- (TEST BUILDS ONLY, W.LabStranger) events a private test driver never hears from a stranger; the value is where the
-- sender stands. Wuber's own addon messages are judged by kind in Net.Inbox instead.
local FROM = { CHAT_MSG_ADDON = 4, CHAT_MSG_WHISPER = 2, CHAT_MSG_CHANNEL = 2, CHAT_MSG_SAY = 2, CHAT_MSG_YELL = 2,
	CHAT_MSG_PARTY = 2, CHAT_MSG_PARTY_LEADER = 2, CHAT_MSG_RAID = 2, CHAT_MSG_RAID_LEADER = 2 }

frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	if W.LabCrewWaiver == true and FROM[event] and not (event == "CHAT_MSG_ADDON" and ... == W.PREFIX)
		and W.LabStranger((select(FROM[event], ...))) then return end
	if cacheDepth > 0 then clearCache() end
	cacheDepth = cacheDepth + 1
	local p = W.Perf
	local timing = p and p.on and p.Run
	for i = 1, #list do
		local ok, err
		if timing then
			ok, err = timing(event, list[i], ...)
		else
			ok, err = pcall(list[i], ...)
		end
		if not ok then W.Error(event, err) end
	end
	endCache()
end)

-- Internal messages between Wuber's own files: W.Listen(name, fn(...)), W.Fire(name, ...).
-- Names in use (see SPEC.md): "DRIVERS" (the driver list changed), "RIDE" (the buyer's
-- ride changed state), "REQUESTS" (a driver's incoming requests changed), "SETTINGS".
local listeners = {}
-- (2.3.2, R3) the last 20 internal messages, by name only (never their values), for /wuber bug:
-- W.eventLog { at, name, n }, oldest first; a run of the same name only counts (n).
W.eventLog = W.eventLog or {}
local function sameEvent(a, b) return a.name == b.name end
-- (3.0) What a clock says again at every tick is no news: kept in the log, it would push out what happened.
local TICKS = { WUBER_HOUR_DUE = true }
function W.Listen(name, fn)
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], fn)
end

function W.Fire(name, ...)
	-- a repeat only counts: no new table (no garbage per event)
	if not TICKS[name] then
		local log, key, at = W.eventLog, tostring(name), type(GetTime) == "function" and GetTime() or 0
		local last = log[#log]
		if last and last.name == key then
			last.n, last.at = (last.n or 1) + 1, at
		else
			remember(log, 20, sameEvent, { at = at, name = key, n = 1 })
		end
	end
	local list = listeners[name]
	if not list then return end
	cacheDepth = cacheDepth + 1
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok then W.Error(name, err) end
	end
	endCache()
end

---------------------------------------------------------------------------
-- Names (WoW Forever: "First Surname"; other spellings "First-Surname", "-Realm")
---------------------------------------------------------------------------

function W.Sep()
	local c = Constants and Constants.CharacterNameSeparatorConsts
	local sep = c and c.CHARACTERNAME_SURNAME_SEPARATOR
	if type(sep) == "string" and sep ~= "" then return sep end
	return " "
end

-- Our own realm, lower case without spaces ("" when unknown).
local function ownRealm()
	local r
	if type(GetNormalizedRealmName) == "function" then r = W.Str(GetNormalizedRealmName()) end
	if not r and type(GetRealmName) == "function" then r = W.Str(GetRealmName()) end
	return r and r:lower():gsub("[%s%-']", "") or ""
end

-- Whether the text after a name's last "-" is a realm: our own
-- realm; or a Forever server node, which always carries digits or starts "CAMWOW", with or
-- without spaces ("CAMWOW EU4 Realm 7", "CAMWOWEU4Realm7PvE"). Name parts never hold digits.
function W.IsRealmTail(tail)
	tail = W.Str(tail)
	if not tail or tail == "" then return false end
	local low = tail:lower()
	local realm = ownRealm()
	if realm ~= "" and low:gsub("[%s%-']", "") == realm then return true end
	return low:find("%d") ~= nil or low:find("^camwow") ~= nil
end

-- A name without its realm and in "First Surname" form, as typed: "Dan-CAMWOWEU4Realm7PvE"
-- -> "Dan"; "Ana-Smith" -> "Ana Smith"; "Jean-Luc Picard" stays; "Jean-Luc-Picard" (the
-- macro spelling) -> "Jean-Luc Picard" (the last "-" of a name without spaces parts it).
function W.SplitName(name)
	name = W.Str(name)
	if not name then return nil end
	-- no "-" in it: none of the three rules below can apply, the name stays as it is
	if not name:find("-", 1, true) then return name end
	local person = name:match("^(%S+ %S+)%-.+$")
	if person then return person end
	local base, tail = name:match("^(.-)%-([^%-]+)$")
	if base and base ~= "" and W.IsRealmTail(tail) then name = base end
	if not name:find(" ", 1, true) then
		local first, last = name:match("^(.+)%-([^%-]+)$")
		if first and first ~= "" then name = first .. " " .. last end
	end
	return name
end

-- One spelling per player, whatever the game hands over: "Ana Smith", "Ana-Smith" and
-- "Ana Smith-OurRealm" are all "ana smith". On WoW Forever the realm is the server node
-- ("CAMWOW EU4 Realm 5"), which differs between characters who can still whisper each other
-- by name, so any realm is dropped. A hyphen inside a name part stays ("jean-luc picard").
-- (A name without a "-" has one key for good: nothing in it depends on the realm, so the answer is kept per spelling. A name
-- with a "-" may end in our own realm, which the game can still be telling us late, so it is worked out every time.)
local keyOf, keyCount = {}, 0
local keyHyphen, keyHyphenCount, keyHyphenRealm = {}, 0, nil
function W.Key(name)
	local plain = W.Str(name)
	if not plain then return nil end
	local cacheable = not plain:find("-", 1, true)
	if cacheable then
		local hit = keyOf[plain]
		if hit ~= nil then return hit or nil end
	else
		local r = type(GetNormalizedRealmName) == "function" and W.Str(GetNormalizedRealmName())
			or (type(GetRealmName) == "function" and W.Str(GetRealmName())) or ""
		if r ~= keyHyphenRealm then keyHyphen, keyHyphenCount, keyHyphenRealm = {}, 0, r end
		local hit = keyHyphen[plain]
		if hit ~= nil then return hit or nil end
	end
	name = W.SplitName(plain)
	if not name then return nil end
	local k = name:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	k = k:gsub("%-+", "-"):gsub(" %-", " "):gsub("%- ", " "):gsub("^%-", ""):gsub("%-$", "")
	if k == "" then k = nil end
	if cacheable then
		if keyCount >= 4000 then keyOf, keyCount = {}, 0 end
		keyOf[plain] = k or false
		keyCount = keyCount + 1
	else
		if keyHyphenCount >= 2000 then keyHyphen, keyHyphenCount = {}, 0 end
		keyHyphen[plain] = k or false
		keyHyphenCount = keyHyphenCount + 1
	end
	return k
end

-- The name as a whisper macro line takes it: no spaces ("Anita-Lift"). Blizzard's chat
-- box reads both "First-Surname" and "First Surname"; only the first survives text after it.
function W.Tell(name)
	return (tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", "-"))
end

-- The whole name without its realm ("Ana Smith"): for crew characters and my own, which often share a first name.
function W.Full(name)
	if type(name) ~= "string" then return "?" end
	return W.SplitName(name) or name
end

-- "Ana Smith" -> "Ana"
function W.Short(name)
	if type(name) ~= "string" then return "?" end
	local n = W.SplitName(name) or name
	return n:match("^(%S+) ") or n
end

-- (2.7.1) "Streaming: hide names". The ONE function every drawer calls to show another player's name. Display only:
-- nothing sent, saved, matched or whispered ever goes through it (those keep the real name). Off (the default) it is
-- W.Short(name) (first name), W.Full(name) with form "full" (crew, who share first names) or the name as given with form "as". On (W.db.streamHide) every
-- player but me shows as "Rider 1", "Driver 2", ...: one number per player for the whole session, counted per role, and
-- the role a player is first drawn in stays theirs. role: "rider", "driver", "seller" (heard in public chat, never a driver), "clicker" (UI.Driver.FindClickers) or "mage" (Wuber Eats); none = a rider.
-- A text that is no name ("", "?", a placeholder like "your driver" the caller leaves alone) is returned as it is.
local STREAM_ALIAS_CAP = 2000
local streamOrder, streamHead, streamSize = {}, 1, 0
W.streamAlias = { byKey = {}, shown = {}, count = { rider = 0, driver = 0, seller = 0, clicker = 0, mage = 0 } }
function W.StreamOn() return type(W.db) == "table" and W.db.streamHide == true end
function W.ShowName(name, role, form)
	if type(name) ~= "string" then return "?" end
	local plain = form == "as" and name or form == "full" and W.Full(name) or W.Short(name)
	if name == "" or name == "?" or not W.StreamOn() then return plain end
	local a = W.streamAlias
	if a.shown[name] then return name end -- already a "Rider 1": a view-model's field drawn twice is not aliased again
	local key = W.Key(name)
	if not key or key == W.myKey then return plain end
	local hit = a.byKey[key]
	if not hit then
		if next(a.byKey) == nil then streamOrder, streamHead, streamSize = {}, 1, 0 end
		if streamSize >= STREAM_ALIAS_CAP then
			local oldKey = streamOrder[streamHead]
			streamOrder[streamHead] = nil
			streamHead = streamHead + 1
			streamSize = streamSize - 1
			if oldKey then
				local old = a.byKey[oldKey]
				if old and old.text then a.shown[old.text] = nil end
				a.byKey[oldKey] = nil
			end
		end
		if role ~= "rider" and role ~= "driver" and role ~= "seller" and role ~= "clicker" and role ~= "mage" then
			role = "rider"
		end
		a.count[role] = a.count[role] + 1
		hit = { role = role, n = a.count[role] }
		a.byKey[key] = hit
		streamOrder[streamHead + streamSize] = key
		streamSize = streamSize + 1
	end
	local text = hit.text
	if not text then
		if hit.role == "driver" then text = W.Lf("Driver %d", hit.n)
		elseif hit.role == "seller" then text = W.Lf("Seller %d", hit.n)
		elseif hit.role == "clicker" then text = W.Lf("Clicker %d", hit.n)
		elseif hit.role == "mage" then text = W.Lf("Mage %d", hit.n)
		else text = W.Lf("Rider %d", hit.n) end
		hit.text, a.shown[text] = text, true
	end
	return text
end

-- The name riders see for a driver: their service name, or their character's name when they set none (the beacon fills it
-- in, W.CleanService). While names are hidden, a service that is just the character's name is shown as W.ShowName shows it.
-- A service name the driver chose often has their own name in it ("Mia's Rides"): that part is swapped for the alias too.
local function swapWord(text, word, alias)
	if #word < 2 then return text end
	local low, lw, out, at = text:lower(), word:lower(), {}, 1
	while true do
		local s, e = low:find(lw, at, true)
		if not s then break end
		local before, after = text:sub(s - 1, s - 1), text:sub(e + 1, e + 1)
		if (s == 1 or not before:find("%w")) and (after == "" or not after:find("%w")) then
			out[#out + 1] = text:sub(at, s - 1) .. alias
		else
			out[#out + 1] = text:sub(at, e)
		end
		at = e + 1
	end
	out[#out + 1] = text:sub(at)
	return table.concat(out)
end
-- (3.0.0) What older copies kept of a character's name (W.PlainName), in a ride or trip saved before: "Jrgen" of Jürgen, the word "Driver" of
-- a Cyrillic, Korean or Chinese one. Whether service is that and no more. A name in plain letters never is: "Driver" is then what the driver
-- typed. (What is left of a name is kept: this runs for each driver at each redraw.)
local PLAIN_ONLY = "[^%w '%-]"
local leftOf, leftCount = {}, 0
local function onlyLeft(service, name)
	if not name:find(PLAIN_ONLY) then return false end
	local full = W.Full(name)
	local left = leftOf[name]
	if not left or left.full ~= full then
		left = { full = full }
		-- (without its realm as the driver sends it, with it as heard; cleaned once more by who hears it, which cuts a long one shorter)
		for _, n in ipairs(full:find(PLAIN_ONLY) and { full, name } or {}) do
			local once = W.PlainName(n)
			left[once] = true
			left[W.Clean(once, 24):gsub(" $", "")] = true
		end
		if leftCount >= 200 then leftOf, leftCount = {}, 0 end
		leftOf[name], leftCount = left, leftCount + 1
	end
	return left[service] == true
end
-- -> the words to draw; and, only where the character's name stands for what cleaning left of it, the words that stood there until 3.0.0
-- (the search on Ride home goes on finding the driver by them)
function W.ShowService(service, name, role)
	if type(service) ~= "string" or service == "" or type(name) ~= "string" or not W.StreamOn() then
		if type(service) == "string" and service ~= "" then
			if type(name) == "string" and onlyLeft(service, name) then return W.ShowName(name, role or "driver", "as"), service end
			return service
		end
		if type(name) ~= "string" then return service end
		return W.ShowName(name, role or "driver", "as")
	end
	local alias = W.ShowName(name, role or "driver", "as")
	if alias == name then return onlyLeft(service, name) and name or service end -- my own name, or a name left as it is
	if W.Key(service) == W.Key(name) then return alias end
	-- one mark per hit, the alias put in last: a first name that is also a word of the alias ("Driver") is never
	-- matched again inside "Driver 1"
	local full, short = W.Full(name), W.Short(name)
	local out = swapWord(service, full, "\0")
	if short ~= full then out = swapWord(out, short, "\0") end
	out = out:gsub("%z", function() return alias end)
	if onlyLeft(service, name) then return alias, out end
	-- (3.0.0) their name in other letters or capitals ("JÜRGEN's Rides"): the alias alone
	if (service .. name):find("[\128-\255]") and W.HasLook(out, short) then return alias end
	return out
end

-- A unit's full name. Forever: the player's own UnitName carries both parts in its first
-- return; every other unit returns first name and surname separately.
function W.UnitName(unit)
	if type(UnitName) ~= "function" or not unit then return nil end
	local strUnit = cacheDepth > 0 and type(unit) == "string"
	if strUnit and unitCache[unit] ~= nil then return unitCache[unit] or nil end
	local ok, first, surname = pcall(UnitName, unit)
	local res
	if ok then
		first, surname = W.Str(first), W.Str(surname)
		if first and first ~= UNKNOWNOBJECT and first ~= UNKNOWN and first ~= "Unknown" then
			res = surname and (first .. W.Sep() .. surname) or first
		end
	end
	if strUnit and unitCacheN < UNIT_CACHE_MAX then unitCache[unit], unitCacheN = res or false, unitCacheN + 1 end
	return res
end

function W.Me() return W.myName or W.UnitName("player") or "?" end

---------------------------------------------------------------------------
-- Money and text
---------------------------------------------------------------------------

-- A network number: digits only, at most 9 of them, else nil. (tonumber would also take
-- "inf", "nan", "1e9" and "0x10".)
function W.Int(s)
	if type(s) == "number" then
		if s ~= s or s < 0 or s > 999999999 or s % 1 ~= 0 then return nil end
		return s
	end
	if type(s) ~= "string" or not s:match("^%d+$") or #s > 9 then return nil end
	return tonumber(s)
end

-- "a~b~~c" -> { "a", "b", "", "c" } (empty fields kept, nothing extra at the end).
function W.Split(text)
	local out = {}
	if type(text) ~= "string" then return out end
	for field in (text .. "~"):gmatch("(.-)~") do out[#out + 1] = field end
	return out
end

-- (3.0.0) W.Money for what a player reads on a screen: nothing to pay is "free" in their own language. W.Money itself also
-- goes into chat lines, which stay English.
function W.MoneyShown(copper)
	if (tonumber(copper) or 0) < 0.5 then return W.LC("price", "free") end
	return W.Money(copper)
end

-- 52500 -> "5g 25s"; 5000 -> "50s"
function W.Money(copper)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	if copper <= 0 then return "free" end
	local g = math.floor(copper / 10000)
	local s = math.floor(copper % 10000 / 100)
	local c = copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if c > 0 then out[#out + 1] = c .. "c" end
	return table.concat(out, " ")
end

-- (round 9, S18) Money with the game's coin icons, as the game's own money text shows it: "23" and
-- a silver coin, "1" gold coin "20" silver coin. For where an amount sits next to a time, so "23s"
-- can't read as 23 seconds; everywhere else W.Money's "23s" stays. 0 or less: "0" and a gold coin.
local COINS = {
	g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
	s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
	c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
function W.MoneyIcons(copper)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	if copper <= 0 then return "0" .. COINS.g end
	local g = math.floor(copper / 10000)
	local s = math.floor(copper % 10000 / 100)
	local c = copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. COINS.g end
	if s > 0 then out[#out + 1] = s .. COINS.s end
	if c > 0 then out[#out + 1] = c .. COINS.c end
	return table.concat(out, " ")
end

-- "5" and "5g" are five gold; "50s", "2g 50s", "2.5g" work too. Copper, or nil.
function W.ParseMoney(text)
	if type(text) ~= "string" then return nil end
	local t = text:lower():gsub("%s+", "")
	if t == "" then return nil end
	if t:match("^%d*%.?%d+$") then
		local bare = tonumber(t)
		if not bare or bare > 99999 then return nil end
		return math.floor(bare * 10000 + 0.5)
	end
	if t:gsub("[%d%.]+[gsc]", "") ~= "" then return nil end
	local total, any = 0, false
	for amount, unit in t:gmatch("([%d%.]+)([gsc])") do
		local n = tonumber(amount)
		if not n then return nil end
		total = total + n * (unit == "g" and 10000 or (unit == "s" and 100 or 1))
		any = true
	end
	if not any or total > 999999999 then return nil end
	return math.floor(total + 0.5)
end

-- Text without the game's own codes: pictures, atlas pictures and Battle.net names go, a link keeps the words it shows,
-- colours go. A "|" somebody typed (the game hands it over as "||") shows as "/" first, so it opens no code and no words go
-- with it. A lone "|" stays (W.Clean takes it out).
function W.NoCodes(text)
	return (tostring(text or ""):gsub("||", "/"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
		:gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|cn[^:|]*:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- One line of plain text, no colour or link codes, at most `max` bytes (never splits a
-- UTF-8 letter).
function W.Clean(text, max)
	text = tostring(text or ""):gsub("|", ""):gsub("[\r\n\t~]+", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	max = max or 60
	if #text > max then
		local cut = max
		while cut > 0 do
			local b = text:byte(cut + 1)
			if not b or b < 128 or b >= 192 then break end
			cut = cut - 1
		end
		text = text:sub(1, cut)
	end
	return text
end

-- "just now", "2 min ago"
function W.Ago(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	if seconds < 45 then return W.L["just now"] end
	local m = math.floor(seconds / 60 + 0.5)
	if m < 60 then return W.Lf("%d min ago", m) end
	return W.Lf("%d h ago", math.floor(m / 60 + 0.5))
end

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

-- What plays for each name: a file of Wuber's own (Media/sound, 3.0.0), or the number of a sound of the game's.
-- request: a rider asks this driver; yes: the driver said yes; ready: the summon is up; coin/tip: a fare paid; click: a button; wrong:
-- something did not work; meal: the food is on its way; served: it is here; baller: BALLER MODE; hour: WUBER HOUR begins; lead: somebody in
-- chat may want a ride; trade: the gold is in the trade window; milestone: a ride milestone. (GLOW UP's three: FX.Moments.)
-- Of the game's: open/close the bag sounds; found the ready check; alert (the driver's alerts) the raid warning; ping; invite: somebody
-- joined the raid while driving; fare1..fare8: the rising run of fares.
local OWN = "Interface\\AddOns\\Wuber\\Media\\sound\\"
W.SOUND = {
	request = OWN .. "ride_request.ogg", yes = OWN .. "driver_yes.ogg", ready = OWN .. "summon_ready.ogg", coin = OWN .. "paid.ogg", tip = OWN .. "paid.ogg",
	click = OWN .. "tap.ogg", wrong = OWN .. "error.ogg", meal = OWN .. "food_on_way.ogg", served = OWN .. "food_arrived.ogg",
	baller = OWN .. "baller_mode.ogg", hour = OWN .. "wuber_hour.ogg", lead = OWN .. "chat_lead.ogg", trade = OWN .. "payment_ready.ogg",
	milestone = OWN .. "milestone.ogg",
	open = 850, close = 851, ping = 3175, found = 8960, alert = 8959,
	invite = (rawget(_G, "SOUNDKIT") or {}).IG_PLAYER_INVITE or 880,
	fare1 = 856, fare2 = 841, fare3 = 850, fare4 = 851, fare5 = 3175, fare6 = 5274, fare7 = 8960, fare8 = 8959,
}
-- What plays instead when the game will not play the file (it only knows the files that were there when it started): the first that does
W.SOUND_ELSE = { request = { 8960 }, yes = { 8960 }, ready = { 8959 }, coin = { 120 }, tip = { 888 }, click = { 856 }, meal = { 8960 }, served = { 8960 },
	wrong = { 847 }, baller = { 888 }, hour = { 8959 }, lead = { 278769, 3175 }, trade = { 39516, 891 }, milestone = { 888 } }

-- true when the game plays it (a file's own channel is the one a number has: the effects)
local function playOne(id, master)
	local ok, plays
	if type(id) == "string" then
		ok, plays = pcall(rawget(_G, "PlaySoundFile"), id, master and "Master" or "SFX")
	elseif master then
		ok, plays = pcall(PlaySound, id, "Master")
	else
		ok, plays = pcall(PlaySound, id)
	end
	return ok and plays and true or false
end

-- The quiet rules: the one answer to "may news come now?", for sounds (W.Sound's second argument) and for pop-ups
-- (UI.MayOpen). Returns why not: "combat", "loading" (a loading screen while playing and the first seconds after it), "instance"
-- (a dungeon, raid, battleground or arena; a battleground lets news through with "Alerts in battlegrounds" on, W.NewsHeldInside),
-- "away" (AFK); nil when news may come. News is what can wait: a favourite or
-- a watched place online, an advert that is due. What matters now (a summon ready, the portal call, a rider who asked
-- you) and the answer to the player's own click never ask.
-- buyer (optional, true): for a possible buyer (a line in public chat) while this player drives: only a fight and an
-- instance hold that back. A driver who is away and still open is doing something else and waits for exactly this sound.
local QUIET_AFTER_LOAD = 5 -- seconds
local worldLoading, worldAt = false, nil
W.On("PLAYER_LEAVING_WORLD", function() worldLoading = true end)
W.On("PLAYER_ENTERING_WORLD", function()
	if worldLoading then worldLoading, worldAt = false, GetTime() end -- (not a login or a /reload: UI.MayOpen has its own wait)
end)

function W.QuietWhy(buyer)
	if W.InCombat() then return "combat" end
	if not buyer and (worldLoading or (worldAt and GetTime() - worldAt < QUIET_AFTER_LOAD)) then return "loading" end
	if W.NewsHeldInside() then return "instance" end
	if not buyer and type(UnitIsAFK) == "function" then
		local ok, v = pcall(UnitIsAFK, "player")
		if ok and W.Plain(v) == true then return "away" end
	end
	return nil
end

-- news (optional, true): this sound can wait, so it is not played at all while W.QuietWhy() has a reason.
function W.Sound(which, news)
	if not (W.db and W.db.sound and PlaySound) then return end
	if which == "click" and W.db.clickSound == false then return end -- (3.0.1: "Button sounds" off)
	if news and W.QuietWhy() then return end
	local master = W.db.soundMaster == true
	if playOne(W.SOUND[which] or which, master) then return end
	for _, id in ipairs(W.SOUND_ELSE[which] or {}) do
		if playOne(id, master) then return end
	end
end

---------------------------------------------------------------------------
-- Combat and groups
---------------------------------------------------------------------------

function W.InCombat()
	if cacheDepth > 0 and inCombatCache ~= nil then return inCombatCache end
	local v = type(InCombatLockdown) == "function" and W.Plain(InCombatLockdown()) == true
	if cacheDepth > 0 then inCombatCache = v end
	return v
end

function W.InGroup()
	if cacheDepth > 0 and inGroupCache ~= nil then return inGroupCache end
	local v = type(IsInGroup) == "function" and (W.Plain(IsInGroup()) == true)
		or type(IsInGroup) ~= "function" and ((W.Num(GetNumGroupMembers and GetNumGroupMembers()) or 0) > 0)
	if cacheDepth > 0 then inGroupCache = v end
	return v
end

-- Runs fn now, or as soon as combat ends (secure frames can't change during combat).
local afterCombat = {}
function W.AfterCombat(fn)
	if not W.InCombat() then
		W.Safe("after combat", fn)
		return
	end
	afterCombat[#afterCombat + 1] = fn
	W.Log("game.fight", "holds-a-change")
end
W.On("PLAYER_REGEN_ENABLED", function()
	local list = afterCombat
	afterCombat = {}
	for i = 1, #list do W.Safe("after combat", list[i]) end
end)

function W.InInstance()
	if cacheDepth > 0 and inInstanceCache ~= nil then return inInstanceCache end
	local ok, inside
	if type(IsInInstance) == "function" then ok, inside = pcall(IsInInstance) end
	local v = ok and W.Plain(inside) == true or false
	if cacheDepth > 0 then inInstanceCache = v end
	return v
end

-- (2.8.2) inside a battleground: IsInInstance's second value is "pvp" (an arena is "arena", a dungeon "party", a raid "raid")
function W.InBattleground()
	if type(IsInInstance) ~= "function" then return false end
	local ok, inside, kind = pcall(IsInInstance)
	return ok and W.Plain(inside) == true and W.Plain(kind) == "pvp" or false
end

-- (2.8.2) Does this instance hold news back (the quiet rules, favourites online, riders waiting)? Every instance does, except a
-- battleground while "Alerts in battlegrounds" (W.db.bgAlerts, off by default) is on. Only news: automatic invites and whispers
-- stay paused in every instance (Drive.Service's DR.AutoPauseReason and Drive.AutoReply ask W.InInstance, not this; a
-- battleground pauses them even with the automatic pause off).
function W.NewsHeldInside()
	if not W.InInstance() then return false end
	return not (W.db and W.db.bgAlerts == true and W.InBattleground())
end

-- Whether the game restricts addons just now, so a call its documentation marks HasRestrictions (SetPropagateMouseClicks,
-- SetPropagateKeyboardInput, SendChatMessage...) would be refused with "Interface action failed because of an AddOn":
-- a fight, a boss fight, a keystone, a battleground or arena match, or a restricted map (Enum.AddOnRestrictionType,
-- C_RestrictedActions.IsAddOnRestrictionActive; RestrictedActionsConstantsDocumentation.lua). A battleground's match is
-- restricted out of combat too (a player's report, 20 Dec 2026). A client that cannot say: every instance counts.
local RESTRICTION_KINDS = { { "Combat", 0 }, { "Encounter", 1 }, { "ChallengeMode", 2 }, { "PvPMatch", 3 }, { "Map", 4 } }
function W.Restricted()
	if W.InCombat() then return true end
	local RA = rawget(_G, "C_RestrictedActions")
	local ask = type(RA) == "table" and RA.IsAddOnRestrictionActive or nil
	if type(ask) ~= "function" then return W.InInstance() end
	local E = type(Enum) == "table" and type(Enum.AddOnRestrictionType) == "table" and Enum.AddOnRestrictionType or {}
	for _, k in ipairs(RESTRICTION_KINDS) do
		local ok, on = pcall(ask, E[k[1]] or k[2])
		if ok and W.Plain(on) == true then return true end
	end
	return false
end

-- What the game refused this addon (ADDON_ACTION_BLOCKED / _FORBIDDEN): W.blocked[func] = true.
W.blocked = {}

-- Calls the game may refuse, run through W.Try under a name ("cap"). A refusal is kept per
-- client build in W.db.blockedBuild[build][cap], so the same call is never tried again on
-- that build; the player gets the button instead (no message for these quiet ones).
-- cap names: "accept" (AcceptGroup), "trade" (AcceptTrade / SetTradeMoney), "leave" (LeaveParty);
-- 2.0's driver engine adds "invite" (InviteUnit), "chat" (SendChatMessage), "comm" (the
-- crew's addon messages), "bell" (the alert character's whispers) and "trade-open"
-- (InitiateTrade); "trade-close" (CloseTrade, 2.7.0: a gifted ride's trade); "trade-item" and "trade-item-click" (3.0.0, Eats.Handover:
-- a stack from the bags into the trade window, by itself and inside the Mage's click).
local CAP_OF = { { "AcceptGroup", "accept" }, { "DeclineGroup", "decline" }, { "AcceptTrade", "trade" }, { "SetTradeMoney", "trade" },
	{ "LeaveParty", "leave" }, { "InitiateTrade", "trade-open" }, { "CloseTrade", "trade-close" }, { "InviteUnit", "invite" },
	{ "SendChatMessage", "chat" }, { "PickupContainerItem", "trade-item" }, { "ClickTradeButton", "trade-item" } }
local QUIET = { accept = true, decline = true, leave = true, ["trade-item"] = true }
local guard, lastTry = nil, nil
local saidBlocked = {} -- session only: the blocked-action messages already printed

-- The client build ("?" when unknown).
function W.Build()
	if type(GetBuildInfo) ~= "function" then return "?" end
	local ok, _, build = pcall(GetBuildInfo)
	build = ok and W.Plain(build) or nil
	return build ~= nil and tostring(build) or "?"
end

-- (2.9.15) A refusal is certain when it comes while the call runs. One without a name just after it is a guess, and is not saved: the
-- call rests for a while, longer each time, so one the game really forbids is tried a few times a session at most and a wrong blame
-- is over by itself. The crew's messages are never saved as refused, a crew cannot do without them. held[cap] = { n, till, at }.
local REST = { 10, 120 } -- seconds after the first and the second refusal; from the third on until the next login or /reload
local REST_COMM = { 5, 30, 300 } -- the crew's messages; from the third on one try in five minutes, and at the player's own click
local REST_FRESH = 600 -- a refusal this long after the last one counts as the first again
local held = {}

local function rest(cap, func)
	local h, t = held[cap], W.Now()
	if h and t < h.till then return end
	h = { n = (h and t - h.at < REST_FRESH and h.n or 0) + 1, at = t }
	held[cap] = h
	h.till = t + (cap == "comm" and REST_COMM[math.min(h.n, #REST_COMM)] or REST[h.n] or math.huge)
	W.Fire("BLOCKED", cap, func)
end

-- (2.9.15) The player clicked for it: a resting call may be tried now.
function W.Rested(cap)
	if held[cap] then held[cap].till = 0 end
end

-- Whether the game refused `cap` on this build (saved), or a moment ago (resting: and the seconds it still rests).
function W.IsBlocked(cap)
	local h = held[cap]
	if h and W.Now() < h.till then return true, h.till - W.Now() end
	if cap == "comm" then return false end -- (a mark an older version saved, also after going back to one, means nothing)
	local db = W.db
	local b = db and type(db.blockedBuild) == "table" and db.blockedBuild[W.Build()]
	return type(b) == "table" and b[cap] == true
end

local function block(cap, func, guess)
	local db = W.db or W.InitDB()
	local build = W.Build()
	-- a block (also one that arrives just after W.Try returned) never leaves the build proven for cap
	local proven = type(db.provenBuild) == "table" and db.provenBuild[build]
	if type(proven) == "table" then proven[cap] = nil end
	if guess or cap == "comm" then return rest(cap, func) end
	if type(db.blockedBuild[build]) ~= "table" then db.blockedBuild[build] = {} end
	if db.blockedBuild[build][cap] then return end
	db.blockedBuild[build][cap] = true
	W.Fire("BLOCKED", cap, func)
end

-- the everyday capabilities whose clean W.Try is not remembered in WuberDB.provenBuild: nothing asks W.IsProven about
-- them, and a chat line, whisper, invite or summon accept must change no saved setting
local NOT_PROVEN = { accept = true, bell = true, chat = true, comm = true, decline = true, invite = true, leave = true, promote = true,
	["trade-item"] = true, ["trade-item-click"] = true }

-- Runs fn(...) under the name `cap`. Returns true and fn's first result, or false (refused
-- before, refused now, or an error).
function W.Try(cap, fn, ...)
	if type(fn) ~= "function" then return false end
	if W.IsBlocked(cap) then
		W.Log("refused.skipped", cap)
		return false
	end
	W.Crumb(cap)
	local g = { cap = cap }
	guard = g
	local ok, result = pcall(fn, ...)
	guard = nil
	if cacheDepth > 0 then clearCache() end
	lastTry = { cap = cap, at = W.Now() }
	if g.blocked then
		block(cap, g.blocked)
		return false
	end
	if not ok then
		W.Log("call.error", cap, nil, result)
		return false
	end
	-- (Wuber Eats, design U6) a call that returned with no block is proven on this build: W.IsProven(cap)
	local db = W.db
	if not NOT_PROVEN[cap] and type(db) == "table" then
		local build = W.Build()
		if type(db.provenBuild) ~= "table" then db.provenBuild = {} end
		if type(db.provenBuild[build]) ~= "table" then db.provenBuild[build] = {} end
		db.provenBuild[build][cap] = true
	end
	return true, result
end

-- Whether a W.Try of `cap` returned with no block on this build (WuberDB.provenBuild[build][cap]; any path). Kept by
-- W.RetryBlocked: a refusal later on the same build still wins (W.IsBlocked is asked first by the callers).
function W.IsProven(cap)
	local db = W.db
	local p = db and type(db.provenBuild) == "table" and db.provenBuild[W.Build()]
	return type(p) == "table" and p[cap] == true
end

-- "Retry blocked actions" (Settings; /wuber drive retry): forgets this build's
-- refusals, so every capability is tried once more.
function W.RetryBlocked()
	local db = W.db or W.InitDB()
	db.blockedBuild[W.Build()] = nil
	held = {}
	W.blocked = {}
	W.Fire("BLOCKED", nil, nil)
	return true
end

-- (Polestar idea 12) where a blocked action came from: the first frame of Wuber's OWN code in the call stack
-- (debugstack), as "Folder/File.lua:line" and nothing else (no player data). The last five are kept in
-- W.blockedAt = { { at, func, where, n } } (oldest first, session only) for the bug report; the same block
-- again only counts. Frames of this file (the event dispatch) are skipped. nil when the stack has none.
W.blockedAt = {}
local BLOCK_KEEP, HANDLER_GAP = 5, 30
local lastHandled
local function ownLine()
	if type(debugstack) ~= "function" then return nil end
	local ok, st = pcall(debugstack)
	if not ok or type(st) ~= "string" then return nil end
	for line in st:gmatch("[^\n]+") do
		-- the first "<path>.lua:<line>" on the line (relative "Wuber/UI/X.lua:5", absolute with "/" or "\\", or inside
		-- [string "@..."]); the addon's own part is what follows the LAST "Wuber" folder in that path, so a folder above
		-- the addon that is also called Wuber (a copy in a test run, say) is not taken for the addon's own
		local path, n = line:match("([%w_/\\%.%-]+%.lua)[\"%]]*:(%d+)")
		local file, pos = nil, 1
		while path do
			local s, e = path:find("Wuber[/\\]", pos)
			if not s then break end
			if s == 1 or path:sub(s - 1, s - 1):find("[/\\]") then file = path:sub(e + 1) end
			pos = e + 1
		end
		if file and not file:find("Runtime.lua", 1, true) then return (file:gsub("\\", "/")) .. ":" .. n end
	end
	return nil
end

-- Breadcrumbs: W.Crumb(tag) is called just before Wuber code does something the game may refuse (W.Try, a secure
-- button click, a secure attribute change). It keeps the last 5 as W.crumbs = { { at, tag, where, n } } (oldest first,
-- session only), where = the Wuber file:line of the caller. The game names a block "UNKNOWN()" and the event arrives
-- with no Wuber frame in the stack, so the breadcrumb is the only trace of who asked. Work happens only when an
-- action actually runs; nothing is sent anywhere.
W.crumbs = {}
local CRUMB_KEEP, CRUMB_NEAR = 5, 0.5
function W.Crumb(tag)
	local ok, where = pcall(ownLine)
	where = ok and where or nil
	local list, at = W.crumbs, W.Now()
	tag = tostring(tag or "?")
	local last = list[#list]
	if last and last.tag == tag and last.where == where then
		last.n, last.at = (last.n or 1) + 1, at
		return
	end
	list[#list + 1] = { at = at, tag = tag, where = where, n = 1 }
	while #list > CRUMB_KEEP do table.remove(list, 1) end
end

local function noteBlocked(func)
	local ok, where = pcall(ownLine)
	where = ok and where or nil
	local list, at = W.blockedAt, W.Now()
	local guess
	if not where then
		local c = W.crumbs[#W.crumbs]
		if c and c.where and at - c.at <= CRUMB_NEAR then where, guess = c.where, true end
	end
	local last = list[#list]
	if last and last.func == func and last.where == where and last.guess == guess then
		last.n, last.at = (last.n or 1) + 1, at
	else
		list[#list + 1] = { at = at, func = func, where = where, n = 1, guess = guess }
		while #list > BLOCK_KEEP do table.remove(list, 1) end
	end
	-- the same blocked action to the game's error handler (error-catching addons see it): at most once in 30 s
	if lastHandled and at - lastHandled < HANDLER_GAP then return end
	lastHandled = at
	local gh = type(geterrorhandler) == "function" and geterrorhandler() or nil
	if type(gh) == "function" then
		pcall(gh, "Wuber: the game blocked " .. func .. (where and (" (from " .. where .. ")") or ""))
	end
end

local function onBlocked(addon, func)
	if W.Plain(addon) ~= ADDON then return end
	func = tostring(W.Plain(func) or "?")
	pcall(noteBlocked, func)
	local cap, guess
	if guard then
		guard.blocked = func
		cap = guard.cap
	else
		for _, pair in ipairs(CAP_OF) do
			if func:find(pair[1], 1, true) then cap = pair[2] break end
		end
		-- (2.9.9) never the crew's messages: they go out right behind an invite or a whisper, and a refusal of their own comes while
		-- the call runs (the guard above). A guess would switch them off for good
		if not cap and lastTry and lastTry.cap ~= "comm" and W.Now() - lastTry.at < 0.5 and func:find("UNKNOWN", 1, true) then cap, guess = lastTry.cap, true end
		if cap then block(cap, func, guess) end
	end
	W.LogRefused(cap, func, guess and "a-guess" or guard and "while-it-ran" or cap and "named" or "not-ours-to-tell")
	if W.blocked[func] then return end
	W.blocked[func] = true
	if cap and QUIET[cap] then return end
	-- each message at most once per session, even after Try again (W.RetryBlocked clears
	-- W.blocked, not this); a block the game doesn't name ("UNKNOWN()") in plain words
	local text = func:find("UNKNOWN", 1, true) and W.L["the game blocked one of Wuber's actions."]
		or W.Lf("the game blocked %s.", func)
	if saidBlocked[text] then return end
	saidBlocked[text] = true
	W.Print(text)
end
W.On("ADDON_ACTION_BLOCKED", onBlocked)
W.On("ADDON_ACTION_FORBIDDEN", onBlocked)

---------------------------------------------------------------------------
-- Is the game's Gamepad UI on? Read once (first call) and kept; false when this client has no such call.
---------------------------------------------------------------------------
local gamepadUI
function W.GamepadUI()
	if gamepadUI == nil then
		local on = false
		local pad = type(Enum) == "table" and type(Enum.InputDeviceInterfaceType) == "table" and Enum.InputDeviceInterfaceType.Gamepad
		if pad ~= nil and type(C_InputInterfaceStyle) == "table" and type(C_InputInterfaceStyle.GetCurrentStyle) == "function" then
			local ok, style = pcall(C_InputInterfaceStyle.GetCurrentStyle)
			on = ok and style ~= nil and style == pad
		end
		gamepadUI = on
	end
	return gamepadUI
end

---------------------------------------------------------------------------
-- Start-up order: ADDON_LOADED -> W.InitDB; PLAYER_LOGIN -> every W.OnLogin(fn) in order
---------------------------------------------------------------------------

local loginFns = {}
function W.OnLogin(fn) loginFns[#loginFns + 1] = fn end

local function pruneBuildTable(tbl, cur)
	if type(tbl) ~= "table" then return end
	for k in pairs(tbl) do
		if k ~= cur then tbl[k] = nil end
	end
end

local function pruneOldBuilds(db)
	if type(db) ~= "table" then return end
	local cur = W.Build()
	-- (2.9.15) what older versions kept may be a wrong guess, and no message ever said what it switched off: forgotten once. All but
	-- "trade", which the game is known to forbid (trying it again would only bring its warning up again)
	if db.blockedSure ~= true and type(db.blockedBuild) == "table" then
		local mine = db.blockedBuild[cur]
		for cap in pairs(type(mine) == "table" and mine or {}) do if cap ~= "trade" then W.Log("refused.cleared", "by-the-update-of-wuber", nil, cap) end end
		for b, caps in pairs(db.blockedBuild) do db.blockedBuild[b] = type(caps) == "table" and caps.trade and { trade = true } or nil end
		db.blockedSure = true
	end
	for _, caps in pairs(type(db.blockedBuild) == "table" and db.blockedBuild or {}) do
		if type(caps) == "table" then caps.comm = nil end -- (never saved now: from an older version the player went back to)
	end
	if cur == "?" then return end -- (the game did not name its build: what was learnt stays)
	pruneBuildTable(db.blockedBuild, cur)
	pruneBuildTable(db.provenBuild, cur)
end

-- the saved choice of English and the language gate's saved test switch (Core/Locale.lua): the game hands saved settings over only
-- now. (3.0.0) Before W.InitDB, which saves the first thank-you line in the language that shows.
local function savedLanguage()
	if type(W.Locale) == "table" and type(W.Locale.Saved) == "function" then W.Safe("locale", W.Locale.Saved, rawget(_G, "WuberDB")) end
end

W.On("ADDON_LOADED", function(name)
	if W.Plain(name) ~= ADDON then return end
	savedLanguage()
	W.InitDB()
	pruneOldBuilds(W.db)
end)

local function learnName()
	local me = W.UnitName("player")
	if me then
		W.myName = me
		W.myKey = W.Key(me) or "?"
	else
		W.myName = W.myName or "?"
		W.myKey = W.myKey or "?"
	end
end

-- The player's name can be unknown at login: asked again once the world is loaded.
W.On("PLAYER_ENTERING_WORLD", function()
	if not W.myName or W.myName == "?" then learnName() end
	-- (login and every loading screen: the character's side, server id and realm type for the saved file; Core.Base)
	W.Safe("char facts", W.SaveCharFacts)
end)

-- (3.0.0) "Not a number" and "without end" may not be read back by the game (not tried there), and one such value could cost the
-- whole saved file: every setting, customer and trip. They are taken out before the game saves; what they stood for is asked anew.
local function readable(t, seen)
	if seen[t] then return end
	seen[t] = true
	for k, v in pairs(t) do
		if type(v) == "table" then readable(v, seen)
		elseif type(v) == "number" then
			local n = W.Num(v)
			if not n or n == math.huge or n == -math.huge then t[k] = nil end
		end
		if k == math.huge or k == -math.huge then t[k] = nil end
	end
end

W.On("PLAYER_LOGIN", function()
	if not W.db then
		savedLanguage()
		W.InitDB()
		pruneOldBuilds(W.db)
	end
	learnName()
	if W.CheckModules then W.Safe("modules", W.CheckModules) end
	for i = 1, #loginFns do
		local ok, err = pcall(loginFns[i])
		if not ok then W.Error("login", err) end
	end
	W.loggedIn = true
	-- (asked for last: after all that the others save at logout)
	W.On("PLAYER_LOGOUT", function() W.Safe("saved file", readable, type(WuberDB) == "table" and WuberDB or {}, {}) end)
end)
