"""Wuber soul-shard crystal (BLEND), round 2: a six-sided crystal of violet-tinted dispersive glass with
depth: a swirling nebula inside lit by a hot core, light shafts that fan out from the core, an inner
crystal turned 30 degrees whose facets catch the light, teal and violet rim lights behind it, a faint
glow pooled on the floor beneath it, and three thin rings orbiting at different tilts with beads running
round them. The crystal turns 60 degrees per loop (six-fold: seamless); the nebula turns a full circle
and every bead runs a whole number of laps. 32 frames.

    blender -b --python tools/fx/soulshard_arcane_blend.py -- OUTDIR [frames=32] [res=384] [samples=512]"""
import math
import os
import random
import sys

import bpy  # noqa: I001
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/soulshard", 32, 384, 512)
rng = random.Random(401657)

A.stage(RES, RES, SAMPLES, light=False)
C.studio_world(0.35)
C.studio_lights(0.35)
C.area_light("rimTeal", (2.0, 2.6, 1.2), (0, 0, 0.2), 420, A.TEAL, 1.0)
C.area_light("rimViolet", (-2.2, 2.4, 0.4), (0, 0, 0.2), 420, (0.7, 0.3, 1.0), 1.0)
C.area_light("top", (0.0, -0.5, 3.5), (0, 0, 0.3), 160, (1.0, 0.95, 1.0), 1.0)


def hull(name, mat, scale=1.0, turn=0.0):
    bm = bmesh.new()
    pts = [(0, 0, 1.30), (0, 0, -1.0)]
    for k in range(6):
        a = 2 * math.pi * k / 6 + turn
        pts.append((0.44 * math.cos(a), 0.44 * math.sin(a), 0.62))
        pts.append((0.47 * math.cos(a + math.pi / 6), 0.47 * math.sin(a + math.pi / 6), 0.05))
        pts.append((0.40 * math.cos(a), 0.40 * math.sin(a), -0.45))
        pts.append((0.26 * math.cos(a + math.pi / 6), 0.26 * math.sin(a + math.pi / 6), 1.0))
    for p in pts:
        bm.verts.new((p[0] * scale, p[1] * scale, p[2] * scale + (1 - scale) * 0.15))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    return C.mesh_object(name, bm, mat, smooth=False)


shell = A.crystal_mat("crystal", (0.62, 0.45, 1.0), 1.58, 0.8, 0.05)
outer = hull("crystal", shell)
inner_m = A.glass("innerFacets", (0.85, 0.75, 1.0), 2.0, 0.0, 0.9)
inner = hull("inner", inner_m, 0.62, math.pi / 6)

# nebula: emissive swirling volume with dark lanes
neb, nt, out = A.nodes_mat("nebula")
g = A.G(nt)
geo = nt.nodes.new("ShaderNodeNewGeometry")
rot = nt.nodes.new("ShaderNodeVectorRotate")
rot.rotation_type = "Z_AXIS"
spin = g.value("spin", 0.0).outputs[0]
sep = nt.nodes.new("ShaderNodeSeparateXYZ")
nt.links.new(geo.outputs["Position"], sep.inputs[0])
nt.links.new(geo.outputs["Position"], rot.inputs["Vector"])
g._in(rot.inputs["Angle"], g.math("ADD", spin, g.math("MULTIPLY", sep.outputs[2], 3.0)))
no = nt.nodes.new("ShaderNodeTexNoise")
no.inputs["Scale"].default_value = 3.6
no.inputs["Detail"].default_value = 10.0
no.inputs["Distortion"].default_value = 1.0
nt.links.new(rot.outputs[0], no.inputs["Vector"])
ramp = nt.nodes.new("ShaderNodeValToRGB")
cr = ramp.color_ramp
cr.elements[0].position, cr.elements[0].color = 0.46, (0, 0, 0, 1)
cr.elements[1].position, cr.elements[1].color = 0.80, (0.35, 1.0, 0.9, 1)
e = cr.elements.new(0.55)
e.color = (0.45, 0.05, 0.9, 1)
e = cr.elements.new(0.66)
e.color = (1.0, 0.3, 0.9, 1)
nt.links.new(no.outputs["Fac"], ramp.inputs[0])
vol = nt.nodes.new("ShaderNodeVolumePrincipled")
vol.inputs["Color"].default_value = (0.5, 0.3, 0.9, 1)
nt.links.new(ramp.outputs[0], vol.inputs["Emission Color"])
vol.inputs["Emission Strength"].default_value = 3.6
g._in(vol.inputs["Density"], g.math("MULTIPLY", no.outputs["Fac"], 1.6))
nt.links.new(vol.outputs[0], out.inputs["Volume"])
cloud = hull("nebula", neb, 0.80)

core_m, core_e = A.emit("core", (1.0, 0.92, 1.0), 20.0)
core = C.sphere("core", core_m, 0.07, (0, 0, 0.15), 16)
C.point_light("coreLight", (0, 0, 0.15), 12, (0.9, 0.6, 1.0), 0.05)
# light shafts: thin emissive spokes fanning out from the core (inside the glass)
SH, SH_E = A.fade_emit("shaft", (0.95, 0.7, 1.0), 3.0, 1.4)
shafts = []
for k in range(7):
    a = 2 * math.pi * k / 7 + rng.uniform(-0.2, 0.2)
    el = rng.uniform(-0.9, 0.9)
    L = rng.uniform(0.28, 0.42)
    d = (math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el) * 1.6)
    pts = [(d[0] * L * u, d[1] * L * u, 0.15 + d[2] * L * u) for u in (0.05, 0.35, 0.7, 1.0)]
    shafts.append(A.strip_mesh("shaft%d" % k, SH, pts, [0.03, 0.05, 0.06, 0.07], (d[1], -d[0], 0.3), [1.0, 0.6, 0.25, 0.0]))

gold = C.gold_material("gold", 0.15, (1.0, 0.76, 0.30))
band = C.torus("band", gold, 0.475, 0.02, (0, 0, 0.05), (0, 0, 0), 96, 12)
root = C.link(bpy.data.objects.new("shard", None))
C.parent_all(root, [outer, inner, cloud, band] + shafts)

# a faint glow pooled on the floor: a radial-gradient emissive disc under the tip
fg, fnt, fout = A.nodes_mat("floorGlow")
fgg = A.G(fnt)
x, y, _, _ = fgg.obj_xyz()
r = fgg.math("SQRT", fgg.math("ADD", fgg.math("MULTIPLY", x, x), fgg.math("MULTIPLY", y, y)))
k = fgg.math("POWER", fgg.math("SUBTRACT", 1.0, r, clamp=True), 2.5)
fe = fnt.nodes.new("ShaderNodeEmission")
fe.inputs["Color"].default_value = (0.65, 0.35, 1.0, 1)
fgg._in(fe.inputs["Strength"], fgg.math("MULTIPLY", k, 3.0))
mix = fnt.nodes.new("ShaderNodeMixShader")
tr = fnt.nodes.new("ShaderNodeBsdfTransparent")
fgg._in(mix.inputs[0], fgg.math("MULTIPLY", k, 0.9))
fnt.links.new(tr.outputs[0], mix.inputs[1])
fnt.links.new(fe.outputs[0], mix.inputs[2])
fnt.links.new(mix.outputs[0], fout.inputs["Surface"])
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, segments=64, radius=1.0)
fl = C.mesh_object("floorGlow", bm, fg, smooth=False)
fl.scale = (0.75, 0.75, 1)
fl.location = (0, 0, -1.12)

# three rings at different tilts with beads that run round them
RINGS = []
for i, (rad, tilt, yaw, col, laps, nb) in enumerate(((0.78, 1.15, 0.3, A.GOLD, 1, 3), (0.70, -0.95, 1.7, A.TEAL, -2, 2),
                                                    (0.86, 0.35, 2.6, (0.75, 0.4, 1.0), 1, 4))):
    rm, _ = A.emit("ring%d" % i, col, 1.3)
    piv = C.link(bpy.data.objects.new("ringPivot%d" % i, None))
    piv.rotation_euler = (tilt, 0, yaw)
    piv.location = (0, 0, 0.12)
    ring = C.torus("ring%d" % i, rm, rad, 0.012, (0, 0, 0), (0, 0, 0), 128, 6)
    ring.parent = piv
    bmat, _ = A.emit("bead%d" % i, tuple(0.4 + 0.6 * c for c in col), 6.0)
    beads = []
    for b in range(nb):
        o = C.sphere("bead%d_%d" % (i, b), bmat, 0.04, (rad, 0, 0), 10)
        o.parent = piv
        beads.append(o)
    RINGS.append((rad, laps, nb, beads))

cam = C.camera((0, -6.6, 1.0), (0, 0, 0.0), lens=74)
A.dof(cam, 6.6, 8.0)
for f in A.frames_wanted(FRAMES):
    ph = f / FRAMES
    root.rotation_euler = (0, 0, math.radians(60.0 * ph))
    neb.node_tree.nodes["spin"].outputs[0].default_value = 2 * math.pi * ph
    core_e.inputs["Strength"].default_value = 20.0 * (1 + 0.25 * math.sin(2 * math.pi * ph * 2))
    for rad, laps, nb, beads in RINGS:
        for b, o in enumerate(beads):
            a = 2 * math.pi * (laps * ph + b / nb)
            o.location = (rad * math.cos(a), rad * math.sin(a), 0)
    C.render_to(os.path.join(OUT, "f%02d.png" % f))
    print("soulshard frame", f, flush=True)
