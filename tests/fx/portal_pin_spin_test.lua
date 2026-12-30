
-- The portal on the drivers' map pins turns (2.6.0, the maintainer ~17:20 and ~17:25: "All of them 4s"): every driver pin's portal
-- turns ANTICLOCKWISE, one turn every 4 s, all of them through ONE shared driver (3.0.0: W.FX.Portal's, FX/Effects.lua); a pin
-- that is hidden, recycled or under a closed map stops; Reduce motion (or effects off) stands them still; the summon sign (when no
-- portal can be made) never turns.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local TWO_PI = 2 * math.pi

local function mapWithBob()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { spot = "Orgrimmar" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	r.env.WorldMapFrame:Show()
	w:advance(1)
	return w, r, d
end

local function shownPins(r)
	local out = {}
	for _, p in ipairs(r.W.Mod("UI.Map.Base").pins or {}) do
		if p:IsShown() then out[#out + 1] = p end
	end
	return out
end

-- the turn between two moments, in (-pi, pi]: positive is anticlockwise (SetRotation's sense)
local function turned(a, b)
	local d = (b - a) % TWO_PI
	if d > math.pi then d = d - TWO_PI end
	return d
end

-- the angle of a pin's portal now
local function angle(pin) return pin.portal.swirl:GetRotation() end
-- how many portals on pins move now
local function moving(r)
	local n = 0
	for _, p in ipairs(r.W.Mod("UI.Map.Base").Canvas() and { r.W.Mod("UI.Map.Base").Canvas():GetChildren() } or {}) do
		if type(p.portal) == "table" and p.portal.turningAt then n = n + 1 end
	end
	return n
end
-- the shown frames with a script that runs every frame, made by the pins' file, by the file that turns the portals, or by a set of lights
-- that turn together (Theme/Anim.lua, A.SpinSet: the lights of the pins' rings; its frame says so, wuberSpinSet)
local function updaters(r)
	local n = 0
	for _, f in ipairs(r.updaters or {}) do
		local s = H.state[f]
		local fn = s and s.scripts and s.scripts.OnUpdate
		if fn and H.visible(f) then
			local src = tostring(debug.getinfo(fn, "S").source):gsub("\\", "/")
			if src:find("FX/Effects.lua", 1, true) or src:find("UI/Map/Pins.lua", 1, true) or f.wuberSpinSet then n = n + 1 end
		end
	end
	return n
end

local function driverData(r)
	local W = r.W
	local key = next(W.drivers)
	return W.drivers[key], key
end

local function paintPins(r, n, state)
	local Pins = r.W.Mod("UI.Map.Pins")
	local child = r.W.Mod("UI.Map.Base").Canvas()
	local d = driverData(r)
	local out = {}
	for i = 1, n do
		local pin = Pins.NewPin(child)
		local dd = setmetatable({ state = state or d.state, key = "spin-" .. i }, { __index = d })
		Pins.Paint(pin, dd, false, 0, false)
		pin:Show()
		out[i] = pin
	end
	return out
end

test("portal pin spin: a driver's portal pin turns anticlockwise, one turn every 4 s", function()
	local w, r = mapWithBob()
	local pins = shownPins(r)
	ok(#pins >= 1, "control: a driver pin shows on the open map")
	local pin = pins[1]
	ok(pin and pin.portal, "control: the pin shows the portal")
	if not (pin and pin.portal) then T.clean(w) return end
	local a0 = angle(pin)
	w:advance(1)
	local a1 = angle(pin)
	local d = turned(a0, a1)
	ok(math.abs(d - math.pi / 2) < 0.12, string.format("a quarter turn anticlockwise in 1 s (turned %.3f rad)", d))
	w:advance(0.5)
	d = turned(a1, angle(pin))
	ok(math.abs(d - math.pi / 4) < 0.12, string.format("an eighth more in 0.5 s (turned %.3f rad)", d))
	eq(r.W.Mod("UI.Map.Pins").PORTAL_TURN, 4, "one turn every 4 s")
	T.clean(w)
end)

test("portal pin spin: every portal pin turns, open, busy or paused, all at the same speed", function()
	local w, r = mapWithBob()
	local all = {}
	for _, state in ipairs({ "open", "busy", "paused" }) do
		for _, p in ipairs(paintPins(r, 2, state)) do all[#all + 1] = p end
	end
	w:advance(1) -- (a portal that shuts glides there)
	local before = {}
	for i, p in ipairs(all) do before[i] = angle(p) end
	w:advance(1)
	for i, p in ipairs(all) do
		local d = turned(before[i], angle(p))
		ok(math.abs(d - math.pi / 2) < 0.15, string.format("pin %d (%s) turned a quarter anticlockwise (%.3f rad)", i, p.data.state, d))
	end
	T.clean(w)
end)

test("portal pin spin: a hidden or recycled pin stops, and closing the map stops every turn", function()
	local w, r = mapWithBob()
	local extra = paintPins(r, 3)
	w:advance(0.5)
	eq(moving(r), 4, "control: the driver's pin and three more turn")
	extra[1]:Hide()
	local a = angle(extra[1])
	w:advance(0.7)
	eq(angle(extra[1]), a, "a hidden pin stands still")
	eq(moving(r), 3, "and left the driver's list")
	-- the map closes: nothing turns off screen
	r.env.WorldMapFrame:Hide()
	w:advance(0.5)
	eq(moving(r), 0, "closing the map stops them all")
	local still = {}
	for i, p in ipairs(extra) do still[i] = angle(p) end
	w:advance(1)
	for i, p in ipairs(extra) do eq(angle(p), still[i], "pin " .. i .. " still with the map closed") end
	-- opened again: the driver's pin turns again
	r.env.WorldMapFrame:Show()
	w:advance(1)
	local pins = shownPins(r)
	ok(#pins >= 1 and moving(r) >= 1, "open again: the driver's pin turns")
	if pins[1] then
		a = angle(pins[1])
		w:advance(0.5)
		ok(math.abs(turned(a, angle(pins[1])) - math.pi / 4) < 0.12, "and at its speed")
	end
	T.clean(w)
end)

test("portal pin spin: the map's own refresh releases a gone driver's pin from the turn", function()
	local w, r = mapWithBob()
	eq(moving(r), 1, "control: the driver's pin turns")
	local pin = shownPins(r)[1]
	r.W.drivers = {}
	r.W.Map.Refresh()
	w:advance(0.5)
	ok(pin and not pin:IsShown(), "control: the pin was released")
	eq(moving(r), 0, "the released pin stopped")
	T.clean(w)
end)

test("portal pin spin: 40 pins cost one driver, and a new pin adds no OnUpdate", function()
	local w, r = mapWithBob()
	w:advance(0.5)
	local one = updaters(r)
	eq(one, 2, "control: Bob's pin alone has the portals' driver and the driver of the ring lights")
	local pins = paintPins(r, 40)
	w:advance(1)
	for i, p in ipairs(pins) do ok(p.auraRing:Turning(), "control: the light round pin " .. i .. " runs too") end
	eq(updaters(r), one, "no script that runs every frame was made per pin")
	-- control: one ring with a set of lights of its own would be counted
	r.W.Theme.Animate.SpinSet(4, false, { fxOff = true }):Add(pins[1]:CreateTexture(), pins[1])
	eq(updaters(r), one + 1, "control: a ring that turned its light by itself is seen")
	local a = {}
	for i, p in ipairs(pins) do a[i] = angle(p) end
	w:advance(0.5)
	local moved = 0
	for i, p in ipairs(pins) do
		if math.abs(turned(a[i], angle(p)) - math.pi / 4) < 0.12 then moved = moved + 1 end
	end
	eq(moved, 40, "all 40 turn")
	T.clean(w)
end)

test("portal pin spin: Reduce motion (or effects off) stands every portal pin still, and the turn comes back", function()
	local w, r = mapWithBob()
	local pins = paintPins(r, 3)
	w:advance(0.5)
	local function still(what)
		w:advance(0.2)
		local a = {}
		for i, p in ipairs(pins) do a[i] = angle(p) end
		w:advance(1)
		for i, p in ipairs(pins) do eq(angle(p), a[i], "pin " .. i .. " stands still: " .. what) end
		eq(moving(r), 0, "nothing turns: " .. what)
	end
	local function turns(what)
		w:advance(0.5)
		local a = angle(pins[1])
		w:advance(0.5)
		ok(math.abs(turned(a, angle(pins[1])) - math.pi / 4) < 0.12, "they turn again: " .. what)
	end
	r.W.db.reduceMotion = true
	r.W.Fire("SETTINGS", "reduceMotion")
	still("Reduce motion on")
	pins[4] = paintPins(r, 1)[1]
	still("one painted under Reduce motion")
	r.W.db.reduceMotion = false
	r.W.Fire("SETTINGS", "reduceMotion")
	turns("Reduce motion off")
	r.W.db.fx = "off"
	r.W.Fire("SETTINGS", "fx")
	still("effects off")
	r.W.db.fx = "full"
	r.W.Fire("SETTINGS", "fx")
	turns("effects back")
	T.clean(w)
end)

test("portal pin spin: the summon sign (no portal could be made) never turns", function()
	local w, r = mapWithBob()
	local Pins = r.W.Mod("UI.Map.Pins")
	local child = r.W.Mod("UI.Map.Base").Canvas()
	local real = r.W.FX.Portal
	r.W.FX.Portal = function() return nil end
	local pin = Pins.NewPin(child)
	r.W.FX.Portal = real
	ok(not pin.portal and pin.glyph, "control: a pin with the summon sign")
	for _, state in ipairs({ "open", "busy", "paused" }) do Pins.Paint(pin, setmetatable({ state = state }, { __index = driverData(r) }), true, 0.5, true) end
	pin:Show()
	w:advance(1)
	eq(pin.glyph:GetRotation() or 0, 0, "the sign stands still")
	T.clean(w)
end)
