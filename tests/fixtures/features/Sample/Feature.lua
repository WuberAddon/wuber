-- A made-up feature that uses every field of a declaration (tests/features/features_test.lua); never shipped.
local _, W = ...
local Mod = W.Module("Features.Sample.Feature", {})

W.Feature({
	id = "sample",
	folder = "Sample",
	about = "A made-up feature for the tests, with one of everything.",
	on = true,
	files = { "Main" },
	switch = { page = "sound", label = "Sample feature", sub = "", tip = "Turns the sample on.", find = "zebra crossing" },
	settings = { { key = "sampleLoud", page = "sound", label = "Loud sample", tip = "Makes the sample loud.", default = true } },
	cards = { home = "Card" },
	messages = { { kind = "Y", heard = "Heard", limit = "at most one a minute" } },
	words = {
		deDE = { ["Sample feature"] = "Beispielfunktion", ["Turns the sample on."] = "Schaltet das Beispiel ein.", ["zebra crossing"] = "zebrastreifen",
			["Loud sample"] = "Lautes Beispiel", ["Makes the sample loud."] = "Macht das Beispiel laut.", ["%d samples"] = "%d Beispiele" },
		esES = { ["%d samples"] = "%d muestras" },
	},
})
