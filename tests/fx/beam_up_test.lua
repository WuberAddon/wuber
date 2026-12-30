-- Tests of the 2.6.5 moment 12, "Beamed up" (Wuber/FX/Nameplates.lua P.BeamOn on the rider's nameplate in the driver's crew windows,
-- Wuber/FX/Effects.lua BOOKS.beam): the maintainer's pick 12-c, once a ride, never in combat, gold for a VIG or founder rider. (3.0.0) The
-- rider's own screen has no beam any more: their summon keeps its toast and its portal. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL = T.TESTCHAR, T.BOB, T.CAL
local V = dofile(T.dir .. "/lib/vig.lua")

local function tgaSize(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local head = f:read(18)
	f:close()
	if not head or #head < 18 then return nil end
	return head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256, head:byte(3)
end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, {})
	w:advance(5)
	r.W.db.fx, r.W.db.reduceMotion = "full", false
	return w, r
end

local function summoned(W, id)
	W.ride = { id = id, state = "portal", driverKey = W.Key(CAL), driver = CAL, acceptedAt = 1 }
	return W.ride
end

test("fx.beam_up: one sheet (the pick, 12-c), 32 tall frames at 18 fps, on disk and packed", function()
	local w, r = rider()
	local FX = r.W.FX
	local info = FX.BookInfo("beam")
	ok(info, "the beam's book")
	eq(info.count, 32, "32 frames")
	eq(info.fps, 18, "18 fps (1.78 s)")
	ok(info.still and info.still > 8 and info.still < 24, "a bright middle frame is the still")
	local sheet = FX.SheetInfo(info.sheet)
	eq(sheet.file, "ad_beam_c", "the maintainer's pick")
	local wd, ht, kind = tgaSize("Wuber/Media/fx/" .. sheet.file .. ".tga")
	eq(wd, 1024, "1024 wide")
	eq(ht, 1024, "1024 high")
	eq(kind, 10, "run-length packed like the rest of Media")
	eq(sheet.cellH, sheet.cell * 2, "tall frames, twice as high as wide")
	ok(sheet.cols * sheet.cell <= 1024 and math.ceil(32 / sheet.cols) * sheet.cellH <= 1024, "the grid fits")
	local l, rr, t, b = FX.FrameCoords(info.sheet, 11)
	ok(math.abs((rr - l) * 1024 - sheet.cell) < 0.01 and math.abs((b - t) * 1024 - sheet.cellH) < 0.01, "a frame is one tall cell")
	ok(math.abs(t * 1024 - sheet.cellH) < 0.01, "frame 11 starts the second row")
	for _, letter in ipairs({ "a", "b", "d" }) do
		eq(tgaSize("Wuber/Media/fx/ad_beam_" .. letter .. ".tga"), nil, "only the pick ships (" .. letter .. ")")
	end
	T.clean(w)
end)

-- how many pictures of this name the player sees now
local function pictures(c, part)
	local n = 0
	for _, o in ipairs(c.widgets) do
		local s = T.S[o]
		if s.otype == "Texture" and type(s.texture) == "string" and s.texture:lower():find(part, 1, true) and T.H.visible(o) then n = n + 1 end
	end
	return n
end
-- the summon comes up: the toast that asks for the click, the portal's own effect, and no beam, now or in the three seconds after
local function noBeam(w, r, id, portal, why)
	local W, said = r.W, nil
	local toast = W.UI.Toast
	W.UI.Toast = function(text, ...) said = text return toast(text, ...) end
	W.Fire("RIDE", summoned(W, id))
	W.UI.Toast = toast
	ok(said and said:find("Accept the summon", 1, true), why .. ": the toast asks for the click")
	w:advance(0.1)
	eq(pictures(r, "fx\\ad_summon_") > 0, portal, why .. ": the portal's effect")
	for _ = 1, 6 do
		eq(pictures(r, "fx\\ad_beam_"), 0, why .. ": no beam")
		w:advance(0.5)
	end
	W.FX.StopAll(true)
	W.ride = nil
end

test("fx.beam_up: no beam on the rider's own screen: the portal keeps its toast and its effect", function()
	local w, r = rider()
	noBeam(w, r, "BU1", true, "the first ride")
	noBeam(w, r, "BU2", true, "the next one")
	T.clean(w)
end)

test("fx.beam_up: none in a fight nor after it, and the toast still asks for the click", function()
	local w, r = rider()
	w:enterCombat(r)
	noBeam(w, r, "BU3", false, "in a fight")
	w:leaveCombat(r)
	w:advance(1)
	eq(pictures(r, "fx\\ad_beam_"), 0, "nor after it")
	T.clean(w)
end)

test("fx.beam_up: none with Reduce motion or with the effects off", function()
	local w, r = rider()
	r.W.db.reduceMotion = true
	noBeam(w, r, "BU5", false, "Reduce motion")
	r.W.db.reduceMotion = false
	r.W.db.fx = "off"
	noBeam(w, r, "BU6", false, "effects off")
	T.clean(w)
end)

test("fx.beam_up: none for a VIG rider or a gold summon either", function()
	local w, r = rider()
	V.give(r.W)
	r.W.db.vigSeen = true
	noBeam(w, r, "BU8", true, "a VIG rider")
	V.take(r.W)
	r.W.GoldSummon = function() return true end
	noBeam(w, r, "BU9", true, "a gold summon")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The beam on the rider's nameplate, in the driver's crew windows
---------------------------------------------------------------------------

local function plateWorld()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	for _, n in ipairs({ BOB, CAL }) do w:addBot(n, { spot = "Orgrimmar" }) end
	T.settle(w)
	r.W.db.fx, r.W.db.reduceMotion = "full", false
	for _, n in ipairs({ BOB, CAL }) do r:showPlate(n, { force = true }) end
	w:advance(2.5)
	return w, r
end

local function onPlate(r, name, h)
	for _, f in ipairs(r:onPlate(name)) do if f == h then return true end end
	return false
end

local function sent(W, rider, ride)
	W.Fire("DRIVE_RITUAL", rider, "s", { key = W.Key(rider), rider = rider, ride = ride, caster = W.myKey })
end

test("fx.beam_up plate: the crew's summon sent beams on that rider's plate only, once, then cleans up", function()
	local w, r = plateWorld()
	local W, P = r.W, r.W.Plates
	W.Fire("DRIVE_RITUAL", BOB, "c", { key = W.Key(BOB), rider = BOB, ride = "PB1" })
	eq((P.Beam()), nil, "casting: not yet")
	sent(W, BOB, "PB1")
	local h, key, _, run = P.Beam()
	ok(h, "the summon went out: the beam shows")
	eq(key, W.Key(BOB), "for that rider")
	ok(onPlate(r, BOB, h), "pinned to the rider's nameplate")
	ok(not onPlate(r, CAL, h), "not on anyone else's")
	eq(h:GetNumPoints(), 1, "one anchor")
	eq(run.gold, false, "an ordinary rider: violet")
	ok(h.fade and h.fade:GetTop() == h:GetTop() and h.fade:GetHeight() < h:GetHeight() / 2, "its top fades out, it is not cut off in a straight line")
	w:advance(0.5)
	ok(run.frame and run.frame > 0, "it moves")
	w:advance(1.5)
	eq((P.Beam()), nil, "gone after its 1.8 s")
	sent(W, BOB, "PB1")
	eq((P.Beam()), nil, "once per ride")
	-- no plate: nothing
	r:hidePlate(BOB)
	w:advance(0.1)
	sent(W, BOB, "PB2")
	eq((P.Beam()), nil, "no nameplate: nothing")
	-- the plate goes while it plays
	r:showPlate(BOB, { force = true })
	w:advance(0.1)
	sent(W, BOB, "PB3")
	ok((P.Beam()), "shows")
	r:hidePlate(BOB)
	w:advance(0.1)
	eq((P.Beam()), nil, "the plate went: cleaned up")
	T.clean(w)
end)

test("fx.beam_up plate: hidden in combat; never under Reduce motion; gold for a VIG rider", function()
	local w, r = plateWorld()
	local W, P = r.W, r.W.Plates
	sent(W, BOB, "PB4")
	ok((P.Beam()), "shows")
	w:enterCombat(r)
	eq((P.Beam()), nil, "hidden in combat")
	sent(W, CAL, "PB5")
	eq((P.Beam()), nil, "nothing new in combat")
	w:leaveCombat(r)
	w:advance(0.5)
	eq((P.Beam()), nil, "not back after the fight: the moment has passed")
	W.db.reduceMotion = true
	sent(W, CAL, "PB6")
	eq((P.Beam()), nil, "Reduce motion: no beam on plates")
	W.db.reduceMotion = false
	V.mark(W, CAL)
	sent(W, CAL, "PB7")
	local _, _, _, run = P.Beam()
	ok(run and run.gold, "a VIG rider: gold")
	T.clean(w)
end)
