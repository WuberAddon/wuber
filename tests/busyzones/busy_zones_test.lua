-- tests/busyzones/busy_zones_test.lua: the busy-zone hint for drivers (2.6.0): Net.BusyZones (the riders heard asking
-- for a driver in the last 10 minutes, each counted once, grouped by the zone of the place their request named) and the
-- Drive page's line (UI.Driver.Demand's drawBusy), with a probe of the line's tooltip. Nothing new is sent.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB, ANA, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.ANA, T.BEA, T.CAL

test("busyzones: contract (registered, deps, header, public names); idle with nobody heard", function()
	local W, w, r, Mod = T.contract("Net.BusyZones", "tests/busyzones/busy_zones_test.lua", {
		["W.BusyZones"] = "table", ["W.BusyZones.Heard"] = "function", ["W.BusyZones.Summary"] = "function",
		["W.BusyZones.ZoneOf"] = "function", ["W.BusyZones.Clear"] = "function", ["W.BusyZones.WINDOW"] = "number",
		["W.BusyZones.MAX"] = "number", ["Mod.rows"] = "function",
	})
	ok(Mod, "W.Mod(\"Net.BusyZones\")")
	eq(W.BusyZones.WINDOW, 600, "an ask counts for 10 minutes")
	eq(W.BusyZones.Summary(), nil, "nobody asked: nothing")
	T.clean(w)
end)

test("busyzones: zones come only from a known place: a city is its own zone, a town the zone it stands in", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local BZ = r.W.BusyZones
	eq(BZ.ZoneOf("Orgrimmar"), "Orgrimmar", "a city")
	eq(BZ.ZoneOf("org"), "Orgrimmar", "a city's other name")
	eq(BZ.ZoneOf("Ratchet"), "The Barrens", "a town: its zone")
	eq(BZ.ZoneOf("Gadgetzan"), "Tanaris", "a town: its zone")
	eq(BZ.ZoneOf("Free gold here"), nil, "free text: no zone")
	eq(BZ.ZoneOf(""), nil, "empty: no zone")
	eq(BZ.ZoneOf(nil), nil, "none: no zone")
	T.clean(w)
end)

-- a driver in Undercity with riders asking it: Q by whisper and over the channel, R by whisper
local function driverHearing()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity" })
	T.settle(w)
	return w, d, d.W
end

test("busyzones: Q and R heard: each rider counted once, grouped by the zone the R named, a Q names none", function()
	local w, d, W = driverHearing()
	local BZ = W.BusyZones
	BZ.Clear()
	local sent = #w.addonLog
	w:inject(BOB, "Q~1", "CHANNEL")
	w:inject(ANA, "Q~1", "WHISPER", d)
	w:inject(ANA, "R~1~anarid~Orgrimmar~5000", "WHISPER", d)
	w:inject(BEA, "R~1~bearid~Orgrimmar~5000", "WHISPER", d)
	w:inject(BEA, "Q~1", "WHISPER", d) -- a later Q keeps the zone her R named
	w:inject(CAL, "R~1~calrid~Ratchet~5000", "WHISPER", d)
	w:inject(CAL, "R~1~calrid~Ratchet~5000", "WHISPER", d) -- the same rider again: still one
	local s = BZ.Summary()
	ok(s, "riders heard")
	eq(s.riders, 4, "Bob, Ana, Bea and Cal: each once")
	eq(#s.zones, 2, "two zones")
	eq(s.zones[1].zone, "Orgrimmar", "the most riders first") eq(s.zones[1].riders, 2, "Ana and Bea")
	eq(s.zones[2].zone, "The Barrens", "Ratchet's zone") eq(s.zones[2].riders, 1, "Cal")
	-- the driver's own answers to those asks are the old ones (D, N...); BusyZones itself sends nothing
	local before = #w.addonLog
	BZ.Summary()
	BZ.Heard("dan plain", "Orgrimmar")
	BZ.Summary()
	eq(#w.addonLog, before, "reading and recording send nothing")
	ok(#w.addonLog >= sent, "(the log only grows)")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("busyzones: an ask counts for 10 minutes after the rider's last one", function()
	local w, d, W = driverHearing()
	local BZ = W.BusyZones
	BZ.Clear()
	w:inject(BOB, "Q~1", "CHANNEL")
	w:advance(300)
	w:inject(ANA, "R~1~anarid~Orgrimmar~5000", "WHISPER", d)
	eq(BZ.Summary().riders, 2, "both within 10 minutes")
	w:advance(301)
	local s = BZ.Summary()
	eq(s.riders, 1, "Bob's Q is over 10 minutes old")
	eq(s.zones[1].zone, "Orgrimmar", "Ana's stays")
	w:inject(ANA, "Q~1", "WHISPER", d) -- asks again: her 10 minutes start again, her zone too old soon
	w:advance(400)
	s = BZ.Summary()
	eq(s.riders, 1, "Ana asked again")
	eq(#s.zones, 0, "her R is over 10 minutes old: no zone is claimed for her any more")
	w:advance(201)
	eq(BZ.Summary(), nil, "nobody in the last 10 minutes: hidden")
	T.clean(w)
end)

test("busyzones: known drivers, hidden and blocked players and my own crew are not counted; my own echo neither", function()
	local w, d, W = driverHearing()
	local BZ = W.BusyZones
	BZ.Clear()
	eq(BZ.Heard(W.myKey or "anita lift", "Orgrimmar"), false, "my own key")
	w:inject(BOB, "Q~1", "CHANNEL")
	w:inject(ANA, "Q~1", "CHANNEL")
	w:inject(BEA, "Q~1", "CHANNEL")
	w:inject(CAL, "Q~1", "CHANNEL")
	eq(BZ.Summary().riders, 4, "four heard")
	W.drivers["bob stone"] = W.drivers["bob stone"] or { state = "open", name = BOB }
	W.db.hidden = W.db.hidden or {}
	W.db.hidden["bea jones"] = true
	W.db.drive.blocklist = W.db.drive.blocklist or {}
	W.db.drive.blocklist["cal brown"] = { reason = "test" }
	eq(BZ.Summary().riders, 1, "a driver, a hidden and a blocked player left out")
	W.Char().captain = "Ana Smith"
	eq(BZ.Summary(), nil, "my own crew left out: nobody")
	W.Char().captain = ""
	T.clean(w)
end)

test("busyzones: at most MAX riders are kept (the oldest go first)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local BZ = r.W.BusyZones
	BZ.Clear()
	for i = 1, BZ.MAX + 5 do
		BZ.Heard("rider" .. i .. " test")
		w:advance(0.1)
	end
	local n = 0
	for _ in pairs(r.W.Mod("Net.BusyZones").rows()) do n = n + 1 end
	eq(n, BZ.MAX, "the cap")
	ok(r.W.Mod("Net.BusyZones").rows()["rider1 test"] == nil, "the oldest went")
	ok(r.W.Mod("Net.BusyZones").rows()["rider" .. (BZ.MAX + 5) .. " test"] ~= nil, "the newest stays")
	T.clean(w)
end)

-- the Drive page: a selling driver with the console open
local function console(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.IsOpen = function() return true end
	DR.Sorted = function() return {} end
	W.Driver.ReachState = function() return nil end -- (riders can see the driver: under a red card the header's count is not there, the older line counts)
	W.BusyZones.Clear()
	if not o.wide and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	W.Driver.RefreshNow()
	return w, a, W, DR
end

-- (3.0) the header of an open driver counts the riders; the line under it says the rest, and the older line is away
local function counts(a, text)
	local n = 0
	for _, t in ipairs(a:visibleTexts()) do if t:find(text, 1, true) then n = n + 1 end end
	return n
end

test("busyzones: the Drive page line: hidden with nobody, then the riders and the busiest zone; a tap-free tip says what it knows", function()
	local w, a, W = console()
	local D = W.Driver
	local v = D.ui.console
	ok(not (v.busy and v.busy:IsShown()), "nobody asked: no line")
	W.BusyZones.Heard("bob stone")
	D.RefreshNow()
	ok(v.busy and T.H.visible(v.busy), "the line shows")
	eq(v.busy.text.wuberText, "1 Wuber player checked for drivers", "one player checking")
	eq(v.busy.sub.wuberText, "", "no zone known, and no quiet checking line when asking == 0")
	W.BusyZones.Heard("ana smith", "Orgrimmar")
	W.BusyZones.Heard("bea jones", "org")
	W.BusyZones.Heard("cal brown", "Ratchet")
	D.RefreshNow()
	eq(counts(a, "3 riders asked for a ride in the last 10 minutes"), 1, "the riders asking, in the header")
	eq(counts(a, "3 riders"), 1, "and nowhere else")
	ok(not v.busy:IsShown(), "the older line is away")
	local line = v.parts.asked
	ok(line and T.H.visible(line), "the line under the header shows")
	eq(v.askedNote.wuberText, "2 of them to Orgrimmar · 1 Wuber player checked for drivers", "the busiest zone, and one player checking")
	ok(line:GetTop() <= v.openHeader:GetBottom() + 0.5, "under the count")
	local qCard = (v.stayCard and v.stayCard:IsShown()) and v.stayCard or v.empty
	ok(line:GetBottom() > qCard:GetTop(), "above the riders")
	-- the probe: pointing at the line shows its tip, which says where the zone comes from
	local S = T.H.state
	S[line].scripts.OnEnter(line)
	local card = a.env.WuberTip
	ok(card and card:IsShown() and W.Theme.TipOwner() == line, "its tip card shows")
	eq(card.title.words, "Riders looking", "the tip's title")
	ok(tostring(card.lines[1].words):find("does not know where riders stand", 1, true), "the tip is honest: " .. tostring(card.lines[1].words))
	S[line].scripts.OnLeave(line)
	-- 10 minutes later: gone
	w:advance(601)
	D.RefreshNow()
	ok(not v.busy:IsShown() and not line:IsShown(), "gone after 10 minutes")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("busyzones: the line on the unfolded console too; never for a helper or in raid summons", function()
	local w, a, W = console({ wide = true })
	local D = W.Driver
	if W.UI.WindowWide then W.UI.WindowWide(true) end
	W.BusyZones.Heard("ana smith", "Orgrimmar")
	D.RefreshNow()
	local v = D.ui.console
	local line = v.parts.asked
	ok(line and T.H.visible(line), "the line shows unfolded")
	eq(counts(a, "1 rider asked for a ride in the last 10 minutes"), 1, "its words, in the header")
	eq(v.askedNote.wuberText, "1 of them to Orgrimmar", "its zone")
	W.Drive.Role = function() return "helper" end
	D.RefreshNow()
	ok(not T.H.visible(line) and not (v.busy and T.H.visible(v.busy)), "a helper: no line")
	W.Drive.Role = function() return "driver" end
	W.Drive.Mode = function() return "raid" end
	D.RefreshNow()
	ok(not T.H.visible(line) and not (v.busy and T.H.visible(v.busy)), "raid summons: no line")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("busyzones: the line's words are translated in every language file (and Russian's few form)", function()
	local keys = {
		"%d rider asked for a summon in the last 10 minutes",
		"%d riders asked for a summon in the last 10 minutes",
		"%d+ riders asked for a summon in the last 10 minutes",
		"%d Wuber player checked for drivers",
		"%d Wuber players checked for drivers",
		"%d+ Wuber players checked for drivers",
		"%d of them to %s",
		"Riders looking",
		"Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it.",
	}
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local src = T.readFile(T.dir .. "/../Wuber/Locales/" .. loc .. ".lua")
		ok(src, loc)
		for _, k in ipairs(keys) do
			local line = "\nL[" .. string.format("%q", k) .. "] = "
			ok(src:find(line, 1, true), loc .. " translates " .. k)
		end
	end
	local ru = T.readFile(T.dir .. "/../Wuber/Locales/ruRU.lua")
	ok(ru:find('\nL["plural few: %d riders asked for a summon in the last 10 minutes"] = ', 1, true), "ruRU: asking few")
	ok(ru:find('\nL["plural few: %d Wuber players checked for drivers"] = ', 1, true), "ruRU: checking few")
end)

test("busyzones: 250 distinct Q senders count as 250; 2100 distinct Q senders show 2000+", function()
	local w, a, W = console()
	local D = W.Driver
	local v = D.ui.console
	local BZ = W.BusyZones
	eq(BZ.MAX, 2000, "MAX raised to 2000")
	for i = 1, 250 do
		BZ.Heard("qsender" .. i .. " test")
	end
	local s250 = BZ.Summary()
	eq(s250.checking, 250, "250 Q senders counted")
	eq(s250.asking, 0, "0 asking")
	D.RefreshNow()
	eq(v.busy.text.wuberText, "250 Wuber players checked for drivers", "250 shown on Drive page")
	for i = 251, 2100 do
		BZ.Heard("qsender" .. i .. " test")
	end
	local s2100 = BZ.Summary()
	eq(s2100.checking, 2000, "capped at 2000")
	ok(s2100.capped, "capped flag set")
	D.RefreshNow()
	eq(v.busy.text.wuberText, "2000+ Wuber players checked for drivers", "2000+ shown on Drive page")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("busyzones: 3 R and 40 Q-only; rider sending both R and Q counted once as asking; zone counts only R places", function()
	local w, a, W = console()
	local D = W.Driver
	local v = D.ui.console
	local BZ = W.BusyZones
	for i = 1, 3 do
		BZ.Heard("rsender" .. i .. " test", i <= 2 and "Orgrimmar" or "Ratchet")
	end
	-- rsender1 also sends Q: still counted once, as asking
	BZ.Heard("rsender1 test")
	-- qsender1 sends Q first, then R: counted once, as asking
	for i = 1, 40 do
		BZ.Heard("qonly" .. i .. " test")
	end
	local s = BZ.Summary()
	eq(s.asking, 3, "3 asking")
	eq(s.checking, 40, "40 checking")
	eq(s.riders, 43, "43 total")
	eq(#s.zones, 2, "two zones from R places only")
	eq(s.zones[1].zone, "Orgrimmar", "Orgrimmar first")
	eq(s.zones[1].riders, 2, "2 to Orgrimmar")
	D.RefreshNow()
	eq(counts(a, "3 riders asked for a ride in the last 10 minutes"), 1, "asking line")
	eq(v.askedNote.wuberText, "2 of them to Orgrimmar · 40 Wuber players checked for drivers", "zone and checking line")
	-- qonly1 now sends an R: moves from checking to asking
	BZ.Heard("qonly1 test", "Undercity")
	local s2 = BZ.Summary()
	eq(s2.asking, 4, "qonly1 moved to asking")
	eq(s2.checking, 39, "checking decremented")
	eq(s2.riders, 43, "total unchanged")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("busyzones: plural forms n = 1, 2, 5, 21 for every new key in English and Russian", function()
	local w = T.newWorld()
	local c = T.rider(w)
	local W = c.W
	local function checkPlurals(loc, n, wantAsk, wantCheck)
		W.Locale.Use(loc)
		eq(W.Plural(n, "%d rider asked for a summon in the last 10 minutes", "%d riders asked for a summon in the last 10 minutes"), wantAsk, loc .. " ask " .. n)
		eq(W.Plural(n, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers"), wantCheck, loc .. " check " .. n)
	end
	checkPlurals("enUS", 1, "1 rider asked for a summon in the last 10 minutes", "1 Wuber player checked for drivers")
	checkPlurals("enUS", 2, "2 riders asked for a summon in the last 10 minutes", "2 Wuber players checked for drivers")
	checkPlurals("enUS", 5, "5 riders asked for a summon in the last 10 minutes", "5 Wuber players checked for drivers")
	checkPlurals("enUS", 21, "21 riders asked for a summon in the last 10 minutes", "21 Wuber players checked for drivers")
	local wRu = T.newWorld()
	local cRu = wRu:addClient(T.ANITA, { spot = "Orgrimmar", locale = "ruRU", languageOn = true, addons = { "Wuber" } })
	for _, n in ipairs({ 1, 2, 5, 21 }) do
		local a = cRu.W.Plural(n, "%d rider asked for a summon in the last 10 minutes", "%d riders asked for a summon in the last 10 minutes")
		local k = cRu.W.Plural(n, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers")
		ok(a:find(tostring(n), 1, true), "ruRU ask " .. n .. ": " .. a)
		ok(k:find(tostring(n), 1, true), "ruRU check " .. n .. ": " .. k)
	end
	T.clean(wRu)
	T.clean(w)
end)

test("busyzones B8: accepted rider is not counted; served 9 min ago is not counted; served 11 min ago who asks again is counted", function()
	local w, d, W = driverHearing()
	local BZ = W.BusyZones
	BZ.Clear()
	W.Drive.SetOpen(true)
	w:advance(1)
	-- Ana asks for Undercity (where the driver is): driver's queue accepts her
	w:inject(ANA, "R~1~anarid~Undercity~10000", "WHISPER", d)
	w:advance(0.1)
	ok(W.Drive.customers and W.Drive.customers["ana smith"], "Ana is in the driver's queue")
	eq(BZ.Summary(), nil, "accepted rider is not counted")
	-- Ana is served (paid & logged), then leaves the queue
	W.Drive.LogRide(50000, ANA, "t", 50000)
	W.SendStage("anarid", "done", ANA)
	local c = W.Drive.customers and W.Drive.customers["ana smith"]
	if c then W.Drive.Remove(c, "done") end
	-- 9 minutes later she asks again: still not counted
	w:advance(540)
	w:inject(ANA, "Q~1", "WHISPER", d)
	eq(BZ.Summary(), nil, "served 9 minutes ago: not counted")
	-- 11 minutes after being served (2 more minutes) she asks again: counted
	w:advance(120)
	w:inject(ANA, "Q~1", "WHISPER", d)
	eq(BZ.Summary() and BZ.Summary().riders, 1, "served 11 minutes ago who asks again: counted")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("busyzones 2.9.2: rolling 60-min counts-only buckets survive /reload, expire >60m, cap at 80 places, store zero player names", function()
	local w, d, W = driverHearing()
	local BZ = W.BusyZones
	BZ.Clear()
	eq(BZ.WINDOW, 600, "existing 10-min WINDOW unchanged")
	eq(BZ.WINDOW_LONG, 3600, "60-min long window constant")
	ok(type(BZ.HourByPlace) == "function", "BZ.HourByPlace exists")

	-- Hear R asks across the current 10-min bucket
	w:inject(ANA, "R~1~anarid~Thunder Bluff~20000", "WHISPER", d)
	w:inject(BEA, "R~1~bearid~tb~20000", "WHISPER", d)
	-- Same rider repeating in same 10-min bucket counts once
	w:inject(ANA, "R~1~anarid~Thunder Bluff~20000", "WHISPER", d)
	-- Q with no place is not placed in HourByPlace
	w:inject(BOB, "Q~1", "CHANNEL")
	-- Unknown place text is not placed in HourByPlace
	BZ.Heard("cal brown", "Free gold spam")

	local h1 = BZ.HourByPlace()
	eq(h1["Thunder Bluff"], 2, "two distinct riders asked for Thunder Bluff")
	eq(h1["Free gold spam"], nil, "unknown place ignored")

	-- Verify W.db.bzBuckets stores ZERO player names or keys
	ok(type(W.db.bzBuckets) == "table", "W.db.bzBuckets persisted")
	for bId, tbl in pairs(W.db.bzBuckets) do
		ok(type(bId) == "number", "numeric bucket id")
		ok(type(tbl) == "table", "bucket table")
		for k, v in pairs(tbl) do
			ok(type(k) == "string" and type(v) == "number", "counts-only canonical place -> number")
			ok(not k:lower():find("ana", 1, true) and not k:lower():find("bea", 1, true) and not k:lower():find("smith", 1, true), "zero player names in bzBuckets: " .. k)
		end
	end

	-- Advance 25 minutes: 10-min BZ.Summary() is nil, but 60-min BZ.HourByPlace() still has Thunder Bluff = 2
	w:advance(1500)
	eq(BZ.Summary(), nil, "10-min summary expired as before")
	eq(BZ.HourByPlace()["Thunder Bluff"], 2, "60-min bucket still retains counts")

	-- Simulate real /reload on the same world: 60-min buckets persist in W.db.bzBuckets
	d = w:reload(d)
	W = d.W
	BZ = W.BusyZones
	local hReload = BZ.HourByPlace()
	eq(hReload["Thunder Bluff"], 2, "60-min counts survive /reload")

	-- Advance past 60 minutes from original ask: bucket pruned
	w:advance(2500)
	eq(BZ.HourByPlace()["Thunder Bluff"], nil, "buckets older than 60 min are dropped")

	-- Cap at 80 canonical places across the ring
	BZ.Clear()
	local places = W.PLACES or {}
	local added = 0
	for _, p in ipairs(places) do
		if type(p) == "table" and type(p.name) == "string" and p.name ~= "" then
			BZ.Heard("cap" .. added .. " test", p.name)
			added = added + 1
			if added >= 95 then break end
		end
	end
	if added > 80 then
		local hCap = BZ.HourByPlace()
		local distinct = 0
		for _ in pairs(hCap) do distinct = distinct + 1 end
		ok(distinct <= 80, "capped at 80 canonical places (got " .. distinct .. ")")
	end

	-- Corrupted SavedVariables entries (non-canonical names, out-of-range counts) are sanitized on read
	local bId = next(W.db.bzBuckets)
	if bId then
		W.db.bzBuckets[bId]["EvilPlayerName"] = 5
		W.db.bzBuckets[bId]["Thunder Bluff"] = 5000
		local sanitized = BZ.HourByPlace()
		eq(sanitized["EvilPlayerName"], nil, "non-canonical SavedVariables key stripped")
		ok((sanitized["Thunder Bluff"] or 0) <= 999, "corrupted count clamped <= 999")
	end

	-- Serialized W.db.bzBuckets stays < 4096 bytes
	local function serLen(v)
		local ty = type(v)
		if ty == "string" then return #string.format("%q", v) end
		if ty == "number" or ty == "boolean" then return #tostring(v) end
		if ty ~= "table" then return 0 end
		local len = 2
		for k, x in pairs(v) do len = len + serLen(k) + serLen(x) + 3 end
		return len
	end
	local bytes = serLen(W.db.bzBuckets)
	ok(bytes < 4096, "serialized W.db.bzBuckets < 4096 bytes (got " .. bytes .. ")")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
