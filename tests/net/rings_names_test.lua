-- Tests of the names in a K with the ring build on (Net.Rings, hook in Net.Discovery gossipNames): first-hand only.
-- An open driver names her ring members at her place heard first-hand inside the ring's window; any other client names
-- the drivers it heard first-hand in the last 150 s. Never hearsay, never the "seen in the last 24 hours" tail.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local SPOT = "Ratchet"

local function dText(ver, dest) return "D~1~" .. (dest or SPOT) .. "~1413~500~500~5000~~open~1~0~~" .. (ver or "2.6.3") end

-- A bot player (online, silent) who sends the client one D; when it was heard decides the order.
local function hears(w, c, name, dest, ver)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, dText(ver or c.W.VERSION, dest), "WHISPER", c)
end

-- the K the client whispered to one peer: its names, in the order sent
local function kTo(w, from, to)
	local out
	for _, m in ipairs(w:messages("K", from, "WHISPER")) do
		if m.target and m.target:lower() == to:lower() then
			out = {}
			for f in (m.text .. "~"):gmatch("(.-)~") do out[#out + 1] = f end
			table.remove(out, 1) -- the kind
			table.remove(out, 1) -- the protocol
		end
	end
	return out
end

-- a peer whispers a plain Q: the client answers with a K of its names (a moment later)
local function askK(w, c, peer)
	if not w:player(peer) then w:addBot(peer, { spot = SPOT }) end
	w:inject(peer, "Q~1~0", "WHISPER", c)
	w:advance(4)
end

local function client(w, name, kind, rewrite)
	local c
	if kind == "driver" then
		c = R.driver(w, name, { netOnly = true, rewrite = rewrite, spot = SPOT })
	else
		c = R.rider(w, name, { rewrite = rewrite })
	end
	w:splitChannel(c, "copy " .. name)
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	return c
end

test("rings names: an open driver's K names only ring members at her place heard first-hand, freshest first: no hearsay, no old-version driver, no other place, no 24-hour tail", function()
	local w = T.newWorld({ seed = 3 })
	local a = client(w, T.BOB, "driver", R.on)
	a.W.db.seenDrivers[a.W.Key("Long Gone")] = { name = "Long Gone", addr = "Long Gone", at = a.env.time() - 3600 }
	T.settle(w)
	T.goOnline(a)
	hears(w, a, "Dra Test") -- the oldest word
	w:advance(20)
	hears(w, a, "Drb Test", "Orgrimmar") -- a member at another place
	hears(w, a, "Drc Test", SPOT, "2.6.2") -- an older version: no member
	hears(w, a, "Drd Test")
	w:advance(20)
	hears(w, a, "Dre Test") -- the freshest
	-- somebody told her of one more name (hearsay): it is asked, never passed on
	w:inject("Dra Test", "K~1~Hear Say", "WHISPER", a)
	w:advance(30)
	local k = kTo(w, T.BOB, "Zed Peer") -- nobody yet
	eq(k, nil, "no K before the peer asks")
	askK(w, a, "Zed Peer")
	k = kTo(w, T.BOB, "Zed Peer")
	ok(k, "a K went to the peer")
	eq(table.concat(k or {}, "|"), "Dre Test|Drd Test|Dra Test", "her ring members at her place, freshest first")
	for _, n in ipairs(k or {}) do
		ok(not n:find(":", 1, true), "no 'seen long ago' tail: " .. n)
		ok(n ~= "Hear Say" and n ~= "Long Gone" and n ~= "Drb Test" and n ~= "Drc Test", "never " .. n)
	end
	T.clean(w)
end)

test("rings names: a rider's K names only drivers heard first-hand in the last 150 s, freshest first; with the switch off the K is today's (30 minutes and the 24-hour tail)", function()
	local function run(rewrite)
		local w = T.newWorld({ seed = 3 })
		local r = client(w, T.TESTCHAR, "rider", rewrite)
		r.W.db.seenDrivers[r.W.Key("Long Gone")] = { name = "Long Gone", addr = "Long Gone", at = r.env.time() - 3600 }
		T.settle(w)
		hears(w, r, "Dra Test") -- older than 150 s when the K goes
		w:advance(100)
		hears(w, r, "Drb Test")
		w:advance(60)
		hears(w, r, "Drc Test")
		w:inject("Drc Test", "K~1~Hear Say", "WHISPER", r) -- hearsay
		w:advance(70) -- Dra 230 s, Drb 130 s, Drc 70 s
		askK(w, r, "Zed Peer")
		local k = kTo(w, T.TESTCHAR, "Zed Peer")
		T.clean(w)
		return k
	end
	local on = run(R.on)
	eq(table.concat(on or {}, "|"), "Drc Test|Drb Test", "on: the drivers heard first-hand in the last 150 s, freshest first")
	local off = run(R.keep)
	local text = table.concat(off or {}, "|")
	ok(text:find("Dra Test", 1, true), "off: today's K still names a driver heard 4 minutes ago (" .. text .. ")")
	ok(text:find("Long Gone:", 1, true), "off: and the 24-hour tail")
	ok(not text:find("Hear Say", 1, true), "never hearsay, with the switch off or on")
end)

test("rings names: a name that came in a K is never put in a K, also after she answered once she is first-hand like any driver", function()
	local w = T.newWorld({ seed = 3 })
	local r = client(w, T.TESTCHAR, "rider", R.on)
	T.settle(w)
	w:addBot("Hear Say", { spot = SPOT })
	hears(w, r, "Dra Test")
	w:inject("Dra Test", "K~1~Hear Say", "WHISPER", r)
	w:advance(20)
	ok(r.W.Mod("Net.Base").fb.unconfirmed["hear say"], "the name waits as unconfirmed")
	askK(w, r, "Zed Peer")
	local k = kTo(w, T.TESTCHAR, "Zed Peer")
	eq(table.concat(k or {}, "|"), "Dra Test", "only the driver she heard herself")
	-- she answers with her own D: now she is first-hand
	hears(w, r, "Hear Say")
	w:advance(5)
	w:advance(620) -- past the 10-minute gap per peer, the first-hand name is fresh again
	hears(w, r, "Hear Say")
	hears(w, r, "Dra Test")
	askK(w, r, "Zed Peer")
	local k2 = kTo(w, T.TESTCHAR, "Zed Peer")
	eq(table.concat(k2 or {}, "|"), "Dra Test|Hear Say", "after her own D she is named like anybody heard first-hand (" .. table.concat(k2 or {}, "|") .. ")")
	T.clean(w)
end)

test("rings names: with the switch on the list of drivers heard first-hand is still pruned (nothing grows all session)", function()
	local w = T.newWorld({ seed = 3 })
	local r = client(w, T.TESTCHAR, "rider", R.on)
	T.settle(w)
	local B = r.W.Mod("Net.Base")
	B.fb.direct["old timer"] = { name = "Old Timer", at = B.now() - 5000 }
	B.fb.direct["fresh one"] = { name = "Fresh One", at = B.now() - 10 }
	local k = r.W.Mod("Net.Rings").names("nobody")
	eq(B.fb.direct["old timer"], nil, "an entry older than the 30-minute window is dropped when the names are made")
	ok(B.fb.direct["fresh one"], "a fresh one stays")
	eq(table.concat(k, "|"), "Fresh One", "and is named")
	T.clean(w)
end)
