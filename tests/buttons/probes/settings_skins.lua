-- Probe rows for the Living skins buttons of Settings > Window (UI/Settings/ThemePicker.lua), as the realm-type screens show them.
-- The real click probes are in tests/probes2/b20_settings_probes_test.lua ("Living skins button ...").
return {
	{
		id = "Arcane Plasma <Button> @ThemePicker.lua",
		on = "settings_realm_type_chosen",
		skip = "clicked by tests/probes2/b20_settings_probes_test.lua (the skin applies, Classic puts the old look back)",
	},
	{
		id = "Arcane Plasma <Button> @ThemePicker.lua",
		on = "settings_realm_type_unknown",
		skip = "clicked by tests/probes2/b20_settings_probes_test.lua (the skin applies, Classic puts the old look back)",
	},
	{
		id = "Fel Fire <Button> @ThemePicker.lua",
		on = "settings_realm_type_chosen",
		skip = "clicked by tests/probes2/b20_settings_probes_test.lua (the skin applies, Classic puts the old look back)",
	},
	{
		id = "Fel Fire <Button> @ThemePicker.lua",
		on = "settings_realm_type_unknown",
		skip = "clicked by tests/probes2/b20_settings_probes_test.lua (the skin applies, Classic puts the old look back)",
	},
	{
		id = "Liquid Gold <Button> @ThemePicker.lua",
		on = "settings_realm_type_chosen",
		skip = "clicked by tests/probes2/b20_settings_probes_test.lua (the skin applies, Classic puts the old look back)",
	},
	{
		id = "Liquid Gold <Button> @ThemePicker.lua",
		on = "settings_realm_type_unknown",
		skip = "clicked by tests/probes2/b20_settings_probes_test.lua (the skin applies, Classic puts the old look back)",
	},
}
