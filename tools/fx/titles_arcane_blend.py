"""Wuber title emblems (BLEND): six small jewelled medallions for the rider titles, each a different
gemstone and metal (Learner: jade in bronze, Cabbie: citrine in copper, Black Cab: black diamond in
platinum, Chauffeur: sapphire in white gold, Has The Knowledge: teal topaz in gold, founder: violet
diamond in rose gold). Each is the same front and back, so a half turn loops; it turns with easing so the
face lingers, like badges.tga. 10 frames each.

    blender -b --python tools/fx/titles_arcane_blend.py -- OUTDIR [frames=10] [res=240] [samples=384] [only]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/titles", 10, 240, 384)
rng = random.Random(48497)

TITLES = {
    "learner": ((0.10, 0.75, 0.38), (0.80, 0.50, 0.26), 4, 0.30),
    "cabbie": ((1.00, 0.62, 0.08), (0.95, 0.45, 0.30), 6, 0.25),
    "blackcab": ((0.02, 0.02, 0.03), (0.86, 0.88, 0.92), 8, 0.20),
    "chauffeur": ((0.08, 0.22, 1.00), (0.96, 0.93, 0.84), 5, 0.28),
    "knowledge": ((0.15, 0.90, 0.80), (1.00, 0.76, 0.30), 7, 0.32),
    "founder": ((0.62, 0.15, 1.00), (1.00, 0.62, 0.52), 5, 0.40),
}


def lobed(n, r0, r1, sharp):
    pts = []
    for i in range(n * 24):
        a = 2 * math.pi * i / (n * 24) + math.pi / 2
        s = 0.5 + 0.5 * math.cos(n * (a - math.pi / 2))
        r = r0 + (r1 - r0) * s ** (1 + 6 * sharp)
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts


def brilliant(name, mat, s):
    bm = bmesh.new()
    for side in (1, -1):
        for k in range(8):
            a = 2 * math.pi * k / 8
            bm.verts.new((0.55 * s * math.cos(a), side * 0.30 * s, 0.55 * s * math.sin(a)))
        for k in range(8):
            a = 2 * math.pi * (k + 0.5) / 8
            bm.verts.new((0.82 * s * math.cos(a), side * 0.17 * s, 0.82 * s * math.sin(a)))
    for k in range(16):
        a = 2 * math.pi * k / 16
        bm.verts.new((s * math.cos(a), 0, s * math.sin(a)))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    return C.mesh_object(name, bm, mat, smooth=False)


def build(tid):
    A.stage(RES, RES, SAMPLES, light=False)
    C.studio_world(1.0)
    C.studio_lights(0.8)
    gem_c, metal_c, n, sharp = TITLES[tid]
    metal = C.gold_material("metal", 0.14, metal_c)
    metal2 = C.gold_material("metal2", 0.3, tuple(c * 0.8 for c in metal_c))
    if tid == "blackcab":
        gem = C.principled("gem", (0.01, 0.01, 0.012), rough=0.0, coat=1.0, spec=1.0, ior=2.4)
    else:
        gem = A.crystal_mat("gem", gem_c, 1.9 if tid != "founder" else 2.4, 0.9, 0.1, 0.25)
    acc = A.crystal_mat("acc", gem_c if tid != "blackcab" else (0.95, 0.95, 1.0), 2.2, 0.9, 0.0, 0.4)
    objs = []
    o = C.outline_object("bezel", metal, [lobed(n, 0.74, 0.92, sharp), lobed(n, 0.5, 0.56, 0.0)], 0.09, 0.03)
    o.rotation_euler = (math.pi / 2, 0, 0)
    objs.append(o)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=64, radius1=0.6, radius2=0.6, depth=0.12)
    d = C.mesh_object("plate", bm, metal2)
    d.rotation_euler = (math.pi / 2, 0, 0)
    objs.append(d)
    objs.append(C.torus("ring", metal, 0.62, 0.035, (0, 0, 0), (math.pi / 2, 0, 0), 96, 12))
    objs.append(brilliant("gem", gem, 0.36))
    # engraved runes: a ring of tiny raised marks on both faces
    for side in (-1, 1):
        for k in range(28):
            a = 2 * math.pi * k / 28
            L = 0.035 if k % 4 else 0.06
            p0 = (0.66 * math.cos(a), side * 0.13, 0.66 * math.sin(a))
            p1 = ((0.66 + L) * math.cos(a), side * 0.13, (0.66 + L) * math.sin(a))
            objs.append(C.tube_along("rune%d_%d" % (side, k), metal2, [p0, p1], 0.008))
    for k in range(n):
        a = 2 * math.pi * k / n + math.pi / 2
        r = 0.86 if sharp < 0.35 else 0.8
        g_ = brilliant("acc%d" % k, acc, 0.07)
        g_.location = (r * math.cos(a), 0, r * math.sin(a))
        objs.append(g_)
    if tid == "founder":
        for k in range(5):
            a = math.pi / 2 + (k - 2) * 0.32
            objs.append(C.sphere("pearl%d" % k, metal, 0.05, (0.94 * math.cos(a), 0, 0.94 * math.sin(a)), 12))
    root = C.link(bpy.data.objects.new("token", None))
    C.parent_all(root, objs)
    C.camera((0, -9.0, 1.3), (0, 0, 0), ortho=2.3 if tid != "founder" else 2.45)
    out = os.path.join(OUT, tid)
    os.makedirs(out, exist_ok=True)
    for f in A.frames_wanted(FRAMES):
        t = f / FRAMES
        ang = 180.0 * (t - 0.75 * math.sin(2 * math.pi * t) / (2 * math.pi))
        root.rotation_euler = (0, 0, math.radians(ang))
        C.render_to(os.path.join(out, "f%02d.png" % f))
    print("done", tid, flush=True)


for tid in TITLES:
    if ONLY and tid not in ONLY:
        continue
    build(tid)
