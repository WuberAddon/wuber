-- Module: UI.Bug
-- Purpose: /wuber bug (and "Report a bug" in Settings and Help): a full-height sheet over the phone (T.Sheet; the
--   window opens first when it is closed) with a ready-made bug
--   report in a copy box (version, game build, UI scale, folded, role, class and level, open or closed, the last 10 errors
--   and the last 20 events, the settings that differ from their defaults, and the other loaded addons) and a box for what happened. Other players' names become "player 1",
--   "player 2"; nothing from chat; the report is cut to a cap (CAP) in a fixed order (CUT_ORDER) and ends with a line saying what was cut; nothing is ever sent: the player copies it to CurseForge.
-- API: UI.Bug, UI.Bug.Open, UI.Bug.Close, UI.Bug.Shown, UI.Bug.Report, UI.Bug.MakeNameScrubber, UI.Bug.ScrubNames, UI.Bug.ImproveReport, UI.Bug.OpenImprove, UI.Bug.CloseImprove, UI.Bug.ImproveShown, UI.Bug.NetReport, UI.Bug.OpenNetReport, UI.Bug.CloseNetReport, UI.Bug.NetReportShown, UI.Bug.OpenFeedback, UI.Bug.CloseFeedback, UI.Bug.FeedbackShown, Mod.Data, Mod.Acts (enter, send)
-- Internals: names, anonymise, ago, line, shownName, charCount, assemble, build, frame
-- Uses: UI.Kit
-- Later: UI.Fold (IsUnfolded), UI.Window (UI.IsShown), Drive.Core (DR.Role), Drive.Button (DR.Button.Docked), Drive.Careful (DR.OopsLog, DR.FalseLeadLog, DR.FalseLeadNames, DR.UnsureLog), Net.Beacons (W.DriverBeacon), Net.Base (W.NetSample), UI.Secure (UI.SyncSecure)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/bug_test.lua
-- From: new in Wuber 2.3.2
--
-- The logs are Core.Runtime's W.errorLog ({ at, where, text, n }) and W.blockedAt ({ at, func, where, n, guess }: the last 5 blocked actions and the Wuber file:line under the call; guess = taken from the last breadcrumb) and W.crumbs ({ at, tag, where, n }: the last 5 Wuber calls the game may refuse) and W.eventLog ({ at, name, n }:
-- W.Fire names only, never their values); the report shows RITUAL as SUMMON PORTAL (shownName). W.debugLog is not used (it holds advert texts).
-- UI.Bug.Report(note) -> the report text (note: what happened, as typed). UI.Bug.frame: the
-- sheet of the three reports (a T.Sheet: f.note, f.copy: T.Field; f.select: the main button, f.close: the x; f.holder: the frame WuberBug it sits in);
-- UI.Bug.feedbackFrame: that of Send feedback (f.note, f.send, f.status; WuberFeedback). Each is built on its first open.
-- (3.0.0) What they say: Mod.Data (tests/v3_commands); what they do: Mod.Acts; both are drawn by one paint.

local _, W = ...
local Mod = W.Module("UI.Bug", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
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
local function netReport()
	local net = W.net
	if type(net) ~= "table" then return nil end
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
function Bug.NetReport()
	if type(W.net) == "table" and W.NetSample then W.NetSample() end -- (the drivers heard until now count too)
	return netReport()
end

-- Internal event names stay as they are; the report shows the old summoning addon's word as
-- SUMMON PORTAL (RITUAL), SUMMON_PORTAL inside a longer name (DRIVE_RITUAL).
local function shownName(name)
	name = tostring(name or "")
	if name:find("^[Rr][Ii][Tt][Uu][Aa][Ll]$") then return "SUMMON PORTAL" end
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

local function trimmed(raw)
	if type(raw) ~= "string" then return "" end
	return (raw:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function saveFeedback(raw)
	local text = trimmed(raw)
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

---------------------------------------------------------------------------
-- The four sheets
---------------------------------------------------------------------------
-- [data]

-- what each sheet says, by mode; arg.note: what the player has typed
local SAY = {}

function SAY.bug(out, arg)
	out.title = W.L["Report a bug"]
	out.how = oopsLines() and HOW.oops or HOW.how
	out.ask, out.askTitle = W.L["What happened?"], W.L["What happened?"]
	out.askTip = W.L["Type what you did and what went wrong. It goes into the report below. Names are left out."]
	out.reportHead = W.L["Your report"]
	out.report = Bug.Report(arg.note)
	out.reportTitle = W.L["Your report"]
	out.reportTip = W.L["Click it to select it all, then press Ctrl+C to copy. Paste it in the comments on Wuber's CurseForge page."]
	out.main.label = W.L["Select all"]
	out.main.tip = W.L["Selects the whole report. Then press Ctrl+C to copy it. Paste it in the comments on Wuber's CurseForge page."]
end

-- a report to copy with a line under it (/wuber improve, /wuber netreport)
local function copySheet(out, words, report)
	out.title, out.how, out.under = words.rowTitle, words.rowHow, words.rowClear
	out.report, out.reportTitle, out.reportTip = report, words.rowTitle, words.rowHow
	out.main.label, out.main.tip = W.L["Select all"], words.rowHow
end
function SAY.improve(out) copySheet(out, IMPROVE, Bug.ImproveReport()) end
function SAY.netreport(out) copySheet(out, NET, netReport() or NET.rowEmpty) end

function SAY.feedback(out, arg)
	out.title = W.L["Send feedback"]
	out.ask, out.askTitle = W.L["What would make Wuber better?"], W.L["Send feedback"]
	out.askTip = W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."]
	out.under = W.L["The Wuber Helper sends it after you log out or /reload. Only your words and your Wuber version are sent."]
	out.sent = arg.sent and W.L["Sent next time the Wuber Helper runs."] or nil
	out.main.label = W.L["Send"]
	out.main.tip = W.L["Send an idea or feedback from inside the game. The Wuber Helper delivers it."]
	out.main.act, out.main.arg = "send", arg.note
	out.main.off = trimmed(arg.note) == "" and W.L["Type something first."] or nil
end

-- Mod.Data({ mode =, note =, sent = }, out) -> out. mode: "bug", "improve", "netreport" or "feedback"; note: the words typed
-- so far; sent: they were saved a moment ago. out: title, how (the words on top), ask (over the box to type in) with askTitle and askTip, report
-- (the text to copy) with reportHead, reportTitle and reportTip, under (the line below), sent, main (the button; "Select all"
-- touches only the sheet itself, so it has no act).
local WORDS = { "title", "how", "ask", "askTitle", "askTip", "reportHead", "report", "reportTitle", "reportTip", "under", "sent" }
function Mod.Data(arg, out)
	out = out or {}
	for _, k in ipairs(WORDS) do out[k] = nil end
	out.main = out.main or {}
	out.main.act, out.main.arg, out.main.off = nil, nil, nil
	out.mode = arg.mode
	SAY[arg.mode](out, arg)
	return out
end

-- [acts]

local kept = 0 -- how many were kept since login: the sheet that sees another number clears its box
-- enter(mode): a sheet opens, before its data is read. send(text): keeps the words for the Wuber Helper; false, "empty"
-- when there are none.
Mod.Acts = {
	enter = function(mode)
		if mode == "netreport" then W.NetSample() end -- (the drivers heard until now count too)
		return true
	end,
	send = function(text)
		if not saveFeedback(text) then return false, "empty" end
		kept = kept + 1
		return true
	end,
}

-- [draw]

-- Two sheets over the whole window (T.Sheet): WuberBug, as tall as the page, for the three reports to copy, and WuberFeedback,
-- as tall as what is in it. Each sits in a holder of that name, which Escape closes; the holder only shows while its sheet does.

-- (E3b-09) the room under the sheet: the tab bar's height, or 0 while the bar is away (the live ride page)
local function sheetFoot()
	if UI.TabsHidden() then return 0 end
	return UI.TABBAR_H
end

-- (H24-02) a page's big title (display size, from 47 below the window's top) can straddle the header zone's foot: the card
-- then starts under that title's foot, so its edge never cuts the title in two. No such title: the card starts at the foot.
local function titleDrop(f)
	local win = f.win
	local wt = tonumber(win:GetTop())
	if not wt then return 0 end -- (nothing has a place yet)
	local head, drop, seen = UI.HEAD_H, 0, {}
	local function walk(fr, depth)
		if seen[fr] or fr == f.holder or depth > 8 then return end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			local size = r.GetFont and select(2, r:GetFont())
			local shown = r.GetText and r:GetText() and r:GetText() ~= "" and (r.IsVisible and r:IsVisible())
				and (tonumber(size) or 0) >= T.SIZE.display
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

-- (E3b-01) the holder is the whole screen from the window's top down to the tab bar (or the foot): the dim lies over
-- the page whole, the header zone too, so no page row is cut by the sheet's edge; the dim's header strip takes no
-- mouse (T.Sheet opts.head), so the header's buttons (fold, x, Wide, back) stay usable
-- (3.0.0) In the wide window the card is no wider than reads well and stands in the middle; the dim still covers the whole page.
local READS = 520
local function place(f)
	f.foot, f.wide = sheetFoot(), f.win:GetWidth()
	f.side = math.max(0, math.floor((f.wide - READS) / 2))
	if not f.run then -- (while it moves, its next step puts it there)
		f.card:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
		f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	end
	f.holder:ClearAllPoints()
	f.holder:SetPoint("TOPLEFT", f.win, "TOPLEFT", 0, 0)
	f.holder:SetPoint("BOTTOMRIGHT", f.win, "BOTTOMRIGHT", 0, f.foot)
	if f.whole then f.drop = titleDrop(f) end -- (it reads the whole window: once for a place, never for a key that is typed)
end

-- (#952) True while the big Drive button is docked in the Drive tab's slot (FULLSCREEN_DIALOG, win + 100): a sheet at
-- DIALOG would sit under that docked button ("Open · waiting for riders") instead of covering the Drive tab whole.
local function driveDocked()
	local DR = W.Drive
	local B = type(DR) == "table" and DR.Button or nil
	return type(B) == "table" and type(B.Docked) == "function" and call(B.Docked) == true
		and DR.button ~= nil and call(DR.button.IsShown, DR.button) == true
end

-- The layer that lies over `frame` (with its own parts, `above` levels high) and over what `strata` and `level` say already. The game
-- stops at level 10000: too near to it the sheet takes the next layer up, with its own levels whole.
local TOP = 9800
local function over(strata, level, frame, above)
	local theirs = call(frame.GetFrameStrata, frame)
	local rank, mine = KitMod.StrataRank(theirs), KitMod.StrataRank(strata)
	if rank < mine then return strata, level end
	local need = (tonumber((call(frame.GetFrameLevel, frame))) or 0) + above
	if rank > mine then strata = theirs end
	if need > level then level = need end
	if level > TOP and strata ~= "TOOLTIP" then strata, level = "TOOLTIP", 400 end
	return strata, math.min(level, TOP)
end

-- (run 2) the sheet is drawn over the window's own page, and over the game's world map too: the window rides at
-- FULLSCREEN_DIALOG while the map is open (UI.Raise), so a sheet left at DIALOG sat under the window's page and the map.
-- (R49-7) DIALOG otherwise, so a floating Drive button stays over the dim. (#952) While the Drive button is docked in the Drive
-- tab's slot (FULLSCREEN_DIALOG, win + 100), the sheet lies over that too: level 400 (below lifted header buttons at 700 and a
-- floating button at 800), more only when a click or a raised map has put the window itself that high (its parts end at win + 86).
local function sheetLayer(win)
	local strata, level = over("DIALOG", 400, win, 90)
	if driveDocked() then strata, level = over(strata, level, W.Drive.button, 20) end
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
			f.dim:SetFrameLevel(sl)
			f.catch:SetFrameLevel(sl)
		end
	end
end

-- the page's height for a report, its own for the feedback; the parts follow (T.Column)
local HEAD = 44 -- (a sheet's head with a title of one line, as T.Sheet has it for one that is as tall as what is in it)
local function layout(f)
	if f.FitColumn then return f.FitColumn() end
	f:SetSheetHeight(math.max(300, f.win:GetHeight() - UI.HEAD_H - f.foot - f.drop))
	f.card.topPad = HEAD + math.ceil(T.LineExtra(f.title))
	f.card.layFoot()
	f.column:Layout()
end

local function selectAll(f)
	local eb = f.copy.edit
	pcall(eb.SetFocus, eb)
	pcall(eb.HighlightText, eb)
end
-- the boxes let go of the keyboard
local function letGo(f)
	pcall(f.note.edit.ClearFocus, f.note.edit)
	if f.copy then pcall(f.copy.edit.ClearFocus, f.copy.edit) end
end

local function words(fs, text)
	fs:SetText(text or "")
	fs:SetShown(text ~= nil)
end

local FIELDS = { "mode", "title", "how", "ask", "askTitle", "askTip", "reportHead", "report", "reportTitle", "reportTip", "under", "sent", "main" }
local function paint(f)
	local d = Mod.Data(f.arg, f.data)
	f.data = d
	if T.Changed(f, d, FIELDS) then
		f:SetTitle(d.title)
		words(f.how, d.how)
		words(f.noteLbl, d.ask)
		f.note:SetShown(d.ask ~= nil)
		words(f.info, d.under)
		if f.copy then
			words(f.copyLbl, d.reportHead)
			f.copy:SetText(d.report)
		else
			words(f.status, d.sent)
			f.tick:SetShown(d.sent ~= nil)
		end
		f.main:Offer(d.main, Mod)
	end
	layout(f)
end

-- three steps: the title, what a box is for, the words round it
local function head(parent)
	return T.Text(parent, "body", "white", "LEFT", "bold")
end
local function small(parent)
	return T.Text(parent, "sub", "quiet", "LEFT", "regular")
end

-- A box of several lines, a quiet step out of the sheet: at least least high and as tall as its words, so none is ever cut or out
-- of sight; the sheet scrolls. fills: the column gives it more when there is room. opts: as T.Field has them.
local INSET, AIR = 10, 8 -- (T.Field's own room beside and over the words of such a box)
local function box(f, least, fills, opts)
	opts.multi, opts.colour = true, "raised"
	local field = T.Field(f.column.body, 200, least, opts)
	field.hint:SetTextColor(T.RGB("quiet"))
	Try(field.inner, "SetClipsChildren", true)
	-- how many lines the box makes of one line of the text. Kept, for a key changes one or two of them in a long report.
	local kept, many, keptAt = {}, 0, nil
	local function wraps(line, room)
		local n = kept[line]
		if n then return n end
		n = T.ParaLines(line, opts.size, "medium", room)
		for word in line:gmatch("%S+") do -- (one that is wider than the box goes on in the next line)
			if #word > 20 then n = n + math.floor(T.MeasureText(word, opts.size, "medium") * 1.07 / room) end
		end
		kept[line], many = n, many + 1
		return n
	end
	function field.Fit(self, width)
		if self:GetWidth() ~= width then self:SetWidth(width) end
		local text, room = self:Text(), math.max(1, width - 2 * INSET)
		local at = room .. "/" .. T.textEpoch -- (another width, another size of the words)
		if keptAt ~= at or many > 300 then kept, many, keptAt = {}, 0, at end
		local lines = 0
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines = lines + wraps(line, room) end
		local h = math.max(least, math.ceil(T.TextHeight(self.edit, lines)) + 2 * AIR)
		if not fills then self:SetHeight(h) end
		return h
	end
	return field
end

-- the box the player types in: what is typed is data, so each key draws the sheet again
local function noteField(f, height, max, hint)
	local field
	field = box(f, height, false, { max = max, size = "sub", placeholder = hint,
		onChange = function(text)
			f.arg.note, f.arg.sent = text, nil
			local tall = field:GetHeight()
			paint(f)
			if field:GetHeight() > tall then f.column:Reveal(field) end -- (the line being typed stays in sight)
		end,
		onEscape = function() f:Close(nil, true) end })
	T.Tip(field.edit, function() return f.data.askTitle end, function() return f.data.askTip end)
	return field
end

-- One sheet over this window. whole: as tall as the page.
local function newSheet(name, whole)
	local win = KitMod.ui.win
	local holder = CreateFrame("Frame", name, win)
	local strata, level = sheetLayer(win)
	holder:SetFrameStrata(strata)
	holder:SetFrameLevel(level)
	holder:Hide()
	local f = T.Sheet(holder, whole and 300 or nil, "", { head = UI.HEAD_H })
	f.win, f.holder, f.whole = win, holder, whole
	-- the sheet gives its card a place at every step it moves; this keeps the card's room at both sides (place)
	local put = f.card.SetPoint
	function f.card.SetPoint(self, point, to, at, x, y)
		return put(self, point, to, at, point == "BOTTOMLEFT" and f.side or -f.side, y)
	end
	f.side = 0
	if whole then
		T.Lines(f.title, 2)
		f.column = T.Column(f.body, { pad = 16, scroll = true }) -- (16: where the sheet's title and button stand)
	end
	-- the soft edges of what scrolls, in the sheet's own colour
	f.shades = {}
	local function shade() f.column.scroll.edgeFade:SetColour(T.GlassWindow() and T.Look("sheet.fill") or "panel") end
	T.OnTheme(f.shades, shade)
	shade()
	f.how, f.noteLbl, f.info = small(f.column.body), head(f.column.body), small(f.column.body)
	f.main = f:MainButton("")
	place(f)
	-- a tab click closes the sheet as its x would
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() or f.wide ~= win:GetWidth() then place(f) layout(f) end -- (or it opened wide or folded)
		followWindow(f) -- the map opened or shut while the sheet is up: the window moved a layer
		if tab == nil then tab = KitMod.ui.tab or false end
		if (KitMod.ui.tab or false) ~= tab then tab = nil f:Close(nil, true) end
	end)
	-- hidden any way (Close, Escape, with the window): it is gone, and does not come back with the window
	holder:SetScript("OnHide", function()
		f.open = false
		f:Hide()
		letGo(f)
		call(UI.SyncSecure)
	end)
	f:HookScript("OnHide", function() holder:Hide() end)
	f.onClose = function() letGo(f) end
	if type(UISpecialFrames) == "table" and not W.GamepadUI() then table.insert(UISpecialFrames, name) end -- (PST-01 B)
	return f
end

-- the reports to copy: Bug.frame (.how, .noteLbl, .note, .copyLbl, .copy, .info, .select, .close, .mode, .holder)
local REPORT_LEAST = 120 -- the least height of the box with the report
local function reportSheet()
	local f = Bug.frame
	if f and f.win == KitMod.ui.win then return f end
	f = newSheet("WuberBug", true)
	Bug.frame = f
	local body = f.column.body
	f.note = noteField(f, 64, 500, W.L["What did you do, and what went wrong?"])
	f.copyLbl = head(body)
	f.copy = box(f, REPORT_LEAST, true, { max = 45000, size = "caption",
		get = function() return f.data and f.data.report or "" end,
		-- read-only: anything typed or pasted puts the report back, all selected
		onChange = function() f.copy:SetText(f.data.report) selectAll(f) end,
		onEscape = function() f:Close(nil, true) end })
	f.copy.edit:HookScript("OnEditFocusGained", function(self) pcall(self.HighlightText, self) end)
	f.copy.edit:HookScript("OnMouseUp", function(self) pcall(self.HighlightText, self) end)
	T.Tip(f.copy.edit, function() return f.data.reportTitle end, function() return f.data.reportTip end)
	f.select = f.main
	f.select:SetScript("OnClick", function() selectAll(f) end)
	local c = f.column
	c:Add(f.how)
	c:Add(f.noteLbl, { gap = "gap.big" })
	c:Add(f.note)
	c:Add(f.copyLbl, { gap = "gap.big" })
	c:Add(f.copy, { fill = true })
	c:Add(f.info)
	return f
end

-- Send feedback: Bug.feedbackFrame (.noteLbl, .note, .info, .status, .send, .close, .holder)
local function feedbackSheet()
	local f = Bug.feedbackFrame
	if f and f.win == KitMod.ui.win then return f end
	f = newSheet("WuberFeedback")
	Bug.feedbackFrame = f
	f.note = noteField(f, 140, FEEDBACK_MAX)
	f.status = T.Text(f.column.body, "sub", "good", "LEFT", "bold")
	f.tick = T.Icon(f.column.body, "check", 16, "glow") -- (it was kept: the one sign of it, so not by the words alone)
	f.send = f.main
	f.send:Offer({ label = W.L["Send"], act = "send" }, Mod) -- (the first offer brings the click; what comes after it hangs on that)
	local seen = kept
	f.send:HookScript("OnClick", function()
		if seen == kept then return end
		seen = kept
		f.note:SetText("")
		f.arg.note, f.arg.sent = "", true
		paint(f)
	end)
	local c = f.column
	c:Add(f.noteLbl)
	c:Add(f.note)
	c:Add(f.info, { gap = "gap.big" })
	c:Row({ f.tick, f.status }, { gap = "gap.usual", fill = f.status })
	return f
end

local function isUp(f) return f ~= nil and f.open == true and f.holder:IsShown() == true end
local function reportUp(mode) return isUp(Bug.frame) and Bug.frame.mode == mode end

-- Opens one of the four with a fresh text; the window opens first when it is closed, and the other sheet closes. The report
-- is selected (Ctrl+C copies it), the feedback's box has the keyboard. One that is up already only gets its new words.
local function open(mode)
	local feedback = mode == "feedback"
	local other = feedback and Bug.frame or not feedback and Bug.feedbackFrame or nil
	if isUp(other) then other:Close(true) end
	local ui = KitMod.ui
	if not (ui.win and ui.win:IsShown()) then call(UI.Toggle, true) end
	if not ui.win then return false end
	local f = feedback and feedbackSheet() or reportSheet()
	local up = isUp(f) and f.mode == mode
	f.mode, f.arg = mode, { mode = mode, note = "" }
	letGo(f)
	f.note:SetText("")
	UI.Act(Mod, "enter", mode)
	place(f)
	followWindow(f)
	paint(f)
	f.column.scroll:ScrollTo(0, true)
	if not up then
		f:Open()
		f.holder:Show()
	end
	call(UI.SyncSecure)
	if feedback then pcall(f.note.edit.SetFocus, f.note.edit) else selectAll(f) end
	return true
end

function Bug.Open() return open("bug") end
-- /wuber improve: the public requests Wuber was unsure about, names left out
function Bug.OpenImprove() return open("improve") end
-- /wuber netreport: this session's network figures, counts only
function Bug.OpenNetReport() return open("netreport") end
function Bug.OpenFeedback() return open("feedback") end

function Bug.Shown() return reportUp("bug") end
function Bug.ImproveShown() return reportUp("improve") end
function Bug.NetReportShown() return reportUp("netreport") end
function Bug.FeedbackShown() return isUp(Bug.feedbackFrame) end

function Bug.Close(instant)
	if Bug.frame then Bug.frame:Close(instant) end
end
function Bug.CloseImprove(instant)
	if Bug.ImproveShown() then Bug.Close(instant) end
end
function Bug.CloseNetReport(instant)
	if Bug.NetReportShown() then Bug.Close(instant) end
end
function Bug.CloseFeedback(instant)
	if Bug.feedbackFrame then Bug.feedbackFrame:Close(instant) end
end
-- [end]
