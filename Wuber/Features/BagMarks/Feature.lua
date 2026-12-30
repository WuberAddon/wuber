-- Module: Features.BagMarks.Feature
-- Purpose: declares the feature (docs/FEATURES.md); its code is in Marks.lua.
-- API: (none)
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: Wuber/Features/BagMarks/tests/bagmarks_test.lua
-- From: new in Wuber 3.0.0
--
local _, W = ...
local Mod = W.Module("Features.BagMarks.Feature", {})

W.Feature({
	id = "bagmarks",
	folder = "BagMarks",
	about = "Wuber's small mark on conjured food, conjured water and Soul Shards in Baganator's bags, through Baganator's public corner"
		.. " widget API (none of its code is here); nothing without Baganator. The player moves it or takes it off in Baganator's own"
		.. " icon settings, so Wuber's Settings has no row for it.",
	on = true,
	files = { "Marks" },
	globals = { "Baganator" },
})
