"""Wuber dimensional rift (ADD): a tear in space cracks open from its middle with white-hot
jagged edges, glass shards burst out, an inner starfield and nebula drift behind the opening; it
holds, flickering, then seals with a last flash. 32 frames.

    blender -b --python tools/fx/rift_arcane_blend.py -- OUTDIR [frames=32] [res=240] [samples=384]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/rift", 32, 240, 384)
rng = random.Random(353887)

A.stage(RES, RES, SAMPLES, light=True)
N = 64
YS = [-0.86 + 1.72 * i / (N - 1) for i in range(N)]
XS = []
x = 0.0
for i in range(N):
    x = 0.55 * x + rng.uniform(-0.09, 0.09)
    XS.append(x * (1 - abs(YS[i]) / 0.86) ** 0.3)
JAG = [rng.uniform(0.55, 1.0) for _ in range(N)]


def star_mat():
    m, nt, out = A.nodes_mat("stars")
    g = A.G(nt)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.name = "drift"
    nt.links.new(tc.outputs["Object"], mp.inputs[0])
    vo = nt.nodes.new("ShaderNodeTexVoronoi")
    vo.inputs["Scale"].default_value = 26.0
    nt.links.new(mp.outputs[0], vo.inputs["Vector"])
    st = g.math("POWER", g.math("SUBTRACT", 1.0, g.math("MULTIPLY", vo.outputs["Distance"], 7.0), clamp=True), 10.0)
    no = nt.nodes.new("ShaderNodeTexNoise")
    no.inputs["Scale"].default_value = 2.6
    no.inputs["Detail"].default_value = 8.0
    nt.links.new(mp.outputs[0], no.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.05, 0.0, 0.15, 1)
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[1].color = (0.15, 0.9, 0.8, 1)
    ramp.color_ramp.elements[1].position = 0.75
    e = ramp.color_ramp.elements.new(0.55)
    e.color = (0.7, 0.15, 0.95, 1)
    nt.links.new(no.outputs["Fac"], ramp.inputs[0])
    e1 = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ramp.outputs[0], e1.inputs["Color"])
    e1.inputs["Strength"].default_value = 4.0
    e2 = nt.nodes.new("ShaderNodeEmission")
    e2.inputs["Color"].default_value = (1, 0.95, 1, 1)
    g._in(e2.inputs["Strength"], g.math("MULTIPLY", st, 40.0))
    ad = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(e1.outputs[0], ad.inputs[0])
    nt.links.new(e2.outputs[0], ad.inputs[1])
    nt.links.new(ad.outputs[0], out.inputs["Surface"])
    return m, mp


STARS, DRIFT = star_mat()
EDGE, EDGE_E = A.emit("edge", (1.0, 0.85, 1.0), 40.0)
GLOW, GLOW_E = A.emit("edgeGlow", A.MAGENTA, 4.0)
TEALG, TEAL_E = A.emit("edgeTeal", A.TEAL, 6.0)
SHARD = A.glass("shardGlass", (0.85, 0.75, 1.0), 1.5, 0.05, 0.6)
SH_EDGE, SH_E = A.emit("shardEdge", A.TEAL, 8.0)
FLASH, FLASH_E = A.emit("flash", (1.0, 0.9, 1.0), 0.0)
C.sphere("rf_keep_flash", FLASH, 0.05, (0, 0, 0.1), 16)
# a lit studio dome for the glass shards to refract (invisible to the camera: holdout via ray visibility)
dome_m, dome_e = A.emit("dome", (0.5, 0.3, 0.9), 0.6)
dome = C.sphere("rf_keep_dome", dome_m, 6.0, (0, 0, 0), 24)
dome.visible_camera = False
cam = C.camera((0, 0, 6), (0, 0, 0), ortho=2.0)

SHARDS = []
for i in range(18):
    a = rng.uniform(0, 2 * math.pi)
    SHARDS.append(dict(y0=rng.uniform(-0.5, 0.5), a=a, v=rng.uniform(0.5, 1.2), s=rng.uniform(0.03, 0.07),
                       spin=rng.uniform(-6, 6), t0=rng.uniform(4, 8)))
BRANCH = [(rng.randrange(8, N - 8), rng.choice((-1, 1)), rng.uniform(0.08, 0.2)) for _ in range(9)]


def ease(x):
    return A.smooth01(x)


for f in A.frames_wanted(FRAMES):
    A.clear_objects("rf_g")
    length = ease(f / 6.0)                       # the crack runs out from the middle
    width = 0.27 * ease((f - 4) / 6.0) * (1 - ease((f - 23) / 6.0))
    width *= 1 + 0.06 * math.sin(f * 2.3)
    flash = math.exp(-((f - 4.5) / 1.3) ** 2) * 1.0 + math.exp(-((f - 29.0) / 1.2) ** 2) * 1.4
    FLASH_E.inputs["Strength"].default_value = 260.0 * flash
    EDGE_E.inputs["Strength"].default_value = 40.0 * (1 if f < 30 else 0.3) * (1 + 0.25 * math.sin(f * 1.7))
    DRIFT.inputs["Location"].default_value = (0.02 * f, -0.015 * f, 0.01 * f)
    alive = f < 31 or flash > 0.1
    vis = [abs(y) <= 0.86 * length + 1e-6 for y in YS]
    idx = [i for i in range(N) if vis[i]]
    if len(idx) >= 2 and alive:
        L, R = [], []
        for i in idx:
            prof = max(0.0, 1 - (YS[i] / (0.86 * max(length, 1e-3))) ** 2) ** 0.7
            hw = width * prof * JAG[i] + 0.003
            L.append((XS[i] - hw, YS[i], 0.0))
            R.append((XS[i] + hw, YS[i], 0.0))
        if width > 0.004:
            bm = bmesh.new()
            vl = [bm.verts.new((p[0], p[1], -0.01)) for p in L]
            vr = [bm.verts.new((p[0], p[1], -0.01)) for p in R]
            for k in range(len(vl) - 1):
                bm.faces.new((vl[k], vr[k], vr[k + 1], vl[k + 1]))
            C.mesh_object("rf_gfill", bm, STARS, smooth=False)
        for side, pts in (("L", L), ("R", R)):
            A.tube_mesh("rf_gedge" + side, EDGE, pts, [0.007] * len(pts), 6)
            A.tube_mesh("rf_gglow" + side, GLOW, pts, [0.03] * len(pts), 8)
        # branching cracks off the edges
        for b, (i, sd, ln) in enumerate(BRANCH):
            if not vis[i] or f < 5:
                continue
            grow = ease((f - 5) / 5.0) * (1 - ease((f - 24) / 5.0))
            if grow < 0.05:
                continue
            p0 = Vector((L[idx.index(i)] if sd < 0 else R[idx.index(i)]))
            pts = [p0]
            for k in range(6):
                q = pts[-1] + Vector((sd * ln * grow / 6, rng.uniform(-0.03, 0.03) + 0.01 * (k % 2), 0))
                pts.append(q)
            A.tube_mesh("rf_gbr%d" % b, TEALG, [tuple(p) for p in pts], [0.006 * (1 - k / 7) + 0.001 for k in range(7)], 5)
    # shards
    for i, s in enumerate(SHARDS):
        lt = (f - s["t0"]) / 20.0
        if lt <= 0 or lt >= 1:
            continue
        d = s["v"] * (1 - math.exp(-3 * lt)) / 3 * 2.2
        cx, cy = math.cos(s["a"]) * d * 1.3, s["y0"] + math.sin(s["a"]) * d
        bm = bmesh.new()
        r = s["s"] * (1 - lt * 0.5)
        vs = [bm.verts.new((r * math.cos(k * 2.1 + i), r * 0.6 * math.sin(k * 2.1 + i), (0.3 if k == 3 else 0) * r)) for k in range(4)]
        bm.faces.new(vs[:3])
        for k in range(3):
            bm.faces.new((vs[k], vs[(k + 1) % 3], vs[3]))
        o = C.mesh_object("rf_gsh%d" % i, bm, SHARD, smooth=False)
        o.data.materials.append(SH_EDGE)
        o.location = (cx, cy, 0.05)
        o.rotation_euler = (s["spin"] * lt, s["spin"] * lt * 0.7, s["spin"] * lt * 1.3)
        o.data.polygons[0].material_index = 1
        SH_E.inputs["Strength"].default_value = 8.0
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("rift frame", f, flush=True)
