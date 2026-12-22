-- Module: UI.Settings.Pages
-- Purpose: Small parts of the Settings pages: the time value's words, a badge's motion in the picker.
--   The pages frame, its moves, Help's words and the credits are in UI.Settings.Panel, the rows of This window in
--   UI.Settings.ThemePicker.
-- API: (none)
-- Internals: Mod.timeFormat, Mod.badgeMotion; the old names of what stood here: Mod.scaleNow, Mod.realmTypeRow, Mod.syncRealmType,
--   Mod.SetRealmTypePickerOpen, Mod.winHeightRow, Mod.syncWinHeight, Mod.sizeRow, Mod.syncSizes, Mod.fxRow (UI.Settings.ThemePicker's);
--   UI.Settings.Panel puts the old names of its page movement, options page, credits and sections here
-- Uses: UI.Settings.Rows, UI.Settings.ThemePicker
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/ui/settings/pages_test.lua
-- From: UI.Settings.Panel (Wuber 2.4.2)
--
local _, W = ...
local Mod = W.Module("UI.Settings.Pages", { "UI.Settings.Rows", "UI.Settings.ThemePicker" })
local RowsMod = W.Mod("UI.Settings.Rows")
local LookMod = W.Mod("UI.Settings.ThemePicker")

-- the old names (these stood here; UI.Settings.ThemePicker loads before this file)
Mod.realmTypeRow, Mod.syncRealmType = LookMod.realmTypeRow, LookMod.syncRealmType
Mod.winHeightRow, Mod.syncWinHeight = LookMod.winHeightRow, LookMod.syncWinHeight
Mod.sizeRow, Mod.syncSizes, Mod.scaleNow = LookMod.sizeRow, LookMod.syncSizes, LookMod.scaleNow
Mod.fxRow = LookMod.fxRow
function Mod.SetRealmTypePickerOpen(want) return LookMod.SetRealmTypePickerOpen(want) end -- (the row sets it when it is built)

function Mod.timeFormat(copper)
	return W.Lf("%dg / hour", math.floor(copper / 10000 + 0.5))
end

-- (round 13, I2) a badge in the picker turns only when chosen or under the mouse; else face-on, still
function Mod.badgeMotion(b)
	local p = b and b.preview
	if p and type(p.SetStill) == "function" then pcall(p.SetStill, p, not (b.chosen or b.hover)) end
end
