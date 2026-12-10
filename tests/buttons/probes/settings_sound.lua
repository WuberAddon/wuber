-- Probe rows for window chrome underneath the Settings: Sound overlay (settings_sound).
-- Kept separate from rest.lua so rest.lua's target-screen stale check only scans its own screens.
return {
	{
		id = "(long text) <Button> @Toasts.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (toast underneath Settings)",
	},
	{
		id = "(no label) Phone.lua <Button> @Phone.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (phone home indicator underneath Settings)",
	},
	{
		id = "Clickers <Button> @Window.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (tab bar underneath Settings)",
	},
	{
		id = "Drive <Button> @Window.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (tab bar underneath Settings)",
	},
	{
		id = "Ride <Button> @Window.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (tab bar underneath Settings)",
	},
	{
		id = "Trips <Button> @Window.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (tab bar underneath Settings)",
	},
	{
		id = "Wide <Button> @Phone.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (fold button underneath Settings)",
	},
	{
		id = "[circle] <Button> @Minimap.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (minimap button probed on home)",
	},
	{
		id = "[circle] <Button> @Window.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (window header buttons probed on home)",
	},
	{
		id = "[signal] <Frame> @Phone.lua",
		on = "settings_sound",
		skip = "covered by settings.panel (signal bars underneath Settings)",
	},
}
