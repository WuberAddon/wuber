-- Module: Net.Rings
-- Purpose: Ring membership and upkeep: which open drivers keep each other first-hand at a place, how a ring is cut,
--   who counts as a member, and the shared small helpers of the rings build (Mod.on).
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off) and does nothing at load but define
--   functions and its constants table. A skeleton for now.
-- API: Mod.on
-- Internals: K (the constants table)
-- Uses: Core.Base
-- Later: Net.Inbox and the other net modules call in through one-line hooks once the switch is on
-- Events: (none at load; registered only while the switch is on)
-- Standalone: no
-- Test: tests/net/rings_switch_test.lua
-- From: new in Wuber 2.6.4
--
-- The hook rule (the one way an existing file may reach this build): a hook is exactly ONE line,
--     if W.RINGS_ON then <one call or statement> end -- rings
--   (or  if W.RINGS_ON and <call>(...) then return end -- rings  when the hook must take over). Nothing else
--   in an existing file changes. A test strips every ring file and every hook line and checks that, with the
--   switch off, the traffic and the saved data are the same as in the stripped addon.

local _, W = ...
local Mod = W.Module("Net.Rings", { "Core.Base" })

-- The one table of tunable numbers of this module (none yet).
local K = {}
Mod.K = K

-- True only when this build carries the rings switch and it is on. The one question every ring hook asks.
function Mod.on()
	return W.RINGS_ON == true
end
