-- Module: Net.RingList
-- Purpose: The list message (kind M) and the extra fields at the end of the question (kind Q) of the rings build:
--   building, reading and cleaning them.
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off) and does nothing at load but define
--   functions and its constants table. A skeleton for now.
-- API: (none)
-- Internals: K (the constants table)
-- Uses: Core.Base
-- Later: Net.Inbox and the other net modules call in through one-line hooks once the switch is on
-- Events: (none at load; registered only while the switch is on)
-- Standalone: no
-- Test: tests/net/rings_switch_test.lua
-- From: new in Wuber 2.6.4

local _, W = ...
local Mod = W.Module("Net.RingList", { "Core.Base" })

-- The one table of tunable numbers of this module (none yet).
local K = {}
Mod.K = K
