-- Cases taken out of tests/buttons/b17_screen_probes_test.lua when version 3 was split up: they look at the screens of the part "driveparts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

---------------------------------------------------------------------------
-- 4. The driver console (Wuber/UI/Driver/Build.lua; the fare, today's take and the mode bar: State.lua; Open, Pause, Advertise,
-- Warlocks: Console.lua)
---------------------------------------------------------------------------

local function openDriveConsole(ctx)
	local W = ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	ctx.w:advance(0.5)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end
	return W.Driver.ui.console
end

test("buttons b17 Driver Build: Your business rows open their screens", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.db.advanced = true
	local v = openDriveConsole(ctx)
	v.scroll:ScrollTo(999, true)
	w:advance(0.3)

	local targets = {
		{ key = "crew", screen = "crew" },
		{ key = "messages", screen = "messages" },
		{ key = "blocked", screen = "blocked" },
		{ key = "earnings", screen = "earnings" },
		{ key = "customers", screen = "customers" },
	}
	for _, t in ipairs(targets) do
		v.scroll:ScrollTo(999, true)
		w:advance(0.2)
		local row = v.links and v.links[t.key]
		ok(isVisible(row), "Your business row '" .. t.key .. "' is visible")
		c:clickOn(row)
		w:advance(0.3)
		eq(W.Driver.CurrentScreen(), t.screen, "clicking '" .. t.key .. "' opened " .. t.screen)
		W.Driver.ShowScreen("console")
		w:advance(0.2)
	end
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
