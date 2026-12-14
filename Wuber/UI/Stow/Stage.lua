-- Module: UI.Stow.Stage
-- Purpose: Stowaways (2.7.0): the game page: draws what Stow.Games says, the creature and its eyes, the payoff. (empty module so far; a later step fills it)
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
W.Module("UI.Stow.Stage", { "Stow.Core" })
if not Stow.ENABLED then return end
