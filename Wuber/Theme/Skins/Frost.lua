-- Module: Theme.Skins.Frost
-- Purpose: Frost living skin definition.
-- API: (registers frost into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.Frost", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "frost", build = function() return {
	id = "frost",
	name = "Frost",
	desc = "Deep winter blue with falling snow.",
	particleKind = "snow",
	materialTex = "mat_frost_ice",
	materialLayers = {
		{ tex = "layer_frost_1", dirU = 0.033,  dirV = -0.039, scaleU = 1.00, scaleV = 1.00, alpha = 0.42, blend = "ADD" },
		{ tex = "layer_frost_2", dirU = -0.051, dirV = -0.057, scaleU = 1.15, scaleV = 0.90, alpha = 0.34, blend = "ADD" },
		{ tex = "layer_frost_3", dirU = 0.021,  dirV = -0.087, scaleU = 0.85, scaleV = 1.10, alpha = 0.26, blend = "ADD" },
	},
	frameTex = "frame_frost",
	fxSheet = "fx_frost_sheet",
	materialAnim = "frost_creep",
	materialAlpha = 0.68,
	borderMode = "breathe",
	borderSpeed = 0.85,
	isLight = false,
	hex = {
		bg = "071019",
		nightTop = "0F2030",
		panel = "101E2B",
		card = "172A3C",
		hover = "203950",
		line = "2C4D69",
		text = "EDF7FF",
		ink = "081520",
		muted = "AFCBE0",
		accent = "66D1FF",
		gold = "F5C542",
		amber = "F59E3D",
		red = "FF738B",
		border = "52A8D8",
		glow = "8EE2FF",
		particle = "DFF6FF",
	},
	liquid = {
		top = "B8EEFF",
		bottom = "1C78A8",
		wave = "FFFFFF",
		ctaPulse = "66D1FF",
		ctaSweep = "EBFBFF",
		cbTop = "A6DAF7",
		cbBottom = "1E6E9E",
		cbWave = "F0F9FF",
		cbCtaPulse = "89CCF0",
		cbCtaSweep = "E8F6FE",
	},
	particles = {
		kind = "snow",
		mediumCount = 26,
		highCount = 52,
		sizeMin = 10,
		sizeMax = 22,
		alphaMin = 0.44,
		alphaMax = 0.86,
		speedScale = 1.10,
		burstCount = 26,
	},
	cb = {
		accent = "56B4E9",
		amber = "E69F00",
		red = "FF780E",
		glow = "89CCF0",
		particle = "E3F4FC",
	},
} end }
end
