# Wuber 2.8 Plan (Draft Options)

Following the 2.7.0–2.7.3 releases—which stabilized the driver-finding network, added realm-type filtering, and hotfixed the false "Group full" status—this draft outlines 12 candidate features and quality-of-life improvements for 2.8.

## Top 5 Summary

| Rank | Option | Why Now | Size | Risk |
|---|---|---|---|---|
| **#1** | Driver Live Health & Visibility Strip | Tonight's live bugs showed drivers cannot tell when they are hidden or blocked | M | Low–Medium |
| **#2** | Optional Chain-Summon Mode | Requested on Discord #general (16 Dec) and endorsed by the maintainer | M | Medium |
| **#3** | Channel-Slot Guard & Missing Game-Channel Warning | Tonight's live bug saw a test addon drop General/Trade while Wuber held `/1` and `/2` | S | Low–Medium |
| **#4** | Pre-Summon Safety Checks on the Big Button (#394) | Open issue #394; prevents wasted clicks and stalled queues | M | Medium |
| **#5** | "Where to Drive Now" Demand Advisor | Raised in YouTube live chat (16 Dec) by drivers unsure where to park | S–M | Low |

---

## 12 Candidate Options

### 1. [TOP 5 #1] Driver Live Health & Visibility Strip ("Am I visible right now?")
- **What players get:** A compact, plain-English health indicator on the Drive console showing whether riders can actually see and book the driver right now, and naming the exact blocker if not (e.g., not group leader, group full, faction channel missing, or paused).
- **Why now:** Live incidents on 16–17 Dec showed drivers had no visibility into when a false "Group full" hid them, when chat channels broke, or when group lead / seat state blocked bookings (echoed by riders reporting every driver appeared busy).
- **Rough size:** M
- **Risk:** Low–Medium — must read local state only and avoid adding any extra chat or network traffic.
- **Existing files touched:**
  - `Wuber/Drive/Ready.lua`
  - `Wuber/Drive/Service.lua`
  - `Wuber/Net/Channels.lua`
  - `Wuber/Net/FindLog.lua`
  - `Wuber/UI/Driver/Console.lua`
  - `Wuber/UI/Driver/Draw.lua`
  - `Wuber/Core/Words.lua`

### 2. [TOP 5 #2] Optional Chain-Summon Mode (Start next summon once clickers tap)
- **What players get:** An opt-in driver setting allowing a Warlock with two clickers to advance the big button to the next queued rider as soon as both clickers tap the current portal, rather than waiting for the previous rider to land and pay first.
- **Why now:** Requested on Discord #general (16 Dec) and endorsed by the maintainer ("It'll be a setting you switch on").
- **Rough size:** M
- **Risk:** Medium — queue and payment states can overlap if two riders arrive close together; keep off by default and test secure-button + trade handover carefully.
- **Existing files touched:**
  - `Wuber/Drive/Service.lua`
  - `Wuber/Drive/Queue.lua`
  - `Wuber/Drive/Button.lua`
  - `Wuber/Drive/Cast.lua`
  - `Wuber/Drive/Trade.lua`
  - `Wuber/UI/Settings/Rows.lua`
  - `Wuber/Core/Words.lua`

### 3. [TOP 5 #3] Channel-Slot Guard & Missing Game-Channel Warning
- **What players get:** Wuber refuses to claim `/1` or `/2`, detects if General/Trade disappeared or Wuber's faction channel dropped after a `/reload`, and shows a clear one-line notice with safe recovery steps without touching Blizzard channels automatically.
- **Why now:** On 17 Dec a live bug saw a test addon delete General and Trade while Wuber occupied `/1` and `/2`; PR #1022 fixes the immediate channel-keeping bug, and 2.8 can add permanent in-UI self-defence.
- **Rough size:** S
- **Risk:** Low–Medium — channel APIs are sensitive on WoW Forever; Wuber must never auto-join or auto-leave General/Trade from addon code.
- **Existing files touched:**
  - `Wuber/Net/Channels.lua`
  - `Wuber/Net/ChannelSlots.lua`
  - `Wuber/Net/FindLog.lua`
  - `Wuber/UI/Driver/Console.lua`
  - `Wuber/Core/Words.lua`

### 4. [TOP 5 #4] Pre-Summon Safety Checks on the Big Button (#394)
- **What players get:** Before casting or sending the auto-whisper, the driver's big button checks whether the Warlock is mounted or low on mana, or whether the target is dead, offline, or in an instance, and prompts cleanly on the same hardware-clicked secure button.
- **Why now:** Open issue #394; prevents wasted clicks, premature "summoning you" whispers while mounted, and stalled queues on unreachable riders.
- **Rough size:** M
- **Risk:** Medium — secure button attribute updates must stay strictly out of combat and follow hardware-click rules.
- **Existing files touched:**
  - `Wuber/Drive/Button.lua`
  - `Wuber/Drive/Cast.lua`
  - `Wuber/Drive/AutoLines.lua`
  - `Wuber/Drive/Ready.lua`
  - `Wuber/UI/Secure.lua`
  - `Wuber/UI/Driver/Console.lua`

### 5. [TOP 5 #5] "Where to Drive Now" Demand Advisor for Warlocks
- **What players get:** Upgrades the existing Demand panel to highlight high-demand places with zero open drivers right now (combining live rider bells, recent searches, and local realm-hour history already stored on the player's PC), helping drivers pick where to park their Warlock.
- **Why now:** Raised in YouTube live chat (16 Dec) by drivers finding it hard to guess which Warlock location to log into.
- **Rough size:** S–M
- **Risk:** Low — uses existing local history and demand signals with zero new network messages.
- **Existing files touched:**
  - `Wuber/Net/BusyZones.lua`
  - `Wuber/UI/Driver/Demand.lua`
  - `Wuber/Drive/Bell.lua`
  - `Wuber/Net/Bounty.lua`
  - `Wuber/UI/Driver/Console.lua`

### 6. Customer Ride History Tooltip on "X rides with you" Chip (#837)
- **What players get:** Hovering the repeat-rider chip displays a compact tooltip showing the rider's last 5 rides with you (date, abbreviated destination, payment, tip, and average tip).
- **Why now:** Open issue #837 (13 Dec) from an active driver; the underlying ride records are already stored locally.
- **Rough size:** S
- **Risk:** Low — pure read-only tooltip over existing local records.
- **Existing files touched:**
  - `Wuber/Core/Stats.lua`
  - `Wuber/UI/Driver/Rows.lua`
  - `Wuber/UI/Driver/Customers.lua`
  - `Wuber/UI/Driver/Draw.lua`

### 7. 5-Player Dungeon Party Summon Queue Without Raid Conversion (#395)
- **What players get:** Warlocks in normal 5-player dungeon parties can use the group-summon queue (`123` to join, `-123` to leave) without converting to a raid, plus tighter `123` matching so instructional chat never false-queues.
- **Why now:** Open issue #395; common pain point for dungeon Warlocks who do not want to break dungeon quests.
- **Rough size:** M
- **Risk:** Low–Medium — party vs raid unit-token handling; must never auto-convert a group.
- **Existing files touched:**
  - `Wuber/Drive/Raid.lua`
  - `Wuber/Drive/Queue.lua`
  - `Wuber/UI/Driver/Raid.lua`
  - `Wuber/Core/Words.lua`

### 8. Clearer Wuber Helper Onboarding for Solo Drivers vs Crews
- **What players get:** A concise in-addon explainer card and tooltip in Settings/Help explaining what Wuber Helper adds for a solo Warlock clicking their own summons versus a multi-Warlock crew.
- **Why now:** A Discord #general question (16 Dec) showed a solo driver tried to figure out whether Helper helps them and could not tell.
- **Rough size:** S
- **Risk:** Low — UI copy and existing Help/Settings card; requires maintainer wording sign-off.
- **Existing files touched:**
  - `Wuber/UI/Settings/Pages.lua`
  - `Wuber/UI/Settings/Rows.lua`
  - `Wuber/UI/TipTexts.lua`
  - `Wuber/Core/Words.lua`

### 9. Ask Nearby Wuber Players in the Same Zone for Clickers (#397)
- **What players get:** When a Warlock needs 1–2 clickers to open a portal, an opt-in button pings nearby Wuber players in the same zone who have clicker alerts enabled.
- **Why now:** Open issue #397; lowers the barrier for solo Warlocks to start driving.
- **Rough size:** M
- **Risk:** Medium — must enforce strict rate limits per `docs/POLITE-SENDING.md` and remain opt-in so riders are never spammed.
- **Existing files touched:**
  - `Wuber/Net/Clickers.lua`
  - `Wuber/UI/Clickers.lua`
  - `Wuber/Drive/Team.lua`
  - `Wuber/Net/Transport.lua`
  - `docs/POLITE-SENDING.md`

### 10. Private Local Rider Notes & Summon-Kick Safety Guard (#396)
- **What players get:** Drivers can save a short private note on a rider (stored only on their own PC, never shared) and get a confirmation guard before kicking someone who is mid-summon.
- **Why now:** Open issue #396; helps regulars track preferences safely without public blacklists.
- **Rough size:** S–M
- **Risk:** Low — strictly local SavedVariables with no network sync.
- **Existing files touched:**
  - `Wuber/UI/Notes.lua`
  - `Wuber/Net/Notes.lua`
  - `Wuber/Drive/Careful.lua`
  - `Wuber/UI/Driver/Customers.lua`
  - `Wuber/UI/Driver/Sheets.lua`

### 11. Customizable Alert & Toast Quiet Rules
- **What players get:** Settings to choose when Wuber's alert character and pop-up toasts stay quiet (such as in combat, in dungeons/raids, or only for watched destinations).
- **Why now:** Requested in YouTube live chat (12 Dec) by players who like the alert character but want finer control over when it pops up.
- **Rough size:** S
- **Risk:** Low — pure filter flags in `Wuber/UI/Toasts.lua` and Settings toggles.
- **Existing files touched:**
  - `Wuber/UI/Toasts.lua`
  - `Wuber/UI/Tips.lua`
  - `Wuber/UI/Settings/Rows.lua`
  - `Wuber/Core/Base.lua`
  - `Wuber/Core/Words.lua`

### 12. Resizable Main Window (Drag Edges/Corners with Responsive Layout)
- **What players get:** Players can drag the edges or corners of the Wuber window to resize it smoothly within safe min/max bounds, instead of picking only fixed scale presets.
- **Why now:** Requested in YouTube live chat (12 Dec); improves ergonomics across ultrawide and laptop monitors.
- **Rough size:** L
- **Risk:** High — touches the layout engine, Fold side-pane math, and all 9-language fit checks; best scoped carefully or gated behind a prototype.
- **Existing files touched:**
  - `Wuber/UI/Window.lua`
  - `Wuber/UI/Phone.lua`
  - `Wuber/UI/Fold.lua`
  - `Wuber/Theme/Stack.lua`
  - `tests/layout/engine.lua`
