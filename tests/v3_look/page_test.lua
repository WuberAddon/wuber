-- Settings > This window (UI.Settings.ThemePicker): what the page offers, what a click saves, Undo and Reset, and that the small
-- pictures show each look as it really is.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local function player(before, shown, locale)
	local w = T.newWorld()
	local c = T.rider(w, T.BEA, { class = "WARRIOR", locale = locale })
	T.settle(w)
	c.W.db.coach = true
	if before then before(c.W) end
	if shown ~= false then
		c.W.UI.Toggle(true)
		w:advance(3)
		c.W.UI.OpenSettings("window")
		w:advance(1)
	end
	local Mod = c.W.Mod("UI.Settings.ThemePicker")
	return w, c, Mod, c.W.UI.settings, shown ~= false and c.W.Mod("UI.Settings.Rows").Shown("window", Mod) or nil
end
local function rowsOf(data)
	local out = {}
	for _, g in ipairs(data.groups) do
		for _, r in ipairs(g.rows) do
			ok(out[r.id] == nil, "one row called " .. r.id)
			out[r.id] = r
		end
	end
	return out
end
local function click(w, c, b)
	c:scrollIntoView(b)
	c:clickOn(b)
	w:advance(0.6)
end

test("look data: a new player's page, and that of a player who comes from 2.9 with settings of their own", function()
	local w, c, Mod = player()
	local rows = rowsOf(Mod.Data("window"))
	eq(rows.looks.value, "mix") eq(#rows.looks.choices, 4, "four looks") eq(rows.theme.value, "classic") eq(#rows.theme.choices, 9) eq(#rows.skins.choices, 9)
	eq(rows.sizeChoice.value, "fit") eq(rows.winHeight.value, "normal") eq(rows.advanced.on, c.W.db.advanced == true)
	for _, id in ipairs({ "fxWindow", "themeTestBtn", "scale" }) do eq(rows[id], nil, id .. ": (3.0.0) no row of its own") end
	eq(rows.particleIntensity.hidden, true, "nobody has to choose how many particles")
	eq(rows.winHeight.adv and rows.streamMark.adv, true, "Advanced settings")
	c.W.SetAdvanced(false)
	rows = rowsOf(Mod.Data("window"))
	eq(rows.winHeight.waits and rows.streamMark.waits, true, "the tall window and the mark for streamers: Advanced mode")
	eq(rowsOf(Mod.Data("windowAdv")).foldWide.value, "auto")
	for _, id in ipairs({ "frame", "corner", "portal", "island", "clock", "places", "saveLook", "mixReset", "dropLook" }) do eq(rows[id].hidden, true, id .. " waits until it is asked for") end
	T.clean(w)
	w, c, Mod = player(function(W)
		local d = W.db
		d.theme, d.fx, d.colorblind, d.particleIntensity, d.scale, d.winHeight, d.streamHide, d.fold = "ocean", "light", true, "low", 1.1, "tall", true, { v = 1, pages = {}, narrow = true }
		W.Theme.ApplyTheme("ocean", true)
	end)
	c.W.SetAdvanced(false)
	rows = rowsOf(Mod.Data("window"))
	eq(rows.theme.value, "ocean") eq(rows.particleIntensity.hidden, false, "whoever chose keeps the choice") eq(rows.winHeight.waits, nil, "and a tall window its row") eq(rows.colorblind.on, true) eq(rows.particleIntensity.value, "low")
	eq(rows.winHeight.value, "tall") eq(rows.streamHide.on, true)
	eq(rowsOf(Mod.Data("windowAdv")).foldWide.value, "narrow")
	local d = c.W.db
	eq(d.theme, "ocean") eq(d.fx, "light", "looking at the page changes no saved word") eq(d.looks, nil, "and saves no look")
	T.clean(w)
end)

test("look acts: each choice saves what it always saved", function()
	local w, c, Mod = player()
	local d, UI = c.W.db, c.W.UI
	local function set(id, v, on) eq(UI.Act(Mod, "set", { id = id, value = v, on = on }), true, id) end
	set("theme", "fel") eq(d.theme, "fel")
	set("skins", "frost") eq(d.theme, "frost")
	set("particleIntensity", "high") eq(d.particleIntensity, "high")
	set("colorblind", nil, true) eq(d.colorblind, true)
	set("winHeight", "tall") eq(d.winHeight, "tall")
	set("sizeChoice", "small") eq(d.scale, UI.SIZES.small)
	set("streamMark", nil, true) eq(d.streamMark, true)
	set("showEnglish", nil, true) eq(d.showEnglish, true)
	set("showEnglish", nil, false) eq(d.showEnglish, nil)
	set("foldWide", "narrow") eq(d.fold.narrow, true)
	T.clean(w)
end)

test("look: a click puts a look on at once, Undo and Reset are one click, and every part of a look can be changed", function()
	local w, c, Mod, st, p = player()
	local Th = c.W.Theme
	local looks = st.controls.looks
	eq(#looks.buttons, 4)
	eq(looks.byId.mix.ring.parts.TL:IsShown(), true, "the one that is on has the ring")
	click(w, c, looks.byId.phone)
	eq(Th.LookId(), "phone") eq(Th.Look("frame"), 9, "the window has its frame at once") eq(p.rows.looks.titleText, "Phone")
	eq(looks.byId.phone.ring.parts.TL:IsShown(), true) eq(looks.byId.mix.ring.parts.TL:IsShown(), false)
	click(w, c, st.controls.undo_looks)
	eq(Th.LookId(), "mix", "Undo") eq(p.rows.looks.extra:IsShown(), false, "nothing more to undo")
	-- the same for a theme and for a living skin
	for _, one in ipairs({ { "theme", "ocean" }, { "skins", "frost" } }) do
		click(w, c, st.controls[one[1]].byId[one[2]]) eq(Th.ThemeId(), one[2]) eq(c.W.db.theme, one[2], "saved")
		click(w, c, st.controls["undo_" .. one[1]]) eq(Th.ThemeId(), "classic", "Undo beside " .. one[1])
	end
	-- mix and match
	click(w, c, st.controls.mix)
	for _, id in ipairs({ "frame", "corner", "portal", "island", "clock", "places" }) do ok(p.rows[id]:IsShown(), id .. " shows") end
	st.controls.frame:SetValue(1) w:advance(0.6)
	eq(Th.Look("frame"), 0) eq(Th.LookInfo().own, true, "the player's own copy") eq(p.rows.looks.titleText, "My look")
	st.controls.corner:SetValue(1) w:advance(0.6) eq(Th.Look("corner"), 6)
	st.controls.portal:SetValue(20) w:advance(0.6) eq(Th.Look("portal"), 20)
	click(w, c, st.controls.island.buttons[3]) eq(Th.Look("island"), "off")
	click(w, c, st.controls.clock) eq(Th.Look("clock"), false)
	click(w, c, st.controls.places.buttons[2]) eq(Th.Look("places"), "cards")
	eq(Th.LOOKS.mix.frame, 5, "the built-in look is as it was")
	click(w, c, st.controls.undo_mixReset) eq(Th.Look("places"), "list", "one step back") eq(Th.Look("clock"), false, "and only one")
	click(w, c, st.controls.mixReset) eq(Th.LookId(), "mix", "Reset: the built-in look")
	eq(p.items.mixReset.off, "No changes to save", "nothing more to reset: the button is grey and says why")
	click(w, c, st.controls.mixReset) eq(Th.LookId(), "mix") eq(p.rows.mixReset.extra:IsShown(), true, "a second click takes no step away")
	click(w, c, st.controls.undo_mixReset)
	eq(Th.Look("frame"), 0, "Undo of a Reset") eq(Th.Look("corner"), 6) eq(Th.Look("portal"), 20) eq(Th.Look("island"), "off")
	T.clean(w)
end)

test("look: a look is kept under a name, worn again, removed, and each of these can be undone", function()
	local w, c, Mod, st, p = player()
	local Th = c.W.Theme
	click(w, c, st.controls.mix)
	p:Do("corner", "value", 1)
	local part = p.rows.saveLook.part
	click(w, c, part.save)
	eq(Th.LookInfo().title, nil, "no name, nothing is kept") eq(p.rows.saveLook.subText, "Type something first.")
	part.field:SetText("Night bus")
	click(w, c, part.save)
	local id = Th.LookId()
	eq(Th.LookInfo().title, "Night bus") eq(p.rows.looks.titleText, "Night bus") eq(#st.controls.looks.buttons >= 5, true, "it stands beside the four")
	click(w, c, st.controls.looks.byId.glass) eq(Th.LookId(), "glass")
	click(w, c, st.controls.looks.byId[id]) eq(Th.LookId(), id) eq(Th.Look("corner"), 6)
	click(w, c, st.controls.dropLook) eq(Th.LookId(), "mix") eq(Th.LookInfo(id), nil)
	click(w, c, st.controls.undo_mixReset) eq(Th.LookInfo().title, "Night bus", "back again") eq(Th.Look("corner"), 6)
	-- a new save can be undone: the copy is there again, without its name
	p:Do("looks", "value", "slab")
	p:Do("portal", "value", 5)
	p:Do("saveLook", "value", "Slate") eq(Th.LookInfo().title, "Slate")
	c.W.UI.Act(Mod, "undo", {}) eq(Th.LookInfo().title, nil) eq(Th.Look("portal"), 5) eq(Th.LookInfo().of, "slab")
	T.clean(w)
end)

test("look: another character's unnamed look is not in the list, and a theme keeps its place in it", function()
	local w, c, Mod = player(function(W)
		W.db.looks = { own = { own1 = { of = "phone", set = { corner = 6 }, n = 1 }, own2 = { of = "glass", title = "Fog", set = { portal = 0 }, n = 2 } }, pick = { ["Other-Realm"] = "own1" }, last = 2 }
		W.Theme.DropLook("none") -- (reads what is saved again)
		W.Theme.SaveLook("") -- (no name: nothing)
	end)
	local Th = c.W.Theme
	Th.SetLookValue("portal", 10) -- (the first own look of this character reads them all)
	local names = {}
	for i, ch in ipairs(Mod.LookChoices().choices) do names[i] = ch.label end
	eq(table.concat(names, ","), "The Mix,Phone,Glass,One Piece,Fog,My look")
	T.clean(w)
end)

-- The table answers only for the look that is on, so the pictures work the others out themselves: held against the table here.
test("look pictures: each look's colours and measures are the real ones, dark, light and living", function()
	local w, c, Mod = player(nil, false)
	local Th = c.W.Theme
	local function near(got, want, what, room)
		want = { Th.RGB(want) }
		for i = 1, 3 do ok(math.abs(got[i] - want[i]) <= room, ("%s: %.3f, really %.3f (%d)"):format(what, got[i], want[i], i)) end
	end
	for _, theme in ipairs({ "classic", "daylight", "ember", "frost", "daylight_deluxe" }) do
		local seen = {}
		Th.SetTheme(theme)
		Th.SetLook("mix")
		for _, id in ipairs({ "phone", "glass", "slab" }) do seen[id] = Mod.Sample(id) end
		Th.SetLook("slab")
		seen.mix = Mod.Sample("mix")
		Th.SetTheme(theme == "classic" and "fel" or "classic")
		local far = Mod.Sample("slab", theme)
		Th.SetTheme(theme)
		for i = 1, 3 do ok(math.abs(far.top[i] - Mod.Sample("slab").top[i]) < 0.004, theme .. ": the same seen from another theme") end
		for id, s in pairs(seen) do
			Th.SetLook(id)
			local at = theme .. "/" .. id .. " "
			near(s.top, "white", "", 1) -- (three numbers)
			near(s.top, Th.Look("win.top"), at .. "glass", 0.004)
			near(s.isle, Th.Look("island.fill"), at .. "island", 0.004)
			near(s.button, Th.Look("primary.fill"), at .. "button", 0.004)
			near(s.card, Th.Look("plain.fill"), at .. "card", 0.16) -- (a card is dimmed on the real glass as far as its words need it)
			eq(s.card[4], Th.Look("plain.alpha"), at .. "card, how solid") eq(s.frame, Th.Look("frame")) eq(s.cardRadius, Th.Look("plain.radius"))
			eq(s.line ~= nil, Th.Look("plain.border") ~= false, at .. "card's edge") eq(s.island, Th.Look("island")) eq(s.places, Th.Look("places"))
		end
	end
	T.clean(w)
end)

test("look: the Glass slider ends where the theme's words would stop reading, with each theme its own", function()
	local w, c, _, st, p = player()
	local Th = c.W.Theme
	for _, theme in ipairs({ "classic", "parchment", "molten" }) do
		Th.SetTheme(theme)
		w:advance(0.5)
		local _, top = st.controls.glass:GetMinMaxValues()
		eq(top, Th.LookRange("glass").to, theme)
		ok(p.rows.glass:IsShown(), "it always stands in the glass window")
	end
	st.controls.glass:SetValue(3)
	w:advance(1)
	eq(Th.Look("glass"), 3)
	T.clean(w)
end)

test("look: every strip, slider and picture lies inside its card, folded and unfolded, in the longest languages", function()
	for _, code in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, c, _, st, p = player(function(W) W.SetAdvanced(true) end, true, code)
		p:Do("mix")
		for _, wide in ipairs({ false, true }) do
			c.wide = wide
			c.W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
			c.W.UI.Fold.Apply()
			w:advance(1)
			local at = code .. (wide and " wide " or " folded ")
			for id, r in pairs(p.rows) do
				local l, rt = r.group:GetLeft(), r.group:GetRight()
				for _, part in ipairs(r.parts) do
					if r:IsShown() and part:IsShown() and part:GetLeft() then
						ok(part:GetLeft() >= l + 12 - 0.1 and part:GetRight() <= rt - 12 + 0.1, ("%s%s: %.1f to %.1f in %.1f to %.1f"):format(at, id, part:GetLeft(), part:GetRight(), l, rt))
					end
				end
			end
			eq(st.rest.baseH, p.height, at .. "the page is as tall as its rows")
		end
		T.clean(w)
	end
end)

test("look: a row that opens pushes what stands under the page down, and lets it up again", function()
	local w, c, Mod, st, p = player(function(W) W.SetAdvanced(true) end)
	local under = c.W.Mod("UI.Settings.Rows").Shown("windowAdv", Mod).rows.foldWide.group
	local function gap() return p.rows.realmTypeBtn.group:GetBottom() - under:GetTop() end
	local rest, top = gap(), st.frameTop[under:GetParent()]
	ok(rest >= 0, "one under the other")
	click(w, c, st.controls.realmTypeBtn)
	ok(p.rows.realmTypeBtn.part:IsShown(), "the realm types are open") ok(gap() >= rest - 0.1, "Wide pages stands under them")
	click(w, c, st.controls.mix)
	ok(st.frameTop[under:GetParent()] > top + 300 and gap() >= rest - 0.1, "and under a page with the mixer open")
	click(w, c, st.controls.mix) click(w, c, st.controls.realmTypeBtn)
	eq(st.frameTop[under:GetParent()], top, "as before")
	T.clean(w)
end)

test("look pictures: every part of a picture lies inside its glass", function()
	local w, c, _, st = player()
	for _, list in ipairs({ st.controls.looks, st.controls.theme, st.controls.skins }) do
		for id, b in pairs(list.byId) do
			local g, m = b.pic.glass, b.pic.main
			ok(m:GetBottom() >= g:GetBottom() and m:GetTop() <= g:GetTop() and m:GetLeft() >= g:GetLeft() and m:GetRight() <= g:GetRight(),
				("%s: the button %.1f to %.1f, the glass %.1f to %.1f"):format(id, m:GetBottom(), m:GetTop(), g:GetBottom(), g:GetTop()))
			ok(b.pic.cards[1]:GetBottom() > m:GetTop() - 0.5, id .. ": the cards end over the button")
		end
	end
	T.clean(w)
end)

test("look: a living skin's picture answers a press, moves only while it is seen, and keeps still when nothing may move", function()
	local w, c, _, st = player()
	local b = st.controls.skins.byId.frost
	c:scrollIntoView(b)
	local function strength() local _, part = next(b.bg.parts) return select(4, part:GetVertexColor()) end
	local rest = strength()
	b:GetScript("OnMouseDown")(b, "LeftButton")
	ok(strength() > rest + 0.1, "the press shows") b:GetScript("OnMouseUp")(b, "LeftButton")
	local host = c.W.UI.ThemePicker.PreviewHost()
	local function drives()
		local n = 0
		for _, f in ipairs(S[host].children) do if S[f].otype == "Frame" and S[f].scripts and S[f].scripts.OnUpdate then n = n + 1 end end
		return n
	end
	-- how often the pictures are drawn in a second
	local draws = 0
	local glow = b.pic.halo
	local raw = glow.SetAlpha
	glow.SetAlpha = function(...) draws = draws + 1 return raw(...) end
	local function drawn() draws = 0 w:advance(1) return draws end
	w:advance(1) eq(drives(), 1, "one clock for all nine") ok(drawn() > 5, "they move")
	c.W.UI.OpenSettings("sound") w:advance(1) eq(drawn(), 0, "not while another page is read")
	c.W.UI.OpenSettings("window") w:advance(1) c:scrollIntoView(b) ok(drawn() > 5, "and again")
	c.W.db.reduceMotion = true c.W.Fire("SETTINGS", "reduceMotion") w:advance(1) eq(drives(), 0, "Reduce motion")
	T.clean(w)
end)

test("look: what the page unfolded is closed again, and Undo forgotten, when it is opened next", function()
	local w, c, _, _, p = player()
	p:Do("mix") p:Do("theme", "value", "rose")
	ok(p.rows.frame:IsShown() and p.rows.theme.extra:IsShown())
	c.W.UI.OpenSettings("sound") w:advance(1)
	c.W.UI.OpenSettings("window") w:advance(1)
	eq(p.rows.frame:IsShown(), false) eq(p.rows.theme.extra:IsShown(), false) eq(c.W.db.theme, "rose", "what was picked stays")
	T.clean(w)
end)

test("look tiles: a moving picture's light stays on its straight edges, nothing lies in the round button, and a line is as tall as its own names", function()
	local w, c, _, st = player()
	local list, T3 = st.controls.skins, c.W.Theme
	c:scrollIntoView(list.byId.frost)
	w:advance(0.5)
	local light
	for id, b in pairs(list.byId) do
		local n = 0
		for _, r in ipairs({ b.pic.main:GetRegions() }) do
			if r:GetObjectType() == "Texture" and S[r].texture == "color" then n = n + 1 end
		end
		for _, r in ipairs({ b.pic.edge:GetRegions() }) do
			if id == "molten" and type(S[r].texture) == "string" and S[r].texture:find("border_runner", 1, true) then light = r end
		end
		eq(n, 0, id .. ": no square strip in the gold button")
	end
	ok(light, "the light is there")
	local pic, seen = list.byId.molten.pic, 0
	for _ = 1, 120 do
		w:advance(0.05)
		if light:GetAlpha() > 0.05 then
			seen = seen + 1
			ok(light:GetLeft() >= pic:GetLeft() + pic.round - 0.5 and light:GetRight() <= pic:GetRight() - pic.round + 0.5, "never past a corner")
			ok(light:GetTop() <= pic:GetTop() + 3 and light:GetBottom() >= pic:GetBottom() - 3, "on the edge")
		end
	end
	ok(seen > 40, "it is seen")
	ok(pic.edge:GetFrameLevel() > pic.main:GetFrameLevel(), "the frame of a picture lies over its glass and what is on it, so it is seen on all sides")
	-- all tiles have the same air round their picture, in whole pixels
	local k = T3.PixelScale(list.byId.frost)
	for _, at in ipairs({ "theme", "skins" }) do
		for id, b in pairs(st.controls[at].byId) do
			local x = (b.pic:GetLeft() - st.controls[at].buttons[1].pic:GetLeft()) * k
			ok(math.abs(x - math.floor(x + 0.5)) < 0.02, id .. ": whole pixels from the first one, not " .. x)
			ok(math.abs((b.pic:GetLeft() - b:GetLeft()) - (b:GetRight() - b.pic:GetRight())) < 0.02, id .. ": in the middle")
		end
	end
	local high = {}
	for _, b in ipairs(list.buttons) do high[#high + 1] = b:GetHeight() end
	ok(high[1] == high[2] and high[2] == high[3], "a line has one height")
	local least, most = math.min(unpack(high)), math.max(unpack(high))
	ok(least < most, "only the line with the long name has two lines of words")
	T.clean(w)
end)

test("look: the four sizes stand on one line, and the cards of the page have the same air between them, over the ends of its parts too", function()
	local w, c, _, st = player(function(W) W.db.advanced = true end)
	ok(st.controls.sizeChoice:GetHeight() < 40, "one line, not " .. st.controls.sizeChoice:GetHeight())
	local Rows, cards = c.W.Mod("UI.Settings.Rows"), {}
	for _, arg in ipairs({ "window", "windowAdv", "check" }) do
		local p = Rows.Shown(arg, c.W.Mod("UI.Settings.ThemePicker")) or Rows.Shown(arg)
		for _, box in ipairs(p and p.frame:IsVisible() and p.order or {}) do
			if box:IsShown() then cards[#cards + 1] = { top = (box.head and box.head:IsShown() and box.head or box):GetTop(), bottom = box:GetBottom(), id = arg } end
		end
	end
	table.sort(cards, function(a, b) return a.top > b.top end)
	ok(#cards > 5, "the cards are found: " .. #cards)
	for i = 2, #cards do
		local air = cards[i - 1].bottom - cards[i].top
		ok(math.abs(air - 24) < 1.1, ("card %d (%s): %.1f of air, not 24"):format(i, cards[i].id, air))
	end
	T.clean(w)
end)

test("look: the showcase of the effects has a real close mark and a real button, and nothing on it stands outside its card", function()
	local w = T.newWorld()
	local c = T.rider(w)
	T.settle(w)
	c.W.UI.ThemePicker.RunTest() w:advance(1)
	local f = c.env.WuberThemeTestFrame
	ok(f and f:IsVisible(), "it runs")
	for _, s in ipairs(c:visibleTexts()) do ok(s ~= "X", "a mark, not the letter X") end
	ok(f.cta.fill and f.cta.label, "the button is a button of the window, with a word on it")
	ok(not f.tabBar and not f.shimmer, "no line under tabs that are not there")
	for _, one in ipairs({ f.stageBox, f.slideCard, f.cta, f.progBg, f.progFill }) do
		ok(one:GetLeft() >= f:GetLeft() + 15 and one:GetRight() <= f:GetRight() - 15, "inside the card's sides")
	end
	ok(f.progBg:GetTop() < f.stageBox:GetBottom() - 8, "air under the stage")
	c.W.UI.ThemePicker.StopTest()
	T.clean(w)
end)
