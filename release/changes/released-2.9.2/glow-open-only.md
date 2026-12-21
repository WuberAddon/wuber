For: riders and drivers
Changelog: GLOW UP now shows only while you're open as a driver, so it won't follow you while questing.
# Wuber/Drive/Glow.lua:218-222 (DR.GlowTierNow checks onTheRoad), 240-250 (DR.GlowWire checks onTheRoad), 285-329 (syncRoad listens to DRIVE and SETTINGS "drive", clears onRoad on close, fires DRIVE_GLOW with why="state", and SETTINGS glowMine uses onTheRoad)
# Wuber/FX/Nameplates.lua:1539-1554 (GL.tierOf clears stale GL.forecast when driver is unlisted/expired/hidden), 2465-2475 (GL.release sleeps GL.driver when no active holders remain), 2728-2735 (GL.onRideGlow skips missing/hidden drivers), 2757-2764 (DRIVERS listener prunes stale GL.forecast entries)
# Wuber/UI/Driver/Mini.lua:447-454 (D.GlowChipInfo returns nil unless DR.Selling() == true), 1391-1399 (glowRepaint calls D.RefreshNow immediately when Drive tab is visible)
# Wuber/UI/Settings/Rows.lua:1790-1797 (Settings tooltips and subtext state GLOW UP shows while open as a driver; all 9 locales updated)
Player text: GLOW UP now shows only while you're open as a driver, so it won't follow you while questing.
Restart: no
