-- tests/v3_foundation/looktable_test.lua: the look table (Theme/Tokens.lua): T.Look, T.LOOKS, T.LOOK_ORDER and the colour roles.
-- Every shared part and screen reads its colours and sizes from it by name, so a name that is missing, or a colour that stays
-- behind when the theme changes, shows on every page at once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KINDS = { "plain", "picked", "field", "typing", "raised", "alert", "warn", "gold", "vig", "founder", "sheet", "float" }
local STYLES = { "primary", "dark", "ghost", "danger", "violet" }
local SIZES = { "gap.small", "gap.usual", "gap.big", "pad.page", "pad.card", "row.h", "main.h", "pill.h" }
-- what the owner picked in the test screen
local PICKED = {
	mix = { glass = 22, frame = 5, corner = 34, portal = 75, island = "always", clock = true, places = "list" },
	phone = { glass = 0, frame = 9, corner = 36, portal = 0, island = "always", clock = true, places = "cards" },
	glass = { glass = 30, frame = 0, corner = 26, portal = 25, island = "ride", clock = true, places = "cards" },
	slab = { glass = 3, frame = 0, corner = 18, portal = 60, island = "off", clock = false, places = "list" },
}

-- every name the screens may ask for -> what kind of value it is
local function names()
	local n = {
		glass = "number", frame = "number", corner = "number", portal = "number", island = "word", clock = "switch", places = "word",
		["win.radius"] = "number", ["win.edge"] = "colour", ["win.edgeLight"] = "colour", ["win.shade"] = "number", ["win.shadow"] = "colour",
		["win.top"] = "colour", ["win.low"] = "colour", ["win.sheen"] = "colour", ["win.halo"] = "colour", ["win.living"] = "number", ["win.grain"] = "number",
		["tabbar.fill"] = "colour", ["tabbar.line"] = "colour", ["tabbar.pick"] = "colour", ["island.fill"] = "colour", ["island.radius"] = "number",
		["island.text"] = "colour", ["island.tag"] = "colour",
		["text.shade"] = "colour", ["off.fill"] = "colour", ["off.text"] = "colour",
		["track.solid"] = "colour", ["track.fill"] = "colour", ["hair.line"] = "colour", ["sheet.dim"] = "colour",
	}
	for _, k in ipairs({ "here", "other", "unknown", "flight", "crossing", "route", "ring", "coin" }) do n["map." .. k] = "colour" end
	for _, k in ipairs(SIZES) do n[k] = "number" end
	for _, k in ipairs(KINDS) do
		n[k .. ".fill"], n[k .. ".border"], n[k .. ".text"] = "colour", "border", "colour"
		for _, f in ipairs({ "alpha", "radius", "borderAlpha", "borderLow", "shadow" }) do n[k .. "." .. f] = "number" end
	end
	for _, s in ipairs(STYLES) do
		for _, f in ipairs({ "fill", "hover", "press", "text" }) do n[s .. "." .. f] = "colour" end
		n[s .. ".radius"], n[s .. ".border"] = "number", "border"
	end
	return n
end

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	return w, c.W, c.W.Theme, c.env
end

-- a colour as four numbers in one word
local function word(r, g, b, a) return ("%.3f %.3f %.3f %.3f"):format(r, g, b, a or 1) end

test("v3 looktable: every name answers with its kind of value in all four looks, as they were picked; The Mix is a player's first", function()
	local w, _, Th = world()
	eq(table.concat(Th.LOOK_ORDER, " "), "mix phone glass slab", "the four looks, The Mix first")
	eq(Th.LookId(), "mix", "nobody chose: The Mix")
	for _, id in ipairs(Th.LOOK_ORDER) do
		eq(Th.SetLook(id), id, "put on") eq(Th.LookId(), id, "and it is on")
		for name, v in pairs(PICKED[id]) do eq(Th.Look(name), v, id .. ": " .. name) end
		eq(Th.Look("win.radius"), PICKED[id].corner + PICKED[id].frame, id .. ": the outside corner goes round the frame")
		eq(Th.Look("sheet.radius"), PICKED[id].corner, id .. ": a sheet fits the glass")
		for name, kind in pairs(names()) do
			local v, what = Th.Look(name), id .. ": " .. name
			if kind == "border" and v == false then kind = "none" end
			if kind == "colour" or kind == "border" then
				ok(type(v) == "string" and type(Th.C[v]) == "table" or type(v) == "table" and type(v[1]) == "number" and type(v[4]) == "number",
					what .. " is a colour that T.RGB knows, not " .. tostring(v))
			elseif kind == "number" then eq(type(v), "number", what)
			elseif kind == "word" then eq(type(v), "string", what)
			elseif kind == "switch" then eq(type(v), "boolean", what) end
		end
	end
	T.clean(w)
end)

test("v3 looktable: a look never moves a button: the sizes and gaps are the same in all four, and today's", function()
	local w, _, Th, env = world()
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	local was = {}
	for _, name in ipairs(SIZES) do was[name] = Th.Look(name) end
	eq(was["pill.h"], Th.Pill(host, "Go"):GetHeight(), "a button") eq(was["main.h"], Th.MAIN.h, "the main button")
	eq(was["row.h"], Th.ROW.one, "a row") eq(was["pad.card"], Th.ROW.pad, "a card's side") eq(was["gap.big"], Th.ROW.gap, "the big gap")
	eq(was["gap.small"], Th.FLOW.line, "the small gap") eq(was["gap.usual"], Th.FLOW.gap, "the usual gap")
	for _, id in ipairs(Th.LOOK_ORDER) do
		Th.SetLook(id)
		for _, name in ipairs(SIZES) do eq(Th.Look(name), was[name], id .. ": " .. name) end
	end
	T.clean(w)
end)

test("v3 looktable: an unknown name is an error, and the page round it goes on", function()
	local w, W, Th = world()
	eq(W.lastError, nil, "control: no error yet")
	for _, name in ipairs({ "plain.colour", "plian.fill", "off.hover", "" }) do
		eq(Th.Look(name), nil, "nothing for " .. name)
		ok(tostring(W.lastError):find("no value is called " .. name, 1, true), "the error names it: " .. tostring(W.lastError))
		W.lastError = nil
	end
	eq(Th.Look(nil), nil, "no name at all does not raise either")
	ok(W.lastError ~= nil, "but it is an error too")
	W.lastError = nil
	eq(Th.Look("primary.border"), false, "control: no border is a value,")
	eq(W.lastError, nil, "not an unknown name")
	eq(Th.SetLook("nobody"), nil, "an unknown look changes nothing")
	ok(tostring(W.lastError):find("nobody", 1, true), "and says so") eq(Th.LookId(), "mix", "The Mix stays on")
	W.lastError = nil
	T.clean(w)
end)

test("v3 looktable: shades and roles follow the theme and the colour-blind switch, words in a role are painted again, and tables are used again", function()
	local w, _, Th, env = world()
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	local label = Th.Text(host, "body", "fare")
	label:SetText("50s")
	local shade, fill, seen = Th.Look("violet.hover"), Th.Look("gold.fill"), {}
	local gold = word(Th.RGB("gold"))
	local function check(what)
		for i = 1, 4 do eq(word(Th.RGB("ramp" .. i)), word(Th.RampRGB(i)), what .. ": ramp" .. i) end
		eq(word(label:GetTextColor()), word(Th.RGB("fare")), what .. ": words in a role are painted again")
		local r, g, b = Th.RGB("accent")
		eq(word(Th.RGB(Th.Look("violet.hover"))), word(math.min(1, r + 0.04), math.min(1, g + 0.04), math.min(1, b + 0.04)), what .. ": a shade is this theme's")
		seen[word(Th.RGB("fare"))] = true
	end
	check("classic, before any theme change")
	for _, id in ipairs({ "daylight", "fel", "liquid_gold", "classic" }) do
		Th.SetTheme(id)
		check(id)
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	ok(n >= 3, "control: the themes differ")
	eq(word(Th.RGB("gold")), gold, "the older name keeps its own colour: a fill or a dot is not paler")
	Th.SetTheme("night")
	local red = word(Th.RGB("warn"))
	Th.Skins.SetColorblind(true)
	ok(word(Th.RGB("warn")) ~= red, "the colour-blind red is another red")
	check("night, colour-blind")
	eq(Th.Look("violet.hover"), shade, "no new table for each paint")
	eq(Th.Look("gold.fill"), fill, "nor for a colour that is worked out")
	T.clean(w)
end)

test("v3 looktable: the colour-blind colours are there after a login in Classic, and dark enough on every light theme", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { colorblind = true } } })
	T.settle(w)
	local Th = c.W.Theme
	eq(c.W.db.colorblind, true, "control: the choice was saved") eq(Th.ThemeId(), "classic", "control: in Classic")
	local want = Th.Skins.ResolveColors("classic", true).red
	eq(word(Th.RGB("red")), word(want[1], want[2], want[3]), "the colour-blind red after login")
	for _, id in ipairs({ "daylight", "parchment", "rose", "daylight_deluxe" }) do
		Th.SetTheme(id)
		for _, name in ipairs({ "red", "amber" }) do ok(Th.Contrast(name, "card") >= 4.5, ("%s: %s reads on a card (%.2f)"):format(id, name, Th.Contrast(name, "card"))) end
	end
	T.clean(w)
end)

test("v3 looktable: today's Glass setting is not the look's while the window is the older one: neither changes the other", function()
	local w, W, Th = world()
	eq(W.db.glass, 20, "control: today's setting")
	eq(Th.Look("glass"), 22, "The Mix's own")
	Th.SetGlass(35)
	eq(Th.Look("glass"), 22, "the older slider moves only the older cards")
	Th.SetLookValue("glass", 10)
	eq(Th.Look("glass"), 10, "the look's glass") eq(W.db.glass, 35, "and the older setting is as it was")
	T.clean(w)
end)

test("v3 looktable: once the window is glass there is one Glass: the older calls read and set the look's, and the older setting is kept", function()
	local w, W, Th = world()
	Th.SetTheme("fel_fire")
	Th.SetGlass(40)
	eq(Th.GlassPercent(), 40, "control: the older window, the older setting")
	local told = 0
	W.Listen("SETTINGS", function(what) if what == "glass" then told = told + 1 end end)
	Th.GlassWindow(true)
	eq(Th.GlassSetting(), 22, "the look's glass") eq(Th.GlassPercent(), 22, "on the older cards too")
	eq(("%.2f"):format(Th.glassK), "0.78", "which are drawn with it") eq(told, 1, "and whoever listens for the glass is told")
	local top = Th.LookRange("glass").to
	ok(top < 35, "control: this theme's words end the slider early, at " .. top)
	eq(Th.SetGlass(99), top, "the older slider ends there too") eq(Th.Look("glass"), top, "and it is the look that changed")
	eq(told, 2, "told again")
	Th.SetLookValue("glass", 10)
	eq(Th.GlassSetting(), 10, "the look page's slider is the same one") eq(("%.2f"):format(Th.glassK), "0.90", "drawn at once") eq(told, 3, "and told")
	eq(W.db.glass, 40, "the older setting is as it was")
	Th.SetTheme("night")
	eq(Th.GlassPercent(), 0, "an older theme's cards are solid, as before")
	Th.SetTheme("fel_fire")
	Th.GlassWindow(false)
	eq(Th.GlassPercent(), 40, "and it counts again under the older window")
	eq(#w.errors, 0, "no Lua errors") eq(W.lastError, nil, "and none of Wuber's")
	T.clean(w)
end)

test("v3 looktable: on the world map, where you look is the lightest land and an unknown place the darkest, in every theme", function()
	local w, _, Th = world()
	local function lum(name) local r, g, b = Th.RGB(Th.Look(name)) return 0.3 * r + 0.59 * g + 0.11 * b, r, g, b end
	for _, theme in ipairs(Th.THEME_ORDER) do
		Th.SetTheme(theme)
		local here, other, unknown = lum("map.here"), lum("map.other"), lum("map.unknown")
		ok(here > other + 0.03 and other > unknown + 0.03, ("%s: %.2f, %.2f, %.2f"):format(theme, here, other, unknown))
		local flight, crossing, route = select(4, Th.RGB(Th.Look("map.flight"))), select(4, Th.RGB(Th.Look("map.crossing"))), select(4, Th.RGB(Th.Look("map.route")))
		ok(flight < crossing and crossing < (route or 1), theme .. ": a flight is quieter than a crossing, and your own way is the strongest")
	end
	T.clean(w)
end)
