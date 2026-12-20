-- Module: Theme.Skins.MidnightNeon
-- Purpose: Midnight Neon living skin definition.
-- API: (registers midnight_neon into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.MidnightNeon", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = {
	id = "midnight_neon",
	name = "Midnight Neon",
	desc = "Midnight navy with electric cyan sparks.",
	particleKind = "sparks",
	materialTex = "mat_midnight_neon",
	materialLoopTex = "matloop_midnight_neon",
	frameTex = "frame_midnight_neon",
	fxSheet = "fx_midnight_neon_sheet",
	materialAnim = "neon_flicker",
	materialAlpha = 0.74,
	borderMode = "flicker",
	borderSpeed = 1.65,
	isLight = false,
	hex = {
		bg = "060812",
		nightTop = "0E1226",
		panel = "0E1222",
		card = "151B33",
		hover = "1E2647",
		line = "2C3763",
		text = "EEF6FF",
		ink = "080B18",
		muted = "A1B3D9",
		accent = "2CE6FF",
		gold = "FFE055",
		amber = "FF8C42",
		red = "FF4D8D",
		border = "2CE6FF",
		glow = "FF4FD8",
		particle = "4CF2FF",
	},
	liquid = {
		top = "4CF2FF",
		bottom = "9E1FA8",
		wave = "FF7AE5",
		ctaPulse = "FF4FD8",
		ctaSweep = "E6FCFF",
		cbTop = "56B4E9",
		cbBottom = "005C99",
		cbWave = "F0E442",
		cbCtaPulse = "F0E442",
		cbCtaSweep = "FFFFFF",
	},
	particles = {
		kind = "sparks",
		mediumCount = 28,
		highCount = 56,
		sizeMin = 10,
		sizeMax = 22,
		alphaMin = 0.50,
		alphaMax = 0.94,
		speedScale = 1.55,
		burstCount = 32,
	},
	cb = {
		accent = "56B4E9",
		amber = "E69F00",
		red = "EC6800",
		glow = "F0E442",
		particle = "56B4E9",
	},
}
end
