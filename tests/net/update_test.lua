-- Tests of Net.Update: reading and comparing versions, the address in Help, and what a "-dev" build's number counts as. (4.2.1: the line that
-- a newer Wuber is out is gone: tests/v421/no_update_line_test.lua.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR, BOB, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL

-- a driver's beacon over the channel saying version ver (field 11); more = text after it
local function beacon(w, from, ver, service, more)
	w:inject(from, "D~1~Ratchet~1413~500~500~5000~" .. (service or "") .. "~open~1~0~~" .. ver .. (more or ""), "CHANNEL")
	w:advance(0.5)
end

-- a rider (Wuber) on the network, every time it is told of a newer Wuber recorded
local function setup(opts)
	opts = opts or {}
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	-- a released build's number (this build says "2.3.2-dev", PLAN-2.3.2: the notice is off for it)
	local r = T.rider(w, TESTCHAR, { saved = opts.saved, version = opts.ver or "2.3.0" })
	if opts.realm then r.realm = opts.realm end
	T.settle(w)
	return w, r, r.W.Mod("Net.Update"), r:toldOfNewer()
end

test("net.update: contract (registered, deps, header, public names); idle: nothing saved or shown", function()
	local W, w, r, Mod = T.contract("Net.Update", "tests/net/update_test.lua", {
		["W.ParseVersion"] = "function", ["W.CompareVersions"] = "function", ["W.UPDATE_URL"] = "string",
	})
	eq(W.UPDATE_URL, "curseforge.com/wow/addons/wuber", "the address")
	eq(W.db.newer, nil, "nothing saved")
	eq(W.db.updateNotes, nil, "the setting: nil = on (no saved default)")
	T.clean(w)
end)

test("net.update: parsing - three parts of digits, each 0..99; compare is numeric (2.10.0 > 2.9.0)", function()
	local W, w = T.contract("Net.Update", "tests/net/update_test.lua", {})
	for _, g in ipairs({ { "2.3.1", "2.3.1", 20301 }, { "0.0.0", "0.0.0", 0 }, { "99.99.99", "99.99.99", 999999 },
		{ "2.10.0", "2.10.0", 21000 }, { "02.3.01", "2.3.1", 20301 } }) do
		local v, n = W.ParseVersion(g[1])
		eq(v, g[2], "good: " .. g[1])
		eq(n, g[3], "as a number: " .. g[1])
	end
	for _, s in ipairs({ "", "2.3", "2.3.1.4", "2.3.x", "v2.3.1", "2.3.1-beta", " 2.3.1", "2.3.1 ", "100.0.0", "2.300.1",
		"2..1", ".2.3", "2.3.", "-2.3.1", "2,3,1", "2.3.1\n", "1e2.3.1", "2.3.1.", "\239\188\146.3.1", "2.3.1~9.9.9" }) do
		eq(W.ParseVersion(s), nil, "bad: '" .. s .. "'")
	end
	eq(W.ParseVersion(nil), nil, "nil")
	eq(W.ParseVersion({}), nil, "a table")
	eq(W.CompareVersions("2.10.0", "2.9.0"), 1, "2.10.0 > 2.9.0")
	eq(W.CompareVersions("2.9.0", "2.10.0"), -1, "2.9.0 < 2.10.0")
	eq(W.CompareVersions("2.3.0", "2.3.0"), 0, "the same")
	eq(W.CompareVersions("3.0.0", "2.99.99"), 1, "a major beats any minor")
	eq(W.CompareVersions("2.3.1", "junk"), nil, "not a version: no answer")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (2.9.19) one line a day per account
---------------------------------------------------------------------------

-- Settings open (folded), on the window's section when where = "window"
local function settings(r, w, where)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.OpenSettings(where)
	w:advance(1)
	return r.W.UI.settings, r.W.Mod("UI.Settings.Find")
end

test("net.update: Settings - the read-only address at the end of Help; the footer line", function()
	local w, r = setup()
	local st = settings(r, w)
	r.W.UI.OpenHelp("settings")
	w:advance(1)
	local f = st.help and st.help.urlBox
	ok(f, "the address box (Help page)")
	eq(f.edit:GetText(), "curseforge.com/wow/addons/wuber", "the address")
	f.edit:SetText("something else")
	f.edit:GetScript("OnTextChanged")(f.edit, true)
	eq(f.edit:GetText(), "curseforge.com/wow/addons/wuber", "typing changes nothing")
	ok(f.edit.wuberTip, "a tooltip on the box")
	ok(not st.about:GetText():find("is out", 1, true), "nothing newer: the usual footer")
	-- (4.2.1) the founder says a newer one: the footer stays as it is
	beacon(w, ANITA, "2.3.1")
	r.W.UI.UpdateSettings()
	ok(not st.about:GetText():find("is out", 1, true), "the usual footer still: " .. st.about:GetText())
	T.clean(w)
end)

---------------------------------------------------------------------------
-- PLAN-2.3.2 release rule (BRIEF15, agent A): internal builds say "2.3.2-dev". Every version gate
-- reads it as 2.3.2 (so at least 2.3.0); the update notice's strict a.b.c parse ignores it, ours
-- and a peer's.
---------------------------------------------------------------------------

local DEV = "2.3.2-dev"

test("release rule: this build's W.VERSION is a.b.c or a.b.c-dev, the TOC says the same, and the gates read -dev as its number", function()
	local w = T.newWorld()
	w.asBuilt = true -- (the files' own version, also in a transcript run on a stamped tree)
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	ok(W.VERSION:match("^%d+%.%d+%.%d+$") or W.VERSION:match("^%d+%.%d+%.%d+%-dev$"), "W.VERSION: " .. W.VERSION)
	local toc = T.readFile(T.dir .. "/../Wuber/Wuber.toc") or ""
	eq(toc:match("## Version: ([^\r\n]+)"), W.VERSION, "the TOC's ## Version is W.VERSION")
	eq(W.VerAtLeast(W.VERSION, "2.3.0"), true, "this build passes every 2.3.0 gate")
	for _, g in ipairs({ { DEV, "2.3.0", true }, { DEV, "2.3.2", true }, { DEV, "2.3.3", false }, { "2.3.0-dev", "2.3.0", true },
		{ "2.2.9-dev", "2.3.0", false }, { "2.10.0-dev", "2.9.0", true }, { "2.3.2-rc1", "2.3.0", true }, { "2.3.2-dev.2", "2.3.0", true },
		{ "2.3.2", "2.3.0", true }, { "2.3.0", "2.3.0", true }, { "2.2.3", "2.3.0", false } }) do
		eq(W.VerAtLeast(g[1], g[2]), g[3], g[1] .. " >= " .. g[2])
	end
	for _, bad in ipairs({ "2.3.2-", "-dev", "2.3.x", "2.3.2 dev", "2.3.2-dev-2", "2.3.2-dev~9", "dev", "", "2.3.2-1", "v2.3.2-dev" }) do
		eq(W.VerAtLeast(bad, "2.3.0"), false, "garbled: '" .. bad .. "'")
	end
	eq(W.VerAtLeast(nil, "2.3.0"), false, "nil")
	-- Drive.Kitchen's own parse (the live portal tracker)
	local d = T.driver(w, ANITA, { netOnly = true })
	T.settle(w)
	eq(d.W.Drive.RiderVersionOk(DEV), true, "Kitchen: a 2.3.2-dev rider gets G")
	eq(d.W.Drive.RiderVersionOk("2.2.9-dev"), false, "Kitchen: 2.2.9-dev is too old")
	T.clean(w)
end)

test("release rule: a 2.3.2-dev beacon and a 2.3.2-dev ride request count as 2.3.0 or later; a 2.3.0 driver serves a 2.3.2-dev rider the 2.3.0 way", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	d.W.VERSION, r.W.VERSION = "2.3.0", DEV -- an older released driver, our dev rider
	T.settle(w)
	T.goOnline(d)
	local drv = r.W.drivers["anita lift"]
	ok(drv, "the rider hears the driver")
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "a ride")
	w:advance(1)
	local f = T.fields(T.msgs(w, "R", TESTCHAR)[1])
	eq(f[8], DEV, "R field 6 says 2.3.2-dev")
	eq(d.W.incoming[1].riderVer, "2.3.2", "the driver keeps its number (digits and dots)")
	ok(d.W.AcceptRequest(ride.id, 5), "accepted")
	w:advance(1)
	eq(d.W.SendRitual(ride.id, TESTCHAR, "t", 0, 2, ANITA, 0), true, "the portal tracker's G goes to a 2.3.2-dev rider")
	T.clean(w)
	-- the other way: our 2.3.2-dev driver, a 2.3.0 rider; and our beacon's version field
	local w2 = T.newWorld()
	local d2 = T.driver(w2, ANITA, { netOnly = true })
	local r2 = T.rider(w2)
	d2.W.VERSION, r2.W.VERSION = DEV, "2.3.0"
	T.settle(w2)
	T.goOnline(d2)
	local D = T.msgs(w2, "D", ANITA, "CHANNEL")
	eq(T.fields(D[#D])[13], DEV, "the beacon says 2.3.2-dev")
	local heard = r2.W.drivers["anita lift"]
	eq(heard and heard.ver, "2.3.2", "the rider keeps its number (digits and dots)")
	local ride2 = r2.W.RequestRide("anita lift")
	w2:advance(1)
	ok(d2.W.AcceptRequest(ride2.id, 5), "accepted")
	w2:advance(1)
	eq(d2.W.SendRitual(ride2.id, TESTCHAR, "t", 0, 2, ANITA, 0), true, "a 2.3.0 rider gets G from a 2.3.2-dev driver")
	T.clean(w2)
end)

test("release rule: a suffix after '-' is cut before the digits are kept: a 2.3.3-rc1 beacon and ride request are 2.3.3, never 2.3.31", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	d.W.VERSION, r.W.VERSION = "2.3.3-rc1", "2.3.3-rc1"
	T.settle(w)
	T.goOnline(d)
	local heard = r.W.drivers["anita lift"]
	eq(heard and heard.ver, "2.3.3", "the rider keeps the driver's 2.3.3")
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "a ride")
	w:advance(1)
	eq(d.W.incoming[1] and d.W.incoming[1].riderVer, "2.3.3", "the driver keeps the rider's 2.3.3")
	T.clean(w)
end)

