-- tests/v3_foundation/glass_table_test.lua: every word reads on the glass (Theme/Tokens.lua, paintGlass). All 18 themes, with and
-- without the colour-blind switch, in all four looks and at both ends of the Glass slider, over pure snow and over pure night.
-- The sum here is a second one, made only from what T.Look and T.RGB answer: the window's parts draw with exactly those values.
-- WUBER_GLASS_TABLE=1 prints the table.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local RULE = 4.5
-- (a warning on dark glass stays red instead of going nearly white: 3 to 1 at the one worst place, over snow)
local RED, RED_RULE = { warn = true, bad = true, danger2 = true }, 3
local SNOW, NIGHT = { 1, 1, 1 }, { 0, 0, 0 }
local KINDS = { "picked", "field", "typing", "raised", "alert", "warn", "gold", "vig", "founder", "sheet", "float" }
local WORDS = { "white", "quiet", "fare", "owed", "founder", "vig", "danger1", "danger2", "warn", "bad", "good", "waiting", "link", "crossing", "coupon" }

local function round(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) / 255 end -- as the screen draws it
local function lum(c)
	local s = 0
	for i, k in ipairs({ 0.2126, 0.7152, 0.0722 }) do
		local v = round(c[i])
		s = s + k * (v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4)
	end
	return s
end
local function ratio(a, b)
	a, b = lum(a), lum(b)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end
local function over(c, a, back) return { back[1] + (c[1] - back[1]) * a, back[2] + (c[2] - back[2]) * a, back[3] + (c[3] - back[3]) * a } end

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	return w, c.W, c.W.Theme
end
local function themes(Th)
	local list = {}
	for _, id in ipairs(Th.THEME_ORDER) do list[#list + 1] = id end
	for _, id in ipairs(Th.Skins.Order()) do list[#list + 1] = id end
	return list
end
local function colour(Th, c, a)
	local r, g, b, al = Th.RGB(c, a)
	return { r, g, b }, al
end

-- the places of the glass behind words, from the pale end to the dark end: the world, the glass, the shine, the brightest spot of
-- each moving layer, the portal's light; with the shade (or without, for the control). tall: how high the glass is
local function places(Th, id, back, bare, tall)
	tall = tall or 640
	local out = {}
	local top, topA = colour(Th, Th.Look("win.top"))
	local low, lowA = colour(Th, Th.Look("win.low"))
	local gleam, gleamA = colour(Th, Th.Look("win.sheen"))
	local halo, haloA = colour(Th, Th.Look("win.halo"))
	local shade, shadeA = colour(Th, Th.Look("text.shade"))
	local skin = Th.IsLiving(id) and Th.Skins.Get(id)
	for y = 0, tall, 20 do
		for x = 0, 360, 45 do
			local fromPortal = ((x - 180) ^ 2 + (y - 160) ^ 2) ^ 0.5
			local f = y / tall
			local c = over(over(low, f, top), topA + (lowA - topA) * f, back)
			c = over(gleam, gleamA * math.max(0, 1 - (((x - 29) / 302) ^ 2 + (y / (tall * 0.322)) ^ 2) ^ 0.5), c)
			local all = { c }
			for i, l in ipairs(skin and skin.materialLayers or {}) do -- (a word can stand where a layer is thin, too)
				local s = Th.ART.layer[id .. "_" .. i].spot
				for n = #all, 1, -1 do all[#all + 1] = over(s, s[4] * l.alpha * Th.Look("win.living"), all[n]) end
			end
			for _, v in ipairs(all) do
				out[#out + 1] = over(shade, bare and 0 or shadeA, v)
				-- a page with a portal keeps its words 100 units from its middle
				if fromPortal >= 100 and fromPortal < 220 then out[#out + 1] = over(shade, bare and 0 or shadeA, over(halo, haloA * (1 - fromPortal / 220), v)) end
			end
		end
	end
	return out
end
-- only the palest and the darkest of them can be the worst for a word
local function ends(list)
	local pale, dark = list[1], list[1]
	for _, c in ipairs(list) do
		if lum(c) > lum(pale) then pale = c end
		if lum(c) < lum(dark) then dark = c end
	end
	return { pale, dark }
end

-- every pair of words and what lies behind them -> the worst ratio and its name
local function worst(Th, id, bare, tall)
	local low, name = 99, "?"
	local function check(word, on, what, rule) -- (rule: this pair's own, counted as RULE is)
		local r = ratio(word, on) * RULE / (rule or RULE)
		if r < low then low, name = r, what end
	end
	for _, state in ipairs({ "day", "dayHover", "dayPress" }) do check(colour(Th, Th.Look("primary.dayText")), colour(Th, Th.Look("primary." .. state)), "main button in a light theme, " .. state) end
	for _, s in ipairs({ "primary", "violet" }) do -- solid: nothing shows through
		for _, state in ipairs({ "fill", "hover", "press" }) do check(colour(Th, Th.Look(s .. ".text")), colour(Th, Th.Look(s .. "." .. state)), s .. " button, " .. state) end
	end
	for where, world_ in pairs({ snow = SNOW, night = NIGHT }) do
		for _, glass in ipairs(ends(places(Th, id, world_, bare, tall))) do
			local plain = over(colour(Th, Th.Look("plain.fill")), Th.Look("plain.alpha"), glass)
			local tab, tabA = colour(Th, Th.Look("tabbar.fill"))
			local grounds = { glass = glass, plain = plain, ["tab bar"] = over(tab, tabA, glass) }
			if Th.Look("plain.low") then grounds["the foot of plain"] = over(colour(Th, Th.Look("plain.low")), Th.Look("plain.alpha"), glass) end
			-- the island is dark in every theme, so the theme's own words (dark ones, in a light theme) do not read there: it has its own,
			-- and in a look where the world shows through it they read over snow
			local isle, isleA = colour(Th, Th.Look("island.fill"))
			for _, name in ipairs({ "island.text", "island.tag" }) do check(colour(Th, Th.Look(name)), over(isle, isleA, glass), name .. ", " .. where) end
			for _, k in ipairs(KINDS) do
				local on = over(colour(Th, Th.Look(k .. ".fill")), Th.Look(k .. ".alpha"), glass)
				grounds[k] = on
				check(colour(Th, Th.Look(k .. ".text")), on, k .. ".text, " .. where)
				if Th.Look(k .. ".low") then grounds["the foot of " .. k] = over(colour(Th, Th.Look(k .. ".low")), Th.Look(k .. ".alpha"), glass) end
			end
			for _, k in ipairs({ "sheet", "float" }) do grounds["plain on " .. k] = over(colour(Th, Th.Look("plain.fill")), Th.Look("plain.alpha"), grounds[k]) end
			for ground, on in pairs(grounds) do
				for _, word in ipairs(WORDS) do
					check(colour(Th, word), on, word .. " on " .. ground .. ", " .. where, RED[word] and not Th.IsLight() and RED_RULE or nil)
				end
			end
			-- (buttons stand on the page, on every card, and on the cards that lie over it)
			for _, on in ipairs({ glass, plain, grounds.raised, grounds.picked, grounds.gold, grounds.warn, grounds.alert, grounds.sheet, grounds.float, grounds["the foot of sheet"], grounds["the foot of float"] }) do
				for _, s in ipairs({ "dark", "ghost", "danger" }) do
					for _, state in ipairs({ "fill", "hover", "press" }) do
						local c, a = colour(Th, Th.Look(s .. "." .. state))
						check(colour(Th, Th.Look(s .. ".text")), over(c, a, on), s .. " button, " .. state .. ", " .. where)
					end
				end
				local c, a = colour(Th, Th.Look("off.fill"))
				check(colour(Th, Th.Look("off.text")), over(c, a, on), "a button that is off, " .. where)
			end
			for _, on in ipairs({ glass, plain, grounds["tab bar"] }) do
				local c, a = colour(Th, Th.Look("tabbar.pick"))
				check(colour(Th, "white"), over(c, a, on), "the lit tab, " .. where)
				-- (a set of choices lies in this)
				c, a = colour(Th, Th.Look("track.fill"))
				check(colour(Th, "white"), over(c, a, on), "a choice, " .. where)
			end
		end
	end
	return low, name
end

test("v3 glass: every word reads 4.5 to 1 in all 18 themes and four looks, over snow and over night", function()
	local w, W, Th = world()
	local list = themes(Th)
	eq(#list, 18, "eighteen themes")
	local seen, low, bareFails = 0, 99, 0
	local lines = {}
	for _, blind in ipairs({ false, true }) do
		W.db.colorblind = blind
		for _, look in ipairs(Th.LOOK_ORDER) do
			eq(Th.SetLook(look), look, "the look is on")
			for _, id in ipairs(list) do
				Th.ApplyTheme(id, true)
				local r, name = worst(Th, id)
				local what = ("%s, %s%s"):format(look, id, blind and ", colour-blind" or "")
				ok(r >= RULE, ("%s: %s is %.2f to 1"):format(what, name, r))
				if worst(Th, id, true) < RULE then bareFails = bareFails + 1 end
				seen, low = seen + 1, math.min(low, r)
				lines[#lines + 1] = ("%-42s glass %2d of %2d   shade %.2f   worst %.2f  %s"):format(what, Th.Look("glass"), Th.LookRange("glass").to, Th.Look("text.shade")[4], r, name)
			end
		end
	end
	eq(seen, 144, "18 themes, 4 looks, 2 kinds of eyes")
	ok(bareFails > 60, "control: without the shade the same sum finds words that do not read (" .. bareFails .. " of 144)")
	ok(low < 5.2, "control: nothing is far above the rule, so no colour was given away for nothing (" .. low .. ")")
	if os.getenv("WUBER_GLASS_TABLE") then print(table.concat(lines, "\n")) end
	T.clean(w)
end)

-- (the colours run from the glass's top to its foot and the shine grows with it, but the portal stands where it stands. The window is 600
-- to 820 high, UI.WantedHeight, and the glass has the status line and the home strip besides)
test("v3 glass: the words read as well in the lowest window there is and in the tallest", function()
	local w, _, Th = world()
	for _, look in ipairs(Th.LOOK_ORDER) do
		Th.SetLook(look)
		for _, id in ipairs(themes(Th)) do
			Th.ApplyTheme(id, true)
			for _, tall in ipairs({ 623, 864 }) do
				local r, name = worst(Th, id, false, tall)
				ok(r >= RULE, ("%s, %s, %d high: %s is %.2f to 1"):format(look, id, tall, name, r))
			end
		end
	end
	T.clean(w)
end)

test("v3 glass: at both ends of the slider the words still read, and it stops where the shade would hide the moving colours", function()
	local w, _, Th = world()
	local stops = {}
	for _, id in ipairs(themes(Th)) do
		Th.SetTheme(id)
		eq(Th.SetLookValue("glass", 0), 0, id .. ": none")
		local r, name = worst(Th, id)
		ok(r >= RULE, ("%s without glass: %s is %.2f to 1"):format(id, name, r))
		local top = Th.LookRange("glass").to
		eq(Th.SetLookValue("glass", 99), top, id .. ": the slider's end")
		eq(Th.Look("glass"), top, id .. ": and that is what is on")
		r, name = worst(Th, id)
		ok(r >= RULE, ("%s at %d: %s is %.2f to 1"):format(id, top, name, r))
		ok(Th.Look("text.shade")[4] <= 0.6, id .. ": the shade stays thin enough")
		ok(top >= 22, id .. " takes The Mix as it is, up to " .. top)
		if top < 35 then stops[#stops + 1] = id end
	end
	ok(#stops > 0 and #stops < 9, "some themes stop earlier: " .. table.concat(stops, " "))
	T.clean(w)
end)

test("v3 glass: a colour is only made as pale as it must be, and keeps its own hue on its own card", function()
	local w, _, Th = world()
	Th.SetLook("phone") -- no world behind it
	for role, was in pairs({ fare = "gold" }) do
		local r, g, b = Th.RGB(was)
		local R, G, B = Th.RGB(role)
		ok(math.abs(r - R) + math.abs(g - G) + math.abs(b - B) < 0.01, "classic, no glass: " .. role .. " is " .. was .. " itself")
	end
	Th.SetLook("mix")
	for _, id in ipairs(themes(Th)) do
		Th.ApplyTheme(id, true)
		local t = Th.Look("alert.text")
		if type(t) == "string" then t = Th.C[t] end
		ok(t[1] > t[2] + 0.35 and t[1] > t[3] + 0.2, id .. ": a danger's head is still red")
		t = Th.Look("gold.text")
		if type(t) == "string" then t = Th.C[t] end
		ok(t[1] > t[3] + 0.4, id .. ": gold is still gold")
	end
	T.clean(w)
end)

test("v3 glass: the older pages' quiet words change only once the window really is glass", function()
	local w, _, Th = world()
	local was = { Th.RGB("muted") }
	eq(Th.GlassWindow(), false, "not yet")
	Th.SetTheme("fel")
	Th.SetTheme("classic")
	eq(("%.3f %.3f"):format(Th.RGB("muted")), ("%.3f %.3f"):format(was[1], was[2]), "muted is the theme's own")
	eq(Th.GlassWindow(true), true, "the window says it is glass")
	for i = 1, 3 do eq(Th.C.muted[i], Th.C.quiet[i], "then muted is the readable one") end
	ok(Th.C.muted[1] > was[1] + 0.1, "which is brighter")
	Th.SetTheme("fel")
	for i = 1, 3 do eq(Th.C.muted[i], Th.C.quiet[i], "in every theme") end
	Th.GlassWindow(false)
	Th.SetTheme("classic")
	eq(("%.3f %.3f"):format(Th.RGB("muted")), ("%.3f %.3f"):format(was[1], was[2]), "and back")
	T.clean(w)
end)

-- (speed) the first opening does not work the colours out again (T.GlassWindow): what it is left with must be what the long way gives
test("v3 glass: a window that becomes glass has the colours a full repaint gives, in every theme and look", function()
	local w, _, Th = world()
	local function word(v) return type(v) == "table" and table.concat({ v[1], v[2], v[3], v[4] or 1 }, " ") or tostring(v) end
	local function all()
		local out = { glassK = word(Th.glassK) }
		for k, v in pairs(Th.C) do out["colour " .. k] = word(v) end
		for _, k in ipairs({ "win.top", "win.low", "text.shade", "plain.fill", "ghost.hover", "danger.text", "sheet.fill", "dark.fill", "off.solid" }) do out[k] = word(Th.Look(k)) end
		return out
	end
	local n = 0
	for id in pairs(Th.THEMES) do
		for look in pairs(Th.LOOKS) do
			Th.GlassWindow(false)
			Th.SetLook(look)
			Th.ApplyTheme(id, true)
			Th.GlassWindow(true)
			local short = all()
			Th.ApplyTheme(id, true)
			for k, v in pairs(all()) do
				n = n + 1
				if short[k] ~= v then eq(short[k], v, id .. ", " .. look .. ": " .. k) end
			end
		end
	end
	ok(n > 1000, "control: many values looked at (" .. n .. ")")
	T.clean(w)
end)
