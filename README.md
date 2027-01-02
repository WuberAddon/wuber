# Wuber

**[Get Wuber on CurseForge](https://www.curseforge.com/wow/addons/wuber)** · [Website](https://wuber.io/) · [YouTube](https://www.youtube.com/@WuberAddon) · [Support on Ko-fi](https://ko-fi.com/wuber)

**Wuber - Summoning Portals, Food & Water Delivery.** Warlock summon service and summoning portals, plus Mage conjured food and water delivery, in WoW Forever: book in one click.

Wuber is a World of Warcraft addon that lets you call a summon the way you would call a ride. It shows which Warlocks are online, where they are and what they charge, and you book one with a click. Warlocks can drive too: the Drive tab runs a queue, invites riders, opens the trade for the fare and keeps a small ledger.

Summons are paid for in game gold between players; Wuber never takes or moves gold by itself and never writes in public chat without a click of yours. A few short whispers go by themselves, such as the answer to someone who clearly asks for a summon; the [privacy page](https://wuber.io/privacy/) lists them.

## For players
Read the [player guide](docs/PLAYER-GUIDE.md).

In game, type `/wuber` (or `/ride`) to open Wuber. Useful subcommands: `/wuber advanced` (Simple/Advanced mode), `/wuber drive`, `/wuber price`, `/wuber ping`, `/wuber map`, `/wuber minimap`, `/wuber status`, `/wuber tips`, `/wuber why`, `/wuber bug`, `/wuber test`, and `/wuber emblem`.

In Settings, under Look and size, the `Theme` control switches the Wuber window live without `/reload` (`Classic`, `Daylight`, `Night`, `Fel`).

## Install
1. Get the latest version from [Wuber on CurseForge](https://www.curseforge.com/wow/addons/wuber) (or download the release zip from this repository's Releases when it has one).
2. Unzip so that the folder `Wuber` sits inside your game's `Interface\AddOns` folder.
3. Start the game, tick Wuber on the AddOns list and type `/wuber`.

To run from a clone of this repository, copy (or link) the `Wuber` folder from the repository into `Interface\AddOns`.

## Run the checks
Wuber has a fake copy of the game's API, so the whole addon is tested without starting the game.

You need Lua 5.1 (not LuaJIT; the tests rely on 5.1's table order), Python 3, and Git Bash on Windows. See [docs/RUNNING-TESTS.md](docs/RUNNING-TESTS.md) for setup, what a pass looks like and where failures are written.

    lua5.1 tools/check.lua                       # syntax, globals and bytecode
    lua5.1 tests/run.lua "<text>"                # only tests whose name contains the text
    lua5.1 tests/run.lua                         # every test (serial)
    WUBER_LUA=lua5.1 bash tools/suite-par.sh .   # the whole suite in parallel shards
    lua5.1 tools/layout-check.lua                # screens: nothing clipped or covered
    python scrub-check.py . --patterns scrub-patterns.public.txt   # no personal data in the tree
    python test_scrub_check.py                   # tests for the scrub checker itself

## Layout
- `Wuber/`: the addon (Core, Net, Drive, UI, FX, Theme, Media).
- `tests/`: the fake game (tests/harness.lua) and the tests.
- `tools/`: checks and the scripts that draw the textures.
- `lab/`: an in-game test addon for what only the real game can show (the addon itself never mentions it).
- `brand/`: logo art (not shipped in the addon).
- `streamer-kit/`: OBS scenes, overlays and guides for players who stream with Wuber (not part of the addon; see its README).
- `ARCHITECTURE.md`: what each file does and what it may use.
- `AGENTS.md`, `ROLES.md`, `CODE-RULES.md`: how a person or an AI assistant should work in this repository.

## Contributing
Work is tracked in the Issues tab. Open a branch, make the change with a test, open a pull request. Any new words that players see need the maintainer's approval first. See CONTRIBUTING.md.

## Credits
Font: Inter (SIL Open Font License 1.1). Logo art by Anita Lift. Arcane effects pack: six pieces from the Google pack and three from the Claude pack, rendered with Blender (see docs/FX-REPORT.md).

## Licence
GNU General Public License, version 3 only (GPL-3.0-only; see LICENSE). Releases tagged before this change stay under the MIT License. Inter fonts are under the SIL Open Font License; the art and logo are not relicensed (see NOTICE and docs/THIRD-PARTY.md).
World of Warcraft is a trademark of Blizzard Entertainment; Wuber is not affiliated with Blizzard.
