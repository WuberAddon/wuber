# Known failures of Wuber on localised clients

Measured on main (the merge of pull request 365) with the fake game's localised clients: `w:setLocale(loc)` in
`tests/harness.lua`, the layer `tests/lib/locales.lua`, the names in `tests/lib/locales/<locale>.lua`. The test file is
`tests/localisation/localised_clients_test.lua`; the machine list is `tests/localisation/known_failures.lua`.

How it works: every check runs once per locale (23 checks x 10 locales = 230 tests). A check marked **KF** below is a known
failure: its test passes while the check still fails, and FAILS as soon as the check passes ("now PASSES: take it off ...").
Whoever fixes it removes its line from `known_failures.lua` and its cell here, so the list only ever shrinks. A check marked
ok is a guard: it passes today and must keep passing.

Run: `bash tools/locale-tests.sh all` (or one locale: `bash tools/locale-tests.sh deDE`; `lua5.1 tests/run.lua "localised deDE"`).

## Locales x checks (main, 2026-12-02)

| Check | enUS | deDE | frFR | esES | esMX | ptBR | ruRU | koKR | zhCN | zhTW |
|---|---|---|---|---|---|---|---|---|---|---|
| fake-client | ok | ok | ok | ok | ok | ok | ok | ok | ok | ok |
| advert-trade | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| advert-general-only | ok | **KF** | **KF** | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** |
| driver-adtargets | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| channel-base-general | ok | **KF** | **KF** | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** |
| channel-base-trade | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| channel-base-localdefense | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| channel-base-lookingforgroup | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| channel-base-services | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| buyer-watch-trade | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| buyer-watch-lfg | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| dest-town | ok | ok | ok | ok | ok | ok | ok | ok | ok | ok |
| dest-city | ok | ok | ok | ok | ok | ok | ok | ok | ok | ok |
| dest-city-no-position | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| dest-town-no-position | ok | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| dest-name-shared | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| flights-learn | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| class-warlock | ok | ok | ok | ok | ok | ok | ok | ok | ok | ok |
| system-not-found | ok | ok | ok | ok | ok | ok | ok | ok | ok | ok |
| money-symbols | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| money-words | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| ride-complete | ok | ok | ok | ok | ok | ok | ok | ok | ok | ok |
| mixed-dest | ok | ok | ok | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** | **KF** |
| known failures | 1 | 12 | 15 | 15 | 15 | 17 | 17 | 17 | 17 | 17 |

enUS is the same shape in English (channel names with " - Zone" / " - City", zoneChannelID, UnitRace): it shows which failures come
from the language, not the shape. The one enUS failure (money-words) is English-only too: W.ParseMoney does not read "5 Gold".

## Why each check fails (one line per check; the per-locale "got:" values are in known_failures.lua)

- **advert-trade** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.AdvertChannel finds channels through W.ChannelBase (Wuber/Net/Outreach.lua:78-84), which knows only the English names (Trade, General, Trade (Services)); the local Trade channel is not found.
- **advert-general-only** (deDE, frFR, ptBR, zhCN, zhTW, ruRU, koKR): W.ChannelBase (Wuber/Net/Outreach.lua:78-84) reads only English channel names, so the local General channel is not an advert channel: the player is told to join General while in it (the German player's report).
- **driver-adtargets** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): DR.AdTargets (Wuber/Drive/Service.lua) picks channels by W.ChannelBase, English names only.
- **channel-base-general** (deDE, frFR, ptBR, zhCN, zhTW, ruRU, koKR): W.ChannelBase (Wuber/Net/Outreach.lua:83) takes the first ASCII word: a local name is not mapped to 'general' (accented or non-Latin letters even cut it short).
- **channel-base-trade** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.ChannelBase (Wuber/Net/Outreach.lua:83): the local Trade name is not mapped to 'trade'.
- **channel-base-localdefense** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LocalDefense name is not mapped to 'localdefense'.
- **channel-base-lookingforgroup** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LookingForGroup name is not mapped to 'lookingforgroup'.
- **channel-base-services** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)'.
- **buyer-watch-trade** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel.
- **buyer-watch-lfg** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel.
- **dest-city-no-position** (frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.DestHere (Wuber/Core/Places.lua:289-295) matches GetRealZoneText against the English place table; with no map position the local city name is not a place (W.CleanDest also drops non-ASCII letters).
- **dest-town-no-position** (esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.DestHere (Wuber/Core/Places.lua:283-284) matches GetSubZoneText against the English place table; with no map position the local town name is not a place.
- **dest-name-shared** (frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.DestHere falls back to the local zone text through W.CleanDest (Wuber/Core/Places.lua:291-295), which drops non-ASCII letters: riders see a mangled or 'Unknown' place.
- **flights-learn** (deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.LearnFlights (Wuber/Core/Flights.lua:303-312) stores prices under the local flight node names (nodePlace / flyKey, Flights.lua:90-107), not Wuber's place keys: learned and shared prices do not line up with English clients.
- **money-symbols** (frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters.
- **money-words** (enUS, deDE, frFR, esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either).
- **mixed-dest** (esES, esMX, ptBR, zhCN, zhTW, ruRU, koKR): a driver whose map position is not known yet sends the local zone or subzone text (W.DestHere -> W.CleanDest, Wuber/Core/Places.lua:291-295) as his place: an English rider cannot match it ('Unknown' or a local name).

## Guards (pass on every locale today)
- **fake-client**: the fake itself plays each client (GetLocale, channel names, class name, globals, zone text).
- **dest-town**, **dest-city**: with a map position, W.PlaceAt finds the place by uiMapID and x/y, whatever the language.
- **class-warlock**: Wuber keys on the class token ("WARLOCK"), never on the class name.
- **system-not-found**: W.NotFoundName builds its pattern from the client's own ERR_CHAT_PLAYER_NOT_FOUND_S.
- **ride-complete**: a whole ride (request, invite, the localised Ritual of Summoning, summon, arrival) counts for the driver.

## Where the names come from
Each data file names its sources at the top, and every name carries "CONFIRMED <source>" or "UNCONFIRMED <why>". The German client
keeps many English town names (Undercity, Ratchet, Booty Bay: Polestar's names from the German client's own tables), so deDE passes
the place checks that frFR, esES, ptBR, ruRU, koKR and zh fail.

## What the fake cannot prove
- Fonts and glyphs: the fake draws no letters, so it cannot say whether Wuber's fonts have Cyrillic, Hangul or Chinese glyphs.
- The real client's string tables: the data is what the sources say (UNCONFIRMED entries are best knowledge); a real client may differ.
- Real channel numbering and renaming: the fake names General and LocalDefense after the zone at login and does not rename them on a zone change.
- Real CHAT_MSG_CHANNEL argument shapes per language (the fake uses the English shape with the local names).
- The Ritual of Summoning's name is one per fake world: a mixed world of two languages uses one spell name.
