-- "Next stop": where a guide addon sends the player and a driver summons there. (3.0.0) No card says it by itself any more: Ride home has the
-- row "Summon me to Gadgetzan" (its switch: Settings, Riding, "Suggestions").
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

local function addOpenDriver(r, key, name, dest, price, avgSummon)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = name,
		addr = name,
		key = key,
		dest = dest,
		price = price or 5000,
		avgSummon = avgSummon,
		state = "open",
		team = 3,
		service = name .. "'s Rides",
		heard = r.env.GetTime(),
	}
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

local GADG = { map = 1446, x = 0.515, y = 0.285, next = {} }
local BOOTY = { map = 1434, x = 0.270, y = 0.770, next = {} }
local EVERLOOK = { map = 1452, x = 0.615, y = 0.385, next = {} }

local function stepTo(w, state, calls, target)
	w:advance(2.1) -- past the heading layer's 2 s read gap
	state.target = target
	for _, fn in ipairs(calls.onFns) do fn() end -- (Ride home listens from the first time it is open)
	w:advance(0.1)
end

-- what of Wuber's stands on the game's own screen
local function onScreen(r)
	local out = {}
	for _, kid in ipairs({ r.env.UIParent:GetChildren() }) do
		if H.visible(kid) then out[#out + 1] = tostring(kid:GetName() or "a frame without a name") end
	end
	table.sort(out)
	return table.concat(out, ", ")
end

test("ui.bird.next_stop: a guide's steps to far places, with an open driver there before or later, bring nothing on the screen; Ride home has the row", function()
	local w, r, W, _, state, calls = setupPolestar()
	local before = onScreen(r)
	for _, step in ipairs({ GADG, BOOTY, EVERLOOK, GADG }) do
		stepTo(w, state, calls, step)
		for _ = 1, 12 do
			pass(w, r, 30)
			eq(onScreen(r), before, "nothing comes up")
		end
		addOpenDriver(r, "bob runner", "Bob Runner", "Booty Bay", 5000)
	end
	eq(calls.forbidden, 0, "and nothing of the guide's was moved")
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(11)
	W.ForYouInvalidate()
	W.UI.Refresh(true)
	w:advance(0.5)
	eq(#r:findText("^Summon me to Gadgetzan$"), 1, "the row is on Ride home")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.bird.next_stop: UI.Bird follows no guide: it never touches W.Heading, Polestar, TomTom, SPF, RXP, Guidelime or C_Map", function()
	local src = T.readFile("Wuber/UI/Bird.lua")
	for _, name in ipairs({ "W%.Heading", "Polestar", "TomTom", "ShortestPathForever", "RXP", "Guidelime", "C_Map" }) do
		eq(src:find(name), nil, "Bird.lua never references " .. name)
	end
end)

test("ui.bird.next_stop setting: one switch; whoever had Next stop rides or Suggestions off in 2.9 keeps them off", function()
	for _, saved in ipairs({ { suggestions = false, nextStop = true }, { suggestions = true, nextStop = false }, { suggestions = true, nextStop = true } }) do
	local off = saved.suggestions == false or saved.nextStop == false
	local w = T.newWorld()
	local r = T.rider(w, "Rida", { prepare = function(env) env.WuberDB = saved end })
	w:advance(4)
	eq(r.W.db.suggestions, not off)
	eq(r.W.db.nextStop, true, "taken over once: a later click on Suggestions counts")
	T.clean(w)
	end
end)

test("ui.bird.next_stop setting: the single Ride home Summon me row obeys Suggestions", function()
	local w, r, W, Bd, state = setupPolestar()
	state.target = GADG
	local function rowShown()
		W.ForYouInvalidate()
		W.UI.Refresh(true)
		w:advance(0.5)
		return #r:findText("^Summon me to ") > 0
	end
	W.db.suggestions = false
	W.UI.Toggle(true)
	w:advance(11)
	W.Fire("SETTINGS", "suggestions")
	eq(rowShown(), false, "Suggestions off: Ride home Summon me row is hidden")
	W.db.suggestions = true
	W.Fire("SETTINGS", "suggestions")
	eq(rowShown(), true, "on, with an open driver: single Summon me to Gadgetzan row shows")
	T.clean(w)
end)

test("ui.bird.next_stop: Ride home with guide step shows zero quest/guide clutter (no drivers = nothing; open driver = one button)", function()
	-- Login with guide step + quest log + Hearthstone on cooldown + NO drivers
	local w, r, W, Bd, state = setupPolestar({
		driver = false,
		initialTarget = GADG,
	})
	r:setBindLocation("Orgrimmar")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)
	r:setQuestLog({
		{ title = "Tanaris", isHeader = true },
		{ title = "Wastewander Justice", isHeader = false },
		{ title = "Water Pouch Bounty", isHeader = false },
	})
	W.db.coach = true
	W.db.advanced = true
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.ForYouInvalidate()
	W.UI.RefreshNow()
	local home = W.UI.state.screens.home
	ok(not (home.forYou and home.forYou:IsShown()), "no drivers: Ride home forYou row is hidden")
	eq(#r:findText("quest"), 0, "no drivers: zero quest text on Ride home")
	eq(#r:findText("nobody yet"), 0, "no drivers: zero nobody yet text on Ride home")
	eq(#r:findText("Next stop"), 0, "no drivers: zero Next stop text on Ride home")
	eq(#r:findText("Home ·"), 0, "no drivers: zero Hearthstone clutter on Ride home")

	-- Now add an open driver for Gadgetzan: Ride home shows at most ONE clean "Summon me to Gadgetzan" button
	addOpenDriver(r, "mia runner", "Mia Runner", "Gadgetzan", 5000)
	W.Fire("DRIVERS")
	W.ForYouInvalidate()
	W.UI.RefreshNow()
	dofile(T.dir .. "/v3_home/named.lua")(W) -- (home.forYou, before and after the new driver list is joined)
	ok(home.forYou and home.forYou:IsShown(), "open driver: single row shown")
	eq(#r:findText("^Summon me to Gadgetzan$"), 1, "open driver: exactly one Summon me to Gadgetzan button")
	eq(#r:findText("quest"), 0, "open driver: still zero quest text")
	eq(#r:findText("nobody yet"), 0, "open driver: still zero nobody yet text")
	eq(#r:findText("Home ·"), 0, "open driver: still zero Home · text")
	T.clean(w)
end)

test("ui.bird.next_stop: Ride home's row names the final stop, never the dock or an unresolved boat, zeppelin or flight", function()
	local w, r, W, _, state, calls = setupPolestar({ driver = false })
	r.player.faction = "Horde"
	addOpenDriver(r, "uc lock", "Uc Lock", "Undercity", 5000)
	addOpenDriver(r, "rh lock", "Rh Lock", "Razor Hill", 5000)
	W.db.coach = true
	local function row()
		if not W.UI.IsShown() then W.UI.Toggle(true) w:advance(11) end
		hear(r)
		W.ForYouInvalidate()
		W.UI.Refresh(true)
		w:advance(0.5)
		return table.concat(r:visibleTexts(), "\n"):match("Summon me to ([^\n]+)")
	end
	-- Public Target().final resolves Undercity instead of Durotar departure tower
	stepTo(w, state, calls, {
		map = 1411, x = 0.508, y = 0.138,
		kind = "zeppelin",
		next = { map = 1420, x = 0.61, y = 0.59 },
		final = { map = 1458, x = 0.5, y = 0.5 },
	})
	local tgts = W.Heading.Targets()
	eq(tgts[1] and tgts[1].place, "Undercity", "Heading.Targets resolves public final stop to Undercity")
	eq(row(), "Undercity", "Ride home offers Undercity, not the departure dock's zone")
	T.clean(w)

	-- Unresolved zeppelin / boat with next == nil and no route returns nothing (never departure dock)
	w, r, W, _, state, calls = setupPolestar({ driver = false })
	r.player.faction = "Horde"
	addOpenDriver(r, "gz lock", "Gz Lock", "Gadgetzan", 5000)
	W.db.coach = true
	for _, kind in ipairs({ "fly", "boat", "zeppelin" }) do
		stepTo(w, state, calls, { map = 1446, x = 0.515, y = 0.285, kind = kind, next = nil })
		eq(row(), nil, kind .. " with next=nil and no route offers nothing")
	end
	stepTo(w, state, calls, GADG)
	eq(row(), "Gadgetzan", "control: a step on foot there has the row")
	T.clean(w)
end)
