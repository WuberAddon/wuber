# Releasing Wuber

Only the maintainer tags, uploads and publishes. Nobody else pushes a tag or makes a release.

## The fast way: one release branch and tools/release.sh (the maintainer, 4 Dec 2026)
1. **One branch per release.** Make `release/<x.y.z>` from main. Every fix for that release goes on it as its own commit (no pull request per fix). While building, run only the light gate after each fix: `bash tools/pr-checks.sh .` (check.lua, the tests of the changed files, scrub). Keep main inside the branch: merge main into it if main moved.
2. **Release cut before `tools/release.sh`:** Merge `main` in, move shipped `release/changes/*` files into `release/changes/released-<x.y.z>/`, write `release/CHANGELOG-<x.y.z>.md` and `docs/release-notes-<x.y.z>.md` from the change files (see "Changelog" below), and run `python tools/release-text-check.py --release` (0 hits) before running `tools/release.sh <x.y.z>`.
3. **Prepare, no chat in the middle:** `bash tools/release.sh <x.y.z>` (from PowerShell: `tools/release.ps1 <x.y.z>`; `--plan` shows the steps; `--private <list>` adds the private scrub list). It stops while a review says `Verdict: hold` for this version (a line `Hold lifted: <why>` in the same file closes it; `tools/release-holds.py`) or a pull request into the release branch is open, or while `Wuber/Core/Proof.lua` still holds the test key (`Mod.PUBLIC` must be the maintainer's own public number: `tools/vig-issue.py`). In this order:
   1. it sets the version (`## Version` in the TOC, `W.VERSION` in `Core/Base.lua`) and commits it FIRST; that commit is the release commit;
   2. it pushes the branch once and opens (or updates) the single release pull request;
   3. the hosted checks on that same commit are the proof: the whole suite, the layout check at three screen sizes, the nine languages. No local suite runs. With `--local-wide` it also runs, at the same time, the local full gate, always wide: `WUBER_SUITE_LOCK=<lock folder> bash tools/pr-checks.sh . --wide` (16 shards, never `--shards 4`);
   4. it waits by itself (`gh pr checks --watch`, then `all-checks` must say pass; with `--local-wide` also the local gate's exit code);
      A second push of the same release that changed only test files and texts since the push before runs no layout job again: those jobs never read such a file. The run leans on the layout jobs of the earlier push (`tools/ci-reuse.py`; the suite and the quick check of the changed files always run whole). `release.sh` asks for that proof itself, for the exact commit, before READY and again before the merge; the answer, with the earlier run and its commit, is in `TESTED.txt` (`layout=`) and in the pull request. No proof: it stops.
   5. only when that passed it builds, from that exact commit, the zip (`make_release_zip.py --version <x.y.z> --smoke`), its sha256, the release notes and the CurseForge texts, in `../wuber-release/<x.y.z>/` (outside the repository), with `TESTED.txt` naming the commit.
   No second commit is pushed after the checks start unless a check failed. A failure stops the script with one plain line (`release: STOP: ...`) saying what failed; fix it on the branch and run the script again. The script never merges, tags or releases.
4. **The maintainer says yes.** Then: `bash tools/release.sh <x.y.z> --ship`. It checks the pull request is still on the tested commit with every check green and that main has not moved, merges it with a merge commit (never a bypass), checks that the merged main commit has exactly the tested tree (if not it stops and tags nothing), tags `v<x.y.z>` on that merged main commit, and builds the zip from the tag into `../wuber-release/<x.y.z>/ship/` (every file the same as in the tested zip). **Never build the zip players get from a commit that is not on main**: this order keeps main and what ships the same.
5. Upload and publish as in "Publish" below (the maintainer).

Hosted checks that have not started 15 minutes after the push: the script stops. Run it again with `--local-wide`: it waits for the local wide gate and then stops with its result; the release pull request may then merge on that wide local suite on that exact commit, after the maintainer's yes to merge without the hosted checks (the CI-outage rule), recorded with the commit, the suite line and the time.

The sections below are the detail of each step and the old manual way.

## Before you start
1. (Manual way.) Every pull request for the release is merged. `main` is green locally: `lua5.1 tools/check.lua`, the whole suite (`WUBER_LUA=lua5.1 bash tools/suite-par.sh .`), `lua5.1 tools/layout-check.lua`, and the scrub check `python scrub-check.py . --patterns scrub-patterns.public.txt` with 0 hits.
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
1. Create the GitHub release from the tag with the zip `Wuber-<x.y.z>.zip` and the player part of the changelog only (maintainer only): `gh release create v<x.y.z> <zip> --notes-file ../wuber-release/<x.y.z>/github-release-<x.y.z>.md`. `tools/release.sh` writes that file with `python tools/release-body.py <x.y.z>` (everything after the first `---` line of `docs/release-notes-<x.y.z>.md`). Never pass `docs/release-notes-<x.y.z>.md` itself: its top is the CurseForge paste instructions, and the release body is also what `.github/workflows/discord-release.yml` posts to Discord (built by `tools/discord-release-message.py`; preview it with `python tools/discord-release-message.py --notes docs/release-notes-<x.y.z>.md --name "Wuber <x.y.z>" --url <release url>`). Only the player part of the release text is published: see "Everything public is for players only" in `AGENTS.md`. The Discord welcome version and the roadmap's "Out now" section update themselves after the release post (`.github/workflows/discord-info.yml`); after each release a job also reads the Discord FAQ and how-to posts against the notes and edits them by hand-judgement where the release changed what they say.
2. The addon sites: publishing the GitHub release starts the workflow `addon-hosts` (`.github/workflows/addon-hosts.yml`, `tools/upload-hosts.py`), which uploads the release to CurseForge automatically, so do not upload the zip to CurseForge by hand (that would make a duplicate file). It sends that same zip, byte for byte, with `docs/release-notes-<x.y.z>.md` as the changelog, to every site that is set up: CurseForge (secret `CF_API_KEY`), Wago Addons (`WAGO_API_TOKEN`) and WoWInterface (`WOWI_API_TOKEN`), each with its project id (`## X-Curse-Project-ID`, `## X-Wago-ID`, `## X-WoWI-ID` in `Wuber/Wuber.toc`, or the repository variables `CURSE_PROJECT_ID`, `WAGO_PROJECT_ID`, `WOWI_ADDON_ID`). A site with no secret is skipped. Check the run's summary (Actions, `addon-hosts`): one line per site, "uploaded" or "skipped". A site that is not set up yet: upload the zip and the changelog there by hand.
   A dry run for any release: Actions, `addon-hosts`, "Run workflow", the tag, "Dry run" ticked: every check and version look-up, nothing sent. Unticked, it uploads that release to the sites chosen in "Sites" (for example only `wago` after setting Wago up), so never untick it for a site that already has the release.
3. Paste `release/curseforge-page.html` on CurseForge if the page changed (the page text is not uploaded by the workflow).
4. Check the CurseForge page (https://www.curseforge.com/wow/addons/wuber) links to this repository and that the download installs. Every release's player text (the GitHub release body, the changelog box text and the warm draft) ends with a link to that page; `tools/release-body.py` and `tools/release-warm.py` add it and `tools/release.sh` stops if it is missing.
5. If the release added or removed a code file, add its pack to the /reload proof in the next pull request: `python tools/reload-pack.py --add <x.y.z>` and the steps in `docs/RELOAD-PROOF.md`, "Adding a release". Until then the hosted checks name the missing pack, and the next release branch fails on it.

## Placeholders to fill before publishing
- `docs/curseforge-page.md`, the block marked SOURCE-LINK-PLACEHOLDER: replace it with the link to the new public repository (source code and bug reports) once the maintainer has made it. The old repository is private, so no link to it goes on the page. Do not publish the page while the marked line is still there.
- Check every other link on the page opens (OpenMap), and add no forum link unless the maintainer has checked it.

