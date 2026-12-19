-- tests/buttons/probes/TODO.lua: tour-screen controls with no probe row in tests/buttons/probes/*.lua yet.
-- Settings controls (@Rows.lua, @Panel.lua, @Find.lua on settings* / simple_settings* screens)
-- are covered by the existing settings gate in tests/buttons/google_b2_settings_probe_test.lua.
return {
	settingsGate = "tests/buttons/google_b2_settings_probe_test.lua",
	{ id = "[signal] <Frame> @Phone.lua", screen = "drivers_online_real" },
	{ id = "Wide <Button> @Phone.lua", screen = "drivers_online_real" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "drivers_online_real" },
	{ id = "[circle] <Button> @Window.lua", screen = "drivers_online_real" },
	{ id = "Ride <Button> @Window.lua", screen = "drivers_online_real" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "drivers_online_real" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "Tell me <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "Why? <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "Trips <Button> @Window.lua", screen = "drivers_online_real" },
	{ id = "Clickers <Button> @Window.lua", screen = "drivers_online_real" },
	{ id = "Drive <Button> @Window.lua", screen = "drivers_online_real" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "drivers_online_real" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_search" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_search" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_search" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_search" },
	{ id = "Ride <Button> @Window.lua", screen = "home_search" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_search" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_search" },
	{ id = "Why? <Button> @Home.lua", screen = "home_search" },
	{ id = "Trips <Button> @Window.lua", screen = "home_search" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_search" },
	{ id = "Drive <Button> @Window.lua", screen = "home_search" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_search" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_empty" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "home_empty" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_empty" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_empty" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_empty" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_empty" },
	{ id = "Why? <Button> @Home.lua", screen = "home_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "home_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "home_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_empty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_bounty" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_bounty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_bounty" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_bounty" },
	{ id = "Ride <Button> @Window.lua", screen = "home_bounty" },
	{ id = "[circle] <Button> @Cards.lua", screen = "home_bounty" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_bounty" },
	{ id = "Trips <Button> @Window.lua", screen = "home_bounty" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_bounty" },
	{ id = "Drive <Button> @Window.lua", screen = "home_bounty" },
	{ id = "All <Button> @Home.lua", screen = "home_bounty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_bounty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "worldmap" },
	{ id = "Wide <Button> @Phone.lua", screen = "worldmap" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "worldmap" },
	{ id = "[circle] <Button> @Window.lua", screen = "worldmap" },
	{ id = "Ride <Button> @Window.lua", screen = "worldmap" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "worldmap" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "worldmap" },
	{ id = "Tell me <Button> @Home.lua", screen = "worldmap" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "worldmap" },
	{ id = "Why? <Button> @Home.lua", screen = "worldmap" },
	{ id = "Trips <Button> @Window.lua", screen = "worldmap" },
	{ id = "Clickers <Button> @Window.lua", screen = "worldmap" },
	{ id = "Drive <Button> @Window.lua", screen = "worldmap" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "worldmap" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm" },
	{ id = "Wide <Button> @Phone.lua", screen = "confirm" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm" },
	{ id = "[circle] <Button> @Window.lua", screen = "confirm" },
	{ id = "Ride <Button> @Window.lua", screen = "confirm" },
	{ id = "Trips <Button> @Window.lua", screen = "confirm" },
	{ id = "Clickers <Button> @Window.lua", screen = "confirm" },
	{ id = "Drive <Button> @Window.lua", screen = "confirm" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "portal" },
	{ id = "Wide <Button> @Phone.lua", screen = "portal" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "portal" },
	{ id = "[circle] <Button> @Window.lua", screen = "portal" },
	{ id = "Ride <Button> @Window.lua", screen = "portal" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "portal" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "portal" },
	{ id = "Tell me <Button> @Home.lua", screen = "portal" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "portal" },
	{ id = "Why? <Button> @Home.lua", screen = "portal" },
	{ id = "Trips <Button> @Window.lua", screen = "portal" },
	{ id = "Clickers <Button> @Window.lua", screen = "portal" },
	{ id = "Drive <Button> @Window.lua", screen = "portal" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "portal" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "portal_founder" },
	{ id = "Wide <Button> @Phone.lua", screen = "portal_founder" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "portal_founder" },
	{ id = "[circle] <Button> @Window.lua", screen = "portal_founder" },
	{ id = "Ride <Button> @Window.lua", screen = "portal_founder" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "portal_founder" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "portal_founder" },
	{ id = "Tell me <Button> @Home.lua", screen = "portal_founder" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "portal_founder" },
	{ id = "Why? <Button> @Home.lua", screen = "portal_founder" },
	{ id = "Trips <Button> @Window.lua", screen = "portal_founder" },
	{ id = "Clickers <Button> @Window.lua", screen = "portal_founder" },
	{ id = "Drive <Button> @Window.lua", screen = "portal_founder" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "portal_founder" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "tracker" },
	{ id = "Wide <Button> @Phone.lua", screen = "tracker" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "tracker" },
	{ id = "[circle] <Button> @Window.lua", screen = "tracker" },
	{ id = "Ride <Button> @Window.lua", screen = "tracker" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "tracker" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "tracker" },
	{ id = "Tell me <Button> @Home.lua", screen = "tracker" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "tracker" },
	{ id = "Why? <Button> @Home.lua", screen = "tracker" },
	{ id = "Trips <Button> @Window.lua", screen = "tracker" },
	{ id = "Clickers <Button> @Window.lua", screen = "tracker" },
	{ id = "Drive <Button> @Window.lua", screen = "tracker" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "tracker" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "pass_rider" },
	{ id = "Wide <Button> @Phone.lua", screen = "pass_rider" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "pass_rider" },
	{ id = "[circle] <Button> @Window.lua", screen = "pass_rider" },
	{ id = "Ride <Button> @Window.lua", screen = "pass_rider" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "pass_rider" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "pass_rider" },
	{ id = "Tell me <Button> @Home.lua", screen = "pass_rider" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "pass_rider" },
	{ id = "Why? <Button> @Home.lua", screen = "pass_rider" },
	{ id = "Trips <Button> @Window.lua", screen = "pass_rider" },
	{ id = "Clickers <Button> @Window.lua", screen = "pass_rider" },
	{ id = "Drive <Button> @Window.lua", screen = "pass_rider" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "pass_rider" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "pay" },
	{ id = "Wide <Button> @Phone.lua", screen = "pay" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "pay" },
	{ id = "[circle] <Button> @Window.lua", screen = "pay" },
	{ id = "Ride <Button> @Window.lua", screen = "pay" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "pay" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "pay" },
	{ id = "Tell me <Button> @Home.lua", screen = "pay" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "pay" },
	{ id = "Why? <Button> @Home.lua", screen = "pay" },
	{ id = "Trips <Button> @Window.lua", screen = "pay" },
	{ id = "Clickers <Button> @Window.lua", screen = "pay" },
	{ id = "Drive <Button> @Window.lua", screen = "pay" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "pay" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "arrived" },
	{ id = "Wide <Button> @Phone.lua", screen = "arrived" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "arrived" },
	{ id = "[circle] <Button> @Window.lua", screen = "arrived" },
	{ id = "Ride <Button> @Window.lua", screen = "arrived" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "arrived" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "arrived" },
	{ id = "Tell me <Button> @Home.lua", screen = "arrived" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "arrived" },
	{ id = "Why? <Button> @Home.lua", screen = "arrived" },
	{ id = "Trips <Button> @Window.lua", screen = "arrived" },
	{ id = "Clickers <Button> @Window.lua", screen = "arrived" },
	{ id = "Drive <Button> @Window.lua", screen = "arrived" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "arrived" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "pay_trade" },
	{ id = "Wide <Button> @Phone.lua", screen = "pay_trade" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "pay_trade" },
	{ id = "[circle] <Button> @Window.lua", screen = "pay_trade" },
	{ id = "Ride <Button> @Window.lua", screen = "pay_trade" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "pay_trade" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "pay_trade" },
	{ id = "Tell me <Button> @Home.lua", screen = "pay_trade" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "pay_trade" },
	{ id = "Why? <Button> @Home.lua", screen = "pay_trade" },
	{ id = "Trips <Button> @Window.lua", screen = "pay_trade" },
	{ id = "Clickers <Button> @Window.lua", screen = "pay_trade" },
	{ id = "Drive <Button> @Window.lua", screen = "pay_trade" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "pay_trade" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "stranger" },
	{ id = "Wide <Button> @Phone.lua", screen = "stranger" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "stranger" },
	{ id = "[circle] <Button> @Window.lua", screen = "stranger" },
	{ id = "Ride <Button> @Window.lua", screen = "stranger" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "stranger" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "stranger" },
	{ id = "Tell me <Button> @Home.lua", screen = "stranger" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "stranger" },
	{ id = "Why? <Button> @Home.lua", screen = "stranger" },
	{ id = "Trips <Button> @Window.lua", screen = "stranger" },
	{ id = "Clickers <Button> @Window.lua", screen = "stranger" },
	{ id = "Drive <Button> @Window.lua", screen = "stranger" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "stranger" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "done_paid" },
	{ id = "Wide <Button> @Phone.lua", screen = "done_paid" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "done_paid" },
	{ id = "[circle] <Button> @Window.lua", screen = "done_paid" },
	{ id = "Ride <Button> @Window.lua", screen = "done_paid" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "done_paid" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "done_paid" },
	{ id = "Tell me <Button> @Home.lua", screen = "done_paid" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "done_paid" },
	{ id = "Why? <Button> @Home.lua", screen = "done_paid" },
	{ id = "Trips <Button> @Window.lua", screen = "done_paid" },
	{ id = "Clickers <Button> @Window.lua", screen = "done_paid" },
	{ id = "Drive <Button> @Window.lua", screen = "done_paid" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "done_paid" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "done_unpaid" },
	{ id = "Wide <Button> @Phone.lua", screen = "done_unpaid" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "done_unpaid" },
	{ id = "[circle] <Button> @Window.lua", screen = "done_unpaid" },
	{ id = "Ride <Button> @Window.lua", screen = "done_unpaid" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "done_unpaid" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "Tell me <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "Why? <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "Trips <Button> @Window.lua", screen = "done_unpaid" },
	{ id = "Clickers <Button> @Window.lua", screen = "done_unpaid" },
	{ id = "Drive <Button> @Window.lua", screen = "done_unpaid" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "done_unpaid" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "raincheck" },
	{ id = "Wide <Button> @Phone.lua", screen = "raincheck" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "raincheck" },
	{ id = "[circle] <Button> @Window.lua", screen = "raincheck" },
	{ id = "Ride <Button> @Window.lua", screen = "raincheck" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "raincheck" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "raincheck" },
	{ id = "Tell me <Button> @Home.lua", screen = "raincheck" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "raincheck" },
	{ id = "Why? <Button> @Home.lua", screen = "raincheck" },
	{ id = "Trips <Button> @Window.lua", screen = "raincheck" },
	{ id = "Clickers <Button> @Window.lua", screen = "raincheck" },
	{ id = "Drive <Button> @Window.lua", screen = "raincheck" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "raincheck" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "trips" },
	{ id = "Wide <Button> @Phone.lua", screen = "trips" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "trips" },
	{ id = "[circle] <Button> @Window.lua", screen = "trips" },
	{ id = "Ride <Button> @Window.lua", screen = "trips" },
	{ id = "Trips <Button> @Window.lua", screen = "trips" },
	{ id = "Clickers <Button> @Window.lua", screen = "trips" },
	{ id = "Drive <Button> @Window.lua", screen = "trips" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "trips" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wrapped" },
	{ id = "Wide <Button> @Phone.lua", screen = "wrapped" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wrapped" },
	{ id = "[circle] <Button> @Window.lua", screen = "wrapped" },
	{ id = "Ride <Button> @Window.lua", screen = "wrapped" },
	{ id = "Trips <Button> @Window.lua", screen = "wrapped" },
	{ id = "Clickers <Button> @Window.lua", screen = "wrapped" },
	{ id = "Drive <Button> @Window.lua", screen = "wrapped" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wrapped" },
	{ id = "[circle] <Button> @Trips.lua", screen = "wrapped" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wrapped_summary" },
	{ id = "Wide <Button> @Phone.lua", screen = "wrapped_summary" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wrapped_summary" },
	{ id = "[circle] <Button> @Window.lua", screen = "wrapped_summary" },
	{ id = "Ride <Button> @Window.lua", screen = "wrapped_summary" },
	{ id = "Trips <Button> @Window.lua", screen = "wrapped_summary" },
	{ id = "Clickers <Button> @Window.lua", screen = "wrapped_summary" },
	{ id = "Drive <Button> @Window.lua", screen = "wrapped_summary" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wrapped_summary" },
	{ id = "[circle] <Button> @Trips.lua", screen = "wrapped_summary" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "button_summoning" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "button_summoning" },
	{ id = "Wide <Button> @Phone.lua", screen = "button_summoning" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "button_summoning" },
	{ id = "[circle] <Button> @Window.lua", screen = "button_summoning" },
	{ id = "Ride <Button> @Window.lua", screen = "button_summoning" },
	{ id = "Trips <Button> @Window.lua", screen = "button_summoning" },
	{ id = "Clickers <Button> @Window.lua", screen = "button_summoning" },
	{ id = "Drive <Button> @Window.lua", screen = "button_summoning" },
	{ id = "Sell summons <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Raid summons <Button> @Build.lua", screen = "button_summoning" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "button_summoning" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "button_summoning" },
	{ id = "Open <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Pause <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Advertise <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Crew <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Messages <Button> @Build.lua", screen = "button_summoning" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "button_summoning" },
	{ id = "Closed <Button> @Button.lua", screen = "button_summoning" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "button_portal" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "button_portal" },
	{ id = "Wide <Button> @Phone.lua", screen = "button_portal" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "button_portal" },
	{ id = "[circle] <Button> @Window.lua", screen = "button_portal" },
	{ id = "Ride <Button> @Window.lua", screen = "button_portal" },
	{ id = "Trips <Button> @Window.lua", screen = "button_portal" },
	{ id = "Clickers <Button> @Window.lua", screen = "button_portal" },
	{ id = "Drive <Button> @Window.lua", screen = "button_portal" },
	{ id = "Sell summons <Button> @Build.lua", screen = "button_portal" },
	{ id = "Raid summons <Button> @Build.lua", screen = "button_portal" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "button_portal" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "button_portal" },
	{ id = "Open <Button> @Build.lua", screen = "button_portal" },
	{ id = "Pause <Button> @Build.lua", screen = "button_portal" },
	{ id = "Advertise <Button> @Build.lua", screen = "button_portal" },
	{ id = "Crew <Button> @Build.lua", screen = "button_portal" },
	{ id = "Messages <Button> @Build.lua", screen = "button_portal" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "button_portal" },
	{ id = "Closed <Button> @Button.lua", screen = "button_portal" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "button_waiting" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "button_waiting" },
	{ id = "Wide <Button> @Phone.lua", screen = "button_waiting" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "button_waiting" },
	{ id = "[circle] <Button> @Window.lua", screen = "button_waiting" },
	{ id = "Ride <Button> @Window.lua", screen = "button_waiting" },
	{ id = "Trips <Button> @Window.lua", screen = "button_waiting" },
	{ id = "Clickers <Button> @Window.lua", screen = "button_waiting" },
	{ id = "Drive <Button> @Window.lua", screen = "button_waiting" },
	{ id = "Sell summons <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Raid summons <Button> @Build.lua", screen = "button_waiting" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "button_waiting" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "button_waiting" },
	{ id = "Open <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Pause <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Advertise <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Crew <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Messages <Button> @Build.lua", screen = "button_waiting" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "button_waiting" },
	{ id = "Closed <Button> @Button.lua", screen = "button_waiting" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_closed" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_closed" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_closed" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_closed" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_closed" },
	{ id = "Ride <Button> @Window.lua", screen = "console_closed" },
	{ id = "Trips <Button> @Window.lua", screen = "console_closed" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_closed" },
	{ id = "Drive <Button> @Window.lua", screen = "console_closed" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_closed" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_closed" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_closed" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_closed" },
	{ id = "Open <Button> @Build.lua", screen = "console_closed" },
	{ id = "Pause <Button> @Build.lua", screen = "console_closed" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_closed" },
	{ id = "Crew <Button> @Build.lua", screen = "console_closed" },
	{ id = "Messages <Button> @Build.lua", screen = "console_closed" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_closed" },
	{ id = "Closed <Button> @Button.lua", screen = "console_closed" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "menu_chat" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "menu_chat" },
	{ id = "[circle] <Button> @Window.lua", screen = "menu_chat" },
	{ id = "Ride <Button> @Window.lua", screen = "menu_chat" },
	{ id = "Trips <Button> @Window.lua", screen = "menu_chat" },
	{ id = "Clickers <Button> @Window.lua", screen = "menu_chat" },
	{ id = "Drive <Button> @Window.lua", screen = "menu_chat" },
	{ id = "Sell summons <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Raid summons <Button> @Build.lua", screen = "menu_chat" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "menu_chat" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "menu_chat" },
	{ id = "Closed <Frame> @Build.lua", screen = "menu_chat" },
	{ id = "Open <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Pause <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Advertise <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Crew <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Messages <Button> @Build.lua", screen = "menu_chat" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "menu_chat" },
	{ id = "Rider <Frame> @Sheets.lua", screen = "menu_chat" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "menu_chat" },
	{ id = "Mark as paid <Button> @Sheets.lua", screen = "menu_chat" },
	{ id = "Not a rider (a helper) <Button> @Sheets.lua", screen = "menu_chat" },
	{ id = "Take off the list <Button> @Sheets.lua", screen = "menu_chat" },
	{ id = "Block... <Button> @Sheets.lua", screen = "menu_chat" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "note" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "note" },
	{ id = "[circle] <Button> @Window.lua", screen = "note" },
	{ id = "Ride <Button> @Window.lua", screen = "note" },
	{ id = "Trips <Button> @Window.lua", screen = "note" },
	{ id = "Clickers <Button> @Window.lua", screen = "note" },
	{ id = "Drive <Button> @Window.lua", screen = "note" },
	{ id = "Sell summons <Button> @Build.lua", screen = "note" },
	{ id = "Raid summons <Button> @Build.lua", screen = "note" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "note" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "note" },
	{ id = "Open <Button> @Build.lua", screen = "note" },
	{ id = "Pause <Button> @Build.lua", screen = "note" },
	{ id = "Advertise <Button> @Build.lua", screen = "note" },
	{ id = "Crew <Button> @Build.lua", screen = "note" },
	{ id = "Messages <Button> @Build.lua", screen = "note" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "note" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "row_marks" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "row_marks" },
	{ id = "Wide <Button> @Phone.lua", screen = "row_marks" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "row_marks" },
	{ id = "[circle] <Button> @Window.lua", screen = "row_marks" },
	{ id = "Ride <Button> @Window.lua", screen = "row_marks" },
	{ id = "Trips <Button> @Window.lua", screen = "row_marks" },
	{ id = "Clickers <Button> @Window.lua", screen = "row_marks" },
	{ id = "Drive <Button> @Window.lua", screen = "row_marks" },
	{ id = "Sell summons <Button> @Build.lua", screen = "row_marks" },
	{ id = "Raid summons <Button> @Build.lua", screen = "row_marks" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "row_marks" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "row_marks" },
	{ id = "Open <Button> @Build.lua", screen = "row_marks" },
	{ id = "Pause <Button> @Build.lua", screen = "row_marks" },
	{ id = "Advertise <Button> @Build.lua", screen = "row_marks" },
	{ id = "Crew <Button> @Build.lua", screen = "row_marks" },
	{ id = "Messages <Button> @Build.lua", screen = "row_marks" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "row_marks" },
	{ id = "Closed <Button> @Button.lua", screen = "row_marks" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "pass_driver" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "pass_driver" },
	{ id = "Wide <Button> @Phone.lua", screen = "pass_driver" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "pass_driver" },
	{ id = "[circle] <Button> @Window.lua", screen = "pass_driver" },
	{ id = "Ride <Button> @Window.lua", screen = "pass_driver" },
	{ id = "Trips <Button> @Window.lua", screen = "pass_driver" },
	{ id = "Clickers <Button> @Window.lua", screen = "pass_driver" },
	{ id = "Drive <Button> @Window.lua", screen = "pass_driver" },
	{ id = "Sell summons <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Raid summons <Button> @Build.lua", screen = "pass_driver" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "pass_driver" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "pass_driver" },
	{ id = "Open <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Pause <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Advertise <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Crew <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Messages <Button> @Build.lua", screen = "pass_driver" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "pass_driver" },
	{ id = "Closed <Button> @Button.lua", screen = "pass_driver" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "customers" },
	{ id = "Wide <Button> @Phone.lua", screen = "customers" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "customers" },
	{ id = "[circle] <Button> @Window.lua", screen = "customers" },
	{ id = "Ride <Button> @Window.lua", screen = "customers" },
	{ id = "Trips <Button> @Window.lua", screen = "customers" },
	{ id = "Clickers <Button> @Window.lua", screen = "customers" },
	{ id = "Drive <Button> @Window.lua", screen = "customers" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "customers" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "customers_queued" },
	{ id = "Wide <Button> @Phone.lua", screen = "customers_queued" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "customers_queued" },
	{ id = "[circle] <Button> @Window.lua", screen = "customers_queued" },
	{ id = "Ride <Button> @Window.lua", screen = "customers_queued" },
	{ id = "Trips <Button> @Window.lua", screen = "customers_queued" },
	{ id = "Clickers <Button> @Window.lua", screen = "customers_queued" },
	{ id = "Drive <Button> @Window.lua", screen = "customers_queued" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "customers_queued" },
	{ id = "[circle] <Button> @Screens.lua", screen = "customers_queued" },
	{ id = "Search by name <Frame> @Customers.lua", screen = "customers_queued" },
	{ id = "(no label) Customers.lua <EditBox> @Customers.lua", screen = "customers_queued" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "crew" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "crew" },
	{ id = "[circle] <Button> @Window.lua", screen = "crew" },
	{ id = "Ride <Button> @Window.lua", screen = "crew" },
	{ id = "Trips <Button> @Window.lua", screen = "crew" },
	{ id = "Clickers <Button> @Window.lua", screen = "crew" },
	{ id = "Drive <Button> @Window.lua", screen = "crew" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "crew" },
	{ id = "[circle] <Button> @Screens.lua", screen = "crew" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wizard_notlock" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wizard_notlock" },
	{ id = "Wide <Button> @Phone.lua", screen = "wizard_notlock" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wizard_notlock" },
	{ id = "[circle] <Button> @Window.lua", screen = "wizard_notlock" },
	{ id = "Ride <Button> @Window.lua", screen = "wizard_notlock" },
	{ id = "Trips <Button> @Window.lua", screen = "wizard_notlock" },
	{ id = "Clickers <Button> @Window.lua", screen = "wizard_notlock" },
	{ id = "Drive <Button> @Window.lua", screen = "wizard_notlock" },
	{ id = "Sell summons <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Raid summons <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "wizard_notlock" },
	{ id = "Open <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Pause <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Advertise <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Crew <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Messages <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wizard_notlock" },
	{ id = "Closed <Button> @Button.lua", screen = "wizard_notlock" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wizard_summoner" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wizard_summoner" },
	{ id = "Wide <Button> @Phone.lua", screen = "wizard_summoner" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wizard_summoner" },
	{ id = "[circle] <Button> @Window.lua", screen = "wizard_summoner" },
	{ id = "Ride <Button> @Window.lua", screen = "wizard_summoner" },
	{ id = "Trips <Button> @Window.lua", screen = "wizard_summoner" },
	{ id = "Clickers <Button> @Window.lua", screen = "wizard_summoner" },
	{ id = "Drive <Button> @Window.lua", screen = "wizard_summoner" },
	{ id = "Sell summons <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Raid summons <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "wizard_summoner" },
	{ id = "Open <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Pause <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Advertise <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Crew <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Messages <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wizard_summoner" },
	{ id = "Closed <Button> @Button.lua", screen = "wizard_summoner" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "demand" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "demand" },
	{ id = "Wide <Button> @Phone.lua", screen = "demand" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "demand" },
	{ id = "[circle] <Button> @Window.lua", screen = "demand" },
	{ id = "Ride <Button> @Window.lua", screen = "demand" },
	{ id = "Trips <Button> @Window.lua", screen = "demand" },
	{ id = "Clickers <Button> @Window.lua", screen = "demand" },
	{ id = "Drive <Button> @Window.lua", screen = "demand" },
	{ id = "Sell summons <Button> @Build.lua", screen = "demand" },
	{ id = "Raid summons <Button> @Build.lua", screen = "demand" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "demand" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "demand" },
	{ id = "Open <Button> @Build.lua", screen = "demand" },
	{ id = "Pause <Button> @Build.lua", screen = "demand" },
	{ id = "Advertise <Button> @Build.lua", screen = "demand" },
	{ id = "Crew <Button> @Build.lua", screen = "demand" },
	{ id = "Messages <Button> @Build.lua", screen = "demand" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "demand" },
	{ id = "Closed <Button> @Button.lua", screen = "demand" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "pvp" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "pvp" },
	{ id = "Wide <Button> @Phone.lua", screen = "pvp" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "pvp" },
	{ id = "[circle] <Button> @Window.lua", screen = "pvp" },
	{ id = "Ride <Button> @Window.lua", screen = "pvp" },
	{ id = "Trips <Button> @Window.lua", screen = "pvp" },
	{ id = "Clickers <Button> @Window.lua", screen = "pvp" },
	{ id = "Drive <Button> @Window.lua", screen = "pvp" },
	{ id = "Sell summons <Button> @Build.lua", screen = "pvp" },
	{ id = "Raid summons <Button> @Build.lua", screen = "pvp" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "pvp" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "pvp" },
	{ id = "Open <Button> @Build.lua", screen = "pvp" },
	{ id = "Pause <Button> @Build.lua", screen = "pvp" },
	{ id = "Advertise <Button> @Build.lua", screen = "pvp" },
	{ id = "Crew <Button> @Build.lua", screen = "pvp" },
	{ id = "Messages <Button> @Build.lua", screen = "pvp" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "pvp" },
	{ id = "Closed <Button> @Button.lua", screen = "pvp" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "raid" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "raid" },
	{ id = "Wide <Button> @Phone.lua", screen = "raid" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "raid" },
	{ id = "[circle] <Button> @Window.lua", screen = "raid" },
	{ id = "Ride <Button> @Window.lua", screen = "raid" },
	{ id = "Trips <Button> @Window.lua", screen = "raid" },
	{ id = "Clickers <Button> @Window.lua", screen = "raid" },
	{ id = "Drive <Button> @Window.lua", screen = "raid" },
	{ id = "Sell summons <Button> @Build.lua", screen = "raid" },
	{ id = "Raid summons <Button> @Build.lua", screen = "raid" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "raid" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "raid" },
	{ id = "Open <Button> @Build.lua", screen = "raid" },
	{ id = "Pause <Button> @Build.lua", screen = "raid" },
	{ id = "Advertise <Button> @Build.lua", screen = "raid" },
	{ id = "Crew <Button> @Build.lua", screen = "raid" },
	{ id = "Messages <Button> @Build.lua", screen = "raid" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "raid" },
	{ id = "Closed <Button> @Button.lua", screen = "raid" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "earnings" },
	{ id = "Wide <Button> @Phone.lua", screen = "earnings" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "earnings" },
	{ id = "[circle] <Button> @Window.lua", screen = "earnings" },
	{ id = "Ride <Button> @Window.lua", screen = "earnings" },
	{ id = "Trips <Button> @Window.lua", screen = "earnings" },
	{ id = "Clickers <Button> @Window.lua", screen = "earnings" },
	{ id = "Drive <Button> @Window.lua", screen = "earnings" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "earnings" },
	{ id = "[color] <Button> @Earnings.lua", screen = "earnings" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "earnings_heatmap" },
	{ id = "Wide <Button> @Phone.lua", screen = "earnings_heatmap" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "earnings_heatmap" },
	{ id = "[circle] <Button> @Window.lua", screen = "earnings_heatmap" },
	{ id = "Ride <Button> @Window.lua", screen = "earnings_heatmap" },
	{ id = "Trips <Button> @Window.lua", screen = "earnings_heatmap" },
	{ id = "Clickers <Button> @Window.lua", screen = "earnings_heatmap" },
	{ id = "Drive <Button> @Window.lua", screen = "earnings_heatmap" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "earnings_heatmap" },
	{ id = "[circle] <Button> @Screens.lua", screen = "earnings_heatmap" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "earnings_tips" },
	{ id = "Wide <Button> @Phone.lua", screen = "earnings_tips" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "earnings_tips" },
	{ id = "[circle] <Button> @Window.lua", screen = "earnings_tips" },
	{ id = "Ride <Button> @Window.lua", screen = "earnings_tips" },
	{ id = "Trips <Button> @Window.lua", screen = "earnings_tips" },
	{ id = "Clickers <Button> @Window.lua", screen = "earnings_tips" },
	{ id = "Drive <Button> @Window.lua", screen = "earnings_tips" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "earnings_tips" },
	{ id = "[circle] <Button> @Screens.lua", screen = "earnings_tips" },
	{ id = "[color] <Button> @Earnings.lua", screen = "earnings_tips" },
	{ id = "Reset stats <Button> @Earnings.lua", screen = "earnings_tips" },
	{ id = "[circle] <Slider> @Earnings.lua", screen = "earnings_tips" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "earnings_empty" },
	{ id = "Wide <Button> @Phone.lua", screen = "earnings_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "earnings_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "earnings_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "earnings_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "earnings_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "earnings_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "earnings_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "earnings_empty" },
	{ id = "[circle] <Button> @Screens.lua", screen = "earnings_empty" },
	{ id = "Today <Button> @Earnings.lua", screen = "earnings_empty" },
	{ id = "7 days <Button> @Earnings.lua", screen = "earnings_empty" },
	{ id = "30 days <Button> @Earnings.lua", screen = "earnings_empty" },
	{ id = "[color] <Button> @Earnings.lua", screen = "earnings_empty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "messages" },
	{ id = "Wide <Button> @Phone.lua", screen = "messages" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "messages" },
	{ id = "[circle] <Button> @Window.lua", screen = "messages" },
	{ id = "Ride <Button> @Window.lua", screen = "messages" },
	{ id = "Trips <Button> @Window.lua", screen = "messages" },
	{ id = "Clickers <Button> @Window.lua", screen = "messages" },
	{ id = "Drive <Button> @Window.lua", screen = "messages" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "messages" },
	{ id = "[circle] <Button> @Screens.lua", screen = "messages" },
	{ id = "Greeting <Button> @Messages.lua", screen = "messages" },
	{ id = "Price <Button> @Messages.lua", screen = "messages" },
	{ id = "Offer <Button> @Messages.lua", screen = "messages" },
	{ id = "You're next <Button> @Messages.lua", screen = "messages" },
	{ id = "Welcome, please pay <Button> @Messages.lua", screen = "messages" },
	{ id = "Thanks <Button> @Messages.lua", screen = "messages" },
	{ id = "Thanks for the tip <Button> @Messages.lua", screen = "messages" },
	{ id = "Paid too little <Button> @Messages.lua", screen = "messages" },
	{ id = "Already in a group <Button> @Messages.lua", screen = "messages" },
	{ id = "Blocked <Button> @Messages.lua", screen = "messages" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "messages_edit" },
	{ id = "Wide <Button> @Phone.lua", screen = "messages_edit" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "messages_edit" },
	{ id = "[circle] <Button> @Window.lua", screen = "messages_edit" },
	{ id = "Ride <Button> @Window.lua", screen = "messages_edit" },
	{ id = "Trips <Button> @Window.lua", screen = "messages_edit" },
	{ id = "Clickers <Button> @Window.lua", screen = "messages_edit" },
	{ id = "Drive <Button> @Window.lua", screen = "messages_edit" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "messages_edit" },
	{ id = "[circle] <Button> @Screens.lua", screen = "messages_edit" },
	{ id = "(long text) <Frame> @Messages.lua", screen = "messages_edit" },
	{ id = "(long text) <EditBox> @Messages.lua", screen = "messages_edit" },
	{ id = "{name} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{price} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{dest} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{service} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{guild} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{keyword} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{paid} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{due} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{reason} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{payto} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{places} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{summoner} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "{caster} <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "Reset to default <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "Save <Button> @Messages.lua", screen = "messages_edit" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings" },
	{ id = "Ride <Button> @Window.lua", screen = "settings" },
	{ id = "Trips <Button> @Window.lua", screen = "settings" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings" },
	{ id = "Drive <Button> @Window.lua", screen = "settings" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_driving" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_driving" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_driving" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_driving" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_driving" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_driving" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_driving" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_driving" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_driving" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_search" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_search" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_search" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_search" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_search" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_search" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_search" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_search" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_search" },
	{ id = "(long text) <Button> @Toasts.lua", screen = "settings_search_pay" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_search_pay" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_search_pay" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_search_pay" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_search_pay" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_search_pay" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_search_pay" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_search_pay" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_search_pay" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_search_pay" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_nomatch" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_nomatch" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_nomatch" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_nomatch" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_nomatch" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_nomatch" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_nomatch" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_nomatch" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_nomatch" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_opened" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_opened" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_opened" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_opened" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_opened" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_opened" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_opened" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_opened" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_opened" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_invite" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_invite" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_invite" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_invite" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_invite" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_invite" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_invite" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_invite" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_invite" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_invite_warning" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_invite_warning" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_invite_warning" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_invite_warning" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_invite_warning" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_invite_warning" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_invite_warning" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_invite_warning" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_invite_warning" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "help" },
	{ id = "Wide <Button> @Phone.lua", screen = "help" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "help" },
	{ id = "[circle] <Button> @Window.lua", screen = "help" },
	{ id = "Ride <Button> @Window.lua", screen = "help" },
	{ id = "Trips <Button> @Window.lua", screen = "help" },
	{ id = "Clickers <Button> @Window.lua", screen = "help" },
	{ id = "Drive <Button> @Window.lua", screen = "help" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "help" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "help_bug" },
	{ id = "Wide <Button> @Phone.lua", screen = "help_bug" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "help_bug" },
	{ id = "[circle] <Button> @Window.lua", screen = "help_bug" },
	{ id = "Ride <Button> @Window.lua", screen = "help_bug" },
	{ id = "Trips <Button> @Window.lua", screen = "help_bug" },
	{ id = "Clickers <Button> @Window.lua", screen = "help_bug" },
	{ id = "Drive <Button> @Window.lua", screen = "help_bug" },
	{ id = "[circle] <Button> @Panel.lua", screen = "help_bug" },
	{ id = "Ask or search: how do I mute sounds? <Frame> @Find.lua", screen = "help_bug" },
	{ id = "(no label) Find.lua <EditBox> @Find.lua", screen = "help_bug" },
	{ id = "[pill] <Button> @Find.lua", screen = "help_bug" },
	{ id = "Riding <Button> @Find.lua", screen = "help_bug" },
	{ id = "Driving <Button> @Find.lua", screen = "help_bug" },
	{ id = "Map <Button> @Find.lua", screen = "help_bug" },
	{ id = "Sound and effects <Button> @Find.lua", screen = "help_bug" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "help_bug" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wuber_test" },
	{ id = "Wide <Button> @Phone.lua", screen = "wuber_test" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wuber_test" },
	{ id = "[circle] <Button> @Window.lua", screen = "wuber_test" },
	{ id = "Ride <Button> @Window.lua", screen = "wuber_test" },
	{ id = "Trips <Button> @Window.lua", screen = "wuber_test" },
	{ id = "Clickers <Button> @Window.lua", screen = "wuber_test" },
	{ id = "Drive <Button> @Window.lua", screen = "wuber_test" },
	{ id = "[circle] <Button> @Panel.lua", screen = "wuber_test" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wuber_test" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "bug_window" },
	{ id = "Wide <Button> @Phone.lua", screen = "bug_window" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "bug_window" },
	{ id = "[circle] <Button> @Window.lua", screen = "bug_window" },
	{ id = "Ride <Button> @Window.lua", screen = "bug_window" },
	{ id = "Trips <Button> @Window.lua", screen = "bug_window" },
	{ id = "Clickers <Button> @Window.lua", screen = "bug_window" },
	{ id = "Drive <Button> @Window.lua", screen = "bug_window" },
	{ id = "[circle] <Button> @Panel.lua", screen = "bug_window" },
	{ id = "Ask or search: how do I mute sounds? <Frame> @Find.lua", screen = "bug_window" },
	{ id = "(no label) Find.lua <EditBox> @Find.lua", screen = "bug_window" },
	{ id = "[pill] <Button> @Find.lua", screen = "bug_window" },
	{ id = "Riding <Button> @Find.lua", screen = "bug_window" },
	{ id = "Driving <Button> @Find.lua", screen = "bug_window" },
	{ id = "Map <Button> @Find.lua", screen = "bug_window" },
	{ id = "Sound and effects <Button> @Find.lua", screen = "bug_window" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "bug_window" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "bug_window" },
	{ id = "[circle] <Button> @Bug.lua", screen = "bug_window" },
	{ id = "What did you do, and what went wrong? <Frame> @Bug.lua", screen = "bug_window" },
	{ id = "(no label) Bug.lua <EditBox> @Bug.lua", screen = "bug_window" },
	{ id = "(long text) <Frame> @Bug.lua", screen = "bug_window" },
	{ id = "(long text) <EditBox> @Bug.lua", screen = "bug_window" },
	{ id = "Select all <Button> @Bug.lua", screen = "bug_window" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_open" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_paused" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_paused_queue" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_summon_sent" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_invited" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_arrived" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_queued" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_queued_member" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_summon" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_trade_accept" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_trade_accept_hand" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_trade_waiting" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_trade_offer" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_portal_click" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_crew_summons" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_crew_clicks" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_no_shards" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_lead" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_cantpause" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_combat" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_closed" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_raid_summon" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_raid_paused" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_raid_wants" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_raid_idle" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "float_raid_stopped" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "chat_home" },
	{ id = "Wide <Button> @Phone.lua", screen = "chat_home" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "chat_home" },
	{ id = "[circle] <Button> @Window.lua", screen = "chat_home" },
	{ id = "Ride <Button> @Window.lua", screen = "chat_home" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "chat_home" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "chat_home" },
	{ id = "Tell me <Button> @Home.lua", screen = "chat_home" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "chat_home" },
	{ id = "Why? <Button> @Home.lua", screen = "chat_home" },
	{ id = "Trips <Button> @Window.lua", screen = "chat_home" },
	{ id = "Clickers <Button> @Window.lua", screen = "chat_home" },
	{ id = "Drive <Button> @Window.lua", screen = "chat_home" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "chat_home" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "chat_float" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "tipcard" },
	{ id = "Wide <Button> @Phone.lua", screen = "tipcard" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "tipcard" },
	{ id = "[circle] <Button> @Window.lua", screen = "tipcard" },
	{ id = "Ride <Button> @Window.lua", screen = "tipcard" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "tipcard" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "tipcard" },
	{ id = "Tell me <Button> @Home.lua", screen = "tipcard" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "tipcard" },
	{ id = "Why? <Button> @Home.lua", screen = "tipcard" },
	{ id = "Trips <Button> @Window.lua", screen = "tipcard" },
	{ id = "Clickers <Button> @Window.lua", screen = "tipcard" },
	{ id = "Drive <Button> @Window.lua", screen = "tipcard" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "tipcard" },
	{ id = "Tip 3 of 13 <Frame> @Tips.lua", screen = "tipcard" },
	{ id = "[circle] <Button> @Tips.lua", screen = "tipcard" },
	{ id = "Show me <Button> @Tips.lua", screen = "tipcard" },
	{ id = "Don't show again <Button> @Tips.lua", screen = "tipcard" },
	{ id = "Next tip <Button> @Tips.lua", screen = "tipcard" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "worldmap_sea" },
	{ id = "Wide <Button> @Phone.lua", screen = "worldmap_sea" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "worldmap_sea" },
	{ id = "[circle] <Button> @Window.lua", screen = "worldmap_sea" },
	{ id = "Ride <Button> @Window.lua", screen = "worldmap_sea" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "worldmap_sea" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "Tell me <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "Why? <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "Trips <Button> @Window.lua", screen = "worldmap_sea" },
	{ id = "Clickers <Button> @Window.lua", screen = "worldmap_sea" },
	{ id = "Drive <Button> @Window.lua", screen = "worldmap_sea" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "worldmap_sea" },
	{ id = "Tip 3 of 13 <Frame> @Tips.lua", screen = "worldmap_sea" },
	{ id = "[circle] <Button> @Tips.lua", screen = "worldmap_sea" },
	{ id = "Show me <Button> @Tips.lua", screen = "worldmap_sea" },
	{ id = "Don't show again <Button> @Tips.lua", screen = "worldmap_sea" },
	{ id = "Next tip <Button> @Tips.lua", screen = "worldmap_sea" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_summons45" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_summons45" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_summons45" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_summons45" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_summons45" },
	{ id = "Ride <Button> @Window.lua", screen = "console_summons45" },
	{ id = "Trips <Button> @Window.lua", screen = "console_summons45" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_summons45" },
	{ id = "Drive <Button> @Window.lua", screen = "console_summons45" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_summons45" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_summons45" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_summons45" },
	{ id = "Open <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Pause <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Crew <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Messages <Button> @Build.lua", screen = "console_summons45" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_summons45" },
	{ id = "Closed <Button> @Button.lua", screen = "console_summons45" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_summons900" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_summons900" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_summons900" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_summons900" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_summons900" },
	{ id = "Ride <Button> @Window.lua", screen = "console_summons900" },
	{ id = "Trips <Button> @Window.lua", screen = "console_summons900" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_summons900" },
	{ id = "Drive <Button> @Window.lua", screen = "console_summons900" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_summons900" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_summons900" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_summons900" },
	{ id = "Open <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Pause <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Crew <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Messages <Button> @Build.lua", screen = "console_summons900" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_summons900" },
	{ id = "Closed <Button> @Button.lua", screen = "console_summons900" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_usual" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_usual" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_usual" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_usual" },
	{ id = "Ride <Button> @Window.lua", screen = "home_usual" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_usual" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_usual" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_usual" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_usual" },
	{ id = "Why? <Button> @Home.lua", screen = "home_usual" },
	{ id = "Trips <Button> @Window.lua", screen = "home_usual" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_usual" },
	{ id = "Drive <Button> @Window.lua", screen = "home_usual" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_usual" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "finding_grouped" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "finding_grouped" },
	{ id = "[circle] <Button> @Window.lua", screen = "finding_grouped" },
	{ id = "Ride <Button> @Window.lua", screen = "finding_grouped" },
	{ id = "Try another driver <Button> @Done.lua", screen = "finding_grouped" },
	{ id = "Trips <Button> @Window.lua", screen = "finding_grouped" },
	{ id = "Clickers <Button> @Window.lua", screen = "finding_grouped" },
	{ id = "Drive <Button> @Window.lua", screen = "finding_grouped" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "finding_grouped" },
	{ id = "! <Button> @Toasts.lua", screen = "finding_grouped" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "blocked_off" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "blocked_off" },
	{ id = "[circle] <Button> @Window.lua", screen = "blocked_off" },
	{ id = "Ride <Button> @Window.lua", screen = "blocked_off" },
	{ id = "Trips <Button> @Window.lua", screen = "blocked_off" },
	{ id = "Clickers <Button> @Window.lua", screen = "blocked_off" },
	{ id = "Drive <Button> @Window.lua", screen = "blocked_off" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "blocked_off" },
	{ id = "! <Button> @Toasts.lua", screen = "blocked_off" },
	{ id = "[circle] <Button> @Screens.lua", screen = "blocked_off" },
	{ id = "Search by name <Frame> @Messages.lua", screen = "blocked_off" },
	{ id = "(no label) Messages.lua <EditBox> @Messages.lua", screen = "blocked_off" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "blocked_full" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "blocked_full" },
	{ id = "[circle] <Button> @Window.lua", screen = "blocked_full" },
	{ id = "Ride <Button> @Window.lua", screen = "blocked_full" },
	{ id = "Trips <Button> @Window.lua", screen = "blocked_full" },
	{ id = "Clickers <Button> @Window.lua", screen = "blocked_full" },
	{ id = "Drive <Button> @Window.lua", screen = "blocked_full" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "blocked_full" },
	{ id = "[circle] <Button> @Screens.lua", screen = "blocked_full" },
	{ id = "(long text) <Button> @Toasts.lua", screen = "blocked_full" },
	{ id = "Unblock <Button> @Messages.lua", screen = "blocked_full" },
	{ id = "Search by name <Frame> @Messages.lua", screen = "blocked_full" },
	{ id = "(no label) Messages.lua <EditBox> @Messages.lua", screen = "blocked_full" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_places" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_places" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_places" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_places" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_places" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_places" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_places" },
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_places" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "sheet_places" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_places" },
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_places" },
	{ id = "Open <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Pause <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_places" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_places" },
	{ id = "(long text) <Button> @Toasts.lua", screen = "sheet_places" },
	{ id = "Price and place <Frame> @Sheets.lua", screen = "sheet_places" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "50s <Frame> @Sheets.lua", screen = "sheet_places" },
	{ id = "50s <EditBox> @Sheets.lua", screen = "sheet_places" },
	{ id = "Where I stand <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "Choose <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "Search places (Undercity, Ratchet...) <Frame> @Sheets.lua", screen = "sheet_places" },
	{ id = "(no label) Sheets.lua <EditBox> @Sheets.lua", screen = "sheet_places" },
	{ id = "Eastern Plaguelands <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "Dire Maul <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "Sun Rock Retreat <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "uc, under city <Frame> @Sheets.lua", screen = "sheet_places" },
	{ id = "Anita Lift <Frame> @Sheets.lua", screen = "sheet_places" },
	{ id = "Save <Button> @Sheets.lua", screen = "sheet_places" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wizard_noanswer_long" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wizard_noanswer_long" },
	{ id = "Wide <Button> @Phone.lua", screen = "wizard_noanswer_long" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wizard_noanswer_long" },
	{ id = "[circle] <Button> @Window.lua", screen = "wizard_noanswer_long" },
	{ id = "Ride <Button> @Window.lua", screen = "wizard_noanswer_long" },
	{ id = "Trips <Button> @Window.lua", screen = "wizard_noanswer_long" },
	{ id = "Clickers <Button> @Window.lua", screen = "wizard_noanswer_long" },
	{ id = "Drive <Button> @Window.lua", screen = "wizard_noanswer_long" },
	{ id = "Sell summons <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Raid summons <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Open <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Pause <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Advertise <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wizard_noanswer_long" },
	{ id = "Closed <Button> @Button.lua", screen = "wizard_noanswer_long" },
	{ id = "(long text) <Button> @Toasts.lua", screen = "wizard_noanswer_long" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "crew_noanswer_long" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "crew_noanswer_long" },
	{ id = "Wide <Button> @Phone.lua", screen = "crew_noanswer_long" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "crew_noanswer_long" },
	{ id = "[circle] <Button> @Window.lua", screen = "crew_noanswer_long" },
	{ id = "Ride <Button> @Window.lua", screen = "crew_noanswer_long" },
	{ id = "Trips <Button> @Window.lua", screen = "crew_noanswer_long" },
	{ id = "Clickers <Button> @Window.lua", screen = "crew_noanswer_long" },
	{ id = "Drive <Button> @Window.lua", screen = "crew_noanswer_long" },
	{ id = "Sell summons <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Raid summons <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Open <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Pause <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Advertise <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "crew_noanswer_long" },
	{ id = "Closed <Button> @Button.lua", screen = "crew_noanswer_long" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_fm_unknown" },
	{ id = "Wide <Button> @Phone.lua", screen = "sheet_fm_unknown" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_fm_unknown" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_fm_unknown" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_fm_unknown" },
	{ id = "[circle] <Button> @Confirm.lua", screen = "sheet_fm_unknown" },
	{ id = "Driver went offline <Button> @Confirm.lua", screen = "sheet_fm_unknown" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_fm_unknown" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_fm_unknown" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_fm_unknown" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_fm_unknown" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "[circle] <Button> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "What did you do, and what went wrong? <Frame> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "(no label) Bug.lua <EditBox> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "(long text) <Frame> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "(long text) <EditBox> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "Select all <Button> @Bug.lua", screen = "sheet_fm_unknown" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_done" },
	{ id = "Wide <Button> @Phone.lua", screen = "sheet_done" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_done" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_done" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_done" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "sheet_done" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "sheet_done" },
	{ id = "Tell me <Button> @Home.lua", screen = "sheet_done" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "sheet_done" },
	{ id = "Why? <Button> @Home.lua", screen = "sheet_done" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_done" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_done" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_done" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_done" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "sheet_done" },
	{ id = "[circle] <Button> @Bug.lua", screen = "sheet_done" },
	{ id = "What did you do, and what went wrong? <Frame> @Bug.lua", screen = "sheet_done" },
	{ id = "(no label) Bug.lua <EditBox> @Bug.lua", screen = "sheet_done" },
	{ id = "(long text) <Frame> @Bug.lua", screen = "sheet_done" },
	{ id = "(long text) <EditBox> @Bug.lua", screen = "sheet_done" },
	{ id = "Select all <Button> @Bug.lua", screen = "sheet_done" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_home_online" },
	{ id = "Wide <Button> @Phone.lua", screen = "sheet_home_online" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_home_online" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_home_online" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_home_online" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "sheet_home_online" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "sheet_home_online" },
	{ id = "Tell me <Button> @Home.lua", screen = "sheet_home_online" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "sheet_home_online" },
	{ id = "Why? <Button> @Home.lua", screen = "sheet_home_online" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_home_online" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_home_online" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_home_online" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_home_online" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "sheet_home_online" },
	{ id = "[circle] <Button> @Bug.lua", screen = "sheet_home_online" },
	{ id = "What did you do, and what went wrong? <Frame> @Bug.lua", screen = "sheet_home_online" },
	{ id = "(no label) Bug.lua <EditBox> @Bug.lua", screen = "sheet_home_online" },
	{ id = "(long text) <Frame> @Bug.lua", screen = "sheet_home_online" },
	{ id = "(long text) <EditBox> @Bug.lua", screen = "sheet_home_online" },
	{ id = "Select all <Button> @Bug.lua", screen = "sheet_home_online" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "gf_console_none" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "gf_console_none" },
	{ id = "Wide <Button> @Phone.lua", screen = "gf_console_none" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "gf_console_none" },
	{ id = "[circle] <Button> @Window.lua", screen = "gf_console_none" },
	{ id = "Ride <Button> @Window.lua", screen = "gf_console_none" },
	{ id = "Trips <Button> @Window.lua", screen = "gf_console_none" },
	{ id = "Clickers <Button> @Window.lua", screen = "gf_console_none" },
	{ id = "Drive <Button> @Window.lua", screen = "gf_console_none" },
	{ id = "Sell summons <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Raid summons <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "gf_console_none" },
	{ id = "Open <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Pause <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Advertise <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "gf_console_none" },
	{ id = "Closed <Button> @Button.lua", screen = "gf_console_none" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "gf_console_none" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "gf_console_still" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "gf_console_still" },
	{ id = "Wide <Button> @Phone.lua", screen = "gf_console_still" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "gf_console_still" },
	{ id = "[circle] <Button> @Window.lua", screen = "gf_console_still" },
	{ id = "Ride <Button> @Window.lua", screen = "gf_console_still" },
	{ id = "Trips <Button> @Window.lua", screen = "gf_console_still" },
	{ id = "Clickers <Button> @Window.lua", screen = "gf_console_still" },
	{ id = "Drive <Button> @Window.lua", screen = "gf_console_still" },
	{ id = "Sell summons <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Raid summons <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "gf_console_still" },
	{ id = "Open <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Pause <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Advertise <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "gf_console_still" },
	{ id = "Closed <Button> @Button.lua", screen = "gf_console_still" },
	{ id = "Remove my listing <Button> @Draw.lua", screen = "gf_console_still" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_gf_list" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_gf_list" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_gf_list" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_gf_list" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_gf_list" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_gf_list" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_gf_list" },
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Open <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Pause <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_gf_list" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_gf_list" },
	{ id = "List me in the Group Finder <Frame> @Sheets.lua", screen = "sheet_gf_list" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "sheet_gf_list" },
	{ id = "(long text) <Frame> @Sheets.lua", screen = "sheet_gf_list" },
	{ id = "(long text) <EditBox> @Sheets.lua", screen = "sheet_gf_list" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "whatsnew" },
	{ id = "Tell me <Button> @Home.lua", screen = "whatsnew" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "whatsnew" },
	{ id = "Why? <Button> @Home.lua", screen = "whatsnew" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "whatsnew" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "whatsnew" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "Tell me <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "Why? <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_251" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_251" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_251" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_251" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_251" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_251" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "Tell me <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "Why? <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_251" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_251" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_251" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_251" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_251" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_251" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_252" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_252" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_252" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_252" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_252" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_252" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "Tell me <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "Why? <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_252" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_252" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_252" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_252" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_252" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_252" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_253" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_253" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_253" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_253" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_253" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_253" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "Tell me <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "Why? <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_253" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_253" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_253" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_253" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_253" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_253" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_260" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_260" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_260" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_260" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_260" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_260" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "Tell me <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "Why? <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_260" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_260" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_260" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_260" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_260" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_260" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_sending" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_sending" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_sending" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_sending" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_sending" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_sending" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_sending" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_sending" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_sending" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_undo" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_undo" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_undo" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_undo" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_undo" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_undo" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_undo" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_undo" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_undo" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "settings_undo" },
	{ id = "Undo <Button> @Toasts.lua", screen = "settings_undo" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_undo_news" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_undo_news" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_undo_news" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_undo_news" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_undo_news" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_undo_news" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_undo_news" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_undo_news" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_undo_news" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "settings_undo_news" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "settings_undo_news" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "settings_undo_news" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "settings_undo_news" },
	{ id = "Undo <Button> @Toasts.lua", screen = "settings_undo_news" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "toast_long" },
	{ id = "Wide <Button> @Phone.lua", screen = "toast_long" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "toast_long" },
	{ id = "[circle] <Button> @Window.lua", screen = "toast_long" },
	{ id = "Ride <Button> @Window.lua", screen = "toast_long" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "toast_long" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "toast_long" },
	{ id = "Tell me <Button> @Home.lua", screen = "toast_long" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "toast_long" },
	{ id = "Why? <Button> @Home.lua", screen = "toast_long" },
	{ id = "Trips <Button> @Window.lua", screen = "toast_long" },
	{ id = "Clickers <Button> @Window.lua", screen = "toast_long" },
	{ id = "Drive <Button> @Window.lua", screen = "toast_long" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "toast_long" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "toast_long" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "toast_long" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "toast_long" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "toast_long" },
	{ id = "Undo <Button> @Toasts.lua", screen = "toast_long" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "toast_longword" },
	{ id = "Wide <Button> @Phone.lua", screen = "toast_longword" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "toast_longword" },
	{ id = "[circle] <Button> @Window.lua", screen = "toast_longword" },
	{ id = "Ride <Button> @Window.lua", screen = "toast_longword" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "toast_longword" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Tell me <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Why? <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Trips <Button> @Window.lua", screen = "toast_longword" },
	{ id = "Clickers <Button> @Window.lua", screen = "toast_longword" },
	{ id = "Drive <Button> @Window.lua", screen = "toast_longword" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "toast_longword" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "toast_longword" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "toast_longword" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "toast_longword" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "toast_longword" },
	{ id = "Undo <Button> @Toasts.lua", screen = "toast_longword" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "toast_long_stack" },
	{ id = "Wide <Button> @Phone.lua", screen = "toast_long_stack" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "toast_long_stack" },
	{ id = "[circle] <Button> @Window.lua", screen = "toast_long_stack" },
	{ id = "Ride <Button> @Window.lua", screen = "toast_long_stack" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "toast_long_stack" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "Tell me <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "Why? <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "Trips <Button> @Window.lua", screen = "toast_long_stack" },
	{ id = "Clickers <Button> @Window.lua", screen = "toast_long_stack" },
	{ id = "Drive <Button> @Window.lua", screen = "toast_long_stack" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "toast_long_stack" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "toast_long_stack" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "toast_long_stack" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "toast_long_stack" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "toast_long_stack" },
	{ id = "Undo <Button> @Toasts.lua", screen = "toast_long_stack" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "messages_line_greet" },
	{ id = "Wide <Button> @Phone.lua", screen = "messages_line_greet" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "messages_line_greet" },
	{ id = "[circle] <Button> @Window.lua", screen = "messages_line_greet" },
	{ id = "Ride <Button> @Window.lua", screen = "messages_line_greet" },
	{ id = "Trips <Button> @Window.lua", screen = "messages_line_greet" },
	{ id = "Clickers <Button> @Window.lua", screen = "messages_line_greet" },
	{ id = "Drive <Button> @Window.lua", screen = "messages_line_greet" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "messages_line_greet" },
	{ id = "[circle] <Button> @Screens.lua", screen = "messages_line_greet" },
	{ id = "(long text) <Frame> @Messages.lua", screen = "messages_line_greet" },
	{ id = "(long text) <EditBox> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{name} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{price} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{dest} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{service} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{guild} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{keyword} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{paid} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{due} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{reason} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{payto} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{places} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{summoner} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "{caster} <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "Reset to default <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "Save <Button> @Messages.lua", screen = "messages_line_greet" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "messages_line_greet" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "messages_line_greet" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "messages_line_greet" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "messages_line_greet" },
	{ id = "Undo <Button> @Toasts.lua", screen = "messages_line_greet" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "messages_line_pay" },
	{ id = "Wide <Button> @Phone.lua", screen = "messages_line_pay" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "messages_line_pay" },
	{ id = "[circle] <Button> @Window.lua", screen = "messages_line_pay" },
	{ id = "Ride <Button> @Window.lua", screen = "messages_line_pay" },
	{ id = "Trips <Button> @Window.lua", screen = "messages_line_pay" },
	{ id = "Clickers <Button> @Window.lua", screen = "messages_line_pay" },
	{ id = "Drive <Button> @Window.lua", screen = "messages_line_pay" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "messages_line_pay" },
	{ id = "[circle] <Button> @Screens.lua", screen = "messages_line_pay" },
	{ id = "(long text) <Frame> @Messages.lua", screen = "messages_line_pay" },
	{ id = "(long text) <EditBox> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{name} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{price} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{dest} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{service} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{guild} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{keyword} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{paid} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{due} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{reason} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{payto} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{places} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{summoner} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "{caster} <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "Reset to default <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "Save <Button> @Messages.lua", screen = "messages_line_pay" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "messages_line_pay" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "messages_line_pay" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "messages_line_pay" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "messages_line_next" },
	{ id = "Wide <Button> @Phone.lua", screen = "messages_line_next" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "messages_line_next" },
	{ id = "[circle] <Button> @Window.lua", screen = "messages_line_next" },
	{ id = "Ride <Button> @Window.lua", screen = "messages_line_next" },
	{ id = "Trips <Button> @Window.lua", screen = "messages_line_next" },
	{ id = "Clickers <Button> @Window.lua", screen = "messages_line_next" },
	{ id = "Drive <Button> @Window.lua", screen = "messages_line_next" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "messages_line_next" },
	{ id = "[circle] <Button> @Screens.lua", screen = "messages_line_next" },
	{ id = "(long text) <Frame> @Messages.lua", screen = "messages_line_next" },
	{ id = "(long text) <EditBox> @Messages.lua", screen = "messages_line_next" },
	{ id = "{name} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{price} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{dest} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{service} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{guild} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{keyword} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{paid} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{due} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{reason} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{payto} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{places} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{summoner} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "{caster} <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "Reset to default <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "Save <Button> @Messages.lua", screen = "messages_line_next" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "messages_line_next" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "messages_line_next" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "messages_line_next" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_home" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_home" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_home" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_home" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_home" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "simple_home" },
	{ id = "Tell me <Button> @Home.lua", screen = "simple_home" },
	{ id = "Why? <Button> @Home.lua", screen = "simple_home" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_home" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_home" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_home" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_home" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_home_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_home_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_home_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_home_empty" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_home_empty" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "Tell me <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "Why? <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_home_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_home_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_home_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_home_empty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_confirm" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_confirm" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_confirm" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_confirm" },
	{ id = "[circle] <Button> @Confirm.lua", screen = "simple_confirm" },
	{ id = "Driver went offline <Button> @Confirm.lua", screen = "simple_confirm" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_confirm" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_confirm" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_confirm" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_confirm" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_ride" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_ride" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_ride" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_ride" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_ride" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "simple_ride" },
	{ id = "Tell me <Button> @Home.lua", screen = "simple_ride" },
	{ id = "Why? <Button> @Home.lua", screen = "simple_ride" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_ride" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_ride" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_ride" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_ride" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_pay" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_pay" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_pay" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_pay" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_pay" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "simple_pay" },
	{ id = "Tell me <Button> @Home.lua", screen = "simple_pay" },
	{ id = "Why? <Button> @Home.lua", screen = "simple_pay" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_pay" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_pay" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_pay" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_pay" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_done" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_done" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_done" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_done" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_done" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "simple_done" },
	{ id = "Tell me <Button> @Home.lua", screen = "simple_done" },
	{ id = "Why? <Button> @Home.lua", screen = "simple_done" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_done" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_done" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_done" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_done" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_trips" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_trips" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_trips" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_trips" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_trips" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_trips" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_trips" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_trips" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_settings" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_settings" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_settings" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_settings" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_settings" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_settings" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_settings" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_settings" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_settings_driving" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_settings_driving" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_settings_driving" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_settings_driving" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_settings_driving" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_settings_driving" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_settings_driving" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_settings_driving" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "simple_console_open" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_console_open" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_console_open" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_console_open" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_console_open" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_console_open" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_console_open" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_console_open" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "simple_console_open" },
	{ id = "Open <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "Pause <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "Advertise <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_console_open" },
	{ id = "Closed <Button> @Button.lua", screen = "simple_console_open" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "simple_console_open" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "simple_console_closed" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_console_closed" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_console_closed" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_console_closed" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_console_closed" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_console_closed" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_console_closed" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_console_closed" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "simple_console_closed" },
	{ id = "Open <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "Pause <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "Advertise <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_console_closed" },
	{ id = "Closed <Button> @Button.lua", screen = "simple_console_closed" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "simple_console_closed" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_menu" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_menu" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_menu" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_menu" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_menu" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_menu" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_menu" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "simple_menu" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "simple_menu" },
	{ id = "Closed <Frame> @Build.lua", screen = "simple_menu" },
	{ id = "Open <Button> @Build.lua", screen = "simple_menu" },
	{ id = "Pause <Button> @Build.lua", screen = "simple_menu" },
	{ id = "Advertise <Button> @Build.lua", screen = "simple_menu" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_menu" },
	{ id = "Rider <Frame> @Sheets.lua", screen = "simple_menu" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "simple_menu" },
	{ id = "Take off the list <Button> @Sheets.lua", screen = "simple_menu" },
	{ id = "Block... <Button> @Sheets.lua", screen = "simple_menu" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "simple_menu" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_sheet" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_sheet" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_sheet" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_sheet" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_sheet" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_sheet" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_sheet" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "simple_sheet" },
	{ id = "Closed <Frame> @Build.lua", screen = "simple_sheet" },
	{ id = "Open <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "Pause <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "Advertise <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_sheet" },
	{ id = "Price and place <Frame> @Sheets.lua", screen = "simple_sheet" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "simple_sheet" },
	{ id = "50s <Frame> @Sheets.lua", screen = "simple_sheet" },
	{ id = "50s <EditBox> @Sheets.lua", screen = "simple_sheet" },
	{ id = "Where I stand <Button> @Sheets.lua", screen = "simple_sheet" },
	{ id = "Choose <Button> @Sheets.lua", screen = "simple_sheet" },
	{ id = "Feathermoon Stronghold <Frame> @Sheets.lua", screen = "simple_sheet" },
	{ id = "Feathermoon Stronghold <EditBox> @Sheets.lua", screen = "simple_sheet" },
	{ id = "Save <Button> @Sheets.lua", screen = "simple_sheet" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "simple_sheet" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_earnings" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_earnings" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_earnings" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_earnings" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_earnings" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_earnings" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_earnings" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "simple_earnings" },
	{ id = "[circle] <Button> @Screens.lua", screen = "simple_earnings" },
	{ id = "Today <Button> @Earnings.lua", screen = "simple_earnings" },
	{ id = "7 days <Button> @Earnings.lua", screen = "simple_earnings" },
	{ id = "30 days <Button> @Earnings.lua", screen = "simple_earnings" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "rank_card" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "rank_card" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "rank_card" },
	{ id = "[circle] <Button> @Window.lua", screen = "rank_card" },
	{ id = "Ride <Button> @Window.lua", screen = "rank_card" },
	{ id = "Trips <Button> @Window.lua", screen = "rank_card" },
	{ id = "Clickers <Button> @Window.lua", screen = "rank_card" },
	{ id = "Drive <Button> @Window.lua", screen = "rank_card" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "rank_card" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "rank_card" },
	{ id = "Open <Button> @Build.lua", screen = "rank_card" },
	{ id = "Pause <Button> @Build.lua", screen = "rank_card" },
	{ id = "Advertise <Button> @Build.lua", screen = "rank_card" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "rank_card" },
	{ id = "Closed <Button> @Button.lua", screen = "rank_card" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "rank_card" },
	{ id = "[circle] <Button> @Moments.lua", screen = "rank_card" },
	{ id = "Tell the guild <Button> @Moments.lua", screen = "rank_card" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "rank_own" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "rank_own" },
	{ id = "Wide <Button> @Phone.lua", screen = "rank_own" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "rank_own" },
	{ id = "[circle] <Button> @Window.lua", screen = "rank_own" },
	{ id = "Ride <Button> @Window.lua", screen = "rank_own" },
	{ id = "Trips <Button> @Window.lua", screen = "rank_own" },
	{ id = "Clickers <Button> @Window.lua", screen = "rank_own" },
	{ id = "Drive <Button> @Window.lua", screen = "rank_own" },
	{ id = "Sell summons <Button> @Build.lua", screen = "rank_own" },
	{ id = "Raid summons <Button> @Build.lua", screen = "rank_own" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "rank_own" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "rank_own" },
	{ id = "Open <Button> @Build.lua", screen = "rank_own" },
	{ id = "Pause <Button> @Build.lua", screen = "rank_own" },
	{ id = "Advertise <Button> @Build.lua", screen = "rank_own" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "rank_own" },
	{ id = "Closed <Button> @Button.lua", screen = "rank_own" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "rank_own" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_merged" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_merged" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_merged" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_merged" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_merged" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_merged" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_merged" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_merged" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_merged" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_merged_big" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_merged_big" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_merged_big" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_merged_big" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_merged_big" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_merged_big" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_merged_big" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_merged_big" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "settings_merged_big" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "tip_edge" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "tip_edge" },
	{ id = "Wide <Button> @Phone.lua", screen = "tip_edge" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "tip_edge" },
	{ id = "[circle] <Button> @Window.lua", screen = "tip_edge" },
	{ id = "Ride <Button> @Window.lua", screen = "tip_edge" },
	{ id = "Trips <Button> @Window.lua", screen = "tip_edge" },
	{ id = "Clickers <Button> @Window.lua", screen = "tip_edge" },
	{ id = "Drive <Button> @Window.lua", screen = "tip_edge" },
	{ id = "Sell summons <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Raid summons <Button> @Build.lua", screen = "tip_edge" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "tip_edge" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "tip_edge" },
	{ id = "Open <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Pause <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Advertise <Button> @Build.lua", screen = "tip_edge" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "tip_edge" },
	{ id = "Closed <Button> @Button.lua", screen = "tip_edge" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "tip_edge" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "tip_long" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "tip_long" },
	{ id = "Wide <Button> @Phone.lua", screen = "tip_long" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "tip_long" },
	{ id = "[circle] <Button> @Window.lua", screen = "tip_long" },
	{ id = "Ride <Button> @Window.lua", screen = "tip_long" },
	{ id = "Trips <Button> @Window.lua", screen = "tip_long" },
	{ id = "Clickers <Button> @Window.lua", screen = "tip_long" },
	{ id = "Drive <Button> @Window.lua", screen = "tip_long" },
	{ id = "Sell summons <Button> @Build.lua", screen = "tip_long" },
	{ id = "Raid summons <Button> @Build.lua", screen = "tip_long" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "tip_long" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "tip_long" },
	{ id = "Open <Button> @Build.lua", screen = "tip_long" },
	{ id = "Pause <Button> @Build.lua", screen = "tip_long" },
	{ id = "Advertise <Button> @Build.lua", screen = "tip_long" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "tip_long" },
	{ id = "Closed <Button> @Button.lua", screen = "tip_long" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "tip_long" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "tip_whole" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "tip_whole" },
	{ id = "Wide <Button> @Phone.lua", screen = "tip_whole" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "tip_whole" },
	{ id = "[circle] <Button> @Window.lua", screen = "tip_whole" },
	{ id = "Ride <Button> @Window.lua", screen = "tip_whole" },
	{ id = "Trips <Button> @Window.lua", screen = "tip_whole" },
	{ id = "Clickers <Button> @Window.lua", screen = "tip_whole" },
	{ id = "Drive <Button> @Window.lua", screen = "tip_whole" },
	{ id = "Sell summons <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Raid summons <Button> @Build.lua", screen = "tip_whole" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "tip_whole" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "tip_whole" },
	{ id = "Open <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Pause <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Advertise <Button> @Build.lua", screen = "tip_whole" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "tip_whole" },
	{ id = "Closed <Button> @Button.lua", screen = "tip_whole" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "tip_whole" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "tip_chip" },
	{ id = "Wide <Button> @Phone.lua", screen = "tip_chip" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "tip_chip" },
	{ id = "[circle] <Button> @Window.lua", screen = "tip_chip" },
	{ id = "Ride <Button> @Window.lua", screen = "tip_chip" },
	{ id = "Trips <Button> @Window.lua", screen = "tip_chip" },
	{ id = "Clickers <Button> @Window.lua", screen = "tip_chip" },
	{ id = "Drive <Button> @Window.lua", screen = "tip_chip" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "tip_chip" },
	{ id = "[circle] <Button> @Screens.lua", screen = "tip_chip" },
	{ id = "(long text) <Frame> @Messages.lua", screen = "tip_chip" },
	{ id = "(long text) <EditBox> @Messages.lua", screen = "tip_chip" },
	{ id = "{name} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{price} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{dest} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{service} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{guild} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{keyword} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{paid} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{due} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{reason} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{payto} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{places} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{summoner} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "{caster} <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "Reset to default <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "Save <Button> @Messages.lua", screen = "tip_chip" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_gf" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_gf" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_gf" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_gf" },
	{ id = "Ride <Button> @Window.lua", screen = "home_gf" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_gf" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_gf" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_gf" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_gf" },
	{ id = "Why? <Button> @Home.lua", screen = "home_gf" },
	{ id = "Trips <Button> @Window.lua", screen = "home_gf" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_gf" },
	{ id = "Drive <Button> @Window.lua", screen = "home_gf" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_gf" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_gf_busy" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_gf_busy" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_gf_busy" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_gf_busy" },
	{ id = "Ride <Button> @Window.lua", screen = "home_gf_busy" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_gf_busy" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "Why? <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "Trips <Button> @Window.lua", screen = "home_gf_busy" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_gf_busy" },
	{ id = "Drive <Button> @Window.lua", screen = "home_gf_busy" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_gf_busy" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_gf_empty" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_gf_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_gf_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_gf_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "home_gf_empty" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_gf_empty" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "Why? <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "home_gf_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_gf_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "home_gf_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_gf_empty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_gf_empty_tall" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_gf_empty_tall" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_gf_empty_tall" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_gf_empty_tall" },
	{ id = "Ride <Button> @Window.lua", screen = "home_gf_empty_tall" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_gf_empty_tall" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "Why? <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "Trips <Button> @Window.lua", screen = "home_gf_empty_tall" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_gf_empty_tall" },
	{ id = "Drive <Button> @Window.lua", screen = "home_gf_empty_tall" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_gf_empty_tall" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_heard" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_heard" },
	{ id = "Drive <Button> @Window.lua", screen = "home_heard" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_heard" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_heard" },
	{ id = "Ride <Button> @Window.lua", screen = "home_heard" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_heard" },
	{ id = "Trips <Button> @Window.lua", screen = "home_heard" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_heard" },
	{ id = "Why? <Button> @Home.lua", screen = "home_heard" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_heard" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_heard" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_heard" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_heard" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_heard_few" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_heard_few" },
	{ id = "Drive <Button> @Window.lua", screen = "home_heard_few" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "Ride <Button> @Window.lua", screen = "home_heard_few" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "Trips <Button> @Window.lua", screen = "home_heard_few" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_heard_few" },
	{ id = "Why? <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_heard_few" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_heard_few" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_heard_few" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_heard_few" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_heard_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_heard_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "home_heard_empty" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "home_heard_empty" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "home_heard_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_heard_empty" },
	{ id = "Why? <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_heard_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_heard_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_heard_empty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_heard_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "weekly" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "weekly_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "weekly_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Weekly.lua", screen = "weekly" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See my week <Button> @Weekly.lua", screen = "weekly" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Not now <Button> @Weekly.lua", screen = "weekly" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Weekly.lua", screen = "weekly_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @Weekly.lua", screen = "weekly_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Weekly.lua", screen = "weekly_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @Weekly.lua", screen = "weekly_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Show my week <Button> @Weekly.lua", screen = "simple_trips" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "button_summoning" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "button_summoning" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "button_summoning" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "button_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "button_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "button_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "button_waiting" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "button_waiting" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "button_waiting" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "menu_chat" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "menu_chat" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "menu_chat" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "row_marks" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "row_marks" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "row_marks" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "pass_driver" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "pass_driver" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "pass_driver" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "wizard_notlock" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "wizard_notlock" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "wizard_notlock" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "wizard_summoner" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "wizard_summoner" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "wizard_summoner" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "demand" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "demand" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "demand" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "pvp" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "pvp" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "pvp" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "raid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "raid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "raid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "console_summons45" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_summons45" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_summons45" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "console_summons900" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_summons900" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_summons900" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "My advert line <Button> @Build.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "My advert line <Button> @Build.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "My advert line <Button> @Build.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "My advert line <Button> @Build.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "My advert line <Button> @Build.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "minimap_hover" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Screens.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Invite my crew <Button> @Wizard.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ask my guild <Button> @Wizard.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Find clickers <Button> @Wizard.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Wizard.lua", screen = "wizard_find_two_clickers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "+50s from Dan. Tonight: 50s · 1 rider <Button> @Toasts.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Moments.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell the guild <Button> @Moments.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "My advert line <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "+50s from Dan. Tonight: 50s · 1 rider <Button> @Toasts.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "! <Button> @Toasts.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "! <Button> @Toasts.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "! <Button> @Toasts.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "arrived" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "done_paid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "done_unpaid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "pay_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "raincheck" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel request <Button> @Confirm.lua", screen = "stranger" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Change price limit <Button> @Confirm.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "No open driver under your price limit <Button> @Confirm.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Request summon · up to 2g <Button> @Confirm.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Confirm.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Confirm.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm_place_nobody" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Request summon · up to 1g <Button> @Confirm.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Confirm.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "button_summoning" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "button_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "menu_chat" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "pass_driver" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_summons45" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_summons900" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "button_waiting" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "row_marks" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "demand" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "pvp" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "raid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "wizard_notlock" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "wizard_summoner" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "! <Button> @Toasts.lua", screen = "settings_sending" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Leave group <Button> @Confirm.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "confirm_place" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "confirm_place_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "finding_booking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Thunder Bluff <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "! <Button> @Toasts.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "! <Button> @Toasts.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_sending" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_undo" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_undo_news" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "messages_line_greet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "messages_line_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "messages_line_next" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Home.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Home.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Home.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Home.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Home.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_trips" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_settings" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_settings_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_earnings" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_merged" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_merged_big" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "tip_chip" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Draw.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "simple_console_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Draw.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "simple_console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Draw.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "simple_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Draw.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "simple_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Draw.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "rank_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Draw.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "first_fare_card" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "button_summoning" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "button_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "menu_chat" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "pass_driver" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_summons45" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_summons900" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_places" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wizard_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_crew_short" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_crew_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "crew_noanswer_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_last_ride_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_last_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "gf_console_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "gf_console_still" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_gf_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "rank_own" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "tip_edge" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "tip_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "tip_whole" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "button_waiting" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_closed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "row_marks" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "demand" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "pvp" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "raid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wizard_notlock" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wizard_summoner" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "D <Button> @Rows.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Invite to Wuber <Button> @Rows.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Options <Button> @Rows.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Reply <Button> @Rows.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "E <Button> @Rows.lua", screen = "console_lead_whispered" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "drivers_online_real" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "drivers_online_real" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "drivers_online_real" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_search" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_search" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_bounty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "worldmap" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "worldmap" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "worldmap" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "portal_founder" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "portal_founder" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "portal_founder" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "tracker" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "tracker" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "tracker" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "arrived" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "arrived" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "arrived" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pay_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "pay_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pay_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "stranger" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "stranger" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "stranger" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "done_paid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "done_paid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "done_paid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "done_unpaid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "done_unpaid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "done_unpaid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "raincheck" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "raincheck" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "raincheck" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "chat_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "chat_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "chat_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "tipcard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "tipcard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "tipcard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "worldmap_sea" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "worldmap_sea" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "worldmap_sea" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_usual" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_usual" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "home_usual" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_251" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_251" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_251" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_252" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_252" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_252" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_253" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_253" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_253" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_260" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_260" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_260" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "settings_helper_outdated" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Read more <Button> @WhatsNew.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Not now <Button> @WhatsNew.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undo <Button> @Toasts.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Trips.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trophy shelf <Frame> @Shelf.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Shelf.lua", screen = "sheet_trophy_driving" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mia needs a clicker. <Button> @Toasts.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Click to help <Button> @Toasts.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "settings_realm_type_unknown" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "settings_realm_type_chosen" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Panel.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ask or search: how do I mute sounds? <Frame> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Find.lua <EditBox> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[pill] <Button> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Riding <Button> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Driving <Button> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Map <Button> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sound and effects <Button> @Find.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Read more <Button> @WhatsNew.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Not now <Button> @WhatsNew.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undo <Button> @Toasts.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "curseforge.com/wow/addons/wuber <Frame> @Panel.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "curseforge.com/wow/addons/wuber <EditBox> @Panel.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Show a tip <Button> @Panel.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Report a bug <Button> @Panel.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Send feedback <Button> @Panel.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Bug.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[rounded] <Frame> @Bug.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Bug.lua <EditBox> @Bug.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Send <Button> @Bug.lua", screen = "feedback_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Undercity <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Frame> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Shift complete <Frame> @Sheets.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Sheets.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Nice <Button> @Sheets.lua", screen = "helper_shift" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "wishes_closed_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Bug.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Frame> @Bug.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <EditBox> @Bug.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Select all <Button> @Bug.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Panel.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "curseforge.com/wow/addons/wuber <Frame> @Panel.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "curseforge.com/wow/addons/wuber <EditBox> @Panel.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Show a tip <Button> @Panel.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Report a bug <Button> @Panel.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Send feedback <Button> @Panel.lua", screen = "improve_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "riders_looking_seehow" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "riders_looking_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "tip_riders_looking" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Screens.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mira <Frame> @Customers.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mira <EditBox> @Customers.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Issue coupon <Button> @Customers.lua", screen = "coupon_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Dan Rider <Frame> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Frame> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Customers.lua <EditBox> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Save <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Unblock <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Don't serve again until 17 Dec <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Redeem coupon <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Cancel <Button> @Customers.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "sheet_coupon_note" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Dan · Coupon redeemed <Button> @Toasts.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Dan Rider <Frame> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Frame> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Customers.lua <EditBox> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Save <Button> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Unblock <Button> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Don't serve again until 17 Dec <Button> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Issue coupon <Button> @Customers.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "sheet_coupon_redeemed" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Dan · Coupon redeemed <Button> @Toasts.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Dan Rider <Frame> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mark as paid <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Not a rider (a helper) <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Take off the list <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Block... <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Already uses Wuber <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Note... <Button> @Customers.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Redeem coupon <Button> @Sheets.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "sheet_coupon_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Panel.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ask or search: how do I mute sounds? <Frame> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Find.lua <EditBox> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[pill] <Button> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Riding <Button> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Driving <Button> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Map <Button> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sound and effects <Button> @Find.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Bug.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Frame> @Bug.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <EditBox> @Bug.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Select all <Button> @Bug.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "curseforge.com/wow/addons/wuber <Frame> @Panel.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "curseforge.com/wow/addons/wuber <EditBox> @Panel.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Show a tip <Button> @Panel.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Report a bug <Button> @Panel.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Send feedback <Button> @Panel.lua", screen = "netreport_sheet" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "FLIGHT MAP <Button> @FlightMap.lua", screen = "flightmap_row" }, -- clicked for real in tests/ui/rider/flightmap_test.lua
	{ id = "[circle] <Button> @FlightMap.lua", screen = "flightmap_page" }, -- clicked for real in tests/ui/rider/flightmap_test.lua
	{ id = "2 <Button> @Minimap.lua", screen = "flightmap_card" }, -- the minimap button, probed on home
	{ id = "Show me <Button> @FlightMap.lua", screen = "flightmap_card" }, -- clicked for real in tests/ui/rider/flightmap_test.lua
	{ id = "[icons] <Button> @FlightMap.lua", screen = "flightmap_card" }, -- clicked for real in tests/ui/rider/flightmap_test.lua
	{ id = "[circle] <Button> @Minimap.lua", screen = "weekly" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "weekly_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "weekly_list" },
	{ id = "[circle] <Button> @Weekly.lua", screen = "weekly" },
	{ id = "See my week <Button> @Weekly.lua", screen = "weekly" },
	{ id = "Not now <Button> @Weekly.lua", screen = "weekly" },
	{ id = "[circle] <Button> @Weekly.lua", screen = "weekly_list" },
	{ id = "Got it <Button> @Weekly.lua", screen = "weekly_list" },
	{ id = "[circle] <Button> @Weekly.lua", screen = "weekly_empty" },
	{ id = "Got it <Button> @Weekly.lua", screen = "weekly_empty" },
	{ id = "Show my week <Button> @Weekly.lua", screen = "simple_trips" },
	{ id = "Blocked <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Earnings <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Customers <Button> @Build.lua", screen = "button_summoning" },
	{ id = "Blocked <Button> @Build.lua", screen = "button_portal" },
	{ id = "Earnings <Button> @Build.lua", screen = "button_portal" },
	{ id = "Customers <Button> @Build.lua", screen = "button_portal" },
	{ id = "Blocked <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Earnings <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Customers <Button> @Build.lua", screen = "button_waiting" },
	{ id = "Blocked <Button> @Build.lua", screen = "console_closed" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_closed" },
	{ id = "Customers <Button> @Build.lua", screen = "console_closed" },
	{ id = "Blocked <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Earnings <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Customers <Button> @Build.lua", screen = "menu_chat" },
	{ id = "Blocked <Button> @Build.lua", screen = "note" },
	{ id = "Earnings <Button> @Build.lua", screen = "note" },
	{ id = "Customers <Button> @Build.lua", screen = "note" },
	{ id = "Blocked <Button> @Build.lua", screen = "row_marks" },
	{ id = "Earnings <Button> @Build.lua", screen = "row_marks" },
	{ id = "Customers <Button> @Build.lua", screen = "row_marks" },
	{ id = "Blocked <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Earnings <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Customers <Button> @Build.lua", screen = "pass_driver" },
	{ id = "Blocked <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Earnings <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Customers <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "Blocked <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Earnings <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Customers <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "Blocked <Button> @Build.lua", screen = "demand" },
	{ id = "Earnings <Button> @Build.lua", screen = "demand" },
	{ id = "Customers <Button> @Build.lua", screen = "demand" },
	{ id = "Blocked <Button> @Build.lua", screen = "pvp" },
	{ id = "Earnings <Button> @Build.lua", screen = "pvp" },
	{ id = "Customers <Button> @Build.lua", screen = "pvp" },
	{ id = "Blocked <Button> @Build.lua", screen = "raid" },
	{ id = "Earnings <Button> @Build.lua", screen = "raid" },
	{ id = "Customers <Button> @Build.lua", screen = "raid" },
	{ id = "Blocked <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Customers <Button> @Build.lua", screen = "console_summons45" },
	{ id = "Blocked <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Customers <Button> @Build.lua", screen = "console_summons900" },
	{ id = "Crew <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Messages <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Customers <Button> @Build.lua", screen = "sheet_places" },
	{ id = "Crew <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Messages <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Earnings <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Customers <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "Crew <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Messages <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Earnings <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Customers <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "Crew <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Messages <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Earnings <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Customers <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "Crew <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Messages <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Earnings <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Customers <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "Crew <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Messages <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "Customers <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "My advert line <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "Earnings <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "My advert line <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "Earnings <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "My advert line <Button> @Build.lua", screen = "simple_menu" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_menu" },
	{ id = "Earnings <Button> @Build.lua", screen = "simple_menu" },
	{ id = "My advert line <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "Earnings <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "My advert line <Button> @Build.lua", screen = "rank_card" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "rank_card" },
	{ id = "Earnings <Button> @Build.lua", screen = "rank_card" },
	{ id = "Crew <Button> @Build.lua", screen = "rank_own" },
	{ id = "Messages <Button> @Build.lua", screen = "rank_own" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "rank_own" },
	{ id = "Earnings <Button> @Build.lua", screen = "rank_own" },
	{ id = "Customers <Button> @Build.lua", screen = "rank_own" },
	{ id = "Crew <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Messages <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Earnings <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Customers <Button> @Build.lua", screen = "tip_edge" },
	{ id = "Crew <Button> @Build.lua", screen = "tip_long" },
	{ id = "Messages <Button> @Build.lua", screen = "tip_long" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "tip_long" },
	{ id = "Earnings <Button> @Build.lua", screen = "tip_long" },
	{ id = "Customers <Button> @Build.lua", screen = "tip_long" },
	{ id = "Crew <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Messages <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Earnings <Button> @Build.lua", screen = "tip_whole" },
	{ id = "Customers <Button> @Build.lua", screen = "tip_whole" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "minimap_hover" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_off" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_off" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_off" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_off" },
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_off" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_off" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_off" },
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_off" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_off" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_off" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_unavail" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_unavail" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_unavail" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_unavail" },
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_unavail" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_unavail" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_unavail" },
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_unavail" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_unavail" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_unavail" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_mage" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_mage" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_mage" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_mage" },
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_mage" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_mage" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_mage" },
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_mage" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_mage" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_mage" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_eats_on" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_eats_on" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_eats_on" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_eats_on" },
	{ id = "Ride <Button> @Window.lua", screen = "home_eats_on" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_eats_on" },
	{ id = "Ping drivers <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "Tell me <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "Pin a bounty <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "Why? <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "Trips <Button> @Window.lua", screen = "home_eats_on" },
	{ id = "Drive <Button> @Window.lua", screen = "home_eats_on" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "home_eats_on" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_eats_on" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_last_ride_one" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_last_ride_one" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_last_ride_one" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_last_ride_one" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_last_ride_one" },
	{ id = "Ride <Button> @Window.lua", screen = "console_last_ride_one" },
	{ id = "Trips <Button> @Window.lua", screen = "console_last_ride_one" },
	{ id = "Drive <Button> @Window.lua", screen = "console_last_ride_one" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Open <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Pause <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_last_ride_one" },
	{ id = "Closed <Button> @Button.lua", screen = "console_last_ride_one" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_last_ride_one" },
	{ id = "Crew <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Messages <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "Customers <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_last_ride" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_last_ride" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_last_ride" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_last_ride" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_last_ride" },
	{ id = "Ride <Button> @Window.lua", screen = "console_last_ride" },
	{ id = "Trips <Button> @Window.lua", screen = "console_last_ride" },
	{ id = "Drive <Button> @Window.lua", screen = "console_last_ride" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_last_ride" },
	{ id = "Open <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Pause <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_last_ride" },
	{ id = "Closed <Button> @Button.lua", screen = "console_last_ride" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_last_ride" },
	{ id = "Crew <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Messages <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "Customers <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wizard_find_two_clickers" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wizard_find_two_clickers" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wizard_find_two_clickers" },
	{ id = "[circle] <Button> @Window.lua", screen = "wizard_find_two_clickers" },
	{ id = "Ride <Button> @Window.lua", screen = "wizard_find_two_clickers" },
	{ id = "Trips <Button> @Window.lua", screen = "wizard_find_two_clickers" },
	{ id = "Drive <Button> @Window.lua", screen = "wizard_find_two_clickers" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "wizard_find_two_clickers" },
	{ id = "Clickers <Button> @Window.lua", screen = "wizard_find_two_clickers" },
	{ id = "[circle] <Button> @Screens.lua", screen = "wizard_find_two_clickers" },
	{ id = "Invite my crew <Button> @Wizard.lua", screen = "wizard_find_two_clickers" },
	{ id = "Ask my guild <Button> @Wizard.lua", screen = "wizard_find_two_clickers" },
	{ id = "Find clickers <Button> @Wizard.lua", screen = "wizard_find_two_clickers" },
	{ id = "Next <Button> @Wizard.lua", screen = "wizard_find_two_clickers" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_crew_short" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_crew_short" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_crew_short" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_crew_short" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_crew_short" },
	{ id = "Ride <Button> @Window.lua", screen = "console_crew_short" },
	{ id = "Trips <Button> @Window.lua", screen = "console_crew_short" },
	{ id = "Drive <Button> @Window.lua", screen = "console_crew_short" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_crew_short" },
	{ id = "Open <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Pause <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_crew_short" },
	{ id = "Closed <Button> @Button.lua", screen = "console_crew_short" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_crew_short" },
	{ id = "Crew <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Messages <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "Customers <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_crew_empty" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_crew_empty" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_crew_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_crew_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_crew_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "console_crew_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "console_crew_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "console_crew_empty" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_crew_empty" },
	{ id = "Open <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Pause <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_crew_empty" },
	{ id = "Closed <Button> @Button.lua", screen = "console_crew_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_crew_empty" },
	{ id = "Crew <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Messages <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "Customers <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "first_fare_card" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "first_fare_card" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "first_fare_card" },
	{ id = "[circle] <Button> @Window.lua", screen = "first_fare_card" },
	{ id = "Ride <Button> @Window.lua", screen = "first_fare_card" },
	{ id = "Trips <Button> @Window.lua", screen = "first_fare_card" },
	{ id = "Drive <Button> @Window.lua", screen = "first_fare_card" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "first_fare_card" },
	{ id = "Open <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "Pause <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "Advertise <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "first_fare_card" },
	{ id = "Closed <Button> @Button.lua", screen = "first_fare_card" },
	{ id = "Clickers <Button> @Window.lua", screen = "first_fare_card" },
	{ id = "+50s from Dan. Tonight: 50s · 1 rider <Button> @Toasts.lua", screen = "first_fare_card" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "first_fare_card" },
	{ id = "[circle] <Button> @Moments.lua", screen = "first_fare_card" },
	{ id = "Tell the guild <Button> @Moments.lua", screen = "first_fare_card" },
	{ id = "My advert line <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "Earnings <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "+50s from Dan. Tonight: 50s · 1 rider <Button> @Toasts.lua", screen = "rank_own" },
	{ id = "! <Button> @Toasts.lua", screen = "finding_booking" },
	{ id = "! <Button> @Toasts.lua", screen = "pass_rider" },
	{ id = "! <Button> @Toasts.lua", screen = "pay" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm_place" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm_place_nobody" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "finding_booking" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "arrived" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "done_paid" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "done_unpaid" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "finding_booking" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "pass_rider" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "pay" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "pay_trade" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "raincheck" },
	{ id = "Cancel request <Button> @Confirm.lua", screen = "stranger" },
	{ id = "Change price limit <Button> @Confirm.lua", screen = "confirm_place_nobody" },
	{ id = "Clickers <Button> @Window.lua", screen = "confirm_place" },
	{ id = "Clickers <Button> @Window.lua", screen = "confirm_place_nobody" },
	{ id = "Clickers <Button> @Window.lua", screen = "finding_booking" },
	{ id = "Drive <Button> @Window.lua", screen = "confirm_place" },
	{ id = "Drive <Button> @Window.lua", screen = "confirm_place_nobody" },
	{ id = "Drive <Button> @Window.lua", screen = "finding_booking" },
	{ id = "No open driver under your price limit <Button> @Confirm.lua", screen = "confirm_place_nobody" },
	{ id = "Request summon · up to 2g <Button> @Confirm.lua", screen = "confirm_place" },
	{ id = "Ride <Button> @Window.lua", screen = "confirm_place" },
	{ id = "Ride <Button> @Window.lua", screen = "confirm_place_nobody" },
	{ id = "Ride <Button> @Window.lua", screen = "finding_booking" },
	{ id = "Trips <Button> @Window.lua", screen = "confirm_place" },
	{ id = "Trips <Button> @Window.lua", screen = "confirm_place_nobody" },
	{ id = "Trips <Button> @Window.lua", screen = "finding_booking" },
	{ id = "Wide <Button> @Phone.lua", screen = "confirm_place" },
	{ id = "Wide <Button> @Phone.lua", screen = "confirm_place_nobody" },
	{ id = "Wide <Button> @Phone.lua", screen = "finding_booking" },
	{ id = "[circle] <Button> @Confirm.lua", screen = "confirm_place" },
	{ id = "[circle] <Button> @Confirm.lua", screen = "confirm_place_nobody" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm_place" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm_place_nobody" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "finding_booking" },
	{ id = "[circle] <Button> @Window.lua", screen = "confirm_place" },
	{ id = "[circle] <Button> @Window.lua", screen = "confirm_place_nobody" },
	{ id = "[circle] <Button> @Window.lua", screen = "finding_booking" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm_place" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm_place_nobody" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "finding_booking" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "confirm_place_one" },
	{ id = "Clickers <Button> @Window.lua", screen = "confirm_place_one" },
	{ id = "Drive <Button> @Window.lua", screen = "confirm_place_one" },
	{ id = "Request summon · up to 1g <Button> @Confirm.lua", screen = "confirm_place_one" },
	{ id = "Ride <Button> @Window.lua", screen = "confirm_place_one" },
	{ id = "Trips <Button> @Window.lua", screen = "confirm_place_one" },
	{ id = "Wide <Button> @Phone.lua", screen = "confirm_place_one" },
	{ id = "[circle] <Button> @Confirm.lua", screen = "confirm_place_one" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "confirm_place_one" },
	{ id = "[circle] <Button> @Window.lua", screen = "confirm_place_one" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "confirm_place_one" },
	{ id = "-- <Button> @Build.lua", screen = "button_summoning" },
	{ id = "-- <Button> @Build.lua", screen = "button_portal" },
	{ id = "-- <Button> @Build.lua", screen = "menu_chat" },
	{ id = "-- <Button> @Build.lua", screen = "pass_driver" },
	{ id = "-- <Button> @Build.lua", screen = "console_summons45" },
	{ id = "-- <Button> @Build.lua", screen = "console_summons900" },
	{ id = "-- <Button> @Build.lua", screen = "sheet_places" },
	{ id = "-- <Button> @Build.lua", screen = "wizard_noanswer_long" },
	{ id = "-- <Button> @Build.lua", screen = "console_crew_short" },
	{ id = "-- <Button> @Build.lua", screen = "console_crew_empty" },
	{ id = "-- <Button> @Build.lua", screen = "crew_noanswer_long" },
	{ id = "-- <Button> @Build.lua", screen = "console_last_ride_one" },
	{ id = "-- <Button> @Build.lua", screen = "console_last_ride" },
	{ id = "-- <Button> @Build.lua", screen = "gf_console_none" },
	{ id = "-- <Button> @Build.lua", screen = "gf_console_still" },
	{ id = "-- <Button> @Build.lua", screen = "sheet_gf_list" },
	{ id = "-- <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "-- <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "-- <Button> @Build.lua", screen = "simple_menu" },
	{ id = "-- <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "-- <Button> @Build.lua", screen = "rank_card" },
	{ id = "-- <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "-- <Button> @Build.lua", screen = "rank_own" },
	{ id = "-- <Button> @Build.lua", screen = "tip_edge" },
	{ id = "-- <Button> @Build.lua", screen = "tip_long" },
	{ id = "-- <Button> @Build.lua", screen = "tip_whole" },
	{ id = "-- <Button> @Build.lua", screen = "button_waiting" },
	{ id = "-- <Button> @Build.lua", screen = "console_closed" },
	{ id = "-- <Button> @Build.lua", screen = "note" },
	{ id = "-- <Button> @Build.lua", screen = "row_marks" },
	{ id = "-- <Button> @Build.lua", screen = "demand" },
	{ id = "-- <Button> @Build.lua", screen = "pvp" },
	{ id = "-- <Button> @Build.lua", screen = "raid" },
	{ id = "-- <Button> @Build.lua", screen = "wizard_notlock" },
	{ id = "-- <Button> @Build.lua", screen = "wizard_summoner" },
	{ id = "! <Button> @Toasts.lua", screen = "settings_sending" },
	{ id = "Leave group <Button> @Confirm.lua", screen = "finding_booking" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "confirm_place" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "confirm_place_one" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "finding_booking" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_empty" },
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_empty" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_empty" },
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_empty" },
	{ id = "Ride <Button> @Window.lua", screen = "where_to_empty" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_empty" },
	{ id = "Undercity <Button> @Home.lua", screen = "where_to_empty" },
	{ id = "Thunder Bluff <Button> @Home.lua", screen = "where_to_empty" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_empty" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "where_to_empty" },
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_empty" },
	{ id = "Trips <Button> @Window.lua", screen = "where_to_empty" },
	{ id = "Drive <Button> @Window.lua", screen = "where_to_empty" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_to_empty" },
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_empty" },
	{ id = "! <Button> @Toasts.lua", screen = "where_to_empty" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_to_one" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_one" },
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_one" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_one" },
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_one" },
	{ id = "Ride <Button> @Window.lua", screen = "where_to_one" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "where_to_one" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_one" },
	{ id = "Undercity <Button> @Home.lua", screen = "where_to_one" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_one" },
	{ id = "Summon me <Button> @Home.lua", screen = "where_to_one" },
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_one" },
	{ id = "Trips <Button> @Window.lua", screen = "where_to_one" },
	{ id = "Drive <Button> @Window.lua", screen = "where_to_one" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_to_one" },
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_one" },
	{ id = "! <Button> @Toasts.lua", screen = "where_to_one" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_to_three" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_three" },
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_three" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_three" },
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_three" },
	{ id = "Ride <Button> @Window.lua", screen = "where_to_three" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_three" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "where_to_three" },
	{ id = "Ratchet <Button> @Home.lua", screen = "where_to_three" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_three" },
	{ id = "Summon me <Button> @Home.lua", screen = "where_to_three" },
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_three" },
	{ id = "Trips <Button> @Window.lua", screen = "where_to_three" },
	{ id = "Drive <Button> @Window.lua", screen = "where_to_three" },
	{ id = "2 <Button> @Minimap.lua", screen = "where_to_three" },
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_three" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_to_long" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_to_long" },
	{ id = "Wide <Button> @Phone.lua", screen = "where_to_long" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_to_long" },
	{ id = "[circle] <Button> @Window.lua", screen = "where_to_long" },
	{ id = "Ride <Button> @Window.lua", screen = "where_to_long" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "where_to_long" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "where_to_long" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_to_long" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_to_long" },
	{ id = "Summon me <Button> @Home.lua", screen = "where_to_long" },
	{ id = "See all drivers <Button> @Home.lua", screen = "where_to_long" },
	{ id = "Trips <Button> @Window.lua", screen = "where_to_long" },
	{ id = "Drive <Button> @Window.lua", screen = "where_to_long" },
	{ id = "2 <Button> @Minimap.lua", screen = "where_to_long" },
	{ id = "Clickers <Button> @Window.lua", screen = "where_to_long" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_sending" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_undo" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_undo_news" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_long" },
	{ id = "Free only <Button> @ListBar.lua", screen = "toast_long" },
	{ id = "All <Button> @Home.lua", screen = "toast_long" },
	{ id = "2 <Button> @Minimap.lua", screen = "toast_long" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "toast_long" },
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_long" },
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_long" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_long" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_longword" },
	{ id = "Free only <Button> @ListBar.lua", screen = "toast_longword" },
	{ id = "All <Button> @Home.lua", screen = "toast_longword" },
	{ id = "2 <Button> @Minimap.lua", screen = "toast_longword" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "toast_longword" },
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_longword" },
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_longword" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_long_stack" },
	{ id = "Free only <Button> @ListBar.lua", screen = "toast_long_stack" },
	{ id = "All <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "2 <Button> @Minimap.lua", screen = "toast_long_stack" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_long_stack" },
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_long_stack" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "2 <Button> @Minimap.lua", screen = "messages_line_greet" },
	{ id = "2 <Button> @Minimap.lua", screen = "messages_line_pay" },
	{ id = "2 <Button> @Minimap.lua", screen = "messages_line_next" },
	{ id = "Back <Button> @Home.lua", screen = "simple_home" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_home" },
	{ id = "Free only <Button> @ListBar.lua", screen = "simple_home" },
	{ id = "All <Button> @Home.lua", screen = "simple_home" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_home" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_home" },
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_home" },
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_home" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_home" },
	{ id = "Back <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_home_empty" },
	{ id = "Free only <Button> @ListBar.lua", screen = "simple_home_empty" },
	{ id = "All <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_home_empty" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_home_empty" },
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_home_empty" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_home_empty" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_confirm" },
	{ id = "Back <Button> @Home.lua", screen = "simple_ride" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_ride" },
	{ id = "Free only <Button> @ListBar.lua", screen = "simple_ride" },
	{ id = "All <Button> @Home.lua", screen = "simple_ride" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_ride" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_ride" },
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_ride" },
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_ride" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_ride" },
	{ id = "Back <Button> @Home.lua", screen = "simple_pay" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_pay" },
	{ id = "Free only <Button> @ListBar.lua", screen = "simple_pay" },
	{ id = "All <Button> @Home.lua", screen = "simple_pay" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_pay" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_pay" },
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_pay" },
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_pay" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_pay" },
	{ id = "Back <Button> @Home.lua", screen = "simple_done" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_done" },
	{ id = "Free only <Button> @ListBar.lua", screen = "simple_done" },
	{ id = "All <Button> @Home.lua", screen = "simple_done" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_done" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_done" },
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_done" },
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_done" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_done" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_trips" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_settings" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_settings_driving" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_console_open" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_console_closed" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_menu" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_sheet" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_earnings" },
	{ id = "2 <Button> @Minimap.lua", screen = "rank_card" },
	{ id = "2 <Button> @Minimap.lua", screen = "first_fare_card" },
	{ id = "2 <Button> @Minimap.lua", screen = "rank_own" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_merged" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_merged_big" },
	{ id = "2 <Button> @Minimap.lua", screen = "tip_edge" },
	{ id = "2 <Button> @Minimap.lua", screen = "tip_long" },
	{ id = "2 <Button> @Minimap.lua", screen = "tip_whole" },
	{ id = "2 <Button> @Minimap.lua", screen = "tip_chip" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_gf" },
	{ id = "All <Button> @Home.lua", screen = "home_gf" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf_busy" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_gf_busy" },
	{ id = "All <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf_busy" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf_busy" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf_busy" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf_busy" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf_empty" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_gf_empty" },
	{ id = "All <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf_empty" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf_empty" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf_empty" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf_empty" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_gf_empty_tall" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_gf_empty_tall" },
	{ id = "All <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_gf_empty_tall" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_gf_empty_tall" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_gf_empty_tall" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_gf_empty_tall" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_heard" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_heard" },
	{ id = "All <Button> @Home.lua", screen = "home_heard" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_heard" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_heard" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_heard" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_heard" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_heard" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_heard_few" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_heard_few" },
	{ id = "All <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_heard_few" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_heard_few" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_heard_few" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_heard_few" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_heard_empty" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_heard_empty" },
	{ id = "All <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_heard_empty" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_heard_empty" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_heard_empty" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_heard_empty" },
	{ id = "Crew <Button> @Draw.lua", screen = "simple_console_open" },
	{ id = "Crew <Button> @Build.lua", screen = "simple_console_open" },
	{ id = "Crew <Button> @Draw.lua", screen = "simple_console_closed" },
	{ id = "Crew <Button> @Build.lua", screen = "simple_console_closed" },
	{ id = "Crew <Button> @Draw.lua", screen = "simple_menu" },
	{ id = "Crew <Button> @Build.lua", screen = "simple_menu" },
	{ id = "Crew <Button> @Draw.lua", screen = "simple_sheet" },
	{ id = "Crew <Button> @Build.lua", screen = "simple_sheet" },
	{ id = "Crew <Button> @Draw.lua", screen = "rank_card" },
	{ id = "Crew <Button> @Build.lua", screen = "rank_card" },
	{ id = "Crew <Button> @Draw.lua", screen = "first_fare_card" },
	{ id = "Crew <Button> @Build.lua", screen = "first_fare_card" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "button_summoning" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "button_portal" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "menu_chat" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "pass_driver" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_summons45" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_summons900" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_places" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wizard_noanswer_long" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_crew_short" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_crew_empty" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "crew_noanswer_long" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_last_ride_one" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_last_ride" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "gf_console_none" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "gf_console_still" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_gf_list" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "rank_own" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "tip_edge" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "tip_long" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "tip_whole" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "button_waiting" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_closed" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "note" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "row_marks" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "demand" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "pvp" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "raid" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wizard_notlock" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wizard_summoner" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_lead_whispered" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_lead_whispered" },
	{ id = "-- <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Clickers <Button> @Window.lua", screen = "console_lead_whispered" },
	{ id = "Closed <Button> @Button.lua", screen = "console_lead_whispered" },
	{ id = "Crew <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Customers <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "D <Button> @Rows.lua", screen = "console_lead_whispered" },
	{ id = "Drive <Button> @Window.lua", screen = "console_lead_whispered" },
	{ id = "Earnings <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Invite to Wuber <Button> @Rows.lua", screen = "console_lead_whispered" },
	{ id = "Messages <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Options <Button> @Rows.lua", screen = "console_lead_whispered" },
	{ id = "Pause <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Raid summons <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Ride <Button> @Window.lua", screen = "console_lead_whispered" },
	{ id = "Sell summons <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Trips <Button> @Window.lua", screen = "console_lead_whispered" },
	{ id = "Wide <Button> @Phone.lua", screen = "console_lead_whispered" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "console_lead_whispered" },
	{ id = "[circle] <Button> @Window.lua", screen = "console_lead_whispered" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_lead_whispered" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_lead_whispered" },
	{ id = "Open <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Advertise <Button> @Build.lua", screen = "console_lead_whispered" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_lead_whispered" },
	{ id = "Reply <Button> @Rows.lua", screen = "console_lead_whispered" },
	{ id = "E <Button> @Rows.lua", screen = "console_lead_whispered" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_long" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_longword" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_long_stack" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_home" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_home_empty" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_ride" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_pay" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_done" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf_busy" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf_empty" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_gf_empty_tall" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_heard" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_heard_few" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_heard_empty" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "More <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "drivers_online_real" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_search" },
	{ id = "More <Button> @Home.lua", screen = "home_search" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_empty" },
	{ id = "More <Button> @Home.lua", screen = "home_empty" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "home_empty" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_bounty" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "worldmap" },
	{ id = "More <Button> @Home.lua", screen = "worldmap" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "worldmap" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "portal" },
	{ id = "More <Button> @Home.lua", screen = "portal" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "portal" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "portal_founder" },
	{ id = "More <Button> @Home.lua", screen = "portal_founder" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "portal_founder" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "tracker" },
	{ id = "More <Button> @Home.lua", screen = "tracker" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "tracker" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pass_rider" },
	{ id = "More <Button> @Home.lua", screen = "pass_rider" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pass_rider" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pay" },
	{ id = "More <Button> @Home.lua", screen = "pay" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pay" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "arrived" },
	{ id = "More <Button> @Home.lua", screen = "arrived" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "arrived" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pay_trade" },
	{ id = "More <Button> @Home.lua", screen = "pay_trade" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pay_trade" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "stranger" },
	{ id = "More <Button> @Home.lua", screen = "stranger" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "stranger" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "done_paid" },
	{ id = "More <Button> @Home.lua", screen = "done_paid" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "done_paid" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "More <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "done_unpaid" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "raincheck" },
	{ id = "More <Button> @Home.lua", screen = "raincheck" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "raincheck" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "chat_home" },
	{ id = "More <Button> @Home.lua", screen = "chat_home" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "chat_home" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "tipcard" },
	{ id = "More <Button> @Home.lua", screen = "tipcard" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "tipcard" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "More <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "worldmap_sea" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_usual" },
	{ id = "More <Button> @Home.lua", screen = "home_usual" },
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "home_usual" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "sheet_done" },
	{ id = "More <Button> @Home.lua", screen = "sheet_done" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "sheet_home_online" },
	{ id = "More <Button> @Home.lua", screen = "sheet_home_online" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_251" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_252" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_253" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_260" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "More <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_off" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "More <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_unavail" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "More <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_mage" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "More <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_eats_on" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_empty_more" },
	{ id = "Wide <Button> @Phone.lua", screen = "home_empty_more" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_empty_more" },
	{ id = "[circle] <Button> @Window.lua", screen = "home_empty_more" },
	{ id = "Ride <Button> @Window.lua", screen = "home_empty_more" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_empty_more" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "home_empty_more" },
	{ id = "Free only <Button> @ListBar.lua", screen = "home_empty_more" },
	{ id = "Trips <Button> @Window.lua", screen = "home_empty_more" },
	{ id = "Drive <Button> @Window.lua", screen = "home_empty_more" },
	{ id = "All <Button> @Home.lua", screen = "home_empty_more" },
	{ id = "2 <Button> @Minimap.lua", screen = "home_empty_more" },
	{ id = "Clickers <Button> @Window.lua", screen = "home_empty_more" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "home_empty_more" },
	{ id = "(long text) <Button> @Cards.lua", screen = "home_empty_more" },
	{ id = "[icons] <Button> @Cards.lua", screen = "home_empty_more" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_empty_more" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_empty_more" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "simple_home_empty_more" },
	{ id = "Wide <Button> @Phone.lua", screen = "simple_home_empty_more" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "simple_home_empty_more" },
	{ id = "[circle] <Button> @Window.lua", screen = "simple_home_empty_more" },
	{ id = "Ride <Button> @Window.lua", screen = "simple_home_empty_more" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "simple_home_empty_more" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "simple_home_empty_more" },
	{ id = "Free only <Button> @ListBar.lua", screen = "simple_home_empty_more" },
	{ id = "Trips <Button> @Window.lua", screen = "simple_home_empty_more" },
	{ id = "Drive <Button> @Window.lua", screen = "simple_home_empty_more" },
	{ id = "All <Button> @Home.lua", screen = "simple_home_empty_more" },
	{ id = "2 <Button> @Minimap.lua", screen = "simple_home_empty_more" },
	{ id = "Clickers <Button> @Window.lua", screen = "simple_home_empty_more" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "simple_home_empty_more" },
	{ id = "(long text) <Button> @Cards.lua", screen = "simple_home_empty_more" },
	{ id = "[icons] <Button> @Cards.lua", screen = "simple_home_empty_more" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "simple_home_empty_more" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "simple_home_empty_more" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_helper_outdated" },
	{ id = "Wide <Button> @Phone.lua", screen = "settings_helper_outdated" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_helper_outdated" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_helper_outdated" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_helper_outdated" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_helper_outdated" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_helper_outdated" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_helper_outdated" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_helper_outdated" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "toast_stay_prompt" },
	{ id = "Wide <Button> @Phone.lua", screen = "toast_stay_prompt" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "toast_stay_prompt" },
	{ id = "[circle] <Button> @Window.lua", screen = "toast_stay_prompt" },
	{ id = "Ride <Button> @Window.lua", screen = "toast_stay_prompt" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "toast_stay_prompt" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "toast_stay_prompt" },
	{ id = "Free only <Button> @ListBar.lua", screen = "toast_stay_prompt" },
	{ id = "Trips <Button> @Window.lua", screen = "toast_stay_prompt" },
	{ id = "Drive <Button> @Window.lua", screen = "toast_stay_prompt" },
	{ id = "All <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "2 <Button> @Minimap.lua", screen = "toast_stay_prompt" },
	{ id = "Clickers <Button> @Window.lua", screen = "toast_stay_prompt" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "toast_stay_prompt" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "toast_stay_prompt" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "toast_stay_prompt" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "toast_stay_prompt" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "(long text) <Button> @Cards.lua", screen = "toast_stay_prompt" },
	{ id = "[icons] <Button> @Cards.lua", screen = "toast_stay_prompt" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "toast_stay_prompt" },
	{ id = "Undo <Button> @Toasts.lua", screen = "toast_stay_prompt" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_trophy_driving" },
	{ id = "Wide <Button> @Phone.lua", screen = "sheet_trophy_driving" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_trophy_driving" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_trophy_driving" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_trophy_driving" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_trophy_driving" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_trophy_driving" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "sheet_trophy_driving" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_trophy_driving" },
	{ id = "[circle] <Button> @Trips.lua", screen = "sheet_trophy_driving" },
	{ id = "Trophy shelf <Frame> @Shelf.lua", screen = "sheet_trophy_driving" },
	{ id = "[circle] <Button> @Shelf.lua", screen = "sheet_trophy_driving" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "clicker_toast" },
	{ id = "Wide <Button> @Phone.lua", screen = "clicker_toast" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "clicker_toast" },
	{ id = "[circle] <Button> @Window.lua", screen = "clicker_toast" },
	{ id = "Ride <Button> @Window.lua", screen = "clicker_toast" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "clicker_toast" },
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "clicker_toast" },
	{ id = "Free only <Button> @ListBar.lua", screen = "clicker_toast" },
	{ id = "Trips <Button> @Window.lua", screen = "clicker_toast" },
	{ id = "Drive <Button> @Window.lua", screen = "clicker_toast" },
	{ id = "All <Button> @Home.lua", screen = "clicker_toast" },
	{ id = "2 <Button> @Minimap.lua", screen = "clicker_toast" },
	{ id = "Clickers <Button> @Window.lua", screen = "clicker_toast" },
	{ id = "Mia needs a clicker. <Button> @Toasts.lua", screen = "clicker_toast" },
	{ id = "Feathermoon Stronghold <Button> @Home.lua", screen = "clicker_toast" },
	{ id = "(long text) <Button> @Cards.lua", screen = "clicker_toast" },
	{ id = "[icons] <Button> @Cards.lua", screen = "clicker_toast" },
	{ id = "Booty Bay <Button> @Home.lua", screen = "clicker_toast" },
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "clicker_toast" },
	{ id = "Click to help <Button> @Toasts.lua", screen = "clicker_toast" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_realm_type_unknown" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_realm_type_unknown" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_realm_type_unknown" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_realm_type_unknown" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_realm_type_unknown" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_realm_type_unknown" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_realm_type_unknown" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_realm_type_unknown" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "settings_realm_type_chosen" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "settings_realm_type_chosen" },
	{ id = "[circle] <Button> @Window.lua", screen = "settings_realm_type_chosen" },
	{ id = "Ride <Button> @Window.lua", screen = "settings_realm_type_chosen" },
	{ id = "Trips <Button> @Window.lua", screen = "settings_realm_type_chosen" },
	{ id = "Drive <Button> @Window.lua", screen = "settings_realm_type_chosen" },
	{ id = "2 <Button> @Minimap.lua", screen = "settings_realm_type_chosen" },
	{ id = "Clickers <Button> @Window.lua", screen = "settings_realm_type_chosen" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_long" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_long" },
	{ id = "Summon me <Button> @Home.lua", screen = "toast_long" },
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_long" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Summon me <Button> @Home.lua", screen = "toast_longword" },
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_longword" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "Summon me <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_long_stack" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "feedback_sheet" },
	{ id = "Wide <Button> @Phone.lua", screen = "feedback_sheet" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "feedback_sheet" },
	{ id = "[circle] <Button> @Window.lua", screen = "feedback_sheet" },
	{ id = "Ride <Button> @Window.lua", screen = "feedback_sheet" },
	{ id = "Trips <Button> @Window.lua", screen = "feedback_sheet" },
	{ id = "Drive <Button> @Window.lua", screen = "feedback_sheet" },
	{ id = "2 <Button> @Minimap.lua", screen = "feedback_sheet" },
	{ id = "Clickers <Button> @Window.lua", screen = "feedback_sheet" },
	{ id = "[circle] <Button> @Panel.lua", screen = "feedback_sheet" },
	{ id = "Ask or search: how do I mute sounds? <Frame> @Find.lua", screen = "feedback_sheet" },
	{ id = "(no label) Find.lua <EditBox> @Find.lua", screen = "feedback_sheet" },
	{ id = "[pill] <Button> @Find.lua", screen = "feedback_sheet" },
	{ id = "Riding <Button> @Find.lua", screen = "feedback_sheet" },
	{ id = "Driving <Button> @Find.lua", screen = "feedback_sheet" },
	{ id = "Map <Button> @Find.lua", screen = "feedback_sheet" },
	{ id = "Sound and effects <Button> @Find.lua", screen = "feedback_sheet" },
	{ id = "12 settings reset. <Button> @Toasts.lua", screen = "feedback_sheet" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "feedback_sheet" },
	{ id = "Read more <Button> @WhatsNew.lua", screen = "feedback_sheet" },
	{ id = "Not now <Button> @WhatsNew.lua", screen = "feedback_sheet" },
	{ id = "Undo <Button> @Toasts.lua", screen = "feedback_sheet" },
	{ id = "curseforge.com/wow/addons/wuber <Frame> @Panel.lua", screen = "feedback_sheet" },
	{ id = "curseforge.com/wow/addons/wuber <EditBox> @Panel.lua", screen = "feedback_sheet" },
	{ id = "Show a tip <Button> @Panel.lua", screen = "feedback_sheet" },
	{ id = "Report a bug <Button> @Panel.lua", screen = "feedback_sheet" },
	{ id = "Send feedback <Button> @Panel.lua", screen = "feedback_sheet" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "feedback_sheet" },
	{ id = "[circle] <Button> @Bug.lua", screen = "feedback_sheet" },
	{ id = "[rounded] <Frame> @Bug.lua", screen = "feedback_sheet" },
	{ id = "(no label) Bug.lua <EditBox> @Bug.lua", screen = "feedback_sheet" },
	{ id = "Send <Button> @Bug.lua", screen = "feedback_sheet" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "helper_shift" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "helper_shift" },
	{ id = "-- <Button> @Build.lua", screen = "helper_shift" },
	{ id = "50s to Undercity <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Blocked <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Clickers <Button> @Window.lua", screen = "helper_shift" },
	{ id = "Closed <Frame> @Build.lua", screen = "helper_shift" },
	{ id = "Crew <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Customers <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Drive <Button> @Window.lua", screen = "helper_shift" },
	{ id = "Earnings <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Messages <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Pause <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Raid summons <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Ride <Button> @Window.lua", screen = "helper_shift" },
	{ id = "Sell summons <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Shift complete <Frame> @Sheets.lua", screen = "helper_shift" },
	{ id = "Trips <Button> @Window.lua", screen = "helper_shift" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "helper_shift" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "helper_shift" },
	{ id = "[circle] <Button> @Window.lua", screen = "helper_shift" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "helper_shift" },
	{ id = "Open <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Advertise <Button> @Build.lua", screen = "helper_shift" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "helper_shift" },
	{ id = "Nice <Button> @Sheets.lua", screen = "helper_shift" },
	{ id = "Orgrimmar <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "See all drivers <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "Somewhere else <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "Summon me <Button> @Home.lua", screen = "toast_stay_prompt" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_264" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_264" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_264" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_264" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_264" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_264" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_264" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_264" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_264" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_264" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_264" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_264" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_264" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_264" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_264" },
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "wishes_closed_toast" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "wishes_closed_toast" },
	{ id = "Wide <Button> @Phone.lua", screen = "wishes_closed_toast" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "wishes_closed_toast" },
	{ id = "[circle] <Button> @Window.lua", screen = "wishes_closed_toast" },
	{ id = "Ride <Button> @Window.lua", screen = "wishes_closed_toast" },
	{ id = "Trips <Button> @Window.lua", screen = "wishes_closed_toast" },
	{ id = "Drive <Button> @Window.lua", screen = "wishes_closed_toast" },
	{ id = "Sell summons <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Raid summons <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "-- <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Open <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Pause <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Advertise <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "2 <Button> @Minimap.lua", screen = "wishes_closed_toast" },
	{ id = "Closed <Button> @Button.lua", screen = "wishes_closed_toast" },
	{ id = "Clickers <Button> @Window.lua", screen = "wishes_closed_toast" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "wishes_closed_toast" },
	{ id = "Crew <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "wishes_closed_toast" },
	{ id = "Messages <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Earnings <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "Customers <Button> @Build.lua", screen = "wishes_closed_toast" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "improve_sheet" },
	{ id = "Wide <Button> @Phone.lua", screen = "improve_sheet" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "improve_sheet" },
	{ id = "[circle] <Button> @Window.lua", screen = "improve_sheet" },
	{ id = "Ride <Button> @Window.lua", screen = "improve_sheet" },
	{ id = "Trips <Button> @Window.lua", screen = "improve_sheet" },
	{ id = "Drive <Button> @Window.lua", screen = "improve_sheet" },
	{ id = "2 <Button> @Minimap.lua", screen = "improve_sheet" },
	{ id = "Clickers <Button> @Window.lua", screen = "improve_sheet" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "improve_sheet" },
	{ id = "[circle] <Button> @Bug.lua", screen = "improve_sheet" },
	{ id = "(long text) <Frame> @Bug.lua", screen = "improve_sheet" },
	{ id = "(long text) <EditBox> @Bug.lua", screen = "improve_sheet" },
	{ id = "Select all <Button> @Bug.lua", screen = "improve_sheet" },
	{ id = "[circle] <Button> @Panel.lua", screen = "improve_sheet" },
	{ id = "curseforge.com/wow/addons/wuber <Frame> @Panel.lua", screen = "improve_sheet" },
	{ id = "curseforge.com/wow/addons/wuber <EditBox> @Panel.lua", screen = "improve_sheet" },
	{ id = "Show a tip <Button> @Panel.lua", screen = "improve_sheet" },
	{ id = "Report a bug <Button> @Panel.lua", screen = "improve_sheet" },
	{ id = "Send feedback <Button> @Panel.lua", screen = "improve_sheet" },
	{ id = "2 <Button> @Minimap.lua", screen = "riders_looking_seehow" },
	{ id = "2 <Button> @Minimap.lua", screen = "riders_looking_toast" },
	{ id = "2 <Button> @Minimap.lua", screen = "tip_riders_looking" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "coupon_customers" },
	{ id = "Wide <Button> @Phone.lua", screen = "coupon_customers" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "coupon_customers" },
	{ id = "[circle] <Button> @Window.lua", screen = "coupon_customers" },
	{ id = "Ride <Button> @Window.lua", screen = "coupon_customers" },
	{ id = "Trips <Button> @Window.lua", screen = "coupon_customers" },
	{ id = "Drive <Button> @Window.lua", screen = "coupon_customers" },
	{ id = "2 <Button> @Minimap.lua", screen = "coupon_customers" },
	{ id = "Clickers <Button> @Window.lua", screen = "coupon_customers" },
	{ id = "[circle] <Button> @Screens.lua", screen = "coupon_customers" },
	{ id = "Mira <Frame> @Customers.lua", screen = "coupon_customers" },
	{ id = "Mira <EditBox> @Customers.lua", screen = "coupon_customers" },
	{ id = "Issue coupon <Button> @Customers.lua", screen = "coupon_customers" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_coupon_note" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_coupon_note" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_coupon_note" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_coupon_note" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_coupon_note" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_coupon_note" },
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "-- <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Open <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Pause <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_coupon_note" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_coupon_note" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_coupon_note" },
	{ id = "Dan Rider <Frame> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "[circle] <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "(long text) <Frame> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "(no label) Customers.lua <EditBox> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Save <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Unblock <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Don't serve again until 17 Dec <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Redeem coupon <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Cancel <Button> @Customers.lua", screen = "sheet_coupon_note" },
	{ id = "Crew <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_coupon_note" },
	{ id = "Messages <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "Customers <Button> @Build.lua", screen = "sheet_coupon_note" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_coupon_redeemed" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_coupon_redeemed" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "-- <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Open <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Pause <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Dan · Coupon redeemed <Button> @Toasts.lua", screen = "sheet_coupon_redeemed" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Dan Rider <Frame> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "[circle] <Button> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "(long text) <Frame> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "(no label) Customers.lua <EditBox> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Save <Button> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Unblock <Button> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Don't serve again until 17 Dec <Button> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Issue coupon <Button> @Customers.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Crew <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Messages <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "Customers <Button> @Build.lua", screen = "sheet_coupon_redeemed" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_coupon_menu" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_coupon_menu" },
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_coupon_menu" },
	{ id = "Ride <Button> @Window.lua", screen = "sheet_coupon_menu" },
	{ id = "Trips <Button> @Window.lua", screen = "sheet_coupon_menu" },
	{ id = "Drive <Button> @Window.lua", screen = "sheet_coupon_menu" },
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "-- <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Open <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Pause <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_coupon_menu" },
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_coupon_menu" },
	{ id = "Dan · Coupon redeemed <Button> @Toasts.lua", screen = "sheet_coupon_menu" },
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_coupon_menu" },
	{ id = "Dan Rider <Frame> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "[circle] <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Mark as paid <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Not a rider (a helper) <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Take off the list <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Block... <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Already uses Wuber <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Note... <Button> @Customers.lua", screen = "sheet_coupon_menu" },
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_coupon_menu" },
	{ id = "Redeem coupon <Button> @Sheets.lua", screen = "sheet_coupon_menu" },
	{ id = "Crew <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_coupon_menu" },
	{ id = "Messages <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "Customers <Button> @Build.lua", screen = "sheet_coupon_menu" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_265" },
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_265" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_265" },
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_265" },
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_265" },
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_265" },
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_265" },
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_265" },
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_265" },
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_265" },
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_265" },
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_265" },
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_265" },
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_265" },
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_265" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "netreport_sheet" },
	{ id = "Wide <Button> @Phone.lua", screen = "netreport_sheet" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "netreport_sheet" },
	{ id = "[circle] <Button> @Window.lua", screen = "netreport_sheet" },
	{ id = "Ride <Button> @Window.lua", screen = "netreport_sheet" },
	{ id = "Trips <Button> @Window.lua", screen = "netreport_sheet" },
	{ id = "Drive <Button> @Window.lua", screen = "netreport_sheet" },
	{ id = "2 <Button> @Minimap.lua", screen = "netreport_sheet" },
	{ id = "Clickers <Button> @Window.lua", screen = "netreport_sheet" },
	{ id = "[circle] <Button> @Panel.lua", screen = "netreport_sheet" },
	{ id = "Ask or search: how do I mute sounds? <Frame> @Find.lua", screen = "netreport_sheet" },
	{ id = "(no label) Find.lua <EditBox> @Find.lua", screen = "netreport_sheet" },
	{ id = "[pill] <Button> @Find.lua", screen = "netreport_sheet" },
	{ id = "Riding <Button> @Find.lua", screen = "netreport_sheet" },
	{ id = "Driving <Button> @Find.lua", screen = "netreport_sheet" },
	{ id = "Map <Button> @Find.lua", screen = "netreport_sheet" },
	{ id = "Sound and effects <Button> @Find.lua", screen = "netreport_sheet" },
	{ id = "(no label) Bug.lua <Frame> @Bug.lua", screen = "netreport_sheet" },
	{ id = "[circle] <Button> @Bug.lua", screen = "netreport_sheet" },
	{ id = "(long text) <Frame> @Bug.lua", screen = "netreport_sheet" },
	{ id = "(long text) <EditBox> @Bug.lua", screen = "netreport_sheet" },
	{ id = "Select all <Button> @Bug.lua", screen = "netreport_sheet" },
	{ id = "curseforge.com/wow/addons/wuber <Frame> @Panel.lua", screen = "netreport_sheet" },
	{ id = "curseforge.com/wow/addons/wuber <EditBox> @Panel.lua", screen = "netreport_sheet" },
	{ id = "Show a tip <Button> @Panel.lua", screen = "netreport_sheet" },
	{ id = "Report a bug <Button> @Panel.lua", screen = "netreport_sheet" },
	{ id = "Send feedback <Button> @Panel.lua", screen = "netreport_sheet" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "stow_shelf" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "stow_shelf" },
	{ id = "[circle] <Button> @Window.lua", screen = "stow_shelf" },
	{ id = "Ride <Button> @Window.lua", screen = "stow_shelf" },
	{ id = "Trips <Button> @Window.lua", screen = "stow_shelf" },
	{ id = "Drive <Button> @Window.lua", screen = "stow_shelf" },
	{ id = "2 <Button> @Minimap.lua", screen = "stow_shelf" },
	{ id = "Clickers <Button> @Window.lua", screen = "stow_shelf" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "stow_stage_lift" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "stow_stage_lift" },
	{ id = "[circle] <Button> @Window.lua", screen = "stow_stage_lift" },
	{ id = "Ride <Button> @Window.lua", screen = "stow_stage_lift" },
	{ id = "Trips <Button> @Window.lua", screen = "stow_stage_lift" },
	{ id = "Drive <Button> @Window.lua", screen = "stow_stage_lift" },
	{ id = "2 <Button> @Minimap.lua", screen = "stow_stage_lift" },
	{ id = "Clickers <Button> @Window.lua", screen = "stow_stage_lift" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "stow_stage_address" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "stow_stage_address" },
	{ id = "[circle] <Button> @Window.lua", screen = "stow_stage_address" },
	{ id = "Ride <Button> @Window.lua", screen = "stow_stage_address" },
	{ id = "Trips <Button> @Window.lua", screen = "stow_stage_address" },
	{ id = "Drive <Button> @Window.lua", screen = "stow_stage_address" },
	{ id = "2 <Button> @Minimap.lua", screen = "stow_stage_address" },
	{ id = "Clickers <Button> @Window.lua", screen = "stow_stage_address" },
	{ id = "[circle] <Button> @Card.lua", screen = "stow_stage_address" },
	{ id = "[color] <Button> @Stage.lua", screen = "stow_stage_address" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "stow_payoff" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "stow_payoff" },
	{ id = "[circle] <Button> @Window.lua", screen = "stow_payoff" },
	{ id = "Ride <Button> @Window.lua", screen = "stow_payoff" },
	{ id = "Trips <Button> @Window.lua", screen = "stow_payoff" },
	{ id = "Drive <Button> @Window.lua", screen = "stow_payoff" },
	{ id = "2 <Button> @Minimap.lua", screen = "stow_payoff" },
	{ id = "Clickers <Button> @Window.lua", screen = "stow_payoff" },
	{ id = "[signal] <Frame> @Phone.lua", screen = "stow_list" },
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "stow_list" },
	{ id = "[circle] <Button> @Window.lua", screen = "stow_list" },
	{ id = "Ride <Button> @Window.lua", screen = "stow_list" },
	{ id = "Trips <Button> @Window.lua", screen = "stow_list" },
	{ id = "Drive <Button> @Window.lua", screen = "stow_list" },
	{ id = "2 <Button> @Minimap.lua", screen = "stow_list" },
	{ id = "Clickers <Button> @Window.lua", screen = "stow_list" },
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "arrived" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "done_paid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "done_unpaid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "drivers_online_real" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "pay_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "portal_founder" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "raincheck" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "stranger" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "tracker" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "worldmap" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "chat_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_usual" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "tipcard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "worldmap_sea" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Find a summon <Button> @Card.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Passenger list <Button> @Card.lua", screen = "flightmap_page" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Thunder Bluff <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Thunder Bluff <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Undercity <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Thunder Bluff <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Somewhere else <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "See all drivers <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "1 Stowaway out today <Button> @FlightMap.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sort: Price <Button> @ListBar.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open now <Button> @ListBar.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Cards.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Confirm.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Driver went offline <Button> @Confirm.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "hide_names_confirm" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "hide_names_console" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Screens.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mira <Frame> @Customers.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mira <EditBox> @Customers.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Issue coupon <Button> @Customers.lua", screen = "hide_names_customers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Start <Button> @Decide.lua", screen = "yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip: I'm happy with the defaults <Button> @Decide.lua", screen = "yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_reply" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_reply" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Yes, whisper Bramble (recommended) <Button> @Decide.lua", screen = "yd_reply" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "No, I'll answer myself <Button> @Decide.lua", screen = "yd_reply" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_reply" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_portals" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_portals" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Yes, offer a summon (recommended) <Button> @Decide.lua", screen = "yd_portals" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "No, only summon requests <Button> @Decide.lua", screen = "yd_portals" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_portals" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_invite" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_invite" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Yes, invite Grimble (recommended) <Button> @Decide.lua", screen = "yd_invite" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "No, I'll invite myself <Button> @Decide.lua", screen = "yd_invite" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_invite" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_price" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_price" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Decide.lua", screen = "yd_price" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "No, answer anyway at my price <Button> @Decide.lua", screen = "yd_price" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_price" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_leavers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_leavers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Block quietly (recommended) <Button> @Decide.lua", screen = "yd_leavers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Block and tell them <Button> @Decide.lua", screen = "yd_leavers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Do nothing <Button> @Decide.lua", screen = "yd_leavers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_leavers" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_clickers_what" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_clickers_what" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_clickers_what" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @Decide.lua", screen = "yd_clickers_what" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_clickers_where" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_clickers_where" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_clickers_where" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @Decide.lua", screen = "yd_clickers_where" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_clickers_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_clickers_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(long text) <Button> @Decide.lua", screen = "yd_clickers_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Keep driving with clickers offline <Button> @Decide.lua", screen = "yd_clickers_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_clickers_none" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_window" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_window" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_window" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Decide.lua", screen = "yd_window" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_ready" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_ready" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_ready" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Decide.lua", screen = "yd_ready" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "yd_ready_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "yd_ready_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Back <Button> @Decide.lua", screen = "yd_ready_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Start driving <Button> @Decide.lua", screen = "yd_ready_open" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @WhatsNew.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Got it <Button> @WhatsNew.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Decide.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Start <Button> @Decide.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip: I'm happy with the defaults <Button> @Decide.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_yd_first" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Frame> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Dan Rider <Frame> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Invite <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Mark as paid <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Not a rider (a helper) <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Note... <Button> @Customers.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Gifted <Button> @Customers.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Issue coupon <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Send \"Get Wuber\" <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Oops, false lead <Button> @Sheets.lua", screen = "sheet_falselead_menu" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "arrived" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "done_paid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "done_unpaid" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "pass_rider" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "pay_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "portal_founder" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "raincheck" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "stranger" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "tracker" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "worldmap" }, -- added by tools/update-gates.sh: probe it, then remove this line
	-- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "chat_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_usual" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "tipcard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "worldmap_sea" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "toast_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "toast_long_stack" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "toast_longword" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "toast_stay_prompt" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_253" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_260" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_chip_count" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_chip_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_chip_here" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_to_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_to_long" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_to_one" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "where_to_three" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_eats_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_eats_off" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_eats_on" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "home_eats_unavail" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_253" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_260" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_264" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_265" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_270" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_275" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "simple_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "simple_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "simple_home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "simple_pay" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "simple_ride" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell a Warlock <Button> @Home.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell a Warlock <Button> @Home.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "flightmap_row" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "clicker_toast" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "hide_names_home" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_gf" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_gf_busy" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_gf_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_gf_empty_tall" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_heard" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_heard_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_heard_few" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "simple_home_empty_more" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive with Wuber <Button> @Home.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "More <Button> @Home.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Tell me when a driver opens <Button> @Home.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Minimap.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "pay_baller" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_280a" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_280b" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "STOWAWAYS <Button> @FlightMap.lua", screen = "whatsnew_list_280c" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "drivers_online_real" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_bounty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_empty" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_search" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "sheet_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "sheet_home_online" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Overlay.lua", screen = "home_tutorial_rider_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Close <Button> @Practice.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Summon me (practice) <Button> @Practice.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_eats_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Overlay.lua", screen = "home_tutorial_celebrate" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Overlay.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_rider_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_tutorial_driver_1" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Overlay.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_tutorial_driver_4" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Eats <Button> @Overlay.lua", screen = "home_tutorial_rider_1_mage" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Practice <Button> @Overlay.lua", screen = "home_tutorial_rider_1_other" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_rider_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Overlay.lua", screen = "home_tutorial_practice" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Close <Button> @Practice.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Click practice portal <Button> @Practice.lua", screen = "home_tutorial_practice_portal" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Overlay.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Close <Button> @Practice.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trade practice driver <Button> @Practice.lua", screen = "home_tutorial_practice_trade" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Close <Button> @Practice.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Practice.lua", screen = "home_tutorial_practice_done" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_eats_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Home.lua <Button> @Home.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Cards.lua <EditBox> @Cards.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "All <Button> @Home.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Search the Group Finder <Button> @Home.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Orgrimmar <Button> @Home.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Orgrimmar · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[icons] <Button> @Cards.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Booty Bay <Button> @Home.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ratchet <Button> @Home.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Booty Bay · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "To Ratchet · No helpers needed <Button> @Cards.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Done <Button> @Overlay.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "home_tutorial_eats_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_tutorial_driver_2" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Secure.lua <Button> @Secure.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[signal] <Frame> @Phone.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Wide <Button> @Phone.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Phone.lua <Button> @Phone.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "[circle] <Button> @Window.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Ride <Button> @Window.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Trips <Button> @Window.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Drive <Button> @Window.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Sell summons <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Raid summons <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "50s to Feathermoon Stronghold <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "(no label) Build.lua <Frame> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "-- <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Open <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Pause <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Advertise <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "2 <Button> @Minimap.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Closed <Button> @Button.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Clickers <Button> @Window.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "List me in the Group Finder <Button> @Draw.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Next <Button> @Overlay.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Skip <Button> @Overlay.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Crew <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Whisper back: on <Button> @Mini.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Messages <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Blocked (1) <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Earnings <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
	{ id = "Customers <Button> @Build.lua", screen = "console_tutorial_driver_3" }, -- added by tools/update-gates.sh: probe it, then remove this line
}
