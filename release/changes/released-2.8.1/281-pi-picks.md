Version: 2.8.1
For: everyone
Changelog: Lighter repaints, with nothing on screen changed. Unchanged parts are no longer set again on each refresh: the driver window's side-pane crew chips (20 chips: 280 to 20 game calls) and the Riders card and its dividers (20 riders: 102 to 4 calls; the list's view height is read once, 27 to 8 reads), the rider's driver cards (20 cards: 595 to 440 calls), map pins (20 pins: 320 to 28 calls), Home's Sort and Open now bar (22 to 0 calls) and Home's destination chips (20 drivers: 200 to 73 calls). Measured in the fake game with Daylight UI on. Also: the debug reason for "no summon yet" no longer says "nobody listed" when a rider can be summoned (debug output only), an unused helper removed, and tests for 24 helpers that had none.
# Wuber/UI/Driver/Console.lua (D.PaintSideChip, D.LaySideChips), Wuber/UI/Driver/Draw.lua (Riders card, dividers, view height)
# Wuber/UI/Rider/Cards.lua, Wuber/UI/Map/Pins.lua, Wuber/UI/Rider/ListBar.lua, Wuber/UI/Rider/Home.lua (destination chips)
# Wuber/Drive/Cast.lua (DR.NextSummon why text), Wuber/Drive/Net.lua (unused opts)
# tests/perf/side_chips_test.lua, queue_card_calls_test.lua, cards_repaint_test.lua, pins_repaint_test.lua, listbar_layout_test.lua, home_chips_test.lua; tests/untested_helpers/
Player text: The driver window, driver cards, map pins and Home do less work on each refresh, so busy moments with many riders or drivers are lighter on your game.
Restart: no
