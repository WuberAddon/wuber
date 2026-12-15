#!/usr/bin/env python3
"""release-warm.py: keep the next release's text warm, built from one small file per pull request.

    python tools/release-warm.py [--version X.Y.Z] [--out DIR] [--no-map] [--lua EXE]
    python tools/release-warm.py --check                       only check the change files (exit 1 on a problem)

Every pull request that changes something worth a line may add ONE file release/changes/<N>.md, where <N> is the
pull request number, or a short name in lower case (the branch topic) while the number is not known yet. Because each
pull request adds its own file and nothing else in release/, two pull requests never conflict over the changelog.
The format (see release/changes/README.md):

    For: drivers                 (drivers, riders, everyone or developers; default everyone)
    Changelog: One line for release/CHANGELOG-<version>.md, in plain words. (#123)
    Player text: One line for the CurseForge file page, or "none" (nothing a player sees).
    Restart: yes                 (optional: the change adds addon files, so /reload is not enough)

From those files this tool writes, newest first (numbered files from the highest number down, named files first):
    release/DRAFT-CHANGELOG-<version>.md     the changelog draft, laid out like release/CHANGELOG-2.4.9.md
    release/DRAFT-PLAYER-TEXT-<version>.md   the player text draft for the file page (its last line links to the CurseForge page)
and regenerates the architecture map (lua5.1 tools/map.lua --write, ARCHITECTURE.md).
With --out DIR all three go into DIR instead (ARCHITECTURE.md as DIR/ARCHITECTURE.md) and the checkout is not
changed; the last line says whether the committed ARCHITECTURE.md is up to date.

The version: --version, else the TOC's ## Version without "-dev" when it has "-dev", else the TOC's version with the
last number plus one (the TOC then names the release the drafts start from).
The drafts are drafts: the release editor still reads and edits them; release-text-check.py --release checks them.
Exit 0: fine. Exit 1: a problem with a change file or the map. Exit 2: bad usage. Python 3, standard library only.
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CHANGES = os.path.join("release", "changes")
SECTIONS = [("drivers", "For drivers"), ("riders", "For riders"), ("everyone", "For everyone"),
            ("developers", "For developers")]
NAME_OK = re.compile(r"^(?:[0-9]+|[a-z0-9][a-z0-9._-]*)\.md$")
SKIP = {"readme.md"}
FIELD = re.compile(r"^([A-Za-z][A-Za-z ]*?)\s*:\s*(.*)$")
KNOWN = {"for", "changelog", "player text", "restart"}
DOWNLOAD_LINE = "[Get Wuber on CurseForge](https://www.curseforge.com/wow/addons/wuber)"
RELOAD = "~~/reload~~".replace("~~", chr(96))


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def parse_change(name, text):
    """(entry dict, [problems]) for one change file. entry: name, number, for, changelog, player, restart."""
    problems = []
    fields = {}
    for n, raw in enumerate(text.replace("\r\n", "\n").split("\n"), 1):
        line = raw.strip()
        if not line or line.startswith("#") or line.startswith("<!--"):
            continue
        m = FIELD.match(line)
        if not m or m.group(1).lower() not in KNOWN:
            problems.append("%s:%d: not a field line (For:, Changelog:, Player text:, Restart:)" % (name, n))
            continue
        key = m.group(1).lower()
        if key in fields:
            problems.append("%s:%d: %s: given twice (one line each)" % (name, n, m.group(1)))
            continue
        fields[key] = m.group(2).strip()
    number = name[:-3] if name[:-3].isdigit() else None
    who = (fields.get("for") or "everyone").lower()
    if who not in dict(SECTIONS):
        problems.append("%s: For: %s (want drivers, riders, everyone or developers)" % (name, who))
    log = fields.get("changelog", "")
    if not log:
        problems.append("%s: no Changelog: line" % name)
    player = fields.get("player text", "")
    if not player:
        problems.append('%s: no Player text: line (write "none" when players see nothing)' % name)
    restart = (fields.get("restart") or "no").lower()
    if restart not in ("yes", "no"):
        problems.append("%s: Restart: %s (want yes or no)" % (name, restart))
    if number and log and not re.search(r"#%s(?![0-9])" % number, log):
        log = "%s (#%s)" % (log, number)
    entry = {"name": name, "number": int(number) if number else None, "for": who, "changelog": log,
             "player": "" if player.lower() == "none" else player, "restart": restart == "yes"}
    return entry, problems


def load_changes(root):
    """(entries newest first, problems)."""
    folder = os.path.join(root, CHANGES)
    entries, problems = [], []
    if not os.path.isdir(folder):
        return entries, problems
    for name in sorted(os.listdir(folder)):
        if name.lower() in SKIP or os.path.isdir(os.path.join(folder, name)):
            continue
        if not NAME_OK.match(name):
            problems.append("%s: the name must be <pull request number>.md or <lower-case-words>.md" % name)
            continue
        e, p = parse_change(name, read(os.path.join(folder, name)))
        entries.append(e)
        problems += p
    named = [e for e in entries if e["number"] is None]
    numbered = sorted([e for e in entries if e["number"] is not None], key=lambda e: -e["number"])
    return named + numbered, problems


def toc_version(root):
    m = re.search(r"^## Version: *(\S+)", read(os.path.join(root, "Wuber", "Wuber.toc")), re.M)
    if not m:
        raise SystemExit("release-warm: Wuber/Wuber.toc has no ## Version")
    return m.group(1)


def next_version(toc):
    """(target version, the version the drafts start from or None)."""
    if toc.endswith("-dev"):
        return toc[:-4], None
    parts = toc.split(".")
    if len(parts) != 3 or not all(p.isdigit() for p in parts):
        raise SystemExit("release-warm: cannot work out the next version from %s: give --version" % toc)
    return "%s.%s.%d" % (parts[0], parts[1], int(parts[2]) + 1), toc


def changelog_text(version, since, entries):
    out = ["# Wuber %s (draft)" % version, "",
           "<!-- Generated by tools/release-warm.py from release/changes/. Edit those files, not this one. -->", ""]
    out.append(("This is everything since Wuber %s (the v%s tag), newest first." % (since, since)) if since
               else "This is everything since the last release, newest first.")
    out.append("")
    if any(e["restart"] for e in entries):
        out.append("**Upgrading:** this update adds new addon files, so exit the game completely and start it again. "
                   "A %s is not enough." % RELOAD)
    else:
        out.append("**Upgrading:** just replace the folder. This update adds no new addon files, so a %s is enough."
                   % RELOAD)
    for key, title in SECTIONS:
        lines = [e for e in entries if e["for"] == key]
        if not lines:
            continue
        out += ["", "## " + title]
        if key == "developers":
            out.append("Nothing here is visible in the game.")
        out += ["- " + e["changelog"] for e in lines]
    if not entries:
        out += ["", "No changes yet: no files in release/changes/."]
    return "\n".join(out) + "\n"


def player_text(version, since, entries):
    out = ["# Wuber %s: player text (draft)" % version, "",
           "<!-- Generated by tools/release-warm.py from release/changes/. Edit those files, not this one. -->", "",
           "## File page changelog", "", "# Wuber %s" % version, ""]
    out.append(("This update covers everything since Wuber %s." % since) if since else
               "This update covers everything since the last release.")
    if any(e["restart"] for e in entries):
        out += ["", "**Full game restart needed:** this update adds new addon files. A %s is not enough." % RELOAD]
    shown = [e for e in entries if e["player"]]
    for key, title in SECTIONS:
        lines = [e for e in shown if e["for"] == key]
        if lines:
            out += ["", "### " + title, ""] + ["* " + e["player"] for e in lines]
    if not shown:
        out += ["", "Nothing for players yet."]
    out += ["", DOWNLOAD_LINE]
    return "\n".join(out) + "\n"


def write(path, text):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def make_map(root, lua, out_dir):
    """(ok, line). Regenerates ARCHITECTURE.md (into out_dir when given)."""
    try:
        r = subprocess.run([lua, os.path.join("tools", "map.lua")], cwd=root, capture_output=True)
    except OSError as e:
        return False, "map: cannot run %s: %s (set WUBER_LUA or --lua)" % (lua, e)
    if r.returncode != 0:
        return False, "map: tools/map.lua failed: %s" % r.stderr.decode("utf-8", "replace").strip()[-300:]
    text = r.stdout.decode("utf-8").replace("\r\n", "\n")
    committed = os.path.join(root, "ARCHITECTURE.md")
    old = read(committed).replace("\r\n", "\n") if os.path.exists(committed) else None
    same = old == text
    if out_dir:
        write(os.path.join(out_dir, "ARCHITECTURE.md"), text)
        return True, "map: %s" % ("ARCHITECTURE.md is up to date" if same else
                                  "ARCHITECTURE.md is out of date (new copy in %s)" % out_dir)
    if not same:
        write(committed, text)
    return True, "map: %s" % ("ARCHITECTURE.md is up to date" if same else "ARCHITECTURE.md regenerated")


def main(argv, root=ROOT):
    args = list(argv)
    opts = {"--version": None, "--out": None, "--lua": None}
    flags = {"--check": False, "--no-map": False}
    while args:
        a = args.pop(0)
        if a in opts and args:
            opts[a] = args.pop(0)
        elif a in flags:
            flags[a] = True
        else:
            sys.stderr.write(__doc__)
            return 2
    entries, problems = load_changes(root)
    for p in problems:
        print("release-warm: " + p)
    if flags["--check"]:
        print("release-warm: %d change files, %d problems" % (len(entries), len(problems)))
        return 1 if problems else 0
    if problems:
        print("release-warm: fix the change files first; nothing written")
        return 1
    toc = toc_version(root)
    if opts["--version"]:
        version = opts["--version"]
        since = None if toc.endswith("-dev") or toc == version else toc
    else:
        version, since = next_version(toc)
    if not re.match(r"^\d+\.\d+\.\d+$", version):
        sys.stderr.write("release-warm: --version %s: a release number is a.b.c\n" % version)
        return 2
    out_dir = opts["--out"]
    target = out_dir or os.path.join(root, "release")
    cl = os.path.join(target, "DRAFT-CHANGELOG-%s.md" % version)
    pt = os.path.join(target, "DRAFT-PLAYER-TEXT-%s.md" % version)
    write(cl, changelog_text(version, since, entries))
    write(pt, player_text(version, since, entries))
    print("release-warm: version %s, %d change files (%d with player text)" %
          (version, len(entries), sum(1 for e in entries if e["player"])))
    print("release-warm: wrote %s" % cl)
    print("release-warm: wrote %s" % pt)
    if flags["--no-map"]:
        print("map: skipped (--no-map)")
        return 0
    lua = opts["--lua"] or os.environ.get("WUBER_LUA") or os.environ.get("LUA") or "lua5.1"
    ok, line = make_map(root, lua, out_dir)
    print(line)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
