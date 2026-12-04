# Fake game audit (issue 213): gaps that need a harness change

The fake-game audit's gaps that a new test file can close are closed by:
- `tests/buttons/fake_b7_213_settings_effect2_test.lua` (Settings effect probes: clickersBoard, showEnglish, starter, drive.acceptUnder)
- `tests/fakegame/fake_b7_213_events_numbers_test.lua` (the exact list of events no fake helper fires; the joinDelay note)
- the earlier `tests/buttons/b7_settings_effect_test.lua`, `tests/fakegame/b7_events_fired_test.lua`, `tests/fakegame/b7_numbers_have_notes_test.lua`

Every gap below stays open: closing it means editing `tests/harness.lua` or a file in `tests/lib/`, which this issue does not allow. One line each, with why.

## Events the fake accepts but never fires (only a test's own c:fire)
The list is pinned in `fake_b7_213_events_numbers_test.lua` (NEVER_FIRED); a helper that fires one takes its line off there.
- ZONE_CHANGED_INDOORS: the fake has no indoor/outdoor state; its moves fire ZONE_CHANGED and ZONE_CHANGED_NEW_AREA only.
- TRADE_PLAYER_ITEM_CHANGED: the fake's trade has no item on the player's own side.
- TRADE_UPDATE: the fake's trade helpers do not fire it, and the one recorded real trade had none, so when to fire it is not known.
- BAG_UPDATE_DELAYED: the fake has no bags whose contents change (soul shards are a counter).
- UI_ERROR_MESSAGE: no fake action fails with the game's red error line.
- DISPLAY_SIZE_CHANGED: the fake's screen size is fixed when a client is made; no helper resizes it.
- UI_SCALE_CHANGED: the fake's UI scale is fixed when a client is made; no helper changes it.
- ENCOUNTER_START, ENCOUNTER_END: the fake has no boss fights.
- CLUB_REMOVED: World:addClub adds a community; no helper removes one.
- CLUB_STREAMS_LOADED, INITIAL_CLUBS_LOADED: the fake's communities and streams are there at once; no load step to fire.
- CLUB_STREAM_ADDED, CLUB_STREAM_REMOVED: the fake's communities never gain or lose a stream.
- CLUB_MEMBER_ROLE_UPDATED: the fake's community members never change role.

## Numbers in the fake with no recording or ledger note
- `latency` (World, default 0.1 s, tests/harness.lua): no recording or ledger note; a note must go on the harness line.
- `joinDelay` (World, default 0.3 s): has a real-game range note now (pinned by the new test), but no REC recording tag or ledger row; adding one edits the harness or tests/fixtures/client/rules.lua.
- `Enum.UIMapType` values (tests/harness.lua): copied from the game's enum with no source note; the note goes on the harness line.
- Taxi node order (the fake's NumTaxiNodes / TaxiNodeName list, tests/harness.lua): the order is the fake's own, with no recording of the real order; a recording or note goes in the harness.

## Settings rows whose effect is not probed here
- `drive.writeEnglish`: already has a click-through effect probe (tests/locale/k_lines_test.lua); nothing open.
- `showEnglish`: probed through a /reload that keeps the client's language by hand in the test file, because World:reload does not carry a client's opts.prepare (its GetLocale); a reload that keeps the language is a harness change.
