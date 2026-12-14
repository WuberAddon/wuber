-- Module: Net.Explore
-- Purpose: which open drivers can take a rider to a flight master they don't have yet (reads only, never sends).
--   Empty for now: the flight map page fills it.
-- API: (none)
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: listens (none)
-- Standalone: no
-- Test: tests/core/flightknown_test.lua
-- From: new in Wuber 2.7.0
--

local _, W = ...
W.Module("Net.Explore", {})
