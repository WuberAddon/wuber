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

test("ui.bird.next_stop: combat, instance, raid, Suggestions off, birdTip off, window open give no card and never queue", function()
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
	w2:advance(5)
	ok(not (Bd2.NextStopCard() and H.visible(Bd2.NextStopCard())), "instance: not queued to pop later")
	T.clean(w2)

	-- Raid (and not queued to pop later)
	local w3, r3, W3, Bd3, state3, calls3 = setupPolestar()
	r3.env.IsInRaid = function() return true end
	state3.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls3.onFns[1]()
	w3:advance(0.1)
	ok(not (Bd3.NextStopCard() and H.visible(Bd3.NextStopCard())), "raid: no card")
	r3.env.IsInRaid = function() return false end
	w3:advance(5)
	ok(not (Bd3.NextStopCard() and H.visible(Bd3.NextStopCard())), "raid: not queued to pop later")
	T.clean(w3)

	-- Suggestions off
	local w4, r4, W4, Bd4, state4, calls4 = setupPolestar()
	W4.db.suggestions = false
	state4.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls4.onFns[1]()
	w4:advance(0.1)
	ok(not (Bd4.NextStopCard() and H.visible(Bd4.NextStopCard())), "Suggestions off: no card")
	T.clean(w4)

	-- Card switch off (birdTip = false)
	local w5, r5, W5, Bd5, state5, calls5 = setupPolestar()
	W5.db.birdTip = false
	state5.target = { map = 1446, x = 0.515, y = 0.285, next = {} }
	calls5.onFns[1]()
	w5:advance(0.1)
	ok(not (Bd5.NextStopCard() and H.visible(Bd5.NextStopCard())), "birdTip off: no card")
	T.clean(w5)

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

test("ui.bird.next_stop: since nil gives no card (chip still there); since 16s ago gives no card; Polestar signal with 20-min-old pin gives no card", function()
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

	-- since 16 seconds ago: no card
	local w2, r2, W2, Bd2, state2, calls2 = setupPolestar()
	-- Open window first so pin is not read before pinFire
	W2.UI.Toggle(true)
	local pinFire
	W2.Heading.Register({
		id = "pin",
		read = function() return { map = 1434, x = 0.270, y = 0.770, far = true, mark = true } end,
		watch = function(f) pinFire = f end,
	})
	addOpenDriver(r2, "bob runner", "Bob Runner", "Booty Bay", 5000)
	pinFire()
	w2:advance(0.1)
	local tlist = W2.Heading.Targets()
	ok(tlist[1] and type(tlist[1].since) == "number", "pin since stamped")
	W2.UI.Toggle(false)
	w2:advance(16)
	eq(Bd2.TryNextStop(), false, "since 16s ago gives no card")
	ok(not (Bd2.NextStopCard() and H.visible(Bd2.NextStopCard())), "no card when since is 16s ago")

	-- Polestar signal while best target is a pin set 20 minutes ago: no card
	w2:advance(1200)
	state2.target = nil
	calls2.onFns[1]()
	w2:advance(0.1)
	ok(not (Bd2.NextStopCard() and H.visible(Bd2.NextStopCard())), "Polestar signal with 20-min-old pin gives no card")
	T.clean(w2)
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

	-- Register a source with no signal (watch = nil, like RestedXP / Guidelime)
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	local target = nil
	W.Heading.Register({
		id = "rxp",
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
