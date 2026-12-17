-- Tests of Net.Heading (2.6.3 step 04e: Heading layer, local-only Next stop).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function readFile(path)
	local f = assert(io.open(path, "r"), "cannot open " .. path)
	local s = f:read("*a")
	f:close()
	return s
end

local function loadBareHeading(W, env)
	local src = readFile("Wuber/Net/Heading.lua")
	src = src:gsub("(%-%- %[reader:[^%]]+%])(.-)(%-%- %[/reader:[^%]]+%])", "%1\n%3")
	local fn = assert(loadstring(src, "@Wuber/Net/Heading.lua"))
	if env then setfenv(fn, env) end
	local savedMod = W.Module
	if type(W.modules) == "table" and W.modules["Net.Heading"] then
		W.Module = function() return W.Mod("Net.Heading") end
	end
	local okLoad, err = pcall(fn, "Wuber", W)
	W.Module = savedMod
	if not okLoad then error(err, 0) end
end

local function deepEq(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, v in pairs(a) do
		if not deepEq(v, b[k]) then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

local function copyTable(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do
		out[k] = copyTable(v)
	end
	return out
end

local function setPlayerPos(c, mapID, x, y)
	c.env.C_Map.GetBestMapForUnit = function(unit)
		if unit == "player" then return mapID end
		return nil
	end
	c.env.C_Map.GetPlayerMapPosition = function(m, unit)
		if unit == "player" and m == mapID and x and y then
			return { GetXY = function() return x, y end }
		end
		return nil
	end
end

local function addPlace(c, kind, name, mapID, x, y, zone)
	c.W.PLACES[#c.W.PLACES + 1] = {
		kind = kind,
		name = name,
		mapID = mapID,
		x = x,
		y = y,
		zone = zone,
		names = {},
	}
end

test("net.heading: contract (registered, deps, header, public names, marker slots, no CITY_ZONE/zoneOf)", function()
	local W, w, r, Mod = T.contract("Net.Heading", "tests/net/heading_layer_test.lua", {
		["W.Heading"] = "table",
	})
	ok(Mod, "W.Mod(\"Net.Heading\")")
	eq(type(W.Heading.Register), "function", "W.Heading.Register")
	eq(type(W.Heading.Targets), "function", "W.Heading.Targets")
	eq(type(W.Heading.Best), "function", "W.Heading.Best")
	eq(type(W.Heading.OnChange), "function", "W.Heading.OnChange")

	local src = readFile("Wuber/Net/Heading.lua")
	eq(src:find("CITY_ZONE", 1, true), nil, "no CITY_ZONE in Heading.lua")
	eq(src:find("zoneOf", 1, true), nil, "no zoneOf in Heading.lua")

	local expected = { "polestar", "spf", "rxp", "guidelime", "tomtom", "pin" }
	local pos = 1
	for _, id in ipairs(expected) do
		local openTag = "-- [reader:" .. id .. "]"
		local closeTag = "-- [/reader:" .. id .. "]"
		local s1, e1 = src:find(openTag, pos, true)
		ok(s1 ~= nil, "open marker in order for " .. id)
		local s2, e2 = src:find(closeTag, e1 + 1, true)
		ok(s2 ~= nil, "close marker after open for " .. id)
		-- Verify each marker appears only once
		eq(select(2, src:gsub("%[reader:" .. id .. "%]", "")), 1, "one open marker for " .. id)
		eq(select(2, src:gsub("%[/reader:" .. id .. "%]", "")), 1, "one close marker for " .. id)
		pos = e2 + 1
	end

	T.clean(w)
end)

test("net.heading: fixed precedence order regardless of registration order; unknown/duplicate refused", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)
	r.W.TravelSaved = function() return 300 end

	-- Register in reverse order
	r.W.Heading.Register({ id = "pin", read = function() return { map = 1446, x = 0.515, y = 0.285, far = true } end })
	r.W.Heading.Register({ id = "tomtom", read = function() return { map = 1452, x = 0.615, y = 0.385, far = true } end })
	r.W.Heading.Register({ id = "guidelime", read = function() return { map = 1451, x = 0.505, y = 0.345, far = true } end })
	r.W.Heading.Register({ id = "rxp", read = function() return { map = 1440, x = 0.735, y = 0.610, far = true } end })
	r.W.Heading.Register({ id = "spf", read = function() return { map = 1442, x = 0.475, y = 0.615, far = true } end })
	r.W.Heading.Register({ id = "polestar", read = function() return { map = 1443, x = 0.255, y = 0.715, far = true } end })

	-- Unknown and duplicate refused without error
	r.W.Heading.Register({ id = "unknown_addon", read = function() return { map = 1454, x = 0.5, y = 0.5, far = true } end })
	r.W.Heading.Register({ id = "polestar", read = function() return { map = 1454, x = 0.5, y = 0.5, far = true } end })

	local list = r.W.Heading.Targets()
	eq(#list, 6, "six targets")
	eq(list[1].source, "polestar", "1st polestar")
	eq(list[2].source, "spf", "2nd spf")
	eq(list[3].source, "rxp", "3rd rxp")
	eq(list[4].source, "guidelime", "4th guidelime")
	eq(list[5].source, "tomtom", "5th tomtom")
	eq(list[6].source, "pin", "6th pin")

	T.clean(w)
end)

test("net.heading: read errors and bad types disable reader; out-of-range drops target but keeps reader on", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)

	local throwCalls = 0
	r.W.Heading.Register({
		id = "polestar",
		read = function()
			throwCalls = throwCalls + 1
			error("boom")
		end,
	})

	local badTypeCalls = 0
	r.W.Heading.Register({
		id = "spf",
		read = function()
			badTypeCalls = badTypeCalls + 1
			return { map = 1446, x = "0.515", y = 0.285, far = true }
		end,
	})

	local rangeVal = { map = 1446, x = 1.5, y = 0.285, far = true }
	r.W.Heading.Register({
		id = "rxp",
		read = function() return rangeVal end,
	})

	local list = r.W.Heading.Targets()
	eq(#list, 0, "no valid targets initially")
	eq(throwCalls, 1, "throwing reader called once")
	eq(badTypeCalls, 1, "bad-type reader called once")

	-- Advance past 10s cache TTL: disabled readers are NOT called again; out-of-range reader IS still on
	w:advance(11)
	rangeVal = { map = 1446, x = 0 / 0, y = 0.285, far = true } -- NaN
	eq(#r.W.Heading.Targets(), 0, "NaN x gives no target")
	eq(throwCalls, 1, "throwing reader still off")
	eq(badTypeCalls, 1, "bad-type reader still off")

	w:advance(11)
	rangeVal = { map = 0, x = 0.515, y = 0.285, far = true } -- map 0
	eq(#r.W.Heading.Targets(), 0, "map 0 gives no target")

	w:advance(11)
	rangeVal = { map = 12.5, x = 0.515, y = 0.285, far = true } -- non-integer map
	eq(#r.W.Heading.Targets(), 0, "map 12.5 gives no target")

	w:advance(11)
	rangeVal = { map = 1446, x = 0.515, y = 0.285, far = true } -- now valid!
	list = r.W.Heading.Targets()
	eq(#list, 1, "out-of-range reader stayed on and now returns target")
	eq(list[1].place, "Gadgetzan", "Gadgetzan")

	T.clean(w)
end)

test("net.heading: combat, instance, and nil MyPosition skip reads and return empty", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	local reads = 0
	r.W.Heading.Register({
		id = "polestar",
		read = function()
			reads = reads + 1
			return { map = 1446, x = 0.515, y = 0.285, far = true }
		end,
	})

	-- Combat
	r.env.InCombatLockdown = function() return true end
	eq(#r.W.Heading.Targets(), 0, "combat returns empty")
	eq(reads, 0, "combat makes zero read calls")
	r.env.InCombatLockdown = function() return false end

	-- Instance
	r.env.IsInInstance = function() return true, "party" end
	eq(#r.W.Heading.Targets(), 0, "instance returns empty")
	eq(reads, 0, "instance makes zero read calls")
	r.env.IsInInstance = function() return false, "none" end

	-- nil MyPosition
	r.env.C_Map.GetBestMapForUnit = function() return nil end
	eq(#r.W.Heading.Targets(), 0, "nil MyPosition returns empty")
	eq(reads, 0, "nil MyPosition makes zero read calls")

	T.clean(w)
end)

test("net.heading: 10s read cache and 2s signal throttle", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local reads = 0
	local fireSignal
	r.W.Heading.Register({
		id = "polestar",
		read = function()
			reads = reads + 1
			return { map = 1446, x = 0.515, y = 0.285, far = true }
		end,
		watch = function(fire) fireSignal = fire end,
	})
	r.W.Heading.OnChange(function() end)

	eq(#r.W.Heading.Targets(), 1, "first read")
	eq(reads, 1, "1 read")

	-- Signal within 2s of last read does not allow a second read yet
	fireSignal()
	w:advance(1)
	eq(#r.W.Heading.Targets(), 1, "read 1s after last read")
	eq(reads, 1, "still 1 read (<2s gap)")

	-- Once 2s have elapsed since last read, stale cache refreshes
	w:advance(1.5)
	eq(#r.W.Heading.Targets(), 1, "read >=2s after last read")
	eq(reads, 2, "2 reads after signal + 2s")

	-- Within 10s with no signal, cache is reused
	w:advance(5)
	eq(#r.W.Heading.Targets(), 1, "second read within 10s")
	eq(reads, 2, "still 2 reads (cached)")

	-- Past 10s TTL, cache refreshes without signal
	w:advance(6)
	eq(#r.W.Heading.Targets(), 1, "read past 10s TTL")
	eq(reads, 3, "3 reads after 10s TTL")

	T.clean(w)
end)

test("net.heading: PlaceAt nil, player's own place, same zone, and capital is its own place (263-D34)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	addPlace(r, "town", "Razor Hill", 1411, 0.52, 0.42, "Durotar")

	local target = { map = 1411, x = 0.52, y = 0.42, far = true }
	r.W.Heading.Register({ id = "polestar", read = function() return target end })

	-- PlaceAt nil (empty spot) -> no target
	setPlayerPos(r, 1413, 0.5, 0.5)
	target = { map = 1411, x = 0.99, y = 0.99, far = true }
	eq(#r.W.Heading.Targets(), 0, "PlaceAt nil gives no target")

	-- Same zone (1411 -> Razor Hill on 1411) even with far -> no target
	w:advance(11)
	setPlayerPos(r, 1411, 0.1, 0.1)
	target = { map = 1411, x = 0.52, y = 0.42, far = true }
	local realSaved = r.W.TravelSaved
	r.W.TravelSaved = function() return 119 end
	eq(#r.W.Heading.Targets(), 0, "same map 1411 gives no target even with far")
	r.W.TravelSaved = function() return 120 end
	eq(#r.W.Heading.Targets(), 1, "same map, two minutes saved: a target (2.7.6)")
	r.W.TravelSaved = realSaved

	-- Different zone (1413 -> Razor Hill on 1411) -> target
	w:advance(11)
	setPlayerPos(r, 1413, 0.5, 0.5)
	eq(#r.W.Heading.Targets(), 1, "1413 -> Razor Hill on 1411 is a target")

	-- 263-D34: standing in Durotar (1411), Orgrimmar (1454) CAN be a target
	w:advance(11)
	setPlayerPos(r, 1411, 0.5, 0.5)
	target = { map = 1454, x = 0.5, y = 0.5, far = true }
	local list = r.W.Heading.Targets()
	eq(#list, 1, "1411 -> Orgrimmar (1454) with far is a target")
	eq(list[1].place, "Orgrimmar", "place is Orgrimmar")

	w:advance(11)
	target = { map = 1454, x = 0.5, y = 0.5, seconds = 120 }
	eq(#r.W.Heading.Targets(), 1, "1411 -> Orgrimmar with seconds=120 is a target")

	w:advance(11)
	target = { map = 1454, x = 0.5, y = 0.5 }
	r.W.TravelSaved = function() return 119 end
	eq(#r.W.Heading.Targets(), 0, "1411 -> Orgrimmar with TravelSaved=119 is no target")

	w:advance(11)
	r.W.TravelSaved = function() return 120 end
	eq(#r.W.Heading.Targets(), 1, "1411 -> Orgrimmar with TravelSaved=120 is a target")

	-- Standing in Orgrimmar (1454) -> Razor Hill (1411) with far: target
	w:advance(11)
	setPlayerPos(r, 1454, 0.5, 0.5)
	target = { map = 1411, x = 0.52, y = 0.42, far = true }
	eq(#r.W.Heading.Targets(), 1, "1454 -> Razor Hill (1411) with far is a target")

	-- Standing in Orgrimmar (1454) -> Orgrimmar (1454): no target (player's own place)
	w:advance(11)
	target = { map = 1454, x = 0.5, y = 0.5, far = true }
	eq(#r.W.Heading.Targets(), 0, "1454 -> Orgrimmar is player's own place: no target")

	-- Standing in The Barrens (1413) -> Orgrimmar (1454): target
	w:advance(11)
	setPlayerPos(r, 1413, 0.5, 0.5)
	eq(#r.W.Heading.Targets(), 1, "1413 -> Orgrimmar is a target")

	-- Standing at Ratchet (1413, 0.627, 0.370) -> Ratchet: no target (own place)
	w:advance(11)
	setPlayerPos(r, 1413, 0.627, 0.370)
	target = { map = 1413, x = 0.627, y = 0.370, far = true }
	eq(#r.W.Heading.Targets(), 0, "own place Ratchet gives no target")

	T.clean(w)
end)

test("net.heading: worth-it branches, per-place judgement, merging, and since tracking", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local p1, p2, p3
	local fire1
	r.W.Heading.Register({ id = "polestar", read = function() return p1 end, watch = function(f) fire1 = f end })
	r.W.Heading.Register({ id = "spf", read = function() return p2 end })
	r.W.Heading.Register({ id = "rxp", read = function() return p3 end })
	r.W.Heading.OnChange(function() end)

	-- seconds=119 -> no target; seconds=120 -> target
	p1 = { map = 1446, x = 0.515, y = 0.285, seconds = 119 }
	eq(#r.W.Heading.Targets(), 0, "seconds 119 -> no target")
	w:advance(11)
	p1 = { map = 1446, x = 0.515, y = 0.285, seconds = 120 }
	local list = r.W.Heading.Targets()
	eq(#list, 1, "seconds 120 -> target")
	eq(list[1].since, nil, "first read with no signal -> since is nil")

	-- seconds=30 overrides TravelSaved=600 -> no target
	w:advance(11)
	r.W.TravelSaved = function() return 600 end
	p1 = { map = 1446, x = 0.515, y = 0.285, seconds = 30 }
	eq(#r.W.Heading.Targets(), 0, "seconds 30 overrides TravelSaved 600")

	-- TravelSaved nil -> no target
	w:advance(11)
	r.W.TravelSaved = function() return nil end
	p1 = { map = 1446, x = 0.515, y = 0.285 }
	eq(#r.W.Heading.Targets(), 0, "TravelSaved nil -> no target")

	-- Worth it per place: spf says seconds=60, rxp says nothing at same place -> no target even with TravelSaved=600
	w:advance(11)
	r.W.TravelSaved = function() return 600 end
	p1 = nil
	p2 = { map = 1446, x = 0.515, y = 0.285, seconds = 60 }
	p3 = { map = 1446, x = 0.515, y = 0.285 }
	eq(#r.W.Heading.Targets(), 0, "spf seconds=60 suppresses rxp at same place")

	-- With far from polestar, same place IS a target; handin from second reader merges in
	w:advance(11)
	p1 = { map = 1446, x = 0.515, y = 0.285, far = true, old = true }
	p2 = { map = 1446, x = 0.515, y = 0.285, seconds = 60, handin = true, mark = true }
	p3 = nil
	list = r.W.Heading.Targets()
	eq(#list, 1, "merged into one entry")
	eq(list[1].source, "polestar", "first reader wins source")
	eq(list[1].handin, true, "handin true when second reader said so")
	eq(list[1].mark, false, "mark false when not all said mark")

	-- since: old -> nil; place changes on later read -> set to GetTime()
	w:advance(11)
	p2 = nil
	p1 = { map = 1452, x = 0.615, y = 0.385, far = true } -- changed to Everlook
	list = r.W.Heading.Targets()
	eq(#list, 1, "changed place")
	local tChange = r.env.GetTime()
	eq(list[1].since, tChange, "since set when place changes")

	-- since: set after signal on new place
	w:advance(11)
	fire1()
	p1 = { map = 1446, x = 0.515, y = 0.285, far = true }
	list = r.W.Heading.Targets()
	eq(list[1].since, r.env.GetTime(), "since set after signal")

	T.clean(w)
end)

test("net.heading: Best picks live+driver > live > other+driver > other", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local g1, g2, pinTarget
	local firePin
	r.W.Heading.Register({ id = "polestar", read = function() return g1 end })
	r.W.Heading.Register({ id = "spf", read = function() return g2 end })
	r.W.Heading.Register({ id = "pin", read = function() return pinTarget end, watch = function(f) firePin = f end })
	r.W.Heading.OnChange(function() end)

	local openPlaces = {}
	local function openDriverFor(place)
		return openPlaces[place]
	end

	-- 1. Second guide entry wins when only its place has an open driver
	g1 = { map = 1446, x = 0.515, y = 0.285, far = true } -- Gadgetzan
	g2 = { map = 1452, x = 0.615, y = 0.385, far = true } -- Everlook
	openPlaces = { Everlook = { name = "Lock" } }
	eq(r.W.Heading.Best(openDriverFor).place, "Everlook", "second guide wins with open driver")

	-- 2. First wins when neither or both have one
	openPlaces = {}
	eq(r.W.Heading.Best(openDriverFor).place, "Gadgetzan", "first guide wins when neither has driver")
	openPlaces = { Gadgetzan = { name = "Lock1" }, Everlook = { name = "Lock2" } }
	eq(r.W.Heading.Best(openDriverFor).place, "Gadgetzan", "first guide wins when both have driver")

	-- 3. Pin with since=30s ago and open driver beats guide step with none
	w:advance(11)
	openPlaces = { ["Cenarion Hold"] = { name = "Lock3" } }
	firePin()
	pinTarget = { map = 1451, x = 0.505, y = 0.345, far = true, mark = true }
	r.W.Heading.Targets() -- records pinTarget since = now
	w:advance(30)
	eq(r.W.Heading.Best(openDriverFor).place, "Cenarion Hold", "fresh pin (<10 min) with driver beats guide with none")

	-- 4. Same pin 11 minutes (660s) ago does NOT beat guide step
	w:advance(630)
	eq(r.W.Heading.Best(openDriverFor).place, "Gadgetzan", "stale pin (>10 min) does not beat guide")

	-- 5. Pin with since=nil (old) does not beat guide step
	w:advance(11)
	pinTarget = { map = 1451, x = 0.505, y = 0.345, far = true, mark = true, old = true }
	eq(r.W.Heading.Best(openDriverFor).place, "Gadgetzan", "old pin (since nil) does not beat guide")

	-- 6. With no guide entry, old/nil pin is returned
	w:advance(11)
	g1, g2 = nil, nil
	eq(r.W.Heading.Best(openDriverFor).place, "Cenarion Hold", "old pin returned when no guide entry")

	T.clean(w)
end)

test("net.heading: OnChange login timing, throwing watch, 10 signals/s fold, and combat deferral", function()
	-- Part A: OnChange before login defers watch until OnLogin fires
	local loginCallbacks = {}
	local mockW = {
		Module = function() return {} end,
		Plain = function(v) return v end,
		Num = function(v) return type(v) == "number" and v or nil end,
		Debug = function() end,
		InCombat = function() return false end,
		OnLogin = function(fn) loginCallbacks[#loginCallbacks + 1] = fn end,
		On = function() end,
		After = function(_, fn) fn() end,
	}
	loadBareHeading(mockW)
	local preWatchCalls = 0
	mockW.Heading.Register({
		id = "polestar",
		read = function() return nil end,
		watch = function() preWatchCalls = preWatchCalls + 1 end,
	})
	mockW.Heading.OnChange(function() end)
	eq(preWatchCalls, 0, "watch not called before login")
	for _, fn in ipairs(loginCallbacks) do fn() end
	eq(preWatchCalls, 1, "watch called once at login")

	-- Part B: OnChange after login, throwing watch, 10 signals/s fold, combat deferral
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)
	local watchCalls = 0
	local badWatchCalls = 0
	local fire
	r.W.Heading.Register({
		id = "polestar",
		read = function() return nil end,
		watch = function()
			badWatchCalls = badWatchCalls + 1
			error("watch failed")
		end,
	})
	r.W.Heading.Register({
		id = "spf",
		read = function() return { map = 1446, x = 0.515, y = 0.285, far = true } end,
		watch = function(f)
			watchCalls = watchCalls + 1
			fire = f
		end,
	})

	local notified = 0
	r.W.Heading.OnChange(function() notified = notified + 1 end)
	eq(watchCalls, 1, "watch called once on OnChange after login")
	eq(badWatchCalls, 1, "throwing watch called once")

	-- Reader registered after login + OnChange is watched at once
	local lateWatch = 0
	r.W.Heading.Register({
		id = "rxp",
		read = function() return nil end,
		watch = function() lateWatch = lateWatch + 1 end,
	})
	eq(lateWatch, 1, "late reader watched at once")

	-- 10 signals in 1 second -> 1 listener call
	for _ = 1, 10 do fire() end
	w:advance(0.05)
	eq(notified, 1, "10 signals fold into 1 listener call")

	-- Signal in a fight: no listener call until PLAYER_REGEN_ENABLED, then 1
	w:advance(3)
	r.env.InCombatLockdown = function() return true end
	fire()
	w:advance(0.1)
	eq(notified, 1, "no listener call in combat")
	r.env.InCombatLockdown = function() return false end
	r:fire("PLAYER_REGEN_ENABLED")
	eq(notified, 2, "one listener call when fight ends")

	T.clean(w)
end)

test("net.heading: signal within MIN_READ_GAP of lastReadAt defers flush until fresh read is allowed", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	setPlayerPos(r, 1413, 0.5, 0.5)
	local target = { map = 1446, x = 0.515, y = 0.285, far = true } -- Gadgetzan
	local fire
	r.W.Heading.Register({
		id = "polestar",
		read = function() return target end,
		watch = function(f) fire = f end,
	})

	local notified = 0
	local latestPlace = nil
	r.W.Heading.OnChange(function()
		notified = notified + 1
		local list = r.W.Heading.Targets()
		latestPlace = list[1] and list[1].place or nil
	end)

	-- Initial read sets entry.lastReadAt
	local list0 = r.W.Heading.Targets()
	eq(list0[1].place, "Gadgetzan", "initial read is Gadgetzan")

	-- Signal arrives 0.5s after read (within MIN_READ_GAP = 2s), while lastNotifyAt is old
	w:advance(0.5)
	target = { map = 1451, x = 0.505, y = 0.345, far = true } -- Cenarion Hold
	fire()

	-- Before 2s from lastReadAt elapses, listener must not fire with stale cached data
	w:advance(0.1)
	eq(notified, 0, "no premature flush while read is still throttled")

	-- Once MIN_READ_GAP from lastReadAt elapses, listener fires and sees fresh data
	w:advance(1.5)
	eq(notified, 1, "flushed once after read gap elapsed")
	eq(latestPlace, "Cenarion Hold", "listener sees fresh target after gap")

	T.clean(w)
end)

test("net.heading: nothing stored in W.db, nothing sent, and ForYou unchanged with no reader", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	loadBareHeading(r.W, r.env)

	w:move(r.player.name, "Barrens")
	setPlayerPos(r, 1413, 0.5, 0.5)
	local dbBefore = copyTable(r.W.db)
	local addonBefore = #w.addonLog

	-- Baseline ForYou with no readers registered
	r:setBindLocation("Orgrimmar")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)
	local list0 = r.W.ForYou()
	eq(#list0, 1, "home suggestion")
	eq(list0[1].kind, "home", "kind is home")

	eq(deepEq(r.W.db, dbBefore), true, "W.db unchanged")
	eq(#w.addonLog, addonBefore, "zero addon/chat messages sent")

	-- With a reader registered: ForYou includes at most one "next", ordered before quests and home, capped at 3
	r.W.Heading.Register({
		id = "polestar",
		read = function() return { map = 1446, x = 0.515, y = 0.285, far = true, handin = true } end,
	})
	r:setQuestLog({
		{ title = "Winterspring", isHeader = true },
		{ title = "Q1", isHeader = false },
		{ title = "Tanaris", isHeader = true },
		{ title = "Q2", isHeader = false },
		{ title = "Q3", isHeader = false },
	})
	local list1 = r.W.ForYou()
	eq(#list1, 3, "capped at 3 suggestions")
	eq(list1[1].kind, "next", "next comes before quests and home")
	eq(list1[1].place, "Gadgetzan", "next place is Gadgetzan")
	eq(list1[1].handin, true, "next handin flag forwarded")
	eq(list1[1].source, "polestar", "next source forwarded")
	eq(list1[2].kind, "quests", "quests follow next")

	T.clean(w)
end)
