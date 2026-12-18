-- World map pins (Wuber/UI/Map/Pins.lua, Paint): a pin painted again with the same look leaves its rim, glow ring, crown,
-- badge, heart and price tag alone, with fewer game calls. What must not change: a pin painted through many states looks
-- exactly like a pin painted once with the last of them (shown, size, anchors, text, colours), and a pin that was hidden
-- and shown again turns its ring again. What must change: the calls a steady repaint of 20 pins makes. Daylight UI is on.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	Daylight.attach(T.H, w, r, { unitFrames = true, flightTimer = false })
	local PM = r.W.Mod("UI.Map.Pins")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(800, 600)
	parent:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	parent:Show()
	r.W.db.favs = r.W.db.favs or {}
	return w, r, PM, parent
end

local STEPS = {
	{ state = "open", glow = 0.5 },
	{ state = "open", glow = 0, fav = true },
	{ state = "open", glow = 1, badge = "bolt", chosen = true, price = 25000 },
	{ state = "busy", glow = 0.2, badge = "bolt", chosen = true, price = 31000 },
	{ state = "paused", glow = 0, badge = "star", rank = 1200 },
	{ state = "open", glow = 0.7, creator = true, badge = "star" },
	{ state = "open", glow = 0.7, creator = true, badge = "flame", fav = true, chosen = true, price = 9 },
	{ state = "open", glow = 0.3, rank = 1500 },
	{ state = "paused", glow = 0, creator = true },
	{ state = "open", glow = 0 },
}

local function paint(r, PM, pin, step, i)
	local key = "farra" .. i
	r.W.db.favs[key] = step.fav == true or nil
	pin.key = key
	PM.Paint(pin, { key = key, name = "Farra" .. i, state = step.state, price = step.price or 5000, badge = step.badge, rank = step.rank },
		step.chosen == true, step.glow, step.creator == true)
	pin:Show()
end

test("perf pins: a pin painted through many states looks like a pin painted once with the last", function()
	local w, r, PM, parent = setup()
	local used = PM.NewPin(parent)
	used:SetPoint("CENTER", parent, "CENTER", -100, 0)
	for round = 1, 2 do
		for si, step in ipairs(STEPS) do
			paint(r, PM, used, step, 1)
			paint(r, PM, used, step, 1) -- and again, as a refresh does
			local twin = PM.NewPin(parent)
			twin:SetPoint("CENTER", parent, "CENTER", -100, 0)
			paint(r, PM, twin, step, 1)
			eq(CC.look(CC.collect(used)), CC.look(CC.collect(twin)), ("step %d, round %d"):format(si, round))
			twin:Hide()
		end
	end
	T.clean(w)
end)

test("perf pins: a pin hidden and shown again turns its ring and portal mark again", function()
	local w, r, PM, parent = setup()
	local pin = PM.NewPin(parent)
	pin:SetPoint("CENTER", parent, "CENTER", 0, 0)
	local step = { state = "open", glow = 0.5 }
	paint(r, PM, pin, step, 1)
	paint(r, PM, pin, step, 1)
	ok(pin.auraRing.frame:IsShown(), "the ring is up")
	eq(pin.auraRing.wantTurn, true, "and wants to turn")
	local spun = PM.PortalSpin and PM.PortalSpin()
	if pin.portal and spun then ok(spun:Has(pin.glyph), "the portal mark turns") end
	pin:Hide()
	if pin.portal and spun then ok(not spun:Has(pin.glyph), "hidden: it stands still") end
	ok(not pin.auraRing.frame:IsShown(), "hidden: the ring is down")
	eq(pin.auraRing.wantTurn, false, "and stops")
	paint(r, PM, pin, step, 1)
	pin:Show()
	ok(pin.auraRing.frame:IsShown(), "shown again: the ring is up again")
	eq(pin.auraRing.wantTurn, true, "and turns again")
	eq(pin.auraRing:Turning(), true, "in full effects")
	if pin.portal and spun then ok(spun:Has(pin.glyph), "shown again: the portal mark turns again") end
	T.clean(w)
end)

test("perf pins: a repaint of 20 pins that changes nothing makes far fewer game calls", function()
	local w, r, PM, parent = setup()
	local pins = {}
	local function stepOf(i) return (i % 5 == 0) and STEPS[6] or (i % 5 == 1) and STEPS[3] or (i % 5 == 2) and STEPS[1] or (i % 5 == 3) and STEPS[2] or STEPS[5] end
	for i = 1, 20 do
		pins[i] = PM.NewPin(parent)
		pins[i]:SetPoint("CENTER", parent, "CENTER", (i - 10) * 20, 0)
		paint(r, PM, pins[i], stepOf(i), i)
	end
	local objs = {}
	for _, pin in ipairs(pins) do
		for _, x in ipairs(CC.collect(pin)) do objs[#objs + 1] = x end
	end
	local n = CC.count(objs)
	local before = {}
	for i, pin in ipairs(pins) do before[i] = CC.look(CC.collect(pin)) end
	n.on = true
	for i, pin in ipairs(pins) do paint(r, PM, pin, stepOf(i), i) end
	n.on = false
	for i, pin in ipairs(pins) do eq(CC.look(CC.collect(pin)), before[i], "pin " .. i .. " is as it was") end
	print(("perf pins: 20 pins, steady repaint: %d calls (Show %d, Hide %d, SetPoint %d, ClearAllPoints %d, SetAlpha %d, SetVertexColor %d, GetParent %d)"):format(
		n.all, n.Show or 0, n.Hide or 0, n.SetPoint or 0, n.ClearAllPoints or 0, n.SetAlpha or 0, n.SetVertexColor or 0, n.GetParent or 0))
	-- before this change: 320 calls (Show 92, Hide 64, SetPoint 16, ClearAllPoints 16, SetAlpha 44, SetVertexColor 40, GetParent 20);
	-- after: 28 (the test's own pin:Show() is 20 of them)
	ok(n.all <= 40, "calls: " .. n.all)
	T.clean(w)
end)
