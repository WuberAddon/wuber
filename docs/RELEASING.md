# Releasing Wuber

Only the maintainer tags, uploads and publishes. Nobody else pushes a tag or makes a release.

## Before you start
1. Every pull request for the release is merged. `main` is green locally: `lua5.1 tools/check.lua`, the whole suite (`WUBER_LUA=lua5.1 bash tools/suite-par.sh .`), `lua5.1 tools/layout-check.lua`, and the scrub check `python scrub-check.py . --patterns scrub-patterns.public.txt` with 0 hits.
   Also check that every closed bug issue has a test or a ledger line: the `--issues` run in `docs/KNOWN-BUGS.md` ("Closed bug issues") must say 0 problems.
   Languages: the full layout run includes the languages pass (nine languages, the font models of `tests/lib/locale_fonts.lua`), and the suite includes the localisation tests (`tests/localisation/`, `lng_offline_test.lua` among them). Both must be green. No in-game language run is needed unless the offline language checks report a new font or script. Then run the Lab's Auto round on one client in one language (deDE or ruRU) and switch to English and back: only after a change of Wuber's fonts, the `Tokens.lua` font code or `Locale.Font`. Details: `tools/README.md`, "Languages: the offline checks".
2. Regenerate the generated files once, after the last merge: `lua5.1 tools/map.lua --write` (ARCHITECTURE.md), then `lua5.1 tools/map.lua --check` must pass.
3. Play-test the build in the real game (the checks cannot show everything; see tests/README.md, "What tests cannot prove"). A language round is not part of it unless the offline language checks said so (see step 1).

## Issues: labels and closing fixed issues

Labels on issues (created in the repository; nobody else's issue labels are changed by this):
- `confirmed`: a failing test or a real game recording shows the bug.
- `has-pr`: a pull request for the issue is open.
- `fix-merged`: the fix is on `main`, but no release has it yet.
- `released:v<version>`: the fix is in that release (one label per version, created when the release is prepared).
- `needs-info`: the report is missing what is needed to reproduce it.
- `known-issue`: a real bug that is not planned for a fix yet; it is listed in `docs/KNOWN-BUGS.md`.

The `google` label means the work is assigned to another contributor. Do not change its meaning or use it for anything else.

**Before publishing:** close every issue whose fix is in this release, before the release is published. For each one, add the label `released:v<version>` (create it if it does not exist), close the issue as completed, and write one line that names the version, for example "Fixed in v2.4.4." Issues still labelled `fix-merged` after that have a fix on `main` that is not in this release.

## Changelog
0. Every pull request may carry its own changelog line: one file `release/changes/<pull request number>.md` (format in `release/changes/README.md`). `python tools/release-warm.py` turns those files into `release/DRAFT-CHANGELOG-<version>.md` and `release/DRAFT-PLAYER-TEXT-<version>.md` and regenerates the map (`--out DIR` writes them elsewhere and leaves the checkout alone; `--check` only checks the files). The drafts are the start of steps 1 and 3; after the release, the released change files are moved out of `release/changes/`.
1. Write `release/CHANGELOG-<version>.md`: what changed for players, in plain words, newest first. Say if new files were added (then: exit the game completely and start it again; `/reload` is not enough) and list them.
2. Describe nothing about price. No personal names, paths, job or process numbers. `python tools/release-text-check.py --release` checks the changelog, the release notes and the CurseForge page text (size claims such as "biggest update", hype words, comparisons with other addons, price wording, other addons' names, job numbers, drive paths, e-mail addresses) and must say 0 hits; the rules are in `tools/release-text-rules.txt`. Add `--patterns <private list>` to include the private word list (its hits never print the matched text). CI runs the same check on every pull request, and on the pull request's title and text.
3. Update `docs/curseforge-page.md` (the page and its short description) and `release/curseforge-page.html` if the page text changes, and put the changelog text for the CurseForge changelog box in `docs/release-notes-<version>.md` (a new file per version).

## Commit and branch text
`git config core.hooksPath tools/hooks` turns on two hooks that run the same public-text check: `commit-msg` (the message) and `pre-push` (the branch name, which must look like `claude/<words>`, `author/<words>` or `google/<words>`, and every commit being pushed). Set `WUBER_TEXT_PATTERNS` to the private word list file to check that list too.

## Tag and zip
1. Set the version in `Wuber/Wuber.toc` (`## Version`) and `W.VERSION` in `Wuber/Core/Base.lua` (the zip tool can stamp both into the zip's copy from a `-dev` version).
2. Tag the release commit `v<version>` (maintainer only).
3. Build the zip from the tag: `python tools/make_release_zip.py --version <version> --smoke v<version> Wuber-<version>.zip` (the `--smoke` part unpacks the zip into an empty folder, checks that every TOC carries the version and every listed file is there and compiles, and loads the unpacked addon in the fake game; it needs lua5.1 or `WUBER_LUA`). It builds from committed files only, checks the TOC and version, refuses personal words, e-mail addresses and local paths, and checks that every file the TOC lists is in the zip.
4. Unzip it into a clean `Interface\AddOns` and start the game once to see Wuber load without errors.

## What is NOT shipped
The zip holds the folder `Wuber/` only. These stay in the repository and never go in the release:
- `tests/`, `tools/`, `lab/` (the in-game test addon), `docs/`, `brand/`, `release/`, `.github/`
- `ARCHITECTURE.md`, `AGENTS.md`, `ROLES.md`, `CODE-RULES.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `README.md`
- `tools/RitualRides/` (a retired stub), scrub tools and patterns, anything generated under `tests/out/`
- Large logo art in `brand/` and test copies of textures under `tests/`

## Publish
1. Upload the zip and the changelog to CurseForge (maintainer only), and paste `release/curseforge-page.html` if the page changed.
2. Create the GitHub release from the tag with the same zip and changelog.
3. Check the CurseForge page links to this repository and that the download installs.

## Placeholders to fill before publishing
- `docs/curseforge-page.md`, the block marked SOURCE-LINK-PLACEHOLDER: replace it with the link to the new public repository (source code and bug reports) once the maintainer has made it. The old repository is private, so no link to it goes on the page. Do not publish the page while the marked line is still there.
- Check every other link on the page opens (OpenMap), and add no forum link unless the maintainer has checked it.

