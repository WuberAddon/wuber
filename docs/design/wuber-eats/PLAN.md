# Wuber Eats: the plan in small pull requests

Read [DESIGN.md](DESIGN.md) first; its section 0 (the Mage always comes to the rider) binds every pull request below. Nothing below starts until the maintainer has read the design and said yes to the decision card. Times are job time for one builder, by the round method (groups of about 10 minutes, tests with the code they test, quick-check per fix, the long proofs once on the final commit).

## Shape

- One long branch for the feature, dark behind the code switch until the end. Groups whose files do not overlap land on it as one pull request per wave; pull requests are chained only where the logic depends.
- The real game is asked first: wave 0 is a probe and a thin slice, with a 15-minute real-client look before the fan-out.
- Wording is settled early: the text list goes to the maintainer in wave 0 so that wave 2 is not waiting for it.

## Wave 0: ask the game, show a thin slice (about 1 h 20 min of jobs, then 15 min in game)

| PR | What | Files | Time |
|---|---|---|---|
| 0a | **Facts probe** in the Lab's Auto check: `GetItemInfo` for every conjured water and food id; on a Mage the conjure ranks in the spell book; a passive read of the trade window's item calls while a trade is open; bag counts after a conjure. Results land in saved data for the report. | `lab/` only | 30 min |
| 0b | **Thin slice, dark:** the code switch (off), the item table (`Core`), the Eats tab shell with the home screen drawn from demo data for the Photo tour, the fourth tab in the tab bar. New files: players restart once. | `Wuber/Core`, `Wuber/UI`, the TOC, `tests/eats/` | 40 min |
| 0c | **The text list** for the maintainer: every line of interface text and every joke, as a table with where it shows. No code. | docs only | 10 min |

The real-client look (hands off, then five minutes with a second account): Auto check and Photo tour on a Mage; conjure once; one real hand-over of a stack with the flight recorder on; both characters at a mailbox, then ten paces apart. This settles rows 1 to 9 of the design's section 15. The item table and the fake game are corrected from what comes back before wave 1 starts.

## Wave 1: the parts nobody sees (four groups side by side, one pull request, about 1 h 30 min)

| Group | What | Files | Time |
|---|---|---|---|
| 1a | **The fake game learns** conjured items in bags, items in the trade window, a second player's map position, from the wave 0 recording. Merged first. | `tests/harness.lua`, `tests/lib`, fixtures | 30 min |
| 1b | **Menu and stock:** the ladder, the best row for a level, stack limits, bag counting, stock set aside for an order. | new `Core/EatsMenu.lua`, `tests/eats/menu_*` | 30 min |
| 1c | **Beacon E:** a courier's beacon, the rider's courier list and its expiry, the answer to a ping, the rows in `docs/POLITE-SENDING.md`. | new `Net/EatsBeacon.lua`, `tests/eats/beacon_*` | 45 min |
| 1d | **Order O:** the order's states on both sides (every order a delivery to the rider, section 0), the trust checks, every limit of section 11, the cannot-reach paths of section 11a (try again, hand over, cancel), restore after a reload, two-window tests. | new `Net/EatsOrders.lua`, `tests/eats/order_*`, `tests/eats/abuse_*`, `tests/eats/privacy_*` | 60 min |

1b, 1c and 1d start together once 1a is in; 1d is the long one and is reviewed by a model that did not build it (it is network code).

## Wave 2: the screens (four groups, one pull request, about 2 h)

| Group | What | Files | Time |
|---|---|---|---|
| 2a | **Rider:** Eats home with the list and map, the order sheet, the tracker, Done and Sorry, the phone pill. | new `UI/Eats/Rider*.lua` | 90 min |
| 2b | **Mage:** sign-up sheet, console with the stock gauges, the offer card, the run with the rider's pin, the Can't reach sheet (Try again / Hand over / Cancel), the summary. | new `UI/Eats/Courier*.lua` | 90 min |
| 2c | **Hand-over:** reading the trade on both sides, the pay strip's checklist, the Open trade button, counting a delivery once. | new `Net/EatsTrade.lua`, a hook slot in `UI.Rider.Pay` | 60 min |
| 2d | **Texts and settings:** every key in all nine language files, the settings rows, toasts and sounds. Needs the maintainer's yes on the text list. | `Wuber/Locales`, `UI/Settings`, `UI/Toasts` | 40 min |

## Wave 3: checks, jokes and the finish (about 1 h 30 min, then 15 min in game)

| Group | What | Files | Time |
|---|---|---|---|
| 3a | **Checks:** every new screen in the layout check and the Photo tour, a probe per button, Auto check rows, the promises for the hunt, the list of what stays a hand step. | `lab/`, `tests/layout`, `tests/promises` | 45 min |
| 3b | **The jokes:** the bicycle and its detours, the rotating lines, the Mage-orders-water line. | `UI/Eats` | 30 min |
| 3c | **Finish:** the full suite once on the final commit, the layout sweep in nine languages, the security note, the release text. Then the switch is turned on in a last one-line pull request that waits for the maintainer. | release files | 20 min plus the suite |

The last real-client session (two accounts, about 15 minutes): one delivery start to finish with each character as the Mage once (the Mage always walks to the rider, who stays where they are), a cancel, a decline, one run the Mage cannot finish (the rider steps into an instance) ending in each of Try again, Hand over and Cancel, the taint log on throughout.

## Totals

About 10 hours of builder time in all, over three waves; with the groups of a wave side by side that is 5 to 6 hours on the clock, plus two short real-client sessions. Two points wait for the maintainer: the decision card (before wave 0) and the text list (before group 2d).

## Later, not in the first release

- A Restock cast on a secure button (after its own real-client check).
- Chef titles for Mages and titles for regular customers.
- Joke lines the Mage can say in chat from a real click, like the driver's greeting lines.
- Past orders on the Trips page.
- The refreshment table for groups, if this client has the spell.
