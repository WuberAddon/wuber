-- Tests of Net.Heading Shortest Path Forever reader (2.6.3 step 04g).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FORBIDDEN_API_METHODS = {
	"Navigate", "NavigateRoute", "Cancel", "Pause", "Resume", "SkipLeg",
	"ResumeRestedXP", "RenameStop", "SetArrowShown", "SuspendMapPins",
	"ResumeMapPins", "RegisterPortalProvider", "ObserveStops", "Estimate",
	"EstimateDetail", "EstimateWalks", "WalkPath", "PlanRoute",
}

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

local function setLoadedAddons(c, loadedMap)
	c.env.C_AddOns.IsAddOnLoaded = function(name)
		if name == "Wuber" or loadedMap[name] then
			return true, true
		end
		return false, false
	end
	c.env.IsAddOnLoaded = function(name)
		if name == "Wuber" or loadedMap[name] then
			return true, true
		end
		return false, false
	end
end

-- Builds a fake ShortestPathForever global with counters for forbidden calls.
local function installFakeSPF(c, opts)
	opts = opts or {}
	local state = {
		journeyCalls = 0,
		subscribeCalls = 0,
		unsubCalls = 0,
		forbiddenCalls = 0,
		forbiddenNames = {},
		subCb = nil,
	}

	local api = {}
	if opts.version ~= nil then
		api.version = opts.version
	else
		api.version = 2
	end
	api.minor = opts.minor or 18

	if opts.journeyValue ~= nil then
		api.Journey = opts.journeyValue
	elseif opts.noJourney then
		api.Journey = nil
	else
		api.Journey = function()
			state.journeyCalls = state.journeyCalls + 1
			if opts.onJourney then
				return opts.onJourney()
			end
			return opts.journey, opts.journeyReason
		end
	end

	if not opts.noSubscribe then
		api.Subscribe = function(cb)
			state.subscribeCalls = state.subscribeCalls + 1
			state.subCb = cb
			return function()
				state.unsubCalls = state.unsubCalls + 1
			end
		end
	end

	for _, method in ipairs(FORBIDDEN_API_METHODS) do
		api[method] = function()
			state.forbiddenCalls = state.forbiddenCalls + 1
			state.forbiddenNames[#state.forbiddenNames + 1] = method
		end
	end

	if opts.noAPI then
		c.env.ShortestPathForever = {}
	else
		c.env.ShortestPathForever = { API = api }
	end

	c.env.ForeverCore = {
		Open = function()
			state.forbiddenCalls = state.forbiddenCalls + 1
			state.forbiddenNames[#state.forbiddenNames + 1] = "ForeverCore.Open"
		end,
	}
	c.env.ShortestPathForeverDB = setmetatable({}, {
		__index = function()
			state.forbiddenCalls = state.forbiddenCalls + 1
			state.forbiddenNames[#state.forbiddenNames + 1] = "ShortestPathForeverDB"
			return nil
		end,
	})

	if opts.loaded ~= false then
		setLoadedAddons(c, { ShortestPathForever = true })
	else
		setLoadedAddons(c, {})
	end

	return state
end

test("net.heading.spf: addon not loaded never touches global", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	setPlayerPos(r, 1413, 0.5, 0.5)
	setLoadedAddons(r, {})

	local touched = false
	r.env.ShortestPathForever = setmetatable({}, {
		__index = function()
			touched = true
			return nil
		end,
	})

	r.W.Heading.OnChange(function() end)
	local list = r.W.Heading.Targets()
	eq(#list, 0, "no target when SPF not loaded")
	eq(touched, false, "ShortestPathForever global never touched when not loaded")

	T.clean(w)
end)

test("net.heading.spf: missing API, version 3 rejected, versions 1 and 2 accepted, Journey non-function", function()
	-- Missing API
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local st = installFakeSPF(r, { noAPI = true })
		eq(#r.W.Heading.Targets(), 0, "missing API gives no target")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end

	-- Version 3 rejected (neither Journey nor Subscribe called)
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local st = installFakeSPF(r, {
			version = 3,
			journey = {
				owner = "RestedXP",
				guided = true,
				secondsLeft = 600,
				goal = { map = 1446, x = 0.515, y = 0.285 },
			},
		})
		r.W.Heading.OnChange(function() end)
		eq(#r.W.Heading.Targets(), 0, "version 3 gives no target")
		eq(st.journeyCalls, 0, "version 3 does not call Journey")
		eq(st.subscribeCalls, 0, "version 3 does not call Subscribe")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end

	-- Version 1 accepted
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local st = installFakeSPF(r, {
			version = 1,
			journey = {
				owner = "RestedXP",
				guided = true,
				secondsLeft = 600,
				goal = { map = 1446, x = 0.515, y = 0.285 },
			},
		})
		local list = r.W.Heading.Targets()
		eq(#list, 1, "version 1 reads target")
		eq(list[1].place, "Gadgetzan", "version 1 place is Gadgetzan")
		eq(list[1].source, "spf", "source is spf")
		eq(st.journeyCalls, 1, "version 1 called Journey once")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end

	-- Version 2 accepted
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local st = installFakeSPF(r, {
			version = 2,
			journey = {
				owner = "RestedXP",
				guided = true,
				secondsLeft = 600,
				goal = { map = 1446, x = 0.515, y = 0.285 },
			},
		})
		local list = r.W.Heading.Targets()
		eq(#list, 1, "version 2 reads target")
		eq(list[1].place, "Gadgetzan", "version 2 place is Gadgetzan")
		eq(st.journeyCalls, 1, "version 2 called Journey once")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end

	-- Journey not a function
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local st = installFakeSPF(r, { journeyValue = "not_a_function" })
		eq(#r.W.Heading.Targets(), 0, "non-function Journey gives no target")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end
end)

local function reloadHeading(W, env)
	local fn, err = loadfile("Wuber/Net/Heading.lua")
	if not fn then error("reloadHeading: " .. tostring(err), 0) end
	setfenv(fn, env)
	local savedMod = W.Module
	W.Module = function() return {} end
	local okLoad, rerr = pcall(fn, "Wuber", W)
	W.Module = savedMod
	if not okLoad then error(rerr, 0) end
end

test("net.heading.spf: Journey throws and goal.x string switch reader off for session and unsubscribe", function()
	-- Journey throws -> off for session + unsub called
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		reloadHeading(r.W, r.env)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local shouldThrow = true
		local st = installFakeSPF(r, {
			onJourney = function()
				if shouldThrow then error("spf boom") end
				return {
					owner = "RestedXP",
					guided = true,
					secondsLeft = 600,
					goal = { map = 1446, x = 0.515, y = 0.285 },
				}
			end,
		})
		r.W.Heading.OnChange(function() end)
		eq(st.subscribeCalls, 1, "subscribed once")
		eq(#r.W.Heading.Targets(), 0, "throwing Journey returns empty")
		eq(st.journeyCalls, 1, "Journey called once")
		eq(st.unsubCalls, 1, "unsubscribed when reader threw")

		shouldThrow = false
		w:advance(15)
		eq(#r.W.Heading.Targets(), 0, "reader remains off for session after throw")
		eq(st.journeyCalls, 1, "Journey not called again after throw")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end

	-- goal.x a string -> off for session + unsub called
	do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		reloadHeading(r.W, r.env)
		setPlayerPos(r, 1413, 0.5, 0.5)
		local badGoal = true
		local st = installFakeSPF(r, {
			onJourney = function()
				return {
					owner = "RestedXP",
					guided = true,
					secondsLeft = 600,
					goal = { map = 1446, x = badGoal and "0.515" or 0.515, y = 0.285 },
				}
			end,
		})
		r.W.Heading.OnChange(function() end)
		eq(st.subscribeCalls, 1, "subscribed once")
		eq(#r.W.Heading.Targets(), 0, "string goal.x returns empty")
		eq(st.journeyCalls, 1, "Journey called once")
		eq(st.unsubCalls, 1, "unsubscribed when goal.x was string")

		badGoal = false
		w:advance(15)
		eq(#r.W.Heading.Targets(), 0, "reader remains off for session after string goal.x")
		eq(st.journeyCalls, 1, "Journey not called again after string goal.x")
		eq(st.forbiddenCalls, 0, "zero forbidden calls")
		T.clean(w)
	end
end)

test("net.heading.spf: loading/none, ghost vs alive, guided false vs true, goal non-table, combat", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	setPlayerPos(r, 1413, 0.5, 0.5)

	local curJourney, curReason = nil, "loading"
	local st = installFakeSPF(r, {
		onJourney = function()
			return curJourney, curReason
		end,
	})

	-- nil, "loading"
	eq(#r.W.Heading.Targets(), 0, "loading returns empty")
	eq(st.journeyCalls, 1, "called once for loading")

	-- nil, "none"
	w:advance(11)
	curJourney, curReason = nil, "none"
	eq(#r.W.Heading.Targets(), 0, "none returns empty")
	eq(st.journeyCalls, 2, "called again (reader stayed on)")

	-- Ghost: Journey is NOT called
	w:advance(11)
	curJourney, curReason = {
		owner = "RestedXP",
		guided = true,
		secondsLeft = 600,
		goal = { map = 1446, x = 0.515, y = 0.285 },
	}, nil
	r.env.UnitIsDeadOrGhost = function(u) return u == "player" end
	eq(#r.W.Heading.Targets(), 0, "ghost returns empty")
	eq(st.journeyCalls, 2, "Journey is NOT called while player is ghost")

	-- Alive: Journey IS called
	w:advance(11)
	r.env.UnitIsDeadOrGhost = function() return false end
	eq(#r.W.Heading.Targets(), 1, "alive returns target")
	eq(st.journeyCalls, 3, "Journey IS called when alive")

	-- guided = false: none
	w:advance(11)
	curJourney = {
		owner = "RestedXP",
		guided = false,
		secondsLeft = 600,
		goal = { map = 1446, x = 0.515, y = 0.285 },
	}
	eq(#r.W.Heading.Targets(), 0, "guided false returns empty")

	-- goal not a table: none, stays on
	w:advance(11)
	curJourney = {
		owner = "RestedXP",
		guided = true,
		secondsLeft = 600,
		goal = "Gadgetzan",
	}
	eq(#r.W.Heading.Targets(), 0, "non-table goal returns empty")

	-- In combat: Journey is NOT called
	w:advance(11)
	curJourney = {
		owner = "RestedXP",
		guided = true,
		secondsLeft = 600,
		goal = { map = 1446, x = 0.515, y = 0.285 },
	}
	local beforeCombat = st.journeyCalls
	r.env.InCombatLockdown = function() return true end
	eq(#r.W.Heading.Targets(), 0, "combat returns empty")
	eq(st.journeyCalls, beforeCombat, "Journey is NOT called in combat")

	-- Out of combat: returns target
	r.env.InCombatLockdown = function() return false end
	eq(#r.W.Heading.Targets(), 1, "out of combat returns target")
	eq(st.journeyCalls, beforeCombat + 1, "Journey called once out of combat")
	eq(st.forbiddenCalls, 0, "zero forbidden calls")

	T.clean(w)
end)

test("net.heading.spf: owner mark rules (TomTom, OpenMap:Pin, RestedXP, number) and no title/legs/owner kept", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	setPlayerPos(r, 1413, 0.5, 0.5)

	local curOwner = "TomTom"
	local st = installFakeSPF(r, {
		onJourney = function()
			return {
				owner = curOwner,
				guided = true,
				secondsLeft = 600,
				legs = { { mode = "walk" }, { mode = "flight" } },
				goal = { map = 1446, x = 0.515, y = 0.285, title = "Secret Quest Title" },
			}
		end,
	})

	-- TomTom -> mark = true
	local list = r.W.Heading.Targets()
	eq(#list, 1, "TomTom target")
	eq(list[1].mark, true, "TomTom sets mark=true")
	eq(list[1].title, nil, "title not kept")
	eq(list[1].legs, nil, "legs not kept")
	eq(list[1].owner, nil, "owner not kept")

	-- OpenMap:Pin -> mark = true
	w:advance(11)
	curOwner = "OpenMap:Pin"
	list = r.W.Heading.Targets()
	eq(#list, 1, "OpenMap:Pin target")
	eq(list[1].mark, true, "OpenMap:Pin sets mark=true")

	-- RestedXP -> mark = false
	w:advance(11)
	curOwner = "RestedXP"
	list = r.W.Heading.Targets()
	eq(#list, 1, "RestedXP target")
	eq(list[1].mark, false, "RestedXP does not set mark")

	-- Number owner -> mark = false, no error
	w:advance(11)
	curOwner = 42
	list = r.W.Heading.Targets()
	eq(#list, 1, "numeric owner target without error")
	eq(list[1].mark, false, "numeric owner does not set mark")
	eq(st.forbiddenCalls, 0, "zero forbidden calls")

	T.clean(w)
end)

test("net.heading.spf: secondsLeft 600 vs 60 overrides TravelSaved; missing secondsLeft falls back to TravelSaved", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	setPlayerPos(r, 1413, 0.5, 0.5)

	local curSeconds = 600
	local st = installFakeSPF(r, {
		onJourney = function()
			return {
				owner = "RestedXP",
				guided = true,
				secondsLeft = curSeconds,
				goal = { map = 1446, x = 0.515, y = 0.285 },
			}
		end,
	})

	-- secondsLeft 600 -> one "next" suggestion in ForYou
	r.W.TravelSaved = function() return 60 end
	local fy = r.W.ForYou()
	eq(#fy, 1, "secondsLeft 600 yields one ForYou suggestion")
	eq(fy[1].kind, "next", "ForYou kind is next")
	eq(fy[1].place, "Gadgetzan", "ForYou place is Gadgetzan")
	eq(fy[1].source, "spf", "ForYou source is spf")

	-- secondsLeft 60 -> none, even when TravelSaved says 600
	w:advance(11)
	curSeconds = 60
	r.W.TravelSaved = function() return 600 end
	r.W.ForYouInvalidate()
	eq(#r.W.Heading.Targets(), 0, "secondsLeft 60 returns no target even when TravelSaved is 600")
	eq(#r.W.ForYou(), 0, "secondsLeft 60 yields no ForYou suggestion")

	-- secondsLeft missing -> TravelSaved 600 allows target
	w:advance(11)
	curSeconds = nil
	r.W.TravelSaved = function() return 600 end
	r.W.ForYouInvalidate()
	eq(#r.W.Heading.Targets(), 1, "missing secondsLeft with TravelSaved 600 returns target")

	-- secondsLeft missing -> TravelSaved 60 drops target
	w:advance(11)
	r.W.TravelSaved = function() return 60 end
	eq(#r.W.Heading.Targets(), 0, "missing secondsLeft with TravelSaved 60 returns no target")

	-- secondsLeft 0 (not above 0) -> TravelSaved decides (both ways)
	w:advance(11)
	curSeconds = 0
	r.W.TravelSaved = function() return 600 end
	eq(#r.W.Heading.Targets(), 1, "secondsLeft 0 ignored so TravelSaved 600 returns target")
	w:advance(11)
	r.W.TravelSaved = function() return 60 end
	eq(#r.W.Heading.Targets(), 0, "secondsLeft 0 ignored so TravelSaved 60 returns no target")

	eq(st.forbiddenCalls, 0, "zero forbidden calls")
	T.clean(w)
end)

test("net.heading.spf: Polestar precedence (same town merged into one; different towns Polestar first)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	setPlayerPos(r, 1413, 0.5, 0.5)

	local polestarTarget = { map = 1446, x = 0.515, y = 0.285, next = { map = 1446, x = 0.5, y = 0.3 } } -- Gadgetzan
	local spfGoal = { map = 1446, x = 0.515, y = 0.285 } -- Gadgetzan

	local st = installFakeSPF(r, {
		onJourney = function()
			return {
				owner = "RestedXP",
				guided = true,
				secondsLeft = 600,
				goal = spfGoal,
			}
		end,
	})

	-- Support both before and after 04c (Polestar reader) merges:
	local registeredMock = r.W.Heading.Register({
		id = "polestar",
		read = function()
			return {
				map = polestarTarget.map,
				x = polestarTarget.x,
				y = polestarTarget.y,
				far = true,
			}
		end,
	})
	if not registeredMock then
		setLoadedAddons(r, { ShortestPathForever = true, Polestar = true })
		r.env.Polestar = {
			API = { version = 1 },
			Nav = {
				API = {
					version = 1,
					minor = 1,
					Target = function() return polestarTarget end,
				},
			},
		}
	end

	-- Same town -> one suggestion, source polestar
	local list = r.W.Heading.Targets()
	eq(#list, 1, "same town merges into one target")
	eq(list[1].place, "Gadgetzan", "merged place is Gadgetzan")
	eq(list[1].source, "polestar", "polestar wins source")

	local fy = r.W.ForYou()
	eq(#fy, 1, "ForYou shows one suggestion for same town")
	eq(fy[1].place, "Gadgetzan", "ForYou place is Gadgetzan")

	-- Different towns -> Polestar first, SPF second
	w:advance(11)
	spfGoal = { map = 1452, x = 0.615, y = 0.385 } -- Everlook
	list = r.W.Heading.Targets()
	eq(#list, 2, "different towns give two targets")
	eq(list[1].source, "polestar", "Polestar is first")
	eq(list[1].place, "Gadgetzan", "Polestar town is Gadgetzan")
	eq(list[2].source, "spf", "SPF is second")
	eq(list[2].place, "Everlook", "SPF town is Everlook")

	eq(st.forbiddenCalls, 0, "zero forbidden calls")
	T.clean(w)
end)

test("net.heading.spf: watch subscribes once after OnChange; filters guidance vs started/changed/ended", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	reloadHeading(r.W, r.env)
	setPlayerPos(r, 1413, 0.5, 0.5)

	local st = installFakeSPF(r, {
		journey = {
			owner = "RestedXP",
			guided = true,
			secondsLeft = 600,
			goal = { map = 1446, x = 0.515, y = 0.285 },
		},
	})

	-- Before OnChange: Subscribe is NOT called
	eq(st.subscribeCalls, 0, "Subscribe not called before OnChange")

	local notified = 0
	r.W.Heading.OnChange(function() notified = notified + 1 end)
	eq(st.subscribeCalls, 1, "Subscribe called once after OnChange")
	ok(type(st.subCb) == "function", "Subscribe received callback function")

	-- Second OnChange does not subscribe again
	r.W.Heading.OnChange(function() end)
	eq(st.subscribeCalls, 1, "Subscribe still called only once")

	-- { guidance = true } does NOT reach listener
	st.subCb({ guidance = true })
	w:advance(3)
	eq(notified, 0, "guidance-only change does not notify listener")

	-- non-table or { leg = true } does NOT reach listener
	st.subCb(nil)
	st.subCb({ leg = true })
	w:advance(3)
	eq(notified, 0, "nil/leg change does not notify listener")

	-- { changed = true } reaches listener once
	st.subCb({ changed = true })
	w:advance(3)
	eq(notified, 1, "changed reaches listener once")

	-- { started = true } reaches listener once
	st.subCb({ started = true })
	w:advance(3)
	eq(notified, 2, "started reaches listener once")

	-- { ended = true } reaches listener once
	st.subCb({ ended = true })
	w:advance(3)
	eq(notified, 3, "ended reaches listener once")

	eq(st.forbiddenCalls, 0, "zero forbidden calls")
	T.clean(w)
end)
