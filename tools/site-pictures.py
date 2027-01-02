#!/usr/bin/env python3
"""Draws the pictures of Wuber on the website: real screens of this checkout, from made-up data, standing in front of the night scene.

  python tools/site-pictures.py                     every picture, into site/assets/img (about two minutes)
  python tools/site-pictures.py v3-drivers home-hero     only these
  python tools/site-pictures.py home-hero --out somewhere --png    also the full-size PNG

SCREENS below names the picture and the screen it shows: "<file>.<state>" of site/pictures or of tests/gallery/screens
(same form in both: tests/gallery/README.md). MADE names the pictures put together from several windows.
Writes <name>-<width>.webp. Needs Pillow and numpy. Look at every picture at full size afterwards.
"""
import argparse
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE, FILL, CENTRE = (1440, 1920), 0.94, 0.40  # the picture, the share of its height (or width) the window takes, which part of the scene
WIDTHS, QUALITY = (720, 1440), 88


def beside(name, *path):
    spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, *path))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def shoot(screen, view="folded", scenes=None, theme=None, look=None, zoom=1):
    """-> [(row, the window alone, RGBA)] of every drawing asked for"""
    import numpy as np
    from PIL import Image
    gallery, shots = beside("gallery", "tools", "gallery.py"), beside("shots", "tools", "living-shots.py")
    folder = tempfile.mkdtemp(prefix="wuber-site-pictures-")
    try:
        cmd = [gallery.LUA, "tools/layout-check.lua", "--config", "3840x2160@1", "--screen", screen, "--jobs", "1", "--pictures", folder.replace("\\", "/")]
        cmd += (["--declared", os.path.abspath(scenes).replace("\\", "/")] if scenes else []) + (["--themes", theme] if theme else []) + (["--looks", look] if look else [])
        p = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        rows, problems = gallery.read_rows(folder)
        rows = [r for r in rows if r["shot"].endswith("/" + view)]
        rows = [r for r in rows if r["shot"] == screen + "/" + view] or rows
        if not rows:
            sys.exit(p.stdout.decode("utf-8", "replace")[-3000:] + "\nno drawing of %s/%s" % (screen, view))
        for q in problems:
            if q["state"] == "fails":
                print("layout: %(shot)s %(kind)s %(what)s %(detail)s" % q)
        out = []
        for row in rows:
            scene = json.load(open(os.path.join(folder, row["file"]), encoding="utf-8"))
            l, b, r, t = scene.get("win") or scene["crop"]
            # what hangs beside the window (the button on the minimap) is not part of the picture
            def beside_it(i):
                x0, y0, x1, y1 = i.get("box") or (0, 0, 0, 0)
                return 25 < x1 - x0 < 90 and abs((x1 - x0) - (y1 - y0)) < 2 and "\\v3\\corner" not in i.get("path", "") and "shadow" not in i.get("path", "") and (x0 + x1) / 2 > r - 6
            scene["items"] = [i for i in scene["items"] if not beside_it(i)]
            # the signal bars: full, in the window's own colour
            bars = [i for i in scene["items"] if i.get("path", "").endswith("glyph") and i.get("coord", [0, 0, 0])[2] == 0.712891]
            for i in bars[1:]:
                i["box"], i["coord"], i["vertex"] = bars[0]["box"], bars[0]["coord"], bars[0]["vertex"][:3] + [1]
            shots.SCALE = zoom * (scene.get("px") or 1)
            dark, light = (np.asarray(shots.render(scene, row["shot"], c)[0].convert("RGB")).astype("float32") for c in ((0, 0, 0), (255, 255, 255)))
            alpha = np.clip(1 - (light - dark).mean(axis=2) / 255, 0, 1)
            rgb = np.where(alpha[..., None] > 0.004, dark / np.maximum(alpha[..., None], 0.004), 0)
            im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).round().astype("uint8"), "RGBA")
            cl, cb, cr, ct = scene["crop"]
            k = im.width / (cr - cl)
            pad = 90  # room for the rim round the window and its glow
            im = im.crop((max(0, round((l - cl - pad) * k)), max(0, round((ct - t - pad) * k)), min(im.width, round((r - cl + pad) * k)), min(im.height, round((ct - b + pad) * k))))
            im.info["solid"] = im.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()  # the window without its glow
            out.append((row, im))
        return out
    finally:
        shutil.rmtree(folder, ignore_errors=True)


_night = []


def alone(window):
    """the window without the glow and shadow round it, for one that stands close beside another"""
    from PIL import Image, ImageChops, ImageFilter
    a = window.getchannel("A")
    solid = a.point(lambda v: 255 if v > 128 else 0).filter(ImageFilter.GaussianBlur(0.8))
    out = window.copy()
    out.putalpha(ImageChops.multiply(a, solid))
    return out


def night(size, centre=CENTRE, near=1.0, top=None):
    """the night scene: centre = which part of it, near = how close, top = where the picture begins (share of its height)"""
    from PIL import Image, ImageFilter
    if not _night:  # a little out of focus: the eye goes to the window
        _night.append(beside("backdrops", "tests", "gallery", "backdrops.py").draw("night").filter(ImageFilter.GaussianBlur(1.6)))
    img = _night[0]
    k = max(size[0] / img.width, size[1] / img.height) * near
    w = size[0] / k
    x = min(max(0, img.width * centre - w / 2), img.width - w)
    y = (img.height - size[1] / k) / 2 if top is None else img.height * top
    return img.crop((int(x), int(y), int(x + w), int(y + size[1] / k))).resize(size, Image.BICUBIC)


def put(canvas, window, x, y, shadow=0.55):
    """the window on the picture, with its shadow"""
    from PIL import Image, ImageFilter
    a = window.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    r = max(8, window.height // 45)
    layer = Image.new("L", canvas.size, 0)
    layer.paste(a, (x, y + r))
    layer = layer.filter(ImageFilter.GaussianBlur(r)).point(lambda v: int(v * shadow))
    hole = Image.new("L", canvas.size, 0)
    hole.paste(a, (x, y))  # (the glass stays as clear as it is in the game)
    layer.paste(0, (0, 0), hole)
    canvas.paste(Image.new("RGB", canvas.size, (4, 3, 16)), (0, 0), layer)
    canvas.paste(window, (x, y), window)


def fitted(window, height=None, width=None):
    """the window at a size (of its solid part), and where that part begins"""
    from PIL import Image
    l, t, r, b = window.info.get("solid") or (0, 0) + window.size
    k = min(x for x in (height and height / (b - t), width and width / (r - l)) if x)
    out = window.resize((round(window.width * k), round(window.height * k)), Image.LANCZOS)
    return out, tuple(round(v * k) for v in (l, t, r, b))


def framed(window, size=SIZE, fill=FILL, centre=CENTRE):
    w, (l, t, r, b) = fitted(window, size[1] * fill, size[0] * fill)
    canvas = night(size, centre)
    put(canvas, w, (size[0] - (r - l)) // 2 - l, (size[1] - (b - t)) // 2 - t)
    return canvas


def save(img, out, name, widths=WIDTHS, png=False):
    from PIL import Image
    os.makedirs(out, exist_ok=True)
    if png:
        img.save(os.path.join(out, name + ".png"))
    for w in widths:
        small = img if w == img.width else img.resize((w, round(img.height * w / img.width)), Image.LANCZOS)
        small.save(os.path.join(out, "%s-%d.webp" % (name, w)), quality=QUALITY, method=6)



SCREENS = {  # picture: the screen (folded: the phone; unfolded: the wide window)
    "v3-drivers": "web_drivers.drivers", "v3-open-now": "web_drivers.open_now", "v3-request": "web_request.booty",
    "v3-tracker": "web_ride.tracker", "v3-pay": "web_ride.pay", "v3-stranger": "web_ride.stranger",
    "v3-drive": "web_drive.drive", "v3-crew-on-call": "web_drive.oncall", "v3-raid": "web_drive.raid",
    "v3-crew": "web_crew.ready", "v3-crew-split": "web_crew.split", "v3-earnings": "web_earnings.week", "v3-shift": "web_shift.crew",
    "v3-trips": "web_trips.silver", "v3-week": "web_week.both", "v3-explore": "web_explore.out", "v3-flight-map": "web_explore.map",
    "v3-where-to": "web_home.whereto_stow", "v3-seen": "web_home.seen", "v3-check": "web_settings.passed", "v3-help": "web_help.first",
    "v3-eats-card": "web_eats.card", "v3-eats-order": "web_eats.order", "v3-eats-mage": "web_eats.mage", "v3-eats-console": "web_eats.console", "v3-eats-asked": "web_eats.asked",
    "v3-stowaways": "web_stow.here", "v3-passengers": "web_stow.list", "v3-stow-here": "web_here.here",
}
WINDOWS = {  # the windows in the pictures of MADE: screen, view, theme, look
    "drivers": ("web_drivers.drivers",), "drive": ("home_drive.evening",), "portal": ("home_ride.portal",), "wide": ("home_earnings.week", "unfolded"),
    "mini": ("home_mini.evening",), "gift": ("moments_gift.box",), "baller": ("pay_baller",),
    "daylight": ("home.whereto_usual", "folded", "daylight"), "fel": ("home_ride.two_taps", "folded", "fel"), "ember": ("crew.ready", "folded", "ember"),
    "rose": ("explore.out", "folded", "rose"), "frost": ("web_shift.crew", "folded", "frost"), "ocean": ("recap.month", "folded", "ocean"),
    "mix": ("web_trips.silver", "folded", None, "mix"), "phone": ("web_trips.silver", "folded", None, "phone"), "glass": ("web_trips.silver", "folded", None, "glass"), "slab": ("web_trips.silver", "folded", None, "slab"),
}
THEMES, LOOKS = ("daylight", "fel", "ember", "rose", "frost", "ocean"), ("mix", "phone", "glass", "slab")


def window(name):
    screen, view, theme, look = (WINDOWS[name] + ("folded", None, None)[len(WINDOWS[name]) - 1:]) if name in WINDOWS else (SCREENS[name], "folded", None, None)
    own = os.path.join(ROOT, "site", "pictures")
    return shoot(screen, view, own if os.path.exists(os.path.join(own, screen.split(".")[0] + ".lua")) else None, theme, look)[0][1]


def row(canvas, names, heights, xs, ys, close=False):
    """windows beside each other: how high each is, and where its middle stands (shares of the picture), the last one in front"""
    for name, h, x, y in zip(names, heights, xs, ys):
        w, (l, t, r, b) = fitted(window(name), h * canvas.height)
        put(canvas, alone(w) if close else w, round(canvas.width * x - (r - l) / 2) - l, round(canvas.height * y - (b - t) / 2) - t)
    return canvas


def grid(canvas, names, columns, height, xs, ys):
    return row(canvas, names, [height] * len(names), [xs[i % columns] for i in range(len(names))], [ys[i // columns] for i in range(len(names))], close=True)


def baller():
    """the moment BALLER MODE plays, drawn on the scene itself (its light is laid over what is behind it), and the pay card"""
    gallery, shots = beside("gallery", "tools", "gallery.py"), beside("shots", "tools", "living-shots.py")
    size = (1920, 1440)
    canvas = night(size, 0.62, 1.15)
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run([gallery.LUA, "tools/layout-check.lua", "--config", "3840x2160@1", "--screen", "moments_screen.baller", "--jobs", "1", "--pictures", folder.replace("\\", "/")], cwd=ROOT, stdout=subprocess.DEVNULL)
        scene = json.load(open(os.path.join(folder, gallery.read_rows(folder)[0][0]["file"]), encoding="utf-8"))
    l, b, r, t = next(i["box"] for i in scene["items"] if i["k"] != "tex" and "+5g" in json.dumps(i))
    cx, cy, k = (l + r) / 2, (b + t) / 2, 3.3
    x0, y1 = cx - 475 / k, cy + 930 / k  # where its "+5g" stands in the picture
    scene["crop"] = scene["win"] = [x0, y1 - size[1] / k, x0 + size[0] / k, y1]
    scene["items"] = [i for i in scene["items"] if not i.get("box") or abs((i["box"][0] + i["box"][2]) / 2 - cx) < 170]
    shots.SCALE, scene["px"] = k, None
    img = shots.render(scene, "baller", lambda s, *_: canvas.resize(s))[0].convert("RGB").resize(size)
    return row(img, ["baller"], [0.93], [0.72], [0.5])


MADE = {  # picture: how it is made, its widths
    "home-hero": (lambda: row(night((2560, 1440), 0.4, 1.25, 0.03), ("drive", "portal", "drivers"), (0.80, 0.80, 0.92), (0.225, 0.775, 0.5), (0.52, 0.52, 0.5)), (1280, 2560)),
    "home-wide": (lambda: framed(window("wide"), (1920, 1600), 0.93, 0.2), (960, 1920)),
    "home-themes": (lambda: grid(night((2640, 860), 0.5), THEMES, 6, 0.83, [(2 * i + 1) / 12 * 0.98 + 0.01 for i in range(6)], [0.5]), (1320, 2640)),
    "home-themes-tall": (lambda: grid(night((1080, 1300)), THEMES, 3, 0.435, (0.18, 0.5, 0.82), (0.255, 0.745)), (540, 1080)),
    "home-looks": (lambda: grid(night((2400, 1100), 0.5), LOOKS, 4, 0.92, (0.135, 0.378, 0.622, 0.865), [0.5]), (1200, 2400)),
    "home-looks-tall": (lambda: grid(night((1080, 1840)), LOOKS, 2, 0.465, (0.26, 0.74), (0.253, 0.747)), (540, 1080)),
    "home-gift": (lambda: framed(window("gift"), fill=0.86), WIDTHS),
    "home-mini": (lambda: framed(window("mini"), fill=0.80), WIDTHS),
    "home-baller": (baller, (960, 1920)),
}


def draw(job):
    name, out, png = job
    img, widths = (MADE[name][0](), MADE[name][1]) if name in MADE else (framed(window(name)), WIDTHS)
    save(img, out, name, widths, png)
    return name


def main():
    from concurrent.futures import ProcessPoolExecutor
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("names", nargs="*", metavar="picture")
    ap.add_argument("--out", default=os.path.join(ROOT, "site", "assets", "img"))
    ap.add_argument("--png", action="store_true")
    o = ap.parse_args()
    names = o.names or list(MADE) + list(SCREENS)
    for n in names:
        if n not in MADE and n not in SCREENS:
            ap.error("no picture called " + n)
    with ProcessPoolExecutor(4) as pool:
        for n in pool.map(draw, [(n, o.out, o.png) for n in names]):
            print(n, flush=True)


if __name__ == "__main__":
    main()
