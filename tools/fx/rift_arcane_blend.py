"""Wuber dimensional rift (ADD), round 2: a tear in space. A hairline crack runs out from the middle,
splits open into a jagged lens with white-hot edges and curling torn lips, shows a deep starfield and
nebula inside (done with light and contrast: a dim indigo depth with sharp stars, far darker than the
edges), leaks light in rays, holds and breathes, then zips shut from both ends to the middle with a
spark at each zip point and a last thin flash. 32 frames.

    blender -b --python tools/fx/rift_arcane_blend.py -- OUTDIR [frames=32] [res=384] [samples=256]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/rift", 32, 384, 256)
rng = random.Random(353887)

A.stage(RES, RES, SAMPLES, light=True)
N = 90
HALF = 0.80                       # half length of the tear (scene units; the cell is 2.0 wide)
YS = [-HALF + 2 * HALF * i / (N - 1) for i in range(N)]
XS, x = [], 0.0
for i in range(N):
    x = 0.6 * x + rng.uniform(-0.07, 0.07)
    XS.append(x * (1 - abs(YS[i]) / HALF) ** 0.4 + 0.05 * math.sin(YS[i] * 3.1))
JAG_L = [rng.uniform(0.62, 1.0) for _ in range(N)]
JAG_R = [rng.uniform(0.62, 1.0) for _ in range(N)]


def space_mat():
    """Deep space: a dim indigo-violet nebula with darker lanes, sharp white and teal stars, a few big ones."""
    m, nt, out = A.nodes_mat("space")
    g = A.G(nt)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.name = "drift"
    nt.links.new(tc.outputs["Object"], mp.inputs[0])
    no = nt.nodes.new("ShaderNodeTexNoise")
    no.inputs["Scale"].default_value = 3.0
    no.inputs["Detail"].default_value = 10.0
    no.inputs["Roughness"].default_value = 0.62
    nt.links.new(mp.outputs[0], no.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position, cr.elements[0].color = 0.38, (0.0, 0.0, 0.004, 1)
    cr.elements[1].position, cr.elements[1].color = 0.78, (0.10, 0.60, 0.70, 1)
    e = cr.elements.new(0.50)
    e.color = (0.02, 0.03, 0.20, 1)
    e = cr.elements.new(0.64)
    e.color = (0.34, 0.05, 0.42, 1)
    nt.links.new(no.outputs["Fac"], ramp.inputs[0])
    neb = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ramp.outputs[0], neb.inputs["Color"])
    neb.inputs["Strength"].default_value = 1.3
    neb.name = "neb"
    # stars: two voronoi layers (fine and sparse-bright), slower drift = parallax
    stars = None
    for scale, k, gain in ((20.0, 5.5, 160.0), (8.0, 9.0, 420.0)):
        mp2 = nt.nodes.new("ShaderNodeMapping")
        mp2.name = "drift%d" % int(scale)
        nt.links.new(tc.outputs["Object"], mp2.inputs[0])
        vo = nt.nodes.new("ShaderNodeTexVoronoi")
        vo.inputs["Scale"].default_value = scale
        vo.inputs["Randomness"].default_value = 1.0
        nt.links.new(mp2.outputs[0], vo.inputs["Vector"])
        st = g.math("POWER", g.math("SUBTRACT", 1.0, g.math("MULTIPLY", vo.outputs["Distance"], k), clamp=True), 6.0)
        # only some cells hold a star
        keep = g.math("GREATER_THAN", vo.outputs["Color"], 0.55)
        st = g.math("MULTIPLY", g.math("MULTIPLY", st, keep), gain)
        stars = st if stars is None else g.math("ADD", stars, st)
    se = nt.nodes.new("ShaderNodeEmission")
    se.inputs["Color"].default_value = (0.85, 0.95, 1.0, 1)
    se.name = "stars"
    g._in(se.inputs["Strength"], stars)
    ad = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(neb.outputs[0], ad.inputs[0])
    nt.links.new(se.outputs[0], ad.inputs[1])
    nt.links.new(ad.outputs[0], out.inputs["Surface"])
    return m, nt


SPACE, SPACE_NT = space_mat()
EDGE, EDGE_E = A.emit("edge", (1.0, 0.9, 1.0), 22.0)
RIM, RIM_E = A.emit("rim", A.MAGENTA, 3.0)
RIM2, RIM2_E = A.emit("rim2", A.VIOLET, 1.0)
LIP, _ = A.fade_emit("lip", (0.95, 0.45, 1.0), 9.0, 1.2)
LIPT, _ = A.fade_emit("lipT", A.TEAL, 7.0, 1.2)
RAY, RAY_E = A.fade_emit("ray", (0.55, 0.35, 1.0), 2.6, 2.0)
RAYT, RAYT_E = A.fade_emit("rayT", A.TEAL, 2.2, 2.0)
SPARK, SPARK_E = A.emit("spark", (1.0, 0.9, 0.75), 30.0)
SPARKT, _ = A.fade_emit("sparkTrail", (1.0, 0.7, 0.95), 10.0, 1.5)
FLASH, FLASH_E = A.emit("flash", (1.0, 0.92, 1.0), 0.0)
cam = C.camera((0, 0, 6), (0, 0, 0), ortho=2.0)

LIPS = []
for side in (-1, 1):
    for k in range(13):
        LIPS.append(dict(side=side, i=rng.randrange(6, N - 6), L=rng.uniform(0.08, 0.16), curl=rng.uniform(2.2, 3.6),
                         teal=rng.random() < 0.3))
RAYS = [dict(i=rng.randrange(14, N - 14), side=rng.choice((-1, 1)), L=rng.uniform(0.25, 0.55), ang=rng.uniform(-0.5, 0.5),
             w=rng.uniform(0.02, 0.05), teal=rng.random() < 0.4, ph=rng.uniform(0, 6.3)) for _ in range(11)]
EMBERS = [dict(i=rng.randrange(10, N - 10), side=rng.choice((-1, 1)), v=rng.uniform(0.4, 1.0), up=rng.uniform(-0.3, 0.3),
               t0=rng.uniform(4.5, 9.0)) for _ in range(16)]


def width_at(f):
    open_ = A.smooth01((f - 4) / 6.0)
    return 0.36 * open_ * (1 + 0.05 * math.sin(f * 1.9))


def zip_frac(f):
    """0 = fully open length, 1 = zipped shut (closes from both ends towards the middle)."""
    return A.smooth01((f - 21) / 8.0)


for f in A.frames_wanted(FRAMES):
    A.clear_objects("rf_g")
    run = A.smooth01(f / 5.0)                      # the hairline crack runs out from the middle
    W = width_at(f)
    z = zip_frac(f)
    open_len = HALF * run * (1 - z)               # the still-open part, |y| < open_len
    vis = [abs(y) <= HALF * run + 1e-6 for y in YS]
    idx = [i for i in range(N) if vis[i]]
    zipped = f >= 21
    flash_end = math.exp(-((f - 29.0) / 0.9) ** 2)
    flash_start = math.exp(-((f - 1.0) / 1.2) ** 2)
    FLASH_E.inputs["Strength"].default_value = 220.0 * flash_start + 260.0 * flash_end
    breathe = 1 + 0.2 * math.sin(f * 1.3) * (1 if 10 <= f <= 22 else 0)
    EDGE_E.inputs["Strength"].default_value = 22.0 * breathe * (1.0 if f < 30 else (0.25 if f == 30 else 0.1))
    RIM_E.inputs["Strength"].default_value = 3.0 * breathe
    SPACE_NT.nodes["drift"].inputs["Location"].default_value = (0.010 * f, -0.006 * f, 0.004 * f)
    SPACE_NT.nodes["drift20"].inputs["Location"].default_value = (0.006 * f, -0.010 * f, 0.0)
    SPACE_NT.nodes["drift8"].inputs["Location"].default_value = (0.003 * f, -0.005 * f, 0.0)
    L, R = [], []
    for i in idx:
        y = YS[i]
        prof = max(0.0, 1 - (y / max(open_len, 1e-3)) ** 2) ** 0.65 if abs(y) < open_len else 0.0
        hw_l = W * prof * JAG_L[i] + 0.0025
        hw_r = W * prof * JAG_R[i] + 0.0025
        L.append((XS[i] - hw_l, y, 0.0))
        R.append((XS[i] + hw_r, y, 0.0))
    if len(L) >= 2:
        if W > 0.004 and open_len > 0.02:
            bm = bmesh.new()
            vl = [bm.verts.new((p[0], p[1], -0.02)) for p in L]
            vr = [bm.verts.new((p[0], p[1], -0.02)) for p in R]
            for k in range(len(vl) - 1):
                bm.faces.new((vl[k], vr[k], vr[k + 1], vl[k + 1]))
            C.mesh_object("rf_gfill", bm, SPACE, smooth=False)
        for side, pts in (("L", L), ("R", R)):
            A.tube_mesh("rf_gedge" + side, EDGE, pts, [0.0045] * len(pts), 6)
            # the rim glow sits OUTSIDE the edge, so the inside stays deep
            sgn = -1 if side == "L" else 1
            outp = [(p[0] + sgn * 0.022, p[1], -0.01) for p in pts]
            A.tube_mesh("rf_grim" + side, RIM, outp, [0.007] * len(pts), 6)
            outp2 = [(p[0] + sgn * 0.045, p[1], -0.01) for p in pts]
            A.tube_mesh("rf_grimb" + side, RIM2, outp2, [0.012] * len(pts), 6)
        # curling torn lips: short hooks that peel outward from the edge and curl back
        if W > 0.03:
            peel = A.smooth01((f - 6) / 4.0) * (1 - z)
            for k, lp in enumerate(LIPS):
                if lp["i"] not in idx or peel < 0.05:
                    continue
                j = idx.index(lp["i"])
                base = L[j] if lp["side"] < 0 else R[j]
                if abs(base[1]) > open_len * 0.92:
                    continue
                pts, fd = [], []
                for s in range(13):
                    u = s / 12
                    ang = u * lp["curl"] * peel
                    rr = lp["L"] * peel * u
                    dx = lp["side"] * (math.sin(ang) * rr + 0.004)
                    dy = (1 - math.cos(ang)) * rr * 0.9 * (1 if k % 2 else -1)
                    pts.append((base[0] + dx, base[1] + dy, 0.01))
                    fd.append(1 - 0.85 * u)
                A.tube_mesh("rf_glip%d" % k, LIPT if lp["teal"] else LIP, pts,
                            [0.009 * (1 - 0.7 * s / 12) + 0.002 for s in range(13)], 5, fd)
            # light leaking out in rays
            for k, ry in enumerate(RAYS):
                if ry["i"] not in idx:
                    continue
                j = idx.index(ry["i"])
                base = L[j] if ry["side"] < 0 else R[j]
                if abs(base[1]) > open_len * 0.85:
                    continue
                amt = peel * (0.6 + 0.4 * math.sin(f * 0.9 + ry["ph"]))
                d = Vector((ry["side"] * math.cos(ry["ang"]), math.sin(ry["ang"]), 0))
                pts = [tuple(Vector(base) + d * ry["L"] * amt * u) for u in (0.0, 0.25, 0.5, 0.75, 1.0)]
                A.strip_mesh("rf_gray%d" % k, RAYT if ry["teal"] else RAY, pts,
                             [ry["w"] * (1 - 0.6 * u) * amt for u in (0.0, 0.25, 0.5, 0.75, 1.0)], (0, 0, 1),
                             [1.0, 0.6, 0.3, 0.12, 0.0])
        # the zip points: a hot spark where the edges meet as the tear closes
        if zipped and open_len > 0.01 and z < 0.999:
            for sgn in (-1, 1):
                y = sgn * open_len
                i = min(range(N), key=lambda q: abs(YS[q] - y))
                C.sphere("rf_gzip%d" % sgn, SPARK, 0.022, (XS[i], y, 0.02), 12)
                # a short trail of sparks spat out sideways
                for s in range(3):
                    r2 = random.Random(f * 31 + s + (sgn + 1) * 7)
                    a = r2.uniform(0, 2 * math.pi)
                    d = r2.uniform(0.04, 0.12)
                    C.sphere("rf_gzs%d_%d" % (sgn, s), SPARK, 0.006, (XS[i] + d * math.cos(a), y + d * math.sin(a), 0.02), 6)
    # embers thrown out as the tear opens
    for k, em in enumerate(EMBERS):
        lt = (f - em["t0"]) / 9.0
        if lt <= 0 or lt >= 1 or em["i"] not in idx:
            continue
        j = idx.index(em["i"])
        base = Vector(L[j] if em["side"] < 0 else R[j])
        d = Vector((em["side"], em["up"], 0)).normalized()
        travel = em["v"] * 0.45 * (1 - math.exp(-2.5 * lt))
        head = base + d * travel
        tail = base + d * max(0.0, travel - 0.08)
        A.tube_mesh("rf_gem%d" % k, SPARKT, [tuple(tail), tuple(head)], [0.002, 0.005], 5, [0.0, 1.0 - lt])
    C.sphere("rf_gflash", FLASH, 0.03, (XS[N // 2], 0.0, 0.05), 12)
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("rift frame", f, flush=True)
