"""Wuber Arcane Tether (Item 4): 3D lightning-and-ribbon arcane beam in Blender Cycles.

Renders three sub-pixel-aligned additive (ADD) pieces using a shared orthographic height:
- strip.png      (2*RES x RES, default 512x256): strictly horizontally periodic (period L=4.0)
- start_cap.png  (RES x RES,   default 256x256): driver anchor sigil emitting rightward
- end_cap.png    (RES x RES,   default 256x256): rider convergence burst catching leftward

Mathematical continuity:
- Strip camera views x in [-2.0, +2.0], y in [-1.0, +1.0] (height H=2.0, period L=4.0).
- Start cap views x in [-1.0, +1.0], y in [-1.0, +1.0]; its right edge x=+1.0 matches
  strip(x=-2.0) identically across every ribbon, lightning bolt, sheath, and spark layer.
- End cap views x in [-1.0, +1.0], y in [-1.0, +1.0]; its left edge x=-1.0 matches
  strip(x=+2.0) identically across every layer.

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

PERIOD_L = 4.0
CAM_H = 2.0
ALL_PARTS = ("strip", "start_cap", "end_cap")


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
    res = int(pos[1]) if len(pos) > 1 else 256
    samples = int(pos[2]) if len(pos) > 2 else 128

    if only is None or only.lower() == "all":
        parts = list(ALL_PARTS)
    else:
        wanted = [s.strip().lower() for s in only.split(",") if s.strip()]
        idx_map = {"0": "strip", "1": "start_cap", "2": "end_cap"}
        parts = []
        for w in wanted:
            name = idx_map.get(w, w)
            if name in ALL_PARTS and name not in parts:
                parts.append(name)
    return out_dir, res, samples, parts


# ---------------------------------------------------------------------------
# Helpers & Rich Saturated ADD Shaders
# ---------------------------------------------------------------------------
def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def ribbon_shader(name, core_col, edge_col, strength=1.55, power=1.9):
    """Silky glowing 3D ribbon: saturated jewel color with soft transparent feathered edges."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    uv = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(uv.outputs["UV"], sep.inputs[0])

    # Cross-width profile: (1 - |2*v - 1|)^power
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

    # Gentle periodic wave shimmer along U (2 cycles per strip period)
    mul_u = nt.nodes.new("ShaderNodeMath")
    mul_u.operation = "MULTIPLY"
    mul_u.inputs[1].default_value = 2.0 * math.pi * 2.0
    nt.links.new(sep.outputs["X"], mul_u.inputs[0])

    wave = nt.nodes.new("ShaderNodeMath")
    wave.operation = "SINE"
    nt.links.new(mul_u.outputs["Value"], wave.inputs[0])

    shimmer = nt.nodes.new("ShaderNodeMapRange")
    shimmer.inputs["From Min"].default_value = -1.0
    shimmer.inputs["From Max"].default_value = 1.0
    shimmer.inputs["To Min"].default_value = 0.78
    shimmer.inputs["To Max"].default_value = 1.22
    nt.links.new(wave.outputs["Value"], shimmer.inputs["Value"])

    # Color blend edge_col -> core_col without clipping all channels to white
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


def add_glow_disc(name, mat, radius, loc=(0, 0, 0), segs=48):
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
    o.scale = (radius, radius, 1.0)
    return o


def add_star_flare(name, mat, center, rays, r_long, r_short, base_w=0.048, z=0.04, rot0=0.0):
    """Crisp sculpted 3D faceted multi-point arcane star flare."""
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
    """Merge many crisp 4-point twinkling star sparkles [(x,y,z,r), ...] into ONE fast mesh."""
    bm = bmesh.new()
    for x, y, z, r in items:
        if r <= 1e-5:
            continue
        w = r * 0.28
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
    """Build a true 3D twisting silk ribbon mesh with UV (u along length, v across width)."""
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
        ct, st = math.cos(tw), math.sin(tw) * 0.58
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


# ---------------------------------------------------------------------------
# Canonical Periodic Beam Field (exact period L = 4.0)
# ---------------------------------------------------------------------------
def _make_fractal_lightning(n_knots, amp, seed, pin_ends=True):
    """Organic multi-octave periodic lightning displacement (avoids rigid sawtooth spikes)."""
    rng = random.Random(seed)
    # Build smooth macro displacement + crisp fine high-voltage jitter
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
        vals.append(amp * (0.68 * v_m + 0.42 * v_f))
    mean = sum(vals) / len(vals)
    vals = [v - mean for v in vals]
    if pin_ends:
        # Smooth periodic pin near u=0 so seam joins are ultra-clean
        vals[0] = 0.0
        vals[1] *= 0.35
        vals[-1] *= 0.35
    return vals


_BOLT1_Y = _make_fractal_lightning(64, 0.115, seed=401, pin_ends=True)
_BOLT1_Z = _make_fractal_lightning(64, 0.045, seed=402, pin_ends=True)
_BOLT2_Y = _make_fractal_lightning(64, 0.145, seed=409, pin_ends=True)
_BOLT2_Z = _make_fractal_lightning(64, 0.065, seed=410, pin_ends=True)
_BOLT3_Y = _make_fractal_lightning(48, 0.130, seed=417, pin_ends=True)
_BOLT3_Z = _make_fractal_lightning(48, 0.055, seed=418, pin_ends=True)


def _sample_periodic(table, frac):
    n = len(table)
    t = (frac % 1.0) * n
    i0 = int(math.floor(t)) % n
    i1 = (i0 + 1) % n
    f = t - math.floor(t)
    return table[i0] * (1.0 - f) + table[i1] * f


def beam_spine(xs):
    """Smooth low-frequency periodic carrier curve along world X (exact period L=4.0)."""
    u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
    y = 0.048 * math.sin(u) - 0.022 * math.sin(2.0 * u)
    z = 0.020 * math.sin(u)
    return y, z


def beam_point(kind, xs):
    """Return exact periodic (y, z) at strip-space coordinate `xs` for any beam layer."""
    frac = ((xs + PERIOD_L * 0.5) / PERIOD_L) % 1.0
    u = 2.0 * math.pi * frac
    sy, sz = beam_spine(xs)

    if kind == "sheath":
        return sy, sz - 0.05
    if kind == "core":
        y = sy + _sample_periodic(_BOLT1_Y, frac) + 0.026 * math.sin(3.0 * u)
        z = sz + _sample_periodic(_BOLT1_Z, frac) + 0.025
        return y, z
    if kind == "teal_bolt":
        y = sy + _sample_periodic(_BOLT2_Y, frac) + 0.135 * math.sin(2.0 * u + 0.35)
        z = sz + _sample_periodic(_BOLT2_Z, frac) + 0.065 * math.cos(2.0 * u + 0.35)
        return y, z
    if kind == "gold_bolt":
        y = sy + _sample_periodic(_BOLT3_Y, frac) - 0.115 * math.sin(3.0 * u + 0.9)
        z = sz + _sample_periodic(_BOLT3_Z, frac) - 0.055 * math.cos(3.0 * u + 0.9)
        return y, z
    if kind == "ribbon_orchid":
        ang = 2.0 * u + 0.25
        rad = 0.235 + 0.055 * math.sin(2.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.65
    if kind == "ribbon_teal":
        ang = 2.0 * u + math.pi + 0.25
        rad = 0.235 - 0.050 * math.sin(2.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.65
    if kind == "gold_thread":
        ang = -3.0 * u + 0.65
        rad = 0.295 + 0.045 * math.cos(2.0 * u)
        return sy + rad * math.sin(ang), sz + rad * math.cos(ang) * 0.60
    return sy, sz


def make_materials():
    """Saturated Wuber palette calibrated for 8-bit ADD PNG (keeps pure gold, teal, violet!)."""
    return {
        # Only the inner razor spine & central star hit incandescent white-hot!
        "hot_white": A.emissive_material(
            "hot_white", (1.0, 0.96, 1.0), strength=4.2,
            rim_color=(0.86, 0.30, 1.0), rim_strength=1.8,
        ),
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
        # Saturated electric arcane teal (#33E0CC) — zero wash-out to white!
        "teal_bolt": A.emissive_material(
            "teal_bolt", (0.12, 1.0, 0.92), strength=1.55,
            rim_color=(0.01, 0.72, 0.78), rim_strength=0.95,
        ),
        # Molten burnished royal gold (#F9C53E) — rich warm gold, not pale cream!
        "gold_bolt": A.emissive_material(
            "gold_bolt", (1.0, 0.64, 0.04), strength=1.50,
            rim_color=(0.92, 0.36, 0.01), rim_strength=0.90,
        ),
        "ribbon_orchid": ribbon_shader(
            "ribbon_orchid", (0.98, 0.22, 1.0), (0.48, 0.04, 0.96), strength=1.45, power=1.85,
        ),
        "ribbon_teal": ribbon_shader(
            "ribbon_teal", (0.06, 0.98, 0.90), (0.01, 0.56, 0.78), strength=1.35, power=1.85,
        ),
        "gold_thread": A.emissive_material(
            "gold_thread", (1.0, 0.66, 0.05), strength=1.45,
            rim_color=(0.94, 0.42, 0.02), rim_strength=0.85,
        ),
        "ring_gold": A.emissive_material(
            "ring_gold", (1.0, 0.68, 0.06), strength=1.55,
            rim_color=(0.94, 0.38, 0.01), rim_strength=0.95,
        ),
        "ring_violet": A.emissive_material(
            "ring_violet", (0.86, 0.14, 1.0), strength=1.45,
            rim_color=(0.44, 0.04, 0.92), rim_strength=0.75,
        ),
        "ring_teal": A.emissive_material(
            "ring_teal", (0.04, 0.98, 0.88), strength=1.55,
            rim_color=(0.01, 0.58, 0.82), rim_strength=0.85,
        ),
        "spark_gold": A.emissive_material("spark_gold", (1.0, 0.72, 0.08), strength=1.85),
        "spark_orchid": A.emissive_material("spark_orchid", (0.94, 0.24, 1.0), strength=1.75),
        "spark_teal": A.emissive_material("spark_teal", (0.06, 1.0, 0.92), strength=1.85),
        "glow_violet": radial_glow_disc_shader(
            "glow_violet", (0.58, 0.08, 0.98), (0.18, 0.01, 0.55), strength=0.85, power=2.3,
        ),
        "glow_teal": radial_glow_disc_shader(
            "glow_teal", (0.04, 0.92, 0.86), (0.01, 0.26, 0.50), strength=0.95, power=2.2,
        ),
        "glow_gold": radial_glow_disc_shader(
            "glow_gold", (1.0, 0.70, 0.08), (0.85, 0.32, 0.01), strength=1.15, power=2.6,
        ),
    }


def build_beam_span(mats, x0, x1, xs_shift=0.0, env_fn=None, n_pts=240, prefix="beam"):
    """Build all 6 layered 3D beam components over world x in [x0, x1]."""
    if env_fn is None:
        env_fn = lambda x: 1.0

    xs_world = [x0 + (x1 - x0) * i / (n_pts - 1) for i in range(n_pts)]

    # 1. Soft translucent royal-violet plasma conduit sheath
    sheath_pts, sheath_r = [], []
    for x in xs_world:
        e = env_fn(x)
        y, z = beam_point("sheath", x + xs_shift)
        sheath_pts.append((x, y * e, z * e))
        sheath_r.append(0.24 * (0.28 + 0.72 * e))
    A.add_tube_curve(prefix + "_sheath", mats["plasma_sheath"], sheath_pts,
                     radius=1.0, bevel_res=6, radii=sheath_r)

    # 2. Primary blazing white-hot core lightning + deep orchid plasma jacket
    core_pts, core_r, jack_r = [], [], []
    for x in xs_world:
        e = env_fn(x)
        xs = x + xs_shift
        u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
        pulse = 1.0 + 0.22 * math.sin(4.0 * u) + 0.14 * math.cos(7.0 * u)
        y, z = beam_point("core", xs)
        core_pts.append((x, y * e, z * e))
        core_r.append(0.023 * pulse * (0.35 + 0.65 * e))
        jack_r.append(0.068 * pulse * (0.35 + 0.65 * e))
    A.add_tube_curve(prefix + "_core", mats["hot_white"], core_pts,
                     radius=1.0, bevel_res=4, radii=core_r)
    A.add_tube_curve(prefix + "_jacket", mats["core_jacket"], core_pts,
                     radius=1.0, bevel_res=5, radii=jack_r)

    # 3. Secondary electric teal lightning arc
    teal_pts, teal_r = [], []
    for x in xs_world:
        e = env_fn(x)
        xs = x + xs_shift
        u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
        pulse = 0.85 + 0.28 * math.sin(5.0 * u + 0.7)
        y, z = beam_point("teal_bolt", xs)
        teal_pts.append((x, y * e, z * e))
        teal_r.append(0.016 * pulse * (0.25 + 0.75 * e))
    A.add_tube_curve(prefix + "_teal_bolt", mats["teal_bolt"], teal_pts,
                     radius=1.0, bevel_res=3, radii=teal_r)

    # 4. Delicate molten-gold crackle-arc bolt
    gold_b_pts, gold_b_r = [], []
    for x in xs_world:
        e = env_fn(x)
        xs = x + xs_shift
        u = 2.0 * math.pi * (xs + PERIOD_L * 0.5) / PERIOD_L
        pulse = 0.80 + 0.30 * math.cos(6.0 * u - 0.5)
        y, z = beam_point("gold_bolt", xs)
        gold_b_pts.append((x, y * e, z * e))
        gold_b_r.append(0.0135 * pulse * (0.20 + 0.80 * e))
    A.add_tube_curve(prefix + "_gold_bolt", mats["gold_bolt"], gold_b_pts,
                     radius=1.0, bevel_res=3, radii=gold_b_r)

    # 5. Twin intertwined 3D sculpted arcane ribbons (orchid-magenta & electric teal)
    for rname, mat_key, tw_freq, tw_phase, base_w in (
        ("ribbon_orchid", "ribbon_orchid", 2.0, 0.2, 0.125),
        ("ribbon_teal", "ribbon_teal", -2.0, 1.7, 0.115),
    ):
        r_pts, r_w, r_tw, r_u = [], [], [], []
        for x in xs_world:
            e = env_fn(x)
            xs = x + xs_shift
            frac = (xs + PERIOD_L * 0.5) / PERIOD_L
            u = 2.0 * math.pi * frac
            y, z = beam_point(rname, xs)
            r_pts.append((x, y * e, z * e))
            w_mod = 0.82 + 0.24 * math.sin(2.0 * u + tw_phase)
            r_w.append(base_w * w_mod * (0.18 + 0.82 * e))
            r_tw.append(tw_freq * u + tw_phase)
            r_u.append(frac)
        add_flat_ribbon(prefix + "_" + rname, mats[mat_key], r_pts, r_w, r_tw, r_u)

    # 6. Fine molten-gold filigree helical thread
    g_pts, g_r = [], []
    for x in xs_world:
        e = env_fn(x)
        xs = x + xs_shift
        y, z = beam_point("gold_thread", xs)
        g_pts.append((x, y * e, z * e))
        g_r.append(0.0125 * (0.20 + 0.80 * e))
    A.add_tube_curve(prefix + "_gold_thread", mats["gold_thread"], g_pts,
                     radius=1.0, bevel_res=3, radii=g_r)


def add_periodic_sparks(mats, x_min, x_max, xs_shift=0.0, env_fn=None):
    """Deterministic floating 4-point star-sparks periodic in xs with period L=4.0."""
    if env_fn is None:
        env_fn = lambda x: 1.0
    rng = random.Random(7741)
    base = []
    for i in range(44):
        # Keep sparks away from exact seam x = +-2.0 by 0.06 so column 0 & W-1 stay clean
        bx = rng.uniform(-PERIOD_L * 0.5 + 0.08, PERIOD_L * 0.5 - 0.08)
        sy, sz = beam_spine(bx)
        spread = rng.uniform(0.14, 0.44)
        sign = 1.0 if (i % 2 == 0) else -1.0
        by = max(-0.56, min(0.56, sy + sign * spread))
        bz = sz + rng.uniform(-0.18, 0.22)
        rad = rng.uniform(0.018, 0.038)
        kind = i % 3
        base.append((bx, by, bz, rad, kind))

    buckets = ([], [], [])
    for bx, by, bz, rad, kind in base:
        for k in (-2, -1, 0, 1, 2):
            x = (bx + k * PERIOD_L) - xs_shift
            if x_min <= x <= x_max:
                e = env_fn(x)
                if e > 0.15:
                    buckets[kind].append((x, by * e, bz * e, rad * (0.45 + 0.55 * e)))

    for name, mat_key, items in (
        ("sparks_gold", "spark_gold", buckets[0]),
        ("sparks_orchid", "spark_orchid", buckets[1]),
        ("sparks_teal", "spark_teal", buckets[2]),
    ):
        if items:
            add_star_spark_cloud(name, mats[mat_key], items)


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
# Part 1: Tileable Middle Strip (512x256, strictly periodic over x in [-2, +2])
# ---------------------------------------------------------------------------
def render_strip(out_path, res, samples):
    sc, dev = A.reset_scene(res_x=res * 2, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    # Build 3 full periods [-6.0, +6.0] so camera [-2.0, +2.0] has identical boundary geometry
    build_beam_span(mats, -PERIOD_L * 1.5, PERIOD_L * 1.5, xs_shift=0.0,
                    env_fn=None, n_pts=576, prefix="strip")
    add_periodic_sparks(mats, -PERIOD_L * 1.2, PERIOD_L * 1.2, xs_shift=0.0, env_fn=None)

    # Graceful periodic leaping crackle arcs (stay cleanly clear of seam x=+-2.0 so caps match!)
    rng = random.Random(9021)
    for idx in range(6):
        ax0 = -1.78 + idx * 0.62 + rng.uniform(-0.04, 0.04)
        span = min(rng.uniform(0.32, 0.46), 1.82 - ax0)
        if span < 0.18:
            continue
        side = 1.0 if idx % 2 == 0 else -1.0
        arch_h = side * rng.uniform(0.18, 0.28)
        for k in (-1, 0, 1):
            pts = []
            radii = []
            for j in range(17):
                t = j / 16.0
                x = ax0 + k * PERIOD_L + t * span
                cy, cz = beam_point("core", x)
                bulge = math.sin(math.pi * t)
                kink = (0.026 * math.sin(j * 1.9 + idx) if 1 <= j <= 15 else 0.0)
                pts.append((x, cy + arch_h * bulge + kink, cz + 0.04 * bulge))
                radii.append(0.011 * (0.20 + 0.80 * bulge))
            mat_k = "teal_bolt" if idx % 2 == 0 else "gold_bolt"
            A.add_tube_curve("crackle_%d_%d" % (idx, k + 1), mats[mat_k], pts,
                             radius=1.0, bevel_res=3, radii=radii)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# Part 2: Start Cap (256x256, driver arcane anchor sigil emitting rightward)
# ---------------------------------------------------------------------------
def render_start_cap(out_path, res, samples):
    sc, dev = A.reset_scene(res_x=res, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    cx, cy = -0.22, 0.0

    def env_start(x):
        return smoothstep(cx, 0.48, x)

    build_beam_span(mats, cx, 2.6, xs_shift=-3.0, env_fn=env_start, n_pts=216, prefix="start")
    add_periodic_sparks(mats, cx + 0.12, 2.2, xs_shift=-3.0, env_fn=env_start)

    # Rich royal-violet + molten-gold anchor halo (fades well inside border!)
    add_glow_disc("anchor_halo_v", mats["glow_violet"], 0.68, loc=(cx, cy, -0.18))
    add_glow_disc("anchor_halo_g", mats["glow_gold"], 0.38, loc=(cx, cy, -0.10))

    # Outer sculpted golden anchor ring with open rightward launch mouth
    gate = math.radians(32.0)
    ring_g = A.add_arc_tube("anchor_outer_gold", mats["ring_gold"], 0.46, 0.026,
                            gate, 2.0 * math.pi - gate, z=0.02, segs=64, rseg=10, cap=True)
    ring_g.location = (cx, cy, 0.0)

    ring_v = A.add_arc_tube("anchor_mid_violet", mats["ring_violet"], 0.36, 0.017,
                            math.radians(24.0), 2.0 * math.pi - math.radians(24.0),
                            z=0.01, segs=56, rseg=8, cap=True)
    ring_v.location = (cx, cy, 0.0)

    A.add_torus("anchor_inner_gold", mats["ring_gold"], 0.21, 0.015,
                loc=(cx, cy, 0.03), seg=48, rseg=8)

    # 7 golden compass spikes + crown crest around the anchor ring
    for i in range(7):
        ang = math.radians(45.0 + i * 45.0)
        r0 = 0.41
        r1 = 0.56 if i in (1, 3, 5) else 0.52
        p0 = (cx + r0 * math.cos(ang), cy + r0 * math.sin(ang), 0.03)
        p1 = (cx + r1 * math.cos(ang), cy + r1 * math.sin(ang), 0.03)
        A.add_tube_curve("anchor_tick_%d" % i, mats["ring_gold"], [p0, p1],
                         radius=0.015, taper_ends=True, bevel_res=3)

    # Crisp glowing golden arcane runes nestled inside the driver anchor band
    for idx, deg in enumerate((76.0, 128.0, 180.0, 232.0, 284.0)):
        ang = math.radians(deg)
        rx = cx + 0.295 * math.cos(ang)
        ry = cy + 0.295 * math.sin(ang)
        A.add_rune_mesh("anchor_rune_%d" % idx, mats["ring_gold"], idx * 3 + 2,
                        center=(rx, ry, 0.045), size=0.056, rot_z=ang - math.pi * 0.5,
                        stroke_r=0.010)

    # Directional golden-violet energy nozzle wings launching the tether rightward!
    for sgn in (-1.0, 1.0):
        pts, rads = [], []
        for j in range(18):
            t = j / 17.0
            ang = sgn * math.radians(108.0 * (1.0 - t) + 16.0 * t)
            rr = 0.45 * (1.0 - t) + 0.20 * t
            x = cx + rr * math.cos(ang) + 0.30 * (t ** 1.55)
            y = cy + rr * math.sin(ang)
            pts.append((x, y, 0.05))
            rads.append(0.022 * (math.sin(math.pi * t) ** 0.65) + 0.004)
        A.add_tube_curve("nozzle_%d" % (1 if sgn > 0 else 0), mats["ring_gold"],
                         pts, radius=1.0, bevel_res=4, radii=rads)

    # Blazing core orb + crisp golden & white-violet radial crown star flare
    A.add_sphere("anchor_core", mats["hot_white"], 0.095, loc=(cx, cy, 0.08), segs=24)
    add_star_flare("anchor_flare_gold", mats["ring_gold"], (cx, cy),
                   rays=8, r_long=0.39, r_short=0.25, base_w=0.048, z=0.065, rot0=0.0)
    add_star_flare("anchor_flare_white", mats["hot_white"], (cx, cy),
                   rays=4, r_long=0.22, r_short=0.17, base_w=0.036, z=0.10, rot0=math.pi / 4.0)

    # Orbiting 4-point star sparkles around the anchor
    rng = random.Random(5510)
    sp_g, sp_o = [], []
    for i in range(20):
        a = rng.uniform(0.35, 2.0 * math.pi - 0.35)
        rr = rng.uniform(0.22, 0.58)
        sx = cx + rr * math.cos(a)
        sy = cy + rr * math.sin(a)
        if sx > -0.78 and abs(sy) < 0.68:
            (sp_g if i % 2 == 0 else sp_o).append((sx, sy, 0.08, rng.uniform(0.020, 0.038)))
    add_star_spark_cloud("anchor_sp_g", mats["spark_gold"], sp_g)
    add_star_spark_cloud("anchor_sp_o", mats["spark_orchid"], sp_o)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# Part 3: End Cap (256x256, blazing teal-and-gold rider convergence burst)
# ---------------------------------------------------------------------------
def render_end_cap(out_path, res, samples):
    sc, dev = A.reset_scene(res_x=res, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=6, volume_bounces=2)
    A.arcane_world("add")
    setup_ortho_camera()
    mats = make_materials()

    cx, cy = 0.22, 0.0

    def env_end(x):
        return smoothstep(cx, -0.44, x)

    build_beam_span(mats, -2.6, cx, xs_shift=3.0, env_fn=env_end, n_pts=216, prefix="end")
    add_periodic_sparks(mats, -2.2, cx - 0.10, xs_shift=3.0, env_fn=env_end)

    # Radiant electric-teal & golden convergence backdrop glow
    add_glow_disc("impact_halo_t", mats["glow_teal"], 0.68, loc=(cx, cy, -0.18))
    add_glow_disc("impact_halo_g", mats["glow_gold"], 0.36, loc=(cx, cy, -0.10))

    # Dramatic open-hemisphere electric-teal convergence shockwave arcs (distinct from Start Cap!)
    shock1 = A.add_arc_tube("impact_shock_outer", mats["ring_teal"], 0.48, 0.024,
                            -math.radians(108.0), math.radians(108.0), z=0.02, segs=56, rseg=10, cap=True)
    shock1.location = (cx - 0.04, cy, 0.0)
    shock1.rotation_euler = (0.0, -0.35, 0.0)

    shock2 = A.add_arc_tube("impact_shock_far", mats["ring_teal"], 0.56, 0.013,
                            -math.radians(68.0), math.radians(68.0), z=0.0, segs=40, rseg=8, cap=True)
    shock2.location = (cx - 0.01, cy, 0.0)

    # Inner tilted golden convergence catch ring
    A.add_torus("impact_ring_gold", mats["ring_gold"], 0.27, 0.018,
                loc=(cx, cy, 0.05), rot=(-0.22, 0.42, 0.0), seg=56, rseg=10)

    # Blazing asymmetric crystal star burst (vertical & diagonal teal + gold spikes!)
    A.add_sphere("impact_core", mats["hot_white"], 0.105, loc=(cx, cy, 0.10), segs=24)
    add_star_flare("impact_flare_teal", mats["ring_teal"], (cx, cy),
                   rays=6, r_long=0.52, r_short=0.35, base_w=0.055, z=0.065, rot0=math.pi / 6.0)
    add_star_flare("impact_flare_gold", mats["ring_gold"], (cx, cy),
                   rays=8, r_long=0.39, r_short=0.25, base_w=0.044, z=0.085, rot0=0.0)
    add_star_flare("impact_flare_white", mats["hot_white"], (cx, cy),
                   rays=4, r_long=0.24, r_short=0.18, base_w=0.036, z=0.12, rot0=0.0)

    # Energetic scattering splash tendrils spraying outward from the impact
    splash_angles = (-125.0, -78.0, -34.0, 0.0, 34.0, 78.0, 125.0)
    for idx, deg in enumerate(splash_angles):
        a0 = math.radians(deg)
        bend = (0.36 if deg > 0 else (-0.36 if deg < 0 else 0.0))
        pts, rads = [], []
        length = 0.46 if abs(deg) <= 80 else 0.36
        for j in range(15):
            t = j / 14.0
            a = a0 + bend * (t ** 1.35)
            rr = 0.08 + length * t
            px = min(0.76, cx + rr * math.cos(a))
            py = max(-0.68, min(0.68, cy + rr * math.sin(a)))
            pts.append((px, py, 0.06 + 0.03 * math.sin(math.pi * t)))
            rads.append(0.017 * ((1.0 - t) ** 0.72) + 0.003)
        mk = "teal_bolt" if idx % 2 == 0 else "gold_bolt"
        A.add_tube_curve("splash_%d" % idx, mats[mk], pts, radius=1.0, bevel_res=3, radii=rads)

    # Scattering spray of 4-point teal & golden star sparkles
    rng = random.Random(6623)
    sp_t, sp_g, sp_o = [], [], []
    for i in range(30):
        a = rng.uniform(-math.pi * 0.78, math.pi * 0.78)
        rr = rng.uniform(0.18, 0.56)
        sx = cx + rr * math.cos(a)
        sy = cy + rr * math.sin(a)
        if sx < 0.78 and abs(sy) < 0.70:
            item = (sx, sy, rng.uniform(0.02, 0.14), rng.uniform(0.020, 0.042))
            if i % 3 == 0:
                sp_t.append(item)
            elif i % 3 == 1:
                sp_g.append(item)
            else:
                sp_o.append(item)
    add_star_spark_cloud("impact_sp_t", mats["spark_teal"], sp_t)
    add_star_spark_cloud("impact_sp_g", mats["spark_gold"], sp_g)
    add_star_spark_cloud("impact_sp_o", mats["spark_orchid"], sp_o)

    A.render_to(out_path)
    return dev


# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------
def main():
    out_dir, res, samples, parts = parse_args()
    os.makedirs(out_dir, exist_ok=True)
    t_all = time.time()
    runners = {
        "strip": render_strip,
        "start_cap": render_start_cap,
        "end_cap": render_end_cap,
    }
    with A.GPUSlot(2):
        for name in parts:
            t0 = time.time()
            out_path = os.path.join(out_dir, "%s.png" % name)
            dev = runners[name](out_path, res, samples)
            print("arcane_tether %s (%s, samples=%d) -> %s in %.2fs"
                  % (name, dev, samples, out_path, time.time() - t0), flush=True)
    print("arcane_tether DONE (%d parts) in %.2fs" % (len(parts), time.time() - t_all), flush=True)


if __name__ == "__main__":
    main()
