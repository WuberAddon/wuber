-- Tests of 2.6.3 step 05d: the "Next stop" self-appearing card in UI.Bird.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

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

local function makePolestarPrepare(cfg)
	local calls = { target = 0, on = 0, onFns = {}, forbidden = 0 }
	local function prepare(env)
		local origLoaded = env.C_AddOns.IsAddOnLoaded
		local wrapped = function(n)
			if n == "Polestar" then return true, true end
			return origLoaded(n)
		end
		env.C_AddOns.IsAddOnLoaded = wrapped
		env.IsAddOnLoaded = wrapped
		local navApi = {
			version = 1,
			minor = 1,
			Target = function()
				calls.target = calls.target + 1
				if type(cfg.getTarget) == "function" then return cfg.getTarget() end
				return cfg.target
			end,
		}
		for _, bad in ipairs({ "Follow", "Unfollow", "Estimate", "Navigate", "Cancel", "Dismiss" }) do
			navApi[bad] = function()
				calls.forbidden = calls.forbidden + 1
				error("forbidden Polestar.Nav.API." .. bad)
			end
		end
		env.Polestar = {
			API = { version = 1 },
			Nav = { API = navApi },
			On = function(ev, fn)
				if ev == "STEP_CHANGED" then
					calls.on = calls.on + 1
					calls.onFns[#calls.onFns + 1] = fn
				end
			end,
		}
	end
	return prepare, calls
end

local function addOpenDriver(r, key, name, dest, price)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = name,
		addr = name,
		key = key,
		dest = dest,
		price = price or 5000,
		state = "open",
		team = 3,
		service = name .. "'s Rides",
		heard = r.env.GetTime(),
	}
end

local function clickGlobal(r, name)
	local f = r.env[name]
	ok(f ~= nil, name .. " exists")
	ok(H.visible(f), name .. " is visible")
	r:clickOn(f)
end

-- Helper to set up a rider with Polestar loaded before login, standing in The Barrens (1413),
-- with an open driver in Gadgetzan (1446) and Wuber window closed.
local function setupPolestar(opts)
	opts = opts or {}
	local state = { target = opts.initialTarget }
	local prepare, calls = makePolestarPrepare({
		getTarget = function() return state.target end,
	})
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		screenW = 1365,
		screenH = 768,
		prepare = prepare,
	})
	w:advance(15)
	setPlayerPos(r, opts.playerMap or 1413, 0.5, 0.5)
	if opts.driver ~= false then
		addOpenDriver(r, "mia runner", "Mia Runner", opts.driverDest or "Gadgetzan", opts.driverPrice or 5000)
	end
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	return w, r, r.W, r.W.Mod("UI.Bird"), state, calls
end

test("ui.bird.next_stop: Polestar STEP_CHANGED shows card once for far target, window stays closed, never names addon, same target again gives none", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	eq(calls.on, 1, "Polestar STEP_CHANGED registered once via W.Heading.OnChange")

	state.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls.onFns[1]()
	w:advance(0.1)

	local c = Bd.NextStopCard()
	ok(c and H.visible(c), "Next stop card shows after Polestar STEP_CHANGED")
	eq(W.UI.IsShown(), false, "Wuber window stays closed")
	eq(c.text.wuberText, "Next stop Gadgetzan? Mia summons there · 50s.", "card text matches spec")
	eq(c.summon.label:GetText(), "Summon me", "Summon me button text")
	eq(c.notNow.label:GetText(), "Not now", "Not now button text")
	eq((c.text.wuberText or ""):find("Polestar", 1, true), nil, "card never names Polestar")
	eq(calls.forbidden, 0, "no forbidden Polestar calls")

	-- Hide and fire STEP_CHANGED for same target again: no second card this session
	Bd.HideNextStop(true)
	ok(not H.visible(c), "card hidden")
	w:advance(310) -- past 5-min overall cooldown
	calls.onFns[1]()
	w:advance(0.1)
	ok(not H.visible(c), "same target again in same session gives no second card")

	-- Auto-fade after 60s on a fresh destination
	w:advance(3) -- past Heading.lua 2s MIN_READ_GAP
	addOpenDriver(r, "bob runner", "Bob Runner", "Booty Bay", 5000)
	state.target = { map = 1434, x = 0.270, y = 0.770, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	ok(H.visible(c), "new destination after 5-min cooldown shows card")
	w:advance(62)
	ok(not H.visible(c), "card auto-fades after its usual time")

	T.clean(w)
end)

test("ui.bird.next_stop: Not now hides card and suppresses same place for session", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	state.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls.onFns[1]()
	w:advance(0.1)

	local c = Bd.NextStopCard()
	ok(c and H.visible(c), "card shown")
	r:clickOn(c.notNow)
	w:advance(0.5)
	ok(not H.visible(c), "Not now hides card")

	w:advance(310)
	calls.onFns[1]()
	w:advance(0.1)
	ok(not H.visible(c), "same place after Not now gives no card this session")

	T.clean(w)
end)

test("ui.bird.next_stop: no open driver, driver over price limit, Booking.ON false, nonet all show no card", function()
	-- No open driver
	local w, r, W, Bd, state, calls = setupPolestar({ driver = false })
	state.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	ok(not (Bd.NextStopCard() and H.visible(Bd.NextStopCard())), "no open driver: no card")
	T.clean(w)

	-- Driver over rider's price limit
	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar({ driverPrice = 150000 }) -- 15g > default 10g
	W2.db.bookMaxGold = 10
	state2.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls2.onFns[1]()
	w2:advance(0.1)
	ok(not (Bd2.NextStopCard() and H.visible(Bd2.NextStopCard())), "driver over price limit: no card")
	T.clean(w2)

	-- W.Booking.ON = false
	local w3, r3, W3, Bd3, state3, calls3 = setupPolestar()
	W3.Booking.ON = false
	state3.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls3.onFns[1]()
	w3:advance(0.1)
	ok(not (Bd3.NextStopCard() and H.visible(Bd3.NextStopCard())), "W.Booking.ON false: no card")
	T.clean(w3)

	-- nonet (W.net.cantSend = true)
	local w4, r4, W4, Bd4, state4, calls4 = setupPolestar()
	W4.net = W4.net or {}
	W4.net.cantSend = true
	state4.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls4.onFns[1]()
	w4:advance(0.1)
	ok(not (Bd4.NextStopCard() and H.visible(Bd4.NextStopCard())), "cantSend (nonet): no card")
	T.clean(w4)
end)

test("ui.bird.next_stop: combat, instance, raid, Next stop rides off, window open give no card while they last; the waiting step comes after the instance or raid", function()
	-- Combat (and not queued to pop later when combat ends)
	local w, r, W, Bd, state, calls = setupPolestar()
	w:enterCombat(r)
	state.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	ok(not (Bd.NextStopCard() and H.visible(Bd.NextStopCard())), "combat: no card")
	-- Note: Heading.lua defers signal during combat to PLAYER_REGEN_ENABLED; when we leave combat,
	-- if target was not fresh or if we test direct combat guard, let's check both:
	-- 1) During combat TryNextStop() returns false and does not queue a UI.WhenMayOpen timer.
	eq(Bd.TryNextStop(), false, "TryNextStop returns false in combat")
	T.clean(w)

	-- Instance (and not queued to pop later)
	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar()
	r2.env.IsInInstance = function() return true, "party" end
	state2.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls2.onFns[1]()
	w2:advance(0.1)
	ok(not (Bd2.NextStopCard() and H.visible(Bd2.NextStopCard())), "instance: no card")
	r2.env.IsInInstance = function() return false, "none" end
	r2:fire("PLAYER_ENTERING_WORLD", false, false)
	w2:advance(6)
	ok(Bd2.NextStopCard() and H.visible(Bd2.NextStopCard()), "instance left: the step that still waits comes")
	T.clean(w2)

	-- Raid (and not queued to pop later)
	local w3, r3, W3, Bd3, state3, calls3 = setupPolestar()
	r3.env.IsInRaid = function() return true end
	state3.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls3.onFns[1]()
	w3:advance(0.1)
	ok(not (Bd3.NextStopCard() and H.visible(Bd3.NextStopCard())), "raid: no card")
	r3.env.IsInRaid = function() return false end
	W3.Fire("DRIVERS")
	w3:advance(6)
	ok(Bd3.NextStopCard() and H.visible(Bd3.NextStopCard()), "raid left: the step that still waits comes with the next driver news")
	T.clean(w3)

	-- its own switch off ("Next stop rides")
	local w4, r4, W4, Bd4, state4, calls4 = setupPolestar()
	W4.db.nextStop = false
	state4.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls4.onFns[1]()
	w4:advance(0.1)
	ok(not (Bd4.NextStopCard() and H.visible(Bd4.NextStopCard())), "Next stop rides off: no card")
	eq(Bd4.TryNextStop(true), false, "not by force either")
	T.clean(w4)

	-- Wuber window open
	local w6, r6, W6, Bd6, state6, calls6 = setupPolestar()
	W6.UI.Toggle(true)
	state6.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls6.onFns[1]()
	w6:advance(0.1)
	ok(not (Bd6.NextStopCard() and H.visible(Bd6.NextStopCard())), "window open: no card")
	T.clean(w6)
end)

test("ui.bird.next_stop: two different far targets within 5 min give one card; same zone gives none", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	addOpenDriver(r, "bob runner", "Bob Runner", "Booty Bay", 5000)

	state.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	local c = Bd.NextStopCard()
	ok(c and H.visible(c), "first far target shows card")

	Bd.HideNextStop(true)
	w:advance(60) -- only 1 min later (< 5 min)
	state.target = { map = 1434, x = 0.268, y = 0.770, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	ok(not H.visible(c), "second different far target within 5 min gives no card")

	-- Same zone: player in Durotar (1411), target in Razor Hill (1411)
	w:advance(310)
	setPlayerPos(r, 1411, 0.5, 0.5)
	addOpenDriver(r, "cal runner", "Cal Runner", "Razor Hill", 5000)
	state.target = { map = 1411, x = 0.52, y = 0.42, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	ok(not H.visible(c), "target in player's own zone gives no card")

	T.clean(w)
end)

test("ui.bird.next_stop: since nil gives no card (chip still there); a pin set while the window was open comes when it closes; a 20-min-old pin gives no card", function()
	-- since nil (target already there at login): no card, chip still in ForYou
	local w, r, W, Bd = setupPolestar({
		initialTarget = { map = 1446, x = 0.515, y = 0.285, next = {} },
	})
	local fy = W.ForYou()
	local foundNext = false
	for _, it in ipairs(fy) do
		if it.kind == "next" and it.place == "Gadgetzan" then foundNext = true end
	end
	ok(foundNext, "chip (ForYou next entry) is present for initial target")
	eq(Bd.TryNextStop(), false, "since nil gives no card")
	ok(not (Bd.NextStopCard() and H.visible(Bd.NextStopCard())), "no card shown for since nil")
	T.clean(w)

	-- a pin set while the window is open: its card comes when the window closes, also 16 seconds later
	local w2, r2, W2, Bd2 = setupPolestar()
	-- Open window first so the pin signal does not show the card immediately
	W2.UI.Toggle(true)
	addOpenDriver(r2, "bob runner", "Bob Runner", "Booty Bay", 5000)
	w2:advance(2.1)
	r2:setUserWaypoint(1434, 0.270, 0.770)
	w2:advance(0.1)
	local tlist = W2.Heading.Targets()
	ok(tlist[1] and type(tlist[1].since) == "number", "pin since stamped")
	w2:advance(16)
	ok(not (Bd2.NextStopCard() and H.visible(Bd2.NextStopCard())), "never over the open window")
	W2.UI.Toggle(false)
	w2:advance(6)
	ok(Bd2.NextStopCard() and H.visible(Bd2.NextStopCard()), "the pin's card comes once the window is closed")
	T.clean(w2)

	-- a pin set 20 minutes ago is no next stop any more: a driver who opens there then brings no card
	local w3, r3, W3, Bd3, state3, calls3 = setupPolestar({ driver = false })
	w3:advance(2.1)
	r3:setUserWaypoint(1434, 0.270, 0.770)
	w3:advance(1200)
	addOpenDriver(r3, "bob runner", "Bob Runner", "Booty Bay", 5000)
	W3.Fire("DRIVERS")
	w3:advance(6)
	state3.target = nil
	calls3.onFns[1]()
	w3:advance(6)
	ok(not (Bd3.NextStopCard() and H.visible(Bd3.NextStopCard())), "a 20-min-old pin gives no card")
	T.clean(w3)
end)

test("ui.bird.next_stop: source with no signal shows card after next ForYou rebuild, once; no reader gives nothing and no error", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	local Bd = W.Mod("UI.Bird")
	setPlayerPos(r, 1413, 0.5, 0.5)
	if W.UI.IsShown() then W.UI.Toggle(false) end

	-- No reader active (Polestar not loaded): nothing and no error
	eq(Bd.TryNextStop(), false, "no active reader: no card and no error")
	W.ForYouInvalidate()
	W.ForYou()
	ok(not (Bd.NextStopCard() and H.visible(Bd.NextStopCard())), "no active reader on ForYou rebuild: no card")

	-- Register a source with no signal (watch = nil, like Guidelime)
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	local target = nil
	W.Heading.Register({
		id = "guidelime",
		read = function() return target end,
	})
	-- Initial rebuild with nil target
	W.ForYouInvalidate()
	W.ForYou()
	ok(not (Bd.NextStopCard() and H.visible(Bd.NextStopCard())), "nil target: no card")

	-- Target appears; after READ_TTL (10s), next ForYou rebuild picks it up and shows card once
	w:advance(11)
	target = { map = 1446, x = 0.515, y = 0.285, far = true }
	W.ForYouInvalidate()
	W.ForYou()
	local c = Bd.NextStopCard()
	ok(c and H.visible(c), "non-signal source shows card after next ForYou rebuild")

	-- Hide and rebuild again: not shown a second time
	Bd.HideNextStop(true)
	w:advance(310)
	W.ForYouInvalidate()
	W.ForYou()
	ok(not H.visible(c), "non-signal source does not re-show same place")

	T.clean(w)
end)

test("ui.bird.next_stop: clicking real WuberRequestButton with window closed starts booking once, hides card, opens Finding; fight hides card cleanly", function()
	local w, r, W, Bd, state, calls = setupPolestar({ driver = false })
	local drv1 = T.driver(w, "Mia Runner", { spot = "Gadgetzan", netOnly = true })
	T.goOnline(drv1, { price = 5000 })
	T.settle(w)

	local origStart = W.Booking.Start
	local startCalls = 0
	local startPlace = nil
	local startRet, startWhy
	W.Booking.Start = function(place, maxC)
		startCalls = startCalls + 1
		startPlace = place
		startRet, startWhy = origStart(place, maxC)
		return startRet, startWhy
	end

	state.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls.onFns[1]()
	w:advance(0.1)

	local c = Bd.NextStopCard()
	ok(c and H.visible(c), "card visible before click")
	eq(W.UI.IsShown(), false, "Wuber window closed before click")

	-- Click the REAL named secure button WuberRequestButton
	clickGlobal(r, "WuberRequestButton")
	eq(startCalls, 1, "W.Booking.Start called once")
	eq(startPlace, "Gadgetzan", "booking started for Gadgetzan")
	ok(startRet ~= nil, "W.Booking.Start succeeded (why=" .. tostring(startWhy) .. ")")
	eq(W.Booking.State().active, true, "booking is active")
	ok(not H.visible(c), "Next stop card hides after click")
	eq(W.UI.IsShown(), true, "Wuber window opens after click")
	eq(W.UI.state.screen, "finding", "Wuber window opens on Finding screen")

	-- Reset and test combat starting while the card is up
	W.Booking.Cancel()
	W.UI.Toggle(false)
	local drv2 = T.driver(w, "Bob Runner", { spot = "Booty Bay", netOnly = true })
	T.goOnline(drv2, { price = 5000 })
	T.settle(w)
	w:advance(310)
	state.target = { map = 1434, x = 0.270, y = 0.770, next = {} }
	calls.onFns[1]()
	w:advance(0.1)
	ok(H.visible(c), "card visible for Booty Bay")

	w:enterCombat(r)
	ok(not H.visible(c), "combat hides card")
	eq(#H.forbiddenLeft(), 0, "nothing blocked when combat starts")

	T.clean(w)
end)

test("ui.bird.next_stop: Bird calls W.Heading.OnChange once and never touches Polestar, TomTom, SPF, RXP, Guidelime or C_Map directly", function()
	local src = T.readFile("Wuber/UI/Bird.lua")
	local onChangeCount = 0
	for _ in src:gmatch("W%.Heading%.OnChange%s*%(") do
		onChangeCount = onChangeCount + 1
	end
	eq(onChangeCount, 1, "W.Heading.OnChange called exactly once in Bird.lua")

	for _, name in ipairs({ "Polestar", "TomTom", "ShortestPathForever", "RXP", "Guidelime", "C_Map" }) do
		eq(src:find(name, 1, true), nil, "Bird.lua never references " .. name)
	end
end)

---------------------------------------------------------------------------
-- The card while questing: a step that could not show at once waits for its moment
---------------------------------------------------------------------------

local GADG = { map = 1446, x = 0.515, y = 0.285, next = {} }
local BOOTY = { map = 1434, x = 0.270, y = 0.770, next = {} }
local EVERLOOK = { map = 1452, x = 0.615, y = 0.385, next = {} }

local function cardUp(Bd)
	local c = Bd.NextStopCard()
	return (c and H.visible(c)) and true or false
end

-- every driver here is heard again and the rider is told, as a beacon does
local function hear(r)
	for _, d in pairs(r.W.drivers) do d.heard = r.env.GetTime() end
	r.W.Fire("DRIVERS")
end

-- seconds pass; each driver is heard every half minute so none expires
local function pass(w, r, secs)
	while secs > 0 do
		local s = math.min(30, secs)
		w:advance(s)
		hear(r)
		secs = secs - s
	end
end

local function stepTo(w, state, calls, target)
	w:advance(2.1) -- past the heading layer's 2 s read gap
	state.target = target
	calls.onFns[1]()
	w:advance(0.1)
end

test("ui.bird.next_stop: a driver who opens minutes after the step changed brings the card, once for that step", function()
	local w, r, W, Bd, state, calls = setupPolestar({ driver = false })
	stepTo(w, state, calls, GADG)
	pass(w, r, 180)
	eq(cardUp(Bd), false, "nobody drives there yet: no card")
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	W.Fire("DRIVERS")
	w:advance(6)
	eq(cardUp(Bd), true, "a driver opened there: the card comes")
	Bd.HideNextStop(true)
	pass(w, r, 1500)
	eq(cardUp(Bd), false, "the same step never shows twice, not after 25 minutes either")
	T.clean(w)
end)

test("ui.bird.next_stop: a waiting step that is over, or whose place the player has reached, gives no card", function()
	local w, r, W, Bd, state, calls = setupPolestar({ driver = false })
	stepTo(w, state, calls, GADG)
	stepTo(w, state, calls, EVERLOOK)
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	W.Fire("DRIVERS")
	w:advance(6)
	eq(cardUp(Bd), false, "the guide moved on: no card for the old step")
	T.clean(w)

	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar({ driver = false })
	stepTo(w2, state2, calls2, GADG)
	setPlayerPos(r2, 1446, 0.45, 0.32)
	addOpenDriver(r2, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	W2.Fire("DRIVERS")
	w2:advance(6)
	eq(cardUp(Bd2), false, "already in that zone, close by: no card")
	T.clean(w2)
end)

test("ui.bird.next_stop: a fight, a cinematic and the 5 minutes' gap only put the card off", function()
	-- a driver opens there during a fight
	local w, r, W, Bd, state, calls = setupPolestar({ driver = false })
	stepTo(w, state, calls, GADG)
	w:advance(30)
	w:enterCombat(r)
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	W.Fire("DRIVERS")
	w:advance(20)
	eq(cardUp(Bd), false, "never in combat")
	w:leaveCombat(r)
	w:advance(6)
	eq(cardUp(Bd), true, "the fight is over: the card comes")

	-- the next step changes inside the 5 minutes: it comes when they are over, with no other event
	Bd.HideNextStop(true)
	addOpenDriver(r, "bob runner", "Bob Runner", "Booty Bay", 5000)
	stepTo(w, state, calls, BOOTY)
	pass(w, r, 240)
	eq(cardUp(Bd), false, "not inside 5 minutes of the last card")
	for _, d in pairs(W.drivers) do d.heard = r.env.GetTime() + 100 end
	w:advance(70)
	eq(cardUp(Bd), true, "after the gap the waiting step comes")
	T.clean(w)

	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar()
	r2:fire("CINEMATIC_START")
	stepTo(w2, state2, calls2, GADG)
	w2:advance(20)
	eq(cardUp(Bd2), false, "never over a cinematic")
	r2:fire("CINEMATIC_STOP")
	w2:advance(6)
	eq(cardUp(Bd2), true, "the cinematic is over: the card comes")
	T.clean(w2)
end)

test("ui.bird.next_stop: the same place again only for a new step there and 20 minutes after it last showed", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	stepTo(w, state, calls, GADG)
	eq(cardUp(Bd), true, "first step in Gadgetzan")
	Bd.HideNextStop(true)
	pass(w, r, 360)
	stepTo(w, state, calls, EVERLOOK)
	pass(w, r, 60)
	stepTo(w, state, calls, GADG)
	pass(w, r, 600)
	eq(cardUp(Bd), false, "a new step there, but not yet 20 minutes")
	pass(w, r, 240)
	eq(cardUp(Bd), true, "20 minutes are over and the new step is still on")
	T.clean(w)
end)

test("ui.bird.next_stop: Not now keeps a place quiet for the session; a card that ran out twice does too", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	stepTo(w, state, calls, GADG)
	r:clickOn(Bd.NextStopCard().notNow)
	stepTo(w, state, calls, EVERLOOK)
	pass(w, r, 1300)
	stepTo(w, state, calls, GADG)
	pass(w, r, 60)
	eq(cardUp(Bd), false, "Not now: quiet, for a new step later too")
	T.clean(w)

	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar()
	for i = 1, 3 do
		stepTo(w2, state2, calls2, GADG)
		eq(cardUp(Bd2), i < 3, "visit " .. i)
		pass(w2, r2, 70)
		eq(cardUp(Bd2), false, "visit " .. i .. " ran out")
		stepTo(w2, state2, calls2, EVERLOOK)
		pass(w2, r2, 1300)
	end
	T.clean(w2)
end)

test("ui.bird.next_stop: a step the guide tells of while the player logs in is an old one: no card, a later driver brings none", function()
	local state = { target = nil }
	local prepare, calls = makePolestarPrepare({ getTarget = function() return state.target end })
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, prepare = prepare })
	w:advance(4)
	setPlayerPos(r, 1413, 0.5, 0.5)
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	local Bd = r.W.Mod("UI.Bird")
	state.target = GADG
	calls.onFns[1]()
	w:advance(1)
	eq(cardUp(Bd), false, "no card at login")
	w:advance(60)
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	r.W.Fire("DRIVERS")
	w:advance(6)
	eq(cardUp(Bd), false, "nor when a driver opens there later")
	T.clean(w)
end)

test("ui.bird.next_stop: a burst of driver news arms one timer, and none with the card switched off", function()
	local w, r, W, Bd, state, calls = setupPolestar({ driver = false })
	stepTo(w, state, calls, GADG)
	w:advance(10)
	local armed, orig = 0, W.After
	W.After = function(s, fn)
		if s == 5 then armed = armed + 1 end
		return orig(s, fn)
	end
	for _ = 1, 50 do W.Fire("DRIVERS") end
	eq(armed, 1, "one timer for 50 changes")
	w:advance(6)
	W.db.nextStop = false
	armed = 0
	for _ = 1, 50 do W.Fire("DRIVERS") end
	eq(armed, 0, "no timer while the setting is off")
	W.After = orig
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Its own setting, "Next stop rides" (W.db.nextStop): the card obeys this one only
---------------------------------------------------------------------------

test("ui.bird.next_stop setting: with Suggestions and Flight offers off the card still comes, at the step and later when a driver opens", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	W.db.suggestions, W.db.birdTip, W.db.flightOffers = false, false, false
	stepTo(w, state, calls, GADG)
	eq(cardUp(Bd), true, "at the step")
	T.clean(w)

	-- and nothing else has to ask for the suggestions: W.ForYou is never called here
	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar({ driver = false })
	W2.db.suggestions, W2.db.birdTip, W2.db.flightOffers = false, false, false
	local asked, orig = 0, W2.ForYou
	W2.ForYou = function(...) asked = asked + 1 return orig(...) end
	stepTo(w2, state2, calls2, GADG)
	pass(w2, r2, 120)
	addOpenDriver(r2, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	W2.Fire("DRIVERS")
	w2:advance(6)
	eq(cardUp(Bd2), true, "a driver opened there later")
	eq(asked, 0, "the card does not need the suggestions to be built")
	T.clean(w2)
end)

test("ui.bird.next_stop setting: on for everybody, an old save without it and with Suggestions and Flight offers off too", function()
	local saved = { suggestions = false, birdTip = false, flightOffers = false }
	local w = T.newWorld()
	local r = T.rider(w, "Rida", { prepare = function(env) env.WuberDB = saved end })
	w:advance(4)
	eq(r.W.db.suggestions, false, "the old save was read")
	eq(r.W.db.nextStop, true, "the new setting is on")
	T.clean(w)
end)

test("ui.bird.next_stop setting: switching it off takes a card on screen away; switching it on lets the waiting step come", function()
	local w, r, W, Bd, state, calls = setupPolestar()
	stepTo(w, state, calls, GADG)
	eq(cardUp(Bd), true, "the card is up")
	W.db.nextStop = false
	W.Fire("SETTINGS", "nextStop")
	w:advance(0.5)
	eq(cardUp(Bd), false, "switched off: gone at once")
	T.clean(w)

	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar()
	W2.db.nextStop = false
	stepTo(w2, state2, calls2, GADG)
	pass(w2, r2, 30)
	eq(cardUp(Bd2), false, "off: no card")
	W2.db.nextStop = true
	W2.Fire("SETTINGS", "nextStop")
	w2:advance(6)
	eq(cardUp(Bd2), true, "switched on: the step that still waits comes")
	T.clean(w2)
end)

test("ui.bird.next_stop setting: the \"Next stop\" row on Ride home follows Suggestions, not this switch", function()
	local w, r, W, Bd, state = setupPolestar()
	state.target = GADG
	local function rowShown()
		W.ForYouInvalidate()
		W.UI.Refresh(true)
		w:advance(0.5)
		return #r:findText("^Next stop · ") > 0
	end
	W.db.nextStop = false
	W.UI.Toggle(true)
	w:advance(11)
	eq(rowShown(), true, "Suggestions on, the card's switch off: the row is there")
	W.db.nextStop, W.db.suggestions = true, false
	W.Fire("SETTINGS", "suggestions")
	eq(rowShown(), false, "Suggestions off, the card's switch on: no row")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- An hour of levelling with each guide's own reader: how often the card shows
---------------------------------------------------------------------------

local function guideClient(kind)
	local send
	local function loaded(env, name)
		local orig = env.C_AddOns.IsAddOnLoaded
		local fn = function(n)
			if n == name then return true, true end
			return orig(n)
		end
		env.C_AddOns.IsAddOnLoaded, env.IsAddOnLoaded = fn, fn
	end
	local prepare
	if kind == "polestar" then
		local cur
		local p, calls = makePolestarPrepare({ getTarget = function() return cur end })
		prepare = p
		send = function(t)
			cur = t
			for _, fn in ipairs(calls.onFns) do fn() end
		end
	elseif kind == "tomtom" then
		local fns = {}
		prepare = function(env)
			loaded(env, "TomTom")
			env.TomTom = {
				IsCrazyArrowEmpty = function() return false end,
				RegisterCallback = function(_, _, fn) fns[#fns + 1] = fn end,
			}
		end
		send = function(t)
			for _, fn in ipairs(fns) do fn("ArrowTargetChanged", { t.map, t.x, t.y }) end
		end
	else
		local arrow = { IsShown = function() return true end }
		prepare = function(env)
			loaded(env, "RXPGuides")
			env.RXPG_ARROW = arrow
		end
		send = function(t)
			arrow.element = { zone = t.map, x = t.x * 100, y = t.y * 100, arrow = true, step = { active = true, elements = {} } }
		end
	end
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, prepare = prepare })
	w:advance(15)
	r.W.TravelSaved = function() return 600 end
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	return w, r, send
end

-- plan: rows of { minute, what, ... }: "zone" map; "step" map x y; "open"/"shut" place; "window" true/false.
-- A fight runs from second 10 to second 40 of every minute. Returns how many cards came up, and their minutes.
local function hour(kind, plan)
	local w, r, send = guideClient(kind)
	local Bd = r.W.Mod("UI.Bird")
	local open, shown, at, was, i = {}, 0, {}, false, 1
	for t = 0, 3595, 5 do
		while plan[i] and plan[i][1] * 60 <= t do
			local p = plan[i]
			if p[2] == "zone" then setPlayerPos(r, p[3], 0.5, 0.5)
			elseif p[2] == "step" then send({ map = p[3], x = p[4], y = p[5] })
			elseif p[2] == "open" then open[p[3]] = true
			elseif p[2] == "shut" then
				open[p[3]] = nil
				r.W.drivers[p[3]:lower()] = nil
			elseif p[2] == "window" then r.W.UI.Toggle(p[3]) end
			i = i + 1
		end
		if t % 30 == 0 then
			for place in pairs(open) do addOpenDriver(r, place:lower(), "Mia Runner", place, 5000) end
			r.W.Fire("DRIVERS")
		end
		if t % 60 == 10 then w:enterCombat(r) elseif t % 60 == 40 then w:leaveCombat(r) end
		w:advance(5)
		local up = cardUp(Bd)
		if up then
			eq(r.W.InCombat(), false, kind .. ": never in combat")
			eq(r.W.UI.IsShown(), false, kind .. ": never over the window")
		end
		if up and not was then
			shown = shown + 1
			at[#at + 1] = string.format("%.1f", t / 60)
		end
		was = up
	end
	T.clean(w)
	return shown, table.concat(at, " ")
end

local GUIDES = { "rxp", "polestar", "tomtom" }

test("ui.bird.next_stop hour: a normal levelling hour shows the card a few times with RestedXP, Polestar and TomTom", function()
	local plan = {
		{ 0, "zone", 1413 }, { 0, "step", 1413, 0.40, 0.90 }, { 5, "step", 1413, 0.62, 0.37 },
		{ 8.25, "step", 1454, 0.5, 0.6 }, { 9.5, "open", "Orgrimmar" }, { 13, "zone", 1454 }, { 13, "shut", "Orgrimmar" },
		{ 18, "step", 1411, 0.52, 0.42 }, { 21, "zone", 1411 }, { 21, "step", 1411, 0.40, 0.20 },
		{ 29, "open", "Orgrimmar" }, { 30, "window", true }, { 30, "step", 1454, 0.5, 0.6 }, { 30.75, "window", false },
		{ 34, "zone", 1454 }, { 34, "open", "Gadgetzan" }, { 34, "step", 1446, 0.515, 0.285 },
		{ 42, "zone", 1446 }, { 42, "step", 1446, 0.30, 0.60 }, { 42, "shut", "Orgrimmar" },
		{ 52, "step", 1454, 0.5, 0.6 }, { 55, "open", "Orgrimmar" }, { 58, "zone", 1454 },
	}
	local said = {}
	for _, g in ipairs(GUIDES) do
		local n, at = hour(g, plan)
		said[#said + 1] = g .. "=" .. n .. " (" .. at .. ")"
	end
	local line = table.concat(said, ", ")
	for _, s in ipairs(said) do
		local n = tonumber(s:match("=(%d+)"))
		eq(n, 4, "4 cards in the hour: " .. line)
	end
end)

test("ui.bird.next_stop hour: a guide that sends the player to a far town every 6 minutes still gives at most 5 cards", function()
	local far = { { "Gadgetzan", 1446, 0.515, 0.285 }, { "Booty Bay", 1434, 0.270, 0.770 }, { "Everlook", 1452, 0.615, 0.385 },
		{ "Cenarion Hold", 1451, 0.505, 0.345 }, { "Orgrimmar", 1454, 0.5, 0.6 } }
	local plan = { { 0, "zone", 1413 } }
	for _, p in ipairs(far) do plan[#plan + 1] = { 0, "open", p[1] } end
	for k = 0, 9 do
		local p = far[k % 5 + 1]
		plan[#plan + 1] = { k * 6, "step", p[2], p[3], p[4] }
	end
	for _, g in ipairs(GUIDES) do
		local n, at = hour(g, plan)
		eq(n, 5, g .. " stops at 5 cards in the hour (" .. at .. ")")
	end
end)

-- Polestar points at Gadgetzan now, as a new step.
local GADGETZAN = { map = 1446, x = 0.515, y = 0.285, next = {} }
local function cardUp(Bd)
	local c = Bd.NextStopCard() -- (nil until the first one)
	return c ~= nil and H.visible(c)
end
local function step(state, calls, target)
	state.target = target
	calls.onFns[1]()
end

test("ui.bird.next_stop: never while the player is dead or a ghost; one look again once they live", function()
	local w, r, _, Bd, state, calls = setupPolestar()
	local dead = true
	r.env.UnitIsDeadOrGhost = function(unit) return unit == "player" and dead end
	r:fire("PLAYER_DEAD")
	step(state, calls, GADGETZAN)
	w:advance(10)
	ok(not cardUp(Bd), "dead: no card")
	r:fire("PLAYER_ALIVE") -- (the spirit is released: a ghost)
	r.W.Fire("DRIVERS")
	w:advance(30)
	ok(not cardUp(Bd), "a ghost: no card")
	dead = false
	r:fire("PLAYER_UNGHOST")
	w:advance(8)
	ok(cardUp(Bd), "alive: the waiting step comes by itself")

	dead = true
	r:fire("PLAYER_DEAD")
	ok(not cardUp(Bd), "dying takes a card on screen away")
	dead = false
	r:fire("PLAYER_ALIVE")
	w:advance(30)
	ok(not cardUp(Bd), "and living again is no way round the usual gap")
	T.clean(w)
end)

test("ui.bird.next_stop: opening the window on the page it was on takes the card away; it comes back only inside its limits", function()
	local w, _, W, Bd, state, calls = setupPolestar()
	w:advance(1)
	step(state, calls, GADGETZAN)
	w:advance(1)
	ok(cardUp(Bd), "the card is there")
	W.UI.Toggle(true)
	ok(W.UI.IsShown(), "the window is open")
	ok(not cardUp(Bd), "the card is gone at once")
	w:advance(3)
	ok(not cardUp(Bd), "and stays away over the open window")
	W.UI.Toggle(false)
	w:advance(30)
	ok(not W.UI.IsShown(), "the window is closed")
	ok(not cardUp(Bd), "closing it at once brings no second card inside the gap")
	T.clean(w)
end)
