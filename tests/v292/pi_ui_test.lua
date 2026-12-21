-- Track T5-Pi-UI proof tests (Pi bug hunt, 2.9.2).
local T = ...
local base = T.dir .. "/v292/pi/"
local files = {
	"ui_bug_test.lua",
	"ui_driver_decide_test.lua",
	"ui_driver_reach_test.lua",
	"ui_kit_test.lua",
	"ui_rider_flightmap_test.lua",
	"ui_rider_home_test.lua",
	"ui_tips_test.lua",
	"ui_weekly_test.lua",
	"ui_driver_screens_test.lua",
	"ui_eats_offer_test.lua",
	"ui_flightpins_test.lua",
	"ui_map_route_test.lua",
	"ui_minimap_test.lua",
	"ui_rider_done_test.lua",
	"ui_rider_listbar_test.lua",
	"ui_rider_searoute_test.lua",
	"ui_whatsnew_test.lua",
	"ui_window_test.lua",
}
for _, name in ipairs(files) do
	assert(loadfile(base .. name))(T)
end
