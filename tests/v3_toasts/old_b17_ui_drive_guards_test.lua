-- Cases taken out of tests/mutation/b17_ui_drive_guards_test.lua when version 3 was split up: they look at the screens of the part "toasts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	opts = opts or {}
	local c = w:addClient(opts.name or "Ana Smith", {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "WARLOCK",
		faction = opts.faction or "Horde",
		saved = opts.saved,
	})
	w:advance(2)
	return w, c, c.W, c.W.Drive, c.W.UI
end

---------------------------------------------------------------------------
-- UI.Minimap
---------------------------------------------------------------------------

-- guards Wuber/UI/Minimap.lua:89 (cmp ==->~=: placeMinimap does not move button in combat lockdown)
test("mutation b17 minimap placeMinimap does not move button during combat lockdown", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.Minimap")
	local b = c.env.WuberMinimapButton
	ok(b ~= nil, "minimap button exists")
	W.db.minimapAngle = 215
	Mod.placeMinimap(b)
	local _, _, _, x0, y0 = b:GetPoint(1)
	W.db.minimapAngle = 45
	local origCombat = c.env.InCombatLockdown
	c.env.InCombatLockdown = function() return true end
	Mod.placeMinimap(b)
	c.env.InCombatLockdown = origCombat
	local _, _, _, x1, y1 = b:GetPoint(1)
	eq(x1, x0, "x unchanged in combat")
	eq(y1, y0, "y unchanged in combat")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:88 (cmp ~=->==: placeMinimap leaves button alone when reparented by collector)
test("mutation b17 minimap placeMinimap leaves reparented button untouched", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.Minimap")
	local b = c.env.WuberMinimapButton
	local collector = c.env.CreateFrame("Frame", "FakeMinimapCollector", c.env.UIParent)
	b:SetParent(collector)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", collector, "TOPLEFT", 12, -14)
	W.db.minimapAngle = 90
	Mod.placeMinimap(b)
	local p, rel, _, x, y = b:GetPoint(1)
	eq(p, "TOPLEFT", "point kept")
	eq(rel, collector, "parent anchor kept")
	eq(x, 12, "x kept")
	eq(y, -14, "y kept")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:101 (cmp ~=->==: MayPause respects Driver.CanPause)
test("mutation b17 minimap MayPause respects Driver CanPause", function()
	local w, c, W, _, UI = setupClient()
	W.Driver = W.Driver or {}
	local orig = W.Driver.CanPause
	W.Driver.CanPause = function() return false end
	eq(UI.MayPause(), false, "MayPause is false when CanPause returns false")
	W.Driver.CanPause = function() return true end
	eq(UI.MayPause(), true, "MayPause is true when CanPause returns true")
	W.Driver.CanPause = orig
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:132 (cmp ==->~=: left-click toggles window rather than opening drive tab)
test("mutation b17 minimap left click toggles main window", function()
	local w, c, W, _, UI = setupClient()
	local b = c.env.WuberMinimapButton
	eq(UI.IsShown(), false, "window starts hidden")
	c:clickOn(b)
	eq(UI.IsShown(), true, "left-click opens main window")
	c:clickOn(b)
	w:advance(1)
	eq(UI.IsShown(), false, "second left-click closes main window")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:204 (cmp ~=->==: FlashMinimap updates pulse colour when colour changes)
test("mutation b17 minimap FlashMinimap switches pulse colour from magenta to gold", function()
	local w, c, W, _, UI = setupClient()
	local b = c.env.WuberMinimapButton
	UI.FlashMinimap(true, "magenta")
	eq(b.pulseColour, "magenta", "pulse starts magenta")
	UI.FlashMinimap(true, "gold")
	eq(b.pulseColour, "gold", "pulse switches to gold")
	UI.FlashMinimap(false)
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:234 (cmp ==->~=: RefreshMinimap shows badge only when an open driver exists)
test("mutation b17 minimap RefreshMinimap shows badge only when a driver is open", function()
	local w, c, W, _, UI = setupClient()
	local b = c.env.WuberMinimapButton
	local origDrivers = UI.Drivers
	UI.Drivers = function() return { { state = "closed" } } end
	UI.RefreshMinimap()
	eq(b.badge:IsShown(), false, "badge hidden when no driver is open")
	UI.Drivers = function() return { { state = "open" } } end
	UI.RefreshMinimap()
	eq(b.badge:IsShown(), true, "badge shown when a driver is open")
	UI.Drivers = origDrivers
	T.clean(w)
end)
