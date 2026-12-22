#!/usr/bin/env python3
"""The gallery: draws Wuber's screens outside the game, from made-up data, checks their layout, and makes one page to browse them.

  python tools/gallery.py trips            the screens whose name starts with "trips": pictures in both widths, in English and the
                                           nine languages, and the layout check on each (one screen: seconds)
  python tools/gallery.py trips --quick    English only
  python tools/gallery.py trips.           only the declared screen "trips" (tests/gallery/screens/trips.lua); trips.empty = one state
  python tools/gallery.py                  every screen (minutes)
  python tools/gallery.py --files Wuber/UI/Rider/Trips.lua      the screens those files draw
  python tools/gallery.py --list           every screen's name

On demand (each takes a list, or "all"):
  --languages deDE,ruRU    --themes fel,frost    --looks all    the axes you name are multiplied with each other
  --sizes                  also the seven window sizes, the size card's two and the driving window's two
  --all                    every theme, every look, every size and every language, one after the other (not multiplied)
More: --out <folder> (default tests/out/gallery), --over night|snow|black (what stands behind the window), --zoom 1..3, --jobs N (default 2),
--no-pictures (the check only), --no-check (the pictures only), --open (opens the page).

The pictures come from the layout check itself (tools/layout-check.lua --pictures): the screen that is judged is the screen that is drawn,
in the same moment. A language is drawn at its true width and judged with the check's margin (its words 8 or 15% wider), so a problem can be
listed for a picture that still looks fine. Not in a picture: 3D models, glows that only show under the mouse, movement; the game's own art
is a grey block. How to add a screen: tests/gallery/README.md.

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
import time
import webbrowser
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CHECK = os.path.join(HERE, "layout-check.lua")
LUA = os.environ.get("WUBER_LUA") or shutil.which("lua5.1") or shutil.which("lua") or "lua5.1"
WINDOW = "1920x1080@1"
BACKS = {"night": (24, 26, 32), "snow": (236, 240, 246), "black": (0, 0, 0)}
KEEP = ("PICTURE", "PROBLEM")
PICTURES, LISTS = "gallery-pictures", "gallery-lists"


def renderer():
    """tools/living-shots.py, the picture tool the repository already has (its name is no module name)"""
    spec = importlib.util.spec_from_file_location("living_shots", os.path.join(HERE, "living-shots.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


_shots = None


def draw(job):
    """one drawing list -> one picture (in a worker process)"""
    global _shots
    src, dst, back, zoom = job
    if _shots is None:
        _shots = renderer()
    _shots.SCALE = zoom
    with open(src, "r", encoding="utf-8") as fh:
        scene = json.load(fh)
    img, _ = _shots.render(scene, os.path.basename(dst), back)
    img.save(dst)
    return img.size


def picture_name(row):
    parts = [row["shot"].replace("/", "-"), row["lang"] or "enUS", row["look"], row["theme"], "" if row["cfg"] == WINDOW else row["cfg"]]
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
    base = ["--config", WINDOW]
    runs = []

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
    cmd = [LUA, "tools/layout-check.lua"] + args + ["--jobs", str(o.jobs)] + (["--pictures", where] if draws and not o.no_pictures else ["--report", where])
    p = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    out, err = p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace")
    if judges:
        for line in out.splitlines():
            if " | " in line:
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
        by.setdefault((p["shot"], p["lang"], p["theme"], p["look"], p["cfg"]), []).append([p["state"], p["kind"], p["what"], p["detail"]])
    rows = []
    for p in pics:
        shot, view = p["shot"].rsplit("/", 1)
        rows.append({"shot": shot, "view": view, "lang": p["lang"] or "enUS", "theme": p["theme"], "look": p["look"],
                     "size": p["cfg"], "png": PICTURES + "/" + p["png"], "w": p["w"], "h": p["h"],
                     "problems": by.get((p["shot"], p["lang"], p["theme"], p["look"], p["cfg"]), [])})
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
    """an earlier run's own two folders go; anything else in the folder stays"""
    for sub in (PICTURES, LISTS):
        d = os.path.join(out, sub)
        if os.path.isdir(d):
            shutil.rmtree(d)
    os.makedirs(os.path.join(out, PICTURES))


def options(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("screens", nargs="*")
    ap.add_argument("--files", nargs="+")
    for name in ("languages", "themes", "looks"):
        ap.add_argument("--" + name)
    for name in ("sizes", "all", "quick", "list", "no-pictures", "no-check", "open"):
        ap.add_argument("--" + name, action="store_true")
    ap.add_argument("--out", default=os.path.join(ROOT, "tests", "out", "gallery"))
    ap.add_argument("--over", choices=sorted(BACKS), default="night")
    ap.add_argument("--zoom", type=float, default=2)
    ap.add_argument("--jobs", type=int, default=2)
    o = ap.parse_args(argv)
    if o.screens and o.files:
        ap.error("name screens or --files, not both")
    if o.no_pictures and o.no_check:
        ap.error("--no-pictures and --no-check leave nothing to do")
    if not 0.5 <= o.zoom <= 3 or o.jobs < 1:
        ap.error("--zoom 0.5 to 3, --jobs 1 or more")
    return o


def main(argv=None):
    for s in (sys.stdout, sys.stderr):
        try:
            s.reconfigure(encoding="utf-8")
        except (AttributeError, ValueError):
            pass
    o = options(argv)
    if shutil.which(LUA) is None:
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
    clean(out)
    judged = not o.no_check
    worst, pics, probs, done = 0, [], [], set()
    with ProcessPoolExecutor(max_workers=o.jobs) as pool:
        for i, (name, args, draws, judges) in enumerate(runs_for(o)):
            folder = os.path.join(out, LISTS, str(i))
            code, new, bad = check(name, args, folder, o, draws, judges and judged)
            worst = max(worst, code)
            probs += bad
            todo = []
            for row in new:
                row["png"] = picture_name(row)
                if row["png"] not in done:
                    done.add(row["png"])
                    todo.append(row)
            jobs = [(os.path.join(folder, r["file"]), os.path.join(out, PICTURES, r["png"]), BACKS[o.over], o.zoom) for r in todo]
            for row, size in zip(todo, pool.map(draw, jobs)):
                row["w"], row["h"] = round(size[0] / o.zoom), round(size[1] / o.zoom)
            pics += todo
            if draws and not o.no_pictures:
                page = write_page(out, pics, probs, time.time() - start)
                print("gallery: %s: %d pictures after %d s" % (name, len(todo), time.time() - start), flush=True)
    failing = {(p["shot"], p["lang"], p["theme"], p["look"], p["kind"], p["what"]) for p in probs if p["state"] == "fails"}
    if not o.no_pictures:
        page = write_page(out, pics, probs, time.time() - start)
        shutil.rmtree(os.path.join(out, LISTS), ignore_errors=True)
        print("gallery: open " + page)
        if o.open:
            webbrowser.open("file:///" + page.replace("\\", "/"))
    if worst == 0 and not o.no_pictures and not pics:
        worst = 2
    verdict = {0: "no problems", 1: "%d layout problems" % len(failing), 2: "something could not run"}[worst]
    print("gallery: %d pictures, %s, %d s" % (len(pics), verdict, time.time() - start))
    return worst


if __name__ == "__main__":
    sys.exit(main())
