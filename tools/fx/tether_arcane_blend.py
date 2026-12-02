"""Wuber arcane tether (ADD): a living lightning bolt twined with a ribbon of violet-and-gold light,
in three parts that join seamlessly: a start cap (a rune node the bolt leaves), a middle strip that
tiles sideways any number of times, and an end cap (an impact flare). 8 frames; the ribbon flows one
eighth of a wave per frame (seamless), the bolt changes every frame.

Units: one row is 1.0 high (28 px of content); caps are 60/28 wide, the strip 380/28 wide, and
everything is periodic in the strip's width, so cap | strip | strip | ... | cap joins up.

    blender -b --python tools/fx/tether_arcane_blend.py -- OUTDIR [frames=8] [scale=4] [samples=256]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/tether", 8, 4, 256)
rng = random.Random(866889)

CAPW, STRIPW = 60 / 28, 380 / 28
P = STRIPW / 2
X0, X1 = CAPW, CAPW + STRIPW            # the strip; the end cap is drawn right after it
NODE_S, NODE_E = CAPW * 0.42, X1 + CAPW * 0.58
PX = 28 * RES                           # pixels per unit (RES = supersampling scale)
A.stage(int(60 * RES), int(28 * RES), SAMPLES, light=True)
CORE, CORE_E = A.emit("core", (0.85, 1.0, 1.0), 30.0)
GLOW, _ = A.emit("glow", A.TEAL, 3.0)
GLOW2, _ = A.emit("glow2", A.VIOLET, 2.0)
RIB, RIB_E = A.fade_emit("ribbon", A.MAGENTA, 6.0, 1.0)
RIB2, _ = A.fade_emit("ribbon2", A.GOLD, 5.0, 1.0)
NODE, NODE_EM = A.emit("node", (1.0, 0.9, 1.0), 40.0)
RING, _ = A.emit("ring", A.GOLD, 8.0)
RINGV, _ = A.emit("ringV", A.BRIGHT, 6.0)
cam = C.camera((0, 0, 5), (0, 0, 0), ortho=1.0)


def env(x):
    """0 at the nodes, 1 in the strip: the bolt is pinned to the nodes."""
    if x < X0:
        return A.smooth01((x - NODE_S) / (X0 - NODE_S))
    if x > X1:
        return A.smooth01((NODE_E - x) / (NODE_E - X1))
    return 1.0


def build(f):
    A.clear_objects("tt_")
    r2 = random.Random(1000 + f)
    xs = [NODE_S + (NODE_E - NODE_S) * i / 1400 for i in range(1401)]
    for bolt in range(2):
        harm = [(k, r2.uniform(-1, 1) * 0.16 / k ** 0.85, r2.uniform(0, 2 * math.pi)) for k in range(1, 40)]
        ys = []
        for x in xs:
            y = sum(a * math.sin(2 * math.pi * k * (x - X0) / P + p) for k, a, p in harm)
            ys.append(max(-0.3, min(0.3, y * (0.9 if bolt == 0 else 0.6))) * env(x))
        pts = [(x, y, 0.0) for x, y in zip(xs, ys)]
        A.tube_mesh("tt_core%d" % bolt, CORE, pts, [0.014 if bolt == 0 else 0.008] * len(pts), 6)
        A.tube_mesh("tt_glow%d" % bolt, GLOW if bolt == 0 else GLOW2, pts, [0.05] * len(pts), 6)
    for j, (mat, sh) in enumerate(((RIB, 0.0), (RIB2, 0.5))):
        pts, w, fd = [], [], []
        for x in xs[::2]:
            u = 2 * (x - X0) / P - f / 8.0 + sh
            y = 0.22 * math.sin(2 * math.pi * u) * env(x)
            pts.append((x, y, -0.05))
            w.append((0.05 + 0.05 * abs(math.cos(2 * math.pi * u))) * (0.2 + 0.8 * env(x)))
            fd.append(0.35 + 0.65 * (0.5 + 0.5 * math.sin(2 * math.pi * (u * 0.5))) ** 2)
        A.strip_mesh("tt_rib%d" % j, mat, pts, w, (0, 0, 1), fd)
    C.sphere("tt_nodeS", NODE, 0.07, (NODE_S, 0, 0), 16)
    C.sphere("tt_nodeE", NODE, 0.09, (NODE_E, 0, 0), 16)
    for x, rr in ((NODE_S, 0.24), (NODE_E, 0.3)):
        C.torus("tt_r%.1f" % x, RING, rr, 0.012, (x, 0, 0), (0, 0, f * 0.3), 64, 6)
        for k in range(6):
            a = 2 * math.pi * k / 6 + f * 0.2
            C.sphere("tt_d%.1f_%d" % (x, k), RINGV, 0.018, (x + (rr + 0.07) * math.cos(a), (rr + 0.07) * math.sin(a), 0), 8)
    NODE_EM.inputs["Strength"].default_value = 40.0 * (1 + 0.3 * r2.random())


sc = bpy.context.scene
for f in A.frames_wanted(FRAMES):
    build(f)
    for part, cx, w in (("s", CAPW / 2, CAPW), ("m", X0 + STRIPW / 2, STRIPW), ("e", X1 + CAPW / 2, CAPW)):
        sc.render.resolution_x = int(round(w * PX))
        sc.render.resolution_y = int(28 * RES)
        cam.data.ortho_scale = w
        cam.location = (cx, 0, 5)
        A.save_light(os.path.join(OUT, "%s%02d.npy" % (part, f)))
    print("tether frame", f, flush=True)
