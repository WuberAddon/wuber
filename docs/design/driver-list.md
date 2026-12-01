# Design: the driver list for riders (DRAFT, waiting for the maintainer)

Status: proposal. Nothing here is built yet. Three build parts (A, B, C) follow at the end.

## Where the idea comes from
The maintainer asked to take the good ideas from the Mage Taxi addon (MIT licence; ideas only, no code read into Wuber or copied). Its customer view is a live list of mages offering portals: location, destinations, price, a note and busy dimming, sortable and filterable; mages seen in the last 48 hours show as anonymous rows; a customer can ask all mages or one; it needs no server (hidden messages on a shared channel); nothing is sent until the player accepts a first-time setup; payment stays between the players; its page says openly what a listing reveals and that listings cannot be verified.

## What Wuber already has (surveyed first, so nothing is built twice)
| Mage Taxi idea | Wuber today | Where |
|---|---|---|
| Live list of who offers rides | Home's driver rows: one row per driver heard, live (`DRIVERS` event, 0.1 s batching) | `UI/Rider/Home.lua`, `UI/Rider/Cards.lua`, `W.drivers` in `Net/Beacons.lua` |
| Location | The driver's place (`dest`, checked against known places, never free text), map pins on Home and the world map | `Net/Beacons.lua` heardBeacon, `UI/Rider/HomeMap.lua`, `UI/Rider/WorldMap.lua` |
| Price | D field 5, gold price on every row; the list is sorted cheapest first | `W.DriversSorted` |
| Busy dimming | Paused rows at 0.55 alpha, "Busy · 3 waiting", "Group full", prominence glow by price | `Cards.lua` fillCard, `W.Prominence` |
| Filter | Search box (place, name or service text) and place chips ("All", then places by count) | `Cards.lua` applySearch/matches, `UI.FillPlaceChips` |
| Ask one driver | Tap a row, Confirm, Request (R over addon whisper, through the outbox) | `UI/Rider/Confirm.lua`, `Net/Requests.lua` |
| Ask all drivers | "Ping drivers" (Q), and a bounty for a place (kind W) | `Home.lua`, `Net/Bounty.lua` |
| Watch a place, favourites | The bell ("Tell me"), the heart, FAV_ONLINE / WATCH_HIT toasts, hide a driver | `Net/Favourites.lua` |
| No server | Hidden channel + whisper fallback + gossip, every limit in `docs/POLITE-SENDING.md` | `Net/*` |
| Recently seen | `W.db.seenDrivers` (60 drivers, 14 days), the empty state's "usual hours" / last driver seen | `Net/Base.lua` rememberSeen, `Home.lua` |
| Opt-out of being listed | "List me in Wuber's starter list" (D field 16) | `UI/Settings/Rows.lua` |
| Second listing place | Group Finder preview (off by default) | `Net/GroupFinder.lua`, `docs/DESIGN-GROUP-FINDER.md` |
| Live tracker | Kind G portal tracker to the booked rider | `Net/Portal.lua` |

So most of Mage Taxi's customer view is already in Wuber. A brand new list screen would build it twice. The design below adds only what is missing, inside the list riders already use.

## What is missing (the gaps this design fills)
1. **A driver's note.** Wuber riders see a service name (24 characters, letters only) but no short note ("Free for guildies", "AFK at 22:00", "Group summons to raids"). Mage Taxi's note is its most-used field.
2. **Sort choice.** The list is always cheapest first. Riders cannot sort by "ready now", "usual wait" or "most summons".
3. **"Free only" filter.** Busy and paused drivers always show (dimmed). A rider in a hurry wants only drivers who can take them now.
4. **What a listing reveals, said plainly.** Drivers are never told in one place what other players can see about them while open; riders are never told that a price or note cannot be checked.
5. **Recently driving.** When nobody is open, a rider sees one line ("last driver seen 3 days ago" or usual hours). Mage Taxi shows recent mages as anonymous rows; Wuber can show a short per-place count without names.

Not adopted, and why:
- **Several destinations per driver.** A Warlock summons to where the driver stands: one place per driver is the truth. (Mage portals are not Wuber's service.)
- **A first-time setup before anything is sent.** Wuber already sends nothing as a driver until the player opens as a driver, and a rider's only sends are their own clicks (Request, Ping, bounty) plus the polite whisper rounds documented in `docs/POLITE-SENDING.md`. A new consent gate for riders would change the network for every user and is out of scope; the new note is opt-in by itself (empty = nothing sent).
- **Anonymous rows for each recent driver.** A row for every driver seen in 48 hours, even without a name, tells others when a given character plays (a row appears and disappears with them). A per-place count (no names, no times) gives the rider the same "come back later" hint with less to learn about any one player.
- **"Ask all" as a new message.** Ping drivers and the bounty already do this, inside their limits. No new broadcast.

## What the list shows (each row, after the change)
Same row as today (`Cards.lua` design 2): picture, name and Founder badge, second line, PvP shield, price, heart, chevron. The changes:
- **Second line gains the note** after the place: "To Undercity · Free for guildies". The note wraps like the line does today (the row grows); it is never cut to make it fit. The note is also in the row's tooltip and on Confirm under the driver's name.
- **"Updated" text**: a row not heard for more than 130 seconds (more than one missed beacon: beacons come every 60 s plus or minus 10) says so in grey ("heard 2 min ago"), from the `updatedText` helper that already exists.
- Nothing else changes in the row. Older drivers (no note) show exactly as today.

## Where it lives
On Home, in the existing list. One new thin row sits between the place chips and the driver rows: **Sort** (a chip that switches between Price and Ready now) and a **Free only** chip. Unfolded, the same row sits at the top of the left pane. No new tab, no new window: the Kit chip and pill components already used by the place chips draw it.

Other options considered: a separate "Drivers" tab (builds a second list of the same data; the tab bar has no room without dropping Trips or Drive); the unfolded side pane only (folded players never see it).

## Sort and filter
Sorts (one at a time; the choice is kept in `W.db.ui.driverSort`, default Price; two orders in the first build):
- **Price** (today's order: price, founder first among equal prices, name, key).
- **Ready now**: open drivers first, then busy with the shortest queue, then paused; price breaks ties.

Left for later (advisor point 7): "Usual wait" (D field 21) and "Most summons" (D field 22). They are marginal for a list that rarely holds more than a handful of drivers, and sorting by summon count keeps the busiest drivers on top for good.

Filters (all together): the existing search box and place chips, plus **Free only** (state "open", queue 0 or nil, not "Group full"). Free only is session-only (not saved): a rider who left it on and sees an empty list next week would think Wuber is dead. While it hides rows, a grey line under the list says "3 busy drivers hidden · Show". Favourites still sort as today within each order (no change).

## The note (what a driver opts into)
- A new field in Settings, Driving: **Note for riders** (edit box, empty by default). While empty, nothing new is sent.
- At most 32 **bytes** after cleaning (cut at a whole character, never inside one; the cleaning keeps plain ASCII letters, so in practice 32 characters), sized so the worst-case D always fits in 250 bytes (Build A measures it and lowers the cap if needed); letters, digits, spaces and `' - , . ! ? : ( )`; no links, no runs of digits that look like gold-selling (the same `W.SentenceSpam(text, true)` check the driver's own advert line already passes), no colour codes or textures (`W.Plain`/`W.Clean`). A refused note is not sent; the field says why in the same words the advert editor uses.
- The editor says plainly, under the box: "Every Wuber user on your realm and faction sees this while you are open." (The spam check stops gold-selling and links, not rudeness: the driver must know it is public.)
- The rider's client runs the same check again on what it hears (never trust the wire), and shows nothing for a refused note.
- A rider can turn **Show drivers' notes** off (Settings, Riding; on by default). Hiding a driver (today) hides their note too.

## Privacy: what other players can see, said plainly
New block in Settings, Driving, above "List me in Wuber's starter list", titled **What riders see about you**. Draft words (the maintainer's to approve; never shortened to fit):
> While you are open as a driver, every Wuber user on your realm and faction can see: your character's name, that you are online, the place you stand in and where on its map, your price, whether you are free, busy or paused and how many are waiting, your average summon time and summon count, your note, and which Wuber version you use. While you are closed, nothing about you is sent. Riders who heard you in the last 14 days remember your name and the place you were at, so they can ask you again; unless you turn off "List me in Wuber's starter list", the place (never your name) also counts toward "Seen in the last 48 hours" on their screen.
(review: words widened to match what Wuber sends)

Rider side, under the list's sort row (one grey line, tap for the tooltip): "Drivers set their own price and note. Wuber can't check them."

Default (Claude's pick): the list itself stays as today: being open as a driver means being listed (that is what opening is). The new note is opt-in (empty). The recent-places count (below) counts only drivers who did not opt out of the starter list. No existing setting changes its default.

## Recently driving (when the list is short or empty)
Under the list (and in the empty state, replacing nothing, after the "usual hours" line): **"Seen in the last 48 hours: Orgrimmar (3), Undercity (1)"**. Up to 3 places, most first. A place shows only when 2 or more different drivers were seen there (a count of 1 would point at one player). Built only from `W.db.seenDrivers` on the rider's own PC (no message is sent or asked for): each entry gains the place it was last heard at (`place`, a known place name only). Drivers whose beacon said "not on the starter list" (field 16 "0") are not counted. This reuses an existing switch as consent, so its hint and the privacy block both say so (advisor point 5): the starter row's long hint gains "Off also keeps you out of riders' 'Seen in the last 48 hours' counts." (draft words for the maintainer). No names, no times, no rows. A tap on a place sets the bell for that place (the existing "Tell me" watch).

## How stale rows age out
No change to the network: `NETK.DRIVER_TTL` (150 s) still drops a driver not heard. New on the screen only: from 130 s without a beacon the row's "heard 2 min ago" shows; drivers heard only through the whisper fallback keep today's handling (`fb.lastBeacon`, 330 s). Recent-place counts use `time()` and the 48-hour window; `seenDrivers` keeps its 14-day and 60-entry limits.

## How a rider asks a driver
Unchanged: tap the row, Confirm, Request (R through the existing outbox, `NETK.RESEND_AFTER` and the accept window). Ask all: the existing Ping drivers and bounty. No new automatic invites, whispers or chat lines. The note is shown on Confirm so the rider sees it before asking.

## Spam and abuse limits
- The note costs no new message: it rides the regular beacon. A note change is NOT part of the beacon's change signature, so a driver typing a new note every second still sends at most one beacon a minute (`NETK.BEACON_EVERY`), like the summon count.
- Size: 32 characters on the driver side; the rider drops a field over 48 bytes and runs the spam check again.
- Riders can hide a driver (existing), turn all notes off (new setting) and report nothing new: there is no report path to abuse.
- Sort by "Most summons" uses the verified count already sent; no new number a driver can type.

## Protocol change (new fields only, backwards compatible)
- **D field 23 = the note** (cleaned text, "" or absent when none). Sent only when the driver's note is set. Fields 17-22 are filled with "" below it, as `beaconArgs` already does for its tail.
- Older Wuber (no field 23): ignores it (heardBeacon reads fields by number; `W.Decode` keeps extra fields; the protocol version stays 1). An older driver is listed as today, with no note.
- **Byte limit:** addon messages must stay at most 250 bytes (AGENTS.md; `NETK.MAX_BYTES` 255 is the outbox's hard cap). A worst-case D today (32-byte place, 24-byte service, 32-byte realm, 24-byte summoner, PvP danger, every tail field) is about 215 bytes. With a 32-byte note it is about 248. The note's byte cap is set so the measured worst case always fits; a test builds the worst case and fails if it passes 250. Safety net only: if a D with the note would still pass 250 bytes, the note is left out of that beacon (never shorten another field for it), and the Note for riders row says "Not sent right now: your beacon is full" instead of failing silently.
- **No client relays a D.** Only the driver sends its own D (channel `W.SendChannel`, community `CX.send`, whisper fallback `whisperKind`, all through `beaconArgs`); gossip (K) carries names only. So an older client never re-encodes field 23 or shortens other fields because of it. A test still checks that `W.Encode` with a note keeps every other field whole.
- The whisper fallback's D (`whisperBeacon`) carries the same fields, so whisper-only riders see the note too.
- The community copy of D (`CX.beacon`) carries the same fields.
- No new kind, no new prefix, no new channel.

## Saved data (SavedVariables, additive only)
- `W.Char().drive.note` or the drive options table, string, default absent (per character, next to the price).
- `W.db.ui.driverSort` = "price" | "ready" | "wait" | "rank", default absent = "price".
- `W.db.showDriverNotes` = false only when turned off.
- `W.db.seenDrivers[key].place` = known place name, added when heard. Old entries without it are not counted.
No migration: missing values mean the default.

## Full game restart
Build A and B add new files (listed below) and `Wuber.toc` lines: a full game restart is needed (a /reload does not load new files). Each PR says so.

## Test plan
Fake-game tests first, each failing on main and passing after.
- **Wire (A):** a driver with a note beacons field 23; without one, the D is byte-for-byte as before; the worst-case D with a 32-byte note is at most 250 bytes, and one over drops the note and keeps every other field whole; an older D (16 or 22 fields) is listed with no note; a spammy note is refused on both sides; a note change sends no extra beacon within 60 s; the whisper-fallback D and the community D carry the note.
- **Roster (A):** both sort orders (Price unchanged from `W.DriversSorted`, Ready now); Free only; `seenDrivers` gains `place`; 48-hour per-place counts skip opted-out drivers, entries without a place, and places with fewer than 2 drivers.
- **UI (B):** the sort row draws on Home folded and unfolded (layout check 0 problems on the Home screens); the sort chip switches Price / Ready now and the order is kept; Free only hides busy/paused and shows "N busy drivers hidden · Show"; the note shows on the row, in the tooltip and on Confirm and wraps without cutting; "Show drivers' notes" off hides them; the recent-places line and its tap setting the bell; the empty state still shows Ping drivers.
- **Settings (C):** Note for riders row saves per character, refuses a spammy note with the reason, sends a beacon only on the next regular tick; the What riders see about you block; Settings search finds both; the Polite sending doc test still passes (no new limit, or the new one listed).
- **Two windows (multibox harness, `tests/multibox/mb.lua`):** window 1 opens as a driver with a note, window 2 sees the row with the note and requests through Confirm; window 1 an older-version driver (no field 23), window 2 lists it without a note.
- **Lab Auto check (in-game, for the maintainer; Auto check and Photo tour first, no typed commands):** 1) Driver character: type a note, open. 2) Rider character: Home shows the note on the row and on Confirm. 3) Sort chip: Price, then Ready now. 4) Free only with a busy driver. 5) Close two drivers who stood in the same city; the rider's "Seen in the last 48 hours" shows that city (2); with one driver it does not show. 6) Settings: What riders see about you reads in full, nothing cut.

## Build split (no two parts touch the same file)
- **A = data and protocol.** New `Wuber/Net/DriverList.lua` (note clean/check, field 23 read and write hooks, sorts, Free only, recent-place counts; `W.DriverList.*`). It also creates the empty module file `Wuber/UI/Rider/ListBar.lua` (header and `W.Module` line only) and adds BOTH new `Wuber.toc` lines, so B never touches the TOC (advisor point 8). Small hooks in `Wuber/Net/Beacons.lua` (a tail slot in beaconArgs, a hook call in heardBeacon, the 250-byte rule) and `Wuber/Net/Base.lua` (rememberSeen stores `place`). Tests in a new `tests/driverlist/` (wire, roster, multibox).
- **B = list UI and ask flow.** Fills `Wuber/UI/Rider/ListBar.lua` (made empty by A) (sort row, Free only chip, hidden-count line, recent-places line, the "can't check" line). Small edits in `Wuber/UI/Rider/Home.lua` (place the bar, use the chosen order), `Wuber/UI/Rider/Cards.lua` (note on the second line and tooltip), `Wuber/UI/Rider/Confirm.lua` (note under the name). Never `Wuber.toc`. Tests in `tests/driverlist/ui_*`.
- **C = settings, docs, privacy wording.** `Wuber/UI/Settings/` (Note for riders, What riders see about you, Show drivers' notes, search tags), `docs/PLAYER-GUIDE.md`, `docs/POLITE-SENDING.md` (only if a limit is added), the release draft line. Tests in `tests/driverlist/settings_*`.
Order: A first (B and C read its API), then B and C side by side.

## Advisor review
One advisor call (claude-fable-5-2) on the draft. Verdict: build with changes. Each point and what was done:
1. Keep the scope (extend Home's list, no new screen; the note and the privacy block are worth building). Adopted as written.
2. Cap the note in bytes, not characters, so the worst case always fits and the note never vanishes silently. Adopted: 32-byte cap, cut at whole characters, cap lowered by Build A if the measured worst case needs it; the safety-net drop is shown in Settings.
3. Check that an older client that relays a D does not shorten other fields because of field 23. Answered: no client relays a D (only the driver's own sends, all through `beaconArgs`; gossip carries names only). A test on `W.Encode` is still in Build A.
4. Keep the note opt-in and the rider-side recheck, and tell the driver in the editor that every Wuber user sees it. Adopted (the line under the box).
5. Do not reuse field 16 as consent for the recent-place count without saying so. Adopted: the privacy block and the starter row's hint say it (draft words).
6. Show a recent place only at a count of 2 or more. Adopted.
7. Cut "Usual wait" and "Most summons" from the first build. Adopted: Price and Ready now only.
8. Fix the split (A and B both edited `Wuber.toc`) and raise the 75 s "heard" threshold above one missed beacon. Adopted: A adds both TOC lines and B's empty file; the threshold is 130 s.
