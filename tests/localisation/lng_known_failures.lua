-- The known failures of tests/localisation/lng_offline_test.lua: the Lab's language round answered in the fake game.
-- known:    [question] = { [locale] = why }    fails here too; the test goes red when it starts to pass (then take the line off).
-- gameOnly: [question] = { [locale] = what the game showed }    failed in the game, passes here: the fake does not reproduce it;
--           the test goes red when it starts to fail here (then move the line to known).
-- Every cause named below is in the addon at the time of writing; the test changes nothing in it.
return {
	known = {
		["LNG-3"] = { deDE = "the addon now shows the game's German name \"Winterquell\" for Winterspring, but the test data (tests/lib/locales/deDE.lua) still has \"Winterspring\", so the fake client's names disagree (the game's deDE round saw Winterquell)" },
	},
	gameOnly = {
		["LNG-8"] = {
			deDE = "\"Auf Standard zur...\" cut on the folded Messages editor in the game; the fake lays it out whole on two lines (no cause in the code or the models)",
			esES = "\"Restablecer valor...\" cut on the folded Messages editor in the game; the fake lays it out whole on two lines",
			esMX = "\"Restablecer valor...\" cut on the folded Messages editor in the game (esMX reads the esES words); the fake lays it out whole on two lines",
		},
	},
}
