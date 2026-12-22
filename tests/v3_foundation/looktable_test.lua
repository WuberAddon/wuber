-- tests/v3_foundation/looktable_test.lua: the look table (Theme/Tokens.lua): T.Look, T.LOOKS, T.LOOK_ORDER and the colour roles.
-- Every shared part and screen reads its colours and sizes from it by name, so a name that is missing, or a colour that stays
-- behind when the theme changes, shows on every page at once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KINDS = { "plain", "raised", "alert", "warn", "gold", "vig", "founder", "sheet", "float" }
local STYLES = { "primary", "dark", "ghost", "danger", "violet" }
local LOOKS = { "mix", "phone", "glass", "slab" }

-- every name the screens may ask for -> what kind of value it is
local function names()
	local n = {
		glass = "number", frame = "number", corner = "number", portal = "number", island = "word", clock = "switch", places = "word",
		["win.radius"] = "number", ["win.edge"] = "colour", ["win.edgeLight"] = "colour", ["win.shade"] = "number",
		["tabbar.fill"] = "colour", ["tabbar.line"] = "colour", ["island.fill"] = "colour", ["island.radius"] = "number",
		["text.shade"] = "number", ["off.fill"] = "colour", ["off.text"] = "colour",
		["gap.small"] = "number", ["gap.usual"] = "number", ["gap.big"] = "number", ["pad.page"] = "number", ["pad.card"] = "number",
		["row.h"] = "number", ["main.h"] = "number", ["pill.h"] = "number",
	}
	for _, k in ipairs(KINDS) do
		n[k .. ".fill"], n[k .. ".border"] = "colour", "border"
		for _, f in ipairs({ "alpha", "radius", "borderAlpha", "shadow" }) do n[k .. "." .. f] = "number" end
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

-- a colour as four numbers in one word; the parts' own textures answer with GetVertexColor
local function word(r, g, b, a) return ("%.3f %.3f %.3f %.3f"):format(r, g, b, a or 1) end
local function drawn(slice) return word(slice.parts.M:GetVertexColor()) end

test("v3 looktable: every name answers with its kind of value, the same in all four looks", function()
	local w, _, Th = world()
	eq(table.concat(Th.LOOK_ORDER, " "), table.concat(LOOKS, " "), "the four looks, The Mix first")
	for name, kind in pairs(names()) do
		local v = Th.Look(name)
		if kind == "border" and v == false then kind = "none" end
		if kind == "colour" or kind == "border" then
			ok(type(v) == "string" and type(Th.C[v]) == "table" or type(v) == "table" and type(v[1]) == "number" and type(v[4]) == "number",
				name .. " is a colour that T.RGB knows, not " .. tostring(v))
		elseif kind == "number" then eq(type(v), "number", name)
		elseif kind == "word" then eq(type(v), "string", name)
		elseif kind == "switch" then eq(type(v), "boolean", name) end
		for _, id in ipairs(LOOKS) do
			ok(Th.LOOKS[id][name] ~= nil, "look " .. id .. " has " .. name)
			eq(Th.LOOKS[id][name], Th.LOOKS.mix[name], name .. " in look " .. id .. " is still today's")
		end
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
	eq(Th.Look("raised.border"), false, "control: no border is a value,")
	eq(W.lastError, nil, "not an unknown name")
	T.clean(w)
end)

test("v3 looktable: the numbers are the ones the parts are drawn with today", function()
	local w, W, Th, env = world()
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(360, 600)
	local function kind(name) return word(Th.RGB(Th.Look(name .. ".fill"), Th.Look(name .. ".alpha"))) end
	local function edge(name) return word(Th.RGB(Th.Look(name .. ".border"), Th.Look(name .. ".borderAlpha"))) end
	-- cards: the fill and the edge each part really paints
	local card = Th.Card(host, 324, 60)
	eq(kind("raised"), drawn(card.bg), "raised is T.Card") eq(card.edge, nil, "which has no edge")
	local flat = Th.FlatCard(Th.Card(host, 324, 60))
	eq(kind("plain"), drawn(flat.bg), "plain is T.FlatCard") eq(edge("plain"), drawn(flat.edge), "and its edge")
	local alert = Th.AlertCard(host, 324, 64)
	eq(kind("alert"), drawn(alert.bg), "alert is T.AlertCard") eq(edge("alert"), drawn(alert.edge), "and its edge")
	for _, k in ipairs(KINDS) do eq(Th.Look(k .. ".radius"), Th.CORNER.radius, k .. " has the one corner") end
	-- buttons: at rest, under the mouse, pressed, and their words
	for _, s in ipairs(STYLES) do
		local st = Th.PILL_STYLES[s]
		for field, was in pairs({ fill = st.bg, hover = st.hover, press = st.press, text = st.text }) do
			eq(word(Th.RGB(Th.Look(s .. "." .. field))), word(Th.RGB(was)), s .. "." .. field)
		end
	end
	eq(Th.Look("off.fill"), Th.PILL_STYLES.off.bg, "a dead button") eq(Th.Look("off.text"), Th.PILL_STYLES.off.text, "and its words")
	-- sizes
	eq(Th.Look("pill.h"), Th.Pill(host, "Go"):GetHeight(), "a button") eq(Th.Look("main.h"), Th.MAIN.h, "the main button")
	eq(Th.Look("row.h"), Th.ROW.one, "a row") eq(Th.Look("pad.card"), Th.ROW.pad, "a card's side") eq(Th.Look("gap.big"), Th.ROW.gap, "the big gap")
	eq(Th.Look("gap.small"), Th.FLOW.line, "the small gap") eq(Th.Look("gap.usual"), Th.FLOW.gap, "the usual gap")
	eq(Th.Look("frame"), W.UI.PHONE.bezel, "the frame") eq(Th.Look("win.radius"), Th.Look("corner") + Th.Look("frame"), "the outside corner")
	eq(Th.LOOKS.mix.glass, Th.GLASS_DEFAULT, "a look's own Glass")
	T.clean(w)
end)

test("v3 looktable: shades and roles follow the theme and the colour-blind switch; the shade's table is used again", function()
	local w, W, Th, env = world()
	local ROLES = { fare = "gold", owed = "gold", founder = "gold", warn = "red", bad = "red", danger2 = "red", danger1 = "amber", vig = "amber",
		good = "glow", waiting = "glow", crossing = "accent", coupon = "teal" }
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	local label = Th.Text(host, "body", "fare")
	label:SetText("50s")
	local held, seen = Th.Look("dark.hover"), {}
	local function check(what)
		for role, was in pairs(ROLES) do eq(word(Th.RGB(role)), word(Th.RGB(was)), what .. ": " .. role .. " is " .. was) end
		for i = 1, 4 do eq(word(Th.RGB("ramp" .. i)), word(Th.RampRGB(i)), what .. ": ramp" .. i) end
		eq(word(label:GetTextColor()), word(Th.RGB("gold")), what .. ": words in a role are painted again")
		local r, g, b = Th.RGB("raised")
		eq(word(Th.RGB(Th.Look("dark.hover"))), word(math.min(1, r + 0.05), math.min(1, g + 0.05), math.min(1, b + 0.05)), what .. ": a shade is this theme's")
		eq(word(Th.RGB(Th.Look("ghost.hover"))), word(Th.RGB("glow", 0.10)), what .. ": a see-through shade")
		seen[word(Th.RGB("ramp1"))] = true
	end
	check("classic, before any theme change")
	for _, id in ipairs({ "daylight", "fel", "arcane_plasma", "classic" }) do
		Th.SetTheme(id)
		check(id)
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	eq(n, 4, "control: the four themes differ")
	Th.SetTheme("night")
	local red = word(Th.RGB("warn"))
	Th.Skins.SetColorblind(true)
	ok(word(Th.RGB("warn")) ~= red, "control: the colour-blind red is another red")
	check("night, colour-blind")
	eq(Th.Look("dark.hover"), held, "no new table for each paint")
	T.clean(w)
end)

test("v3 looktable: Glass answers with the player's own number first", function()
	local w, W, Th = world()
	eq(Th.Look("glass"), 20, "nobody touched it: the look's")
	Th.SetGlass(35)
	eq(Th.Look("glass"), 35, "the player's own")
	eq(Th.LOOKS.mix.glass, 20, "the look itself is not changed")
	Th.SetGlass(0)
	eq(Th.Look("glass"), 0, "none is an answer too")
	T.clean(w)
end)
