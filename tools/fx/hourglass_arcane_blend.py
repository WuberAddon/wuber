"""Wuber hourglass of stars (BLEND): a clear dispersive glass hourglass in a gold frame with twisted
columns; glittering star-sand streams from the top bulb as a thin glowing thread through a teal neck
(frames 0-15), tiny star specks twinkle inside the glass, then the glass turns over end in the picture
plane (frames 16-23) with a small spark flaring at the neck. After the flip the sand stands as at frame
0: it loops. Round 2: clear glass (no purple film), the glowing thread, the star specks, the spark.

    blender -b --python tools/fx/hourglass_arcane_blend.py -- OUTDIR [frames=24] [res=256] [samples=512]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/hourglass", 24, 384, 512)
rng = random.Random(506521)

A.stage(RES, RES, SAMPLES, light=False)
bpy.context.scene.cycles.film_transparent_glass = True   # the glass shows the game behind it, not the studio
bpy.context.scene.cycles.film_transparent_roughness = 0.1
C.studio_world(1.0)
C.studio_lights(0.9)
C.point_light("tealRim", (1.8, 1.8, 0.5), 150, A.TEAL, 0.3)
H = 0.95


def prof(z):
    """bulb radius at height z (-H..H): narrow neck at 0"""
    s = abs(z) / H
    return 0.055 + 0.47 * math.sin(math.pi * min(1.0, s * 0.95)) ** 0.75 * (1 - 0.25 * s ** 4)


def lathe(name, mat, zs, rfun, seg=64, cap=True):
    bm = bmesh.new()
    rings = []
    for z in zs:
        r = rfun(z)
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    return C.mesh_object(name, bm, mat)


ZS = [-H + 2 * H * i / 120 for i in range(121)]
glass = A.glass("glass", (0.92, 0.98, 1.0), 1.45, 0.0, 0.35, 0.0)
outer = lathe("glass", glass, ZS, prof)
gold = C.gold_material("gold", 0.16, (1.0, 0.76, 0.30))
objs = [outer]
for z in (-H - 0.04, H + 0.04):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=64, radius1=0.6, radius2=0.6, depth=0.08)
    d = C.mesh_object("disc%.1f" % z, bm, gold)
    d.location = (0, 0, z)
    objs.append(d)
    objs.append(C.torus("rim%.1f" % z, gold, 0.6, 0.03, (0, 0, z), (0, 0, 0), 96, 10))
for k in range(3):
    pts = []
    for i in range(41):
        z = -H + 2 * H * i / 40
        a = 2 * math.pi * k / 3 + 0.7 * math.sin(math.pi * i / 40)
        pts.append((0.54 * math.cos(a), 0.54 * math.sin(a), z))
    objs.append(C.tube_along("col%d" % k, gold, pts, 0.025))
    for z in (-0.5, 0.0, 0.5):
        i = int((z + H) / (2 * H) * 40)
        objs.append(C.sphere("bead%d%.1f" % (k, z), gold, 0.04, pts[i], 10))

# star-sand: warm gold grains with a glitter of tiny lights
sand = C.principled("sand", (0.95, 0.62, 0.22), metallic=0.4, rough=0.45, spec=0.6)
nt = sand.node_tree
g = A.G(nt)
b = nt.nodes.get("Principled BSDF")
vo = nt.nodes.new("ShaderNodeTexVoronoi")
vo.inputs["Scale"].default_value = 90.0
sp = g.math("POWER", g.math("SUBTRACT", 1.0, g.math("MULTIPLY", vo.outputs["Distance"], 5.0), clamp=True), 8.0)
b.inputs["Emission Color"].default_value = (0.6, 1.0, 0.95, 1)
g._in(b.inputs["Emission Strength"], g.math("MULTIPLY", sp, 30.0))
neck_m, neck_e = A.emit("neck", A.TEAL, 30.0)
neck = C.sphere("neck", neck_m, 0.035, (0, 0, 0), 16)
objs.append(neck)
stream_m, stream_e = A.emit("stream", (1.0, 0.9, 0.6), 14.0)
grain_m, grain_e = A.emit("grain", (1.0, 0.97, 0.85), 40.0)
# star specks floating in the glass (they turn with it): tiny lights that twinkle in turn
SPECKS = []
for k in range(14):
    z = rng.choice((-1, 1)) * rng.uniform(0.25, 0.8)
    rr = (prof(z) - 0.08) * rng.uniform(0.2, 0.9)
    a = rng.uniform(0, 2 * math.pi)
    sm_, se_ = A.emit("speck%d" % k, (0.75, 1.0, 1.0) if k % 3 else (1.0, 0.9, 0.6), 0.0)
    SPECKS.append((C.sphere("speck%d" % k, sm_, rng.uniform(0.028, 0.04), (rr * math.cos(a), rr * math.sin(a), z), 8), se_, rng.random()))
spark_m, spark_e = A.emit("spark", (1.0, 0.95, 0.8), 0.0)
spark = [C.sphere("spark", spark_m, 0.08, (0, -0.06, 0), 12)]
for k in range(4):                     # four short rays: a small star
    a = math.pi / 4 + k * math.pi / 2
    spark.append(C.tube_along("sparkRay%d" % k, spark_m, [(0, -0.06, 0), (0.36 * math.cos(a), -0.06, 0.36 * math.sin(a))], 0.018))
for k in range(4):
    a = k * math.pi / 2
    spark.append(C.tube_along("sparkRayL%d" % k, spark_m, [(0, -0.06, 0), (0.55 * math.cos(a), -0.06, 0.55 * math.sin(a))], 0.014))
objs += [s[0] for s in SPECKS]
root = C.link(bpy.data.objects.new("glass_root", None))
C.parent_all(root, objs)
cam = C.camera((0, -7.4, 1.0), (0, 0, 0), lens=88)
A.dof(cam, 7.4, 6.0)
RUN = 16


def heaps(top, bottom):
    A.clear_objects("hg_")
    made = []
    if top > 0.02:
        zt = 0.06 + (H - 0.12) * top ** 0.8
        zs = [0.03 + (zt - 0.03) * i / 30 for i in range(31)]
        made.append(lathe("hg_top", sand, zs, lambda z: max(0.01, prof(z) - 0.03) * (1 - 0.3 * max(0, (z - zt + 0.1) / 0.1))))
    zb = -H + 0.03 + (H - 0.15) * bottom ** 0.8
    rb = prof(-H + 0.05) - 0.03
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=48, radius1=rb, radius2=0.01, depth=zb + H - 0.02)
    o = C.mesh_object("hg_bot", bm, sand)
    o.location = (0, 0, (zb - H + 0.02) / 2 + 0.0)
    made.append(o)
    return made, zb


for f in A.frames_wanted(FRAMES):
    if f < RUN:
        u = f / RUN
        top, bottom = 0.8 - 0.6 * u, 0.2 + 0.6 * u
        made, zb = heaps(top, bottom)
        st = C.tube_along("hg_stream", stream_m, [(0, 0, 0.03), (0, 0, zb)], 0.018)
        made.append(st)
        for k in range(12):                 # bright grains running down the thread
            s = (k / 12 + u * 3) % 1.0
            made.append(C.sphere("hg_g%d" % k, grain_m, 0.026, (0.006 * math.sin(k * 7), 0, -s * (-zb)), 6))
        root.rotation_euler = (0, 0, 0)
        neck_e.inputs["Strength"].default_value = 30.0
    else:
        u = A.smooth01((f - RUN) / (FRAMES - RUN))
        made, zb = heaps(0.2, 0.8)
        root.rotation_euler = (0, math.pi * u, 0)
        neck_e.inputs["Strength"].default_value = 12.0
    # star specks twinkle in turn (a whole number of cycles per loop)
    for o, se_, ph in SPECKS:
        se_.inputs["Strength"].default_value = 3.0 + 26.0 * max(0.0, math.sin(2 * math.pi * (2 * f / FRAMES + ph))) ** 6
    # a small spark at the neck as the glass passes upright-on-its-side (frames 18-22)
    sp = math.exp(-((f - 19.8) / 1.1) ** 2) if f >= RUN else 0.0
    spark_e.inputs["Strength"].default_value = 70.0 * sp
    for o in spark:
        o.hide_render = sp < 0.03
        o.scale = (0.5 + 0.7 * sp,) * 3
    for o in made:
        o.parent = root
    C.render_to(os.path.join(OUT, "f%02d.png" % f))
    print("hourglass frame", f, flush=True)
