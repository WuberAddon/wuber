"""Wuber Arcane Tether (Item 4 / R2 4-Variant): 3D lightning-and-ribbon beams in Blender Cycles.

Renders 4 distinct additive (ADD) tether moods x 3 sub-pixel-aligned pieces (12 PNGs total):
- Moods:
    1. arcane : Wuber royal violet/orchid/teal braided silk ribbons + molten-gold helix + white-hot core
    2. gold   : Calm flowing liquid burnished-gold & warm champagne-ivory silk ribbons + soft stardust
    3. storm  : Violent jagged branching white-hot/electric-cyan & deep-violet plasma lightning bolts
    4. pulse  : Braided violet-teal carrier with a blazing travelling golden-white pulse orb & twin shock-rings
- Outputs per mood `<m>` into `<OUTDIR>`:
    - `<m>_strip.png` (4*RES x RES, default 512x128): strictly horizontally periodic (period L=8.0)
    - `<m>_start.png` (RES x RES,   default 128x128): driver anchor sigil emitting rightward
    - `<m>_end.png`   (RES x RES,   default 128x128): rider receiver/impact catching leftward

Mathematical continuity (exact shared vertical ortho height H=2.0):
- Strip views x in [-4.0, +4.0], y in [-1.0, +1.0] (4:1 aspect, exact period L=8.0, built over 3 full periods).
- Start cap views x in [-1.0, +1.0], y in [-1.0, +1.0]; right edge x=+1.0 matches strip(xs=-4.0) identically
  (xs = x - 5.0) with full C1 slope continuity across every shared beam layer.
- End cap views x in [-1.0, +1.0], y in [-1.0, +1.0]; left edge x=-1.0 matches strip(xs=+4.0) identically
  (xs = x + 5.0) with full C1 slope continuity across every shared beam layer.

Usage:
    blender --background --factory-startup --python tools/fx/arcane_tether_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]
"""
import math
import os
import random
import sys
import time

import bpy  # noqa: I001 (bpy first: provides bmesh and mathutils)
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common as A  # noqa: E402

PERIOD_L = 8.0
CAM_H = 2.0
MOODS = ("arcane", "gold", "storm", "pulse")
KINDS = ("strip", "start", "end")
ALL_JOBS = [(m, k) for m in MOODS for k in KINDS]


# ---------------------------------------------------------------------------
# CLI parsing
# ---------------------------------------------------------------------------
def parse_args():
    argv = A.script_args()
    pos = []
    only = None
    i = 0
    while i < len(argv):
        if argv[i] == "--only-frame" and i + 1 < len(argv):
            only = argv[i + 1]
            i += 2
        elif argv[i].startswith("--only-frame="):
            only = argv[i].split("=", 1)[1]
            i += 1
        else:
            pos.append(argv[i])
            i += 1
    out_dir = pos[0] if len(pos) > 0 else "out_arcane_tether"
    res = int(pos[1]) if len(pos) > 1 else 128
    samples = int(pos[2]) if len(pos) > 2 else 160

    if only is None or only.lower() == "all":
        jobs = list(ALL_JOBS)
    else:
        wanted = [s.strip().lower() for s in only.split(",") if s.strip()]
        jobs = []
        for w in wanted:
            if w in MOODS:
                for k in KINDS:
                    if (w, k) not in jobs:
                        jobs.append((w, k))
            elif w in KINDS:
                for m in MOODS:
                    if (m, w) not in jobs:
                        jobs.append((m, w))
            else:
                norm = w.replace(":", "_")
                for m, k in ALL_JOBS:
                    if norm == "%s_%s" % (m, k) and (m, k) not in jobs:
                        jobs.append((m, k))
    return out_dir, res, samples, jobs


# ---------------------------------------------------------------------------
# Math & Procedural Shader Helpers
# ---------------------------------------------------------------------------
def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def ribbon_shader(name, core_col, edge_col, strength=1.55, power=1.85, shimmer_cycles=4.0):
    """Silky glowing 3D ribbon shader: saturated color spine fading smoothly to transparent edges."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    uv = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(uv.outputs["UV"], sep.inputs[0])

    mul2 = nt.nodes.new("ShaderNodeMath")
    mul2.operation = "MULTIPLY"
    mul2.inputs[1].default_value = 2.0
    nt.links.new(sep.outputs["Y"], mul2.inputs[0])

    sub1 = nt.nodes.new("ShaderNodeMath")
    sub1.operation = "SUBTRACT"
    sub1.inputs[1].default_value = 1.0
    nt.links.new(mul2.outputs["Value"], sub1.inputs[0])

    absv = nt.nodes.new("ShaderNodeMath")
    absv.operation = "ABSOLUTE"
    nt.links.new(sub1.outputs["Value"], absv.inputs[0])

    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(absv.outputs["Value"], inv.inputs[1])

    prof = nt.nodes.new("ShaderNodeMath")
    prof.operation = "POWER"
    prof.inputs[1].default_value = power
    nt.links.new(inv.outputs["Value"], prof.inputs[0])

    # Strictly integer-cycle periodic wave shimmer along U
    mul_u = nt.nodes.new("ShaderNodeMath")
    mul_u.operation = "MULTIPLY"
    mul_u.inputs[1].default_value = 2.0 * math.pi * shimmer_cycles
    nt.links.new(sep.outputs["X"], mul_u.inputs[0])

    wave = nt.nodes.new("ShaderNodeMath")
    wave.operation = "SINE"
    nt.links.new(mul_u.outputs["Value"], wave.inputs[0])

    shimmer = nt.nodes.new("ShaderNodeMapRange")
    shimmer.inputs["From Min"].default_value = -1.0
    shimmer.inputs["From Max"].default_value = 1.0
    shimmer.inputs["To Min"].default_value = 0.80
    shimmer.inputs["To Max"].default_value = 1.20
    nt.links.new(wave.outputs["Value"], shimmer.inputs["Value"])

    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (*edge_col, 1.0)
    mix_c.inputs[7].default_value = (*core_col, 1.0)
    nt.links.new(prof.outputs["Value"], mix_c.inputs[0])

    str_mul = nt.nodes.new("ShaderNodeMath")
    str_mul.operation = "MULTIPLY"
    str_mul.inputs[1].default_value = strength
    nt.links.new(shimmer.outputs["Result"], str_mul.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(mix_c.outputs[2], em.inputs["Color"])
    nt.links.new(str_mul.outputs["Value"], em.inputs["Strength"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(prof.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m


def radial_glow_disc_shader(name, inner_col, outer_col, strength=1.15, power=2.4):
    """Soft circular radial glow disc in Object coordinates (r in [0, 1] -> 0 at rim)."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = "LENGTH"
    nt.links.new(tc.outputs["Object"], vlen.inputs[0])

    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.clamp = True
    mr.inputs["From Min"].default_value = 0.0
    mr.inputs["From Max"].default_value = 1.0
    mr.inputs["To Min"].default_value = 1.0
    mr.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], mr.inputs["Value"])

    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = power
    nt.links.new(mr.outputs["Result"], pw.inputs[0])

    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (*outer_col, 1.0)
    mix_c.inputs[7].default_value = (*inner_col, 1.0)
    nt.links.new(pw.outputs["Value"], mix_c.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = strength
    nt.links.new(mix_c.outputs[2], em.inputs["Color"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(pw.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m


# ---------------------------------------------------------------------------
# 3D Geometry Primitives
# ---------------------------------------------------------------------------
def add_glow_disc(name, mat, rx, ry=None, loc=(0, 0, 0), segs=48):
    if ry is None:
        ry = rx
    bm = bmesh.new()
    center = bm.verts.new((0.0, 0.0, 0.0))
    ring = [
        bm.verts.new((math.cos(2.0 * math.pi * i / segs), math.sin(2.0 * math.pi * i / segs), 0.0))
        for i in range(segs)
    ]
    for i in range(segs):
        bm.faces.new((center, ring[i], ring[(i + 1) % segs]))
    o = A.mesh_object(name, bm, mat, smooth=True)
    o.location = loc
    o.scale = (rx, ry, 1.0)
    return o


def add_star_flare(name, mat, center, rays, r_long, r_short, base_w=0.050, z=0.05, rot0=0.0):
    """Crisp sculpted 3D faceted multi-point star flare."""
    bm = bmesh.new()
    cx, cy = center
    v_front = bm.verts.new((cx, cy, z + 0.025))
    v_back = bm.verts.new((cx, cy, z - 0.025))
    pts = []
    n = rays * 2
    for i in range(n):
        a = rot0 + 2.0 * math.pi * i / n
        if i % 2 == 0:
            r = r_long if (i // 2) % 2 == 0 else r_short
        else:
            r = base_w
        pts.append(bm.verts.new((cx + r * math.cos(a), cy + r * math.sin(a), z)))
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((v_front, pts[i], pts[ni]))
        bm.faces.new((v_back, pts[ni], pts[i]))
    return A.mesh_object(name, bm, mat, smooth=False)


def add_star_spark_cloud(name, mat, items):
    """Merge crisp 4-point twinkling star sparkles [(x,y,z,r), ...] into one mesh."""
    bm = bmesh.new()
    for x, y, z, r in items:
        if r <= 1e-5:
            continue
        w = r * 0.30
        vf = bm.verts.new((x, y, z + w))
        vb = bm.verts.new((x, y, z - w))
        ring = [
            bm.verts.new((x + r, y, z)),
            bm.verts.new((x + w, y + w, z)),
            bm.verts.new((x, y + r * 1.15, z)),
            bm.verts.new((x - w, y + w, z)),
            bm.verts.new((x - r, y, z)),
            bm.verts.new((x - w, y - w, z)),
            bm.verts.new((x, y - r * 1.15, z)),
            bm.verts.new((x + w, y - w, z)),
        ]
        for k in range(8):
            nk = (k + 1) % 8
            bm.faces.new((vf, ring[k], ring[nk]))
            bm.faces.new((vb, ring[nk], ring[k]))
    return A.mesh_object(name, bm, mat, smooth=False)


def add_flat_ribbon(name, mat, centerline, widths, twists, u_coords):
    """True 3D twisting silk ribbon mesh with UV (u along length, v across width)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n = len(centerline)
    rows = []
    for i in range(n):
        p = Vector(centerline[i])
        if i == 0:
            tan = (Vector(centerline[1]) - p).normalized()
        elif i == n - 1:
            tan = (p - Vector(centerline[-2])).normalized()
        else:
            tan = (Vector(centerline[i + 1]) - Vector(centerline[i - 1])).normalized()
        ref = Vector((0.0, 0.0, 1.0))
        if abs(tan.dot(ref)) > 0.95:
            ref = Vector((0.0, 1.0, 0.0))
        side = tan.cross(ref).normalized()
        up = side.cross(tan).normalized()
        tw = twists[i]
        ct, st = math.cos(tw), math.sin(tw) * 0.56
        w_dir = (side * ct + up * st).normalized()
        hw = widths[i] * 0.5
        v0 = bm.verts.new(p - w_dir * hw)
        v1 = bm.verts.new(p)
        v2 = bm.verts.new(p + w_dir * hw)
        rows.append((v0, v1, v2, u_coords[i]))

    for i in range(n - 1):
        a0, a1, a2, ua = rows[i]
        b0, b1, b2, ub = rows[i + 1]
        for (p0, p1, q1, q0, v0, v1) in (
            (a0, a1, b1, b0, 0.0, 0.5),
            (a1, a2, b2, b1, 0.5, 1.0),
        ):
            f = bm.faces.new((p0, p1, q1, q0))
            uvs = ((ua, v0), (ua, v1), (ub, v1), (ub, v0))
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv
    return A.mesh_object(name, bm, mat, smooth=True)


def setup_ortho_camera():
    """Exact shared orthographic camera: height is ALWAYS CAM_H=2.0 world units."""
    cam = bpy.data.cameras.new("tether_cam")
    cam.type = "ORTHO"
    cam.sensor_fit = "VERTICAL"
    cam.ortho_scale = CAM_H
    cam.clip_start = 0.05
    cam.clip_end = 50.0
    o = A.link(bpy.data.objects.new("tether_cam", cam))
    o.location = (0.0, 0.0, 8.0)
    o.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.scene.camera = o
    return o


# ---------------------------------------------------------------------------
# Strictly C1-Periodic Waveform Tables (Period L = 8.0)
# ---------------------------------------------------------------------------
def _make_smooth_periodic(n_knots, amp, seed, quiet_seam=True):
    """Smooth C1-periodic displacement table (Hermite-interpolated, zero seam kink!)."""
    rng = random.Random(seed)
    macro = [rng.uniform(-1.0, 1.0) for _ in range(n_knots // 4)]
    fine = [rng.uniform(-1.0, 1.0) for _ in range(n_knots)]
    vals = []
    for i in range(n_knots):
        mf = (i / float(n_knots)) * len(macro)
        m0 = int(math.floor(mf)) % len(macro)
        m1 = (m0 + 1) % len(macro)
        t = mf - math.floor(mf)
        st = t * t * (3.0 - 2.0 * t)
        v_m = macro[m0] * (1.0 - st) + macro[m1] * st
        v_f = 0.55 * fine[i] + 0.225 * fine[(i - 1) % n_knots] + 0.225 * fine[(i + 1) % n_knots]
        vals.append(amp * (0.65 * v_m + 0.45 * v_f))
    mean = sum(vals) / len(vals)
    vals = [v - mean for v in vals]
    if quiet_seam:
        # Smooth bell attenuation right at u=0 (x=+-4.0) so seam value & slope are calm and C1!
        for i in range(n_knots):
            d = min(i, n_knots - i) / float(n_knots)
            w = smoothstep(0.015, 0.08, d)
            vals[i] *= w
    return vals


def _sample_c1_periodic(table, frac):
    """Catmull-Rom C1 cubic periodic lookup on `table`."""
    n = len(table)
    t = (frac % 1.0) * n
    i1 = int(math.floor(t)) % n
    f = t - math.floor(t)
    p0 = table[(i1 - 1) % n]
    p1 = table[i1]
    p2 = table[(i1 + 1) % n]
    p3 = table[(i1 + 2) % n]
    f2 = f * f
    f3 = f2 * f
    return 0.5 * (
        (2.0 * p1)
        + (-p0 + p2) * f
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3
    )


def _sample_sharp_periodic(table, frac):
    """Crisp jagged linear periodic lookup (calm at seam u=0 -> C1 across boundary!)."""
    n = len(table)
    t = (frac % 1.0) * n
    i0 = int(math.floor(t)) % n
    i1 = (i0 + 1) % n
    f = t - math.floor(t)
    return table[i0] * (1.0 - f) + table[i1] * f


_ARC_B1_Y = _make_smooth_periodic(96, 0.105, seed=401)
_ARC_B1_Z = _make_smooth_periodic(96, 0.045, seed=402)
_ARC_B2_Y = _make_smooth_periodic(96, 0.135, seed=409)
_ARC_B2_Z = _make_smooth_periodic(96, 0.060, seed=410)
_ARC_B3_Y = _make_smooth_periodic(80, 0.120, seed=417)
_ARC_B3_Z = _make_smooth_periodic(80, 0.050, seed=418)

_STM_B1_Y = _make_smooth_periodic(128, 0.275, seed=601)
_STM_B1_Z = _make_smooth_periodic(128, 0.065, seed=602)
_STM_B2_Y = _make_smooth_periodic(144, 0.345, seed=611)
_STM_B2_Z = _make_smooth_periodic(144, 0.090, seed=612)
_STM_B3_Y = _make_smooth_periodic(112, 0.310, seed=621)
_STM_B3_Z = _make_smooth_periodic(112, 0.080, seed=622)


def make_materials():
    """Saturated, non-clipping Wuber ADD palette covering all 4 tether moods."""
    return {
        # Shared incandescent cores
        "hot_white": A.emissive_material(
            "hot_white", (1.0, 0.96, 1.0), strength=4.2,
            rim_color=(0.86, 0.30, 1.0), rim_strength=1.8,
        ),
        "hot_cyan": A.emissive_material(
            "hot_cyan", (0.88, 1.0, 1.0), strength=4.5,
            rim_color=(0.06, 0.88, 1.0), rim_strength=2.0,
        ),
        "hot_ivory": A.emissive_material(
            "hot_ivory", (1.0, 0.96, 0.78), strength=3.2,
            rim_color=(1.0, 0.72, 0.14), rim_strength=1.5,
        ),
        # Arcane mood
        "core_jacket": A.emissive_material(
            "core_jacket", (0.76, 0.12, 1.0), strength=1.25,
            rim_color=(0.34, 0.03, 0.88), rim_strength=0.45,
            falloff_power=2.0, alpha_fade=True,
        ),
        "plasma_sheath": A.emissive_material(
            "plasma_sheath", (0.42, 0.04, 0.94), strength=0.68,
            rim_color=(0.18, 0.01, 0.58), rim_strength=0.14,
            falloff_power=2.6, alpha_fade=True,
        ),
        "teal_bolt": A.emissive_material(
            "teal_bolt", (0.10, 1.0, 0.92), strength=1.60,
            rim_color=(0.01, 0.70, 0.80), rim_strength=0.95,
        ),
        "gold_bolt": A.emissive_material(
            "gold_bolt", (1.0, 0.66, 0.05), strength=1.55,
            rim_color=(0.92, 0.36, 0.01), rim_strength=0.90,
        ),
        "ribbon_orchid": ribbon_shader(
            "ribbon_orchid", (0.98, 0.22, 1.0), (0.48, 0.04, 0.96), strength=1.50, power=1.80,
        ),
        "ribbon_teal": ribbon_shader(
            "ribbon_teal", (0.06, 0.98, 0.90), (0.01, 0.56, 0.78), strength=1.40, power=1.80,
        ),
        "gold_thread": A.emissive_material(
            "gold_thread", (1.0, 0.68, 0.06), strength=1.50,
            rim_color=(0.94, 0.42, 0.02), rim_strength=0.85,
        ),
        # Calm Gold Ribbon mood
        "gold_sheath": A.emissive_material(
            "gold_sheath", (0.86, 0.42, 0.02), strength=0.38,
            rim_color=(0.56, 0.18, 0.01), rim_strength=0.08,
            falloff_power=2.7, alpha_fade=True,
        ),
        "ribbon_gold_wide": ribbon_shader(
            "ribbon_gold_wide", (1.0, 0.72, 0.10), (0.86, 0.32, 0.01),
            strength=1.45, power=1.75, shimmer_cycles=2.0,
        ),
        "ribbon_ivory_silk": ribbon_shader(
            "ribbon_ivory_silk", (1.0, 0.96, 0.76), (1.0, 0.62, 0.08),
            strength=1.55, power=2.05, shimmer_cycles=2.0,
        ),
        "ribbon_amber_fine": ribbon_shader(
            "ribbon_amber_fine", (1.0, 0.50, 0.06), (0.80, 0.20, 0.01),
            strength=1.35, power=1.80, shimmer_cycles=3.0,
        ),
        # Violent Storm mood (stark deep-violet aura so jagged lightning bolts pop violently!)
        "storm_sheath": A.emissive_material(
            "storm_sheath", (0.28, 0.06, 0.96), strength=0.42,
            rim_color=(0.14, 0.01, 0.56), rim_strength=0.08,
            falloff_power=2.8, alpha_fade=True,
        ),
        "storm_cyan_jacket": A.emissive_material(
            "storm_cyan_jacket", (0.04, 0.80, 1.0), strength=1.25,
            rim_color=(0.18, 0.16, 0.96), rim_strength=0.35,
            falloff_power=2.2, alpha_fade=True,
        ),
        "storm_violet_bolt": A.emissive_material(
            "storm_violet_bolt", (0.86, 0.20, 1.0), strength=1.80,
            rim_color=(0.44, 0.04, 0.96), rim_strength=1.0,
        ),
        "storm_ice_bolt": A.emissive_material(
            "storm_ice_bolt", (0.45, 0.98, 1.0), strength=2.20,
            rim_color=(0.04, 0.66, 1.0), rim_strength=1.1,
        ),
        # Rings & Accents
        "ring_gold": A.emissive_material(
            "ring_gold", (1.0, 0.70, 0.08), strength=1.60,
            rim_color=(0.94, 0.38, 0.01), rim_strength=0.95,
        ),
        "ring_ivory": A.emissive_material(
            "ring_ivory", (1.0, 0.92, 0.62), strength=1.65,
            rim_color=(1.0, 0.64, 0.08), rim_strength=0.95,
        ),
        "ring_violet": A.emissive_material(
            "ring_violet", (0.88, 0.16, 1.0), strength=1.50,
            rim_color=(0.44, 0.04, 0.92), rim_strength=0.80,
        ),
        "ring_teal": A.emissive_material(
            "ring_teal", (0.04, 0.98, 0.88), strength=1.60,
            rim_color=(0.01, 0.58, 0.82), rim_strength=0.85,
        ),
        "ring_cyan": A.emissive_material(
            "ring_cyan", (0.28, 0.96, 1.0), strength=1.80,
            rim_color=(0.06, 0.44, 1.0), rim_strength=0.95,
        ),
        # Sparks & Glow discs
        "spark_gold": A.emissive_material("spark_gold", (1.0, 0.74, 0.10), strength=1.95),
        "spark_ivory": A.emissive_material("spark_ivory", (1.0, 0.94, 0.68), strength=2.10),
        "spark_orchid": A.emissive_material("spark_orchid", (0.94, 0.24, 1.0), strength=1.85),
        "spark_teal": A.emissive_material("spark_teal", (0.06, 1.0, 0.92), strength=1.95),
        "spark_cyan": A.emissive_material("spark_cyan", (0.45, 0.98, 1.0), strength=2.25),
        "glow_violet": radial_glow_disc_shader(
            "glow_violet", (0.60, 0.08, 0.98), (0.18, 0.01, 0.55), strength=0.88, power=2.3,
        ),
        "glow_teal": radial_glow_disc_shader(
            "glow_teal", (0.04, 0.92, 0.86), (0.01, 0.26, 0.50), strength=0.98, power=2.2,
        ),
        "glow_cyan": radial_glow_disc_shader(
            "glow_cyan", (0.22, 0.90, 1.0), (0.08, 0.16, 0.72), strength=1.05, power=2.2,
        ),
        "glow_gold": radial_glow_disc_shader(
            "glow_gold", (1.0, 0.76, 0.14), (0.88, 0.34, 0.01), strength=1.18, power=2.4,
        ),
        "glow_pulse": radial_glow_disc_shader(
            "glow_pulse", (1.0, 0.92, 0.55), (0.95, 0.44, 0.04), strength=1.45, power=2.1,
        ),
    }


# ---------------------------------------------------------------------------
# MOOD 1: ARCANE (Signature Wuber Violet/Orchid/Teal + Gold Filigree)
# ---------------------------------------------------------------------------
def _arcane_spine(xs):
    u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
    return 0.045 * math.sin(2.0 * u) - 0.020 * math.sin(4.0 * u), 0.02 * math.sin(2.0 * u)


def _arcane_point(kind, xs):
    frac = ((xs + PERIOD_L * 0.5) / PERIOD_L) % 1.0
    u = 2.0 * math.pi * frac
    sy, sz = _arcane_spine(xs)
    if kind == "sheath":
        return sy, sz - 0.05
    if kind == "core":
        return (sy + _sample_c1_periodic(_ARC_B1_Y, frac) + 0.024 * math.sin(6.0 * u),
                sz + _sample_c1_periodic(_ARC_B1_Z, frac) + 0.025)
    if kind == "teal_bolt":
        return (sy + _sample_c1_periodic(_ARC_B2_Y, frac) + 0.135 * math.sin(4.0 * u + 0.3),
                sz + _sample_c1_periodic(_ARC_B2_Z, frac) + 0.065 * math.cos(4.0 * u + 0.3))
    if kind == "gold_bolt":
        return (sy + _sample_c1_periodic(_ARC_B3_Y, frac) - 0.110 * math.sin(6.0 * u + 0.8),
                sz + _sample_c1_periodic(_ARC_B3_Z, frac) - 0.055 * math.cos(6.0 * u + 0.8))
    if kind == "ribbon_orchid":
        ang = 4.0 * u + 0.25
        rad = 0.245 + 0.055 * math.sin(4.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.65
    if kind == "ribbon_teal":
        ang = 4.0 * u + math.pi + 0.25
        rad = 0.245 - 0.050 * math.sin(4.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.65
    if kind == "gold_thread":
        ang = -6.0 * u + 0.65
        rad = 0.315 + 0.045 * math.cos(4.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.60
    return sy, sz


def build_arcane_span(mats, x0, x1, xs_shift=0.0, env_fn=None, n_pts=480, prefix="arc"):
    if env_fn is None:
        env_fn = lambda x: 1.0
    xs_w = [x0 + (x1 - x0) * i / (n_pts - 1) for i in range(n_pts)]

    # Soft violet plasma sheath
    pts, rads = [], []
    for x in xs_w:
        e = env_fn(x)
        y, z = _arcane_point("sheath", x + xs_shift)
        pts.append((x, y * e, z * e))
        rads.append(0.26 * (0.28 + 0.72 * e))
    A.add_tube_curve(prefix + "_sheath", mats["plasma_sheath"], pts, radius=1.0, bevel_res=6, radii=rads)

    # White-hot core + orchid jacket
    c_pts, c_r, j_r = [], [], []
    for x in xs_w:
        e = env_fn(x)
        xs = x + xs_shift
        u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
        p = 1.0 + 0.20 * math.sin(8.0 * u) + 0.12 * math.cos(14.0 * u)
        y, z = _arcane_point("core", xs)
        c_pts.append((x, y * e, z * e))
        c_r.append(0.028 * p * (0.35 + 0.65 * e))
        j_r.append(0.078 * p * (0.35 + 0.65 * e))
    A.add_tube_curve(prefix + "_core", mats["hot_white"], c_pts, radius=1.0, bevel_res=4, radii=c_r)
    A.add_tube_curve(prefix + "_jacket", mats["core_jacket"], c_pts, radius=1.0, bevel_res=5, radii=j_r)

    # Teal & gold crackle bolts
    for bname, mk, r0, freq in (("teal_bolt", "teal_bolt", 0.019, 10.0),
                                ("gold_bolt", "gold_bolt", 0.016, 12.0)):
        bp, br = [], []
        for x in xs_w:
            e = env_fn(x)
            xs = x + xs_shift
            u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
            y, z = _arcane_point(bname, xs)
            bp.append((x, y * e, z * e))
            br.append(r0 * (0.85 + 0.25 * math.sin(freq * u)) * (0.25 + 0.75 * e))
        A.add_tube_curve(prefix + "_" + bname, mats[mk], bp, radius=1.0, bevel_res=3, radii=br)

    # Twin braided 3D silk ribbons
    for rname, mk, tw_f, tw_p, bw in (
        ("ribbon_orchid", "ribbon_orchid", 4.0, 0.2, 0.138),
        ("ribbon_teal", "ribbon_teal", -4.0, 1.7, 0.128),
    ):
        rp, rw, rtw, ru = [], [], [], []
        for x in xs_w:
            e = env_fn(x)
            xs = x + xs_shift
            frac = (xs + PERIOD_L * 0.5) / PERIOD_L
            u = 2.0 * math.pi * frac
            y, z = _arcane_point(rname, xs)
            rp.append((x, y * e, z * e))
            rw.append(bw * (0.84 + 0.22 * math.sin(4.0 * u + tw_p)) * (0.20 + 0.80 * e))
            rtw.append(tw_f * u + tw_p)
            ru.append(frac)
        add_flat_ribbon(prefix + "_" + rname, mats[mk], rp, rw, rtw, ru)

    # Molten-gold helical filigree thread
    gp, gr = [], []
    for x in xs_w:
        e = env_fn(x)
        y, z = _arcane_point("gold_thread", x + xs_shift)
        gp.append((x, y * e, z * e))
        gr.append(0.016 * (0.22 + 0.78 * e))
    A.add_tube_curve(prefix + "_gold_thread", mats["gold_thread"], gp, radius=1.0, bevel_res=3, radii=gr)


def add_mood_sparks(mats, seed, count, mat_keys, x_min, x_max, xs_shift=0.0, env_fn=None,
                    spine_fn=None, y_spread=(0.16, 0.48), r_range=(0.022, 0.044)):
    if env_fn is None:
        env_fn = lambda x: 1.0
    if spine_fn is None:
        spine_fn = lambda xs: (0.0, 0.0)
    rng = random.Random(seed)
    base = []
    for i in range(count):
        # Clear of exact seam xs = +-4.0 by 0.22 so C0/C1 wrap stays pristine
        bx = rng.uniform(-PERIOD_L * 0.5 + 0.22, PERIOD_L * 0.5 - 0.22)
        sy, sz = spine_fn(bx)
        sign = 1.0 if (i % 2 == 0) else -1.0
        by = max(-0.60, min(0.60, sy + sign * rng.uniform(*y_spread)))
        bz = sz + rng.uniform(-0.16, 0.20)
        rad = rng.uniform(*r_range)
        base.append((bx, by, bz, rad, i % len(mat_keys)))

    buckets = [[] for _ in mat_keys]
    for bx, by, bz, rad, kind in base:
        for k in (-2, -1, 0, 1, 2):
            x = (bx + k * PERIOD_L) - xs_shift
            if x_min <= x <= x_max:
                e = env_fn(x)
                if e > 0.15:
                    buckets[kind].append((x, by * e, bz * e, rad * (0.45 + 0.55 * e)))
    for idx, mk in enumerate(mat_keys):
        if buckets[idx]:
            add_star_spark_cloud("sp_%s_%d" % (mk, idx), mats[mk], buckets[idx])


def render_arcane(kind, out_path, res, samples):
    w = res * 4 if kind == "strip" else res
    sc, dev = A.reset_scene(res_x=w, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    if kind == "strip":
        build_arcane_span(mats, -PERIOD_L * 1.5, PERIOD_L * 1.5, xs_shift=0.0, n_pts=768, prefix="as")
        add_mood_sparks(mats, 7741, 76, ("spark_gold", "spark_orchid", "spark_teal"),
                        -PERIOD_L * 1.15, PERIOD_L * 1.15, spine_fn=_arcane_spine)
        # Periodic crackle arcs cleanly clear of seam xs = +-4.0
        rng = random.Random(9021)
        for idx in range(10):
            ax0 = -3.65 + idx * 0.72 + rng.uniform(-0.05, 0.05)
            span = min(rng.uniform(0.36, 0.52), 3.68 - ax0)
            if span < 0.20:
                continue
            side = 1.0 if idx % 2 == 0 else -1.0
            arch_h = side * rng.uniform(0.20, 0.32)
            for k in (-1, 0, 1):
                pts, rads = [], []
                for j in range(17):
                    t = j / 16.0
                    x = ax0 + k * PERIOD_L + t * span
                    cy, cz = _arcane_point("core", x)
                    bulge = math.sin(math.pi * t)
                    kink = 0.025 * math.sin(j * 1.9 + idx) if 1 <= j <= 15 else 0.0
                    pts.append((x, cy + arch_h * bulge + kink, cz + 0.04 * bulge))
                    rads.append(0.014 * (0.20 + 0.80 * bulge))
                mk = "teal_bolt" if idx % 2 == 0 else "gold_bolt"
                A.add_tube_curve("arc_crk_%d_%d" % (idx, k + 1), mats[mk], pts,
                                 radius=1.0, bevel_res=3, radii=rads)
    elif kind == "start":
        cx, cy = -0.20, 0.0
        env = lambda x: smoothstep(cx, 0.46, x)
        build_arcane_span(mats, cx, 3.6, xs_shift=-5.0, env_fn=env, n_pts=240, prefix="ast")
        add_mood_sparks(mats, 7741, 76, ("spark_gold", "spark_orchid", "spark_teal"),
                        cx + 0.12, 3.0, xs_shift=-5.0, env_fn=env, spine_fn=_arcane_spine)
        add_glow_disc("a_hv", mats["glow_violet"], 0.68, loc=(cx, cy, -0.18))
        add_glow_disc("a_hg", mats["glow_gold"], 0.38, loc=(cx, cy, -0.10))
        gate = math.radians(32.0)
        rg = A.add_arc_tube("a_rg", mats["ring_gold"], 0.48, 0.032, gate, 2.0 * math.pi - gate, z=0.02, segs=64)
        rg.location = (cx, cy, 0.0)
        rv = A.add_arc_tube("a_rv", mats["ring_violet"], 0.37, 0.020,
                            math.radians(24.0), 2.0 * math.pi - math.radians(24.0), z=0.01, segs=56)
        rv.location = (cx, cy, 0.0)
        A.add_torus("a_ri", mats["ring_gold"], 0.21, 0.018, loc=(cx, cy, 0.03), seg=48, rseg=8)
        for i in range(7):
            ang = math.radians(45.0 + i * 45.0)
            r1 = 0.58 if i in (1, 3, 5) else 0.54
            A.add_tube_curve("a_tk_%d" % i, mats["ring_gold"],
                             [(cx + 0.42 * math.cos(ang), cy + 0.42 * math.sin(ang), 0.03),
                              (cx + r1 * math.cos(ang), cy + r1 * math.sin(ang), 0.03)],
                             radius=0.018, taper_ends=True, bevel_res=3)
        for idx, deg in enumerate((76.0, 128.0, 180.0, 232.0, 284.0)):
            ang = math.radians(deg)
            A.add_rune_mesh("a_rn_%d" % idx, mats["ring_gold"], idx * 3 + 2,
                            center=(cx + 0.30 * math.cos(ang), cy + 0.30 * math.sin(ang), 0.05),
                            size=0.062, rot_z=ang - math.pi * 0.5, stroke_r=0.013)
        A.add_sphere("a_core", mats["hot_white"], 0.105, loc=(cx, cy, 0.08), segs=24)
        add_star_flare("a_fg", mats["ring_gold"], (cx, cy), 8, 0.40, 0.26, 0.052, z=0.065)
        add_star_flare("a_fw", mats["hot_white"], (cx, cy), 4, 0.23, 0.18, 0.038, z=0.10, rot0=math.pi / 4.0)
    else:  # end
        cx, cy = 0.20, 0.0
        env = lambda x: smoothstep(cx, -0.44, x)
        build_arcane_span(mats, -3.6, cx, xs_shift=5.0, env_fn=env, n_pts=240, prefix="aen")
        add_mood_sparks(mats, 7741, 76, ("spark_gold", "spark_orchid", "spark_teal"),
                        -3.0, cx - 0.10, xs_shift=5.0, env_fn=env, spine_fn=_arcane_spine)
        add_glow_disc("ae_ht", mats["glow_teal"], 0.68, loc=(cx, cy, -0.18))
        add_glow_disc("ae_hg", mats["glow_gold"], 0.36, loc=(cx, cy, -0.10))
        s1 = A.add_arc_tube("ae_s1", mats["ring_teal"], 0.49, 0.028,
                            -math.radians(108.0), math.radians(108.0), z=0.02, segs=56)
        s1.location = (cx - 0.04, cy, 0.0)
        s1.rotation_euler = (0.0, -0.35, 0.0)
        s2 = A.add_arc_tube("ae_s2", mats["ring_teal"], 0.57, 0.016,
                            -math.radians(68.0), math.radians(68.0), z=0.0, segs=40)
        s2.location = (cx - 0.01, cy, 0.0)
        A.add_torus("ae_rg", mats["ring_gold"], 0.28, 0.022,
                    loc=(cx, cy, 0.05), rot=(-0.22, 0.42, 0.0), seg=56, rseg=10)
        A.add_sphere("ae_core", mats["hot_white"], 0.115, loc=(cx, cy, 0.10), segs=24)
        add_star_flare("ae_ft", mats["ring_teal"], (cx, cy), 6, 0.54, 0.36, 0.060, z=0.065, rot0=math.pi / 6.0)
        add_star_flare("ae_fg", mats["ring_gold"], (cx, cy), 8, 0.40, 0.26, 0.048, z=0.085)
        add_star_flare("ae_fw", mats["hot_white"], (cx, cy), 4, 0.25, 0.19, 0.040, z=0.12)
        for idx, deg in enumerate((-122.0, -76.0, -32.0, 0.0, 32.0, 76.0, 122.0)):
            a0 = math.radians(deg)
            bend = 0.34 if deg > 0 else (-0.34 if deg < 0 else 0.0)
            pts, rads = [], []
            length = 0.46 if abs(deg) <= 80 else 0.36
            for j in range(15):
                t = j / 14.0
                a = a0 + bend * (t ** 1.35)
                rr = 0.08 + length * t
                pts.append((min(0.76, cx + rr * math.cos(a)), max(-0.68, min(0.68, cy + rr * math.sin(a))), 0.06))
                rads.append(0.020 * ((1.0 - t) ** 0.72) + 0.004)
            A.add_tube_curve("ae_sp_%d" % idx, mats["teal_bolt" if idx % 2 == 0 else "gold_bolt"],
                             pts, radius=1.0, bevel_res=3, radii=rads)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# MOOD 2: GOLD (Calm Liquid Burnished-Gold & Champagne-Ivory Silk Ribbon)
# ---------------------------------------------------------------------------
def _gold_spine(xs):
    u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
    return 0.055 * math.sin(u) + 0.025 * math.sin(2.0 * u), 0.02 * math.cos(u)


def _gold_point(kind, xs):
    u = 2.0 * math.pi * ((xs + PERIOD_L * 0.5) / PERIOD_L)
    sy, sz = _gold_spine(xs)
    if kind == "sheath":
        return sy, sz - 0.06
    if kind == "core":
        return sy + 0.042 * math.sin(2.0 * u + 0.4), sz + 0.02
    if kind == "ribbon_main":
        ang = 2.0 * u + 0.3
        rad = 0.195 + 0.045 * math.sin(2.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.55
    if kind == "ribbon_ivory":
        ang = 2.0 * u + math.pi + 0.3
        rad = 0.175 - 0.035 * math.sin(2.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.55
    if kind == "ribbon_amber":
        ang = -3.0 * u + 1.1
        rad = 0.265 + 0.035 * math.cos(2.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.50
    return sy, sz


def build_gold_span(mats, x0, x1, xs_shift=0.0, env_fn=None, n_pts=480, prefix="gld"):
    if env_fn is None:
        env_fn = lambda x: 1.0
    xs_w = [x0 + (x1 - x0) * i / (n_pts - 1) for i in range(n_pts)]

    # Soft warm honey-gold atmospheric sheath
    pts, rads = [], []
    for x in xs_w:
        e = env_fn(x)
        y, z = _gold_point("sheath", x + xs_shift)
        pts.append((x, y * e, z * e))
        rads.append(0.28 * (0.30 + 0.70 * e))
    A.add_tube_curve(prefix + "_sheath", mats["gold_sheath"], pts, radius=1.0, bevel_res=6, radii=rads)

    # Smooth serene liquid champagne-ivory central light ribbon core
    cp, cr = [], []
    for x in xs_w:
        e = env_fn(x)
        xs = x + xs_shift
        u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
        y, z = _gold_point("core", xs)
        cp.append((x, y * e, z * e))
        cr.append(0.034 * (0.90 + 0.18 * math.sin(2.0 * u)) * (0.35 + 0.65 * e))
    A.add_tube_curve(prefix + "_core", mats["hot_ivory"], cp, radius=1.0, bevel_res=5, radii=cr)

    # Three serene flowing 3D silk ribbons (burnished gold, warm ivory, fine amber)
    for rname, mk, tw_f, tw_p, bw in (
        ("ribbon_main", "ribbon_gold_wide", 2.0, 0.2, 0.185),
        ("ribbon_ivory", "ribbon_ivory_silk", -2.0, 1.4, 0.135),
        ("ribbon_amber", "ribbon_amber_fine", 3.0, 0.7, 0.082),
    ):
        rp, rw, rtw, ru = [], [], [], []
        for x in xs_w:
            e = env_fn(x)
            xs = x + xs_shift
            frac = (xs + PERIOD_L * 0.5) / PERIOD_L
            u = 2.0 * math.pi * frac
            y, z = _gold_point(rname, xs)
            rp.append((x, y * e, z * e))
            rw.append(bw * (0.86 + 0.18 * math.sin(2.0 * u + tw_p)) * (0.22 + 0.78 * e))
            rtw.append(tw_f * u + tw_p)
            ru.append(frac)
        add_flat_ribbon(prefix + "_" + rname, mats[mk], rp, rw, rtw, ru)


def render_gold(kind, out_path, res, samples):
    w = res * 4 if kind == "strip" else res
    sc, dev = A.reset_scene(res_x=w, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    if kind == "strip":
        build_gold_span(mats, -PERIOD_L * 1.5, PERIOD_L * 1.5, xs_shift=0.0, n_pts=768, prefix="gs")
        add_mood_sparks(mats, 8821, 64, ("spark_gold", "spark_ivory"),
                        -PERIOD_L * 1.15, PERIOD_L * 1.15, spine_fn=_gold_spine,
                        y_spread=(0.14, 0.44), r_range=(0.018, 0.042))
    elif kind == "start":
        cx, cy = -0.20, 0.0
        env = lambda x: smoothstep(cx, 0.48, x)
        build_gold_span(mats, cx, 3.6, xs_shift=-5.0, env_fn=env, n_pts=240, prefix="gst")
        add_mood_sparks(mats, 8821, 64, ("spark_gold", "spark_ivory"),
                        cx + 0.14, 3.0, xs_shift=-5.0, env_fn=env, spine_fn=_gold_spine,
                        y_spread=(0.14, 0.44), r_range=(0.018, 0.042))
        # Warm Sun-Sigil start anchor
        add_glow_disc("g_h1", mats["glow_gold"], 0.68, loc=(cx, cy, -0.18))
        add_glow_disc("g_h2", mats["glow_pulse"], 0.36, loc=(cx, cy, -0.10))
        A.add_torus("g_ring_out", mats["ring_gold"], 0.46, 0.026, loc=(cx, cy, 0.02), seg=64, rseg=10)
        A.add_torus("g_ring_in", mats["ring_ivory"], 0.28, 0.018, loc=(cx, cy, 0.04), seg=56, rseg=10)
        # 8 graceful sculpted solar petals / sun-rays
        add_star_flare("g_sun_gold", mats["ring_gold"], (cx, cy), 8, 0.56, 0.42, 0.058, z=0.03)
        add_star_flare("g_sun_ivory", mats["ring_ivory"], (cx, cy), 8, 0.36, 0.24, 0.042, z=0.07, rot0=math.pi / 8.0)
        A.add_sphere("g_core", mats["hot_ivory"], 0.135, loc=(cx, cy, 0.10), segs=24)
        # Pair of liquid-gold silk petals embracing the rightward stream
        for sgn in (-1.0, 1.0):
            pts, rads = [], []
            for j in range(18):
                t = j / 17.0
                ang = sgn * math.radians(96.0 * (1.0 - t) + 14.0 * t)
                rr = 0.44 * (1.0 - t) + 0.18 * t
                pts.append((cx + rr * math.cos(ang) + 0.34 * (t ** 1.4), cy + rr * math.sin(ang), 0.05))
                rads.append(0.026 * (math.sin(math.pi * t) ** 0.7) + 0.004)
            A.add_tube_curve("g_pet_%d" % (1 if sgn > 0 else 0), mats["ring_ivory"],
                             pts, radius=1.0, bevel_res=4, radii=rads)
    else:  # end
        cx, cy = 0.20, 0.0
        env = lambda x: smoothstep(cx, -0.46, x)
        build_gold_span(mats, -3.6, cx, xs_shift=5.0, env_fn=env, n_pts=240, prefix="gen")
        add_mood_sparks(mats, 8821, 64, ("spark_gold", "spark_ivory"),
                        -3.0, cx - 0.12, xs_shift=5.0, env_fn=env, spine_fn=_gold_spine,
                        y_spread=(0.14, 0.44), r_range=(0.018, 0.042))
        # Soft serene golden halo receiver
        add_glow_disc("ge_h1", mats["glow_gold"], 0.70, loc=(cx, cy, -0.18))
        add_glow_disc("ge_h2", mats["glow_pulse"], 0.42, loc=(cx, cy, -0.10))
        c1 = A.add_arc_tube("ge_c1", mats["ring_gold"], 0.46, 0.024,
                            -math.radians(125.0), math.radians(125.0), z=0.02, segs=64)
        c1.location = (cx - 0.02, cy, 0.0)
        A.add_torus("ge_r2", mats["ring_ivory"], 0.30, 0.018,
                    loc=(cx, cy, 0.04), rot=(0.18, -0.32, 0.0), seg=56, rseg=10)
        A.add_sphere("ge_core", mats["hot_ivory"], 0.145, loc=(cx, cy, 0.09), segs=24)
        add_star_flare("ge_fg", mats["ring_gold"], (cx, cy), 4, 0.46, 0.44, 0.052, z=0.06)
        add_star_flare("ge_fi", mats["ring_ivory"], (cx, cy), 8, 0.32, 0.22, 0.038, z=0.09, rot0=math.pi / 8.0)
        rng = random.Random(8899)
        sp_g, sp_i = [], []
        for i in range(24):
            a = rng.uniform(-math.pi * 0.85, math.pi * 0.85)
            rr = rng.uniform(0.20, 0.56)
            sx, sy = cx + rr * math.cos(a), cy + rr * math.sin(a)
            if sx < 0.78 and abs(sy) < 0.68:
                (sp_g if i % 2 == 0 else sp_i).append((sx, sy, 0.08, rng.uniform(0.020, 0.042)))
        add_star_spark_cloud("ge_spg", mats["spark_gold"], sp_g)
        add_star_spark_cloud("ge_spi", mats["spark_ivory"], sp_i)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# MOOD 3: STORM (Violent Jagged White-Hot / Electric-Cyan & Deep-Violet Lightning)
# ---------------------------------------------------------------------------
def _storm_spine(xs):
    u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
    return 0.040 * math.sin(2.0 * u), 0.0


def _storm_point(kind, xs):
    frac = ((xs + PERIOD_L * 0.5) / PERIOD_L) % 1.0
    u = 2.0 * math.pi * frac
    sy, sz = _storm_spine(xs)
    if kind == "sheath":
        return sy, sz - 0.06
    if kind == "main":
        return (sy + _sample_sharp_periodic(_STM_B1_Y, frac),
                sz + _sample_sharp_periodic(_STM_B1_Z, frac) + 0.03)
    if kind == "violet":
        return (sy + _sample_sharp_periodic(_STM_B2_Y, frac) + 0.14 * math.sin(4.0 * u),
                sz + _sample_sharp_periodic(_STM_B2_Z, frac) + 0.05 * math.cos(4.0 * u))
    if kind == "ice":
        return (sy + _sample_sharp_periodic(_STM_B3_Y, frac) - 0.13 * math.sin(6.0 * u + 0.5),
                sz + _sample_sharp_periodic(_STM_B3_Z, frac) - 0.04 * math.cos(6.0 * u))
    return sy, sz


def build_storm_span(mats, x0, x1, xs_shift=0.0, env_fn=None, n_pts=560, prefix="stm"):
    if env_fn is None:
        env_fn = lambda x: 1.0
    xs_w = [x0 + (x1 - x0) * i / (n_pts - 1) for i in range(n_pts)]

    # Charged ultraviolet storm sheath (slim so jagged bolts slash starkly through dark space!)
    pts, rads = [], []
    for x in xs_w:
        e = env_fn(x)
        y, z = _storm_point("sheath", x + xs_shift)
        pts.append((x, y * e, z * e))
        rads.append(0.145 * (0.25 + 0.75 * e))
    A.add_tube_curve(prefix + "_sheath", mats["storm_sheath"], pts, radius=1.0, bevel_res=5, radii=rads)

    # Primary blazing white-hot jagged lightning bolt + sharp electric-cyan plasma jacket
    mp, mr, jr = [], [], []
    for x in xs_w:
        e = env_fn(x)
        xs = x + xs_shift
        u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
        p = 0.80 + 0.42 * abs(math.sin(7.0 * u + 0.4))
        y, z = _storm_point("main", xs)
        mp.append((x, y * e, z * e))
        mr.append(0.028 * p * (0.35 + 0.65 * e))
        jr.append(0.068 * p * (0.35 + 0.65 * e))
    A.add_tube_curve(prefix + "_main", mats["hot_cyan"], mp, radius=1.0, bevel_res=4, radii=mr)
    A.add_tube_curve(prefix + "_jacket", mats["storm_cyan_jacket"], mp, radius=1.0, bevel_res=5, radii=jr)

    # Wild deep-violet & ice-cyan secondary plasma bolts
    for bname, mk, r0, freq in (("violet", "storm_violet_bolt", 0.025, 9.0),
                                ("ice", "storm_ice_bolt", 0.020, 11.0)):
        bp, br = [], []
        for x in xs_w:
            e = env_fn(x)
            xs = x + xs_shift
            u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
            y, z = _storm_point(bname, xs)
            bp.append((x, y * e, z * e))
            br.append(r0 * (0.75 + 0.38 * abs(math.cos(freq * u))) * (0.22 + 0.78 * e))
        A.add_tube_curve(prefix + "_" + bname, mats[mk], bp, radius=1.0, bevel_res=3, radii=br)


def add_storm_forks(mats):
    """Fierce jagged forked lightning branches crackling outward from the storm strip (clear of seams!)."""
    rng = random.Random(6607)
    for idx in range(14):
        bx = -3.45 + idx * 0.53 + rng.uniform(-0.08, 0.08)
        if abs(bx) > 3.55:
            continue
        side = 1.0 if idx % 2 == 0 else -1.0
        dir_x = rng.uniform(0.28, 0.60) * (1.0 if idx % 3 != 0 else -0.8)
        reach_y = side * rng.uniform(0.32, 0.52)
        for k in (-1, 0, 1):
            cx, cy_base, cz_base = bx + k * PERIOD_L, *_storm_point("main", bx)
            pts, rads = [], []
            for j in range(9):
                t = j / 8.0
                jag_y = rng.uniform(-0.06, 0.06) if 1 <= j <= 7 else 0.0
                jag_x = rng.uniform(-0.04, 0.04) if 1 <= j <= 7 else 0.0
                px = cx + dir_x * t + jag_x
                py = max(-0.68, min(0.68, cy_base + reach_y * (t ** 0.85) + jag_y))
                pts.append((px, py, cz_base + 0.05 * t))
                rads.append(0.022 * ((1.0 - t) ** 0.85) + 0.003)
            mk = "storm_ice_bolt" if idx % 2 == 0 else "storm_violet_bolt"
            A.add_tube_curve("stm_fk_%d_%d" % (idx, k + 1), mats[mk], pts,
                             radius=1.0, bevel_res=3, radii=rads)


def render_storm(kind, out_path, res, samples):
    w = res * 4 if kind == "strip" else res
    sc, dev = A.reset_scene(res_x=w, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    if kind == "strip":
        build_storm_span(mats, -PERIOD_L * 1.5, PERIOD_L * 1.5, xs_shift=0.0, n_pts=896, prefix="ss")
        add_storm_forks(mats)
        add_mood_sparks(mats, 6671, 96, ("spark_cyan", "spark_orchid", "spark_teal"),
                        -PERIOD_L * 1.15, PERIOD_L * 1.15, spine_fn=_storm_spine,
                        y_spread=(0.14, 0.54), r_range=(0.020, 0.048))
    elif kind == "start":
        cx, cy = -0.20, 0.0
        env = lambda x: smoothstep(cx, 0.44, x)
        build_storm_span(mats, cx, 3.6, xs_shift=-5.0, env_fn=env, n_pts=280, prefix="sst")
        add_mood_sparks(mats, 6671, 96, ("spark_cyan", "spark_orchid", "spark_teal"),
                        cx + 0.14, 3.0, xs_shift=-5.0, env_fn=env, spine_fn=_storm_spine,
                        y_spread=(0.14, 0.54), r_range=(0.020, 0.048))
        # Angular Tesla Rune Emitter (distinct jagged hex coil + crackling prongs!)
        add_glow_disc("s_hc", mats["glow_cyan"], 0.68, loc=(cx, cy, -0.18))
        add_glow_disc("s_hv", mats["glow_violet"], 0.52, loc=(cx, cy, -0.14))
        hex_pts = [(cx + 0.44 * math.cos(math.radians(60.0 * i + 30.0)),
                    cy + 0.44 * math.sin(math.radians(60.0 * i + 30.0)), 0.03) for i in range(7)]
        A.add_tube_curve("s_hex_out", mats["ring_cyan"], hex_pts, radius=0.026, bevel_res=3)
        hex_in = [(cx + 0.28 * math.cos(math.radians(60.0 * i)),
                   cy + 0.28 * math.sin(math.radians(60.0 * i)), 0.05) for i in range(7)]
        A.add_tube_curve("s_hex_in", mats["ring_violet"], hex_in, radius=0.020, bevel_res=3)
        # Sharp forward tesla prongs crackling into the beam
        for sgn in (-1.0, 1.0):
            pr = [(cx - 0.10, cy + sgn * 0.46, 0.05),
                  (cx + 0.24, cy + sgn * 0.50, 0.06),
                  (cx + 0.48, cy + sgn * 0.24, 0.06)]
            A.add_tube_curve("s_pr_%d" % (1 if sgn > 0 else 0), mats["storm_ice_bolt"],
                             pr, radius=0.024, taper_ends=True, bevel_res=3)
        A.add_sphere("s_core", mats["hot_cyan"], 0.125, loc=(cx, cy, 0.09), segs=24)
        add_star_flare("s_fc", mats["ring_cyan"], (cx, cy), 6, 0.48, 0.30, 0.055, z=0.07)
        add_star_flare("s_fw", mats["hot_cyan"], (cx, cy), 4, 0.28, 0.22, 0.042, z=0.11, rot0=math.pi / 4.0)
    else:  # end
        cx, cy = 0.20, 0.0
        env = lambda x: smoothstep(cx, -0.44, x)
        build_storm_span(mats, -3.6, cx, xs_shift=5.0, env_fn=env, n_pts=280, prefix="sen")
        add_mood_sparks(mats, 6671, 96, ("spark_cyan", "spark_orchid", "spark_teal"),
                        -3.0, cx - 0.12, xs_shift=5.0, env_fn=env, spine_fn=_storm_spine,
                        y_spread=(0.14, 0.54), r_range=(0.020, 0.048))
        # Volatile Shockwave Detonation Burst
        add_glow_disc("se_hc", mats["glow_cyan"], 0.70, loc=(cx, cy, -0.18))
        add_glow_disc("se_hv", mats["glow_violet"], 0.54, loc=(cx, cy, -0.14))
        # Jagged shattered shockwave polygon
        rng = random.Random(6691)
        jpts = []
        for i in range(19):
            a = -math.radians(130.0) + math.radians(260.0) * (i / 18.0)
            rr = 0.46 + rng.uniform(-0.07, 0.08)
            jpts.append((min(0.76, cx + rr * math.cos(a)), max(-0.68, min(0.68, cy + rr * math.sin(a))), 0.04))
        A.add_tube_curve("se_jring", mats["ring_cyan"], jpts, radius=0.022, taper_ends=True, bevel_res=3)
        A.add_sphere("se_core", mats["hot_cyan"], 0.135, loc=(cx, cy, 0.10), segs=24)
        add_star_flare("se_fc", mats["ring_cyan"], (cx, cy), 8, 0.54, 0.34, 0.056, z=0.07)
        add_star_flare("se_fv", mats["ring_violet"], (cx, cy), 6, 0.44, 0.28, 0.048, z=0.06, rot0=math.pi / 6.0)
        add_star_flare("se_fw", mats["hot_cyan"], (cx, cy), 4, 0.28, 0.22, 0.042, z=0.12)
        # 10 violent outward lightning discharge bolts
        for idx in range(10):
            a0 = math.radians(-135.0 + idx * 30.0)
            pts, rads = [], []
            length = rng.uniform(0.36, 0.52)
            for j in range(9):
                t = j / 8.0
                rr = 0.08 + length * t
                ang = a0 + (rng.uniform(-0.18, 0.18) if 1 <= j <= 7 else 0.0)
                pts.append((min(0.77, cx + rr * math.cos(ang)),
                            max(-0.69, min(0.69, cy + rr * math.sin(ang))), 0.07))
                rads.append(0.022 * ((1.0 - t) ** 0.8) + 0.003)
            mk = "storm_ice_bolt" if idx % 2 == 0 else "storm_violet_bolt"
            A.add_tube_curve("se_blt_%d" % idx, mats[mk], pts, radius=1.0, bevel_res=3, radii=rads)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# MOOD 4: PULSE (Braided Violet-Teal Carrier + Blazing Travelling Surge & Shock-Rings!)
# ---------------------------------------------------------------------------
def _pulse_spine(xs):
    u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
    return 0.030 * math.sin(2.0 * u), 0.0


def _pulse_bump(xs):
    """Smooth localized swell centered at xs=0.0 (period L=8.0), strictly 0 near xs=+-4.0!"""
    # Wrap xs into [-4.0, +4.0) so all 3 periods carry identical pulse swells
    xw = ((xs + PERIOD_L * 0.5) % PERIOD_L) - PERIOD_L * 0.5
    return math.exp(-(xw * xw) / (2.0 * 0.62 * 0.62))


def _pulse_point(kind, xs):
    u = 2.0 * math.pi * ((xs + PERIOD_L * 0.5) / PERIOD_L)
    sy, sz = _pulse_spine(xs)
    swell = 1.0 + 0.45 * _pulse_bump(xs)
    if kind == "sheath":
        return sy, sz - 0.05
    if kind == "core":
        return sy, sz + 0.02
    if kind == "ribbon_orchid":
        ang = 4.0 * u + 0.2
        rad = 0.165 * swell
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.60
    if kind == "ribbon_teal":
        ang = 4.0 * u + math.pi + 0.2
        rad = 0.165 * swell
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.60
    return sy, sz


def build_pulse_span(mats, x0, x1, xs_shift=0.0, env_fn=None, n_pts=480, prefix="pls"):
    if env_fn is None:
        env_fn = lambda x: 1.0
    xs_w = [x0 + (x1 - x0) * i / (n_pts - 1) for i in range(n_pts)]

    # Streamlined carrier plasma sheath swelling smoothly through pulse center
    pts, rads = [], []
    for x in xs_w:
        e = env_fn(x)
        xs = x + xs_shift
        y, z = _pulse_point("sheath", xs)
        pts.append((x, y * e, z * e))
        rads.append((0.18 + 0.14 * _pulse_bump(xs)) * (0.28 + 0.72 * e))
    A.add_tube_curve(prefix + "_sheath", mats["plasma_sheath"], pts, radius=1.0, bevel_res=6, radii=rads)

    # Crisp violet-white carrier core surging brightly through the pulse
    cp, cr, jr = [], [], []
    for x in xs_w:
        e = env_fn(x)
        xs = x + xs_shift
        b = _pulse_bump(xs)
        y, z = _pulse_point("core", xs)
        cp.append((x, y * e, z * e))
        cr.append((0.022 + 0.030 * b) * (0.35 + 0.65 * e))
        jr.append((0.058 + 0.065 * b) * (0.35 + 0.65 * e))
    A.add_tube_curve(prefix + "_core", mats["hot_white"], cp, radius=1.0, bevel_res=4, radii=cr)
    A.add_tube_curve(prefix + "_jacket", mats["core_jacket"], cp, radius=1.0, bevel_res=5, radii=jr)

    # Tight sleek twin violet & teal braided ribbons
    for rname, mk, tw_f, tw_p, bw in (
        ("ribbon_orchid", "ribbon_orchid", 4.0, 0.2, 0.105),
        ("ribbon_teal", "ribbon_teal", -4.0, 1.8, 0.105),
    ):
        rp, rw, rtw, ru = [], [], [], []
        for x in xs_w:
            e = env_fn(x)
            xs = x + xs_shift
            frac = (xs + PERIOD_L * 0.5) / PERIOD_L
            u = 2.0 * math.pi * frac
            b = _pulse_bump(xs)
            y, z = _pulse_point(rname, xs)
            rp.append((x, y * e, z * e))
            rw.append(bw * (1.0 + 0.35 * b) * (0.22 + 0.78 * e))
            rtw.append(tw_f * u + tw_p)
            ru.append(frac)
        add_flat_ribbon(prefix + "_" + rname, mats[mk], rp, rw, rtw, ru)


def add_pulse_payload(mats):
    """Blazing golden-white travelling energy pulse sphere + 2 concentric expanding 3D shock-rings!

    Placed cleanly at xs = 0.0 (and periodic copies at +-8.0) so horizontal UV scroll fires
    unmistakable golden-teal energy pulses from driver to rider while keeping xs=+-4.0 pristine!
    """
    for k in (-1, 0, 1):
        px = k * PERIOD_L
        py, pz = _pulse_spine(px)

        # Glowing golden-white surge aura & slipstream backdrop (clears |y| <= 0.72!)
        add_glow_disc("pls_hg_%d" % (k + 1), mats["glow_pulse"], 0.92, 0.62, loc=(px - 0.10, py, -0.14))
        add_glow_disc("pls_ht_%d" % (k + 1), mats["glow_teal"], 0.76, 0.66, loc=(px - 0.28, py, -0.18))

        # Blazing golden-white travelling pulse sphere + sharp 4-point velocity star flare
        A.add_sphere("pls_orb_in_%d" % (k + 1), mats["hot_ivory"], 0.225, loc=(px, py, pz + 0.10), segs=28)
        A.add_sphere("pls_orb_out_%d" % (k + 1), mats["ring_gold"], 0.285, loc=(px, py, pz + 0.05), segs=28)
        add_star_flare("pls_star_%d" % (k + 1), mats["hot_ivory"], (px, py), 4, 0.54, 0.40, 0.068, z=0.14)

        # 2 Concentric Expanding 3D Shockwave Rings wrapping around the beam axis!
        # Ring 1 (leading golden shock-ring around pulse front)
        A.add_torus("pls_ring1_%d" % (k + 1), mats["ring_gold"], 0.43, 0.030,
                    loc=(px + 0.22, py, pz + 0.04), rot=(0.0, math.radians(66.0), 0.0), seg=56, rseg=10)
        # Ring 2 (trailing wider expanding electric-teal shock-ring!)
        A.add_torus("pls_ring2_%d" % (k + 1), mats["ring_teal"], 0.58, 0.026,
                    loc=(px - 0.34, py, pz + 0.02), rot=(0.0, math.radians(66.0), 0.0), seg=56, rseg=10)

        # 4 Swept-back golden-white & electric-teal comet slipstream wake trails!
        for idx, (sgn, spread, length, mk) in enumerate((
            (1.0, 0.34, 1.55, "gold_bolt"),
            (-1.0, 0.34, 1.55, "gold_bolt"),
            (1.0, 0.52, 1.30, "teal_bolt"),
            (-1.0, 0.52, 1.30, "teal_bolt"),
        )):
            pts, rads = [], []
            for j in range(18):
                t = j / 17.0
                wx = px + 0.12 - length * t
                wy = py + sgn * spread * (math.sin(math.pi * 0.5 * t) ** 0.72) * (1.0 - 0.18 * t)
                wz = pz + 0.06 * (1.0 - t)
                pts.append((wx, wy, wz))
                rads.append(0.024 * ((1.0 - t) ** 0.85) + 0.003)
            A.add_tube_curve("pls_wk_%d_%d" % (k + 1, idx), mats[mk], pts,
                             radius=1.0, bevel_res=3, radii=rads)

        # Trailing golden & teal wake sparks strictly inside |xw| <= 2.2
        rng = random.Random(5100)
        sp_g, sp_t = [], []
        for i in range(22):
            sx = px + rng.uniform(-2.0, 0.45)
            sy = py + rng.uniform(-0.52, 0.52)
            sz = pz + rng.uniform(-0.10, 0.15)
            (sp_g if i % 2 == 0 else sp_t).append((sx, sy, sz, rng.uniform(0.020, 0.044)))
        add_star_spark_cloud("pls_spg_%d" % (k + 1), mats["spark_gold"], sp_g)
        add_star_spark_cloud("pls_spt_%d" % (k + 1), mats["spark_teal"], sp_t)


def render_pulse(kind, out_path, res, samples):
    w = res * 4 if kind == "strip" else res
    sc, dev = A.reset_scene(res_x=w, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    if kind == "strip":
        build_pulse_span(mats, -PERIOD_L * 1.5, PERIOD_L * 1.5, xs_shift=0.0, n_pts=768, prefix="ps")
        add_pulse_payload(mats)
        add_mood_sparks(mats, 5201, 44, ("spark_gold", "spark_teal", "spark_orchid"),
                        -PERIOD_L * 1.15, PERIOD_L * 1.15, spine_fn=_pulse_spine,
                        y_spread=(0.14, 0.42), r_range=(0.018, 0.036))
    elif kind == "start":
        cx, cy = -0.20, 0.0
        env = lambda x: smoothstep(cx, 0.46, x)
        build_pulse_span(mats, cx, 3.6, xs_shift=-5.0, env_fn=env, n_pts=240, prefix="pst")
        add_mood_sparks(mats, 5201, 44, ("spark_gold", "spark_teal", "spark_orchid"),
                        cx + 0.14, 3.0, xs_shift=-5.0, env_fn=env, spine_fn=_pulse_spine,
                        y_spread=(0.14, 0.42), r_range=(0.018, 0.036))
        # Pulse Accelerator Launcher (twin 3D tilted golden-teal launch hoops!)
        add_glow_disc("p_hv", mats["glow_violet"], 0.64, loc=(cx, cy, -0.18))
        add_glow_disc("p_hg", mats["glow_pulse"], 0.40, loc=(cx, cy, -0.10))
        A.add_torus("p_r0", mats["ring_violet"], 0.44, 0.024,
                    loc=(cx - 0.10, cy, 0.02), rot=(0.0, math.radians(52.0), 0.0), seg=56, rseg=10)
        A.add_torus("p_r1", mats["ring_gold"], 0.50, 0.028,
                    loc=(cx + 0.08, cy, 0.04), rot=(0.0, math.radians(60.0), 0.0), seg=56, rseg=10)
        A.add_torus("p_r2", mats["ring_teal"], 0.36, 0.022,
                    loc=(cx + 0.28, cy, 0.05), rot=(0.0, math.radians(64.0), 0.0), seg=56, rseg=10)
        A.add_sphere("p_core", mats["hot_ivory"], 0.13, loc=(cx - 0.02, cy, 0.08), segs=24)
        add_star_flare("p_fg", mats["ring_gold"], (cx - 0.02, cy), 6, 0.42, 0.28, 0.050, z=0.07)
    else:  # end
        cx, cy = 0.20, 0.0
        env = lambda x: smoothstep(cx, -0.44, x)
        build_pulse_span(mats, -3.6, cx, xs_shift=5.0, env_fn=env, n_pts=240, prefix="pen")
        add_mood_sparks(mats, 5201, 44, ("spark_gold", "spark_teal", "spark_orchid"),
                        -3.0, cx - 0.12, xs_shift=5.0, env_fn=env, spine_fn=_pulse_spine,
                        y_spread=(0.14, 0.42), r_range=(0.018, 0.036))
        # Pulse Capacitor Catcher
        add_glow_disc("pe_ht", mats["glow_teal"], 0.66, loc=(cx, cy, -0.18))
        add_glow_disc("pe_hg", mats["glow_pulse"], 0.44, loc=(cx, cy, -0.10))
        A.add_torus("pe_r1", mats["ring_teal"], 0.42, 0.024,
                    loc=(cx - 0.18, cy, 0.03), rot=(0.0, math.radians(64.0), 0.0), seg=56, rseg=10)
        A.add_torus("pe_r2", mats["ring_gold"], 0.52, 0.028,
                    loc=(cx + 0.04, cy, 0.05), rot=(0.0, math.radians(58.0), 0.0), seg=56, rseg=10)
        rip = A.add_arc_tube("pe_rip", mats["ring_gold"], 0.56, 0.016,
                             -math.radians(78.0), math.radians(78.0), z=0.01, segs=48)
        rip.location = (cx + 0.02, cy, 0.0)
        A.add_sphere("pe_core", mats["hot_ivory"], 0.145, loc=(cx + 0.04, cy, 0.10), segs=24)
        add_star_flare("pe_fg", mats["ring_gold"], (cx + 0.04, cy), 8, 0.48, 0.30, 0.054, z=0.08)
        add_star_flare("pe_ft", mats["ring_teal"], (cx + 0.04, cy), 4, 0.36, 0.28, 0.046, z=0.11, rot0=math.pi / 4.0)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------
def main():
    out_dir, res, samples, jobs = parse_args()
    os.makedirs(out_dir, exist_ok=True)
    t_all = time.time()
    runners = {
        "arcane": render_arcane,
        "gold": render_gold,
        "storm": render_storm,
        "pulse": render_pulse,
    }
    with A.GPUSlot(2):
        for mood, kind in jobs:
            t0 = time.time()
            out_path = os.path.join(out_dir, "%s_%s.png" % (mood, kind))
            dev = runners[mood](kind, out_path, res, samples)
            print("arcane_tether %s_%s (%s, samples=%d) -> %s in %.2fs"
                  % (mood, kind, dev, samples, out_path, time.time() - t0), flush=True)
    print("arcane_tether DONE (%d parts) in %.2fs" % (len(jobs), time.time() - t_all), flush=True)


if __name__ == "__main__":
    main()
