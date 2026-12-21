-- GLOW UP (2.9.0), the bell lines (Wuber/Drive/Bell.lua, DR.GlowBellLine and its DRIVE_GLOW listener): a quiet line on
-- this window's chat for a tipped ride that keeps the tier (the progress line), and the SUPERNOVA burn-out (bars never fade below it: no
-- Cooled, resting or parked line). A tier-up
-- is the moment's (FX.OnGlow): no bell line. No toast, no sound, nothing rung to the alert character, nothing at all
-- while "Show my GLOW UP" is off. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "glow driver bell"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local seen = { prints = {}, toasts = 0, sounds = 0, rings = 0 }
	W.Print = function(...) seen.prints[#seen.prints + 1] = table.concat({ ... }, " ") end
	W.UI.Toast = function() seen.toasts = seen.toasts + 1 end
	W.Sound = function() seen.sounds = seen.sounds + 1 end
	local ring = DR.Ring
	DR.Ring = function(...) seen.rings = seen.rings + 1 return ring(...) end
	DR.GlowInfo = function() return { tier = 2, bars = 4, toNext = 2, left = 600 } end
	DR.GlowProgress = function() return "You're GLOWING: 2 more tipped rides to BLAZING" end
	return w, a, W, DR, seen
end

local function fire(w, W, ...)
	W.Fire("DRIVE_GLOW", ...)
	w:advance(1)
end

test("glow driver bell: a tipped ride that keeps the tier prints the progress line; a tier-up prints nothing", function()
	local w, a, W, DR, seen = setup()
	fire(w, W, 2, 2, "tip")
	eq(seen.prints[1], "You're GLOWING: 2 more tipped rides to BLAZING", "same tier: the progress line")
	fire(w, W, 2, 2, "baller")
	eq(#seen.prints, 2, "a BALLER ride that keeps the tier (SUPERNOVA) too")
	eq(seen.toasts + seen.sounds + seen.rings, 0, "no toast, no sound, nothing rung")
	fire(w, W, 3, 2, "tip")
	fire(w, W, 4, 2, "baller")
	eq(#seen.prints, 2, "a tier-up: the moment's kicker and toast, no bell line")
	fire(w, W, 1, 0, "setting")
	eq(#seen.prints, 2, "the setting: nothing")
	eq(seen.rings, 0, "nothing rung to the alert character (the tier-up's toast and sound are the moment's, part B)")
	T.clean(w)
end)

test("glow driver bell: burn-out says its line; no other reason (fade, parked, resting, cooled) has one", function()
	local w, a, W, DR, seen = setup()
	fire(w, W, 3, 4, "burnout")
	eq(seen.prints[1], W.Lf("SUPERNOVA burned out. You're BLAZING: %d more tipped rides to light it again.", 4), "burn-out: 4 more")
	eq(W.GLOW.TIERS[4] - W.GLOW.NOVA_BACK, 4, "the 4 is W.GLOW's")
	for _, e in ipairs({ { 2, 3, "fade" }, { 0, 1, "fade" }, { 3, 4, "parked" }, { 0, 1, "parked" }, { 1, 0, "resting" }, { 2, 3, "cooled" }, { 3, 0, "state" }, { 0, 3, "state" } }) do
		fire(w, W, e[1], e[2], e[3])
		ok(DR.GlowBellLine(e[1], e[2], e[3]) == nil, "no line for " .. e[3])
	end
	eq(#seen.prints, 1, "only the burn-out line was printed")
	eq(seen.toasts + seen.sounds + seen.rings, 0, "no toast, no sound, nothing rung")
	T.clean(w)
end)

test("glow driver bell: nothing at all while 'Show my GLOW UP' is off", function()
	local w, a, W, DR, seen = setup()
	W.db.glowMine = false
	for _, e in ipairs({ { 2, 2, "tip" }, { 3, 4, "burnout" }, { 2, 3, "fade" }, { 1, 2, "parked" } }) do
		fire(w, W, e[1], e[2], e[3])
	end
	eq(#seen.prints, 0, "no line")
	ok(DR.GlowBellLine(2, 3, "fade") == nil, "DR.GlowBellLine says nothing")
	T.clean(w)
end)
