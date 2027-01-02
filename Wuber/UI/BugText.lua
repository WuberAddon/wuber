-- Module: UI.BugText
-- Purpose: NEW (3.0.0). The text behind "Bug report" (UI.Bug), made only when it is opened: the verdicts, what is so now, the log (Core.Log)
--   and the network's figures. Fixed English for the developer, safe to paste anywhere.
-- API: (none: UI.Bug shows it as UI.Bug.Report and UI.Bug.NetReport)
-- Internals: Mod.text, Mod.netReport, Mod.TEXT_MAX, Mod.REFUSED
-- Uses: UI.Kit
-- Later: Core.Log (Mod.rows, Mod.marks), Core.Words (W.NameScrubber), Net.Base (now, barred), Net.FindLog (W.db.findLog, NameLines, NameFacts), Net.Channels, Net.ChannelSlots, the drivers
--   others told of (how many), Drive.Core, Drive.Team, Drive.Service, Drive.Queue, Drive.Button (what is so now), Eats.Mage, Core.Perf, UI.Commands (W.MissingParts)
-- Events: listens (none); fires (none)
-- Standalone: yes (a part that is not there is left out)
-- Test: tests/v3_shell/bugtext_test.lua
-- From: Mod.netReport and the lists of settings and addons out of UI/Bug.lua (2.3.2, 2.6.5)
--
-- The order (the page that takes a report reads it by this, and a cut from the end leaves what matters):
--   "Wuber bug report", "Wuber <version>", "Verdict:", an empty line after it          tests/v3_shell/bugtext_test.lua holds this form
--     "- the main cause", "Do this: one thing" (or none), "Also:" with "- a further one" (or none)
--   what is so now, one fact a line; what says that all is well is left out
--   the log, the newest first
--   the screen, the other addons, the network's figures (WNR1: tools/netreport-read.lua), the inner events
-- WORDS: whoever reads it does not know the code. A price is in gold, a channel has its name, and a word of the log that only the code
-- explains is said in other words here (SAYS, ROW, KINDS, STATES), so that the rows saved before read the same.
-- NAMES: a player is "me", or one short label for the whole text: my2 (another character of mine), crew1, driver3, rider7, buyer1. The crew is
-- numbered from its captain on and then by name, so the windows of one crew say the same. Everything else in the text is a number, a word from
-- the code or a place Wuber knows; the words of an error lose every name Wuber holds (W.NameScrubber).
-- What Wuber thinks of a player (trust, badges, the order of a list) is "not-shown-here" already where it is logged.

local _, W = ...
local Mod = W.Module("UI.BugText", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local UI = W.UI

Mod.TEXT_MAX = 100000   -- the page takes 150,000
local VERDICTS = 9
local NEAR = 2 * 3600   -- s: what the verdicts look back on

local function drive() return type(W.Drive) == "table" and W.Drive or {} end
local function dr(name, ...)
	local fn = drive()[name]
	if type(fn) ~= "function" then return nil end
	return call(fn, ...)
end
local function clock() return type(GetTime) == "function" and W.Num(call(GetTime)) or 0 end
local function log() return W.modules["Core.Log"] and W.Mod("Core.Log") or nil end
local function stamp()
	local L = log()
	return L and L.stamp() or (type(time) == "function" and time()) or 0
end

-- "20 s", "4 min", "3 h", "2 days"
local function span(s)
	s = math.max(0, math.floor((tonumber(s) or 0) + 0.5))
	if s < 120 then return s .. " s" end
	if s < 7200 then return math.floor(s / 60) .. " min" end
	if s < 172800 then return math.floor(s / 3600) .. " h" end
	return math.floor(s / 86400) .. " days"
end
local function ago(s) return span(s) .. " ago" end
local function money(c)
	c = tonumber(c)
	if not c then return "?" end
	local g, s = math.floor(c / 10000), math.floor(c % 10000 / 100)
	return (g > 0 and g .. "g" or "") .. ((s > 0 or g == 0) and s .. "s" or "")
end
local function many(n, one, more) return n .. " " .. (n == 1 and one or more or one .. "s") end

-- A word out of the log: letters, digits and a few signs. Anything else did not come from the code.
local noOldWord -- (below)
local function plainWord(v)
	v = tostring(v)
	return v:find("^[%w%-%._:/ +%%,()]*$") and v or "?"
end

-- the game's own word for its answer to a message ("7 InvalidChannel"), as this client names it
local function codeName(code)
	local E = type(Enum) == "table" and Enum.SendAddonMessageResult
	for name, n in pairs(type(E) == "table" and E or {}) do
		if type(name) == "string" and tostring(W.Num(n)) == tostring(code) then return "the game's answer: " .. plainWord(code) .. " " .. plainWord(name) end
	end
	return "the game's answer: code " .. plainWord(code or "?")
end

-- Reasons only the code explains, in other words (the same wherever they stand)
local SAYS = {
	["waits-instance"] = "i-am-in-an-instance", ["waits-away"] = "the-game-says-i-am-away", ["waits-flight"] = "i-am-on-a-flight", ["waits-crew"] = "not-enough-of-my-crew-is-here",
	["auto-pause-instance"] = "paused-because-i-am-in-an-instance", ["auto-pause-away"] = "paused-because-the-game-says-i-am-away", ["auto-pause-flight"] = "paused-because-i-am-on-a-flight",
	["auto-pause-crew"] = "paused-because-not-enough-of-my-crew-is-here",
	["was-lead"] = "had-asked-in-chat", ["seen-late"] = "was-open-already-when-wuber-saw-it", ["kept-aside"] = "my-own-price-and-town-are-kept-for-when-i-leave-the-crew",
	["put-back"] = "my-own-price-and-town-are-back", ["nothing-switched-off"] = "wuber-switched-nothing-off-for-it", ["no-off"] = "no-nothing-comes-back-from-the-channel",
	["no-full"] = "no-all-chat-channels-are-taken", ["no-account"] = "no-this-account-can-not-send-addon-messages", ["no-refused"] = "no-the-game-lets-me-into-no-channel",
}
-- the same, where one word means something else in another place
local SAYS_IN = { ["drive.waits"] = { instance = "in-an-instance", away = "the-game-says-away", flight = "on-a-flight", crew = "not-enough-of-the-crew-is-here", parked = "the-clickers-are-offline" },
	["drive.open-refused"] = { crew = "not-enough-of-the-crew-is-here" } }
local function plainWhy(why, ev) return SAYS_IN[ev or ""] and SAYS_IN[ev][why] or SAYS[why] or plainWord(why) end
-- a reason as a few words of a sentence
local function spoken(why, ev) return (plainWhy(why, ev):gsub("%-", " ")) end

---------------------------------------------------------------------------
-- Labels
---------------------------------------------------------------------------

local function newLabels()
	local L = { of = {}, n = {} }
	local function give(key, kind)
		L.n[kind] = (L.n[kind] or 0) + 1
		L.of[key] = kind .. L.n[kind]
		return L.of[key]
	end
	local mine = W.myKey
	-- the crew, the captain first, then by name
	local ch = dr("char")
	local crew = {}
	if type(ch) == "table" and type(ch.crew) == "table" then
		local cap, seen = dr("CaptainKey"), {}
		for _, m in ipairs(ch.crew) do
			local k = type(m) == "table" and W.Key(m.name)
			if k and k ~= cap and not seen[k] then seen[k] = true crew[#crew + 1] = k end
		end
		if mine and mine ~= cap and #crew + (cap and 1 or 0) > 0 and not seen[mine] then crew[#crew + 1] = mine end
		table.sort(crew)
		if cap and (#crew > 0 or cap ~= mine) then table.insert(crew, 1, cap) end
	end
	L.crew = crew
	for _, k in ipairs(crew) do give(k, "crew") end
	L.meToo = mine and L.of[mine] -- (what the others' windows call me)
	if mine then L.of[mine] = "me" end
	L.n.my = 1
	local known = type(W.db) == "table" and type(W.db.chars) == "table" and W.db.chars or {}
	local others = {}
	for k in pairs(known) do if type(k) == "string" and not L.of[k] then others[#others + 1] = k end end
	local saved = type(W.db) == "table" and type(W.db.log) == "table" and type(W.db.log.chars) == "table" and W.db.log.chars or {}
	for k in pairs(saved) do if type(k) == "string" and not L.of[k] and not known[k] then others[#others + 1] = k end end
	table.sort(others)
	for _, k in ipairs(others) do if not L.of[k] then give(k, "my") end end
	function L.name(key, kind)
		key = key and W.Key(key)
		if not key or key == "" then return "somebody" end
		return L.of[key] or give(key, kind or "player")
	end
	return L
end

-- whose label a row's player gets when they have none yet, by what the row is about
local KIND = { ride = "rider", ask = "rider", invite = "rider", pay = "rider", trade = "rider", summon = "rider", blocked = "rider", whisper = "rider",
	whisperback = "rider", raid = "rider", price = "rider", button = "rider", crew = "crew", offer = "crew", settings = "crew", drive = "crew",
	myride = "driver", driver = "driver", msg = "driver", group = "driver", mypay = "driver", seller = "driver", eats = "buyer" }

---------------------------------------------------------------------------
-- The log's rows, with those of Net.FindLog (who heard whom, the channel) between them
---------------------------------------------------------------------------

local FIND = { heard = "driver.heard", back = "driver.heard-again", dropped = "driver.off" }
local FIND_SKIP = { login = true, reload = true, window = true }

local function allRows()
	local L = log()
	local rows = L and L.rows() or {}
	local found = type(W.db) == "table" and W.db.findLog
	for i, e in ipairs(type(found) == "table" and found or {}) do
		local at = type(e) == "table" and W.Num(e.at)
		if at and type(e.e) == "string" and not FIND_SKIP[e.e] then
			local r = { at = at, n = 1, span = 0, seq = i, who = type(e.key) == "string" and e.key or "", val = "" }
			if FIND[e.e] then
				r.ev, r.why = FIND[e.e], e.e == "dropped" and "not-heard-any-more" or "by-" .. tostring(e.how or "whisper")
				r.val = W.Num(e.gap) or W.Num(e.secs) or ""
			else
				-- (a channel's word: "suspect <name> <why>", "joined <name>": our own names, no player's)
				r.ev, r.why, r.who = "channel." .. e.e, tostring(e.why or e.ch or ""), ""
			end
			rows[#rows + 1] = r
		end
	end
	table.sort(rows, function(a, b)
		local ta, tb = a.at + a.span, b.at + b.span
		if ta ~= tb then return ta > tb end
		if (a.char ~= nil) ~= (b.char ~= nil) then return a.char ~= nil end
		return a.seq > b.seq
	end)
	-- (Net.FindLog does not say whose they are: those of the character who played then)
	local char
	for i = #rows, 1, -1 do
		if rows[i].char then char = rows[i].char else rows[i].char = char end
	end
	for _, r in ipairs(rows) do
		if r.char then char = r.char break end
	end
	for _, r in ipairs(rows) do r.char = r.char or char or W.myKey end
	return rows
end

---------------------------------------------------------------------------
-- The network's figures: counts only
---------------------------------------------------------------------------
-- NOTHING in it comes from a name: every value is a number or passes a narrow pattern (a message kind is one capital
-- letter, the channel notice the game's own capital word, a version digits and dots, the ruleset one of the game's).
-- The labels are fixed English: tools/netreport-read.lua reads a pasted report back.

local REPORT_MAX = 1899
local VERSIONS_MAX = 8

local function word(v, pattern, other)
	v = type(v) == "string" and v or ""
	return v:find(pattern) and v or other
end

local function sortedKeys(t, before)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, before)
	return keys
end

local function pairsLine(counts, joiner)
	local out = {}
	for _, k in ipairs(sortedKeys(counts)) do
		if counts[k] > 0 then out[#out + 1] = k .. (joiner or "=") .. counts[k] end
	end
	return #out > 0 and table.concat(out, " ") or "none"
end

-- "all 3/12 D 2/5": the median and the peak a minute over all n minutes (a quiet minute counts as 0), busiest kind first
local function perMinute(rows, first, last, dir)
	local n = last - first + 1
	local per, total, sum = {}, {}, {}
	for m = first, last do
		local row = rows[m]
		for kind, count in pairs(row and row[dir] or {}) do
			kind = word(kind, "^%u$", "?")
			per[kind] = per[kind] or {}
			per[kind][m] = (per[kind][m] or 0) + count
			total[kind] = (total[kind] or 0) + count
			sum[m] = (sum[m] or 0) + count
		end
	end
	local function figures(by)
		local list = {}
		for m = first, last do list[#list + 1] = by[m] or 0 end
		table.sort(list)
		local median = (list[math.floor((n + 1) / 2)] + list[math.floor(n / 2) + 1]) / 2
		return string.format("%g/%d", median, list[n])
	end
	local all = 0
	local kinds = sortedKeys(total, function(a, b)
		if total[a] ~= total[b] then return total[a] > total[b] end
		return a < b
	end)
	local out = {}
	for _, kind in ipairs(kinds) do
		all = all + total[kind]
		out[#out + 1] = kind .. " " .. figures(per[kind])
	end
	if all == 0 then return "none", 0 end
	return "all " .. figures(sum) .. " " .. table.concat(out, " "), all
end

local function failedSends(net)
	local codes = {}
	for _, row in pairs(type(net.results) == "table" and net.results or {}) do
		for code, count in pairs(row) do
			code = word(code, "^%d+$", code == "error" and "error" or nil)
			-- 0: taken; 11: the game's chat lock, the message waits
			if code and code ~= "0" and code ~= "11" then codes[code] = (codes[code] or 0) + count end
		end
	end
	if (net.routeRefused or 0) > 0 then codes.route = net.routeRefused end
	return pairsLine(codes)
end

local function ringFigures()
	local told, s = 0, {}
	for _, d in pairs(W.drivers) do
		if d.told then told = told + 1 end
	end
	if W.RINGS_ON then s = W.Mod("Net.RingList").stats() end -- rings
	local t = { told = told, provisional = tonumber(s.provisional) or 0, subscribers = tonumber(s.subscribers) or 0,
		lists_sent = tonumber(s.sent) or 0 }
	return pairsLine(t)
end

local function bounced(net, first, last)
	local n = 0
	for m = first, last do n = n + (net.minutes and net.minutes[m] and net.minutes[m].b or 0) end
	return n
end

-- The figures' text, or nil while there are none. short: without the lines on the channels, which the report says in plain words.
function Mod.netReport(short)
	local net = W.net
	if type(net) ~= "table" then return nil end
	if W.NetSample then W.NetSample() end -- (the drivers heard until now count too)
	local now = W.Mod("Net.Base").now()
	local since = net.since or now
	local minutes = math.max(0, math.floor((now - since) / 60))
	local first = math.max(0, minutes - 1439)
	local rows = net.minutes or {}
	local sentLine, sent = perMinute(rows, first, minutes, "s")
	local heardLine, heard = perMinute(rows, first, minutes, "r")

	local versions, drivers = {}, 0
	for _, ver in pairs(net.seen or {}) do
		drivers = drivers + 1
		ver = word(ver, "^%d[%d%.]*$", "unknown")
		versions[ver] = (versions[ver] or 0) + 1
	end
	local byCount = sortedKeys(versions, function(a, b)
		if versions[a] ~= versions[b] then return versions[a] > versions[b] end
		local na, nb
		if W.ParseVersion then
			_, na = W.ParseVersion(a)
			_, nb = W.ParseVersion(b)
		end
		if na and nb and na ~= nb then return na > nb end
		if (na ~= nil) ~= (nb ~= nil) then return na ~= nil end
		return a > b
	end)
	local shown, other = {}, 0
	for i, ver in ipairs(byCount) do
		if i <= VERSIONS_MAX then shown[#shown + 1] = ver .. "x" .. versions[ver] else other = other + versions[ver] end
	end
	if other > 0 then shown[#shown + 1] = "otherx" .. other end

	local dropped = {}
	for kind, count in pairs(net.droppedBy or {}) do
		kind = word(kind, "^%u$", "?")
		dropped[kind] = (dropped[kind] or 0) + count
	end
	local droppedLine, failedLine = pairsLine(dropped), failedSends(net)
	local notice = word(type(net.chanNotice) == "table" and net.chanNotice.name, "^[%u_]+$", nil)
	if sent + heard + drivers == 0 and droppedLine == "none" and failedLine == "none" and not notice then return nil end

	local heardBy = W.NetHeardCounts()
	local barred = W.Mod("Net.Base").barred()
	local channel = (barred and "refused") or (net.joined and "joined") or "out"
	local ruleset = W.Ruleset and call(W.Ruleset) or nil
	ruleset = word(ruleset, "^%u%u%-%a+$", "")
	local lines = {
		string.format("WNR1 v=%s type=%s min=%d sent=%d received=%d bounces=%.2f/min chan=%s first_driver=%s drivers=%d",
			word(W.VERSION, "^[%w%.%-]+$", "unknown"), ruleset:match("%-(%a+)$") or "unknown", minutes, sent, heard,
			bounced(net, first, minutes) / (minutes - first + 1), notice and (channel .. ":" .. notice) or channel,
			net.firstDriverAt and (math.max(0, math.floor(net.firstDriverAt - since)) .. "s") or "-", drivers),
		"sent/min median/peak: " .. sentLine,
		"received/min median/peak: " .. heardLine,
		"dropped: " .. droppedLine,
		"failed sends: " .. failedLine,
		string.format("channel: joins=%d refusals=%d repairs=%d", net.joins or 0, net.chanRefused or 0, net.chanBarred or 0),
		"driver versions: " .. (#shown > 0 and table.concat(shown, " ") or "none"),
		-- how busy this world is: counts only, never a name
		string.format("drivers heard (last hour): all=%d whisper=%d table=%d channel=%d", heardBy.all, heardBy.whisper,
			heardBy.table, heardBy.channel),
		string.format("most at once: %d", net.most or 0),
		"rings: " .. ringFigures(),
	}
	if not short then table.insert(lines, 7, (W.ChannelWalkLine and W.ChannelWalkLine()) or "channel walk: off") end -- (2.6.5: numbers only)
	-- (3.0.0) two lines a channel name: whether our own messages came back there. Last, and only those that fit whole
	local size = #table.concat(lines, "\n")
	for _, line in ipairs(short and {} or W.FindLog.NameLines()) do
		size = size + 1 + #line
		if size > REPORT_MAX then break end
		lines[#lines + 1] = line
	end
	local text = table.concat(lines, "\n"):sub(1, REPORT_MAX)
	local chLog = W.ChannelLogText and W.ChannelLogText() -- (2.6.5: the test addon's channel log; nil for players)
	if chLog then text = text .. "\n" .. chLog end
	return text
end

---------------------------------------------------------------------------
-- What the game refused
---------------------------------------------------------------------------

-- cap (W.Try, Core.Runtime) -> what it is, and what stops while Wuber may not call it
local REFUSED = {
	accept = { "accepting group invites by itself", "the rider or crew member has to click Accept" },
	decline = { "declining invites by itself", "a late driver's invite stays on the screen" },
	invite = { "invites", "nobody is invited, and trade chat gets no whisper back" },
	chat = { "chat lines and whispers by itself", "no whisper back, no thank-you" },
	leave = { "leaving the group by itself", "the player stays in the group after the ride" },
	promote = { "handing over the lead", "the button does nothing" },
	["trade-open"] = { "opening trades by itself", "the rider has to open the trade" },
	["trade-close"] = { "closing trades by itself", "a gifted ride's trade stays open" },
	trade = { "gold and Accept in a trade", "the player clicks Trade by hand" },
	bell = { "whispers to the alert character", "no alerts there" },
	comm = { "crew messages", "no offer, answer, setting or \"I am summoning\" reaches the crew" },
}
Mod.REFUSED = REFUSED

---------------------------------------------------------------------------
-- The verdicts: what the code can prove
---------------------------------------------------------------------------
-- say(rank, text, todo): the lowest rank is the main cause and goes first; todo is the one thing the player can do about it, in plain words,
-- and is only written under the main cause. One cause is one line, however many things it stops.

local function nearRows(rows)
	local out, t = {}, stamp()
	for _, r in ipairs(rows) do
		if r.char == W.myKey and t - (r.at + r.span) <= NEAR then out[#out + 1] = r end
	end
	return out
end
-- the newest row of one event (a plain start of its name)
local function newest(rows, ev, fits)
	for _, r in ipairs(rows) do
		if r.ev:sub(1, #ev) == ev and (not fits or fits(r)) then return r end
	end
end
local function since(r) return ago(stamp() - (r.at + r.span)) end

-- "9x i-am-closed, 2x asked-too-often"
local function tallied(rows, ev)
	local n, by = 0, {}
	for _, r in ipairs(rows) do
		if r.ev == ev then n = n + r.n by[r.why] = (by[r.why] or 0) + r.n end
	end
	local out = {}
	for i, why in ipairs(sortedKeys(by, function(a, b) if by[a] ~= by[b] then return by[a] > by[b] end return a < b end)) do
		if i <= 4 then out[#out + 1] = by[why] .. "x " .. spoken(why) end
	end
	return n, table.concat(out, ", ")
end

-- "rider1", "rider1 and rider2", "rider1, rider2 and 3 more"
local function named(list)
	if #list <= 2 then return table.concat(list, " and ") end
	if #list == 3 then return list[1] .. ", " .. list[2] .. " and " .. list[3] end
	return list[1] .. ", " .. list[2] .. " and " .. (#list - 2) .. " more"
end
local function eachRider(fn)
	local list = dr("Sorted")
	for _, c in ipairs(type(list) == "table" and list or {}) do if type(c) == "table" and c.key then fn(c) end end
end
-- the riders who wait for an invite, by their labels, and how long the first has waited
local function waiting(L)
	local out, longest = {}, 0
	eachRider(function(c)
		if c.state ~= "queued" then return end
		out[#out + 1] = L.name(c.key, "rider")
		longest = math.max(longest, clock() - (tonumber(c.at) or clock()))
	end)
	return out, longest
end

local function selling()
	local role = dr("Role")
	return (role == "driver" or role == "helper") and dr("Active") == true, role
end

-- Soul Shards: whether this Warlock has none, the crew's Warlocks who have none, those who have some, and whether nobody at all has one
-- (a Warlock whose window says nothing about it may have some)
local function shards(L)
	local DR, none, some, unknown = drive(), {}, {}, false
	for _, k in ipairs(L.crew) do
		local peer, m = type(DR.peers) == "table" and DR.peers[k], dr("CrewEntry", k)
		if k ~= W.myKey and (peer and peer.role == "L" or not peer and type(m) == "table" and m.role == "lock" and type(DR.units) == "table" and DR.units[k]) then
			local n = peer and tonumber(peer.shards) or -1
			if n == 0 then none[#none + 1] = L.name(k, "crew") elseif n > 0 then some[#some + 1] = L.name(k, "crew") else unknown = true end
		end
	end
	local dry = dr("IsWarlock") == true and dr("Shards") == 0
	return dry, none, some, dry and #some == 0 and not unknown
end

local RETRY = "type /wuber drive retry in the chat. If it comes back, send a new bug report."
local function refusals(say, rows, L)
	local M = log()
	local marks = M and M.marks() or {}
	local caps = {}
	for cap in pairs(REFUSED) do caps[cap] = true end
	for cap in pairs(marks) do caps[cap] = true end
	for _, cap in ipairs(sortedKeys(caps)) do
		local on, left = call(W.IsBlocked, cap)
		if on then
			local m, what = type(marks[cap]) == "table" and marks[cap] or nil, REFUSED[cap] or { plainWord(cap) .. " calls", "they are not made" }
			local n = 0
			for _, r in ipairs(rows) do
				if r.char == W.myKey and r.ev == "refused.skipped" and r.why == cap and (not m or r.at >= m.at) then n = n + r.n end
			end
			-- what the game named, or that nothing says it was this one
			local named_ = m and m.func and not m.func:find("^UNKNOWN") and m.func ~= "?" and plainWord(m.func)
			local guess = m and (m.how == "a-guess" or not named_ and m.how ~= "while-it-ran")
			local when = m and W.Num(m.at) and ago(stamp() - m.at)
			local text = what[1] .. (left and " are paused: " or " are switched off: ")
				.. (not m and "the game refused one before this log began, or an older Wuber had saved it"
					or guess and ("the game refused something %s, and it is a guess that it was these: the game did not name what it refused"):format(when or "earlier")
					or ("the game refused one %s (%s)"):format(when or "earlier", named_ or "UNKNOWN(), while Wuber's own call ran"))
				.. (left and "; tried again " .. (left < 86400 and "in " .. span(left) or "after the next login") or "")
				.. ". So: " .. what[2] .. (n > 0 and "; skipped " .. n .. "x since" or "") .. "."
			local who = cap == "invite" and waiting(L) or {}
			if #who > 0 then text = text .. " " .. named(who) .. (#who == 1 and " waits" or " wait") .. " for one." end
			local todo = left and "wait; Wuber tries again by itself. Until then do it by hand." or RETRY .. (cap == "invite" and " Until then invite the riders by hand." or "")
			if cap == "invite" and select(4, shards(L)) then -- (an invite by hand helps nobody then)
				todo = "get Soul Shards first, without them nobody can be summoned. " .. (left and "Wuber tries the invites again by itself." or "Then " .. RETRY)
			end
			say((left and 25 or 20) + (cap == "invite" and 0 or cap == "comm" and 1 or 2), text, todo)
		end
	end
end

---------------------------------------------------------------------------
-- The channel
---------------------------------------------------------------------------

-- Net.FindLog's facts of each of Wuber's channel names, by the name in small letters; and as a list
local function channelFacts()
	local list = type(W.FindLog) == "table" and call(W.FindLog.NameFacts) or nil
	list = type(list) == "table" and list or {}
	local by = {}
	for _, f in ipairs(list) do by[f.name] = f end
	return by, list
end
-- a channel's name as the game shows it ("WuberRideH"); anything that is not one of ours: plain
local function properName(name)
	name = plainWord(name)
	local low = name:lower()
	if type(W.CHANNEL) == "string" and W.CHANNEL:lower() == low then return W.CHANNEL end
	if low == "wubernet" then return "WuberNet" end -- (the one from before the walk, no place of it)
	local C = W.Mod("Net.Channels")
	local at = type(C.indexOf) == "function" and W.Num(call(C.indexOf, low))
	local real = at and type(C.Name) == "function" and call(C.Name, at)
	return type(real) == "string" and real:lower() == low and real or name
end
local function inChannel() return type(W.OnNetwork) == "function" and call(W.OnNetwork) == true end
-- Wuber wants to be in one now (with the window closed and nobody driving it leaves on purpose)
local function wantsChannel()
	local S = W.modules["Net.ChannelSlots"] and W.Mod("Net.ChannelSlots") or nil
	if not (S and type(S.on) == "function" and call(S.on) == true and type(S.inUse) == "function") then return true end
	return call(S.inUse) == true
end

local NOBODY = ", so as far as Wuber can tell nobody there hears this window"
-- (4.2.1) What to do when the game refuses the player Wuber's channel names: nothing. The report used to send them to the character screen; a log out
-- mends nothing for sure, and costs a driver every other channel held.
local KEEPS_ON = "nothing. Wuber keeps trying by itself, and riders and drivers still find each other by whisper."
local DOUBT = "noecho" -- (Net.Channels: her own message did not come back)
-- What is wrong with the channel now: a sentence, what to do, and its rank; nil: nothing the code can prove.
local function channelTrouble(near)
	if type(W.net) == "table" and W.net.cantSend or W.ListenOnly() then
		return "this account can't send addon messages, so it only hears the others", "nothing helps on this account; chat whispers still work.", 30
	end
	local by, list = channelFacts()
	local here = inChannel()
	local cur = here and by[tostring(W.CHANNEL):lower()] or nil
	-- a name the game does not let this player into
	local shut
	for _, f in ipairs(list) do
		local n = f.refused + f.ban + f.kick + f.password
		local last = n > 0 and newest(near, "channel.notice", function(r) return tostring(r.val):lower() == f.name end)
		local letIn = last and last.why == "let-in" -- (it let the player in after all)
		if n > 0 and not letIn and not shut and (last or not here) and not (here and W.CHANNEL:lower() == f.name) then
			shut = ("the game %s Wuber's channel %s (%s%s)"):format(f.refused > 0 and "did not let this player into" or f.ban > 0 and "said this player is banned from"
				or f.kick > 0 and "said this player was kicked from" or "asked this player for a password to", properName(f.name), many(n, "time"),
				last and ", last " .. since(last) .. ": " .. plainWord(last.why) or "")
		end
	end
	if not here then
		if not wantsChannel() then return nil end -- (the window is closed and nobody drives: it left on purpose)
		if shut then return shut .. ", and Wuber is in no other one now", KEEPS_ON, 32 end -- (4.2.1: no advice to log out)
		local C = W.Mod("Net.Channels")
		local full = type(C.mayJoin) == "function" and call(C.mayJoin) == false
		-- (4.2.1: where a name refused the player lately, KEEPS_ON as well; the advice to log out stays for a channel that does not come for another reason)
		return full and "Wuber is not in its chat channel: the player's chat channels are all taken" or "Wuber is not in its chat channel now",
			full and "leave a chat channel you don't need: type /leave and its number." or call(W.Mod("Net.Slots").refused) and KEEPS_ON or "wait a minute; if it stays like this, log out to the character screen and in again.", 32
	end
	-- a name that went silent, with nothing back from it since
	local s = newest(near, "channel.suspect", function(r) return r.why:find(" " .. DOUBT, 1, true) ~= nil end)
	local lost = s and s.why:match("^%S+")
	local well = lost and newest(near, "channel.well", function(r) return r.why:match("^%S+") == lost and r.at >= s.at end)
	local f = lost and not well and by[lost]
	if f and not (f.backAgo and stamp() - f.backAgo > s.at) then
		local more, seen = {}, { [lost] = true }
		for _, r in ipairs(near) do
			local n = (r.ev == "channel.skipped" or r.ev == "channel.silent") and r.why:match("^(%S+) silent")
			if n and not seen[n] and n ~= tostring(W.CHANNEL):lower() then seen[n] = true more[#more + 1] = properName(n) end
		end
		table.sort(more)
		local now
		if cur and cur.name ~= lost then
			now = (cur.backAgo and ". Wuber speaks on %s now, and there they come back" or ". Wuber speaks on %s now, and nothing has come back from there yet"):format(W.CHANNEL)
		end
		return ("own messages stopped coming back from %s %s (%d of %d since login came back)%s%s"):format(properName(lost), since(s), f.allBack, f.allSent,
			#more > 0 and ", and none came back from " .. named(more) or "", now or NOBODY),
			now and cur.backAgo and "nothing for now. Wuber went on to another channel by itself. If riders still don't see you in five minutes, log out to the character screen and in again."
			or "log out to the character screen and in again. Until then, trade chat is the way to be found.", now and cur.backAgo and 60 or 34
	end
	-- nothing at all came back since the game let us in
	if cur and cur.sent >= 2 and cur.back == 0 and type(cur.inside) == "number" then
		return ("own messages to %s don't come back (0 of %d since Wuber joined it %s)%s"):format(W.CHANNEL, cur.sent, ago(cur.inside), NOBODY),
			"log out to the character screen and in again.", 34
	end
	if shut then
		return shut .. ". Wuber is in " .. W.CHANNEL .. " instead", "nothing. Wuber went on to another channel by itself.", 70 -- (4.2.1: as KEEPS_ON)
	end
end

-- how often the game took no message to a channel
local function untaken(say, near)
	local n, r = 0, nil
	for _, row in ipairs(near) do
		if row.ev == "msg.unsent" and row.why:find("^game%-code%-") and tostring(row.val):find("-on-", 1, true) then n, r = n + row.n, r or row end
	end
	if r then
		say(72, ("the game did not take %s to the channel %s, last %s (%s)"):format(many(n, "message"), properName(tostring(r.val):match("on%-(.+)$")), since(r), codeName(r.why:match("%d+$"))))
	end
end

local function netVerdicts(say, near)
	local text, todo, rank = channelTrouble(near)
	local why = type(W.Eats) == "table" and type(W.Eats.Unheard) == "function" and select(2, call(W.Eats.Unheard)) or nil
	if why then
		say(33, "this Mage delivers for Wuber Eats, but as far as Wuber can tell no buyer hears it on the channel: "
			.. (text and text:gsub(NOBODY, "", 1) or "the Mage's last sign has not come back from " .. plainWord(W.CHANNEL)),
			todo or why == "refused" and KEEPS_ON or "log out to the character screen and in again.") -- (4.2.1: a Mage whom the game refuses is told the same)
	elseif text then
		say(rank, text .. ".", todo)
	end
	untaken(say, near)
end

---------------------------------------------------------------------------
-- The crew
---------------------------------------------------------------------------

-- what holds a card back (UI.WaitingCards' words), and what ends it
local CARD = { combat = { "this window is in a fight", "finish the fight; the card then shows by itself." }, npc = { "an NPC's window is open", "close the NPC's window; the card then shows by itself." },
	cinematic = { "a film is on", "wait for the end of the film; the card then shows by itself." }, trade = { "a trade is open", "finish the trade; the card then shows by itself." } }

-- ", and riders see this window as paused": only while they do
local function seenAs() return dr("RidersSee") == "paused" and ", and riders see this window as paused" or "" end

-- since when somebody is on the blocked list: the game's date, or a time
local function blockedSince(e)
	local at = type(e) == "table" and e.at
	if W.Num(at) then return ", since " .. ago(stamp() - at) end
	return type(at) == "string" and at:find("^%d%d? %a+$") and ", since " .. at or "" -- ("25 Dec")
end

local function crewVerdicts(say, L, near)
	local ch = dr("char")
	if type(ch) ~= "table" then return end
	local DR = drive()
	local lead = dr("LeadClosed")
	if lead then
		local who = L.name(lead, "crew")
		say(45, ("%s leads the group and is closed: nobody is invited%s"):format(who, seenAs()), ("ask %s to open, or to make you the group's leader."):format(who))
	end
	-- (a crew window whose captain is closed; with what shut it, when it had been opened here)
	local shut = newest(near, "drive.closed")
	local cap = dr("CaptainKey")
	local here = type(DR.units) == "table" and DR.units or {} -- (who is in the group now)
	if not dr("IsCaptain") and cap and here[cap] and dr("IsOpen") == false and (DR.crewOpen == false or shut and shut.who == cap) then
		local who, tried = L.name(cap, "crew"), newest(near, "drive.open", function(r) return r.ev == "drive.open" and r.why == "my-click" end)
		local undone = shut and tried and tried.at <= shut.at and shut.at - tried.at < 60 and shut.why ~= "my-click"
		say(44, ("%s is the captain and is closed, so this window is closed too%s"):format(who, undone and (": the click on Open %s was undone %s by %s"):format(since(tried), shut.at > tried.at and span(shut.at - tried.at) .. " later" or "at once",
			shut.why == "crew-settings-say-so" and "the captain's settings" or "the captain's window") or ""),
			("ask %s to open and to set the price, or leave the crew to drive for yourself."):format(who))
	elseif shut and shut.why ~= "my-click" and dr("Role") == "driver" and dr("IsOpen") == false then
		local opened = newest(near, "drive.open", function(r) return r.ev == "drive.open" end)
		if not opened or opened.at <= shut.at then
			say(46, ("this window was closed %s, not by a click here: %s%s"):format(since(shut), spoken(shut.why), shut.who ~= "" and " (" .. L.name(shut.who, "crew") .. ")" or ""), "press Open again.")
		end
	end
	local mineOld = tostring(W.VERSION or ""):gsub("%-%a[%w%.]*$", "")
	local db = type(DR.db) == "table" and type(DR.db.blocklist) == "table" and DR.db.blocklist or {}
	-- an offer that was thrown away, and by which list
	local function hidden(k) return type(W.HiddenByMe) == "function" and call(W.HiddenByMe, k) and true or false end
	local cast = newest(near, "offer.heard", function(r)
		if r.why == "on-my-blocked-list" then return db[r.who] ~= nil end -- (they are on it still)
		return r.why:find("list", 1, true) ~= nil and hidden(r.who)
	end)
	if cast then
		local who, blocked = L.name(cast.who, "crew"), cast.why == "on-my-blocked-list"
		say(58, ("%s's crew offer was thrown away %s: %s is on this window's own %s list%s"):format(who, since(cast), who, blocked and "blocked" or "hidden", blocked and blockedSince(db[cast.who]) or ""),
			("take %s off the %s list, then ask them to send the offer again."):format(who, blocked and "blocked" or "hidden"))
	end
	for _, k in ipairs(L.crew) do
		if k ~= W.myKey then
			local who, m = L.name(k, "crew"), dr("CrewEntry", k)
			if not (cast and cast.who == k) then
				if db[k] and dr("BlockedMayAsk", k) ~= true then
					say(58, ("%s of the crew is on this window's own blocked list%s: every crew offer of theirs is thrown away"):format(who, blockedSince(db[k])), ("take %s off the blocked list."):format(who))
				end
				if hidden(k) then
					say(58, who .. " of the crew is on this window's own hidden list: every crew offer of theirs is thrown away", ("take %s off the hidden list."):format(who))
				end
			end
			local peer = type(DR.peers) == "table" and DR.peers[k]
			-- (one who is not in the group can't be linked: their own line below says "not in my group", that is no cause)
			if here[k] and not (type(m) == "table" and m.app == false) then
				if dr("NotLinked", k) == true then
					local whose = type(DR.follows) == "table" and DR.follows[k]
					say(48, ("%s is on this window's crew list, but their own window says it is in %s: it takes no turn and no setting from here"):format(who,
						whose and L.name(whose, "crew") .. "'s crew" or "no crew"), ("ask %s to join this crew again."):format(who))
				elseif not peer then
					say(62, who .. " is in the crew and in the group, but not linked: no crew message from them since they came into the group or this window's last login or /reload", ("ask %s whether they have Wuber on; a /reload of both windows links them anew."):format(who))
				elseif clock() - (tonumber(peer.at) or 0) > 180 and dr("KnownOffline", k) ~= true then
					say(62, ("%s of the crew has not been heard for %s"):format(who, span(clock() - (tonumber(peer.at) or 0))), ("ask %s to type /reload."):format(who))
				end
				local theirs = peer and tostring(peer.version or "?"):gsub("%-%a[%w%.]*$", "")
				if theirs and W.VerAtLeast(mineOld, theirs) and not W.VerAtLeast(theirs, mineOld) then say(80, ("%s runs Wuber %s, this window %s"):format(who, plainWord(theirs), plainWord(mineOld)), "update Wuber in every window of the crew.") end
			end
		end
	end
	-- a card that is held back, and offers that came to nothing
	local cards = type(W.UI) == "table" and type(W.UI.WaitingCards) == "function" and call(W.UI.WaitingCards)
	for _, w in ipairs(type(cards) == "table" and cards or {}) do
		local ok, why, who = call(W.UI.MayOpen, w.what)
		if ok == false then -- (it looks again each second: what holds it back this very moment)
			local known = CARD[who or why or ""]
			say(60, ("the %s card waits, for %s now: %s"):format(spoken(w.what), span(clock() - w.since), known and known[1] or spoken(who or why or "?")), known and known[2])
		end
	end
	local made = newest(near, "offer.", function(r) return r.ev == "offer.unsent" and r.why ~= "asked-once-this-session" or r.ev == "offer.answer" end)
	if made and not (dr("CrewEntry", made.who) and here[made.who]) and (made.ev == "offer.unsent" or made.why:find("^none") or made.why == "they-say-no") then
		local who = L.name(made.who, "crew")
		say(63, ("the last crew offer to %s came to nothing %s: %s"):format(who, since(made), made.why:find("^none") and "no answer" .. made.why:sub(5):gsub("%-", " ") or spoken(made.why)),
			made.why:find("^none") and ("ask %s for a bug report of their own window: it says what became of the offer."):format(who) or nil)
	end
end

---------------------------------------------------------------------------
-- The driver
---------------------------------------------------------------------------

local PAUSED = {
	instance = { "the driver is in an instance (a dungeon, raid or battleground)", "leave the instance; Wuber goes on by itself." },
	dead = { "the driver is dead", "get back to life; Wuber goes on by itself." },
	shards = { "the Soul Shards are nearly used up", "fill up on Soul Shards; Wuber goes on by itself." },
	flight = { "the driver is on a flight", "wait for the landing; Wuber goes on by itself." },
	away = { "the game says the driver is away", "move or type /afk; Wuber goes on by itself." },
	crew = { "not enough of the crew is in the group", "get the crew into the group (a portal needs three)." },
}
-- DR.WhyNoInvite -> why the next rider is not invited, and what to do. A list that is not here says its own words.
local HELD = {
	["inviting-by-itself-is-off"] = { "inviting by itself is switched off in the settings", "click the rider's name in the list to invite them." },
	["i-do-not-lead-the-group"] = { "this window does not lead the group, and only its leader can invite", "ask the group's leader to make you the leader." },
	["my-invites-for-this-minute-are-used"] = { "Wuber's invites for this minute are used up", "wait a minute." },
	["my-group-is-at-its-largest"] = { "the group is at the largest size set for it", "make the largest group bigger in the settings, or take a rider out." },
	["party-full-and-an-invite-is-out"] = { "the party is full while an invite is still open", "wait for the answer, or turn the group into a raid." },
	["game-said-group-full"] = { "the game said that the group is full", "take somebody out of the group, or turn it into a raid." },
	["i-am-casting-a-way-out"] = { "the driver is casting a way out of here", "wait until you are there." },
}

-- Who paused this window, by the log's newest word on it
local function whoPaused(L, rows)
	local r = newest(rows, "drive.", function(x) return x.char == W.myKey and (x.ev == "drive.paused" or x.ev == "drive.resumed") end)
	if not r or r.ev ~= "drive.paused" then return "this window is paused (the log does not say by whom)" end
	if r.why == "a-rider-waited-4-minutes" then return "Wuber paused this window " .. since(r) .. ", because a rider waited 4 minutes and nobody summoned them" end
	if r.why == "raid-summons-need-lead-or-assist" then return "Wuber paused this window " .. since(r) .. ", because raid summons need lead or assist and this player had neither: the raid summons stand still",
		dr("CanRunRaid") == true and "press the big button to go on." or "get lead or assist, then press the big button." end
	if r.why == "the-setup-is-open" then return "this window is paused while the setup is open, since " .. ago(stamp() - r.at):gsub(" ago$", ""), "finish the setup, or close it." end
	return "this window was paused " .. (r.why == "crew-window" and "by " .. L.name(r.who, "crew") .. "'s window " or "by hand ") .. since(r)
end

local function driverVerdicts(say, L, near, rows)
	local on, role = selling()
	if not on then return end
	local open = dr("IsOpen") == true
	local wait, longest = waiting(L)
	local stopped = false -- (what stops all riders is said: nothing more about the single ones)
	if role == "driver" then
		local typed, mine = newest(near, "price.ignored"), newest(near, "price.changed", function(r) return r.why == "typed-here" end)
		local from = dr("PriceFrom") -- (nil: this window's own price counts)
		if typed and from and typed.why == "captains-price-counts-here" and (typed.who == "" or typed.who == from) and not (mine and mine.at > typed.at) then
			local ch = dr("char")
			say(66, ("the %s typed here %s does not count: %s is the captain and sets the price%s"):format(money(typed.val), since(typed), typed.who ~= "" and L.name(typed.who, "crew") or "another window",
				type(ch) == "table" and tonumber(ch.price) and " (" .. money(ch.price) .. ")" or ""), "ask the captain to set the price.")
		end
		local opened = newest(near, "drive.open", function(r) return r.ev == "drive.open" end)
		local refused = newest(near, "drive.open-refused")
		if not open and refused and (not opened or opened.at < refused.at) then
			local p, still = PAUSED[refused.why], dr("AutoPauseReason") == refused.why
			say(47, ("Open was refused %s: %s"):format(since(refused), p and (still and p[1] or p[1]:gsub(" is ", " was "):gsub(" says ", " said ")) or spoken(refused.why)), p and still and p[2] or "press Open again.")
		end
		local auto = dr("AutoPauseReason")
		local hold = #wait > 0 and (": %s %s and %s no invite"):format(named(wait), #wait == 1 and "waits" or "wait", #wait == 1 and "gets" or "get") or ": nobody new is invited"
		hold = hold .. seenAs()
		if open and dr("IsPaused") == true then
			stopped = true
			local by, go = whoPaused(L, rows)
			say(50, go and by or by .. hold, go or "press the big button to take riders again.")
		elseif open and auto then
			stopped = true
			local p = PAUSED[auto] or { spoken(auto) }
			say(auto == "shards" and 60 or 48, ("this window is paused by itself, because %s%s"):format(p[1], hold), p[2])
		elseif open then
			local see, because = dr("RidersSee")
			if see and see ~= "open" and because ~= "another-window-of-the-crew-is-the-one-riders-see" and not dr("LeadClosed") then
				say(49, ("this window is open, but riders see %s: %s"):format(see == "nothing" and see or "it as " .. spoken(see), spoken(because or "?")))
			end
			local held = #wait > 0 and dr("WhyNoInvite")
			local h = held and HELD[held]
			if held == "wants-another-place-or-is-on-hold" then
				-- (each for themselves: another place, or the driver's own hold)
				eachRider(function(c)
					if c.state ~= "queued" then return end
					local who, on = L.name(c.key, "rider"), dr("ServeHold", c.key)
					if on then say(52, who .. " waits for an invite: this driver put them on hold", ("click %s in the list to invite them all the same."):format(who))
					elseif dr("PlaceOK", c) == false or dr("AskOK", c) == false then say(52, who .. " waits for an invite: they asked for another place than this window drives to", ("click %s in the list to see which place."):format(who))
					else say(52, who .. " waits for an invite: Wuber does not invite this one by itself", ("click %s in the list to invite them."):format(who)) end
				end)
			elseif held and held ~= "switched-off-after-a-refusal" and (h or longest > 30) then
				say(52, ("%s %s for an invite since %s: %s"):format(named(wait), #wait == 1 and "waits" or "wait", span(longest), h and h[1] or spoken(held)), h and h[2])
			end
		end
	end
	-- no Soul Shards: here, and with the other Warlocks of the crew
	local dry, none, some = shards(L)
	local inGroup = {}
	eachRider(function(c) if c.state == "joined" then inGroup[#inGroup + 1] = c end end)
	if dry then
		local who = {}
		for _, c in ipairs(inGroup) do who[#who + 1] = L.name(c.key, "rider") end
		local text = "this Warlock has no Soul Shards" .. (#none > 0 and (", and %s %s none either"):format(named(none), #none == 1 and "has" or "have") or "")
			.. (#some > 0 and ("; %s %s some"):format(named(some), #some == 1 and "has" or "have") or "")
		if #who > 0 and #some == 0 then text = ("%s %s in the group and can't be summoned by this Warlock: "):format(named(who), #who == 1 and "is" or "are") .. text:gsub("^this Warlock has ", "", 1) end
		say(#who > 0 and #some == 0 and 51 or 68, text, #some > 0 and ("let %s summon, or get Soul Shards."):format(some[1]) or "get Soul Shards (Drain Soul on a mob as it dies), or bring a Warlock who has some.")
		if #some == 0 then stopped = true end
	end
	-- the riders there are now, and what holds each up
	local held = {}
	if #inGroup > 0 and not stopped then
		dr("NextSummon", dr("ButtonStation")) -- (asked anew: why each of them is not the next, now)
		held = type(drive().whyNoSummon) == "table" and drive().whyNoSummon or held
	end
	for _, c in ipairs(stopped and {} or inGroup) do
		local k = c.key
		local why = held[k]
		local shows = newest(near, "button.shows")
		local for_ = clock() - (tonumber(c.joinedAt) or tonumber(c.at) or clock())
		local tries, last = 0, nil -- (the summons that came to nothing since they are here)
		for _, r in ipairs(near) do
			if r.ev == "summon.failed" and r.who == k and stamp() - r.at <= for_ then tries, last = tries + r.n, last or r end
		end
		if why == "a summon is under way" or why == "another Warlock casts" then why = nil -- (that is how it should be)
		elseif why then
			say(54, ("%s is in the group and not summoned: %s"):format(L.name(k, "rider"), why == "summon pending" and "the game says that a summon already waits for them" or spoken(why)))
		elseif last then
			say(53, ("the summon of %s failed %s, last %s: %s"):format(L.name(k, "rider"), many(tries, "time"), since(last), spoken(last.why)))
		elseif for_ > 45 and shows then
			say(54, ("%s has been in the group for %s and is not summoned; the big button says \"%s\"%s"):format(L.name(k, "rider"), span(for_), spoken(shows.why),
				shows.who ~= "" and shows.who ~= k and " for " .. L.name(shows.who, "rider") or ""))
		end
	end
	eachRider(function(c)
		if c.state == "lead" and c.zeroAsked and dr("GuildHouseUnknown", c.name) == true then
			say(57, ("%s asked for a ride at 0g and gets no answer: the game has not given Wuber the guild list yet"):format(L.name(c.key, "rider")), "open the guild window once.")
		end
	end)
	local early = type(drive().db) == "table" and drive().db.paidEarly
	eachRider(function(c)
		local e = type(early) == "table" and early[c.key]
		local due = tonumber(dr("Due", c)) or 0
		local age = type(e) == "table" and W.Num(e.at) and stamp() - e.at
		-- (Drive.Queue's own half hour. Wuber counts that gold by itself as they join the group, so it is only said once that can't happen any more)
		local there = c.state == "joined" or c.state == "summoning" or c.state == "waiting"
		local missed = c.state == "arrived" or there and ((tonumber(c.tries) or 0) > 0 or (tonumber(c.paid) or 0) > 0)
		if age and age <= 1800 and due > 0 and missed then
			local who, paid = L.name(c.key, "rider"), tonumber(e.paid) or 0
			say(56, ("%s is asked for %s, but paid %s before they left (%s) and came back: that gold is not counted on this ride"):format(who, money(due), money(paid), ago(age)),
				paid >= due and ("take no second payment, and mark %s as paid. If they paid twice, give the second one back."):format(who) or ("take only the %s that is missing."):format(money(due - paid)))
		elseif (there or c.state == "arrived") and not c.gifted and due > 0 and (tonumber(c.paid) or 0) > 0 then
			local who = L.name(c.key, "rider")
			say(67, ("%s paid %s of the %s fare and still owes %s"):format(who, money(c.paid), money(c.paid + due), money(due)), ("take the missing %s, or mark %s as paid to let it go."):format(money(due), who))
		end
	end)
	-- who asked for a place this window does not drive to, and stands on the list for it (the two newest)
	local told, seen = 0, {}
	for _, r in ipairs(near) do
		local c = r.ev == "ask.only-listed" and r.why:find("another-place", 1, true) and not seen[r.who] and type(drive().customers) == "table" and drive().customers[r.who]
		if c and told < 2 and open and c.state == "lead" and c.askedFor and dr("PlaceOK", c, nil, c.askedFor) == false then
			local who, want, here = L.name(r.who, "rider"), W.LogPlace(c.askedFor), dr("ServedPlaces")
			here = plainWord(W.LogPlace(type(here) == "table" and here[1] or dr("Dest")) or "?")
			told, seen[r.who] = told + 1, true
			say(73, ("%s wants %s, this window drives to %s: listed, not invited"):format(who, want == "other-place" and "another place" or plainWord(want or "another place"), here),
				("ask %s whether %s will do, then click their name in the list to invite them."):format(who, here))
		end
	end
	local n, by = tallied(near, "ask.refused")
	if n > 0 then say(75, ("%s refused in the last 2 hours: %s"):format(many(n, "request"), by)) end
end

-- Whether the game has given Wuber its guild list: how many are on it, 0: not yet; nil: in no guild
local function guildList()
	if type(IsInGuild) ~= "function" or W.Plain(call(IsInGuild)) ~= true then return nil end
	return type(GetNumGuildMembers) == "function" and W.Num(call(GetNumGuildMembers)) or 0
end
local function guildVerdict(say, L)
	if dr("GuildHouseOn") ~= true or type(W.InMyGuild) ~= "function" then return end
	local pay, blocked = {}, {}
	local cost
	eachRider(function(c)
		local due = tonumber(dr("Due", c)) or 0
		-- (one who is only listed, a crew ride or a friend who came along: Drive.Book looks when they come, or not at all)
		local counts = c.state ~= "lead" and not (c.gifted or c.walked or c.crewRide or c.helperOf or c.cameWith) and dr("Mode") ~= "raid" and not dr("NeverRider", c.key) and not dr("CrewRideKey", c.key)
			and dr("GuildHouseBooked", c) == true -- (only a ride booked through Wuber is free)
		if counts and due > 0 and call(W.InMyGuild, c.name) == true then pay[#pay + 1] = L.name(c.key, "rider") cost = cost or due end
	end)
	local db = type(drive().db) == "table" and type(drive().db.blocklist) == "table" and drive().db.blocklist or {}
	for _, k in ipairs(sortedKeys(db)) do
		if call(W.InMyGuild, type(db[k]) == "table" and db[k].name or k) == true then blocked[#blocked + 1] = L.name(k, "rider") end
	end
	local free = #blocked > 0 and (" and take %s off the blocked list"):format(named(blocked)) or ""
	if #pay > 0 then
		local n = guildList() or 0
		say(57, ("guild rides are on the house here and %s %s in this driver's guild, but the ride still costs %s (%s)"):format(named(pay), #pay == 1 and "is" or "are", money(cost),
			n > 0 and "the game's guild list is loaded" or "the game has not given Wuber its guild list yet"), ("take no gold from %s%s."):format(named(pay), free))
	end
	if #blocked > 0 then
		say(59, ("%s, %s of this driver's guild, %s on the blocked list, though guild rides are on the house here"):format(named(blocked), #blocked == 1 and "a member" or "members", #blocked == 1 and "is" or "are"),
			("take %s off the blocked list."):format(named(blocked)))
	end
end

---------------------------------------------------------------------------
-- The rider
---------------------------------------------------------------------------

local CHOSE = { ["my-usual-town"] = "the player's usual town", ["the-only-town-with-a-driver"] = "the only town with an open driver",
	["left-over-from-the-page-before"] = "left over from the page before, nobody tapped it", ["named-before"] = "it stood there before" }
local NOT_ASKED = {
	["i-am-in-another-group"] = { "the player was in another group", "leave the group you are in, then ask again." },
	["i-am-there-already"] = { "the player was in that place already" },
	["driver-paused"] = { "the driver was paused", "ask another driver, or wait." },
	["not-enough-gold"] = { "the player had less gold than the fare", "bring the fare, or ask a cheaper driver." },
	["another-ride-is-under-way"] = { "another ride of the player was under way then", "cancel the ride you have, then ask again." },
	["driver-gone-from-the-list"] = { "the driver had left the list a moment before", "ask another driver." },
}
-- the names whispers came back from, and none has gone through to since: the game knew nobody of that name who was online here then. It
-- says the same of a player who logged off and of one on another server. Returns the set (a name's row), how many of them have not been
-- heard since either, the newest row of those, and the set of those who have been heard since.
local function bouncedKeys(near)
	local out, n, last, seen, heard = {}, 0, nil, {}, {}
	for _, r in ipairs(near) do
		if not seen[r.who] and (r.ev == "driver.heard" or r.ev == "driver.heard-again") then heard[r.who] = heard[r.who] or r.at + r.span end
		if r.who ~= "" and not seen[r.who] and (r.ev == "msg.bounced" or r.ev == "msg.sent" and stamp() - (r.at + r.span) > 5) then
			seen[r.who] = true
			if r.ev == "msg.bounced" then
				local d, at = W.drivers[r.who], r.at + r.span
				local own = type(d) == "table" and not d.told and tonumber(d.heard)
				heard[r.who] = heard[r.who] and heard[r.who] > at or own and clock() - own < stamp() - at or nil
				out[r.who] = r
				if not heard[r.who] then n, last = n + 1, last or r end
			end
		end
	end
	return out, n, last, heard
end

local function riderVerdicts(say, L, near)
	local back, nBack, bounce, heard = bouncedKeys(near)
	local asked, nAsked, other, nOther = {}, 0, {}, 0
	for _, r in ipairs(near) do
		if r.who ~= "" and (r.ev == "msg.sent" or r.ev == "msg.bounced" or r.ev == "myride.asked") and not asked[r.who] then asked[r.who], nAsked = true, nAsked + 1 end
		if r.ev == "driver.left-out" and r.why == "other-server-type" and back[r.who] and not heard[r.who] and not other[r.who] then other[r.who], nOther = true, nOther + 1 end
	end
	if nBack > 0 then
		local known = type(W.RulesetKnown) == "function" and call(W.RulesetKnown) or nil
		local drives = selling() -- (their whispers go to riders and to other drivers' windows)
		say(nBack == nAsked and not drives and 64 or 74, ("%d of %d players whispered in the last 2 hours got nothing%s, the last %s: the game said \"No player named\", so they were offline then, or are on another server%s"):format(nBack, nAsked, nBack < nAsked and " and were not heard since" or "", since(bounce),
			nOther > 0 and ("; %d of them say themselves that they are on another type of server"):format(nOther)
			or not known and ". Wuber does not know this server's type, so it can't leave out drivers who play on another type of server" or ""),
			not drives and (known and "ask another driver. Wuber leaves them out for a while." or "ask another driver. If it happens again and again, pick your server type in Settings, Server type.") or nil)
	end
	local r = W.ride
	-- (the ride of now, and only when it ended without a landing)
	local last = type(r) == "table" and r.driverKey and newest(near, "myride." .. tostring(r.state), function(x) return x.who == r.driverKey and type(x.val) == "string" and x.val:find("^was%-") ~= nil end)
	if last and back[r.driverKey] and heard[r.driverKey] == true and r.state == "declined" then
		say(65, ("%s did not get the ride request %s: they were offline then, and have been heard since"):format(L.name(r.driverKey, "driver"), since(back[r.driverKey])), "ask again.")
	elseif last and not back[r.driverKey] then
		local who = L.name(r.driverKey, "driver")
		say(last.why == "by-me" and 79 or 65, last.why == "by-me" and ("you cancelled the ride with %s %s"):format(who, since(last))
			or ("my last ride with %s ended %s as %s: %s"):format(who, since(last), spoken(last.ev:match("%.(.*)$") or "?"), spoken(last.why)), "ask again, or ask another driver.")
	end
	-- the driver closed, and the summon is not on its way yet
	if type(r) == "table" and r.driverKey and W.RideActive() and (W.RIDE_RANK[r.state] or 0) < W.RIDE_RANK.summoning then
		local d = W.drivers[r.driverKey]
		local word = newest(near, "driver.", function(x) return x.who == r.driverKey and (x.ev == "driver.off" or x.ev == "driver.on" or x.ev:find("^driver%.heard")) end)
		if word and word.why == "says-closed" and not (d and d.state ~= "closed") then
			local who = L.name(r.driverKey, "driver")
			say(72, ("%s closed %s, while this player's ride with them is under way"):format(who, since(word)),
				("ask %s whether they still drive; if not, %s and ask another driver."):format(who, W.InGroup() and "leave the group" or "cancel the ride"))
		end
	end
	-- the place on Ride home's button when the ride was asked for: Wuber's own choice, though another one had been tapped just before
	local asked1 = newest(near, "myride.place")
	local button = asked1 and newest(near, "where.button", function(x) return x.at <= asked1.at end)
	local tapped = button and button.why ~= "tapped-by-me" and newest(near, "where.button", function(x) return x.why == "tapped-by-me" and x.at <= button.at end)
	if tapped and button.at - tapped.at < 300 and tapped.val ~= button.val then
		local going = W.RideActive() and type(r) == "table" and r.driverKey == asked1.who
		say(going and 55 or 70, ("%s was tapped, but %s later Wuber itself put %s on the button (%s), and the ride was asked for %s %s"):format(plainWord(tapped.val),
			span(button.at - tapped.at), plainWord(button.val), CHOSE[button.why] or spoken(button.why), plainWord(asked1.val), since(asked1)),
			(going and ("tell the driver now that you want %s, or cancel and ask again; "):format(plainWord(tapped.val)) or "") .. "look at the town on the button before you press it.")
	end
	local notAsked = newest(near, "myride.", function(x) return x.ev == "myride.not-asked" or x.ev == "myride.asked" end)
	if notAsked and notAsked.ev == "myride.not-asked" and stamp() - notAsked.at < 600 then
		local w = NOT_ASKED[notAsked.why] or { spoken(notAsked.why) }
		local d = W.drivers[notAsked.who]
		local over = notAsked.why == "i-am-in-another-group" and not W.InGroup() or notAsked.why == "another-ride-is-under-way" and not W.RideActive() -- (what stood in the way is gone)
			or notAsked.why == "driver-gone-from-the-list" and d ~= nil or notAsked.why == "driver-paused" and d ~= nil and d.state == "open"
		say(61, ("%s was not asked for a ride %s: %s"):format(notAsked.who ~= "" and L.name(notAsked.who, "driver") or "a driver", since(notAsked), w[1]), over and "ask again." or w[2])
	end
end

-- What did not go through lately (its name in plain words), and the newest row that says of anything at all that it failed
local WRONG = { ["invite.failed"] = "invite", ["summon.failed"] = "summon", ["summon.brought-nothing"] = "summon", ["trade.failed"] = "trade", ["msg.unsent"] = "message", ["crew.unsent"] = "crew message",
	["offer.unsent"] = "crew offer", ["raid.failed"] = "raid summon", ["whisper.failed"] = "whisper", ["group.not-accepted"] = "group invite", ["eats.order-not-sent"] = "food order", ["eats.invite-not-sent"] = "food invite",
	["ride.not-found"] = "invite", ["ride.left-early"] = "ride", ["card.given-up"] = "card", ["eats.trade-not-proven"] = "food trade" }
local FAILED = { "failed$", "unsent$", "refused$", "not%-sent$", "not%-taken$", "not%-accepted$", "not%-proven$", "not%-found$", "brought%-nothing$", "^msg%.dropped$" }
local USUAL = { ["not-shown-here"] = true, ["older-than-what-i-heard-from-them"] = true } -- (nothing failed there)
local function wrongWhy(r)
	return r.why:find("^game%-code%-") and codeName(r.why:match("%d+$")) or r.ev == "card.given-up" and "given up: " .. spoken(r.why) or spoken(r.why, r.ev)
end
local function newestFailure(near)
	return newest(near, "", function(r)
		if USUAL[r.why] then return false end
		for _, p in ipairs(FAILED) do if r.ev:find(p) then return true end end
		return false
	end)
end

-- The lines under "Verdict:": the main cause, what to do about it, "Also:" and the further ones.
local function verdicts(rows, L)
	local found, near = {}, nearRows(rows)
	local function say(rank, text, todo) found[#found + 1] = { rank = rank, i = #found, text = text:gsub("%.$", ""), todo = todo } end
	local function part(fn, ...)
		local ok, err = pcall(fn, say, ...)
		if not ok then W.Error("bug report", err) end
	end
	part(function()
		local missing = type(W.MissingParts) == "function" and call(W.MissingParts) or nil
		if type(missing) == "table" and #missing > 0 then
			say(10, ("an update is only half there (%s missing: %s)"):format(many(#missing, "file"), plainWord(missing[1])), "close the game fully and start it again; a /reload is not enough.")
		end
	end)
	part(refusals, rows, L)
	part(netVerdicts, near)
	part(crewVerdicts, L, near)
	part(driverVerdicts, L, near, rows)
	part(guildVerdict, L)
	part(riderVerdicts, L, near)
	part(function()
		-- (a file of saved data that can't be read is no mistake in the code)
		local errs, bad = 0, nil
		for _, e in ipairs(type(W.errorLog) == "table" and W.errorLog or {}) do
			local file, line = tostring(type(e) == "table" and e.text or ""):match("SavedVariables[\\/]([%w_%-]+%.lua):?(%d*)")
			if file then bad = bad or { file, line } else errs = errs + 1 end
		end
		if bad then
			say(bad[1]:find("^Wuber") and 12 or 70, ("the saved data in %s can't be read%s"):format(plainWord(bad[1]), bad[2] ~= "" and " (line " .. bad[2] .. ")" or ""),
				"if you need the old settings and earnings, first copy that file out of the folder SavedVariables. Then type /reload: the game writes it anew.")
		end
		if errs > 0 then say(71, ("%s in Wuber's own code since the last login or /reload (below)"):format(many(errs, "error")), "send this bug report; the mistake is Wuber's. A /reload may help until it is mended.") end
	end)
	if #found == 0 then
		local r = newestFailure(near)
		return { "- no cause found; read the log below" .. (r and (". Newest of what failed: %s, %s: %s"):format(WRONG[r.ev] or (r.ev:gsub("[%.%-]", " ")), since(r), wrongWhy(r)) or "") }
	end
	table.sort(found, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.i < b.i end)
	local out = { "- " .. found[1].text }
	if found[1].todo then out[2] = "Do this: " .. found[1].todo end
	if #found > 1 then out[#out + 1] = "Also:" end
	for i = 2, #found do
		if i > VERDICTS and #found > VERDICTS + 1 then out[#out + 1] = "- and " .. (#found - i + 1) .. " more" break end
		out[#out + 1] = "- " .. found[i].text
	end
	return out
end

---------------------------------------------------------------------------
-- The words of an error: players paste them in public
---------------------------------------------------------------------------

-- text without a folder of this PC, a code, an address or a typed command's words; two words written like a player's name go too, known or
-- not, unless they are a place. The line of Wuber's code stays.
local NAMELIKE = "[%u\195-\244][%w\128-\255']+"
-- a folder of this PC from "from" on: up to its last stroke before a colon, a quote or the line's end, and the word after it (a folder
-- can have spaces in its name)
local function folders(text, from)
	local at, out = 1, {}
	while true do
		local a, b = text:find(from, at)
		if not a then break end
		local rest = text:match("^[^\n:'\"<>|]*", b + 1)
		local far = rest:match("^.*[\\/]") or ""
		out[#out + 1] = text:sub(at, a - 1) .. "<path>"
		at = b + 1 + #far + #rest:match("^%S*", #far + 1)
	end
	return table.concat(out) .. text:sub(at)
end
-- "abcd-1234", "abcd-efgh-ijkl": pieces of one length, four or more letters each, with a digit in them or three of them
local function codeLike(w)
	local size, n
	for piece in w:gmatch("[^%-]+") do
		if #piece < 4 or size and #piece ~= size then return false end
		size, n = #piece, (n or 0) + 1
	end
	return (n or 0) >= 3 or n == 2 and w:find("%d") ~= nil
end
local function bare(text)
	text = text:gsub("%a:[\\/][^\n:]-[Aa]dd[Oo]ns[\\/]", "AddOns/"):gsub("Interface[\\/]AddOns[\\/]", "AddOns/")
	for _, from in ipairs({ "%a:[\\/]", "/[Uu]sers/", "/home/", "WTF[\\/]" }) do text = text:gsub(from .. "[^\n:]-SavedVariables[\\/]", "SavedVariables/") end
	text = folders(folders(folders(text, "%f[%a]%a:[\\/]"), "/[Uu]sers/"), "/home/")
	text = text:gsub("%S*\\%S*", function(w) return w:find("AddOns/", 1, true) and (w:gsub("\\", "/")) or w:find("^%p?Wuber\\") and (w:gsub("\\", "/")) or "<path>" end)
	text = text:gsub("(/[Ww][Uu][Bb][Ee][Rr] %a+) .*", "%1 <words>"):gsub("%a+://%S+", "<link>"):gsub("%S+@%S+%.%a+", "<mail>"):gsub("Player%-%d+%-%x+", "<player>")
	text = text:gsub("%f[%w][%u%d]+%-[%u%d%-]+", function(w) if #w >= 8 and w:find("%u") and (w:find("%d") or w:find("%-.*%-")) then return "<code>" end end)
	text = text:gsub("%f[%w]%w+%-[%w%-]*%w", function(w) if codeLike(w) then return "<code>" end end)
	text = text:gsub("%f[%w]%w+", function(w) if #w >= 16 and select(2, w:gsub("%d", "")) >= 3 then return "<code>" end end)
	text = text:gsub("(['\"`])(%l[%w\128-\255]* %l[%w\128-\255]*)(['\"`])", "%1<name>%3") -- (a player's key)
		:gsub("([Nn]ame%s*[=:]%s*)[%w\128-\255]+ [%w\128-\255]+", "%1<name>")
	return (text:gsub("%f[%w\128-\255](" .. NAMELIKE .. " " .. NAMELIKE .. ")", function(w) return W.LogPlace(w) == "other-place" and "<name>" or nil end))
end

---------------------------------------------------------------------------
-- What is so now
---------------------------------------------------------------------------

local function gameBuild()
	if type(GetBuildInfo) ~= "function" then return "unknown" end
	local ok, version, build, _, iface = pcall(GetBuildInfo)
	if not ok then return "unknown" end
	version, build, iface = W.Plain(version), W.Plain(build), W.Plain(iface)
	local parts = {}
	if version then parts[#parts + 1] = tostring(version) end
	if build then parts[#parts + 1] = "build " .. tostring(build) end
	if iface then parts[#parts + 1] = "interface " .. tostring(iface) end
	return #parts > 0 and table.concat(parts, ", ") or "unknown"
end

local function round2(v)
	v = tonumber(v)
	return v and string.format("%.2f", v) or "unknown"
end

local function screen()
	local u = UIParent
	local own = type(W.db) == "table" and tonumber(W.db.scale) or nil
	local w, h = u and tonumber((call(u.GetWidth, u))), u and tonumber((call(u.GetHeight, u)))
	local shown = type(UI.IsShown) == "function" and call(UI.IsShown) == true
	local F = UI.Fold
	local unfolded = type(F) == "table" and type(F.IsUnfolded) == "function" and call(F.IsUnfolded) == true
	return ("UI scale %s, Wuber window %s, screen %s, Wuber %s and %s, look %s"):format(round2(u and call(u.GetEffectiveScale, u)), own and round2(own) or "auto",
		w and h and math.floor(w + 0.5) .. "x" .. math.floor(h + 0.5) or "unknown", shown and "open" or "closed", unfolded and "wide" or "folded",
		plainWord(type(W.db) == "table" and W.db.theme or "?"))
end

-- "WARLOCK level 60, server 5801, EU-PvP (named), Horde"
local function character()
	local okc, _, file = pcall(function() return UnitClass("player") end)
	local okl, level = pcall(function() return UnitLevel("player") end)
	file, level = okc and W.Plain(file), okl and tonumber(W.Plain(level))
	local ask = rawget(_G, "UnitGUID")
	local guid = type(ask) == "function" and W.Str(call(ask, "player")) or nil
	local fac = type(W.Faction) == "function" and call(W.Faction) or nil
	local rs, from = type(W.Ruleset) == "function" and call(W.Ruleset) or nil, type(W.RulesetSource) == "function" and call(W.RulesetSource) or nil
	local doubt = type(W.RulesetDoubt) == "function" and call(W.RulesetDoubt) or nil
	local kind = word(rs, "^%u%u%-%a+$", nil)
	-- (the game names no server on this client: what the type rests on, or why there is none)
	local how = ({ named = "the game names it", chosen = "picked in Settings", founders = "known for this server", servers = "known for this server", memory = "known from an earlier login" })[from or ""]
		or rs and "a guess, from what other players' Wuber say" or "the game does not name it, and nobody picked it in Settings, Server type"
	return ("%s level %s, server %s, server type %s (%s%s), %s"):format(type(file) == "string" and file:find("^%u+$") and file or "unknown", level and math.floor(level) or "?",
		guid and guid:match("^Player%-(%d+)%-") or "?", kind or "not known", how, doubt and ", but others say " .. word(doubt, "^%u%u%-%a+$", "?") or "",
		fac == "H" and "Horde" or fac == "A" and "Alliance" or "no side known")
end

local ROLES = { driver = "driver", helper = "crew", alert = "alert character" }
local function roleLine(L)
	local role = dr("Role")
	local ch = dr("char")
	local parts = { ROLES[role] or "rider" }
	if role == "driver" or role == "helper" then
		if #L.crew > 1 then parts[#parts + 1] = (dr("IsCaptain") and "captain" or "member") .. " of a crew of " .. #L.crew .. " (I am " .. tostring(L.meToo) .. ")" end
		if dr("Mode") == "raid" then parts[#parts + 1] = "raid summons" end
		local shut = dr("IsOpen") ~= true
		parts[#parts + 1] = shut and "closed" or dr("IsPaused") == true and "open but paused" or dr("AutoPauseReason") and "open but paused by itself" or "open"
		if type(ch) == "table" then
			parts[#parts + 1] = "price " .. money(ch.price)
			local dest = dr("Dest")
			parts[#parts + 1] = "to " .. plainWord(W.LogPlace(dest) or "?")
		end
		if role == "driver" then parts[#parts + 1] = "shards " .. plainWord(dr("Shards") or "?") end
	end
	local Eats = type(W.Eats) == "table" and W.Eats or {}
	if type(Eats.Delivering) == "function" and call(Eats.Delivering) == true then
		local why = type(Eats.PauseReason) == "function" and call(Eats.PauseReason) or nil
		parts[#parts + 1] = "delivering for Wuber Eats" .. (why and ", paused: " .. plainWord(why) or "")
	end
	local provider = type(W.Provider) == "function" and call(W.Provider)
	if provider then parts[#parts + 1] = "another addon drives" end
	parts[#parts + 1] = W.InGroup() and "in a group of " .. tostring(W.Num(type(GetNumGroupMembers) == "function" and call(GetNumGroupMembers)) or "?") or "in no group"
	if W.InCombat() then parts[#parts + 1] = "in a fight" end
	if W.InInstance() then parts[#parts + 1] = "in an instance" end
	return table.concat(parts, ", ")
end

local function crewLine(k, L)
	local DR = drive()
	local peer, app = type(DR.peers) == "table" and DR.peers[k], type(DR.apps) == "table" and DR.apps[k]
	local m = dr("CrewEntry", k)
	local parts = { k == dr("CaptainKey") and "captain" or type(m) == "table" and m.role == "lock" and "Warlock" or "clicker" }
	if type(m) == "table" and m.app == false then parts[#parts + 1] = "added without Wuber"
	elseif peer then
		parts[#parts + 1] = dr("NotLinked", k) == true and "NOT linked (their window says so)" or call(W.IsBlocked, "comm") and "heard here, but this window's crew messages are off" or "linked"
		parts[#parts + 1] = "Wuber " .. plainWord(peer.version or "?")
		parts[#parts + 1] = word(peer.class, "^%u+$", "?")
		if (tonumber(peer.shards) or -1) >= 0 then parts[#parts + 1] = peer.shards .. " shards" end
		if peer.place then parts[#parts + 1] = "at " .. plainWord(W.LogPlace(peer.place) or "?") end
		parts[#parts + 1] = "heard " .. ago(clock() - (tonumber(peer.at) or 0))
	elseif type(DR.units) == "table" and DR.units[k] then
		parts[#parts + 1] = "NOT linked"
		if app then parts[#parts + 1] = "has Wuber " .. plainWord(app.version or "?") .. ", heard " .. ago(clock() - (tonumber(app.at) or 0)) end
	end
	parts[#parts + 1] = type(DR.units) == "table" and DR.units[k] and "in my group" or "not in my group"
	return L.name(k, "crew") .. ": " .. table.concat(parts, ", ")
end

local RIDES = { requesting = "asked for, no answer yet from", cancelled = "cancelled, with", ingroup = "in the group of", invited = "invited by", summoning = "being summoned by", declined = "not taken by", done = "done with" }
local STATES = { lead = "asked in chat", queued = "waits for an invite", invited = "invited", joined = "in the group", summoning = "is being summoned", waiting = "has the summon", arrived = "arrived" }
-- ", paid 1g before they left (2 min ago)": gold of a ride they broke off, while Drive.Queue still remembers it (half an hour)
local function paidBefore(e)
	local age = type(e) == "table" and W.Num(e.at) and stamp() - e.at
	return age and age <= 1800 and (", paid %s before they left (%s)"):format(money(tonumber(e.paid) or 0), ago(age)) or ""
end
local function rideLines(add, L, near)
	local r = W.ride
	if type(r) == "table" and r.driverKey then
		-- (a name the game does not know said nothing: neither declined nor closed)
		local ghost = bouncedKeys(near)[r.driverKey] and r.state == "declined"
		add(("My ride: %s %s, %s, changed %s%s"):format(ghost and "did not reach" or r.state == "cancelled" and not r.reason and "cancelled by you, with" or RIDES[r.state] or plainWord(W.Plain(r.state) or "?") .. " with",
			L.name(r.driverKey, "driver") .. (ghost and " (nobody of that name was online here then)" or ""), money(r.price),
			ago(clock() - (tonumber(r.changed) or clock())), r.reason and not ghost and ", reason " .. spoken(r.reason) or ""))
	end
	local list, out, t = dr("Sorted"), {}, clock()
	local early = type(drive().db) == "table" and type(drive().db.paidEarly) == "table" and drive().db.paidEarly or {}
	for i, c in ipairs(type(list) == "table" and list or {}) do
		if i > 8 then out[#out + 1] = (#list - 8) .. " more" break end
		local due = tonumber(dr("Due", c)) or 0
		out[#out + 1] = ("%s: %s%s%s"):format(L.name(c.key, "rider"), STATES[c.state] or plainWord(c.state or "?"), tonumber(c.at) and " (" .. span(t - c.at) .. ")" or "",
			(c.gifted and ", free" or due > 0 and ", owes " .. money(due) or "") .. paidBefore(early[c.key]))
	end
	if #out > 0 then add("My riders: " .. table.concat(out, "; ")) end
	local offers = {}
	for k, o in pairs(type(drive().offers) == "table" and drive().offers or {}) do
		if type(o) == "table" and o.state == "waiting" then offers[#offers + 1] = L.name(k, "crew") .. " asked " .. ago(t - (tonumber(o.at) or t)) end
	end
	for k, o in pairs(type(drive().pendingOffers) == "table" and drive().pendingOffers or {}) do
		if type(o) == "table" then offers[#offers + 1] = L.name(k, "crew") .. " asks me, " .. ago(t - (tonumber(o.at) or t)) end
	end
	table.sort(offers)
	if #offers > 0 then add("Crew offers open: " .. table.concat(offers, ", ")) end
end

-- "Undercity 4, Ratchet 1": how many of each, the most first
local function counted(by, max)
	local out = {}
	for i, k in ipairs(sortedKeys(by, function(a, b) if by[a] ~= by[b] then return by[a] > by[b] end return a < b end)) do
		if i > max then out[#out + 1] = "and others" break end
		out[i] = k .. " " .. by[k]
	end
	return table.concat(out, ", ")
end
local function driversLine(near)
	local n = { open = 0, busy = 0, paused = 0 }
	local all, told, towns, types = 0, 0, {}, {}
	for _, d in pairs(type(W.drivers) == "table" and W.drivers or {}) do
		all = all + 1
		if d.told then told = told + 1 end
		if n[d.state] then n[d.state] = n[d.state] + 1 end
		local town = d.state == "open" and W.LogPlace(d.dest)
		if town then towns[town] = (towns[town] or 0) + 1 end
		local kind = word(d.saidType, "^%u%u%-%a+$", nil)
		if kind then types[kind] = (types[kind] or 0) + 1 end
	end
	local _, out = tallied(near, "driver.left-out")
	if all == 0 and out == "" and dr("Role") == "driver" then return nil end -- (a driver looks for nobody)
	return ("Drivers on my list: %d (open %d, busy %d, paused %d; told of by others %d)%s%s%s"):format(all, n.open, n.busy, n.paused, told,
		next(towns) and "; the open ones go to: " .. counted(towns, 6) or "", next(types) and "; their server types: " .. counted(types, 4) or "", out ~= "" and "; left out in the last 2 hours: " .. out or "")
end

local function listsLine(L)
	local d = drive().db
	local function count(t)
		local n, who = 0, {}
		for k in pairs(type(t) == "table" and t or {}) do
			n = n + 1
			if L.of[k] and L.of[k]:find("^crew") then who[#who + 1] = L.of[k] end
		end
		table.sort(who)
		return n, #who > 0 and " (" .. table.concat(who, " ") .. " of my own CREW)" or ""
	end
	local nb, b = count(type(d) == "table" and d.blocklist)
	local nh, h = count(type(W.db) == "table" and W.db.hidden)
	if nb + nh == 0 then return nil end
	return ("On my blocked list: %s%s; on my hidden list: %s%s"):format(many(nb, "player"), b, many(nh, "player"), h)
end

-- the game's guild list: only where guild rides are on the house
local function guildLine()
	if dr("GuildHouseOn") ~= true then return nil end
	local n = guildList()
	return "Guild list: " .. (not n and "this character is in no guild" or n > 0 and "loaded, " .. many(n, "player") or "the game has not given it yet")
end

local function messagesLine()
	local net = type(W.net) == "table" and W.net or {}
	local sent, failed = 0, 0
	for _, m in pairs(type(net.minutes) == "table" and net.minutes or {}) do
		for _, c in pairs(type(m.s) == "table" and m.s or {}) do sent = sent + c end
	end
	for _, row in pairs(type(net.results) == "table" and net.results or {}) do
		for code, c in pairs(row) do if tostring(code) ~= "0" and tostring(code) ~= "11" then failed = failed + c end end
	end
	local last = 0
	for m in pairs(type(net.minutes) == "table" and net.minutes or {}) do last = math.max(last, m) end
	local comm = type(drive().comm) == "table" and drive().comm or {}
	return ("Messages since login: %d sent, %d the game did not take, %d to players who were offline or on another server, %d given up unsent; to the crew: %s sent, %s not sent"):format(sent, failed,
		bounced(net, 0, last), tonumber(net.dropped) or 0, plainWord(tonumber(comm.sent) or 0), plainWord(tonumber(comm.failed) or 0))
end

-- What did not go through lately, the most often first: where to look when no verdict fits
local function wrongLine(near)
	local by = {}
	for _, r in ipairs(near) do
		local what = WRONG[r.ev]
		if what then
			what = what .. ": " .. wrongWhy(r)
			by[what] = (by[what] or 0) + r.n
		end
	end
	local out = {}
	for i, what in ipairs(sortedKeys(by, function(a, b) if by[a] ~= by[b] then return by[a] > by[b] end return a < b end)) do
		if i > 6 then out[#out + 1] = "and others" break end
		out[i] = what .. " " .. by[what] .. "x"
	end
	return #out > 0 and "Did not go through in the last 2 hours: " .. table.concat(out, "; ") or nil
end

-- The way into the channel since the last login or /reload, as it went, in one line: "+3 s asked for WuberRideH, +3 s WuberRideH:
-- NOT_ALLOWED_IN_CHANNEL (2x in 11 s), +14 s asked for WuberLiftH, +14 s WuberLiftH let in, +15 s my own message came back on WuberLiftH".
local STORY_MAX = 12
local function channelStory(rows)
	local C, list, t0 = W.Mod("Net.Channels"), {}, nil
	-- (the names asked for; the walk's other joins, which hold places free, are told only when the game refuses one)
	local asked = {}
	for _, r in ipairs(rows) do if r.ev == "channel.join" and type(r.val) == "string" then asked[r.val:lower()] = true end end
	for _, r in ipairs(rows) do -- (the newest first)
		if r.char == W.myKey then
			if r.ev == "game.start" and r.why ~= "loading-screen" then t0 = r.at break end
			local aside = (r.ev == "channel.echo" or r.ev == "channel.leave" or r.ev == "channel.notice" and r.why == "let-in") and not asked[tostring(r.val):lower()]
			local what = not aside and (r.ev == "channel.join" and "asked for " .. properName(r.val) or r.ev == "channel.echo" and "my own message came back on " .. properName(r.val)
				or r.ev == "channel.notice" and properName(r.val) .. (r.why == "let-in" and " let in" or ": " .. plainWord(r.why))
				or r.ev == "channel.leave" and "left " .. properName(r.val) .. " (" .. spoken(r.why) .. ")" or r.ev == "window.open" and "window open") or nil
			if what then list[#list + 1] = { at = r.at, i = -#list, text = what .. (r.n > 1 and (" (%dx in %s)"):format(r.n, span(r.span)) or "") } end
		end
	end
	if not t0 then return "Channel since login: the log does not reach back that far" end
	local first = type(W.net) == "table" and W.Num(W.net.firstDriverAt)
	if first then list[#list + 1] = { at = stamp() - math.floor(clock() - first), i = 1, text = "first driver" } end
	table.sort(list, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.i < b.i end)
	local out = {}
	for i, e in ipairs(list) do
		if i > STORY_MAX then out[#out + 1] = (#list - STORY_MAX) .. " more" break end
		out[i] = ("+%d s %s"):format(math.max(0, e.at - t0), e.text)
	end
	-- the refusals Wuber remembers for the next login (this world's)
	local db = type(W.db) == "table" and type(W.db.chanCycle) == "table" and W.db.chanCycle.worlds
	local world = type(C.world) == "function" and call(C.world)
	local mine = type(db) == "table" and world and type(db[world]) == "table" and db[world].refused
	for _, n in ipairs(sortedKeys(type(mine) == "table" and mine or {})) do
		local at = W.Num(mine[n])
		out[#out + 1] = ("remembered: %s refused%s"):format(properName(n), at and " " .. ago(stamp() - at) or "")
	end
	return "Channel since login: " .. (#out > 0 and table.concat(out, ", ") or "nothing asked for")
end

-- The channel it speaks and listens on now, and what is known of each of its names since the login
local function channelLine()
	local by, list = channelFacts()
	local here = inChannel()
	local cur = here and by[tostring(W.CHANNEL):lower()]
	local parts = {}
	for i, f in ipairs(list) do
		local bad = {}
		for _, k in ipairs({ { "refused", "refused it" }, { "kick", "kicked somebody" }, { "ban", "banned somebody" }, { "password", "asked for a password" } }) do if f[k[1]] > 0 then bad[#bad + 1] = k[2] .. " " .. f[k[1]] .. "x" end end
		if #parts < 6 and (f.allSent > 0 or f.heardAgo or #bad > 0) then
			parts[#parts + 1] = ("%s: %s, %s%s"):format(properName(f.name), f.allSent > 0 and ("%d of %d own messages came back"):format(f.allBack, f.allSent) or "nothing sent there",
				f.heardAgo and ("others heard %s (%s)"):format(ago(f.heardAgo), many(f.people, "person", "people")) or "nobody else heard", #bad > 0 and ", the game " .. table.concat(bad, ", ") or "")
		end
	end
	return "Channel: " .. (here and "in " .. plainWord(W.CHANNEL) .. (cur and type(cur.inside) == "number" and " since " .. span(cur.inside) or "") or wantsChannel() and "NOT in it" or "in none, it needs none while Wuber is not in use")
		.. (#parts > 0 and "; since login: " .. table.concat(parts, "; ") or "")
end

-- (Polestar 20) the settings that differ from their defaults, key=value, and the other loaded addons' folder names.
-- Only booleans and numbers (and the effects level and "advanced") are listed: tables, names, places and every other
-- text (service, destination, crew, captain, caster, badge) are left out, so nothing personal reaches the report.
local SAY_NIL = { advanced = true, scale = true }
local SAY_TEXT = { fx = true }
local SKIP = { minimapAngle = true, advertAt = true, drive = true, wizard = true } -- (drive, wizard: the role's line says it)
local COPPER = { price = true, scrollHopFee = true, target = true }
local SETTINGS = { guildHouse = "guild-rides-on-the-house" } -- (a name the settings page does not explain)

local function changed(db, defaults, out, prefix)
	if type(db) ~= "table" or type(defaults) ~= "table" then return end
	local keys = {}
	for k in pairs(defaults) do keys[#keys + 1] = k end
	for k in pairs(SAY_NIL) do if defaults == W.DEFAULTS and defaults[k] == nil then keys[#keys + 1] = k end end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local v, d = db[k], defaults[k]
		local t = type(v)
		local kind = t == "boolean" or t == "number" or (t == "string" and SAY_TEXT[k])
		if kind and not SKIP[k] and v ~= d and (d ~= nil or SAY_NIL[k]) then
			out[#out + 1] = (prefix or "") .. (SETTINGS[k] or k) .. "=" .. (COPPER[k] and money(v) or plainWord(v))
		end
	end
end

local function settingsLine()
	local out = {}
	pcall(changed, W.db, W.DEFAULTS, out)
	local ok, c = pcall(W.Char)
	if ok then pcall(changed, c, W.CHAR_DEFAULTS, out) end
	local D = drive()
	if type(D.OPT_DEFAULTS) == "table" then pcall(changed, dr("opts"), D.OPT_DEFAULTS, out, "drive.") end
	if type(D.OPT_LATE) == "table" then pcall(changed, dr("opts"), D.OPT_LATE, out, "drive.") end
	return "Settings that differ: " .. (#out > 0 and table.concat(out, " ") or "none")
end

-- other addons that touch what Wuber touches: invites, summons, trades, the group finder's channel, whispers, nameplates
local CLASH = { RitualRides = true, Leatrix_Plus = true, Daylight = true, DaylightUI = true, EasyInvite = true, AutoAccept = true, AutoInvite = true,
	RaidSummon = true, RSummon = true, Prat = true, ["Prat-3.0"] = true, Chatter = true, WIM = true, ElvUI = true, TidyPlates = true, Plater = true, Kui_Nameplates = true,
	BadBoy = true, GlobalIgnoreList = true, TradeSkillMaster = true, BetterFriendlist = true }

local function addonNames()
	local C = type(C_AddOns) == "table" and C_AddOns or nil
	local num = C and C.GetNumAddOns
	local info = C and C.GetAddOnInfo
	local loaded = C and C.IsAddOnLoaded or IsAddOnLoaded
	if type(num) ~= "function" or type(info) ~= "function" or type(loaded) ~= "function" then return nil end
	local okn, n = pcall(num)
	if not okn or type(tonumber(n)) ~= "number" then return nil end
	local names = {}
	for i = 1, okn and tonumber(n) or 0 do
		local oki, name = pcall(info, i)
		local okl, on = pcall(loaded, oki and name or i)
		if oki and okl and type(name) == "string" and on and name ~= "Wuber" and not name:find("^Blizzard_") then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	return names
end

-- The game's own windows and other addons' that hold cards back or lie over ours (UI.NpcWindowUp and the like ask the same)
local WINDOWS = { "TradeFrame", "MailFrame", "MerchantFrame", "GossipFrame", "QuestFrame", "TaxiFrame", "FlightMapFrame", "WorldMapFrame", "GameMenuFrame",
	"SettingsPanel", "AuctionHouseFrame", "BankFrame", "LFGListInviteDialog", "StaticPopup1", "StaticPopup2", "CinematicFrame", "PlayerSpellsFrame" }
local function windowsUp()
	local out = {}
	for _, n in ipairs(WINDOWS) do
		local f = rawget(_G, n)
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then
			local which = n:find("^StaticPopup") and W.Str(f.which) or nil -- (the game's own word for the question)
			out[#out + 1] = n .. (which and ":" .. word(which, "^[%u%d_]+$", "?") or "")
		end
	end
	return out
end

local function errorLines(add, scrub)
	local errs = type(W.errorLog) == "table" and W.errorLog or {}
	for i = #errs, math.max(1, #errs - 2), -1 do
		local e = errs[i]
		add(("Error %s%s: %s: %s"):format(ago(clock() - (tonumber(e.at) or clock())), (e.n or 1) > 1 and " (x" .. e.n .. ")" or "", scrub(e.where), scrub(e.text)))
	end
end

-- The calls the game stopped in this session, and Wuber's calls just before them (Core.Runtime: W.blockedAt, W.crumbs): each with its line of code
local function refusedLines(add, scrub)
	local function list(t, name)
		local out = {}
		for i = #t, math.max(1, #t - 4), -1 do
			local e = t[i]
			out[#out + 1] = scrub(e[name]) .. " from " .. scrub(e.where or "unknown") .. (e.guess and " (a guess: the last Wuber call before it)" or "")
				.. ((e.n or 1) > 1 and " x" .. e.n or "") .. " " .. ago(clock() - (tonumber(e.at) or clock()))
		end
		return table.concat(out, "; ")
	end
	local blocked, crumbs = type(W.blockedAt) == "table" and W.blockedAt or {}, type(W.crumbs) == "table" and W.crumbs or {}
	if #blocked == 0 then return end
	add("Stopped by the game: " .. list(blocked, "func"))
	add("Wuber's calls it may refuse: " .. (#crumbs > 0 and list(crumbs, "tag") or "none recorded"))
end

-- What is kept on this PC and has words of the chat in it: how much there is, never the words
local function keptLine()
	local out = {}
	for _, k in ipairs({ { "OopsLog", "wrong invites" }, { "FalseLeadLog", "false leads" }, { "UnsureLog", "unsure requests" } }) do
		local l = dr(k[1], 99)
		if type(l) == "table" and #l > 0 then out[#out + 1] = #l .. " " .. k[2] end
	end
	return #out > 0 and "Kept on this PC, not in here (words of the chat): " .. table.concat(out, ", ") or nil
end

-- The old summoning addon's word is never said in full, whatever an event or an error is called; the clubs' event is called by its short name.
function noOldWord(text)
	if text == "COMMUNITY" then return "CLUBS" end
	return text:find("^[Rr][Ii][Tt][Uu][Aa][Ll]$") and "SUMMON PORTAL" or (text:gsub("[Rr][Ii][Tt][Uu][Aa][Ll]", "SUMMON_PORTAL"))
end

-- Wuber's inner events, the newest first: names only
local function innerLine()
	local evs, out = type(W.eventLog) == "table" and W.eventLog or {}, {}
	for i = #evs, math.max(1, #evs - 19), -1 do
		local e = evs[i]
		out[#out + 1] = plainWord(noOldWord(tostring(e.name or ""))) .. ((e.n or 1) > 1 and " (x" .. e.n .. ")" or "") .. " " .. span(clock() - (tonumber(e.at) or clock()))
	end
	return #out > 0 and "Inner events: " .. table.concat(out, ", ") or nil
end

---------------------------------------------------------------------------
-- The whole text
---------------------------------------------------------------------------

local function utc(at, how) return type(date) == "function" and tostring(date(how or "!%H:%M:%S", at)) or tostring(at) end

-- What a message is called whose kind the log has as a letter
local KINDS = { D = "i-am-open", X = "i-am-closed", Q = "who-drives", K = "names-of-drivers", M = "list-of-drivers", Z = "list-of-drivers", I = "list-of-drivers", E = "food", B = "booked-elsewhere",
	F = "flight-prices", U = "channel-walk" }
-- the same for the crew's own messages (Drive.Team's head)
local CREW = { HI = "hello", CFG = "settings", PAU = "pause", SVC = "service", TPL = "texts", ASK = "rider-asks", ADD = "rider-added", DROP = "rider-off-the-list", GR = "greeting", THX = "thanks", HELP = "help",
	CAST = "summon-began", END = "summon-over", PAID = "rider-paid", BACK = "gold-back", ST = "ride-state", TURN = "whose-turn", BLK = "blocked", UBL = "unblocked", HRD = "heard-in-chat", CU = "portal-is-up", STAY = "stays",
	CRW = "crew-list", TO = "crew-offer", TY = "crew-yes", TN = "crew-no", TL = "crew-left" }
-- Net.Channels' own words for a name that did not work
local WALK = { noecho = "my-message-did-not-come-back", silent = "my-messages-do-not-come-back", refused = "the-game-refuses-me-there", nojoin = "the-game-does-not-let-me-in", lost = "the-game-took-no-message-there",
	lock = "somebody-locked-it", locked = "somebody-locked-it", closed = "wuber-closed" }
-- The rows of Net.FindLog on the walk from name to name: a new event word, and what its text holds: the name, why, another name
local ROW = {
	["channel.joined"] = { "channel.my-number-for-it" }, ["channel.suspect"] = { "channel.in-doubt" }, ["channel.control"] = { "channel.tests-another-name", "in-place-of" },
	["channel.look"] = { "channel.tries-an-earlier-name", "while-on" }, ["channel.well"] = { "channel.works-after-all" }, ["channel.outage"] = { "channel.no-name-works-now-so-it-waits" },
	["channel.killed"] = { "channel.given-up" }, ["channel.skipped"] = { "channel.passed-over" }, ["channel.silent"] = { "channel.gone-silent" }, ["channel.noroom"] = { "channel.no-place-free-for" },
	["channel.none"] = { "channel.no-name-left-for-a-while" }, ["channel.barred"] = { "channel.takes-nothing" }, ["channel.locked"] = { "channel.locked" }, ["channel.paused"] = { "channel.rests-for-seconds" },
}
local function walkWords(r)
	local w = ROW[r.ev]
	local a, b, rest = r.why:match("^(%S*) ?(%S*) ?(.*)$")
	if w[2] then return w[1], properName(b) .. " " .. w[2] .. " " .. properName(a) end
	local name = a:lower():find("^wuber") and properName(a) or WALK[a] or plainWord(a)
	return w[1], name .. (b ~= "" and " " .. (WALK[b] or plainWord(b)) or "") .. (rest ~= "" and " " .. plainWord(rest) or "")
end
-- A number in a row: copper is gold here, seconds and heads say what they are
local GOLD = { price = true, pay = true, mypay = true, trade = true, ride = true, myride = true, settings = true, ask = true, ["riders-see"] = true }
local GOLD_EV = { ["driver.now"] = true, ["driver.left-out"] = true, ["drive.open"] = true }
local HEADS = { ["drive.waits"] = "%s-of-the-crew-in-the-group", ["drive.open-refused"] = "%s-of-the-crew-in-the-group", ["crew.list"] = "%s-in-the-crew", ["raid.failed"] = "%s-fails",
	["card.opened"] = "after-%s-s", ["card.given-up"] = "after-%s-s", ["driver.off"] = "after-%s-s", ["driver.heard-again"] = "after-%s-s", ["game.start"] = "took-%s-s" }
local function plainVal(r, area)
	local n = W.Num(r.val)
	if n and (GOLD[area] or GOLD_EV[r.ev]) then return money(n) end
	if n and HEADS[r.ev] then return HEADS[r.ev]:format(n) end
	local v = plainWord(r.val)
	if (area == "crew" or area == "offer" or area == "settings") and CREW[v] then return CREW[v] end
	if r.ev:find("^refused%.") then return (v:gsub("^not%-ours%-to%-tell", "the-game-did-not-say-what-it-refused")) end
	if v:lower():find("^wuber%a+$") then return properName(v) end
	local kind, on = v:match("^kind%-(%u)(.*)$")
	if kind then v = (KINDS[kind] or "kind-" .. kind) .. on end
	return SAYS[v] or (v:gsub("%-on%-(wuber%a+)$", function(name) return "-on-" .. properName(name) end))
end

-- "23:11:05 invite.held paused rider1 3 x12 (40 s)"
local function rowText(r, L, scrub)
	local area = r.ev:match("^([^%.]+)")
	local kind = KIND[area]
	if area == "eats" and (r.ev:find("mage", 1, true) or r.val == "i-buy" or r.why == "by-the-mage" or r.why == "to-the-mage" or r.ev == "eats.invite-not-taken") then kind = "mage" end
	local parts = { utc(r.at + r.span), plainWord(r.ev) }
	local free = area == "error" or area == "call" or area == "refused" -- (the game's own words)
	if ROW[r.ev] and r.val == "" then parts[2], parts[3] = walkWords(r)
	elseif r.ev == "setting.changed" then parts[3] = SETTINGS[r.why] or plainWord(r.why)
	elseif r.why:find("^game%-code%-") then parts[3] = plainWord(codeName(r.why:match("%d+$")):gsub("[':]", ""):gsub(" ", "-"))
	elseif r.why ~= "" then parts[3] = free and not SAYS[r.why] and scrub(r.why) or plainWhy(r.why, r.ev) end
	if parts[3] == "" then parts[3] = nil end
	if r.who ~= "" then parts[#parts + 1] = L.name(r.who, kind) end
	if r.val ~= "" then
		local at = type(r.val) == "string" and r.val:match("^@(.+)$")
		local k = type(r.val) == "string" and not at and W.Key(r.val) -- (a caller that put a name here: a label all the same)
		if at then parts[#parts + 1] = "by " .. L.name(at, "crew")
		elseif k and L.of[k] then parts[#parts + 1] = L.of[k]
		else parts[#parts + 1] = area ~= "refused" and free and scrub(r.val) or area == "refused" and scrub(plainVal(r, area) ~= "?" and plainVal(r, area) or r.val) or plainVal(r, area) end
	end
	if r.n > 1 then parts[#parts + 1] = "x" .. r.n .. (r.span > 0 and " (" .. span(r.span) .. ")" or "") end
	return table.concat(parts, " ")
end

-- what the letters in the figures stand for
local LETTERS = "letters: D driver open, X driver closed, Q who drives, K names of drivers, M Z I lists of drivers, R ride asked, A yes, N no, C cancel, S ride step, P place in line, G portal clicks,"
	.. " Y summon taken, L landed, T rating, V no summon here, J scroll, W want to go, E O food, B booked elsewhere, F flight prices"

local function build()
	local out = {}
	local function add(text) out[#out + 1] = text end
	-- the words of an error: no codes, one line, letters of the code only, and no name Wuber holds
	local L = newLabels()
	local okR, rows = pcall(allRows)
	local noRows = not okR and tostring(rows) or nil
	if noRows then rows = {} end
	local function known(key)
		local list, riders = W.drivers, drive().customers
		return L.name(key, type(list) == "table" and list[key] and "driver" or type(riders) == "table" and riders[key] and "rider" or nil)
	end
	local names = W.NameScrubber(nil, type(W.db) == "table" and type(W.db.log) == "table" and W.db.log.chars or nil, known)
	-- (the players of the log's own rows: by their whole name only, or a rider called Drive would take the word out of every file's name)
	local logged = {}
	for _, r in ipairs(rows) do if r.who:find(" ", 1, true) then logged[r.who] = true end end
	local function whole(text)
		local out, at = {}, 1
		while true do
			local s, a, m, b, e = text:match("()([%w\128-\255']+)[ %-]()([%w\128-\255']+)()", at)
			if not s then break end
			local k = W.Key(a .. " " .. b)
			if k and logged[k] then
				out[#out + 1] = text:sub(at, s - 1) .. known(k)
				at = e + #(text:match("^%-%u[%w\128-\255']*", e) or "") -- (its realm goes with it)
			else
				out[#out + 1] = text:sub(at, m - 1)
				at = m
			end
		end
		return table.concat(out) .. text:sub(at)
	end
	local function scrub(v)
		local text = names((whole(W.NoCodes(tostring(v or ""))):gsub("[%c]+", " "))) -- (one value: a second one would keep Name-Realm)
		text = noOldWord(bare(text):gsub("[\128-\255]+", "?"))
		return #text > 200 and text:sub(1, 197) .. "..." or text
	end
	local near = nearRows(rows)

	add("Wuber bug report")
	add("Wuber " .. tostring(W.VERSION or "?"))
	add("Verdict:")
	for _, line in ipairs(verdicts(rows, L)) do add(line) end
	add("")
	local function part(fn, ...)
		local ok, text = pcall(fn, ...)
		if ok and type(text) == "string" then add(text)
		elseif not ok then add("(a line could not be made: " .. scrub(text) .. ")") end
	end
	part(function() return "Role: " .. roleLine(L) end)
	part(rideLines, add, L, near)
	for i, k in ipairs(L.crew) do
		if k ~= W.myKey and i <= 9 then part(crewLine, k, L) end
	end
	part(messagesLine)
	part(channelLine)
	part(channelStory, rows)
	part(wrongLine, near)
	part(driversLine, near)
	part(listsLine, L)
	part(guildLine)
	part(errorLines, add, scrub)
	part(refusedLines, add, scrub)
	part(function() return "Me: " .. character() end)
	part(function() return ("Game: %s, %s; made %s UTC"):format(gameBuild(), plainWord(type(GetLocale) == "function" and call(GetLocale) or "?"), utc(stamp(), "!%Y-%m-%d %H:%M:%S")) end)
	part(function()
		local up = windowsUp()
		return #up > 0 and "Windows open: " .. table.concat(up, " ") or nil
	end)
	part(settingsLine)
	part(keptLine)
	local others = addonNames()
	part(function()
		if not others then return "Other addons: unknown" end
		local clash = {}
		for _, n in ipairs(others) do if CLASH[n] or n:find("[Ii]nvite") or n:find("[Ss]ummon") then clash[#clash + 1] = n end end
		return ("Other addons: %d loaded (names at the end); may get in the way: %s"):format(#others, #clash > 0 and table.concat(clash, " ") or "none")
	end)

	-- what comes after the log is made first: the log takes the room that is left
	local tail = {}
	local okS, seen = pcall(screen)
	if okS then tail[#tail + 1] = "\nScreen: " .. seen end
	if others and #others > 0 then tail[#tail + 1] = "\nOther addons: " .. table.concat(others, ", ") end
	local okN, net = pcall(Mod.netReport, true)
	-- (for the developer's reader: tools/netreport-read.lua)
	tail[#tail + 1] = "\nNetwork figures:\n" .. (okN and net and net .. "\n" .. LETTERS or "none yet")
	local perfOn = type(W.Perf) == "table" and type(W.Perf.IsOn) == "function" and call(W.Perf.IsOn) == true
	local perf = perfOn and type(W.Perf.Report) == "function" and call(W.Perf.Report) or nil
	if type(perf) == "string" and perf ~= "" then tail[#tail + 1] = "\n" .. scrub(perf):sub(1, 4000) end
	local okE, inner = pcall(innerLine)
	if okE and inner then tail[#tail + 1] = "\n" .. inner end
	tail = table.concat(tail, "\n")

	add("")
	add("Log (UTC, newest first: what, why, who, value, xTimes):")
	local size = #tail + 200
	for _, l in ipairs(out) do size = size + #l + 1 end
	local day, char, left = utc(stamp(), "!%Y-%m-%d"), W.myKey, 0
	for i, r in ipairs(rows) do
		local d = utc(r.at + r.span, "!%Y-%m-%d")
		local okT, text = pcall(rowText, r, L, scrub)
		if not okT then text = utc(r.at + r.span) .. " (a row that can't be read)" end
		if r.char ~= char then
			char = r.char
			text = "-- " .. (L.name(char) == "me" and "this character" or "my other character " .. L.name(char)) .. " --\n" .. text
		end
		if d ~= day then day, text = d, "-- " .. d .. " --\n" .. text end
		size = size + #text + 1
		if size > Mod.TEXT_MAX then left = #rows - i + 1 break end
		add(text)
	end
	if noRows then add("(the log could not be read: " .. scrub(noRows) .. ")") elseif #rows == 0 then add("(empty)") end
	if left > 0 then add("(" .. left .. " older lines left out)") end
	return table.concat(out, "\n") .. "\n" .. tail
end

-- The text; when making it fails, its head with the reason: the player still has something to send.
function Mod.text()
	local ok, text = pcall(build)
	if ok then return text end
	W.Error("bug report", text)
	local okS, why = pcall(function() return bare(W.ScrubNames(tostring(text))) end)
	return "Wuber bug report\nWuber " .. tostring(W.VERSION or "?") .. "\nVerdict:\n- the report itself could not be made (" .. (okS and why or "nor can the reason be shown") .. ")\n"
end
