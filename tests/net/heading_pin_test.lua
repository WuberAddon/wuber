-- Tests of Net.Heading map pin reader (2.6.3 step 04f: C_Map.GetUserWaypoint).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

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

local function installWriteCounters(r)
	local counts = {
		setWaypoint = 0,
		clearWaypoint = 0,
		setSuperTracked = 0,
		setSuperTrackedOther = 0,
	}
	r.env.C_Map.SetUserWaypoint = function() counts.setWaypoint = counts.setWaypoint + 1 end
	r.env.C_Map.ClearUserWaypoint = function() counts.clearWaypoint = counts.clearWaypoint + 1 end
	r.env.C_SuperTrack = {
		SetSuperTrackedUserWaypoint = function() counts.setSuperTracked = counts.setSuperTracked + 1 end,
		SetSuperTrackedQuestID = function() counts.setSuperTrackedOther = counts.setSuperTrackedOther + 1 end,
		SetSuperTrackedMapPin = function() counts.setSuperTrackedOther = counts.setSuperTrackedOther + 1 end,
	}
	return counts
end

local function assertZeroWrites(counts, label)
	eq(counts.setWaypoint, 0, label .. ": SetUserWaypoint never called")
	eq(counts.clearWaypoint, 0, label .. ": ClearUserWaypoint never called")
	eq(counts.setSuperTracked, 0, label .. ": SetSuperTrackedUserWaypoint never called")
	eq(counts.setSuperTrackedOther, 0, label .. ": other C_SuperTrack.Set* never called")
end

test("net.heading.pin: missing GetUserWaypoint is silent; no pin gives none; far town gives one next suggestion and clears", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	local counts = installWriteCounters(r)
	setPlayerPos(r, 1413, 0.5, 0.5) -- The Barrens
	r.W.TravelSaved = function() return 300 end

	-- 1. C_Map.GetUserWaypoint missing: silent, empty
	local origGet = r.env.C_Map.GetUserWaypoint
	r.env.C_Map.GetUserWaypoint = nil
	eq(#r.W.Heading.Targets(), 0, "missing GetUserWaypoint returns empty")
	eq(#r.W.ForYou(), 0, "missing GetUserWaypoint gives no ForYou suggestion")

	-- Restore GetUserWaypoint, advance past 10s cache TTL
	r.env.C_Map.GetUserWaypoint = origGet
	w:advance(11)

	-- 2. No pin: none
	r.userWaypoint = nil
	eq(#r.W.Heading.Targets(), 0, "no pin returns empty")

	-- 3. Pin on a far town Wuber lists in another zone (Gadgetzan on Tanaris 1446)
	w:advance(11)
	r.userWaypoint = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	local targets = r.W.Heading.Targets()
	eq(#targets, 1, "far town pin produces 1 target")
	eq(targets[1].source, "pin", "target source is pin")
	eq(targets[1].place, "Gadgetzan", "target place is Gadgetzan")
	eq(targets[1].mark, true, "every target carries mark = true")

	local fy = r.W.ForYou()
	eq(#fy, 1, "ForYou returns 1 suggestion")
	eq(fy[1].kind, "next", "ForYou suggestion kind is next")
	eq(fy[1].place, "Gadgetzan", "ForYou suggestion place is Gadgetzan")
	eq(fy[1].source, "pin", "ForYou suggestion source is pin")

	-- 4. Pin cleared: suggestion goes at the next rebuild (10s TTL without OnChange)
	r.userWaypoint = nil
	r:fire("USER_WAYPOINT_UPDATED")
	w:advance(11)
	eq(#r.W.Heading.Targets(), 0, "cleared pin gives 0 targets")
	eq(#r.W.ForYou(), 0, "cleared pin removes ForYou suggestion")

	assertZeroWrites(counts, "basic lifecycle")
	T.clean(w)
end)

test("net.heading.pin: continent map, open country, own town, and TravelSaved < 120 vs >= 120", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	local counts = installWriteCounters(r)
	setPlayerPos(r, 1413, 0.627, 0.370) -- Ratchet in The Barrens
	r.W.TravelSaved = function() return 300 end

	-- Continent map id (Kalimdor 1414) -> none
	r.userWaypoint = { uiMapID = 1414, position = { x = 0.515, y = 0.285 } }
	eq(#r.W.Heading.Targets(), 0, "continent map pin gives none")

	-- Open country (Tanaris 1446 far from Gadgetzan) -> none
	w:advance(11)
	r.userWaypoint = { uiMapID = 1446, position = { x = 0.95, y = 0.95 } }
	eq(#r.W.Heading.Targets(), 0, "open country pin gives none")

	-- Town the player stands in (Ratchet on 1413) -> none
	w:advance(11)
	r.userWaypoint = { uiMapID = 1413, position = { x = 0.627, y = 0.370 } }
	eq(#r.W.Heading.Targets(), 0, "pin in player's own town gives none")

	-- 50 yards away / TravelSaved under 120 (both sides of threshold tested)
	w:advance(11)
	r.userWaypoint = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	r.W.TravelSaved = function() return 119 end
	eq(#r.W.Heading.Targets(), 0, "TravelSaved 119 gives none")

	w:advance(11)
	r.W.TravelSaved = function() return 120 end
	local targets = r.W.Heading.Targets()
	eq(#targets, 1, "TravelSaved 120 gives 1 target")
	eq(targets[1].place, "Gadgetzan", "Gadgetzan at TravelSaved 120")
	eq(targets[1].mark, true, "mark is true")

	assertZeroWrites(counts, "filtering")
	T.clean(w)
end)

test("net.heading.pin: bad shape disables reader; out-of-range/NaN and secrets keep reader on", function()
	-- Part A: position missing disables reader for the session
	local w1 = T.newWorld()
	local r1 = T.rider(w1)
	T.settle(w1)
	setPlayerPos(r1, 1413, 0.5, 0.5)
	r1.W.TravelSaved = function() return 300 end

	local calls1 = 0
	local badPin1 = { uiMapID = 1446 } -- position missing
	r1.env.C_Map.GetUserWaypoint = function()
		calls1 = calls1 + 1
		return badPin1
	end
	eq(#r1.W.Heading.Targets(), 0, "missing position gives none")
	eq(calls1, 1, "called once")

	w1:advance(11)
	badPin1 = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	eq(#r1.W.Heading.Targets(), 0, "reader stayed off after missing position")
	eq(calls1, 1, "not called again after disable")
	T.clean(w1)

	-- Part B: x a string disables reader for the session
	local w2 = T.newWorld()
	local r2 = T.rider(w2)
	T.settle(w2)
	setPlayerPos(r2, 1413, 0.5, 0.5)
	r2.W.TravelSaved = function() return 300 end

	local calls2 = 0
	local badPin2 = { uiMapID = 1446, position = { x = "0.515", y = 0.285 } }
	r2.env.C_Map.GetUserWaypoint = function()
		calls2 = calls2 + 1
		return badPin2
	end
	eq(#r2.W.Heading.Targets(), 0, "string x gives none")
	eq(calls2, 1, "called once")

	w2:advance(11)
	badPin2 = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	eq(#r2.W.Heading.Targets(), 0, "reader stayed off after string x")
	eq(calls2, 1, "not called again after disable")
	T.clean(w2)

	-- Part C: x 1.5, NaN, and secret values give none and keep reader ON
	local w3 = T.newWorld()
	local r3 = T.rider(w3)
	T.settle(w3)
	setPlayerPos(r3, 1413, 0.5, 0.5)
	r3.W.TravelSaved = function() return 300 end
	local counts = installWriteCounters(r3)

	-- x = 1.5
	r3.userWaypoint = { uiMapID = 1446, position = { x = 1.5, y = 0.285 } }
	eq(#r3.W.Heading.Targets(), 0, "x=1.5 gives none")

	-- x = NaN
	w3:advance(11)
	r3.userWaypoint = { uiMapID = 1446, position = { x = 0 / 0, y = 0.285 } }
	eq(#r3.W.Heading.Targets(), 0, "x=NaN gives none")

	-- secret value in x
	w3:advance(11)
	r3.userWaypoint = { uiMapID = 1446, position = { x = T.H.SECRET, y = 0.285 } }
	eq(#r3.W.Heading.Targets(), 0, "secret x gives none and no error")

	-- secret value in uiMapID
	w3:advance(11)
	r3.userWaypoint = { uiMapID = T.H.SECRET, position = { x = 0.515, y = 0.285 } }
	eq(#r3.W.Heading.Targets(), 0, "secret uiMapID gives none and no error")

	-- secret value via r3:secret("C_Map")
	w3:advance(11)
	r3.userWaypoint = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	r3:secret("C_Map")
	eq(#r3.W.Heading.Targets(), 0, "C_Map secret gives none and no error")
	r3:unsecret()

	-- Reader is still ON and returns valid pin now
	w3:advance(11)
	r3.userWaypoint = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	local targets = r3.W.Heading.Targets()
	eq(#targets, 1, "reader stayed on after out-of-range, NaN, and secrets")
	eq(targets[1].place, "Gadgetzan", "Gadgetzan returned")
	eq(targets[1].mark, true, "mark is true")

	assertZeroWrites(counts, "bad shape and secrets")
	T.clean(w3)
end)

test("net.heading.pin: combat skips read; TomTom ranks ahead of pin", function()
	local w = T.newWorld()
	local arrowCb = nil
	local r = T.rider(w, nil, {
		prepare = function(_, c)
			local origLoaded = c.env.C_AddOns.IsAddOnLoaded
			c.env.C_AddOns.IsAddOnLoaded = function(name)
				if name == "TomTom" then return true, true end
				return origLoaded(name)
			end
			c.env.IsAddOnLoaded = c.env.C_AddOns.IsAddOnLoaded
			c.env.TomTom = {
				IsCrazyArrowEmpty = function() return false end,
				RegisterCallback = function(_, ev, fn)
					if ev == "ArrowTargetChanged" then arrowCb = fn end
				end,
			}
		end,
	})
	T.settle(w)

	local counts = installWriteCounters(r)
	setPlayerPos(r, 1413, 0.5, 0.5)
	r.W.TravelSaved = function() return 300 end

	local calls = 0
	r.env.C_Map.GetUserWaypoint = function()
		calls = calls + 1
		return { uiMapID = 1446, position = { x = 0.515, y = 0.285 } }
	end

	-- In combat: not read at all
	r.env.InCombatLockdown = function() return true end
	eq(#r.W.Heading.Targets(), 0, "in combat returns empty")
	eq(calls, 0, "GetUserWaypoint not called in combat")
	r.env.InCombatLockdown = function() return false end

	-- Out of combat: read once; real TomTom arrow + pin both present -> TomTom first
	ok(type(arrowCb) == "function", "TomTom reader attached ArrowTargetChanged callback")
	arrowCb("ArrowTargetChanged", { 1452, 0.615, 0.385 }) -- Everlook
	local targets = r.W.Heading.Targets()
	eq(calls, 1, "GetUserWaypoint called once out of combat")
	eq(#targets, 2, "both TomTom and pin present")
	eq(targets[1].source, "tomtom", "TomTom arrow comes before pin")
	eq(targets[1].place, "Everlook", "first place is Everlook")
	eq(targets[2].source, "pin", "pin is second")
	eq(targets[2].place, "Gadgetzan", "second place is Gadgetzan")
	eq(targets[2].mark, true, "pin carries mark = true")

	assertZeroWrites(counts, "combat and precedence")
	T.clean(w)
end)

test("net.heading.pin: watch delivers USER_WAYPOINT_UPDATED one frame later; login pin is old until moved", function()
	local w = T.newWorld()
	local counts
	local r = T.rider(w, nil, {
		prepare = function(_, c)
			-- Set pin BEFORE world comes up (PLAYER_ENTERING_WORLD)
			c.userWaypoint = { uiMapID = 1446, position = { x = 0.515, y = 0.285 } } -- Gadgetzan
			counts = installWriteCounters(c)
		end,
	})
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5)
	r.W.TravelSaved = function() return 300 end

	-- Register a guide reader pointing to Everlook (no driver) to verify old vs fresh pin in Best()
	r.W.Heading.Register({
		id = "guidelime",
		read = function() return { map = 1452, x = 0.615, y = 0.385, far = true } end, -- Everlook
	})

	local notified = 0
	r.W.Heading.OnChange(function() notified = notified + 1 end)

	-- Pin present at login carries old -> since is nil -> does NOT beat guide step even with an open driver
	local targets0 = r.W.Heading.Targets()
	local pinEntry0
	for i = 1, #targets0 do
		if targets0[i].source == "pin" then pinEntry0 = targets0[i] end
	end
	ok(pinEntry0 ~= nil, "login pin present in targets")
	eq(pinEntry0.place, "Gadgetzan", "login pin place is Gadgetzan")
	eq(pinEntry0.mark, true, "login pin carries mark = true")
	eq(pinEntry0.since, nil, "login pin carries old (since is nil)")

	local openGadgetzan = function(place) return place == "Gadgetzan" end
	eq(r.W.Heading.Best(openGadgetzan).place, "Everlook", "old login pin does not beat guide step")

	-- Move pin and fire USER_WAYPOINT_UPDATED -> reaches listener once, one frame later, and loses old
	w:advance(3)
	r.userWaypoint = { uiMapID = 1451, position = { x = 0.505, y = 0.345 } } -- Cenarion Hold
	r:fire("USER_WAYPOINT_UPDATED")
	eq(notified, 0, "listener not called synchronously inside event")
	w:advance(0.05)
	eq(notified, 1, "USER_WAYPOINT_UPDATED reaches listener once, one frame later")

	local targets1 = r.W.Heading.Targets()
	local pinEntry1
	for i = 1, #targets1 do
		if targets1[i].source == "pin" then pinEntry1 = targets1[i] end
	end
	ok(pinEntry1 ~= nil, "moved pin present in targets")
	eq(pinEntry1.place, "Cenarion Hold", "moved pin place is Cenarion Hold")
	eq(pinEntry1.mark, true, "moved pin carries mark = true")
	ok(pinEntry1.since ~= nil, "moved pin lost old (since is set)")

	local openCenarion = function(place) return place == "Cenarion Hold" end
	eq(r.W.Heading.Best(openCenarion).place, "Cenarion Hold", "moved pin with open driver beats guide step")

	assertZeroWrites(counts, "watch and old pin")
	T.clean(w)
end)
