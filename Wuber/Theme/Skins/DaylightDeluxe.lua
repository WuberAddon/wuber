-- Module: Theme.Skins.DaylightDeluxe
-- Purpose: Daylight Deluxe living skin definition (first-class light theme).
-- API: (registers daylight_deluxe into W.Theme.Skins)
-- Internals: (none)
-- Uses: Theme.Tokens, Theme.Skins.Registry
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/theme/living_themes_test.lua

local _, W = ...
W.Module("Theme.Skins.DaylightDeluxe", { "Theme.Tokens", "Theme.Skins.Registry" })

local S = W.Theme and W.Theme.Skins
if type(S) == "table" and type(S.PENDING) == "table" then
	S.PENDING[#S.PENDING + 1] = { id = "daylight_deluxe", build = function() return {
	id = "daylight_deluxe",
	name = "Daylight Deluxe",
	desc = "Bright paper cards with soft sunlit dust.",
	particleKind = "dust",
	materialTex = "mat_daylight_sun",
	materialLayers = {
		{ tex = "layer_daylight_deluxe_1", dirU = 0.039,  dirV = -0.021, scaleU = 1.00, scaleV = 1.00, alpha = 0.85, blend = "MOD" },
		{ tex = "layer_daylight_deluxe_2", dirU = -0.051, dirV = 0.033,  scaleU = 1.15, scaleV = 0.95, alpha = 0.72, blend = "MOD" },
		{ tex = "layer_daylight_deluxe_3", dirU = 0.057,  dirV = -0.039, scaleU = 0.90, scaleV = 1.10, alpha = 0.58, blend = "MOD" },
	},
	frameTex = "frame_daylight_deluxe",
	fxSheet = "fx_daylight_deluxe_sheet",
	materialAnim = "sun_sweep",
	materialAlpha = 0.58,
	borderMode = "shine",
	borderSpeed = 0.95,
	isLight = true,
	hex = {
		bg = "EEF0F6",
		nightTop = "F8F9FD",
		panel = "E2E6F2",
		card = "FFFFFF",
		hover = "E8ECF6",
		line = "C4CADB",
		text = "161824",
		ink = "FFFFFF",
		muted = "45495D",
		accent = "6D3FD6",
		gold = "7A4C00", -- (2.9.1 RC) darker: the prices keep 4.5:1 on a Glass card over the sheet's layers (was 905C00)
		amber = "A14E00",
		red = "C41E3A",
		border = "B8922E",
		glow = "6D3FD6", -- (2.9.0) also a text colour ("Tip 1 of 5", "What you need", "More"): 4.5:1 on its panels
		particle = "A78BFA",
	},
	liquid = {
		top = "FFE28A",
		bottom = "6D3FD6",
		wave = "FFF8DC",
		ctaPulse = "C48F00",
		ctaSweep = "FFFFFF",
		cbTop = "E6C34A",
		cbBottom = "005B91",
		cbWave = "FFF6D6",
		cbCtaPulse = "0072B2",
		cbCtaSweep = "FFFFFF",
	},
	particles = {
		kind = "dust",
		mediumCount = 24,
		highCount = 46,
		sizeMin = 10,
		sizeMax = 22,
		alphaMin = 0.36,
		alphaMax = 0.72,
		speedScale = 1.05,
		burstCount = 24,
	},
	cb = {
		accent = "006BA8",
		amber = "945900",
		red = "B04400",
		glow = "006BA8",
		particle = "56B4E9",
	},
} end }
end
