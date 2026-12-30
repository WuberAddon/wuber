"""The /reload proof: does a ride survive an update and a /reload in the middle of it (docs/RELOAD-PROOF.md)?

  python tools/reload-proof.py              the packs of the released versions, then every test of tests/reload/
  python tools/reload-proof.py --tests      the tests only (no released tags needed)
  python tools/reload-proof.py --par 3      so many test programs at once (default 2)
  python tools/reload-proof.py --hosted     the part no hosted test shard does: the packs against their tags, the list test, and that every
                                            file of the proof is there (the shards of the suite run the tests themselves);
                                            with --release a released file list without a pack fails too
  python tools/reload-proof.py --only rider only the test files with that in their name (never a proof: says so, exit code 1)

Green means: every test that the files hold ran and passed. A test that is skipped, pending or missing, a file that makes no test and a
program that ends without its summary are failures. The known reds of today's addon are listed: they pass while the fault is there and
turn red when it is gone, so that the mark is taken off.
"""
import argparse, os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

MARK = " (known red)"  # what tests/lib/known_red.lua puts behind the name of a test

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TESTS = os.path.join(ROOT, "tests", "reload")
LUA = os.environ.get("WUBER_LUA") or shutil.which("lua5.1") or shutil.which("lua5.1.exe") or "lua5.1"
# the files that must be there whatever else changes (tests/reload/list_test.lua checks what is in them)
MUST = ["again", "both", "broken_dead", "broken_quiet", "broken_ride", "broken_state", "cancel_driver", "cancel_rider", "fight", "german", "later", "list",
        "lost_driver", "lost_rider", "message", "needs", "open", "unsure"]
SUMMARY = re.compile(r"^(\d+) passed, (\d+) failed, (\d+) pending", re.M)


def run(name, listing=False):
    env = dict(os.environ)
    env.pop("WUBER_LIST_PARTS", None)
    if listing:
        env["WUBER_LIST_PARTS"] = "1"
    p = subprocess.run([LUA, "tests/run.lua", "--files=reload/" + name], cwd=ROOT, env=env, capture_output=True)
    return p.returncode, (p.stdout + p.stderr).decode("utf-8", "replace").replace("\r\n", "\n")


def wanted(name):
    code, out = run(name, listing=True)
    return [line.split("\t", 2)[2] for line in out.split("\n") if re.match(r"PART\t[^\t]*\treload", line)]


def judge(name):
    want = wanted(name)
    code, out = run(name)
    passed = set(re.findall(r"^PASS  (.*)$", out, re.M))
    bad = []
    if not want:
        bad.append("the file makes no test")
    for test in want:
        if test not in passed:
            m = re.search(r"^FAIL  " + re.escape(test) + r"\n((?: .*\n?){0,6})", out, re.M)
            bad.append(test + ("\n" + m.group(1).rstrip() if m else ": did not run"))
    left_out = re.findall(r"^PEND  (.*)$", out, re.M)
    bad += [t + ": left out as pending" for t in left_out]
    total = SUMMARY.search(out)
    if not total:
        bad.append("the test program ended without its summary:\n" + out[-600:])
    elif (code != 0 or int(total.group(2)) or int(total.group(3))) and not bad:
        bad.append("the test program reports a failure outside these tests: " + total.group(0))
    return name, len(want), bad, [t for t in want if t.endswith(MARK)]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tests", action="store_true")
    ap.add_argument("--hosted", action="store_true")
    ap.add_argument("--release", action="store_true")
    ap.add_argument("--par", type=int, default=2)
    ap.add_argument("--only")
    a = ap.parse_args()
    failed = 0
    if not a.tests:
        sys.stdout.flush()
        if subprocess.run([sys.executable, os.path.join(ROOT, "tools", "reload-pack.py"), "--check"] + (["--new-later"] if a.hosted and not a.release else [])).returncode != 0:
            failed += 1
    files = sorted(f[:-4] for f in os.listdir(TESTS) if f.endswith("_test.lua"))
    for name in MUST:
        if name + "_test" not in files:
            print("FAIL  tests/reload/%s_test.lua is missing" % name)
            failed += 1
    if a.hosted:
        files = ["list_test"]
    if a.only:
        files = [f for f in files if a.only in f]
    count, reds = 0, []
    with ThreadPoolExecutor(max(1, a.par)) as pool:
        for name, n, bad, red in pool.map(judge, files):
            count += n
            reds += red
            print(("FAIL  " if bad else "ok    ") + "%s: %d tests" % (name, n), flush=True)
            for b in bad:
                print("      " + b.replace("\n", "\n      "))
            failed += len(bad)
    for r in reds:
        print("still red in the addon: " + r[:-len(MARK)])
    if a.only:
        print("reload-proof: a part only, no proof")
        return 1
    print("reload-proof%s: %d tests in %d files, %d known reds, %d problems => %s" % (" (packs and list)" if a.hosted else "", count, len(files), len(reds), failed, "FAIL" if failed else "PASS"))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
