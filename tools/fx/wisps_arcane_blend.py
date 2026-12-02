"""Wuber wisp swarm (ADD): fel-fire and teal wisps with long tapering ribbon trails that orbit on
tilted paths, swell outwards (scatter) and draw back in. Every orbit and swell is a whole number of
turns per loop, so the 16-frame loop has no seam.

    blender -b --python tools/fx/wisps_arcane_blend.py -- OUTDIR [frames=16] [res=240] [samples=384]"""
import math
import os
import random
import sys

import bpy  # noqa: I001
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/wisps", 16, 240, 384)
rng = random.Random(347675)

A.stage(RES, RES, SAMPLES, light=True)
haze_m, _ = A.fog("haze", 0.08, (0.6, 1.0, 0.8), 0.4)
A.box("haze", haze_m, (2.6, 2.6, 1.2), (0, 0, 0))
WISPS = []
for i in range(9):
    col = A.FEL if i % 2 == 0 else A.TEAL
    if i == 8:
        col = A.BRIGHT
    WISPS.append(dict(col=col, r=rng.uniform(0.5, 0.78), n=rng.choice((1, 1, -1, 2, -2)), ph=rng.uniform(0, 2 * math.pi),
                      inc=rng.uniform(-1.1, 1.1), node=rng.uniform(0, math.pi), sw=rng.uniform(0.12, 0.25),
                      sp=rng.uniform(0, 2 * math.pi), bob=rng.uniform(0, 2 * math.pi)))
MATS = []
for i, w in enumerate(WISPS):
    tm, _ = A.fade_emit("trail%d" % i, w["col"], 7.0, 1.8)
    hm, he = A.emit("head%d" % i, (0.9 + 0.1 * w["col"][0], 1.0, 0.9 + 0.1 * w["col"][2]), 60.0)
    gm, _ = A.emit("halo%d" % i, w["col"], 3.0)
    MATS.append((tm, hm, he, gm))
cam = C.camera((0, -2.6, 2.6), (0, 0, 0), lens=44)


def pos(w, t):
    a = w["ph"] + 2 * math.pi * w["n"] * t
    r = w["r"] * (1 + w["sw"] * math.sin(2 * math.pi * t + w["sp"]))
    x, y, z = r * math.cos(a), r * math.sin(a), 0.08 * math.sin(2 * math.pi * 2 * t + w["bob"])
    ci, si = math.cos(w["inc"]), math.sin(w["inc"])
    y, z = y * ci - z * si, y * si + z * ci
    cn, sn = math.cos(w["node"]), math.sin(w["node"])
    return (x * cn - y * sn, x * sn + y * cn, z)


for f in A.frames_wanted(FRAMES):
    A.clear_objects("ws_")
    t = f / FRAMES
    for i, w in enumerate(WISPS):
        tm, hm, he, gm = MATS[i]
        K = 48
        pts = [pos(w, t - 0.4 * k / K) for k in range(K, -1, -1)]
        u = [k / K for k in range(K + 1)]
        A.tube_mesh("ws_t%d" % i, tm, pts, [0.003 + 0.016 * uu ** 1.5 for uu in u], 6, u)
        C.sphere("ws_h%d" % i, hm, 0.022, pts[-1], 12)
        C.sphere("ws_g%d" % i, gm, 0.045, pts[-1], 12)
        he.inputs["Strength"].default_value = 60.0 * (0.8 + 0.2 * math.sin(2 * math.pi * 3 * t + i))
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("wisps frame", f, flush=True)
