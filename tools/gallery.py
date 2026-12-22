#!/usr/bin/env python3
"""The gallery: draws Wuber's screens outside the game, from made-up data, checks their layout, and makes one page to browse them.

  python tools/gallery.py trips            the screens whose name starts with "trips": pictures in both widths, in English and the
                                           nine languages, and the layout check on each (one screen: seconds)
  python tools/gallery.py trips --quick    English only
  python tools/gallery.py trips.           only the declared screen "trips" (tests/gallery/screens/trips.lua); trips.empty = one state
  python tools/gallery.py                  every screen (minutes)
  python tools/gallery.py --files Wuber/UI/Rider/Trips.lua      the screens those files draw
  python tools/gallery.py --list           every screen's name
  python tools/gallery.py --parts          the shared parts themselves on a few pages (tests/gallery/parts.lua), no screen; --parts sheet,rows

On demand (each takes a list, or "all"):
  --languages deDE,ruRU    --themes fel,frost    --looks all    the axes you name are multiplied with each other
  --sizes                  also the seven window sizes, the size card's two and the driving window's two
  --all                    every theme, every look, every size and every language, one after the other (not multiplied)
More: --out <folder> (default tests/out/gallery/<what you asked for>), --zoom 1..3 (default 2: each pixel of the player's screen is 2 x 2 in the
picture), --jobs N (default 2), --no-pictures (the check only), --no-check (the pictures only), --open (opens the page),
--over night,snow   what stands behind the window (tests/gallery/backdrops.py): a night scene and a snowy day, both by default, because glass
                    can only be judged over the darkest and the lightest world; dusk and black are plain
--on 2560x1440@1    on another monitor (@ the window's own size in Wuber's settings): the lines are one pixel thick on 1080, two on 2160

The pictures come from the layout check itself (tools/layout-check.lua --pictures): the screen that is judged is the screen that is drawn,
in the same moment. Words a screen must show are also judged in the picture itself: covered, or nearly the colour of what is behind them
("unreadable"). A language is drawn at its true width and judged with the check's margin (its words 8 or 15% wider), so a problem can be
listed for a picture that still looks fine. Not in a picture: 3D models, glows that only show under the mouse, movement; the game's own art
is a grey block. How to add a screen: tests/gallery/README.md.

Known problems (a screen's allow list, known = ...) are counted in the last line and marked on the page; they do not fail.

Exit: 0 no problems, 1 layout problems (one line each), 2 something could not run.
"""
import argparse
import html
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import webbrowser
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CHECK = os.path.join(HERE, "layout-check.lua")
# (the program's full path: a bare name is found by the shell, not by every way of starting a program)
LUA = shutil.which(os.environ.get("WUBER_LUA") or "lua5.1") or (not os.environ.get("WUBER_LUA") and shutil.which("lua")) or None
WINDOW = "1920x1080@1"
KEEP = ("PICTURE", "PROBLEM")
PICTURES = "gallery-pictures"


def beside(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


# (names only: what is behind the window is drawn in the worker processes, and needs Pillow)
OVER = ("night", "snow", "dusk", "black")


def renderer():
    """tools/living-shots.py, the picture tool the repository already has (its name is no module name)"""
    return beside("living_shots", os.path.join(HERE, "living-shots.py"))


_shots = _backs = None


def draw(job):
    """one drawing list -> one picture (in a worker process)"""
    global _shots, _backs
    src, dst, over, zoom = job
    if _shots is None:
        _shots = renderer()
        _backs = beside("backdrops", os.path.join(ROOT, "tests", "gallery", "backdrops.py"))
    with open(src, "r", encoding="utf-8") as fh:
        scene = json.load(fh)
    _shots.SCALE = zoom * (scene.get("px") or 1)
    back = _backs.paint(over)
    img, _ = _shots.render(scene, os.path.basename(dst), back)
    img.save(dst)
    return img.size, _shots.unreadable(scene, back)


def picture_name(row):
    parts = [row["shot"].replace("/", "-"), row["lang"] or "enUS", row["look"], row["theme"], "" if row["cfg"] == WINDOW else row["cfg"],
             "" if row.get("over", OVER[0]) == OVER[0] else row["over"]]
    return re.sub(r"[^\w.@,-]", "_", "__".join(p for p in parts if p)) + ".png"


def read_rows(folder):
    """pictures.tsv of one run of the check -> (pictures, problems)"""
    pics, probs = [], []
    path = os.path.join(folder, "pictures.tsv")
    if not os.path.isfile(path):
        return pics, probs
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            f = line.rstrip("\r\n").split("\t")
            if f[0] not in KEEP or len(f) < 7:
                continue
            row = dict(zip(("row", "cfg", "lang", "shot", "theme", "look", "file"), f))
            if f[0] == "PICTURE":
                pics.append(row)
            else:
                row.update(zip(("state", "kind", "what", "detail"), f[7:] + [""] * 4))
                probs.append(row)
    return pics, probs


def runs_for(o):
    """the runs of the layout check this call needs: [(name, arguments, draws, judges)]"""
    pick = []
    if o.screens:
        pick = ["--screen", ",".join(o.screens)]
    elif o.files:
        pick = ["--files"] + o.files
    themes, looks = o.themes, o.looks
    worn = (["--themes", themes] if themes else []) + (["--looks", looks] if looks else [])
    base = ["--config", o.on]
    runs = []
    if o.parts:  # tests/gallery/parts.lua: the shared parts themselves, no screen
        size = o.on.split(",")[0]
        for lang in (o.languages or "enUS").split(","):
            runs.append(("the parts, " + lang, ["parts", "all" if o.parts is True else o.parts, looks or "mix", themes or "classic", "-" if lang == "enUS" else lang, size], True, True))
        return runs

    def languages(names, wear):
        if not o.no_pictures:
            runs.append(("languages", ["--locales", names, "--no-margin", "--fit-known", "none"] + wear + pick, True, False))
        if not o.no_check:
            runs.append(("languages, judged with their margin", ["--locales", names] + wear + pick, False, True))

    if o.all:
        runs.append(("English", base + pick, True, True))
        runs.append(("themes", base + ["--themes", "all"] + pick, True, True))
        runs.append(("looks", base + ["--looks", "all"] + pick, True, True))
        runs.append(("sizes", ["--sizes"] + pick, True, True))
        languages("all", [])
        return runs
    if o.languages and worn:
        languages(o.languages, worn)
        return runs
    if o.languages:
        languages(o.languages, [])
    else:
        runs.append(("English", base + worn + pick, True, True))
        if not worn and not o.quick and not o.sizes:
            languages("all", [])
    if o.sizes:
        runs.append(("sizes", ["--sizes"] + worn + pick, True, True))
    return runs


def check(name, args, folder, o, draws, judges):
    """one run of tools/layout-check.lua; says its problems; -> (exit code, pictures, problems)"""
    os.makedirs(folder, exist_ok=True)
    where = folder.replace("\\", "/")
    if args[0] == "parts":
        p = subprocess.run([LUA, "tests/gallery/parts.lua", where] + args[1:], cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if p.returncode:
            print("%s: %s" % (name, p.stdout.decode("utf-8", "replace").strip()))
        return (2 if p.returncode else 0,) + read_rows(folder)
    cmd = [LUA, "tools/layout-check.lua"] + args + ["--jobs", str(o.jobs)] + (["--pictures", where] if draws and not o.no_pictures else ["--report", where])
    p = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    out, err = p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace")
    if judges:
        for line in out.splitlines():
            if " | " in line or line.startswith("note: declared screen"):
                print(line)
    code = p.returncode if p.returncode in (0, 1) else 2
    if code == 2:
        for line in (out + err).splitlines():
            if re.search(r"could not run|Lua error|broken run|no shot was taken|^layout-check: [^\d]", line) and "problems per kind" not in line:
                print("%s: %s" % (name, line))
        code = 2
    pics, probs = read_rows(folder)
    if not judges:
        code, probs = (2 if code == 2 else 0), []
    return code, (pics if draws else []), probs


PAGE = os.path.join(HERE, "gallery-page.html")


def write_page(out, pics, probs, seconds):
    """one page, everything in it but the pictures: they lie beside it"""
    by = {}
    for p in probs:
        if p["state"] == "allowed":
            continue
        by.setdefault((p["shot"], p["lang"], p["theme"], p["look"], p["cfg"]), []).append((p.get("over"), [p["state"], p["kind"], p["what"], p["detail"]]))
    rows = []
    for p in pics:
        shot, view = p["shot"].rsplit("/", 1)
        rows.append({"shot": shot, "view": view, "lang": p["lang"] or "enUS", "theme": p["theme"], "look": p["look"],
                     "size": p["cfg"], "over": p.get("over", ""), "png": PICTURES + "/" + p["png"], "w": p["w"], "h": p["h"],
                     # (what is judged in the picture itself is that picture's, over the night or over the snow)
                     "problems": [x for over, x in by.get((p["shot"], p["lang"], p["theme"], p["look"], p["cfg"]), []) if over in (None, p.get("over"))]})
    with open(PAGE, "r", encoding="utf-8") as fh:
        text = fh.read()
    data = json.dumps(rows, ensure_ascii=False).replace("</", "<\\/")
    note = "%d pictures, made %s in %d s" % (len(rows), time.strftime("%d %b %Y %H:%M"), seconds)
    text = text.replace("{{NOTE}}", html.escape(note)).replace("{{DATA}}", data)
    path = os.path.join(out, "index.html")
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    return path


def clean(out):
    """an earlier run's own pictures go; anything else in the folder stays"""
    d = os.path.join(out, PICTURES)
    if os.path.isdir(d):
        shutil.rmtree(d)
    os.makedirs(d)


def folder_for(o):
    """a folder of its own for each thing asked for, so that two builders' runs in one tree do not meet"""
    asked = o.parts and ["parts"] or o.screens or [os.path.splitext(os.path.basename(f))[0] for f in o.files or []] or ["all"]
    name = re.sub(r"[^\w.-]+", "_", "+".join(asked)).strip("._") or "all"
    return os.path.join(ROOT, "tests", "out", "gallery", name[:80])


def hold(out):
    """this folder is ours until the program ends (however it ends): the open file that says so, or None when another run has it"""
    fh = open(os.path.join(out, ".busy"), "a+")
    try:
        if os.name == "nt":
            import msvcrt
            fh.seek(0)
            msvcrt.locking(fh.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(fh, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        fh.close()
        return None
    return fh


def options(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("screens", nargs="*")
    ap.add_argument("--files", nargs="+")
    for name in ("languages", "themes", "looks"):
        ap.add_argument("--" + name)
    for name in ("sizes", "all", "quick", "list", "no-pictures", "no-check", "open"):
        ap.add_argument("--" + name, action="store_true")
    ap.add_argument("--parts", nargs="?", const=True)
    ap.add_argument("--out")
    ap.add_argument("--over", default="night,snow")
    ap.add_argument("--on", default=WINDOW)
    ap.add_argument("--zoom", type=float, default=2)
    ap.add_argument("--jobs", type=int, default=2)
    o = ap.parse_args(argv)
    if o.parts and (o.screens or o.files or o.sizes or o.all):
        ap.error("--parts draws the shared parts alone: --looks, --themes, --languages, --on and --over go with it")
    if o.screens and o.files:
        ap.error("name screens or --files, not both")
    if o.no_pictures and o.no_check:
        ap.error("--no-pictures and --no-check leave nothing to do")
    if not 0.5 <= o.zoom <= 3 or o.jobs < 1:
        ap.error("--zoom 0.5 to 3, --jobs 1 or more")
    o.over = list(OVER) if o.over == "all" else [x for x in o.over.split(",") if x]
    if not o.over or any(x not in OVER for x in o.over):
        ap.error("--over takes " + ", ".join(OVER) + " or all")
    if not re.match(r"^\d+x\d+@[\d.]+(,ui[\d.]+)?$", o.on):
        ap.error("--on takes a screen and the window's size on it, such as 2560x1440@1")
    o.out = o.out or folder_for(o)
    return o


def main(argv=None):
    for s in (sys.stdout, sys.stderr):
        try:
            s.reconfigure(encoding="utf-8")
        except (AttributeError, ValueError):
            pass
    o = options(argv)
    if LUA is None:
        print("gallery: no lua5.1 found (put it on the PATH, or name it in WUBER_LUA)")
        return 2
    if o.list:
        return subprocess.run([LUA, "tools/layout-check.lua", "--list"], cwd=ROOT).returncode
    if not o.no_pictures:
        try:
            import PIL  # noqa: F401
        except ImportError:
            print("gallery: the pictures need Pillow (pip install pillow); --no-pictures runs the check without them")
            return 2
    start = time.time()
    out = os.path.abspath(o.out)
    os.makedirs(out, exist_ok=True)
    held = hold(out)
    if held is None:
        print("gallery: another run is drawing into %s: wait for it, or name another folder with --out" % out)
        return 2
    lists = tempfile.mkdtemp(prefix="wuber-gallery-")
    try:
        return draw_all(o, out, lists, start)
    finally:
        held.close()
        shutil.rmtree(lists, ignore_errors=True)


def draw_all(o, out, lists, start):
    """every run this call needs, the pictures, the page and the last line; -> the exit code"""
    clean(out)
    judged = not o.no_check
    worst, pics, probs, done = 0, [], [], set()
    with ProcessPoolExecutor(max_workers=o.jobs) as pool:
        for i, (name, args, draws, judges) in enumerate(runs_for(o)):
            folder = os.path.join(lists, str(i))
            code, new, bad = check(name, args, folder, o, draws, judges and judged)
            worst = max(worst, code)
            probs += bad
            todo = []
            for row in new:
                for over in o.over:
                    one = dict(row, over=over)
                    one["png"] = picture_name(one)
                    if one["png"] not in done:
                        done.add(one["png"])
                        todo.append(one)
            jobs = [(os.path.join(folder, r["file"]), os.path.join(out, PICTURES, r["png"]), r["over"], o.zoom) for r in todo]
            for row, (size, dark) in zip(todo, pool.map(draw, jobs)):
                row["w"], row["h"] = round(size[0] / o.zoom), round(size[1] / o.zoom)
                for words, why in dark if judged else ():
                    probs.append(dict(row, state="fails", kind="unreadable", what='"%s"' % words, detail=why))
                    worst = max(worst, 1)
                    worn = "/".join(x for x in (row["look"], row["theme"], "over " + row["over"]) if x)
                    print("%s%s | %s | \"%s\" | unreadable: %s   (in %s)" % (row["lang"] + ":" if row["lang"] else "", row["shot"], row["cfg"], words, why, worn))
            pics += todo
            if draws and not o.no_pictures:
                page = write_page(out, pics, probs, time.time() - start)
                print("gallery: %s: %d pictures after %d s" % (name, len(todo), time.time() - start), flush=True)
    failing = {(p["shot"], p["lang"], p["theme"], p["look"], p["kind"], p["what"]) for p in probs if p["state"] == "fails"}
    if not o.no_pictures:
        page = write_page(out, pics, probs, time.time() - start)
        print("gallery: open " + page)
        if o.open:
            webbrowser.open("file:///" + page.replace("\\", "/"))
    if worst == 0 and not o.no_pictures and not pics:
        worst = 2
    known = {(p["shot"], p["lang"], p["kind"], p["what"]) for p in probs if p["state"] == "known"}
    verdict = {0: "no problems", 1: "%d layout problems" % len(failing), 2: "something could not run"}[worst]
    if known:
        verdict += ", %d known problems (marked on the page, not failing)" % len(known)
    print("gallery: %d pictures, %s, %d s" % (len(pics), verdict, time.time() - start))
    return worst


if __name__ == "__main__":
    sys.exit(main())
