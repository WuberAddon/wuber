-- Module: Eats.Mage
-- Purpose: Wuber Eats (2.6.0). The Mage's side: signing up to deliver, stock, the beacon. Empty for now: laid down with the other Eats files so the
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
local Mod = W.Module("Eats.Mage", { "Eats.Core", "Eats.Switch" })
if not Eats.ENABLED then return end
