-- The portal mark on the drivers' map pins turns (2.6.0, the maintainer ~17:20 and ~17:25: "All of them 4s"):
-- every driver pin that shows the portal mark turns ANTICLOCKWISE, one turn every 4 s, all of them together through
-- ONE shared driver (W.Theme.Animate.SpinSet: the A.Spin angle and sense, Ride's portal keeps its own 8 s); a pin
-- that is hidden, recycled or under a closed map stops; Reduce motion (or effects off) stands them upright; the
-- summon glyph (the fallback when the portal file is missing) never turns.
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

-- shown frames whose OnUpdate comes from the spin code (Theme/Anim.lua) or the pins (UI/Map/Pins.lua)
local function spinUpdaters(r, shownOnly)
	local n = 0
	for _, f in ipairs(r.updaters or {}) do
		local s = H.state[f]
		local fn = s and s.scripts and s.scripts.OnUpdate
		if fn and (not shownOnly or H.visible(f)) then
			local info = debug.getinfo(fn, "S")
			local src = tostring(info and info.source or ""):gsub("\\", "/")
			if src:find("Theme/Anim.lua", 1, true) and f.wuberSpinSet then n = n + 1 end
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
	ok(pin and pin.portal, "control: the pin shows the portal mark")
	if not (pin and pin.portal) then T.clean(w) return end
	local a0 = pin.glyph:GetRotation()
	w:advance(1)
	local a1 = pin.glyph:GetRotation()
	local d = turned(a0, a1)
	ok(math.abs(d - math.pi / 2) < 0.12, string.format("a quarter turn anticlockwise in 1 s (turned %.3f rad)", d))
	w:advance(0.5)
	d = turned(a1, pin.glyph:GetRotation())
	ok(math.abs(d - math.pi / 4) < 0.12, string.format("an eighth more in 0.5 s (turned %.3f rad)", d))
	eq(r.W.Mod("UI.Map.Pins").PORTAL_TURN, 4, "one turn every 4 s")
	T.clean(w)
end)

test("portal pin spin: every portal pin turns, open, busy or paused, all at the same angle", function()
	local w, r = mapWithBob()
	local all = {}
	for _, state in ipairs({ "open", "busy", "paused" }) do
		for _, p in ipairs(paintPins(r, 2, state)) do all[#all + 1] = p end
	end
	w:advance(0.2) -- the first tick sets the shared angle
	local before = {}
	for i, p in ipairs(all) do before[i] = p.glyph:GetRotation() end
	w:advance(1)
	local first = all[1].glyph:GetRotation()
	for i, p in ipairs(all) do
		ok(p.portal, "pin " .. i .. " shows the portal mark")
		local d = turned(before[i], p.glyph:GetRotation())
		ok(d > 1.3 and d < 1.85, string.format("pin %d turned anticlockwise (%.3f rad)", i, d))
		ok(math.abs(turned(first, p.glyph:GetRotation())) < 1e-6, "pin " .. i .. " at the same angle as the others")
	end
	T.clean(w)
end)

test("portal pin spin: a hidden or recycled pin stops, and closing the map stops every turn", function()
	local w, r = mapWithBob()
	local Pins = r.W.Mod("UI.Map.Pins")
	local extra = paintPins(r, 3)
	w:advance(0.5)
	local spin = Pins.PortalSpin()
	ok(spin and spin:Count() >= 4, "control: the driver's pin and three more turn (" .. tostring(spin and spin:Count()) .. ")")
	-- hidden: it stops (stands upright) and leaves the set
	extra[1]:Hide()
	w:advance(0.5)
	eq(extra[1].glyph:GetRotation(), 0, "a hidden pin stands upright")
	local n = spin:Count()
	w:advance(0.7)
	eq(extra[1].glyph:GetRotation(), 0, "and stays still")
	-- recycled: the map's refresh releases pins it no longer needs
	extra[2]:Hide()
	extra[2]:Show()
	eq(extra[2].glyph:GetRotation(), 0, "shown again without a paint: it does not turn on its own")
	w:advance(0.3)
	eq(extra[2].glyph:GetRotation(), 0, "a recycled pin waits for its paint")
	ok(spin:Count() == n - 1, "the recycled pin left the set (" .. spin:Count() .. " of " .. n .. ")")
	-- the map closes: nothing turns off screen
	r.env.WorldMapFrame:Hide()
	w:advance(0.5)
	eq(spin:Count(), 0, "closing the map empties the set")
	eq(spinUpdaters(r, true), 0, "no spin driver runs with the map closed")
	local still = {}
	for i, p in ipairs(extra) do still[i] = p.glyph:GetRotation() end
	w:advance(1)
	for i, p in ipairs(extra) do eq(p.glyph:GetRotation(), still[i], "pin " .. i .. " still with the map closed") end
	-- opened again: the driver's pin turns again
	r.env.WorldMapFrame:Show()
	w:advance(1)
	local pins = shownPins(r)
	ok(#pins >= 1 and spin:Count() >= 1, "open again: the driver's pin is back in the set")
	if pins[1] then
		local a = pins[1].glyph:GetRotation()
		w:advance(0.5)
		ok(math.abs(turned(a, pins[1].glyph:GetRotation()) - math.pi / 4) < 0.12, "and turns again")
	end
	T.clean(w)
end)

test("portal pin spin: the map's own refresh releases a gone driver's pin from the turn", function()
	local w, r = mapWithBob()
	local Pins = r.W.Mod("UI.Map.Pins")
	local spin = Pins.PortalSpin()
	ok(spin and spin:Count() == 1, "control: the driver's pin turns")
	local pin = shownPins(r)[1]
	r.W.drivers = {}
	r.W.Map.Refresh()
	w:advance(0.5)
	ok(pin and not pin:IsShown(), "control: the pin was released")
	eq(spin:Count(), 0, "the released pin left the set")
	eq(pin and pin.glyph:GetRotation(), 0, "and stands upright")
	T.clean(w)
end)

test("portal pin spin: 40 pins cost one driver, and a new pin adds no OnUpdate", function()
	local w, r = mapWithBob()
	local one = spinUpdaters(r, false)
	eq(spinUpdaters(r, true), 1, "one spin driver runs for the driver's pin")
	local pins = paintPins(r, 40)
	w:advance(1)
	eq(spinUpdaters(r, true), 1, "one spin driver runs for 41 pins")
	eq(spinUpdaters(r, false), one, "no spin OnUpdate was made per pin")
	local a = {}
	for i, p in ipairs(pins) do a[i] = p.glyph:GetRotation() end
	w:advance(0.5)
	local moved = 0
	for i, p in ipairs(pins) do
		if math.abs(turned(a[i], p.glyph:GetRotation()) - math.pi / 4) < 0.12 then moved = moved + 1 end
	end
	eq(moved, 40, "all 40 turn")
	T.clean(w)
end)

test("portal pin spin: Reduce motion (or effects off) stands every portal pin still, and the turn comes back", function()
	local w, r = mapWithBob()
	local Pins = r.W.Mod("UI.Map.Pins")
	local pins = paintPins(r, 3)
	w:advance(0.5)
	r.W.db.reduceMotion = true
	r.W.Fire("SETTINGS", "reduceMotion")
	w:advance(0.2)
	for i, p in ipairs(pins) do eq(p.glyph:GetRotation(), 0, "pin " .. i .. " upright with Reduce motion on") end
	w:advance(1)
	for i, p in ipairs(pins) do eq(p.glyph:GetRotation(), 0, "pin " .. i .. " stays upright") end
	eq(spinUpdaters(r, true), 0, "no spin driver runs under Reduce motion")
	-- a pin painted while Reduce motion is on does not turn either
	local late = paintPins(r, 1)[1]
	w:advance(1)
	eq(late.glyph:GetRotation(), 0, "a pin painted under Reduce motion stands still")
	r.W.db.reduceMotion = false
	r.W.Fire("SETTINGS", "reduceMotion")
	w:advance(0.5)
	local a = pins[1].glyph:GetRotation()
	w:advance(0.5)
	ok(math.abs(turned(a, pins[1].glyph:GetRotation()) - math.pi / 4) < 0.12, "Reduce motion off: they turn again")
	-- effects off (as Ride's portal): still
	r.W.db.fx = "off"
	r.W.Fire("SETTINGS", "fx")
	w:advance(0.5)
	a = pins[1].glyph:GetRotation()
	eq(a, 0, "effects off: upright")
	w:advance(0.5)
	eq(pins[1].glyph:GetRotation(), 0, "effects off: still")
	ok(Pins.PortalSpin() ~= nil, "control: the set exists")
	T.clean(w)
end)

test("portal pin spin: the summon glyph (no portal file) never turns", function()
	local w, r = mapWithBob()
	local Pins = r.W.Mod("UI.Map.Pins")
	local child = r.W.Mod("UI.Map.Base").Canvas()
	local pin = Pins.NewPin(child)
	pin.portal = false -- what NewPin sets when Media/portal is missing
	pin.glyph:SetTexture("Interface\\AddOns\\Wuber\\Media\\summon")
	Pins.Paint(pin, (driverData(r)), false, 0, false)
	pin:Show()
	w:advance(1)
	eq(pin.glyph:GetRotation(), 0, "the summon glyph stands still")
	local spin = Pins.PortalSpin()
	local n = spin and spin:Count() or 0
	eq(n, 1, "only the driver's portal pin is in the set")
	T.clean(w)
end)
