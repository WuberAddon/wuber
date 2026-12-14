-- Module: UI.Stow.Card
-- Purpose: Stowaways (2.7.0): the Stowaways shelf: today's spots, their signal bars and the open driver for each. (empty module so far; a later step fills it)
-- API: (none yet)
-- Internals: (none)
-- Uses: Stow.Core
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/stow/silent_test.lua
-- From: new in Wuber 2.7.0
--
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("UI.Stow.Card", { "Stow.Core" })
if not Stow.ENABLED then return end
