-- 2.6.2 step 06a: minimap hover card (best places, riders looking for a ride),
-- count badge (usual or watched open drivers, hidden at 0 and while driving),
-- and portal pulse (on when portalUp + window closed, off when window opens, no Scale, no second anim).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function tipLines(c)
	local card = c.env.WuberTip
	local out = {}
	if not (card and card:IsShown()) then return out end
	for _, fs in ipairs(card.lines or {}) do
		if fs:IsShown() then
			local txt = fs:GetText()
			if txt and txt ~= "" then out[#out + 1] = txt end
		end
	end
	return out
end

local function hasLine(lines, pat)
	for _, s in ipairs(lines) do
		if s:find(pat, 1, true) then return s end
	end
	return nil
end

local function hover(c, b)
	b:GetScript("OnEnter")(b)
	return tipLines(c)
end

local function leave(b)
	b:GetScript("OnLeave")(b)
end

local function addDriver(c, key, name, dest, price, state)
	c.W.drivers[key] = {
		key = key,
		name = name,
		dest = dest,
		price = price,
		state = state or "open",
		heard = c.env.GetTime(),
	}
end

test("minimap hover: 0, 1, 3 open drivers, usual first, watched place, and while riding", function()
	local w = T.newWorld()
	local r = w:addClient("Mina", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" } })
	w:advance(2)
	local b = r.env.WuberMinimapButton
	ok(b, "minimap button exists")

	-- 0 open drivers: no places line
	local lines0 = hover(r, b)
	ok(hasLine(lines0, "0 drivers open now"), "0 drivers line shown")
	ok(not hasLine(lines0, "Orgrimmar"), "no place shown when 0 drivers")
	leave(b)

	-- 1 open driver
	addDriver(r, "d1", "LockOne", "Undercity", 5000, "open")
	local lines1 = hover(r, b)
	ok(hasLine(lines1, "1 driver open now"), "1 driver line shown")
	ok(hasLine(lines1, "Undercity 50s"), "1 place shown")
	leave(b)

	-- 3 open drivers, no usual or watched: cheapest 2 in list order (Ratchet 30s, Undercity 50s)
	addDriver(r, "d2", "LockTwo", "Ratchet", 3000, "open")
	addDriver(r, "d3", "LockThree", "Orgrimmar", 8000, "open")
	local lines3 = hover(r, b)
	ok(hasLine(lines3, "3 drivers open now"), "3 drivers line shown")
	eq(hasLine(lines3, "Ratchet 30s"), "Ratchet 30s · Undercity 50s", "cheapest 2 in list order")
	leave(b)

	-- With Orgrimmar as usual place: usual first, then cheapest
	r.W.db.rides[#r.W.db.rides + 1] = { driverKey = "d3", driver = "LockThree", dest = "Orgrimmar" }
	local linesUsual = hover(r, b)
	eq(hasLine(linesUsual, "Orgrimmar 80s"), "Orgrimmar 80s · Ratchet 30s", "usual place comes first")
	leave(b)

	-- With Orgrimmar as usual AND Undercity watched: usual first, then watched
	r.W.ToggleWatch("Undercity")
	local linesBoth = hover(r, b)
	eq(hasLine(linesBoth, "Orgrimmar 80s"), "Orgrimmar 80s · Undercity 50s", "usual first, then watched")
	leave(b)

	-- While riding: ride line still appears
	r.W.ride = { id = "r1", driver = "LockThree", driverKey = "d3", dest = "Orgrimmar", price = 8000, state = "accepted" }
	local linesRide = hover(r, b)
	ok(hasLine(linesRide, "Your ride: LockThree to Orgrimmar"), "ride line shown while riding")
	leave(b)

	T.clean(w)
end)

test("minimap hover: Warlock not driving sees riders looking for a ride; driving does not", function()
	local w = T.newWorld()
	local d = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)
	local b = d.env.WuberMinimapButton
	ok(b, "minimap button exists")

	-- Not driving, 0 riders looking
	local linesNone = hover(d, b)
	ok(not hasLine(linesNone, "asked for a summon") and not hasLine(linesNone, "checked for drivers"), "no busy hint when nobody is looking")
	leave(b)

	-- Not driving, 2 riders asking and 3 checking
	d.W.BusyZones.Heard("Bob", "Orgrimmar")
	d.W.BusyZones.Heard("Sue", "Undercity")
	d.W.BusyZones.Heard("Tim")
	d.W.BusyZones.Heard("Ann")
	d.W.BusyZones.Heard("Cal")
	local linesTwo = hover(d, b)
	ok(hasLine(linesTwo, "2 riders asked for a summon in the last 10 minutes"), "busy asking count shown for Warlock not driving")
	ok(hasLine(linesTwo, "3 Wuber players checked for drivers"), "busy checking count shown for Warlock not driving")
	leave(b)

	-- Driving (open): no busy hint count
	d.W.Drive.SetOpen(true)
	w:advance(0.5)
	local linesDriving = hover(d, b)
	ok(not hasLine(linesDriving, "asked for a summon") and not hasLine(linesDriving, "checked for drivers"), "no busy hint count while driving")
	leave(b)

	T.clean(w)
end)

test("minimap hover: count badge for usual or watched open drivers, hidden at 0 and while driving, dot unchanged", function()
	local w = T.newWorld()
	local r = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)
	local b = r.env.WuberMinimapButton
	ok(b, "minimap button exists")

	-- 0 open drivers: dot hidden, count hidden
	r.W.UI.RefreshMinimap()
	ok(not b.badge:IsShown(), "dot hidden at 0 open drivers")
	ok(not (b.count and b.count:IsShown()), "count hidden at 0 open drivers")

	-- 1 open driver to unwatched, non-usual place: dot shown, count hidden
	addDriver(r, "d1", "LockOne", "Ratchet", 3000, "open")
	r.W.UI.RefreshMinimap()
	ok(b.badge:IsShown(), "dot shown when any driver is open")
	ok(not (b.count and b.count:IsShown()), "count hidden when 0 match usual or watched")

	-- 1 open to usual + 1 open to watched: count == 2, dot still shown
	r.W.db.rides[#r.W.db.rides + 1] = { driverKey = "d2", driver = "LockTwo", dest = "Orgrimmar" }
	r.W.ToggleWatch("Undercity")
	addDriver(r, "d2", "LockTwo", "Orgrimmar", 8000, "open")
	addDriver(r, "d3", "LockThree", "Undercity", 5000, "open")
	r.W.UI.RefreshMinimap()
	ok(b.badge:IsShown(), "dot still shown with count")
	ok(b.count:IsShown(), "count shown when usual/watched drivers open")
	eq(b.count:GetText(), "2", "count is 2")

	-- While driving: count hidden, dot still shown
	r.W.Drive.SetOpen(true)
	r.W.UI.RefreshMinimap()
	ok(b.badge:IsShown(), "dot still shown while driving")
	ok(not b.count:IsShown(), "count hidden while driving")

	T.clean(w)
end)

test("minimap hover: portal mark pulses magenta when portalUp and window closed, stops on open, no Scale anim, no second anim", function()
	local w = T.newWorld()
	local r = w:addClient("Mina", { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" } })
	w:advance(2)
	local b = r.env.WuberMinimapButton
	ok(b, "minimap button exists")

	r.W.ride = { id = "r1", driver = "LockOne", driverKey = "d1", dest = "Orgrimmar", price = 5000, state = "portal", summonUp = true }
	r.W.Fire("RIDE")
	w:advance(0.2)
	ok(b.pulse and b.pulse.running == true, "pulse is running at portal stage with window closed")
	eq(b.pulseColour, "magenta", "pulse colour is magenta")

	-- No Scale animation on the button or its pulse, and no second animation
	ok(not b.spin, "no second spin animation on the button")
	for _, f in ipairs({ b, b.pulse }) do
		if type(f) == "table" and type(f.GetAnimationGroups) == "function" then
			for _, ag in ipairs({ f:GetAnimationGroups() }) do
				for _, anim in ipairs({ ag:GetAnimations() }) do
					ok(anim:GetObjectType() ~= "Scale", "no Scale animation on minimap button")
				end
			end
		end
	end

	-- Opening the window stops the pulse
	r.W.UI.Toggle(true)
	w:advance(0.2)
	ok(not b.pulse.running, "pulse stops when window opens")

	T.clean(w)
end)
