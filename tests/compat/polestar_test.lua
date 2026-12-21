-- Tests of Compat.Polestar (optional Polestar menu row bridge, behind W.db.polestarMenu = false).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA = T.ANA

local INTERNAL_KEYS = { "Engine", "Lookup", "RegisterGuide", "RegisterPack", "On", "Off" }
local INTERNAL_NAV_KEYS = { "GetRoute", "travel", "SetTarget", "EstimateTravel" }
local FORBIDDEN_NAV_API = { "Follow", "Unfollow", "Estimate", "Navigate", "Cancel", "Dismiss" }

local function setPolestarLoaded(c, loaded)
	local kept = {}
	for _, a in ipairs(c.addons) do
		if a ~= "Polestar" then kept[#kept + 1] = a end
	end
	if loaded then kept[#kept + 1] = "Polestar" end
	c.addons = kept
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

local function makeDriver(w, name, dest, price)
	local d = T.driver(w, name, { spot = dest, netOnly = true })
	T.goOnline(d, { price = price })
	return d
end

local function placeCoordsOf(W, placeName)
	local p = W.ExactPlace(placeName)
	ok(p ~= nil, "place exists: " .. tostring(placeName))
	local m = p.mapID or (p.at and p.at[1])
	local x = p.x or (p.at and p.at[2])
	local y = p.y or (p.at and p.at[3])
	ok(m and x and y, "place has map/x/y: " .. tostring(placeName))
	return m, x, y
end

local function makeThrowingTable(base, forbidden, hits, prefix)
	local forbiddenSet = {}
	for _, k in ipairs(forbidden) do forbiddenSet[k] = true end
	return setmetatable(base, {
		__index = function(_, k)
			if forbiddenSet[k] then
				hits.internals = hits.internals + 1
				hits.internalNames[#hits.internalNames + 1] = prefix .. tostring(k)
				error("forbidden internal Polestar access: " .. prefix .. tostring(k))
			end
			return nil
		end,
	})
end

local function installFakePolestar(c, cfg)
	cfg = cfg or {}
	setPolestarLoaded(c, cfg.loaded ~= false)
	local state = {
		registered = 0,
		items = {},
		targetCalls = 0,
		internals = 0,
		internalNames = {},
	}
	local navApiBase = {
		version = cfg.navVersion ~= nil and cfg.navVersion or 1,
		minor = cfg.navMinor ~= nil and cfg.navMinor or 1,
	}
	if cfg.targetField ~= nil then
		navApiBase.Target = cfg.targetField
	elseif not cfg.noTarget then
		navApiBase.Target = function()
			state.targetCalls = state.targetCalls + 1
			if cfg.throwTarget then error("target boom") end
			if type(cfg.getTarget) == "function" then return cfg.getTarget() end
			return cfg.target
		end
	end
	local navApi = makeThrowingTable(navApiBase, FORBIDDEN_NAV_API, state, "Nav.API.")
	local nav = nil
	if not cfg.noNav then
		local navBase = {}
		if not cfg.noNavApi then navBase.API = navApi end
		nav = makeThrowingTable(navBase, INTERNAL_NAV_KEYS, state, "Nav.")
	end
	local pBase = { Nav = nav }
	if not cfg.noApi then
		if cfg.api ~= nil then
			pBase.API = cfg.api
		else
			local apiVer = 1
			if cfg.apiVersion ~= nil then apiVer = cfg.apiVersion end
			pBase.API = { version = apiVer }
		end
	end
	if cfg.regField ~= nil then
		pBase.RegisterMenuItem = cfg.regField
	elseif not cfg.noRegister then
		pBase.RegisterMenuItem = function(spec)
			state.registered = state.registered + 1
			if cfg.throwRegister then error("register boom") end
			if cfg.registerReturns ~= nil then return cfg.registerReturns end
			state.items[#state.items + 1] = spec
			return true
		end
	end
	local p = makeThrowingTable(pBase, INTERNAL_KEYS, state, "")
	c.env.Polestar = p
	return p, state
end

test("compat.polestar: contract, defaults, InitDB guard, and off-by-default touches nothing", function()
	local W, w, r, Mod = T.contract("Compat.Polestar", "tests/compat/polestar_test.lua", {
		["Mod.ITEM_ID"] = "string",
		["Mod.LABEL"] = "string",
		["Mod.Sync"] = "function",
		["Mod.ResolvePlace"] = "function",
		["Mod.HasOpenDriver"] = "function",
		["Mod.IsShown"] = "function",
		["Mod.Click"] = "function",
	})
	eq(W.DEFAULTS.polestarMenu, false, "default in W.DEFAULTS is false")
	eq(W.db.polestarMenu, false, "new saved file gets false")
	eq(Mod.LABEL, "Summon me to this step's place", "row label")

	-- Non-boolean corrupted saved value is normalized back to false by W.InitDB()
	W.db.polestarMenu = "yes"
	W.InitDB()
	eq(W.db.polestarMenu, false, "InitDB normalizes non-boolean polestarMenu to false")

	-- Switch off: even when Polestar is loaded, never read global Polestar or call RegisterMenuItem
	setPolestarLoaded(r, true)
	local touched = 0
	r.env.Polestar = setmetatable({}, {
		__index = function()
			touched = touched + 1
			error("Polestar touched while switch is off")
		end,
	})
	eq(Mod.Sync(), false, "Sync returns false when switch off")
	eq(Mod.IsShown(), false, "IsShown returns false when switch off")
	eq(Mod.Click(), false, "Click returns false when switch off")
	eq(touched, 0, "Polestar global never touched while switch is off")

	T.clean(w)
end)

test("compat.polestar: not loaded never touches global Polestar even when switch is on", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("Compat.Polestar")
	W.db.polestarMenu = true
	setPolestarLoaded(r, false)

	local touched = 0
	r.env.Polestar = setmetatable({}, {
		__index = function()
			touched = touched + 1
			error("Polestar touched while addon not loaded")
		end,
	})
	eq(Mod.Sync(), false, "Sync false when Polestar not loaded")
	eq(Mod.IsShown(), false, "IsShown false when Polestar not loaded")
	eq(Mod.Click(), false, "Click false when Polestar not loaded")
	eq(touched, 0, "Polestar global never touched when not loaded")

	T.clean(w)
end)

test("compat.polestar: RegisterMenuItem absent vs present, idempotent, wildcard SETTINGS, zero internals", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("Compat.Polestar")
	setPlayerPos(r, 1413, 0.5, 0.5)
	W.db.polestarMenu = true

	-- Absent RegisterMenuItem: quiet, no error, does not permanently poison the table
	local p, state = installFakePolestar(r, { noRegister = true, target = { map = 1434, x = 0.27, y = 0.77 } })
	eq(Mod.Sync(), false, "absent RegisterMenuItem returns false")
	eq(state.registered, 0, "nothing registered")
	eq(state.internals, 0, "zero internals touched: " .. table.concat(state.internalNames, ", "))

	-- Non-function RegisterMenuItem: quiet, no error
	p.RegisterMenuItem = "not_a_fn"
	eq(Mod.Sync(), false, "non-function RegisterMenuItem returns false")

	-- Appears later on same table: registers via wildcard SETTINGS (key == nil), then idempotent
	p.RegisterMenuItem = function(spec)
		state.registered = state.registered + 1
		state.items[#state.items + 1] = spec
		return true
	end
	W.Fire("SETTINGS", nil)
	eq(state.registered, 1, "wildcard SETTINGS registers once RegisterMenuItem exists")
	eq(Mod.Sync(), true, "repeated Sync stays true")
	r:fire("ADDON_LOADED", "Polestar")
	W.Fire("SETTINGS", "polestarMenu")
	eq(state.registered, 1, "registered exactly once")
	eq(#state.items, 1, "one menu item added")
	local item = state.items[1]
	eq(item.id, "wuber_summon_step", "item id")
	eq(item.addon, "Wuber", "item addon metadata")
	eq(item.text, "Summon me to this step's place", "item text")
	eq(type(item.shown), "function", "item.shown is a function")
	eq(type(item.onClick), "function", "item.onClick is a function")
	eq(state.internals, 0, "zero internals touched: " .. table.concat(state.internalNames, ", "))

	T.clean(w)
end)

test("compat.polestar: driver open vs other-place/paused/none, price limit, already-there, opposite faction, switch toggled off", function()
	local w = T.newWorld()
	local r = T.rider(w)
	setPlayerPos(r, 1413, 0.5, 0.5)
	local W = r.W
	-- Driver open at a different place (Gadgetzan) must not show row for Booty Bay
	local other = makeDriver(w, "OtherLock", "Gadgetzan", 50000)
	T.settle(w)

	local curTarget = { map = 1434, x = 0.27, y = 0.77 } -- Booty Bay (Stranglethorn Vale)
	local _, state = installFakePolestar(r, { getTarget = function() return curTarget end })

	-- Switch starts off; turning on via SETTINGS registers automatically
	eq(state.registered, 0, "not registered while off")
	W.db.polestarMenu = true
	W.Fire("SETTINGS", "polestarMenu")
	eq(state.registered, 1, "registered when SETTINGS polestarMenu turns on")
	local item = state.items[1]
	ok(item ~= nil, "item registered")

	-- Only Gadgetzan driver open -> hidden for Booty Bay
	eq(item.shown(), false, "hidden when open driver is only at a different place")
	eq(item.onClick(), false, "click blocked when open driver is only at a different place")

	-- Open driver at Booty Bay -> shown true, click opens confirm/place screen
	local d = makeDriver(w, ANA, "Booty Bay", 50000) -- 5g
	T.settle(w)
	eq(item.shown(), true, "shown true when open driver exists at step place")
	eq(state.internals, 0, "zero internals touched before click: " .. table.concat(state.internalNames, ", "))
	eq(W.UI.IsShown(), false, "window closed before click")
	eq(item.onClick(), true, "onClick returns true")
	eq(state.internals, 0, "zero internals touched on click: " .. table.concat(state.internalNames, ", "))
	eq(W.UI.IsShown(), true, "window opened")
	eq(W.UI.state.screen, "confirm", "confirm/place screen opened")
	eq(W.UI.state.placeName, "Booty Bay", "placeName is Booty Bay")

	-- Price limit excludes driver -> hidden and click blocked
	W.UI.Toggle(false)
	w:advance(0.5)
	eq(W.UI.IsShown(), false, "window closed before price-limit check")
	W.db.bookMaxGold = 1 -- 1g < 5g
	eq(item.shown(), false, "hidden when driver price exceeds bookMaxGold")
	eq(item.onClick(), false, "click blocked when driver price exceeds bookMaxGold")
	eq(W.UI.IsShown(), false, "window stays closed")
	W.db.bookMaxGold = 10

	-- Driver closes between menu open and click -> click re-checks and refuses
	d.W.Drive.SetOpen(false)
	w:advance(6)
	T.settle(w)
	eq(W.Booking.Plan("Booty Bay", 100000).count, 0, "driver is actually offline")
	eq(item.shown(), false, "hidden when no open driver at step place")
	eq(item.onClick(), false, "click blocked when no open driver at step place")
	eq(W.UI.IsShown(), false, "window stays closed")

	-- Re-open driver, switch turned back off -> hidden and click blocked
	T.goOnline(d, { price = 50000 })
	w:advance(6)
	T.settle(w)
	eq(W.Booking.Plan("Booty Bay", 100000).count, 1, "driver is actually back online")
	eq(item.shown(), true, "shown again when driver re-opens")
	W.db.polestarMenu = false
	W.Fire("SETTINGS", "polestarMenu")
	eq(item.shown(), false, "hidden once switch turned back off")
	eq(item.onClick(), false, "click blocked once switch turned back off")
	W.db.polestarMenu = true

	-- Already at the step's place -> hidden and click blocked
	local origAlreadyAt = W.AlreadyAt
	W.AlreadyAt = function(place) if place == "Booty Bay" then return "Booty Bay" end end -- stub: returns place name when player is already there; avoids relocating rider mid-test
	eq(item.shown(), false, "hidden when already at step place")
	eq(item.onClick(), false, "click blocked when already at step place")
	W.AlreadyAt = origAlreadyAt

	-- Opposite-faction town (Stormwind City for Horde rider) -> hidden via W.PlaceUsable
	local swM, swX, swY = placeCoordsOf(W, "Stormwind City")
	curTarget = { map = swM, x = swX, y = swY }
	local origPlan = W.Booking.Plan
	W.Booking.Plan = function() return { drivers = { { name = "Fake" } }, count = 1 } end -- stub: returns a fake open driver to prove W.PlaceUsable blocks opposite-faction town before driver check
	eq(item.shown(), false, "hidden for opposite-faction town")
	eq(item.onClick(), false, "click blocked for opposite-faction town")
	W.Booking.Plan = origPlan
	curTarget = { map = 1434, x = 0.27, y = 0.77 }

	-- W.Booking.ON = false -> hidden
	W.Booking.ON = false
	eq(item.shown(), false, "hidden when Booking.ON is false")
	eq(item.onClick(), false, "click blocked when Booking.ON is false")
	W.Booking.ON = true

	for _, nm in ipairs(state.internalNames) do
		eq(nm, "Compat", "zero non-Compat internals touched: " .. table.concat(state.internalNames, ", "))
	end
	local _ = other
	T.clean(w)
end)

test("compat.polestar: never registers, shows, or triggers in combat (InCombatLockdown)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	setPlayerPos(r, 1413, 0.5, 0.5)
	makeDriver(w, ANA, "Booty Bay", 50000)
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("Compat.Polestar")
	local _, state = installFakePolestar(r, { target = { map = 1434, x = 0.27, y = 0.77 } })

	-- Enter combat before enabling switch: registration defers until PLAYER_REGEN_ENABLED
	local origLock = r.env.InCombatLockdown
	local locked = true
	r.env.InCombatLockdown = function() return locked end
	W.db.polestarMenu = true
	W.Fire("SETTINGS", "polestarMenu")
	eq(state.registered, 0, "not registered during combat")
	eq(Mod.IsShown(), false, "IsShown false during combat")
	eq(Mod.Click(), false, "Click false during combat")
	eq(state.targetCalls, 0, "Target not even called during combat")

	-- Leaving combat flushes pending registration
	locked = false
	r:fire("PLAYER_REGEN_ENABLED")
	eq(state.registered, 1, "registered after leaving combat")
	local item = state.items[1]
	eq(item.shown(), true, "shown true out of combat")

	-- Re-enter combat with InCombatLockdown only (even if W.InCombat mocked false)
	local origInCombat = W.InCombat
	W.InCombat = function() return false end -- stub: returns false to isolate InCombatLockdown guard independently of W.InCombat
	locked = true
	local callsBefore = state.targetCalls
	eq(item.shown(), false, "hidden when InCombatLockdown is true")
	eq(item.onClick(), false, "blocked when InCombatLockdown is true")
	eq(state.targetCalls, callsBefore, "Target not called while InCombatLockdown is true")
	eq(W.UI.IsShown(), false, "window not opened in combat")

	-- Also check W.InCombat alone
	locked = false
	W.InCombat = function() return true end -- stub: returns true to isolate W.InCombat guard independently of InCombatLockdown
	eq(item.shown(), false, "hidden when W.InCombat is true")
	eq(item.onClick(), false, "blocked when W.InCombat is true")
	eq(W.UI.IsShown(), false, "window not opened when W.InCombat is true")

	W.InCombat = origInCombat
	r.env.InCombatLockdown = origLock
	eq(item.shown(), true, "shown returns true again after combat ends")
	eq(state.internals, 0, "zero internals touched: " .. table.concat(state.internalNames, ", "))
	T.clean(w)
end)

test("compat.polestar: API shape changes and malformed targets never error", function()
	local w = T.newWorld()
	local r = T.rider(w)
	setPlayerPos(r, 1413, 0.5, 0.5)
	makeDriver(w, ANA, "Booty Bay", 50000)
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("Compat.Polestar")
	W.db.polestarMenu = true

	-- Missing / wrong top-level API version: refuses to register
	local _, s1 = installFakePolestar(r, { noApi = true })
	eq(Mod.Sync(), false, "missing Polestar.API refuses register")
	eq(s1.registered, 0, "nothing registered")

	local _, s2 = installFakePolestar(r, { apiVersion = 2 })
	eq(Mod.Sync(), false, "Polestar.API.version = 2 refuses register")
	eq(s2.registered, 0, "nothing registered")

	-- Valid registration, varying Nav.API shapes
	local cases = {
		{ name = "missing Nav", cfg = { noNav = true } },
		{ name = "missing Nav.API", cfg = { noNavApi = true } },
		{ name = "Nav.API version 2", cfg = { navVersion = 2, target = { map = 1434, x = 0.27, y = 0.77 } } },
		{ name = "Nav.API minor 0", cfg = { navMinor = 0, target = { map = 1434, x = 0.27, y = 0.77 } } },
		{ name = "Nav.API minor string", cfg = { navMinor = "1", target = { map = 1434, x = 0.27, y = 0.77 } } },
		{ name = "Target not function", cfg = { targetField = {} } },
		{ name = "Target nil", cfg = { target = nil } },
		{ name = "Target string", cfg = { target = "Booty Bay" } },
		{ name = "Target NaN coord", cfg = { target = { map = 1434, x = 0 / 0, y = 0.77 } } },
		{ name = "Target inf coord", cfg = { target = { map = 1434, x = math.huge, y = 0.77 } } },
		{ name = "Target out of range", cfg = { target = { map = 1434, x = 1.5, y = 0.77 } } },
		{ name = "Target non-integer map", cfg = { target = { map = 1434.5, x = 0.27, y = 0.77 } } },
		{ name = "Target negative map", cfg = { target = { map = -1434, x = 0.27, y = 0.77 } } },
		{ name = "Target fly without next", cfg = { target = { map = 1434, x = 0.27, y = 0.77, kind = "fly" } } },
		{
			name = "Target throwing __index",
			cfg = {
				target = setmetatable({}, { __index = function() error("bad target metatable") end }),
			},
		},
	}
	for _, case in ipairs(cases) do
		local _, st = installFakePolestar(r, case.cfg)
		eq(Mod.Sync(), true, case.name .. ": registers cleanly")
		local item = st.items[1]
		eq(item.shown(), false, case.name .. ": shown is false")
		eq(item.onClick(), false, case.name .. ": onClick is false")
		eq(st.internals, 0, case.name .. ": zero internals touched")
	end

	eq(#w.errors, 0, "no errors recorded")
	T.clean(w)
end)

test("compat.polestar: thrown errors in RegisterMenuItem, Target, PlaceAt, Booking, UI.Show, and callbacks never break either addon", function()
	local w = T.newWorld()
	local r = T.rider(w)
	setPlayerPos(r, 1413, 0.5, 0.5)
	makeDriver(w, ANA, "Booty Bay", 50000)
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("Compat.Polestar")
	W.db.polestarMenu = true

	-- RegisterMenuItem throws: caught, returns false, table marked failed (no retry spam)
	local _, sThrow = installFakePolestar(r, { throwRegister = true })
	eq(Mod.Sync(), false, "throwing RegisterMenuItem returns false")
	eq(Mod.Sync(), false, "second Sync does not retry throwing table")
	eq(sThrow.registered, 1, "throwing RegisterMenuItem called only once")

	-- RegisterMenuItem returns false: caught, no retry spam
	local _, sFalse = installFakePolestar(r, { registerReturns = false })
	eq(Mod.Sync(), false, "refused RegisterMenuItem returns false")
	eq(Mod.Sync(), false, "second Sync does not retry refused table")
	eq(sFalse.registered, 1, "refused RegisterMenuItem called only once")

	-- Target throws: caught, hidden and click blocked; recovers cleanly when Target works again
	local shouldThrowTarget = true
	local _, st = installFakePolestar(r, {
		getTarget = function()
			if shouldThrowTarget then error("Target exploded") end
			return { map = 1434, x = 0.27, y = 0.77 }
		end,
	})
	eq(Mod.Sync(), true, "registered cleanly")
	local item = st.items[1]
	eq(item.shown(), false, "throwing Target hides row")
	eq(item.onClick(), false, "throwing Target blocks click")
	shouldThrowTarget = false
	eq(item.shown(), true, "recovers once Target stops throwing")

	-- W.PlaceAt throws: caught
	local origPlaceAt = W.PlaceAt
	W.PlaceAt = function() error("PlaceAt exploded") end -- stub: injects a thrown error to verify pcall guard
	eq(item.shown(), false, "throwing PlaceAt hides row")
	eq(item.onClick(), false, "throwing PlaceAt blocks click")
	W.PlaceAt = origPlaceAt

	-- W.Booking.Plan throws: caught
	local origPlan = W.Booking.Plan
	W.Booking.Plan = function() error("Plan exploded") end -- stub: injects a thrown error to verify pcall guard
	eq(item.shown(), false, "throwing Booking.Plan hides row")
	eq(item.onClick(), false, "throwing Booking.Plan blocks click")
	W.Booking.Plan = origPlan

	-- W.UI.Show throws: caught
	local origShow = W.UI.Show
	W.UI.Show = function() error("UI.Show exploded") end -- stub: injects a thrown error to verify pcall guard
	eq(item.shown(), true, "shown still true")
	eq(item.onClick(), false, "throwing UI.Show caught and returns false")
	W.UI.Show = origShow

	-- Monkey-patched Mod.IsShown / Mod.Click throwing: Polestar callbacks stay pcall-guarded
	local origShown, origClick = Mod.IsShown, Mod.Click
	Mod.IsShown = function() error("IsShown exploded") end
	Mod.Click = function() error("Click exploded") end
	eq(item.shown(), false, "safeShown catches thrown error")
	eq(item.onClick(), false, "safeClick catches thrown error")
	Mod.IsShown, Mod.Click = origShown, origClick

	-- Throwing __index on Polestar table itself: caught cleanly
	r.env.Polestar = setmetatable({}, { __index = function() error("Polestar metatable boom") end })
	eq(Mod.Sync(), false, "throwing Polestar metatable caught in Sync")
	eq(Mod.IsShown(), false, "throwing Polestar metatable caught in IsShown")
	eq(Mod.Click(), false, "throwing Polestar metatable caught in Click")

	-- Throwing __index on C_AddOns table: caught cleanly
	local origCAddOns = r.env.C_AddOns
	r.env.C_AddOns = setmetatable({}, { __index = function() error("C_AddOns boom") end })
	eq(Mod.Sync(), false, "throwing C_AddOns caught in Sync")
	r.env.C_AddOns = origCAddOns

	eq(#w.errors, 0, "no errors recorded")
	T.clean(w)
end)

test("compat.polestar: MissingParts reports Compat_Polestar on partial /reload", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	eq(#W.MissingParts(), 0, "fresh load reports nothing missing")

	local Mod = W.Mod("Compat.Polestar")
	local origSync = Mod.Sync
	Mod.Sync = nil
	local miss1 = "," .. table.concat(W.MissingParts(), ",") .. ","
	ok(miss1:find(",Compat_Polestar,", 1, true) ~= nil, "missing Sync reported: " .. miss1)
	Mod.Sync = origSync

	local origReg = W.modules["Compat.Polestar"]
	W.modules["Compat.Polestar"] = nil
	local miss2 = "," .. table.concat(W.MissingParts(), ",") .. ","
	ok(miss2:find(",Compat_Polestar,", 1, true) ~= nil, "unregistered module reported: " .. miss2)
	W.modules["Compat.Polestar"] = origReg

	eq(#W.MissingParts(), 0, "restored reports nothing missing")
	T.clean(w)
end)
