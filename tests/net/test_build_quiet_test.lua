-- Tests of the test-build marker (Net.Update): a test install is marked by one toc line that the published
-- zip never has. A marked build keeps W.VERSION (Leylines and every version gate read it), but what it SENDS says
-- "a.b.c-dev", which an older Wuber's strict parse ignores, so the founder's test build never makes other players
-- think a newer Wuber is out. A marked build also does not take the founder's word alone. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local function mark(c) c.testBuild = true end

-- the founder's driver (marked or not) and a 2.6.3 rider in one world; the founder is online
local function world(marked)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { version = "2.6.3" })
	d.W.VERSION = "2.6.4"
	if marked then mark(d) end
	T.settle(w)
	T.goOnline(d)
	w:advance(1)
	return w, d, r
end

test("test build: a marked founder says a.b.c-dev on the wire, W.VERSION stays 2.6.4, a 2.6.3 client does not trust it", function()
	local w, d, r = world(true)
	eq(d.W.VERSION, "2.6.4", "W.VERSION is untouched")
	eq(d.W.IsTestBuild(), true, "the marker is read")
	eq(d.W.WireVersion(), "2.6.4-dev", "what is sent")
	local D = T.msgs(w, "D", ANITA, "CHANNEL")
	ok(#D > 0, "the founder's beacon went out")
	eq(T.fields(D[#D])[13], "2.6.4-dev", "the beacon's version field")
	eq(r.W.NewerVersion(), nil, "the 2.6.3 client was not told a newer Wuber is out")
	eq(r.W.Mod("Net.Update").count(), 0, "nobody was counted either")
	ok(r.W.drivers["anita lift"], "the beacon itself was still heard")
	T.clean(w)
end)

test("test build: a published (unmarked) founder still makes a 2.6.3 client trust the newer version", function()
	local w, d, r = world(false)
	eq(d.W.IsTestBuild(), false, "no marker")
	eq(d.W.WireVersion(), "2.6.4", "the plain number")
	local D = T.msgs(w, "D", ANITA, "CHANNEL")
	eq(T.fields(D[#D])[13], "2.6.4", "the beacon's version field")
	eq(r.W.NewerVersion(), "2.6.4", "the founder alone is believed")
	T.clean(w)
end)

test("test build: every version gate still reads the marked build as its number (Leylines, portal, kitchen)", function()
	local w, d, r = world(true)
	local drv = r.W.drivers["anita lift"]
	ok(drv, "heard")
	ok(r.W.VerAtLeast(drv.ver, "2.6.4"), "Leylines' MIN_VER 2.6.4 holds for " .. tostring(drv.ver))
	ok(r.W.VerAtLeast(drv.ver, "2.3.0"), "the 2.3.0 gates hold")
	eq(r.W.VerAtLeast(drv.ver, "2.6.5"), false, "and it is not newer than it is")
	eq(d.W.VerAtLeast(d.W.VERSION, "2.6.4"), true, "its own number")
	T.clean(w)
end)

test("test build: a ride request from a marked founder says a.b.c-dev too", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, ANITA, { version = "2.6.4" })
	local d = T.driver(w, BOB, { netOnly = true })
	d.W.VERSION = "2.6.3"
	mark(r)
	T.settle(w)
	T.goOnline(d)
	w:advance(1)
	local ride = r.W.RequestRide(BOB)
	ok(ride, "a ride")
	w:advance(1)
	local R = T.msgs(w, "R", ANITA)
	ok(#R > 0, "the request went out")
	eq(T.fields(R[1])[8], "2.6.4-dev", "R field 6")
	eq(d.W.NewerVersion(), nil, "the 2.6.3 driver is not told a newer Wuber is out")
	T.clean(w)
end)

test("test build: a marked client does not take the founder's word alone (two different players are needed)", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = "2.6.4" })
	mark(r)
	T.settle(w)
	local W = r.W
	eq(W.HeardVersion(W.Key(ANITA), "2.6.5"), true, "heard")
	eq(W.NewerVersion(), nil, "the founder alone is not enough on a marked build")
	eq(W.HeardVersion(W.Key(BOB), "2.6.5"), true, "a second player")
	eq(W.NewerVersion(), "2.6.5", "two different players are believed")
	T.clean(w)
	-- the same without the marker: the founder alone is believed
	local w2 = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r2 = T.rider(w2, TESTCHAR, { version = "2.6.4" })
	T.settle(w2)
	r2.W.HeardVersion(r2.W.Key(ANITA), "2.6.5")
	eq(r2.W.NewerVersion(), "2.6.5", "unmarked: the founder alone")
	T.clean(w2)
end)

test("test build: the source toc (what the published zip is built from) carries no marker", function()
	local toc = T.readFile(T.dir .. "/../Wuber/Wuber.toc")
	ok(type(toc) == "string" and #toc > 0, "Wuber.toc readable")
	ok(not toc:find("X-Wuber-Test-Build", 1, true), "no test-build marker in the source toc")
end)
