# Crew-rule bug-hunt promises and findings (b20)

Self-contained crew-rule extension for the bug hunt (`tests/hunt/README.md`), living under `tests/hunt-b20/` (without touching `Wuber/**`, `tests/hunt/**`, `tests/promises/**`, or root `PROMISES.md`).

**28 promises in area `CrewRule`** (`3` checked after every step: kind `always`; `25` that act: kind `scenario`) across **3 orthogonal crew-rule dials** (`crew_setup`, `crew_flow`, `crew_event`), covering all five crew-rule flows:

- **(a) Driver pauses** (manual Pause/Resume, crew Warlock `PAU` sync, helper cannot pause, ongoing ride finishes while paused, AFK/flight/instance auto-pause, status strip / minimap summary / `/wuber drive status` agreement)
- **(b) Crew leaves and returns** (including disconnected/offline in the party, closed-short Open disabled & refused, Advertise greyed & `/wuber drive ad` blocked, Crew screen `"not in your group"` / `"offline"` labels, non-Warlock runner, Raid mode exemption, mid-ride crew drop)
- **(c) Group full** (`MaxGroup=5` party full with 0 free seats, whisper & Wuber app queueing + automatic invite when a seat frees, `ERR_GROUP_FULL` 15-second invite hold, 5-player party converting to a 10-player raid)
- **(d) Rider booked while paused** (Wuber app requests, public chat buyers, whisper requests waiting without `"You're next"` and inviting on resume/return, already-queued Wuber app rider when crew drops)
- **(e) `/reload` mid-state** (manual pause, incomplete crew left/offline, closed crew-short, mid-ride crew + arrived rider, crew member `/reload` resync, full party with queued rider)

## Running the sweep and repros

From the repository root (Lua 5.1):

```bash
lua5.1 tests/hunt-b20/run_sweep.lua --list
lua5.1 tests/hunt-b20/run_sweep.lua --seed 1 --max-per-promise 8 --total-seconds 180 --deadline-seconds 420 --shrink-runs 30
lua5.1 tests/run.lua "hunt b20 crew"
```

Every repro file in `tests/hunt-b20/repro_<slug>.lua` runs standalone and exits `1` while the failure reproduces, `0` when fixed, or `2` when it cannot tell:

```bash
lua5.1 tests/hunt-b20/repro_<slug>.lua [--verbose] [--addon <Wuber folder>]
```

## Sweep summary

- **Command:** `timeout 10m lua5.1 tests/hunt-b20/run_sweep.lua --seed 1 --max-per-promise 8 --total-seconds 180 --deadline-seconds 420 --shrink-runs 30`
- **Results:** `cases=150 pass=129 fail=8 always_fail=24 na=3 cannot=10 broken=0 unique_groups=19 cpu=180.2s wall=402s`
- **Additional verified check:** `crew20.slash_status_agrees_with_pause` (fixed to read `ctx.me.chatLines`): passes on `paused_manual`, fails on `member_left`, `member_offline`, `paused_afk`, `paused_flight`, and `paused_instance` (same root cause as #401).
- **Judged findings:** **4 new real bugs** (filed as GitHub issues `#401`, `#402`, `#403`, `#404` with label `google`), **1 fake-game gap**, **1 bad promise**, and **1 duplicate** (`HUNT-116`).

## Crew-rule dials (`tests/hunt-b20/crew_dials.lua`)

- **`crew_setup`** (phase 62, default `off`): `off`, `plain_helpers` (crew rule on, 2 plain helpers without Wuber in group), `wuber_crew` (crew rule on, Wuber crew clients in group).
- **`crew_flow`** (phase 75, default `none`): `none` (open with full 3-person crew when `crew_setup ~= off`), `paused_manual`, `paused_resumed`, `paused_afk`, `paused_flight`, `paused_instance`, `member_left`, `member_offline`, `member_returned`, `member_reconnected`, `closed_solo`, `closed_one_here`, `closed_one_offline`, `group_full_party`, `group_raid_edge`.
- **`crew_event`** (phase 76, default `none`): `none`, `whisper_booked`, `public_asked`, `app_asked`, `reload_mid`, `whisper_then_reload`.

## Judged findings

| Repro file | Promise | Verdict | Issue / Reference | Root cause (`path:line`) |
|---|---|---|---|---|
| `tests/hunt-b20/repro_autopause_status_says_open.lua` | `crew20.pause_status_agrees` (and `crew20.slash_status_agrees_with_pause`) | **real bug** | [#401](https://github.com/WuberAddon/wuber/issues/401) | `Wuber/UI/Driver/Draw.lua:130` (`drawStatus` ignores `AutoPauseReason()`, showing `"Open"` + active `wisp_swarm` above `"Paused: crew not complete"`), `Wuber/UI/Driver/Mini.lua:606,617` (`UI.DriveSummary()` returns `"Driving: Open ..."`), `Wuber/Drive/Commands.lua:604-605` (`/wuber drive status` omits `", paused"`). |
| `tests/hunt-b20/repro_autopause_accepts_app_ride.lua` | `crew20.booked_paused_app_declined` | **real bug** | [#402](https://github.com/WuberAddon/wuber/issues/402) | `Wuber/Drive/Net.lua:234` (`DR.NetBeacon`) and `Wuber/Drive/Net.lua:531` (`onRequest`) check `IsPaused()` and `CrewShort()` but omit `AutoPauseReason()`, so an AFK / flying / in-instance driver beacons `"open"` and accepts Wuber app requests (`A`, 5s ETA) while `Wuber/Drive/Queue.lua:864` blocks invites. |
| `tests/hunt-b20/repro_autopause_crew_relay_queues.lua` | `crew20.booked_paused_public_ignored` | **real bug** | [#403](https://github.com/WuberAddon/wuber/issues/403) | `Wuber/Drive/Queue.lua:1553-1580` (`DR.Apply` for `"ASK"` with `b == "pub"` or `"port"`) does not check `DR.AutoPauseReason()`, so a crew member's `WUBERT` relay queues public-chat buyers onto an auto-paused captain (`away` / `flight` / `instance`). |
| `tests/hunt-b20/repro_crew_drop_strands_queued_app_rider.lua` | `crew20.queued_app_rider_when_crew_drops` | **real bug** | [#404](https://github.com/WuberAddon/wuber/issues/404) | `Wuber/Drive/Net.lua:209-214,227-228` (`rideGoing()` excludes `c.state == "queued"`): when a crew member drops while a Wuber app rider is accepted in `queued`, `DR.NetBeacon()` returns `nil` and sends `X` (unlisting the driver), yet `NET.rides[key]` is not declined and `checkQueue()` (`Wuber/Drive/Net.lua:383-401`) keeps sending `P` keepalives, stranding the rider on `"accepted"` for up to 15 minutes. |
| `tests/hunt-b20/repro_offline_member_chat_event.lua` | `crew20.booked_paused_public_ignored` (`member_offline`) | **fake-game gap** | `tests/harness.lua` | Setting `player.online = false` leaves the offline crew client alive and still delivers `CHAT_MSG_CHANNEL` (`w:chatFrom`) to it; on its own window `DR.CrewHere()` counts `m.me`, so the offline client relays `ASK` to the captain. In the real game a disconnected client receives no Trade chat. |
| `tests/hunt-b20/repro_net_late_declines_invited_race.lua` | `crew20.member_leaves_mid_ride_finishes` (`net=late`) | **bad promise** | `Wuber/Drive/Net.lua:504-505,531` | Under `net=late`, the rider's chat whisper creates a provisional `"invited"` row before the delayed `R` addon message arrives; when a crew member leaves before `R` arrives, `onRequest` sees `CrewShort() == true`, declines `N closed`, and drops the provisional row. Both sides end cleanly with no active ride, so `NetBeacon() == nil` is expected. |
| `tests/hunt-b20/repro_confirm_folded_mappin_overlap.lua` | `universal.layout` | **duplicate** | `HUNT-116` (`tests/hunt/KNOWN.md:80`) | Folded Confirm screen map-pin overlap (`HomeMap.lua:172` Button over `Confirm.lua:214` Frame); duplicate of the pre-existing folded Confirm box-overlap family, unrelated to the crew rule. |

## CrewRule promises (28)

### (a) Driver pauses (6)

- **When your summoning service is paused — whether you clicked Pause or Wuber paused it automatically because your crew is incomplete, you are away, on a flight, or in an instance — the console status strip and minimap summary say Paused rather than Open.** FAILS TODAY (#401): `tests/hunt-b20/repro_autopause_status_says_open.lua`
  - id `crew20.pause_status_agrees`, kind `always`, source: `UI.Driver.Draw (PaintFuel comment: the automatic pause is a pause too; drawStatus); UI.Driver.Mini (DriveSummary); Drive.Service AutoPauseLine`
- **Typing /wuber drive status while your service is paused — manually or automatically for an incomplete crew, AFK, flight or an instance — reports that driving is paused rather than plain open.** FAILS TODAY (#401): same root cause as `repro_autopause_status_says_open.lua`
  - id `crew20.slash_status_agrees_with_pause`, kind `scenario`, source: `Drive.Commands C.status (Driving open: ... , paused.); Drive.Service AutoPauseLine`
- **Clicking Pause on the Drive console pauses your service, broadcasts a paused beacon, holds new rider invites, and clicking Resume invites waiting riders again.** PASS
  - id `crew20.pause_manual_toggle`, kind `scenario`, source: `tooltip (Pause: no new invites, riders in your group are still summoned. Resume: invite again); Drive.Service SetPaused`
- **A non-Warlock helper in your crew cannot pause the captain's summoning service from their own window.** PASS
  - id `crew20.pause_helper_cannot_pause`, kind `scenario`, source: `Drive.Service SetPaused (returns false, helper); UI.Driver.Mini (Warlocks pause)`
- **When the captain pauses or resumes driving, every crew Warlock's window updates to match.** PASS
  - id `crew20.pause_crew_warlock_syncs`, kind `scenario`, source: `Drive.Team (PAU 0/1 shared across crew windows); Drive.Service SetPaused`
- **Pausing while a rider already holds your invite still lets them join, get summoned by your three-person crew, pay by trade, and be thanked.** PASS
  - id `crew20.pause_in_group_ride_finishes`, kind `scenario`, source: `tooltip (Pause: no new invites, riders in your group are still summoned)`

### (b) Crew leaves and returns (including disconnected/offline) (8)

- **While closed in sell mode with fewer than two online crew members in your group, Ready to drive explains that Open needs 2 others in your group, and the Open button is disabled on both the Drive console and the floating mini console.** PASS
  - id `crew20.short_closed_blocks_open`, kind `always`, source: `Drive.Service CREW_LINE; Drive.Ready Readiness; UI.Driver.Draw drawControls; UI.Driver.Mini UpdateMini`
- **Clicking Open or typing /wuber drive open while fewer than two online crew members are in your group refuses to open and keeps you off the rider list.** PASS
  - id `crew20.short_closed_click_refused`, kind `scenario`, source: `Drive.Service SetOpen (returns false, crew); UI.Driver.Console OPEN_WHY.crew`
- **When a crew member leaves your group while you are open, Wuber pauses your service with 'Paused: crew not complete', unlists your beacon, greys out Advertise, and resumes automatically as soon as they rejoin.** PASS
  - id `crew20.member_leaves_autopause_and_return`, kind `scenario`, source: `Drive.Service AutoPauseReason/AutoPauseLine; Drive.Net NetBeacon; UI.Driver.Draw PaintAdvert`
- **When a crew member in your party disconnects, they stay in the party but do not count as a portal clicker: your service pauses for an incomplete crew, Crew marks them offline, and reconnecting resumes your service automatically.** PASS
  - id `crew20.member_offline_autopause_and_reconnect`, kind `scenario`, source: `Drive.Service CrewHere/CrewOffline; UI.Driver.Crew (offline); Drive.Ready Readiness`
- **On the Crew screen, a crew member outside your group is marked 'not in your group' and a disconnected member in your group is marked 'offline', while online members in your group show neither warning.** PASS
  - id `crew20.crew_screen_words_match_roster`, kind `always`, source: `UI.Driver.Crew update (not in your group / offline)`
- **If a crew member leaves or disconnects after a rider is already invited or arrived, your beacon switches to paused so that rider keeps their active ride while new riders cannot book.** PASS (except `net=late` decline race: judged **bad promise**, `tests/hunt-b20/repro_net_late_declines_invited_race.lua`)
  - id `crew20.member_leaves_mid_ride_finishes`, kind `scenario`, source: `Drive.Net NetBeacon (a ride already going on keeps a paused beacon)`
- **A non-Warlock runner who runs a summoning service with a Warlock friend and a helper follows the same three-person crew rule: losing the helper pauses the service, and their return resumes it.** PASS
  - id `crew20.nonwarlock_runner_crew_rule`, kind `scenario`, source: `Drive.Service SetOpen / CrewShort; Drive.Core IsRunner`
- **Raid summons mode has no three-person crew rule, and switching back to Sell summons enforces the crew rule again.** PASS
  - id `crew20.raid_mode_exempt_from_crew_rule`, kind `scenario`, source: `Drive.Service CrewShort (DR.Mode() ~= 'sell' returns false)`

### (c) Group full (4)

- **When your group reaches its maximum size, your beacon reports 0 free seats, a whispering rider waits in the queue without an invite, and as soon as a rider leaves the group the waiting rider is invited automatically.** PASS
  - id `crew20.group_full_zero_seats_and_queues`, kind `scenario`, source: `Drive.Net NetBeacon (seats); Drive.Queue inviteRoom (size + pending >= DR.MaxGroup())`
- **A Wuber rider who books you while your party is full is accepted into the queue, told they are #1 in line, and invited automatically as soon as a seat opens.** PASS
  - id `crew20.group_full_app_rider_position_and_invite`, kind `scenario`, source: `Drive.Net onRequest / checkQueue; Net.Rides heardQueue`
- **When the game reports ERR_GROUP_FULL, Wuber holds automatic invites for 15 seconds instead of retrying every second, then invites the waiting rider once the hold expires.** PASS
  - id `crew20.group_full_system_err_holds_invites`, kind `scenario`, source: `Drive.Queue CHAT_MSG_SYSTEM ERR_GROUP_FULL (DR.inviteHold = GetTime() + 15); docs/POLITE-SENDING.md`
- **With a three-person crew and the default 10-player cap, inviting a sixth player into a 5-player party warns you once to convert to raid so the rider can join.** PASS
  - id `crew20.group_raid_conversion_at_five`, kind `scenario`, source: `Drive.Core MaxGroup (10 once me + crew >= 3); Drive.Queue inviteOne (raidHint)`

### (d) Rider booked while paused (4)

- **While your service is paused — manually, for an incomplete crew, or automatically while away, on a flight, or in an instance — Wuber does not advertise you as open and accept a new app ride.** FAILS TODAY (#402 on `away`/`flight`/`instance`; passes on `paused_manual`, `member_left`, `member_offline`): `tests/hunt-b20/repro_autopause_accepts_app_ride.lua`
  - id `crew20.booked_paused_app_declined`, kind `scenario`, source: `Drive.Net NetBeacon / onRequest; Drive.Service AutoPauseReason`
- **While you are auto-paused for an incomplete crew, AFK, flight or an instance, a buyer asking in public chat gets no invite, no auto-reply whisper, and no lead row.** FAILS TODAY (#403 on `wuber_crew` relay for `away`/`flight`, plus fake-game gap on `member_offline`; passes on `plain_helpers`): `tests/hunt-b20/repro_autopause_crew_relay_queues.lua`, `tests/hunt-b20/repro_offline_member_chat_event.lua`
  - id `crew20.booked_paused_public_ignored`, kind `scenario`, source: `Drive.Queue publicLine (AutoPauseReason: no invite, no whisper, no lead); Drive.AutoReply CanReply`
- **A rider who whispers you for a summon while you are paused or waiting on a missing crew member stays queued without getting an invite or 'You're next' whisper, and is invited automatically when you resume or your crew returns.** PASS
  - id `crew20.booked_paused_whisper_waits_then_invites`, kind `scenario`, source: `Drive.Queue onWhisper / inviteRoom; Drive.AutoLines CanLine (next); Drive.Service SetPaused / AutoPauseCheck`
- **If a Wuber rider is already accepted and waiting in your queue when a crew member leaves or disconnects, Wuber keeps a paused beacon for that rider (or declines the request) instead of broadcasting X offline while still keeping the rider stuck in accepted queue.** FAILS TODAY (#404): `tests/hunt-b20/repro_crew_drop_strands_queued_app_rider.lua`
  - id `crew20.queued_app_rider_when_crew_drops`, kind `scenario`, source: `Drive.Net NetBeacon / rideGone; Net.Inbox X`

### (e) `/reload` mid-state (6)

- **When you pause your service and /reload, your service comes back paused on the console and on your beacon, and a queued rider is still not invited until you tap Resume.** PASS
  - id `crew20.reload_keeps_manual_pause`, kind `scenario`, source: `Drive.Core char().paused (saved) / RestoreQueue; Drive.Service IsPaused / SetPaused`
- **If you are open with a missing or disconnected crew member and /reload, Wuber immediately sees your crew is still incomplete: you stay paused for the crew, stay unlisted, and invite no restored rider until the crew member returns.** PASS
  - id `crew20.reload_keeps_crew_short_autopause`, kind `scenario`, source: `Drive.Service PLAYER_ENTERING_WORLD AutoPauseCheck / CrewShort; Drive.Core RestoreQueue`
- **If you are closed with an incomplete crew and /reload, your shop stays closed and Open stays disabled for the missing crew.** PASS
  - id `crew20.reload_keeps_closed_crew_short`, kind `scenario`, source: `Drive.Service SetOpen / CrewShort; UI.Driver.Draw drawControls`
- **When you /reload with a three-person crew and an arrived rider in your group, none of your crew members are mistaken for riders, your rider stays on your console at arrived with the same fare, and trade payment completes the ride.** PASS
  - id `crew20.reload_mid_ride_preserves_crew_and_ride`, kind `scenario`, source: `Drive.Core RestoreQueue (not DR.IsCrewKey); Drive.Queue SyncRoster / NeverRider`
- **When a crew member /reloads while the captain's service is open and paused, the captain syncs the open state, crew list and pause back to the reloaded crew window without losing the pause.** PASS
  - id `crew20.reload_crew_window_resyncs_pause_and_open`, kind `scenario`, source: `Drive.Team SyncNow (CFG, SVC, PAU, CRW, ST); Drive.Core OnLogin Hello(true)`
- **When your party is full and a rider is waiting in your queue, a /reload keeps both your group's full seat count and the waiting rider's place in line, inviting them once a seat frees up.** PASS
  - id `crew20.reload_group_full_keeps_queued_rider`, kind `scenario`, source: `Drive.Core RestoreQueue (state == queued); Drive.Queue inviteRoom (size + pending >= MaxGroup)`
