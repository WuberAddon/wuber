-- Module: Net.FindLog
-- Purpose: Local ring of the last 500 driver-discovery events (saved in W.db.findLog, never sent
--   anywhere, never printed unless asked) and /wuber findlog summary. (3.0.0) And the record of each channel name of the
--   walk for /wuber netreport: whether our own messages came back since we were last in it, how many people were heard there, and
--   the last silences with what came just before them. Counts and seconds only, no player's name in a line or saved.
-- API: W.FindLog (Channel, Heard, Hint, Dropped, Window, Print, Clear; the record: NameIn, NameOut, NameSent, NameBack, NameHeard,
--   NameNotice, NameSilent, NameLines, NameFacts)
-- Internals: REC, recs, nameOf, rec, tally, rate, people, silent, ended, nameLines, nameFacts
-- Uses: Net.Base
-- Later: Net.Discovery (W.NameFromKey), UI.Commands (/wuber findlog)
-- Events: listens On PLAYER_ENTERING_WORLD, ZONE_CHANGED_NEW_AREA, CHAT_SERVER_RECONNECTED, login; fires (none)
-- Standalone: no
-- Test: tests/net/find_log_test.lua

local _, W = ...
local Mod = W.Module("Net.FindLog", { "Net.Base" })
local BaseMod = W.Mod("Net.Base")
local call, now = BaseMod.call, BaseMod.now
local str, num = W.Str, W.Num

local MAX_EVENTS = 500
local SESSION_CAP = 500
local HINT_TTL = 1800
local HOW_ORDER = { "channel", "whisper", "guild", "group", "helper", "directory", "advert", "gossip" }

local loginAt = nil
local sessionBooted = false
local sessionBootKind = "login"
local sessionHeard, sessionHeardN = {}, 0
local sessionDropped, sessionDroppedN = {}, 0
local hints, hintN, lastHintSweep = {}, 0, 0
local sessionCounts = {}
local pendingBoot = nil

local function dropOldest(tbl)
	local oldKey, oldAt
	for k, v in pairs(tbl) do
		local at = type(v) == "table" and v.at or nil
		if at and (not oldAt or at < oldAt) then oldKey, oldAt = k, at end
	end
	if oldKey then
		tbl[oldKey] = nil
		return true
	end
	return false
end

local function sweepHints(t)
	lastHintSweep = t
	local n = 0
	for k, h in pairs(hints) do
		if t - h.at > HINT_TTL then
			hints[k] = nil
		else
			n = n + 1
		end
	end
	hintN = n
end

local function stamp(t)
	t = t or now()
	local epoch = num(call(time)) or 0
	local s = loginAt and math.floor(math.max(0, t - loginAt) + 0.5) or 0
	return epoch, s
end

local function logEvent(ev)
	local d0 = W.db or W.InitDB()
	if type(d0.findLog) ~= "table" then d0.findLog = {} end
	local list = d0.findLog
	if pendingBoot then
		local boot = pendingBoot
		pendingBoot = nil
		while #list >= MAX_EVENTS do table.remove(list, 1) end
		list[#list + 1] = boot
	end
	while #list >= MAX_EVENTS do table.remove(list, 1) end
	list[#list + 1] = ev
end

local function ChatWord(key)
	if key == "channel" then return W.L["channel"] -- Chat
	elseif key == "whisper" then return W.L["whisper"] -- Chat
	elseif key == "guild" then return W.L["guild"] -- Chat
	elseif key == "group" then return W.L["group"] -- Chat
	elseif key == "helper" then return W.L["Helper"] -- Chat
	elseif key == "directory" then return W.L["directory"] -- Chat
	elseif key == "advert" then return W.L["advert"] -- Chat
	elseif key == "gossip" then return W.L["gossip"] -- Chat
	elseif key == "login" then return W.L["login"] -- Chat
	elseif key == "reload" then return W.L["reload"] -- Chat
	end
	return tostring(key or "?")
end

local function howLabel(how)
	return ChatWord(how)
end

---------------------------------------------------------------------------
-- (3.0.0) The record of each channel name
---------------------------------------------------------------------------
-- A name can go silent for one player while the game still lists it and says nothing. Two things tell why: whether our own
-- messages ever came back since we last joined it (never: that join did not take; they did: it was lost later), and what came
-- just before the silence. One table per name of this faction's walk, this session only; the last REC.KEEP silences are saved
-- (W.db.silences), because a /reload is the first thing a player tries. Test: tests/v300/name_record_test.lua.
local REC = {
	PEOPLE = 600, -- s: whoever was heard on the name in these counts as there (a driver with nothing new speaks about every 300 s)
	SLICE = 10,   -- s in one slice of the messages a minute
	KEEP = 5,     -- silences kept
	NAMES = 3,    -- names in the report: the lowest places
}
local recs = {} -- [lower name] = the record
local since = {} -- load, zone, boot, server: now() of the last loading screen, new zone, login or /reload, chat server found again

local function nameOf(name)
	name = str(name)
	return name and name:gsub("^%d+%.%s*", ""):lower() or nil
end
local function rec(name)
	local n = nameOf(name)
	if not n or n == "" then return nil end
	local r = recs[n]
	if r == nil then
		local C = W.modules["Net.Channels"] and W.Mod("Net.Channels") or nil
		local place = C and C.indexOf and C.indexOf(n) or nil
		if not place then return nil end
		r = { name = n, place = place, joins = 0, leaves = 0, again = 0, sent = 0, back = 0, allSent = 0, allBack = 0, people = {}, out = {}, got = {},
			kick = 0, ban = 0, owner = 0, password = 0, refused = 0 }
		recs[n] = r
	end
	return r
end
-- One more in the slice of now, and the slices older than a minute go. Returns whether the slice is a new one.
local function tally(slices)
	local i = math.floor(now() / REC.SLICE)
	local new = not slices[i]
	if new then
		for k in pairs(slices) do if k <= i - 60 / REC.SLICE then slices[k] = nil end end
	end
	slices[i] = (slices[i] or 0) + 1
	return new
end
local function rate(slices)
	local from, n = math.floor(now() / REC.SLICE) - 60 / REC.SLICE, 0
	for k, v in pairs(slices) do if k > from then n = n + v end end
	return n
end
local function people(r)
	local t, n = now(), 0
	for k, at in pairs(r.people) do if t - at > REC.PEOPLE then r.people[k] = nil else n = n + 1 end end
	return n
end
local function ago(at) return at and math.floor(math.max(0, now() - at) + 0.5) or nil end

local function nameIn(name) -- (the game's own word that we are in it now)
	local r = rec(name)
	if not r then return end
	-- (told so while we were in it: the game let us in anew by itself, and its count starts anew too)
	if r.inAt then r.again = r.again + 1 else r.joins = r.joins + 1 end
	r.inAt = now()
	r.sent, r.back, r.firstBack, r.lastBack = 0, 0, nil, nil
end
local function nameOut(name) -- (a leave of ours went out)
	local r = rec(name)
	if r then r.inAt, r.leaves = nil, r.leaves + 1 end
end
local function nameSent(name)
	local r = rec(name)
	if not r then return end
	r.sent, r.allSent = r.sent + 1, r.allSent + 1
	tally(r.out)
end
local function nameHeard(name, key)
	local r = rec(name)
	if not r then return end
	r.heardAt = now()
	if key then r.people[key] = r.heardAt end
	if tally(r.got) then people(r) end -- (whoever has not been heard for long is forgotten)
end
local NOTICES = { PLAYER_KICKED = "kick", PLAYER_BANNED = "ban", OWNER_CHANGED = "owner", PASSWORD_CHANGED = "password",
	WRONG_PASSWORD = "password", NOT_ALLOWED_IN_CHANNEL = "refused", BANNED = "refused" }
local function nameNotice(kind, name) -- (counted whoever it names)
	local r, field = rec(name), NOTICES[str(kind) or ""]
	if r and field then r[field] = r[field] + 1 end
end

local function silences()
	local d0 = W.db or W.InitDB()
	if type(d0.silences) ~= "table" then d0.silences = {} end
	return d0.silences
end
-- Our own message did not come back on name (a driver's doubt began, a rider's question was lost).
local function silent(name, why)
	local r = rec(name)
	if not r then return end
	local list = silences()
	while #list >= REC.KEEP do table.remove(list, 1) end
	list[#list + 1] = { at = num(call(time)) or 0, name = r.name, why = why, back = r.back, echo = ago(r.lastBack), join = ago(r.inAt),
		load = ago(since.load), zone = ago(since.zone), boot = ago(since.boot), server = ago(since.server), sent = rate(r.out), got = rate(r.got),
		people = people(r), heard = ago(r.heardAt) }
	r.open = list[#list]
	r.openAt = now()
end
-- What became of it: "back" (our message came back again), else the word of the walk (silent, skipped, locked, killed).
local function ended(name, how)
	local r = rec(name)
	if not r or not r.open then return end
	r.open.done, r.open.took = how, ago(r.openAt)
	r.open = nil
end
local function nameBack(name)
	local r = rec(name)
	if not r then return end
	r.back, r.lastBack = r.back + 1, now()
	r.allBack, r.everBack = r.allBack + 1, r.lastBack
	r.firstBack = r.firstBack or r.lastBack
	if r.open and r.open.why == "question" then ended(name, "back") end -- (a rider's: no test follows, the next echo ends it)
end
local ENDS = { well = "back", silent = "silent", skipped = "skipped", locked = "locked", killed = "dead" }

-- "412s" since the game last let us in; "yes": it lists the name, but let us in before this session (a /reload); "no".
local function inside(r)
	if r.inAt then return ago(r.inAt) .. "s" end
	local id = type(GetChannelName) == "function" and num(call(GetChannelName, r.name)) or 0
	return id > 0 and "yes" or "no"
end
local function secs(v) return type(v) == "number" and v .. "s" or "-" end
-- The report's lines, two a name: what is so now, and its last silence with the game's notices.
local function nameLines()
	local list, out = {}, {}
	for _, r in pairs(recs) do list[#list + 1] = r end
	-- (a silence saved before a /reload shows even when the name was not touched since)
	local last, count = {}, {}
	for _, e in ipairs(type(W.db) == "table" and type(W.db.silences) == "table" and W.db.silences or {}) do
		if type(e) == "table" and str(e.name) then
			last[e.name], count[e.name] = e, (count[e.name] or 0) + 1
			if not recs[e.name] and rec(e.name) then list[#list + 1] = recs[e.name] end
		end
	end
	table.sort(list, function(a, b) return a.place < b.place end)
	for i = 1, math.min(#list, REC.NAMES) do
		local r = list[i]
		local first = r.firstBack and (r.inAt and secs(math.floor(math.max(0, r.firstBack - r.inAt) + 0.5)) or "yes")
			or (r.sent > 0 and "never" or "-")
		out[#out + 1] = ("name %d: in=%s sent=%d back=%d first=%s last=%s heard=%s people=%d got=%d/min joins=%d leaves=%d again=%d"):format(
			r.place, inside(r), r.sent, r.back, first, secs(ago(r.lastBack)), secs(ago(r.heardAt)), people(r),
			rate(r.got), r.joins, r.leaves, r.again)
		local e = last[r.name]
		local told = ("kick=%d ban=%d owner=%d password=%d refused=%d"):format(r.kick, r.ban, r.owner, r.password, r.refused)
		if e then
			local gone = math.max(0, (num(call(time)) or 0) - (num(e.at) or 0))
			told = ("n=%d ago=%s why=%s back=%s echo=%s heard=%s join=%s load=%s zone=%s boot=%s server=%s sent=%s/min got=%s/min people=%s end=%s %s"):format(
				count[r.name], secs(gone), str(e.why) or "-", tostring(num(e.back) or 0), secs(e.echo), secs(e.heard), secs(e.join), secs(e.load),
				secs(e.zone), secs(e.boot), secs(e.server), tostring(num(e.sent) or 0), tostring(num(e.got) or 0), tostring(num(e.people) or 0),
				str(e.done) and (e.done .. "@" .. secs(e.took)) or "-", told)
		else
			told = "n=0 " .. told
		end
		out[#out + 1] = ("name %d silence: %s"):format(r.place, told)
	end
	return out
end

-- (3.0.0) The same for the bug report's sentences: every name touched this session, the lowest place first. inside: s since the game
-- let us in, true (it lists the name, since before this session), or false. sent and back: since that join; allSent and allBack: since the login or
-- /reload, a new join clears nothing there. backAgo, heardAgo: s, nil: never.
local function nameFacts()
	local out = {}
	for _, r in pairs(recs) do
		local id = not r.inAt and type(GetChannelName) == "function" and num(call(GetChannelName, r.name)) or 0
		out[#out + 1] = { name = r.name, place = r.place, inside = ago(r.inAt) or id > 0, sent = r.sent, back = r.back, allSent = r.allSent, allBack = r.allBack,
			backAgo = ago(r.everBack), heardAgo = ago(r.heardAt), people = people(r), refused = r.refused, kick = r.kick, ban = r.ban, password = r.password }
	end
	table.sort(out, function(a, b) return a.place < b.place end)
	return out
end

local function channel(kind, detail)
	if type(kind) ~= "string" or kind == "" then return end
	local about, why = tostring(detail or ""):match("^(%S+)%s*(%S*)")
	if kind == "suspect" then W.Safe("name record", silent, about, why)
	elseif ENDS[kind] then W.Safe("name record", ended, about, ENDS[kind]) end
	if W.ChannelLog then W.ChannelLog(kind, detail) end -- (2.6.5: the test addon's channel log, when it keeps one)
	local epoch, s = stamp()
	local ev = { at = epoch, s = s, e = kind }
	if kind == "joined" and detail ~= nil then
		ev.ch = detail
	elseif detail ~= nil then
		ev.why = detail
	end
	logEvent(ev)
end

local function hint(key, how)
	key, how = str(key), str(how)
	if not key or key == "" or not how or how == "" then return end
	local t = now()
	if not hints[key] then
		if hintN >= 64 or t - lastHintSweep >= 60 then sweepHints(t) end
		if hintN >= SESSION_CAP and dropOldest(hints) then hintN = hintN - 1 end
		hintN = hintN + 1
	end
	hints[key] = { how = how, at = t }
end

local function heard(key, how)
	key = str(key)
	if not key or key == "" then return end
	local t = now()
	local h = hints[key]
	if h then
		hints[key] = nil
		hintN = math.max(0, hintN - 1)
		if (not how or how == "whisper") and t - h.at <= HINT_TTL then
			how = h.how
		end
	end
	how = str(how) or "whisper"
	local epoch, s = stamp(t)
	if sessionDropped[key] then
		local gap = math.floor(math.max(0, t - sessionDropped[key].at) + 0.5)
		sessionDropped[key] = nil
		sessionDroppedN = math.max(0, sessionDroppedN - 1)
		if sessionHeard[key] then sessionHeard[key].at = t end
		logEvent({ at = epoch, s = s, e = "back", how = how, key = key, gap = gap })
	elseif not sessionHeard[key] then
		if sessionHeardN >= SESSION_CAP and dropOldest(sessionHeard) then sessionHeardN = sessionHeardN - 1 end
		sessionHeard[key] = { at = t, how = how }
		sessionHeardN = sessionHeardN + 1
		sessionCounts[how] = (sessionCounts[how] or 0) + 1
		logEvent({ at = epoch, s = s, e = "heard", how = how, key = key })
	end
end

local function dropped(key, secs)
	key = str(key)
	if not key or key == "" then return end
	local info = sessionHeard[key]
	if not info or sessionDropped[key] then return end
	local t = now()
	local epoch, s = stamp(t)
	local listed = num(secs) or math.floor(math.max(0, t - info.at) + 0.5)
	if sessionDroppedN >= SESSION_CAP and dropOldest(sessionDropped) then sessionDroppedN = sessionDroppedN - 1 end
	sessionDropped[key] = { at = t, how = info.how }
	sessionDroppedN = sessionDroppedN + 1
	logEvent({ at = epoch, s = s, e = "dropped", how = info.how, key = key, secs = listed })
end

local function window(open)
	local epoch, s = stamp()
	logEvent({ at = epoch, s = s, e = "window", open = open == true })
end

local function clear()
	pendingBoot = nil
	local d0 = W.db or W.InitDB()
	d0.findLog = {}
	W.Print(W.L["Find log cleared."])
end

local function printLog()
	local idx = W.ChannelIndex()
	if idx then
		W.Print(W.Lf("Find log: channel %s joined.", idx))
	else
		W.Print(W.L["Find log: channel not joined."])
	end
	local counts = {}
	for _, how in ipairs(HOW_ORDER) do
		local n = sessionCounts[how]
		if n and n > 0 then counts[#counts + 1] = howLabel(how) .. " " .. n end
	end
	if #counts > 0 then
		W.Print(W.Lf("This session: %s.", table.concat(counts, ", ")))
	end
	local list = W.db and W.db.findLog
	local recent = {}
	if type(list) == "table" then
		for i = #list, 1, -1 do
			local e = list[i]
			if type(e) == "table" and (e.e == "heard" or e.e == "dropped" or e.e == "back") then
				recent[#recent + 1] = e
				if #recent >= 10 then break end
			end
		end
	end
	if #recent == 0 then
		W.Print(W.L["No drivers logged yet."])
		return
	end
	local boot = ChatWord(sessionBootKind == "reload" and "reload" or "login")
	for i = #recent, 1, -1 do
		local e = recent[i]
		local okTime, hhmm = pcall(date, "%H:%M", num(e.at) or 0)
		hhmm = (okTime and type(hhmm) == "string") and hhmm or "--:--"
		local name = W.ShowName((W.NameFromKey and W.NameFromKey(e.key)) or tostring(e.key or "?"), "driver", "as")
		local howText = howLabel(e.how)
		if e.e == "heard" then
			W.Print(W.Lf("%s %s: heard by %s %d s after %s", hhmm, name, howText, num(e.s) or 0, boot))
		elseif e.e == "dropped" then
			W.Print(W.Lf("%s %s: dropped after %d s (%s)", hhmm, name, num(e.secs) or 0, howText))
		elseif e.e == "back" then
			W.Print(W.Lf("%s %s: back by %s after %d s", hhmm, name, howText, num(e.gap) or 0))
		end
	end
end

W.FindLog = {
	Channel = channel,
	Hint = hint,
	Heard = heard,
	Dropped = dropped,
	Window = window,
	Print = printLog,
	Clear = clear,
	NameIn = nameIn,
	NameOut = nameOut,
	NameSent = nameSent,
	NameBack = nameBack,
	NameHeard = nameHeard,
	NameNotice = nameNotice,
	NameSilent = silent,
	NameLines = nameLines,
	NameFacts = nameFacts,
}

W.OnLogin(function()
	loginAt = now()
	sessionBooted = false
	sessionBootKind = "login"
	sessionHeard, sessionHeardN = {}, 0
	sessionDropped, sessionDroppedN = {}, 0
	hints, hintN, lastHintSweep = {}, 0, 0
	sessionCounts = {}
	pendingBoot = nil
end)

W.On("ZONE_CHANGED_NEW_AREA", function() since.zone = now() end)
W.On("CHAT_SERVER_RECONNECTED", function() since.server = now() end)

W.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	since.load = now()
	if isLogin or isReload then since.boot = now() end
	if sessionBooted then return end
	sessionBooted = true
	if not loginAt then loginAt = now() end
	sessionBootKind = isReload and "reload" or "login"
	local epoch, s = stamp()
	pendingBoot = { at = epoch, s = s, e = sessionBootKind }
end)
