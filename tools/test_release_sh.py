"""Tests for tools/release.sh (the faster release workflow): a throwaway repository with a bare "origin", a fake gh, a fake wide gate
and a fake zip builder. They check the ORDER (the version bump is the commit that is pushed, gated and zipped), that a failure stops with
one plain line, and that --ship merges, checks the merged tree against the tested one, tags the merged main commit and builds from it.
    python tools/test_release_sh.py
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BASH = shutil.which("bash")
VER = "2.5.3"
REAL_KEY, TEST_KEY = "c" * 255 + "1", "d" * 255 + "1"  # (stand-ins for the public numbers in Core/Proof.lua)

PIONEERS = "-- BEGIN PIONEERS (tools/pioneer-list.py)\nW.PIONEER_LEFT = %d\nW.PIONEER_LIST = {\n%s}\n-- END PIONEERS\n"

FAKE_GH = r'''
import json, os, subprocess, sys, tempfile
state_path = os.environ["FAKEGH_STATE"]
origin = os.environ["FAKEGH_ORIGIN"]
def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()
st = json.loads(read(state_path)) if os.path.exists(state_path) else {}
a = sys.argv[1:]
def save():
    with open(state_path, "w") as f:
        json.dump(st, f)
def arg(name):
    return a[a.index(name) + 1] if name in a else None
def head():
    return subprocess.run(["git", "--git-dir", origin, "rev-parse", "refs/heads/" + st["branch"]], capture_output=True, text=True).stdout.strip()
def git(cwd, *x):
    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t" + chr(64) + "t", *x], cwd=cwd, check=True, capture_output=True)
st.setdefault("log", []).append(" ".join(a))
if a[:2] == ["pr", "list"] and (arg("--base") or "").startswith("release/"):
    print(os.environ.get("FAKEGH_OPEN_INTO_RELEASE", "[]"))
elif a[:2] == ["pr", "list"]:
    if st.get("state") == "OPEN" and st.get("branch") == arg("--head"):
        print(7)
elif a[:2] == ["pr", "create"]:
    st.update(state="OPEN", branch=arg("--head"), bodies=[read(arg("--body-file"))])
    print("https://example.invalid/pull/7")
elif a[:2] == ["pr", "edit"]:
    st["bodies"].append(read(arg("--body-file")))
elif a[:2] == ["pr", "view"]:
    f = arg("--json")
    if f == "headRefOid":
        print(head())
    elif f == "state":
        print(st.get("state", ""))
    elif f == "mergeCommit":
        print(st.get("merged", "null"))
elif a[:2] == ["pr", "checks"]:
    if "--json" in a and arg("--json") == "name":
        print(0 if os.environ.get("FAKEGH_NO_CHECKS") else 11)
    elif "--json" in a and "all-checks" in (arg("-q") or ""):
        print(os.environ.get("FAKEGH_ALL_CHECKS", "pass"))
    elif "--json" in a:
        if os.environ.get("FAKEGH_CHECKS_FAIL"):
            print("suite (2)")
    else:
        if "--watch" in a:
            st["checked"] = head()
        save()
        sys.exit(1 if os.environ.get("FAKEGH_CHECKS_FAIL") else 0)
elif a[:2] == ["pr", "merge"]:
    if "--admin" in a or arg("--match-head-commit") != head():
        sys.exit(1)
    tmp = tempfile.mkdtemp()
    git(tmp, "clone", "-q", origin, "c")
    c = os.path.join(tmp, "c")
    if os.environ.get("FAKEGH_MAIN_MOVES"):
        open(os.path.join(c, "late.txt"), "w").write("late\n")
        git(c, "add", "-A")
        git(c, "commit", "-qm", "a late commit on main")
    git(c, "merge", "-q", "--no-ff", "origin/" + st["branch"], "-m", "Merge pull request #7")
    git(c, "push", "-q", "origin", "main")
    st["merged"] = subprocess.run(["git", "rev-parse", "HEAD"], cwd=c, capture_output=True, text=True).stdout.strip()
    st["state"] = "MERGED"
save()
'''

FAKE_ZIP = r'''
import subprocess, sys, zipfile
a = sys.argv[1:]
ref, out = a[-2], a[-1]
tree = subprocess.run(["git", "rev-parse", ref + "^{tree}"], capture_output=True, text=True).stdout.strip()
with zipfile.ZipFile(out, "w") as z:
    z.writestr("Wuber/tree.txt", tree)
open(out + ".ref", "w").write(subprocess.run(["git", "rev-parse", ref + "^{commit}"], capture_output=True, text=True).stdout.strip())
'''


def git(cwd, *a, check=True):
    r = subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t" + chr(64) + "t", *a], cwd=cwd, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise RuntimeError(r.stderr)
    return r.stdout.strip()


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def put(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        f.write(text)


@unittest.skipUnless(BASH, "needs bash")
class Release(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        t = self.tmp
        self.origin = os.path.join(t, "origin.git")
        git(t, "init", "-q", "--bare", "-b", "main", self.origin)
        self.wt = w = os.path.join(t, "work")
        os.makedirs(w)
        git(w, "init", "-q", "-b", "main")
        for rel in ("tools/release.sh", "tools/release-body.py", "tools/release-text-check.py", "tools/release-text-rules.txt", "tools/release-holds.py", "tools/vig-issue.py", "tools/pioneer-list.py", "scrub-check.py"):
            os.makedirs(os.path.dirname(os.path.join(w, rel)) or w, exist_ok=True)
            shutil.copy(os.path.join(ROOT, rel), os.path.join(w, rel))
        put(os.path.join(w, "Wuber/Wuber.toc"), "## Interface: 16001\n## Version: 2.5.2\n")
        put(os.path.join(w, "Wuber/Core/Base.lua"), 'local W = {}\nW.VERSION = "2.5.2"\nreturn W\n')
        put(os.path.join(w, "Wuber/Core/Proof.lua"), 'local Mod = {}\nMod.PUBLIC = "%s"\n' % REAL_KEY)
        put(os.path.join(w, "tests/fixtures/vig-proofs.txt"), "public\t%s\n" % TEST_KEY)
        put(os.path.join(w, "Wuber/Core/PioneerList.lua"), PIONEERS % (1000, ""))
        put(os.path.join(w, ".gitignore"), "tests/out/\n")
        git(w, "add", "-A")
        git(w, "commit", "-qm", "base")
        git(w, "remote", "add", "origin", self.origin)
        git(w, "push", "-q", "origin", "main")
        git(w, "fetch", "-q", "origin")
        git(w, "switch", "-q", "-c", "release/" + VER)
        put(os.path.join(w, "release/CHANGELOG-%s.md" % VER), "# Wuber %s\n\n- The driver list keeps its place.\n" % VER)
        put(os.path.join(w, "docs/release-notes-%s.md" % VER),
            "# Release notes %s (CurseForge changelog box)\n\nPaste everything below the line into the CurseForge changelog box.\n\n---\n\n"
            "# Wuber %s\n\nThe driver list keeps its place.\n" % (VER, VER))
        git(w, "add", "-A")
        git(w, "commit", "-qm", "Notes for the release")
        put(os.path.join(t, "fakegh.py"), FAKE_GH)
        put(os.path.join(t, "fakezip.py"), FAKE_ZIP)
        py = sys.executable.replace("\\", "/")
        put(os.path.join(t, "fakegh.sh"), '#!/bin/bash\nexec "%s" "%s" "$@"\n' % (py, os.path.join(t, "fakegh.py").replace("\\", "/")))
        self.out = os.path.join(t, "out")
        self.gate_sha = os.path.join(t, "gate-sha.txt").replace("\\", "/")
        self.state = os.path.join(t, "gh.json")
        self.env = dict(os.environ, RELEASE_GH=os.path.join(t, "fakegh.sh").replace("\\", "/"), RELEASE_ZIP='"%s" "%s"' % (py, os.path.join(t, "fakezip.py").replace("\\", "/")),
                        RELEASE_PIONEERS="echo pioneer-list: fake; exit 3", RELEASE_POLL="1", RELEASE_START_WAIT="2", FAKEGH_STATE=self.state, FAKEGH_ORIGIN=self.origin, PYTHON=py,
                        RELEASE_GATE='git rev-parse HEAD > "%s"; echo "pr-checks: PASS (full gate)"; echo "pr-checks: mode=full check=ok suite=9/0 => PASS"' % self.gate_sha)
        self.holds = os.path.join(t, "reviews")
        os.makedirs(self.holds)
        self.env["WUBER_HOLD_DIR"] = self.holds
        self.asked = os.path.join(t, "layout-asked.txt").replace("\\", "/")
        self.env["RELEASE_LAYOUT_PROOF"] = self.layout("own run 41")
        for k in ("FAKEGH_OPEN_INTO_RELEASE", "FAKEGH_CHECKS_FAIL", "FAKEGH_NO_CHECKS", "FAKEGH_MAIN_MOVES", "FAKEGH_ALL_CHECKS", "WUBER_PRIVATE_PATTERNS"):
            self.env.pop(k, None)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def layout(self, says, code=0):
        """A made-up tools/ci-reuse.py."""
        return "echo '%s'; exit %d; : " % (says, code) if code else "f() { echo \"$*\" >> '%s'; echo '%s'; }; f" % (self.asked, says)

    def run_release(self, *extra, **env):
        e = dict(self.env, **env)
        r = subprocess.run([BASH, "tools/release.sh", VER, "--out", self.out.replace("\\", "/")] + list(extra), cwd=self.wt,
                           capture_output=True, text=True, env=e, timeout=120)
        return r.returncode, r.stdout + r.stderr

    def gh(self):
        with open(self.state) as f:
            return json.load(f)

    def stop_lines(self, out):
        return [l for l in out.splitlines() if l.startswith("release: STOP:")]

    def test_by_default_the_hosted_checks_are_the_proof_and_no_local_gate_runs(self):
        code, out = self.run_release()
        self.assertEqual(code, 0, out)
        head = git(self.wt, "rev-parse", "HEAD")
        self.assertFalse(os.path.exists(self.gate_sha), "no local gate ran")
        self.assertFalse(os.path.exists(os.path.join(self.out, "gate.txt")))
        st = self.gh()
        self.assertEqual(st["checked"], head, "the hosted checks were watched on the release commit")
        self.assertIn("release-gate: running on " + head, st["bodies"][0])
        self.assertIn("release-gate: PASS on %s (the hosted checks)" % head, st["bodies"][-1])
        self.assertNotIn("pr-checks: PASS", st["bodies"][-1], "no local gate is claimed")
        self.assertIn("gate=hosted checks only", read(os.path.join(self.out, "TESTED.txt")))
        self.assertEqual(read(os.path.join(self.out, "Wuber-%s.zip.ref" % VER)).strip(), head)
        self.assertIn("passed the hosted checks; zip", out)
        code, out = self.run_release("--ship")
        self.assertEqual(code, 0, out)

    def test_by_default_a_failed_hosted_check_stops_and_builds_nothing(self):
        code, out = self.run_release(FAKEGH_CHECKS_FAIL="1")
        self.assertEqual(code, 1, out)
        self.assertIn("hosted checks failed", self.stop_lines(out)[0])
        self.assertFalse(os.path.exists(os.path.join(self.out, "TESTED.txt")))

    def test_the_test_key_never_goes_out(self):
        proof = os.path.join(self.wt, "Wuber/Core/Proof.lua")
        put(proof, read(proof).replace(REAL_KEY, TEST_KEY))
        git(self.wt, "commit", "-qam", "The test key")
        before = git(self.wt, "rev-parse", "HEAD")
        code, out = self.run_release()
        self.assertEqual(code, 1, out)
        self.assertEqual(len(self.stop_lines(out)), 1)
        self.assertIn("still holds the TEST key", self.stop_lines(out)[0])
        self.assertEqual(git(self.wt, "rev-parse", "HEAD"), before, "no version commit")
        self.assertFalse(os.path.exists(self.state) and self.gh().get("bodies"), "no pull request")
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "for-each-ref", "refs/heads/release"), "", "nothing pushed")

    def test_green_checks_without_all_checks_are_not_a_proof(self):
        code, out = self.run_release(FAKEGH_ALL_CHECKS="")
        self.assertEqual(code, 1, out)
        self.assertIn("all-checks did not pass", self.stop_lines(out)[0])
        self.assertFalse(os.path.exists(os.path.join(self.out, "Wuber-%s.zip" % VER)))

    def test_by_default_hosted_checks_that_never_start_stop_and_name_local_wide(self):
        code, out = self.run_release(FAKEGH_NO_CHECKS="1")
        self.assertEqual(code, 1, out)
        self.assertIn("had not started", self.stop_lines(out)[0])
        self.assertIn("--local-wide", self.stop_lines(out)[0])

    def test_prepare_bumps_first_then_one_push_and_gates_and_zips_that_same_commit(self):
        code, out = self.run_release("--local-wide")
        self.assertEqual(code, 0, out)
        head = git(self.wt, "rev-parse", "HEAD")
        self.assertEqual(git(self.wt, "log", "-1", "--format=%s"), "Release %s: set the version" % VER)
        self.assertIn("## Version: %s" % VER, read(os.path.join(self.wt, "Wuber/Wuber.toc")))
        self.assertIn('W.VERSION = "%s"' % VER, read(os.path.join(self.wt, "Wuber/Core/Base.lua")))
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "rev-parse", "refs/heads/release/" + VER), head)
        self.assertEqual(read(self.gate_sha).strip(), head, "the local gate ran on the pushed commit")
        st = self.gh()
        self.assertEqual(st["checked"], head, "the hosted checks were watched on the same commit")
        self.assertIn("release-gate: running on " + head, st["bodies"][0])
        self.assertIn("pr-checks: PASS (full gate)", st["bodies"][-1])
        self.assertIn("release-gate: PASS on " + head, st["bodies"][-1])
        self.assertNotIn("release-gate: running", st["bodies"][-1])
        self.assertFalse(any(l.startswith("pr merge") for l in st["log"]), "prepare never merges")
        self.assertEqual(read(os.path.join(self.out, "Wuber-%s.zip.ref" % VER)).strip(), head, "the zip is built from that commit")
        self.assertTrue(read(os.path.join(self.out, "Wuber-%s.zip.sha256" % VER)).split()[0])
        for f in ("CHANGELOG-%s.md" % VER, "curseforge-changelog-%s.md" % VER, "github-release-%s.md" % VER):
            self.assertTrue(os.path.isfile(os.path.join(self.out, f)), f)
        body = read(os.path.join(self.out, "github-release-%s.md" % VER))
        self.assertEqual(body, "# Wuber %s\n\nThe driver list keeps its place.\n\n[Get Wuber on CurseForge](https://www.curseforge.com/wow/addons/wuber)\n" % VER, "the GitHub release body is the player part and the CurseForge link")
        tested = read(os.path.join(self.out, "TESTED.txt"))
        self.assertIn("commit=" + head, tested)
        self.assertIn("release: READY " + VER, out)
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "tag"), "", "prepare never tags")

    def pioneers(self, *rows):
        src = os.path.join(self.tmp, "pioneers.json").replace("\\", "/")
        put(src, json.dumps({"v": 1, "pioneers": [{"no": n, "name": name, "realm": "EU-PvE"} for n, name in rows]}))
        return '"%s" tools/pioneer-list.py --from "%s"' % (sys.executable.replace("\\", "/"), src)

    def test_the_pioneer_list_of_today_is_a_commit_before_the_version(self):
        code, out = self.run_release(RELEASE_PIONEERS=self.pioneers((1, "Rowan Vale")))
        self.assertEqual(code, 0, out)
        self.assertEqual(git(self.wt, "log", "-2", "--format=%s"), "Release %s: set the version\nThe Pioneer Drivers of today" % VER)
        self.assertEqual(git(self.wt, "show", "--format=", "--name-only", "HEAD~1"), "Wuber/Core/PioneerList.lua")
        self.assertEqual(read(os.path.join(self.wt, "Wuber/Core/PioneerList.lua")), PIONEERS % (999, '\t["EU-PvE"] = "1=rowan vale,",\n'))
        self.assertIn("release: pioneer-list: new, look at the name: EU-PvE rowan vale", out)

    def test_a_bad_or_missing_pioneer_answer_never_stops_a_release(self):
        path = os.path.join(self.wt, "Wuber/Core/PioneerList.lua")
        crash = "echo half > Wuber/Core/PioneerList.lua; exit 1"
        for how in (self.pioneers((1, 'Rowan"Vale')), '"%s" tools/pioneer-list.py --url http://127.0.0.1:9/' % sys.executable.replace("\\", "/"), crash):
            code, out = self.run_release(RELEASE_PIONEERS=how)
            self.assertEqual(code, 0, out)
            self.assertEqual(read(path), PIONEERS % (1000, ""))
            self.assertIn("carries the Pioneer list of the last one", out)

    def test_a_second_prepare_reuses_the_pull_request_and_makes_no_second_bump(self):
        self.assertEqual(self.run_release()[0], 0)
        n = git(self.wt, "rev-list", "--count", "HEAD")
        code, out = self.run_release()
        self.assertEqual(code, 0, out)
        self.assertIn("version already " + VER, out)
        self.assertIn("updated pull request #7", out)
        self.assertEqual(git(self.wt, "rev-list", "--count", "HEAD"), n)

    def test_local_gate_failure_stops_with_one_line_and_builds_nothing(self):
        code, out = self.run_release("--local-wide", RELEASE_GATE='echo "pr-checks: mode=full check=ok suite=8/1 => FAIL"; exit 1')
        self.assertEqual(code, 1, out)
        stops = self.stop_lines(out)
        self.assertEqual(len(stops), 1, out)
        self.assertIn("local wide gate failed", stops[0])
        self.assertIn("suite=8/1", stops[0])
        self.assertFalse(os.path.exists(os.path.join(self.out, "Wuber-%s.zip" % VER)))
        self.assertFalse(os.path.exists(os.path.join(self.out, "TESTED.txt")))

    def test_hosted_failure_stops_with_one_line_naming_the_check(self):
        code, out = self.run_release("--local-wide", FAKEGH_CHECKS_FAIL="1", RELEASE_GATE="sleep 3; echo 'pr-checks: mode=full => PASS'")
        self.assertEqual(code, 1, out)
        stops = self.stop_lines(out)
        self.assertEqual(len(stops), 1, out)
        self.assertIn("hosted checks failed", stops[0])
        self.assertIn("suite (2)", stops[0])
        self.assertFalse(os.path.exists(os.path.join(self.out, "Wuber-%s.zip" % VER)))

    def test_hosted_checks_that_never_start_stop_after_the_local_gate(self):
        code, out = self.run_release("--local-wide", FAKEGH_NO_CHECKS="1")
        self.assertEqual(code, 1, out)
        self.assertIn("had not started", self.stop_lines(out)[0])
        self.assertIn("suite=9/0", self.stop_lines(out)[0])

    def test_refusals_before_anything_is_pushed(self):
        git(self.wt, "switch", "-q", "main")
        code, out = self.run_release()
        self.assertEqual(code, 1, out)
        self.assertIn("not release/" + VER, out)
        git(self.wt, "switch", "-q", "release/" + VER)
        put(os.path.join(self.wt, "Wuber/Core/Base.lua"), "dirty\n")
        code, out = self.run_release()
        self.assertIn("uncommitted changes", out)
        git(self.wt, "checkout", "--", "Wuber/Core/Base.lua")
        git(self.wt, "rm", "-q", "docs/release-notes-%s.md" % VER)
        git(self.wt, "commit", "-qm", "drop notes")
        code, out = self.run_release()
        self.assertIn("docs/release-notes-%s.md is not committed" % VER, out)
        self.assertNotEqual(git(self.wt, "--git-dir", self.origin, "branch", "--list", "release/*"), "release/" + VER)
        self.assertFalse(os.path.exists(self.state), "gh was never called")

    def test_branch_behind_main_is_refused(self):
        other = os.path.join(self.tmp, "other")
        git(self.tmp, "clone", "-q", self.origin, other)
        put(os.path.join(other, "x.txt"), "x\n")
        git(other, "add", "-A")
        git(other, "commit", "-qm", "main moves")
        git(other, "push", "-q", "origin", "main")
        code, out = self.run_release()
        self.assertEqual(code, 1, out)
        self.assertIn("behind origin/main", out)

    def test_an_open_hold_verdict_stops_prepare_before_the_push(self):
        review = os.path.join(self.holds, "REVIEW-253-SECOND-LOOK.md")
        put(review, "# %s second look\n\n**Verdict: hold because a /reload drops the channel.**\n" % VER)
        put(os.path.join(self.holds, "REPORT-9.md"), "# %s\n\n**Verdict: ready for a yes.**\n" % VER)
        code, out = self.run_release()
        self.assertEqual(code, 1, out)
        self.assertEqual(len(self.stop_lines(out)), 1, out)
        self.assertIn("not ready", self.stop_lines(out)[0])
        self.assertIn("REVIEW-253-SECOND-LOOK.md says: Verdict: hold because", out)
        self.assertNotIn("READY", out)
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "branch", "--list", "release/*"), "", "nothing was pushed")
        put(review, read(review) + "\nHold lifted: the repair is merged and its tests pass.\n")
        code, out = self.run_release()
        self.assertEqual(code, 0, out)
        self.assertIn("release: READY " + VER, out)

    def test_holds_of_another_version_or_in_passing_do_not_stop(self):
        put(os.path.join(self.holds, "REVIEW-254.md"), "# 2.5.4 second look\n\nVerdict: hold because of x\n")
        put(os.path.join(self.holds, "NOTES-253.md"), "# %s\n\nThe verdict: holding the door is fine. We hold nothing.\n" % VER)
        code, out = self.run_release()
        self.assertEqual(code, 0, out)

    def test_an_open_pull_request_into_the_release_branch_stops_prepare_and_ship(self):
        fix = '[{"number": 64, "title": "Channels: keep the channel"}]'
        code, out = self.run_release(FAKEGH_OPEN_INTO_RELEASE=fix)
        self.assertEqual(code, 1, out)
        self.assertIn("pull request #64 into release/%s is still open" % VER, out)
        self.assertEqual(self.run_release()[0], 0)
        code, out = self.run_release("--ship", FAKEGH_OPEN_INTO_RELEASE=fix)
        self.assertEqual(code, 1, out)
        self.assertFalse(any(l.startswith("pr merge") for l in self.gh()["log"]), "nothing merged")

    def test_a_hold_written_while_the_checks_run_stops_before_ready(self):
        hold = os.path.join(self.holds, "REVIEW-253.md").replace("\\", "/")
        code, out = self.run_release("--local-wide", RELEASE_GATE='echo "Verdict: hold, found late" > "%s"; echo "pr-checks: mode=full => PASS"' % hold)
        self.assertEqual(code, 1, out)
        self.assertIn("found late", out)
        self.assertFalse(os.path.exists(os.path.join(self.out, "TESTED.txt")))

    def test_a_missing_hold_folder_is_not_a_yes(self):
        code, out = self.run_release(WUBER_HOLD_DIR=os.path.join(self.tmp, "nowhere"))
        self.assertEqual(code, 1, out)
        self.assertIn("cannot tell", self.stop_lines(out)[0])

    def test_the_layout_is_proven_for_the_very_commit_when_preparing_and_again_when_shipping(self):
        leans = "leans on run 40 of commit abc; since then only 1 files (tests/a_test.lua) changed, which the layout check never reads"
        code, out = self.run_release(RELEASE_LAYOUT_PROOF=self.layout(leans))
        self.assertEqual(code, 0, out)
        head = git(self.wt, "rev-parse", "HEAD")
        want = "layout-proof prove --branch release/%s --commit %s" % (VER, head)
        self.assertEqual(read(self.asked).splitlines(), [want.split(" ", 1)[1]])
        self.assertIn("layout=" + leans, read(os.path.join(self.out, "TESTED.txt")))
        self.assertIn("layout checks: " + leans, self.gh()["bodies"][-1])
        code, out = self.run_release("--ship", RELEASE_LAYOUT_PROOF=self.layout("ci-reuse: the layout jobs are not proven: x", 1))
        self.assertEqual(code, 1, out)
        self.assertIn("is not proven (any more): ci-reuse: the layout jobs are not proven: x", self.stop_lines(out)[0])
        self.assertFalse(any(l.startswith("pr merge") for l in self.gh()["log"]), "nothing merged")
        code, out = self.run_release("--ship", RELEASE_LAYOUT_PROOF=self.layout(leans))
        self.assertEqual(code, 0, out)
        self.assertEqual(read(self.asked).splitlines(), [want.split(" ", 1)[1]] * 2)

    def test_green_checks_without_a_proof_of_the_layout_build_nothing(self):
        code, out = self.run_release(RELEASE_LAYOUT_PROOF=self.layout("ci-reuse: the layout jobs are not proven: x", 1))
        self.assertEqual(code, 1, out)
        self.assertIn("its layout is not proven", self.stop_lines(out)[0])
        self.assertFalse(os.path.exists(os.path.join(self.out, "TESTED.txt")))
        self.assertFalse(os.path.exists(os.path.join(self.out, "Wuber-%s.zip" % VER)))

    def test_bad_version_is_usage(self):
        r = subprocess.run([BASH, "tools/release.sh", "2.5"], cwd=self.wt, capture_output=True, text=True, env=self.env)
        self.assertEqual(r.returncode, 2)

    def test_ship_merges_checks_the_tree_tags_the_merged_main_commit_and_zips_from_it(self):
        self.assertEqual(self.run_release()[0], 0)
        tested = git(self.wt, "rev-parse", "HEAD")
        code, out = self.run_release("--ship")
        self.assertEqual(code, 0, out)
        st = self.gh()
        merged = st["merged"]
        self.assertTrue(any(l.startswith("pr merge 7 --merge --match-head-commit " + tested) for l in st["log"]), st["log"])
        self.assertFalse(any("--admin" in l for l in st["log"]))
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "rev-parse", "main"), merged)
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "rev-parse", "v%s^{commit}" % VER), merged, "the tag is on the merged main commit")
        self.assertEqual(git(self.wt, "rev-parse", merged + "^{tree}"), git(self.wt, "rev-parse", tested + "^{tree}"))
        self.assertEqual(read(os.path.join(self.out, "ship", "Wuber-%s.zip.ref" % VER)).strip(), merged, "the zip is built from main")
        self.assertIn("release: SHIPPED " + VER, out)

    def test_ship_stops_when_the_merged_tree_is_not_the_tested_tree(self):
        self.assertEqual(self.run_release()[0], 0)
        code, out = self.run_release("--ship", FAKEGH_MAIN_MOVES="1")
        self.assertEqual(code, 1, out)
        self.assertIn("NOT the tested tree", self.stop_lines(out)[0])
        self.assertEqual(git(self.wt, "--git-dir", self.origin, "tag"), "", "nothing tagged")
        self.assertFalse(os.path.exists(os.path.join(self.out, "ship", "Wuber-%s.zip" % VER)))

    def test_ship_refuses_when_main_moved_after_the_test(self):
        self.assertEqual(self.run_release()[0], 0)
        other = os.path.join(self.tmp, "other")
        git(self.tmp, "clone", "-q", self.origin, other)
        put(os.path.join(other, "x.txt"), "x\n")
        git(other, "add", "-A")
        git(other, "commit", "-qm", "main moves")
        git(other, "push", "-q", "origin", "main")
        code, out = self.run_release("--ship")
        self.assertEqual(code, 1, out)
        self.assertIn("main moved", out)
        self.assertFalse(any(l.startswith("pr merge") for l in self.gh()["log"]))

    def test_ship_without_prepare_refuses(self):
        code, out = self.run_release("--ship")
        self.assertEqual(code, 1, out)
        self.assertIn("TESTED.txt", out)

    def test_plan_runs_nothing(self):
        code, out = self.run_release("--plan", RELEASE_GATE="")
        self.assertEqual(code, 0, out)
        self.assertIn("no local suite", out)
        self.assertNotIn("pr-checks.sh . --wide", out)
        code, out = self.run_release("--plan", "--local-wide", RELEASE_GATE="")
        self.assertIn("pr-checks.sh . --wide", out)
        self.assertFalse(os.path.exists(self.state))
        self.assertEqual(git(self.wt, "log", "-1", "--format=%s"), "Notes for the release")


class Wrapper(unittest.TestCase):
    def test_ps1_calls_release_sh_with_git_bash_and_passes_the_exit_code(self):
        src = read(os.path.join(HERE, "release.ps1"))
        self.assertIn("release.sh", src)
        self.assertIn("Git\\bin\\bash.exe", src)
        self.assertIn("exit $LASTEXITCODE", src)

    def test_the_release_gate_is_always_wide_never_four_shards(self):
        with open(os.path.join(HERE, "release.sh"), encoding="utf-8") as f:
            code = "\n".join(l for l in f.read().splitlines() if not l.lstrip().startswith("#"))
        self.assertIn("bash tools/pr-checks.sh . --wide", code)
        self.assertFalse("--shards" in code, "the release gate never sets a shard count (--wide is 16)")
        self.assertFalse("--admin" in code.replace("never --admin", ""), "the merge never bypasses")


if __name__ == "__main__":
    unittest.main()
