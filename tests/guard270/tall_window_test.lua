-- Guard tests for 2.6.5: Tall window (Normal vs Tall under Settings > Window).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("guard270: choosing Tall window increases window height on a tall screen without shrinking scale", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BOB)
	T.settle(w)
	r.W.UI.Toggle(true)

	local normalH, normalFell = r.W.UI.WantedHeight("normal", 1080, 1.0)
	eq(normalH, 600, "Normal height is 600")
	eq(normalFell, false, "Normal height never falls back")

	local tallH, tallFell = r.W.UI.WantedHeight("tall", 1080, 1.0)
	ok(tallH > normalH, "Tall height is taller than Normal on a 1080p screen (" .. tostring(tallH) .. ")")
	eq(tallFell, false, "Tall height does not fall back on a tall screen")

	-- Applying Tall via db.winHeight updates the window without shrinking its scale
	local scaleBefore = r.W.UI.WantedScale()
	r.W.db.winHeight = "tall"
	r.W.Fire("SETTINGS", "winHeight")
	ok(r.W.UI.WantedScale() >= scaleBefore - 0.0001, "Tall window does not shrink the player's window scale")
	T.clean(w)
end)

test("guard270: choosing Tall window on a short screen falls back cleanly to Normal height", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BOB)
	T.settle(w)

	-- A 600px tall screen at scale 1.0 has no room for Tall (needs >= WIN_H + 40)
	local h, fellBack = r.W.UI.WantedHeight("tall", 600, 1.0)
	eq(h, 600, "Tall falls back to Normal height (600) when there is not enough room")
	eq(fellBack, true, "WantedHeight reports fellBack=true when Tall does not fit")
	T.clean(w)
end)

test("guard270: choosing Tall window during combat defers the resize until combat ends", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BOB)
	T.settle(w)
	r.W.UI.Toggle(true)

	-- Enter combat and switch to Tall
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
	r.W.db.winHeight = "tall"
	local appliedInCombat = r.W.UI.ApplyHeight(true)
	eq(appliedInCombat, false, "ApplyHeight defers resizing while in combat")

	-- Leave combat -> deferred resize runs
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	local UIKit = r.W.Mod("UI.Kit")
	ok(UIKit.ui.heightPending == nil, "leaving combat clears heightPending and applies Tall height")
	T.clean(w)
end)
