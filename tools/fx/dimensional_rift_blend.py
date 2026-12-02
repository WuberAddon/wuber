"""Wuber Arcane FX Pack — Item 2: Dimensional Rift (Round 2, 32-frame ADD sequence).

A violent, razor-sharp jagged tear ripped open through reality:
- Steeply angled lightning-crack fracture with curling high-energy plasma lips
  (white-hot core -> electric magenta/violet -> warm gold & arcane teal flares)
- High-contrast stark dark void interior (near-black negative space in ADD mode)
  punctuated ONLY by crisp pinpoint distant stars and whisper-faint deep indigo
  nebula tendrils — unmistakably a hole into deep space, never a solid crystal
- Translucent volumetric-style light shafts pouring outward from the torn edges
- Small razor-sharp dark-reflective dispersive space-glass splinters & embers
  peeling off the curled lips
- Dramatic bottom-to-top zipper heal (f21..f29) sealing cleanly to zero by f31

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
RIFT_TILT = math.radians(-12.0)  # violent near-vertical lightning slash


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
    res = int(pos[1]) if len(pos) > 1 else 448
    samples = int(pos[2]) if len(pos) > 2 else 160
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


def ease_out_back(t, k=1.25):
    t = max(0.0, min(1.0, t)) - 1.0
    return 1.0 + (k + 1.0) * (t ** 3) + k * (t ** 2)


def rot_xz(x, z, ang=RIFT_TILT):
    c, s = math.cos(ang), math.sin(ang)
    return x * c - z * s, x * s + z * c


# ---------------------------------------------------------------------------
# Violent jagged lightning-crack spine & asymmetric torn-edge contours
# ---------------------------------------------------------------------------
def _fracture_profile():
    """Sharp lightning-bolt zigzag spine so the split reads as a torn fracture, not an oval."""
    # Hand-sculpted dramatic fracture kinks along s in [-1, 1] (17 knots)
    spine_k = [
        0.000, -0.028, 0.055, -0.042, 0.085, 0.025, -0.095, -0.030,
        0.070, 0.092, -0.068, 0.038, -0.088, 0.048, -0.036, 0.022, 0.000,
    ]
    rng = random.Random(202699)
    left_k = [0.0] + [rng.uniform(-0.026, 0.032) for _ in range(15)] + [0.0]
    right_k = [0.0] + [rng.uniform(-0.026, 0.032) for _ in range(15)] + [0.0]
    left_k[5] += 0.034
    left_k[11] -= 0.028
    right_k[6] -= 0.024
    right_k[9] += 0.038
    return spine_k, left_k, right_k


SPINE_KNOTS, LEFT_KNOTS, RIGHT_KNOTS = _fracture_profile()


def _sample_piecewise(knots, s):
    u = (s + 1.0) * 0.5 * (len(knots) - 1)
    i = max(0, min(len(knots) - 2, int(math.floor(u))))
    frac = u - i
    return knots[i] * (1.0 - frac) + knots[i + 1] * frac


def rift_timing(f):
    """32-frame choreography with sharp crack open, breathing hold, and bottom-to-top zipper heal."""
    if f >= 31:
        return dict(
            height_scale=0.0, open_amt=0.0, s_zip=-2.0, zip_active=0.0,
            shard_out=0.0, shard_scale=0.0, flash_open=0.0, flash_close=0.0,
            shaft_gain=0.0, vein_energy=0.0, interior_gain=0.0, lip_gain=0.0,
            afterglow=0.0,
        )

    # Height tears rapidly open frames 0..4, stays full until zipper seals top at f=29
    h_grow = smoothstep(0.0, 3.6, float(f))
    if f == 0:
        h_grow = 0.24
    height_scale = h_grow * (1.0 - smoothstep(28.5, 30.2, float(f)))

    # Chasm width: razor lightning crack f0..3, rips open f4..10, breathing hold f10..21
    if f < 4:
        open_amt = 0.015 + 0.045 * (f / 4.0)
    elif f <= 10:
        open_amt = 0.06 + 0.94 * ease_out_back((f - 4.0) / 6.0, k=0.45)
    elif f <= 21:
        breathe = 0.055 * math.sin((f - 10.0) * 0.82) + 0.02 * math.cos((f - 10.0) * 1.65)
        open_amt = 1.0 + breathe
    else:
        # Upper un-zipped portion stays dramatically open while zipper climbs, narrowing near top
        open_amt = max(0.0, 1.0 - 0.52 * smoothstep(21.0, 29.0, float(f)))

    # Bottom-to-top ZIPPER HEAL: races from s = -1.0 (f=21) -> s = +1.05 (f=29)
    if f < 21:
        s_zip = -1.6
        zip_active = 0.0
    elif f <= 29:
        z_u = smoothstep(21.0, 29.2, float(f))
        s_zip = -1.05 + 2.15 * z_u
        zip_active = math.sin(math.pi * max(0.0, min(1.0, (f - 20.5) / 9.0))) ** 0.5
    else:
        s_zip = 1.3
        zip_active = 0.0

    # Razor space-glass shards peel closely off lips on f4..10, hover f10..21, get pulled in by zipper
    if f < 4:
        shard_out, shard_scale = 0.0, 0.0
    elif f <= 10:
        shard_out = ease_out_back((f - 4.0) / 6.0, k=0.75)
        shard_scale = smoothstep(3.5, 6.0, float(f))
    elif f <= 21:
        shard_out = 1.0 + 0.05 * math.sin((f - 10.0) * 0.7)
        shard_scale = 1.0
    else:
        shard_out = max(0.0, 1.0 - smoothstep(21.5, 28.8, float(f)))
        shard_scale = max(0.0, 1.0 - smoothstep(24.0, 29.0, float(f)))

    # Initial reality-crack flash (f0..4)
    flash_open = math.exp(-((f - 2.3) / 1.4) ** 2)
    if f == 0:
        flash_open *= 0.45

    # Crisp top-tip seal flash when zipper finishes at f29
    flash_close = math.exp(-((f - 29.0) / 0.85) ** 2) if f >= 27 else 0.0

    # Light shafts leaking from the split edges
    shaft_gain = smoothstep(3.0, 8.0, float(f)) * (1.0 - smoothstep(25.5, 29.5, float(f)))

    # Branching stress-fracture veins
    vein_open = math.exp(-((f - 2.6) / 2.0) ** 2) * 1.15
    vein_hold = (0.55 + 0.25 * math.sin(f * 1.3)) * smoothstep(4.5, 8.0, float(f)) * (
        1.0 - smoothstep(24.0, 28.5, float(f))
    )
    vein_close = math.exp(-((f - 28.6) / 1.0) ** 2) * 0.90 if f >= 26 else 0.0
    vein_energy = max(vein_open, vein_hold, vein_close)

    interior_gain = smoothstep(2.8, 7.0, float(f)) * (1.0 - smoothstep(27.5, 29.6, float(f)))
    lip_gain = smoothstep(0.0, 1.5, float(f)) * (1.0 - smoothstep(28.5, 30.2, float(f)))
    if f == 0:
        lip_gain = 0.65

    afterglow = 0.42 if f == 30 else 0.0

    return dict(
        height_scale=height_scale,
        open_amt=open_amt,
        s_zip=s_zip,
        zip_active=zip_active,
        shard_out=shard_out,
        shard_scale=shard_scale,
        flash_open=flash_open,
        flash_close=flash_close,
        shaft_gain=shaft_gain,
        vein_energy=vein_energy,
        interior_gain=interior_gain,
        lip_gain=lip_gain,
        afterglow=afterglow,
    )


def tear_contours(f, timing, n_pts=73):
    """Return left_pts, right_pts, spine_pts, s_vals, open_factors along s in [-1, 1]."""
    half_len = 0.97 * timing["height_scale"]
    # Sleek violent fracture split width (NOT a wide oval gem!)
    max_half_w = 0.265 * timing["open_amt"]
    s_zip = timing["s_zip"]
    t_phase = f * 0.58

    left_pts, right_pts, spine_pts, s_vals, open_facs = [], [], [], [], []
    for i in range(n_pts):
        s = -1.0 + 2.0 * i / (n_pts - 1)
        s_vals.append(s)
        # Sharp dagger tips + zipper closure from bottom (s=-1) upward
        env = max(0.0, 1.0 - s * s) ** 1.05
        zip_mask = smoothstep(s_zip - 0.10, s_zip + 0.28, s) if s_zip > -1.3 else 1.0
        eff_open = env * zip_mask
        open_facs.append(eff_open)

        z_local = s * half_len
        x_sp = (
            _sample_piecewise(SPINE_KNOTS, s) * (0.55 + 0.45 * timing["height_scale"])
            + 0.010 * env * math.sin(s * 9.0 + t_phase)
        )
        jag_l = _sample_piecewise(LEFT_KNOTS, s) * eff_open
        jag_r = _sample_piecewise(RIGHT_KNOTS, s) * eff_open
        fl_l = 0.011 * eff_open * math.sin(s * 13.0 - t_phase * 1.4)
        fl_r = 0.011 * eff_open * math.cos(s * 11.5 + t_phase * 1.2)

        w_l = max(0.0, max_half_w * eff_open + jag_l + fl_l)
        w_r = max(0.0, max_half_w * eff_open + jag_r + fl_r)
        if i == 0 or i == n_pts - 1:
            w_l = 0.0
            w_r = 0.0

        xl, zl = rot_xz(x_sp - w_l, z_local)
        xr, zr = rot_xz(x_sp + w_r, z_local)
        xs, zs = rot_xz(x_sp, z_local)
        left_pts.append((xl, 0.0, zl))
        right_pts.append((xr, 0.0, zr))
        spine_pts.append((xs, 0.0, zs))
    return left_pts, right_pts, spine_pts, s_vals, open_facs


# ---------------------------------------------------------------------------
# Custom Cycles Shaders
# ---------------------------------------------------------------------------
def holdout_material(name="reality_curtain"):
    """Pitch-black light-blocking reality curtain with Alpha=1.0 so additive shafts in front preserve alpha."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    em.inputs["Strength"].default_value = 0.0
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def dark_void_backdrop_material(name="void_backdrop", w_phase=0.0, strength=0.30):
    """Stark pitch-black void interior with whisper-faint deep-indigo nebula tendrils.

    85%+ of the interior remains true pitch-black (0, 0, 0) so ADD blending preserves
    dramatic dark negative space behind pinpoint stars and blazing torn edges!
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.noise_dimensions = "4D"
    n1.inputs["Scale"].default_value = 3.2
    n1.inputs["Detail"].default_value = 7.0
    n1.inputs["Roughness"].default_value = 0.65
    n1.inputs["Distortion"].default_value = 2.8
    n1.inputs["W"].default_value = w_phase
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.noise_dimensions = "4D"
    n2.inputs["Scale"].default_value = 6.8
    n2.inputs["Detail"].default_value = 6.0
    n2.inputs["Roughness"].default_value = 0.60
    n2.inputs["Distortion"].default_value = 1.8
    n2.inputs["W"].default_value = -w_phase * 1.15 + 2.4
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])

    mul_f = nt.nodes.new("ShaderNodeMath")
    mul_f.operation = "MULTIPLY"
    nt.links.new(n1.outputs["Fac"], mul_f.inputs[0])
    nt.links.new(n2.outputs["Fac"], mul_f.inputs[1])

    # Mostly pitch black! Only thin smoky abyssal indigo & subtle teal-violet wisps at peaks
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "B_SPLINE"
    stops = [
        (0.00, (0.000, 0.000, 0.000, 1.0)),
        (0.38, (0.000, 0.000, 0.002, 1.0)),
        (0.52, (0.045, 0.006, 0.190, 1.0)),
        (0.66, (0.160, 0.020, 0.480, 1.0)),
        (0.78, (0.025, 0.360, 0.520, 1.0)),
        (0.90, (0.280, 0.080, 0.650, 1.0)),
    ]
    cr.color_ramp.elements[0].position, cr.color_ramp.elements[0].color = stops[0]
    cr.color_ramp.elements[1].position, cr.color_ramp.elements[1].color = stops[-1]
    for pos, col in stops[1:-1]:
        e = cr.color_ramp.elements.new(pos)
        e.color = col
    nt.links.new(mul_f.outputs["Value"], cr.inputs["Fac"])

    nt.links.new(cr.outputs["Color"], em.inputs["Color"])
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m, n1, n2, em


def tune_volumetric_wisps(mat):
    """Tighten volumetric nebula into delicate wispy deep-space tendrils (preserving dark void)."""
    nt = mat.node_tree
    for n in nt.nodes:
        if n.type == "MAP_RANGE" and abs(n.inputs["From Min"].default_value - 0.34) < 0.05:
            n.inputs["From Min"].default_value = 0.60
            n.inputs["From Max"].default_value = 0.88
        elif n.type == "VALTORGB":
            n.color_ramp.elements[0].color = (0.04, 0.005, 0.22, 1.0)
            n.color_ramp.elements[-1].color = (0.08, 0.62, 0.80, 1.0)


def curled_flange_material(name="curled_plasma_lip", strength=2.2):
    """Torn curling plasma ribbon shader: white-hot tear seam (UV.x=0) -> magenta -> gold/teal -> 0."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["UV"], sep.inputs["Vector"])

    # UV.x = 0 along inner torn seam -> 1 at outer curled edge; UV.y = 0..1 along tear length
    inv_u = nt.nodes.new("ShaderNodeMath")
    inv_u.operation = "SUBTRACT"
    inv_u.inputs[0].default_value = 1.0
    nt.links.new(sep.outputs["X"], inv_u.inputs[1])
    cl_u = nt.nodes.new("ShaderNodeClamp")
    nt.links.new(inv_u.outputs["Value"], cl_u.inputs["Value"])

    # Noise breakup along the torn curl edge so it feels like ripping plasma fabric
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "4D"
    noise.inputs["Scale"].default_value = 8.5
    noise.inputs["Detail"].default_value = 5.0
    noise.inputs["Distortion"].default_value = 1.2
    nt.links.new(tc.outputs["UV"], noise.inputs["Vector"])

    u_pow = nt.nodes.new("ShaderNodeMath")
    u_pow.operation = "POWER"
    u_pow.inputs[1].default_value = 1.85
    nt.links.new(cl_u.outputs["Result"], u_pow.inputs[0])

    # Color transition from torn seam outward: white-hot -> electric magenta -> royal violet -> gold/teal sparks
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "B_SPLINE"
    stops = [
        (0.00, (1.00, 0.96, 1.00, 1.0)),
        (0.18, (0.98, 0.16, 1.00, 1.0)),
        (0.46, (0.48, 0.06, 0.96, 1.0)),
        (0.74, (1.00, 0.62, 0.08, 1.0)),
        (0.95, (0.04, 0.85, 0.88, 1.0)),
    ]
    cr.color_ramp.elements[0].position, cr.color_ramp.elements[0].color = stops[0]
    cr.color_ramp.elements[1].position, cr.color_ramp.elements[1].color = stops[-1]
    for pos, col in stops[1:-1]:
        e = cr.color_ramp.elements.new(pos)
        e.color = col
    nt.links.new(sep.outputs["X"], cr.inputs["Fac"])

    # Modulate fade by jagged plasma noise
    n_mr = nt.nodes.new("ShaderNodeMapRange")
    n_mr.clamp = True
    n_mr.inputs["From Min"].default_value = 0.25
    n_mr.inputs["From Max"].default_value = 0.85
    n_mr.inputs["To Min"].default_value = 0.35
    n_mr.inputs["To Max"].default_value = 1.25
    nt.links.new(noise.outputs["Fac"], n_mr.inputs["Value"])

    fac_mul = nt.nodes.new("ShaderNodeMath")
    fac_mul.operation = "MULTIPLY"
    nt.links.new(u_pow.outputs["Value"], fac_mul.inputs[0])
    nt.links.new(n_mr.outputs["Result"], fac_mul.inputs[1])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(cr.outputs["Color"], em.inputs["Color"])
    em_str = nt.nodes.new("ShaderNodeMath")
    em_str.operation = "MULTIPLY"
    em_str.inputs[1].default_value = strength
    nt.links.new(fac_mul.outputs["Value"], em_str.inputs[0])
    nt.links.new(em_str.outputs["Value"], em.inputs["Strength"])

    # Translucent mix so curled plasma overlaps cleanly over dark void & light rays
    cl_a = nt.nodes.new("ShaderNodeClamp")
    nt.links.new(fac_mul.outputs["Value"], cl_a.inputs["Value"])
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(cl_a.outputs["Result"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m, noise, em_str


def light_shaft_material(name="rift_shafts", col_inner=None, col_outer=None, strength=1.15):
    """Volumetric-style leaking light ray shader fading smoothly from seam (UV.x=0) to outer tip (UV.x=1)."""
    if col_inner is None:
        col_inner = (1.00, 0.72, 0.22)
    if col_outer is None:
        col_outer = (0.48, 0.08, 0.96)
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["UV"], sep.inputs["Vector"])

    # Radial decay along shaft length UV.x: (1 - u)^1.65 so leaking light rays read vividly!
    inv_u = nt.nodes.new("ShaderNodeMath")
    inv_u.operation = "SUBTRACT"
    inv_u.inputs[0].default_value = 1.0
    nt.links.new(sep.outputs["X"], inv_u.inputs[1])
    u_pow = nt.nodes.new("ShaderNodeMath")
    u_pow.operation = "POWER"
    u_pow.inputs[1].default_value = 1.65
    nt.links.new(inv_u.outputs["Value"], u_pow.inputs[0])

    # Soft transverse bell across shaft width UV.y in [0..1]: sin(pi*v)^2 ~= (1 - |2v-1|)^2
    v2 = nt.nodes.new("ShaderNodeMath")
    v2.operation = "MULTIPLY_ADD"
    v2.inputs[1].default_value = 2.0
    v2.inputs[2].default_value = -1.0
    nt.links.new(sep.outputs["Y"], v2.inputs[0])
    vabs = nt.nodes.new("ShaderNodeMath")
    vabs.operation = "ABSOLUTE"
    nt.links.new(v2.outputs["Value"], vabs.inputs[0])
    vinv = nt.nodes.new("ShaderNodeMath")
    vinv.operation = "SUBTRACT"
    vinv.inputs[0].default_value = 1.0
    nt.links.new(vabs.outputs["Value"], vinv.inputs[1])
    vpow = nt.nodes.new("ShaderNodeMath")
    vpow.operation = "POWER"
    vpow.inputs[1].default_value = 2.2
    nt.links.new(vinv.outputs["Value"], vpow.inputs[0])

    mask = nt.nodes.new("ShaderNodeMath")
    mask.operation = "MULTIPLY"
    nt.links.new(u_pow.outputs["Value"], mask.inputs[0])
    nt.links.new(vpow.outputs["Value"], mask.inputs[1])

    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.0
    cr.color_ramp.elements[0].color = (*col_inner, 1.0)
    cr.color_ramp.elements[1].position = 0.72
    cr.color_ramp.elements[1].color = (*col_outer, 1.0)
    nt.links.new(sep.outputs["X"], cr.inputs["Fac"])

    em_str = nt.nodes.new("ShaderNodeMath")
    em_str.operation = "MULTIPLY"
    em_str.inputs[1].default_value = strength
    nt.links.new(mask.outputs["Value"], em_str.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(cr.outputs["Color"], em.inputs["Color"])
    nt.links.new(em_str.outputs["Value"], em.inputs["Strength"])

    # Additive-friendly translucent blend (zero occlusion of shards/lips!)
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    add_s = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(trans.outputs["BSDF"], add_s.inputs[0])
    nt.links.new(em.outputs["Emission"], add_s.inputs[1])
    nt.links.new(add_s.outputs["Shader"], out.inputs["Surface"])
    return m, em_str


def dark_obsidian_shard_material(name, tint, rim_col, rim_strength=2.2):
    """Dark obsidian-glass space splinter: zero pastel body fill, ONLY sharp prismatic rim fire."""
    m = A.dispersive_glass_material(
        name,
        tint=tint,
        ior=1.68,
        dispersion=0.085,
        rough=0.012,
        rim_glow=rim_col,
        rim_strength=rim_strength,
        thin_film=540.0,
    )
    nt = m.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    prev_sock = out.inputs["Surface"].links[0].from_socket

    # Ultra-crisp grazing rim glint ONLY (power 3.8) so shard reads as dark reflective space-glass
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.30
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 3.8
    nt.links.new(lw.outputs["Facing"], pw.inputs[0])
    mul_e = nt.nodes.new("ShaderNodeMath")
    mul_e.operation = "MULTIPLY"
    mul_e.inputs[1].default_value = rim_strength
    nt.links.new(pw.outputs["Value"], mul_e.inputs[0])

    em_edge = nt.nodes.new("ShaderNodeEmission")
    em_edge.inputs["Color"].default_value = (*rim_col, 1.0)
    nt.links.new(mul_e.outputs["Value"], em_edge.inputs["Strength"])

    add_rim = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(prev_sock, add_rim.inputs[0])
    nt.links.new(em_edge.outputs["Emission"], add_rim.inputs[1])
    nt.links.new(add_rim.outputs["Shader"], out.inputs["Surface"])
    return m


# ---------------------------------------------------------------------------
# Procedural Geometry Builders
# ---------------------------------------------------------------------------
def build_holdout_curtain(name, mat, left_pts, right_pts, open_facs):
    """Build Y=0 Holdout plane with exact jagged cutout ONLY over currently open (un-zipped) span."""
    bm = bmesh.new()
    s = 4.2
    active = [i for i, w in enumerate(open_facs) if w > 0.025]
    if len(active) < 3:
        v0 = bm.verts.new((-s, 0.0, -s))
        v1 = bm.verts.new((s, 0.0, -s))
        v2 = bm.verts.new((s, 0.0, s))
        v3 = bm.verts.new((-s, 0.0, s))
        bm.faces.new((v0, v1, v2, v3))
        return A.mesh_object(name, bm, mat, smooth=False)

    i0 = max(0, active[0] - 1)
    i1 = min(len(left_pts) - 1, active[-1] + 1)

    # Closed CCW loop around the active open chasm
    p_bot = (
        0.5 * (left_pts[i0][0] + right_pts[i0][0]),
        0.0,
        0.5 * (left_pts[i0][2] + right_pts[i0][2]),
    )
    p_top = (
        0.5 * (left_pts[i1][0] + right_pts[i1][0]),
        0.0,
        0.5 * (left_pts[i1][2] + right_pts[i1][2]),
    )
    hole_pts = [p_bot]
    for i in range(i0 + 1, i1):
        hole_pts.append(right_pts[i])
    hole_pts.append(p_top)
    for i in range(i1 - 1, i0, -1):
        hole_pts.append(left_pts[i])

    inner_v = [bm.verts.new((p[0], 0.0, p[2])) for p in hole_pts]
    cx = sum(p[0] for p in hole_pts) / len(hole_pts)
    cz = sum(p[2] for p in hole_pts) / len(hole_pts)
    n = len(hole_pts)
    outer_v = []
    for i, p in enumerate(hole_pts):
        dx, dz = p[0] - cx, p[2] - cz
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


def build_curled_lip_flange(name, mat, lip_pts, open_facs, side_sign, width_max=0.14):
    """Build a 3D outward-curling torn plasma flange peeling toward the camera along a tear lip."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n = len(lip_pts)
    cols = 5  # curl steps across width u in [0..1]
    out_dx, out_dz = rot_xz(side_sign, 0.0)

    grid = []
    for i in range(n):
        p = lip_pts[i]
        of = open_facs[i]
        w = width_max * (0.28 + 0.72 * of) * math.sin(math.pi * (i / (n - 1))) ** 0.55
        row = []
        for j in range(cols):
            u = j / (cols - 1)
            # Curl gently outward in XZ and forward toward camera (-Y) like torn space-fabric!
            curl_r = w * u
            curl_y = -0.020 - 0.095 * (u ** 1.35) * (0.4 + 0.6 * of)
            vx = p[0] + out_dx * curl_r
            vz = p[2] + out_dz * curl_r
            row.append(bm.verts.new((vx, curl_y, vz)))
        grid.append(row)

    for i in range(n - 1):
        v0, v1 = i / (n - 1), (i + 1) / (n - 1)
        for j in range(cols - 1):
            u0, u1 = j / (cols - 1), (j + 1) / (cols - 1)
            f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u0, v1)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u1, v0)

    return A.mesh_object(name, bm, mat, smooth=True)


def build_light_shafts(name, mat, left_pts, right_pts, open_facs, shaft_specs, gain):
    """Build volumetric-style angled light rays leaking outward from the jagged tear lips."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n_lip = len(left_pts)
    for sp in shaft_specs:
        idx = max(2, min(n_lip - 3, int((sp["s"] + 1.0) * 0.5 * (n_lip - 1))))
        of = open_facs[idx]
        if of < 0.08:
            continue
        anc = left_pts[idx] if sp["side"] < 0 else right_pts[idx]
        ang = math.radians(sp["ang"]) + RIFT_TILT
        dx, dz = math.cos(ang), math.sin(ang)
        px, pz = -dz, dx
        length = sp["len"] * (0.45 + 0.55 * of) * gain
        w0 = sp["w0"] * of
        w1 = sp["w1"] * (0.5 + 0.5 * of)

        # Clamp outer tip safely inside r <= 0.96 so shafts never hit frame edge
        tip_x = anc[0] + dx * length
        tip_z = anc[2] + dz * length
        rr = math.hypot(tip_x, tip_z)
        if rr > 0.96:
            sc = max(0.2, (0.96 - math.hypot(anc[0], anc[2])) / max(1e-4, length))
            length *= sc
            tip_x = anc[0] + dx * length
            tip_z = anc[2] + dz * length

        y0 = -0.032
        y1 = sp["y_tip"]
        v0 = bm.verts.new((anc[0] - px * w0, y0, anc[2] - pz * w0))
        v1 = bm.verts.new((anc[0] + px * w0, y0, anc[2] + pz * w0))
        v2 = bm.verts.new((tip_x + px * w1, y1, tip_z + pz * w1))
        v3 = bm.verts.new((tip_x - px * w1, y1, tip_z - pz * w1))
        face = bm.faces.new((v0, v1, v2, v3))
        face.loops[0][uv_layer].uv = (0.0, 0.0)
        face.loops[1][uv_layer].uv = (0.0, 1.0)
        face.loops[2][uv_layer].uv = (1.0, 1.0)
        face.loops[3][uv_layer].uv = (1.0, 0.0)

    return A.mesh_object(name, bm, mat, smooth=True)


def build_razor_shard(name, mat, seed, size=0.055):
    """Build a small razor-sharp elongated obsidian space-glass splinter."""
    rng = random.Random(seed)
    bm = bmesh.new()
    sides = rng.choice([3, 4, 5])
    aspect = rng.uniform(2.1, 3.4)
    thick = size * rng.uniform(0.18, 0.30)
    angles = [2.0 * math.pi * i / sides + rng.uniform(-0.25, 0.25) for i in range(sides)]

    fv, bv = [], []
    for a in angles:
        rad = size * rng.uniform(0.55, 1.20)
        px = rad * math.cos(a)
        pz = rad * aspect * math.sin(a)
        fv.append(bm.verts.new((px, -thick * 0.5, pz)))
        bv.append(bm.verts.new((px * 0.80, thick * 0.5, pz * 0.80)))

    cf = bm.verts.new((0.0, -thick * 1.35, 0.0))
    cb = bm.verts.new((0.0, thick * 1.35, 0.0))
    for i in range(sides):
        ni = (i + 1) % sides
        bm.faces.new((fv[i], fv[ni], cf))
        bm.faces.new((bv[ni], bv[i], cb))
        bm.faces.new((fv[i], bv[i], bv[ni], fv[ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=size * 0.04, segments=1, affect="EDGES")
    return A.mesh_object(name, bm, mat, smooth=False)


def build_four_point_star_cloud(name, mat, stars):
    """Crisp 3D 4-point diamond cross-stars [(x, y, z, r), ...]."""
    bm = bmesh.new()
    for x, y, z, r in stars:
        if r <= 1e-5:
            continue
        t = r * 0.18
        dy = r * 0.18
        cf = bm.verts.new((x, y - dy, z))
        cb = bm.verts.new((x, y + dy, z))
        ring = [
            bm.verts.new((x + r * 1.65, y, z)),
            bm.verts.new((x + t, y, z + t)),
            bm.verts.new((x, y, z + r * 1.90)),
            bm.verts.new((x - t, y, z + t)),
            bm.verts.new((x - r * 1.65, y, z)),
            bm.verts.new((x - t, y, z - t)),
            bm.verts.new((x, y, z - r * 1.90)),
            bm.verts.new((x + t, y, z - t)),
        ]
        n = len(ring)
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((ring[i], ring[ni], cf))
            bm.faces.new((ring[ni], ring[i], cb))
    return A.mesh_object(name, bm, mat, smooth=False)


def generate_lightning_branch(start, direction, length, segs, jitter, seed):
    rng = random.Random(seed)
    dx, dy, dz = direction
    dlen = max(1e-5, math.sqrt(dx * dx + dy * dy + dz * dz))
    dx, dy, dz = dx / dlen, dy / dlen, dz / dlen
    px, pz = -dz, dx
    pts, radii = [], []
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
        radii.append(max(0.12, (1.0 - u) ** 0.78))
    return pts, radii


# ---------------------------------------------------------------------------
# Deterministic populations (stars, leaking light shafts, splinters, embers)
# ---------------------------------------------------------------------------
def init_populations():
    rng = random.Random(8842)

    # Crisp pinpoint deep-space stars inside the dark void pocket
    stars_white, stars_gold, stars_teal, hero_stars = [], [], [], []
    for i in range(74):
        sx = rng.uniform(-0.28, 0.28)
        sz = rng.uniform(-0.88, 0.88)
        wx, wz = rot_xz(sx, sz)
        wy = rng.uniform(0.20, 1.35)
        r = rng.uniform(0.008, 0.017)
        ph = rng.uniform(0.0, 2.0 * math.pi)
        freq = rng.uniform(0.45, 1.15)
        vx = rng.uniform(-0.0018, 0.0018)
        vz = rng.uniform(-0.0022, 0.0022)
        item = (wx, wy, wz, r, ph, freq, vx, vz)
        if i < 8:
            hero_stars.append((wx, wy * 0.72, wz, rng.uniform(0.022, 0.036), ph, freq * 0.85, i % 3))
        elif i % 3 == 0:
            stars_gold.append(item)
        elif i % 3 == 1:
            stars_teal.append(item)
        else:
            stars_white.append(item)

    # 12 Volumetric-style leaking light shafts pouring outward from left & right torn lips
    shafts_gold = [
        dict(s=0.62, side=1.0, ang=22.0, len=0.58, w0=0.045, w1=0.14, y_tip=-0.06),
        dict(s=0.12, side=1.0, ang=-6.0, len=0.62, w0=0.055, w1=0.16, y_tip=-0.08),
        dict(s=-0.42, side=1.0, ang=-28.0, len=0.54, w0=0.045, w1=0.13, y_tip=-0.06),
        dict(s=0.45, side=-1.0, ang=154.0, len=0.58, w0=0.050, w1=0.14, y_tip=-0.06),
        dict(s=-0.10, side=-1.0, ang=186.0, len=0.62, w0=0.055, w1=0.16, y_tip=-0.08),
        dict(s=-0.58, side=-1.0, ang=208.0, len=0.50, w0=0.042, w1=0.12, y_tip=-0.06),
    ]
    shafts_teal = [
        dict(s=0.80, side=-1.0, ang=132.0, len=0.46, w0=0.036, w1=0.11, y_tip=-0.05),
        dict(s=0.28, side=-1.0, ang=168.0, len=0.52, w0=0.040, w1=0.12, y_tip=-0.07),
        dict(s=-0.34, side=-1.0, ang=198.0, len=0.50, w0=0.040, w1=0.12, y_tip=-0.07),
        dict(s=0.38, side=1.0, ang=10.0, len=0.54, w0=0.042, w1=0.13, y_tip=-0.07),
        dict(s=-0.18, side=1.0, ang=-16.0, len=0.52, w0=0.040, w1=0.12, y_tip=-0.06),
        dict(s=-0.72, side=1.0, ang=-44.0, len=0.44, w0=0.034, w1=0.10, y_tip=-0.05),
    ]

    # 10 smaller razor-sharp dark-reflective space splinters peeling closely off curled lips
    shards = []
    for i in range(10):
        side = -1.0 if i % 2 == 0 else 1.0
        s_pos = -0.76 + 1.52 * ((i // 2) + 0.35 + rng.uniform(-0.14, 0.14)) / 5.0
        s_pos = max(-0.80, min(0.80, s_pos))
        ox_l, oz_l = rot_xz(side * 0.14, s_pos * 0.88)
        out_r = rng.uniform(0.18, 0.34)
        tx_l, tz_l = rot_xz(side * (0.28 + out_r), s_pos * 0.94 + rng.uniform(-0.07, 0.07))
        rr = math.hypot(tx_l, tz_l)
        if rr > 0.90:
            sc = 0.90 / rr
            tx_l *= sc
            tz_l *= sc
        shards.append(dict(
            seed=610 + i * 41,
            side=side,
            s_pos=s_pos,
            size=rng.uniform(0.036, 0.064),
            origin=(ox_l, -0.04, oz_l),
            target=(tx_l, -rng.uniform(0.12, 0.38), tz_l),
            rot0=(rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0, 6.28)),
            spin=(rng.uniform(-0.18, 0.18), rng.uniform(-0.22, 0.22), rng.uniform(-0.16, 0.16)),
            bob_ph=rng.uniform(0, 6.28),
            style=i % 3,  # 0: gold rim, 1: teal rim, 2: magenta rim
        ))

    # 72 hot glowing embers peeling off the curled lips
    sparks = []
    for i in range(72):
        side = -1.0 if i % 2 == 0 else 1.0
        s0 = rng.uniform(-0.90, 0.90)
        sparks.append(dict(
            side=side,
            s0=s0,
            offset_r=rng.uniform(0.04, 0.42),
            drift_x=side * rng.uniform(0.010, 0.032),
            drift_z=rng.uniform(-0.012, 0.028),
            y=-rng.uniform(0.05, 0.40),
            size=rng.uniform(0.009, 0.021),
            ph=rng.uniform(0, 6.28),
            life_shift=rng.uniform(0.0, 1.0),
            kind=i % 4,  # 0: gold, 1: teal, 2: magenta, 3: white-hot
        ))

    # Branching stress-fracture lightning veins
    veins = [
        (0.95, 0.0, 24.0, 0.38, 911),
        (0.92, 0.0, -34.0, 0.30, 912),
        (-0.95, 0.0, 154.0, 0.38, 913),
        (-0.90, 0.0, -148.0, 0.30, 914),
        (0.44, -1.0, 126.0, 0.34, 915),
        (-0.26, -1.0, 224.0, 0.32, 916),
        (0.28, 1.0, 52.0, 0.34, 917),
        (-0.40, 1.0, -52.0, 0.32, 918),
    ]
    return dict(
        stars_white=stars_white,
        stars_gold=stars_gold,
        stars_teal=stars_teal,
        hero_stars=hero_stars,
        shafts_gold=shafts_gold,
        shafts_teal=shafts_teal,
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

    A.setup_camera((0.0, -5.6, 0.0), (0.0, 0.0, 0.0), lens=80.0)

    # Sharp specular pinpoint lights ONLY hitting the dark-reflective obsidian splinters
    A.point_light("shard_glint_gold", (-1.8, -2.5, 1.8), 380.0, (1.0, 0.82, 0.35), radius=0.025)
    A.point_light("shard_glint_teal", (2.0, -2.3, -1.4), 340.0, (0.04, 0.96, 0.92), radius=0.025)
    A.point_light("shard_glint_mag", (0.1, -3.1, 2.2), 320.0, (0.98, 0.16, 1.0), radius=0.04)

    # Materials
    mat_holdout = holdout_material()
    mat_backdrop, bg_n1, bg_n2, bg_em = dark_void_backdrop_material(w_phase=0.0, strength=0.30)

    # Single delicate deep-indigo/teal wispy volumetric nebula (keeps 80%+ void PITCH BLACK!)
    mat_neb, neb_noise = A.volumetric_nebula_material(
        "nebula_void_wisp",
        col_a=(0.06, 0.008, 0.28),
        col_b=(0.04, 0.56, 0.72),
        density=0.95,
        emission_strength=0.95,
        scale=3.8,
        detail=6.5,
        w_phase=0.0,
        radius=1.0,
    )
    tune_volumetric_wisps(mat_neb)

    mat_flange, flange_noise, flange_str = curled_flange_material(strength=2.65)
    mat_shaft_gold, shaft_gold_str = light_shaft_material(
        "shaft_gold", col_inner=(1.00, 0.72, 0.16), col_outer=(0.62, 0.08, 0.96), strength=1.15
    )
    mat_shaft_teal, shaft_teal_str = light_shaft_material(
        "shaft_teal", col_inner=(0.06, 0.94, 0.96), col_outer=(0.44, 0.06, 0.94), strength=0.95
    )

    # Searing plasma seam core + gold/teal electric crackles
    mat_lip_core = A.emissive_material(
        "lip_core",
        color=(1.0, 0.97, 1.0),
        strength=4.2,
        rim_color=(1.0, 0.18, 1.0),
        rim_strength=2.1,
    )
    mat_scar_seam = A.emissive_material(
        "scar_seam",
        color=(0.75, 0.14, 1.0),
        strength=1.4,
        rim_color=(0.35, 0.04, 0.85),
        rim_strength=0.6,
        falloff_power=2.0,
        alpha_fade=True,
    )
    mat_arc_gold = A.emissive_material(
        "arc_gold",
        color=(1.0, 0.92, 0.65),
        strength=3.6,
        rim_color=(1.0, 0.64, 0.06),
        rim_strength=2.0,
    )
    mat_arc_teal = A.emissive_material(
        "arc_teal",
        color=(0.75, 1.0, 1.0),
        strength=3.4,
        rim_color=(0.02, 0.92, 0.90),
        rim_strength=1.8,
    )
    mat_vein = A.emissive_material(
        "fracture_vein",
        color=(0.95, 0.88, 1.0),
        strength=3.1,
        rim_color=(0.92, 0.15, 1.0),
        rim_strength=1.6,
    )
    mat_flash = A.emissive_material(
        "rift_flash",
        color=(1.0, 0.98, 1.0),
        strength=4.8,
        rim_color=(0.08, 0.94, 0.96),
        rim_strength=2.0,
        falloff_power=2.2,
        alpha_fade=True,
    )
    mat_zipper = A.emissive_material(
        "zipper_spark",
        color=(1.0, 0.98, 0.90),
        strength=5.2,
        rim_color=(1.0, 0.68, 0.12),
        rim_strength=2.4,
        falloff_power=1.9,
        alpha_fade=True,
    )
    mat_afterglow = A.emissive_material(
        "afterglow",
        color=(0.62, 0.12, 1.0),
        strength=1.3,
        rim_color=(0.06, 0.72, 0.78),
        rim_strength=0.5,
        falloff_power=2.4,
        alpha_fade=True,
    )

    # Star & ember shaders
    mat_star_white = A.emissive_material("star_white", (1.0, 0.98, 1.0), strength=4.5)
    mat_star_gold = A.emissive_material("star_gold", (1.0, 0.74, 0.08), strength=3.6)
    mat_star_teal = A.emissive_material("star_teal", (0.04, 0.98, 0.94), strength=3.6)
    mat_spark_mag = A.emissive_material("spark_mag", (0.98, 0.14, 1.0), strength=2.8)

    # Dark reflective space-glass splinters (no flat lilac body — obsidian glass + hot edge glint)
    mat_shard_gold = dark_obsidian_shard_material("shard_g", (0.55, 0.35, 0.85), (1.0, 0.72, 0.14), 2.3)
    mat_shard_teal = dark_obsidian_shard_material("shard_t", (0.18, 0.62, 0.85), (0.04, 0.98, 0.92), 2.3)
    mat_shard_mag = dark_obsidian_shard_material("shard_m", (0.55, 0.18, 0.88), (0.98, 0.14, 1.0), 2.3)
    shard_mats = [mat_shard_gold, mat_shard_teal, mat_shard_mag]

    # Deep-space backdrop curved dish behind Y=0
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
    backdrop_obj = A.mesh_object("void_backdrop", bm_bg, mat_backdrop, smooth=True)

    # Single whisper-delicate volumetric nebula pocket strictly behind Y=0.18
    neb_obj = A.add_sphere("nebula_void_vol", mat_neb, 1.0, loc=(0.0, 0.78, 0.0), segs=24)
    neb_obj.scale = (0.48, 0.44, 1.10)
    neb_obj.rotation_euler = (0.0, -RIFT_TILT, 0.0)

    pops = init_populations()
    shard_objs = [
        build_razor_shard("shard_%02d" % i, shard_mats[sd["style"]], sd["seed"], size=sd["size"])
        for i, sd in enumerate(pops["shards"])
    ]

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
        "dimensional_rift(R2): device=%s res=%d samples=%d frames=%d" % (dev, res, samples, len(frames)),
        flush=True,
    )

    with A.GPUSlot(2):
        for f in frames:
            t_f = time.time()
            tm = rift_timing(f)
            dynamic_objs = []

            w_t = f * 0.12
            bg_n1.inputs["W"].default_value = w_t
            bg_n2.inputs["W"].default_value = -w_t * 1.15 + 2.4
            bg_em.inputs["Strength"].default_value = 0.30 * tm["interior_gain"]
            flange_noise.inputs["W"].default_value = w_t * 1.4
            flange_str.inputs[1].default_value = 2.65 * tm["lip_gain"]
            shaft_gold_str.inputs[1].default_value = 1.15 * tm["shaft_gain"]
            shaft_teal_str.inputs[1].default_value = 0.95 * tm["shaft_gain"]

            neb_noise.inputs["W"].default_value = w_t * 1.3
            hide_int = (tm["interior_gain"] < 0.02)
            neb_obj.hide_render = hide_int
            backdrop_obj.hide_render = hide_int
            for n in mat_neb.node_tree.nodes:
                if n.type == "MATH" and n.operation == "MULTIPLY":
                    if n.get("_is_em", None) is None:
                        n["_is_em"] = bool(
                            n.outputs[0].links and n.outputs[0].links[0].to_socket.name == "Emission Strength"
                        )
                    if n["_is_em"]:
                        n.inputs[1].default_value = 0.95 * tm["interior_gain"]

            left_pts, right_pts, spine_pts, s_vals, open_facs = tear_contours(f, tm, n_pts=73)
            open_hole = any(w > 0.03 for w in open_facs) and tm["interior_gain"] > 0.02
            curtain = build_holdout_curtain("curtain_f", mat_holdout, left_pts, right_pts, open_facs)
            dynamic_objs.append(curtain)

            # Crisp distant 3D stars twinkling inside the stark pitch-black void!
            if open_hole:
                def _eval_stars(src):
                    pts = []
                    for wx, wy, wz, r, ph, freq, vx, vz in src:
                        tw = 0.48 + 0.52 * (0.5 + 0.5 * math.sin(ph + f * freq))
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

            # Leaking volumetric-style light shafts pouring outward from the jagged tear lips
            if tm["shaft_gain"] > 0.04 and open_hole:
                dynamic_objs.append(
                    build_light_shafts(
                        "shafts_g", mat_shaft_gold, left_pts, right_pts, open_facs,
                        pops["shafts_gold"], tm["shaft_gain"],
                    )
                )
                dynamic_objs.append(
                    build_light_shafts(
                        "shafts_t", mat_shaft_teal, left_pts, right_pts, open_facs,
                        pops["shafts_teal"], tm["shaft_gain"],
                    )
                )

            # Curling torn plasma lips + searing white-hot inner rim + electric gold/teal crackles
            if tm["lip_gain"] > 0.02 and tm["height_scale"] > 0.04:
                set_mat_emission(mat_lip_core, tm["lip_gain"])
                set_mat_emission(mat_arc_gold, tm["lip_gain"])
                set_mat_emission(mat_arc_teal, tm["lip_gain"])
                set_mat_emission(mat_scar_seam, tm["lip_gain"])

                # Build curled 3D torn plasma flanges ONLY along the currently open lip segments
                active_idx = [i for i, w in enumerate(open_facs) if w > 0.02]
                if len(active_idx) >= 4:
                    i0 = max(0, active_idx[0] - 1)
                    i1 = min(len(left_pts) - 1, active_idx[-1] + 1)
                    sub_l = left_pts[i0:i1 + 1]
                    sub_r = right_pts[i0:i1 + 1]
                    sub_of = open_facs[i0:i1 + 1]

                    dynamic_objs.append(build_curled_lip_flange("flange_l", mat_flange, sub_l, sub_of, -1.0, 0.195))
                    dynamic_objs.append(build_curled_lip_flange("flange_r", mat_flange, sub_r, sub_of, 1.0, 0.195))

                    l_front = [(p[0], -0.026, p[2]) for p in sub_l]
                    r_front = [(p[0], -0.026, p[2]) for p in sub_r]
                    core_r = 0.012 + 0.006 * tm["open_amt"]
                    dynamic_objs.append(A.add_tube_curve("lip_l_core", mat_lip_core, l_front, radius=core_r, taper_ends=True))
                    dynamic_objs.append(A.add_tube_curve("lip_r_core", mat_lip_core, r_front, radius=core_r, taper_ends=True))

                    # Dancing electric gold & arcane-teal arcs crackling tightly along the curled lips
                    rng_arc = random.Random(1400 + f * 37)
                    for side_idx, (lip, mat_a) in enumerate(((sub_l, mat_arc_teal), (sub_r, mat_arc_gold))):
                        arc_pts, arc_r = [], []
                        n_l = len(lip)
                        side_sign = -1.0 if side_idx == 0 else 1.0
                        for ii in range(0, n_l, 2):
                            p = lip[ii]
                            u = ii / max(1, n_l - 1)
                            jit = 0.044 * math.sin(math.pi * u)
                            ox, oz = rot_xz(side_sign * 0.028 * math.sin(math.pi * u), 0.0)
                            arc_pts.append((
                                p[0] + ox + rng_arc.uniform(-jit, jit),
                                -0.048 - rng_arc.uniform(0.0, 0.035) * math.sin(math.pi * u),
                                p[2] + oz + rng_arc.uniform(-jit * 0.5, jit * 0.5),
                            ))
                            arc_r.append(math.sin(math.pi * u) ** 0.55 * rng_arc.uniform(0.55, 1.25))
                        if len(arc_pts) >= 2:
                            dynamic_objs.append(A.add_tube_curve("arc_%d" % side_idx, mat_a, arc_pts, radius=0.012, radii=arc_r))

                    # Occasional thin electric bolt leaping across narrow upper/lower fracture necks
                    if 5 <= f <= 26 and len(sub_l) > 8:
                        for b_i, frac in enumerate((0.20, 0.80)):
                            b_idx = int(len(sub_l) * frac)
                            pa, pb = sub_l[b_idx], sub_r[b_idx]
                            b_pts, b_rad = [], []
                            for kk in range(8):
                                u = kk / 7.0
                                b_pts.append((
                                    pa[0] * (1.0 - u) + pb[0] * u,
                                    -0.055 - 0.025 * math.sin(math.pi * u),
                                    pa[2] * (1.0 - u) + pb[2] * u + rng_arc.uniform(-0.035, 0.035) * math.sin(math.pi * u),
                                ))
                                b_rad.append(0.5 + 0.55 * math.sin(math.pi * u))
                            dynamic_objs.append(
                                A.add_tube_curve("bridge_%d" % b_i, mat_arc_teal, b_pts, radius=0.009, radii=b_rad)
                            )
                elif f < 4:
                    # Initial razor needle crack spine
                    sp_front = [(p[0], -0.028, p[2]) for p in spine_pts]
                    dynamic_objs.append(A.add_tube_curve("needle_crack", mat_lip_core, sp_front, radius=0.014, taper_ends=True))

                # Fading violet healing scar trace below the climbing zipper (f21..29)
                if tm["zip_active"] > 0.05:
                    zip_idx = max(1, min(len(spine_pts) - 2, int((tm["s_zip"] + 1.0) * 0.5 * (len(spine_pts) - 1))))
                    scar_pts = [(p[0], -0.020, p[2]) for p in spine_pts[max(0, zip_idx - 22):zip_idx + 1]]
                    if len(scar_pts) >= 2:
                        s_rad = [(k / (len(scar_pts) - 1)) ** 1.4 for k in range(len(scar_pts))]
                        dynamic_objs.append(A.add_tube_curve("zip_scar", mat_scar_seam, scar_pts, radius=0.011, radii=s_rad))

                    # Blazing white-gold-teal ZIPPER SPARK racing upward sealing the tear!
                    zp = spine_pts[zip_idx]
                    set_mat_emission(mat_zipper, 1.15 * tm["zip_active"])
                    dynamic_objs.append(
                        A.add_sphere("zipper_core", mat_zipper, 0.095 * tm["zip_active"], loc=(zp[0], -0.09, zp[2]), segs=20)
                    )
                    dynamic_objs.append(
                        build_four_point_star_cloud(
                            "zipper_star", mat_star_gold, [(zp[0], -0.14, zp[2], 0.22 * tm["zip_active"])]
                        )
                    )

            # Branching reality-fracture lightning veins (only on open/active segments)
            if tm["vein_energy"] > 0.06 and tm["height_scale"] > 0.15:
                set_mat_emission(mat_vein, tm["vein_energy"] * 1.1)
                for vi, (s_anc, side, ang_deg, vlen, vseed) in enumerate(pops["veins"]):
                    if tm["s_zip"] > -1.2 and s_anc < tm["s_zip"] - 0.10:
                        continue
                    idx = max(0, min(len(left_pts) - 1, int((s_anc + 1.0) * 0.5 * (len(left_pts) - 1))))
                    anc = left_pts[idx] if side < 0 else (right_pts[idx] if side > 0 else spine_pts[idx])
                    ang = math.radians(ang_deg) + RIFT_TILT
                    dir_v = (math.cos(ang), -0.06, math.sin(ang))
                    cur_len = vlen * (0.48 + 0.58 * tm["vein_energy"]) * tm["height_scale"]
                    vpts, vrad = generate_lightning_branch(
                        (anc[0], -0.040, anc[2]), dir_v, cur_len, segs=8, jitter=0.044, seed=vseed + (f // 2) * 19
                    )
                    dynamic_objs.append(
                        A.add_tube_curve("vein_%d" % vi, mat_vein, vpts, radius=0.013 * (0.75 + 0.35 * tm["vein_energy"]), radii=vrad)
                    )

            # Update 10 smaller razor-sharp dark space splinters (pulled in cleanly as zipper passes them!)
            for idx, (sd, obj) in enumerate(zip(pops["shards"], shard_objs)):
                local_zip = smoothstep(tm["s_zip"] - 0.15, tm["s_zip"] + 0.35, sd["s_pos"]) if tm["s_zip"] > -1.3 else 1.0
                sc_s = tm["shard_scale"] * local_zip
                if sc_s < 0.04:
                    obj.hide_render = True
                    continue
                obj.hide_render = False
                u_out = tm["shard_out"] * local_zip
                ox, oy, oz = sd["origin"]
                tx, ty, tz = sd["target"]
                bx = ox + (tx - ox) * u_out
                by = oy + (ty - oy) * u_out
                bz = oz + (tz - oz) * u_out
                bob = 0.022 * math.sin(f * 0.44 + sd["bob_ph"]) * u_out
                obj.location = (bx, by, bz + bob)
                obj.scale = (sc_s, sc_s, sc_s)
                r0, sp = sd["rot0"], sd["spin"]
                obj.rotation_euler = (r0[0] + sp[0] * f, r0[1] + sp[1] * f, r0[2] + sp[2] * f)

            # Hot glowing embers peeling off the curled lips
            if tm["lip_gain"] > 0.05 or tm["flash_close"] > 0.05:
                sp_gold, sp_teal, sp_mag, sp_white = [], [], [], []
                for sp in pops["sparks"]:
                    if tm["s_zip"] > -1.2 and sp["s0"] < tm["s_zip"] - 0.25:
                        continue
                    age = ((f / 13.0) + sp["life_shift"]) % 1.0
                    env_sp = math.sin(math.pi * age) ** 0.72
                    s_cur = max(-0.92, min(0.92, sp["s0"] + sp["drift_z"] * age * 9.0))
                    idx = max(0, min(len(left_pts) - 1, int((s_cur + 1.0) * 0.5 * (len(left_pts) - 1))))
                    base_p = left_pts[idx] if sp["side"] < 0 else right_pts[idx]
                    px = base_p[0] + sp["drift_x"] * age * 13.0 + sp["side"] * sp["offset_r"] * age
                    pz = base_p[2] + sp["drift_z"] * age * 8.0
                    rr = math.hypot(px, pz)
                    if rr > 0.95:
                        sc_r = 0.95 / rr
                        px *= sc_r
                        pz *= sc_r
                    tw = 0.55 + 0.45 * math.sin(sp["ph"] + f * 1.45)
                    rad = sp["size"] * env_sp * tw * max(tm["lip_gain"], tm["flash_close"])
                    item = (px, sp["y"], pz, rad)
                    if sp["kind"] == 0:
                        sp_gold.append(item)
                    elif sp["kind"] == 1:
                        sp_teal.append(item)
                    elif sp["kind"] == 2:
                        sp_mag.append(item)
                    else:
                        sp_white.append(item)
                if sp_gold:
                    dynamic_objs.append(A.add_spark_cloud("sparks_gold", mat_star_gold, sp_gold))
                if sp_teal:
                    dynamic_objs.append(A.add_spark_cloud("sparks_teal", mat_star_teal, sp_teal))
                if sp_mag:
                    dynamic_objs.append(A.add_spark_cloud("sparks_mag", mat_spark_mag, sp_mag))
                if sp_white:
                    dynamic_objs.append(A.add_spark_cloud("sparks_white", mat_star_white, sp_white))

            # Blinding vertical-diagonal needle crack flash (f0..4)
            if tm["flash_open"] > 0.04:
                set_mat_emission(mat_flash, tm["flash_open"] * 1.15)
                fl_s = 0.038 + 0.082 * tm["flash_open"]
                needle = A.add_sphere("open_flash_needle", mat_flash, 1.0, loc=(0.0, -0.09, 0.0), segs=20)
                needle.scale = (fl_s * 0.36, fl_s * 0.22, 0.42 + 0.52 * tm["height_scale"])
                needle.rotation_euler = (0.0, -RIFT_TILT, 0.0)
                dynamic_objs.append(needle)
                dynamic_objs.append(
                    build_four_point_star_cloud(
                        "open_flash_star", mat_star_white, [(0.0, -0.14, 0.0, 0.25 * tm["flash_open"])]
                    )
                )

            # Top-tip zipper completion flash (f28..29)
            if tm["flash_close"] > 0.04:
                tip_p = spine_pts[-4]
                set_mat_emission(mat_flash, tm["flash_close"] * 1.2)
                cs = 0.09 + 0.16 * tm["flash_close"]
                dynamic_objs.append(
                    A.add_sphere("close_flash_orb", mat_flash, cs, loc=(tip_p[0], -0.10, tip_p[2]), segs=20)
                )
                dynamic_objs.append(
                    build_four_point_star_cloud(
                        "close_flash_star", mat_star_teal, [(tip_p[0], -0.15, tip_p[2], 0.34 * tm["flash_close"])]
                    )
                )

            # Soft dying ember on f30 (f31 is pure black / empty!)
            if tm["afterglow"] > 0.02:
                tip_p = spine_pts[-4]
                set_mat_emission(mat_afterglow, tm["afterglow"])
                ag = A.add_sphere("afterglow_orb", mat_afterglow, 0.09, loc=(tip_p[0], -0.06, tip_p[2]), segs=16)
                dynamic_objs.append(ag)

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("dimensional_rift(R2) f%02d done in %.2fs" % (f, time.time() - t_f), flush=True)

            remove_objects(dynamic_objs)

    print("dimensional_rift(R2) total=%.2fs" % (time.time() - t_start), flush=True)


if __name__ == "__main__":
    main()
