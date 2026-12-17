-- Tests of Net.Heading TomTom arrow reader (2.6.3 step 04d: Next stop from TomTom's arrow).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FORBIDDEN_CALLS = {
	"AddWaypoint", "AddMFWaypoint", "AddZWaypoint", "AddWaypointToCurrentZone",
	"RemoveWaypoint", "ClearWaypoint", "ClearAllWaypoints",
	"SetClosestWaypoint", "ClearCrazyArrowPoint",
	"HijackCrazyArrow", "ReleaseCrazyArrow", "ShowHideCrazyArrow",
	"UnregisterAllCallbacks",
}
local FORBIDDEN_FIELDS = { private = true, waypoints = true, db = true }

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

local function installAddonLoadedFlag(env, state)
	local orig = env.C_AddOns.IsAddOnLoaded
	local wrapped = function(name)
		if name == "TomTom" then
			return state.loaded == true, true
		end
		if name == "Polestar" and state.polestarLoaded ~= nil then
			return state.polestarLoaded == true, true
		end
		return orig(name)
	end
	env.C_AddOns.IsAddOnLoaded = wrapped
	env.IsAddOnLoaded = wrapped
end

local function makeUid(map, x, y, opts)
	opts = opts or {}
	local raw = { map, x, y, corpse = opts.corpse, from = opts.from }
	return setmetatable(raw, {
		__index = function(_, k)
			if k == "title" then
				error("TomTom waypoint title must never be read")
			end
			return nil
		end,
	})
end

local function makeFakeTomTom(cfg)
	cfg = cfg or {}
	local state = {
		empty = cfg.empty == true,
		hijacked = cfg.hijacked == true,
		valid = cfg.valid ~= false,
		callbacks = {},
		regCalls = 0,
		regEvents = {},
		regOwners = {},
		setArrowCalls = 0,
		isEmptyCalls = 0,
		isHijackedCalls = 0,
		isValidCalls = 0,
		forbiddenCalls = 0,
		forbiddenNames = {},
		forbiddenReads = 0,
		forbiddenReadNames = {},
		crazyArrowTouches = 0,
	}

	local tt = {}
	if cfg.noIsEmpty ~= true then
		tt.IsCrazyArrowEmpty = function(self)
			state.isEmptyCalls = state.isEmptyCalls + 1
			return state.empty
		end
	end
	if cfg.noIsHijacked ~= true then
		tt.CrazyArrowIsHijacked = function(self)
			state.isHijackedCalls = state.isHijackedCalls + 1
			return state.hijacked
		end
	end
	if cfg.noIsValid ~= true then
		tt.IsValidWaypoint = function(self, uid)
			state.isValidCalls = state.isValidCalls + 1
			if type(uid) ~= "table" then error("IsValidWaypoint expects table") end
			return state.valid
		end
	end

	if cfg.useCallback ~= false then
		tt.RegisterCallback = function(owner, event, fn)
			state.regCalls = state.regCalls + 1
			state.regOwners[#state.regOwners + 1] = owner
			state.regEvents[#state.regEvents + 1] = event
			state.callbacks[#state.callbacks + 1] = fn
		end
	end

	if cfg.noSetArrow ~= true then
		tt.SetCrazyArrow = function(self, uid, dist, title)
			state.setArrowCalls = state.setArrowCalls + 1
		end
	end

	for _, name in ipairs(FORBIDDEN_CALLS) do
		tt[name] = function()
			state.forbiddenCalls = state.forbiddenCalls + 1
			state.forbiddenNames[#state.forbiddenNames + 1] = name
			error("forbidden TomTom." .. name .. " called")
		end
	end

	setmetatable(tt, {
		__index = function(_, k)
			if FORBIDDEN_FIELDS[k] then
				state.forbiddenReads = state.forbiddenReads + 1
				state.forbiddenReadNames[#state.forbiddenReadNames + 1] = k
				error("forbidden TomTom." .. tostring(k) .. " read")
			end
			return nil
		end,
	})

	local crazyFrame = setmetatable({}, {
		__index = function(_, k)
			state.crazyArrowTouches = state.crazyArrowTouches + 1
			error("TomTomCrazyArrow must never be read: " .. tostring(k))
		end,
		__newindex = function(_, k)
			state.crazyArrowTouches = state.crazyArrowTouches + 1
			error("TomTomCrazyArrow must never be written: " .. tostring(k))
		end,
	})

	local function sendTarget(uid)
		if cfg.useCallback ~= false then
			for i = 1, #state.callbacks do
				state.callbacks[i]("ArrowTargetChanged", uid)
			end
		else
			state.expectedSetArrow = (state.expectedSetArrow or 0) + 1
			tt:SetCrazyArrow(uid, 10, "Secret Quest Title")
		end
	end

	return tt, state, sendTarget, crazyFrame
end

local function makeWorldWithTomTom(cfg)
	cfg = cfg or {}
	local w = T.newWorld()
	local tt, state, sendTarget, crazyFrame = makeFakeTomTom(cfg)
	local addonState = { loaded = cfg.loaded ~= false, polestarLoaded = cfg.polestarLoaded }
	local hookCount = 0
	local hookTargets = {}

	local r = T.rider(w, nil, {
		prepare = function(env)
			installAddonLoadedFlag(env, addonState)
			local origHook = env.hooksecurefunc
			env.hooksecurefunc = function(a, b, c)
				if a == tt or b == "SetCrazyArrow" then
					hookCount = hookCount + 1
					hookTargets[#hookTargets + 1] = b
				end
				return origHook(a, b, c)
			end
			if cfg.installGlobal ~= false then
				env.TomTom = tt
				env.TomTomCrazyArrow = crazyFrame
			end
			if cfg.extraPrepare then
				cfg.extraPrepare(env, addonState, tt, state, sendTarget)
			end
		end,
	})
	T.settle(w)
	state.hookCount = hookCount
	state.hookTargets = hookTargets
	return w, r, tt, state, sendTarget, addonState
end

test("net.heading.tomtom: not loaded never touches global TomTom; stand-in and fake without IsCrazyArrowEmpty stay silent", function()
	-- Case 1: TomTom addon not loaded, global has strict metatable -> never touched
	local w1 = T.newWorld()
	local touched = 0
	local hookCalls = 0
	local r1 = T.rider(w1, nil, {
		prepare = function(env)
			installAddonLoadedFlag(env, { loaded = false })
			local origHook = env.hooksecurefunc
			env.hooksecurefunc = function(a, b, c)
				if b == "SetCrazyArrow" then hookCalls = hookCalls + 1 end
				return origHook(a, b, c)
			end
			env.TomTom = setmetatable({}, {
				__index = function()
					touched = touched + 1
					error("TomTom global read while addon not loaded")
				end,
				__newindex = function()
					touched = touched + 1
					error("TomTom global written while addon not loaded")
				end,
			})
		end,
	})
	T.settle(w1)
	setPlayerPos(r1, 1413, 0.5, 0.5)
	r1.W.Heading.OnChange(function() end)
	eq(#r1.W.Heading.Targets(), 0, "not loaded -> no targets")
	eq(#r1.W.ForYou(), 0, "not loaded -> no ForYou")
	eq(touched, 0, "TomTom global never touched when not loaded")
	eq(hookCalls, 0, "no hook when not loaded")
	T.clean(w1)

	-- Case 2: Stand-in (TomTom global table present with methods, but addon 'TomTom' not loaded)
	local w2, r2, _, st2 = makeWorldWithTomTom({ loaded = false, useCallback = true })
	setPlayerPos(r2, 1413, 0.5, 0.5)
	r2.W.Heading.OnChange(function() end)
	eq(st2.regCalls, 0, "stand-in -> RegisterCallback not called")
	eq(st2.hookCount, 0, "stand-in -> hooksecurefunc not called")
	eq(#r2.W.Heading.Targets(), 0, "stand-in -> no targets")
	eq(st2.forbiddenCalls, 0, "stand-in -> no forbidden calls")
	eq(st2.forbiddenReads, 0, "stand-in -> no forbidden reads")
	T.clean(w2)

	-- Case 3: Addon loaded, but fake TomTom missing IsCrazyArrowEmpty
	local w3, r3, _, st3 = makeWorldWithTomTom({ loaded = true, noIsEmpty = true, useCallback = true })
	setPlayerPos(r3, 1413, 0.5, 0.5)
	r3.W.Heading.OnChange(function() end)
	eq(st3.regCalls, 0, "fake without IsCrazyArrowEmpty -> RegisterCallback not called")
	eq(st3.hookCount, 0, "fake without IsCrazyArrowEmpty -> hooksecurefunc not called")
	eq(#r3.W.Heading.Targets(), 0, "fake without IsCrazyArrowEmpty -> no targets")
	eq(st3.forbiddenCalls, 0, "fake -> no forbidden calls")
	T.clean(w3)

	-- Case 4: Real TomTom with neither RegisterCallback nor SetCrazyArrow -> silent, no error
	local w4, r4, _, st4 = makeWorldWithTomTom({ loaded = true, useCallback = false, noSetArrow = true })
	setPlayerPos(r4, 1413, 0.5, 0.5)
	r4.W.Heading.OnChange(function() end)
	eq(st4.regCalls, 0, "neither -> no RegisterCallback")
	eq(st4.hookCount, 0, "neither -> no hooksecurefunc")
	eq(#r4.W.Heading.Targets(), 0, "neither -> no targets")
	eq(#w4.errors, 0, "neither -> no errors")
	T.clean(w4)
end)

for _, mode in ipairs({ "callback", "hook" }) do
	local useCallback = (mode == "callback")

	test("net.heading.tomtom (" .. mode .. "): registration, Questie waypoint, same-zone, TravelSaved, filters, nil, follow, checks, combat, forbidden counters", function()
		local w, r, tt, st, sendTarget = makeWorldWithTomTom({ loaded = true, useCallback = useCallback })
		setPlayerPos(r, 1413, 0.5, 0.5)
		r.W.TravelSaved = function() return 300 end

		if useCallback then
			eq(st.regCalls, 1, "RegisterCallback called once")
			eq(st.regEvents[1], "ArrowTargetChanged", "registered for ArrowTargetChanged")
			eq(type(st.regOwners[1]), "table", "owner is a local table")
			ok(st.regOwners[1] ~= tt, "owner is not TomTom (dot-call)")
			eq(st.hookCount, 0, "hooksecurefunc NOT used when RegisterCallback exists")
		else
			eq(st.regCalls, 0, "RegisterCallback not called in hook mode")
			eq(st.hookCount, 1, "SetCrazyArrow hooked once")
			eq(st.hookTargets[1], "SetCrazyArrow", "hooked SetCrazyArrow")
		end

		-- Watch: new waypoint reaches listener once, one frame later
		local notified = 0
		r.W.Heading.OnChange(function() notified = notified + 1 end)

		local gadg = makeUid(1446, 0.515, 0.285, { from = "Questie" })
		sendTarget(gadg)
		eq(notified, 0, "listener not called synchronously")
		w:advance(0.05)
		eq(notified, 1, "listener called once one frame later")

		-- Questie waypoint in far town in another zone -> one "next" suggestion, carries mark, not old
		local list1 = r.W.Heading.Targets()
		eq(#list1, 1, "one target for Questie waypoint in Gadgetzan")
		eq(list1[1].place, "Gadgetzan", "place is Gadgetzan")
		eq(list1[1].source, "tomtom", "source is tomtom")
		eq(list1[1].mark, true, "target carries mark = true")
		ok(list1[1].since ~= nil, "post-PEW waypoint is not old (since set)")

		local fy1 = r.W.ForYou()
		eq(#fy1, 1, "one ForYou suggestion")
		eq(fy1[1].kind, "next", "ForYou kind is next")
		eq(fy1[1].place, "Gadgetzan", "ForYou place is Gadgetzan")
		eq(fy1[1].source, "tomtom", "ForYou source is tomtom")

		-- Same town in player's own zone, a short way off -> none
		setPlayerPos(r, 1446, 0.40, 0.40)
		r.W.TravelSaved = function() return 60 end
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "same zone -> no targets")
		eq(#r.W.ForYou(), 0, "same zone -> no ForYou")

		-- Back in Barrens, 50 yards away (TravelSaved under 120) -> none; >= 120 -> one
		setPlayerPos(r, 1413, 0.5, 0.5)
		r.W.TravelSaved = function() return 60 end
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "TravelSaved 60 -> none")
		r.W.TravelSaved = function() return 300 end
		w:advance(11)
		eq(#r.W.Heading.Targets(), 1, "TravelSaved 300 -> one")

		-- Second waypoint takes the arrow -> suggestion follows it
		local everlook = makeUid(1452, 0.615, 0.385, { from = "Questie" })
		w:advance(3)
		sendTarget(everlook)
		w:advance(0.05)
		local listFollow = r.W.Heading.Targets()
		eq(#listFollow, 1, "second waypoint -> one target")
		eq(listFollow[1].place, "Everlook", "suggestion followed second waypoint to Everlook")

		-- Corpse waypoint: ignored and kept one forgotten
		w:advance(3)
		sendTarget(makeUid(1446, 0.515, 0.285, { corpse = true }))
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "corpse waypoint ignored and kept forgotten")

		-- Re-arm Gadgetzan, then TomTom/poi: ignored and kept forgotten
		w:advance(3)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 1, "Gadgetzan active before poi")
		w:advance(3)
		sendTarget(makeUid(1452, 0.615, 0.385, { from = "TomTom/poi" }))
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "TomTom/poi ignored and kept forgotten")

		-- Re-arm Gadgetzan, then callback with nil: suggestion goes at next rebuild
		w:advance(3)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.ForYou(), 1, "Gadgetzan in ForYou before nil")
		w:advance(3)
		sendTarget(nil)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "nil clears target")
		eq(#r.W.ForYou(), 0, "nil clears ForYou suggestion")

		-- IsValidWaypoint false: forgotten (even if valid flips back true)
		w:advance(3)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 1, "valid true -> kept")
		st.valid = false
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "IsValidWaypoint false -> none")
		st.valid = true
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "IsValidWaypoint false forgot the waypoint")

		-- IsCrazyArrowEmpty true: forgotten (even if empty flips back false)
		w:advance(3)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 1, "empty false -> kept")
		st.empty = true
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "IsCrazyArrowEmpty true -> none")
		st.empty = false
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "IsCrazyArrowEmpty true forgot the waypoint")

		-- CrazyArrowIsHijacked true: none, and suggestion is back when false
		w:advance(3)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 1, "hijacked false -> present")
		st.hijacked = true
		w:advance(11)
		eq(#r.W.Heading.Targets(), 0, "CrazyArrowIsHijacked true -> none")
		st.hijacked = false
		w:advance(11)
		local listBack = r.W.Heading.Targets()
		eq(#listBack, 1, "CrazyArrowIsHijacked false -> suggestion back")
		eq(listBack[1].place, "Gadgetzan", "kept Gadgetzan returned after hijack ends")

		-- Each of the three query methods missing: no error
		local savedEmpty, savedHijacked, savedValid = tt.IsCrazyArrowEmpty, tt.CrazyArrowIsHijacked, tt.IsValidWaypoint
		tt.IsCrazyArrowEmpty = nil
		w:advance(11)
		eq(#r.W.Heading.Targets(), 1, "missing IsCrazyArrowEmpty -> no error, still reads")
		tt.IsCrazyArrowEmpty = savedEmpty

		tt.CrazyArrowIsHijacked = nil
		w:advance(11)
		eq(#r.W.Heading.Targets(), 1, "missing CrazyArrowIsHijacked -> no error, still reads")
		tt.CrazyArrowIsHijacked = savedHijacked

		tt.IsValidWaypoint = nil
		w:advance(11)
		eq(#r.W.Heading.Targets(), 1, "missing IsValidWaypoint -> no error, still reads")
		tt.IsValidWaypoint = savedValid

		-- Combat: nothing is read
		w:advance(11)
		local eBefore, hBefore, vBefore = st.isEmptyCalls, st.isHijackedCalls, st.isValidCalls
		r.env.InCombatLockdown = function() return true end
		eq(#r.W.Heading.Targets(), 0, "in combat -> empty")
		eq(st.isEmptyCalls, eBefore, "IsCrazyArrowEmpty not called in combat")
		eq(st.isHijackedCalls, hBefore, "CrazyArrowIsHijacked not called in combat")
		eq(st.isValidCalls, vBefore, "IsValidWaypoint not called in combat")
		r.env.InCombatLockdown = function() return false end

		-- 1.5 and NaN: none, reader still on
		w:advance(3)
		sendTarget(makeUid(1446, 1.5, 0.285, { from = "Questie" }))
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "x = 1.5 -> none")
		w:advance(3)
		sendTarget(makeUid(1446, 0 / 0, 0.285, { from = "Questie" }))
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "x = NaN -> none")
		w:advance(3)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 1, "reader still on after 1.5 and NaN")

		-- uid[2] a string: reader off for the session, and handler then does nothing
		w:advance(3)
		sendTarget(makeUid(1446, "0.515", 0.285, { from = "Questie" }))
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "string uid[2] -> none and disables reader")
		local notifiedBefore = notified
		w:advance(11)
		sendTarget(gadg)
		w:advance(0.05)
		eq(#r.W.Heading.Targets(), 0, "disabled reader stays off for session")
		eq(notified, notifiedBefore, "disabled handler does not notify listeners")

		-- Forbidden call & read counters
		eq(st.forbiddenCalls, 0, "no forbidden TomTom functions ever called")
		eq(st.forbiddenReads, 0, "private, waypoints, db never read")
		eq(st.crazyArrowTouches, 0, "TomTomCrazyArrow frame never touched")
		eq(st.setArrowCalls, st.expectedSetArrow or 0, "Wuber never called SetCrazyArrow itself")
		eq(#w.errors, 0, "no Lua errors")

		T.clean(w)
	end)

	test("net.heading.tomtom (" .. mode .. "): Polestar precedence and same-place deduplication", function()
		local polestarTarget = { map = 1452, x = 0.615, y = 0.385, next = {} } -- Everlook
		local w, r, _, st, sendTarget = makeWorldWithTomTom({
			loaded = true,
			useCallback = useCallback,
			polestarLoaded = true,
			extraPrepare = function(env)
				env.Polestar = {
					API = { version = 1 },
					Nav = {
						API = {
							version = 1,
							minor = 1,
							Target = function() return polestarTarget end,
						},
					},
					On = function() end,
				}
			end,
		})
		setPlayerPos(r, 1413, 0.5, 0.5)
		r.W.TravelSaved = function() return 300 end
		r.W.Heading.OnChange(function() end)

		-- Different places: Polestar first, TomTom second
		sendTarget(makeUid(1446, 0.515, 0.285, { from = "Questie" })) -- Gadgetzan
		w:advance(0.05)
		local list = r.W.Heading.Targets()
		eq(#list, 2, "two distinct places from Polestar and TomTom")
		eq(list[1].source, "polestar", "Polestar is first")
		eq(list[1].place, "Everlook", "Polestar place is Everlook")
		eq(list[2].source, "tomtom", "TomTom is second")
		eq(list[2].place, "Gadgetzan", "TomTom place is Gadgetzan")

		-- Same place from both: one suggestion
		polestarTarget = { map = 1446, x = 0.515, y = 0.285, next = {} } -- Gadgetzan
		w:advance(11)
		local listSame = r.W.Heading.Targets()
		eq(#listSame, 1, "same place from Polestar and TomTom collapses to one")
		eq(listSame[1].source, "polestar", "Polestar wins source on same place")
		eq(listSame[1].place, "Gadgetzan", "shared place is Gadgetzan")
		eq(st.forbiddenCalls, 0, "no forbidden calls")
		eq(st.forbiddenReads, 0, "no forbidden reads")

		T.clean(w)
	end)

	test("net.heading.tomtom (" .. mode .. "): pre-PEW waypoint carries old (since nil), post-PEW waypoint does not", function()
		local gadg = makeUid(1446, 0.515, 0.285, { from = "Questie" })
		local everlook = makeUid(1452, 0.615, 0.385, { from = "Questie" })
		local w, r, _, st, sendTarget = makeWorldWithTomTom({
			loaded = true,
			useCallback = useCallback,
			extraPrepare = function(_, _, tt, state, fireTarget)
				-- Simulate TomTom restoring a saved waypoint right after Wuber attaches (before PLAYER_ENTERING_WORLD)
				if useCallback then
					local origReg = tt.RegisterCallback
					tt.RegisterCallback = function(owner, event, fn)
						origReg(owner, event, fn)
						fireTarget(gadg)
					end
				end
			end,
		})
		if not useCallback then
			-- For hook mode, also verify pre-PEW via a fresh world where SetCrazyArrow runs during PLAYER_LOGIN (before PEW)
			T.clean(w)
			w = T.newWorld()
			local tt2, st2, send2, crazy2 = makeFakeTomTom({ loaded = true, useCallback = false })
			local firedPrePew = false
			r = T.rider(w, nil, {
				prepare = function(env, client)
					installAddonLoadedFlag(env, { loaded = true })
					env.TomTom = tt2
					env.TomTomCrazyArrow = crazy2
					local origFire = client.fire
					client.fire = function(self, ev, ...)
						local res = origFire(self, ev, ...)
						if ev == "PLAYER_LOGIN" and not firedPrePew then
							firedPrePew = true
							send2(gadg)
						end
						return res
					end
				end,
			})
			T.settle(w)
			st, sendTarget = st2, send2
		end

		setPlayerPos(r, 1413, 0.5, 0.5)
		r.W.TravelSaved = function() return 300 end
		r.W.Heading.OnChange(function() end)

		local listOld = r.W.Heading.Targets()
		eq(#listOld, 1, "restored pre-PEW waypoint present")
		eq(listOld[1].place, "Gadgetzan", "restored place is Gadgetzan")
		eq(listOld[1].mark, true, "restored target carries mark")
		eq(listOld[1].since, nil, "pre-PEW waypoint carries old -> since is nil")

		-- New waypoint after PLAYER_ENTERING_WORLD does not carry old -> since is set
		w:advance(3)
		sendTarget(everlook)
		w:advance(0.05)
		local listNew = r.W.Heading.Targets()
		eq(#listNew, 1, "post-PEW waypoint present")
		eq(listNew[1].place, "Everlook", "new place is Everlook")
		eq(listNew[1].mark, true, "new target carries mark")
		ok(listNew[1].since ~= nil, "post-PEW waypoint does not carry old -> since is non-nil")
		eq(st.forbiddenCalls, 0, "no forbidden calls")

		T.clean(w)
	end)
end

test("net.heading.tomtom: TomTom absent at file load but present at PLAYER_LOGIN registers once at login", function()
	local w = T.newWorld()
	local tt, st, sendTarget, crazyFrame = makeFakeTomTom({ loaded = true, useCallback = true })
	local addonState = { loaded = false }
	local regAtLoad = nil

	local r = T.rider(w, nil, {
		prepare = function(env, client)
			installAddonLoadedFlag(env, addonState)
			local origFire = client.fire
			client.fire = function(self, ev, ...)
				if ev == "PLAYER_LOGIN" then
					regAtLoad = st.regCalls
					addonState.loaded = true
					env.TomTom = tt
					env.TomTomCrazyArrow = crazyFrame
				end
				return origFire(self, ev, ...)
			end
		end,
	})
	T.settle(w)

	eq(regAtLoad, 0, "not registered at file load while TomTom absent")
	eq(st.regCalls, 1, "registered once at PLAYER_LOGIN when TomTom became available")

	setPlayerPos(r, 1413, 0.5, 0.5)
	r.W.TravelSaved = function() return 300 end
	r.W.Heading.OnChange(function() end)
	sendTarget(makeUid(1446, 0.515, 0.285, { from = "Questie" }))
	w:advance(0.05)
	local list = r.W.Heading.Targets()
	eq(#list, 1, "late-attached TomTom reader works")
	eq(list[1].place, "Gadgetzan", "Gadgetzan returned")
	eq(st.forbiddenCalls, 0, "no forbidden calls")
	eq(st.forbiddenReads, 0, "no forbidden reads")

	T.clean(w)
end)
