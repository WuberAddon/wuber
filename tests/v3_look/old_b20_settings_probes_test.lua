-- Cases taken out of tests/probes2/b20_settings_probes_test.lua when version 3 was split up: they look at the screens of the part "look" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function assertTopmost(c, region, label)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local taker = c:frameAt(r.l + r.w / 2, r.b + r.h / 2)
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

-- After scrollIntoView the row's centre is inside the scroll area, but it can stop under the window's top strip (the
-- header the window is dragged by). Then the player turns the wheel one notch more, back up (as Panel's OnMouseWheel: 70).
local function clearOfTop(c, w, st, region)
	for _ = 1, 4 do
		local r = H.rect(region)
		local taker = r and c:frameAt(r.l + r.w / 2, r.b + r.h / 2)
		if taker == region or Lib.isUnder(taker, region) then return end
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (st.scrollTarget or 0) - 70))
		w:advance(0.3)
	end
end

local function openSection(ctx, sec, adv)
	local W = ctx.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	if not W.UI.IsShown() then
		W.UI.Toggle(true)
		W.UI.EndSplash()
		ctx.w:advance(0.5)
	end
	W.UI.OpenSettings(sec)
	ctx.w:advance(0.6)
	return W.UI.settings
end

test("probes2 b20 Settings Window: living themes controls (colorblind, particleIntensity, themeTestBtn)", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "window", false)
	local cb = st.controls.colorblind
	local pi = st.controls.particleIntensity
	local tb = st.controls.themeTestBtn
	ok(cb ~= nil, "colorblind control exists")
	ok(pi ~= nil, "particleIntensity control exists")
	ok(tb ~= nil, "themeTestBtn control exists")

	c:scrollIntoView(cb)
	w:advance(0.2)
	clearOfTop(c, w, st, cb)
	assertTopmost(c, cb, "Colourblind-safe palette switch")
	c:clickOn(cb)
	w:advance(0.3)
	eq(W.db.colorblind, true, "colorblind toggled on")
	c:clickOn(cb)
	w:advance(0.3)
	eq(W.db.colorblind, false, "colorblind toggled back off")

	-- (the walk of tests/buttons/ clicks one control of an id: "Off" and "Medium" of this file are the effects' and the window size's too)
	for _, v in ipairs({ { 1, "off" }, { 3, "medium" } }) do
		local seg = pi and pi.buttons and pi.buttons[v[1]]
		ok(seg ~= nil, "particle intensity's segment " .. v[2])
		c:scrollIntoView(seg)
		w:advance(0.2)
		clearOfTop(c, w, st, seg)
		assertTopmost(c, seg, "Particle intensity " .. v[2])
		c:clickOn(seg)
		w:advance(0.3)
		eq(W.db.particleIntensity, v[2], "the click saves " .. v[2])
	end

	if tb and W.UI and W.UI.ThemePicker then
		c:scrollIntoView(tb)
		w:advance(0.2)
		clearOfTop(c, w, st, tb)
		assertTopmost(c, tb, "Test living effects button")
		c:clickOn(tb)
		w:advance(0.3)
		eq(W.UI.ThemePicker.IsTesting(), true, "themeTestBtn started 20s showcase")
		W.UI.ThemePicker.StopTest()
		eq(W.UI.ThemePicker.IsTesting(), false, "showcase stopped cleanly")
	end
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
