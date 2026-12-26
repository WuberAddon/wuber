-- Module: UI.Bug
-- Purpose: /wuber bug (and "Report a bug" in Settings and Help): a full-height sheet over the phone (T.Sheet; the
--   window opens first when it is closed) with a ready-made bug
--   report in a copy box (version, game build, UI scale, folded, role, class and level, open or closed, the last 10 errors
--   and the last 20 events, the settings that differ from their defaults, and the other loaded addons) and a box for what happened. Other players' names become "player 1",
--   "player 2"; nothing from chat; the report is cut to a cap (CAP) in a fixed order (CUT_ORDER) and ends with a line saying what was cut; nothing is ever sent: the player copies it to CurseForge.
-- API: UI.Bug, UI.Bug.Open, UI.Bug.Close, UI.Bug.Shown, UI.Bug.Report, UI.Bug.MakeNameScrubber, UI.Bug.ScrubNames, UI.Bug.ImproveReport, UI.Bug.OpenImprove, UI.Bug.CloseImprove, UI.Bug.ImproveShown, UI.Bug.NetReport, UI.Bug.OpenNetReport, UI.Bug.CloseNetReport, UI.Bug.NetReportShown, UI.Bug.OpenFeedback, UI.Bug.CloseFeedback, UI.Bug.FeedbackShown
-- Internals: names, anonymise, ago, line, shownName, charCount, assemble, build, frame
-- Uses: UI.Kit
-- Later: UI.Fold (IsUnfolded), UI.Window (UI.IsShown), Drive.Core (DR.Role), Drive.Button (DR.Button.Docked), Drive.Careful (DR.OopsLog, DR.FalseLeadLog, DR.FalseLeadNames, DR.UnsureLog), Net.Beacons (W.DriverBeacon)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/bug_test.lua
-- From: new in Wuber 2.3.2
--
-- The logs are Core.Runtime's W.errorLog ({ at, where, text, n }) and W.blockedAt ({ at, func, where, n, guess }: the last 5 blocked actions and the Wuber file:line under the call; guess = taken from the last breadcrumb) and W.crumbs ({ at, tag, where, n }: the last 5 Wuber calls the game may refuse) and W.eventLog ({ at, name, n }:
-- W.Fire names only, never their values); the report shows RITUAL as SUMMON PORTAL and COMMUNITY as CLUBS (shownName). W.debugLog is not used (it holds advert texts).
-- UI.Bug.Report(note) -> the report text (note: what happened, as typed). UI.Bug.frame: the window
-- (a T.Sheet: f.note, f.copy: T.Field; f.select: the main button, f.close: the x; f.holder: the frame WuberBug it sits in), built on the first open.

local _, W = ...
local Mod = W.Module("UI.Bug", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local safeScript = KitMod.safeScript
local T = W.Theme
local Try = T.Try
local UI = W.UI

local Bug = {}
UI.Bug = Bug

local HOW = W.LWords(function() return {
	how = W.L["Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page. Nothing is sent; players' names are left out."],
	oops = W.L["Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page. Nothing is sent; players' names are left out. It includes the chat lines you marked as wrong invites, with names removed."],
} end)
local IMPROVE = W.LWords(function() return {
	rowTitle = W.L["Requests Wuber was unsure about"],
	rowHow = W.L["Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>."],
	rowClear = W.L["Type /wuber improve clear to empty this list."],
	rowEmpty = W.L["No unsure requests recorded yet."],
} end)
local NET = W.LWords(function() return {
	rowTitle = W.L["Network report"],
	rowHow = W.L["How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster."],
	rowClear = W.L["Press Ctrl+C to copy."],
	rowEmpty = W.L["Nothing to report yet. Play a little longer, then try again."],
} end)
local SIZE = { w = 420, h = 486, inner = 380 }

---------------------------------------------------------------------------
-- Names: every other player becomes "player N" (the same name, the same N); you are "me"
---------------------------------------------------------------------------

-- the fields that hold a player's name in Wuber's tables (never "service": a driver's own words)
local NAME_FIELDS = { name = true, addr = true, driver = true, driverKey = true, buyer = true, buyerKey = true,
	summoner = true, caster = true, captain = true, key = true }

local function plain(v)
	v = W.Plain(v)
	if type(v) ~= "string" then return nil end
	v = v:gsub("^%s+", ""):gsub("%s+$", "")
	-- (review) two-letter names too: they only match whole and capitalised (anonymise)
	if #v < 2 or #v > 60 then return nil end
	return v
end

-- the person a written name stands for (W.Key: lower case, one form whatever the separator)
local function canon(v)
	local k = type(W.Key) == "function" and call(W.Key, v) or nil
	k = type(k) == "string" and k or v:lower()
	return (k:gsub("[%s%-]+", " "))
end

-- every name Wuber holds now: drivers, requests, the ride, trips, favourites, crew, the group
local function names()
	local found, list = {}, {}
	local function add(v)
		v = plain(v)
		if not v or found[v] then return end
		found[v] = true
		list[#list + 1] = v
	end
	-- t's name fields, and those of the tables in it down to `depth` levels (keys too when keysAreNames)
	local function walk(t, depth, keysAreNames)
		if type(t) ~= "table" then return end
		for k, v in pairs(t) do
			if keysAreNames and type(k) == "string" then add(k) end
			if type(v) == "string" and NAME_FIELDS[k] then add(v)
			elseif type(v) == "table" and depth > 0 then walk(v, depth - 1, false) end
		end
	end
	walk(W.drivers, 1, true)
	walk(W.hiddenDrivers, 1, true) -- (2.9.6: not only those I hid, who are in db.hidden)
	walk(W.incoming, 1, false)
	walk(W.ride, 1, false)
	local db = W.db
	if type(db) == "table" then
		walk(db.rides, 1, false)
		walk(db.favs, 0, true)
		walk(db.hidden, 0, true)
		walk(db.directory, 1, true)
		if type(db.chars) == "table" then
			for k in pairs(db.chars) do if type(k) == "string" then add(k:match("^(.-)%s+%-%s+") or k) end end
		end
	end
	local ok, c = pcall(W.Char)
	if ok and type(c) == "table" then
		walk(c.crew, 1, false)
		add(c.captain)
		add(c.caster)
		walk(c.queue, 2, false)
		-- (H24-11) the rank count's riders: [key] = day, the key is the rider's name
		if type(c.rank) == "table" then walk(c.rank.seen, 0, true) end
	end
	local DR = W.Drive
	if type(DR) == "table" then
		-- the driver's riders and group: [key] = customer, unit, crew window
		walk(DR.customers, 1, true)
		walk(DR.units, 0, true)
		walk(DR.peers, 0, true)
		walk(DR.apps, 0, true)
		walk(DR.attempts, 0, true)
		-- (#1131) the players whose lines were marked false leads (gone from the list, still named in their words)
		if type(DR.FalseLeadNames) == "function" then
			local fl = call(DR.FalseLeadNames)
			if type(fl) == "table" then for _, n in ipairs(fl) do add(n) end end
		end
		if type(DR.db) == "table" then
			if type(DR.db.blocklist) == "table" then
				for k, v in pairs(DR.db.blocklist) do add(k) if type(v) == "table" then add(v.name) end end
			end
			if type(DR.db.oops) == "table" and type(DR.db.oops.players) == "table" then
				for k in pairs(DR.db.oops.players) do add(k) end
			end
		end
	end
	if type(UnitName) == "function" then
		for i = 1, 4 do add(W.UnitName("party" .. i)) end
		if type(GetNumGroupMembers) == "function" and type(IsInRaid) == "function" and call(IsInRaid) then
			for i = 1, math.min(40, tonumber(call(GetNumGroupMembers)) or 0) do add(W.UnitName("raid" .. i)) end
		end
	end
	return list
end

-- the forms a name is written in: as held, with a space or a hyphen, and the first name alone
local function variants(list, me)
	local out, seen = {}, {}
	local function put(text, id)
		local low = text:lower()
		if #low < 2 or seen[low] then return end
		local entry = { low = low, id = id, short = #low <= 2 }
		seen[low] = entry
		out[#out + 1] = entry
	end
	local function forms(v, id)
		put(v, id)
		put((v:gsub("%-", " ")), id)
		put((v:gsub(" ", "-")), id)
		local first = v:match("^([^%s%-]+)")
		if first then put(first, id) end
	end
	if me then forms(me, "me") end
	for _, v in ipairs(list) do
		local id = canon(v)
		local first = id:match("^(%S+)")
		-- "Anita" and "Anita Lift" are one person: the full name's id wins
		forms(v, id)
		if first and first ~= id then
			local x = seen[first]
			if x and x.id ~= "me" then x.id = id end
		end
	end
	-- the longest first, so "Anita Lift" is taken before "Anita"
	table.sort(out, function(a, b) if #a.low ~= #b.low then return #a.low > #b.low end return a.low < b.low end)
	return out
end

local function isWordByte(c) return c ~= nil and c ~= "" and (c:match("[%w_]") ~= nil or c:byte() > 127) end

-- text with each name replaced; ctx = { vars, ids = { [id] = n }, n } shared by the whole report
-- a tail after "Name-": a capitalised word (a realm or surname) or what W.IsRealmTail accepts (digits, CAMWOW)
local function realmWord(tail)
	if not tail or tail == "" then return false end
	-- (a short tail such as the 1 of "Alt-1" or the 2 of "Wuber-2" is no realm: a server node is long and holds letters)
	return tail:find("^%u%l") ~= nil or (#tail >= 5 and tail:find("%a") ~= nil and W.IsRealmTail(tail))
end

local function anonymise(text, ctx)
	text = tostring(text or "")
	if text == "" then return text end
	local low, out, pos = text:lower(), {}, 1
	while pos <= #text do
		local bestS, bestE, bestId
		for _, v in ipairs(ctx.vars) do
			local from = pos
			while true do
				local s, e = low:find(v.low, from, true)
				if not s then break end
				-- whole words only; a two-letter name only where it is written with a capital ("Al", never "al")
				if not isWordByte(low:sub(s - 1, s - 1)) and not isWordByte(low:sub(e + 1, e + 1))
					and (not v.short or text:sub(s, s):match("%u")) then
					if not bestS or s < bestS then bestS, bestE, bestId = s, e, v.id end
					break
				end
				from = s + 1
			end
		end
		if not bestS then break end
		out[#out + 1] = text:sub(pos, bestS - 1)
		if ctx.mask then
			out[#out + 1] = ctx.mask
		elseif bestId == "me" then
			out[#out + 1] = "me"
		else
			if not ctx.ids[bestId] then
				ctx.n = ctx.n + 1
				ctx.ids[bestId] = ctx.n
			end
			out[#out + 1] = "player " .. ctx.ids[bestId]
		end
		pos = bestE + 1
		-- "Name-Realm": the realm goes with the name
		local realm = text:match("^%-[%u%d][%w\128-\255']*", pos)
		if realm and not realmWord(realm:sub(2)) then realm = nil end
		if realm and not isWordByte(text:sub(pos + #realm, pos + #realm)) then pos = pos + #realm end
	end
	out[#out + 1] = text:sub(pos)
	return table.concat(out)
end

-- (review) in error lines, anything shaped like Name-Realm ("Zed-Argent": a capitalised word, a
-- hyphen, a capitalised word) is a player too, even one in none of Wuber's tables
local NAME_REALM = "()(%u%l[%w\128-\255']*%-[%u%d][%w\128-\255']*)()"

local function anonymiseRealms(text, ctx)
	text = text:gsub(NAME_REALM, function(s, word, e)
		if isWordByte(text:sub(s - 1, s - 1)) or isWordByte(text:sub(e, e)) or text:sub(e, e) == "-" then return nil end
		if not realmWord(word:match("%-(.*)$")) then return nil end
		if ctx.mask then return ctx.mask end
		local id = canon(word)
		if not ctx.ids[id] then
			ctx.n = ctx.n + 1
			ctx.ids[id] = ctx.n
		end
		return "player " .. ctx.ids[id]
	end)
	-- (a tag that starts with a known name: "<name>#1234" by now, its number goes too)
	return (text:gsub("[%w\128-\255]+#%d%d%d%d+", "<battletag>"):gsub("(<name>)#%d%d%d%d+", "%1"))
end

-- Builds a reusable scrubber function(text) -> scrubbedText (building the name map once per batch).
function Bug.MakeNameScrubber(extra, extraSet)
	local list, seen = names(), {}
	for _, v in ipairs(list) do seen[v] = true end
	local function addExtra(raw)
		if type(raw) ~= "string" or raw == "" then return end
		local full = plain(raw)
		if full and not seen[full] then seen[full] = true list[#list + 1] = full end
		local short = plain((type(W.Short) == "function" and call(W.Short, raw)) or raw:match("^([^%-]+)") or raw)
		if short and not seen[short] then seen[short] = true list[#list + 1] = short end
	end
	if type(extra) == "string" then addExtra(extra)
	elseif type(extra) == "table" then for _, v in ipairs(extra) do addExtra(v) end end
	if type(extraSet) == "table" then for k in pairs(extraSet) do addExtra(k) end end
	local me = type(W.Me) == "function" and call(W.Me) or nil
	local ctx = { vars = variants(list, plain(me)), ids = {}, n = 0, mask = "<name>" }
	return function(text)
		text = tostring(text or "")
		if text == "" then return "" end
		return anonymiseRealms(anonymise(text, ctx), ctx)
	end
end

-- Replaces every known player or character name (and any Name-Realm token) with "<name>".
function Bug.ScrubNames(text, extra, extraSet)
	text = tostring(text or "")
	if text == "" then return "" end
	return Bug.MakeNameScrubber(extra, extraSet)(text)
end

---------------------------------------------------------------------------
-- The report
---------------------------------------------------------------------------

local function ago(at)
	local now = type(GetTime) == "function" and (tonumber(GetTime()) or 0) or 0
	local s = math.max(0, math.floor(now - (tonumber(at) or now) + 0.5))
	if s < 60 then return s .. " s ago" end
	if s < 3600 then return math.floor(s / 60) .. " min ago" end
	return math.floor(s / 3600) .. " h ago"
end

-- one line: no game codes, no line breaks, at most 200 characters
local function line(text)
	text = W.NoCodes(text):gsub("[\r\n\t]+", " ")
	if #text > 200 then text = text:sub(1, 197) .. "..." end
	return text
end

function Bug.ImproveReport()
	local DR = W.Drive
	local list, scrubbed
	if type(DR) == "table" and type(DR.UnsureLog) == "function" then
		list, scrubbed = call(DR.UnsureLog)
	end
	local out = { IMPROVE.rowTitle, IMPROVE.rowHow, IMPROVE.rowClear, "" }
	if type(list) ~= "table" or #list == 0 then
		out[#out + 1] = IMPROVE.rowEmpty
	else
		local scrub = not scrubbed and Bug.MakeNameScrubber() or nil
		for _, s in ipairs(list) do
			local clean = line(scrub and scrub(s) or s)
			if clean ~= "" then out[#out + 1] = clean end
		end
	end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- /wuber netreport: this session's network figures, as counts only
---------------------------------------------------------------------------
-- NOTHING in it comes from a name: every value is a number or passes a narrow pattern (a message kind is one capital
-- letter, the channel notice the game's own capital word, a version digits and dots, the ruleset one of the game's).
-- The labels are fixed English: tools/netreport-read.py reads a pasted report back. It fits one Discord message.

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

-- The report's text, or nil while there is nothing to report.
function Bug.NetReport()
	local net = W.net
	if type(net) ~= "table" then return nil end
	if W.NetSample then W.NetSample() end
	local now = W.Mod("Net.Base").now()
	local since = net.since or now
	local minutes = math.max(0, math.floor((now - since) / 60))
	local first = math.max(0, minutes - 1439)
	local rows = net.minutes or {}
	local sentLine, sent = perMinute(rows, first, minutes, "s")
	local heardLine, heard = perMinute(rows, first, minutes, "r")
	local bounces = 0
	for m = first, minutes do bounces = bounces + (rows[m] and rows[m].b or 0) end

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
			bounces / (minutes - first + 1), notice and (channel .. ":" .. notice) or channel,
			net.firstDriverAt and (math.max(0, math.floor(net.firstDriverAt - since)) .. "s") or "-", drivers),
		"sent/min median/peak: " .. sentLine,
		"received/min median/peak: " .. heardLine,
		"dropped: " .. droppedLine,
		"failed sends: " .. failedLine,
		string.format("channel: joins=%d refusals=%d repairs=%d", net.joins or 0, net.chanRefused or 0, net.chanBarred or 0),
		(W.ChannelWalkLine and W.ChannelWalkLine()) or "channel walk: off", -- (2.6.5: numbers only)
		"driver versions: " .. (#shown > 0 and table.concat(shown, " ") or "none"),
		-- how busy this world is: counts only, never a name
		string.format("drivers heard (last hour): all=%d whisper=%d table=%d channel=%d", heardBy.all, heardBy.whisper,
			heardBy.table, heardBy.channel),
		string.format("most at once: %d", net.most or 0),
		"rings: " .. ringFigures(),
	}
	local text = table.concat(lines, "\n"):sub(1, REPORT_MAX)
	local log = W.ChannelLogText and W.ChannelLogText() -- (2.6.5: the test addon's channel log; nil for players)
	if log then text = text .. "\n" .. log end
	return text
end

-- Internal event names stay as they are; the report shows the old summoning addon's word as
-- SUMMON PORTAL (RITUAL), SUMMON_PORTAL inside a longer name (DRIVE_RITUAL).
local function shownName(name)
	name = tostring(name or "")
	if name:find("^[Rr][Ii][Tt][Uu][Aa][Ll]$") then return "SUMMON PORTAL" end
	if name == "COMMUNITY" then return "CLUBS" end -- (2.9.22) no player reads of a community
	return (name:gsub("[Rr][Ii][Tt][Uu][Aa][Ll]", "SUMMON_PORTAL"))
end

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
	if not v then return "unknown" end
	return string.format("%.2f", v)
end

local function uiScale()
	local u = UIParent
	local game = u and call(u.GetEffectiveScale, u)
	local db = W.db
	local own = type(db) == "table" and tonumber(db.scale) or nil
	local w, h = u and tonumber((call(u.GetWidth, u))), u and tonumber((call(u.GetHeight, u)))
	local screen = (w and h) and (" · screen " .. math.floor(w + 0.5) .. " x " .. math.floor(h + 0.5)) or ""
	return round2(game) .. " · Wuber window " .. (own and round2(own) or "auto") .. screen
end

local ROLES = { driver = "driver", helper = "crew", alert = "alert character" }

local function role()
	local DR = W.Drive
	local r = type(DR) == "table" and type(DR.Role) == "function" and call(DR.Role) or nil
	return ROLES[r] or "rider", r
end

local function service(r)
	if r ~= "driver" and r ~= "helper" then return "not driving" end
	local b = type(W.DriverBeacon) == "function" and call(W.DriverBeacon) or nil
	if type(b) ~= "table" then return "closed" end
	local s = W.Plain(b.state)
	return (type(s) == "string" and s ~= "" and s ~= "open") and ("open (" .. s .. ")") or "open"
end

local function rideLine()
	local r = W.ride
	local s = type(r) == "table" and W.Plain(r.state) or nil
	return type(s) == "string" and s or "none"
end

local function oopsLines()
	local DR = W.Drive
	local list = type(DR) == "table" and type(DR.OopsLog) == "function" and call(DR.OopsLog, 10) or nil
	if type(list) ~= "table" or #list == 0 then return nil end
	return list
end

-- (#1131) the lines the driver marked "Oops, false lead" in this session (no names; anonymised like the wrong invites)
local function falseLeadLines()
	local DR = W.Drive
	local list = type(DR) == "table" and type(DR.FalseLeadLog) == "function" and call(DR.FalseLeadLog, 10) or nil
	if type(list) ~= "table" or #list == 0 then return nil end
	return list
end

-- (Polestar 20) the settings that differ from their defaults, key = value, and the other loaded addons' folder names.
-- Only booleans and numbers (and the effects level and "advanced") are listed: tables, names, places and every other
-- text (service, destination, crew, captain, caster, badge) are left out, so nothing personal reaches the report.
local SAY_NIL = { advanced = true, scale = true }
local SAY_TEXT = { fx = true }
local SKIP = { minimapAngle = true, advertAt = true }

local function changedLines(db, defaults, out)
	if type(db) ~= "table" then return end
	local keys = {}
	for k in pairs(defaults) do keys[#keys + 1] = k end
	for k in pairs(SAY_NIL) do if defaults[k] == nil then keys[#keys + 1] = k end end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local v, d = db[k], defaults[k]
		local t = type(v)
		local kind = t == "boolean" or t == "number" or (t == "string" and SAY_TEXT[k])
		if kind and not SKIP[k] and v ~= d and (d ~= nil or SAY_NIL[k]) then out[#out + 1] = "  " .. k .. " = " .. tostring(v) end
	end
end

local function settingsLines()
	local out = {}
	pcall(changedLines, W.db, W.DEFAULTS, out)
	local ok, c = pcall(W.Char)
	if ok then pcall(changedLines, c, W.CHAR_DEFAULTS, out) end
	if #out == 0 then out[1] = "  none" end
	return out
end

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

-- (Polestar 20) "WARLOCK level 60": the class file token and the level, never a name; "unknown" when the game gives none
local function characterLine()
	local okc, _, file = pcall(function() return UnitClass("player") end)
	local okl, level = pcall(function() return UnitLevel("player") end)
	file, level = okc and W.Plain(file), okl and tonumber(W.Plain(level))
	if type(file) == "string" and file:find("^%u+$") and level and level > 0 then
		return file .. " level " .. math.floor(level)
	end
	return "unknown"
end

-- (size) Where the report is pasted decides how long it may be. Every line has a kind; when the whole is over the cap,
-- whole kinds lose lines in CUT_ORDER (the least useful first; errors last), the lines at the top stay, and the
-- report ends with one line saying how much was cut. The cap is a guess, not a measured limit: no public
-- CurseForge page states the length of a comment, so it stays well under the usual few thousand characters.
local CAP = 3000
local CUT_ORDER = { "perf", "event", "addon", "blocked", "setting", "oops", "error" }
-- the end of the list goes first for these; for the others (logs, oldest first) the oldest line goes first
local CUT_FROM_END = { addon = true, setting = true, perf = true }
local CUT_WORDS = { perf = "perf probe", event = "events", addon = "other addons", blocked = "blocked actions",
	setting = "changed settings", oops = "wrong invites", error = "errors" }

-- characters the way a web comment box counts them: one per character (not per byte), and a line break as two
-- (the form sends it as CR LF)
local function charCount(s)
	local _, cont = s:gsub("[\128-\191]", "")
	local _, breaks = s:gsub("\n", "")
	return #s - cont + breaks
end

-- entries = { { text, kind, item } }: item = a line that may be cut, else a header or blank line that goes with its kind
-- (keep = the header stays when every line under it is cut). Returns the text and what was cut.
local function assemble(entries, cap)
	local function size()
		local n = 0
		for _, e in ipairs(entries) do n = n + charCount(e.text) + 2 end
		return n
	end
	local cut, order, total = {}, {}, 0
	local function note(kind) if not cut[kind] then cut[kind] = 0 order[#order + 1] = kind end cut[kind] = cut[kind] + 1 total = total + 1 end
	local function remove(i) table.remove(entries, i) end
	local function tailLine()
		local words = {}
		for _, k in ipairs(order) do words[#words + 1] = CUT_WORDS[k] end
		return "Trimmed to fit: " .. total .. (total == 1 and " line" or " lines") .. " left out (" .. table.concat(words, ", ") .. ")."
	end
	if size() > cap then
		local reserve = charCount(tailLine()) + 120
		for _, kind in ipairs(CUT_ORDER) do
			while size() + reserve > cap do
				local pick
				for i, e in ipairs(entries) do
					if e.kind == kind and e.item then
						pick = i
						if not CUT_FROM_END[kind] then break end
					end
				end
				if not pick then break end
				remove(pick)
				note(kind)
			end
			-- nothing of the kind left: its header and blank line go too
			local left, keep = false, false
			for _, e in ipairs(entries) do
				if e.kind == kind and e.item then left = true end
				if e.kind == kind and e.keep then keep = true end
			end
			if not left and not keep then
				for i = #entries, 1, -1 do if entries[i].kind == kind then remove(i) end end
			end
			if size() + reserve <= cap then break end
		end
	end
	local out = {}
	for _, e in ipairs(entries) do out[#out + 1] = e.text end
	if total > 0 then
		out[#out + 1] = ""
		out[#out + 1] = tailLine()
	end
	return table.concat(out, "\n"), total
end

local function build(note)
	local me = type(W.Me) == "function" and call(W.Me) or nil
	local ctx = { vars = variants(names(), plain(me)), ids = {}, n = 0 }
	local out = {}
	-- add(text): a line that always stays; add(text, kind): a header or blank line of a kind; add(text, kind, true): a line of that kind that may be cut
	-- a line with no kind takes the one set in "section" (a line that starts with two spaces is then a line of it); the settings
	-- header stays whatever is cut under it
	local section
	local function add(t, kind, item)
		kind = kind or section
		if item == nil then item = kind ~= nil and t:find("^  ") ~= nil end
		out[#out + 1] = { text = t, kind = kind, item = item, keep = kind == "setting" and not item }
	end
	local F = UI.Fold
	local unfolded = type(F) == "table" and type(F.IsUnfolded) == "function" and call(F.IsUnfolded) == true
	local shown = type(UI.IsShown) == "function" and call(UI.IsShown) == true
	local roleName, r = role()
	add("Wuber bug report")
	add("Wuber " .. tostring(W.VERSION or "?"))
	add("Game build: " .. gameBuild())
	add("UI scale: " .. uiScale())
	add("Window: " .. (shown and "open" or "closed") .. ", " .. (unfolded and "unfolded" or "folded"))
	add("Role: " .. roleName)
	add("Character: " .. characterLine())
	add("Service: " .. service(r))
	add("Ride: " .. rideLine())
	add("")
	add("What happened:")
	local n = W.NoCodes(note):gsub("|n", " "):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
	add(n ~= "" and anonymiseRealms(anonymise(n, ctx), ctx) or "(not filled in)")
	add("", "error")
	add("Errors (last 10):", "error")
	local errs = type(W.errorLog) == "table" and W.errorLog or {}
	if #errs == 0 then add("  none", "error", true) end
	for i = math.max(1, #errs - 9), #errs do
		local e = errs[i]
		add("  " .. ago(e.at) .. "  " .. anonymiseRealms(anonymise(line(shownName(e.where) .. ": " .. tostring(e.text)), ctx), ctx)
			.. ((e.n or 1) > 1 and (" (x" .. e.n .. ")") or ""), "error", true)
	end
	add("", "event")
	add("Events (last 20):", "event")
	local evs = type(W.eventLog) == "table" and W.eventLog or {}
	if #evs == 0 then add("  none", "event", true) end
	for i = math.max(1, #evs - 19), #evs do
		local e = evs[i]
		add("  " .. ago(e.at) .. "  " .. anonymise(line(shownName(e.name)), ctx) .. ((e.n or 1) > 1 and (" (x" .. e.n .. ")") or ""), "event", true)
	end
	local blocked = type(W.blockedAt) == "table" and W.blockedAt or {}
	if #blocked > 0 then
		add("", "blocked")
		add("Blocked actions (last 5, the Wuber code that made the call):", "blocked")
		for _, b in ipairs(blocked) do
			add("  " .. ago(b.at) .. "  " .. anonymise(line(tostring(b.func) .. " from " .. tostring(b.where or "unknown")), ctx)
				.. (b.guess and " (the last Wuber call before it)" or "") .. ((b.n or 1) > 1 and (" (x" .. b.n .. ")") or ""), "blocked", true)
		end
		local crumbs = type(W.crumbs) == "table" and W.crumbs or {}
		add("Wuber calls the game may refuse (last 5):", "blocked")
		if #crumbs == 0 then add("  none recorded", "blocked", true) end
		for _, c in ipairs(crumbs) do
			add("  " .. ago(c.at) .. "  " .. anonymise(line(tostring(c.tag) .. " from " .. tostring(c.where or "unknown")), ctx)
				.. ((c.n or 1) > 1 and (" (x" .. c.n .. ")") or ""), "blocked", true)
		end
	end
	local oops = oopsLines()
	if oops then
		add("", "oops")
		add("Wrong invites (last 10):", "oops")
		for _, s in ipairs(oops) do
			add("  " .. anonymiseRealms(anonymise(line(s), ctx), ctx), "oops", true)
		end
	end
	local falseLeads = falseLeadLines()
	if falseLeads then
		add("", "oops")
		add("False leads (last 10):", "oops")
		for _, s in ipairs(falseLeads) do
			add("  " .. anonymiseRealms(anonymise(line(s), ctx), ctx), "oops", true)
		end
	end
	add("")
	section = "setting"
	add("Changed settings:")
	for _, s in ipairs(settingsLines()) do add(s) end
	section = nil
	local others = addonNames()
	add("")
	if others then
		add("Other addons: " .. #others .. " loaded")
		if #others > 0 then add("  " .. table.concat(others, ", "), "addon", true) end
	else
		add("Other addons: unknown")
	end
	local perfOn = type(W.Perf) == "table" and type(W.Perf.IsOn) == "function" and call(W.Perf.IsOn) == true
	if perfOn and type(W.Perf.Report) == "function" then
		local rep = call(W.Perf.Report)
		if type(rep) == "string" and rep ~= "" then
			add("", "perf")
			local first = true
			for l in rep:gmatch("[^\n]+") do
				if first then
					add(l, "perf")
					first = false
				else
					add(l:find("^  ") and l or ("  " .. l), "perf", true)
				end
			end
		end
	end
	return (assemble(out, CAP))
end

function Bug.Report(note)
	local ok, text = pcall(build, note)
	if ok then return text end
	W.Error("bug report", text)
	return "Wuber " .. tostring(W.VERSION or "?") .. "\n(the report could not be made)"
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function selectAll(f)
	local eb = f and f.copy and f.copy.edit
	if not eb then return end
	pcall(eb.SetFocus, eb)
	pcall(eb.HighlightText, eb)
end

-- (Design 2) the report is a full-height sheet over the phone (T.Sheet): the title "Report a bug" and the x, the
-- words, the two boxes, and "Select all" as the one main button. Its holder is the global frame WuberBug (Escape
-- closes it); the holder only shows while the sheet does.
-- (E3b-09) the room under the sheet: the tab bar's height, or 0 while the bar is away (the live ride page)
local function sheetFoot()
	if type(UI.TabsHidden) == "function" and UI.TabsHidden() then return 0 end
	return UI.TABBAR_H or 56
end

-- (H24-02) a page's big title (display size, from 47 below the window's top) can straddle the header zone's foot: the card
-- then starts under that title's foot, so its edge never cuts the title in two. No such title: the card starts at the foot.
local function titleDrop(f)
	local win = f.win
	local wt = win and win.GetTop and tonumber(win:GetTop())
	if not wt then return 0 end
	local head, drop, seen = UI.HEAD_H or 56, 0, {}
	local function walk(fr, depth)
		if seen[fr] or fr == f.holder or depth > 8 then return end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			local size = r.GetFont and select(2, r:GetFont())
			local shown = r.GetText and r:GetText() and r:GetText() ~= "" and (r.IsVisible and r:IsVisible())
				and (tonumber(size) or 0) >= (T.SIZE and T.SIZE.display or 28)
			local t, b = shown and tonumber(r:GetTop()), shown and tonumber(r:GetBottom())
			if t and b then
				t, b = wt - t, wt - b
				if t < head - 0.5 and b > head + 0.5 and b - head > drop then drop = b - head end
			end
		end
		for _, c in ipairs({ fr:GetChildren() }) do walk(c, depth + 1) end
	end
	walk(win, 0)
	return math.ceil(drop)
end

local function showPart(r, on)
	if r then r:SetShown(on and true or false) end
end

local function layout(f)
	local w = f.win
	local h = (tonumber((w and w:GetHeight())) or SIZE.h) - (UI.HEAD_H or 56) - sheetFoot() - titleDrop(f)
	f:SetSheetHeight(math.max(300, h))
	-- the two copy sheets (/wuber improve, /wuber netreport): a title, words, the copy box and a line under it
	local sheet = (f.mode == "improve" and IMPROVE) or (f.mode == "netreport" and NET) or nil
	if sheet then
		f:SetTitle(sheet.rowTitle)
		if f.title and f.title.wuberWrapped and f.card and type(f.card.layFoot) == "function" then
			f.card.topPad = 68
			f.card.layFoot()
		end
		f.how:SetText(sheet.rowHow)
		showPart(f.noteLbl, false)
		showPart(f.note, false)
		showPart(f.copyLbl, false)
		f.clearNote:SetText(sheet.rowClear)
		f.clearNote:ClearAllPoints()
		f.clearNote:SetPoint("BOTTOMLEFT", f.body, "BOTTOMLEFT", 16, 6)
		f.clearNote:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", -16, 6)
		showPart(f.clearNote, true)
		f.copy:ClearAllPoints()
		f.copy:SetPoint("TOPLEFT", f.how, "BOTTOMLEFT", 0, -10)
		f.copy:SetPoint("BOTTOMRIGHT", f.clearNote, "TOPRIGHT", 0, 8)
		T.Tip(f.copy.edit, sheet.rowTitle, sheet.rowHow)
		T.Tip(f.select, W.L["Select all"], sheet.rowHow)
		return
	end
	f:SetTitle(W.L["Report a bug"])
	showPart(f.clearNote, false)
	showPart(f.noteLbl, true)
	showPart(f.note, true)
	showPart(f.copyLbl, true)
	T.Tip(f.copy.edit, W.L["Your report"], W.L["Click it to select it all, then press Ctrl+C to copy. Paste it in the comments on Wuber's CurseForge page."])
	T.Tip(f.select, W.L["Select all"], W.L["Selects the whole report. Then press Ctrl+C to copy it. Paste it in the comments on Wuber's CurseForge page."])
	-- (r49) the words have no height of their own: they take what their lines need at the width they have, and the labels,
	-- boxes and copy box hang from them, so a fold or an unfold under the sheet never leaves the words cut with "..."
	f.how:SetText(f.hasOops and HOW.oops or HOW.how)
	f.noteLbl:ClearAllPoints()
	f.noteLbl:SetPoint("TOPLEFT", f.how, "BOTTOMLEFT", 0, -12)
	f.noteLbl:SetPoint("TOPRIGHT", f.how, "BOTTOMRIGHT", 0, -12)
	f.note:ClearAllPoints()
	f.note:SetPoint("TOPLEFT", f.noteLbl, "TOPLEFT", 0, -16)
	f.note:SetPoint("TOPRIGHT", f.noteLbl, "TOPRIGHT", 0, -16)
	f.note:SetHeight(64)
	f.copyLbl:ClearAllPoints()
	f.copyLbl:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -12)
	f.copyLbl:SetPoint("TOPRIGHT", f.note, "BOTTOMRIGHT", 0, -12)
	f.copy:ClearAllPoints()
	f.copy:SetPoint("TOPLEFT", f.copyLbl, "TOPLEFT", 0, -16)
	f.copy:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", -16, 4)
end

local function refresh(f)
	if f.mode == "improve" then
		f.text = Bug.ImproveReport()
		f.copy:SetText(f.text)
		return
	end
	if f.mode == "netreport" then
		f.text = Bug.NetReport() or NET.rowEmpty
		f.copy:SetText(f.text)
		return
	end
	local hasOops = oopsLines() ~= nil
	if f.hasOops ~= hasOops then
		f.hasOops = hasOops
		layout(f)
	end
	f.text = Bug.Report(f.note:Text())
	f.copy:SetText(f.text)
end

local function label(parent, text)
	local fs = T.Text(parent, "caption", "white", "LEFT", "bold")
	fs:SetText(text)
	return fs
end

-- (E3b-01) the holder is the whole screen from the window's top down to the tab bar (or the foot): the dim lies over
-- the page whole, the header zone too, so no page row is cut by the sheet's edge; the dim's header strip takes no
-- mouse (T.Sheet opts.head), so the header's buttons (fold, x, Wide, back) stay usable
local function place(f)
	local holder, win = f.holder, f.win
	f.foot = sheetFoot()
	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	holder:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, f.foot)
end

-- (#952) True while the big Drive button is docked in the Drive tab's slot (FULLSCREEN_DIALOG, win + 100): a sheet at
-- DIALOG would sit under that docked button ("Open · waiting for riders") instead of covering the Drive tab whole.
local function driveDocked()
	local DR = W.Drive
	local B = type(DR) == "table" and DR.Button or nil
	return type(B) == "table" and type(B.Docked) == "function" and call(B.Docked) == true
		and DR.button ~= nil and call(DR.button.IsShown, DR.button) == true
end

-- (run 2) the sheet is drawn over the window's own page, and over the game's world map too: the window rides at
-- FULLSCREEN_DIALOG while the map is open (UI.Raise), so a sheet left at DIALOG sat under the window's page and the map.
-- (#952) While the Drive button is docked in the Drive tab's slot (FULLSCREEN_DIALOG, win + 100), the sheet also rides at
-- FULLSCREEN_DIALOG (level 400+, above the docked button and below lifted header buttons at 700 and a floating button at 800).
local function sheetLayer(win)
	local docked = driveDocked()
	local s = win and type(win.GetFrameStrata) == "function" and win:GetFrameStrata() or nil
	local strata = (s == "FULLSCREEN_DIALOG" or s == "TOOLTIP" or docked) and "FULLSCREEN_DIALOG" or "DIALOG"
	local level = 400
	if docked then
		local DR = W.Drive
		local bl = DR and DR.button and tonumber((call(DR.button.GetFrameLevel, DR.button))) or 0
		if bl >= level then level = math.min(640, bl + 20) end
	end
	return strata, level
end
local function followWindow(f)
	local want, level = sheetLayer(f.win)
	if f.holder:GetFrameStrata() ~= want or f.holder:GetFrameLevel() ~= level then
		f.holder:SetFrameStrata(want)
		f.holder:SetFrameLevel(level)
		local sl = level + 50
		if f:GetFrameLevel() ~= sl then
			f:SetFrameLevel(sl)
			if f.dim then f.dim:SetFrameLevel(sl) end
			if f.catch then f.catch:SetFrameLevel(sl) end
		end
	end
end

local function frame()
	local win = KitMod.ui.win
	if not win then return nil end
	if Bug.frame and Bug.frame.win == win then return Bug.frame end
	local holder = CreateFrame("Frame", "WuberBug", win)
	-- (design 2) the tabs stay free below it; (E3b-01) the header buttons stay free through the dim's top strip
	-- (R49-7) DIALOG when undocked so a floating Drive button stays over the dim; FULLSCREEN_DIALOG when docked (#952)
	local strata, level = sheetLayer(win)
	holder:SetFrameStrata(strata)
	holder:SetFrameLevel(level)
	holder:Hide()
	local f = T.Sheet(holder, SIZE.h, W.L["Report a bug"], { head = UI.HEAD_H or 56 })
	if T.FitOrWrap then T.FitOrWrap(f.title) end
	f.win, f.holder = win, holder
	place(f)
	Bug.frame = f
	-- a tab click closes the report as its x would
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() then place(f) layout(f) end
		followWindow(f) -- the map opened or shut while the report is up: the window moved a layer
		if tab == nil then tab = KitMod.ui.tab or false end
		if (KitMod.ui.tab or false) ~= tab then tab = nil Bug.Close() end
	end)
	-- hidden any way (Close, Escape): the boxes let go of the keyboard
	holder:SetScript("OnHide", function()
		f.open = false
		f:Hide()
		if f.note then pcall(f.note.edit.ClearFocus, f.note.edit) end
		if f.copy then pcall(f.copy.edit.ClearFocus, f.copy.edit) end
		if UI.SyncSecure then call(UI.SyncSecure) end
	end)
	f:SetScript("OnHide", function() holder:Hide() f:HeadDown() end)
	if type(UISpecialFrames) == "table" and not W.GamepadUI() then table.insert(UISpecialFrames, "WuberBug") end -- (PST-01 B)
	local host = f.body
	f.how = T.Text(host, "caption", "muted", "LEFT", "regular")
	f.how:SetPoint("TOPLEFT", host, "TOPLEFT", 16, -4)
	f.how:SetPoint("TOPRIGHT", host, "TOPRIGHT", -16, -4)
	Try(f.how, "SetWordWrap", true)
	f.how:SetText(HOW.how)
	f.hasOops = false
	f.noteLbl = label(host, W.L["What happened?"])
	f.note = T.Field(host, SIZE.inner, 64, { multi = true, max = 500, size = "caption",
		placeholder = W.L["What did you do, and what went wrong?"],
		onChange = function() refresh(f) end,
		onEscape = function() Bug.Close() end })
	T.Tip(f.note.edit, W.L["What happened?"], W.L["Type what you did and what went wrong. It goes into the report below. Names are left out."])
	f.copyLbl = label(host, W.L["Your report"])
	f.copy = T.Field(host, SIZE.inner, 218, { multi = true, max = 45000, size = "caption",
		get = function() return f.text or "" end,
		-- read-only: anything typed or pasted puts the report back, all selected
		onChange = function() f.copy:SetText(f.text or "") selectAll(f) end,
		onEscape = function() Bug.Close() end })
	Try(f.copy.inner, "SetClipsChildren", true)
	pcall(f.copy.edit.HookScript, f.copy.edit, "OnEditFocusGained", function(self) pcall(self.HighlightText, self) end)
	pcall(f.copy.edit.HookScript, f.copy.edit, "OnMouseUp", function(self) pcall(self.HighlightText, self) end)
	T.Tip(f.copy.edit, W.L["Your report"], W.L["Click it to select it all, then press Ctrl+C to copy. Paste it in the comments on Wuber's CurseForge page."])
	f.clearNote = T.Text(host, "caption", "muted", "LEFT", "regular")
	Try(f.clearNote, "SetWordWrap", true)
	f.clearNote:Hide()
	f.select = f:MainButton(W.L["Select all"], function() selectAll(f) end,
		W.L["Selects the whole report. Then press Ctrl+C to copy it. Paste it in the comments on Wuber's CurseForge page."])
	f.onClose = function() pcall(f.note.edit.ClearFocus, f.note.edit) pcall(f.copy.edit.ClearFocus, f.copy.edit) end
	f.mode = "bug"
	layout(f)
	return f
end

-- Opens the report with a fresh text, the report selected (Ctrl+C copies it). The window opens first when it is closed.
function Bug.Open()
	if Bug.FeedbackShown() then Bug.CloseFeedback(true) end
	local ui = KitMod.ui
	if not (ui.win and ui.win:IsShown()) and UI.Toggle then call(UI.Toggle, true) end
	local f = frame()
	if not f then return false end
	f.mode = "bug"
	f.note:SetText("")
	f.hasOops = nil
	place(f)
	followWindow(f)
	layout(f)
	refresh(f)
	f:Open()
	f.holder:Show()
	if UI.SyncSecure then call(UI.SyncSecure) end
	selectAll(f)
	return true
end

-- Opens the /wuber improve copy sheet with anonymised unsure public requests.
function Bug.OpenImprove()
	if Bug.FeedbackShown() then Bug.CloseFeedback(true) end
	local ui = KitMod.ui
	if not (ui.win and ui.win:IsShown()) and UI.Toggle then call(UI.Toggle, true) end
	local f = frame()
	if not f then return false end
	pcall(f.note.edit.ClearFocus, f.note.edit)
	f.mode = "improve"
	place(f)
	followWindow(f)
	layout(f)
	refresh(f)
	f:Open()
	f.holder:SetShown(true)
	if UI.SyncSecure then call(UI.SyncSecure) end
	selectAll(f)
	return true
end

-- Opens the /wuber netreport copy sheet: this session's network figures, counts only.
function Bug.OpenNetReport()
	if Bug.FeedbackShown() then Bug.CloseFeedback(true) end
	local ui = KitMod.ui
	if not (ui.win and ui.win:IsShown()) and UI.Toggle then call(UI.Toggle, true) end
	local f = frame()
	if not f then return false end
	pcall(f.note.edit.ClearFocus, f.note.edit)
	f.mode = "netreport"
	place(f)
	followWindow(f)
	layout(f)
	refresh(f)
	f:Open()
	f.holder:SetShown(true)
	if UI.SyncSecure then call(UI.SyncSecure) end
	selectAll(f)
	return true
end

function Bug.Close(instant)
	local f = Bug.frame
	if not f then return end
	pcall(f.note.edit.ClearFocus, f.note.edit)
	pcall(f.copy.edit.ClearFocus, f.copy.edit)
	f:Close(instant)
end

function Bug.CloseImprove(instant)
	if Bug.ImproveShown() then Bug.Close(instant) end
end

function Bug.CloseNetReport(instant)
	if Bug.NetReportShown() then Bug.Close(instant) end
end

function Bug.NetReportShown()
	return Bug.frame ~= nil and Bug.frame.open == true and Bug.frame.holder:IsShown() == true and Bug.frame.mode == "netreport"
end

function Bug.Shown()
	return Bug.frame ~= nil and Bug.frame.open == true and Bug.frame.holder:IsShown() == true and Bug.frame.mode == "bug"
end

function Bug.ImproveShown()
	return Bug.frame ~= nil and Bug.frame.open == true and Bug.frame.holder:IsShown() == true and Bug.frame.mode == "improve"
end

---------------------------------------------------------------------------
-- Send feedback (2.6.4, 09a): saved locally to WuberDB.feedback for Wuber Helper
---------------------------------------------------------------------------

local FEEDBACK_MAX = 500
local FEEDBACK_KEEP = 5
local FEEDBACK_TTL = 30 * 86400

local function trimUtf8(s, maxChars)
	if #s <= maxChars then return s end
	local count, i, n = 0, 1, #s
	while i <= n do
		local b = s:byte(i)
		if b < 128 or b >= 192 then
			count = count + 1
			if count > maxChars then return s:sub(1, i - 1) end
		end
		i = i + 1
	end
	return s
end

local function saveFeedback(raw)
	if type(raw) ~= "string" then return false end
	local text = raw:gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then return false end
	text = trimUtf8(text, FEEDBACK_MAX)
	local now = type(time) == "function" and time() or 0
	local id = string.format("%d-%06d", now, math.random(100000, 999999))
	if type(WuberDB) ~= "table" then WuberDB = {} end
	if type(WuberDB.feedback) ~= "table" then WuberDB.feedback = {} end
	local list = WuberDB.feedback
	while #list >= FEEDBACK_KEEP do table.remove(list, 1) end
	list[#list + 1] = { id = id, at = now, ver = W.VERSION, text = text }
	return true
end

local function pruneFeedback()
	local db = type(WuberDB) == "table" and WuberDB or nil
	local list = db and type(db.feedback) == "table" and db.feedback or nil
	if not list or #list == 0 then return end
	local sent = {}
	local raw = rawget(_G, "WuberHelperData")
	if type(raw) == "table" then
		local okIds, ids = pcall(function() return raw.feedbackSent end)
		if okIds and type(ids) == "string" then
			for id in ids:gmatch("[^,%s]+") do sent[id] = true end
		end
	end
	local now = type(time) == "function" and time() or 0
	local cutoff = now - FEEDBACK_TTL
	local kept = {}
	for _, e in ipairs(list) do
		if type(e) == "table" and type(e.id) == "string" and not sent[e.id] then
			local at = tonumber(e.at)
			if not at or at >= cutoff then kept[#kept + 1] = e end
		end
	end
	db.feedback = kept
end

W.OnLogin(function()
	if type(W.After) == "function" then W.After(5, pruneFeedback) end
end)

local function feedbackLayout(f)
	local w = f.win
	local h = (tonumber((w and w:GetHeight())) or SIZE.h) - (UI.HEAD_H or 56) - sheetFoot() - titleDrop(f)
	f:SetSheetHeight(math.max(300, h))
	local host = f.body
	f.note:ClearAllPoints()
	f.note:SetPoint("TOPLEFT", host, "TOPLEFT", 16, -8)
	f.note:SetPoint("TOPRIGHT", host, "TOPRIGHT", -16, -8)
	f.note:SetHeight(140)
	f.info:ClearAllPoints()
	f.info:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -12)
	f.info:SetPoint("TOPRIGHT", f.note, "BOTTOMRIGHT", 0, -12)
	f.status:ClearAllPoints()
	f.status:SetPoint("TOPLEFT", f.info, "BOTTOMLEFT", 0, -10)
	f.status:SetPoint("TOPRIGHT", f.info, "BOTTOMRIGHT", 0, -10)
end

local function makeFeedbackFrame()
	local win = KitMod.ui.win
	if not win then return nil end
	if Bug.feedbackFrame and Bug.feedbackFrame.win == win then return Bug.feedbackFrame end
	local holder = CreateFrame("Frame", "WuberFeedback", win)
	local strata, level = sheetLayer(win)
	holder:SetFrameStrata(strata)
	holder:SetFrameLevel(level)
	holder:Hide()
	local f = T.Sheet(holder, SIZE.h, W.L["Send feedback"], { head = UI.HEAD_H or 56 })
	f.win, f.holder = win, holder
	place(f)
	Bug.feedbackFrame = f
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() then place(f) feedbackLayout(f) end
		followWindow(f)
		if tab == nil then tab = KitMod.ui.tab or false end
		if (KitMod.ui.tab or false) ~= tab then tab = nil Bug.CloseFeedback() end
	end)
	holder:SetScript("OnHide", function()
		f.open = false
		f:Hide()
		if f.note then pcall(f.note.edit.ClearFocus, f.note.edit) end
		if UI.SyncSecure then call(UI.SyncSecure) end
	end)
	f:SetScript("OnHide", function() holder:Hide() f:HeadDown() end)
	if type(UISpecialFrames) == "table" and not W.GamepadUI() then table.insert(UISpecialFrames, "WuberFeedback") end
	local host = f.body
	f.note = T.Field(host, SIZE.inner, 140, { multi = true, max = FEEDBACK_MAX, size = "caption",
		placeholder = W.L["What would make Wuber better?"],
		onChange = function() if f.status then f.status:Hide() end end,
		onEscape = function() Bug.CloseFeedback() end })
	T.Tip(f.note.edit, W.L["Send feedback"], W.L["What would make Wuber better?"])
	f.info = T.Text(host, "caption", "muted", "LEFT", "regular")
	Try(f.info, "SetWordWrap", true)
	f.info:SetText(W.L["The Wuber Helper sends it after you log out or /reload. Only your words and your Wuber version are sent."])
	f.status = T.Text(host, "caption", "green", "LEFT", "bold")
	Try(f.status, "SetWordWrap", true)
	f.status:SetText(W.L["Sent next time the Wuber Helper runs."])
	f.status:Hide()
	f.send = f:MainButton(W.L["Send"], function()
		if saveFeedback(f.note:Text()) then
			f.note:SetText("")
			f.status:Show()
		end
	end, W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."])
	f.onClose = function() pcall(f.note.edit.ClearFocus, f.note.edit) end
	feedbackLayout(f)
	return f
end

function Bug.OpenFeedback()
	if Bug.Shown() or Bug.ImproveShown() or Bug.NetReportShown() then Bug.Close(true) end
	local ui = KitMod.ui
	if not (ui.win and ui.win:IsShown()) and UI.Toggle then call(UI.Toggle, true) end
	local f = makeFeedbackFrame()
	if not f then return false end
	f.note:SetText("")
	f.status:Hide()
	place(f)
	followWindow(f)
	feedbackLayout(f)
	f:Open()
	f.holder:Show()
	if UI.SyncSecure then call(UI.SyncSecure) end
	pcall(f.note.edit.SetFocus, f.note.edit)
	return true
end

function Bug.CloseFeedback(instant)
	local f = Bug.feedbackFrame
	if not f then return end
	pcall(f.note.edit.ClearFocus, f.note.edit)
	f:Close(instant)
end

function Bug.FeedbackShown() return Bug.feedbackFrame ~= nil and Bug.feedbackFrame.open == true and Bug.feedbackFrame.holder:IsShown() == true end
