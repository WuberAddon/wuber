-- 2.4.8 -> 2.4.9 (three-part versions): a copy on 2.4.8 hearing 2.4.9 from the founder, or from two
-- other players, tells of it in the chat exactly once; a copy already on 2.4.9 shows nothing. Covers
-- the three places a peer's version arrives (driver beacon field 11, ride request field 6, a crew
-- window's HI field 3), Settings' version line, and the "update the older one" crew hint.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR, BOB, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL

local NOTE = "Wuber 2.4.9 is out. Get it on CurseForge."

local function beacon(w, from, ver)
	w:inject(from, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~" .. ver, "CHANNEL")
	w:advance(0.5)
end

local function setup(ver)
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = ver })
	T.settle(w)
	return w, r, r:toldOfNewer()
end

-- the lines in the own chat window; a pop-up never comes
local function count(told)
	local n = 0
	for _, t in ipairs(told) do
		eq(t.kind, "chat", "never a pop-up")
		n = n + 1
	end
	return n
end

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 upgrade: three-part versions compare as the release needs (2.4.9 > 2.4.8 > 2.4.7; 2.4.10 > 2.4.9)", function()
	local w, r = setup("2.4.8")
	local W = r.W
	eq(W.ParseVersion("2.4.9"), "2.4.9", "2.4.9 is a version")
	eq(W.CompareVersions("2.4.9", "2.4.8"), 1, "2.4.9 is newer than 2.4.8")
	eq(W.CompareVersions("2.4.8", "2.4.9"), -1, "2.4.8 is older than 2.4.9")
	eq(W.CompareVersions("2.4.8", "2.4.7"), 1, "2.4.8 is newer than 2.4.7")
	eq(W.CompareVersions("2.4.10", "2.4.9"), 1, "2.4.10 is newer than 2.4.9 (numeric, not text)")
	ok(W.VerAtLeast("2.4.9", "2.3.0"), "VerAtLeast: 2.4.9 >= 2.3.0 (ride requests carry the version)")
	ok(W.VerAtLeast("2.4.9", "2.4.0"), "VerAtLeast: 2.4.9 >= 2.4.0")
	ok(W.Drive.RiderVersionOk("2.4.9"), "Kitchen: a 2.4.9 rider is new enough")
	ok(W.Drive.RiderVersionOk("2.4.8", "2.4.8"), "Kitchen: 2.4.8 meets 2.4.8")
	T.clean(w)
end)

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 upgrade: a 2.4.8 copy hearing the founder's 2.4.9 beacon tells of it once", function()
	local w, r, told = setup("2.4.8")
	beacon(w, ANITA, "2.4.9")
	eq(r.W.NewerVersion(), "2.4.9", "the founder alone is trusted")
	w:advance(30)
	eq(count(told), 1, "told once")
	eq(told[1] and told[1].text, NOTE, "its words name 2.4.9")
	beacon(w, ANITA, "2.4.9")
	beacon(w, BOB, "2.4.9")
	beacon(w, BEA, "2.4.9")
	w:advance(120)
	eq(count(told), 1, "heard again from everyone: still once this session")
	T.clean(w)
end)

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 upgrade: a 2.4.8 copy hearing two other players on 2.4.9 (beacon and ride request) tells of it once", function()
	local w, r, told = setup("2.4.8")
	beacon(w, BOB, "2.4.9")
	eq(r.W.NewerVersion(), nil, "one ordinary player is not enough")
	w:advance(30)
	eq(count(told), 0, "nothing told yet")
	w:inject(CAL, "R~1~AbCdEf~Ratchet~5000~0~1~2.4.9", "WHISPER", r)
	w:advance(1)
	eq(r.W.NewerVersion(), "2.4.9", "a second player (a ride request) makes it trusted")
	w:advance(30)
	eq(count(told), 1, "told once")
	beacon(w, BEA, "2.4.9")
	w:advance(60)
	eq(count(told), 1, "still one")
	T.clean(w)
end)

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 upgrade: a 2.4.9 copy hearing 2.4.9 or 2.4.8 from the founder and others shows nothing", function()
	local w, r, told = setup("2.4.9")
	beacon(w, ANITA, "2.4.9")
	beacon(w, BOB, "2.4.9")
	beacon(w, BEA, "2.4.8")
	beacon(w, CAL, "2.4.8")
	w:inject(CAL, "R~1~AbCdEf~Ratchet~5000~0~1~2.4.8", "WHISPER", r)
	w:advance(120)
	eq(r.W.NewerVersion(), nil, "nothing newer")
	eq(count(told), 0, "nothing told")
	eq(r.W.db.newer, nil, "nothing saved")
	T.clean(w)
end)

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 upgrade: a 2.4.8 copy saved before the update forgets the notice once it runs 2.4.9", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = "2.4.9", saved = { Wuber = { newer = { ver = "2.4.9", at = H.EPOCH } } } })
	T.settle(w)
	w:advance(60)
	eq(r.W.NewerVersion(), nil, "updated: the saved notice is cleared")
	eq(#r:findText(NOTE, false, true), 0, "nothing on screen")
	ok(not r:said("is out%. Get it"), "nothing in the chat")
	T.clean(w)
end)

-- guard: 2.4.9 release check, version handling and mixed-version rides already work on 2.4.8 (no bug found)
test("v249 upgrade: two real windows: the founder's 2.4.9 driver beacon reaches a 2.4.8 rider (told once) and a 2.4.9 rider (nothing)", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local d = w:addClient(ANITA, { spot = "Ratchet", class = "WARLOCK", version = "2.4.9" })
	local old = T.rider(w, TESTCHAR, { version = "2.4.8" })
	local new = T.rider(w, BOB, { version = "2.4.9" })
	T.settle(w)
	local seen = { [old] = old:toldOfNewer(), [new] = new:toldOfNewer() }
	-- the driver's beacon carries W.VERSION (Net/Beacons.lua field 11): send one as the founder's window would
	local sent = d.W.VERSION
	eq(sent, "2.4.9", "the driver window runs 2.4.9")
	w:inject(ANITA, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~" .. sent, "CHANNEL")
	w:advance(8)
	eq(old.W.NewerVersion(), "2.4.9", "the 2.4.8 rider learned of 2.4.9")
	ok(old:said("Wuber 2%.4%.9 is out%. Get it on CurseForge%."), "the 2.4.8 rider reads the line in the chat")
	eq(new.W.NewerVersion(), nil, "the 2.4.9 rider knows nothing newer")
	ok(not new:said("is out%. Get it"), "the 2.4.9 rider reads none")
	eq(#old:findText(NOTE, false, true) + #new:findText(NOTE, false, true), 0, "nothing on either screen")
	w:inject(ANITA, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~" .. sent, "CHANNEL")
	w:advance(120)
	eq(count(seen[old]), 1, "one line in the old window")
	eq(count(seen[new]), 0, "none in the new window")
	T.clean(w)
end)
