# CODE-RULES.md: code and test rules for Wuber

Read AGENTS.md first. Its "Hard rules" (personal data, player text, secure clicks, addon messages, forbidden calls, payment, drivers, founders, Mages, public names) come before everything here and are not repeated.

## Find the module for a task

You almost never need to read more than one or two modules.
1. Open `ARCHITECTURE.md` (generated). Search it for the screen, event or `W.`/`UI.`/`DR.`/`D.` name. Each module lists its file, purpose, API, dependencies (Uses), late refs (Later), events, test and size.
2. Read only that module's file and its test (the `Test:` line). Its `Uses:` modules are only needed if you change something they export. The header at the top of each file is the contract; keep it true.
3. The intro of `ARCHITECTURE.md` explains layers and how modules talk.

## Hard rules for code

- **Lua 5.1.** No `goto`, no `//`, no integer division, no bit operators; use `unpack`, `loadstring`, `%` for modulo.
- **Locals: check.lua fails at 170 per chunk or function (warns at 150); the game's own limit is 200.** Lots of constants: put them in a table. Upvalues per function: fail at 60.
- **Read the game before logout, never at PLAYER_LOGOUT** (the game answers wrongly there), and treat saved data as preferences that may load empty: work state out again from the live game.
- **Never Scale-animate a frame that holds text.** Use alpha, translation, or width/height of non-text containers.
- **Forbidden in this client:** `COMBAT_LOG_EVENT_UNFILTERED` (register/unregister), `CombatLogGetCurrentEventInfo`, `C_Club.SendCharacterInvitation` (each pops "blocked from an action only available to the Blizzard UI") and the frame method `RegisterAllEvents`. check.lua fails on them, in Wuber and the lab addon, and the test harness raises on them. The one list is `tools/forbidden.lua` (it also holds Wuber's own mail rules); add new ones there.
- **Taint:** hook with `hooksecurefunc` / `HookScript`. Never replace Blizzard globals or insert into shared Blizzard tables or dropdowns.
- **Trust only the event's sender** of an addon message, never a name in the payload.
- **Once per player, not per window:** one person may run several game windows with separate SavedVariables. For anything automatic (auto-whispers, sync) only one window acts per target, and cooldowns persist in SavedVariables so a `/reload` does not reset them. Sync only between windows the player marks as their own accounts.
- **No user-visible mention of the old summoning addon.** No "ritual" in the TOC, in file or module names, or in any text the player can see. (Internal compatibility code that reads its saved data is the only exception.)
- **Wuber never mentions the lab addon** (the separate in-game test addon in `lab/`), in code, text or docs.
- Handlers run under `pcall` (`W.On`, `W.After`, `W.Safe`); API values go through `W.Plain/W.Str/W.Num`. No new globals except frames named `Wuber*`. Unknown numbers are hidden; estimates are labelled "about".
- **Player-facing wording:** short plain British English, every control has a tooltip (`T.Tip`). The word "free" is allowed everywhere, in the addon, every translation and all marketing: never strip, flag or test for it.

## Module rules

- One handle per file: `local Mod = W.Module("Area.Name", { deps })`; another module's table is only `W.Mod("Area.Name")`, named `<Last>Mod` (e.g. `BaseMod`).
- Bind imports at load only from modules in your dependency list (earlier in the TOC). Call modules that load LATER through their handle at run time, and list them under `Later:`.
- Nothing runs at load except locals, function definitions, table fields, `W.Module`/`W.Mod`, event registrations (`W.On`, `W.Listen`, `W.OnLogin`) and the short allow-list in `tools/check.lua`.
- Never copy `W.db`, `W.Char()`, `W.drivers`, `W.ride`, `W.incoming` or `W.SendStage` into a module-level local. A local that is reassigned and used elsewhere is a hook slot or accessor on `Mod`, never an exported value.
- Do not write into another module's table, except a hook slot its header lists (`sets X.y`).
- Tests replace many public names at run time: a call made through a table must stay a call through that table (and one through a local stays local).
- A module has no hard line cap (check.lua only warns, over 1,500 and over 2,000 lines). Split by job, when there is a natural seam, not by size: never split, squeeze or delete comments just to fit, and never blame the warning in a pull request.

## Add a new feature

One folder, `Wuber/Features/<Name>/`, that declares itself once: `docs/FEATURES.md`. `lua5.1 tools/features.lua --write` puts it in the load order and in the list behind the restart notice. The steps below are for a part of Wuber itself.

## Add a new module

1. Create `Wuber/<Folder>/<Name>.lua` starting with the header block (copy one: Module, Purpose, API, Internals, Uses, Later, Events, Standalone, Test, From), then `local _, W = ...` and `local Mod = W.Module("<Folder.Name>", { ...deps })`. The module name is the path with dots.
2. Add it to `Wuber/Wuber.toc` after every module it uses (Windows `\` separators), and to `tests/fixtures/toc-order.txt` in the same commit (a test compares the TOC to it). If it adds event handlers, mind handler order.
3. Write its test (the file named by `Test:`, `tests/<area>/<name>_test.lua`) and wire it like the others.
4. Give it a nil-safe fallback for a `/reload` with the old file list, its entry in `W.MissingParts` (`Wuber/UI/Commands.lua`) and a `docs/MODULE-GUIDE.md` entry.
5. Run `tools/check.lua`. The maintainer or lead regenerates `ARCHITECTURE.md` after the last merge (`lua5.1 tools/map.lua --write`).
6. Say in the pull request that players must restart the game once.

## Testing rules

- **Every fix gets a test that fails before and passes after.** Write and run the proof test before touching the addon code.
- A test must assert the promise, not the symptom: never assert a bug as the wanted result.
- Test both sides of every yes/no check. A secure-frame test clicks the named secure button (as the player would), never the plain frame under it. A missing helper is an error, never a silent fallback. Use two-window scenarios for anything networked or multibox-related.
- The fake game is a guess: a UI fix is not proven until it has been seen in the real game (the workflow skill, section 3).
- Tests that cover shared helpers or the fake game go in first, before the tests that depend on them.
- `lua5.1 tools/map.lua --check` fails if `ARCHITECTURE.md` is stale.
- The generated seed and flight blocks in `Core/Base.lua`, `Core/Flights.lua` and `Core/FlightPaths.lua` are never edited by hand between their markers. `tools/build-seeds.js` writes the seeds (test: `node tests/build-seeds.test.js`); the flight tool is not in this repository.
- The behaviour transcript (`tests/lib/transcript.lua`, `--compare-transcript`) is optional: the baseline file is not stored in this repository, so a comparison only runs where one has been made locally. A restructure must leave a transcript byte-identical.

## Commands and git

Commands: AGENTS.md, "Build and test". A new global read reported by check.lua is usually a lost local. What to run before a pull request: AGENTS.md, "Testing gate". Branches, commits and merging: AGENTS.md, "How work is organised" and "Git".
