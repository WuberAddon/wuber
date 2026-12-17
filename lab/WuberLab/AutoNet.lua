-- Wuber Lab (developer only, never ship): AutoNet.lua, the Auto check's NETWORK rows (the 2.6.5 network work).
-- Four screens of the Auto check (L.AUTO_SCREENS: they run inside /lab auto and the Auto round, or alone as /lab auto a_net).
-- None of them shows a screen: each one drives or reads Wuber's real network code in the real game and writes down what it saw.
--
--   a_net_channel   the hidden channel: joined (NET-1), and a refused channel is left alone (NET-2). Read only: where the game
--                   has refused the channel on this login, the row checks that Wuber gave it up (not listed, no repair);
--                   where it has not, NET-2 is a skip. Nothing is drilled: a made-up refusal would cost the real channel
--                   for 10 minutes.
--   a_net_bounce    a name that bounced ("No player named"): left alone 5 minutes, then 30, then an hour, a Q, K, D or X to her
--                   is not queued, the line is kept out of the chat window, and a sign that she is back ends it (NET-4). The
--                   player is made up and NEVER whispered: the row plays the game's own line (ERR_CHAT_PLAYER_NOT_FOUND_S with
--                   her name) into Wuber's event frame, as Wuber itself does for an answer of "offline" it has proven.
--   a_net_burst     priorities under a small burst (NET-5): eleven messages are offered to the real outbox the wrong way round
--                   (flight prices first, then names, a question, a ride message last), ALL OF THEM WHISPERS TO THIS
--                   CHARACTER'S OWN NAME. Two flight prices too many must be refused and counted (by kind), the other nine
--                   must leave ride message first, question, names, flight prices last, at the outbox's pace (4 at once,
--                   then 1 a second; a flight price only once the whole allowance is back), and the game must take them all.
--   a_net_counters  the outbox's counters, read only (NET-3): whole numbers, what was given up adds up by kind, repeats too,
--                   the game's answers never count more than was sent, and the outbox gives up little of what it is offered.
--
-- What one player cannot do alone is written down as a skip whose words start with N.ALONE ("skipped: alone"), step NET-6:
-- a second client hearing this one on the channel, a real player who logs off and comes back, and an answer to a second
-- client leaving ahead of the burst.
--
-- Safety. The rows write nothing to another player: what they send is the burst's nine addon whispers to this character's
-- own name (Wuber drops its own echo before reading it, and the text is not a Wuber message anyway). The burst starts only
-- on an empty outbox: messages Wuber already had waiting when the tour began are first let out by its own flush, at its own
-- pace (they would leave at the tour's end anyway); if some still wait after N.DRAIN_WAIT seconds, the row is skipped
-- ("outbox busy"). No chat line, no channel message of the rows' own, no invite. The bounce and channel rows send nothing at all.
-- No protected call, no hook, no secure frame, nothing of the game replaced: only Wuber's own insecure functions are called.
-- The tour keeps Wuber's senders stubbed while these rows run (Photo.lua); a row takes the real function it needs from the
-- tour's kit (K.real) and calls it directly.
-- What the rows add to Wuber's session counters is kept in L.netOwn and taken off again where a share is judged:
-- 4 messages counted as held back (the bounce row), 2 given up and 9 sent (the burst); Leylines' own bounce count gets 3
-- (the made-up name).
--
-- Results: like every Auto check row, in WuberLabDB.autoCheck.results (each line has its step id, so passes are kept too)
-- and .steps["NET-1"] .. ["NET-6"]; tools/labreport.js prints them.
-- New file: needs a full game restart (WuberLab.toc lists it after AutoSpeed.lua).

local _, L = ...

local K = L.PhotoKit
local str, num = L.str, L.num
local fn = K.fn

local N = {
	NAME = "Wuberlab Nobodyzq", -- the made-up player of the bounce row (never whispered)
	MARK = "LAB~net~",          -- how the burst's own messages start: not a Wuber message, so no Wuber reads it
	BURST_MAX = 20,             -- seconds the burst may take
	DRAIN_WAIT = 8,             -- seconds the burst waits for an outbox with messages in it to empty (else: skipped)
	ROOM = 20,                  -- whispers the rolling minute must still allow (Net.RingBudget) for the burst to keep its order
	NAMES = 4,                  -- names messages in the burst: with the question and the ride message more than the 4 that go at once
	OVER = 2,                   -- flight prices offered beyond what the outbox keeps waiting
	SHARE = 0.25,               -- the outbox gives up at most this share of what it is offered...
	SHARE_MIN = 50,             -- ... judged from this many messages on
	FLY_SLACK = 5,              -- flight prices given up before it counts (or a tenth of what was sent)
	TILL_SLACK = 2,             -- seconds a bounce's wait may differ from Wuber's number
	STEPS = { JOINED = "NET-1", REPAIR = "NET-2", COUNTERS = "NET-3", BOUNCE = "NET-4", BURST = "NET-5", ALONE = "NET-6", CYCLE = "NET-7" },
	ALONE = "skipped: alone",
}
L.AUTO_NET = N
-- what these rows themselves added to Wuber's session counters (this login)
L.netOwn = L.netOwn or { sent = 0, dropped = 0, notSent = 0 }

local SCREENS = L.AUTO_SCREENS
local function screen(s)
	s.auto = true
	SCREENS[#SCREENS + 1] = s
	return s
end
local function data()
	local t = K.tour()
	if not t then return {} end
	t.autoData = t.autoData or {}
	return t.autoData
end
local function result(name, status, detail, step)
	return { name = name, status = status, detail = detail, steps = step and { step } or nil }
end
-- a check one player cannot make: a skip that says so
local function alone(name, how)
	return result(name, "skip", N.ALONE .. " (" .. how .. ")", N.STEPS.ALONE)
end

---------------------------------------------------------------------------
-- Reading Wuber
---------------------------------------------------------------------------

-- Wuber's Net.Base and Net.Transport tables (nil for a Wuber without modules)
local function mods(W)
	if type(W) ~= "table" or not fn(W, "Mod") then return nil, nil end
	local okB, base = pcall(W.Mod, "Net.Base")
	local okT, tr = pcall(W.Mod, "Net.Transport")
	return (okB and type(base) == "table") and base or nil, (okT and type(tr) == "table") and tr or nil
end
local function netk(W, base)
	if type(base) == "table" and type(base.NETK) == "table" then return base.NETK end
	return type(W.NETK) == "table" and W.NETK or {}
end
-- Wuber's own clock (the game's GetTime)
local function clock(base)
	local t = fn(base, "now") and num(L.call(base.now)) or nil
	return t or L.Now()
end
local function whole(v)
	v = num(v)
	return v ~= nil and v >= 0 and v % 1 == 0
end
local function total(t)
	local n = 0
	if type(t) == "table" then
		for _, v in pairs(t) do n = n + (num(v) or 0) end
	end
	return n
end
-- "F=3 K=1", sorted; "none" when empty
local function pairsLine(t)
	local out = {}
	if type(t) == "table" then
		for k, v in pairs(t) do out[#out + 1] = tostring(k) .. "=" .. L.show(v) end
	end
	table.sort(out)
	return #out > 0 and table.concat(out, " ") or "none"
end
-- the game's answers that mean "taken" (older clients answer true or nothing, newer ones 0)
local TAKEN = { ["0"] = true, ["true"] = true, ["nil"] = true }
local function taken(row)
	local n = 0
	if type(row) == "table" then
		for code, v in pairs(row) do
			if TAKEN[tostring(code)] then n = n + (num(v) or 0) end
		end
	end
	return n
end
local function copyRow(row)
	local out = {}
	if type(row) == "table" then
		for k, v in pairs(row) do out[tostring(k)] = num(v) or 0 end
	end
	return out
end
-- what a row of answers gained since a copy of it: "0=9"
local function gained(row, before)
	local d = {}
	for k, v in pairs(copyRow(row)) do
		local more = v - (before[k] or 0)
		if more ~= 0 then d[k] = more end
	end
	return pairsLine(d)
end
local function secs(v) return ("%.1f s"):format(v) end
-- a value the game hides from addons
local function isSecret(v)
	local g = rawget(_G, "issecretvalue")
	if type(g) ~= "function" then return false end
	local ok, r = pcall(g, v)
	return ok and r == true
end
-- a frame's own event handler (one the game hides counts as none)
local function handlerOf(frame)
	if type(frame) ~= "table" or not fn(frame, "GetScript") then return nil end
	local okH, h = pcall(frame.GetScript, frame, "OnEvent")
	if isSecret(h) then return nil end
	if not okH or type(h) ~= "function" then return nil end
	return h
end
-- "1 message", "3 messages"
local function count(n, one, many) return n .. " " .. (n == 1 and one or many) end

---------------------------------------------------------------------------
-- a_net_channel: joined, and a refused channel left alone
---------------------------------------------------------------------------

local function chanIndex(W)
	return fn(W, "ChannelIndex") and num(L.call(W.ChannelIndex)) or nil
end

local function chanVerify(W)
	local S = N.STEPS
	local base = mods(W)
	local net = W.net
	if type(net) ~= "table" or not (base and fn(base, "barred") and fn(base, "joinRefused")) then
		return "skip", "this Wuber does not give a refused channel up (older than 2.6.5)"
	end
	local out = {}
	local fb = type(W.fallback) == "table" and W.fallback or {}
	local t = clock(base)
	local idx, barred = chanIndex(W), base.barred() == true
	local refused, given = num(net.chanRefused) or 0, num(net.chanBarred) or 0
	local took = taken(type(net.results) == "table" and net.results.CHANNEL or nil)
	local othersAge = num(fb.chanOthersAt) and (t - fb.chanOthersAt) or nil
	local echoAge = num(fb.echoAt) and (t - fb.echoAt) or nil
	local joinedAge = num(fb.joinedAt) and (t - fb.joinedAt) or nil
	-- the game's own last words on the channel, as Wuber kept them
	local said = ""
	if type(net.chanNotice) == "table" and str(net.chanNotice.name) then said = said .. "; last notice " .. net.chanNotice.name end
	if type(net.chanSend) == "table" and str(net.chanSend.result) then said = said .. "; last send answer " .. net.chanSend.result end
	-- NET-1: joined, and its sends taken
	if idx and net.joined == true and not barred then
		out[#out + 1] = result("joined", "pass", ("in the Wuber channel as channel %d%s"):format(idx,
			joinedAge and (", joined " .. secs(joinedAge) .. " before this row") or ""), S.JOINED)
	else
		out[#out + 1] = result("joined", "look", ("not in the Wuber channel (failed joins %d%s%s)%s"):format(num(net.joinFails) or 0,
			net.locked and ", the channel has a password" or "", net.warned and ", the player was told" or "", said), S.JOINED)
	end
	if took == 0 and refused <= 0 then
		out[#out + 1] = result("channel sends", "info", "no channel message has gone out yet on this login: nothing to judge")
	else
		out[#out + 1] = result("channel sends", "pass", ("the game took %s on this login; %d refused"):format(count(took, "channel send", "channel sends"), refused), S.JOINED)
	end
	if othersAge then
		out[#out + 1] = result("others heard", "pass", "another client was heard on the channel " .. secs(othersAge) .. " before this row", S.JOINED)
	elseif echoAge then
		out[#out + 1] = result("others heard", "info", "only this client's own echo so far (" .. secs(echoAge) .. " before this row): nobody else heard on the channel since it joined")
	else
		out[#out + 1] = result("others heard", "info", "nothing heard on the channel since it joined (no message of its own sent there yet either)")
	end
	-- NET-2: a refused channel is left alone
	local name = "refused channel left alone"
	if barred and (not idx or (fn(base, "repairing") and base.repairing() == true)) then
		out[#out + 1] = result(name, "pass", ("the game refused the channel: Wuber gave it up (%s on this login) and waits before the next try%s"):format(
			count(given, "time", "times"), said), S.REPAIR)
	elseif barred then
		out[#out + 1] = result(name, "look", ("the channel is given up but still listed as channel %d%s"):format(idx, said), S.REPAIR)
	elseif given > 0 then
		out[#out + 1] = result(name, "info", ("the channel was given up %s earlier on this login and has been tried again%s"):format(count(given, "time", "times"), said))
	else
		out[#out + 1] = result(name, "skip", "the game has not refused the channel on this login: nothing to judge", S.REPAIR)
	end
	out[#out + 1] = alone("heard by a second client on the channel", "two accounts: the second one must hear this one's next channel message")
	return out
end

screen({ id = "a_net_channel", side = "rider", noWin = true, maxWait = 3, steps = { N.STEPS.JOINED, N.STEPS.REPAIR },
	title = "Network: the Wuber channel is joined, and a refused channel is left alone (read only)",
	run = function(W)
		if type(W.net) ~= "table" then return "this Wuber has no network counters: skipped" end
		return true
	end,
	verify = chanVerify })

---------------------------------------------------------------------------
-- a_net_bounce: a name that bounced is left alone, longer each time
---------------------------------------------------------------------------

local function bounceVerify(W)
	local S = N.STEPS.BOUNCE
	local base = mods(W)
	local fb = base and base.fb
	if not (base and fn(base, "away") and fn(base, "backOnline") and type(fb) == "table" and type(fb.bounced) == "table"
		and type(fb.whispered) == "table" and type(fb.offlineUntil) == "table") then
		return "skip", "this Wuber has no bounce back-off (older than 2.6.5)"
	end
	local NETK = netk(W, base)
	local name = N.NAME
	local key = fn(W, "Key") and str(L.call(W.Key, name)) or nil
	local frame = W.frame
	local onEvent = handlerOf(frame)
	if not key or not onEvent or not fn(W, "NotFoundName") then return "skip", "Wuber's event frame or name calls are not there" end
	if fb.bounced[key] or fb.offlineUntil[key] or (type(W.drivers) == "table" and W.drivers[key]) or (type(fb.riders) == "table" and fb.riders[key]) then
		return "skip", "a player with the made-up name is known to this Wuber"
	end
	local function forget()
		pcall(base.backOnline, key)
		fb.whispered[key], fb.offlineUntil[key], fb.bounced[key] = nil, nil, nil
		if type(fb.wasOff) == "table" then fb.wasOff[key] = nil end
		if type(fb.rejected) == "table" then fb.rejected[key] = nil end
	end
	local out = {}
	-- the game's own words for a player who is not on, with her name in them
	local fmt = rawget(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S")
	if type(fmt) ~= "string" then fmt = "No player named '%s' is currently playing." end
	local okF, line = pcall(string.format, fmt, name)
	local readKey = okF and str(L.call(W.Key, L.call(W.NotFoundName, line))) or nil
	if readKey ~= key then
		return { result("the game's line", "look", ("Wuber does not read the name back out of the game's own line for a missing player (%s)"):format(tostring(okF and line or fmt):sub(1, 120)), S) }
	end
	out[#out + 1] = result("the game's line", "pass", "Wuber reads the name out of the game's own line for a missing player (ERR_CHAT_PLAYER_NOT_FOUND_S)", S)
	local sendTo = K.real(W, "SendTo")
	local waits = { num(NETK.OFFLINE_FOR) or 300, num(NETK.OFFLINE_FOUNDER) or 1800, num(NETK.OFFLINE_AGAIN) or 3600 }
	local names = { "first bounce", "second bounce", "third bounce" }
	for i = 1, 3 do
		local t = clock(base)
		fb.whispered[key] = t -- what the outbox notes when a whisper to her has left (none leaves here)
		if i == 1 then
			local hidden = fn(W, "SystemFilter") and L.call(W.SystemFilter, nil, nil, line) == true
			out[#out + 1] = result("kept out of chat", hidden and "pass" or "look",
				hidden and "the line about a name Wuber whispered is kept out of the chat window" or "Wuber's chat filter lets the line about a name it whispered through", S)
		end
		local okE, errE = pcall(onEvent, frame, "CHAT_MSG_SYSTEM", line)
		local row = fb.bounced[key]
		local wait = type(row) == "table" and num(row.till) and (row.till - t) or nil
		local off = L.call(base.away, key, clock(base)) == true
		if not okE then
			out[#out + 1] = result(names[i], "look", "Wuber's handler broke on the line: " .. tostring(errE):sub(1, 160), S)
		elseif not (type(row) == "table" and row.n == i and wait and math.abs(wait - waits[i]) <= N.TILL_SLACK and off) then
			out[#out + 1] = result(names[i], "look", ("bounce %d: expected her left alone for %d s; found count %s, wait %s, left alone now: %s"):format(
				i, waits[i], L.show(type(row) == "table" and row.n or nil), wait and secs(wait) or "none", tostring(off)), S)
		else
			out[#out + 1] = result(names[i], "pass", ("bounce %d: she is left alone for %d s"):format(i, waits[i]), S)
		end
		if i == 1 then
			-- while she is left alone, the finding messages for her are not even queued
			if not off then
				out[#out + 1] = result("not queued", "skip", "she is not left alone: no message was offered", S)
			elseif type(sendTo) ~= "function" or not fn(W, "QueueLength") then
				out[#out + 1] = result("not queued", "skip", "Wuber's W.SendTo or W.QueueLength is not there", S)
			else
				local held, went, other = {}, {}, {}
				for _, kind in ipairs({ "Q", "K", "D", "X" }) do
					local q0, n0 = num(L.call(W.QueueLength)) or 0, num(W.net.notSent) or 0
					local okS, res = pcall(sendTo, name, kind)
					local q1, n1 = num(L.call(W.QueueLength)) or 0, num(W.net.notSent) or 0
					if not okS or res == true or q1 > q0 then went[#went + 1] = kind
					elseif n1 == n0 + 1 then held[#held + 1] = kind
					else other[#other + 1] = kind end
				end
				L.netOwn.notSent = L.netOwn.notSent + #held
				if #went > 0 then
					out[#out + 1] = result("not queued", "look", ("a %s for a name inside its wait was queued all the same (held back: %s)"):format(table.concat(went, ", "), #held > 0 and table.concat(held, ", ") or "none"), S)
				elseif #held == 0 then
					out[#out + 1] = result("not queued", "look", "W.SendTo refused the messages for another reason than the wait (nothing was counted as not sent)", S)
				else
					out[#out + 1] = result("not queued", "pass", ("a %s for her was not queued and was counted as not sent%s"):format(table.concat(held, ", "),
						#other > 0 and ("; " .. table.concat(other, ", ") .. " refused for another reason") or ""), S)
				end
			end
		end
	end
	-- a sign that she is on again ends it (Wuber's own call for every such sign)
	pcall(base.backOnline, key)
	local still = L.call(base.away, key, clock(base)) == true or fb.bounced[key] ~= nil
	out[#out + 1] = result("back online", still and "look" or "pass",
		still and "Wuber's back-online call left the wait running" or "Wuber's back-online call (made for a whisper, a hidden message or a public line from her) ends the wait at once", S)
	forget()
	-- what really bounced on this login, when the network watch is on (Game facts)
	local facts = fn(L, "NetWatchFacts") and L.NetWatchFacts() or nil
	if type(facts) == "table" and facts.wired then
		out[#out + 1] = result("real bounces", "info", ("on this login %d real \"No player named\" lines followed a Wuber whisper, %d of them for a name that had bounced in the 5 minutes before (a ride's own message and Leylines' second question may ask again)"):format(
			facts.wuber or 0, facts.again or 0))
	else
		out[#out + 1] = result("real bounces", "info", "the network watch is off (press Game facts once a login): real bounces were not counted")
	end
	out[#out + 1] = alone("a real player who comes back", "two accounts: the second logs off, a whisper to her bounces, she logs in and whispers; this one must ask her again at once")
	return out
end

screen({ id = "a_net_bounce", side = "rider", noWin = true, maxWait = 3, steps = { N.STEPS.BOUNCE },
	title = "Network: a name that bounced is left alone 5 minutes, then 30, then an hour, and asked again once she is back (a made-up name, never whispered)",
	run = function(W)
		if type(W.net) ~= "table" then return "this Wuber has no network counters: skipped" end
		return true
	end,
	verify = function(W)
		local okV, a, b = pcall(bounceVerify, W)
		if not okV then
			-- nothing of the made-up name stays behind
			local base = mods(W)
			local key = fn(W, "Key") and L.call(W.Key, N.NAME) or nil
			if base and key and fn(base, "backOnline") then pcall(base.backOnline, key) end
			return { result("bounce", "look", "the check itself broke: " .. tostring(a):sub(1, 200), N.STEPS.BOUNCE) }
		end
		return a, b
	end })

---------------------------------------------------------------------------
-- a_net_burst: priorities under a small burst of whispers to yourself
---------------------------------------------------------------------------

local RANKS = { S = 1, Q = 2, K = 3, F = 4 } -- the order they must leave in: ride message, question, names, flight prices
local burstNow, echoWired = nil, false

-- our own whispers coming back (the game hands an addon whisper to yourself straight back)
local function wireEcho()
	if echoWired then return end
	echoWired = true
	L.On("CHAT_MSG_ADDON", function(prefix, text, chan)
		local d = burstNow
		if not d then return end
		local s = str(text)
		if str(prefix) == d.prefix and str(chan) == "WHISPER" and s and s:sub(1, #N.MARK) == N.MARK then d.echo = d.echo + 1 end
	end)
end

local function burstStart(W, d)
	local base, tr = mods(W)
	local NETK = netk(W, base)
	local net = W.net
	d.t0 = L.Now()
	d.items, d.left, d.echo = {}, {}, 0
	d.prefix = str(W.PREFIX)
	d.fly = num(NETK.FLY_QUEUED) or 3
	d.burst, d.rate = num(NETK.BURST) or 4, num(NETK.RATE) or 1
	d.sent0, d.failed0, d.dropped0 = num(net.sent) or 0, num(net.failed) or 0, num(net.dropped) or 0
	d.droppedF0 = type(net.droppedBy) == "table" and num(net.droppedBy.F) or 0
	d.codes0 = copyRow(type(net.results) == "table" and net.results.WHISPER or nil)
	wireEcho()
	burstNow = d
	local function offer(kind, i)
		local item = { tag = kind .. i, kind = kind, i = i, want = RANKS[kind] }
		local okQ, queued = pcall(tr.enqueue, "WHISPER", d.me, kind, N.MARK .. item.tag, nil, function(lost)
			item.at, item.lost = L.Now(), lost == true
			d.left[#d.left + 1] = item
			-- counted as it leaves, not in verify: after a stop the rest still leaves and is still the Lab's own
			local own = lost == true and "dropped" or "sent"
			L.netOwn[own] = L.netOwn[own] + 1
		end)
		item.queued = okQ and queued == true
		if not okQ then d.err = tostring(queued):sub(1, 200) end
		d.items[#d.items + 1] = item
	end
	-- the wrong way round: what must leave last is offered first
	for i = 1, d.fly + N.OVER do offer("F", i) end
	for i = 1, N.NAMES do offer("K", i) end
	offer("Q", 1)
	offer("S", 1)
	-- what the outbox refused is counted at once
	d.dropped1 = (num(net.dropped) or 0) - d.dropped0
	d.droppedF1 = (type(net.droppedBy) == "table" and num(net.droppedBy.F) or 0) - d.droppedF0
	L.netOwn.dropped = L.netOwn.dropped + d.dropped1
end

-- the tour holds W.FlushQueue; the row runs Wuber's real one itself until its own messages have left
local function burstPoll(W, d)
	pcall(d.flush)
	local t = L.Now()
	local waiting, last = 0, d.t0
	for _, item in ipairs(d.items) do
		if item.queued then
			if item.at then last = math.max(last, item.at) else waiting = waiting + 1 end
		end
	end
	if waiting == 0 then
		if t - last >= 0.5 then d.done = true end -- (a moment for the last echo)
	elseif t - d.t0 >= N.BURST_MAX then
		d.done, d.late = true, waiting
	end
end

-- whether a burst is under way (its echo is being counted)
function N.burstLive() return burstNow ~= nil end
-- a stop, a fight or the next screen: L.PhotoReset runs before every screen and at the end of the tour, however it ends
local baseReset = L.PhotoReset
L.PhotoReset = function(...)
	burstNow = nil
	if baseReset then return baseReset(...) end
end

local function burstVerify(W, d)
	local S = N.STEPS.BURST
	local net = W.net
	local out = {}
	burstNow = nil
	local offered, queuedN = {}, 0
	for _, item in ipairs(d.items) do
		offered[#offered + 1] = item.tag
		if item.queued then queuedN = queuedN + 1 end
	end
	-- 1 what the outbox took: every flight price up to its limit, none beyond, everything else
	local wrong = {}
	for _, item in ipairs(d.items) do
		local want = not (item.kind == "F" and item.i > d.fly)
		if item.queued ~= want then wrong[#wrong + 1] = item.tag .. (item.queued and " was taken" or " was refused") end
	end
	out[#out + 1] = result("taken", #wrong == 0 and "pass" or "look", #wrong == 0
		and ("the outbox took %d of the %d offered: flight prices %d and up were refused (it keeps %d waiting)"):format(queuedN, #d.items, d.fly + 1, d.fly)
		or ("offered %s: %s"):format(table.concat(offered, " "), table.concat(wrong, ", ")), S)
	-- 2 what it refused is counted once, and by kind
	local countOk = d.dropped1 == N.OVER and d.droppedF1 == N.OVER
	out[#out + 1] = result("counted", countOk and "pass" or "look",
		("%d refused flight prices: dropped went up by %d, dropped by kind F by %d"):format(N.OVER, d.dropped1, d.droppedF1), S)
	-- 3 the order they left in
	local order, lost, bad = {}, {}, {}
	local lastWant, lastI, sent = 0, {}, {}
	for _, item in ipairs(d.left) do
		order[#order + 1] = item.tag
		if item.lost then
			lost[#lost + 1] = item.tag
		else
			sent[#sent + 1] = item
			if item.want < lastWant then bad[#bad + 1] = item.tag .. " left after a message that should wait for it" end
			if item.i < (lastI[item.kind] or 0) then bad[#bad + 1] = item.tag .. " left after a later one of its kind" end
			lastWant, lastI[item.kind] = math.max(lastWant, item.want), item.i
		end
	end
	if #lost > 0 then bad[#bad + 1] = "given up while waiting: " .. table.concat(lost, " ") end
	if d.late then bad[#bad + 1] = ("%d never left within %d s"):format(d.late, N.BURST_MAX) end
	local line = ("offered %s; left %s"):format(table.concat(offered, " "), #order > 0 and table.concat(order, " ") or "nothing")
	if #bad > 0 then line = line .. ": " .. table.concat(bad, "; ") end
	out[#out + 1] = result("order", #bad == 0 and "pass" or "look", line .. (#bad == 0 and " (ride message, question, names, flight prices)" or ""), S)
	-- 4 the pace: never more than the burst at once and the rate after; a flight price only once the whole allowance is back
	if #sent > 0 then
		local t1, pace = sent[1].at, {}
		local lastOther, firstFly
		for i, item in ipairs(sent) do
			if i > d.burst + (item.at - t1) * d.rate + 1 then pace[#pace + 1] = ("%d had left after %s"):format(i, secs(item.at - t1)) end
			if item.kind == "F" then firstFly = firstFly or item.at else lastOther = item.at end
		end
		local gap = firstFly and lastOther and (firstFly - lastOther) or nil
		if gap and gap < (d.burst - 1) / d.rate - 0.5 then pace[#pace + 1] = ("the first flight price left %s after the last other message"):format(secs(gap)) end
		local took = sent[#sent].at - t1
		out[#out + 1] = result("pace", #pace == 0 and "pass" or "look", #pace == 0
			and ("%d messages in %s: at most %d at once, then %d a second%s"):format(#sent, secs(took), d.burst, d.rate,
				gap and ("; the first flight price waited " .. secs(gap) .. " for the whole allowance") or "")
			or ("faster than the outbox's pace (%d at once, %d a second): %s"):format(d.burst, d.rate, table.concat(pace, "; ")), S)
	end
	-- 5 the game took them
	local sentD, failedD = (num(net.sent) or 0) - d.sent0, (num(net.failed) or 0) - d.failed0
	local codes = gained(type(net.results) == "table" and net.results.WHISPER or nil, d.codes0)
	local tookOk = failedD == 0 and sentD >= #sent and #sent > 0
	out[#out + 1] = result("accepted", tookOk and "pass" or "look",
		("the game's answers to the whispers that left: %s (sent +%d, failed +%d)"):format(codes, sentD, failedD), S)
	if d.echo >= #sent and #sent > 0 then
		out[#out + 1] = result("came back", "pass", ("all %d came back to this client: they were whispers to its own name"):format(#sent), S)
	else
		out[#out + 1] = result("came back", "info", ("%d of the %d whispers to this character's own name came back to it"):format(d.echo, #sent))
	end
	out[#out + 1] = alone("an answer ahead of the burst", "two accounts: the second asks while the burst waits; its answer must leave before the names and flight prices")
	return out
end

screen({ id = "a_net_burst", side = "rider", noWin = true, maxWait = N.DRAIN_WAIT + N.BURST_MAX + 3, steps = { N.STEPS.BURST },
	title = "Network: a small burst of whispers to yourself leaves the outbox in order (ride message, question, names, flight prices) and at its pace",
	run = function(W)
		local base, tr = mods(W)
		local NETK = netk(W, base)
		if type(W.net) ~= "table" or not (tr and fn(tr, "enqueue") and fn(tr, "dropped") and num(NETK.FLY_QUEUED)) then
			return "this Wuber's outbox is older than 2.6.5: skipped"
		end
		local flush = K.real(W, "FlushQueue")
		local me = fn(W, "Me") and str(L.call(W.Me)) or nil
		if type(flush) ~= "function" or not fn(W, "QueueLength") then return "Wuber's outbox calls are not there: skipped" end
		if not me or me == "?" then return "this character's name is not known yet: skipped" end
		if W.net.cantSend then return "this account cannot send addon messages: skipped" end
		-- (three refused sends with none ever taken make Wuber call the account listen-only: the burst never is the first to send)
		if (num(W.net.sent) or 0) < 1 then return "Wuber has not sent a message of its own on this login yet: skipped (run /lab auto a_net_burst again later)" end
		if W.RINGS_ON then
			local okR, rb = pcall(W.Mod, "Net.RingBudget")
			local room = okR and fn(rb, "room") and num(L.call(rb.room)) or nil
			if room and room < N.ROOM then return ("this minute's whisper allowance is nearly used (%d left): skipped"):format(room) end
		end
		data().netBurst = { phase = 0, flush = flush, me = me }
		return true
	end,
	ready = function(W)
		local d = data().netBurst
		if type(d) ~= "table" then return true end
		if d.busy then return true end
		if d.phase == 0 then
			-- only on an empty outbox: what waits there was held by the tour and is another player's
			local waiting = num(L.call(W.QueueLength)) or 0
			if waiting > 0 then
				d.since, d.waiting = d.since or L.Now(), waiting
				if L.Now() - d.since >= N.DRAIN_WAIT then
					d.busy = true
					return true
				end
				pcall(d.flush)
				return false
			end
			d.phase = 1
			local okS, err = pcall(burstStart, W, d)
			if not okS then d.err, d.done = tostring(err):sub(1, 200), true end
			return false
		end
		if not d.done then
			local okP, err = pcall(burstPoll, W, d)
			if not okP then d.err, d.done = tostring(err):sub(1, 200), true end
		end
		return d.done == true
	end,
	verify = function(W)
		local d = data().netBurst
		if type(d) == "table" and d.phase == 0 and d.since then
			return { result("burst", "skip", ("outbox busy (%d still waiting after %d s): skipped"):format(num(L.call(W.QueueLength)) or d.waiting, N.DRAIN_WAIT), N.STEPS.BURST) }
		end
		if type(d) ~= "table" or d.phase == 0 then return "skip", "the row did not start" end
		if d.err then
			burstNow = nil
			return { result("burst", "look", "the check itself broke: " .. d.err, N.STEPS.BURST) }
		end
		if not d.done then d.late = d.late or 1 end
		return burstVerify(W, d)
	end })

---------------------------------------------------------------------------
-- a_net_counters: the outbox's counters, read only (after the rows above, so their sends and drops are in them)
---------------------------------------------------------------------------

function N.counters(W)
	local S = N.STEPS.COUNTERS
	local net = W.net
	local base = mods(W)
	local NETK = netk(W, base)
	local own = L.netOwn
	local out = {}
	-- 1 whole numbers
	local bad = {}
	for _, k in ipairs({ "sent", "failed", "heard", "dropped" }) do
		if not whole(net[k]) then bad[#bad + 1] = k .. "=" .. L.show(net[k]) end
	end
	for _, k in ipairs({ "merged", "notSent", "askSilent", "chanRefused", "chanBarred", "hardFails", "routeRefused", "joinFails" }) do
		if net[k] ~= nil and not whole(net[k]) then bad[#bad + 1] = k .. "=" .. L.show(net[k]) end
	end
	out[#out + 1] = result("whole numbers", #bad == 0 and "pass" or "look", #bad == 0
		and ("sent %d, failed %d, heard %d, given up %d, repeats not sent %s, held back %s (the Lab's own: %d sent, %d given up, %d held back)"):format(
			net.sent, net.failed, net.heard, net.dropped, L.show(net.merged), L.show(net.notSent), own.sent, own.dropped, own.notSent)
		or ("not a whole number: " .. table.concat(bad, ", ")), S)
	if #bad > 0 then return out end
	-- 2 what was given up adds up by kind; so do the repeats
	if type(net.droppedBy) ~= "table" then
		out[#out + 1] = result("given up by kind", "skip", "this Wuber does not count what it gives up by kind (older than 2.6.5)", S)
	else
		local okKinds = total(net.droppedBy) == net.dropped
		for k, v in pairs(net.droppedBy) do
			if type(k) ~= "string" or not whole(v) or v == 0 then okKinds = false end
		end
		out[#out + 1] = result("given up by kind", okKinds and "pass" or "look",
			("given up %d; by kind: %s%s"):format(net.dropped, pairsLine(net.droppedBy), okKinds and "" or " (they do not add up)"), S)
	end
	if net.merged ~= nil and type(net.mergedBy) == "table" then
		local okM = total(net.mergedBy) == net.merged
		out[#out + 1] = result("repeats by kind", okM and "pass" or "look",
			("repeats not sent %d; by kind: %s%s"):format(net.merged, pairsLine(net.mergedBy), okM and "" or " (they do not add up)"), S)
	end
	-- 3 the outbox is not past its own limit
	local waiting = fn(W, "QueueLength") and num(L.call(W.QueueLength)) or nil
	local most = (num(NETK.MAX_QUEUE) or 40) + 20 + (num(NETK.MAX_LOW) or 12)
	if waiting then
		out[#out + 1] = result("waiting", waiting <= most and "pass" or "look", ("%s in the outbox (its limit with ride messages: %d)"):format(count(waiting, "message waits", "messages wait"), most), S)
	end
	-- 4 the game's answers never count more than was sent
	if type(net.results) == "table" then
		local took, parts, odd = 0, {}, false
		for _, ct in ipairs({ "CHANNEL", "WHISPER" }) do
			local row = net.results[ct]
			if type(row) == "table" then
				took = took + taken(row)
				parts[#parts + 1] = ct .. " " .. pairsLine(row)
				for _, v in pairs(row) do if not whole(v) then odd = true end end
			end
		end
		local okR = not odd and took <= net.sent
		out[#out + 1] = result("the game's answers", okR and "pass" or "look",
			("%d sends the game took, %d counted as sent; answers: %s"):format(took, net.sent, table.concat(parts, "; ")), S)
	end
	-- 5 how much of what it was offered the outbox gave up (the rows' own sends and drops taken off)
	local sent, dropped = net.sent - own.sent, net.dropped - own.dropped
	local offered = sent + dropped
	if offered < N.SHARE_MIN then
		out[#out + 1] = result("share given up", "info", ("only %s offered on this login besides the Lab's own (%d given up): too few to judge"):format(count(offered, "message was", "messages were"), dropped))
	else
		local share = dropped / offered
		out[#out + 1] = result("share given up", share <= N.SHARE and "pass" or "look",
			("the outbox gave up %d of %d messages offered on this login (%d%%; by kind: %s; the Lab's own %d sent and %d given up are not counted)"):format(
				dropped, offered, math.floor(share * 100 + 0.5), pairsLine(net.droppedBy), own.sent, own.dropped), S)
	end
	if type(net.droppedBy) == "table" then
		local fly = (num(net.droppedBy.F) or 0) - own.dropped
		local okF = fly <= math.max(N.FLY_SLACK, sent * 0.1)
		out[#out + 1] = result("flight prices", okF and "pass" or "look", okF
			and ("%d flight prices given up on this login besides the Lab's own: a full outbox is not offered more"):format(math.max(0, fly))
			or ("%d flight prices were given up on this login (%d messages sent): they are still offered to a full outbox"):format(fly, sent), S)
	end
	return out
end

screen({ id = "a_net_counters", side = "rider", noWin = true, maxWait = 3, steps = { N.STEPS.COUNTERS },
	title = "Network: the outbox's counters are whole, add up by kind, and it gives up little of what it is offered (read only)",
	run = function(W)
		if type(W.net) ~= "table" then return "this Wuber has no network counters: skipped" end
		return true
	end,
	verify = function(W)
		local okV, a = pcall(N.counters, W)
		if not okV then return { result("counters", "look", "the check itself broke: " .. tostring(a):sub(1, 200), N.STEPS.COUNTERS) } end
		return a
	end })

---------------------------------------------------------------------------
-- a_net_cycle: the channel name walk (Net.Channels, 2.6.5), read only
---------------------------------------------------------------------------

-- Logs the world (ruleset | faction), the current name, its place in the walk, whether this character is in it, the member count (where the game gives
-- one), the dead names, the strikes of the last 24 h and the 24 h pause; pass when the state agrees with itself: not paused
-- and in the current name, or paused and in none of ours. Sends nothing, joins nothing, leaves nothing.
function N.cycle(W)
	local S = N.STEPS.CYCLE
	local out = {}
	local st = fn(W, "ChannelStatus") and L.call(W.ChannelStatus) or nil
	if type(st) ~= "table" then
		return { result("name walk", "skip", "this Wuber has no channel name walk (before 2.6.5): skipped", S) }
	end
	local line = fn(W, "ChannelStatusLine") and L.call(W.ChannelStatusLine) or "?"
	-- the member count, where this client has a call for it (not proven in Forever: "?" otherwise)
	local members = "?"
	local getNum, getName = rawget(_G, "GetNumChannelMembers"), rawget(_G, "GetChannelName")
	-- (17 Dec 2026, ChanGuard.lua) a member call only where channel tests may run: it takes a pane row, not this number
	if type(getNum) == "function" and type(getName) == "function" and st.joined and L.ChanGuard and L.ChanGuard.allowed("member count", true) then
		local okI, id = pcall(getName, W.CHANNEL)
		if okI and num(id) and num(id) > 0 then
			local okM, m = pcall(getNum, num(id))
			if okM and num(m) then members = tostring(num(m)) end
		end
	end
	out[#out + 1] = result("channel state", "info", tostring(line) .. " members=" .. members, S)
	if st.on ~= true then
		out[#out + 1] = result("name walk", "look", "the walk is switched off (W.CHANNEL_CYCLE_ON): it ships on", S)
		return out
	end
	local okState
	if st.off then
		okState = st.joined ~= true
	else
		okState = st.joined == true and str(W.CHANNEL) == str(st.name)
	end
	out[#out + 1] = result("name walk", okState and "pass" or "look", okState
		and (st.off and "channels are paused for a day in this world and this character is in none of ours: whispers carry everything"
			or ("in the current name %s (#%s)"):format(tostring(st.name), tostring(st.index)))
		or ("the state does not agree: off=%s joined=%s W.CHANNEL=%s current=%s (a join may still be on its way: run it again in a minute)"):format(
			tostring(st.off), tostring(st.joined), tostring(W.CHANNEL), tostring(st.name)), S)
	return out
end

screen({ id = "a_net_cycle", side = "rider", noWin = true, maxWait = 3, steps = { N.STEPS.CYCLE },
	title = "Network: the channel name walk: the current name, members, dead names, strikes in 24 h and the pause (read only)",
	run = function(W)
		if type(W.net) ~= "table" then return "this Wuber has no network counters: skipped" end
		return true
	end,
	verify = function(W)
		local okV, a = pcall(N.cycle, W)
		if not okV then return { result("name walk", "look", "the check itself broke: " .. tostring(a):sub(1, 200), N.STEPS.CYCLE) } end
		return a
	end })
