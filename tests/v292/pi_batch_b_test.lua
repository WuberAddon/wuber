-- Loader for Pi Batch B proof tests under tests/v292/pi/
local T = ...
local base = T.dir .. "/v292/pi/"
local files = {
	"ui_secure_test.lua",
	"net_driver_list_test.lua",
	"ui_settings_panel_test.lua",
	"drive_cut_test.lua",
	"drive_log_test.lua",
	"ui_driver_earnings_test.lua",
	"core_runtime_test.lua",
	"ui_driver_demand_test.lua",
	"ui_driver_state_test.lua",
}
for _, name in ipairs(files) do
	assert(loadfile(base .. name))(T)
end
