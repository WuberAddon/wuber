"""Wuber Arcane FX Pack — Item 2: Dimensional Rift (32-frame ADD sequence).

A razor-sharp jagged tear ripped open through reality, revealing a deep abyssal
3D cosmic pocket filled with swirling Cycles volumetric nebula filaments and
glittering 3D stars strictly inside the fracture, framed by white-hot plasma
lips, rich magenta-orchid outer energy, electric arcane-teal lightning crackles,
branching stress-fracture veins, streaming sparks, and tumbling dispersive
space-glass shards that peel outward on opening and spiral back into the seam
as the rift snaps shut.

Usage:
    blender --background --factory-startup --python tools/fx/dimensional_rift_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame N]
"""
import math
import os
import random
import sys
import time

import bpy  # noqa: I001 (bpy first: provides bmesh and mathutils)
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common as A  # noqa: E402

FRAMES = 32
RIFT_TILT = math.radians(-18.0)  # dramatic diagonal-vertical reality slash


def parse_args():
    raw = A.script_args()
    pos = []
    only_frames = None
    i = 0
    while i < len(raw):
        tok = raw[i]
        if tok == "--only-frame" and i + 1 < len(raw):
            only_frames = _parse_frame_spec(raw[i + 1])
            i += 2
        elif tok.startswith("--only-frame="):
            only_frames = _parse_frame_spec(tok.split("=", 1)[1])
            i += 1
        else:
            pos.append(tok)
            i += 1
    out_dir = pos[0] if len(pos) > 0 else "out_dimensional_rift"
    res = int(pos[1]) if len(pos) > 1 else 320
    samples = int(pos[2]) if len(pos) > 2 else 112
    frames = only_frames if only_frames is not None else list(range(FRAMES))
    return out_dir, res, samples, frames


def _parse_frame_spec(spec):
    out = []
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            out.extend(range(int(a), int(b) + 1))
        else:
            out.append(int(part))
    return sorted(set(f for f in out if 0 <= f < FRAMES))


def smoothstep(e0, e1, x):
    if e1 <= e0:
        return 1.0 if x >= e1 else 0.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def ease_out_back(t, k=1.35):
    t = max(0.0, min(1.0, t)) - 1.0
    return 1.0 + (k + 1.0) * (t ** 3) + k * (t ** 2)


def rot_xz(x, z, ang=RIFT_TILT):
    c, s = math.cos(ang), math.sin(ang)
    return x * c - z * s, x * s + z * c


# ---------------------------------------------------------------------------
# Deterministic razor-pointed jagged almond tear contour
# ---------------------------------------------------------------------------
def _jagged_profile():
    """Finer crystalline fracture zigzags that taper smoothly to dagger-sharp tips."""
    rng = random.Random(202612)
    n_knots = 25
    spine_k = [0.0] + [rng.uniform(-0.042, 0.042) for _ in range(n_knots - 2)] + [0.0]
    left_k = [0.0] + [rng.uniform(-0.036, 0.048) for _ in range(n_knots - 2)] + [0.0]
    right_k = [0.0] + [rng.uniform(-0.036, 0.048) for _ in range(n_knots - 2)] + [0.0]
    # Sculpted asymmetric lightning-tear teeth along the mid-chasm
    left_k[7] += 0.062
    left_k[14] -= 0.048
    left_k[18] += 0.044
    right_k[6] -= 0.042
    right_k[11] += 0.068
    right_k[16] += 0.046
    # Ensure near-tip knots taper cleanly to needle points
    for k in (1, 2, n_knots - 3, n_knots - 2):
        w = 0.25 if k in (1, n_knots - 2) else 0.55
        spine_k[k] *= w
        left_k[k] *= w
        right_k[k] *= w
    return spine_k, left_k, right_k


SPINE_KNOTS, LEFT_KNOTS, RIGHT_KNOTS = _jagged_profile()


def _sample_piecewise(knots, s):
    u = (s + 1.0) * 0.5 * (len(knots) - 1)
    i = max(0, min(len(knots) - 2, int(math.floor(u))))
    frac = u - i
    return knots[i] * (1.0 - frac) + knots[i + 1] * frac


def rift_timing(f):
    """32-frame choreography scalars for frame f in 0..31."""
    if f >= 31:
        return dict(
            height_scale=0.0, open_amt=0.0, shard_out=0.0, shard_scale=0.0,
            flash_open=0.0, flash_close=0.0, vein_energy=0.0,
            interior_gain=0.0, lip_gain=0.0, afterglow=0.0,
        )

    # Height snaps open frames 0..4, holds 5..23, zips shut tips->center frames 23..29
    h_grow = smoothstep(0.0, 3.8, float(f))
    h_shrink = 1.0 - smoothstep(23.0, 29.2, float(f))
    height_scale = h_grow * h_shrink
    if f == 0:
        height_scale = 0.28

    # Width: needle crack 0..4, rips open 4..11, alive breathing hold 11..22, zip 22..29
    if f < 4:
        open_amt = 0.018 + 0.042 * (f / 4.0)
    elif f <= 11:
        t_o = (f - 4.0) / 7.0
        open_amt = 0.06 + 0.94 * ease_out_back(t_o, k=0.55)
    elif f <= 22:
        breathe = 0.048 * math.sin((f - 11.0) * 0.85) + 0.018 * math.cos((f - 11.0) * 1.7)
        open_amt = 1.0 + breathe
    else:
        t_c = smoothstep(22.0, 28.8, float(f))
        open_amt = max(0.0, (1.0 - t_c) ** 1.45)

    # Shards pop outward 4..11, orbit/tumble 11..22, spiral back into seam 22..29
    if f < 4:
        shard_out = 0.0
        shard_scale = 0.0
    elif f <= 11:
        t_s = (f - 4.0) / 7.0
        shard_out = ease_out_back(t_s, k=0.85)
        shard_scale = smoothstep(3.5, 6.2, float(f))
    elif f <= 22:
        shard_out = 1.0 + 0.055 * math.sin((f - 11.0) * 0.72)
        shard_scale = 1.0
    else:
        t_back = smoothstep(22.0, 28.8, float(f))
        shard_out = max(0.0, (1.0 - t_back) ** 1.2)
        shard_scale = max(0.0, 1.0 - smoothstep(25.5, 29.0, float(f)))

    # Initial needle-crack snap flash (frames 0..4)
    flash_open = math.exp(-((f - 2.2) / 1.45) ** 2)
    if f == 0:
        flash_open *= 0.45

    # Sharp closing snap flash (frame 29)
    flash_close = math.exp(-((f - 29.0) / 0.90) ** 2) if f >= 26 else 0.0

    # Branching reality-fracture lightning veins
    vein_open = math.exp(-((f - 2.6) / 2.2) ** 2) * 1.15
    vein_hold = (0.58 + 0.25 * math.sin(f * 1.25)) * smoothstep(4.5, 8.5, float(f)) * (
        1.0 - smoothstep(22.5, 26.8, float(f))
    )
    vein_close = math.exp(-((f - 28.6) / 1.1) ** 2) * 0.95 if f >= 26 else 0.0
    vein_energy = max(vein_open, vein_hold, vein_close)

    interior_gain = smoothstep(3.0, 7.5, float(f)) * (1.0 - smoothstep(24.0, 29.0, float(f)))
    lip_gain = smoothstep(0.0, 1.5, float(f)) * (1.0 - smoothstep(27.5, 30.2, float(f)))
    if f == 0:
        lip_gain = 0.60

    afterglow = 0.45 if f == 30 else (0.18 if f == 29 else 0.0)

    return dict(
        height_scale=height_scale,
        open_amt=open_amt,
        shard_out=shard_out,
        shard_scale=shard_scale,
        flash_open=flash_open,
        flash_close=flash_close,
        vein_energy=vein_energy,
        interior_gain=interior_gain,
        lip_gain=lip_gain,
        afterglow=afterglow,
    )


def tear_contours(f, timing, n_pts=65):
    """Return left_pts, right_pts, spine_pts as lists of (x, y, z) in world space (Y=0)."""
    half_len = 0.97 * timing["height_scale"]
    max_half_w = 0.37 * timing["open_amt"]
    t_phase = f * 0.55

    left_pts = []
    right_pts = []
    spine_pts = []
    for i in range(n_pts):
        s = -1.0 + 2.0 * i / (n_pts - 1)
        # Sleek almond/eye-slash envelope tapering cleanly to dagger-sharp tips
        env = max(0.0, 1.0 - s * s) ** 1.18
        tip_pinch = max(0.0, 1.0 - s * s) ** 0.85
        z_local = s * half_len
        x_sp = (
            0.075 * math.sin(math.pi * s)
            + _sample_piecewise(SPINE_KNOTS, s) * tip_pinch * (0.45 + 0.55 * timing["height_scale"])
            + 0.010 * env * math.sin(s * 8.0 + t_phase)
        )
        jag_l = _sample_piecewise(LEFT_KNOTS, s) * env * (0.25 + 0.75 * timing["open_amt"])
        jag_r = _sample_piecewise(RIGHT_KNOTS, s) * env * (0.25 + 0.75 * timing["open_amt"])
        fl_l = 0.011 * env * math.sin(s * 12.0 - t_phase * 1.35) * timing["open_amt"]
        fl_r = 0.011 * env * math.cos(s * 10.5 + t_phase * 1.15) * timing["open_amt"]

        w_l = max(0.002 * env, max_half_w * env + jag_l + fl_l)
        w_r = max(0.002 * env, max_half_w * env + jag_r + fl_r)

        if i == 0 or i == n_pts - 1:
            w_l = 0.0
            w_r = 0.0

        xl, zl = rot_xz(x_sp - w_l, z_local)
        xr, zr = rot_xz(x_sp + w_r, z_local)
        xs, zs = rot_xz(x_sp, z_local)
        left_pts.append((xl, 0.0, zl))
        right_pts.append((xr, 0.0, zr))
        spine_pts.append((xs, 0.0, zs))
    return left_pts, right_pts, spine_pts


# ---------------------------------------------------------------------------
# Custom Cycles Shaders (color-disciplined for rich non-clipped Standard view!)
# ---------------------------------------------------------------------------
def holdout_material(name="reality_curtain"):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    ho = nt.nodes.new("ShaderNodeHoldout")
    nt.links.new(ho.outputs["Holdout"], out.inputs["Surface"])
    return m


def cosmic_backdrop_material(name="cosmic_backdrop", w_phase=0.0, strength=0.72):
    """Deep abyssal cosmic space shader with swirling dark-violet & teal galactic bands.

    Kept deliberately deep & high-contrast so volumetric nebula tendrils and twinkling
    3D stars pop dramatically inside the rift instead of blowing out to flat white!
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    # Swirling galactic nebula dust
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.noise_dimensions = "4D"
    n1.inputs["Scale"].default_value = 2.8
    n1.inputs["Detail"].default_value = 7.0
    n1.inputs["Roughness"].default_value = 0.62
    n1.inputs["Distortion"].default_value = 2.4
    n1.inputs["W"].default_value = w_phase
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.noise_dimensions = "4D"
    n2.inputs["Scale"].default_value = 6.2
    n2.inputs["Detail"].default_value = 6.0
    n2.inputs["Roughness"].default_value = 0.58
    n2.inputs["Distortion"].default_value = 1.6
    n2.inputs["W"].default_value = -w_phase * 1.15 + 3.1
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])

    # Multiply noise layers to carve dark deep-space lanes between bright cosmic filaments!
    mul_f = nt.nodes.new("ShaderNodeMath")
    mul_f.operation = "MULTIPLY"
    nt.links.new(n1.outputs["Fac"], mul_f.inputs[0])
    nt.links.new(n2.outputs["Fac"], mul_f.inputs[1])

    # Deep space palette: mostly midnight abyssal indigo with saturated royal violet & cyan veins
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "B_SPLINE"
    stops = [
        (0.00, (0.008, 0.002, 0.032, 1.0)),
        (0.22, (0.028, 0.006, 0.110, 1.0)),
        (0.36, (0.140, 0.018, 0.420, 1.0)),
        (0.50, (0.025, 0.460, 0.580, 1.0)),
        (0.64, (0.580, 0.070, 0.780, 1.0)),
        (0.80, (0.120, 0.850, 0.880, 1.0)),
    ]
    cr.color_ramp.elements[0].position, cr.color_ramp.elements[0].color = stops[0]
    cr.color_ramp.elements[1].position, cr.color_ramp.elements[1].color = stops[-1]
    for pos, col in stops[1:-1]:
        e = cr.color_ramp.elements.new(pos)
        e.color = col
    nt.links.new(mul_f.outputs["Value"], cr.inputs["Fac"])

    # Pinpoint deep-space star dust via Voronoi F1
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.voronoi_dimensions = "3D"
    vor.inputs["Scale"].default_value = 28.0
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
    star_mr = nt.nodes.new("ShaderNodeMapRange")
    star_mr.clamp = True
    star_mr.inputs["From Min"].default_value = 0.0
    star_mr.inputs["From Max"].default_value = 0.085
    star_mr.inputs["To Min"].default_value = 1.8
    star_mr.inputs["To Max"].default_value = 0.0
    nt.links.new(vor.outputs["Distance"], star_mr.inputs["Value"])

    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.blend_type = "ADD"
    mix_col.inputs[0].default_value = 1.0
    nt.links.new(cr.outputs["Color"], mix_col.inputs[6])
    star_col = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(star_mr.outputs["Result"], star_col.inputs["Red"])
    nt.links.new(star_mr.outputs["Result"], star_col.inputs["Green"])
    nt.links.new(star_mr.outputs["Result"], star_col.inputs["Blue"])
    nt.links.new(star_col.outputs["Color"], mix_col.inputs[7])

    nt.links.new(mix_col.outputs[2], em.inputs["Color"])
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m, n1, n2, em


def tune_volumetric_nebula(mat, d_min=0.48, d_max=0.84, col_hot=None):
    """Tighten filament contrast & keep volumetric nebula richly saturated (no white-out!)."""
    nt = mat.node_tree
    for n in nt.nodes:
        if n.type == "MAP_RANGE" and abs(n.inputs["From Min"].default_value - 0.34) < 0.05:
            n.inputs["From Min"].default_value = d_min
            n.inputs["From Max"].default_value = d_max
        elif n.type == "VALTORGB" and col_hot is not None:
            n.color_ramp.elements[-1].color = (*col_hot, 1.0)


def space_glass_shard_material(name, tint, rim_col, rim_strength=2.4, ior=1.64, dispersion=0.078):
    """Dark obsidian-crystal dispersive glass shard with razor-bright neon Fresnel edges."""
    m = A.dispersive_glass_material(
        name,
        tint=tint,
        ior=ior,
        dispersion=dispersion,
        rough=0.015,
        rim_glow=rim_col,
        rim_strength=rim_strength,
        thin_film=520.0,
    )
    nt = m.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    prev_sock = out.inputs["Surface"].links[0].from_socket

    # Very dark deep amethyst/cyan crystal body tint + blazing sharp grazing Fresnel rim!
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.36
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 3.0
    nt.links.new(lw.outputs["Facing"], pw.inputs[0])

    mul_e = nt.nodes.new("ShaderNodeMath")
    mul_e.operation = "MULTIPLY"
    mul_e.inputs[1].default_value = rim_strength * 0.95
    nt.links.new(pw.outputs["Value"], mul_e.inputs[0])

    em_edge = nt.nodes.new("ShaderNodeEmission")
    em_edge.inputs["Color"].default_value = (*rim_col, 1.0)
    nt.links.new(mul_e.outputs["Value"], em_edge.inputs["Strength"])

    em_tint = nt.nodes.new("ShaderNodeEmission")
    em_tint.inputs["Color"].default_value = (tint[0] * 0.25, tint[1] * 0.12, tint[2] * 0.42, 1.0)
    em_tint.inputs["Strength"].default_value = 0.22

    add_body = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(prev_sock, add_body.inputs[0])
    nt.links.new(em_tint.outputs["Emission"], add_body.inputs[1])

    add_rim = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(add_body.outputs["Shader"], add_rim.inputs[0])
    nt.links.new(em_edge.outputs["Emission"], add_rim.inputs[1])

    nt.links.new(add_rim.outputs["Shader"], out.inputs["Surface"])
    return m


# ---------------------------------------------------------------------------
# Procedural Geometry Builders
# ---------------------------------------------------------------------------
def build_holdout_curtain(name, mat, left_pts, right_pts, open_hole=True):
    """Build a large Y=0 plane with an exact jagged cutout matching left_pts & right_pts."""
    bm = bmesh.new()
    s = 4.2
    if not open_hole or len(left_pts) < 3:
        v0 = bm.verts.new((-s, 0.0, -s))
        v1 = bm.verts.new((s, 0.0, -s))
        v2 = bm.verts.new((s, 0.0, s))
        v3 = bm.verts.new((-s, 0.0, s))
        bm.faces.new((v0, v1, v2, v3))
        return A.mesh_object(name, bm, mat, smooth=False)

    hole_pts = [left_pts[0]]
    for p in right_pts[1:-1]:
        hole_pts.append(p)
    hole_pts.append(left_pts[-1])
    for p in reversed(left_pts[1:-1]):
        hole_pts.append(p)

    inner_v = [bm.verts.new((p[0], 0.0, p[2])) for p in hole_pts]
    outer_v = []
    cx = sum(p[0] for p in hole_pts) / len(hole_pts)
    cz = sum(p[2] for p in hole_pts) / len(hole_pts)
    n = len(hole_pts)
    for i, p in enumerate(hole_pts):
        dx = p[0] - cx
        dz = p[2] - cz
        d = math.hypot(dx, dz)
        if d < 1e-5:
            ang = 2.0 * math.pi * i / n
            dx, dz = math.cos(ang), math.sin(ang)
        else:
            dx, dz = dx / d, dz / d
        outer_v.append(bm.verts.new((cx + dx * 4.5, 0.0, cz + dz * 4.5)))

    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((inner_v[i], outer_v[i], outer_v[ni], inner_v[ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=False)


def build_glass_shard(name, mat, seed, size=0.13):
    """Build a thin, jagged, faceted crystalline splinter with sharp bevelled ridges."""
    rng = random.Random(seed)
    bm = bmesh.new()
    sides = rng.choice([4, 5, 5, 6])
    aspect = rng.uniform(1.45, 2.45)
    thick = size * rng.uniform(0.16, 0.28)
    angles = [2.0 * math.pi * i / sides + rng.uniform(-0.26, 0.26) for i in range(sides)]

    front_v = []
    back_v = []
    for a in angles:
        rad = size * rng.uniform(0.62, 1.24)
        px = rad * math.cos(a)
        pz = rad * aspect * math.sin(a)
        front_v.append(bm.verts.new((px, -thick * 0.5, pz)))
        back_v.append(bm.verts.new((px * 0.86, thick * 0.5, pz * 0.86)))

    cf = bm.verts.new((rng.uniform(-0.02, 0.02), -thick * 1.25, rng.uniform(-0.02, 0.02)))
    cb = bm.verts.new((rng.uniform(-0.02, 0.02), thick * 1.25, rng.uniform(-0.02, 0.02)))

    for i in range(sides):
        ni = (i + 1) % sides
        bm.faces.new((front_v[i], front_v[ni], cf))
        bm.faces.new((back_v[ni], back_v[i], cb))
        bm.faces.new((front_v[i], back_v[i], back_v[ni], front_v[ni]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=size * 0.036, segments=1, affect="EDGES")
    return A.mesh_object(name, bm, mat, smooth=False)


def build_four_point_star_cloud(name, mat, stars):
    """Crisp 3D 4-point diamond cross-stars [(x, y, z, r), ...] for hero interior glints."""
    bm = bmesh.new()
    for x, y, z, r in stars:
        if r <= 1e-5:
            continue
        t = r * 0.22
        dy = r * 0.22
        cf = bm.verts.new((x, y - dy, z))
        cb = bm.verts.new((x, y + dy, z))
        ring = [
            bm.verts.new((x + r * 1.55, y, z)),
            bm.verts.new((x + t, y, z + t)),
            bm.verts.new((x, y, z + r * 1.85)),
            bm.verts.new((x - t, y, z + t)),
            bm.verts.new((x - r * 1.55, y, z)),
            bm.verts.new((x - t, y, z - t)),
            bm.verts.new((x, y, z - r * 1.85)),
            bm.verts.new((x + t, y, z - t)),
        ]
        n = len(ring)
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((ring[i], ring[ni], cf))
            bm.faces.new((ring[ni], ring[i], cb))
    return A.mesh_object(name, bm, mat, smooth=False)


def generate_lightning_branch(start, direction, length, segs, jitter, seed):
    """Create a crisp jagged 3D reality-fracture lightning polyline."""
    rng = random.Random(seed)
    dx, dy, dz = direction
    dlen = max(1e-5, math.sqrt(dx * dx + dy * dy + dz * dz))
    dx, dy, dz = dx / dlen, dy / dlen, dz / dlen
    px, pz = -dz, dx
    pts = []
    radii = []
    for i in range(segs + 1):
        u = i / segs
        off = rng.uniform(-jitter, jitter) * math.sin(math.pi * u) if 0 < i < segs else 0.0
        oy = rng.uniform(-jitter * 0.2, jitter * 0.2) * math.sin(math.pi * u) if 0 < i < segs else 0.0
        x = start[0] + dx * length * u + px * off
        y = start[1] + dy * length * u + oy
        z = start[2] + dz * length * u + pz * off
        rr = math.hypot(x, z)
        if rr > 0.96:
            sc = 0.96 / rr
            x *= sc
            z *= sc
        pts.append((x, y, z))
        radii.append(max(0.14, (1.0 - u) ** 0.72))
    return pts, radii


# ---------------------------------------------------------------------------
# Persistent deterministic populations
# ---------------------------------------------------------------------------
def init_populations():
    rng = random.Random(7709)

    # Interior 3D deep-space stars (white, gold, teal + 12 crisp 4-point hero stars)
    stars_white, stars_gold, stars_teal, hero_stars = [], [], [], []
    for i in range(82):
        sx = rng.uniform(-0.36, 0.36)
        sz = rng.uniform(-0.88, 0.88)
        wx, wz = rot_xz(sx, sz)
        wy = rng.uniform(0.16, 1.25)
        r = rng.uniform(0.011, 0.024)
        ph = rng.uniform(0.0, 2.0 * math.pi)
        freq = rng.uniform(0.45, 1.15)
        vx = rng.uniform(-0.0022, 0.0022)
        vz = rng.uniform(-0.0028, 0.0028)
        item = (wx, wy, wz, r, ph, freq, vx, vz)
        if i < 12:
            hero_stars.append((wx, wy * 0.68, wz, rng.uniform(0.032, 0.056), ph, freq * 0.85, i % 3))
        elif i % 3 == 0:
            stars_gold.append(item)
        elif i % 3 == 1:
            stars_teal.append(item)
        else:
            stars_white.append(item)

    # 12 floating shattered space-glass shards peeling from left & right lips
    shards = []
    for i in range(12):
        side = -1.0 if i % 2 == 0 else 1.0
        s_pos = -0.78 + 1.56 * ((i // 2) + 0.38 + rng.uniform(-0.16, 0.16)) / 6.0
        s_pos = max(-0.82, min(0.82, s_pos))
        ox_l, oz_l = rot_xz(side * 0.14, s_pos * 0.86)
        out_r = rng.uniform(0.24, 0.44)
        tx_l, tz_l = rot_xz(side * (0.40 + out_r), s_pos * 0.94 + rng.uniform(-0.09, 0.09))
        rr = math.hypot(tx_l, tz_l)
        if rr > 0.93:
            sc = 0.93 / rr
            tx_l *= sc
            tz_l *= sc
        shards.append(dict(
            seed=500 + i * 37,
            side=side,
            size=rng.uniform(0.068, 0.122),
            origin=(ox_l, -0.04, oz_l),
            target=(tx_l, -rng.uniform(0.14, 0.48), tz_l),
            rot0=(rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0, 6.28)),
            spin=(rng.uniform(-0.18, 0.18), rng.uniform(-0.22, 0.22), rng.uniform(-0.16, 0.16)),
            bob_ph=rng.uniform(0, 6.28),
            is_teal=(i % 3 == 0),
        ))

    # Streaming edge micro-sparks & energy motes (64 motes)
    sparks = []
    for i in range(64):
        side = -1.0 if i % 2 == 0 else 1.0
        s0 = rng.uniform(-0.90, 0.90)
        sparks.append(dict(
            side=side,
            s0=s0,
            offset_r=rng.uniform(0.03, 0.38),
            drift_x=side * rng.uniform(0.008, 0.028),
            drift_z=rng.uniform(-0.014, 0.026),
            y=-rng.uniform(0.05, 0.42),
            size=rng.uniform(0.011, 0.025),
            ph=rng.uniform(0, 6.28),
            life_shift=rng.uniform(0.0, 1.0),
            kind=i % 3,
        ))

    # Branching reality-fracture veins radiating from razor tips & sharp jagged vertices
    veins = [
        (0.95, 0.0, 26.0, 0.36, 901),
        (0.92, 0.0, -34.0, 0.30, 902),
        (-0.95, 0.0, 152.0, 0.36, 903),
        (-0.90, 0.0, -146.0, 0.30, 904),
        (0.42, -1.0, 122.0, 0.32, 905),
        (-0.30, -1.0, 228.0, 0.30, 906),
        (0.26, 1.0, 56.0, 0.34, 907),
        (-0.44, 1.0, -54.0, 0.32, 908),
    ]
    return dict(
        stars_white=stars_white,
        stars_gold=stars_gold,
        stars_teal=stars_teal,
        hero_stars=hero_stars,
        shards=shards,
        sparks=sparks,
        veins=veins,
    )


def remove_objects(objs):
    for o in objs:
        if o is None:
            continue
        data = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        if data is not None and data.users == 0:
            if isinstance(data, bpy.types.Mesh):
                bpy.data.meshes.remove(data)
            elif isinstance(data, bpy.types.Curve):
                bpy.data.curves.remove(data)


def main():
    out_dir, res, samples, frames = parse_args()
    os.makedirs(out_dir, exist_ok=True)
    t_start = time.time()

    sc, dev = A.reset_scene(
        res_x=res,
        res_y=res,
        samples=samples,
        transparent_glass=True,
        max_bounces=10,
        volume_bounces=4,
        exposure=0.0,
    )
    A.arcane_world("add")

    # Camera: half-width at Y=0 is 1.26 -> world r=1.0 is ~0.79 of frame radius (zero clipping!)
    A.setup_camera((0.0, -5.6, 0.0), (0.0, 0.0, 0.0), lens=80.0)

    # Crisp specular highlight lights ONLY illuminating the dispersive glass shards
    A.point_light("shard_glint_gold", (-1.8, -2.5, 1.9), 340.0, (1.0, 0.85, 0.45), radius=0.03)
    A.point_light("shard_glint_teal", (2.1, -2.3, -1.3), 320.0, (0.05, 0.98, 0.92), radius=0.03)
    A.point_light("shard_glint_orchid", (0.2, -3.0, 2.2), 290.0, (0.98, 0.18, 1.0), radius=0.05)

    # Materials (calibrated for rich saturated neon color without Standard view white-out!)
    mat_holdout = holdout_material()
    mat_backdrop, bg_n1, bg_n2, bg_em = cosmic_backdrop_material(w_phase=0.0, strength=0.72)

    # Twin swirling 3D volumetric nebula pockets: crisp wispy tendrils over deep starry cosmos!
    mat_neb_teal, neb_teal_noise = A.volumetric_nebula_material(
        "nebula_teal",
        col_a=(0.16, 0.02, 0.55),
        col_b=(0.02, 0.88, 0.85),
        density=1.45,
        emission_strength=2.15,
        scale=3.4,
        detail=6.5,
        w_phase=0.0,
        radius=1.0,
    )
    tune_volumetric_nebula(mat_neb_teal, d_min=0.49, d_max=0.83, col_hot=(0.35, 0.98, 1.0))

    mat_neb_mag, neb_mag_noise = A.volumetric_nebula_material(
        "nebula_magenta",
        col_a=(0.14, 0.01, 0.42),
        col_b=(0.88, 0.08, 0.98),
        density=1.25,
        emission_strength=1.85,
        scale=4.2,
        detail=6.0,
        w_phase=1.7,
        radius=1.0,
    )
    tune_volumetric_nebula(mat_neb_mag, d_min=0.51, d_max=0.85, col_hot=(1.0, 0.42, 1.0))

    # Plasma lip shaders: razor white-hot inner wire + saturated neon orchid/magenta plasma sheath
    mat_lip_core = A.emissive_material(
        "lip_core",
        color=(1.0, 0.94, 1.0),
        strength=3.6,
        rim_color=(0.95, 0.14, 1.0),
        rim_strength=1.8,
    )
    mat_lip_outer = A.emissive_material(
        "lip_outer",
        color=(0.88, 0.07, 1.0),
        strength=1.45,
        rim_color=(0.36, 0.04, 0.92),
        rim_strength=0.65,
        falloff_power=2.2,
        alpha_fade=True,
    )
    # Electric arcane-teal outer crackles & cross-chasm arcs
    mat_arc_teal = A.emissive_material(
        "arc_teal",
        color=(0.75, 1.0, 0.98),
        strength=3.4,
        rim_color=(0.02, 0.92, 0.88),
        rim_strength=1.8,
    )
    mat_vein = A.emissive_material(
        "fracture_vein",
        color=(0.65, 1.0, 0.98),
        strength=2.9,
        rim_color=(0.04, 0.88, 0.85),
        rim_strength=1.5,
    )
    mat_flash = A.emissive_material(
        "rift_flash",
        color=(0.92, 1.0, 1.0),
        strength=4.5,
        rim_color=(0.05, 0.92, 0.90),
        rim_strength=1.9,
        falloff_power=2.1,
        alpha_fade=True,
    )
    mat_afterglow = A.emissive_material(
        "afterglow",
        color=(0.68, 0.14, 1.0),
        strength=1.4,
        rim_color=(0.04, 0.78, 0.75),
        rim_strength=0.6,
        falloff_power=2.3,
        alpha_fade=True,
    )

    # Star & spark shaders (bright saturated jewels that sparkle over deep space!)
    mat_star_white = A.emissive_material("star_white", (1.0, 0.98, 1.0), strength=4.2)
    mat_star_gold = A.emissive_material("star_gold", (1.0, 0.72, 0.08), strength=3.4)
    mat_star_teal = A.emissive_material("star_teal", (0.06, 0.98, 0.92), strength=3.4)
    mat_spark_orchid = A.emissive_material("spark_orchid", (0.94, 0.16, 1.0), strength=2.6)

    # Dark iridescent dispersive space-glass shards (blazing magenta & electric teal edges!)
    mat_shard_orchid = space_glass_shard_material(
        "shard_orchid",
        tint=(0.75, 0.25, 1.0),
        rim_col=(1.0, 0.10, 0.98),
        rim_strength=2.6,
        ior=1.66,
        dispersion=0.080,
    )
    mat_shard_teal = space_glass_shard_material(
        "shard_teal",
        tint=(0.15, 0.85, 1.0),
        rim_col=(0.02, 0.98, 0.90),
        rim_strength=2.6,
        ior=1.62,
        dispersion=0.075,
    )

    # Curved deep-space cosmic backdrop dish behind Y=0
    bm_bg = bmesh.new()
    segs_u, segs_v = 24, 24
    grid_v = []
    for iu in range(segs_u + 1):
        u = -1.5 + 3.0 * iu / segs_u
        row = []
        for iv in range(segs_v + 1):
            v = -1.7 + 3.4 * iv / segs_v
            y = 1.72 - 0.14 * (u * u * 0.4 + v * v * 0.25)
            row.append(bm_bg.verts.new((u, y, v)))
        grid_v.append(row)
    for iu in range(segs_u):
        for iv in range(segs_v):
            bm_bg.faces.new((
                grid_v[iu][iv], grid_v[iu + 1][iv],
                grid_v[iu + 1][iv + 1], grid_v[iu][iv + 1],
            ))
    backdrop_obj = A.mesh_object("cosmic_backdrop", bm_bg, mat_backdrop, smooth=True)

    # Two volumetric nebula ellipsoids inside the cosmic pocket (strictly behind Y=0.14)
    neb_teal_obj = A.add_sphere("nebula_teal_vol", mat_neb_teal, 1.0, loc=(-0.05, 0.68, 0.08), segs=24)
    neb_teal_obj.scale = (0.58, 0.46, 1.12)
    neb_teal_obj.rotation_euler = (0.0, -RIFT_TILT, 0.0)

    neb_mag_obj = A.add_sphere("nebula_mag_vol", mat_neb_mag, 1.0, loc=(0.08, 0.94, -0.08), segs=24)
    neb_mag_obj.scale = (0.55, 0.44, 1.06)
    neb_mag_obj.rotation_euler = (0.0, -RIFT_TILT, 0.0)

    pops = init_populations()
    shard_objs = []
    for idx, sd in enumerate(pops["shards"]):
        mat = mat_shard_teal if sd["is_teal"] else mat_shard_orchid
        o = build_glass_shard("shard_%02d" % idx, mat, sd["seed"], size=sd["size"])
        shard_objs.append(o)

    def set_mat_emission(mat, scale):
        for node in mat.node_tree.nodes:
            if node.type == "EMISSION":
                if not node.inputs["Strength"].is_linked:
                    base = node.get("_base_str", None)
                    if base is None:
                        base = float(node.inputs["Strength"].default_value)
                        node["_base_str"] = base
                    node.inputs["Strength"].default_value = base * scale
            elif node.type == "MAP_RANGE":
                bmin = node.get("_bmin", None)
                bmax = node.get("_bmax", None)
                if bmin is None:
                    bmin = float(node.inputs["To Min"].default_value)
                    bmax = float(node.inputs["To Max"].default_value)
                    node["_bmin"] = bmin
                    node["_bmax"] = bmax
                node.inputs["To Min"].default_value = bmin * scale
                node.inputs["To Max"].default_value = bmax * scale

    print(
        "dimensional_rift: device=%s res=%d samples=%d frames=%d" % (dev, res, samples, len(frames)),
        flush=True,
    )

    with A.GPUSlot(2):
        for f in frames:
            t_f = time.time()
            tm = rift_timing(f)
            dynamic_objs = []

            w_t = f * 0.115
            bg_n1.inputs["W"].default_value = w_t
            bg_n2.inputs["W"].default_value = -w_t * 1.2 + 3.1
            bg_em.inputs["Strength"].default_value = 0.72 * tm["interior_gain"]
            backdrop_obj.location = (0.04 * math.sin(f * 0.18), 0.0, 0.05 * math.cos(f * 0.15))

            neb_teal_noise.inputs["W"].default_value = w_t * 1.35
            neb_mag_noise.inputs["W"].default_value = 1.7 - w_t * 1.1
            hide_int = (tm["interior_gain"] < 0.02)
            neb_teal_obj.hide_render = hide_int
            neb_mag_obj.hide_render = hide_int
            backdrop_obj.hide_render = hide_int

            for mat_n, base_em in ((mat_neb_teal, 2.15), (mat_neb_mag, 1.85)):
                for n in mat_n.node_tree.nodes:
                    if n.type == "MATH" and n.operation == "MULTIPLY":
                        if n.get("_is_em", None) is None:
                            n["_is_em"] = bool(
                                n.outputs[0].links and n.outputs[0].links[0].to_socket.name == "Emission Strength"
                            )
                        if n["_is_em"]:
                            n.inputs[1].default_value = base_em * tm["interior_gain"]

            open_hole = tm["height_scale"] > 0.05 and tm["open_amt"] > 0.04 and tm["interior_gain"] > 0.02
            left_pts, right_pts, spine_pts = tear_contours(f, tm, n_pts=65)
            curtain = build_holdout_curtain("curtain_f", mat_holdout, left_pts, right_pts, open_hole=open_hole)
            dynamic_objs.append(curtain)

            # Interior 3D twinkling starfield (visible strictly through open tear hole!)
            if open_hole:
                def _eval_stars(src):
                    pts = []
                    for wx, wy, wz, r, ph, freq, vx, vz in src:
                        tw = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(ph + f * freq))
                        pts.append((wx + vx * f, wy, wz + vz * f, r * tw * tm["interior_gain"]))
                    return pts

                dynamic_objs.append(A.add_spark_cloud("stars_w", mat_star_white, _eval_stars(pops["stars_white"])))
                dynamic_objs.append(A.add_spark_cloud("stars_g", mat_star_gold, _eval_stars(pops["stars_gold"])))
                dynamic_objs.append(A.add_spark_cloud("stars_t", mat_star_teal, _eval_stars(pops["stars_teal"])))

                hero_g, hero_t, hero_w = [], [], []
                for wx, wy, wz, r, ph, freq, kind in pops["hero_stars"]:
                    tw = 0.55 + 0.45 * math.sin(ph + f * freq)
                    item = (wx, wy, wz, r * tw * tm["interior_gain"])
                    if kind == 0:
                        hero_g.append(item)
                    elif kind == 1:
                        hero_t.append(item)
                    else:
                        hero_w.append(item)
                if hero_g:
                    dynamic_objs.append(build_four_point_star_cloud("hero_g", mat_star_gold, hero_g))
                if hero_t:
                    dynamic_objs.append(build_four_point_star_cloud("hero_t", mat_star_teal, hero_t))
                if hero_w:
                    dynamic_objs.append(build_four_point_star_cloud("hero_w", mat_star_white, hero_w))

            # Glowing jagged plasma lips (sleek white-hot core + rich magenta sheath + electric teal crackles)
            if tm["lip_gain"] > 0.02 and tm["height_scale"] > 0.04:
                set_mat_emission(mat_lip_core, tm["lip_gain"])
                set_mat_emission(mat_lip_outer, tm["lip_gain"])
                set_mat_emission(mat_arc_teal, tm["lip_gain"])

                l_front = [(p[0], -0.028, p[2]) for p in left_pts]
                r_front = [(p[0], -0.028, p[2]) for p in right_pts]
                l_aura = [(p[0], -0.010, p[2]) for p in left_pts]
                r_aura = [(p[0], -0.010, p[2]) for p in right_pts]

                core_r = 0.014 + 0.008 * tm["open_amt"]
                aura_r = 0.040 + 0.020 * tm["open_amt"]
                dynamic_objs.append(A.add_tube_curve("lip_l_core", mat_lip_core, l_front, radius=core_r, taper_ends=True))
                dynamic_objs.append(A.add_tube_curve("lip_r_core", mat_lip_core, r_front, radius=core_r, taper_ends=True))
                dynamic_objs.append(A.add_tube_curve("lip_l_aura", mat_lip_outer, l_aura, radius=aura_r, taper_ends=True))
                dynamic_objs.append(A.add_tube_curve("lip_r_aura", mat_lip_outer, r_aura, radius=aura_r, taper_ends=True))

                # Dancing electric arcane-teal crackle arcs hugging the outer tear edges
                rng_arc = random.Random(1200 + f * 31)
                for side_idx, lip in enumerate((left_pts, right_pts)):
                    arc_pts = []
                    arc_r = []
                    n_l = len(lip)
                    side_sign = -1.0 if side_idx == 0 else 1.0
                    for i in range(0, n_l, 2):
                        p = lip[i]
                        u = i / (n_l - 1)
                        jitter = 0.055 * math.sin(math.pi * u) * (0.45 + 0.55 * tm["open_amt"])
                        # Bias crackle slightly outside the magenta lip so teal reads cleanly!
                        out_off_x, out_off_z = rot_xz(side_sign * 0.038 * math.sin(math.pi * u), 0.0)
                        ax = p[0] + out_off_x + rng_arc.uniform(-jitter, jitter)
                        az = p[2] + out_off_z + rng_arc.uniform(-jitter * 0.5, jitter * 0.5)
                        ay = -0.048 - rng_arc.uniform(0.0, 0.04) * math.sin(math.pi * u)
                        arc_pts.append((ax, ay, az))
                        arc_r.append(math.sin(math.pi * u) ** 0.55 * rng_arc.uniform(0.60, 1.25))
                    dynamic_objs.append(
                        A.add_tube_curve("arc_teal_%d" % side_idx, mat_arc_teal, arc_pts, radius=0.014, radii=arc_r)
                    )

                # Electric teal bridge arcs snapping near the narrow tips
                if 5 <= f <= 26:
                    idx_top = int(len(left_pts) * (0.78 + 0.08 * math.sin(f * 1.1)))
                    idx_bot = int(len(left_pts) * (0.18 + 0.08 * math.cos(f * 0.9)))
                    for b_i, idx in enumerate((idx_top, idx_bot)):
                        pa = left_pts[idx]
                        pb = right_pts[idx]
                        b_pts = []
                        b_rad = []
                        segs = 9
                        for k in range(segs + 1):
                            u = k / segs
                            bx = pa[0] * (1.0 - u) + pb[0] * u
                            bz = pa[2] * (1.0 - u) + pb[2] * u + rng_arc.uniform(-0.045, 0.045) * math.sin(math.pi * u)
                            by = -0.055 - 0.03 * math.sin(math.pi * u)
                            b_pts.append((bx, by, bz))
                            b_rad.append(0.55 + 0.55 * math.sin(math.pi * u))
                        dynamic_objs.append(
                            A.add_tube_curve("bridge_%d" % b_i, mat_arc_teal, b_pts, radius=0.011, radii=b_rad)
                        )

            # Branching reality-fracture lightning veins radiating from tips & lip vertices
            if tm["vein_energy"] > 0.06 and tm["height_scale"] > 0.15:
                set_mat_emission(mat_vein, tm["vein_energy"] * 1.15)
                for vi, (s_anc, side, ang_deg, vlen, vseed) in enumerate(pops["veins"]):
                    idx = max(0, min(len(left_pts) - 1, int((s_anc + 1.0) * 0.5 * (len(left_pts) - 1))))
                    if side < 0:
                        anc = left_pts[idx]
                    elif side > 0:
                        anc = right_pts[idx]
                    else:
                        anc = spine_pts[idx]
                    ang = math.radians(ang_deg) + RIFT_TILT
                    dir_v = (math.cos(ang), -0.08, math.sin(ang))
                    cur_len = vlen * (0.50 + 0.60 * tm["vein_energy"]) * tm["height_scale"]
                    vpts, vrad = generate_lightning_branch(
                        (anc[0], -0.042, anc[2]), dir_v, cur_len, segs=8, jitter=0.048, seed=vseed + (f // 2) * 17
                    )
                    dynamic_objs.append(
                        A.add_tube_curve(
                            "vein_%d" % vi, mat_vein, vpts,
                            radius=0.018 * (0.75 + 0.35 * tm["vein_energy"]), radii=vrad,
                        )
                    )

            # Update 12 floating shattered space-glass shards
            for idx, (sd, obj) in enumerate(zip(pops["shards"], shard_objs)):
                if tm["shard_scale"] < 0.02:
                    obj.hide_render = True
                    continue
                obj.hide_render = False
                u_out = tm["shard_out"]
                ox, oy, oz = sd["origin"]
                tx, ty, tz = sd["target"]
                swirl_ang = 0.0
                if f > 22:
                    swirl_ang = smoothstep(22.0, 29.0, float(f)) * 1.45 * sd["side"]
                bx = ox + (tx - ox) * u_out
                by = oy + (ty - oy) * u_out
                bz = oz + (tz - oz) * u_out
                if abs(swirl_ang) > 1e-4:
                    cs, sn = math.cos(swirl_ang), math.sin(swirl_ang)
                    bx, bz = bx * cs - bz * sn, bx * sn + bz * cs
                bob = 0.028 * math.sin(f * 0.42 + sd["bob_ph"]) * u_out
                obj.location = (bx, by, bz + bob)
                sc_s = tm["shard_scale"]
                obj.scale = (sc_s, sc_s, sc_s)
                r0 = sd["rot0"]
                sp = sd["spin"]
                obj.rotation_euler = (r0[0] + sp[0] * f, r0[1] + sp[1] * f, r0[2] + sp[2] * f)

            # Micro-sparks & energy motes streaming along tear edges
            if tm["lip_gain"] > 0.05 or tm["flash_close"] > 0.05:
                sp_gold, sp_teal, sp_orch = [], [], []
                for sp in pops["sparks"]:
                    age = ((f / 14.0) + sp["life_shift"]) % 1.0
                    env_sp = math.sin(math.pi * age) ** 0.75
                    s_cur = max(-0.92, min(0.92, sp["s0"] + sp["drift_z"] * age * 10.0))
                    idx = max(0, min(len(left_pts) - 1, int((s_cur + 1.0) * 0.5 * (len(left_pts) - 1))))
                    base_p = left_pts[idx] if sp["side"] < 0 else right_pts[idx]
                    suck = smoothstep(23.5, 29.2, float(f))
                    px = (base_p[0] + sp["drift_x"] * age * 14.0 + sp["side"] * sp["offset_r"] * age) * (1.0 - suck * 0.88)
                    pz = (base_p[2] + sp["drift_z"] * age * 8.0) * (1.0 - suck * 0.85)
                    rr = math.hypot(px, pz)
                    if rr > 0.95:
                        sc_r = 0.95 / rr
                        px *= sc_r
                        pz *= sc_r
                    tw = 0.55 + 0.45 * math.sin(sp["ph"] + f * 1.4)
                    rad = sp["size"] * env_sp * tw * max(tm["lip_gain"], tm["flash_close"])
                    item = (px, sp["y"], pz, rad)
                    if sp["kind"] == 0:
                        sp_gold.append(item)
                    elif sp["kind"] == 1:
                        sp_teal.append(item)
                    else:
                        sp_orch.append(item)
                dynamic_objs.append(A.add_spark_cloud("sparks_gold", mat_star_gold, sp_gold))
                dynamic_objs.append(A.add_spark_cloud("sparks_teal", mat_star_teal, sp_teal))
                dynamic_objs.append(A.add_spark_cloud("sparks_orch", mat_spark_orchid, sp_orch))

            # Blinding needle-crack opening flash (frames 0..4, aligned strictly along tear axis!)
            if tm["flash_open"] > 0.04:
                set_mat_emission(mat_flash, tm["flash_open"] * 1.15)
                fl_s = 0.045 + 0.095 * tm["flash_open"]
                needle = A.add_sphere("open_flash_needle", mat_flash, 1.0, loc=(0.0, -0.09, 0.0), segs=20)
                needle.scale = (fl_s * 0.42, fl_s * 0.25, 0.44 + 0.50 * tm["height_scale"])
                needle.rotation_euler = (0.0, -RIFT_TILT, 0.0)
                dynamic_objs.append(needle)
                star_fl = build_four_point_star_cloud(
                    "open_flash_star", mat_star_white, [(0.0, -0.14, 0.0, 0.26 * tm["flash_open"])]
                )
                dynamic_objs.append(star_fl)

            # Sharp closing flash (frames 27..30)
            if tm["flash_close"] > 0.04:
                set_mat_emission(mat_flash, tm["flash_close"] * 1.2)
                cs = 0.12 + 0.22 * tm["flash_close"]
                c_orb = A.add_sphere("close_flash_orb", mat_flash, cs, loc=(0.0, -0.10, 0.0), segs=20)
                dynamic_objs.append(c_orb)
                c_star = build_four_point_star_cloud(
                    "close_flash_star", mat_star_teal, [(0.0, -0.15, 0.0, 0.42 * tm["flash_close"])]
                )
                dynamic_objs.append(c_star)

            # Soft dying afterglow ember on frame 30
            if tm["afterglow"] > 0.02:
                set_mat_emission(mat_afterglow, tm["afterglow"])
                ag = A.add_sphere("afterglow_orb", mat_afterglow, 0.15 * tm["afterglow"] + 0.04, loc=(0.0, -0.06, 0.0), segs=16)
                ag.scale = (0.55, 0.45, 1.35)
                ag.rotation_euler = (0.0, -RIFT_TILT, 0.0)
                dynamic_objs.append(ag)

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("dimensional_rift f%02d done in %.2fs" % (f, time.time() - t_f), flush=True)

            remove_objects(dynamic_objs)

    print("dimensional_rift total=%.2fs" % (time.time() - t_start), flush=True)


if __name__ == "__main__":
    main()
