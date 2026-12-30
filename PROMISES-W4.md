# Bug hunt wave 4: promises for three screens that had none (issue 211)

Three Wuber screens had no promise in the hunt: the driver's row menu (a queue row's "..."), the end-of-shift card and
the rider's live portal tracker. `tests/hunt-w4/` adds 11 scenario promises for each (33 in all). Clickers has its own
tests and was left out. Nothing in `Wuber/` changes here.

- `tests/hunt-w4/init.lua` loads the hunt core and adds this folder's promise files (`w4_menu.lua`, `w4_shift.lua`,
  `w4_track.lua`) to its `loadAll`.
- `tests/hunt-w4/run_sweep.lua` runs the shared sweep (`tools/hunt/sweep.lua`, all its options) with them loaded.
- `tests/hunt-w4/w4_hunt_test.lua` (suite, names start "hunt w4 211") runs every promise that holds today.

Sweeps: `lua5.1 tests/hunt-w4/run_sweep.lua --mode pairs --seed <1|2> --promise w4 --no-cache --shard <k>/2
--total-seconds 330 --deadline-seconds 420 --out tests/out/hunt-w4/s<seed> --repro-dir tests/out/hunt-w4/s<seed>/repro`,
two shards per seed (4 processes, below-normal priority), then `--join 2` on each.

## Row menu (`Wuber/UI/Driver/Sheets.lua` D.screens.menu)
| Promise | Text |
|---|---|
| `w4menu.dots_open_menu` | Clicking the ... on a rider's queue row opens the row menu with that rider's name at its top. |
| `w4menu.drop_and_block_offered` | A rider's row menu always offers Take off the list and Block... |
| `w4menu.drop_removes_quietly` | Take off the list in the row menu closes the menu and takes the rider off your queue without a whisper to them. |
| `w4menu.block_asks_why_first` | Block... in the row menu first asks why, with a reason box and a Block button; nobody is blocked until you click Block. |
| `w4menu.block_blocks` | Clicking Block after Block... blocks the rider, takes them off your queue and closes the menu. |
| `w4menu.block_reason_prefilled` | The block reason starts as "didn't pay" for a rider who landed and has not paid, else as "blocked by hand". |
| `w4menu.summon_next_only_in_group` | The row menu offers Summon next (or Summon again) only for a rider who is in your group waiting for a summon. |
| `w4menu.paid_follows_simple_switch` | Mark as paid is in the row menu in Advanced mode only, and switching to Simple with the menu open takes it away. |
| `w4menu.mark_paid` | Mark as paid in the row menu marks a rider who landed as paid. |
| `w4menu.lead_offers_invite` | The row menu of someone in your group who has not asked for a ride (a grey row) offers Invite and never Summon next. |
| `w4menu.items_tipped_and_inside` | Every item in the row menu has a tooltip and sits inside the menu, none on top of another. |

## End-of-shift card (`Wuber/UI/Driver/Sheets.lua` D.screens.shift, `State.lua` D.ShiftEnded)
| Promise | Text |
|---|---|
| `w4shift.close_shows_card` | Closing on the Drive tab after a shift with a paid ride shows the Shift complete card. |
| `w4shift.headline_is_takings` | The shift card's big number is what the shift took, yours and your crew's together. |
| `w4shift.rides_tile_counts` | The shift card's Rides tile counts every paid ride of the shift. |
| `w4shift.tips_tile` | The shift card's Tips tile shows the tips taken, or a dash when there were none. |
| `w4shift.nice_closes` | Nice on the shift card closes it and leaves you on your console, closed. |
| `w4shift.no_rides_no_card` | Closing after a shift with no paid ride shows no shift card. |
| `w4shift.riders_listed_asks` | Stop with a rider still with you closes at once, without a question, and the rider stays on your list. |
| `w4shift.slash_close_summary` | Closing with /wuber drive off after a shift with a paid ride also gives the shift summary (the card, or a Shift closed toast). |
| `w4shift.advanced_tiles` | The shift card shows its Best hour and Open tiles in Advanced mode only, also when you switch with the card open. |
| `w4shift.new_shift_no_card` | Opening again after the shift card and closing with no new ride shows no second shift card. |
| `w4shift.card_fits` | The shift card and its Nice button sit inside the Wuber window. |

## Live portal tracker (`Wuber/UI/Rider/Ride.lua` UI.RitualText, `Net/Portal.lua` kind G)
| Promise | Text |
|---|---|
| `w4track.quiet_before_news` | Before your driver's Wuber says anything about the summon, the ride screen shows no tracker card. |
| `w4track.caster_getting_ready` | When your driver's Wuber says the caster is getting ready, the tracker names the caster. |
| `w4track.clickers_counted` | When one of two clickers has tapped the portal, the tracker says 1/2 clickers tapped and lights one of its two lights. |
| `w4track.summon_sent` | When the summon is sent, the tracker says to accept it and lights both lights. |
| `w4track.rift_closed` | When the summon fails, the tracker says the rift closed and that the driver tries again, with no light lit. |
| `w4track.pill_agrees_when_sent` | When the tracker says the summon was sent, the status pill at the top does not say the portal is still opening. |
| `w4track.other_ride_ignored` | News about another ride, even from your driver, never changes your tracker. |
| `w4track.simple_hides` | In Simple mode the tracker card never shows, even while your driver's Wuber sends news. |
| `w4track.gone_after_landing` | Once you have landed, the tracker card is gone. |
| `w4track.tip_and_fit` | The tracker card has a tooltip, sits inside the Wuber window and is never scaled. |
| `w4track.queue_line` | When your driver's Wuber says you are in the queue, the tracker says In the queue. |

## Sweep results and judgements
| Seed | Checks | Pass | Fail | n/a | Cannot build | Broken |
|---|---|---|---|---|---|---|
| 1 | 349 | 266 | 21 | 4 | 58 | 0 |
| 2 | 353 | 268 | 22 | 5 | 58 | 0 |

No always-promise of the main hunt failed after these checks. Each failure group, judged:
| Promise | Seen | Verdict | Repro |
|---|---|---|---|
| `w4track.pill_agrees_when_sent` | The tracker says "Summon sent - accept it!" while the status pill says "Portal opening 0 of 2". | Real bug: `Wuber/UI/Phone.lua:430` (pillWords) counts the G's clickers even for a sent summon ("s"), when the driver's window counted fewer than needed | `tests/hunt-w4/repro_tracker_pill_says_opening.lua` |
| `w4shift.slash_close_summary` | You close with /wuber drive off after a paid ride and no shift summary shows. | Real bug: `Wuber/Drive/Commands.lua:128` closes through DR.SetOpen, so `UI/Driver/State.lua:422` (D.ShiftEnded) never runs | `tests/hunt-w4/repro_slash_close_no_shift_card.lua` |
| `w4menu.lead_offers_invite` | You click the ... on Kim Ford's row and no menu opens. | Bad promise: the check clicked a row scrolled below the queue list's clip, so the click landed on the tab bar. The check now uses only a "..." that is on top | none |
| `w4menu.lead_offers_invite` (first text, before the sweeps) | The grey row's menu offers Mark as paid. | Bad promise: Ctrl-click marks any row paid, and the menu offers the same on purpose. The promise now says "never Summon next" | none |

The cannot-build cases are the main hunt's own dials (a fold value with nothing to fold here, a thank click that did not
end the ride), not failures of these promises.
