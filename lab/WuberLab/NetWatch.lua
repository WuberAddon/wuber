-- Wuber Lab (developer only, never ship): NetWatch.lua - channel state, rejoin rule (b), member count,
-- send results, push whispers, No-player-named attribution, and the two-account Channel probe.
-- Load order: after GameFacts7.lua (WuberLab.toc). New file: close the game fully and start it again once.
-- No frame, event, hook or timer at load: wired once by G.StartPassive (login when factsOn, or Game facts press).

local _, L = ...
local G = L.GameFacts
local PROBE_CHANNEL, PROBE_PREFIX = "WuberLabNet", "WLABN"

if type(L.KINDS) == "table" then
	L.KINDS.chan = L.KINDS.chan or "Wuber channel state and rejoin"
	L.KINDS.net = L.KINDS.net or "Wuber network counters"
	L.KINDS.push = L.KINDS.push or "driver beacon push and whispers"
	L.KINDS.nf = L.KINDS.nf or "who caused No player named"
end

local wired, lastIdx, lastOff, lastNotice, lastMembers = false, nil, nil, nil, nil
local noMemberCallLogged, rejoinPendingNotice, findLogRejoinSeen = false, false, false
local rejoinWhy -- (2.6.5) why Wuber's next leave of our channel happens: refused / lost / isolated (its find-log line)
local joinedLogged, joinedAtSeen, rejoinedAtJoin, rule80Scheduled = false, nil, false, false
local lastPushState, pushWhispers, nfSeen, nfTotals = nil, 0, {}, {}
local nfWuber, nfAgain, nfNames, nfNamesN = 0, 0, {}, 0 -- (2.6.5) Wuber's own bounces; those of a name that had bounced in the 5 minutes before
local probeJoinedTried, probeNotice, probeEcho, probeOthers = false, "none", false, {}

local function gfn(n) return rawget(_G, n) end
local function tfn(tn, n) local t = rawget(_G, tn); if type(t) == "table" then return t[n] end end
local function baseName(s) s = L.str(s); if s then return (s:match("^([^%-]+)") or s):lower() end end
local function chanName() local W = L.W(); return (W and L.str(W.CHANNEL)) or "WuberNet" end
local function ageStr(ts) local v = L.num(ts); if not v then return "never" end; return tostring(math.floor(math.max(0, L.Now() - v) + 0.5)) end
local function countKeys(t) if type(t) ~= "table" then return 0 end; local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

local function readChannel(target)
	local name = target or chanName()
	local idx = L.num(L.call(gfn("GetChannelName"), name))
	if not idx or idx <= 0 then idx = 0 end
	local off, fn = "unknown", gfn("GetChannelList")
	if type(fn) == "function" then
		local ok, t = pcall(function() return { fn() } end)
		if ok and type(t) == "table" then
			local want = name:lower()
			for i = 1, #t, 3 do
				local cname = L.str(t[i + 1])
				if cname and cname:lower() == want then
					local flag = L.plain(t[i + 2])
					if flag == true then off = "true" elseif flag == false then off = "false" end
					break
				end
			end
		end
	end
	return idx, off
end

local function activeStr(idx)
	if idx <= 0 then return "" end
	local fn = gfn("GetChannelDisplayInfo")
	if type(fn) ~= "function" then return "" end
	local ok, _, _, _, _, _, active = pcall(fn, idx)
	if ok and type(L.plain(active)) == "boolean" then return " active=" .. tostring(active) end
	return ""
end

local function writeChanIfChanged(force, extra)
	local name, notice = chanName(), lastNotice or "none"
	local idx, off = readChannel(name)
	if not (force or idx ~= lastIdx or off ~= lastOff or notice ~= lastNotice) then return end
	lastIdx, lastOff, lastNotice = idx, off, notice
	local W, tail = L.W(), "no Wuber"
	if W then
		local fb = type(W.fallback) == "table" and W.fallback or {}
		tail = "echo=" .. ageStr(fb.echoAt) .. " others=" .. ageStr(fb.chanOthersAt)
	end
	local line = string.format("%s index=%d off=%s%s notice=%s %s", name, idx, off, activeStr(idx), notice, tail)
	if extra then line = line .. " " .. extra end
	L.Log("chan", line)
end

local function logFindLogRejoin()
	if findLogRejoinSeen then return end
	findLogRejoinSeen = true
	local idx, off = readChannel()
	L.Log("chan", string.format("rejoin isolated index=%d off=%s", idx, off))
	L.After(15, function() local i2, o2 = readChannel(); L.Log("chan", string.format("rejoin isolated 15s index=%d off=%s", i2, o2)) end)
end

local function checkRejoin80()
	local W = L.W()
	if not W or not joinedAtSeen then return end
	local fb, net, netk = type(W.fallback) == "table" and W.fallback or {}, type(W.net) == "table" and W.net or {}, type(W.NETK) == "table" and W.NETK or {}
	local rejoinGap, silentAfter, t, j = L.num(netk.REJOIN_GAP) or 300, L.num(netk.SILENT_AFTER) or 75, L.Now(), joinedAtSeen
	local rAt, cAt, pAt = L.num(fb.rejoinAt), L.num(fb.chanOthersAt), L.num(fb.pingAt)
	local isRider = not (type(W.DriverBeacon) == "function" and L.call(W.DriverBeacon))
	local inCombat = type(W.InCombat) == "function" and L.call(W.InCombat) == true
	if net.rejoined == true and not rejoinedAtJoin and rAt and rAt >= j then L.Log("chan", "rejoin-watch 80s: rule (b) true, rejoin ran"); return end
	local reason
	if net.rejoined == true then reason = "net.rejoined already true"
	elseif rAt and t - rAt < rejoinGap then reason = "rejoinAt within REJOIN_GAP"
	elseif cAt and t - cAt < 300 then reason = "chanOthersAt within 300 s"
	elseif not isRider then reason = "not a rider"
	elseif not pAt then reason = "pingAt never set"
	elseif pAt < j then reason = "pingAt before joinedAt"
	elseif t - pAt < silentAfter then reason = "pingAt younger than SILENT_AFTER"
	elseif cAt and cAt >= j then reason = "chanOthersAt >= joinedAt"
	elseif inCombat then reason = "W.InCombat() true"
	elseif type(gfn("LeaveChannelByName")) ~= "function" then reason = "LeaveChannelByName not a function"
	end
	if not reason then L.Log("chan", "rejoin-watch 80s: rule (b) true, rejoin ran")
	else L.Log("chan", "rejoin-watch 80s: rule (b) false because " .. reason) end
end

local function checkRejoinWatch()
	local W = L.W()
	if not W then return end
	local fb, net = type(W.fallback) == "table" and W.fallback or {}, type(W.net) == "table" and W.net or {}
	local joinedAt = L.num(fb.joinedAt)
	if joinedAt and not joinedLogged then
		joinedLogged, joinedAtSeen, rejoinedAtJoin = true, joinedAt, net.rejoined == true
		local pAt, rAt = L.num(fb.pingAt), L.num(fb.rejoinAt)
		local isRider = not (type(W.DriverBeacon) == "function" and L.call(W.DriverBeacon))
		local pStr = pAt and string.format("%.1f", pAt) or "never"
		local rStr = rAt and string.format("%.1f", rAt) or "never"
		L.Log("chan", string.format("rejoin-watch joined joinedAt=%.1f pingAt=%s pingAt>=joinedAt=%s isRider=%s net.rejoined=%s rejoinAt=%s",
			joinedAt, pStr, tostring(pAt ~= nil and pAt >= joinedAt), tostring(isRider), tostring(rejoinedAtJoin), rStr))
		if not rule80Scheduled then rule80Scheduled = true; L.After(math.max(0, (joinedAt + 80) - L.Now()), checkRejoin80) end
	end
	if not findLogRejoinSeen and type(W.db) == "table" and type(W.db.findLog) == "table" then
		for i = #W.db.findLog, 1, -1 do
			local e = W.db.findLog[i]
			if type(e) == "table" and e.e == "rejoin" and e.why == "isolated" then logFindLogRejoin() break end
		end
	end
end

-- GetChannelDisplayInfo and C_ChatInfo.GetChannelInfoFromIdentifier are omitted for member counts: no member-count field found in client API notes.
local function checkMembers()
	-- (17 Dec 2026) a roster read, only where channel tests may run (ChanGuard.lua: it dropped game channels on 14 Dec)
	if not (L.ChanGuard and L.ChanGuard.allowed("member count", true)) then return end
	local name = chanName()
	local idx, off = readChannel(name)
	if idx <= 0 or off ~= "false" then return end
	local calls = {
		{ "GetChannelRosterInfo", gfn("GetChannelRosterInfo"), true },
		{ "C_ChatInfo.GetChannelRosterInfo", tfn("C_ChatInfo", "GetChannelRosterInfo"), true },
		{ "GetNumChannelMembers", gfn("GetNumChannelMembers"), false },
	}
	local anyFn = false
	for _, c in ipairs(calls) do
		if type(c[2]) == "function" then
			anyFn = true
			local val
			if c[3] then
				local rows, okAll = 0, true
				for i = 1, 200 do
					local ok, first = pcall(c[2], idx, i)
					if not ok then okAll = false break end
					if type(L.plain(first)) ~= "string" then break end
					rows = rows + 1
				end
				if okAll then val = rows >= 200 and "200 or more" or tostring(rows) end
			else
				local ok, n = pcall(c[2], idx)
				if ok and L.num(n) then val = tostring(L.num(n)) end
			end
			if val ~= nil then lastMembers = val; L.Log("chan", string.format("%s members=%s via %s", name, val, c[1])); return end
		end
	end
	if not anyFn and not noMemberCallLogged then noMemberCallLogged = true; L.Log("chan", name .. " members: no such call") end
end

local function countRiders330(fb)
	if type(fb) ~= "table" or type(fb.riders) ~= "table" then return 0 end
	local now, n = L.Now(), 0
	for _, v in pairs(fb.riders) do local at = type(v) == "table" and L.num(v.at) or L.num(v); if at and now - at <= 330 then n = n + 1 end end
	return n
end

local function formatResults(res)
	-- W.net.results is an optional table added by step 01; older Wuber does not have it.
	if type(res) ~= "table" then return "no result table" end
	local types = {}; for k in pairs(res) do types[#types + 1] = tostring(k) end; table.sort(types)
	if #types == 0 then return "results none" end
	local parts = { "results" }
	for _, ct in ipairs(types) do
		local sub = res[ct]
		if type(sub) == "table" then
			local codes = {}; for c in pairs(sub) do codes[#codes + 1] = tostring(c) end; table.sort(codes)
			if #codes > 0 then parts[#parts + 1] = ct; for _, c in ipairs(codes) do parts[#parts + 1] = c .. "=" .. tostring(sub[c]) end end
		end
	end
	return table.concat(parts, " ")
end

-- (2.6.5) what the outbox gave up, by kind, the repeats it did not send, the channel rejoins after refused sends, and
-- the game's last channel notice and last channel send result with their age;
-- nothing on a Wuber that does not count them.
local function formatDropped(net)
	local parts = {}
	if type(net.droppedBy) == "table" then
		local kinds = {}; for k in pairs(net.droppedBy) do kinds[#kinds + 1] = tostring(k) end; table.sort(kinds)
		for _, k in ipairs(kinds) do parts[#parts + 1] = k .. "=" .. tostring(net.droppedBy[k]) end
		table.insert(parts, 1, #kinds > 0 and "droppedBy" or "droppedBy none")
	end
	if L.num(net.merged) then parts[#parts + 1] = "merged=" .. L.num(net.merged) end
	if L.num(net.chanRefused) then parts[#parts + 1] = "chanRefused=" .. L.num(net.chanRefused) end
	if L.num(net.chanRejoins) then parts[#parts + 1] = "chanRejoins=" .. L.num(net.chanRejoins) end
	for _, k in ipairs({ { "chanNotice", "name" }, { "chanSend", "result" } }) do
		local e = net[k[1]]
		if type(e) == "table" and L.str(e[k[2]]) then
			parts[#parts + 1] = string.format("%s=%s(%.0fs ago)", k[1], L.str(e[k[2]]), L.Now() - (L.num(e.at) or 0))
		end
	end
	return table.concat(parts, " ")
end

local function logCounters()
	local W = L.W()
	if not W then L.Log("net", "no Wuber") return end
	local net, fb = type(W.net) == "table" and W.net or {}, type(W.fallback) == "table" and W.fallback or {}
	local q = (type(W.QueueLength) == "function" and L.num(L.call(W.QueueLength))) or 0
	local drv, riders, unc = countKeys(W.drivers), countRiders330(fb), countKeys(fb.unconfirmed)
	local line = string.format(
		"sent=%d failed=%d heard=%d dropped=%d hardFails=%d cantSend=%d joined=%d whisperOnly=%d rejoined=%d q=%d drivers=%d byWhisper=%d riders=%d unconfirmed=%d %s",
		L.num(net.sent) or 0, L.num(net.failed) or 0, L.num(net.heard) or 0, L.num(net.dropped) or 0,
		L.num(net.hardFails) or 0, L.num(net.cantSend) or 0, L.num(net.joined) or 0, L.num(net.whisperOnly) or 0,
		L.num(net.rejoined) or 0, q, drv, L.num(net.byWhisper) or 0, riders, unc, formatResults(net.results))
	local more = formatDropped(net)
	if more ~= "" then line = line .. " " .. more end
	L.Log("net", line)
	local _, off = readChannel()
	G.Put("NETWATCH", line, { sent = L.num(net.sent) or 0, failed = L.num(net.failed) or 0, heard = L.num(net.heard) or 0,
		dropped = L.num(net.dropped) or 0, off = off, members = lastMembers or "unknown", riders = riders, nf = countKeys(nfTotals) }, true, true)
end

local function onNotice(text, _, _, chan, _, _, _, idx, base)
	local rawText = L.str(text) or L.show(text)
	L.Log("chan", string.format("notice %s chan=%s idx=%s", rawText, L.show(L.str(base) or L.str(chan)), L.show(L.plain(idx))))
	local c, b, w = L.str(chan), L.str(base), L.str(text)
	w = (w and #w <= 40 and w:match("^[%w_]+$")) and w or "other"
	local pwant = PROBE_CHANNEL:lower()
	if (b and b:lower() == pwant) or (c and c:lower():find(pwant, 1, true)) then probeNotice = w end
	local want = chanName():lower()
	if not ((b and b:lower() == want) or (c and c:lower():find(want, 1, true))) then return end
	lastNotice = w
	local extra = rejoinPendingNotice and "rejoin=after-leave" or nil
	rejoinPendingNotice = false
	writeChanIfChanged(true, extra)
	checkRejoinWatch()
end

local function onSendAddon(prefix, text, chan, target)
	local p, ch = L.str(prefix), L.str(chan)
	if ch == "WHISPER" then local k = baseName(target); if k and p then nfSeen[k] = { prefix = p, at = L.Now() } end end
	local W = L.W()
	if not W or p ~= W.PREFIX then return end
	local s = L.str(text)
	if not s or s:sub(1, 2) ~= "D~" then return end
	if ch == "WHISPER" then pushWhispers = pushWhispers + 1 return end
	if ch == "CHANNEL" and tonumber(L.plain(target)) == readChannel() and readChannel() > 0 then
		local f = {}; for field in (s .. "~"):gmatch("(.-)~") do f[#f + 1] = field end
		local state = f[9] or ""
		if state ~= lastPushState then
			lastPushState = state
			local riders, startW = countRiders330(W.fallback), pushWhispers
			L.Log("push", string.format("%s -> %d riders asked in the last 330 s", state, riders))
			L.After(60, function() L.Log("push", string.format("%s: %d D W> went out in the 60 s since", state, pushWhispers - startW)) end)
		end
	end
end

local function onSystem(text)
	local s = L.str(text)
	if not s or not s:lower():find("player named", 1, true) then return end
	local who = s:match("'([^']+)'") or s:match('"([^"]+)"') or s:match("named ([^%s%.]+)")
	if not who then return end
	local k = baseName(who)
	local rec, cause, msg = k and nfSeen[k] or nil, nil, nil
	if rec and L.Now() - rec.at <= 15 then
		cause = rec.prefix
		if cause == "a guild invite" or cause == "chat" then msg = who .. " | after " .. cause else msg = who .. " | after prefix " .. cause end
	else cause, msg = "nothing seen", who .. " | nothing seen" end
	nfTotals[cause] = (nfTotals[cause] or 0) + 1
	-- (2.6.5) a bounce after Wuber's own whisper: counted, and counted again when the same name had bounced in the 5 minutes
	-- before (the back-off leaves few: a ride's own message and Leylines' second question may still ask)
	local W = L.W()
	if W and k and cause == W.PREFIX then
		local t = L.Now()
		nfWuber = nfWuber + 1
		if nfNames[k] and t - nfNames[k] <= 300 then nfAgain = nfAgain + 1 end
		if not nfNames[k] then
			if nfNamesN >= 500 then nfNames, nfNamesN = {}, 0 end
			nfNamesN = nfNamesN + 1
		end
		nfNames[k] = t
	end
	L.Log("nf", msg)
end

local function wire()
	if wired then return end
	wired = true
	local rn = L.str(L.call(gfn("GetRealmName"))) or "none"
	local nrn = L.str(L.call(gfn("GetNormalizedRealmName"))) or "none"
	local rFn = tfn("C_ChatInfo", "AreOutgoingAddonChatMessagesRestricted")
	local restr = type(rFn) == "function" and L.show(L.call(rFn)) or "none"
	L.Log("chan", string.format("realm=%s normalized=%s restricted=%s", rn, nrn, restr))
	L.On("CHAT_MSG_CHANNEL_NOTICE", onNotice)
	L.On("CHAT_MSG_CHANNEL_NOTICE_USER", onNotice)
	L.On("CHAT_MSG_SYSTEM", onSystem)
	L.On("PLAYER_LOGOUT", function()
		logCounters()
		local keys = {}; for k in pairs(nfTotals) do keys[#keys + 1] = k end; table.sort(keys)
		if #keys == 0 then L.Log("nf", "nf totals: none") return end
		local parts = {}; for _, k in ipairs(keys) do parts[#parts + 1] = k .. " " .. nfTotals[k] end
		L.Log("nf", "nf totals: " .. table.concat(parts, ", "))
	end)
	L.On("CHAT_MSG_ADDON", function(prefix, text, chan, sender, _, _, _, chanNameArg)
		if L.str(prefix) ~= PROBE_PREFIX or L.str(chan) ~= "CHANNEL" then return end
		local s, cn = L.str(text), L.str(chanNameArg)
		if not s or s:sub(1, 8) ~= "C~probe~" then return end
		if cn and not cn:lower():find(PROBE_CHANNEL:lower(), 1, true) then return end
		local sk, mk = baseName(sender), baseName(L.me)
		if sk and mk and sk == mk then probeEcho = true elseif sk then probeOthers[sk] = true end
	end)
	L.Hook("LeaveChannelByName", function(ch)
		local s = L.str(ch)
		if not s or s:lower() ~= chanName():lower() then return end
		local _, offBefore = readChannel()
		rejoinPendingNotice = true
		-- (2.6.5) one line per repair, naming what asked for it (Wuber's find-log "rejoin" line comes just before its leave)
		local why = rejoinWhy or "other"
		rejoinWhy = nil
		L.Log("chan", string.format("%s rejoin: left, off-before=%s why=%s", chanName(), offBefore, why))
		L.After(15, function() local i, o = readChannel(); L.Log("chan", string.format("rejoin: off-before=%s off-now=%s index=%d notice=%s", offBefore, o, i, lastNotice or "none")) end)
	end)
	local W = L.W()
	if W and type(W.FindLog) == "table" and type(W.FindLog.Channel) == "function" then
		L.Hook(W.FindLog, "Channel", function(kind, detail)
			if kind == "rejoin" or kind == "barred" then rejoinWhy = L.str(detail) or "?" end -- (its leave writes the one line: the hook above)
			if kind == "rejoin" and detail == "isolated" then logFindLogRejoin() end
		end)
	end
	if type(C_ChatInfo) == "table" then L.Hook(C_ChatInfo, "SendAddonMessage", onSendAddon) end
	if type(SendAddonMessage) == "function" and not (type(C_ChatInfo) == "table" and C_ChatInfo.SendAddonMessage == SendAddonMessage) then
		L.Hook("SendAddonMessage", onSendAddon)
	end
	local function hookChat(_, chatType, _, target) if L.str(chatType) == "WHISPER" then local k = baseName(target); if k then nfSeen[k] = { prefix = "chat", at = L.Now() } end end end
	L.Hook(_G, "SendChatMessage", hookChat)
	if type(C_ChatInfo) == "table" then L.Hook(C_ChatInfo, "SendChatMessage", hookChat) end
	local function hookInvite(target) local k = baseName(target); if k then nfSeen[k] = { prefix = "a guild invite", at = L.Now() } end end
	L.Hook(_G, "GuildInvite", hookInvite)
	if type(C_GuildInfo) == "table" then L.Hook(C_GuildInfo, "Invite", hookInvite) end
	L.After(15, function() writeChanIfChanged(false); checkRejoinWatch() end)
	L.Every(60, function() writeChanIfChanged(false); checkMembers(); checkRejoinWatch() end)
	L.Every(300, logCounters)
end

local function probePress()
	local idx = readChannel(PROBE_CHANNEL)
	if idx > 0 then
		probeEcho, probeOthers = false, {}
		local realm = L.str(L.call(gfn("GetRealmName"))) or "?"
		local fn = tfn("C_ChatInfo", "SendAddonMessage") or gfn("SendAddonMessage")
		local ok, res = pcall(fn, PROBE_PREFIX, "C~probe~1~" .. realm, "CHANNEL", idx)
		L.Log("chan", string.format("probe sent result=%s index=%d", L.show(ok and res or "err"), idx))
		L.After(15, function() L.Log("chan", string.format("probe echo=%s others=%d", probeEcho and "yes" or "no", countKeys(probeOthers))) end)
	elseif not probeJoinedTried then
		probeJoinedTried = true
		if not (L.ChanGuard and L.ChanGuard.join(PROBE_CHANNEL)) then probeJoinedTried = false return end -- (ChanGuard.lua)
		L.After(3, function() local i2, o2 = readChannel(PROBE_CHANNEL); L.Log("chan", string.format("probe joined %s index=%d off=%s notice=%s", PROBE_CHANNEL, i2, o2, probeNotice)) end)
	else
		L.Log("chan", "probe not in " .. PROBE_CHANNEL)
	end
end

-- (2.6.5) for the Auto check's bounce row (AutoNet.lua): whether the watch runs, Wuber's own bounces, the repeats among them
function L.NetWatchFacts() return { wired = wired, wuber = nfWuber, again = nfAgain } end

local startPassive = G.StartPassive
function G.StartPassive(pressed) local started = startPassive(pressed); wire(); return started end
G.IDS[#G.IDS + 1] = { "NETWATCH", "Network watch (channel state, counters, who caused No player named)", "passive", "no network line yet (press Game facts, then wait 15 s)" }
local at = #G.PANEL + 1
for i, r in ipairs(G.PANEL) do if r[1] == "Show the answers" then at = i break end end
table.insert(G.PANEL, at, { "Channel probe", "Maintainer only: first press joins WuberLabNet, second press sends one WLABN probe and checks echo/others.", probePress })
