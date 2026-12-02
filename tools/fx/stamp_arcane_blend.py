"""Wuber rune stamp (ADD), new in round 2: a one-shot "confirmed" accent. A glowing rune seal drops
in from above (large and faint, shrinking onto its spot), slams down in a white flash, throws out a
gold shock ring and a later teal one, sparks streak outwards, the rune holds and glows, then breaks
up into motes that rise and fade. 24 frames.

    blender -b --python tools/fx/stamp_arcane_blend.py -- OUTDIR [frames=24] [res=384] [samples=256]"""
import math
import os
import random
import sys

import bpy  # noqa: I001
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/stamp", 24, 384, 256)
rng = random.Random(77210)
A.stage(RES, RES, SAMPLES, light=True)
cam = C.camera((0, 0, 6), (0, 0, 0), ortho=2.0)
IMPACT = 4


def quad(bm, a, b, w):
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy) or 1e-6
    nx, ny = -dy / L * w / 2, dx / L * w / 2
    ex, ey = dx / L * w / 2, dy / L * w / 2
    vs = [bm.verts.new((a[0] - ex + nx, a[1] - ey + ny, 0)), bm.verts.new((a[0] - ex - nx, a[1] - ey - ny, 0)),
          bm.verts.new((b[0] + ex - nx, b[1] + ey - ny, 0)), bm.verts.new((b[0] + ex + nx, b[1] + ey + ny, 0))]
    bm.faces.new(vs)


def annulus(bm, r0, r1, seg=180):
    inner = [bm.verts.new((r0 * math.cos(2 * math.pi * i / seg), r0 * math.sin(2 * math.pi * i / seg), 0)) for i in range(seg)]
    outer = [bm.verts.new((r1 * math.cos(2 * math.pi * i / seg), r1 * math.sin(2 * math.pi * i / seg), 0)) for i in range(seg)]
    for i in range(seg):
        k = (i + 1) % seg
        bm.faces.new((inner[i], inner[k], outer[k], outer[i]))


def seal_mesh(name, mat):
    """The seal: a double ring with tick marks, and a bold rune in the middle."""
    bm = bmesh.new()
    annulus(bm, 0.50, 0.535)
    annulus(bm, 0.42, 0.435)
    for i in range(16):
        a = 2 * math.pi * i / 16
        r1 = 0.475 if i % 2 else 0.49
        quad(bm, (0.445 * math.cos(a), 0.445 * math.sin(a)), (r1 * math.cos(a), r1 * math.sin(a)), 0.014)
    # the rune, mirror-symmetric: an upright spine, a crossbar with both arms raised (a trident),
    # a chevron at the foot and a short bar on top
    for (a, b) in (((0, -0.30), (0, 0.30)), ((-0.20, 0.02), (0.20, 0.02)), ((-0.20, 0.02), (-0.20, 0.20)),
                   ((0.20, 0.02), (0.20, 0.20)), ((-0.16, -0.30), (0, -0.18)), ((0.16, -0.30), (0, -0.18)),
                   ((-0.09, 0.30), (0.09, 0.30))):
        quad(bm, a, b, 0.045)
    return C.mesh_object(name, bm, mat, smooth=False)


SEAL_M, SEAL_E = A.emit("seal", A.GOLD, 0.0)
seal = seal_mesh("seal", SEAL_M)
HOT, GOLD_C = (1.0, 0.96, 0.9), A.GOLD


def seal_colour(heat):
    """White-hot at the impact, cooling to gold."""
    SEAL_E.inputs["Color"].default_value = tuple(GOLD_C[i] + (HOT[i] - GOLD_C[i]) * heat for i in range(3)) + (1,)
GLOW_M, GLOW_E = A.emit("sealGlow", A.VIOLET, 0.0)
glow = C.sphere("glowDisc", GLOW_M, 0.55, (0, 0, -0.3), 32)
glow.scale = (1, 1, 0.02)
FLASH_M, FLASH_E = A.emit("flash", (1.0, 0.95, 1.0), 0.0)
C.sphere("flash", FLASH_M, 0.09, (0, 0, 0.1), 16)
RING1_M, RING1_E = A.emit("ring1", A.GOLD, 0.0)
RING2_M, RING2_E = A.emit("ring2", A.TEAL, 0.0)
SPARK_M, _ = A.fade_emit("spark", (1.0, 0.85, 0.55), 18.0, 1.5)
MOTE_M, MOTE_E = A.emit("mote", (1.0, 0.85, 0.5), 0.0)
SPARKS = [(rng.uniform(0, 2 * math.pi), rng.uniform(0.6, 1.0), rng.uniform(0.0, 1.2)) for _ in range(16)]
MOTES = [(rng.uniform(-0.3, 0.3), rng.uniform(-0.32, 0.32), rng.uniform(0.0, 0.4), rng.uniform(0.008, 0.016)) for _ in range(22)]

for f in A.frames_wanted(FRAMES):
    A.clear_objects("st_")
    # drop in: frames 0-4, large and faint, shrinking onto the spot with a little turn
    if f < IMPACT:
        u = A.smooth01((f + 1) / IMPACT)
        s = 1.5 - 0.5 * u
        seal.scale = (s, s, 1)
        seal.rotation_euler = (0, 0, 0.5 * (1 - u))
        SEAL_E.inputs["Strength"].default_value = 1.2 + 4.0 * u
        seal_colour(0.0)
        GLOW_E.inputs["Strength"].default_value = 0.0
    else:
        seal.scale = (1, 1, 1)
        seal.rotation_euler = (0, 0, 0)
        hold = 1.0 - A.smooth01((f - 15) / 6.0)          # glows, then fades from frame 15
        hit = math.exp(-((f - IMPACT) / 1.5) ** 2)
        SEAL_E.inputs["Strength"].default_value = (5.0 + 3.0 * math.sin(f * 1.3) * 0.2) * hold + 10.0 * hit
        seal_colour(math.exp(-((f - IMPACT) / 2.5) ** 2))
        GLOW_E.inputs["Strength"].default_value = 0.22 * hold + 1.0 * hit
    FLASH_E.inputs["Strength"].default_value = 220.0 * math.exp(-((f - IMPACT) / 0.8) ** 2) if f >= IMPACT else 0.0
    # shock rings
    for name, mat, emi, t0, rmax, col in (("st_r1", RING1_M, RING1_E, IMPACT, 0.95, A.GOLD), ("st_r2", RING2_M, RING2_E, IMPACT + 2, 0.85, A.TEAL)):
        u = (f - t0) / 9.0
        if 0 <= u <= 1:
            r = 0.3 + (rmax - 0.3) * (1 - (1 - u) ** 2.2)
            th = 0.035 * (1 - u) + 0.004
            C.torus(name, mat, r, th, (0, 0, 0.02), (0, 0, 0), 128, 8)
            emi.inputs["Strength"].default_value = 16.0 * (1 - u) ** 1.5
    # sparks streak outwards from the impact
    for k, (a, v, delay) in enumerate(SPARKS):
        u = (f - IMPACT - delay) / 7.0
        if 0 < u < 1:
            d = 0.35 + 0.55 * v * (1 - (1 - u) ** 2)
            tail = max(0.3, d - 0.18 * (1 - u))
            pts = [(tail * math.cos(a), tail * math.sin(a), 0.03), (d * math.cos(a), d * math.sin(a), 0.03)]
            A.tube_mesh("st_s%d" % k, SPARK_M, pts, [0.003, 0.009 * (1 - u) + 0.003], 5, [0.0, 1.0 - u])
    # the rune breaks into motes that rise (towards the camera: they drift outward and shrink) and fade
    for k, (x, y, delay, sz) in enumerate(MOTES):
        u = (f - 14 - delay * 6) / 8.0
        if 0 < u < 1:
            C.sphere("st_m%d" % k, MOTE_M, sz * (1 - 0.5 * u), (x * (1 + 0.6 * u), y * (1 + 0.6 * u) + 0.15 * u, 0.05), 8)
    MOTE_E.inputs["Strength"].default_value = 16.0 * (1.0 if f < 22 else 0.5)
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("stamp frame", f, flush=True)
