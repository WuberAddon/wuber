-- Cases taken out of tests/mutation/b16_window_look_guards_test.lua when version 3 was split up: they look at the screens of the part "plates" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeRider()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.rider(w, "Dan Miller", { zone = "Orgrimmar" })
	T.settle(w)
	return w, c, c.W, c.W.UI
end

---------------------------------------------------------------------------
-- Wuber/FX/Emblem.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Emblem.lua:93 (return nil / wrap: FrameCoords wraps frame index modulo 32)
test("mutation b16 emblem FrameCoords wraps index modulo frame count", function()
	local w, c, W = makeRider()
	local l0, r0, t0, b0 = W.Emblem.FrameCoords(0)
	local l32, r32, t32, b32 = W.Emblem.FrameCoords(32)
	eq(l32, l0, "frame 32 left equals frame 0 left")
	eq(r32, r0, "frame 32 right equals frame 0 right")
	eq(t32, t0, "frame 32 top equals frame 0 top")
	eq(b32, b0, "frame 32 bottom equals frame 0 bottom")
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:150 (and/or swap: Look falls back to default 2 for invalid db value)
test("mutation b16 emblem Look returns default 2 for invalid saved look and honours valid look", function()
	local w, c, W = makeRider()
	W.db.emblemLook = 99
	eq(W.Emblem.Look(), 2, "invalid look falls back to default 2")
	W.db.emblemLook = 1
	eq(W.Emblem.Look(), 1, "valid look 1 is returned")
	W.db.emblemLook = nil
	eq(W.Emblem.Look(), 2, "nil look returns default 2")
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:506 (negate if: SetLook rejects out-of-range look and clears default)
test("mutation b16 emblem SetLook rejects invalid look and clears db on default look 2", function()
	local w, c, W = makeRider()
	eq(W.Emblem.SetLook(0), false, "look 0 rejected")
	eq(W.Emblem.SetLook(99), false, "look 99 rejected")
	eq(W.Emblem.SetLook(3), true, "look 3 accepted")
	eq(W.db.emblemLook, 3, "look 3 saved in db")
	eq(W.Emblem.SetLook(2), true, "default look 2 accepted")
	eq(W.db.emblemLook, nil, "default look 2 clears saved emblemLook")
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:167 (negate if: Kind returns nil for founders even if on Pioneer list)
test("mutation b16 emblem Kind returns nil for founders even when listed as Pioneer", function()
	local w, c, W = makeRider()
	local origPioneers, origCreator, origPioneerKind = W.PIONEERS, W.IsCreator, W.PioneerKind
	W.PIONEERS = { riders = { [T.H.FOUNDER_REALM] = { "Founder Name" } }, drivers = {} }
	W.PioneerKind = function(k) return k == W.Key("Founder Name") and "rider" or nil end
	W.IsCreator = function(k) return k == W.Key("Founder Name") end
	eq(W.Emblem.Kind(W.Key("Founder Name")), nil, "founder gets no Pioneer emblem")
	W.IsCreator = function() return false end
	eq(W.Emblem.Kind(W.Key("Founder Name")), "rider", "non-founder Pioneer gets rider emblem")
	W.PIONEERS, W.IsCreator, W.PioneerKind = origPioneers, origCreator, origPioneerKind
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:200 (negate if: EmblemFlag returns 0 only when Pioneer hid emblem)
test("mutation b16 emblem EmblemFlag returns 0 only when Pioneer has myEmblem false", function()
	local w, c, W = makeRider()
	local origPioneers, origPioneerKind = W.PIONEERS, W.PioneerKind
	W.PIONEERS = { riders = { [T.H.FOUNDER_REALM] = { "Dan Miller" } }, drivers = {} }
	W.PioneerKind = function() return "rider" end
	W.db.myEmblem = nil
	eq(W.EmblemFlag(), nil, "flag is nil when myEmblem is not false")
	W.db.myEmblem = false
	eq(W.EmblemFlag(), "0", "flag is 0 when Pioneer hides own emblem")
	W.db.myEmblem = nil
	W.PIONEERS, W.PioneerKind = origPioneers, origPioneerKind
	T.clean(w)
end)
