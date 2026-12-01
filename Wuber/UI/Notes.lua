-- Module: UI.Notes
-- Purpose: the screens of the local trust notes: the note sheet, the invite line, the removed-after-summon card and
--   the My notes screen.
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
local Mod = W.Module("UI.Notes", { "Net.Notes" })
