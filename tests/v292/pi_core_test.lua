-- Loader for T4-Pi-CoreStowEatsFX proof tests under tests/v292/pi/
local T = ...
local files = {
	"core_base_seedlist_test.lua",
	"stow_games_swap_resume_test.lua",
	"core_flights_reopen_test.lua",
	"core_perf_session_test.lua",
	"core_locale_positional_test.lua",
	"eats_items_rank_swap_test.lua",
	"eats_mage_ask_gap_test.lua",
	"eats_order_timeout_test.lua",
	"fx_emblem_nil_riders_test.lua",
	"fx_moments_thanks_combat_test.lua",
	"stow_here_watch_dup_test.lua",
	"theme_anim_reduce_motion_test.lua",
	"theme_widgets_pill_hide_test.lua",
	"fx_living_motion_reentry_test.lua",
	"fx_living_particles_detach_test.lua",
}
for _, name in ipairs(files) do
	assert(loadfile(T.dir .. "/v292/pi/" .. name))(T)
end
