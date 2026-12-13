-- Driver list, Build A: the driver's note on the wire (D field 23), its limits and the rider's reading of it.
-- Loaded by tests/run.lua with its helper table T (tests/driverlist/ is found by name, no line needed there).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local NOTE = "Free for guildies"
local LONG = "Free summons for guild and pals!" -- 32 bytes

local function online()
	local w = T.newWorld()
	local d = T.driver(w, ANITA)
	T.settle(w) T.goOnline(d) w:advance(5)
	return w, d
end

-- the latest D this window sent on the channel
local function lastD(w, d, sendNow)
	d.W.SendBeacon(true) w:advance(1)
	local list = T.msgs(w, "D", ANITA)
	ok(#list > 0, "control: the driver beacons")
	return list[#list]
end

-- a D from name with these fields (text fields: kind, protocol, then field 1..)
local function inject(w, name, f)
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end
local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
-- (2.6.5 A6 v2: every D also carries its order number in field 26, added after the beacon is built and fitted; with
-- that number taken off, the bytes are as before)
local function bare(text) return (text:gsub("~+%d+$", "")) end
local function unnumbered(e) return { text = bare(e.text) } end

local function with(extra, n)
	local f = {}
	for i = 1, n or #BASE do f[i] = BASE[i] end
	for i, v in pairs(extra or {}) do f[i] = v end
	return f
end

test("driver list A: the module and its API exist", function()
	local w, d = online()
	ok(type(d.W.DriverList) == "table", "W.DriverList")
	for _, n in ipairs({ "CleanNote", "Note", "NoteWire", "Full", "Heard", "Sorted", "FreeOnly", "RecentPlaces" }) do
		eq(type(d.W.DriverList[n]), "function", "W.DriverList." .. n)
	end
	eq(type(d.W.DriverList.NOTE_MAX), "number", "NOTE_MAX")
	ok(d.W.modules["Net.DriverList"], "registered")
	ok(d.W.modules["UI.Rider.ListBar"], "the empty ListBar module is registered")
	T.clean(w)
end)

test("driver list A: a driver with a note beacons it as field 23, fields 17-22 empty below it", function()
	local w, d = online()
	d.W.Char().driverNote = NOTE
	w:advance(10)
	local e = lastD(w, d)
	local f = T.fields(unnumbered(e))
	eq(f[25], NOTE, "field 23 (after kind and protocol)")
	for i = 19, 24 do eq(f[i], "", "field " .. (i - 2) .. " is empty") end
	eq(#f, 25, "nothing after the note")
	T.clean(w)
end)

test("driver list A: the community copy and the whisper copy carry the note too", function()
	local w, d = online()
	d.W.Char().driverNote = NOTE
	w:advance(10)
	local BM = d.W.Mod("Net.Beacons")
	local b = BM.beaconFor(nil)
	ok(b, "control: a beacon")
	-- community: the copy is built by the same beaconArgs; record what CX.send is given
	local CX = d.W.Mod("Net.Community").CX
	local sent
	local realSend, realIndex = CX.send, d.W.CommunityIndex
	CX.send = function(kind, ...) sent = { kind = kind, n = select("#", ...), ... } return true end
	d.W.CommunityIndex = function() return 1 end
	CX.beacon(b, true)
	CX.send, d.W.CommunityIndex = realSend, realIndex
	ok(sent and sent.kind == "D", "a community D was made")
	eq(sent[23], NOTE, "community D field 23")
	eq(sent.n, 23, "23 fields")
	for i = 17, 22 do eq(sent[i], "", "community field " .. i .. " empty") end
	-- whisper fallback
	w:addBot("Dan Miller", { spot = "Orgrimmar", class = "MAGE" })
	ok(BM.whisperBeacon("Dan Miller", b), "queued")
	w:advance(3)
	local list = T.msgs(w, "D", ANITA, "WHISPER")
	ok(#list > 0, "a whispered D")
	eq(T.fields(list[#list])[25], NOTE, "whisper D field 23")
	T.clean(w)
end)

test("driver list A: no note: the D is byte for byte what it was, 16 fields", function()
	local w, d = online()
	w:advance(10)
	local none = bare(lastD(w, d).text)
	eq(#T.fields({ text = none }), 18, "kind, protocol and 16 fields")
	d.W.Char().driverNote = NOTE
	w:advance(10)
	ok(bare(lastD(w, d).text) ~= none, "control: the note changes the D")
	d.W.Char().driverNote = nil
	w:advance(10)
	eq(bare(lastD(w, d).text), none, "the note removed: the same bytes again")
	d.W.Char().driverNote = ""
	w:advance(10)
	eq(bare(lastD(w, d).text), none, "an empty note: the same bytes")
	T.clean(w)
end)

-- the longest D any driver can make today, plus a rank and an average, and the note
local function worst(w, d, note)
	local W, DR = d.W, d.W.Drive
	local badge = ""
	for id in pairs(W.BADGE_BY_ID or {}) do if #id > #badge then badge = id end end
	d.env.GetRealmName = function() return string.rep("R", 40) end
	local ver, flag = W.VERSION, W.EmblemFlag
	W.VERSION = "2.3.10-beta12"
	W.EmblemFlag = function() return "0" end
	local dest, service, summoner = string.rep("D", 32), "Quick Summons Every Hour", "Abcdefghijkl Mnopqrstuvwx"
	local real = DR.NetBeacon
	DR.NetBeacon = function()
		local b = real()
		if not b then return nil end
		b.dest, b.service, b.price, b.state, b.team, b.seats, b.queue = dest, service, 99999999, "paused", 3, 40, 40
		b.summoner, b.danger, b.dangerSecs, b.showPass, b.badge = summoner, 2, 3600, true, badge
		b.mapID, b.x, b.y = 99999, 1, 1
		b.avgSummon, b.rank = 900, 99999
		return b
	end
	W.Char().driverNote = note
	W.SendBeacon(true) w:advance(1)
	local list = T.msgs(w, "D", ANITA)
	local e = list[#list]
	DR.NetBeacon, W.VERSION, W.EmblemFlag = real, ver, flag
	return e, dest, service, summoner
end

test("driver list A: the worst-case D with the longest note is at most 250 bytes with its number and the note is in it", function()
	local w, d = online()
	local max = d.W.DriverList.NOTE_MAX
	local note = LONG:sub(1, max)
	ok(#LONG >= max, "setup: a note as long as NOTE_MAX")
	local e, dest, service, summoner = worst(w, d, note)
	local f = T.fields(unnumbered(e))
	ok(#e.text <= 250, "the longest D is " .. #e.text .. " bytes with its number")
	eq(f[3], dest, "the dest whole")
	eq(f[8], service, "the service whole")
	eq(f[17], string.rep("R", 32), "the realm whole")
	eq(f[19], summoner, "the summoner whole")
	eq(f[23], "900", "the average whole")
	eq(f[24], "99999", "the rank whole")
	-- (in this worst case the order number takes its bytes from the end of the note: the note gives way first)
	local sent = f[25] or ""
	eq(sent, note:sub(1, #sent), "the note is the start of hers")
	ok(#sent >= #note - 8, "and no more than the number's bytes short (" .. #sent .. " of " .. #note .. ")")
	eq(d.W.DriverList.Full(), false, "not full")
	T.clean(w)
end)

test("driver list A: a note pushed past the limit is left out of that beacon, every other field whole, and Full() says so", function()
	local w, d = online()
	local DL = d.W.DriverList
	local was = DL.NOTE_MAX
	DL.NOTE_MAX = 60 -- (a test knob: the cap is lower in the game; this makes the worst case overflow)
	local note = string.rep("Free summons ", 5):sub(1, 60):gsub(" $", "")
	local e, dest, service, summoner = worst(w, d, note)
	DL.NOTE_MAX = was
	local f = T.fields(unnumbered(e))
	ok(#e.text <= 250, "the D is " .. #e.text .. " bytes with its number")
	eq(f[25], nil, "the note is not in it")
	eq(f[3], dest, "the dest whole")
	eq(f[8], service, "the service whole")
	eq(f[17], string.rep("R", 32), "the realm whole")
	eq(f[19], summoner, "the summoner whole")
	eq(f[23], "900", "the average whole")
	eq(f[24], "99999", "the rank whole")
	eq(#f, 24, "fields up to 22")
	eq(DL.Full(), true, "Full() reports the beacon is full")
	T.clean(w)
end)

test("driver list A: W.Encode with a note keeps every other field whole", function()
	local w, d = online()
	local args = { string.rep("D", 32), "99999", "1000", "1000", "99999999", "Quick Summons Every Hour", "paused", "3", "40", "H",
		"2.3.10", "ab", "40", "1", string.rep("R", 32), "0", "Abcdefghijkl Mnopqrstuvwx", "2:3600", "1", "0", "900", "99999", LONG }
	local text = d.W.Encode("D", unpack(args))
	eq(text, "D~" .. d.W.PROTO .. "~" .. table.concat(args, "~"), "every field exactly as given")
	ok(#text <= 250, "and within 250 bytes: " .. #text)
	T.clean(w)
end)

test("driver list A: an older D (16 or 22 fields) is listed with no note; field 23 is read; a later D without it clears it", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	inject(w, "Old Sixteen", with())
	inject(w, "Old Twentytwo", with({ [19] = "", [20] = "", [21] = "", [22] = "", [23] = "45", [24] = "7" }, 24))
	ok(r.W.drivers["old sixteen"], "heard (16 fields)")
	ok(r.W.drivers["old twentytwo"], "heard (22 fields)")
	eq(r.W.drivers["old sixteen"].note, nil, "no note (16)")
	eq(r.W.drivers["old twentytwo"].note, nil, "no note (22)")
	eq(r.W.drivers["old twentytwo"].avgSummon, 45, "control: field 21 still read")
	local f = with({ [19] = "", [20] = "", [21] = "", [22] = "", [23] = "", [24] = "", [25] = NOTE }, 25)
	inject(w, "New Writer", f)
	eq(r.W.drivers["new writer"].note, NOTE, "field 23 read onto d.note")
	inject(w, "New Writer", with())
	eq(r.W.drivers["new writer"].note, nil, "a later D without it clears the note")
	T.clean(w)
end)

test("driver list A: a spammy note is refused on the driver side and dropped on the rider side; non-ASCII is cut whole", function()
	local w, d = online()
	local DL = d.W.DriverList
	for _, bad in ipairs({ "Visit www.goldshop.com", "http://x.y/z", "|cffff0000Free|r rides", "|TInterface\\Icons\\x:16|t hi", "Join discord now" }) do
		local s, why = DL.CleanNote(bad)
		eq(s, nil, "refused: " .. bad)
		ok(why, "with a reason: " .. bad)
	end
	local s, why = DL.CleanNote("Buy 100000 gold 5000g cheap")
	eq(s, nil, "gold-seller digits refused")
	ok(why, "with a reason")
	local fine = DL.CleanNote("Free for guildies, back 22:00!")
	eq(fine, "Free for guildies, back 22:00!", "a plain note passes")
	local cut = DL.CleanNote("Caf\195\169 \195\169\195\169\195\169 summons aujourd'hui s'il vous plait merci")
	ok(cut and #cut <= DL.NOTE_MAX, "cut to the byte limit")
	ok(not cut:find("[\128-\255]"), "no half characters left")
	eq(DL.CleanNote(""), nil, "empty is no note")
	-- driver side: a spammy note is never sent
	d.W.Char().driverNote = "Visit www.goldshop.com"
	w:advance(10)
	eq(#T.fields(unnumbered(lastD(w, d))), 18, "no field 23 for a refused note")
	-- rider side: dropped
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	for i, bad in ipairs({ "www.goldshop.com", "|cffff0000Free|r", string.rep("a", 49) }) do
		local f = with({ [19] = "", [20] = "", [21] = "", [22] = "", [23] = "", [24] = "", [25] = bad }, 25)
		inject(w, "Bad Writer", f)
		ok(r.W.drivers["bad writer"], "heard (" .. i .. ")")
		eq(r.W.drivers["bad writer"].note, nil, "dropped: " .. bad)
	end
	T.clean(w)
end)

test("driver list A: a note change sends no extra beacon: it rides the next regular one", function()
	local w, d = online()
	w:advance(20)
	local n0 = #T.msgs(w, "D", ANITA)
	d.W.Char().driverNote = NOTE
	w:advance(3)
	eq(#T.msgs(w, "D", ANITA), n0, "no beacon of its own for the note")
	d.W.Char().driverNote = "Back at nine"
	w:advance(3)
	eq(#T.msgs(w, "D", ANITA), n0, "still none for a second change")
	w:advance(80)
	local list = T.msgs(w, "D", ANITA)
	ok(#list > n0, "a regular beacon went out")
	eq(T.fields(list[#list])[25], "Back at nine", "and it carries the latest note")
	T.clean(w)
end)
