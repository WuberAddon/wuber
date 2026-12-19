-- Module: Drive.Glow
-- Purpose: GLOW UP (2.9.0): riders' tips light up their driver. Counts the tipped rides of this window (DRIVE_PAID),
--   keeps the bars and the road clocks (W.Char().glow), fires DRIVE_GLOW. No UI here: no frames, no textures.
-- API: DR.GlowInfo, DR.GlowWire, DR.GlowTick, DR.GlowName, DR.GlowNext, DR.GlowProgress
-- Internals: (stub; part A fills this in)
-- Uses: (none)
-- Later: Drive.Service (DR.IsOpen), Drive.Core (DR.IsCrewKey), Net.Beacons (W.GlowTier) (all through the W / DR tables at run time)
-- Events: listens Listen DRIVE_PAID; fires DRIVE_GLOW (tier, wasTier, why)
-- Standalone: no
-- Test: tests/drive/glow_count_test.lua
-- From: new in 2.9.0
--
local _, W = ...
local Mod = W.Module("Drive.Glow", {})
W.Drive = W.Drive or {}
local DR = W.Drive

-- STUB (part A replaces): the public names the other parts code against.
-- DR.GlowInfo() -> { tier = 0..4, bars = 0..10, toNext = <bars to next tier | nil at top>, left = <road secs to next step down>, nova = true|nil }
function DR.GlowInfo()
	return { tier = 0, bars = 0, toNext = 1, left = nil, nova = nil }
end

-- DR.GlowWire() -> nil (nothing to say), "0" (setting off), "1".."9" (bars), "X" (SUPERNOVA)
function DR.GlowWire()
	return nil
end

function DR.GlowTick() end

-- DR.GlowName(tier) -> "LIT" / "GLOWING" / "BLAZING" / "SUPERNOVA" (nil for 0)
function DR.GlowName(tier)
	return W.GLOW.NAMES[tier]
end

-- DR.GlowNext(info) -> "4 more tipped rides to SUPERNOVA" / "1 more tipped ride to GLOWING";
--   at the top: "You're SUPERNOVA: 30 min on the road. Each tipped ride adds 10."; nil when off
function DR.GlowNext(info)
	return nil
end

-- DR.GlowProgress(info) -> "You're GLOWING: 2 more tipped rides to BLAZING" (the bell and tooltip line); at the top the
--   SUPERNOVA line alone; nil when off
function DR.GlowProgress(info)
	return nil
end

Mod.GlowInfo = DR.GlowInfo
