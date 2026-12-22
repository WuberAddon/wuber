-- Cases taken out of tests/probes2/b20_settings_probes_test.lua when version 3 was split up: they look at the screens of the part "setdriving" and nothing else,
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

test("probes2 b20 Settings Window: Effects Full/Light/Off buttons work via clickOn in realm-unknown and realm-chosen states", function()
	local ctx = Lib.newWorld()
	local c, w, W = ctx.c, ctx.w, ctx.W
	c.realm = ""
	c.env.GetRealmName = function() return "" end
	c.env.GetNormalizedRealmName = function() return "" end
	c.env.UnitFullName = function() return c.name, "" end
	c.env.UnitGUID = function() return "Player-" .. "9777-00000001" end
	if W.db and W.db.chars and W.myKey and W.db.chars[W.myKey] then
		W.db.chars[W.myKey].ruleset = nil
		W.db.chars[W.myKey].rulesetChosen = nil
	end
	W.db.serverRuleset = {}
	W.db.serverRulesetChosen = {}

	local st = openSection(ctx, "window", false)
	local fxWin = st.controls.fxWindow
	local fxSound = st.controls.fx
	ok(fxWin and fxWin.buttons and #fxWin.buttons == 3, "This window Effects segmented control has Full/Light/Off buttons")
	ok(fxSound ~= nil, "Sound and effects Effects control exists")

	local Pages = type(W.Mod) == "function" and W.Mod("UI.Settings.Pages") or nil
	ok(Pages and type(Pages.SetRealmTypePickerOpen) == "function", "Pages.SetRealmTypePickerOpen exists")

	local function clickFx(idx, want, tag)
		local b = fxWin.buttons[idx]
		ok(b ~= nil, tag .. " button exists")
		c:scrollIntoView(b)
		w:advance(0.2)
		clearOfTop(c, w, st, b)
		assertTopmost(c, b, tag)
		c:clickOn(b)
		w:advance(0.2)
		eq(W.db.fx, want, tag .. " sets W.db.fx = " .. want)
		eq(fxWin.value, want, tag .. " updates fxWindow.value")
		eq(fxSound.value, want, tag .. " syncs Sound and effects control")
	end

	-- State 1: settings_realm_type_unknown (realm unknown, picker open)
	Pages.SetRealmTypePickerOpen(true)
	w:advance(0.2)
	clickFx(3, "off", "fxWindow Off (realm unknown)")
	clickFx(2, "light", "fxWindow Light (realm unknown)")
	clickFx(1, "full", "fxWindow Full (realm unknown)")

	-- State 2: settings_realm_type_chosen (realm chosen, picker closed)
	Pages.SetRealmTypePickerOpen(false)
	if type(W.SetRuleset) == "function" then W.SetRuleset("US-RPPvP") end
	if type(W.UI.UpdateSettings) == "function" then W.UI.UpdateSettings() end
	w:advance(0.2)
	clickFx(2, "light", "fxWindow Light (realm chosen)")
	clickFx(3, "off", "fxWindow Off (realm chosen)")
	clickFx(1, "full", "fxWindow Full (realm chosen)")

	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
