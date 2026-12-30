#!/usr/bin/env python3
"""Pictures of declared screens as they are on a player's screen: every screen pixel is one pixel of the picture, and round corners are
round (by masks.lua, as long as the gallery itself draws no masks). Not a check, only a look.

  python tests/v3_shell/pictures.py shell. --looks all --themes midnight_neon,daylight_deluxe --out <folder> [--over snow] [--config 1920x1080@1]

Everything but --out, --over and --config goes to tools/layout-check.lua as it is."""
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OVER = {"night": (24, 26, 32), "black": (0, 0, 0), "snow": (214, 222, 230), "grass": (74, 96, 58)}
LUA = shutil.which(os.environ.get("WUBER_LUA") or "lua5.1")

spec = importlib.util.spec_from_file_location("living_shots", os.path.join(ROOT, "tools", "living-shots.py"))
S = importlib.util.module_from_spec(spec)
spec.loader.exec_module(S)
draw_plain = S._tex_layer
with open(os.path.join(ROOT, "tests", "gallery", "scene.lua"), encoding="utf-8") as scene_file:
    OWN_MASKS = "masks = " not in scene_file.read()  # masks.lua and layer_with_masks go when the gallery writes and draws them


def layer_with_masks(it, bw, bh, blocks):
    layer = draw_plain(it, bw, bh, blocks)
    if layer is None or not it.get("masks"):
        return layer
    if layer.mode != "RGBA":
        layer = layer.convert("RGBA")
    alpha, box, k = layer.getchannel("A"), it["box"], S.SCALE
    for m in it["masks"]:
        pic = S.art(m["path"])
        if pic is None:
            continue
        cut, b = pic.getchannel("A"), m["box"]
        # where each pixel of the layer lies in the mask's picture; outside of it there is nothing
        sx, sy = cut.size[0] / ((b[2] - b[0]) * k), cut.size[1] / ((b[3] - b[1]) * k)
        way = (sx, 0, (box[0] - b[0]) * k * sx, 0, sy, (b[3] - box[3]) * k * sy)
        alpha = ImageChops.multiply(alpha, cut.transform(layer.size, Image.AFFINE, way, Image.BILINEAR))
    layer.putalpha(alpha)
    return layer


def picture(path, over, k):
    with open(path, encoding="utf-8") as f:
        scene = json.load(f)
    S.SCALE = k
    if OWN_MASKS:
        S._tex_layer = layer_with_masks
    win = scene.get("win")
    if win:  # the crop's edges on whole pixels of the window's own grid
        cl, cb, cr, ct = scene["crop"]
        scene["crop"] = [win[0] - round((win[0] - cl) * k) / k, win[1] - round((win[1] - cb) * k) / k,
                         win[2] + round((cr - win[2]) * k) / k, win[3] + round((ct - win[3]) * k) / k]
    e = 0.02 / k  # (the picture tool cuts off fractions: 99.9999 is 100)
    for it in scene["items"]:
        for key in ("box", "rect"):
            if it.get(key):
                l, b, r, t = it[key]
                it[key] = [l + e, b - e, r + e, t - e]
    return S.render(scene, os.path.basename(path), OVER[over])[0]


def main(argv):
    sys.stdout.reconfigure(errors="replace")  # (a plain Windows console has no Korean letters)
    out, over, cfg, rest = None, "night", "1920x1080@1", []
    it = iter(argv)
    for a in it:
        if a == "--out":
            out = next(it)
        elif a == "--over":
            over = next(it)
        elif a == "--config":
            cfg = next(it)
        else:
            rest.append(a)
    if not out or not rest or not LUA:
        print(__doc__)
        return 2
    os.makedirs(out, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        env = dict(os.environ)
        if OWN_MASKS:
            env["LUA_INIT"] = "@" + os.path.join(HERE, "masks.lua").replace("\\", "/")
        cmd = [LUA, "tools/layout-check.lua", "--screen", rest[0], "--config", cfg, "--no-languages", "--pictures", folder.replace("\\", "/")] + rest[1:]
        p = subprocess.run(cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        rows = []
        tsv = os.path.join(folder, "pictures.tsv")
        if os.path.isfile(tsv):
            with open(tsv, encoding="utf-8", errors="replace") as f: # (a long word can be cut inside a letter)
                rows = [line.rstrip("\r\n").split("\t") for line in f]
        shots = [r for r in rows if r[0] == "PICTURE"]
        if not shots:
            print(p.stdout.decode("utf-8", "replace")[-3000:])
            return 1
        for r in shots:
            src = r[6] if os.path.isfile(r[6]) else os.path.join(folder, r[6])
            name = "__".join(x for x in (r[3].replace("/", "-"), r[2], r[5], r[4]) if x) + ".png"
            picture(src, over, 2.8125 if cfg.endswith("@1") else 3).save(os.path.join(out, name))
        for r in rows:
            if r[0] != "PICTURE":
                print(" | ".join(r))
        print("%d pictures in %s" % (len(shots), out))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
