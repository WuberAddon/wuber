#!/usr/bin/env python3
"""Mark or unmark a test install of Wuber, and install one into the game.

A test build (the one the maintainer looks at in the game before it is published) keeps its plain version
number, because Leylines and every version gate read it. It is marked by ONE line in the installed Wuber.toc:

    ## X-Wuber-Test-Build: 1

The addon reads that field at run time (W.IsTestBuild). While it is there, the build says "a.b.c-dev" on the wire
(W.WireVersion), so players on an older Wuber do not think a newer one is out, and it does not take the founder's
word alone. The published zip never has the line: tools/make_release_zip.py refuses a zip whose toc has it.

  python tools/test-build.py mark   <Wuber folder>     add the line (nothing else changes; running it twice is fine)
  python tools/test-build.py unmark <Wuber folder>     take the line out
  python tools/test-build.py check  <Wuber folder|zip>   exit 0 when there is NO marker, 1 when there is one
  python tools/test-build.py install --worktree <checkout> [--addons <AddOns folder>] [--check]
        copies <checkout>/Wuber to the game's AddOns folder WITH the marker. Refuses while Wow.exe runs. The old
        folder is moved (never deleted) to _to_delete/backup-<stamp>-test-build next to the Interface folder and
        logged with the script named in the WUBER_TODEL environment variable, when it is set. Prints "identical" when the installed files
        match the copy byte for byte (apart from the one marker line). --check only compares, changes nothing.
"""
import argparse, datetime, hashlib, os, re, shutil, subprocess, sys, zipfile

KEY = "X-Wuber-Test-Build"
LINE = "## %s: 1" % KEY
DEFAULT_ADDONS = r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
LINE_RE = re.compile(r"^## *%s:.*\r?\n?" % re.escape(KEY), re.M)


def toc_path(folder):
    p = os.path.join(folder, "Wuber.toc")
    if not os.path.isfile(p):
        sys.exit("no Wuber.toc in %s" % folder)
    return p


def read(p):
    with open(p, "rb") as f:
        return f.read().decode("utf-8")


def write(p, text):
    with open(p, "wb") as f:
        f.write(text.encode("utf-8"))


def marked(text):
    return LINE_RE.search(text) is not None


def add_marker(text):
    """The toc text with the marker line right after the ## Version line (once)."""
    text = LINE_RE.sub("", text)
    nl = "\r\n" if "\r\n" in text else "\n"
    m = re.search(r"^## Version:[^\r\n]*(\r?\n)", text, re.M)
    if not m:
        sys.exit("Wuber.toc has no ## Version line")
    return text[:m.end()] + LINE + nl + text[m.end():]


def remove_marker(text):
    return LINE_RE.sub("", text)


def mark(folder):
    p = toc_path(folder)
    write(p, add_marker(read(p)))


def unmark(folder):
    p = toc_path(folder)
    write(p, remove_marker(read(p)))


def has_marker(target):
    """True when the folder's Wuber.toc, or the zip's Wuber/Wuber.toc, carries the marker."""
    if os.path.isdir(target):
        return marked(read(toc_path(target)))
    with zipfile.ZipFile(target) as z:
        names = [n for n in z.namelist() if n.lower().endswith(".toc")]
        return any(marked(z.read(n).decode("utf-8", "replace")) for n in names)


def hmap(root, skip_toc_marker=False):
    out = {}
    for d, _, fs in os.walk(root):
        for f in fs:
            p = os.path.join(d, f)
            data = open(p, "rb").read()
            rel = os.path.relpath(p, root).lower()
            if skip_toc_marker and rel.endswith(".toc"):
                data = remove_marker(data.decode("utf-8", "replace")).encode("utf-8")
            out[rel] = hashlib.sha256(data).hexdigest()
    return out


def install(worktree, addons, check_only):
    src = os.path.join(worktree, "Wuber")
    if not os.path.isdir(src):
        sys.exit("no Wuber folder in %s" % worktree)
    running = subprocess.run(["tasklist", "/FI", "IMAGENAME eq Wow.exe"], capture_output=True, text=True).stdout
    if "Wow.exe" in running:
        sys.exit("STOPPED: Wow.exe is running")
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    build = os.path.join(os.environ.get("TEMP", "."), "test-build-" + stamp)
    # (a feature's tests live in its own folder, Wuber/Features/<Name>/tests: never installed, as tools/make_release_zip.py keeps them out of the zip)
    shutil.copytree(src, os.path.join(build, "Wuber"), ignore=shutil.ignore_patterns("tests"))
    mark(os.path.join(build, "Wuber"))
    dest = os.path.join(addons, "Wuber")
    if not check_only:
        if os.path.isdir(dest):
            backup = os.path.join(os.path.dirname(addons), "_to_delete", "backup-%s-test-build" % stamp)
            os.makedirs(backup)
            todel = os.environ.get("WUBER_TODEL")
            if todel and os.path.isfile(todel):
                subprocess.run([sys.executable, todel, os.path.dirname(backup)])
            shutil.move(dest, os.path.join(backup, "Wuber"))
        shutil.copytree(os.path.join(build, "Wuber"), dest)
    want = hmap(os.path.join(build, "Wuber"))
    have = hmap(dest) if os.path.isdir(dest) else {}
    diff = [k for k in want if have.get(k) != want[k]] + [k for k in have if k not in want]
    print("Wuber: %d files, %s, marker %s" % (len(want), "identical" if not diff else "%d differ" % len(diff),
                                                "present" if os.path.isdir(dest) and has_marker(dest) else "absent"))
    for k in diff[:20]:
        print("  differs:", k)
    return 1 if diff else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    for n in ("mark", "unmark", "check"):
        sp = sub.add_parser(n)
        sp.add_argument("target")
    sp = sub.add_parser("install")
    sp.add_argument("--worktree", required=True)
    sp.add_argument("--addons", default=DEFAULT_ADDONS)
    sp.add_argument("--check", action="store_true")
    a = ap.parse_args()
    if a.cmd == "mark":
        mark(a.target)
    elif a.cmd == "unmark":
        unmark(a.target)
    elif a.cmd == "check":
        if has_marker(a.target):
            print("MARKED: %s carries %s" % (a.target, KEY))
            return 1
        print("clean: %s has no %s" % (a.target, KEY))
    else:
        return install(a.worktree, a.addons, a.check)
    return 0


if __name__ == "__main__":
    sys.exit(main())
