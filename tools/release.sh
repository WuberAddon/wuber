#!/bin/bash
# tools/release.sh: one release, start to finish, with no chat in the middle (the maintainer, 4 Dec 2026: the faster release workflow).
#
#   bash tools/release.sh <x.y.z> [--private FILE] [--out DIR] [--remote NAME] [--local-wide] [--plan]   prepare: everything up to the maintainer's yes
#   bash tools/release.sh <x.y.z> --ship [--out DIR] [--remote NAME] [--plan]                  ship: only after the maintainer's yes
#   powershell -File tools/release.ps1 <x.y.z> [...]                                           the same from PowerShell (Git Bash)
#
# One branch per release: release/<x.y.z>, made from main; every fix for the release goes on it (no pull request per fix), each checked
# with the light gate only (bash tools/pr-checks.sh .). Run this script on that branch, in a clean checkout, when the branch is done.
#
# PREPARE, in this order (each step stops the script with ONE plain line "release: STOP: ..." when it fails; nothing after it runs):
#   1. checks: the branch is release/<x.y.z>, nothing uncommitted, main is inside the branch (else merge main first: the tested tree must
#      be the tree main gets), no tag v<x.y.z> yet, and the release texts are committed: release/CHANGELOG-<x.y.z>.md and
#      docs/release-notes-<x.y.z>.md. And nothing open says hold (tools/release-holds.py: a review with "Verdict: hold" for this version
#      without a "Hold lifted:" line, in WUBER_HOLD_DIR / git config wuber.holdDir or release/, or an open pull request into this
#      branch). It is asked again just before READY and at the start of --ship. And Wuber/Core/Proof.lua holds the maintainer's public
#      number, not the test key (tools/vig-issue.py release-check).
#      Then the current Pioneer Drivers (tools/pioneer-list.py: Wuber/Core/PioneerList.lua from the service, every name checked), one
#      commit when the list changed. No answer, or an odd one: the list of the last release stays, it says so, and the release goes on.
#   2. the version bump: ## Version in every Wuber/*.toc and W.VERSION in Wuber/Core/Base.lua, one commit "Release <x.y.z>: set the
#      version" (none when they already say it). That commit is the release commit; nothing is committed after it.
#   3. ONE push of the branch and ONE release pull request into main (opened, or its text updated). Its text carries the line
#      "release-gate: running on <commit>", which tools/pr-gate-check.py accepts for a release/<x.y.z> branch.
#   4. THE PROOF: the hosted checks on that commit (the whole suite, the layout check at three screen sizes, the nine languages), all of
#      them green and "all-checks" among them (the maintainer, 9 Dec 2026: the heavy work runs on GitHub, not on this PC). No local
#      suite runs by default. --local-wide ALSO runs the local full gate AT THE SAME TIME, always wide: WUBER_SUITE_LOCK=<lock> bash
#      tools/pr-checks.sh . --wide (16 shards, holding the suite lock; never --shards 4), and the script waits for both.
#      Hosted checks that have not started 15 minutes after the push (RELEASE_START_WAIT seconds) stop the script (with --local-wide
#      after the local gate ends, with its result: the CI-outage rule of docs/RELEASING.md then decides).
#      The second push of a release that changed only test files and texts since the first runs no layout job again: it leans on those of the
#      earlier push (tools/ci-reuse.py says when). The script asks that tool itself, for the exact commit, and stops when neither this
#      commit's own run nor such an earlier one proves the layout; the answer names the run and its commit (TESTED.txt, layout=...).
#   5. green: the pull request text gets "release-gate: PASS on <commit>" (with --local-wide also "pr-checks: PASS (full gate)"), then LAST, from that exact
#      commit: the zip (tools/make_release_zip.py --version <x.y.z> --smoke <commit>), its sha256, the release notes and the CurseForge
#      texts (git show <commit>:<file>), the GitHub release body github-release-<x.y.z>.md (tools/release-body.py: only the part of
#      docs/release-notes-<x.y.z>.md after its first "---" line, never the CurseForge paste instructions), checked by tools/release-text-check.py, in the out folder (default ../wuber-release/<x.y.z>,
#      outside the repository), with TESTED.txt (commit, tree, pull request, gate lines, time).
#   It never pushes a second commit after the checks start, and never merges, tags, uploads or releases.
#
# SHIP (--ship), run only after the maintainer's yes:
#   1. TESTED.txt from prepare; the pull request is open, its head is still the tested commit and every check on it is green, the layout
#      proven for that commit (asked again);
#      main has not moved past the tested commit (else: merge main, run prepare again); no tag v<x.y.z> yet.
#   2. merges the release pull request into main with a merge commit (gh pr merge --merge --match-head-commit <commit>; never --admin,
#      never a bypass).
#   3. the merged main commit must be on main and its TREE must be identical to the tested commit's tree; if not it stops and says so
#      (nothing is tagged).
#   4. tags v<x.y.z> on that merged main commit (an annotated tag) and pushes the tag.
#   5. builds the zip FROM THE TAG (so from main: never ship a zip built from a commit that is not on main), with its sha256, in
#      <out>/ship/, and checks that every file in it is byte for byte the file in the tested zip.
#   Creating the GitHub release stays the maintainer's (publishing it triggers addon-hosts to upload the zip to CurseForge automatically; never hand-upload a duplicate); the release body is <out>/github-release-<x.y.z>.md
#   (gh release create v<x.y.z> <zip> --notes-file <out>/github-release-<x.y.z>.md), never docs/release-notes-<x.y.z>.md itself.
#
# --plan prints the steps with the names filled in and runs nothing. --private FILE: the private scrub list for the gate and the text
# check (default WUBER_PRIVATE_PATTERNS). The suite lock: WUBER_SUITE_LOCK, else a shared folder in the system temp folder.
# For tests: RELEASE_GH (the gh command), RELEASE_PIONEERS (a command run instead of python tools/pioneer-list.py), RELEASE_GATE (a shell command run instead of the --local-wide gate), RELEASE_ZIP (a command run instead
# of python tools/make_release_zip.py, same arguments), RELEASE_LAYOUT_PROOF (a command run
# instead of python tools/ci-reuse.py, same arguments), RELEASE_POLL (seconds between looks, default 15), RELEASE_START_WAIT (900).
# Exit 0: done (prepare: READY line; ship: SHIPPED line). Exit 1: stopped (the STOP line says why). Exit 2: bad usage.
if [ "$1" = "--help" ] || [ -z "$1" ]; then awk 'NR > 1 && /^#/ { print; next } NR > 1 { exit }' "$0"; exit 0; fi
ver=""; ship=0; plan=0; localwide=0; remote=origin; out=""; private="${WUBER_PRIVATE_PATTERNS:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --ship) ship=1 ;;
    --plan) plan=1 ;;
    --local-wide) localwide=1 ;;
    --private) private="$2"; shift ;;
    --out) out="$2"; shift ;;
    --remote) remote="$2"; shift ;;
    -*) echo "release: unknown option $1 (--help)"; exit 2 ;;
    *) [ -n "$ver" ] && { echo "release: one version only (got $ver and $1)"; exit 2; }; ver="$1" ;;
  esac
  shift
done
[[ "$ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "release: the version is x.y.z, e.g. 2.5.3 (got '$ver')"; exit 2; }
say() { echo "release: $*"; }
die() { echo "release: STOP: $*"; exit 1; }
GH="${RELEASE_GH:-gh}"
PY="${PYTHON:-python}"
POLL="${RELEASE_POLL:-15}"
START_WAIT="${RELEASE_START_WAIT:-900}"
branch="release/$ver"
top=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "release: run it inside the repository"; exit 2; }
cd "$top" || exit 2
[ -n "$out" ] || out="$(cd .. && pwd)/wuber-release/$ver"
lock="${WUBER_SUITE_LOCK:-${TMPDIR:-${TEMP:-/tmp}}/wuber-suite-lock}"
gate_line="WUBER_SUITE_LOCK=$lock bash tools/pr-checks.sh . --wide${private:+ --private <private list>}"
[ -n "$RELEASE_GATE" ] && gate_line="$RELEASE_GATE (RELEASE_GATE)"

if [ "$plan" = 1 ]; then
  if [ "$ship" = 0 ]; then
    say "plan prepare $ver on $branch (out: $out)"
    say "plan 1 checks: on $branch, clean, $remote/main inside the branch, no tag v$ver, release/CHANGELOG-$ver.md and docs/release-notes-$ver.md committed, no test key in Wuber/Core/Proof.lua"
    say "plan 1b the current Pioneer Drivers into Wuber/Core/PioneerList.lua (tools/pioneer-list.py), one commit when it changed; no answer keeps the last list"
    say "plan 2 bump: ## Version $ver in Wuber/*.toc and W.VERSION in Wuber/Core/Base.lua, commit 'Release $ver: set the version' (the release commit)"
    say "plan 3 push $branch once to $remote; open or update the one release pull request into main"
    if [ "$localwide" = 1 ]; then
      say "plan 4 at the same time on that commit: the hosted checks (gh pr checks --watch) and the local gate: $gate_line"
    else
      say "plan 4 the hosted checks on that commit are the proof (gh pr checks --watch, all-checks green); no local suite (--local-wide runs it too)"
    fi
    say "plan 5 green: from that commit the zip (make_release_zip.py --version $ver --smoke), sha256, release notes, CurseForge texts, github-release-$ver.md (tools/release-body.py) in $out"
    say "plan never: a second push, a merge, a tag, an upload or a release"
  else
    say "plan ship $ver (out: $out)"
    say "plan 1 checks: TESTED.txt, pull request open with the tested commit as head, every check green, $remote/main inside it, no tag v$ver"
    say "plan 2 merge the release pull request into main: gh pr merge --merge --match-head-commit <tested commit> (never --admin)"
    say "plan 3 the merged main commit's tree must equal the tested commit's tree, else stop"
    say "plan 4 tag v$ver on the merged main commit and push the tag"
    say "plan 5 the zip from v$ver with its sha256 in $out/ship, every file byte for byte the tested zip's"
  fi
  exit 0
fi

sha256() { "$PY" -c 'import hashlib,sys,os; p=sys.argv[1]; print(hashlib.sha256(open(p,"rb").read()).hexdigest() + "  " + os.path.basename(p))' "$1"; }
build_zip() { # <ref> <zip path>
  if [ -n "$RELEASE_ZIP" ]; then bash -c "$RELEASE_ZIP"' "$@"' release-zip --version "$ver" --smoke "$1" "$2"; else "$PY" tools/make_release_zip.py --version "$ver" --smoke "$1" "$2"; fi
}
# the layout jobs of <commit>: done by its own hosted run, or by the run of an earlier push that stands for it. Main's copy of the tool judges.
layout_proof() { # <commit> -> one line; exit 1: not proven (the line says why)
  local tool="$out/ci-reuse.py" i line code=1
  [ -n "$RELEASE_LAYOUT_PROOF" ] || git show "$remote/main:tools/ci-reuse.py" > "$tool" 2>/dev/null || cp tools/ci-reuse.py "$tool" || return 1
  for i in 1 2 3 4; do # (a run says "success" a moment after its last check does)
    if [ -n "$RELEASE_LAYOUT_PROOF" ]; then line=$(bash -c "$RELEASE_LAYOUT_PROOF"' "$@"' layout-proof prove --branch "$branch" --commit "$1" 2>"$out/layout-proof.txt"); code=$?
    else line=$(REUSE_REMOTE="$remote" RELEASE_GH="$GH" "$PY" "$tool" prove --branch "$branch" --commit "$1" 2>"$out/layout-proof.txt"); code=$?; fi
    [ "$code" = 0 ] && break
    [ "$i" = 4 ] || sleep "$POLL"
  done
  printf '%s\n' "$line" | tr -d '\r' | tail -n 1
  return "$code"
}
pr_number() { "$GH" pr list --head "$branch" --base main --state open --json number -q '.[0].number' 2>/dev/null | tr -d '\r' | head -n 1; }
pr_head() { "$GH" pr view "$1" --json headRefOid -q .headRefOid 2>/dev/null | tr -d '\r'; }
mkdir -p "$out" || die "cannot make the out folder $out"
# nothing open may say "hold" (17 Dec 2026: 2.7.4 was called READY with a hold verdict and its repair pull request open)
no_holds() {
  local h code
  "$GH" pr list --base "$branch" --state open --json number,title > "$out/open-into-release.json" 2>/dev/null || die "gh pr list --base $branch failed: cannot tell whether a fix for $ver is still open"
  h=$("$PY" tools/release-holds.py "$ver" --prs "$out/open-into-release.json" 2>&1); code=$?
  h=$(printf '%s\n' "$h" | tr -d '\r')
  printf '%s\n' "$h" | grep -E '^(open|note): ' | sed 's/^/release: /'
  [ "$code" = 0 ] && return 0
  [ "$code" = 1 ] && die "$ver is not ready: $(printf '%s\n' "$h" | grep -c '^open: ') open hold(s), listed above; merge or close the pull request, or write \"Hold lifted: <why>\" into the review once its fault is fixed"
  die "cannot tell whether a hold is open for $ver: $(printf '%s\n' "$h" | tail -n 1)"
}

if [ "$ship" = 0 ]; then
  # 1. checks
  cur=$(git symbolic-ref --short -q HEAD)
  [ "$cur" = "$branch" ] || die "this checkout is on '$cur', not $branch (git switch -c $branch $remote/main, put the release's fixes on it, then run this again)"
  [ -z "$(git status --porcelain --untracked-files=no)" ] || die "uncommitted changes in $top: commit them on $branch first"
  git fetch -q "$remote" main --tags 2>/dev/null || die "git fetch $remote failed"
  git merge-base --is-ancestor "$remote/main" HEAD || die "$branch is behind $remote/main: merge $remote/main into it first, so the tested tree is the tree main gets"
  git rev-parse -q --verify "refs/tags/v$ver" >/dev/null && die "the tag v$ver already exists: a released number is never used again"
  for f in "release/CHANGELOG-$ver.md" "docs/release-notes-$ver.md"; do
    git ls-files --error-unmatch "$f" >/dev/null 2>&1 || die "$f is not committed on $branch: write and commit it first"
  done
  h=$("$PY" tools/vig-issue.py release-check . 2>&1) || die "$ver may not go out: $(printf '%s\n' "$h" | tail -n 1 | tr -d '\r')"
  no_holds
  # the Pioneer Drivers of today; whatever goes wrong with them, the last release's list stays and the release goes on
  if [ -f Wuber/Core/PioneerList.lua ]; then
    PYTHONIOENCODING=utf-8 bash -c "${RELEASE_PIONEERS:-\"$PY\" tools/pioneer-list.py}" 2>&1 | tr -d '\r' | sed 's/^/release: /'
    if [ "${PIPESTATUS[0]}" != 0 ]; then
      git checkout -q -- Wuber/Core/PioneerList.lua
      say "NOTE: this release carries the Pioneer list of the last one (run tools/pioneer-list.py by hand to see why)"
    elif [ -n "$(git status --porcelain --untracked-files=no)" ]; then
      git add Wuber/Core/PioneerList.lua && git commit -q -m "The Pioneer Drivers of today" || die "the commit of the Pioneer list failed"
    fi
  fi
  # 2. the version bump
  shopt -s nullglob
  for t in Wuber/*.toc; do sed -i -E "s/^(## Version:)[^\r]*/\1 $ver/" "$t"; done
  sed -i -E "s/^(W\.VERSION = \")[^\"]*(\")/\1$ver\2/" Wuber/Core/Base.lua
  grep -q "^W\.VERSION = \"$ver\"" Wuber/Core/Base.lua || die "Wuber/Core/Base.lua has no line W.VERSION = \"...\" to set"
  if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    git add -u Wuber && git commit -q -m "Release $ver: set the version" || die "the version commit failed"
    say "version $ver set and committed"
  else
    say "version already $ver"
  fi
  sha=$(git rev-parse HEAD); tree=$(git rev-parse "HEAD^{tree}")
  # 3. one push, one pull request
  git push -q "$remote" "HEAD:refs/heads/$branch" || die "git push of $branch failed (never forced: if the branch moved on $remote, look at it first)"
  say "pushed $branch at $sha"
  bodyf="$out/pr-body.md"
  {
    echo "Release $ver."
    echo
    echo "What changed for players: release/CHANGELOG-$ver.md; the CurseForge changelog: docs/release-notes-$ver.md."
    echo
    echo "Release commit: $sha"
    if [ "$localwide" = 1 ]; then
      echo "release-gate: running on $sha (the hosted checks and the local wide suite, 16 shards, on the same commit; tools/release.sh)"
    else
      echo "release-gate: running on $sha (the hosted checks on this commit are the proof; tools/release.sh)"
    fi
    echo
    echo "Merge, tag and upload only after the maintainer's yes, with: bash tools/release.sh $ver --ship"
  } > "$bodyf"
  n=$(pr_number)
  if [ -z "$n" ]; then
    "$GH" pr create --base main --head "$branch" --title "Release $ver" --body-file "$bodyf" >/dev/null || die "gh pr create failed"
    n=$(pr_number)
    [ -n "$n" ] || die "the release pull request was not found after gh pr create"
    say "opened pull request #$n"
  else
    "$GH" pr edit "$n" --body-file "$bodyf" >/dev/null || die "gh pr edit #$n failed"
    say "updated pull request #$n"
  fi
  echo "$n" > "$out/pr.txt"
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do [ "$(pr_head "$n")" = "$sha" ] && break; sleep 5; done
  [ "$(pr_head "$n")" = "$sha" ] || die "pull request #$n does not show $sha as its head"
  # 4. the hosted checks on $sha (the proof), and with --local-wide the local wide gate at the same time
  rm -f "$out/gate.code" "$out/hosted.code" "$out/TESTED.txt"
  gpid=""
  if [ "$localwide" = 1 ]; then
    ( if [ -n "$RELEASE_GATE" ]; then bash -c "$RELEASE_GATE"; else WUBER_SUITE_LOCK="$lock" bash tools/pr-checks.sh . --wide ${private:+--private "$private"}; fi > "$out/gate.txt" 2>&1
      echo $? > "$out/gate.code" ) &
    gpid=$!
    say "local wide gate started (pid $gpid, log $out/gate.txt)"
  fi
  ( waited=0
    while :; do
      c=$("$GH" pr checks "$n" --json name -q length 2>/dev/null | tr -d '\r')
      [[ "$c" =~ ^[0-9]+$ ]] && [ "$c" -gt 0 ] && break
      [ "$waited" -ge "$START_WAIT" ] && { echo "no hosted checks $waited s after the push" > "$out/hosted.txt"; echo 3 > "$out/hosted.code"; exit 0; }
      sleep "$POLL"; waited=$((waited + POLL))
    done
    # the watch ends when no listed check is pending; it only counts once all-checks (the job that needs every other) says pass
    while :; do
      "$GH" pr checks "$n" --watch --interval 30 > "$out/hosted.txt" 2>&1
      wcode=$?
      [ "$wcode" != 0 ] && break
      all=$("$GH" pr checks "$n" --json name,bucket -q '.[] | select(.name == "all-checks") | .bucket' 2>/dev/null | tr -d '\r' | head -n 1)
      [ "$all" = pass ] && break
      [ "$waited" -ge "$START_WAIT" ] && { echo "all-checks never passed (it says: ${all:-not listed})" >> "$out/hosted.txt"; wcode=4; break; }
      sleep "$POLL"; waited=$((waited + POLL))
    done
    echo "$wcode" > "$out/hosted.code" ) &
  hpid=$!
  gdone=0; hdone=0; gsum=""
  if [ "$localwide" = 1 ]; then
    say "waiting for the hosted checks of #$n and the local gate"
  else
    say "waiting for the hosted checks of #$n (the proof; no local suite)"
    gdone=1
  fi
  while [ "$gdone" = 0 ] || [ "$hdone" = 0 ]; do
    if [ "$gdone" = 0 ] && [ -f "$out/gate.code" ]; then
      gdone=1; gcode=$(cat "$out/gate.code")
      gsum=$(grep -E '^pr-checks: mode=' "$out/gate.txt" | tail -n 1 | tr -d '\r')
      if [ "$gcode" != 0 ]; then kill "$hpid" 2>/dev/null; die "the local wide gate failed on $sha: ${gsum:-exit $gcode, no summary line} (log: $out/gate.txt)"; fi
      say "local wide gate passed: $gsum"
    fi
    if [ "$hdone" = 0 ] && [ -f "$out/hosted.code" ]; then
      hdone=1; hcode=$(cat "$out/hosted.code")
      if [ "$hcode" = 3 ] && [ "$localwide" = 0 ]; then
        die "the hosted checks of #$n had not started $START_WAIT s after the push: run this again once GitHub is back, or with --local-wide (the CI-outage rule in docs/RELEASING.md)"
      fi
      if [ "$hcode" = 4 ]; then
        [ -n "$gpid" ] && kill "$gpid" 2>/dev/null
        die "all-checks did not pass on #$n ($sha): see gh pr checks $n"
      fi
      if [ "$hcode" = 3 ]; then
        wait "$gpid"; gcode=$(cat "$out/gate.code" 2>/dev/null)
        gsum=$(grep -E '^pr-checks: mode=' "$out/gate.txt" | tail -n 1 | tr -d '\r')
        die "the hosted checks of #$n had not started $START_WAIT s after the push (local wide gate on $sha: ${gsum:-exit $gcode}); the CI-outage rule in docs/RELEASING.md decides"
      fi
      if [ "$hcode" != 0 ]; then
        failed=$("$GH" pr checks "$n" --json name,bucket -q '.[] | select(.bucket == "fail" or .bucket == "cancel") | .name' 2>/dev/null | tr -d '\r' | paste -sd, -)
        [ -n "$gpid" ] && kill "$gpid" 2>/dev/null
        die "hosted checks failed on #$n ($sha): ${failed:-see gh pr checks $n}"
      fi
      say "hosted checks passed on #$n"
    fi
    if [ "$gdone" = 0 ] || [ "$hdone" = 0 ]; then sleep "$POLL"; fi
  done
  wait 2>/dev/null
  [ "$(git rev-parse HEAD)" = "$sha" ] && [ -z "$(git status --porcelain --untracked-files=no)" ] || die "the checkout changed while the checks ran: it is no longer $sha"
  [ "$(pr_head "$n")" = "$sha" ] || die "pull request #$n moved off $sha while the checks ran: run this again"
  layout=$(layout_proof "$sha") || die "the hosted checks of $sha are green, but its layout is not proven: ${layout:-no answer} (log: $out/layout-proof.txt)"
  say "layout: $layout"
  # 5. last: the texts and the zip, from that exact commit
  {
    sed '/^release-gate: running on /d' "$bodyf"
    if [ "$localwide" = 1 ]; then
      echo "pr-checks: PASS (full gate)"
      echo "$gsum"
      echo "release-gate: PASS on $sha (hosted checks and the local wide suite)"
    else
      echo "release-gate: PASS on $sha (the hosted checks)"
    fi
    case "$layout" in leans*) echo "layout checks: $layout" ;; esac
  } > "$bodyf.done"
  "$GH" pr edit "$n" --body-file "$bodyf.done" >/dev/null || say "note: could not update the text of #$n (the checks passed anyway)"
  zip="$out/Wuber-$ver.zip"
  build_zip "$sha" "$zip" > "$out/zip.txt" 2>&1 || die "the zip build from $sha failed: $(tail -n 1 "$out/zip.txt" | tr -d '\r') (log: $out/zip.txt)"
  sha256 "$zip" > "$zip.sha256"
  git show "$sha:release/CHANGELOG-$ver.md" > "$out/CHANGELOG-$ver.md"
  git show "$sha:docs/release-notes-$ver.md" > "$out/curseforge-changelog-$ver.md"
  "$PY" tools/release-body.py --file "$out/curseforge-changelog-$ver.md" --out "$out/github-release-$ver.md" || die "tools/release-body.py could not make the GitHub release body from docs/release-notes-$ver.md"
  grep -q 'https://www.curseforge.com/wow/addons/wuber' "$out/github-release-$ver.md" || die "the GitHub release body for $ver does not end with the CurseForge link"
  texts=("$out/CHANGELOG-$ver.md" "$out/curseforge-changelog-$ver.md" "$out/github-release-$ver.md")
  for f in docs/curseforge-page.md release/curseforge-page.html; do
    if git cat-file -e "$sha:$f" 2>/dev/null; then git show "$sha:$f" > "$out/$(basename "$f")"; texts+=("$out/$(basename "$f")"); fi
  done
  "$PY" tools/release-text-check.py --files "${texts[@]}" ${private:+--patterns "$private"} > "$out/text-check.txt" 2>&1 || die "the release texts from $sha fail the public-text check (log: $out/text-check.txt)"
  no_holds
  proof="the hosted checks"; [ "$localwide" = 1 ] && proof="the hosted checks and the local wide gate"
  [ "$localwide" = 1 ] || gsum="hosted checks only (no local suite)"
  {
    echo "version=$ver"; echo "commit=$sha"; echo "tree=$tree"; echo "pr=$n"; echo "gate=$gsum"
    echo "hosted=pass"; echo "layout=$layout"; echo "zip=$(cut -d' ' -f1 "$zip.sha256")"; echo "time=$(date '+%Y-%m-%d %H:%M:%S')"
  } > "$out/TESTED.txt"
  say "READY $ver: $sha passed $proof; zip, sha256 and texts in $out. Nothing is merged, tagged or released: after the maintainer's yes run bash tools/release.sh $ver --ship"
  exit 0
fi

# --ship
[ -f "$out/TESTED.txt" ] || die "no $out/TESTED.txt: run bash tools/release.sh $ver first"
sha=$(sed -n 's/^commit=//p' "$out/TESTED.txt" | tr -d '\r'); n=$(sed -n 's/^pr=//p' "$out/TESTED.txt" | tr -d '\r')
[ -n "$sha" ] && [ -n "$n" ] || die "$out/TESTED.txt has no commit or pull request"
git fetch -q "$remote" main --tags 2>/dev/null || die "git fetch $remote failed"
git rev-parse -q --verify "refs/tags/v$ver" >/dev/null && die "the tag v$ver already exists"
state=$("$GH" pr view "$n" --json state -q .state 2>/dev/null | tr -d '\r')
[ "$state" = OPEN ] || die "pull request #$n is '$state', not open"
[ "$(pr_head "$n")" = "$sha" ] || die "pull request #$n's head is no longer the tested commit $sha: run bash tools/release.sh $ver again"
"$GH" pr checks "$n" > "$out/ship-checks.txt" 2>&1 || die "not every check on #$n is green (see gh pr checks $n)"
layout=$(layout_proof "$sha") || die "the layout of the tested commit $sha is not proven (any more): ${layout:-no answer}; run bash tools/release.sh $ver again"
say "layout: $layout"
no_holds
git merge-base --is-ancestor "$remote/main" "$sha" || die "main moved after $sha was tested: merge main into $branch and run bash tools/release.sh $ver again"
"$GH" pr merge "$n" --merge --match-head-commit "$sha" > "$out/merge.txt" 2>&1 || die "gh pr merge #$n refused: $(tail -n 1 "$out/merge.txt" | tr -d '\r')"
merged=""
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  merged=$("$GH" pr view "$n" --json mergeCommit -q .mergeCommit.oid 2>/dev/null | tr -d '\r')
  [ -n "$merged" ] && [ "$merged" != null ] && break
  sleep 5
done
[ -n "$merged" ] && [ "$merged" != null ] || die "#$n was merged but its merge commit is not known yet: tag nothing; look at main"
git fetch -q "$remote" main || die "git fetch $remote main failed after the merge"
git merge-base --is-ancestor "$merged" "$remote/main" || die "the merge commit $merged is not on $remote/main: tag nothing"
[ "$(git rev-parse "$merged^{tree}")" = "$(git rev-parse "$sha^{tree}")" ] || die "the merged main commit $merged is NOT the tested tree of $sha: nothing tagged, nothing built"
git tag -a "v$ver" "$merged" -m "Wuber $ver" || die "git tag v$ver failed"
git push -q "$remote" "refs/tags/v$ver" || die "git push of the tag v$ver failed"
say "merged #$n into main as $merged (tree identical to $sha) and tagged v$ver"
mkdir -p "$out/ship"
zip="$out/ship/Wuber-$ver.zip"
build_zip "v$ver" "$zip" > "$out/ship/zip.txt" 2>&1 || die "the zip build from v$ver failed (log: $out/ship/zip.txt)"
sha256 "$zip" > "$zip.sha256"
if [ -f "$out/Wuber-$ver.zip" ]; then
  "$PY" - "$out/Wuber-$ver.zip" "$zip" <<'EOF' || die "the zip from main differs from the tested zip"
import sys, zipfile
a, b = (zipfile.ZipFile(p) for p in sys.argv[1:3])
fa = {i.filename: a.read(i) for i in a.infolist()}
fb = {i.filename: b.read(i) for i in b.infolist()}
sys.exit(0 if fa == fb else 1)
EOF
fi
say "SHIPPED $ver: v$ver is on main at $merged; the zip from main is $zip ($(cut -d' ' -f1 "$zip.sha256")). Creating the GitHub release is the maintainer's (addon-hosts uploads the zip to CurseForge automatically; release body: $out/github-release-$ver.md, never docs/release-notes-$ver.md)"
exit 0
