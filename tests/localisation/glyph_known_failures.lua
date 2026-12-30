-- The known failures of tests/localisation/glyph_coverage_test.lua: [locale] = { [key of Wuber/Locales/<locale>.lua] = why }.
-- Measured on main with the fake game's font models (tests/lib/locale_fonts.lua). A listed key must still FAIL (the test says when it
-- starts to pass: then take its line off here). A key not listed is a guard: its value must be drawable by the font the locale gets.
-- Which letters a font has was read from the font files. On screen such a word is drawn in Arial Narrow, which has them (T.FaceFor).
local PORTUGUESE = "the value is the Portuguese channel name (an accented letter) in the Traditional Chinese pack: the letter is not in the font's character set"
return {
	zhTW = {
		["Comércio (Serviços)"] = PORTUGUESE,
	},
}
