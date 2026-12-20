-- Module: Theme.Skins.Molten
-- Purpose: Molten living skin definition.
-- API: (registers molten into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.Molten", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "molten", build = function() return {
	id = "molten",
	name = "Molten",
	desc = "Forged charcoal with glowing orange embers.",
	particleKind = "embers",
	materialTex = "mat_molten_rock",
	materialLayers = {
		{ tex = "layer_molten_1", dirU = 0.033,  dirV = 0.069, scaleU = 1.00, scaleV = 1.00, alpha = 0.46, blend = "ADD" },
		{ tex = "layer_molten_2", dirU = -0.051, dirV = 0.111, scaleU = 1.10, scaleV = 0.90, alpha = 0.36, blend = "ADD" },
		{ tex = "layer_molten_3", dirU = 0.039,  dirV = 0.177, scaleU = 0.85, scaleV = 1.15, alpha = 0.30, blend = "ADD" },
	},
	frameTex = "frame_molten",
	fxSheet = "fx_molten_sheet",
	materialAnim = "lava_pulse",
	materialAlpha = 0.74,
	borderMode = "breathe",
	borderSpeed = 1.15,
	isLight = false,
	hex = {
		bg = "120A07",
		nightTop = "22120C",
		panel = "1F130E",
		card = "2C1B14",
		hover = "3B241B",
		line = "523226",
		text = "FFF2EB",
		ink = "1C0E08",
		muted = "D6B5A3",
		accent = "FF7A3D",
		gold = "FFC94D",
		amber = "FFA043",
		red = "FF5263",
		border = "B8522A",
		glow = "FF9B54",
		particle = "FF8438",
	},
	liquid = {
		top = "FFB44A",
		bottom = "B82814",
		wave = "FFE07D",
		ctaPulse = "FF7A3D",
		ctaSweep = "FFE89E",
		cbTop = "F7C866",
		cbBottom = "9E4600",
		cbWave = "FCE4A8",
		cbCtaPulse = "F5B841",
		cbCtaSweep = "FFF0C4",
	},
	particles = {
		kind = "embers",
		mediumCount = 28,
		highCount = 56,
		sizeMin = 11,
		sizeMax = 23,
		alphaMin = 0.52,
		alphaMax = 0.94,
		speedScale = 1.45,
		burstCount = 32,
	},
	cb = {
		accent = "E69F00",
		amber = "F0E442",
		red = "EC6800",
		glow = "F5B841",
		particle = "F7C866",
	},
} end }
end
