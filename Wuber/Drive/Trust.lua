-- Module: Drive.Trust
-- Purpose: the driver's joined view of what the player has on record about a rider, and the removal watch.
--   Empty for now: a later step fills it. It only exists so the load order and the file list are settled once.
-- API: (none yet)
-- Internals: (none)
-- Uses: Net.Notes
-- Later: (none)
-- Events: (none yet)
-- Standalone: no
-- Test: tests/notes/a_store_test.lua
-- From: new (local trust notes, step 1)

local _, W = ...
local Mod = W.Module("Drive.Trust", { "Net.Notes" })
