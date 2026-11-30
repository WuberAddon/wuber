-- Module: UI.Rider.ListBar
-- Purpose: the thin sort and filter row of Home's driver list (Sort chip, Free only chip). Empty for now:
--   Build B fills it.
-- API: (none yet)
-- Internals: (none yet)
-- Uses: UI.Kit
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/driverlist/a_roster_test.lua
-- From: new in Wuber 2.4.4
--
local _, W = ...
local Mod = W.Module("UI.Rider.ListBar", { "UI.Kit" })
