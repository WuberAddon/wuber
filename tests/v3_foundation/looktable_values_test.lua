-- tests/v3_foundation/looktable_values_test.lua: the values of the four looks (Theme/Tokens.lua, BUILT). A look that is only a name is no
-- look: every part of the window has to be another thing in each of the four, and whatever draws a part has to draw what its look says.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KINDS = { "plain", "picked", "field", "typing", "raised", "alert", "warn", "gold", "founder", "sheet", "float" }
local BUTTONS = { "primary", "dark", "ghost", "danger", "violet" }

local function world(art)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Th = c.W.Theme
	if art then Th.PICTURES = 3 end
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(360, 640)
	host:SetPoint("CENTER")
	return w, c.W, Th, host, c.env
end
local function again(Th) Th.ApplyTheme(Th.ThemeId(), true) end
local function mix(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end
local function far(a, b) return math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3])) end
local function word(r, g, b, a) return ("%.3f %.3f %.3f %.3f"):format(r, g, b, a or 1) end
local function corner(s) return s.parts.TL:GetWidth() end

-- a colour of the look laid on something
local function on(Th, back, c, alpha)
	if not c then return back end
	local r, g, b, a = Th.RGB(c, alpha)
	return mix(back, { r, g, b }, a or 1)
end
-- what a player sees of each part of the look in force, over a world that is neither dark nor light: colours (fill, line) and sizes
local function seen(Th)
	local L, out = Th.Look, {}
	local grey = { 0.5, 0.5, 0.5 }
	local page = on(Th, mix(on(Th, grey, L("win.top")), on(Th, grey, L("win.low")), 0.5), L("text.shade"))
	for _, k in ipairs(KINDS) do
		local fill = on(Th, page, L(k .. ".fill"), L(k .. ".alpha"))
		out[k .. " card"] = { fill = fill, line = on(Th, fill, L(k .. ".border"), L(k .. ".borderAlpha")), foot = on(Th, fill, L(k .. ".borderFoot") or L(k .. ".border"), L(k .. ".borderLow")),
			corner = L(k .. ".radius"), wide = L(k .. ".borderWide") }
	end
	for _, s in ipairs(BUTTONS) do
		-- (ghost has no fill at rest; on glass a chosen button, "violet", is the picked card)
		local fill = s == "violet" and on(Th, page, L("picked.fill"), L("picked.alpha")) or on(Th, page, L(s .. (s == "ghost" and ".hover" or ".fill")))
		out[s .. " button"] = { fill = fill, line = on(Th, fill, L(s .. ".border")), corner = L(s .. ".radius"), small = L("pill.round") > 28 and 14 or L(s .. ".radius"),
			shine = s == "primary" and L("primary.shine") * 10 or nil, wide = s == "violet" and L("picked.borderWide") or nil }
	end
	local bar = on(Th, page, L("tabbar.fill"))
	out["tab bar"] = { fill = bar, line = on(Th, bar, L("tabbar.line")), pick = on(Th, bar, L("tabbar.pick")) }
	out.window = { fill = page, corner = L("corner"), frame = L("frame"), glass = L("glass") / 4 }
	out.island = { fill = on(Th, page, L("island.fill")), corner = L("island.radius"), when = ({ always = 0, ride = 10, off = 20 })[L("island")] }
	out["lines between rows"] = { line = on(Th, page, L("hair.line")), track = on(Th, page, L("track.fill")) }
	return out
end
-- the differences a glance finds: a colour that is another one, a corner two units rounder
local function differ(a, b)
	local n = 0
	for k, v in pairs(a) do
		if type(v) == "table" then n = n + (far(v, b[k]) > 0.018 and 1 or 0)
		elseif math.abs(v - b[k]) >= (k == "wide" and 0.5 or 2) then n = n + 1 end
	end
	return n
end

test("v3 look values: no two of the four looks are the same in any part: window, every card, every button, tab bar, island", function()
	local w, W, Th = world()
	local function compare(looks, theme)
		local all, low, where, n = {}, 99, nil, 0
		for _, id in ipairs(looks) do
			Th.SetLook(id)
			Th.ApplyTheme(theme, true)
			all[id] = seen(Th)
		end
		for i = 1, #looks do
			for j = i + 1, #looks do
				for part, a in pairs(all[looks[i]]) do
					local d = differ(a, all[looks[j]][part])
					-- (as it was picked: The Mix and Phone both have the black island, always)
					if part == "island" and looks[i] == "mix" and looks[j] == "phone" then d = 99 end
					-- (thin things: one difference is all there can be)
					if part == "lines between rows" or part == "island" then d = d * 2 end
					n = n + 1
					if os.getenv("WUBER_LOOK_PAIRS") and d < 3 then print(d, theme, looks[i], looks[j], part) end
					if d < low then low, where = d, ("%s: %s and %s, %s"):format(theme, looks[i], looks[j], part) end
				end
			end
		end
		return low, where, n
	end
	for _, theme in ipairs({ "classic", "daylight", "night", "arcane_plasma", "daylight_deluxe" }) do
		local low, where, n = compare(Th.LOOK_ORDER, theme)
		eq(n, 6 * (#KINDS + #BUTTONS + 4), "every pair, every part: the cards, the buttons, tab bar, window, island, lines")
		ok(low >= 2, ("only %d differences in %s"):format(low, tostring(where)))
	end
	Th.SetLook("mix")
	local copy = Th.SaveLook("The same")
	eq(compare({ "mix", copy }, "classic"), 0, "control: a copy of a look is found out")
	eq(W.lastError, nil, "no error")
	T.clean(w)
end)

test("v3 look values: a look without lines still has a line for whoever colours it, and a fill given back in the look's own colour follows the look", function()
	local w, W, Th, host = world()
	Th.SetLook("slab")
	local quiet, mine, given = Th.Card(host, 300, 60, { kind = "plain" }), Th.Card(host, 300, 60, { kind = "plain" }), Th.Card(host, 300, 60, { kind = "plain" })
	eq(Th.Look("plain.border"), false, "control: One Piece draws no line round a card")
	eq(quiet.border.parts.TL:IsShown() and true or false, false, "none shows")
	mine.border:SetColor("teal")
	eq(mine.border.parts.TL:IsShown() and true or false, true, "a line the screen colours means something: it shows")
	given.bg:SetColor(Th.Look("plain.fill"), Th.Look("plain.alpha")) -- (as T.FlatCard does)
	for _, id in ipairs({ "mix", "phone", "glass", "slab" }) do
		Th.SetLook(id)
		eq(word(given.bg.parts.M:GetVertexColor()), word(Th.RGB(Th.Look("plain.fill"), Th.Look("plain.alpha"))), id .. ": the colour and the strength of this look")
		eq(mine.border.parts.TL:IsShown() and true or false, true, id .. ": the screen's line") eq(mine.border.colour, "teal", "in its colour")
	end
	mine:SetKind("plain")
	eq(mine.border.parts.TL:IsShown() and true or false, false, "given back to the look: none")
	eq(select(4, Th.RGB(false, 0.5)), 0, "no line is nothing to see, at whatever strength")
	eq(W.lastError, nil, "no error")
	T.clean(w)
end)

-- the recipes of a look (Tokens.lua, MADE): the one text in it whose key is no name. The last line of a name is the one that counts
local function recipes(look)
	for k, v in pairs(look) do if type(k) == "table" and type(v) == "string" then return k, v end end
end

test("v3 look values: a card draws every value of its look: change one, and the card on the screen is another one", function()
	local w, _, Th, host = world()
	local look = Th.LOOKS.mix
	local MADE, made = recipes(look)
	local function drawn(card)
		local s = card.surface
		local out = { corner = corner(card.bg), edge = corner(card.border), shadow = s.shadow ~= nil and s.shadow.parts.TL:IsShown() and true or false, wide = s.edge.wide or 1 }
		local function ends(shape)
			local t, b = shape.parts.TL, shape.parts.BR
			local gt, gb = T.H.state[t].gradient, T.H.state[b].gradient
			return gt and word(gt[3].r, gt[3].g, gt[3].b, gt[3].a) or word(t:GetVertexColor()), gb and word(gb[2].r, gb[2].g, gb[2].b, gb[2].a) or word(b:GetVertexColor())
		end
		out.fill, out.low = ends(card.bg)
		out.line, out.foot = ends(card.border)
		out.lined = card.border.parts.TL:IsShown() and true or false
		return out
	end
	local tried = 0
	for _, kind in ipairs(KINDS) do
		local card = Th.Card(host, 300, 120, { kind = kind })
		local function changes(name, value, field)
			local key = kind .. "." .. name
			local was, own = drawn(card)[field], rawget(look, key)
			look[key] = value
			again(Th)
			ok(drawn(card)[field] ~= was, ("%s: the card does not draw it (%s stays %s)"):format(key, field, tostring(was)))
			look[key] = own
			again(Th)
			eq(drawn(card)[field], was, key .. ": and back")
			tried = tried + 1
		end
		if kind ~= "sheet" then changes("radius", 5, "corner") changes("radius", 5, "edge") end -- (a sheet has the window's corner)
		changes("borderAlpha", 0.03, "line") changes("borderLow", 0.02, "foot") changes("borderWide", 3, "wide") changes("shadow", Th.Look(kind .. ".shadow") > 0 and 0 or 0.5, "shadow")
		if kind ~= "sheet" and kind ~= "float" then changes("border", false, "lined") changes("border", "teal", "line") end
		if kind ~= "typing" then -- (typing has the field's fill)
			local was = drawn(card)
			look[MADE] = made .. "\n" .. kind .. " well @33"
			again(Th)
			ok(drawn(card).fill ~= was.fill, kind .. ": the fill follows its recipe") ok(drawn(card).low ~= was.low, kind .. ": at the foot too")
			look[MADE] = made .. "\n" .. kind .. " base @90 > accent"
			again(Th)
			ok(drawn(card).low ~= drawn(card).fill, kind .. ": a foot of its own")
			look[MADE] = made
			again(Th)
			eq(drawn(card).fill, was.fill, kind .. ": and back")
		end
	end
	ok(tried > 80, "control: " .. tried .. " values tried")
	T.clean(w)
end)

test("v3 look values: a button takes its look's corner, small or tall, and its edge and its light go with it", function()
	local w, _, Th, host = world(true)
	Th.GlassWindow(true)
	local tall, small, dark = Th.Pill(host, "Go", "primary", 200, 46), Th.Pill(host, "Go", "primary", 120, 28), Th.Pill(host, "No", "dark", 200, 46)
	for _, b in ipairs({ tall, small, dark }) do b:SetPoint("CENTER") b:Show() end
	T.settle(w)
	ok(tall.shineOver, "control: the main button has its light") ok(dark.pillEdge, "control: the second one has its edge")
	local want = { mix = { 12, 14 }, phone = { 10, 10 }, glass = { 23, 14 }, slab = { 6, 6 }, }
	for _, id in ipairs({ "glass", "slab", "mix", "phone", "glass" }) do
		Th.SetLook(id)
		T.settle(w)
		local function is(s, n, what) ok(math.abs(corner(s) - n) < 0.6, ("%s: %s has a corner of %.1f, not %d"):format(id, what, corner(s), n)) end
		is(tall.fill.art, want[id][1], "a button 46 high") is(small.fill.art, want[id][2], "one 28 high")
		is(tall.shineOver.fill, want[id][1], "the light on it") is(tall.shineOver.line, want[id][1], "its bright edge")
		if Th.Look("dark.border") then is(dark.pillEdge, want[id][1], "the second one's edge") else ok(not dark.edgeOn, id .. ": no edge") end
	end
	T.clean(w)
end)

test("v3 look values: a chosen button has the edge of the look's picked card", function()
	local w, _, Th, host = world(true)
	Th.GlassWindow(true)
	local b, card = Th.Pill(host, "On", "violet", 120, 30), Th.Card(host, 120, 60, { kind = "picked" })
	for _, f in ipairs({ b, card }) do f:SetPoint("CENTER") f:Show() end
	local seen, n = {}, 0
	for _, id in ipairs({ "glass", "slab", "mix", "phone", "glass" }) do
		Th.SetLook(id)
		T.settle(w)
		local r, g, bl = b.pillEdge.parts.TL:GetVertexColor()
		local R, G, B = Th.RGB(Th.Look("picked.border"))
		eq(word(r, g, bl), word(R, G, B), id .. ": the edge's colour")
		local key = word(r, g, bl)
		if not seen[key] then seen[key], n = true, n + 1 end
	end
	ok(n >= 2, "control: not the same in every look (" .. n .. ")")
	T.clean(w)
end)

test("v3 look values: a flat card on a surface of the look has that surface's one line, and follows the next look", function()
	local w, _, Th, host = world(true)
	Th.GlassWindow(true)
	local card = Th.Card(host, 300, 120, { kind = "plain" })
	card:SetPoint("CENTER") card:Show()
	Th.FlatCard(card, card.bg)
	T.settle(w)
	for _, id in ipairs({ "mix", "slab", "glass", "phone", "mix" }) do
		Th.SetLook(id)
		T.settle(w)
		eq(card.edge, card.surface.edge, id .. ": no second line")
		eq(card.edge.parts.TL:IsShown() and true or false, Th.Look("plain.border") and true or false, id .. ": a line only where the look has one")
		local r, g, b, a = Th.RGB(Th.Look("plain.fill"), Th.Look("plain.alpha"))
		local t = card.bg.parts.TL
		local top = T.H.state[t].gradient
		eq(top and word(top[3].r, top[3].g, top[3].b, top[3].a) or word(t:GetVertexColor()), word(r, g, b, a), id .. ": the look's own fill")
	end
	T.clean(w)
end)

test("v3 look values: the main button is the same bright gold with dark words in every look and light theme, before the window is glass too", function()
	local w, _, Th, host = world()
	local first = Th.Pill(host, "Got it", "primary", 200, 46)
	first:SetPoint("CENTER") first:Show()
	local gold = word(Th.RGB(Th.Look("primary.day")))
	local function is(what)
		eq(word(Th.RGB(first.fill.colour)), gold, what .. ": the fill")
		eq(word(first.label:GetTextColor()), word(Th.RGB(Th.Look("primary.dayText"))), what .. ": the words")
		for _, part in ipairs({ "fill", "hover", "press" }) do ok(Th.Contrast(Th.Look("primary.text"), Th.Look("primary." .. part)) >= 4.5, what .. ": the words read on its " .. part) end
	end
	for _, glass in ipairs({ false, true }) do
		Th.GlassWindow(glass)
		for _, theme in ipairs({ "daylight", "daylight_deluxe", "parchment" }) do
			Th.SetTheme(theme)
			eq(Th.IsLight(), true, "control: a light theme")
			for _, look in ipairs(Th.LOOK_ORDER) do Th.SetLook(look) T.settle(w) is(("%s, %s, %s"):format(theme, look, glass and "glass" or "no glass yet")) end
		end
	end
	Th.SetTheme("classic")
	eq(word(Th.RGB(first.fill.colour)), word(Th.RGB("gold")), "a dark theme: its own gold")
	T.clean(w)
end)

test("v3 look values: a card that asks for the app's corner has the look's, whatever look was on when it was made; another number stays", function()
	local w, _, Th, host, env = world()
	for _, made in ipairs(Th.LOOK_ORDER) do
		Th.SetLook(made)
		local f, g = env.CreateFrame("Frame", nil, host), env.CreateFrame("Frame", nil, host)
		f:SetSize(200, 80) g:SetSize(200, 80)
		local fill, line, own = Th.Rounded(f, "card", 14, "BACKGROUND", 0), Th.Rounded(f, "line", 15, "BACKGROUND", -1, 1), Th.Rounded(g, "card", 9)
		for _, id in ipairs(Th.LOOK_ORDER) do
			Th.SetLook(id)
			Th.ApplyTheme("classic", true)
			f:SetHeight(81) f:SetHeight(80)
			eq(corner(fill), Th.Look("plain.radius"), made .. ", then " .. id .. ": the fill") eq(corner(line), Th.Look("plain.radius") + 1, "and the line one unit outside it") eq(corner(own), 9, "a corner of its own stays")
		end
	end
	T.clean(w)
end)

test("v3 look values: what was painted with a colour of the look is painted again when the look or the theme changes", function()
	local w, _, Th, host, env = world(true)
	local f = env.CreateFrame("Frame", nil, host)
	f:SetSize(100, 24)
	local island = Th.PillFill(f, Th.Look("island.fill"), 24)
	local function now() return word(island.parts[1]:GetVertexColor()) end
	local was = now()
	eq(was, "0.000 0.000 0.000 1.000", "The Mix: a black island")
	Th.SetLook("glass")
	eq(now(), word(Th.RGB(Th.Look("island.fill"))), "Glass: its own") ok(now() ~= was, "which is another one: the glass shows through")
	Th.SetLook("slab")
	local violet = now()
	Th.SetTheme("fel")
	eq(now(), word(Th.RGB(Th.Look("island.fill"))), "One Piece, another theme") ok(now() ~= violet, "which is another colour")
	T.clean(w)
end)

test("v3 look values: words in the two violets are drawn in the ones that read on glass, whenever they were made or coloured; gold and red words stay", function()
	local w, _, Th, host = world()
	local roles = { glow = "link", accent = "crossing", gold = "gold", red = "red" }
	Th.GlassWindow(false)
	local before, after, painted = {}, {}, {}
	for name in pairs(roles) do before[name] = Th.Text(host, "body", name) end
	for name, fs in pairs(before) do eq(word(fs:GetTextColor()), word(Th.RGB(name)), name .. ", no glass: itself") end
	Th.GlassWindow(true)
	for name in pairs(roles) do
		after[name], painted[name] = Th.Text(host, "body", name), Th.Text(host, "body", "white")
		painted[name]:SetTextColor(Th.RGB(name, 0.5))
	end
	local moved = 0
	for _, look in ipairs(Th.LOOK_ORDER) do
		for _, theme in ipairs({ "classic", "daylight", "ember" }) do
			Th.SetTheme(theme)
			Th.SetLook(look)
			for name, role in pairs(roles) do
				local want, at = word(Th.RGB(role)), ("%s, %s: %s "):format(look, theme, name)
				eq(word(before[name]:GetTextColor()), want, at .. "made before the glass") eq(word(after[name]:GetTextColor()), want, at .. "made on it")
				eq(word(painted[name]:GetTextColor()), word(Th.RGB(role, 0.5)), at .. "coloured later, at its own strength")
				if want ~= word(Th.RGB(name)) then moved = moved + 1 end
			end
		end
	end
	ok(moved > 10, "control: " .. moved .. " colours are another one on glass")
	Th.GlassWindow(false)
	for name, fs in pairs(after) do eq(word(fs:GetTextColor()), word(Th.RGB(name)), name .. ", the glass gone: itself again") end
	T.clean(w)
end)

test("v3 look values: a player's own look has everything of the look it came from, and one that is put on after another keeps nothing of that one", function()
	local w, W, Th = world()
	local function word_(v) return type(v) == "table" and word(Th.RGB(v)) or tostring(v) end
	local names = {}
	for _, k in ipairs(KINDS) do for _, f in ipairs({ "fill", "alpha", "low", "text", "radius", "border", "borderAlpha", "borderLow", "borderFoot", "borderWide", "shadow" }) do names[#names + 1] = k .. "." .. f end end
	for _, n in ipairs({ "dark.fill", "dark.border", "tabbar.fill", "tabbar.pick", "tabbar.line", "island.fill", "island.radius", "hair.line", "track.fill", "win.top", "win.low", "win.edgeLight", "win.grain", "pill.round", "primary.shine" }) do names[#names + 1] = n end
	local function all() local out = {} for _, n in ipairs(names) do out[n] = word_(Th.Look(n)) end return out end
	for _, theme in ipairs({ "classic", "daylight" }) do
		Th.SetTheme(theme)
		local first = {}
		for _, id in ipairs(Th.LOOK_ORDER) do Th.SetLook(id) first[id] = all() end
		for _, id in ipairs({ "slab", "phone", "glass", "mix", "phone", "slab", "glass" }) do
			Th.SetLook(id)
			for n, v in pairs(all()) do eq(v, first[id][n], theme .. ", " .. id .. ": " .. n) end
			Th.SetLookValue("clock", not Th.Look("clock"))
			local mine = Th.SaveLook("Mine " .. id)
			for n, v in pairs(all()) do eq(v, first[id][n], theme .. ", saved from " .. id .. ": " .. n) end
			Th.DropLook(mine)
		end
	end
	eq(W.lastError, nil, "no error")
	T.clean(w)
end)
