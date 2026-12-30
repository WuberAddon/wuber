-- Quick setup (UI.QuickSetup): the look, the theme, a living skin and how much moves, one short step after the other.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function player()
	local w = T.newWorld()
	local c = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	eq(c.W.UI.QuickSetup.Open(), true)
	w:advance(1)
	return w, c, c.env.WuberQuickSetupFrame, c.W.Theme
end
local function click(w, c, b) c:clickOn(b) w:advance(0.6) end

test("quick setup: four steps, each choice shows at once, and the last button keeps it", function()
	local w, c, f, Th = player()
	eq(f.title:GetText(), "Choose your look") eq(f.backBtn:IsShown(), false) eq(f.doneBtn.label:GetText(), "Next")
	click(w, c, f.steps.looks.byId.slab) eq(Th.LookId(), "slab")
	local foot = f.doneBtn:GetBottom()
	click(w, c, f.doneBtn) eq(f.title:GetText(), "Theme") eq(f.doneBtn:GetBottom(), foot, "the button stays under the mouse")
	click(w, c, f.steps.theme.byId.ocean) eq(c.W.db.theme, "ocean")
	click(w, c, f.doneBtn) eq(f.title:GetText(), "Moving looks") eq(#f.skinButtons, 9)
	eq(f.plainBtn.label:GetText(), "Ocean", "no skin is the first choice") eq(f.plainBtn.ring.parts.TL:IsShown(), true, "and it is the picked one")
	click(w, c, f.steps.skins.byId.frost) eq(c.W.db.theme, "frost") eq(f.plainBtn.ring.parts.TL:IsShown(), false)
	click(w, c, f.plainBtn) eq(c.W.db.theme, "ocean", "back to no skin") eq(f.plainBtn.on, true)
	click(w, c, f.steps.skins.byId.frost) eq(c.W.db.theme, "frost")
	click(w, c, f.doneBtn) eq(f.title:GetText(), "Movement") eq(f.doneBtn.label:GetText(), "Looks good")
	click(w, c, f.motionButtons[2]) eq(c.W.db.particleIntensity, "low") eq(c.W.db.reduceMotion, false)
	click(w, c, f.cbBtn) eq(c.W.db.colorblind, true)
	click(w, c, f.backBtn) eq(f.title:GetText(), "Moving looks")
	click(w, c, f.doneBtn)
	eq(c.W.db.quickSetupDone, nil, "not before the end")
	click(w, c, f.doneBtn) eq(f:IsShown(), false) eq(c.W.db.quickSetupDone, true) eq(Th.LookId(), "slab")
	T.clean(w)
end)

test("quick setup: Skip and the close button keep what is on, a fight closes it, and it begins at its first step again", function()
	local w, c, f = player()
	click(w, c, f.doneBtn)
	click(w, c, f.skipBtn) eq(f:IsShown(), false) eq(c.W.db.quickSetupDone, true) eq(c.W.Theme.LookId(), "mix")
	c.W.UI.QuickSetup.Open() w:advance(0.5) eq(f.title:GetText(), "Choose your look")
	click(w, c, f.closeBtn) eq(f:IsShown(), false)
	c.W.UI.QuickSetup.Open("motion") eq(f.title:GetText(), "Movement", "a step by its name")
	c:fire("PLAYER_REGEN_DISABLED") eq(f:IsShown(), false)
	T.clean(w)
end)

test("quick setup: it begins with the looks, also before the window was ever opened", function()
	local w = T.newWorld()
	local c = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	eq(c.W.Theme.GlassWindow(), false, "no window yet")
	c.W.UI.QuickSetup.Open()
	w:advance(0.5)
	local f = c.env.WuberQuickSetupFrame
	eq(f.title:GetText(), "Choose your look")
	click(w, c, f.steps.looks.byId.glass)
	c.W.UI.QuickSetup.Close()
	c.W.UI.Toggle(true)
	w:advance(3)
	eq(c.W.Theme.LookId(), "glass") eq(c.W.Theme.Look("island"), c.W.Theme.LOOKS.glass.island, "the window comes in it")
	T.clean(w)
end)

test("quick setup: everything stands inside the card, in every language", function()
	for _, code in ipairs({ "enUS", "deDE", "frFR", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local c = T.rider(w, T.BEA, { class = "WARRIOR", locale = code })
		T.settle(w)
		for _, step in ipairs({ "looks", "theme", "skins", "motion" }) do
			c.W.UI.QuickSetup.Open(step)
			w:advance(0.5)
			local f = c.env.WuberQuickSetupFrame
			local at = code .. " " .. step
			ok(f.backBtn:GetLeft() >= f.skipBtn:GetRight() + 4 or not f.backBtn:IsShown(), at .. ": the buttons stand side by side")
			ok(f.skipBtn:GetLeft() >= f:GetLeft() + 12 and f.doneBtn:GetRight() <= f:GetRight() - 12, at .. ": inside")
			local box = f.steps[step]
			if box then ok(box:GetTop() - (box.cells and box:GetHeight() or 0) >= f.doneBtn:GetTop() + 8, at .. ": the choices end over the buttons") end
		end
		T.clean(w)
	end
end)

test("quick setup: with a living skin on from before, no skin is Classic", function()
	local w, c, f, Th = player()
	Th.SetTheme("frost")
	c.W.UI.QuickSetup.Open("skins") w:advance(0.5)
	eq(f.plainBtn.on, false) eq(f.plainBtn.label:GetText(), "Classic")
	click(w, c, f.plainBtn) eq(c.W.db.theme, "classic") eq(f.plainBtn.on, true)
	T.clean(w)
end)

test("quick setup: nothing behind the card can be read through it, in every look and theme, at the most see-through Glass", function()
	local w, c, f, Th = player()
	for _, look in ipairs(Th.LOOK_ORDER) do
		for _, theme in ipairs({ "classic", "daylight", "fel", "parchment", "frost", "daylight_deluxe" }) do
			Th.SetTheme(theme) Th.SetLook(look)
			Th.SetLookValue("glass", 100)
			c.W.UI.QuickSetup.Open("looks") w:advance(0.3)
			local at, back = look .. " " .. theme, f.card.bg -- (its own fill, over its shadow: a second one behind showed that through)
			eq(back.host, f.card) eq(f.card:GetWidth(), f:GetWidth()) eq(f.card:GetHeight(), f:GetHeight())
			for k, t in pairs(back.parts) do
				local g = T.H.state[t].gradient
				local a = g and math.min(g[2].a, g[3].a) or select(4, t:GetVertexColor()) or 1
				ok(t:IsVisible() and a == 1 and t:GetAlpha() == 1, at .. ": the part " .. k .. " of the card is solid")
			end
			local g, r, gr, b = T.H.state[back.parts.TL].gradient, Th.RGB(Th.Look("float.fill"))
			local is = g and { g[3].r, g[3].g, g[3].b } or { back.parts.TL:GetVertexColor() }
			ok(math.abs(is[1] - r) + math.abs(is[2] - gr) + math.abs(is[3] - b) < 0.02, at .. ": in the look's own colour")
			ok(next(back.parts) ~= nil, at)
		end
	end
	T.clean(w)
end)

test("quick setup: the words stand in the middle of their row, and the dots as far from the buttons as from the choices", function()
	local w, c, f, Th = player()
	c.W.UI.QuickSetup.Open("motion")
	w:advance(0.5)
	local b = f.motionButtons[1]
	local over = b:GetTop() - b.label:GetTop()
	local under = b.sub:GetTop() - b:GetBottom() - Th.DrawnSize("sub")
	ok(math.abs(over - under) <= 3, ("%.1f over the name, %.1f under its line"):format(over, under))
	c.W.UI.QuickSetup.Open("looks")
	w:advance(0.5)
	local dot, box = f.dots[1], f.steps.looks
	local low, high = dot:GetBottom() - f.doneBtn:GetTop(), box:GetBottom() - dot:GetTop()
	ok(low >= 8 and math.abs(low - high) <= 2, ("%.1f under the dots, %.1f over them"):format(low, high))
	T.clean(w)
end)
