-- tests/v3_overhead/colours_test.lua: what Wuber puts over heads (FX/Nameplates.lua, FX/Emblem.lua) has the colours of the theme and the
-- look in force, and shows over snow and over night in every one of them: a light theme's own violet and gold are dark inks for paper.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)
local Wear = dofile(T.dir .. "/gallery/wear.lua")

local function heard(W, name, more)
	local key = W.Key(name)
	local d = { name = name, short = name, key = key, dest = "Undercity", price = 12500, state = "open", team = 3, at = W.Now(), seen = W.Now(), heard = W.Now(), ver = W.GLOW.VER }
	for k, v in pairs(more or {}) do d[k] = v end
	if d.glow then d.glowTier = W.GlowTier(d.glow) end
	W.drivers[key] = d
	W.Plates.GLOW.dirty = true
	return key
end

local function world(names)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	for _, name in ipairs(names) do w:addBot(name) end
	return w, c, c.W, c.W.Plates
end

local function numbers(t) return ("%.3f %.3f %.3f"):format(t[1], t[2], t[3]) end
local function of(tex) return numbers({ tex:GetVertexColor() }) end

test("over heads: a top driver's name reads at least 4.5 to 1 in every look and theme, over snow and over night", function()
	local w, c, W, P = world({ "Mia" })
	heard(W, "Mia", { rank = 99999, badge = "star" })
	local h = P.TopRankHolder(c:showPlate("Mia", { force = true }))
	ok(h, "control: the name is over the head")
	local bad = {}
	local n = Drawn.everywhere(c, h, "name over a head", bad)
	eq(table.concat(bad, "\n"), "", "every one reads")
	ok(n >= 4 * 18 * 2, "all looks, themes and both worlds were measured: " .. n)
	-- the control: as it was, on the theme's own page colour
	h.Paint = nil
	W.Theme.SetTheme("daylight")
	h.pill.bg:SetColor("black", 1)
	h.name:SetTextColor(W.Theme.RGB("gold"))
	local worst = 99
	Drawn.behind(0)
	for _, t in ipairs(Drawn.wordsOn(c, h)) do worst = math.min(worst, t[2]) end
	ok(worst < 4.5, "control: brown on paper did not, over night: " .. worst)
	T.clean(w)
end)

test("over heads: the light has the theme's colours, and is light in every theme", function()
	local w, _, W, P = world({})
	local Th, Tint = W.Theme, P.TINT
	local black, before = { 0, 0, 0 }, {}
	eq(numbers(Tint.gold), numbers(Th.C.gold), "Classic: the gold it always was")
	eq(numbers(Tint.warm), numbers(Th.C.goldLight), "the warm gold too")
	eq(numbers(Tint.amber), numbers(Th.C.amber), "and the amber")
	eq(numbers(Tint.violet), numbers(W.FX.AD_VIOLET), "and the violet")
	for _, id in ipairs(Wear.themes(W)) do
		Th.SetTheme(id)
		for _, name in ipairs({ "gold", "warm", "amber", "violet", "nova", "word" }) do
			local r = Th.Contrast(Tint[name], black)
			ok(r >= 4.5, ("%s, %s: %.2f to 1 on black"):format(id, name, r))
		end
		-- (the maintainer, 23 December: the portal, the beam and SUPERNOVA are Wuber's violet in every theme)
		eq(numbers(Tint.violet) .. " | " .. numbers(Tint.nova), "0.663 0.455 0.961 | 0.784 0.635 1.000", id .. ": Wuber's own violet")
		before[numbers(Tint.word)] = true
	end
	local n = 0
	for _ in pairs(before) do n = n + 1 end
	ok(n >= 8, "the themes differ over heads: " .. n .. " colours of the driver line")
	Th.SetTheme("classic")
	ok(Th.Contrast(Th.THEMES.daylight.c.amber, black) < 4.5, "control: Daylight's amber as it is would be too dark")
	T.clean(w)
end)

test("over heads: another theme repaints what is there now: name, stars' halo, shades, portal, emblem, tooltip", function()
	local w, c, W, P = world({ "Mia", "Glow", "Shady", "Pio" })
	local Th, Tint, GL = W.Theme, P.TINT, P.GLOW
	heard(W, "Mia", { rank = 99999 })
	heard(W, "Glow", { glow = "6" })
	local kinds = { [W.Key("Pio")] = "rider" }
	W.PIONEERS = { riders = { x = { "Pio" } }, drivers = {} }
	W.PioneerKind = function(name) return kinds[W.Key(name)] end
	W.BallerMark("Shady", "2", W.WallNow() + 5000)
	local unit = {}
	for _, name in ipairs({ "Mia", "Glow", "Shady", "Pio" }) do unit[name] = c:showPlate(name, { force = true }) end
	w:advance(2.5)
	P.CastPortalOn(W.Key("Mia"), false)
	w:advance(1)
	local name, glow, shades = P.TopRankHolder(unit.Mia), P.GlowHolder(unit.Glow), P.BallerHolder(unit.Shady)
	local portal, emblem = P.CastPortal(), nil
	for _, f in ipairs(c:onPlate("Pio")) do if f.orb and f.halo then emblem = f end end
	ok(name and glow and shades and portal and emblem, "control: all five are up")
	local shown = 0
	for _, id in ipairs({ "classic", "daylight", "fel", "parchment" }) do
		Th.SetTheme(id)
		eq(of(glow.halo), numbers(Tint.amber), id .. ": BLAZING's halo in the theme's amber")
		eq(of(shades.sparkle), numbers(Tint.gold), id .. ": the shades' sparkle in its gold")
		eq(of(portal.book.tex), numbers(Tint.violet), id .. ": the portal in Wuber's violet")
		eq(of(emblem.halo), numbers(P.Shine(Th.PIONEER.rider.colour)), id .. ": the emblem's glow in the badge's colour")
		eq(numbers({ name.name:GetTextColor() }), numbers(Th.Look("island.tag")), id .. ": the name in the look's gold")
		local _, r, g, b = P.TooltipLine(W.Key("Glow"))
		eq(numbers({ r, g, b }), numbers(Tint.word), id .. ": the line in the game's tooltip")
		ok(Th.Contrast({ r, g, b }, { 0.06, 0.06, 0.12 }) >= 4.5, id .. ": which reads on the game's dark tooltip")
		shown = shown + 1
	end
	eq(shown, 4, "control: every theme was looked at")
	Th.SetTheme("classic")
	ok(P.BeamOn(W.Key("Glow"), nil, false), "control: a beam starts")
	eq(of((P.Beam()).art), numbers(W.FX.AD_VIOLET), "in Wuber's violet")
	Th.SetTheme("fel")
	eq(of((P.Beam()).art), numbers(W.FX.AD_VIOLET), "and it stays so in another theme")
	ok(P.BeamOn(W.Key("Glow"), nil, true), "control: a golden one")
	Th.SetTheme("daylight")
	eq(of((P.Beam()).art), numbers(Tint.gold), "a paid one takes the theme's gold, in the air too")
	eq(GL.GOLD, Tint.gold, "the glow has no gold of its own")
	T.clean(w)
end)

test("over heads: the colours are worked out when the theme or the look changes, never while something moves", function()
	local w, c, W, P = world({ "Glow", "Shady" })
	heard(W, "Glow", { glow = "X" })
	W.BallerMark("Shady", "2", W.WallNow() + 5000)
	c:showPlate("Glow", { force = true })
	c:showPlate("Shady", { force = true })
	w:advance(3)
	eq(P.GlowCount() .. " " .. P.BallerCount(), "1 1", "control: both move")
	local n, paint = 0, P.TINT.paint
	local shine = P.Shine
	P.Shine = function(...) n = n + 1 return shine(...) end
	w:advance(10)
	eq(n, 0, "ten seconds of stars and shades")
	W.Theme.SetTheme("fel")
	ok(n > 0, "control: a theme change does")
	eq(P.TINT.paint, paint, "control: nothing was replaced")
	P.Shine = shine
	T.clean(w)
end)
