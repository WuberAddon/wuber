# Contributing to Wuber

Thank you for helping. Wuber is a World of Warcraft addon (Lua 5.1) with a fake game, so every change can be proven without the game.

## Licence of contributions
By opening a pull request you agree that your contribution is licensed under the GNU General Public License, version 3 only (GPL-3.0-only), as in LICENSE.

## Run the checks
You need Lua 5.1 (not LuaJIT), Python 3, and Git Bash on Windows. Run from the repository root (or your worktree). See [docs/RUNNING-TESTS.md](docs/RUNNING-TESTS.md) for setup, what a pass looks like and where failures are written.

    lua5.1 tools/check.lua                       # syntax, globals and bytecode
    lua5.1 tests/run.lua "<text>"                # only tests whose name contains the text
    lua5.1 tests/run.lua                         # every test (serial)
    WUBER_LUA=lua5.1 bash tools/suite-par.sh .   # the whole suite in parallel shards
    lua5.1 tools/layout-check.lua                # screens: nothing clipped or covered
    python scrub-check.py . --patterns scrub-patterns.public.txt   # no personal data in the tree
    python test_scrub_check.py                   # tests for the scrub checker itself

On Windows, see "Set up on Windows" in `AGENTS.md` (Lua 5.1 binaries, `WUBER_LUA`, and running `tools/suite-par.sh` in Git Bash, not WSL's bash).

Run `tools/check.lua` after every change and a filtered `tests/run.lua` while you work. Before you open a pull request, `bash tools/pr-checks.sh .` runs the light local gate (check.lua, the tests of the files you changed, the scrub check; a small change runs the scrub check only; see `AGENTS.md`, "Testing gate"). The hosted checks run the full suite, the layout check and the languages on every pull request, and if main goes red, fixing it comes before anything else is merged.

## How to work
- Issues are the work list. One issue per pull request.
- Branch names: `claude/<n>`, `author/<topic>` (n = the issue number). Make the branch in its own git worktree, not in your main checkout.
- Commit messages start with `#<issue>`, for example `#42 Stop the queue showing a driver twice`.
- While you work, `bash tools/quick-check.sh` runs only the tests your change touches (it does not replace the whole suite before a pull request). `tests/README.md` explains the fake game and what it cannot prove.
- Fix a bug test-first: write the test, see it fail, then fix.
- Generated files (`ARCHITECTURE.md`, the seed and flight blocks) are never regenerated or committed on a feature branch: the maintainer or lead does it after the last merge.
- A pull request says: what changed, the test that fails before and passes after, and anything not proven.
- Words that players see are never changed without the maintainer's approval (label `needs-author`).
- Never add paths, e-mail addresses, account ids, recordings, screenshots with names, or anything that starts an AI tool.
- No pushes to main, no force pushes, no tags or releases: those are the maintainer's.

## Translations
Wuber has translations for German, French, Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean, Simplified Chinese and Traditional Chinese. They are machine-made and not yet read by a native speaker, so corrections are welcome.
- To correct a text, edit the file for that language in `Wuber/Locales/` (`deDE.lua`, `frFR.lua`, `esES.lua`, `esMX.lua`, `ptBR.lua`, `ruRU.lua`, `koKR.lua`, `zhCN.lua`, `zhTW.lua`). Each line is `L["English text"] = "translation"`: change only the part after the equals sign, never the English key.
- Keep every `%s`, `%d` and colour code of the English, in the same kind and order, and use the shared words in [docs/localisation/GLOSSARY.md](docs/localisation/GLOSSARY.md).
- Check your file with `lua5.1 tools/i18n/i18n.lua check <locale>`; it must say 0 failures. [docs/localisation/README.md](docs/localisation/README.md) explains the files and the tools, and `docs/localisation/KEYS.md` lists every text and where it shows.
- To see a language in the game, play a client in that language (Wuber follows the game's language). "Show Wuber in English" in Settings, or `/wuber language off` and a `/reload`, shows English; `/wuber language on` goes back. Say in the pull request which language you checked and how.
- A new text players see goes through `W.L` or `W.Lf` in the code and needs all nine translations before it is merged.
- The names of cities, zones, towns and dungeons are the game's own, never translated by hand. Before you add or change a place or a language, read [docs/localisation/PLACE-NAMES.md](docs/localisation/PLACE-NAMES.md).

Read AGENTS.md and CODE-RULES.md for the code rules.
