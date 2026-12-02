"""Wuber constellation ring (ADD): twelve star-glyphs (alternating four- and six-pointed) on a
tilted orbit, joined by faint lines with a fainter hexagram inside, twinkling in sequence round the
ring. The ring turns 60 degrees per loop (it repeats every two stars) and the twinkle wave is timed so
that the 16-frame loop has no seam.

    blender -b --python tools/fx/constellation_arcane_blend.py -- OUTDIR [frames=16] [res=240] [samples=256]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/constellation", 16, 240, 256)
rng = random.Random(902709)

A.stage(RES, RES, SAMPLES, light=True)
N, R = 12, 0.80
LINE, _ = A.emit("line", A.BRIGHT, 1.6)
HEX, _ = A.emit("hex", A.VIOLET, 0.9)
STAR = []
for i in range(N):
    m, e = A.emit("star%d" % i, A.GOLD if i % 2 == 0 else A.TEAL, 1.0)
    core, ce = A.emit("core%d" % i, (1.0, 0.97, 0.92), 1.0)
    STAR.append((m, e, core, ce))
DUST = []
for k in range(6):
    for j in range(6):
        DUST.append((rng.uniform(0.3, 1.0), rng.uniform(0, math.pi / 3), rng.uniform(0.004, 0.008), j))
DM, DE = A.emit("dust", A.BRIGHT, 8.0)
cam = C.camera((0, -2.2, 2.4), (0, 0, 0), lens=50)


def glyph(name, mat, cx, cy, pts, size, ang):
    bm = bmesh.new()
    c = bm.verts.new((cx, cy, 0))
    ring = []
    for k in range(pts * 2):
        a = ang + math.pi * k / pts
        r = size if k % 2 == 0 else size * 0.28
        ring.append(bm.verts.new((cx + r * math.cos(a), cy + r * math.sin(a), 0)))
    for k in range(pts * 2):
        bm.faces.new((c, ring[k], ring[(k + 1) % (pts * 2)]))
    return C.mesh_object(name, bm, mat, smooth=False)


def tw(s):
    s = s % 1.0
    return 0.45 + 3.0 * math.exp(-((s - 0.5) / 0.05) ** 2) + 0.6 * math.exp(-((s - 0.5) / 0.15) ** 2)


for f in A.frames_wanted(FRAMES):
    A.clear_objects("cs_")
    t = f / FRAMES
    rot = math.radians(60.0) * t
    P = [(R * math.cos(2 * math.pi * i / N + rot), R * math.sin(2 * math.pi * i / N + rot)) for i in range(N)]
    for i in range(N):
        m, e, core, ce = STAR[i]
        b = tw(t * 7.0 / 6.0 + i / 12.0)
        e.inputs["Strength"].default_value = 6.0 * b
        ce.inputs["Strength"].default_value = 30.0 * b
        pts = 4 if i % 2 == 0 else 6
        sz = 0.07 if i % 2 == 0 else 0.05
        glyph("cs_s%d" % i, m, P[i][0], P[i][1], pts, sz * (0.85 + 0.15 * b), rot)
        C.sphere("cs_c%d" % i, core, 0.012, (P[i][0], P[i][1], 0.005), 8)
        C.torus("cs_o%d" % i, m, sz * 1.25, 0.003, (P[i][0], P[i][1], 0), (0, 0, 0), 32, 4)
        a, b2 = Vector((*P[i], 0)), Vector((*P[(i + 1) % N], 0))
        d = (b2 - a).normalized()
        A.tube_mesh("cs_l%d" % i, LINE, [tuple(a + d * 0.08), tuple(b2 - d * 0.08)], [0.0035, 0.0035], 5)
        if i % 2 == 0:
            j = (i + 4) % N
            a3 = Vector((*P[j], 0))
            d3 = (a3 - a).normalized()
            A.tube_mesh("cs_h%d" % i, HEX, [tuple(a + d3 * 0.09), tuple(a3 - d3 * 0.09)], [0.0022, 0.0022], 5)
    for k, (r, a0, s, j) in enumerate(DUST):
        a = a0 + j * math.pi / 3 + rot
        C.sphere("cs_d%d" % k, DM, s, (r * math.cos(a), r * math.sin(a), 0.02 * math.sin(k)), 6)
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("constellation frame", f, flush=True)
