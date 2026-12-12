-- Tests for "No player named" at the source: names that are offline already when they are passed on.
-- Real traffic (11 and 12 December 2026): every client had 2 to 7 hidden whispers a minute answered "No player named". Most
-- went to names somebody else passed on: a K's "seen N minutes ago" names (two in three names of a K), and the eight names
-- a founder's client hands every asker from its directory of the last 30 days. What these pin:
--   1. A name passed on as seen 15 minutes ago or longer is not asked on that word; a younger one and a name heard just
--      now are, as before. A "seen N minutes ago" name whose whisper bounced here is not taken again until she is heard.
--   2. A founder's client passes on only drivers heard in the last 20 minutes who have not closed or bounced since.
--   3. A driver whose whisper bounced, or who said she closed, is in no K of this client until she is heard again.
--   4. A saved driver last heard over a day ago is left alone for 30 minutes after her first bounce (a favourite, and a
--      driver at a watched place and a driver heard today, for 5 as before), and the rounds of a closed window do not ask her: she is asked when the
--      player looks.
--   5. The search for a driver to keep a list with does not ask a bounced name again while her longer back-off runs.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA, BOB, TESTCHAR = T.ANITA, T.BOB, T.TESTCHAR
-- WUBER_LIST_SEED=n runs the file with another seed for the world's random numbers (a sweep before a push: the hosted
-- runners draw other numbers).
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5
local D_OPEN = "D~1~Gadgetzan~1446~515~285~5000~Rides~open~1~1~H~2.6.3"

-- the whispers that left a client for one player since a place in the log (kind nil: any)
local function whispersTo(w, from, target, since, kind)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target
			and (not kind or e.text == kind or e.text:find("^" .. kind .. "~")) then
			n = n + 1
		end
	end
	return n
end

-- the last K a client whispered to one player since a place in the log, as a set of its names (nil: none left)
local function namesTold(w, from, target, since)
	local set
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and e.target == target and e.text:find("^K~") then
			set = {}
			local n = 0
			for f in (e.text .. "~"):gmatch("([^~]*)~") do
				n = n + 1
				if n > 2 and f ~= "" then set[f] = true end
			end
		end
	end
	return set
end

local function gone(w, name)
	local p = w:addBot(name)
	p.online = false
	return p
end

test("bounce source: a name passed on as seen 15 minutes ago or longer is not asked; a younger one and a live one are", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	w:addBot("Peer One")
	gone(w, "Old Name")
	gone(w, "Edge Name")
	gone(w, "Young Name")
	gone(w, "Live Name")
	a.W.UI.Toggle(true) -- (a closed window confirms nobody)
	w:advance(5)
	local mark = #w.addonLog
	w:inject("Peer One", "K~1~Live Name~Young Name:5~Edge Name:15~Old Name:240", "WHISPER", a)
	w:advance(1)
	local un = a.W.fallback.unconfirmed
	ok(un[a.W.Key("Live Name")] ~= nil, "a name heard just now waits to be asked")
	ok(un[a.W.Key("Young Name")] ~= nil, "and one seen 5 minutes ago")
	eq(un[a.W.Key("Edge Name")], nil, "one seen 15 minutes ago does not")
	eq(un[a.W.Key("Old Name")], nil, "nor one seen 4 hours ago")
	w:advance(30)
	eq(whispersTo(w, TESTCHAR, "Old Name", mark), 0, "no whisper to the name seen 4 hours ago")
	eq(whispersTo(w, TESTCHAR, "Edge Name", mark), 0, "none to the name seen 15 minutes ago")
	eq(whispersTo(w, TESTCHAR, "Live Name", mark, "Q"), 1, "the live name was asked")
	eq(whispersTo(w, TESTCHAR, "Young Name", mark, "Q"), 1, "and the young one")
	T.clean(w)
end)

test("bounce source: a 'seen N minutes ago' name that bounced here is not taken again; passed on as heard just now she is", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	w:addBot("Peer One")
	local p = gone(w, "Young Name")
	local key = a.W.Key("Young Name")
	local fb = a.W.fallback
	a.W.UI.Toggle(true)
	w:advance(5)
	w:inject("Peer One", "K~1~Young Name:5", "WHISPER", a)
	w:advance(30)
	ok(fb.bounced[key] ~= nil, "she was asked and her name bounced")
	eq(fb.unconfirmed[key], nil, "she is set aside")
	-- 31 minutes on the 30 minutes of "set aside" are over; her row of bounces is still kept
	a.W.UI.Toggle(false)
	w:advance(31 * 60)
	ok(fb.bounced[key] ~= nil, "(the row of her bounces is still there)")
	local mark = #w.addonLog
	a.W.UI.Toggle(true)
	w:advance(5)
	w:inject("Peer One", "K~1~Young Name:3", "WHISPER", a)
	w:advance(30)
	eq(fb.unconfirmed[key], nil, "seen 3 minutes ago by somebody else: not taken, she bounced here")
	eq(whispersTo(w, TESTCHAR, "Young Name", mark), 0, "and not whispered")
	-- (guard) a peer who heard her just now is believed: she may be back
	p.online = true
	w:inject("Peer One", "K~1~Young Name", "WHISPER", a)
	w:advance(1)
	ok(fb.unconfirmed[key] ~= nil, "passed on as heard just now: she waits to be asked again")
	T.clean(w)
end)

test("bounce source: a founder's client passes on only drivers heard in the last 20 minutes", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = SEED })
	local a = T.rider(w, ANITA)
	T.settle(w)
	local W = a.W
	ok(W.AmFounder(), "(a founder's client)")
	local NETK = W.Mod("Net.Base").NETK
	eq(NETK.DIRECTORY_FRESH, 1200, "20 minutes")
	local stamp = a.env.time()
	W.db.directory = W.db.directory or {}
	local function entry(name, ago)
		W.db.directory[W.Key(name)] = { name = name, lastSeen = stamp - ago }
	end
	entry("Fresh Lock", 300)
	entry("Edge Lock", 1150)
	entry("Hour Lock", 3700)
	entry("Day Lock", 86400 * 2)
	entry("Month Lock", 86400 * 20)
	for i = 1, 20 do entry("Past Lock" .. string.char(96 + i), 86400 * 3 + i * 3600) end
	local seen = {}
	for _ = 1, 6 do -- (the window moves on at every call: six calls would have walked through all 25)
		for _, name in ipairs(W.DirectoryNames("nobody")) do seen[name] = true end
	end
	ok(seen["Fresh Lock"], "a driver heard 5 minutes ago is passed on")
	ok(seen["Edge Lock"], "and one heard 19 minutes ago")
	eq(seen["Hour Lock"], nil, "not one heard an hour ago")
	eq(seen["Day Lock"], nil, "nor two days ago")
	eq(seen["Month Lock"], nil, "nor 20 days ago")
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	eq(n, 2, "only the two")
	-- the directory itself keeps everybody (30 days)
	eq(W.PruneDirectory(), 25, "all 25 are still in the directory")
	-- what an asker is told
	w:addBot("Asker One")
	local mark = #w.addonLog
	w:inject("Asker One", "Q~1~0", "WHISPER", a)
	w:advance(4)
	local told = namesTold(w, ANITA, "Asker One", mark)
	ok(told ~= nil, "the asker got names")
	if told then
		ok(told["Fresh Lock"] and told["Edge Lock"], "the two heard lately")
		for name in pairs(told) do
			ok(name == "Fresh Lock" or name == "Edge Lock", "nobody else (" .. name .. ")")
		end
	end
	T.clean(w)
end)

test("bounce source: a founder's client stops passing on a driver who closed or whose whisper bounced, until she is heard again", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = SEED })
	local a = T.rider(w, ANITA)
	T.settle(w)
	local W = a.W
	local function told(name)
		for _ = 1, 3 do
			for _, n in ipairs(W.DirectoryNames("nobody")) do
				if n == name then return true end
			end
		end
		return false
	end
	local p = w:addBot("Shut Lock", { spot = "Gadgetzan" })
	w:addBot("Left Lock", { spot = "Gadgetzan" })
	w:inject("Shut Lock", D_OPEN, "WHISPER", a)
	w:inject("Left Lock", D_OPEN, "WHISPER", a)
	w:advance(2)
	ok(told("Shut Lock") and told("Left Lock"), "two drivers who just said they are open are passed on")
	-- one says she closed
	w:inject("Shut Lock", "X~1", "WHISPER", a)
	w:advance(1)
	ok(not told("Shut Lock"), "the one who closed is not")
	ok(told("Left Lock"), "the other still is")
	ok(W.db.directory[W.Key("Shut Lock")] ~= nil, "(she stays in the directory)")
	w:inject("Shut Lock", D_OPEN, "WHISPER", a)
	w:advance(1)
	ok(told("Shut Lock"), "open again: passed on again")
	-- one logs off without a word, and a whisper to her bounces
	w:player("Left Lock").online = false
	W.SendTo("Left Lock", "Q", 0)
	w:advance(3)
	ok(W.Mod("Net.Base").away(W.Key("Left Lock"), a.env.GetTime()), "(her name bounced)")
	ok(not told("Left Lock"), "the one whose whisper bounced is not passed on")
	ok(p.online and told("Shut Lock"), "the open one still is")
	T.clean(w)
end)

test("bounce source: a driver whose whisper bounced, or who closed, is in no K of this client", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = a.W
	local fb = W.fallback
	local gossip = W.Mod("Net.Discovery").gossipNames
	local function inK(name)
		for _, n in ipairs(gossip("nobody")) do
			if n == name then return true end
		end
		return false
	end
	local p = w:addBot("New Lock", { spot = "Gadgetzan" })
	w:addBot("Shut Lock", { spot = "Gadgetzan" })
	w:inject("New Lock", D_OPEN, "WHISPER", a)
	w:inject("Shut Lock", D_OPEN, "WHISPER", a)
	w:advance(2)
	ok(inK("New Lock") and inK("Shut Lock"), "two drivers heard just now are names for a K")
	p.online = false
	W.SendTo("New Lock", "Q", 0)
	w:advance(3)
	ok(fb.bounced[W.Key("New Lock")] ~= nil, "(her name bounced)")
	ok(not inK("New Lock"), "the one whose whisper bounced is no longer passed on")
	w:inject("Shut Lock", "X~1", "WHISPER", a)
	w:advance(1)
	ok(not inK("Shut Lock"), "nor the one who said she closed")
	-- heard again: a name again
	p.online = true
	w:inject("New Lock", D_OPEN, "WHISPER", a)
	w:advance(1)
	ok(inK("New Lock"), "her own word makes her a name for a K again")
	T.clean(w)
end)

test("bounce source: a saved driver last heard over a day ago is left alone 30 minutes after her first bounce", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = a.W
	local fb = W.fallback
	W.db.seenDrivers = W.db.seenDrivers or {}
	local function saved(name, ago)
		gone(w, name)
		W.db.seenDrivers[W.Key(name)] = { name = name, addr = name, at = a.env.time() - ago }
	end
	saved("Week Lock", 5 * 86400)
	saved("Today Lock", 3600)
	saved("Dear Lock", 5 * 86400)
	W.ToggleFav(W.Key("Dear Lock"))
	ok(W.IsFav(W.Key("Dear Lock")), "(a favourite)")
	saved("Watch Lock", 5 * 86400)
	W.db.seenDrivers[W.Key("Watch Lock")].place = "Booty Bay"
	W.ToggleWatch("Booty Bay")
	ok(W.IsWatched("Booty Bay"), "(a watched place)")
	gone(w, "Never Lock")
	local function firstBounce(name)
		ok(W.SendTo(name, "Q", 0), name .. ": the question goes")
		w:advance(2)
		local row = fb.bounced[W.Key(name)]
		return row and row.till and (row.till - a.env.GetTime()) or 0
	end
	local left = firstBounce("Week Lock")
	ok(left > 1795 and left <= 1800, "last heard 5 days ago: 30 minutes (got " .. string.format("%.0f", left) .. ")")
	left = firstBounce("Today Lock")
	ok(left > 295 and left <= 300, "last heard an hour ago: 5 minutes as before (got " .. string.format("%.0f", left) .. ")")
	left = firstBounce("Dear Lock")
	ok(left > 295 and left <= 300, "a favourite: 5 minutes as before (got " .. string.format("%.0f", left) .. ")")
	left = firstBounce("Watch Lock")
	ok(left > 295 and left <= 300, "last seen at a place the player watches: 5 minutes as before (got " .. string.format("%.0f", left) .. ")")
	left = firstBounce("Never Lock")
	ok(left > 295 and left <= 300, "a name never saved: 5 minutes as before (got " .. string.format("%.0f", left) .. ")")
	T.clean(w)
end)

test("bounce source: with the window closed an open driver's rounds do not ask a saved driver last heard days ago", function()
	local w = T.newWorld({ seed = SEED })
	local d = T.driver(w, BOB, { spot = "Ratchet" })
	T.settle(w)
	local W = d.W
	W.db.seenDrivers = W.db.seenDrivers or {}
	local function saved(name, ago)
		gone(w, name)
		W.db.seenDrivers[W.Key(name)] = { name = name, addr = name, at = d.env.time() - ago }
	end
	T.goOnline(d)
	w:advance(20) -- (the round of going online is over: what follows are the rounds of a closed window)
	saved("Week Lock", 5 * 86400)
	saved("Today Lock", 3600)
	local mark = #w.addonLog
	w:advance(11 * 60)
	eq(whispersTo(w, BOB, "Week Lock", mark), 0, "the driver last heard 5 days ago was not whispered in 11 minutes")
	ok(whispersTo(w, BOB, "Today Lock", mark, "Q") >= 1, "the one heard an hour ago was asked, as before")
	-- (guard) the player presses "Ping drivers": everybody she knows is asked
	W.WhisperRound("full", true)
	w:advance(15)
	eq(whispersTo(w, BOB, "Week Lock", mark, "Q"), 1, "a press of Ping drivers asks her")
	T.clean(w)
end)

test("bounce source: the search for a list driver leaves a bounced name alone for her whole back-off", function()
	local w = T.newWorld({ seed = SEED })
	local a = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = a.W
	if not (W.RINGS_ON and W.RINGS_LISTS_ON) then T.clean(w) return end
	gone(w, "Home Maybe")
	local key = W.Key("Home Maybe")
	W.db.seenDrivers = W.db.seenDrivers or {}
	W.db.seenDrivers[key] = { name = "Home Maybe", addr = "Home Maybe", at = a.env.time() - 1200 }
	local mark = #w.addonLog
	a.W.UI.Toggle(true)
	-- 28 minutes with the window open: she is the only name this client knows, and she is not playing
	local row
	for _ = 1, 28 * 12 do
		w:advance(5)
		row = W.fallback.bounced[key] or row
	end
	ok(row ~= nil, "her name bounced")
	local n = whispersTo(w, TESTCHAR, "Home Maybe", mark)
	ok(n >= 1 and n <= 2, "whispered at the start and once after 5 minutes, then left alone for 30 (" .. n .. " whispers in 28 minutes)")
	T.clean(w)
end)
