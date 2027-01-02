-- (4.2.1) The last Wuber never says that a newer one is out, in the chat or in Settings, and clears what older releases saved for that line.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR, BOB, BEA, CAL = T.ANITA, T.TESTCHAR, T.BOB, T.BEA, T.CAL
local OLD = { Wuber = { updateNotes = true, newer = { ver = "4.2.2", at = H.EPOCH, sure = H.EPOCH, told = { ver = "4.2.2", at = H.EPOCH - 200000 } } } }

local function quiet(r, told, what)
	eq(#told, 0, what .. ": nothing told")
	ok(not r:said("is out"), what .. ": no line in the chat")
	eq(r.W.db.newer, nil, what .. ": nothing saved")
	eq(r.W.lastError, nil, what .. ": no error: " .. tostring(r.W.lastError))
end

test("421 no update line: the founder, drivers and riders name a newer version: nothing is told or saved; Settings says the usual", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = "4.2.1" })
	T.settle(w)
	local told = r:toldOfNewer()
	for _, ver in ipairs({ "4.2.2", "4.3.0", "5.0.0" }) do
		for _, who in ipairs({ ANITA, BOB, BEA, CAL }) do
			w:inject(who, "D~1~Ratchet~1413~500~500~20000~~open~1~0~~" .. ver, "CHANNEL")
			w:advance(0.5)
		end
		w:inject(CAL, "R~1~AbCdEf~Ratchet~20000~0~1~" .. ver, "WHISPER", r)
		w:advance(60)
	end
	quiet(r, told, "heard from four")
	r.W.UI.Toggle(true)
	r.W.UI.Show("settings")
	w:advance(1)
	eq(#r:findText("is out. Get it", true, true), 0, "not in Settings")
	local saved = w:logout(r)
	local again = T.rider(w, TESTCHAR, { version = "4.2.1", saved = saved })
	w:advance(60)
	ok(not again:said("is out"), "nor after logging in again")
	T.clean(w)
end)

test("421 no update line: two real drivers on 4.2.2 are listed with their version, and nothing is told", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local a, b = T.driver(w, ANITA), T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR, { version = "4.2.1" })
	a.W.VERSION, b.W.VERSION = "4.2.2", "4.2.2"
	T.settle(w)
	local told = r:toldOfNewer()
	T.goOnline(a)
	T.goOnline(b)
	w:advance(60)
	for _, who in ipairs({ ANITA, BOB }) do
		local d = r.W.drivers[r.W.Key(who)]
		eq(d and d.ver, "4.2.2", who .. " is listed")
	end
	quiet(r, told, "two real drivers")
	T.clean(w)
end)

test("421 no update line: what an older release saved is cleared at login and never told", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR, { version = "4.2.1", saved = OLD })
	local told = r:toldOfNewer()
	T.settle(w)
	w:advance(90)
	quiet(r, told, "saved 4.2.2")
	T.clean(w)
end)

test("421 no update line: a crew's windows that name a newer version are told of nowhere", function()
	local w = T.newWorld()
	local b, c, e = T.driver(w, BOB), T.driver(w, CAL), T.driver(w, BEA)
	b.W.VERSION, c.W.VERSION, e.W.VERSION = "4.2.1", "4.2.2", "4.2.2"
	T.settle(w)
	local told = b:toldOfNewer()
	w:group({ BOB, CAL, BEA })
	w:advance(40)
	quiet(b, told, "two crew windows")
	T.clean(w)
end)

test("421 no update line: a crew mate who names a newer version: no line that this window is the older one, in the chat or in the bug report; an older one is told of", function()
	for _, c in ipairs({ { "4.2.2", false }, { "9.9.9", false }, { "4.2.1", false }, { "4.2.0", true }, { "0.0.0", true } }) do
		local w = T.newWorld()
		local b, e = T.driver(w, BOB), T.driver(w, CAL)
		b.W.VERSION, e.W.VERSION = "4.2.1", c[1]
		T.settle(w)
		b.W.Drive.char().crew = { { name = CAL, role = "lock", app = true } }
		e.W.Drive.char().captain = BOB
		w:group({ BOB, CAL })
		w:advance(40)
		eq(b.W.Drive.apps[b.W.Key(CAL)].version, c[1], "setup: heard " .. c[1])
		eq(b:said("update the older one"), c[2], "the chat, a mate on " .. c[1])
		eq(b.W.Mod("UI.BugText").text():find("update Wuber in every window", 1, true) ~= nil, c[2], "the bug report, a mate on " .. c[1])
		T.clean(w)
	end
end)

-- Only a window that is clearly older is told to update.
for _, ver in ipairs({ "4.2.2", "99.0.0", "5.0", "4.2.1.1", "4.2.1.0", "99.0.0.", "4..3", "4.2.0", "3.0" }) do
	local older = ver == "4.2.0" or ver == "3.0"
	test("421 no update line: a crew member's hello names " .. ver, function()
		local w = T.newWorld()
		local d = T.driver(w, TESTCHAR, { version = "4.2.1" })
		T.rider(w, BOB)
		T.settle(w)
		w:group({ TESTCHAR, BOB })
		w:advance(1)
		d.W.Drive.on = true
		d.W.Drive.char().crew = { { name = BOB, role = "lock" } }
		w:inject(BOB, "HI~1~" .. ver .. "~5~0~1~0~L~WARLOCK~Ratchet~1413", "PARTY", d, "WUBERT")
		w:advance(5)
		ok(d.W.Drive.peers[d.W.Key(BOB)], "the window is linked")
		local told = d:said("update the older one") and true or false
		local report = d.W.Mod("UI.BugText").text()
		eq(told, older, "the chat asks for an update only when that window is older")
		eq(report:find(" runs Wuber ", 1, true) ~= nil, older, "and so does the bug report")
		T.clean(w)
	end)
end
