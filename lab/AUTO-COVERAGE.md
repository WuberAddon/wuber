# Auto check coverage of the layout check's screens

The layout check (tools/layout-check.lua) looks at every screen it knows. Every one of those screens must also have a row in the Lab's Auto check (`L.AutoScreens()` is `L.PHOTO_SCREENS` plus `L.AUTO_SCREENS`), or be named in `L.AUTO_MANUAL` with the reason it stays a hand step.

The layout check knows three kinds of screen:

1. The photo tour's own screens (`L.PHOTO_SCREENS`, PhotoShots.lua). The Auto check runs all of them.
2. The extra screens that tests/layout/extra_screens.lua adds at tour time (and the files it chains: f3_e, dec_q, d4_h, d4_c, sheet_states, dec_n, dec_r, rem, d4_d _screens.lua). The Auto check has its own copy of each in AutoLayout.lua and AutoLayout2.lua, with the same id, side, title, views and set-up.
3. The late-font scenes in tests/layout/run.lua (`Run.SCENES`). These cannot run in the real game and are in `L.AUTO_MANUAL`.

Two screens, settings_summoner and settings_bug, are skipped on purpose by the layout check (Settings rows the 2.4 diet removed), so they are not listed.

To run only the ported rows: `/lab auto <id> <id> ...` (an id or its start), or `/lab auto steps` for every row that is not a tour screen.

## Every screen, one row each

| Screen id | Auto check row: file | Views |
|---|---|---|
| home | PhotoShots.lua (the photo tour) | folded+unfolded |
| home_search | PhotoShots.lua (the photo tour) | folded+unfolded |
| home_empty | PhotoShots.lua (the photo tour) | folded+unfolded |
| home_bounty | PhotoShots.lua (the photo tour) | folded+unfolded |
| worldmap | PhotoShots.lua (the photo tour) | unfolded |
| confirm | PhotoShots.lua (the photo tour) | folded+unfolded |
| portal | PhotoShots.lua (the photo tour) | folded |
| portal_founder | PhotoShots.lua (the photo tour) | folded |
| tracker | PhotoShots.lua (the photo tour) | folded |
| pass_rider | PhotoShots.lua (the photo tour) | folded |
| pay | PhotoShots.lua (the photo tour) | folded |
| stranger | PhotoShots.lua (the photo tour) | folded |
| done_paid | PhotoShots.lua (the photo tour) | folded |
| done_unpaid | PhotoShots.lua (the photo tour) | folded |
| trips | PhotoShots.lua (the photo tour) | folded+unfolded |
| wrapped | PhotoShots.lua (the photo tour) | folded+unfolded |
| wrapped_summary | PhotoShots.lua (the photo tour) | folded+unfolded |
| console_open | PhotoShots.lua (the photo tour) | folded+unfolded |
| button_summoning | PhotoShots.lua (the photo tour) | folded+unfolded |
| button_portal | PhotoShots.lua (the photo tour) | folded+unfolded |
| button_waiting | PhotoShots.lua (the photo tour) | folded+unfolded |
| console_closed | PhotoShots.lua (the photo tour) | folded+unfolded |
| menu_chat | PhotoShots.lua (the photo tour) | folded |
| note | PhotoShots.lua (the photo tour) | folded |
| row_marks | PhotoShots.lua (the photo tour) | folded+unfolded |
| pass_driver | PhotoShots.lua (the photo tour) | folded+unfolded |
| customers | PhotoShots.lua (the photo tour) | folded+unfolded |
| customers_queued | PhotoShots.lua (the photo tour) | unfolded |
| crew | PhotoShots.lua (the photo tour) | folded |
| wizard_notlock | PhotoShots.lua (the photo tour) | folded |
| wizard_summoner | PhotoShots.lua (the photo tour) | folded |
| demand | PhotoShots.lua (the photo tour) | folded+unfolded |
| pvp | PhotoShots.lua (the photo tour) | folded+unfolded |
| raid | PhotoShots.lua (the photo tour) | folded+unfolded |
| earnings | PhotoShots.lua (the photo tour) | folded+unfolded |
| earnings_heatmap | PhotoShots.lua (the photo tour) | folded+unfolded |
| earnings_tips | PhotoShots.lua (the photo tour) | folded+unfolded |
| earnings_empty | PhotoShots.lua (the photo tour) | folded+unfolded |
| shift | PhotoShots.lua (the photo tour) | folded |
| messages | PhotoShots.lua (the photo tour) | folded+unfolded |
| messages_edit | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings_driving | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings_search | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings_nomatch | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings_opened | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings_invite | PhotoShots.lua (the photo tour) | folded+unfolded |
| settings_invite_warning | PhotoShots.lua (the photo tour) | folded+unfolded |
| help | PhotoShots.lua (the photo tour) | folded+unfolded |
| help_bug | PhotoShots.lua (the photo tour) | folded+unfolded |
| wuber_test | PhotoShots.lua (the photo tour) | folded |
| bug_window | PhotoShots.lua (the photo tour) | folded |
| float_open | PhotoShots.lua (the photo tour) | folded |
| float_paused | PhotoShots.lua (the photo tour) | folded |
| float_paused_queue | PhotoShots.lua (the photo tour) | folded |
| float_summon_sent | PhotoShots.lua (the photo tour) | folded |
| float_invited | PhotoShots.lua (the photo tour) | folded |
| float_arrived | PhotoShots.lua (the photo tour) | folded |
| float_queued | PhotoShots.lua (the photo tour) | folded |
| float_queued_member | PhotoShots.lua (the photo tour) | folded |
| float_summon | PhotoShots.lua (the photo tour) | folded |
| float_trade_accept | PhotoShots.lua (the photo tour) | folded |
| float_trade_accept_hand | PhotoShots.lua (the photo tour) | folded |
| float_trade_waiting | PhotoShots.lua (the photo tour) | folded |
| float_trade_offer | PhotoShots.lua (the photo tour) | folded |
| float_portal_click | PhotoShots.lua (the photo tour) | folded |
| float_crew_summons | PhotoShots.lua (the photo tour) | folded |
| float_crew_clicks | PhotoShots.lua (the photo tour) | folded |
| float_no_shards | PhotoShots.lua (the photo tour) | folded |
| float_lead | PhotoShots.lua (the photo tour) | folded |
| float_cantpause | PhotoShots.lua (the photo tour) | folded |
| float_combat | PhotoShots.lua (the photo tour) | folded |
| float_closed | PhotoShots.lua (the photo tour) | folded |
| float_raid_summon | PhotoShots.lua (the photo tour) | folded |
| float_raid_paused | PhotoShots.lua (the photo tour) | folded |
| float_raid_wants | PhotoShots.lua (the photo tour) | folded |
| float_raid_idle | PhotoShots.lua (the photo tour) | folded |
| float_raid_stopped | PhotoShots.lua (the photo tour) | folded |
| chat_home | PhotoShots.lua (the photo tour) | folded+unfolded |
| chat_float | PhotoShots.lua (the photo tour) | folded |
| minimap_hover | PhotoShots.lua (the photo tour) | folded |
| tipcard | AutoLayout.lua | folded+unfolded |
| worldmap_sea | AutoLayout.lua | unfolded |
| confirm_avg900 | AutoLayout.lua | folded+unfolded |
| confirm_avg59 | AutoLayout.lua | folded+unfolded |
| console_summons45 | AutoLayout.lua | folded+unfolded |
| console_summons900 | AutoLayout.lua | folded+unfolded |
| home_usual | AutoLayout.lua | folded+unfolded |
| confirm_usual_long | AutoLayout.lua | folded+unfolded |
| confirm_usual_summoner | AutoLayout.lua | folded+unfolded |
| confirm_dial | AutoLayout.lua | folded+unfolded |
| finding_grouped | AutoLayout.lua | folded+unfolded |
| blocked_off | AutoLayout.lua | folded+unfolded |
| blocked_full | AutoLayout.lua | folded+unfolded |
| settings_check_long | AutoLayout.lua | folded+unfolded |
| settings_search_pay | AutoLayout.lua | folded+unfolded |
| settings_sound | AutoLayout.lua | folded+unfolded |
| confirm_dial_zeppelin | AutoLayout.lua | folded+unfolded |
| sheet_places | AutoLayout2.lua | folded+unfolded |
| wizard_noanswer_long | AutoLayout.lua | folded |
| crew_find | AutoLayout.lua | folded |
| wizard_find_clickers | AutoLayout.lua | folded |
| find_clickers | AutoLayout.lua | folded |
| wizard_canclick_first | AutoLayout2.lua | folded |
| wizard_canclick_off | AutoLayout2.lua | folded |
| wizard_canclick | AutoLayout2.lua | folded |
| crew_noanswer_long | AutoLayout.lua | folded |
| home_busy_long | AutoLayout.lua | folded+unfolded |
| home_search_long | AutoLayout.lua | folded+unfolded |
| inflight | AutoLayout.lua | folded+unfolded |
| console_summon_long | AutoLayout.lua | folded+unfolded |
| console_summon_seen | AutoLayout.lua | folded+unfolded |
| console_summon_mana | AutoLayout.lua | folded |
| console_summon_clickers | AutoLayout.lua | folded |
| console_summon_moving | AutoLayout.lua | folded |
| console_summon_mounted | AutoLayout.lua | folded |
| console_summon_dead | AutoLayout.lua | folded |
| float_summon_held | AutoLayout.lua | folded |
| done_unpaid_mail | AutoLayout.lua | folded |
| customers_mail | AutoLayout.lua | folded+unfolded |
| done_removed | AutoLayout.lua | folded |
| note_serve | AutoLayout.lua | folded |
| customers_serve | AutoLayout.lua | folded+unfolded |
| d4c_ride_stranger | AutoLayout.lua | folded |
| d4c_ride_pay | AutoLayout.lua | folded |
| d4c_ride_tabs | AutoLayout.lua | folded |
| d4c_home_ride | AutoLayout.lua | folded+unfolded |
| sheet_fm_unknown | AutoLayout2.lua | folded+unfolded |
| sheet_done | AutoLayout2.lua | folded |
| sheet_home_online | AutoLayout2.lua | folded+unfolded |
| console_close_keep | AutoLayout2.lua | folded+unfolded |
| console_close_line | AutoLayout2.lua | folded+unfolded |
| console_last_ride_one | AutoLayout2.lua | folded+unfolded |
| console_last_ride | AutoLayout2.lua | folded+unfolded |
| console_left_early | AutoLayout2.lua | folded+unfolded |
| found_crew_wait | AutoLayout2.lua | folded |
| found_other_invite | AutoLayout2.lua | folded |
| confirm_place | AutoLayout2.lua | folded |
| confirm_place_one | AutoLayout2.lua | folded |
| confirm_place_nobody | AutoLayout2.lua | folded |
| finding_booking | AutoLayout2.lua | folded |
| where_to_empty | AutoLayout2.lua | folded |
| where_to_one | AutoLayout2.lua | folded |
| where_to_three | AutoLayout2.lua | folded |
| where_to_long | AutoLayout2.lua | folded |
| settings_sending | AutoLayout2.lua | folded+unfolded |
| settings_undo | AutoLayout2.lua | folded+unfolded |
| settings_undo_card | AutoLayout2.lua | folded+unfolded |
| messages_line_greet | AutoLayout2.lua | folded+unfolded |
| messages_line_pay | AutoLayout2.lua | folded+unfolded |
| messages_line_next | AutoLayout2.lua | folded+unfolded |
| simple_home | AutoLayout2.lua | folded |
| simple_home_empty | AutoLayout2.lua | folded |
| simple_confirm | AutoLayout2.lua | folded |
| simple_ride | AutoLayout2.lua | folded |
| simple_pay | AutoLayout2.lua | folded |
| simple_done | AutoLayout2.lua | folded |
| simple_trips | AutoLayout2.lua | folded |
| simple_settings | AutoLayout2.lua | folded |
| simple_settings_driving | AutoLayout2.lua | folded |
| simple_console_open | AutoLayout2.lua | folded |
| simple_console_closed | AutoLayout2.lua | folded |
| simple_menu | AutoLayout2.lua | folded |
| simple_sheet | AutoLayout2.lua | folded |
| simple_earnings | AutoLayout2.lua | folded |
| simple_shift | AutoLayout2.lua | folded |
| rank_row | AutoLayout2.lua | folded |
| rank_card | AutoLayout2.lua | folded |
| rank_own | AutoLayout2.lua | unfolded |
| settings_merged | AutoLayout2.lua | folded+unfolded |
| settings_merged_big | AutoLayout2.lua | folded+unfolded |
| settings_whispers | AutoLayout2.lua | folded+unfolded |
| tip_edge | AutoLayout2.lua | folded+unfolded |
| tip_long | AutoLayout2.lua | folded+unfolded |
| tip_whole | AutoLayout2.lua | folded+unfolded |
| where_to_drive | AutoLayout2.lua | folded+unfolded |
| where_to_drive_wish | AutoLayout2.lua | folded |
| tip_chip | AutoLayout2.lua | folded+unfolded |
| console_pause_crew | AutoLayout2.lua | folded+unfolded |
| reach_ok | AutoLayout2.lua | folded |
| reach_full | AutoLayout2.lua | folded |
| reach_away | AutoLayout2.lua | folded |
| reach_flight | AutoLayout2.lua | folded |
| reach_instance | AutoLayout2.lua | folded |
| reach_crew | AutoLayout2.lua | folded |
| reach_invite | AutoLayout2.lua | folded |
| reach_busy | AutoLayout2.lua | folded |
| reach_pause24 | AutoLayout2.lua | folded |
| reach_rest | AutoLayout2.lua | folded |
| reach_limit | AutoLayout2.lua | folded |
| reach_fight | AutoLayout2.lua | folded |
| reach_pending | AutoLayout2.lua | folded |
| reach_type | AutoLayout2.lua | folded |
| reach_noproof | AutoLayout2.lua | folded |
| reach_joining | AutoLayout2.lua | folded |
| reach_echo | AutoLayout2.lua | folded |
| reach_mark_ok | AutoLayout2.lua | folded |
| reach_mark_check | AutoLayout2.lua | folded |
| reach_mark_full | AutoLayout2.lua | folded |
| reach_sheet_ok | AutoLayout2.lua | folded |
| reach_sheet_full | AutoLayout2.lua | folded |
| reach_sheet_away | AutoLayout2.lua | folded |
| reach_sheet_crew | AutoLayout2.lua | folded |
| reach_sheet_rest | AutoLayout2.lua | folded |
| reach_sheet_type | AutoLayout2.lua | folded |
| reach_sheet_noproof | AutoLayout2.lua | folded |
| reach_sheet_joining | AutoLayout2.lua | folded |
| home_eats_off | AutoLayout2.lua | folded+unfolded |
| home_eats_unavail | AutoLayout2.lua | folded+unfolded |
| home_eats_mage | AutoLayout2.lua | folded+unfolded |
| home_eats_on | AutoLayout2.lua | folded+unfolded |
| home_eats_order | AutoLayout2.lua | folded+unfolded |
| baller_stack | AutoLayout2.lua | folded |
| tip_baller_shades | AutoLayout2.lua | folded |
| pay_glow | AutoLayout2.lua | folded |
| pay_glow_baller | AutoLayout2.lua | folded |
| done_glow | AutoLayout2.lua | folded |
| home_glow_rows | AutoLayout2.lua | folded+unfolded |
| confirm_glow | AutoLayout2.lua | folded+unfolded |
| settings_glow | AutoLayout2.lua | folded+unfolded |
| console_glow | AutoLayout2.lua | folded+unfolded |
| console_yd_first | AutoLayout2.lua | folded |
| settings_helper_outdated | AutoLayout2.lua | unfolded |
| sheet_falselead_menu | AutoLayout2.lua | folded+unfolded |
| stow_shelf | AutoLayout2.lua | folded |
| stow_stage_lift | AutoLayout2.lua | folded |
| stow_stage_address | AutoLayout2.lua | folded |
| stow_payoff | AutoLayout2.lua | folded |
| stow_list | AutoLayout2.lua | folded |
| hide_names_home | AutoLayout2.lua | folded+unfolded |
| hide_names_confirm | AutoLayout2.lua | folded+unfolded |
| hide_names_customers | AutoLayout2.lua | folded+unfolded |
| where_channel_full | AutoLayout2.lua | folded |
| where_channel_kept | AutoLayout2.lua | folded |
| home_channel_full | AutoLayout2.lua | folded |
| home_channel_empty | AutoLayout2.lua | folded |
| console_channel_full | AutoLayout2.lua | folded |
| console_channel_kept | AutoLayout2.lua | folded |
| home_helper_elsewhere | AutoLayout2.lua | folded |
| home_helper_elsewhere_unknown | AutoLayout2.lua | folded |
| size_card | AutoLayout2.lua | folded |
| size_card_drive | AutoLayout2.lua | folded |
| settings_size | AutoLayout2.lua | folded+unfolded |
| settings_drive_size | AutoLayout2.lua | folded+unfolded |
| settings_reset_earnings | AutoLayout2.lua | folded+unfolded |
| settings_reset_earnings_confirm | AutoLayout2.lua | folded+unfolded |
| places_folded_open_busy | AutoLayout2.lua | folded |
| places_unfolded_side | AutoLayout2.lua | unfolded |
| places_screen_daylight | AutoLayout2.lua | folded |
| places_screen_empty | AutoLayout2.lua | folded |
| places_sheet_price | AutoLayout2.lua | folded |
| home_top_ranks | AutoLayout2.lua | folded+unfolded |
| home_top_ranks_arcane | AutoLayout2.lua | folded+unfolded |
| home_top_ranks_gold | AutoLayout2.lua | folded+unfolded |
| home_top_ranks_daylight | AutoLayout2.lua | folded+unfolded |
| confirm_top_ranks | AutoLayout2.lua | folded+unfolded |
| confirm_top_ranks_arcane | AutoLayout2.lua | folded+unfolded |
| confirm_top_ranks_daylight | AutoLayout2.lua | folded+unfolded |
| plate_top_ranks | AutoLayout2.lua | folded |
| console_choose_elsewhere | AutoLayout2.lua | folded+unfolded |
| get_helper_card | AutoLayout2.lua | folded |
| pay_part | AutoLayout2.lua | folded+unfolded |
| sorry_why_helper | AutoLayout2.lua | folded |
| sorry_why_crew | AutoLayout2.lua | folded |
| sorry_why_hold | AutoLayout2.lua | folded |
| sorry_why_invite | AutoLayout2.lua | folded |
| sorry_why_group | AutoLayout2.lua | folded |
| sorry_why_unreached | AutoLayout2.lua | folded |
| ride_finishing | AutoLayout2.lua | folded |
| ride_summon_failed | AutoLayout2.lua | folded |
| crew_ride | AutoLayout2.lua | folded |
| crew_ride_done | AutoLayout2.lua | folded |
| crew_notlinked | AutoLayout2.lua | folded |
| crew_silent | AutoLayout2.lua | folded |
| crew_offer_blocked | AutoLayout2.lua | folded |
| home_crew_ask | AutoLayout2.lua | folded+unfolded |
| where_crew_ask | AutoLayout2.lua | folded |
| wizard_crew_ask | AutoLayout2.lua | folded |
| console_crew_ask | AutoLayout2.lua | folded+unfolded |
| console_crew_old | AutoLayout2.lua | folded |
| login_paused | none: stays a hand step (see below) | folded |
| login_drive | none: stays a hand step (see below) | folded |

Views: "folded" is the phone alone, "folded+unfolded" also the wide window, "unfolded" only the wide window. A page that Wuber's Fold has no wide form for is skipped unfolded with "this page doesn't unfold here" (blocked_off, blocked_full, sheet_places, pay_part); the layout check notes the same.

## Left to hand (L.AUTO_MANUAL)

- **login_paused**: The layout check starts a new game window whose font arrives 25 s after login and looks at the Paused bar of the floating Drive bar at that moment. The Auto check runs in a game that has been up for a while (the font is long loaded), so it cannot make that moment. a_font (AutoSteps2.lua: the font files, Wuber's widths) and a_ruler (AutoSteps6.lua: real text widths and cuts) look at the font once it is there, not at the seconds before it arrives. Stays a hand step: log in fresh, open nothing, set the Drive bar to Open then Paused, and watch it until the font arrives.
- **login_drive**: The layout check opens the window on the Drive tab while the font is still loading and looks again when it arrives (25 s after login). The Auto check runs in a game that has been up for a while, so the loading moment cannot be made again; a_font and a_ruler (see login_paused) only see the finished font. Stays a hand step: log in fresh, open Wuber on the Drive tab at once, and watch the page until the font arrives.

## Not screens

- The layout check's route walks (tests/layout/routes.lua, 54 steps: pressing through the pages and checking each step) are not screens: see PR #65 (back on every page); stays manual.
- The daylight check (tests/layout/daylight.lua) is not a screen either. It stays manual.

## What a ported row does differently from the layout check's copy

- The base screen (confirm, home, console_open and so on) is looked up in `L.PHOTO_SCREENS` when the row runs.
- A Wuber module the row shows is checked in the row's `need(W)`. A Wuber without it leaves the row out with one log line, never an error. `s.declares` lists the words such a skip starts with.
- Every demo value goes through the tour's shot stubs, which `L.PhotoReset` puts back before the next screen. Anything else a row changes is put back by a function handed to `L.AutoLayoutKit.undo`, which `L.PhotoReset` also runs.
- Nothing is sent, invited, whispered, traded or summoned, no secure frame is touched and no protected call is made. The only clicks are a named, local, insecure OnClick through `X.press` (Check my game, the Back chevron, the Undo toast).
- Things that only exist in the fake game are not ported: the World map stubs (`X.stubWorld`), `c.env`, `w:advance`, `H.*`.
- rank_card needs a character in a guild (the Tell the guild pill shows only then); a character in no guild leaves the row out and says so.
- inflight uses the flight map's own point names when the map is open, else the longest place Wuber knows.

## How the two lists stay in step

tests/lessons/l26_lab_auto_coverage_test.lua works out what the layout check knows (the tour's screens, what `extra_screens.lua` installs, `Run.SCENES`, minus the two skipped on purpose) and fails if any of them is neither a row in `L.AutoScreens()` nor a key of `L.AUTO_MANUAL` with a reason. It also checks that each ported row has the layout screen's side, title and views, in the layout check's order with pay_part last, and runs a real Auto check over the ported rows in the fake game: it must reach its end, shoot every row in its views, send nothing, put WuberDB back exactly, and raise no Lua error. A row may skip only for a reason it declares.

A new scene added to the layout check therefore fails that test until it gets a row here (or a reason in `L.AUTO_MANUAL`). Add the row to AutoLayout.lua or AutoLayout2.lua (new rows go above pay_part) and a line in the table above.


## What a round changed: the WATCH list (2.4.4)

`L.AUTO_WATCH` (AutoSteps7.lua) names each thing the 2.4.4 round changed on a screen: the words a player reads (a drawn text or a tooltip a hover opens) and the screens that walk it. A run that goes to its end judges every entry and writes one row each ("watch <id>"): seen on a screen is a pass; words that were on no screen and in no tooltip, or none of its screens walked, is a look. A run of some screens judges only the entries whose screens it walked. The result is in `WuberLabDB.autoCheck.watch` ({ n, seen, missing }). Add an entry for the next round's changes the same way; `tests/lab244/coverage_test.lua` proves the list against the fake game and proves a missing word is a look.

Rows added for it (all local, nothing sent, nothing pressed that talks to anyone):

| Screen id | What it walks |
|---|---|
| a_bird_card | Wuber's own flight master card (the stand-in version, no flight map needed); the card is a scanned root now, so its text, cut and tooltips are checked |
| a_retire_card | the Drive console's card for a character whose old summoning addon is still on; the Switch it off pill is hovered, never pressed |
| a_hidden_row | Settings > Riding with one hidden driver: the Hidden drivers row and its tooltip (the row exists only then) |
| a_settings_adv | Settings home in Advanced mode: the Report a bug card and its tooltip |
| a_coach_2 | the first-open tip "Pick a driver" |
| a_tip_skip_the_bird, a_tip_drive_setup | the login tip card for the two tips whose words changed |
| a_pulse_ring | the driver console's "Waiting for riders" ring: one ring, starting about every 3 seconds (timed in the real game) |
| a_pulse_map | the rider Home map's you-dot ring: one ring, starting about every 3 seconds (timed in the real game) |

One check was added to every screen's "buttons" kind: the floating big button (WuberDriveButton) over any clickable control of the phone is a finding (#255, HUNT-07).


## Network rows (2.6.5)

Five rows in AutoNet.lua test Wuber's network code, not a screen. They run in every whole Auto check and Auto round (not in the language run), or alone: `/lab auto a_net` (about 25 seconds). Each result line carries a step id, so a pass is kept in the report with its numbers.

| Row | Step | What it proves in the real game |
|---|---|---|
| a_net_channel | NET-1 | The Wuber channel is joined, the game takes its channel sends, and whether anyone else was heard there. |
| a_net_channel | NET-2 | A refused channel is left alone. Read only: where the game has refused the channel on this login, Wuber has given it up (not listed, waiting before the next try); where it has not, a skip. |
| a_net_bounce | NET-4 | A name that bounced ("No player named") is left alone for 5 minutes, then 30, then an hour; a Q, K, D or X for her is not queued; the line is kept out of chat; a sign that she is back ends the wait. |
| a_net_burst | NET-5 | Eleven messages offered to the real outbox the wrong way round: two flight prices too many are refused and counted by kind; the other nine leave ride message first, then the question, the names, the flight prices, at the outbox's pace, and the game takes them all. |
| a_net_counters | NET-3 | The outbox's counters are whole numbers, what was given up adds up by kind, and the outbox gave up at most a quarter of what it was offered on this login. Read only; it runs last so the rows above are in the numbers. |
| a_net_cycle | NET-7 | The channel name walk (2.6.5), read only: logs the current name and its place in the walk, joined or not, the member count where the game gives one, the dead names, the strikes of the last 24 h and the 24 h pause; pass when that agrees with itself (not paused and in the current name, or paused and in none of ours). |
| all three | NET-6 | What one player cannot do, each a skip that starts "skipped: alone": a second client hearing this one on the channel, a real player who logs off and comes back, an answer to a second client leaving ahead of the burst. |

What leaves the client:

- The burst's nine addon whispers, all to the character's own name. Wuber drops its own echo unread.
- The burst starts only on an empty outbox. Messages Wuber already had waiting are first let out at its usual pace (they would leave at the run's end anyway); if some still wait after 8 seconds, NET-5 is skipped ("outbox busy").
- Nothing else. The bounce row whispers nobody: the player is made up, and the row plays the game's own "No player named" line into Wuber's event frame.
- The channel row leaves and joins Wuber's hidden channel once. That uses one of the eight repairs a login allows.

A row is skipped, with its reason, when it cannot judge: a Wuber older than 2.6.5, not in the channel, none of the game's own channels joined, a repair already running or all eight used, more than two messages waiting in the outbox, nothing sent yet on this login, an account that cannot send addon messages.

What the rows add to Wuber's session counters (2 refused channel sends, 1 repair, 4 held back, 9 sent, 2 given up) is kept in `L.netOwn` and taken off where a share is judged.

tests/lab/auto_net_test.lua runs the rows in the fake game: every step passes on the current Wuber, only whispers to the player's own name leave, WuberDB and the stubbed names are put back; and on a Wuber copy with one 2.6.5 fix undone the step says look (five such copies).

## Hand-step rows (2.6.5)

Four rows in AutoHand.lua do what the tester did by hand in the in-game step list. They run in every whole Auto check and Auto round, or alone: `/lab auto a_hand`. Local only: nothing leaves the client, every setting or saved table a row changes is put back by the row.

| Row | Step | The hand step it replaces | What it proves in the real game |
|---|---|---|---|
| a_hand_tall | HAND-TALL | Settings, Window height: Normal to Tall, lists show more rows, back to Normal | The Ride list's view grows by at least one row at Tall and is exactly as before at Normal. Skipped in a fight, and when the game window has no room for Tall (Wuber's own toast case). |
| a_hand_bounty | HAND-BOUNTY | Ride, More: "Ask for a summon" lines up with the two buttons under it | With the real client's font: the coin and words are one group within 3 of the pill's centre, the coin 4 to 12 from the words, both inside the pill, and the pill's edges line up with Ping drivers and Why can't I see anyone? |
| a_hand_slots | HAND-SLOTS | "Your General and Trade keep /1 and /2" (2.6.0, 2.6.5) | General is /1, Trade (when joined) is /2, Wuber's hidden channel is neither. English client only (skip elsewhere). |
| a_hand_free | HAND-FREE-SLOTS | "How many chat channel slots are free?" (2.6.5) | Wuber counts the free slots from the real channel list; the row shows the number. Skipped when the game gives no list. |

tests/lab/auto_hand_test.lua runs the rows in the fake game: every step passes on the current Wuber with nothing sent and WuberDB put back; on a Wuber copy with the fix undone (Tall height rule, the bounty coin's place) the step says look and says why; a game with Wuber's channel at /1 says look; a German client skips the slot row.

## 2.9.1 rows (Auto291.lua)

The Lab bar's **Auto test** runs these by themselves when the Steps note lists them (`WuberLabBarSteps.auto`), or `/lab auto a291`. One account, hands off, a few minutes; each row writes its pass or look lines and takes its own screenshot. The realm clock is faked for a row by a shot stub on `W.RealmClock`, Wuber's one reader of `GetGameTime` for WUBER HOUR (the game's own globals `GetGameTime` / `GetServerTime` are never replaced: that taints); everything a row changes is put back before the next row, and WuberDB as a whole at the end. Nothing is sent: the beacon and CFG are counted by stubs that send nothing; Advertise (a secure button) is never pressed.

| Row | Realm time | What it proves in the real game |
|---|---|---|
| a291_hour_popup | 16:16 | The WUBER HOUR pop-up shows (every day off, not answered today) with words on its title, line, Join today, Not today and Every day; the Drive tab's card says no while it shows. It uses `W.Driver.*WuberHourPop*`. A non-Warlock character plays a Warlock for this row (said as info). |
| a291_hour_console | 16:16 | The Drive tab's Join today / Not today card shows with words, and the pop-up holds back beside it (never both). |
| a291_hour_join | 16:16 | Join today pressed (its own click): today's day saved, opted in, the card gone, the pop-up not wanted. |
| a291_hour_open | 16:19 to 16:21 | While selling (the Lab's Selling stub), the Drive status turns to 67s and WUBER HOUR by itself with the window left open (up to 75 s), the effective price is 67s while the saved base price stays untouched, Advertise flashes gold and shows a still highlight under Reduce motion, and the 4:20 toast says WUBER HOUR and 67s (repeatable via a shifted realm day on `W.RealmClock` without consuming today's real nudge). |
| a291_hour_advert | 16:21 | The line Advertise would post, from the same function (Driver.AdvertPlan, or Drive.AdvertText with no channel), overrides even a custom advert template and equals "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to <place> 67s" in English on any client; logged in the Lab log; W.ADVERT_GAP is 900 and a second press is held ("wait", W.AdvertWait() > 0). |
| a291_hour_beacon | 16:21 | Join today sends one beacon and one CFG, two more checks send nothing; the beacon has wuberHour, price 67s, D field 33 "1"; the CFG field 17 "1" and field 2 the saved price. |
| a291_hour_ride_list | 16:21 | A sample WUBER HOUR driver ("Sunny Sample") is the first row of the Ride list, with the WUBER HOUR chip and non-empty buttons. |
| a291_hour_confirm | 16:21 | The sample driver's Confirm card has the WUBER HOUR banner and non-empty buttons. |
| a291_hour_baller | 16:21 | The Pay card's BALLER MODE shows 5g struck through and 2g 50s, flashing; under Reduce motion the pulse stops while prices stay shown. |
| a291_hour_after | 18:00 | Joined and selling: not active, no tag, the saved price back, no flash, no card, no pop-up, no WUBER HOUR in the beacon. |
| a291_glass_<skin>_<0, 20, 40> | (any) | Each living skin at Glass 0, 20, 40: off at 0; at 20 and 40 the backdrop's moving layers show behind the Ride tab's cards (verifying sheet glass beds or translucent-card layering); every button label has words. Made at login from Wuber's skin list. |
| a291_glow_1, a291_glow_3, a291_glow_supernova | (any) | Selling, 1, 3 and 10 tipped rides (DRIVE_PAID from sample names, not your own trade): LIT 1 bar, GLOWING 3 bars, SUPERNOVA; your own glow over your head (info when the game hides it). Your saved GLOW UP and customers are put back and swept clean after DR.Selling is restored. |
| a291_zz_put_back | (real) | Last: the realm clock, GetGameTime, GetServerTime, Drive.Selling, the theme, Glass, fx, Reduce motion, the advert clock, GLOW UP and the WUBER HOUR answers are your own again. |

tests/lab/auto291_test.lua runs the rows in the fake game: the check ends by itself, every row is shot (or skipped for "this Wuber has no ..."), nothing is sent, WuberDB is put back exactly, GetGameTime and GetServerTime are never replaced, W.RealmClock is Wuber's own again, deDE still produces the exact English advert line, repeat runs keep shooting and firing the toast, and release packaging excludes lab/.

## The four looks (3.0.0, AutoLooks.lua)

`/lab auto look_` runs only these, about a minute. Each row puts one of the four looks on (Theme.SetLook), shows a page the tour already knows, narrow and wide, and the check judges it as every other page. The player's own look is put back before the next page and at the end, also when the check is stopped. The ids stand in `L.AUTO_LOOKS`.

| Row | Page |
|---|---|
| look_mix_home, look_phone_home, look_glass_home, look_slab_home | Ride home with drivers |
| look_mix_confirm, look_phone_confirm, look_glass_confirm, look_slab_confirm | a driver's page |
| look_mix_console_open, look_phone_console_open, look_glass_console_open, look_slab_console_open | the driver's console, open |
| look_mix_settings, look_phone_settings, look_glass_settings, look_slab_settings | Settings |

tests/lab/auto_looks_test.lua runs them in the fake game for a Warlock and for another class.

## What a tour never does (3.0.0)

Everything the tour and the Auto check start finds Wuber's senders shut, also what the game runs up to 90 seconds after the end (`L.PHOTO_LATE`), and no channel is joined because the check has Wuber's window open. A new way to another player in Wuber's code belongs in `W_SINKS` or `DR_SINKS` in Photo.lua. The server type question waits until the tour is over. Test: tests/lab/tour_late_sends_test.lua.
