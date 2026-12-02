"""Wuber soul-shard crystal (BLEND): a six-sided faceted crystal of dispersive glass with a faint
subsurface body, a gold filigree band, and a swirling nebula of light inside. It turns 60 degrees
over the loop (six-fold: seamless) while the nebula turns a full circle. 32 frames.

    blender -b --python tools/fx/soulshard_arcane_blend.py -- OUTDIR [frames=32] [res=256] [samples=512]"""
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

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/soulshard", 32, 256, 512)
rng = random.Random(401657)

A.stage(RES, RES, SAMPLES, light=False)
C.studio_world(1.0)
C.studio_lights(0.9)
C.point_light("tealRim", (2.2, 2.0, 1.0), 260, A.TEAL, 0.3)
C.point_light("goldUnder", (-1.5, -1.0, -2.0), 160, A.GOLD, 0.3)


def hull(name, mat, scale=1.0):
    bm = bmesh.new()
    pts = [(0, 0, 1.30), (0, 0, -1.0)]
    for k in range(6):
        a = 2 * math.pi * k / 6
        pts.append((0.44 * math.cos(a), 0.44 * math.sin(a), 0.62))
        pts.append((0.47 * math.cos(a + math.pi / 6), 0.47 * math.sin(a + math.pi / 6), 0.05))
        pts.append((0.40 * math.cos(a), 0.40 * math.sin(a), -0.45))
        pts.append((0.26 * math.cos(a + math.pi / 6), 0.26 * math.sin(a + math.pi / 6), 1.0))
    for p in pts:
        bm.verts.new((p[0] * scale, p[1] * scale, p[2] * scale))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    return C.mesh_object(name, bm, mat, smooth=False)


shell = A.crystal_mat("crystal", (0.86, 0.84, 1.0), 1.62, 0.8, 0.08)
outer = hull("crystal", shell)
# nebula: an emissive, swirling volume in world space (rotated by a full turn per loop)
neb, nt, out = A.nodes_mat("nebula")
g = A.G(nt)
geo = nt.nodes.new("ShaderNodeNewGeometry")
rot = nt.nodes.new("ShaderNodeVectorRotate")
rot.rotation_type = "Z_AXIS"
spin = g.value("spin", 0.0).outputs[0]
sep = nt.nodes.new("ShaderNodeSeparateXYZ")
nt.links.new(geo.outputs["Position"], sep.inputs[0])
nt.links.new(geo.outputs["Position"], rot.inputs["Vector"])
g._in(rot.inputs["Angle"], g.math("ADD", spin, g.math("MULTIPLY", sep.outputs[2], 2.4)))
no = nt.nodes.new("ShaderNodeTexNoise")
no.inputs["Scale"].default_value = 3.2
no.inputs["Detail"].default_value = 10.0
no.inputs["Distortion"].default_value = 0.8
nt.links.new(rot.outputs[0], no.inputs["Vector"])
ramp = nt.nodes.new("ShaderNodeValToRGB")
cr = ramp.color_ramp
cr.elements[0].position, cr.elements[0].color = 0.42, (0, 0, 0, 1)
cr.elements[1].position, cr.elements[1].color = 0.78, (0.3, 1.0, 0.9, 1)
e = cr.elements.new(0.58)
e.color = (0.75, 0.12, 1.0, 1)
nt.links.new(no.outputs["Fac"], ramp.inputs[0])
vol = nt.nodes.new("ShaderNodeVolumePrincipled")
vol.inputs["Density"].default_value = 1.5
vol.inputs["Color"].default_value = (0.4, 0.2, 0.8, 1)
nt.links.new(ramp.outputs[0], vol.inputs["Emission Color"])
vol.inputs["Emission Strength"].default_value = 16.0
g._in(vol.inputs["Density"], g.math("MULTIPLY", no.outputs["Fac"], 2.0))
nt.links.new(vol.outputs[0], out.inputs["Volume"])
inner = hull("nebula", neb, 0.78)
core_m, core_e = A.emit("core", (1.0, 0.9, 1.0), 25.0)
C.sphere("core", core_m, 0.06, (0, 0, 0.15), 16)
gold = C.gold_material("gold", 0.15, (1.0, 0.76, 0.30))
band = C.torus("band", gold, 0.475, 0.022, (0, 0, 0.05), (0, 0, 0), 96, 12)
studs = [C.sphere("stud%d" % k, gold, 0.04, (0.49 * math.cos(2 * math.pi * k / 6 + math.pi / 6), 0.49 * math.sin(2 * math.pi * k / 6 + math.pi / 6), 0.05), 12) for k in range(6)]
gems = [C.faceted_gem("g%d" % k, C.gem_material("tg%d" % k, A.TEAL, 1.2), 0.035,
                      (0.5 * math.cos(2 * math.pi * k / 6), 0.5 * math.sin(2 * math.pi * k / 6), 0.05),
                      (math.cos(2 * math.pi * k / 6), math.sin(2 * math.pi * k / 6), 0), 0.5, 6) for k in range(6)]
root = C.link(bpy.data.objects.new("shard", None))
C.parent_all(root, [outer, band] + studs + gems)
cam = C.camera((0, -6.2, 1.2), (0, 0, 0.15), lens=80)
A.dof(cam, 6.2, 5.6)
for f in A.frames_wanted(FRAMES):
    ph = f / FRAMES
    root.rotation_euler = (0, 0, math.radians(60.0 * ph))
    neb.node_tree.nodes["spin"].outputs[0].default_value = 2 * math.pi * ph
    core_e.inputs["Strength"].default_value = 25.0 * (1 + 0.25 * math.sin(2 * math.pi * ph * 2))
    C.render_to(os.path.join(OUT, "f%02d.png" % f))
    print("soulshard frame", f, flush=True)
