-- 3.0.0: small places on the driver's side, one test each: what the window says or counts is so.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function solo(o)
	local w = T.newWorld()
	local d = T.driver(w, ANA, o or { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	return w, d, d.W.Drive
end

test("v300 driver gaps: a clicker who takes the gold gets no first fare of a driver", function()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "MAGE", saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BEA, role = "lock", app = true } }, captain = BEA, wizard = true } } } } })
	T.settle(w)
	eq(a.W.Drive.Role(), "helper", "control")
	a.W.Fire("DRIVE_PAID", DAN, 10000, 0, key(ANA), true, "t", 10000)
	eq(a.W.Char().firstFare, nil)
	T.clean(w)
	local w2, d = solo()
	d.W.Fire("DRIVE_PAID", DAN, 10000, 0, key(ANA), true, "t", 10000)
	ok(d.W.Char().firstFare, "control: a driver gets it")
	T.clean(w2)
end)

test("v300 driver gaps: a guild member's chat while closed makes nobody a rider; a ride asked for does", function()
	local w, d, DR = solo()
	d.W.InMyGuild = function(n) return d.W.Key(n) == key(DAN) end
	DR.HeardClosed(key(DAN), "hi, how are you")
	eq((d.W.Char().askedClosed or {})[key(DAN)], nil, "a chat")
	DR.HeardClosed(key(CAL), "hi, how are you")
	ok((d.W.Char().askedClosed or {})[key(CAL)], "control: a stranger's whisper counts")
	DR.HeardClosed(key(DAN), "summon to Ratchet pls")
	ok(d.W.Char().askedClosed[key(DAN)], "a ride")
	T.clean(w)
end)

test("v300 driver gaps: a player whose name is one word is looked up by that name", function()
	local w, d, DR = solo()
	DR.apps["target"] = { place = "Ratchet", map = 1413, at = d.env.GetTime() }
	eq((DR.PlaceOf("target")), "Ratchet", "the player called Target, not whoever is targeted")
	w:addBot(BEA, { spot = "Orgrimmar" })
	w:group({ ANA, BEA })
	w:advance(2)
	eq((DR.PlaceOf("party1")), "Orgrimmar", "a place in the group is still one")
	T.clean(w)
end)

test("v300 driver gaps: another raider with my first name says nothing about my rank", function()
	local w, d, DR = solo()
	local roster = { { "Bea Jones", 2 }, { "Ana", 1 }, { "Ana Smith", 0 } }
	d.W.InGroup = function() return true end
	DR.InRaid, DR.IsLeader = function() return true end, function() return false end
	d.env.UnitIsGroupAssistant, d.env.UnitIsRaidOfficer = nil, nil
	d.env.UnitIsUnit = nil
	d.env.GetRaidRosterInfo = function(i) if roster[i] then return roster[i][1], roster[i][2] end end
	eq((DR.CanRunRaid()), false, "Ana's assist is not mine")
	roster[2][2], roster[3][2] = 0, 1
	eq((DR.CanRunRaid()), true, "my own")
	roster = { { "Bea", 2 }, { "Ana", 1 } }
	eq((DR.CanRunRaid()), true, "first names only, and nobody else has mine")
	T.clean(w)
end)

test("v300 driver gaps: a big crew's hello to the alert window keeps its leader and its version", function()
	local w = T.newWorld()
	local crew = {}
	for i, n in ipairs({ "а", "б", "в", "г", "д" }) do crew[i] = { name = "Имяпользователя" .. n .. " Фамилиядлинная", role = "helper", app = false } end
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", saved = { Wuber = { chars = { [key(ANA)] = { crew = crew, captain = "", wizard = true } } } } })
	w:addBot(BEA)
	T.settle(w)
	a.W.Drive.BellSet(BEA)
	w:advance(3)
	local hello
	for _, m in ipairs(w.addonLog) do if m.prefix == "WUBERT" and tostring(m.text):find("^BH~") then hello = m.text end end
	ok(hello, "a hello went")
	ok(#hello <= 250, "it fits")
	local p = a.W.Split(hello)
	eq(p[5], ANA, "the leader") eq(p[6], a.W.WireVersion(), "the version")
	ok(p[4]:find(key(ANA), 1, true) == 1 and not p[4]:find(",$"), "whole names")
	for name in p[4]:gmatch("[^,]+") do ok(name == key(ANA) or name:find("ная$"), "whole: " .. name) end
	T.clean(w)
end)

test("v300 driver gaps: a tip in two parts that lights the last tier lights it for the time one tip would", function()
	local w, d, DR = solo()
	T.goOnline(d)
	local G = d.W.GLOW
	local function lit(parts)
		d.W.Mod("Drive.Glow").reset()
		d.W.Char().glow = { bars = 9, road = 0, seen = d.env.time(), top = 0, novas = 0 }
		local name = "Tip" .. (#parts == 1 and "one" or "two") .. " Rider"
		local c = DR.Create(name, "arrived", "whisper")
		c.price = 10000
		for _, copper in ipairs(parts) do DR.Do("PAID", name, copper) end
		return d.W.Char().glow.nova
	end
	eq(lit({ 10000 + d.W.BALLER_TIP }), G.NOVA_SECS, "one trade")
	eq(lit({ 11000, d.W.BALLER_TIP }), G.NOVA_SECS, "two trades")
	T.clean(w)
end)

test("v300 driver gaps: the summon's steps are not told to a rider who has landed or left", function()
	local w, d, DR = solo()
	local sent = {}
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:group({ ANA, DAN })
	w:advance(1)
	d.W.SendRitual = function(ride, _, phase) sent[#sent + 1] = phase end
	DR.NetDriver = function() return true end
	local c = DR.customers[key(DAN)] or DR.Create(DAN, "joined", "whisper")
	c.wuberRide, c.wuberBuyer, c.wuberVer = "r1", DAN, "3.0.0"
	DR.KitchenSend(c, "q")
	DR.KitchenSend(c, "t")
	eq(#sent, 1, "control: the second waits")
	w:advance(3)
	eq(#sent, 2, "control: and goes")
	DR.KitchenSend(c, "c")
	w:advance(0.2)
	DR.KitchenSend(c, "h")
	local n = #sent
	DR.SetState(c, "arrived")
	w:advance(3)
	eq(#sent, n, "landed: nothing more")
	T.clean(w)
end)

test("v300 driver gaps: a rider's past rides: two lines of one second are one ride, whichever window wrote first; one answer is kept", function()
	local w, d, DR = solo()
	local l, t = d.W.db.drive.log, d.env.time() - 7200
	l.rides = { t .. ",2000,Dan Miller,Ratchet,t,10000,0" }
	l.team = { t .. ",10000,Dan Miller,Ratchet,Bea Jones,,1" }
	local r = DR.RecentRides(DAN)
	eq(r.total, 1, "one ride")
	eq(r.rides[1].paid, 12000)
	DR.Create(DAN, "joined", "whisper").since = nil -- (as after a /reload)
	local kept
	for i = 1, 20 do
		local name, v = debug.getupvalue(DR.RecentRides, i)
		if name == "recentKept" then kept = v end
	end
	for _ = 1, 20 do DR.RecentRides(DAN) w:advance(1) end
	for i = 1, 20 do
		local name, v = debug.getupvalue(DR.RecentRides, i)
		if name == "recentKept" then kept = v end
	end
	local n = 0
	for _ in pairs(kept) do n = n + 1 end
	eq(n, 1, "answers kept")
	T.clean(w)
end)

test("v300 driver gaps: the longest run of an old rider's rides stays when a late fare is counted first", function()
	local w, _, _ = T.newWorld()
	local r = T.rider(w, DAN, {})
	T.settle(w)
	local late = { at = r.env.time() - 60, driver = ANA, driverKey = key(ANA), dest = "Ratchet", price = 10000, unpaid = true }
	r.W.db.rides = { late }
	r.W.RebuildTotals()
	r.W.db.totals.streak, r.W.db.totals.bestStreak = 9, nil
	ok(r.W.CountLateTrip(late))
	ok((r.W.db.totals.bestStreak or 0) >= 9, "the best is not less than what was there: " .. tostring(r.W.db.totals.bestStreak))
	T.clean(w)
end)

test("v300 driver gaps: what was learnt about the game stays when the game does not name its build", function()
	local w = T.newWorld()
	local r = T.rider(w, DAN, {})
	T.settle(w)
	r.W.db.provenBuild = { ["99999"] = { x = true } }
	r.env.GetBuildInfo = function() end
	r:fire("ADDON_LOADED", "Wuber")
	ok(r.W.db.provenBuild["99999"], "kept")
	T.clean(w)
end)
