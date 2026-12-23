-- Cases taken out of tests/probes2/b20_button_probes_test.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if tostring(t):find(needle, 1, true) then return true end
	end
	return false
end

local function assertTopmost(c, region, label, allowOverlay)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local cx, cy = r.l + r.w / 2, r.b + r.h / 2
	local taker = c:frameAt(cx, cy)
	ok(taker ~= nil, label .. ": frameAt found a topmost frame")
	if allowOverlay and taker == allowOverlay then
		return taker
	end
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

---------------------------------------------------------------------------
-- 4. UI/Driver/Build.lua + Draw.lua: crew-short Open & Advertise, plus owing card Block & Dismiss
---------------------------------------------------------------------------

local function openDriveConsole(ctx)
	local W = ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	ctx.w:advance(0.6)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end
	return W.Driver.ui.console
end

test("probes2 b20 Driver Draw: Left after the summon owing card Block and Dismiss buttons", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local unpaid = {
		{ key = "bob rider", name = "Bob Rider", due = 5000 },
		{ key = "cal rider", name = "Cal Rider", due = 7500 },
	}
	local blockedKey, dismissedKey
	W.Drive.LeftUnpaidList = function() return unpaid end
	W.Drive.BlockLeftUnpaid = function(key)
		blockedKey = key
		for i = #unpaid, 1, -1 do
			if unpaid[i].key == key then table.remove(unpaid, i) end
		end
	end
	W.Drive.DismissLeftUnpaid = function(key)
		dismissedKey = key
		for i = #unpaid, 1, -1 do
			if unpaid[i].key == key then table.remove(unpaid, i) end
		end
	end

	local v = openDriveConsole(ctx)
	ok(v.owing and isVisible(v.owing), "Left after the summon owing card is visible")
	ok(hasText(c, "Left after the summon"), "owing card heading shown")
	ok(hasText(c, "owes 50s") and hasText(c, "owes 75s"), "what each of them owes shows")

	local row1 = v.owing.rows[1]
	assertTopmost(c, row1.block, "Owing card Block button")
	c:clickOn(row1.block)
	w:advance(0.7) -- (the row that moves up takes no click for a moment: clicks_test)
	eq(blockedKey, "bob rider", "clicking Block called BlockLeftUnpaid for bob rider")
	ok(not hasText(c, "Bob"), "Bob Rider removed from owing card")

	local rowAfter = v.owing.rows[1]
	assertTopmost(c, rowAfter.dismiss, "Owing card Dismiss button")
	c:clickOn(rowAfter.dismiss)
	w:advance(0.4)
	eq(dismissedKey, "cal rider", "clicking Dismiss called DismissLeftUnpaid for cal rider")
	ok(not isShown(v.owing), "owing card hid once all owing rows handled")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
