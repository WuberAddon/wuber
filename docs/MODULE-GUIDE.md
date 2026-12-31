# Wuber Module Guide

One short guide per folder under `Wuber/`, what to read first, which tests cover it, common pitfalls, and an entry for every file loaded by `Wuber/Wuber.toc`.

## `Wuber/` (root)

Holds `Wuber/Wuber.toc` (the addon load order) and `Wuber/Bindings.xml` (keybindings). Read `Wuber/Wuber.toc` first to see how layers load from `Core` up through `UI`. Covered by `tools/check.lua` and `tests/fixtures/toc-order.txt`. Easy to get wrong: adding a new `.lua` file requires updating both `Wuber/Wuber.toc` (with Windows `\` separators) and `tests/fixtures/toc-order.txt`, plus a full game restart (`/reload` does not load new files).

## `Wuber/Core/`

Foundation layer: addon constants, rulesets, module registry, event bus, place/flight data, and lifetime stats. Read `Wuber/Core/Registry.lua`, `Wuber/Core/Base.lua`, and `Wuber/Core/Runtime.lua` first. Covered by `tests/core/` (including `tests/core/registry_test.lua`, `tests/core/base_test.lua`, and `tests/core/flightpaths_test.lua`). Easy to get wrong: never copy `W.db` or `W.Char()` into a module-level local, never loosen `W.FOUNDER_RULESET` or `W.IsCreator` in `Wuber/Core/Base.lua`, and never hand-edit generated seed or flight blocks.

- `Wuber/Core/Registry.lua` (`Core.Registry`): module registry (`W.Module`, `W.Mod`, `W.CheckModules`).
- `Wuber/Locales/deDE.lua` (`Locales.deDE`): the deDE words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/esES.lua` (`Locales.esES`): the esES words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/esMX.lua` (`Locales.esMX`): the esMX words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/frFR.lua` (`Locales.frFR`): the frFR words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/koKR.lua` (`Locales.koKR`): the koKR words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/ptBR.lua` (`Locales.ptBR`): the ptBR words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/ruRU.lua` (`Locales.ruRU`): the ruRU words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/zhCN.lua` (`Locales.zhCN`): the zhCN words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Locales/zhTW.lua` (`Locales.zhTW`): the zhTW words of Wuber (machine translated), written by `tools/i18n/i18n.lua sync`; see `docs/localisation/README.md`.
- `Wuber/Core/Locale.lua` (`Core.Locale`): the words in the client's language (`W.L`, `W.LC`, `W.Lf`, `W.Format`, `W.Plural`, `W.Locale`), adapted from Polestar, behind the language gate (`W.Locale.ON`; every client English until 2.5.0); covered by `tests/locale/locale_test.lua` and `tests/locale/gate_test.lua`.
- `Wuber/Core/Base.lua` (`Core.Base`): addon constants, rulesets (`W.FOUNDER_RULESET`), seed drivers (`W.SEEDS`), pioneers (`W.PIONEERS`), secret-value guards (`W.Plain`/`Str`/`Num`), and `W.InitDB`/`W.Char`/`W.Advanced`.
- `Wuber/Core/Stats.lua` (`Core.Stats`): trip history, lifetime totals (`W.Stats`), rider tiers (`W.TIERS`), ranks (`W.RANKS`), and milestones (`W.MILESTONES`).
- `Wuber/Core/Runtime.lua` (`Core.Runtime`): logging (`W.Print`/`Error`/`Safe`/`Debug`), timers (`W.After`/`Every`), event bus (`W.On`/`Listen`/`Fire`/`OnLogin`), name/money/text helpers, sounds, combat/group checks, and blocked-action guard.
- `Wuber/Core/Log.lua` (`Core.Log`): (3.0.0) the one log behind "Bug report": `W.Log(ev, why, who, value)` where Wuber does something or decides not to, `W.LogState` for what is asked at every look. Fixed words only; saved in `W.db.log`, each character its own part.
- `Wuber/Core/PioneerList.lua` (`Core.PioneerList`): (3.0.0) the Pioneer Drivers with their numbers (`W.PIONEER_LIST`, `W.PIONEER_LEFT`), one text for each realm type; `Core.Base` searches it, no table is built. Written by `tools/pioneer-list.py` at a release.
- `Wuber/Core/Proof.lua` (`Core.Proof`): checks a VIG proof, the maintainer's signature over a serial number, a world (its ruleset) and a character's name (`W.ProofCheck(text, name)`: the serial number or false, never an error; false while `W.RulesetKnown()` is nil). Proofs are made by `tools/vig-issue.py`; tests use the test key (`tests/lib/vig_proofs.lua`).
- `Wuber/Core/Perf.lua` (`Core.Perf`): off-by-default handler-timing probe (`/wuber perf on|off|report`) using `debugprofilestop`, auto-off after 10 minutes.
- `Wuber/Core/Words.lua` (`Core.Words`): editable blocked-word and place-nickname data (`W.Words`, `W.SPAM_WORDS`).
- `Wuber/Core/Places.lua` (`Core.Places`): `W.PLACES` table, place search/matching (2.7.0: every flight master's town, faction tags, `W.PlaceUsable`, the wire form `W.PlaceWire` for older copies; 2.7.6: `W.PlaceAt` finds those towns by `p.at`, their spot on the zone map), anti-spam checks (`W.SpamReason`, `W.SentenceSpam`), world positions, and travel time saved (`W.TravelSaved`).
- `Wuber/Core/Flights.lua` (`Core.Flights`): flight cost and duration lookups (`W.FlightCost`, `W.FlightTime`, `W.TAXI`) and learned-price store.
- `Wuber/Core/FlightPaths.lua` (`Core.FlightPaths`): generated flight route polylines (`W.TAXI_PATHS`, texts; `W.TaxiPath` gives one as numbers) and continent bounds (`W.TAXI_BOUNDS`) for the world map.
- `Wuber/Core/FlightTimes.lua` (`Core.FlightTimes`): records real flight times (`TakeTaxiNode`), calibrates spline estimates (`W.FlightRoute`, `W.OnTaxi`, `W.FlightLeft`), and fits flight-map coordinates.
- `Wuber/Core/FlightKnown.lua` (`Core.FlightKnown`): which flight paths each character has, read from an open flight map and from landings (`W.FlightKnown.MapOpened`, `Landed`, `Is`, `Gaps`; `W.FLIGHTMAP_ON`). Reads only, nothing is sent.
- `Wuber/Core/Wrapped.lua` (`Core.Wrapped`): pure monthly recap calculations for Azeroth Wrapped (`Core.Wrapped.Month`/`Range`/`MonthName`/`Key`).

## `Wuber/Net/`

Peer-to-peer addon messaging, discovery beacons, ride state protocol, community channels, bounties, and shared flight prices. Read `Wuber/Net/Transport.lua`, `Wuber/Net/Discovery.lua`, and `Wuber/Net/Rides.lua` first. Covered by `tests/net/` (including `tests/net/portal_test.lua` and `tests/net/bounty_test.lua`). Easy to get wrong: addon messages are capped at 250 bytes and throttled, so always send through `Wuber/Net/Transport.lua`'s outbox rather than `C_ChatInfo.SendAddonMessage` directly, and never call `SendChatMessage` from addon code.

- `Wuber/Net/Base.lua` (`Net.Base`): net constants (`NETK`, `W.STAGES`, `W.BADGES`), wire codec (`W.Encode`/`Decode`), hidden channel management, and whisper-fallback state (`W.fallback`).
- `Wuber/Net/Channels.lua` (`Net.Channels`): the hidden channel's name walk, one per (ruleset, faction) world (WuberNet first, then the faction's own names; no saved place: the lowest usable name at each start, then wherever her own echo puts her; no driver moves on another's word; a control that steps on by itself past names that fail her; a look down every 30 minutes that heals a split; a name is dead only on the game's own refusal notice at the last look and only while CHK.DEAD_ON is set, and is never joined again; a password, ban, kick, mute, refused join or a silent name only skips it, in memory, for 30 minutes, then 2 h, then 8 h), the 24 h pause (three strikes, names that were alive for this client, in 24 h: whispers only for a day, then channels resume by themselves), the open driver's test of her name (only she writes dead names) and the channel's own send budget (`W.ChannelStatus`).
- `Wuber/Net/ChannelSlots.lua` (`Net.ChannelSlots`): the channel slots per world (an open driver holds LIVE, where only open drivers send D and X, and NEXT; a rider holds the name her drivers name; only while in use and 2 minutes after; free slots only), voices (open drivers listed first-hand, one a driver; they only tell riders where to listen: a tie goes to the freshest voice, a silent name sets older voices aside, and a name that gives a rider nothing while drivers are known elsewhere is left for 30 minutes), a rider's 3-minute bridge, since 2.9.20 never WuberNet (`W.CHANNEL_OLD_ON`, off) but for one question of a rider the first name does not let in (`W.CHANNEL_OLD_ASK`, `Mod.oldVisit`), the table header's place flag (`W.ChannelPlaceFlag`), the netreport counters (`W.ChannelWalkLine`) and the test addon's channel log (`W.ChannelSlots`, `W.ChannelLog`).
- `Wuber/Net/ChannelScale.lua` (`Net.ChannelScale`): a driver's D on LIVE from name 2 on ("still here" every 5 minutes, the governor from 20 messages a minute heard, her own 8-9 minute floor under 24 a minute, a lone change within 15 s under 28), D field 27 (the place she speaks on) and a channel row's 11-minute life (150 s once this client left that name); on WuberNet a driver speaks as 2.6.4 did. 2.9.11, both names: while somebody lives on the second name a driver holds, the D goes there too (a copy: `Mod.second`, `Net.Channels.isCopy`), and D field 35 passes on the drivers heard on one name only (`Mod.passField`, `Mod.passRead`; a rider takes them in `Net.RingTurn.passed`: added below the others or asked, never changed).
- `Wuber/Net/ChannelSpread.lua` (`Net.ChannelSpread`): the stops (2.9.9), 1,600 more channel names a day in three rings beside the walk, for clients the first names do not work for or bring nobody to: an open driver waits on three (six when the first names fail her too), a rider looks at one after another, asks once and leaves; one driver met there brings the list by whisper. Keeps four of the game's channel places free and does nothing in a fight, an instance or after a loading screen.
- `Wuber/Net/FindLog.lua` (`Net.FindLog`): local ring of the last 500 driver-discovery events (`W.FindLog`, saved in `W.db.findLog`, never sent anywhere) and `/wuber findlog` summary. (3.0.0) Also the record of each channel name of the walk, two lines a name in `/wuber netreport` (`W.FindLog.NameLines`): whether our own messages came back since the last join, how many people were heard there, the game's notices, and the last five silences (`W.db.silences`). Numbers only, never a player's name.
- `Wuber/Net/Update.lua` (`Net.Update`): learns newer addon versions from incoming traffic and says so in one line in the player's own chat window, once a session and at most once a day per account. Also the one Christmas line a year in the player's own chat window.
- `Wuber/Net/Counts.lua` (`Net.Counts`): how much of another player's summon count or Eats title rank is shown (`W.CountBelieved`): never more than an honest player can have reached since this client last heard them; saved in `W.db.countsHeard`, 300 players at most.
- `Wuber/Net/Community.lua` (`Net.Community`): WoW Community second-transport discovery (`W.CommunityAvailable`, `W.CommunityCheck`); it shows and says nothing.
- `Wuber/Net/Transport.lua` (`Net.Transport`): single outgoing message queue with token bucket/priorities (`W.SendChannel`, `W.SendTo`, `W.FlushQueue`) and group/invite/summon actions.
- `Wuber/Net/Beacons.lua` (`Net.Beacons`): driver beacons (`D`/`X`/`Q`) both ways: rider-side driver list (`W.DriversSorted`, `W.Ping`) and driver-side broadcasting (`W.SendBeacon`, `W.SetDriving`).
- `Wuber/Net/DriverList.lua` (`Net.DriverList`): the data side of the rider's driver list: the driver's note (D field 23), the price and ready-now sorts, the free-only filter, the 48-hour per-place counts and the drivers gathered by place (`W.DriverList`, `PlaceGroups`).
- `Wuber/Net/Requests.lua` (`Net.Requests`): driver-side ride protocol (`W.AcceptRequest`, `W.DeclineRequest`, `W.SendStage`, `W.SendGift`, `W.SendQueue`), the rider's "no summon here" (kind V) and `/reload` restoration.
- `Wuber/Net/Rides.lua` (`Net.Rides`): rider-side ride lifecycle (`W.RequestRide`, `W.CancelRide`, `W.EndRide`, `W.Rate`), auto-accept, arrival, and trade-window payment tracking (`W.PayFare`, `W.FareLeft`).
- `Wuber/Net/Favourites.lua` (`Net.Favourites`): favourites, watched destinations, hidden drivers, "your usual" (`W.Usual`), and online/watch toasts.
- `Wuber/Net/Discovery.lua` (`Net.Discovery`): whisper rounds, gossip mesh (`K`), known drivers, contacts, founders' directory, and driver announces (`W.WhisperRound`, `W.KnownDrivers`).
- `Wuber/Net/Vig.lua` (`Net.Vig`): other players' VIG marks: carries the proofs (kind `VG`), asks for a missing one, checks it out of combat (`W.VigProven`), and a claim without a good proof is no gold and nothing else (3.0.1). `fit` (2.9.9): a driver whose own messages do not fit the version they name, or name none, is left out of the lists until one fits (`W.VigHides`, asked by `W.IsHidden`); in doubt they are listed.
- `Wuber/Net/HelperChannels.lua` (`Net.HelperChannels`): the channel name the Wuber Helper's file gives for this character's world (`W.HelperChannelHint`): read only, one voice for where the channel walk starts.
- `Wuber/Net/Outreach.lua` (`Net.Outreach`): public chat `[Wuber]` adverts (`W.AdvertPlan`, `W.HeardChatLine`) and network status lines (`W.NetStatus`).
- `Wuber/Net/Heard.lua` (`Net.Heard`): sellers heard in public chat for the "Heard in chat" block (`W.Heard`): a short-lived list in memory, never drivers, nothing sent (the list itself is never saved); the one-click whisper's words. Also "Say thanks": whether a whispered seller's summon worked, and the thank you the player sends with their own Enter (only who was thanked or answered is saved, `W.db.sellersThanked`).
- `Wuber/Net/Flights.lua` (`Net.Flights`): shared flight prices between Wuber users (`W.FlyNet`, `W.AskFlight`, `F~` messages).
- `Wuber/Net/Inbox.lua` (`Net.Inbox`): incoming `CHAT_MSG_ADDON`/`CHAT_MSG_WHISPER` dispatchers, channel/club events, and the 1 s `W.NetTick`.
- `Wuber/Net/Rings.lua` (`Net.Rings`): Leylines, first-hand rings (behind `W.RINGS_ON`): an open driver's ring of up to 64 drivers she hears herself (her place once 64 or more are known), its upkeep checks and pushes, a ring member's own row life for `W.ExpireDrivers` (`Mod.ttl`), and the one-line hook rule.
- `Wuber/Net/RingBudget.lua` (`Net.RingBudget`): Leylines: the driver's whisper budget (30 a minute, one slot a minute kept for a plain answer), fair turns between ring and list work, and the first free minute after opening.
- `Wuber/Net/RingGuard.lua` (`Net.RingGuard`): Leylines: per-sender limits on what is received (whispers and lists a minute; a list is an M or a packed Z) and the ignore list for the session.
- `Wuber/Net/RingRider.lua` (`Net.RingRider`): Leylines, the rider's side: the back-off and first-contact order of whisper rounds, one list home (renewals, lapse and resync), the second opinion and the rider's own checks, the life of rows told by somebody (told, sole), and the "Where to?" plain questions.
- `Wuber/Net/RingTurn.lua` (`Net.RingTurn`): Leylines, the rider's side, section C (2.6.5): asking in turn (one table question to one open driver at a time, the opening, failover) and the told rows under its rules. Its constants are in Net.RingRider's K.
- `Wuber/Net/RingList.lua` (`Net.RingList`): Leylines lists (behind `W.RINGS_LISTS_ON`): the list message M and Q fields 4-6, the lighthouse (subscriptions, first answers, change pushes, second opinions, ring members' checks) and pulled rows. From 2.6.5 also the packed list, message kind Z: the rows of an M in fewer bytes, up to 12 a whisper instead of 6 (a place of the place list goes as a two-character code), sent only to an asker whose list question carries her version (Q field 7, 2.6.5 or newer); everyone else gets M, byte for byte as in 2.6.4. Its wire format (row layout, limits, the version gate, the table header's channel place) is in "Net.RingList: the packed list" below. From 2.6.5 also the code list, message kind I: a driver the rider already holds from her lighthouse goes as the two-character code of the row she holds plus what changed (3 to 11 bytes instead of the name), new drivers by name once, as many drivers a whisper as fit in 250 bytes; sent only to a rider whose list question carries field 8 (her token and the number of the last I she read) after her version. Both sides keep a table of what the lighthouse's I messages said; the numbers prove the rider read every one in order, and anything else ends her token and brings the rows in full (`Net.RingRider` K.SYNC_RENEW), so a code is never read as another driver. A driver who closes stays in both tables, so her return goes by code too; a table holds at most K.TAB_MAX drivers. Once such a rider has been subscribed K.HOLD_AFTER seconds, changes and closings wait up to K.PUSH_HOLD seconds to share one whisper; a newly open driver does not wait (K.NEW_HOLD) and takes the waiting changes with her. The header has the rules and the proof sketch; `tests/net/rings_265_codes_test.lua` the cases.
- `Wuber/Net/RingTrust.lua` (`Net.RingTrust`): Leylines trust: suspicions and checks of told rows, strikes and the distrusted list, the second-opinion verdict and marked homes, malformed-list counting (lists off for the session on a faulty version).
- `Wuber/Net/Portal.lua` (`Net.Portal`): live portal tracker wire (`W.SendRitual`), two-word passphrase (`W.Passphrase`), and founder gold-portal check (`W.FounderSummon`).
- `Wuber/Net/Bounty.lua` (`Net.Bounty`): want-to-go bounties (`W.Bounty.Pin`/`Cancel`/`Mine`/`Demand`/`Place`, `W.bounties`), whether a place is the one you want (`IsFor`) and whether its end was told (`TellServed`).
- `Wuber/Net/Provider.lua` (`Net.Provider`): public `WuberAPI` for external driver addons (`WuberAPI.SetDriver`, `Accept`, `Decline`, `Beacon`, `Drivers`, `Queue`).
- `Wuber/Net/Notes.lua` (`Net.Notes`): the player's own private notes on other players (`W.Notes.Get`, `AddFact`, `SetText`, `Remove`, `All`, `Clear`) and the facts written from the rider's own rides; saved in `W.db.notes`, never sent.
- `Wuber/Net/GroupFinder.lua` (`Net.GroupFinder`): optional Group Finder integration (`W.GroupFinder`) for rider searches and driver listing status.
- `Wuber/Net/Clickers.lua` (`Net.Clickers`): "Find clickers" and "I can click" (`W.Clickers`): a short-crewed driver's ask and a player's word that they can click (kind `H`, as 2.5 to 2.9 speak it), who was heard, offers to click; never a driver; one build switch turns it off. Covered by `tests/v3_find_clickers/net_test.lua`.
- `Wuber/Net/GroupRoute.lua` (`Net.GroupRoute`): the guild and group route for drivers: now and then one hidden `Q` or `K` on GUILD, and on RAID or PARTY when strangers are in the group, sent through the one outbox (`W.SendRoute`); hearing is in `Net.Inbox`.
- `Wuber/Net/BusyZones.lua` (`Net.BusyZones`): the busy-zone hint for drivers (`W.BusyZones`): the riders heard asking for a driver in the last 10 minutes, each counted once, grouped by zone; read by the Drive page's busy line.
- `Wuber/Net/ForYou.lua` (`Net.ForYou`): local-only "For you" ride suggestions (`W.ForYou`): Hearthstone cooldown bind city and quest counts per zone; never sends anything and never stores quest titles.
- `Wuber/Net/Heading.lua` (`Net.Heading`): local-only "Next stop" heading layer (`W.Heading`): reader precedence, safety rules, short-hop filtering, and change throttling for destination readers; never sends or stores anything.
- `Wuber/Net/Slots.lua` (`Net.Slots`): free chat channel slots (`W.FreeChannelSlots`) and the one-time chat tip when fewer than 3 are free; reads the game's channel list only.
- `Wuber/Net/Explore.lua` (`Net.Explore`): which open drivers can take a rider to a flight master they don't have yet (reads only); shown by `UI.Rider.FlightMap`.
- `Wuber/Net/Call.lua` (`Net.Call`): the driver's half of the call (3.0.0), a question that names the place a rider wants: who can take them there works out alone whether it is their turn and answers by whisper with the ordinary D; calls marked for it are passed on to three drivers. Sends nothing while nobody calls. Its caller is for test builds only and off (`W.CALL_TEST`). The wire form is in its head.

## `Wuber/Theme/`

Visual tokens, fonts, animation helpers, and reusable widgets (pills, toggles, sliders, sheets, and edit boxes). Read `Wuber/Theme/Tokens.lua`, `Wuber/Theme/Widgets.lua`, and `Wuber/Theme/Anim.lua` first. Covered by `tests/theme/` (including `tests/theme/tokens_test.lua` and `tests/theme/widgets_test.lua`). Easy to get wrong: never `Scale`-animate a frame that holds text (use alpha, translation, or non-text container sizing instead).

- `Wuber/Theme/Tokens.lua` (`Theme.Tokens`): media paths, fonts, sizes, palette (`T.C`, `T.Hex`, `T.RGB`), text helpers (`T.SetFont`, `T.Fit`, `T.MeasureText`, `T.Text`), textures, and `T.Card`. Holds `T.ART`, the table of the pictures in `Wuber/Media/v3/` (written by `tools/art/make_v3_art.py --lua`, never by hand), and `T.HasArt()`, the only question that says whether they may be drawn with.
- `Wuber/Theme/Pictures.lua` (`Theme.Pictures`): one line, `T.PICTURES = 3`, the mark that the pictures of version 3 came with this start of the game. After an update and a `/reload` this file is missing, `T.HasArt()` answers false and the older pictures are drawn. No other file may need it.
- `Wuber/Theme/Skins/Registry.lua` (`Theme.Skins.Registry`): Living Skins registry (`T.Skins`), colourblind-safe overrides (`W.db.colorblind`), and motion/particle style hints integrated with `T.THEMES` without changing `T.THEME_ORDER`.
- `Wuber/Theme/Skins/ArcanePlasma.lua` (`Theme.Skins.ArcanePlasma`): Arcane Plasma living skin (`arcane_plasma`, motes).
- `Wuber/Theme/Skins/FelFire.lua` (`Theme.Skins.FelFire`): Fel Fire living skin (`fel_fire`, embers).
- `Wuber/Theme/Skins/LiquidGold.lua` (`Theme.Skins.LiquidGold`): Liquid Gold living skin (`liquid_gold`, coins).
- `Wuber/Theme/Skins/Molten.lua` (`Theme.Skins.Molten`): Molten living skin (`molten`, embers).
- `Wuber/Theme/Skins/Frost.lua` (`Theme.Skins.Frost`): Frost living skin (`frost`, snow).
- `Wuber/Theme/Skins/Shadow.lua` (`Theme.Skins.Shadow`): Shadow living skin (`shadow`, wisps).
- `Wuber/Theme/Skins/DaylightDeluxe.lua` (`Theme.Skins.DaylightDeluxe`): Daylight Deluxe living skin (`daylight_deluxe`, light paper theme with dust).
- `Wuber/Theme/Skins/MidnightNeon.lua` (`Theme.Skins.MidnightNeon`): Midnight Neon living skin (`midnight_neon`, neon sparks).
- `Wuber/Theme/Skins/ColorblindSafe.lua` (`Theme.Skins.ColorblindSafe`): Colourblind-Safe living skin (`colorblind_safe`, high-contrast blue/gold shapes).
- `Wuber/Theme/Anim.lua` (`Theme.Anim`): `T.Animate` (`A.*`) fades, moves, slides, pops, pulses, spinners, `T.Tween`, `T.Glide`, Reduce Motion, and page push/pop (`A.Push`, `A.PopPage`).
- `Wuber/Theme/Widgets.lua` (`Theme.Widgets`): pills (`T.Pill`, `T.MainButton`), chips, badges, round buttons, tooltips (`T.Tip`), toggles, sliders, segmented controls, bars, glows, crowns, and tier colours.
- `Wuber/Theme/Forms.lua` (`Theme.Forms`): driver-screen and list building blocks (`T.Line`, `T.Field`, `T.EdgeFade`, `T.Scroll`, `T.Sheet`, `T.SheetCard`, `T.Para`, `T.AlertCard`, `T.WholeOnHover`, `T.RowGroup`, `T.RowHeading`).
- `Wuber/Theme/Flow.lua` (`Theme.Flow`): rows that flow (text fit): parts placed from each other's edges, a second line or a shared width when a row is too narrow (`T.Flow`, `T.FlowPlan`, `T.FlowShare`, `T.FlowSpread`, `T.FlowNeed`).
- `Wuber/Theme/Stack.lua` (`Theme.Stack`): titles laid out by their real heights: `T.TextHeight` (a label's drawn lines), `T.LineExtra` (how much taller than one line it is), and `T.Stack` (a column hung from a parent's top or a picture's bottom edge, with `Stack:Add`, `Stack:Layout`, `Stack:Bottom`).

## `Wuber/FX/`

Visual effects, driver crowns and badges, the pioneer emblem, nameplate overlays, and world-space effects. Read `Wuber/FX/Effects.lua`, `Wuber/FX/Nameplates.lua`, and `Wuber/FX/Emblem.lua` first. Covered by `tests/fx/` (including `tests/fx/emblem_test.lua` and `tests/fx/badge_test.lua`). Easy to get wrong: reading a nameplate's size, scale, or position from addon code (or touching a forbidden nameplate) is a client violation.

- `Wuber/FX/Effects.lua` (`FX.Effects`): effects engine (`W.FX`): flipbooks, crowns/badges (`FX.Crown`, `FX.Badge`), screen effects (`FX.Play`, `FX.Fullscreen`), and `FX.Goldify`.
- `Wuber/FX/Moments.lua` (`FX.Moments`): triggers screen moments and bursts on ride, payment, rating, and founder ritual events (`FX.OnRide`, `FX.OnPaid`, `FX.OnRating`).
- `Wuber/FX/Living/Motion.lua` (`FX.Living.Motion`): living motion effects (`W.FX.Motion`): liquid bottom-up button fills, breathing/sweeping CTA glow, portal swirl, spring slides, count-ups, coin/spark bursts, gold shimmer, and ready-flash. Stops when hidden, in combat, or with Reduce Motion on.
- `Wuber/FX/Living/Particles.lua` (`FX.Living.Particles`): pooled, zero-GC skin-matched particle layer (`W.FX.Particles`) with Off/Low/Medium/High intensity; stops when off, Reduce Motion, hidden, or in combat.
- `Wuber/FX/Nameplates.lua` (`FX.Nameplates`): overhead crowns and badges on nameplates (`W.Plates`) and mouse-over tooltip lines.
- `Wuber/FX/Emblem.lua` (`FX.Emblem`): floating Pioneer emblem over listed Pioneers' nameplates (`W.Emblem`, `W.EmblemHeard`, `W.EmblemFlag`).

## `Wuber/Drive/`

Driver engine: service state, customer queue, raid summons, trade payment detection, crew coordination, and big-button macro planning. Read `Wuber/Drive/Plan.lua`, `Wuber/Drive/Button.lua`, and `Wuber/Drive/Trade.lua` first. Covered by `tests/drive/` (including `tests/drive/plan_test.lua`, `tests/drive/button_test.lua`, and `tests/drive/queue_test.lua`). Easy to get wrong: `Wuber/Drive/Button.lua` manages a secure button—never show, hide, move, or call `SetAttribute` on it in combat, and never put gold into a trade from addon code (`C_TradeInfo.SetTradeMoney` is forbidden).

- `Wuber/Drive/Core.lua` (`Drive.Core`): driver engine core (`W.Drive` / `DR.*`), constants, option defaults (`DR.Opt`), crew/runner/captain state, and public-warning helpers.
- `Wuber/Drive/Places.lua` (`Drive.Places`): driver place names, `WTB summon` public chat parsing (`DR.PublicWant`, `DR.AskedPlaces`), stations (`DR.Stations`), and arrival checks (`DR.ArrivedAt`).
- `Wuber/Drive/Careful.lua` (`Drive.Careful`): strict auto-invite gate (`DR.Careful`) and "oops, wrong invite" learning (`DR.CanOops`, `DR.Oops`, `DR.OopsLog`).
- `Wuber/Drive/AutoReply.lua` (`Drive.AutoReply`): auto-reply whispers for clear public summon requests (`DR.TryReply`, `DR.CanReply`, `DR.ReplyText`), whose turn it is and who stands in during a ride (`DR.ReplyTurn`).
- `Wuber/Drive/Team.lua` (`Drive.Team`): crew coordination over `WUBERT` (`DR.OfferCrew`, `DR.AnswerOffer`, `DR.LeaveCrew`, `DR.SyncNow`, `DR.KeepOwnConfig`/`RestoreOwnConfig`).
- `Wuber/Drive/Queue.lua` (`Drive.Queue`): rider queue and state machine (`DR.customers`, `DR.Create`, `DR.SetState`, `DR.Sorted`, `DR.Lead`, `DR.Request`, `DR.Invite`, `DR.MarkPaid`).
- `Wuber/Drive/Leads.lua` (`Drive.Leads`): lead whisper-back notes, reason codes, and relayed public-request reply (`DR.REPLY_CODES`, `DR.ReplyNote`, `DR.ReplyStatus`, `DR.ReplyTip`, `DR.RelayReply`).
- `Wuber/Drive/Chat.lua` (`Drive.Chat`): outgoing driver message templates, placeholders, and paced chat queue (`DR.TEMPLATES`, `DR.Template`, `DR.PumpChat`).
- `Wuber/Drive/Trade.lua` (`Drive.Trade`): trade-window payment detection (`DR.TradeUpdate`, `DR.TradeDone`, `DR.PumpTrade`).
- `Wuber/Drive/Service.lua` (`Drive.Service`): open/pause state, price, destination, service name, caster/summoners, soul shards, advert scheduling (`DR.SetOpen`, `DR.SetPrice`, `DR.SetDest`), (3.0.0) who in the group could click but is not in the crew (`DR.CrewGuests`), and which Wuber rides were just paid by trade (`DR.recentPaid`).
- `Wuber/Drive/LineTest.lua` (`Drive.LineTest`): the dry run behind the Settings box "What would this line do?"; `DR.WouldDo(text, source)` says what Auto mode would do with one chat line and why, and sends and saves nothing.
- `Wuber/Drive/Ready.lua` (`Drive.Ready`): blocklist (`DR.Blacklist`, `DR.Unblacklist`), readiness checks (`DR.Readiness`), and the 1 s `DR.Tick`.
- `Wuber/Drive/Raid.lua` (`Drive.Raid`): raid summons engine: raid queue, claims, summoner picks, and sync (`DR.RaidQueue`, `DR.RaidTick`, `DR.RaidPick`, `DR.RaidSync`).
- `Wuber/Drive/Log.lua` (`Drive.Log`): earnings log, stats, 24 h / 7x24 heatmap data (`DR.BestHours`, `DR.Heatmap`), shift summaries, and summon average (`DR.SummonAvg`).
- `Wuber/Drive/Cast.lua` (`Drive.Cast`): big-button helpers, ritual watcher (`DR.CastWatch`), incoming-summon guard (`DR.SummonSeen`, `DR.SummonPending`), and `DR.NextSummon`.
- `Wuber/Drive/Plan.lua` (`Drive.Plan`): decides what the big button's next click does (`DR.Plan`).
- `Wuber/Drive/AutoLines.lua` (`Drive.AutoLines`): automatic whisper lines (greeting, pay reminder, "You're next": `DR.LineOn`, `DR.TryLine`, `DR.PumpLines`; the driver's gift: `DR.TellGift`).
- `Wuber/Drive/Button.lua` (`Drive.Button`): secure `WuberDriveButton` (`DR.BuildButton`, `B.Place`, `B.Dock`, `DR.ApplyBinding`, `DR.Skip`).
- `Wuber/Drive/Net.lua` (`Drive.Net`): driver engine-to-network bridge (`DR.NetDriver`, `DR.NetBeacon`, `DR.NetAttach`, `DR.PassWire`).
- `Wuber/Drive/Bell.lua` (`Drive.Bell`): alert character / bell notifications (`DR.Ring`, `DR.BellAlert`, `DR.BellSet`).
- `Wuber/Drive/Danger.lua` (`Drive.Danger`): hot-drop PvP danger tracking at the summon spot (`DR.DangerLevel`, `DR.DangerPlate`, `DR.DangerCombat`).
- `Wuber/Drive/Kitchen.lua` (`Drive.Kitchen`): driver-side live portal tracker (`DR.KitchenSend`, `DR.RiderVersionOk`) forwarding `DRIVE_RITUAL` phases via `W.SendRitual`.
- `Wuber/Drive/Cut.lua` (`Drive.Cut`): clicker cut ledger (`DR.Cut`, `DR.CutSplit`, `DR.CutText`, `DR.CutLog`) for crew shift splits.
- `Wuber/Drive/Rank.lua` (`Drive.Rank`): driver rank count from verified rider-reported summons (`DR.RankCount`, `DR.RankInfo`), saved with a small check sum.
- `Wuber/Drive/Glow.lua` (`Drive.Glow`, 2.9.0): GLOW UP, riders' tips light up their driver: counts the runner window's tipped rides from `DRIVE_PAID`, keeps the bars (they never fade below SUPERNOVA) and the SUPERNOVA road clock in `W.Char().glow`, fires `DRIVE_GLOW` (`DR.GlowInfo`, `DR.GlowWire`, `DR.GlowTick`, `DR.GlowTierNow`, `DR.GlowName`, `DR.GlowNext`, `DR.GlowProgress`). No UI. Beacon field 30 is built in `Net/Beacons.lua` (`W.GlowTier`, `W.GlowOf`).
- `Wuber/Drive/Book.lua` (`Drive.Book`): driver customer book (`DR.BookEntry`, `DR.SetNote`, `DR.SetGifted`, `DR.CanGift`, `DR.GiftRide`, `DR.CustomerFacts`) with crew-window sync.
- `Wuber/Drive/Mail.lua` (`Drive.Mail`): after-the-ride mail instructions and inbox header scan (`DR.MailLine`, `DR.MailScan`, `DR.MailNote`).
- `Wuber/Drive/Trust.lua` (`Drive.Trust`): the driver's joined view of the player's notes on a rider (empty module so far; a later step fills it).
- `Wuber/Drive/ScrollHop.lua` (`Drive.ScrollHop`): Scroll of Liminal Passage (item 213548, spell 434752) anti-abuse protection for Warlock summon drivers, on by default (`DR.OnPartySpellcast`, `DR.OnArrivalWithoutSummon`, `DR.Unblock`, `DR.ScrollHopTick`).
- `Wuber/Drive/Commands.lua` (`Drive.Commands`): `/wuber drive` subcommands (`DR.COMMANDS`, `DR.Command`).

## `Wuber/UI/`

Top-level app shell, handset frame, fold/unfold layout, toasts, secure rider buttons, flight-map offers, and slash commands. Read `Wuber/UI/Window.lua`, `Wuber/UI/Phone.lua`, and `Wuber/UI/Secure.lua` first. Covered by `tests/ui/` (including `tests/ui/window_test.lua`, `tests/ui/phone_test.lua`, and `tests/ui/fold_test.lua`). Easy to get wrong: secure buttons in `Wuber/UI/Secure.lua` can only be created at `PLAYER_LOGIN` and cannot be changed in combat; player-facing wording must not be changed without maintainer approval.

- `Wuber/UI/Kit.lua` (`UI.Kit`): shared rider UI state (`UI.state`), window constants (`UI.PHONE`), driver/ride view adapters (`UI.Drivers`, `UI.Ride`), `UI.MayOpen` with `UI.Gate`, where a card outside the window stands (`UI.Float`, `UI.PlaceCardTop`), what a click does (`UI.Act`), blocks one file puts on another's page (`UI.Block`), and what the rider is looking at (`UI.HomeView`, `UI.RiderPlaces`).
- `Wuber/UI/Toasts.lua` (`UI.Toasts`): toast queue (`UI.Toast`, `UI.UndoToast`) and HUD/chat avoidance helpers (`UI.ClearOfChat`, `UI.ClearOfHud`).
- `Wuber/UI/Secure.lua` (`UI.Secure`): secure Request/Cancel macro buttons, advert/go overlays, and `WuberShareButton` (`UI.SyncSecure`).
- `Wuber/UI/Window.lua` (`UI.Window`): app window, scale, tabs (`UI.AddTab`, `UI.SelectTab`), screen routing, header layout (`UI.HeadPush`, `UI.HeadControl`), and `UI.Toggle`/`Show`/`Refresh`.
- `Wuber/UI/Moments.lua` (`UI.Moments`): what the player earned (a milestone, a level, a title), said in one small line at the top of the open window, one at a time (`UI.Celebrate`, `UI.ShowNextPop`), and the rank card (`UI.RankCard`).
- `Wuber/UI/Gift.lua` (`UI.Gift`): the rider's surprise when the driver gives the ride away (three takes, `Mod.TAKE` picks one; a small one while the window is shut), when it may play, and what the ride saved (`Mod.Saved`). Its pictures: `python tools/make_gift_media.py`.
- `Wuber/UI/Coach.lua` (`UI.Coach`): first-open coach marks (`UI.COACH`, `UI.CoachStep`, `UI.ReplayCoach`, `UI.EndCoach`).
- `Wuber/UI/QuickSetup.lua` (`UI.QuickSetup`): "Choose your look" in a few short steps (`UI.QuickSetup`): the look, the theme, a living skin, and how much moves.
- `Wuber/UI/TipTexts.lua` (`UI.TipTexts`): the tips' texts and their "Show me" screen/target definitions (`TipTextsMod.list`, `Show`, `Target`).
- `Wuber/UI/Phone.lua` (`UI.Phone`): splash screen, handset bezel, status bar (`UI.SignalBars`, `UI.UpdateStatusBar`), and the top live-ride pill.
- `Wuber/UI/Fold.lua` (`UI.Fold`): two-pane 720-wide fold/unfold controller (`UI.Fold.Register`, `Page`, `Toggle`, `Apply`, `IsUnfolded`).
- `Wuber/UI/Share.lua` (`UI.Share`): share pill registration and macro/state sync (`UI.Share.Register`, `Target`, `Sync`) for `WuberShareButton`.
- `Wuber/UI/Minimap.lua` (`UI.Minimap`): minimap button placement, flash, and pause indicator (`UI.MayPause`, `UI.FlashMinimap`, `UI.RefreshMinimap`).
- `Wuber/UI/Bird.lua` (`UI.Bird`): "Skip the bird" card beside the flight map (`Mod.Pick`, `Show`, `Hide`, `Why`). (3.0.0) The cards "Skip the boat" and "Next stop" are gone. The realm question keeps its names here; its code is in `UI.InFlight`.
- `Wuber/UI/FlightPins.lua` (`UI.FlightPins`): summon price tags and markers on the flight master's map (`Mod.Refresh`, `Hide`, `Pins`, `Why`).
- `Wuber/UI/InFlight.lua` (`UI.InFlight`): Wuber Helper's web address to copy (`UI.ShowHelperCopy`), and the row on Ride home that asks for the server's type (the block home/realm). (3.0.0) No card of this file comes by itself any more.
- `Wuber/UI/Tips.lua` (`UI.Tips`): one tip on a card beside the window, `WuberTipCard`, only when the player asks for it (`Mod.ShowNow`, `Mod.ShowAgain`, `Mod.Next`, `Mod.Spot`).
- `Wuber/UI/Weekly.lua` (`UI.Weekly`): "Show my week" on the Trips tab: the card with this week so far (`Mod.Show`, `Mod.Lines`, `Mod.Note`). (3.0.0) It no longer comes by itself.
- `Wuber/UI/Bug.lua` (`UI.Bug`): "Bug report", the first row of Settings: one sheet with the text of `UI.BugText` ready to copy (`UI.Bug.Open`, `Close`, `Report`; where it goes: `UI.Bug.PAGE`), and Send feedback (`OpenFeedback`).
- `Wuber/UI/BugText.lua` (`UI.BugText`): (3.0.0) that text, made only when it is opened: verdicts, what is so now, the log, the network's figures. Labels instead of names.
- `Wuber/UI/Commands.lua` (`UI.Commands`): `/wuber` and `/ride` slash commands (`W.SlashCommand`), keybinding labels, `/wuber why`, and `W.SelfTest`.

## `Wuber/UI/Driver/`

Driver console screens, queue rows, sheets, crew wizard, raid view, and earnings/heatmap charts. Read `Wuber/UI/Driver/Build.lua`, `Wuber/UI/Driver/Rows.lua`, and `Wuber/UI/Driver/Sheets.lua` first. Covered by `tests/ui/driver/` (including `tests/ui/driver/build_test.lua`, `tests/ui/driver/rows_test.lua`, and `tests/ui/driver/sheets_test.lua`). Easy to get wrong: layout and text fit are checked across window sizes and scales by `tools/layout-check.lua`, so make frames fit the words rather than shortening text.

- `Wuber/UI/Driver/State.lua` (`UI.Driver.State`): Drive tab kit/state (`D.kit`, `D.FOLD`), online/pause transitions (`D.SetOnline`, `D.SetPaused`), advert overlay hooks, the console's redraw counter and unchanged-write helpers, its status strip, and the mode bar (`D.SetMode`).
- `Wuber/UI/Driver/Rows.lua` (`UI.Driver.Rows`): queue and raid rows (`D.Row`, `D.PaintRow`, `D.Describe`, `D.RowAction`, `D.RowClick`, `D.OpenMenu`).
- `Wuber/UI/Driver/Build.lua` (`UI.Driver.Build`): builds the driver console (`buildConsole`), its fuel gauge (`D.PaintFuel`) and open header (`D.PaintOpenHeader`), middle list, welcome/provider views, and "Your business" links.
- `Wuber/UI/Driver/Draw.lua` (`UI.Driver.Draw`): what stands on the Drive tab under the big button and beside it in the wide window (`Mod.Data`, `Mod.Riders`, `Mod.Acts`, `drawConsole`, `D.SidePane`, `D.DrawConsoleSide`), and the page while another addon drives.
- `Wuber/UI/Driver/Reach.lua` (`UI.Driver.Reach`): the "Can riders see you?" row under the Drive slot (one hook line in `drawConsole`) and its check sheet. `decide` is the pure rule (first match wins: not listed, paused, Group full, busy, rest, channel, echo, realm type, checking, ok); green needs proof (own echo on a faction channel plus another Wuber heard, or a rider asking). Reads the channel facts only, never writes; a Wuber without the file just draws no row.
- `Wuber/UI/Driver/Raid.lua` (`UI.Driver.Raid`): raid-summon console parts, summoners, not-here rows, and unfolded raid side pane (`D.DrawRaidSide`, `D.FOLD.raid`).
- `Wuber/UI/Driver/Console.lua` (`UI.Driver.Console`): Drive tab shell, screen/sheet switching (`D.ShowScreen`, `D.ShowSheet`), big-button dock (`D.SyncDock`), the slot itself with Skip and the controls under it (`D.PillKind`, `D.SkipClick`, `D.GiftClick`), and the scroll warnings with Kick & Block (`D.ScrollKickTarget`).
- `Wuber/UI/Driver/Screens.lua` (`UI.Driver.Screens`): shared builder kit (`D.screens`, `UI.drive`, `Screen`, `Pool`) for the driver's secondary screens.
- `Wuber/UI/Driver/Wizard.lua` (`UI.Driver.Wizard`): (3.0.0) the crew setup, one page with one big button ("Start" takes the friends who stand here along and opens), which is the Drive tab itself while there is no crew, and "Who summons?" (`D.SaveSummoners`, `D.screens.wizard`). Its portal, people and add box are the Crew page's too.
- `Wuber/UI/Driver/Crew.lua` (`UI.Driver.Crew`): the Crew page: clickers still missing, who is in the crew and who could be, the fair split, leaving somebody else's crew (`D.screens.crew`).
- `Wuber/UI/Driver/FindClickers.lua` (`UI.Driver.FindClickers`): the page "Find clickers" behind the button of the Crew page and of the setup: that Wuber is asking, with Stop, and who can click, each with Invite (`D.screens.find`). Covered by `tests/v3_find_clickers/page_test.lua`.
- `Wuber/UI/Driver/ICanClick.lua` (`UI.Driver.ICanClick`): (3.0.0) "I can click": the quiet button on the Drive tab's first page of whoever drives for nobody, and its page: on the list with "Stop", and the drivers who look for clickers, the nearest first (`D.screens.canclick`).
- `Wuber/UI/Driver/Messages.lua` (`UI.Driver.Messages`): Messages editor with live preview, auto-line toggles, and Blocked list (`D.screens.messages`, `D.screens.blocked`).
- `Wuber/UI/Driver/Earnings.lua` (`UI.Driver.Earnings`): Earnings screen, 24 h chart, best hours, 7x24 heatmap (`D.HeatGrid`, `D.BuildHeatmap`), and crew cut (`D.screens.earnings`).
- `Wuber/UI/Driver/Demand.lua` (`UI.Driver.Demand`): rider bounty demand line, "Wanted nearby" card (`D.DemandCard`), and Demand screen (`D.screens.demand`).
- `Wuber/UI/Driver/Sheets.lua` (`UI.Driver.Sheets`): price/place sheet, raid summoner picker, row menu, retire card, and end-of-shift fair-split card (`D.screens.sheet`, `shift`, `menu`).
- `Wuber/UI/Driver/Customers.lua` (`UI.Driver.Customers`): customer book UI, Note sheet, "Get Wuber" / "Gifted" marks, and Customers screen (`D.PaintMarks`, `D.CustomerTip`, `D.CustomerFacts`).
- `Wuber/UI/Driver/Mini.lua` (`UI.Driver.Mini`): crew-offer card (`UI.CrewOffer`), floating mini console (`D.UpdateMini`), and driver toast/alert helpers (`UI.ShowDrive`).
- `Wuber/UI/Driver/Decide.lua` (`UI.Driver.Decide`): "You Drive, You Decide", the drivers' setup: one page, five rows of short answers, the current one lit; a click sets the same setting Settings does, at once (`D.SetupDue`, `D.ShowSetup`, `D.SetupDone`). (3.0.0) It comes only by a click and pauses nobody.
- `Wuber/UI/Clickers.lua` (`UI.Clickers`): what a portal clicker sees and what is counted for them (`UI.ClickerNotes`): their share under the trade that pays it, and the count of portals clicked.
- `Wuber/UI/Overpay.lua` (`UI.Overpay`): far too much gold in a trade (10 times what is due and 5g over, `UI.OVERPAY`): the big card beside the trade window while it is typed, and after the trade a note of 20 seconds and a chat line for the rider and for the driver whose window got it.

## `Wuber/UI/Map/`

World map driver pins, route polylines, and map-based booking helpers. Read `Wuber/UI/Map/Base.lua`, `Wuber/UI/Map/Map.lua`, and `Wuber/UI/Map/Pins.lua` first. Covered by `tests/round15_a.lua` and `tests/layout/`. Easy to get wrong: `C_Map` and `WorldMapFrame` helpers must guard against nil/secret values and clients where `OpenMapAPI` is absent.

- `Wuber/UI/Map/Base.lua` (`UI.Map.Base`): world-map constants, colours, OpenMap/Blizzard map position helpers, and driver list for pins (`W.Map`).
- `Wuber/UI/Map/Pins.lua` (`UI.Map.Pins`): world-map pin widgets, tooltips, pulse, aura ring, crown/badge, and creator sparkle.
- `Wuber/UI/Map/Route.lua` (`UI.Map.Route`): route polylines on the world map and app map panel (`M.RouteOnPanel`, `M.HideRouteOnPanel`).
- `Wuber/UI/Map/Map.lua` (`UI.Map.Map`): pin pool layout, map hover/booking (`M.BookPlace`, `M.ShowDriver`), `M.Open`, `M.Veil`, `M.OnlyPill`, and `M.Refresh`.

## `Wuber/UI/Rider/`

Rider-facing screens: Home, Confirm/Booking, Ride progress, Payment/Tips, Done/Sorry, Trips, and Azeroth Wrapped. Read `Wuber/UI/Rider/Booking.lua`, `Wuber/UI/Rider/Ride.lua`, and `Wuber/UI/Rider/Pay.lua` first. Covered by `tests/ui/rider/` (including `tests/ui/rider/booking_test.lua`, `tests/v3_trips/screen_test.lua`, and `tests/ui/rider/wrapped_test.lua`). Easy to get wrong: only `[Wuber]` drivers appear in the rider's list, and payment UI must never claim one-click payment.

- `Wuber/UI/Rider/HomeMap.lua` (`UI.Rider.HomeMap`): rider map panel, player/driver/"You" pins, `UI.RouteOnMap`, and dock/undock into the unfolded side pane.
- `Wuber/UI/Rider/SeaRoute.lua` (`UI.Rider.SeaRoute`): splits sea-crossing routes and draws "continues by boat / zeppelin" arrows (`SeaRoute.Split`, `Arrow`, `Draw`).
- `Wuber/UI/Rider/WorldMap.lua` (`UI.Rider.WorldMap`): unfolded two-continent world map side pane (`WorldMap.Build`, `Show`, `Refresh`, `Project`).
- `Wuber/UI/Rider/ListBar.lua` (`UI.Rider.ListBar`): Ride home's driver list: the search and the place chips (block `search`), the rows (block `rows`), the thin sort and filter row above them and the lines under them.
- `Wuber/UI/Rider/Cards.lua` (`UI.Rider.Cards`): driver row/card builder, avatar/badge, heart/favourite/hide menu, and search filtering.
- `Wuber/UI/Rider/HeardRows.lua` (`UI.Rider.HeardRows`): the "Heard in chat" block on Home (`UI.HeardBlock`): rows for heard sellers with a Whisper button; never a driver card.
- `Wuber/UI/Rider/ScrollHop.lua` (`UI.Rider.ScrollHop`): the Wuber-to-Wuber Scroll of Liminal Passage ("Scroll Hop") booking card on Home (`Mod.HomeSlot`); shown only behind `W.SCROLL_HOP_ON` for Mages.
- `Wuber/UI/Rider/FlightMap.lua` (`UI.Rider.FlightMap`): Explore: its page (today's Stowaways, then the flight paths this character lacks and who can summon the player there), its row at the bottom of the Ride page and of "Where to?". Reads only, nothing is sent.
- `Wuber/UI/Rider/Home.lua` (`UI.Rider.Home`): Home screen: the page and its scroll, "Your usual", raid card, empty state. The driver list is `UI.Rider.ListBar`'s, "Where to?" and the bounty are `UI.Rider.Confirm`'s.
- `Wuber/UI/Rider/Booking.lua` (`UI.Rider.Booking`): shared booking widgets: Fly-vs-Summon dial (`Booking.Dial`, `Score`, `Verdict`) and route header (`Booking.RouteHeader`), "Leave group", the rider's level chip (`UI.TierChip`) and the bell that watches a place (`UI.IsWatching`, `UI.ToggleWatch`).
- `Wuber/UI/Rider/Confirm.lua` (`UI.Rider.Confirm`): everything that asks for a summon: the Confirm booking screen, "Where to?", the bounty (`UI.PinBounty`, `UI.CancelBounty`), the raid request and the wish pinned after a ride (`Mod.Acts`).
- `Wuber/UI/Rider/Pay.lua` (`UI.Rider.Pay`): tip selector (`UI.TIP_STOPS`, `UI.SetTipPct`, `UI.PayTotal`), `UI.OpenForPay`, and trade-window pay strip (`UI.TradePartnerOK`).
- `Wuber/UI/Rider/Ride.lua` (`UI.Rider.Ride`): Finding screen (the request waits for its answer) and Driver-found / live ride screen (`UI.DoAction`, `UI.FlexText`, `UI.RitualText`) from accepted through paying.
- `Wuber/UI/Rider/Done.lua` (`UI.Rider.Done`): Done and Sorry screens, and unpaid mail instructions.
- `Wuber/UI/Rider/Trips.lua` (`UI.Rider.Trips`): Trips tab (`UI.BuildTrips`, `UI.UpdateTrips`, `UI.TripsHM`): time saved, level, milestones, and history.
- `Wuber/UI/Rider/Shelf.lua` (`UI.Rider.Shelf`): the Trophy shelf sheet over the Trips tab (`UI.OpenShelf`, `UI.CloseShelf`, `UI.ShelfShown`, `UI.ShelfGroups`): every milestone, driver title and rider level, earned in colour, the rest grey with a how-to line.
- `Wuber/UI/Rider/Wrapped.lua` (`UI.Rider.Wrapped`): Azeroth Wrapped card, 5-slide story, share pill, and 6-month chip on the Trips tab (`Mod.Due`, `Open`, `Slides`).

## `Wuber/UI/Settings/`

Settings panel, search, page navigation, and option rows/toggles/sliders. Read `Wuber/UI/Settings/Panel.lua`, `Wuber/UI/Settings/Pages.lua`, and `Wuber/UI/Settings/Rows.lua` first. Covered by `tests/ui/settings/` (including `tests/ui/settings/pages_test.lua`, `tests/ui/settings/rows_test.lua`, and `tests/ui/settings/find_test.lua`). Easy to get wrong: rows must not clip or overlap their controls in either folded (narrow) or unfolded (wide) mode.

- `Wuber/UI/Settings/Rows.lua` (`UI.Settings.Rows`): Settings row builders (`UI.settings`), toggles, buttons, and the pages made of them: Riding, Map, Sound and effects, "Check my game" and the footer.
- `Wuber/UI/Settings/ThemePicker.lua` (`UI.Settings.ThemePicker`): Settings Living Theme Picker (`UI.ThemePicker`) with live mini preview, particle intensity slider, Reduce Motion toggle, colourblind-safe toggle, and `/wuber theme test` showcase; the page "This window": window size and height, effects, realm type, language, streaming, wide pages, theme.
- `Wuber/UI/Settings/Find.lua` (`UI.Settings.Find`): Settings "Ask or search" box, keyword matching (`Mod.match`), section summaries, and match highlight.
- `Wuber/UI/Settings/Pages.lua` (`UI.Settings.Pages`): the Driving page (the badge, the engine's options, the key for the big button, notes, whisper choices, "You Drive, You Decide", "Reset my earnings"), and the old names of what moved to `Panel.lua` and `ThemePicker.lua`.
- `Wuber/UI/Settings/Panel.lua` (`UI.Settings.Panel`): Settings panel build/layout/update (`UI.BuildSettings`, `UI.OpenSettings`, `UI.CloseSettings`, `UI.LayoutSettings`), the pushed Settings/Help/section page container and its moves, Help text (`UI.HELP_TITLE`, `UI.HELP`), the credits, and the page in the game's AddOns options (`WuberOptionsPage`).
- `Wuber/UI/Notes.lua` (`UI.Notes`): the screens of the player's private notes (empty module so far; a later step fills it).
- `Wuber/UI/StreamMark.lua` (`UI.StreamMark`): "Streaming: login cover marker" (`WuberDB.streamMark`, off by default): a tiny two-colour block in the game's top-left corner while the player is in the world, which the Wuber Streamer Kit looks for in OBS to keep its login cover on everywhere else; a drawn texture only.

## `Wuber/Features/`

One folder for each feature, each declaring itself once; nothing about a feature is written here. `lua5.1 tools/features.lua` lists what each one is, its switch, settings, cards and tests; how to make one: `docs/FEATURES.md`. The part that reads the declarations is in `Wuber/Core/Registry.lua`.

## `Wuber/Eats/`

Wuber Eats (2.6.0, Mages deliver conjured food and water): the fail-safe core with its two off switches and the login probe, the messages, the orders, the hand-over and the Mage's titles. Read `Wuber/Eats/Core.lua` and `Wuber/Eats/Switch.lua` first. Covered by `tests/eats/`. Easy to get wrong: with the code switch (`Eats.ENABLED`) off Eats registers nothing at all, and every Eats handler runs under `Eats.Safe` (the error budget).

- `Wuber/Eats/Core.lua` (`Eats.Core`): Wuber Eats (2.6.0, Mages deliver conjured food and water), the fail-safe core: the Eats table (published as W.Eats only when the code switch in Eats/Switch.lua is on), the error budget (Eats.Safe), the state for this session (Eats.State, Eats.IsOn, Eats.CardState), the tunables in one table and the protocol letter.
- `Wuber/Eats/Switch.lua` (`Eats.Switch`): The two off switches of Wuber Eats. The code switch: Eats.ENABLED, the first code line below; false and Eats registers nothing (no event, no net kind, no card, no secure overlay, no saved key): one changed line and a small release turn Eats off. The saved switch: WuberDB.eatsOff (Settings "Wuber Eats: on/off", /wuber eats off | on), at once with no reload; EATS "off" / "on" tells the other Eats modules (cancel orders politely, stop beacons and positions, hide the advert overlay).
- `Wuber/Eats/Probe.lua` (`Eats.Probe`): The Wuber Eats login probe (the Eats design, "Answer 1" B): at PLAYER_LOGIN + Eats.TUNE.probeDelay seconds it checks type() of each call Eats needs and pcalls the read-only ones once, every answer through W.Plain (a secret or missing value counts as missing). A core call failing (addon messages, GetItemCount, UnitClass) makes Eats unavailable on this client; a non-core one sets its fallback flag false for the later Eats modules. Kept for the session only (Eats.probe), never saved. No protected call, nothing sent.
- `Wuber/Eats/Items.lua` (`Eats.Items`): the Mage's conjured food and water: item ids, names (with the GET_ITEM_INFO_RECEIVED retry), the stock counted from the bags, and Water ready / Food ready set by hand when no conjured item is ever found. Nothing about stock is saved.
- `Wuber/Eats/Net.lua` (`Eats.Net`): the whole Eats wire protocol: the encoder and decoder of every message, the handlers other modules register (`Eats.On`) and every Eats limit in one table (`Eats.EATS`). All sending goes through the one throttled outbox.
- `Wuber/Eats/Mage.lua` (`Eats.Mage`): the Mage's side and the beacon both ways: signing up, Delivering on/off (off after every login), the fee, and on the buyer's side the Mages heard (`Eats.Couriers`). A Mage is never a driver.
- `Wuber/Eats/Order.lua` (`Eats.Order`): one order on both sides as a state machine: order, accept, decline, cancel, no answer, the limits, and the Mage's choices when the buyer can't be reached.
- `Wuber/Eats/Handover.lua` (`Eats.Handover`): the hand-over of an accepted order by trade: the ordered stacks go from the Mage's bags into the open trade with exactly that buyer (`Eats.FillTrade` does it at a click), the rows of the open trade ticked off, what proves a delivery, the buyer's "I got it", and the warning when the trade is with somebody else. Wuber never touches the money box and never presses Trade.
- `Wuber/Eats/Track.lua` (`Eats.Track`): the positions of an accepted order, both ways, to the order's other party only; the Mage's pin, the estimate line and the jokes. Never saved.
- `Wuber/Eats/Titles.lua` (`Eats.Titles`): the Mage's lowly delivery titles, from verified deliveries only; a promotion is said once, in a line at the top of the window (`UI.Moments`).
- `Wuber/Eats/Advert.lua` (`Eats.Advert`): the Mage's chat advert: only on the Mage's own click on the secure advert overlay; one 15-minute wait shared with the driver advert.

## `Wuber/Stow/`

Stowaways (2.7.0, creatures to pick up at places): the timetable, the being-there check, the Passenger list and the two games as pure logic; nothing is sent. Read `Wuber/Stow/Core.lua` and `Wuber/Stow/Data.lua` first. Covered by `tests/stow/`. Easy to get wrong: the pool and the generator are frozen (`tests/stow/timetable_test.lua` holds three days), so a change to them needs a pool version that starts on a later day.

- `Wuber/Stow/Core.lua` (`Stow.Core`): Stowaways (2.7.0, little portal creatures to pick up at places around the world), the fail-safe core: the code switch (Stow.ENABLED, the first code line), the Stow table (published as W.Stow only when the switch is on), the error budget (Stow.Safe), the saved switches (WuberDB.stowOff, WuberDB.stowEasy), the server clock and the player's side. Nothing is ever sent: there is no net kind, no chat line and no message of any sort.
- `Wuber/Stow/Data.lua` (`Stow.Data`): Stowaways' data: the eight creatures, the zone colour table, the frozen place pool (v1) with each place's side and the reason for it, and the numbers of the daily timetable.
- `Wuber/Stow/Timetable.lua` (`Stow.Timetable`): the daily timetable, a pure function of the date and the side. Its own Park-Miller generator (never math.random, never the effects' one), so nothing else in Wuber or the game can move a spot.
- `Wuber/Stow/Here.lua` (`Stow.Here`): "am I at this spot?", the signal bars on the way, and why it cannot tell. Reads the client only; sends nothing and keeps nothing running unless a screen is watching.
- `Wuber/Stow/List.lua` (`Stow.List`): the Passenger list (account-wide) and the "picked up here today" marks (per character). Saved data only.
- `Wuber/Stow/Games.lua` (`Stow.Games`): the two pickup games as pure state machines (no frames, no clock of their own): "lift" (Give it a lift) and "address" (Repeat the address). The screen draws what they say and feeds them the player's mouse.
- `Wuber/UI/Stow/Card.lua` (`UI.Stow.Card`): Stowaways: today's spots, the portal with the one that matters now, and the way to the Passenger list; also the drawing of a creature every Stowaway screen shares. `UI.Rider.FlightMap` shows it on the Explore page.
- `Wuber/UI/Stow/Stage.lua` (`UI.Stow.Stage`): Stowaways: the game page: draws what `Stow.Games` says, the creature with its eyes on the cursor, and the payoff.
- `Wuber/UI/Stow/List.lua` (`UI.Stow.List`): Stowaways: the Passenger list page: the chosen creature in the portal, and the album of all eight places.

## `Wuber/UI/Eats/`

The Wuber Eats screens, in the window's Eats tab. Covered by `tests/eats/card_states_test.lua`.

- `Wuber/UI/Eats/Card.lua` (`UI.Eats.Card`): The Eats tab: one page with what there is for this player (the list of Mages, the order screen, an order on its way, the Mage's console, or that Eats waits during a ride), the row on Ride home for an order on its way or a Mage who delivers, and when the tab asks the channel for Mages.
- `Wuber/UI/Eats/Console.lua` (`UI.Eats.Console`): the Mage's console: Delivering on/off, the orders to answer, the bags and the fee (`Eats.Console`, `Mod.Data`, `Mod.Acts`).
- `Wuber/UI/Eats/Shop.lua` (`UI.Eats.Shop`): the buyer's screens: the list of Mages, the order sheet and the order's status (`Eats.ShopDraw`).
- `Wuber/UI/Eats/Handover.lua` (`UI.Eats.Handover`): the hand-over on both sides: whose portrait to right-click, the ticks for the rows in the open trade, what the buyer types, "I got it", and the line that says how a live order stands.
- `Wuber/UI/Eats/Tracker.lua` (`UI.Eats.Tracker`): the map of an order on its way, for the buyer and for the Mage: the last reported position, the distance and an honest estimate.
- `Wuber/UI/Eats/Offer.lua` (`UI.Eats.Offer`): the Wuber Eats mark beside the minimap button while a Mage is delivering (how many; a click opens the order screen). (3.0.0) The cards that came by themselves are gone. Nothing is sent.

## `Wuber/Media/`

Packaged font and effect assets (`Wuber/Media/fonts/`, `Wuber/Media/fx/`, `Wuber/Media/v3/`), with no Lua code. Covered indirectly by `tests/harness.lua`, which fails `T.clean(w)` if any referenced texture or font is missing on disk. Easy to get wrong: adding or renaming a media file requires a full game restart, and every path referenced by `Wuber/Theme/Tokens.lua` must exist on disk.

## Net.RingRider: how it reaches the addon

What it does (moved from its header, line cap): The rider side of the rings build. Section A (switch W.RINGS_ON alone, today's messages only): who is asked first in a whisper round (seen names in a fresh random order, founders and built-in names last), the back-off after rounds that nobody answers, and the short random wait before the first question when the window opens. Section B (both switches): one lighthouse for the place the rider wants, its list kept by a renewal each minute, a second opinion from another driver, and the rows she is told, which sit in W.drivers and look like any other row. Section C (2.6.5, ask in turn): with the packed list and Net.RingList K.TURN_ON on, the rider asks one open driver for her table at a time instead of keeping a home (its own header, below, has the rules). Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off; section B also W.RINGS_LISTS_ON) and does nothing at load but define functions and its constants table.


Moved here from the header of Wuber/Net/RingRider.lua (the module was at its 2,000-line cap). Section C's rules are in docs/POLITE-SENDING.md, "Asking in turn".

```text
How it reaches the addon: two hook lines in W.WhisperRound (Net/Discovery.lua).
  1. right after the round's time is recorded:  Mod.hold(scope, force, t)  -> true means "this round must wait"
     (the function then returns 0). It also defers the first round after the window opens by 0.1 to 1.0 s, and it
     starts the bookkeeping that judges the round 8 s after its last question.
  2. right after the local tier function is defined:  tier = Mod.tier(tier, t)  -> the order of who is asked first.
A round FAILS when none of the drivers it asked answered with their own D within K.Q_TIMEOUT of its last question and
no driver is listed. After K.FAILS failed rounds in a row the next rounds wait 30, 60, then 120 s (each moved by a
random fifth) counted from the start of the last failed round; one answer from any driver (or a listed driver heard
later) resets it. A forced round ("Ping drivers", the silent-channel round) is never held back or delayed, and
neither is a "confirm" round (names a peer passed on in a K).

Section B, the hooks it adds (one line each, all "-- rings"):
  3. Net.Discovery, first line of the round's consider step:  Mod.skip(e, scope, force, list)  -> true: this driver is not asked
     by the open-window round, because the rider has one lighthouse (favourites, names to confirm and older-version drivers
     are still asked).
  4. Net.Beacons tickBeacon:  Mod.tick()  -> the one-second clock of section B.
  5. Net.Beacons driverTTL:  Mod.ttl(d)  -> a told row does not expire by today's time-to-live (this module drops it).
     (3.0.0) Whoever opens as a driver takes no new told row and gives none on; those already listed run out in their own time.
  6. Net.Beacons heardBeacon, after the old row is found:  Mod.firstHand(old)  -> a driver's own D makes her row first-hand.
The wanted place: Mod.want(place) sets it (tests and the many-clients harness). In real play it is read, once a second
  and only while the window is open, from UI.RiderPlaces() (asked through Net.Discovery, riderPlaces): the place the rider
  picked. The simple "Where to?" screen asks for every place (""): its tiles show several places at
  once. No place, no lists: the rounds run as in section A.
"Where to?" offers first-hand drivers only (a told row cannot be booked): while it shows a tile with no driver, or no open
  driver at all, and the home has told her of open drivers, one or two of them get a plain Q (whereAsk): those at a grey tile
  first, then (3.0.0) those at a place that has no tile yet, one a place, while a tile is free for it; her own D makes
  her row first-hand. A told driver who does not answer stays hearsay.
The wire: Q with fields 4-6 (Net.RingList.qFields) through the outbox budget, M f / c / s read through Mod.heardM, which
  Net.RingList calls (it has already cleaned them). 2.6.5: a list or second-opinion question may carry field 7, my version
  (Net.RingList.verFor), and the answer may then be the packed list (kind Z), read into the same table. An M is taken only
  from the driver this module asked (L.asked) and, for c, only while her subscription runs (150 s after the last renewal).
```

## Net.RingList: the wire (Q fields and M)

Moved here from the header of `Wuber/Net/RingList.lua`, which was at its line cap. The codec in that module is the one place that knows the wire.

```text
  Q (by whisper), new fields after today's three: 4 = the place wanted (at most 32 bytes, cleaned like the place of a D),
    5 = what is asked ("l" the list, "s" a second opinion, "d" a driver's check), 6 = the check codes of the rows the
    asker already holds (two characters each). Anything else in field 5 is today's question.
  M (by whisper only): M~proto~f1~f2~f3~f4~row~row...  f1 "1"/"0" the sender hears the channel, f2 what this is
    ("f" first list, "c" changes, "s" second opinion, "d" answer to a driver's check), f3 the places of the rows, f4 for
    "s" the asker's codes that match none of the sender's rows. A row is name:state:price:age:mark[:i] (state o b p g,
    price in whole copper, age in seconds 0..999, mark 1 = heard from her myself, 0 = told, i = the 1-based index of the
    row's place in f3; no ":i" means place 1). At most 6 rows, 250 bytes.
  f3 is a LIST of places joined by ";" (W.Encode strips "|" from a field, so "|" cannot be the separator; a cleaned place
    has no ";"), at most 60 bytes in all and 32 a place; each place is a driver's own destination as her D carries it, and
    one message may hold rows of several places (an empty place is allowed: "Ratchet;;Orgrimmar"). The first spelling of
    a place met is the one written; places compare by W.NormPlace. A row whose index points at no place is bad.
  The check code of a row: two base-36 characters of a small hash of  key|stateLetter|price|place  (Mod.code), the place
    being W.NormPlace of the cleaned place ("" when none), so a driver who only moves to another place is news.
  One limit is the encoder's: W.Encode shortens a text field to 60 bytes, so at most 30 codes (60 characters) are SENT in
  a field; up to 40 are accepted.

What a rider holds (sub.held, noted with the time) is noted when a message is BUILT, not when the send worked: the budget
  and the outbox give no word back. A failed or lost send therefore costs at most this: a row her full field of codes (30)
  leaves out is trusted for one renewal only (told since her previous renewal), and then sent again; an empty field of codes
  always means "I hold nothing" and clears the record.
```

## Net.RingList: the packed list

(Moved whole from the header of `Wuber/Net/RingList.lua`, which was at its line cap.)

```
The packed list (kind Z, new in 2.6.5): the same rows as an M in fewer bytes, so one whisper holds up to K.PACKED_ROWS
(12) drivers instead of 6 and a busy lighthouse spends fewer whispers on a list. M and Q are frozen as 2.6.4 shipped them;
Z is another kind beside them, and plain printable text like them (letters and digits before the name; no raw bytes).
  Z (by whisper only): Z~proto~f1~f2~f3~f4~row~row...  f1 and f4 are those of an M, f3 too except that a place of W.PLACES
    is "#" and its number there in two base-62 digits (placeWire; an unknown code makes its rows bad), f2 is "f", "c" or "s" (a driver's
    check is always answered by an M: it is one message either way). (spec B12 v2) f1 of a Z or an I is "0" or the place
    (1 to K.CHAN_PLACE_MAX) of the channel name she speaks on, "1" on WuberNet as in an M; a reader takes "hears" from any whole
    number of 1 or more and the place only from 1 to K.CHAN_PLACE_MAX. An M's f1 stays "1"/"0". A row is  H P AA price Name  written with no
    separator; every character before the name is one of 0-9A-Za-z, read as a base-62 digit (0-9 = 0..9, A-Z = 10..35,
    a-z = 36..61):
      H      n * 8 + state * 2 + mark: state 0 = o, 1 = b, 2 = p, 3 = g; mark 1 = heard from her myself, 0 = told; n = how
             many price characters follow the age (1 to 6; the highest price allowed today takes 5), or 0 = the price of
             the row before it in this message. A g row has n 0 and no price (price 0), and is never "the row before".
             (So H is at most 55; a row after one that could not be read cannot borrow a price and is bad too.)
      P      the 1-based index of the row's place in f3 (1 to 61)
      AA     the age in seconds (0..999; read values above it are capped), two digits
      price  n digits: whole copper, no leading "0"
      Name   the rest of the field: the driver's name, as in an M
    So a row is the name plus 4 to 9 bytes (an M row: the name plus 12 to 21), and it carries exactly what an M row
    carries: name, state, price, age, mark and place. Example: "P101D0SAnita Lift" is Anita Lift, open, heard first-hand,
    at place 1, 1 s ago, for 50000 copper; "1103Bob Test" after it is Bob Test, open, first-hand, place 1, 3 s ago, the same
    price. At most K.PACKED_ROWS rows and K.MAX_BYTES (250) bytes; a row field is at most 49 bytes (the encoder keeps 60).
    Rows are added only while the message fits, as in an M, so the worst case (40-byte names, the highest prices, a full
    place field and 30 codes) still ends within 250 bytes: then two rows in 201 bytes (four in 241 without the codes; an
    M: three). The game takes 255.
    With names of up to 14 bytes at one place and one price, twelve rows fit.
  Who gets a Z (the version gate): only an asker whose question says she reads it. A list question ("l") or a
    second-opinion question ("s") may carry a SEVENTH field: the asker's own version (as a D carries it, at most 12
    bytes). Fields 1 to 6 are untouched, and 2.6.4 reads no field after the sixth, so the field is backward-compatible. The
    asker adds it only when her own version is at least K.PACKED_MIN_VER (2.6.5), and never for a driver whose own D
    showed an older version: that driver gets the question byte for byte as 2.6.4 sends it. (A driver whose version she
    does not know yet, a name from her seen list, gets the field: most first lists are asked that way.) A lighthouse
    answers with Z (first list, changes, second opinion) when field 7 is a version of at least K.PACKED_MIN_VER, and with
    M in every other case: no field, an older version, a garbled one. A subscriber's changes follow the form of her last
    list question. K.PACKED_ON = false switches all of it off (no field 7, no Z sent, a Z received is ignored).
  Trust is unchanged: a Z is read into the same table as an M (Mod.parseZ gives what Mod.parseM gives for the same rows)
    and goes down the same road (Net.RingRider.heardM, Net.RingTrust); rows go one hop and no further. The one difference
    is the count: a message may hold 12 rows, which is what a first answer of two M holds.
```

## Net.RingList: the code list

Moved here from the header of Wuber/Net/RingList.lua (the module was at its 2,000-line cap). The rest of the wire (Q fields, M, Z) is in the two sections above.

```text
The code list (kind I, new in 2.6.5): names are not sent twice. A driver the rider already holds from this lighthouse goes as
the two-character check code of the row she holds plus what changed, 3 to 11 bytes instead of the name plus 4 to 9. M, Q
fields 1 to 7 and Z are untouched; I is one more kind beside them, plain printable text like them.
  Who gets an I: only a rider whose LIST question ("l") carries an EIGHTH field after her version (field 7): two characters
    0-9A-Za-z, her token and the number of the last I of mine she read ("0": none). She adds it only when she adds field 7
    and her version is at least K.CODES_MIN_VER; a lighthouse reads it only from a version of at least K.CODES_MIN_VER.
    Everybody else gets Z or M exactly as before; a second opinion and a driver's check never use I.
  I (by whisper only): I~proto~f1~f2~f3~field~field...  f1 and f3 are those of an M (f3 may be empty when no row names a
    place). f2 is three characters: what ("f" first list, "c" changes), her token as she last sent it, and this message's
    number (1 to 61, then 1 again: a base-62 digit). Each further field is either
      a full row, exactly a Z row (H P AA price Name; a price left out is the price of the full row before it), or
      a code field: "=" and then items with no separator, at most 60 bytes a field. An item is  CC H [P AA price]:
        CC     the check code (two of 0-9a-z) under which she holds the driver: the code of the row as I last told it to her
        H      as in a Z row: n * 8 + state * 2 + mark; n = the price digits that follow, 0 = the price she holds
        P      the 1-based index of the row's place in f3, or 0 = the place she holds
        AA     the age in seconds, two digits
        price  n digits
      A "gone" item (state g) is CC and H alone: 3 bytes. A driver who left stays in both tables, under the code of a
      gone row at her place, so her return is an item too (with her price, unless it is the one she left with).
    Rows and items are added only while the message fits in K.MAX_BYTES (250) and holds at most K.CODE_ITEMS (40) drivers:
    the bytes decide, not the twelve rows of a Z. Worst case (40-byte names, highest prices, a 32-byte place): four full
    rows in 242 bytes.
  The table. Both sides keep, per rider and lighthouse, what the lighthouse SAID in her I messages: driver -> code, name,
    price, place, changed by every full row and every item in the order they stand in the message. A full row sets the
    entry from the row alone; an item changes the entry it names. A code stands for the ONE driver of the table who has it; the lighthouse writes a code only when exactly one
    driver of her copy has it (two drivers with one code: both go as full rows), the rider reads it only when exactly one
    driver of hers has it. Neither side ever drops a single entry, so the two copies are the same table whenever the rider
    has read every I of the token, in order.
  Never a wrong driver: the number in f2 proves "every I, in order". A rider reads codes only from an I with her token
    whose number is the one after the last she read. Anything else (a number skipped or repeated, a code no single driver
    of her table has, a row she cannot read) ends the token: she takes a new token, empties her table, reads only full
    rows, and renews soon (Net.RingRider K.SYNC_RENEW); the lighthouse then starts an empty table for the new token and
    sends the rows her codes (field 6) lack in full. A lighthouse who gets a token or a number she did not send (she
    reloaded, the rider reloaded) likewise starts an empty table at the rider's number. A lighthouse who has built
    K.SEQ_AHEAD messages beyond the last number a renewal confirmed sends Z until the next renewal, so a number can never
    come round unseen. A Z or M changes neither table. A lighthouse may empty her own table at any time (she does when
    the outbox refuses an I she built): every driver of her table is then still in the rider's under the same code, which
    is all a code needs, since the rider reads a code only when one driver of HER table has it.
  The lighthouse keeps a rider's table for K.TAB_KEEP s after her subscription ends (at most K.TABS_MAX of them): a rider
    who opens her window again and still has her table gets her first list as codes, not names.
  A table holds at most K.TAB_MAX drivers: past it the lighthouse empties hers and the rider ends her token.
  Changes for a rider who reads I and has been subscribed for K.HOLD_AFTER s wait up to K.PUSH_HOLD s for more changes (or
    until K.PUSH_FULL are owed), so one whisper carries what several would; in her first K.HOLD_AFTER s nothing waits. A
    driver she does not hold from this lighthouse (newly open, or back) waits only K.NEW_HOLD s (0: she is told at once
    and takes the waiting changes with her); a driver who closed or left waits K.GONE_HOLD s. Riders who read M or Z get
    every change as before.
  Trust is unchanged: an item is read into the row an M would have carried (the name from the table, then state, price,
    age, mark, place) and goes down the same road (Net.RingRider.heardM, Net.RingTrust). A gone item carries no age: no
    reader of a g row uses it. K.CODES_ON = false switches all of it off (no field 8, no I sent, an I received is ignored).
```
