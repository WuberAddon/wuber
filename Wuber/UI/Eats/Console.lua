-- Module: UI.Eats.Console
-- Purpose: Wuber Eats (2.6.0). The Mage console screen. Empty for now: laid down with the other Eats files so the
--   one full game restart comes with the first Eats release; it is filled by a later change.
-- API: (none yet)
-- Internals: (none)
-- Uses: Eats.Core, Eats.Switch
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/eats/switch_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Console", { "Eats.Core", "Eats.Switch" })
if not Eats.ENABLED then return end
