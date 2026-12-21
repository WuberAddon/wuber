-- Module: Net.FindLog
-- Purpose: Local ring of the last 500 driver-discovery events (saved in W.db.findLog, never sent
--   anywhere, never printed unless asked) and /wuber findlog summary.
-- API: W.FindLog (Channel, Heard, Hint, Dropped, Window, Print, Clear)
-- Internals: (none)
-- Uses: Net.Base
-- Later: Net.Discovery (W.NameFromKey), UI.Commands (/wuber findlog)
-- Events: listens On PLAYER_ENTERING_WORLD, login; fires (none)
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

local function channel(kind, detail)
	if type(kind) ~= "string" or kind == "" then return end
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

W.On("PLAYER_ENTERING_WORLD", function(_, isReload)
	if sessionBooted then return end
	sessionBooted = true
	if not loginAt then loginAt = now() end
	sessionBootKind = isReload and "reload" or "login"
	local epoch, s = stamp()
	pendingBoot = { at = epoch, s = s, e = sessionBootKind }
end)
