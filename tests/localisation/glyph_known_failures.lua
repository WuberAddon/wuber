-- The known failures of tests/localisation/glyph_coverage_test.lua: [locale] = { [key of Wuber/Locales/<locale>.lua] = why }.
-- Measured on main with the fake game's font models (tests/lib/locale_fonts.lua). A listed key must still FAIL (the test says when it
-- starts to pass: then take its line off here). A key not listed is a guard: its value must be drawable by the font the locale gets.
-- Every coverage set but Inter's is a GUESS about the game's own font (the fonts are not on disk): a failure here is "the model says the
-- font lacks it", worth a look in the game's font before it is called a bug.
local PORTUGUESE = "the value is the Portuguese channel name (an accented letter) in a Korean / Chinese pack: the letter is not in the font's character set"
return {
	koKR = {
		["Comércio (Serviços)"] = PORTUGUESE,
	},
	zhCN = {
		["Comércio (Serviços)"] = PORTUGUESE,
	},
	zhTW = {
		["Comércio (Serviços)"] = PORTUGUESE,
	},
}
