-- Module: Theme.Skins.ArcanePlasma
-- Purpose: Arcane Plasma living skin definition.
-- API: (registers arcane_plasma into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.ArcanePlasma", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "arcane_plasma", build = function() return {
	id = "arcane_plasma",
	name = "Arcane Plasma",
	desc = "Deep night violet with drifting arcane motes.",
	particleKind = "motes",
	materialTex = "mat_arcane_plasma",
	materialLayers = {
		{ tex = "layer_arcane_plasma_1", dirU = 0.051,  dirV = -0.033, scaleU = 1.00, scaleV = 1.00, alpha = 0.42, blend = "ADD" },
		{ tex = "layer_arcane_plasma_2", dirU = -0.069, dirV = 0.039,  scaleU = 1.15, scaleV = 0.90, alpha = 0.34, blend = "ADD" },
		{ tex = "layer_arcane_plasma_3", dirU = 0.033,  dirV = 0.087,  scaleU = 0.85, scaleV = 1.10, alpha = 0.28, blend = "ADD" },
	},
	frameTex = "frame_arcane_plasma",
	fxSheet = "fx_arcane_plasma_sheet",
	materialAnim = "swirl",
	materialAlpha = 0.66,
	borderMode = "runner",
	borderSpeed = 1.15,
	isLight = false,
	hex = {
		bg = "0B0B16",
		nightTop = "15122C",
		panel = "181630",
		card = "211E3B",
		hover = "2B274C",
		line = "36325C",
		text = "F2EEFF",
		ink = "1B1830",
		muted = "BAB5D3",
		accent = "AC79F5",
		gold = "F9C53E",
		amber = "F9A23E",
		red = "FF5C7A",
		border = "6C54B8",
		glow = "C28CFF",
		particle = "C9A6FF",
	},
	liquid = {
		top = "D19EFF",
		bottom = "6C33D6",
		wave = "E9CFFF",
		ctaPulse = "C28CFF",
		ctaSweep = "F5E6FF",
		cbTop = "82CAF0",
		cbBottom = "2B7EB8",
		cbWave = "BFE6FA",
		cbCtaPulse = "7CC9F2",
		cbCtaSweep = "E8F6FE",
	},
	particles = {
		kind = "motes",
		mediumCount = 24,
		highCount = 48,
		sizeMin = 12,
		sizeMax = 24,
		alphaMin = 0.42,
		alphaMax = 0.85,
		speedScale = 1.25,
		burstCount = 26,
	},
	cb = {
		accent = "56B4E9",
		amber = "E69F00",
		red = "F16A00",
		glow = "7CC9F2",
		particle = "8DD3F7",
	},
} end }
end
