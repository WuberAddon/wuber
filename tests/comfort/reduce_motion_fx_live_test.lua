-- Reduce motion switched on while a screen is open stops every flipbook now (Settings > Sound > Reduce motion:
-- "Nothing slides, grows, pulses or turns."). FX.Mode() reads "off" while it is on (#305), but the screens' flipbooks
-- only re-read the mode when Effects itself changed: the wisps (the soul shard is a still picture since 2.6.0 and never turns), the rank card's title emblem,
-- the row's summoning circle and the ride page's hourglass and portal key kept turning, the wisps stayed drawn, until
-- the page was closed (the rank card's ring left the addon in 2.6.0). Switching it off again lets them move again.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function shownBooks(c)
	local out = {}
	for _, f in ipairs(c.frames or {}) do
		if type(f) == "table" and rawget(f, "wuberFX") and f:IsVisible() then out[#out + 1] = f end
	end
	return out
end

-- the names of the shown flipbooks whose picture changes over half a second (or that a native animation turns),
-- and of the light overlays (the wisps) still drawn
local function motion(w, c)
	local before = {}
	for _, b in ipairs(shownBooks(c)) do before[b] = { pos = b.pos, shown = b.shown } end
	w:advance(0.55)
	local moving, drawn = {}, {}
	for _, b in ipairs(shownBooks(c)) do
		local was = before[b]
		if b.nativeOn == true or (was and (b.shown ~= was.shown or b.pos ~= was.pos)) then moving[#moving + 1] = tostring(b.name) end
		if b.def and b.def.overlay and b.tex and b.tex:IsShown() then drawn[#drawn + 1] = tostring(b.name) end
	end
	table.sort(moving)
	table.sort(drawn)
	return table.concat(moving, ","), table.concat(drawn, ",")
end

-- (3.0.0) the ride page has one portal in place of the summoning circle and the key: which of its two pictures turn over half a second
local function portalMotion(w, c)
	local p = c.W.UI.state.screens.found.portal
	ok(p:IsVisible() and p.runes ~= nil and p.swirl ~= nil, "setup: the ride page has its portal")
	local swirl, runes = p.swirl:GetRotation(), p.runes:GetRotation()
	w:advance(0.55)
	return (p.swirl:GetRotation() ~= swirl and "swirl" or "") .. (p.runes:GetRotation() ~= runes and " runes" or "")
end

-- the Settings row's own path (UI.Settings.Rows set): the saved value, then SETTINGS with its key
local function setting(c, key, value)
	c.W.db[key] = value
	c.W.Fire("SETTINGS", key)
end

test("fx reduce motion live: the driver console's wisps and rank emblem stop at once", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local D = W.Driver
	W.db.fx, W.db.reduceMotion = "full", false
	a.wide = true -- the unfolded console draws the side pane's rank card
	W.Drive.SetOpen(true)
	w:advance(2)
	T.openDrive(a)
	w:advance(2)
	D.ShowScreen("console")
	D.RefreshNow()
	w:advance(2)
	local moving, drawn = motion(w, a)
	ok(moving:find("title_", 1, true) and moving:find("wisp_swarm", 1, true),
		"setup: on Full the wisps and the title emblem turn (" .. moving .. ")")
	ok(not moving:find("soulshard", 1, true), "the soul shard is a still picture: it never turns, on Full or not (" .. moving .. ")")
	ok(a.W.Driver.ui.console.status.fuel.crystal:IsShown(), "and it shows on the gauge on Full")
	ok(drawn:find("wisp_swarm", 1, true), "setup: the wisps are drawn on Full (" .. drawn .. ")")
	setting(a, "reduceMotion", true)
	moving, drawn = motion(w, a)
	eq(moving, "", "with Reduce motion switched on nothing turns")
	eq(drawn, "", "and the light overlays (the wisps) are not drawn")
	eq(W.FX.Stats().live, 0, "no flipbook left live")
	D.RefreshNow()
	moving = motion(w, a)
	eq(moving, "", "a repaint does not start them again")
	setting(a, "reduceMotion", false)
	moving, drawn = motion(w, a)
	ok(moving:find("title_", 1, true), "switched off again, they turn again (" .. moving .. ")")
	ok(a.W.Driver.ui.console.status.fuel.crystal:IsShown(), "the soul shard picture showed through it all")
	ok(drawn:find("wisp_swarm", 1, true), "and the wisps are drawn again (" .. drawn .. ")")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("fx reduce motion live: the ride page's summoning circle and portal key stop at once", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.db.fx, c.W.db.reduceMotion = "full", false
	c.W.ride = { id = "rmride", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, at = c.env.GetTime(), service = "Bea's Rides" }
	for _, st in ipairs({ "accepted", "invited", "ingroup", "summoning", "portal" }) do
		c.W.ride.state = st
		c.W.Fire("RIDE")
		c.W.UI.RefreshNow()
		w:advance(1)
	end
	w:advance(2)
	eq(portalMotion(w, c), "swirl runes", "setup: on Full the portal and its ring turn")
	setting(c, "reduceMotion", true)
	eq(portalMotion(w, c), "", "with Reduce motion switched on the portal stands still")
	local moving = motion(w, c)
	eq(moving, "", "and nothing else turns on the ride page")
	eq(c.W.FX.Stats().live, 0, "no flipbook left live")
	setting(c, "reduceMotion", false)
	eq(portalMotion(w, c), "swirl runes", "switched off again, it turns again")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("fx reduce motion live: after a reload with it on, switching it off lets the console's effects move and draw again", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	a.W.db.fx, a.W.db.reduceMotion = "full", true
	local b = w:reload(a)
	w:advance(15)
	local W = b.W
	local D = W.Driver
	b.wide = true
	W.Drive.SetOpen(true)
	w:advance(2)
	T.openDrive(b)
	w:advance(2)
	D.ShowScreen("console")
	D.RefreshNow()
	w:advance(2)
	local moving, drawn = motion(w, b)
	eq(moving, "", "setup: with Reduce motion on after the reload nothing turns")
	eq(drawn, "", "setup: and no overlay is drawn")
	setting(b, "reduceMotion", false)
	moving, drawn = motion(w, b)
	ok(moving:find("title_", 1, true) and moving:find("wisp_swarm", 1, true),
		"switched off, the wisps and the title emblem turn (" .. moving .. ")")
	ok(W.Driver.ui.console.status.fuel.crystal:IsShown(), "the soul shard picture shows (still)")
	ok(drawn:find("wisp_swarm", 1, true), "and the wisps are drawn (" .. drawn .. ")")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)
