-- Tests of /wuber netreport (2.6.5): this session's network figures; since 3.0.0 they stand in the one bug report, whose sheet the
-- command opens. Loaded by tests/run.lua with its helper table T.
--   The command opens the sheet and nothing is sent; NO NAME from the session's tables ever shows; the figures a
--   minute; nothing yet; the figures fit one Discord message; tools/netreport-read.lua reads them out of the whole report.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local reader = assert(loadfile((T.dir or "tests") .. "/../tools/netreport-read.lua"))("--lib")

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end
local function sent(w) return #w.addonLog + #w.whispers + #(w.chatPosts or {}) end

-- a rider and two drivers who have talked, and a ride asked for
local function session()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local b = T.driver(w, T.BOB)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	d.W.SetDriving(true)
	b.W.SetDriving(true)
	w:advance(90)
	return w, r, d, b
end

-- every word of every name the clients and the tables hold
local function nameWords(clients)
	local words = {}
	local function add(v)
		if type(v) ~= "string" then return end
		for part in v:gmatch("[^%s%-]+") do
			if #part >= 3 then words[part:lower()] = true end
		end
	end
	for _, c in ipairs(clients) do
		local W = c.W
		add(W.myName)
		add(W.Me())
		for k, d in pairs(W.drivers) do add(k) add(d.name) add(d.addr) add(d.summoner) end
		for _, q in ipairs(W.incoming) do add(q.buyer) add(q.buyerKey) add(q.name) end
	end
	return words
end

local function noNames(text, words)
	local low = text:lower()
	local n = 0
	for word in pairs(words) do
		n = n + 1
		ok(not low:find(word, 1, true), "a name is in the report: " .. word .. "\n" .. text)
	end
	return n
end
-- the whole bug report: "wuber" is its own word there, so each name is looked for as a word, and that one is left out
local function noNamesInAll(text, words)
	local low = " " .. text:lower():gsub("[^%w\128-\255]+", " ") .. " "
	for word in pairs(words) do
		if word ~= "wuber" then ok(not low:find(" " .. word .. " ", 1, true), "a name is in the bug report: " .. word .. "\n" .. text) end
	end
end

test("ui.netreport: /wuber netreport opens the one report, the figures in it; nothing is sent", function()
	local w, r = session()
	local W, UI = r.W, r.W.UI
	local before = sent(w)
	W.SlashCommand("netreport")
	ok(UI.Bug.Shown() and UI.Bug.NetReportShown(), "the bug report opens")
	eq(sent(w), before, "nothing sent")
	w:advance(3)
	local f = UI.Bug.frame
	ok(f and H.visible(f), "the window shows")
	local text = f.copy:Text()
	ok(has(text, "\nNetwork figures:\nWNR1 v=" .. W.VERSION), "the copy box holds the figures: " .. text)
	local t, why = reader.parse(text)
	ok(t, "tools/netreport-read.lua reads them out of the whole report: " .. tostring(why))
	eq(t.version, W.VERSION)
	ok(f.copy.edit:HasFocus(), "selected, ready for Ctrl+C")
	r:type(f.copy.edit, "rubbish", false)
	ok(not has(f.copy:Text(), "rubbish"), "read-only")
	for _, c in ipairs({ f.copy.edit, f.close }) do
		ok(c.wuberTip and c.wuberTip.title, "every control has a tooltip")
	end
	r:pressEscape()
	ok(not UI.Bug.NetReportShown(), "Escape closes it")
	W.SlashCommand("netreport")
	UI.Bug.CloseNetReport(true)
	ok(not UI.Bug.NetReportShown(), "CloseNetReport")
	T.clean(w)
end)

test("ui.netreport: no name from the session's tables is ever in the report", function()
	local w, r, d, b = session()
	local words = nameWords({ r, d, b })
	ok(next(r.W.drivers) ~= nil, "drivers are listed")
	for _, c in ipairs({ r, d, b }) do
		local text = c.W.UI.Bug.NetReport()
		ok(text, "a report")
		ok(noNames(text, words) >= 4, "names were checked")
		noNamesInAll(c.W.UI.Bug.Report(), words)
	end
	-- names where only a word, a number or a letter belongs
	local net = r.W.net
	net.chanNotice = { name = "Anita Lift", at = 0 }
	net.droppedBy["Anita Lift"] = 2
	net.results.WHISPER["Anita Lift"] = 2
	net.seen["x-y"] = "Anita Lift"
	r.W.NetCount("s", "Anita Lift")
	r.W.NetCount("r", "Anita Lift")
	noNames(r.W.UI.Bug.NetReport(), words)
	noNamesInAll(r.W.UI.Bug.Report(), words)
	T.clean(w)
end)

test("ui.netreport: median and peak a minute, dropped, failed, bounces and the channel", function()
	local w, r = session()
	local W = r.W
	local net = W.net
	net.minutes, net.seen, net.droppedBy = {}, {}, { K = 3 }
	net.results = { CHANNEL = { ["0"] = 5, ["7"] = 3, ["11"] = 1 }, WHISPER = { ["nil"] = 2, ["9"] = 1, error = 1 } }
	net.chanNotice = { name = "NOT_ALLOWED_IN_CHANNEL", at = 0 }
	net.joins, net.chanRefused, net.chanBarred, net.routeRefused = 1, 2, 1, 0
	W.drivers = {}
	net.seen = { a = "2.6.5", b = "2.6.5", c = "2.6.4", e = "?" }
	net.since = w.time
	net.firstDriverAt = net.since + 6
	for minute = 1, 3 do
		for _ = 1, minute * 2 do W.NetCount("s", "D") end
		W.NetCount("r", "Q")
		if minute == 1 then W.NetCount("s", "K") W.NetCount("b") W.NetCount("b") end
		if minute < 3 then w.time = w.time + 60 end
	end
	local text = W.UI.Bug.NetReport()
	local t, why = reader.parse("look at this\n```\n" .. text .. "\n```")
	ok(t, tostring(why) .. "\n" .. text)
	eq(t.version, W.VERSION)
	eq(t.minutes, 2)
	eq(t.sent, 13)
	eq(t.received, 3)
	eq(t.sentPerMinute.D.median, 4)
	eq(t.sentPerMinute.D.peak, 6)
	eq(t.sentPerMinute.K.median, 0)
	eq(t.sentPerMinute.all.peak, 6)
	eq(t.receivedPerMinute.Q.median, 1)
	eq(t.bouncesPerMinute, 0.67)
	eq(t.chan, net.joined and "joined" or "out")
	eq(t.notice, "NOT_ALLOWED_IN_CHANNEL")
	eq(t.firstDriverSeconds, 6)
	eq(t.drivers, 4)
	eq(t.versions["2.6.5"], 2)
	eq(t.versions["2.6.4"], 1)
	eq(t.versions.unknown, 1)
	eq(t.dropped.K, 3)
	eq(t.failed["7"], 3)
	eq(t.failed["9"], 1)
	eq(t.failed.error, 1)
	eq(t.failed["11"], nil, "a locked chat is no failure")
	eq(t.failed["0"], nil)
	eq(t.channel.joins, 1)
	eq(t.channel.refusals, 2)
	eq(t.channel.repairs, 1)
	ok(not reader.parse("WNR1 v=2.6.5"), "a cut-off report is refused")
	ok(not reader.parse("hello"), "not a report")
	T.clean(w)
end)

test("ui.netreport: the session counts what is sent and received, by kind", function()
	local w, r = session()
	local s, h = 0, 0
	for _, row in pairs(r.W.net.minutes) do
		for _, n in pairs(row.s) do s = s + n end
		for _, n in pairs(row.r) do h = h + n end
	end
	ok(s > 0 and h > 0, "counted: " .. s .. " sent, " .. h .. " received")
	eq(h, r.W.net.heard, "received as Net.Inbox counts them")
	ok(r.W.net.joins >= 1 and r.W.net.firstDriverAt and next(r.W.net.seen), "joined, first driver, drivers seen")
	T.clean(w)
end)

test("ui.netreport: drivers heard in the last hour by route, and the most listed at once; numbers only", function()
	local w, r = session()
	local W = r.W
	local counts = W.NetHeardCounts()
	eq(counts.all, 2, "the two drivers of the session")
	ok(counts.whisper + counts.channel + counts.table >= 2, "by some route")
	ok(W.net.most == 2, "both listed together: " .. tostring(W.net.most))
	W.net.drivers = { whisper = {}, table = {}, channel = {} }
	W.NetHeard("whisper", "a") W.NetHeard("table", "a") W.NetHeard("table", "b") W.NetHeard("channel", "c")
	W.NetHeard("nowhere", "d")
	counts = W.NetHeardCounts()
	eq(counts.all, 3, "three different drivers")
	eq(counts.whisper, 1) eq(counts.table, 2) eq(counts.channel, 1)
	W.net.most = 7
	W.drivers = {}
	local text = W.UI.Bug.NetReport()
	ok(has(text, "drivers heard (last hour): all=3 whisper=1 table=2 channel=1"), text)
	ok(has(text, "most at once: 7"), "the peak stays when the list empties: " .. text)
	local t = reader.parse(text)
	eq(t.heard.all, 3) eq(t.most, 7)
	w.time = w.time + 3601
	eq(W.NetHeardCounts().all, 0, "an hour later none count")
	T.clean(w)
end)

-- 2.9.20: the report said "8" at most for every route, however many a player heard: Net.Heard (sellers in trade chat, eight rows)
-- set the same number after Net.Base.
test("ui.netreport: more than eight drivers on a route are all counted, and trade chat still shows eight sellers", function()
	local w, r = session()
	local W = r.W
	W.net.drivers = { whisper = {}, table = {}, channel = {} }
	for i = 1, 40 do W.NetHeard("channel", "channel" .. i) end
	for i = 1, 25 do W.NetHeard("whisper", "whisper" .. i) end
	local counts = W.NetHeardCounts()
	eq(counts.channel, 40, "every driver of the channel") eq(counts.whisper, 25, "and of the whispers") eq(counts.all, 65)
	eq(W.Mod("Net.Base").NETK.HEARD_MAX, 8, "the sellers' rows keep their own number")
	T.clean(w)
end)

test("ui.netreport: nothing yet says so; a full report fits one Discord message", function()
	local w, r = session()
	local W = r.W
	local net = W.net
	local keep = { minutes = net.minutes, seen = net.seen }
	W.drivers = {}
	net.minutes, net.seen, net.droppedBy, net.results, net.chanNotice, net.routeRefused = {}, {}, {}, {}, nil, 0
	eq(W.UI.Bug.NetReport(), nil, "nothing to report")
	W.UI.Bug.OpenNetReport()
	ok(has(W.UI.Bug.frame.copy:Text(), "\nNetwork figures:\nnone yet"), "the report says so")
	W.UI.Bug.CloseNetReport(true)
	-- every kind there could be, big figures, many versions and codes
	for i = 0, 25 do
		local kind = string.char(65 + i)
		for _ = 1, 40 do W.NetCount("s", kind) W.NetCount("r", kind) end
		net.droppedBy[kind] = 99999
	end
	for i = 1, 200 do net.seen["k" .. i] = "2.6." .. i end
	net.results = { CHANNEL = {} }
	for i = 1, 12 do net.results.CHANNEL[tostring(i)] = 99999 end
	local text = W.UI.Bug.NetReport()
	ok(#text < 1900, "under 1900 characters: " .. #text)
	local t, why = reader.parse(text)
	ok(t, "and whole: " .. tostring(why))
	net.minutes, net.seen = keep.minutes, keep.seen
	T.clean(w)
end)

test("ui.netreport: Help no longer lists the command (3.0.0: one way in, the first row of Settings)", function()
	local w, r = session()
	r.W.UI.Show("settings")
	r.W.UI.OpenHelp("settings")
	w:advance(2)
	ok(#r:findText(r.W.UI.HELP_TITLE, true, true) > 0, "control: Help is up")
	eq(#r:findText("netreport", true, true), 0, "no line for it")
	T.clean(w)
end)
