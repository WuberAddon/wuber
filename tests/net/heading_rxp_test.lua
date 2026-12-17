-- Tests of Net.Heading RestedXP Guides arrow reader (2.6.3 step 04h).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FORBIDDEN_FIELDS = {
	text = true,
	tooltipText = true,
	title = true,
	location = true,
	rawtext = true,
}

local FORBIDDEN_GLOBALS = {
	RXP = true,
	RXPGuides = true,
	RXPData = true,
	RXPCData = true,
	RXPSettings = true,
}

local function trapFields(tbl, label)
	local backing = {}
	for k, v in pairs(tbl) do
		backing[k] = v
	end
	return setmetatable({}, {
		__index = function(_, k)
			if FORBIDDEN_FIELDS[k] then
				error("forbidden field read on " .. label .. ": " .. tostring(k))
			end
			return backing[k]
		end,
		__len = function()
			return #backing
		end,
	})
end

local function installForbiddenGlobals(c)
	for name in pairs(FORBIDDEN_GLOBALS) do
		c.env[name] = nil
	end
	local mt = getmetatable(c.env)
	local origIndex = mt and mt.__index
	local function checkedIndex(t, k)
		if FORBIDDEN_GLOBALS[k] then
			error("forbidden global read: " .. tostring(k))
		end
		if type(origIndex) == "function" then
			return origIndex(t, k)
		elseif type(origIndex) == "table" then
			return origIndex[k]
		end
		return nil
	end
	if mt then
		mt.__index = checkedIndex
	else
		setmetatable(c.env, { __index = checkedIndex })
	end
end

local function setAddonLoaded(c, loadedMap)
	local fn = function(name)
		local v = loadedMap[name] == true
		return v, v
	end
	c.env.C_AddOns.IsAddOnLoaded = fn
	c.env.IsAddOnLoaded = fn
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

local function makeSibling(tag, opts)
	opts = opts or {}
	return trapFields({
		tag = tag,
		completed = opts.completed,
		skip = opts.skip,
	}, "sibling:" .. tostring(tag))
end

local function makeElement(overrides)
	overrides = overrides or {}
	local elems
	if overrides.noElements then
		elems = nil
	elseif overrides.elements ~= nil then
		elems = overrides.elements
	else
		elems = { makeSibling("goto") }
	end
	local step = overrides.step
	if step == nil and not overrides.noStep then
		local stepActive = true
		if overrides.stepActive ~= nil then stepActive = overrides.stepActive end
		step = trapFields({
			active = stepActive,
			elements = elems,
		}, "step")
	end
	local parent = overrides.parent
	if parent == nil and (overrides.parentCompleted ~= nil or overrides.parentSkip ~= nil) then
		parent = trapFields({
			completed = overrides.parentCompleted,
			skip = overrides.parentSkip,
		}, "parent")
	end
	local arrowVal = true
	if overrides.arrow ~= nil then arrowVal = overrides.arrow end
	return trapFields({
		zone = overrides.zone ~= nil and overrides.zone or 1446, -- Tanaris / Gadgetzan
		x = overrides.x ~= nil and overrides.x or 51.5,
		y = overrides.y ~= nil and overrides.y or 28.5,
		arrow = arrowVal,
		generated = overrides.generated,
		skip = overrides.skip,
		hidden = overrides.hidden,
		completed = overrides.completed,
		step = step,
		parent = parent,
	}, "element")
end

local function makeArrow(opts)
	opts = opts or {}
	local calls = { isShown = 0, other = 0 }
	local shown = opts.shown ~= false
	local methods = {
		IsShown = function()
			calls.isShown = calls.isShown + 1
			return shown
		end,
		Hide = function() calls.other = calls.other + 1 end,
		Show = function() calls.other = calls.other + 1 end,
		GetName = function() calls.other = calls.other + 1; return "RXPG_ARROW" end,
		UpdateTheme = function() calls.other = calls.other + 1 end,
	}
	local frame = setmetatable({
		IsShown = methods.IsShown,
		Hide = methods.Hide,
		Show = methods.Show,
		GetName = methods.GetName,
		UpdateTheme = methods.UpdateTheme,
		wrongContinent = opts.wrongContinent,
		element = opts.element,
	}, {
		__index = function(_, k)
			if FORBIDDEN_FIELDS[k] then
				error("forbidden field read on RXPG_ARROW: " .. tostring(k))
			end
			return nil
		end,
	})
	return frame, calls, function(v) shown = v end
end

local function setupWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	installForbiddenGlobals(r)
	setPlayerPos(r, opts.playerMap or 1413, opts.playerX or 0.5, opts.playerY or 0.5)
	r.W.TravelSaved = function() return opts.travelSaved ~= nil and opts.travelSaved or 600 end
	setAddonLoaded(r, opts.addons or { RXPGuides = true })
	return w, r
end

test("net.heading.rxp: addon not loaded leaves RXPG_ARROW untouched; missing frame returns none", function()
	local w, r = setupWorld({ addons = {} })
	local touched = false
	r.env.RXPG_ARROW = setmetatable({}, {
		__index = function()
			touched = true
			error("RXPG_ARROW must not be touched when RXPGuides is not loaded")
		end,
	})

	eq(#r.W.Heading.Targets(), 0, "no targets when RXPGuides not loaded")
	eq(touched, false, "RXPG_ARROW untouched when RXPGuides not loaded")

	-- Loaded, but frame missing
	w:advance(11)
	setAddonLoaded(r, { RXPGuides = true })
	r.env.RXPG_ARROW = nil
	eq(#r.W.Heading.Targets(), 0, "no targets when RXPG_ARROW missing")

	T.clean(w)
end)

test("net.heading.rxp: hidden arrow (including wrongContinent=true) returns none; shown arrow returns next suggestion", function()
	local w, r = setupWorld()
	local el = makeElement()
	local af, calls, setShown = makeArrow({ shown = false, wrongContinent = false, element = el })
	r.env.RXPG_ARROW = af

	eq(#r.W.Heading.Targets(), 0, "hidden arrow with wrongContinent=false -> none")
	eq(calls.isShown, 1, "IsShown called once")
	eq(calls.other, 0, "no other frame method called")

	-- Strict IsShown branch (Lab press 3 recorded othercontinent=element-bad)
	w:advance(11)
	af.wrongContinent = true
	eq(#r.W.Heading.Targets(), 0, "hidden arrow with wrongContinent=true -> none")

	-- Shown -> one target and one ForYou 'next' suggestion
	w:advance(11)
	af.wrongContinent = false
	setShown(true)
	local list = r.W.Heading.Targets()
	eq(#list, 1, "shown arrow -> 1 target")
	eq(list[1].source, "rxp", "source is rxp")
	eq(list[1].place, "Gadgetzan", "place is Gadgetzan")
	eq(list[1].handin, false, "handin false without turnin sibling")
	eq(calls.other, 0, "still no other frame method called")

	local fy = r.W.ForYou()
	local foundNext = false
	for i = 1, #fy do
		if fy[i].kind == "next" and fy[i].place == "Gadgetzan" and fy[i].source == "rxp" then
			foundNext = true
		end
	end
	ok(foundNext, "ForYou offers Gadgetzan as next suggestion")

	T.clean(w)
end)

test("net.heading.rxp: ghost vs alive, missing element, and every element/step/parent gate both ways", function()
	local w, r = setupWorld()

	-- Ghost -> none; alive -> one
	local af = makeArrow({ shown = true, element = makeElement() })
	r.env.RXPG_ARROW = af
	r.env.UnitIsDeadOrGhost = function() return true end
	eq(#r.W.Heading.Targets(), 0, "ghost -> none")

	w:advance(11)
	r.env.UnitIsDeadOrGhost = function() return false end
	eq(#r.W.Heading.Targets(), 1, "alive -> one")

	-- Missing element -> none
	w:advance(11)
	af.element = nil
	eq(#r.W.Heading.Targets(), 0, "element missing -> none")

	-- Each boolean/field gate tested BOTH ways
	local cases = {
		{ name = "arrow", bad = { arrow = false }, good = { arrow = true } },
		{ name = "generated", bad = { generated = 1 }, good = { generated = 0 } },
		{ name = "skip", bad = { skip = true }, good = { skip = false } },
		{ name = "hidden", bad = { hidden = true }, good = { hidden = false } },
		{ name = "completed", bad = { completed = true }, good = { completed = false } },
		{ name = "step.active", bad = { stepActive = false }, good = { stepActive = true } },
		{ name = "parent.completed", bad = { parentCompleted = true, parentSkip = false }, good = { parentCompleted = false, parentSkip = false } },
		{ name = "parent.skip", bad = { parentCompleted = false, parentSkip = true }, good = { parentCompleted = false, parentSkip = false } },
	}
	for _, tc in ipairs(cases) do
		w:advance(11)
		af.element = makeElement(tc.bad)
		eq(#r.W.Heading.Targets(), 0, tc.name .. " bad -> none")

		w:advance(11)
		af.element = makeElement(tc.good)
		eq(#r.W.Heading.Targets(), 1, tc.name .. " good -> one")
	end

	-- generated = nil also passes
	w:advance(11)
	af.element = makeElement({ generated = nil })
	eq(#r.W.Heading.Targets(), 1, "generated nil -> one")

	T.clean(w)
end)

test("net.heading.rxp: turnin sibling handin flag and hop filter tags both ways, 40/41 siblings, missing elements", function()
	local w, r = setupWorld()
	local af = makeArrow({ shown = true, element = makeElement() })
	r.env.RXPG_ARROW = af

	-- Unfinished turnin sibling -> handin true
	af.element = makeElement({
		elements = { makeSibling("goto"), makeSibling("turnin") },
	})
	local list = r.W.Heading.Targets()
	eq(#list, 1, "unfinished turnin -> 1 target")
	eq(list[1].handin, true, "unfinished turnin -> handin true")

	-- Finished turnin sibling -> handin false
	w:advance(11)
	af.element = makeElement({
		elements = { makeSibling("goto"), makeSibling("turnin", { completed = true }) },
	})
	list = r.W.Heading.Targets()
	eq(#list, 1, "finished turnin -> 1 target")
	eq(list[1].handin, false, "finished turnin -> handin false")

	-- Hop tags: unfinished -> none; finished -> one; skipped -> one
	local hopTags = { "fly", "zone", "zoneskip", "hs", "deathskip" }
	for _, tag in ipairs(hopTags) do
		w:advance(11)
		af.element = makeElement({
			elements = { makeSibling("goto"), makeSibling(tag) },
		})
		eq(#r.W.Heading.Targets(), 0, "unfinished " .. tag .. " -> none")

		w:advance(11)
		af.element = makeElement({
			elements = { makeSibling("goto"), makeSibling(tag, { completed = true }) },
		})
		eq(#r.W.Heading.Targets(), 1, "finished " .. tag .. " -> one")

		w:advance(11)
		af.element = makeElement({
			elements = { makeSibling("goto"), makeSibling(tag, { skip = true }) },
		})
		eq(#r.W.Heading.Targets(), 1, "skipped " .. tag .. " -> one")
	end

	-- 40 siblings -> one; 41 siblings -> none
	local sibs40 = {}
	for i = 1, 40 do sibs40[i] = makeSibling("goto") end
	w:advance(11)
	af.element = makeElement({ elements = sibs40 })
	eq(#r.W.Heading.Targets(), 1, "40 siblings -> one")

	local sibs41 = {}
	for i = 1, 41 do sibs41[i] = makeSibling("goto") end
	w:advance(11)
	af.element = makeElement({ elements = sibs41 })
	eq(#r.W.Heading.Targets(), 0, "41 siblings -> none")

	-- elements missing -> one (no filter to run)
	w:advance(11)
	af.element = makeElement({ noElements = true })
	eq(#r.W.Heading.Targets(), 1, "elements missing -> one")

	T.clean(w)
end)

test("net.heading.rxp: same zone ignored, out-of-range x keeps reader on, non-numeric x disables reader, combat reads nothing", function()
	-- Same zone, less than two minutes saved -> none (layer rule)
	local w, r = setupWorld({ playerMap = 1446, playerX = 0.2, playerY = 0.2, travelSaved = 119 })
	local af = makeArrow({ shown = true, element = makeElement({ zone = 1446, x = 51.5, y = 28.5 }) })
	r.env.RXPG_ARROW = af
	eq(#r.W.Heading.Targets(), 0, "same zone -> none")

	-- Move to another zone; x = 150 -> none, reader stays enabled
	w:advance(11)
	r.W.TravelSaved = function() return 600 end
	setPlayerPos(r, 1413, 0.5, 0.5)
	af.element = makeElement({ zone = 1446, x = 150, y = 28.5 })
	eq(#r.W.Heading.Targets(), 0, "x = 150 -> none")

	w:advance(11)
	af.element = makeElement({ zone = 1446, x = 51.5, y = 28.5 })
	eq(#r.W.Heading.Targets(), 1, "reader still on after x = 150")

	-- x a string -> reader disabled for the session
	w:advance(11)
	af.element = makeElement({ zone = 1446, x = "51.5", y = 28.5 })
	eq(#r.W.Heading.Targets(), 0, "string x -> none")

	w:advance(11)
	af.element = makeElement({ zone = 1446, x = 51.5, y = 28.5 })
	eq(#r.W.Heading.Targets(), 0, "reader remains disabled after string x")

	T.clean(w)

	-- In combat -> nothing is read
	local w2, r2 = setupWorld()
	local af2, calls2 = makeArrow({ shown = true, element = makeElement() })
	r2.env.RXPG_ARROW = af2
	r2.env.InCombatLockdown = function() return true end
	eq(#r2.W.Heading.Targets(), 0, "in combat -> no targets")
	eq(calls2.isShown, 0, "in combat -> IsShown never called")
	eq(calls2.other, 0, "in combat -> no other frame method called")

	T.clean(w2)
end)

test("net.heading.rxp: Polestar target ranks before RestedXP arrow", function()
	local w, r = setupWorld()
	local af = makeArrow({ shown = true, element = makeElement({ zone = 1446, x = 51.5, y = 28.5 }) }) -- Gadgetzan
	r.env.RXPG_ARROW = af

	setAddonLoaded(r, { RXPGuides = true, Polestar = true })
	r.env.Polestar = {
		Nav = {
			API = {
				version = 1,
				minor = 1,
				Target = function()
					return { map = 1452, x = 0.615, y = 0.385, kind = "quest", next = {} }
				end,
			},
		},
	}

	local list = r.W.Heading.Targets()
	eq(#list, 2, "both polestar and rxp present")
	eq(list[1].source, "polestar", "polestar first")
	eq(list[1].place, "Everlook", "polestar place first")
	eq(list[2].source, "rxp", "rxp second")
	eq(list[2].place, "Gadgetzan", "rxp place second")

	T.clean(w)
end)

test("net.heading.rxp: an arrow that goes away for a moment and comes back is the same step; another place between makes a new one", function()
	local w, r = setupWorld()
	local arrow, _, setShown = makeArrow({ element = makeElement({ zone = 1452, x = 61.5, y = 38.5 }) }) -- Everlook
	r.env.RXPG_ARROW = arrow
	r.W.Heading.Targets() -- the saved step: no since
	w:advance(11)
	arrow.element = makeElement()
	local first = r.W.Heading.Targets()[1]
	eq(first.place, "Gadgetzan", "the step changed to Gadgetzan")
	ok(type(first.since) == "number", "a new step carries its time")
	eq(first.began, first.since, "one reader: began is since")

	w:advance(11)
	setShown(false)
	eq(#r.W.Heading.Targets(), 0, "arrow hidden: no target")
	w:advance(60)
	setShown(true)
	eq(r.W.Heading.Targets()[1].since, first.since, "back after a minute: still the same step")

	w:advance(11)
	arrow.element = makeElement({ zone = 1452, x = 61.5, y = 38.5 })
	eq(r.W.Heading.Targets()[1].place, "Everlook", "another place")
	w:advance(11)
	arrow.element = makeElement()
	ok(r.W.Heading.Targets()[1].since > first.since, "back from another place: a new step")
	T.clean(w)
end)
