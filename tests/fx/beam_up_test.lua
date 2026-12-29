-- Tests of the 2.6.5 moment 12, "Beamed up" (Wuber/FX/Moments.lua FX.PlayBeam on the rider's screen, Wuber/FX/Nameplates.lua
-- P.BeamOn on the rider's nameplate in the driver's crew windows, Wuber/FX/Effects.lua BOOKS.beam): the maintainer's pick
-- 12-c, once on the summoning stage, never in combat, Reduce motion a still, gold for a founder rider or a gold
-- summon. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL = T.TESTCHAR, T.BOB, T.CAL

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

test("fx.beam_up: plays once on the summoning stage, a column from the screen's top to the feet, then goes", function()
	local w, r = rider()
	local W, FX = r.W, r.W.FX
	local M = W.Mod("FX.Moments")
	W.Fire("RIDE", summoned(W, "BU1"))
	local run = M.BeamRun()
	ok(run, "the beam plays when the summon arrives")
	local card = run.card
	local p, rel, rp, x = card:GetPoint(1)
	local h = rel:GetHeight()
	ok(math.abs(card:GetHeight() - math.floor(h * M.BEAM_H + 0.5)) <= 1, "BEAM_H of the screen high")
	ok(math.abs(card:GetWidth() * 2 - card:GetHeight()) <= 1, "half as wide: the art's shape")
	eq(p, "TOP", "pinned by its top")
	eq(rp, "TOP", "to the screen's top")
	eq(x, 0, "centred across the screen")
	local foot = M.BEAM_H * FX.BEAM_FOOT
	ok(foot > 0.54 and foot < 0.6, "the feet land just below the middle (" .. foot .. ")")
	eq(card:IsMouseEnabled(), false, "click-through")
	w:advance(0.5)
	ok(run.frame and run.frame > 0, "it moves")
	ok(card:GetAlpha() > 0.5, "it shows")
	w:advance(1.5)
	eq(M.BeamRun(), nil, "gone after its 1.8 s")
	eq(card:IsShown(), false, "the card is hidden")
	W.Fire("RIDE", W.ride)
	W.ride.state = "ingroup"
	W.Fire("RIDE", W.ride)
	W.ride.state = "portal"
	W.Fire("RIDE", W.ride)
	eq(M.BeamRun(), nil, "at most once per ride (a second summon box: no second beam)")
	W.Fire("RIDE", summoned(W, "BU2"))
	ok(M.BeamRun(), "the next ride beams again")
	M.beamStop()
	W.ride = nil
	T.clean(w)
end)

test("fx.beam_up: never in combat, and a fight takes it away at once", function()
	local w, r = rider()
	local W = r.W
	local M = W.Mod("FX.Moments")
	w:enterCombat(r)
	W.Fire("RIDE", summoned(W, "BU3"))
	eq(M.BeamRun(), nil, "nothing in combat")
	w:leaveCombat(r)
	w:advance(1)
	eq(M.BeamRun(), nil, "and not later: the moment has passed")
	W.Fire("RIDE", summoned(W, "BU4"))
	local run = M.BeamRun()
	ok(run, "plays out of combat")
	w:enterCombat(r)
	eq(M.BeamRun(), nil, "a fight stops it")
	eq(run.card:IsShown(), false, "hidden at once")
	w:leaveCombat(r)
	W.ride = nil
	T.clean(w)
end)

test("fx.beam_up: Reduce motion shows the still frame; effects off shows nothing", function()
	local w, r = rider()
	local W, FX = r.W, r.W.FX
	local M = W.Mod("FX.Moments")
	W.db.reduceMotion = true
	W.Fire("RIDE", summoned(W, "BU5"))
	local run = M.BeamRun()
	ok(run, "the beam still shows")
	eq(run.still, true, "as a still")
	local info = FX.BookInfo("beam")
	local l, _, t = FX.FrameCoords(info.sheet, info.still)
	local cl, _, ct = run.card.art:GetTexCoord()
	ok(math.abs(cl - l) < 1e-6 and math.abs(ct - t) < 1e-6, "the still frame")
	w:advance(0.6)
	eq(run.frame, nil, "the still never moves")
	ok(run.card:GetAlpha() > 0.5, "fully there, no fade animation")
	w:advance(2)
	eq(M.BeamRun(), nil, "and goes after the moment")
	W.db.reduceMotion = false
	W.db.fx = "off"
	W.Fire("RIDE", summoned(W, "BU6"))
	eq(M.BeamRun(), nil, "effects off: nothing")
	W.db.fx = "full"
	W.ride = nil
	T.clean(w)
end)

test("fx.beam_up: gold for a founder rider with an ordinary driver; violet for an ordinary rider and driver", function()
	local w, r = rider()
	local W = r.W
	local M = W.Mod("FX.Moments")
	W.Fire("RIDE", summoned(W, "BU7"))
	local run = M.BeamRun()
	eq(run.gold, false, "ordinary rider, ordinary driver: violet")
	local cr, cg, cb = run.card.art:GetVertexColor()
	ok(math.abs(cr - W.FX.AD_VIOLET[1]) < 0.01 and math.abs(cb - W.FX.AD_VIOLET[3]) < 0.01, "tinted violet")
	M.beamStop()
	local listed = W.IsCreator
	W.IsCreator = function(k) return W.Key(k) == W.myKey end -- stub: the rider is a founder
	ok(not W.GoldSummon(summoned(W, "BU8")), "the driver is ordinary (no gold summon)")
	W.Fire("RIDE", W.ride)
	run = M.BeamRun()
	eq(run.gold, true, "a founder rider: gold")
	cr, cg, cb = run.card.art:GetVertexColor()
	ok(cr > 0.9 and cg > 0.7 and cb < 0.4, "in gold")
	M.beamStop()
	W.IsCreator = listed
	-- a gold summon (the driver is a founder): gold for an ordinary rider too
	local orig = W.GoldSummon
	W.GoldSummon = function() return true end
	W.Fire("RIDE", summoned(W, "BU9"))
	eq(M.BeamRun().gold, true, "a gold summon: gold")
	W.GoldSummon = orig
	M.beamStop()
	W.ride = nil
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

test("fx.beam_up plate: hidden in combat; never under Reduce motion; gold for a founder rider", function()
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
	W.IsCreator = function(k) return W.Key(k) == W.Key(CAL) end -- stub: Cal is a founder
	sent(W, CAL, "PB7")
	local _, _, _, run = P.Beam()
	ok(run and run.gold, "a founder rider: gold")
	T.clean(w)
end)
