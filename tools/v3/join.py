#!/usr/bin/env python3
"""tools/v3/join.py: the joiner's tool for version 3. It never pushes.

  python tools/v3/join.py join <branch> [--jobs 2] [--no-fetch] [--suite-green "<where>"]
      Takes one finished branch into claude/300-base in this clone and ends with one line, JOIN: YES or JOIN: NO.
      1 may the branch change these files (owners.py)  2 merge, lists entry by entry  3 the tests its files can affect, on the merged
      tree, and the scrub check  4 only then claude/300-base moves. All of it happens in a worktree of its own (<repo>-wt/v3-join-tool),
      so after a NO, or Ctrl-C, claude/300-base and every other worktree are exactly as before.
      --suite-green: a branch that changes the test machinery needs the whole suite, which does not run here; say where it was green.
  python tools/v3/join.py sync [--from <ref>] [--no-fetch]
      In a builder's worktree: takes claude/300-base into the branch, with the same merging of lists. (A plain "git merge" would clash
      in the nine language files.) The joiner takes main in the same way on a branch claude/300-joiner-main: --from origin/main.
  python tools/v3/join.py generated
      On claude/300-base: writes the generated files new (the "generated" list in owners.txt) and commits them.

Exit 0: yes. 1: no. 2: it could not be tried (wrong branch, uncommitted work, another join running).
Lua: WUBER_LUA or lua5.1. A private scrub list: WUBER_SCRUB_PRIVATE. Python 3.8+, git 2.38+, on Windows Git's own bash.
"""
import argparse
import glob
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import merge_lists  # noqa: E402
import owners  # noqa: E402

BASE, RULES, MERGED, GENERATED = owners.BASE, owners.RULES, owners.MERGED, owners.GENERATED
BASE_REF = "refs/heads/" + BASE
# a change here can touch any test, and the whole suite never runs on this PC
MACHINERY = re.compile(r"(tests/(run|harness[^/]*)\.lua|tests/(lib|fixtures|transcripts)/.*|\.github/.*"
                       r"|Wuber/Wuber\.toc|tools/(check|tests-for|quick-[a-z]+|reach-tests|gates|forbidden)\.lua|tools/quick-check\.sh|tools/affected/.*)\Z")
READERS_TEST = "net/rings_rider_test"  # checks tests/net/driver-readers.txt: about any addon file can change that count
PART_SECONDS = 1800
REACH_SECONDS = 600  # recorded time of the older tests a change reaches that the quick check may spend here (its own default: 120)


SUITE = ("%s (%s), so every test can be affected. The whole suite does not run on this PC: let the hosted checks run it, then join "
         'again with --suite-green "<which run>"')


def few(names):
    return ", ".join(names[:4] + ["..."] * (len(names) > 4))


class No(Exception):
    """the branch does not go in"""


class CanNot(Exception):
    """it could not be tried"""


def say(what, text):
    print("join: %-7s %s" % (what, text.replace("\n", "\n              ")), flush=True)


def lua():
    return os.environ.get("WUBER_LUA") or os.environ.get("LUA") or "lua5.1"


def git(repo, *args, check=True):
    try:
        return owners.git(repo, *args, check=check)
    except owners.Trouble as e:
        raise CanNot(str(e))


def rev(repo, name):
    return (git(repo, "rev-parse", "--verify", "-q", name + "^{commit}", check=False) or "").strip() or None


def ancestor(repo, a, b):
    return owners.is_ancestor(repo, a, b)


def newer(repo, a, b, what):
    """of two commits the one that holds the other"""
    if not a or not b or a == b:
        return a or b
    if ancestor(repo, a, b):
        return b
    if ancestor(repo, b, a):
        return a
    raise CanNot("%s here and on origin have gone different ways: settle that first" % what)


def find_bash():
    if os.name != "nt":
        return shutil.which("bash") or "bash"
    # (the bash Windows finds first may be WSL's, which can not see this PC's Lua)
    d = git(".", "--exec-path").strip()
    while os.path.dirname(d) != d:
        for rel in ("bin/bash.exe", "usr/bin/bash.exe"):
            if os.path.exists(os.path.join(d, rel)):
                return os.path.join(d, rel)
        d = os.path.dirname(d)
    raise CanNot("Git's bash was not found")


def worktrees(repo):
    """branch -> its worktree"""
    out, path = {}, None
    for line in git(repo, "worktree", "list", "--porcelain").splitlines():
        if line.startswith("worktree "):
            path = line[9:]
        elif line.startswith("branch refs/heads/"):
            out[line[18:]] = path
    return out


def dirty(wt, untracked=False):
    return git(wt, "status", "--porcelain", "--untracked-files=" + ("normal" if untracked else "no")).strip()


def start_process(cmd, **kw):
    """below normal priority, and a group of its own so that all of it can be stopped"""
    if os.name != "nt":
        return subprocess.Popen(cmd, start_new_session=True, preexec_fn=lambda: os.nice(10), **kw)
    # started stopped, tied to this process (die_together), then let go: so nothing it starts can slip out
    p = subprocess.Popen(cmd, creationflags=0x00004000 | 0x4, **kw)
    import ctypes
    handle = ctypes.c_void_p(int(p._handle))
    tied = JOB and ctypes.WinDLL("kernel32").AssignProcessToJobObject(ctypes.c_void_p(JOB), handle)
    if ctypes.WinDLL("ntdll").NtResumeProcess(handle) != 0 or not tied:
        p.kill()
        raise CanNot("could not start " + cmd[0])
    return p


def stop_process(p):
    if p.poll() is not None:
        return
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        try:
            os.killpg(p.pid, signal.SIGKILL)
        except OSError:
            pass
    p.wait()


JOB = None


def die_together():
    """Windows: when this process ends, however it ends, the tests it started end too. (Else tests of a killed join would go on
    writing in the worktree the next join uses.)"""
    global JOB
    if os.name != "nt":
        return
    import ctypes
    from ctypes import wintypes as w

    class Basic(ctypes.Structure):
        _fields_ = [("a", ctypes.c_int64), ("b", ctypes.c_int64), ("LimitFlags", w.DWORD), ("c", ctypes.c_size_t), ("d", ctypes.c_size_t),
                    ("e", w.DWORD), ("f", ctypes.c_size_t), ("g", w.DWORD), ("h", w.DWORD)]

    class Extended(ctypes.Structure):
        _fields_ = [("basic", Basic), ("io", ctypes.c_uint64 * 6), ("mem", ctypes.c_size_t * 4)]
    k = ctypes.WinDLL("kernel32", use_last_error=True)
    k.CreateJobObjectW.restype = w.HANDLE
    k.CreateJobObjectW.argtypes = [w.LPVOID, w.LPCWSTR]
    k.SetInformationJobObject.argtypes = [w.HANDLE, ctypes.c_int, w.LPVOID, w.DWORD]
    job, info = k.CreateJobObjectW(None, None), Extended()
    info.basic.LimitFlags = 0x2000  # kill on close
    if not job or not k.SetInformationJobObject(job, 9, ctypes.byref(info), ctypes.sizeof(info)):
        raise CanNot("Windows gave no job object (error %d)" % ctypes.get_last_error())
    JOB = job


class Lock:
    """one join at a time in a clone; the system lets go of it when the process ends, however it ends"""

    def __init__(self, path):
        self.f = open(path, "a+")
        try:
            if os.name == "nt":
                import msvcrt
                self.f.seek(0)
                msvcrt.locking(self.f.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(self.f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            raise CanNot("another join is running in this clone: one at a time")


# ---------------------------------------------------------------- merging

def merge_setup(rules, tmp):
    """the options that make this one git merge the "merged" lists entry by entry; nothing is written into the clone's settings"""
    py = sys.executable.replace("\\", "/")
    lists = HERE.replace("\\", "/") + "/merge_lists.py"
    older = os.path.join(os.path.dirname(HERE), "merge-drivers", "run.sh").replace("\\", "/")
    opts, lines, ways = [], [], {}
    for path, way in rules.merged:
        ways.setdefault(way, "wuber-" + way if way in ("test-times", "fit-known", "fit-coverage") else "wuber-v3-" + way)
        lines.append("%s merge=%s" % (path, ways[way]))
    for way, name in ways.items():
        if name.startswith("wuber-v3-"):
            cmd = '"%s" "%s" %s %%O %%A %%B %%P' % (py, lists, way)
        else:  # (these three have a driver already)
            cmd = 'sh "%s" %s %%O %%A %%B %%L %%P' % (older, way)
        opts += ["-c", "merge.%s.name=%s" % (name, way), "-c", "merge.%s.driver=%s" % (name, cmd)]
    attrs = os.path.join(tmp, "attributes")
    with open(attrs, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")
    return opts + ["-c", "core.attributesFile=" + attrs.replace("\\", "/"), "-c", "rerere.enabled=false", "-c", "merge.directoryRenames=false"]


def merge(wt, commit, rules, tmp, theirs_generated=False):
    """merges without committing; returns the files a person must settle: {file: why, in the words of the list's merge driver, or ""}"""
    r = subprocess.run(["git", "-C", wt] + merge_setup(rules, tmp) + ["merge", "--no-ff", "--no-commit", "-q", commit],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    left = [f for f in git(wt, "diff", "--name-only", "--diff-filter=U", "-z").split("\0") if f]
    for f in list(left):
        # a generated file is written new afterwards: the base's copy will do until then
        if rules.owner(f) == GENERATED and git(wt, "checkout", "--theirs" if theirs_generated else "--ours", "--", f, check=False) is not None:
            git(wt, "add", "--", f)
            left.remove(f)
    said = r.stdout.decode("utf-8", "replace")
    if r.returncode != 0 and not left and rev(wt, "MERGE_HEAD") is None:
        raise CanNot("git merge: " + said.strip()[-400:])
    why = dict(re.findall(r"^merge_lists: (\S+): (.*?)\r?$", said, re.M))
    return {f: why.get(f, "") for f in left}


def unreadable(wt, rules, paths):
    """shared lists that can not be read entry by entry: joined, such a list would clash with every later change to it"""
    out, ways = [], dict(rules.merged)
    for p in paths:
        name = next((w for g, w in ways.items() if owners.pattern(g).match(p)), None)
        if name in (None, "test-times", "fit-known", "fit-coverage"):  # (these three have their own readers, and tests)
            continue
        try:
            merge_lists.File(owners.blobs(wt, None, [p]).get(p, ""), merge_lists.way(name))
        except merge_lists.Clash as e:
            out.append("%s: %s" % (p, e))
    return out


def clash_text(repo, rules, files, mb, base):
    out = []
    for f, why in files.items():
        name = rules.owner(f)
        who = {MERGED: "every part writes in it: " + (why or "the same entry was changed in two ways"), owners.OLD: "a test from before version 3"}.get(
            name, "belongs to %s" % (name or "joiner"))
        last = git(repo, "log", "-1", "--no-merges", "--format=%h %s", "%s..%s" % (mb, base), "--", f, check=False) or ""
        out.append("  %s (%s)%s" % (f, who, "\n      changed there last by: " + last.strip() if last.strip() else ""))
    return "\n".join(out)


def after_join(wt, branch, rules, start, tip):
    """the loans and the turn of the branch end with it, and those of other branches that came in as part of it: owners.txt, in the same commit"""
    ended = {branch}
    for b in {l[1] for l in rules.loans} | {p.turn for p in rules.parts.values() if p.turn} - {"nobody"}:
        for t in owners.known(wt, "refs/heads/" + b, "refs/remotes/origin/" + b)[:1]:
            if ancestor(wt, t, tip) and not ancestor(wt, t, start):  # (a branch with no work of its own yet stands on the base)
                ended.add(b)
    path = os.path.join(wt, RULES)
    if not os.path.exists(path):
        return []
    with open(path, encoding="utf-8", newline="") as fh:
        lines = fh.read().split("\n")
    out, done, section = [], [], None
    for line in lines:
        w = line.split()
        if line[:1] not in (" ", "\t", "") and w and not line.startswith("#"):
            section = w[0]
        if section == "loans" and line[:1] in (" ", "\t") and len(w) > 1 and w[1] in ended:
            done.append("%s goes back to %s" % (w[0], rules.owner(w[0]) or "joiner"))
            continue
        if section == "part" and len(w) == 2 and w[0] == "turn" and w[1] in ended:
            line = line.replace(w[1], "nobody")
            done.append("its turn is over: write the next branch behind 'turn' in " + RULES)
        out.append(line)
    if done:
        with open(path, "w", encoding="utf-8", newline="") as fh:
            fh.write("\n".join(out))
        git(wt, "add", "--", RULES)
    return done


# ---------------------------------------------------------------- tests

class Tests:
    """runs commands side by side in the merged tree and reads what tests/run.lua says"""

    def __init__(self, wt, jobs):
        self.wt, self.jobs = wt, jobs
        self.out = os.path.join(wt, "tests", "out", "v3-join")
        os.makedirs(self.out, exist_ok=True)
        for f in glob.glob(os.path.join(self.out, "*")):
            os.remove(f)
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("QC_", "WUBER_QUICK_", "WUBER_SURFACE", "WUBER_LIST_"))}
        self.env.update(WUBER_LUA=lua(), WUBER_LAB_DIR=os.path.join(wt, "lab", "WuberLab").replace("\\", "/"), QC_JOBS=str(jobs), QC_REACH_SECS=str(REACH_SECONDS))
        self.passed, self.failed, self.why, self.n, self.left = 0, [], [], 0, 0

    def run(self, cmds):
        """[(name, command, seconds)] -> [(name, exit code or None when it took too long, output)]"""
        todo, live, done = list(cmds), [], []
        try:
            while todo or live:
                while todo and len(live) < self.jobs:
                    name, cmd, limit = todo.pop(0)
                    self.n += 1
                    path = os.path.join(self.out, "%d.txt" % self.n)
                    fh = open(path, "wb")
                    live.append((name, start_process(cmd, cwd=self.wt, env=self.env, stdin=subprocess.DEVNULL, stdout=fh,
                                                     stderr=subprocess.STDOUT), fh, path, time.time() + limit))
                time.sleep(0.2)
                for item in list(live):
                    name, p, fh, path, end = item
                    late = time.time() > end
                    if p.poll() is None and not late:
                        continue
                    stop_process(p)
                    fh.close()
                    live.remove(item)
                    with open(path, encoding="utf-8", errors="replace") as f:
                        done.append((name, None if late else p.returncode, f.read()))
        finally:
            for _, p, fh, _, _ in live:
                stop_process(p)
                fh.close()
        return done

    def lua_parts(self, parts):
        """whole test files, dealt over the processes"""
        parts = sorted(set(parts))
        lots = [parts[i::self.jobs * 3] for i in range(self.jobs * 3)]
        got = self.run([(",".join(l), [lua(), "tests/run.lua", "--files=" + ",".join(l)], PART_SECONDS) for l in lots if l])
        for name, code, text in got:
            m = re.search(r"^(\d+) passed, (\d+) failed", text, re.M)
            self.failed += re.findall(r"^FAIL  (.*?)\r?$", text, re.M)
            if m:
                self.passed += int(m.group(1))
            if code is None:
                self.why.append("took longer than %d s: %s" % (PART_SECONDS, name))
            elif not m:
                self.why.append("stopped in the middle: %s\n%s" % (name, text.strip()[-500:]))
            elif code != 0 or m.group(2) != "0":
                self.why.append("%s failed in %s" % (m.group(2), name))
            elif m.group(1) == "0" and " 0 pending" in text.split("passed,")[-1]:
                self.why.append("not one test ran in " + name)

    def quick(self, start):
        (_, code, text), = self.run([("quick", [find_bash(), "tools/quick-check.sh", "--no-map", "--no-surface", "--since", start], 3 * PART_SECONDS)])
        last = (text.strip().split("\n") or [""])[-1]
        m = re.match(r"quick-check: PASS \((\d+) tests", last)
        for line in text.split("\n"):
            m2 = re.search(r"reaches: .*?(\d+) left out by the budget", line)
            self.left += int(m2.group(1)) if m2 else 0
            # (its FULL SUITE NEEDED means any file under tests/ it does not know; helpers() has looked at those)
            if line.startswith("note: ") and "FULL SUITE NEEDED" not in line and "--no-map" not in line:
                say("note", line[6:].strip())
        if code == 0 and m:
            self.passed += int(m.group(1))
            return
        for f in glob.glob(os.path.join(self.wt, "tests", "out", "quick-check", "*.out")):
            with open(f, encoding="utf-8", errors="replace") as fh:
                self.failed += re.findall(r"^FAIL  (.*?)\r?$", fh.read(), re.M)
        self.why.append(last if last.startswith("quick-check:") else "the quick check stopped in the middle:\n" + text.strip()[-500:])
        self.why += [b.strip()[:900] for b in re.split(r"^--- ", text, flags=re.M)[1:4]]


def helpers(wt, rules, paths):
    """Files under tests/ that are no tests themselves (scenes, lists, made-up data): the tests that name them, and the files nobody
    can say that of -> (parts, unknown). The name is looked for in the text, as "bug" or bug.lua, without the folder."""
    look, parts, unknown = {}, set(), []
    for p in paths:
        if p.startswith("tests/") and not re.search(r"(_test\.lua|\.md|/retired\.txt)\Z", p) and p != "tests/fixtures/test-times.txt" \
                and not re.match(r"tests/(tools|gallery/screens)/|tests/round[^/]*\.lua\Z", p) and not MACHINERY.match(p):
            stem = re.escape(os.path.basename(p).rsplit(".", 1)[0])
            full = r"\b%s" % re.escape(os.path.basename(p))
            look[p] = re.compile(full if rules.owner(p) == MERGED else r"[/\"']%s(\.\w+)?[\"']|%s" % (stem, full))
    if look:
        texts = {}
        for f in glob.glob(os.path.join(wt, "tests", "**", "*.lua"), recursive=True):
            with open(f, encoding="utf-8", errors="replace") as fh:
                texts[os.path.relpath(f, os.path.join(wt, "tests")).replace("\\", "/")] = fh.read()
        for p, rx in look.items():
            own = p[len("tests/"):]
            found = {f for f, text in texts.items() if f != own and rx.search(text)}
            tests = {f[:-4] for f in found if f.endswith("_test.lua")}
            if rules.owner(p) == MERGED:  # (a list everybody writes in: the tests that name it, and never the whole suite)
                parts |= tests
                continue
            # all tests beside it as well: a helper is mostly for its own folder
            beside = {f[:-4] for f in texts if "/" in own and f.rsplit("/", 1)[0] == own.rsplit("/", 1)[0] and f.endswith("_test.lua")}
            if "run.lua" in found or not (tests or beside):
                unknown.append(p)
            parts |= tests | beside
    return parts, unknown


def test_parts(repo, wt, rules, part, paths, base_map, tmp):
    """the test files to run beside the quick check -> (parts, notes)"""
    pick, notes = set(), []

    def there(pat):
        return [os.path.relpath(f, os.path.join(wt, "tests"))[:-4].replace("\\", "/") for f in glob.glob(os.path.join(wt, pat))]
    # (the joiner brings the work of others: then their tests and their proof)
    names = {part} | ({rules.owner(p) for p in paths} & set(rules.parts) if part == "joiner" else set())
    for name in names:
        pick.update(there("%s%s/*_test.lua" % (owners.OWN_TESTS, name)))
    proof = {g: there(g) for name in sorted(names) for g in rules.parts[name].proof}
    if rules.parts[part].proof and not any(proof.values()):
        raise No("none of the proof tests of part %s are there (%s): join the branches that bring them first" % (part, ", ".join(proof)))
    for g, found in proof.items():
        pick.update(found)
        if not found:
            notes.append("no proof tests there: " + g)
    if any(p.startswith("Wuber/") and p.endswith(".lua") for p in paths) or "tests/net/driver-readers.txt" in paths:
        pick.update(there("tests/%s.lua" % READERS_TEST))
    # asking, accepting, summoning, paying: whatever changed in the addon (tests/safety-tests.txt: "<file or folder/*> <count>")
    safety = os.path.join(wt, "tests", "safety-tests.txt")
    if any(p.startswith("Wuber/") for p in paths) and os.path.exists(safety):
        with open(safety, encoding="utf-8") as fh:
            words = [l.split()[0] for l in fh if l.strip() and not l.startswith("#")]
        before = len(pick)
        for w in words:
            pick.update(there("tests/%s.lua" % (w[:-1] + "*_test" if w.endswith("/*") else w)))
        notes.append("the safety tests run too (%d test files)" % (len(pick) - before))
    pick.update(helpers(wt, rules, paths)[0])
    for p in paths:
        # a test of a feature folder (docs/FEATURES.md)
        m = re.match(r"Wuber/Features/([A-Za-z0-9_]+)/", p)
        if m:
            pick.update("features/%s/%s" % (m.group(1), os.path.basename(f)[:-4])
                        for f in glob.glob(os.path.join(wt, "Wuber/Features", m.group(1), "tests/*_test.lua")))
    # the map of what every test ran, when claude/300-base has one (tools/affected/README.md)
    if base_map and os.path.exists(os.path.join(wt, "tools/affected/select.lua")):
        mp, out = os.path.join(tmp, "map.txt"), os.path.join(tmp, "affected.txt")
        with open(mp, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(base_map)
        r = subprocess.run([lua(), "tools/affected/select.lua", "--map=" + mp, "--out=" + out], cwd=wt, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        said = r.stdout.decode("utf-8", "replace").strip().split("\n")[-1]
        listed = open(out, encoding="utf-8").read().split() if os.path.exists(out) else []
        if r.returncode == 0 and re.match(r"affected: \d+ of", said) and listed != ["all"]:
            pick.update(listed)
            notes.append(said)
        else:
            notes.append("the map of affected tests asks for all of them (%s): the hosted checks run those" % said)
    return pick, notes


def scrub(wt, commit, tmp):
    """no personal data in what is committed: the public list, and the private one when it is named"""
    tar, tree = os.path.join(tmp, "tree.tar"), os.path.join(tmp, "tree")
    git(wt, "archive", "-o", tar, commit)
    shutil.unpack_archive(tar, tree, "tar")
    lists = ["scrub-patterns.public.txt"] + [x for x in [os.environ.get("WUBER_SCRUB_PRIVATE") or os.environ.get("WUBER_PRIVATE_PATTERNS")] if x]
    for l in lists:
        r = subprocess.run([sys.executable, "scrub-check.py", tree, "--patterns", l], cwd=wt, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if r.returncode != 0:
            raise No("the scrub check found personal data or a word that may not be public:\n" + r.stdout.decode("utf-8", "replace").strip()[-800:])
    return len(lists)


def red_before(tests, start, wt, names):
    """which of these failing tests fail without the branch too"""
    git(wt, "checkout", "-q", "--detach", start)
    lst = os.path.join(tests.out, "names.txt")
    with open(lst, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(names) + "\n")
    (_, _, text), = tests.run([("before", [lua(), "tests/run.lua", "--names=tests/out/v3-join/names.txt"], PART_SECONDS)])
    return sorted(set(re.findall(r"^FAIL  (.*?)\r?$", text, re.M)))


def listed(tests, parts):
    """{test file: number of its tests}, from the test runner itself, without running one; None when it could not say"""
    tests.env["WUBER_LIST_PARTS"] = "1"
    try:
        (_, code, text), = tests.run([("list", [lua(), "tests/run.lua", "--files=" + ",".join(parts)], PART_SECONDS)])
    finally:
        del tests.env["WUBER_LIST_PARTS"]
    if code != 0 or not re.search(r"^0 passed, 0 failed", text, re.M):
        return None
    names = [l.split("\t")[1] for l in text.split("\n") if l.startswith("PART\t")]
    return {p: names.count(p) for p in parts}


def count_tests(tests, wt, sight, changed, start, now):
    """how many tests each changed old test file had and has: a loop over ten cases is ten"""
    files = [p for letter, p, _ in changed if letter not in "AD" and p in sight.old and p in sight.new and p.startswith("tests/") and p.endswith(".lua")]
    parts = [p[len("tests/"):-len(".lua")] for p in files]
    if not parts:
        return
    try:
        git(wt, "checkout", "-q", "--detach", start)
        before = listed(tests, parts)
    finally:
        git(wt, "checkout", "-q", "--detach", now)
    after = listed(tests, parts) if before else None
    for f, p in zip(files, parts):
        if after and before[p]:  # (else its text has the say)
            sight.counted[f] = (before[p], after[p])


def tell(facts):
    """what the joiner should look at: old tests, and rows in lists that let something through"""
    for lines in (facts["old"], facts["rows"]):
        for line in lines[:30]:
            say("note", line)
        if len(lines) > 30:
            say("note", "... and %d more like it" % (len(lines) - 30))


# ---------------------------------------------------------------- the commands

def scratch(repo, start):
    """the joiner's own worktree, clean and on this commit"""
    common = git(repo, "rev-parse", "--path-format=absolute", "--git-common-dir").strip()
    top = os.path.dirname(common.rstrip("/\\"))
    wt = os.path.join(os.path.dirname(top), os.path.basename(top) + "-wt", "v3-join-tool")
    if not os.path.isdir(wt):
        git(repo, "worktree", "prune")
        git(repo, "worktree", "add", "-q", "--detach", wt, start)
        open(os.path.join(git(wt, "rev-parse", "--absolute-git-dir").strip(), "v3-join"), "w").close()
    elif not os.path.exists(os.path.join((git(wt, "rev-parse", "--absolute-git-dir", check=False) or "").strip() or wt, "v3-join")):
        raise CanNot("%s is there and is not this tool's worktree: move it away" % wt)
    clean(wt, start)
    return wt


def clean(wt, start):
    for i in range(5):
        git(wt, "merge", "--abort", check=False)
        if git(wt, "reset", "-q", "--hard", check=False) is not None and git(wt, "checkout", "-q", "--detach", start, check=False) is not None \
                and git(wt, "clean", "-fdq", check=False) is not None and not dirty(wt, True):
            return
        time.sleep(1 + i)  # (Windows: a file a stopped test still held)
    raise CanNot("could not clean the joiner's worktree %s" % wt)


def join(a):
    repo, branch, t0 = a.repo, re.sub(r"^(refs/heads/|refs/remotes/)?(origin/)?", "", a.branch), time.time()
    if not branch.startswith(owners.PREFIX) or branch == BASE:
        raise CanNot("%s is not a version 3 work branch (claude/300-<part>-<what>)" % branch)
    common = git(repo, "rev-parse", "--path-format=absolute", "--git-common-dir").strip()
    lock = Lock(os.path.join(common, "v3-join.lock"))  # noqa: F841 (held until the process ends)
    if not a.no_fetch and git(repo, "remote", check=False).strip():
        git(repo, "-c", "maintenance.auto=false", "-c", "gc.auto=0", "fetch", "-q", "origin")
    die_together()
    was = rev(repo, BASE_REF)
    start = newer(repo, was, rev(repo, "refs/remotes/origin/" + BASE), BASE)
    if not start:
        raise CanNot("this clone does not know " + BASE)
    tip = newer(repo, rev(repo, "refs/heads/" + branch), rev(repo, "refs/remotes/origin/" + branch), branch)
    if not tip:
        raise CanNot("there is no branch " + branch)
    places = worktrees(repo)
    if BASE in places and dirty(places[BASE]):
        raise CanNot("%s is checked out in %s with uncommitted changes" % (BASE, places[BASE]))
    if branch in places and dirty(places[branch], True):
        raise No("%s has work that is not committed, in %s: it is not finished" % (branch, places[branch]))
    if ancestor(repo, tip, start):
        print("JOIN: YES: everything on %s is in %s already" % (branch, BASE))
        return 0
    mb = (git(repo, "merge-base", start, tip, check=False) or "").strip()
    if not mb:
        raise No("%s and %s have no commit in common" % (branch, BASE))

    # 1. whose files
    rules = owners.rules_at(repo, start)
    if rules is None:
        if owners.show(repo, tip, RULES) is None:
            raise CanNot("%s has no %s yet" % (BASE, RULES))
        rules = owners.rules_at(repo, tip)  # (the branch that brings the rules)
        say("owners", "%s has no rules yet: this branch brings them, nothing is judged" % BASE)
        judged = False
    else:
        judged = True
    if rules.wrong:
        raise CanNot("%s is not in order: %s" % (RULES, "; ".join(rules.wrong)))
    if judged:
        problems, facts = owners.judge_commits(repo, rules, branch, mb, tip)
        if problems:
            print(owners.report(branch, facts["part"], problems, "join: owners  "), flush=True)
            raise No("it may not change all it changes, or is not named after a part")
        missing = [f for f in rules.no_list if facts["part"] != "joiner" and owners.show(repo, tip, f) is None]
        if missing:
            raise No("%s is not in %s yet, so nobody knows the tests that must stay: join the branch that brings it first" % (missing[0], BASE))
    part = rules.part_of(branch)
    if not part:
        raise No("no part of version 3 is called like it")
    paths = [p for _, p, _ in owners.changes(repo, mb, tip)]
    n = int(git(repo, "rev-list", "--count", "%s..%s" % (start, tip)))
    say("branch", '%s (part "%s") at %s: %d commit%s, %d files' % (branch, part, tip[:9], n, "" if n == 1 else "s", len(paths)))
    if judged:
        say("owners", "OK")
    # (a word on the branch is enough here: the files are the same on the merged tree)
    machinery = [p for p in paths if MACHINERY.match(p) and rules.owner(p) != MERGED]
    if machinery and not a.suite_green:
        raise No(SUITE % ("it changes the test machinery", few(machinery)))

    # 2. the merge
    tmp = tempfile.mkdtemp(prefix="v3-join-")
    wt = scratch(repo, start)
    try:
        left = merge(wt, tip, rules, tmp)
        if left:
            raise No("it clashes with what is in %s already:\n%s\n  In the branch: python tools/v3/join.py sync, settle these, commit, and join again."
                     % (BASE, clash_text(repo, rules, left, mb, start)))
        both = [p for p in paths if rules.owner(p) == MERGED and git(repo, "diff", "--quiet", mb, start, "--", p, check=False) is None]
        say("merge", "OK" + (", entry by entry: " + ", ".join(both) if both else ""))
        for line in after_join(wt, branch, rules, start, tip):
            say("note", line)
        title = 'Join %s (part "%s")' % (branch, part)
        git(wt, "commit", "-q", "--allow-empty", "-m", title)
        merged = [p for _, p, _ in owners.changes(repo, start, rev(wt, "HEAD"))]
        # the merge can bring what the branch alone did not show (a file moved here, changed there): judge the result too
        tests = Tests(wt, a.jobs)
        if judged:
            now = rev(wt, "HEAD")
            changed = [c for c in owners.changes(repo, start, now) if c[1] != RULES]
            sight = owners.Sight(repo, rules, start, now, changed)
            count_tests(tests, wt, sight, changed, start, now)
            problems, facts = owners.judge(rules, branch, changed, owners.show(repo, now, "%s%s/retired.txt" % (owners.OWN_TESTS, part)) or "", sight)
            if problems:
                print(owners.report(branch, part, problems, "join: owners  "), flush=True)
                raise No("merged, it changes what it may not")
            tell(facts)
        wrong = unreadable(wt, rules, merged)
        if wrong:
            raise No("a shared list can not be read any more, and would clash with every later change to it:\n  " + "\n  ".join(wrong))
        wrong = owners.self_check(wt)
        if wrong:
            raise No("%s does not fit the merged files:\n  %s" % (RULES, "\n  ".join(wrong)))

        # 3. the proof
        k = scrub(wt, "HEAD", tmp)
        say("scrub", "OK (%d list%s)" % (k, "" if k == 1 else "s"))
        unknown = helpers(wt, rules, merged)[1]
        if unknown and not a.suite_green:
            raise No(SUITE % ("it changes files under tests/ that no test names", few(unknown)))
        extra, notes = test_parts(repo, wt, rules, part, merged, owners.show(repo, start, "tests/fixtures/affected-map.txt"), tmp)
        for line in notes:
            say("note", line)
        say("tests", "the quick check of the %d merged files, then %d test files of the part and its proof ..." % (len(merged), len(extra)))
        tests.quick(start)
        if not tests.why and extra:
            tests.lua_parts(extra)
        if tests.why:
            red = red_before(tests, start, wt, sorted(set(tests.failed))) if tests.failed else []
            text = "\n".join(tests.why)
            if tests.failed:
                text += "\nfailing tests:\n  " + "\n  ".join(sorted(set(tests.failed))[:20])
            if red:
                text += "\nThese fail without the branch too, so %s is red already: mend that first:\n  %s" % (BASE, "\n  ".join(red[:20]))
            raise No("tests fail on the merged tree:\n" + text)
        code = [p for p in merged if p.startswith("Wuber/") and p.endswith(".lua")]
        if code and tests.passed == 0:
            raise No("not one test ran for the changed addon files (%s)" % ", ".join(code[:3]))
        left = ", %d older test files left to the hosted checks" % tests.left if tests.left else ""
        say("tests", "%d passed, 0 failed%s" % (tests.passed, left))
        text = "%s\n\n%d tests passed on the merged tree (tools/v3/join.py)." % (title, tests.passed)
        if a.suite_green:
            text += "\nWhole suite: " + a.suite_green
        git(wt, "commit", "-q", "--allow-empty", "--amend", "-m", text)
        new = rev(wt, "HEAD")

        # 4. only now the base moves, and only if nobody moved it meanwhile
        if rev(repo, BASE_REF) != was:
            raise No("%s moved while the tests ran: join again" % BASE)
        if BASE in places:
            r = subprocess.run(["git", "-C", places[BASE], "merge", "-q", "--ff-only", new], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if r.returncode != 0:
                raise No("%s could not be moved in %s: %s" % (BASE, places[BASE], r.stdout.decode("utf-8", "replace").strip()[-300:]))
        else:
            git(repo, "update-ref", "-m", title, BASE_REF, new, was or "0" * 40)
        start = new
        print("JOIN: YES: %s is in %s (%s): %d tests passed%s, %d s. Not pushed yet: git push origin %s"
              % (branch, BASE, new[:9], tests.passed, left, time.time() - t0, BASE), flush=True)
        return 0
    finally:
        try:
            clean(wt, start)
        finally:
            shutil.rmtree(tmp, ignore_errors=True)


def sync(a):
    repo = a.repo
    branch = (git(repo, "symbolic-ref", "--short", "-q", "HEAD", check=False) or "").strip()
    if not branch.startswith(owners.PREFIX) or branch == BASE:
        raise CanNot("%s is not a version 3 work branch" % (branch or "no branch"))
    if dirty(repo) or rev(repo, "MERGE_HEAD"):
        raise CanNot("commit your work first")
    if not a.no_fetch and git(repo, "remote", check=False).strip():
        git(repo, "fetch", "-q", "origin")
    base = owners.base_commit(repo)
    what = rev(repo, a.source) if a.source else base
    if not what:
        raise CanNot("there is no " + a.source)
    if ancestor(repo, what, "HEAD"):
        print("sync: nothing new")
        return 0
    rules = owners.rules_at(repo, base)
    if rules is None or rules.wrong:
        raise CanNot("%s has no %s in order" % (BASE, RULES))
    tmp = tempfile.mkdtemp(prefix="v3-sync-")
    try:
        mb = git(repo, "merge-base", "HEAD", what).strip()
        # (main's copy of a generated file is no better than ours; the base's is)
        left = merge(repo, what, rules, tmp, theirs_generated=not a.source)
        if left:
            print("sync: settle these, then git add them and git commit (or go back: git merge --abort):\n" + clash_text(repo, rules, left, mb, what))
            return 1
        git(repo, "commit", "-q", "-m", "Take %s into %s" % (a.source or BASE, branch))
        print("sync: %s is in %s" % (a.source or BASE, branch))
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def generated(a):
    repo = a.repo
    if (git(repo, "symbolic-ref", "--short", "-q", "HEAD", check=False) or "").strip() != BASE:
        raise CanNot("this is for the worktree that has %s checked out" % BASE)
    if dirty(repo):
        raise CanNot("there are uncommitted changes")
    rules = owners.rules_at(repo, "HEAD")
    if rules is None:
        raise CanNot("no " + RULES)
    for _, cmd in rules.generated:
        words = shlex.split(cmd)
        words[0] = lua() if words[0] == "lua5.1" else words[0]
        r = subprocess.run(words, cwd=repo, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if r.returncode != 0:
            git(repo, "checkout", "-q", "--", *[f for f, _ in rules.generated])
            raise CanNot("%s: %s" % (cmd, r.stdout.decode("utf-8", "replace").strip()[-300:]))
    files = [f for f, _ in rules.generated]
    if not git(repo, "status", "--porcelain", "--", *files).strip():
        print("generated: all as they should be")
        return 0
    git(repo, "commit", "-q", "-m", "Generated files written new", "--", *files)
    print("generated: written new and committed: " + ", ".join(files))
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--repo", default=".")
    sub = ap.add_subparsers(dest="cmd", required=True)
    j = sub.add_parser("join")
    j.add_argument("branch")
    j.add_argument("--jobs", type=int, default=2)
    j.add_argument("--suite-green", metavar="WHERE")
    j.add_argument("--no-fetch", action="store_true")
    s = sub.add_parser("sync")
    s.add_argument("--from", dest="source")
    s.add_argument("--no-fetch", action="store_true")
    sub.add_parser("generated")
    a = ap.parse_args(argv)
    word = {"join": "JOIN: NO", "sync": "sync: NO", "generated": "generated: NO"}[a.cmd]
    signal.signal(signal.SIGTERM, lambda *_: (_ for _ in ()).throw(KeyboardInterrupt()))
    try:
        a.repo = git(a.repo, "rev-parse", "--show-toplevel").strip()
        return {"join": join, "sync": sync, "generated": generated}[a.cmd](a)
    except No as e:
        say("why", str(e))
        print("%s: %s stays out, %s is as it was: %s" % (word, a.branch, BASE, str(e).split("\n")[0].rstrip(":")), flush=True)
        return 1
    except (CanNot, owners.Trouble) as e:
        print("%s (not tried): %s" % (word, e), flush=True)
        return 2
    except KeyboardInterrupt:
        print("%s: stopped; %s is as it was" % (word, BASE), flush=True)
        return 1
    except Exception:  # a fault of this tool is never a yes
        traceback.print_exc(file=sys.stdout)
        print("%s (not tried): a fault in the tool itself, above" % word, flush=True)
        return 2


if __name__ == "__main__":
    sys.exit(main())
