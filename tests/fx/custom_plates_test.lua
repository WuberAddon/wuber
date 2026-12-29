-- 2.9.5: Plater and Threat Plates draw their own nameplates, with buff rows over the bar: everything Wuber puts over a head
-- (crown, badge, emblem, shades, GLOW UP stars, Christmas hat) sits clear above them, in the same order as before, and on
-- the game's own plate nothing moves. The marks read are Plater's plate.unitFrame.PlaterOnScreen and Threat Plates'
-- plate.TPFrame.Active; a forbidden plate is never looked at.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local LIFT = 36

local function lift(f, plate)
	eq(f:GetNumPoints(), 1, "one anchor only")
	local _, rel, _, _, y = f:GetPoint(1)
	eq(rel, plate, "anchored to the game's plate")
	return y
end

local function markOn(c, name)
	for _, f in ipairs(c:onPlate(name)) do if f.plateKind and f.plateKind ~= "xmas" then return f end end
end
local function shadesOn(c, name)
	for _, f in ipairs(c:onPlate(name)) do if f.art and f.sparkle then return f end end
end

-- me, and Bob with a founder's crown on his plate; mark(plate) runs on the plate before the event reaches Wuber
local function world(mark)
	local w = T.newWorld()
	local c = T.driver(w, TESTCHAR, { dest = "Undercity", price = 5000 })
	w:addBot(BOB, { spot = "Orgrimmar" })
	T.settle(w)
	local key = c.W.Key(BOB)
	c.W.IsCreator = function(k) return k == key end
	c:showPlate(BOB, { force = true })
	local plate = c.env.C_NamePlate.GetNamePlateForUnit("nameplate1")
	if mark then
		c:hidePlate(BOB)
		mark(plate)
		c:showPlate(BOB, { force = true })
	end
	return w, c, plate, key
end

local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end

test("custom plates: the game's own plate, or one either addon leaves to the game: nothing moves", function()
	local marks = {
		false,
		function(p) p.unitFrame = { PlaterOnScreen = false } end,
		function(p) p.TPFrame = { Active = false } end,
		function(p) p.unitFrame = {} end, -- another addon's frame under the same name
		function(p) p.unitFrame, p.TPFrame = "x", 5 end, -- the shape changed
	}
	for i, m in ipairs(marks) do
		local w, c, plate = world(m or nil)
		w:advance(3)
		eq(lift(markOn(c, BOB), plate), 2, "case " .. i .. ": the crown where it always was")
		done(w)
	end
end)

test("custom plates: Plater's and Threat Plates' plates: the crown sits above the buff rows at once", function()
	for name, m in pairs({
		Plater = function(p) p.unitFrame = { PlaterOnScreen = true } end,
		ThreatPlates = function(p) p.TPFrame = { Active = true } end,
	}) do
		local w, c, plate = world(m)
		eq(lift(markOn(c, BOB), plate), 2 + LIFT, name)
		done(w)
	end
end)

test("custom plates: marked after Wuber heard of the plate: moved on the next frame, and back when it is given up", function()
	local w, c, plate = world(function(p) p.TPFrame = { Active = false } end)
	plate.TPFrame.Active = true -- (Threat Plates' own handler of the same event, run after ours)
	eq(lift(markOn(c, BOB), plate), 2, "placed before the mark was there")
	w:advance(0.1)
	eq(lift(markOn(c, BOB), plate), 2 + LIFT, "the next frame puts it right")
	plate.TPFrame.Active = false
	w:advance(2.5)
	eq(lift(markOn(c, BOB), plate), 2, "the 2 s sweep brings it down again")
	done(w)
end)

test("custom plates: shades and emblem keep their order over the crown", function()
	local w, c, plate, key = world(function(p) p.unitFrame = { PlaterOnScreen = true } end)
	local W, P = c.W, c.W.Plates
	W.BallerMark(BOB, "2")
	P.BallerSweep()
	eq(lift(shadesOn(c, BOB), plate), P.StackBottom(key, "shades") + LIFT, "the shades go up by the same")
	ok(lift(shadesOn(c, BOB), plate) >= lift(markOn(c, BOB), plate) + 46, "above the crown's top")
	c.env.UnitIsUnit = (function(was) return function(a, b) if a == "nameplate1" and b == "target" then return true end return was(a, b) end end)(c.env.UnitIsUnit)
	W.Emblem.Preview(true)
	W.Emblem.Sweep()
	local e
	for _, f in ipairs(c:onPlate(BOB)) do if f.orb and f.halo then e = f end end
	eq(lift(e, plate), W.Emblem.PlateBottom(key) + LIFT, "the emblem too")
	local n = W.Emblem.Count()
	W.Emblem.Sweep()
	eq(W.Emblem.Count(), n, "a sweep keeps it")
	W.Emblem.Preview(false)
	done(w)
end)

test("custom plates: GLOW UP stars and the Christmas hat go up too, and come down with the plate", function()
	local w, c, plate, key = world(function(p) p.unitFrame = { PlaterOnScreen = true } end)
	local W, P, GL = c.W, c.W.Plates, c.W.Plates.GLOW
	local tier = GL.tierOf
	GL.tierOf = function(k) return k == key and 1 or tier(k) end
	GL.try("nameplate1")
	local h = P.GlowHolder("nameplate1")
	ok(h, "stars on the plate")
	eq(lift(h, plate), P.StackBottom(key, "glow") + LIFT, "the stars")
	plate.unitFrame.PlaterOnScreen = nil
	P.GlowSweep()
	eq(lift(h, plate), P.StackBottom(key, "glow"), "down again with nothing else changed")
	GL.tierOf = tier
	P.GlowReleaseAll()

	plate.unitFrame.PlaterOnScreen = true
	W.XmasHatOn = function() return true end
	W.drivers[key] = W.drivers[key] or { key = key, name = BOB, state = "open", price = 5000 }
	P.XmasSweep()
	local hat = P.XmasHolder("nameplate1")
	ok(hat, "the hat is on")
	eq(lift(hat, plate), 2 + LIFT, "the hat")
	done(w)
end)

test("custom plates: a forbidden plate is never read, and a secret mark counts as none", function()
	local w, c = world()
	local P = c.W.Plates
	local read = 0
	local mine = setmetatable({}, { __index = function(_, k) read = read + 1 return k == "PlaterOnScreen" end })
	local shut = { unitFrame = mine, IsForbidden = function() return true end }
	eq((P.PlateLift(shut)), 0, "forbidden: nothing")
	eq(read, 0, "and nothing on it was read")
	shut.IsForbidden = function() return false end
	eq((P.PlateLift(shut)), LIFT, "the same plate, not forbidden")
	shut.IsForbidden = function() return T.H.SECRET end
	eq((P.PlateLift(shut)), 0, "a secret answer counts as forbidden")
	shut.IsForbidden = function() error("no") end
	eq((P.PlateLift(shut)), 0, "a plate that raises: nothing")
	eq((P.PlateLift(nil)), 0, "no plate")
	done(w)
end)

test("custom plates: a crowd of late-marked plates costs no whole sweep each: the 2 s sweep does the shades, stars and hats", function()
	local w, c, plate = world(function(p) p.TPFrame = { Active = false } end)
	local P, n = c.W.Plates, 0
	for _, k in ipairs({ "Sweep", "BallerSweep", "GlowSweep", "XmasSweep" }) do
		local was = P[k]
		P[k] = function(...) n = n + 1 return was(...) end
	end
	w:advance(2.05 - w.time % 2) -- (just after a 2 s tick, so none falls in the frame looked at)
	n = 0
	for _ = 1, 20 do P.OnPlateAdded("nameplate1") end
	plate.TPFrame.Active = true
	w:advance(0.1)
	eq(n, 0, "20 plates: not one sweep over all 40")
	eq(lift(markOn(c, BOB), plate), 2 + LIFT, "and the crown is right already")
	w:advance(2)
	ok(n >= 4, "the 2 s sweep runs as ever")
	done(w)
end)
