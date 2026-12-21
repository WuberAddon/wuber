"""tools/release-holds.py: is anything open that says "do not ship <x.y.z> yet"? (tools/release.sh asks before READY and before --ship)

17 Dec 2026: 2.7.4 was called READY at 07:16 while a review had said "hold" since 04:39 and the repair was an open pull request into
release/2.7.4. Both were written down; nothing read them.

    python tools/release-holds.py <x.y.z> --prs FILE [--dir FOLDER ...]        exit 0: nothing open   1: open holds   2: cannot tell
--prs FILE: the output of  gh pr list --base release/<x.y.z> --state open --json number,title  (tools/release.sh writes it)

What counts as open:
  * a review that says hold: a .md file directly in a hold folder, or in this repository's release/ folder, that names the version
    ("2.7.4", or "274" as a word of its file name) and has a line "Verdict: hold ..." (bold or not) among its first 40 lines.
    Hold folders: --dir, else WUBER_HOLD_DIR, else git config wuber.holdDir (several: separated by ";"). None set: it says so.
    The hold is closed by a line in the SAME file that starts with "Hold lifted:" and says why. A later report that says "ready" does
    not close it: the job that builds a release must not be the one that clears it by accident.
  * an open pull request (a draft too) with base release/<x.y.z>.
"""
import argparse, glob, json, os, re, subprocess, sys

HOLD = re.compile(r"^[\s>#*_-]*verdict\s*[*_]*\s*:\s*[*_]*\s*hold\b", re.I)
LIFTED = re.compile(r"^[\s>#*_-]*hold lifted\s*[*_]*\s*:\s*[*_]*\s*\S", re.I)


def configured():
    r = subprocess.run(["git", "config", "--get", "wuber.holdDir"], capture_output=True, text=True, encoding="utf-8", errors="replace",
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return r.stdout.strip()


DOTTED_VER = re.compile(r"(?<![\d.])\d+\.\d+\.\d+(?!\d|\.\d)")


def names_version(name, head, ver):
    text = name + "\n" + head
    if re.search(r"(?<![\d.])" + re.escape(ver) + r"(?!\d|\.\d)", text):
        return True
    short = ver.replace(".", "")
    if re.search(r"(?<!\d)" + short + r"(?!\d)", name):
        # Dotless short forms collide once parts reach two digits (e.g. 2.1.10 and 2.11.0 are both 2110):
        # ignore the short form when the file names a different dotted version.
        others = set(DOTTED_VER.findall(text))
        return not others or ver in others
    return False


def open_holds(folder, ver):
    """[(file, the verdict line)] of the reviews in folder that still say hold for ver."""
    out = []
    for path in sorted(glob.glob(os.path.join(glob.escape(folder), "*.md"))):
        with open(path, encoding="utf-8-sig", errors="replace") as f:
            lines = f.read().splitlines()
        verdict = next((l.strip() for l in lines[:40] if HOLD.match(l)), None)
        if verdict and names_version(os.path.basename(path), "\n".join(lines[:40]), ver) and not any(LIFTED.match(l) for l in lines):
            out.append((path, verdict))
    return out


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("version")
    ap.add_argument("--dir", action="append", default=[])
    ap.add_argument("--prs", required=True)
    a = ap.parse_args(argv)
    dirs = [d for d in a.dir if d]
    if not dirs:
        conf = os.environ.get("WUBER_HOLD_DIR") or configured()
        dirs = [d.strip() for d in conf.split(";") if d.strip()]
    if not dirs:
        print("note: no hold folder is set (WUBER_HOLD_DIR or git config wuber.holdDir): only this repository and GitHub were read")
    bad = []
    for d in dirs:
        if not os.path.isdir(d):
            print("cannot tell: the hold folder %s is not there" % d)
            return 2
    for d in dirs + (["release"] if os.path.isdir("release") else []):
        for path, verdict in open_holds(d, a.version):
            bad.append("%s says: %s" % (path.replace("\\", "/"), verdict.strip("*_ ")[:160]))
    try:
        with open(a.prs, encoding="utf-8") as f:
            prs = json.loads(f.read())
    except (OSError, ValueError) as e:
        print("cannot tell: the list of open pull requests into release/%s is not readable: %s" % (a.version, e))
        return 2
    bad += ["pull request #%s into release/%s is still open: %s" % (p.get("number"), a.version, p.get("title")) for p in prs]
    for b in bad:
        print("open: " + b)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
