"""Shared helpers for the arcane effect pack (tools/fx/*_arcane_blend.py): Cycles on the GPU,
a black stage for light effects, EXR-to-numpy frames, and the materials the pack shares
(emission with a strength knob, dispersive glass, glowing volumes).

Run the generators with Blender itself (the scripts read their arguments after "--"):

    blender -b -t 2 --python tools/fx/summon_arcane_blend.py -- OUTDIR [frames] [res] [samples]

or as plain Python with the bpy module installed. Light effects (drawn with ADD in the game) are
saved as float16 .npy frames of linear light; solid objects (BLEND) as RGBA PNGs like the crown.
The existing common_blend.py is used, never changed, so the older sheets render as before.
"""
import math
import os
import sys

import bpy  # noqa: I001 (bpy first: it provides bmesh and mathutils)
import bmesh  # noqa: F401
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common_blend as C  # noqa: E402,F401

# the author's colours (linear-ish values for shaders)
VIOLET = (0.53, 0.25, 0.85)
BRIGHT = (0.80, 0.49, 0.96)
MAGENTA = (0.89, 0.40, 0.99)
GOLD = (0.98, 0.77, 0.24)
TEAL = (0.20, 0.88, 0.80)
FEL = (0.45, 1.0, 0.18)
HOT = (1.0, 0.86, 1.0)


def argv():
    """Arguments after '--' (blender -b --python x.py -- ...), else after the script name."""
    a = sys.argv
    return a[a.index("--") + 1:] if "--" in a else a[1:]


def args(default_out, frames, res, samples):
    a = argv()
    out = a[0] if len(a) > 0 else default_out
    f = int(a[1]) if len(a) > 1 else frames
    r = int(a[2]) if len(a) > 2 else res
    s = int(a[3]) if len(a) > 3 else samples
    only = a[4].split(",") if len(a) > 4 and a[4] else None
    os.makedirs(out, exist_ok=True)
    return out, f, r, s, only


def use_gpu():
    """Cycles on the first GPU kind that has a device (OptiX, CUDA, HIP, oneAPI, Metal); else CPU."""
    sc = bpy.context.scene
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                prefs.compute_device_type = kind
            except Exception:
                continue
            prefs.get_devices()
            gpus = [d for d in prefs.devices if d.type == kind]
            if gpus:
                for d in prefs.devices:
                    d.use = d.type == kind
                sc.cycles.device = "GPU"
                print("cycles device:", kind, [d.name for d in gpus], flush=True)
                return kind
    except Exception as e:  # no cycles prefs (bpy module without GPU support)
        print("gpu setup failed:", e, flush=True)
    sc.cycles.device = "CPU"
    print("cycles device: CPU", flush=True)
    return "CPU"


def stage(res_x, res_y, samples, light=True):
    """A clean scene. light=True: black world, opaque film (the frame is pure light).
    light=False: transparent film for solid objects."""
    sc = C.reset_scene(max(res_x, res_y), samples)
    sc.render.resolution_x = res_x
    sc.render.resolution_y = res_y
    use_gpu()
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.005
    sc.cycles.max_bounces = 12
    sc.cycles.transmission_bounces = 12
    sc.cycles.volume_bounces = 2
    sc.cycles.caustics_refractive = True
    sc.cycles.caustics_reflective = True
    sc.cycles.blur_glossy = 0.5
    try:
        sc.cycles.volume_step_rate = 1.0
    except Exception:
        pass
    sc.render.film_transparent = not light
    if light:
        world = bpy.data.worlds.new("black")
        world.use_nodes = True
        world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
        sc.world = world
        sc.render.image_settings.file_format = "OPEN_EXR"
        sc.render.image_settings.color_mode = "RGB"
        sc.render.image_settings.color_depth = "16"
    return sc


def save_light(path_npy):
    """Render the frame and keep its linear light as float16 (h, w, 3), top row first."""
    sc = bpy.context.scene
    exr = path_npy[:-4] + ".exr"
    sc.render.filepath = exr
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(exr)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    arr = px.reshape(h, w, 4)[::-1, :, :3]
    np.save(path_npy, arr.astype(np.float16))
    try:
        os.replace(exr, exr + ".done")  # keep the EXR out of the way (no deletes); the npy is what counts
    except OSError:
        pass


def nodes_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    return m, nt, out


def emit(name, color, strength=1.0):
    """Pure light. Returns (material, emission node); change node.inputs[1] per frame."""
    m, nt, out = nodes_mat(name)
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (*color, 1)
    e.inputs["Strength"].default_value = strength
    nt.links.new(e.outputs[0], out.inputs["Surface"])
    return m, e


def glass(name, color=(1, 1, 1), ior=1.55, rough=0.0, dispersion=0.35, thin_film=0.0):
    """Clear PBR glass with real refraction and dispersion (Principled, transmission 1)."""
    m = C.principled(name, color, rough=rough, transmission=1.0, ior=ior, coat=0.0, spec=0.6)
    b = m.node_tree.nodes.get("Principled BSDF")
    for k, v in (("Dispersion", dispersion), ("Thin Film Thickness", thin_film), ("Thin Film IOR", 1.4)):
        if k in b.inputs:
            b.inputs[k].default_value = v
    return m


def crystal_mat(name, color, ior=1.7, dispersion=0.6, sss=0.15, glow=0.0):
    """A gem: glass with dispersion, a faint subsurface body and an optional inner glow."""
    m = C.principled(name, color, rough=0.0, transmission=1.0, ior=ior, coat=0.4, spec=1.0,
                     emission=color if glow else None, estrength=glow)
    b = m.node_tree.nodes.get("Principled BSDF")
    for k, v in (("Dispersion", dispersion), ("Subsurface Weight", sss), ("Subsurface Scale", 0.05)):
        if k in b.inputs:
            b.inputs[k].default_value = v
    if "Subsurface Radius" in b.inputs:
        b.inputs["Subsurface Radius"].default_value = (color[0] + 0.2, color[1] + 0.2, color[2] + 0.2)
    return m


def fog(name, density=0.05, color=(0.6, 0.5, 1.0), anisotropy=0.3):
    """Thin scattering haze: catches the light of emissive things as soft volumetric beams."""
    m, nt, out = nodes_mat(name)
    v = nt.nodes.new("ShaderNodeVolumePrincipled")
    v.inputs["Density"].default_value = density
    v.inputs["Color"].default_value = (*color, 1)
    v.inputs["Anisotropy"].default_value = anisotropy
    nt.links.new(v.outputs[0], out.inputs["Volume"])
    return m, v


def box(name, mat, size, loc=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    o = C.mesh_object(name, bm, mat, smooth=False)
    o.scale = size
    o.location = loc
    return o


def strip_mesh(name, mat, pts, widths, normal=(0, 0, 1), fades=None):
    """A flat ribbon through 3D points, width per point, facing 'normal'; a 'fade' colour
    attribute (0..1 per point) the material can read for trails."""
    bm = bmesh.new()
    n = Vector(normal)
    left, right = [], []
    for i, p in enumerate(pts):
        a = Vector(pts[max(0, i - 1)])
        b = Vector(pts[min(len(pts) - 1, i + 1)])
        t = (b - a).normalized() if (b - a).length > 1e-9 else Vector((1, 0, 0))
        side = t.cross(n)
        if side.length < 1e-6:
            side = Vector((0, 1, 0))
        side.normalize()
        w = widths[i] / 2
        left.append(bm.verts.new(Vector(p) + side * w))
        right.append(bm.verts.new(Vector(p) - side * w))
    for i in range(len(pts) - 1):
        bm.faces.new((left[i], right[i], right[i + 1], left[i + 1]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if fades is not None:
        attr = me.color_attributes.new("fade", "FLOAT_COLOR", "POINT")
        for i, f in enumerate(fades):
            attr.data[2 * i].color = (f, f, f, 1)
            attr.data[2 * i + 1].color = (f, f, f, 1)
    o = C.link(bpy.data.objects.new(name, me))
    o.data.materials.append(mat)
    return o


def tube_mesh(name, mat, pts, radii, seg=8, fades=None):
    """A round tube through points with a radius per point (tapers), and the 'fade' attribute."""
    bm = bmesh.new()
    rings = []
    prev_side = None
    for i, p in enumerate(pts):
        a = Vector(pts[max(0, i - 1)])
        b = Vector(pts[min(len(pts) - 1, i + 1)])
        t = (b - a)
        t = t.normalized() if t.length > 1e-9 else Vector((1, 0, 0))
        ref = prev_side if prev_side is not None else (Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0)))
        s1 = (ref - t * ref.dot(t))
        if s1.length < 1e-6:
            s1 = t.orthogonal()
        s1.normalize()
        prev_side = s1
        s2 = t.cross(s1)
        ring = []
        for k in range(seg):
            ang = 2 * math.pi * k / seg
            ring.append(bm.verts.new(Vector(p) + (s1 * math.cos(ang) + s2 * math.sin(ang)) * radii[i]))
        rings.append(ring)
    for i in range(len(pts) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    if fades is not None:
        attr = me.color_attributes.new("fade", "FLOAT_COLOR", "POINT")
        for i, f in enumerate(fades):
            for k in range(seg):
                attr.data[i * seg + k].color = (f, f, f, 1)
    o = C.link(bpy.data.objects.new(name, me))
    o.data.materials.append(mat)
    return o


def fade_emit(name, color, strength=1.0, power=1.6):
    """Emission scaled by the mesh's 'fade' attribute (trails that die away)."""
    m, nt, out = nodes_mat(name)
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = "fade"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = power
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = strength
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (*color, 1)
    nt.links.new(at.outputs["Color"], sep.inputs[0])
    nt.links.new(sep.outputs[0], pw.inputs[0])
    nt.links.new(pw.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], e.inputs["Strength"])
    nt.links.new(e.outputs[0], out.inputs["Surface"])
    return m, mul


def clear_objects(prefix):
    for o in list(bpy.data.objects):
        if o.name.startswith(prefix):
            bpy.data.objects.remove(o, do_unlink=True)


def dof(cam_obj, focus, fstop=2.8):
    cam_obj.data.dof.use_dof = True
    cam_obj.data.dof.focus_distance = focus
    cam_obj.data.dof.aperture_fstop = fstop


class G:
    """Tiny shader-graph builder: G(nt).math("ADD", a, b) with sockets or numbers."""

    def __init__(self, nt):
        self.nt = nt

    def _in(self, sock, v):
        if isinstance(v, (int, float)):
            sock.default_value = v
        else:
            self.nt.links.new(v, sock)

    def math(self, op, a, b=None, clamp=False):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        self._in(n.inputs[0], a)
        if b is not None:
            self._in(n.inputs[1], b)
        return n.outputs[0]

    def value(self, name, v=0.0):
        n = self.nt.nodes.new("ShaderNodeValue")
        n.name = name
        n.label = name
        n.outputs[0].default_value = v
        return n

    def obj_xyz(self):
        tc = self.nt.nodes.new("ShaderNodeTexCoord")
        sep = self.nt.nodes.new("ShaderNodeSeparateXYZ")
        self.nt.links.new(tc.outputs["Object"], sep.inputs[0])
        return sep.outputs[0], sep.outputs[1], sep.outputs[2], tc


def frames_wanted(n):
    """ARCANE_FRAMES="0,12" renders only those frames (quick look tests); default all."""
    s = os.environ.get("ARCANE_FRAMES", "").strip()
    if not s:
        return list(range(n))
    return [int(x) for x in s.split(",") if x.strip() != "" and int(x) < n]


def smooth01(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)
