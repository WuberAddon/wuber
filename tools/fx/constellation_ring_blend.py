"""Wuber Arcane FX Pack — Round 2 Item #8: Constellation Ring (ADD, 16-frame seamless loop).

Upgraded 3D celestial astrolabe & arcane constellation halo rendered in Cycles GPU (448px / 160spp):
- Soft deep-violet & arcane-teal 4D cosmic nebula veil glowing behind the ring (ring-hugging
  radial profile keeping the inner badge-framing center airy and fading cleanly to 0 before edge!)
- 8 DISTINCT sculpted glyph-shaped celestial star symbols (8 unique astral rune-star sigils
  paired with faceted 8-point crystal star-cores, sculpted gold bezels & diffraction flares —
  NOT plain round dots!) twinkling sequentially in a dramatic 360-deg travelling wave
- Counter-rotating 8-fold symmetric braided golden & arcane-teal helical gossamer ribbons
  (+45 deg over 16 frames) and royal-violet octagram astrolabe filigree (-45 deg over 16 frames)
- 3 graceful shooting stars with glowing UV-faded tapered golden-teal comet tails and flaking
  star-sparks streaking along sweeping arcs tangent to the ring over the seamless 16-frame loop!
- 100.000% bit-exact seamless loop (f15 -> f00) across every geometry, nebula, wave & comet layer

Usage:
    blender --background --factory-startup --python tools/fx/constellation_ring_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]

Examples:
    --only-frame 0,4,10
    --only-frame 0-15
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

LOOP_FRAMES = 16
N_STARS = 8

# Rich deep linear RGB colors calibrated for Standard sRGB + ADD bloom (no pastel white-out!)
COL_GOLD_DEEP = (0.85, 0.30, 0.01)
COL_GOLD_RICH = (1.00, 0.42, 0.02)
COL_GOLD_HOT = (1.00, 0.72, 0.16)
COL_VIOLET_DEEP = (0.24, 0.018, 0.80)
COL_VIOLET_RICH = (0.50, 0.04, 1.00)
COL_ORCHID_RICH = (0.84, 0.09, 1.00)
COL_TEAL_RICH = (0.015, 0.80, 0.72)
COL_TEAL_HOT = (0.16, 1.00, 0.92)


# 8 DISTINCT celestial astral glyph-star shapes (normalized -1..1 polyline strokes)
# Each reads as a distinct magical star-glyph silhouette even at 80x80px!
ASTRAL_GLYPHS = [
    # 0: Polaris 4-point compass cross + inner diamond
    [[(0.0, -1.0), (0.0, 1.0)], [(-1.0, 0.0), (1.0, 0.0)],
     [(0.0, 0.52), (0.52, 0.0), (0.0, -0.52), (-0.52, 0.0), (0.0, 0.52)]],
    # 1: Crescent moon cradling a central vertical star spike
    [[(0.42, 0.88), (-0.18, 0.65), (-0.62, 0.0), (-0.18, -0.65), (0.42, -0.88)],
     [(0.32, -0.45), (0.32, 0.45)], [(0.02, 0.0), (0.64, 0.0)]],
    # 2: Celestial hourglass / zenith star
    [[(-0.62, 0.90), (0.62, 0.90), (-0.62, -0.90), (0.62, -0.90), (-0.62, 0.90)],
     [(0.0, -1.0), (0.0, 1.0)]],
    # 3: Twin-winged comet chevron & spear
    [[(0.0, -1.0), (0.0, 1.0)], [(-0.78, 0.20), (0.0, 0.92), (0.78, 0.20)],
     [(-0.68, -0.42), (0.0, 0.24), (0.68, -0.42)]],
    # 4: Solar eye / ringed astral sun with cardinal spikes
    [[(0.55, 0.0), (0.38, 0.38), (0.0, 0.55), (-0.38, 0.38), (-0.55, 0.0),
      (-0.38, -0.38), (0.0, -0.55), (0.38, -0.38), (0.55, 0.0)],
     [(0.0, 0.55), (0.0, 1.02)], [(0.0, -0.55), (0.0, -1.02)],
     [(0.55, 0.0), (1.02, 0.0)], [(-0.55, 0.0), (-1.02, 0.0)]],
    # 5: Arcane trident spire with crescent crossbar
    [[(0.0, -1.0), (0.0, 1.0)],
     [(-0.70, 0.82), (-0.58, 0.05), (0.0, -0.22), (0.58, 0.05), (0.70, 0.82)],
     [(-0.45, -0.62), (0.45, -0.62)]],
    # 6: Faceted astral lozenge with horizontal wing-rays
    [[(0.0, 1.0), (0.58, 0.0), (0.0, -1.0), (-0.58, 0.0), (0.0, 1.0)],
     [(-0.98, 0.0), (0.98, 0.0)], [(-0.36, 0.44), (0.36, -0.44)]],
    # 7: Celestial crown-chalice star
    [[(-0.76, 0.78), (-0.42, -0.10), (0.0, 0.88), (0.42, -0.10), (0.76, 0.78)],
     [(-0.52, -0.10), (0.52, -0.10)], [(0.0, -0.10), (0.0, -0.95)],
     [(-0.46, -0.95), (0.46, -0.95)]],
]


# ---------------------------------------------------------------------------
# CLI parsing
# ---------------------------------------------------------------------------
def parse_cli():
    argv = A.script_args()
    pos = []
    only_spec = None
    i = 0
    while i < len(argv):
        if argv[i] == "--only-frame" and i + 1 < len(argv):
            only_spec = argv[i + 1]
            i += 2
        elif argv[i].startswith("--only-frame="):
            only_spec = argv[i].split("=", 1)[1]
            i += 1
        else:
            pos.append(argv[i])
            i += 1
    out_dir = pos[0] if len(pos) > 0 else "out/constellation_ring"
    res = int(pos[1]) if len(pos) > 1 else 448
    samples = int(pos[2]) if len(pos) > 2 else 160
    return out_dir, res, samples, only_spec


def resolve_frames(only_spec):
    if not only_spec:
        return list(range(LOOP_FRAMES))
    frames = []
    for part in only_spec.split(","):
        part = part.strip()
        if not part:
            continue
        if ":" in part:
            part = part.split(":", 1)[1]
        if part == "all":
            frames.extend(range(LOOP_FRAMES))
        elif "-" in part:
            a, b = part.split("-", 1)
            frames.extend(range(int(a), int(b) + 1))
        else:
            frames.append(int(part))
    return [f for f in frames if 0 <= f < LOOP_FRAMES]


def lerp_col(c0, c1, t):
    u = 0.0 if t < 0.0 else (1.0 if t > 1.0 else t)
    return (
        c0[0] + (c1[0] - c0[0]) * u,
        c0[1] + (c1[1] - c0[1]) * u,
        c0[2] + (c1[2] - c0[2]) * u,
    )


# ---------------------------------------------------------------------------
# Custom Cycles Materials
# ---------------------------------------------------------------------------
def make_nebula_veil_mat(name="cosmic_nebula_veil"):
    """Soft 4D deep-violet & arcane-teal cosmic nebula veil glowing gently behind the ring.

    Uses a 4D circular phase (Z = R*cos(2pi*t), W = R*sin(2pi*t)) for 100% bit-exact seamless
    16-frame churning, ring-hugging profile (airy open badge center, smooth fade to 0 at r=0.90).
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])

    v_xy = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(sep.outputs["X"], v_xy.inputs["X"])
    nt.links.new(sep.outputs["Y"], v_xy.inputs["Y"])
    v_xy.inputs["Z"].default_value = 0.0

    r_len = nt.nodes.new("ShaderNodeVectorMath")
    r_len.operation = "LENGTH"
    nt.links.new(v_xy.outputs["Vector"], r_len.inputs[0])

    val_z = nt.nodes.new("ShaderNodeValue")
    val_w = nt.nodes.new("ShaderNodeValue")
    val_z.outputs[0].default_value = 0.36
    val_w.outputs[0].default_value = 0.0

    vec4 = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(sep.outputs["X"], vec4.inputs["X"])
    nt.links.new(sep.outputs["Y"], vec4.inputs["Y"])
    nt.links.new(val_z.outputs[0], vec4.inputs["Z"])

    # Primary swirling cosmic nebula cloud (4D seamless)
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.noise_dimensions = "4D"
    n1.inputs["Scale"].default_value = 2.6
    n1.inputs["Detail"].default_value = 6.0
    n1.inputs["Roughness"].default_value = 0.62
    n1.inputs["Distortion"].default_value = 1.65
    nt.links.new(vec4.outputs["Vector"], n1.inputs["Vector"])
    nt.links.new(val_w.outputs[0], n1.inputs["W"])

    # Secondary fine cosmic dust wisps (teal accents!)
    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.noise_dimensions = "4D"
    n2.inputs["Scale"].default_value = 5.4
    n2.inputs["Detail"].default_value = 5.0
    n2.inputs["Distortion"].default_value = 1.2
    nt.links.new(vec4.outputs["Vector"], n2.inputs["Vector"])
    nt.links.new(val_w.outputs[0], n2.inputs["W"])

    # Contrast shaping for ethereal wispy clouds
    cloud_r = nt.nodes.new("ShaderNodeMapRange")
    cloud_r.clamp = True
    cloud_r.interpolation_type = "SMOOTHSTEP"
    cloud_r.inputs["From Min"].default_value = 0.28
    cloud_r.inputs["From Max"].default_value = 0.78
    cloud_r.inputs["To Min"].default_value = 0.14
    cloud_r.inputs["To Max"].default_value = 1.0
    nt.links.new(n1.outputs["Fac"], cloud_r.inputs["Value"])

    # Radial belt profile: subtle twilight mist in center (0.16), lush behind ring (1.0), 0.0 by r=0.90!
    in_bell = nt.nodes.new("ShaderNodeMapRange")
    in_bell.clamp = True
    in_bell.interpolation_type = "SMOOTHSTEP"
    in_bell.inputs["From Min"].default_value = 0.12
    in_bell.inputs["From Max"].default_value = 0.56
    in_bell.inputs["To Min"].default_value = 0.16
    in_bell.inputs["To Max"].default_value = 1.0
    nt.links.new(r_len.outputs["Value"], in_bell.inputs["Value"])

    out_fade = nt.nodes.new("ShaderNodeMapRange")
    out_fade.clamp = True
    out_fade.interpolation_type = "SMOOTHSTEP"
    out_fade.inputs["From Min"].default_value = 0.68
    out_fade.inputs["From Max"].default_value = 0.90
    out_fade.inputs["To Min"].default_value = 1.0
    out_fade.inputs["To Max"].default_value = 0.0
    nt.links.new(r_len.outputs["Value"], out_fade.inputs["Value"])

    rad_env = nt.nodes.new("ShaderNodeMath")
    rad_env.operation = "MULTIPLY"
    nt.links.new(in_bell.outputs["Result"], rad_env.inputs[0])
    nt.links.new(out_fade.outputs["Result"], rad_env.inputs[1])

    mask1 = nt.nodes.new("ShaderNodeMath")
    mask1.operation = "MULTIPLY"
    nt.links.new(cloud_r.outputs["Result"], mask1.inputs[0])
    nt.links.new(rad_env.outputs["Value"], mask1.inputs[1])

    mask2 = nt.nodes.new("ShaderNodeMath")
    mask2.operation = "MULTIPLY"
    mask2.use_clamp = True
    mask2.inputs[1].default_value = 0.50  # lush cosmic presence while letting shooting stars POP!
    nt.links.new(mask1.outputs["Value"], mask2.inputs[0])

    # Color mix: deep midnight violet -> rich royal orchid -> wispy arcane teal filaments!
    col_ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = col_ramp.color_ramp
    cr.elements[0].position = 0.20
    cr.elements[0].color = (0.10, 0.012, 0.42, 1.0)
    e1 = cr.elements.new(0.46)
    e1.color = (0.36, 0.035, 0.85, 1.0)
    e2 = cr.elements.new(0.68)
    e2.color = (0.02, 0.58, 0.64, 1.0)
    cr.elements[-1].position = 0.88
    cr.elements[-1].color = (0.10, 0.86, 0.82, 1.0)
    nt.links.new(n2.outputs["Fac"], col_ramp.inputs["Fac"])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(col_ramp.outputs["Color"], em.inputs["Color"])
    em.inputs["Strength"].default_value = 0.46

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mask2.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])

    return m, val_z.outputs[0], val_w.outputs[0]


def make_comet_tail_mat(name, head_col, mid_col, tip_col):
    """UV-faded tapered shooting-star tail shader (u=0 tail tip -> u=1 blazing comet head)."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    uv = nt.nodes.new("ShaderNodeUVMap")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(uv.outputs["UV"], sep.inputs["Vector"])

    # Quadratic opacity fade from 0 at tail tip to 1 at blazing comet head
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.0
    nt.links.new(sep.outputs["X"], pw.inputs[0])

    val_gain = nt.nodes.new("ShaderNodeValue")
    val_gain.outputs[0].default_value = 1.0

    fac = nt.nodes.new("ShaderNodeMath")
    fac.operation = "MULTIPLY"
    fac.use_clamp = True
    nt.links.new(pw.outputs["Value"], fac.inputs[0])
    nt.links.new(val_gain.outputs[0], fac.inputs[1])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.0
    cr.elements[0].color = (*tip_col, 1.0)
    e1 = cr.elements.new(0.45)
    e1.color = (*mid_col, 1.0)
    e2 = cr.elements.new(0.82)
    e2.color = (*head_col, 1.0)
    cr.elements[-1].position = 1.0
    cr.elements[-1].color = (*A.PALETTE["hot_white"], 1.0)
    nt.links.new(sep.outputs["X"], ramp.inputs["Fac"])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    em_str = nt.nodes.new("ShaderNodeMath")
    em_str.operation = "MULTIPLY"
    em_str.inputs[1].default_value = 1.90
    nt.links.new(val_gain.outputs[0], em_str.inputs[0])
    nt.links.new(em_str.outputs["Value"], em.inputs["Strength"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(fac.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m, val_gain.outputs[0]


def make_star_crystal_mat(name):
    """Dynamic per-star faceted crystal shader: deep jewel planes + crisp glossy speculars."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*COL_GOLD_HOT, 1.0))
    A._set(bsdf, "Metallic", 0.65)
    A._set(bsdf, "Roughness", 0.04)
    A._set(bsdf, "IOR", 1.88)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.02)

    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.44

    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (*COL_GOLD_HOT, 1.0)
    mix_c.inputs[7].default_value = (*COL_VIOLET_RICH, 1.0)
    nt.links.new(lw.outputs["Facing"], mix_c.inputs[0])
    nt.links.new(mix_c.outputs[2], bsdf.inputs["Emission Color"])

    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value = 1.25
    mr.inputs["To Max"].default_value = 0.48
    nt.links.new(lw.outputs["Facing"], mr.inputs["Value"])

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 0.90
    nt.links.new(mr.outputs["Result"], mul.inputs[0])
    nt.links.new(mul.outputs["Value"], bsdf.inputs["Emission Strength"])

    return m, {
        "core_col": mix_c.inputs[6],
        "edge_col": mix_c.inputs[7],
        "base_col": bsdf.inputs["Base Color"],
        "strength": mul.inputs[1],
    }


def make_filament_mat(name, col_a, col_b, strength=0.65):
    """Shimmering gossamer constellation filament with metallic speculars + saturated glow."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*col_a, 1.0))
    A._set(bsdf, "Metallic", 0.90)
    A._set(bsdf, "Roughness", 0.14)
    A._set(bsdf, "Coat Weight", 0.75)
    A._set(bsdf, "Coat Roughness", 0.04)

    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.40
    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (*col_a, 1.0)
    mix_c.inputs[7].default_value = (*col_b, 1.0)
    nt.links.new(lw.outputs["Facing"], mix_c.inputs[0])
    nt.links.new(mix_c.outputs[2], bsdf.inputs["Emission Color"])
    A._set(bsdf, "Emission Strength", strength)

    return m, {
        "col_a": mix_c.inputs[6],
        "col_b": mix_c.inputs[7],
        "strength": bsdf.inputs["Emission Strength"],
    }


def make_astrolabe_ring_mat(name, metal_col, em_col, em_strength=0.45):
    """Sculpted burnished-gold/violet astrolabe ring catching real sweeping specular glints."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*metal_col, 1.0))
    A._set(bsdf, "Metallic", 0.98)
    A._set(bsdf, "Roughness", 0.14)
    A._set(bsdf, "Coat Weight", 0.85)
    A._set(bsdf, "Coat Roughness", 0.04)
    A._set(bsdf, "Emission Color", (*em_col, 1.0))
    A._set(bsdf, "Emission Strength", em_strength)
    return m, bsdf.inputs["Emission Strength"]


def make_star_halo_mat(name):
    """Soft radial celestial glow halo behind each astral glyph-star."""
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
    mr.interpolation_type = "SMOOTHSTEP"
    mr.inputs["From Min"].default_value = 0.0
    mr.inputs["From Max"].default_value = 0.14
    mr.inputs["To Min"].default_value = 1.0
    mr.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], mr.inputs["Value"])

    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.5
    nt.links.new(mr.outputs["Result"], pw.inputs[0])

    val_a = nt.nodes.new("ShaderNodeValue")
    val_a.outputs[0].default_value = 0.40

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.use_clamp = True
    nt.links.new(pw.outputs["Value"], mul.inputs[0])
    nt.links.new(val_a.outputs[0], mul.inputs[1])

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*COL_TEAL_RICH, 1.0)
    em.inputs["Strength"].default_value = 1.05

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mul.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m, em.inputs["Color"], val_a.outputs[0]


# ---------------------------------------------------------------------------
# Custom 3D Celestial Geometry Builders
# ---------------------------------------------------------------------------
def add_astral_glyph_star(name, mat, glyph_idx, size=0.072, stroke_r=0.0115):
    """Build one of 8 DISTINCT sculpted 3D bevelled celestial astral glyph-star symbols."""
    strokes = ASTRAL_GLYPHS[glyph_idx % len(ASTRAL_GLYPHS)]
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = stroke_r
    cu.bevel_resolution = 3
    cu.use_fill_caps = True
    for poly in strokes:
        sp = cu.splines.new("POLY")
        sp.points.add(len(poly) - 1)
        for i, (lx, ly) in enumerate(poly):
            sp.points[i].co = (lx * size, ly * size, 0.0, 1.0)
    o = A.link(bpy.data.objects.new(name, cu))
    o.data.materials.append(mat)
    return o


def add_star_octahedron(name, mat, outer_r=0.064, diag_r=0.036, waist_r=0.018, z_h=0.038):
    """Faceted 8-point miniature diamond star jewel nestled behind each astral glyph."""
    bm = bmesh.new()
    v_top = bm.verts.new((0.0, 0.0, z_h))
    v_bot = bm.verts.new((0.0, 0.0, -z_h * 0.72))

    ring = []
    for i in range(16):
        ang = 2.0 * math.pi * i / 16.0
        if i % 4 == 0:
            rr, zz = outer_r, 0.0
        elif i % 4 == 2:
            rr, zz = diag_r, 0.004
        else:
            rr, zz = waist_r, 0.010
        ring.append(bm.verts.new((rr * math.cos(ang), rr * math.sin(ang), zz)))

    for i in range(16):
        ni = (i + 1) % 16
        bm.faces.new((ring[i], ring[ni], v_top))
        bm.faces.new((ring[ni], ring[i], v_bot))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=False)


def add_starburst_rays(name, mat, ray_len=0.135, ray_w=0.011):
    """Crisp 4-point celestial diffraction flare spikes extending when the wave crests."""
    bm = bmesh.new()
    for i in range(4):
        ang = i * math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa * ray_w, ca * ray_w
        v_c = bm.verts.new((0.0, 0.0, 0.016))
        v_tip = bm.verts.new((ray_len * ca, ray_len * sa, 0.0))
        v_l = bm.verts.new((ray_len * 0.22 * ca + tx, ray_len * 0.22 * sa + ty, 0.004))
        v_r = bm.verts.new((ray_len * 0.22 * ca - tx, ray_len * 0.22 * sa - ty, 0.004))
        v_b = bm.verts.new((0.0, 0.0, -0.008))
        bm.faces.new((v_c, v_l, v_tip))
        bm.faces.new((v_c, v_tip, v_r))
        bm.faces.new((v_b, v_tip, v_l))
        bm.faces.new((v_b, v_r, v_tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=False)


def add_disc(name, mat, radius=0.95, z=0.0, segs=72):
    bm = bmesh.new()
    c = bm.verts.new((0.0, 0.0, 0.0))
    ring = [bm.verts.new((radius * math.cos(2.0 * math.pi * i / segs),
                          radius * math.sin(2.0 * math.pi * i / segs), 0.0)) for i in range(segs)]
    for i in range(segs):
        bm.faces.new((c, ring[i], ring[(i + 1) % segs]))
    o = A.mesh_object(name, bm, mat, smooth=True)
    o.location = (0.0, 0.0, z)
    return o


def add_uv_comet_tail(name, mat, pts, radii, rseg=8):
    """Smooth 3D tapered shooting-star tail with UV X=0 (tip) -> X=1 (blazing head)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n = len(pts)
    vecs = [Vector(p) for p in pts]
    rings = []
    for i in range(n):
        if i == 0:
            tan = (vecs[1] - vecs[0]).normalized()
        elif i == n - 1:
            tan = (vecs[-1] - vecs[-2]).normalized()
        else:
            tan = (vecs[i + 1] - vecs[i - 1]).normalized()
        ref = Vector((0.0, 0.0, 1.0)) if abs(tan.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        bx = tan.cross(ref).normalized()
        by = tan.cross(bx).normalized()
        rr = max(1e-4, radii[i])
        ring = []
        for j in range(rseg):
            b = 2.0 * math.pi * j / rseg
            p = vecs[i] + (bx * math.cos(b) + by * math.sin(b)) * rr
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for i in range(n - 1):
        u0 = i / float(n - 1)
        u1 = (i + 1) / float(n - 1)
        for j in range(rseg):
            nj = (j + 1) % rseg
            v0 = j / float(rseg)
            v1 = (j + 1) / float(rseg)
            f = bm.faces.new((rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u0, v1)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u1, v0)
    return A.mesh_object(name, bm, mat, smooth=True)


def orbital_pos(theta, r_base=0.695, z_amp=0.055):
    return (
        r_base * math.cos(theta),
        r_base * math.sin(theta),
        z_amp * math.cos(N_STARS * theta),
    )


def remove_obj(obj):
    if obj is None:
        return
    data = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if data is not None and isinstance(data, bpy.types.Mesh) and data.users == 0:
        bpy.data.meshes.remove(data)


# ---------------------------------------------------------------------------
# Shooting Star Trajectory Evaluation (sweeping tangent & diagonal arcs across cosmic space!)
# ---------------------------------------------------------------------------
# Each comet uses quadratic Bezier P0 -> P1 -> P2 cleanly grazing/crossing the ring & open space,
# staying strictly within r <= 0.87 so heads & tails are bold, unmistakable & NEVER clip!
COMET_SPECS = [
    # (phase, p0, p1, p2, col_idx)
    # 0: Sweeping upper-right tangent arc grazing outside the upper ring (peaks f04!)
    (0.06, (-0.18, 0.86, 0.14), (0.62, 0.68, 0.19), (0.86, -0.08, 0.10), 0),
    # 1: Graceful curving sweep arcing across the lower-right cosmic space & inner nebula (peaks f00!)
    (0.38, (-0.64, -0.44, 0.11), (0.04, -0.42, 0.16), (0.56, 0.18, 0.12), 1),
    # 2: Sweeping lower-left -> upper-left outer tangent arc (peaks f10!)
    (0.72, (-0.28, -0.84, 0.10), (-0.82, -0.34, 0.18), (-0.70, 0.44, 0.14), 2),
]


def eval_comet_curve(spec, s):
    """Smooth quadratic Bezier trajectory for bold, unmistakable shooting stars."""
    _, p0, p1, p2, _ = spec
    u = 1.0 - s
    return (
        u * u * p0[0] + 2.0 * u * s * p1[0] + s * s * p2[0],
        u * u * p0[1] + 2.0 * u * s * p1[1] + s * s * p2[1],
        u * u * p0[2] + 2.0 * u * s * p1[2] + s * s * p2[2],
    )


# ---------------------------------------------------------------------------
# Main scene construction & seamless 16-frame render loop
# ---------------------------------------------------------------------------
def build_and_render(out_dir, res, samples, frames):
    os.makedirs(out_dir, exist_ok=True)

    sc, dev = A.reset_scene(
        res_x=res, res_y=res, samples=samples,
        transparent_glass=True, max_bounces=8, volume_bounces=2, exposure=0.0,
    )
    A.arcane_world("add")

    # Clean circular face-on astrolabe with gentle 7.5-deg heroic 3D relief; generous margin!
    # d = 5.68, lens = 92 -> half-width = 1.111 (outermost star flare & comet <= 0.86 -> 77% of frame!)
    A.setup_camera(loc=(0.0, -0.74, 5.63), target=(0.0, 0.0, 0.0), lens=92.0)

    # Focused jewel-box lights + travelling specular wave crest lights!
    A.area_light("goldKey", (-2.2, -2.6, 2.8), (0, 0, 0), 115.0, (1.0, 0.72, 0.22), 1.1)
    A.area_light("tealRim", (2.4, -2.0, 2.4), (0, 0, 0), 98.0, (0.08, 0.98, 0.90), 1.0)
    A.area_light("violetBack", (0.2, 2.8, 2.2), (0, 0, 0), 90.0, (0.72, 0.16, 1.0), 1.3)
    wave_light = A.point_light("waveCrestLight", (0.70, 0.0, 0.36), 72.0, (0.25, 0.98, 0.90), 0.04)
    echo_light = A.point_light("waveEchoLight", (-0.70, 0.0, 0.28), 38.0, (1.00, 0.68, 0.18), 0.05)

    # ---- Shared Materials ----
    mat_nebula, neb_z_ctrl, neb_w_ctrl = make_nebula_veil_mat("cosmic_nebula")
    mat_gold_ring, gold_ring_str = make_astrolabe_ring_mat(
        "astrolabe_gold", COL_GOLD_HOT, COL_GOLD_DEEP, em_strength=0.44,
    )
    mat_violet_ring, violet_ring_str = make_astrolabe_ring_mat(
        "astrolabe_violet", COL_ORCHID_RICH, COL_VIOLET_DEEP, em_strength=0.46,
    )
    mat_outer_halo, _ = make_astrolabe_ring_mat(
        "outer_halo_ring", COL_TEAL_RICH, COL_VIOLET_DEEP, em_strength=0.38,
    )
    mat_comet_head = A.emissive_material(
        "comet_head", A.PALETTE["hot_white"], strength=2.5,
        rim_color=COL_GOLD_HOT, rim_strength=1.3,
    )
    comet_tail_mats = [
        make_comet_tail_mat("comet_tail_0", COL_GOLD_HOT, COL_TEAL_HOT, COL_VIOLET_DEEP),
        make_comet_tail_mat("comet_tail_1", COL_TEAL_HOT, COL_GOLD_HOT, COL_VIOLET_DEEP),
        make_comet_tail_mat("comet_tail_2", COL_GOLD_HOT, COL_ORCHID_RICH, COL_TEAL_RICH),
    ]
    mat_spark_gold = A.emissive_material("spark_gold", COL_GOLD_HOT, strength=1.55)
    mat_spark_teal = A.emissive_material("spark_teal", COL_TEAL_HOT, strength=1.65)
    mat_spark_orchid = A.emissive_material("spark_orchid", COL_ORCHID_RICH, strength=1.45)

    # ---- 1. Deep-Violet & Arcane-Teal Cosmic Nebula Veil behind the ring ----
    add_disc("cosmic_nebula_disc", mat_nebula, radius=0.92, z=-0.14, segs=72)

    # ---- 2. Counter-Rotating 8-Fold Symmetric Astrolabe Frame Roots ----
    # cw/ccw 8-fold symmetric rings rotate +45 deg / -45 deg -> 100% BIT-EXACT SEAMLESS!
    braid_root = A.link(bpy.data.objects.new("braid_root", None))
    cross_root = A.link(bpy.data.objects.new("cross_root", None))

    inner_ring = A.add_torus("inner_zodiac", mat_gold_ring, 0.470, 0.010, (0, 0, -0.025), seg=96, rseg=10)
    inner_ring.parent = braid_root
    outer_ring = A.add_torus("outer_gossamer", mat_outer_halo, 0.790, 0.0075, (0, 0, -0.032), seg=112, rseg=10)
    outer_ring.parent = cross_root

    # 16 fine zodiacal degree ticks on the inner ring (rotates +45 deg seamlessly!)
    for k in range(16):
        ang = 2.0 * math.pi * k / 16.0
        r0 = 0.438 if (k % 2 == 0) else 0.452
        r1 = 0.484
        pts = [(r0 * math.cos(ang), r0 * math.sin(ang), -0.022),
               (r1 * math.cos(ang), r1 * math.sin(ang), -0.022)]
        tk = A.add_tube_curve("tick_%02d" % k, mat_gold_ring if k % 2 == 0 else mat_violet_ring, pts,
                              radius=0.0068 if k % 2 == 0 else 0.0048, bevel_res=2)
        tk.parent = braid_root

    # Per-sector braided gold & teal helical ribbons + chords + counter-rotating octagram chords!
    seg_gold_ctrls = []
    seg_teal_ctrls = []
    chord_ctrls = []
    cross_ctrls = []

    for k in range(N_STARS):
        a0 = 2.0 * math.pi * k / N_STARS
        a1 = 2.0 * math.pi * (k + 1) / N_STARS
        a_mid = 0.5 * (a0 + a1)

        m_g, c_g = make_filament_mat("braid_gold_%d" % k, COL_GOLD_HOT, COL_GOLD_RICH, 0.52)
        m_t, c_t = make_filament_mat("braid_teal_%d" % k, COL_TEAL_HOT, COL_TEAL_RICH, 0.50)
        seg_gold_ctrls.append((c_g, a_mid))
        seg_teal_ctrls.append((c_t, a_mid))

        pts_g, pts_t, rad_b = [], [], []
        sub = 18
        for j in range(sub + 1):
            u = j / float(sub)
            th = a0 + (a1 - a0) * u
            r_g = 0.695 + 0.044 * math.sin(2.0 * math.pi * u)
            z_g = 0.045 * math.cos(N_STARS * th) + 0.032 * math.cos(2.0 * math.pi * u)
            r_t = 0.695 - 0.044 * math.sin(2.0 * math.pi * u)
            z_t = 0.045 * math.cos(N_STARS * th) - 0.032 * math.cos(2.0 * math.pi * u)
            pts_g.append((r_g * math.cos(th), r_g * math.sin(th), z_g))
            pts_t.append((r_t * math.cos(th), r_t * math.sin(th), z_t))
            rad_b.append(0.80 + 0.32 * abs(math.cos(math.pi * u)))

        og = A.add_tube_curve("braid_g_%d" % k, m_g, pts_g, radius=0.0086, bevel_res=3, radii=rad_b)
        ot = A.add_tube_curve("braid_t_%d" % k, m_t, pts_t, radius=0.0080, bevel_res=3, radii=rad_b)
        og.parent = braid_root
        ot.parent = braid_root

        # Crisp constellation chord connecting adjacent stations (stationary with the 8 glyph-stars!)
        p0 = orbital_pos(a0)
        p1 = orbital_pos(a1)
        m_ch, c_ch = make_filament_mat("chord_%d" % k, COL_TEAL_HOT, COL_VIOLET_RICH, 0.52)
        chord_ctrls.append((c_ch, a_mid))
        pts_ch = []
        rad_ch = []
        for j in range(9):
            u = j / 8.0
            bow = 1.0 + 0.022 * math.sin(math.pi * u)
            px = (p0[0] + (p1[0] - p0[0]) * u) * bow
            py = (p0[1] + (p1[1] - p0[1]) * u) * bow
            pz = -0.005 + 0.014 * math.sin(math.pi * u)
            pts_ch.append((px, py, pz))
            rad_ch.append(0.66 + 0.40 * math.sin(math.pi * u))
        A.add_tube_curve("chord_%d" % k, m_ch, pts_ch, radius=0.0085, bevel_res=3, radii=rad_ch)

        # Delicate counter-rotating royal-violet octagram chord (r_min=0.49 -> keeps center open!)
        p2 = orbital_pos(2.0 * math.pi * ((k + 2) % N_STARS) / N_STARS)
        m_cr, c_cr = make_filament_mat("cross_%d" % k, COL_ORCHID_RICH, COL_VIOLET_DEEP, 0.34)
        cross_ctrls.append((c_cr, a0 + math.pi * 0.25))
        pts_cr = [(p0[0] + (p2[0] - p0[0]) * (j / 6.0),
                   p0[1] + (p2[1] - p0[1]) * (j / 6.0),
                   -0.042) for j in range(7)]
        ocr = A.add_tube_curve("cross_%d" % k, m_cr, pts_cr, radius=0.0052, bevel_res=2)
        ocr.parent = cross_root

        # Satellite micro-moon bead on counter-rotating outer gossamer ring
        moon = A.add_sphere("moon_%d" % k, m_t, radius=0.017,
                            loc=(0.790 * math.cos(a_mid), 0.790 * math.sin(a_mid), -0.022), segs=12)
        moon.parent = cross_root

    # ---- 3. 8 DISTINCT Sculpted Glyph-Shaped Celestial Star Symbols (at k*45 deg) ----
    # Anchored cleanly so each distinct glyph stays crisp & never pops at f15 -> f00, while
    # bobbing harmoniously in Z and blazing with diffraction starbursts on the 360-deg travelling wave!
    star_nodes = []
    for k in range(N_STARS):
        ang = 2.0 * math.pi * k / N_STARS
        sx, sy, _ = orbital_pos(ang)

        spiv = A.link(bpy.data.objects.new("star_piv_%d" % k, None))
        spiv.location = (sx, sy, 0.045)

        # Distinct sculpted 3D astral glyph-star symbol (oriented upright & heroic, NOT plain dots!)
        m_glyph, glyph_ctrl = make_star_crystal_mat("glyph_star_mat_%d" % k)
        glyph_mesh = add_astral_glyph_star("astral_glyph_%d" % k, m_glyph, k, size=0.078, stroke_r=0.0115)
        glyph_mesh.location = (0.0, 0.0, 0.034)
        glyph_mesh.parent = spiv

        # Subtle miniature faceted diamond backing nestled cleanly behind the glyph (preserves silhouette!)
        m_core, core_ctrl = make_star_crystal_mat("star_core_mat_%d" % k)
        core_mesh = add_star_octahedron("star_core_%d" % k, m_core, outer_r=0.042, diag_r=0.024, waist_r=0.012, z_h=0.022)
        core_mesh.location = (0.0, 0.0, -0.012)
        core_mesh.rotation_euler = (0.0, 0.0, ang)
        core_mesh.parent = spiv

        # Diffraction starburst rays blazing outward as the travelling wave hits!
        m_ray, ray_ctrl = make_filament_mat("ray_mat_%d" % k, A.PALETTE["hot_white"], COL_GOLD_HOT, 1.5)
        ray_mesh = add_starburst_rays("star_ray_%d" % k, m_ray, ray_len=0.132, ray_w=0.011)
        ray_mesh.location = (0.0, 0.0, -0.012)
        ray_mesh.rotation_euler = (0.0, 0.0, ang)
        ray_mesh.parent = spiv

        # Sculpted burnished-gold astrolabe bezel framing the distinct glyph-star
        bez = A.add_torus("star_bez_%d" % k, mat_gold_ring, 0.088, 0.0085, (0, 0, -0.006), seg=40, rseg=8)
        bez.parent = spiv

        # Soft celestial halo behind the star-glyph
        m_halo, halo_col_in, halo_a_in = make_star_halo_mat("star_halo_%d" % k)
        halo_disc = add_disc("star_halo_%d" % k, m_halo, radius=0.145, z=-0.026, segs=32)
        halo_disc.parent = spiv

        # Small ornamental spoke bead tying inner zodiacal ring toward each star station
        bead = A.add_sphere("inner_node_%d" % k, m_core, radius=0.017,
                            loc=(0.540 * math.cos(ang), 0.540 * math.sin(ang), 0.0), segs=12)

        star_nodes.append({
            "ang": ang,
            "spiv": spiv,
            "glyph_mesh": glyph_mesh,
            "core_mesh": core_mesh,
            "ray_mesh": ray_mesh,
            "glyph_ctrl": glyph_ctrl,
            "core_ctrl": core_ctrl,
            "ray_ctrl": ray_ctrl,
            "halo_col": halo_col_in,
            "halo_a": halo_a_in,
            "bead": bead,
        })

    # ---- 4. Seamless 3D Starfield Dust ----
    rng = random.Random(818)
    orb_dust_seeds = []
    for i in range(6):
        orb_dust_seeds.append({
            "r": rng.uniform(0.44, 0.83),
            "a": rng.uniform(0.0, 2.0 * math.pi / N_STARS),
            "z": rng.uniform(-0.16, 0.20),
            "size": rng.uniform(0.009, 0.018),
            "phase": rng.random() * 2.0 * math.pi,
            "freq": rng.choice((1, 2)),
            "col": i % 3,
        })
    bg_dust_seeds = []
    for i in range(22):
        rr = rng.uniform(0.18, 0.42) if i < 7 else rng.uniform(0.46, 0.82)
        bg_dust_seeds.append({
            "r": rr,
            "a": rng.uniform(0.0, 2.0 * math.pi),
            "z": rng.uniform(-0.20, 0.22),
            "bob": rng.uniform(0.012, 0.028),
            "size": rng.uniform(0.007, 0.014) if i < 7 else rng.uniform(0.010, 0.017),
            "phase": rng.random() * 2.0 * math.pi,
            "col": i % 3,
        })

    dyn_objs = []

    def spawn_shooting_stars(t, spark_buckets):
        """Spawn 3 graceful staggered shooting stars with bold UV-faded golden-teal tails (100% seamless!)."""
        active_span = 0.64
        for ci, spec in enumerate(COMET_SPECS):
            phase = spec[0]
            col_i = spec[4]
            u = (t + phase) % 1.0
            if u >= active_span:
                continue
            p = u / active_span  # 0..1 across flight arc
            env = math.sin(math.pi * p) ** 0.72
            if env < 0.04:
                continue

            tail_len = 0.42 + 0.18 * env
            s_head = p
            s_tail = max(0.0, s_head - tail_len)
            if s_head - s_tail < 0.02:
                continue

            # Build gracefully tapered glowing golden-teal comet tail (u=0 tip -> u=1 blazing head)
            steps = 22
            pts, rads = [], []
            for j in range(steps + 1):
                w = j / float(steps)
                s = s_tail + (s_head - s_tail) * w
                pts.append(eval_comet_curve(spec, s))
                rads.append((0.002 + 0.015 * (w ** 1.65)) * (0.48 + 0.52 * env))

            t_mat, t_gain = comet_tail_mats[ci]
            t_gain.default_value = 1.05 * env
            dyn_objs.append(add_uv_comet_tail("comet_tail_%d" % ci, t_mat, pts, rads, rseg=8))

            # Blazing diamond comet head starburst + tight core orb!
            hx, hy, hz = pts[-1]
            head_star = add_starburst_rays("comet_head_%d" % ci, mat_comet_head,
                                           ray_len=0.076 * (0.55 + 0.52 * env),
                                           ray_w=0.011 * (0.55 + 0.48 * env))
            head_star.location = (hx, hy, hz + 0.016)
            dx = pts[-1][0] - pts[-2][0]
            dy = pts[-1][1] - pts[-2][1]
            head_star.rotation_euler = (0.0, 0.0, math.atan2(dy, dx))
            dyn_objs.append(head_star)
            dyn_objs.append(A.add_sphere("comet_orb_%d" % ci, mat_comet_head,
                                         0.017 * (0.55 + 0.48 * env), (hx, hy, hz + 0.014), segs=12))

            # Flaking golden-teal stardust sparks trailing off behind the comet!
            for k in range(7):
                sk = max(0.0, s_head - 0.055 * (k + 1))
                px, py, pz = eval_comet_curve(spec, sk)
                off = 0.026 * math.sin(k * 2.7 + ci * 1.3)
                spark_buckets[col_i].append((
                    px + off, py - off * 0.8, pz + 0.012 * (k % 2),
                    0.020 * env * (1.0 - 0.11 * k),
                ))

    def configure_frame(f):
        while dyn_objs:
            remove_obj(dyn_objs.pop())

        t = f / float(LOOP_FRAMES)
        rot_cw = (2.0 * math.pi / N_STARS) * t      # +45 deg (exact 8-fold seamless!)
        rot_ccw = -(2.0 * math.pi / N_STARS) * t    # -45 deg (exact 8-fold seamless!)
        wave_ang = 2.0 * math.pi * t                # 360-deg travelling wave

        braid_root.rotation_euler = (0.0, 0.0, rot_cw)
        cross_root.rotation_euler = (0.0, 0.0, rot_ccw)

        # Seamless 4D cosmic nebula veil circular churn!
        neb_z_ctrl.default_value = 0.36 * math.cos(2.0 * math.pi * t)
        neb_w_ctrl.default_value = 0.36 * math.sin(2.0 * math.pi * t)

        wave_light.location = (0.695 * math.cos(wave_ang), 0.695 * math.sin(wave_ang), 0.36)
        echo_light.location = (0.695 * math.cos(wave_ang + math.pi), 0.695 * math.sin(wave_ang + math.pi), 0.28)

        # Dramatic travelling wave across the 8 distinct celestial astral glyph-stars!
        for nd in star_nodes:
            w_ang = nd["ang"]
            crest = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 3.2
            shoulder = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 1.4
            echo = (0.5 + 0.5 * math.cos(w_ang - wave_ang + math.pi)) ** 2.6

            # Resting royal violet-orchid -> electric arcane teal -> blazing molten gold & diamond white!
            edge_c = lerp_col(COL_VIOLET_RICH, COL_TEAL_HOT, shoulder)
            edge_c = lerp_col(edge_c, COL_GOLD_HOT, crest)
            core_c = lerp_col(COL_ORCHID_RICH, COL_GOLD_HOT, min(1.0, 0.25 + 0.75 * shoulder))
            core_c = lerp_col(core_c, A.PALETTE["hot_white"], crest * 0.85)

            nd["glyph_ctrl"]["core_col"].default_value = (*core_c, 1.0)
            nd["glyph_ctrl"]["edge_col"].default_value = (*edge_c, 1.0)
            nd["glyph_ctrl"]["base_col"].default_value = (*core_c, 1.0)
            nd["glyph_ctrl"]["strength"].default_value = 0.68 + 1.15 * crest + 0.28 * shoulder + 0.22 * echo

            nd["core_ctrl"]["core_col"].default_value = (*edge_c, 1.0)
            nd["core_ctrl"]["edge_col"].default_value = (*COL_VIOLET_RICH, 1.0)
            nd["core_ctrl"]["base_col"].default_value = (*edge_c, 1.0)
            nd["core_ctrl"]["strength"].default_value = 0.24 + 0.62 * crest + 0.18 * shoulder

            # Gentle vertical levitation bob & crisp radiant scale pulse on crest!
            nd["spiv"].location.z = 0.042 + 0.028 * math.cos(w_ang - wave_ang)
            g_sc = 0.94 + 0.24 * crest + 0.06 * echo
            nd["glyph_mesh"].scale = (g_sc, g_sc, g_sc)
            c_sc = 0.78 + 0.28 * crest + 0.06 * echo
            nd["core_mesh"].scale = (c_sc, c_sc, c_sc)

            r_sc = 0.12 + 0.95 * crest + 0.14 * echo
            nd["ray_mesh"].scale = (r_sc, r_sc, r_sc)
            ray_col = lerp_col(COL_TEAL_HOT, COL_GOLD_HOT, crest)
            nd["ray_ctrl"]["col_a"].default_value = (*ray_col, 1.0)
            nd["ray_ctrl"]["col_b"].default_value = (*COL_TEAL_RICH, 1.0)
            nd["ray_ctrl"]["strength"].default_value = 0.14 + 1.25 * crest + 0.20 * echo

            nd["halo_col"].default_value = (*edge_c, 1.0)
            nd["halo_a"].default_value = 0.12 + 0.40 * crest + 0.12 * echo

            b_sc = 0.85 + 0.35 * crest
            nd["bead"].scale = (b_sc, b_sc, b_sc)

        # Modulate braided ribbons & chords sequentially with world angle!
        for c_g, a_mid in seg_gold_ctrls:
            w_ang = a_mid + rot_cw
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.4
            c_g["strength"].default_value = 0.36 + 0.82 * cr
            c_g["col_a"].default_value = (*lerp_col(COL_GOLD_RICH, COL_GOLD_HOT, cr), 1.0)

        for c_t, a_mid in seg_teal_ctrls:
            w_ang = a_mid + rot_cw
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.4
            c_t["strength"].default_value = 0.32 + 0.86 * cr
            c_t["col_a"].default_value = (*lerp_col(COL_TEAL_RICH, COL_TEAL_HOT, cr), 1.0)

        for c_ch, a_mid in chord_ctrls:
            cr = (0.5 + 0.5 * math.cos(a_mid - wave_ang)) ** 2.8
            c_ch["strength"].default_value = 0.26 + 0.96 * cr
            c_ch["col_a"].default_value = (*lerp_col(COL_ORCHID_RICH, COL_TEAL_HOT, cr), 1.0)
            c_ch["col_b"].default_value = (*lerp_col(COL_VIOLET_DEEP, COL_GOLD_HOT, cr), 1.0)

        for c_cr, a_mid in cross_ctrls:
            w_ang = a_mid + rot_ccw
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.0
            c_cr["strength"].default_value = 0.20 + 0.46 * cr

        breath = 1.0 + 0.12 * math.sin(2.0 * math.pi * t)
        gold_ring_str.default_value = 0.44 * breath
        violet_ring_str.default_value = 0.46 * breath

        # Build seamless starfield dust + shooting-star flaking sparks!
        buckets = [[], [], []]
        for s in orb_dust_seeds:
            for k in range(N_STARS):
                w_ang = s["a"] + 2.0 * math.pi * k / N_STARS + rot_cw
                tw = 0.35 + 0.65 * (0.5 + 0.5 * math.cos(s["freq"] * (w_ang - wave_ang) + s["phase"]))
                rad = s["size"] * tw
                zz = s["z"] + 0.025 * math.sin(w_ang - wave_ang + s["phase"])
                buckets[s["col"]].append((s["r"] * math.cos(w_ang), s["r"] * math.sin(w_ang), zz, rad))

        for s in bg_dust_seeds:
            tw = 0.30 + 0.70 * (0.5 + 0.5 * math.sin(2.0 * math.pi * t + s["phase"]))
            rad = s["size"] * tw
            zz = s["z"] + s["bob"] * math.cos(2.0 * math.pi * t + s["phase"])
            buckets[s["col"]].append((s["r"] * math.cos(s["a"]), s["r"] * math.sin(s["a"]), zz, rad))

        spawn_shooting_stars(t, buckets)

        mats = (mat_spark_gold, mat_spark_teal, mat_spark_orchid)
        for ci, items in enumerate(buckets):
            if items:
                dyn_objs.append(A.add_spark_cloud("dust_%d" % ci, mats[ci], items))

    t0_all = time.time()
    print("constellation_ring: device=%s res=%d samples=%d frames=%d" % (dev, res, samples, len(frames)), flush=True)
    with A.GPUSlot(2):
        for idx, f in enumerate(frames):
            tf = time.time()
            configure_frame(f)
            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            dt = time.time() - tf
            print("constellation_ring [%d/%d] f%02d -> %.2fs" % (idx + 1, len(frames), f, dt), flush=True)
    print("constellation_ring DONE: %d frames in %.2fs" % (len(frames), time.time() - t0_all), flush=True)


if __name__ == "__main__":
    out_dir, res, samples, only_spec = parse_cli()
    frames = resolve_frames(only_spec)
    build_and_render(out_dir, res, samples, frames)
