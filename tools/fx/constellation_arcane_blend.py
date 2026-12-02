"""Wuber constellation ring (ADD): twelve stars on a tilted orbit, joined by faint lines with a fainter
hexagram inside, twinkling in a wave round the ring. Round 2: each star is a small rune-glyph (a star
mark with its own rune strokes round it, two designs alternating), a faint violet-and-teal nebula
glows behind the ring and breathes, and three shooting stars streak past during the loop. The ring
turns 60 degrees per loop (it repeats every two stars), the twinkle wave, the breathing and the
shooting stars are timed so that the 16-frame loop has no seam.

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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/constellation", 16, 384, 256)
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

# the nebula: a dim, soft cloud in the ring's plane, faded out towards the cell edge
nb, nnt, nout = A.nodes_mat("nebula")
ng = A.G(nnt)
nx, ny, _, ntc = ng.obj_xyz()
nr = ng.math("SQRT", ng.math("ADD", ng.math("MULTIPLY", nx, nx), ng.math("MULTIPLY", ny, ny)))
nmask = ng.math("POWER", ng.math("SUBTRACT", 1.0, ng.math("MULTIPLY", nr, 1.05), clamp=True), 2.4)
nno = nnt.nodes.new("ShaderNodeTexNoise")
nno.inputs["Scale"].default_value = 2.2
nno.inputs["Detail"].default_value = 8.0
nno.inputs["Distortion"].default_value = 0.6
nnt.links.new(ntc.outputs["Object"], nno.inputs["Vector"])
nramp = nnt.nodes.new("ShaderNodeValToRGB")
ncr = nramp.color_ramp
ncr.elements[0].position, ncr.elements[0].color = 0.42, (0, 0, 0, 1)
ncr.elements[1].position, ncr.elements[1].color = 0.78, (0.12, 0.65, 0.7, 1)
ne_ = ncr.elements.new(0.58)
ne_.color = (0.42, 0.12, 0.75, 1)
nnt.links.new(nno.outputs["Fac"], nramp.inputs[0])
nem = nnt.nodes.new("ShaderNodeEmission")
nnt.links.new(nramp.outputs[0], nem.inputs["Color"])
breathe = ng.value("breathe", 1.0).outputs[0]
ng._in(nem.inputs["Strength"], ng.math("MULTIPLY", ng.math("MULTIPLY", nmask, breathe), 0.42))
nnt.links.new(nem.outputs[0], nout.inputs["Surface"])
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, segments=64, radius=1.05)
C.mesh_object("nebula", bm, nb, smooth=False).location = (0, 0, -0.04)

# shooting stars: (start time in the loop, start point, direction, length)
SHOOT = [(0.10, (-1.0, 0.55, 0.25), (1.0, -0.35, -0.1), 0.75), (0.45, (0.9, 0.85, 0.3), (-0.8, -0.6, -0.1), 0.65),
         (0.78, (-0.6, -0.9, 0.35), (0.7, 0.75, -0.05), 0.6)]
SHM, _ = A.fade_emit("shoot", (0.9, 0.95, 1.0), 14.0, 1.6)
SHH, _ = A.emit("shootHead", (1.0, 1.0, 1.0), 40.0)

# rune strokes round each star: two designs, alternating (the ring repeats every two stars)
RUNES = [[((-1, -1), (1, 1)), ((-1, 1), (0, 0.2)), ((0.5, -1), (1, -0.3))],
         [((0, -1), (0, 1)), ((-1, 0.3), (1, 0.3)), ((-0.8, -0.8), (-0.2, -0.2))]]


def rune_marks(name, mat, cx, cy, size, design, ang):
    ca, sa = math.cos(ang), math.sin(ang)
    for k, ((ax, ay), (bx, by)) in enumerate(RUNES[design]):
        pts = []
        for lx, ly in ((ax, ay), (bx, by)):
            X, Y = lx * size, ly * size
            pts.append((cx + X * ca - Y * sa, cy + X * sa + Y * ca, 0.002))
        A.tube_mesh("%s_%d" % (name, k), mat, pts, [size * 0.07, size * 0.07], 5)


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
        rune_marks("cs_r%d" % i, m, P[i][0], P[i][1], sz * 1.55, i % 2, rot + 2 * math.pi * i / N)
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
    nb.node_tree.nodes["breathe"].outputs[0].default_value = 1.0 + 0.25 * math.sin(2 * math.pi * t)
    for k, (t0, p0, d, L) in enumerate(SHOOT):
        age = (t - t0) % 1.0
        life = 0.22
        if age < life:
            u = age / life
            dv = Vector(d).normalized()
            head = Vector(p0) + dv * (1.9 * u)
            pts = [tuple(head - dv * L * (1 - q / 10) * (0.4 + 0.6 * math.sin(math.pi * u))) for q in range(11)]
            fade = math.sin(math.pi * u)
            A.tube_mesh("cs_sh%d" % k, SHM, pts, [0.003 + 0.014 * (q / 10) ** 1.5 for q in range(11)], 5,
                        [fade * (q / 10) for q in range(11)])
            C.sphere("cs_shh%d" % k, SHH, 0.02 * fade + 0.004, tuple(head), 8)
    for k, (r, a0, s, j) in enumerate(DUST):
        a = a0 + j * math.pi / 3 + rot
        C.sphere("cs_d%d" % k, DM, s, (r * math.cos(a), r * math.sin(a), 0.02 * math.sin(k)), 6)
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("constellation frame", f, flush=True)
