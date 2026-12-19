-- Tests of Theme.Tokens T.Roomy screen-height normalization.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("roomy: interpolates between SHARE_SHORT and SHARE_TALL", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origScreenSize = Th.ScreenSize

	ok(type(Th.SHARE_SHORT) == "number" and type(Th.SHARE_TALL) == "number" and Th.SHARE_TALL > Th.SHARE_SHORT,
		"SHARE_TALL is greater than SHARE_SHORT")

	local _, defaultH = origScreenSize()
	ok(defaultH and defaultH > 0, "the fake game's screen has a height")
	local r = Th.Roomy()
	ok(type(r) == "number" and r >= 0 and r <= 1, "default Roomy() is in [0, 1]")

	Th.ScreenSize = function() return 1280, Th.SHARE_SHORT end
	eq(Th.Roomy(), 0, "height at SHARE_SHORT returns 0")

	Th.ScreenSize = function() return 1280, Th.SHARE_TALL end
	eq(Th.Roomy(), 1, "height at SHARE_TALL returns 1")

	Th.ScreenSize = function() return 1280, (Th.SHARE_SHORT + Th.SHARE_TALL) / 2 end
	ok(math.abs(Th.Roomy() - 0.5) < 1e-6, "midpoint height returns 0.5")

	Th.ScreenSize = origScreenSize
	T.clean(w)
end)

test("roomy: clamps heights outside [SHARE_SHORT, SHARE_TALL]", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origScreenSize = Th.ScreenSize

	Th.ScreenSize = function() return 800, 1 end
	eq(Th.Roomy(), 0, "very small positive height clamps to 0")

	Th.ScreenSize = function() return 2560, Th.SHARE_TALL + 500 end
	eq(Th.Roomy(), 1, "height above SHARE_TALL clamps to 1")

	Th.ScreenSize = origScreenSize
	T.clean(w)
end)

test("roomy: returns nil for nil, zero, or negative height", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origScreenSize = Th.ScreenSize

	Th.ScreenSize = function() return 1280, nil end
	eq(Th.Roomy(), nil, "nil height returns nil")

	Th.ScreenSize = function() return 1280, 0 end
	eq(Th.Roomy(), nil, "zero height returns nil")

	Th.ScreenSize = function() return 1280, -100 end
	eq(Th.Roomy(), nil, "negative height returns nil")

	Th.ScreenSize = origScreenSize
	T.clean(w)
end)
