-- Regression tests for Pi Batch C fixes (2.9.2).
local T = ...
local sub = T.dir .. "/v292/pi_c"
local files = {
	"drive_queue_test.lua",
	"drive_team_test.lua",
	"core_stats_test.lua",
	"fx_effects_test.lua",
	"ui_driver_console_test.lua",
	"ui_moments_test.lua",
	"drive_net_test.lua",
	"drive_places_test.lua",
	"ui_driver_crew_test.lua",
	"ui_driver_mini_test.lua",
	"ui_settings_rows_test.lua",
	"ui_map_pins_test.lua",
}
for _, name in ipairs(files) do
	assert(loadfile(sub .. "/" .. name))(T)
end
