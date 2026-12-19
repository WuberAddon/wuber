-- Probe rows for the Living skins buttons of Settings > Window (UI/Settings/ThemePicker.lua), as the settings_living_skins
-- screen shows them (tests/layout/living_themes_screens.lua).
-- The real click probes are in tests/probes2/b20_settings_probes_test.lua ("Living skins button ...").
return {
	{
		id = "Arcane Plasma <Button> @ThemePicker.lua",
		on = "settings_living_skins",
		skip = "a skin button: clicked by tests/probes2/b20_settings_probes_test.lua for the first three (the skin applies, Classic puts the old look back); the rest work the same way",
	},
	{
		id = "Fel Fire <Button> @ThemePicker.lua",
		on = "settings_living_skins",
		skip = "a skin button: clicked by tests/probes2/b20_settings_probes_test.lua for the first three (the skin applies, Classic puts the old look back); the rest work the same way",
	},
	{
		id = "Liquid Gold <Button> @ThemePicker.lua",
		on = "settings_living_skins",
		skip = "a skin button: clicked by tests/probes2/b20_settings_probes_test.lua for the first three (the skin applies, Classic puts the old look back); the rest work the same way",
	},
	{
		id = "Colourblind-\nSafe <Button> @ThemePicker.lua",
		on = "settings_living_skins",
		skip = "a skin button: clicked by tests/probes2/b20_settings_probes_test.lua for the first three (the skin applies, Classic puts the old look back); the rest work the same way",
	},
}
