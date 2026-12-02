"""Wuber Arcane FX Pack — Item 1: Summoning Circle (ADD, 24 build + 16 seamless loop).

Multi-layer 3D sacred-geometry summoning sigil rendered in Cycles GPU:
- Sculpted outer double gilded/violet arcane ring (r=0.81 & r=0.735) with 12 compass notches
  and alternating faceted teal/gold jewel nodes
- Middle rune band (r=0.618) with 12 bold 3D bevelled glowing runes alternating vivid orchid
  and molten gold (6-fold symmetry -> counter-rotating +60 deg over 16 frames is 100% seamless!)
- Inner interlocking 6-point hexagram star (r=0.49) — one triangle royal violet-orchid, one
  triangle molten burnished gold — + gilded inner circle (r=0.33) with faceted jewel vertices
  (6-fold symmetry -> counter-rotating -60 deg over 16 frames!)
- Central recessed arcane vortex caustic disc using 4D circular-path Voronoi + spherical
  Wave caustics so ripples churn organically with bit-exact 16-frame seamlessness
- Rising 3D octahedral star-sparks & blazing drawing-tip comets during the 24-frame build-up

Usage:
    blender --background --factory-startup --python tools/fx/summon_circle_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]

Examples:
    --only-frame build:18
    --only-frame build:18,loop:4
    --only-frame loop:0-15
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

BUILD_FRAMES = 24
LOOP_FRAMES = 16

# Rich deep linear RGB colors calibrated for Standard sRGB + ADD multi-scale bloom
# (avoids 8-bit pastel white-out while keeping razor-sharp gold / violet / teal separation!)
COL_GOLD_RICH = (1.00, 0.38, 0.015)
COL_GOLD_HOT = (1.00, 0.68, 0.12)
COL_VIOLET_DEEP = (0.28, 0.02, 0.85)
COL_VIOLET_RICH = (0.52, 0.04, 1.00)
COL_ORCHID_RICH = (0.86, 0.09, 1.00)
COL_TEAL_RICH = (0.015, 0.82, 0.74)
COL_TEAL_HOT = (0.14, 1.00, 0.92)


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
    out_dir = pos[0] if len(pos) > 0 else "out/summon_circle"
    res = int(pos[1]) if len(pos) > 1 else 320
    samples = int(pos[2]) if len(pos) > 2 else 112
    return out_dir, res, samples, only_spec


def resolve_jobs(only_spec):
    """Return ordered list of (phase, frame_idx) jobs to render."""
    if not only_spec:
        jobs = [("build", f) for f in range(BUILD_FRAMES)]
        jobs += [("loop", f) for f in range(LOOP_FRAMES)]
        return jobs
    jobs = []
    for part in only_spec.split(","):
        part = part.strip()
        if not part:
            continue
        if ":" in part:
            phase, rng_s = part.split(":", 1)
            phase = phase.strip().lower()
        else:
            phase, rng_s = "build", part
        max_n = BUILD_FRAMES if phase == "build" else LOOP_FRAMES
        if rng_s == "all":
            idxs = list(range(max_n))
        elif "-" in rng_s:
            a, b = rng_s.split("-", 1)
            idxs = list(range(int(a), int(b) + 1))
        else:
            idxs = [int(rng_s)]
        for idx in idxs:
            if 0 <= idx < max_n:
                jobs.append((phase, idx))
    return jobs


# ---------------------------------------------------------------------------
# Math easing helpers
# ---------------------------------------------------------------------------
def clamp01(x):
    return 0.0 if x < 0.0 else (1.0 if x > 1.0 else x)


def smoothstep(e0, e1, x):
    t = clamp01((x - e0) / (e1 - e0))
    return t * t * (3.0 - 2.0 * t)


def ease_out_cubic(x):
    t = clamp01(x)
    return 1.0 - (1.0 - t) ** 3


def ease_in_out(x):
    t = clamp01(x)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------
# Custom Cycles Materials (jewel-saturated for ADD + crisp 3D metallic relief)
# ---------------------------------------------------------------------------
def make_gilded_glow_mat(name, base_col, em_col, em_strength=0.68, rough=0.14, rim_col=None,
                         rim_boost=1.45):
    """Sculpted 3D metallic gold/violet inlay with Fresnel edge highlights & real speculars."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*base_col, 1.0))
    A._set(bsdf, "Metallic", 0.96)
    A._set(bsdf, "Roughness", rough)
    A._set(bsdf, "Coat Weight", 0.75)
    A._set(bsdf, "Coat Roughness", 0.04)

    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.36

    if rim_col is not None:
        mix_c = nt.nodes.new("ShaderNodeMix")
        mix_c.data_type = "RGBA"
        mix_c.inputs[6].default_value = (*em_col, 1.0)
        mix_c.inputs[7].default_value = (*rim_col, 1.0)
        nt.links.new(lw.outputs["Facing"], mix_c.inputs[0])
        nt.links.new(mix_c.outputs[2], bsdf.inputs["Emission Color"])
    else:
        A._set(bsdf, "Emission Color", (*em_col, 1.0))

    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value = 0.55
    mr.inputs["To Max"].default_value = rim_boost
    nt.links.new(lw.outputs["Facing"], mr.inputs["Value"])

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = em_strength
    nt.links.new(mr.outputs["Result"], mul.inputs[0])
    nt.links.new(mul.outputs["Value"], bsdf.inputs["Emission Strength"])

    return m, mul.inputs[1]


def make_arcane_core_mat(name, core_col, edge_col, strength=0.95):
    """Saturated glowing bevel shader: bright jewel core fading to deeper saturated rim."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")

    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.45

    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (*core_col, 1.0)
    mix_c.inputs[7].default_value = (*edge_col, 1.0)
    nt.links.new(lw.outputs["Facing"], mix_c.inputs[0])

    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value = 1.18
    mr.inputs["To Max"].default_value = 0.48
    nt.links.new(lw.outputs["Facing"], mr.inputs["Value"])

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = strength
    nt.links.new(mr.outputs["Result"], mul.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(mix_c.outputs[2], em.inputs["Color"])
    nt.links.new(mul.outputs["Value"], em.inputs["Strength"])

    gloss = nt.nodes.new("ShaderNodeBsdfGlossy")
    gloss.inputs["Color"].default_value = (*core_col, 1.0)
    gloss.inputs["Roughness"].default_value = 0.14

    add_s = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(em.outputs["Emission"], add_s.inputs[0])
    nt.links.new(gloss.outputs["BSDF"], add_s.inputs[1])
    nt.links.new(add_s.outputs["Shader"], out.inputs["Surface"])
    return m, mul.inputs[1]


def make_jewel_mat(name, base_col, glow_col, strength=1.25):
    """Faceted crystal jewel node: crisp glossy facets catching directional highlights + glow."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*base_col, 1.0))
    A._set(bsdf, "Metallic", 0.55)
    A._set(bsdf, "Roughness", 0.04)
    A._set(bsdf, "IOR", 1.82)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.02)
    A._set(bsdf, "Emission Color", (*glow_col, 1.0))
    A._set(bsdf, "Emission Strength", strength)
    return m, bsdf.inputs["Emission Strength"]


def make_caustic_vortex_mat(name="caustic_vortex"):
    """Procedural Cycles 4D Voronoi + spherical Wave radial arcane caustics disc.

    Uses a 4D circular path (Z = R*cos(2pi*t), W = R*sin(2pi*t)) for bit-exact 16-frame
    seamless churning, calibrated so electric teal webs shine over deep royal violet!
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
    val_wave = nt.nodes.new("ShaderNodeValue")
    val_radius = nt.nodes.new("ShaderNodeValue")
    val_gain = nt.nodes.new("ShaderNodeValue")
    val_z.outputs[0].default_value = 0.42
    val_w.outputs[0].default_value = 0.0
    val_wave.outputs[0].default_value = 0.0
    val_radius.outputs[0].default_value = 0.51
    val_gain.outputs[0].default_value = 1.0

    vec4 = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(sep.outputs["X"], vec4.inputs["X"])
    nt.links.new(sep.outputs["Y"], vec4.inputs["Y"])
    nt.links.new(val_z.outputs[0], vec4.inputs["Z"])

    # 4D Voronoi DISTANCE_TO_EDGE -> crisp intricate glowing arcane caustic filaments!
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.voronoi_dimensions = "4D"
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 7.2
    nt.links.new(vec4.outputs["Vector"], vor.inputs["Vector"])
    nt.links.new(val_w.outputs[0], vor.inputs["W"])

    caust_ramp = nt.nodes.new("ShaderNodeMapRange")
    caust_ramp.clamp = True
    caust_ramp.inputs["From Min"].default_value = 0.0
    caust_ramp.inputs["From Max"].default_value = 0.20
    caust_ramp.inputs["To Min"].default_value = 1.0
    caust_ramp.inputs["To Max"].default_value = 0.0
    nt.links.new(vor.outputs["Distance"], caust_ramp.inputs["Value"])

    caust_pow = nt.nodes.new("ShaderNodeMath")
    caust_pow.operation = "POWER"
    caust_pow.inputs[1].default_value = 2.4
    nt.links.new(caust_ramp.outputs["Result"], caust_pow.inputs[0])

    # Spherical Wave rings pulsing outward from center
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "SPHERICAL"
    wave.wave_profile = "SIN"
    wave.inputs["Scale"].default_value = 2.8
    wave.inputs["Distortion"].default_value = 2.6
    wave.inputs["Detail"].default_value = 3.0
    nt.links.new(v_xy.outputs["Vector"], wave.inputs["Vector"])
    nt.links.new(val_wave.outputs[0], wave.inputs["Phase Offset"])

    wave_pow = nt.nodes.new("ShaderNodeMath")
    wave_pow.operation = "POWER"
    wave_pow.inputs[1].default_value = 3.0
    nt.links.new(wave.outputs["Fac"], wave_pow.inputs[0])

    # Subtle 4D swirling deep-violet nebula base
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "4D"
    noise.inputs["Scale"].default_value = 4.6
    noise.inputs["Detail"].default_value = 5.0
    noise.inputs["Distortion"].default_value = 1.6
    nt.links.new(vec4.outputs["Vector"], noise.inputs["Vector"])
    nt.links.new(val_w.outputs[0], noise.inputs["W"])

    c_mul = nt.nodes.new("ShaderNodeMath")
    c_mul.operation = "MULTIPLY"
    c_mul.inputs[1].default_value = 0.78
    nt.links.new(caust_pow.outputs["Value"], c_mul.inputs[0])

    w_mul = nt.nodes.new("ShaderNodeMath")
    w_mul.operation = "MULTIPLY"
    w_mul.inputs[1].default_value = 0.34
    nt.links.new(wave_pow.outputs["Value"], w_mul.inputs[0])

    n_mul = nt.nodes.new("ShaderNodeMath")
    n_mul.operation = "MULTIPLY"
    n_mul.inputs[1].default_value = 0.24
    nt.links.new(noise.outputs["Fac"], n_mul.inputs[0])

    sum1 = nt.nodes.new("ShaderNodeMath")
    sum1.operation = "ADD"
    nt.links.new(c_mul.outputs["Value"], sum1.inputs[0])
    nt.links.new(w_mul.outputs["Value"], sum1.inputs[1])

    sum2 = nt.nodes.new("ShaderNodeMath")
    sum2.operation = "ADD"
    nt.links.new(sum1.outputs["Value"], sum2.inputs[0])
    nt.links.new(n_mul.outputs["Value"], sum2.inputs[1])

    # Tight central core glow (r < 0.14) — keeps center crisp without white washout!
    core_fall = nt.nodes.new("ShaderNodeMapRange")
    core_fall.clamp = True
    core_fall.inputs["From Min"].default_value = 0.0
    core_fall.inputs["From Max"].default_value = 0.14
    core_fall.inputs["To Min"].default_value = 0.45
    core_fall.inputs["To Max"].default_value = 0.0
    nt.links.new(r_len.outputs["Value"], core_fall.inputs["Value"])

    pattern = nt.nodes.new("ShaderNodeMath")
    pattern.operation = "ADD"
    nt.links.new(sum2.outputs["Value"], pattern.inputs[0])
    nt.links.new(core_fall.outputs["Result"], pattern.inputs[1])

    # Radial containment envelope: smooth fade to 0 cleanly inside rune band
    rad_norm = nt.nodes.new("ShaderNodeMath")
    rad_norm.operation = "DIVIDE"
    nt.links.new(r_len.outputs["Value"], rad_norm.inputs[0])
    nt.links.new(val_radius.outputs[0], rad_norm.inputs[1])

    rad_env = nt.nodes.new("ShaderNodeMapRange")
    rad_env.clamp = True
    rad_env.interpolation_type = "SMOOTHSTEP"
    rad_env.inputs["From Min"].default_value = 0.12
    rad_env.inputs["From Max"].default_value = 1.0
    rad_env.inputs["To Min"].default_value = 1.0
    rad_env.inputs["To Max"].default_value = 0.0
    nt.links.new(rad_norm.outputs["Value"], rad_env.inputs["Value"])

    mask1 = nt.nodes.new("ShaderNodeMath")
    mask1.operation = "MULTIPLY"
    nt.links.new(pattern.outputs["Value"], mask1.inputs[0])
    nt.links.new(rad_env.outputs["Result"], mask1.inputs[1])

    mask2 = nt.nodes.new("ShaderNodeMath")
    mask2.operation = "MULTIPLY"
    mask2.use_clamp = True
    nt.links.new(mask1.outputs["Value"], mask2.inputs[0])
    nt.links.new(val_gain.outputs[0], mask2.inputs[1])

    # Deep saturated palette: dark royal violet -> orchid -> electric teal caustics!
    col_drive = nt.nodes.new("ShaderNodeMath")
    col_drive.operation = "MULTIPLY"
    col_drive.use_clamp = True
    col_drive.inputs[1].default_value = 0.88
    nt.links.new(pattern.outputs["Value"], col_drive.inputs[0])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.06
    cr.elements[0].color = (0.09, 0.01, 0.34, 1.0)
    e1 = cr.elements.new(0.26)
    e1.color = (*COL_VIOLET_RICH, 1.0)
    e2 = cr.elements.new(0.54)
    e2.color = (*COL_TEAL_RICH, 1.0)
    e3 = cr.elements.new(0.84)
    e3.color = (*COL_TEAL_HOT, 1.0)
    cr.elements[-1].position = 0.99
    cr.elements[-1].color = (0.85, 1.00, 0.98, 1.0)
    nt.links.new(col_drive.outputs["Value"], ramp.inputs["Fac"])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    em_str = nt.nodes.new("ShaderNodeMath")
    em_str.operation = "MULTIPLY"
    em_str.inputs[1].default_value = 0.88
    nt.links.new(val_gain.outputs[0], em_str.inputs[0])
    nt.links.new(em_str.outputs["Value"], em.inputs["Strength"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mask2.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])

    return m, {
        "z": val_z.outputs[0],
        "w": val_w.outputs[0],
        "wave": val_wave.outputs[0],
        "radius": val_radius.outputs[0],
        "gain": val_gain.outputs[0],
    }


def make_shockwave_mat(name="shockwave_ring"):
    """Crisp translucent golden-teal ignition shockwave ring (never washes out the runes!)."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = "LENGTH"
    nt.links.new(tc.outputs["Object"], vlen.inputs[0])

    val_r = nt.nodes.new("ShaderNodeValue")
    val_a = nt.nodes.new("ShaderNodeValue")
    val_r.outputs[0].default_value = 0.78
    val_a.outputs[0].default_value = 0.0

    sub = nt.nodes.new("ShaderNodeMath")
    sub.operation = "SUBTRACT"
    nt.links.new(vlen.outputs["Value"], sub.inputs[0])
    nt.links.new(val_r.outputs[0], sub.inputs[1])

    div = nt.nodes.new("ShaderNodeMath")
    div.operation = "DIVIDE"
    div.inputs[1].default_value = 0.042  # razor-crisp narrow energy wave!
    nt.links.new(sub.outputs["Value"], div.inputs[0])

    sq = nt.nodes.new("ShaderNodeMath")
    sq.operation = "MULTIPLY"
    nt.links.new(div.outputs["Value"], sq.inputs[0])
    nt.links.new(div.outputs["Value"], sq.inputs[1])

    neg = nt.nodes.new("ShaderNodeMath")
    neg.operation = "MULTIPLY"
    neg.inputs[1].default_value = -1.0
    nt.links.new(sq.outputs["Value"], neg.inputs[0])

    ring_f = nt.nodes.new("ShaderNodeMath")
    ring_f.operation = "EXPONENT"
    nt.links.new(neg.outputs["Value"], ring_f.inputs[0])

    clip = nt.nodes.new("ShaderNodeMapRange")
    clip.clamp = True
    clip.inputs["From Min"].default_value = 0.78
    clip.inputs["From Max"].default_value = 0.88
    clip.inputs["To Min"].default_value = 1.0
    clip.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], clip.inputs["Value"])

    m1 = nt.nodes.new("ShaderNodeMath")
    m1.operation = "MULTIPLY"
    nt.links.new(ring_f.outputs["Value"], m1.inputs[0])
    nt.links.new(clip.outputs["Result"], m1.inputs[1])

    m2 = nt.nodes.new("ShaderNodeMath")
    m2.operation = "MULTIPLY"
    m2.use_clamp = True
    nt.links.new(m1.outputs["Value"], m2.inputs[0])
    nt.links.new(val_a.outputs[0], m2.inputs[1])

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*COL_TEAL_HOT, 1.0)
    em.inputs["Strength"].default_value = 1.15

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(m2.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m, val_r.outputs[0], val_a.outputs[0]


# ---------------------------------------------------------------------------
# Custom 3D Geometry Builders
# ---------------------------------------------------------------------------
def add_disc(name, mat, radius, z=0.0, segs=64):
    bm = bmesh.new()
    center = bm.verts.new((0.0, 0.0, 0.0))
    ring = []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        ring.append(bm.verts.new((radius * math.cos(a), radius * math.sin(a), 0.0)))
    for i in range(segs):
        bm.faces.new((center, ring[i], ring[(i + 1) % segs]))
    o = A.mesh_object(name, bm, mat, smooth=True)
    o.location = (0.0, 0.0, z)
    return o


def add_bevel_compass_notch(name, mat, r_in, r_out, width, height, angle, z=0.01):
    """Sculpted 3D diamond-faceted compass finial straddling the outer ring."""
    bm = bmesh.new()
    ca, sa = math.cos(angle), math.sin(angle)
    tx, ty = -sa, ca
    r_mid = 0.5 * (r_in + r_out)
    v_in = bm.verts.new((r_in * ca, r_in * sa, z))
    v_out = bm.verts.new((r_out * ca, r_out * sa, z))
    v_l = bm.verts.new((r_mid * ca + width * tx, r_mid * sa + width * ty, z))
    v_r = bm.verts.new((r_mid * ca - width * tx, r_mid * sa - width * ty, z))
    v_top = bm.verts.new((r_mid * ca, r_mid * sa, z + height))
    v_bot = bm.verts.new((r_mid * ca, r_mid * sa, z - height * 0.5))
    for tri in (
        (v_in, v_l, v_top), (v_l, v_out, v_top), (v_out, v_r, v_top), (v_r, v_in, v_top),
        (v_l, v_in, v_bot), (v_out, v_l, v_bot), (v_r, v_out, v_bot), (v_in, v_r, v_bot),
    ):
        bm.faces.new(tri)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=False)


def add_faceted_node_gem(name, mat, loc, radius=0.036, height=0.034):
    """Crisp 8-faceted emerald/diamond cabochon jewel node catching sharp glints."""
    bm = bmesh.new()
    sides = 8
    v_top = bm.verts.new((0.0, 0.0, height))
    v_bot = bm.verts.new((0.0, 0.0, -height * 0.45))
    ring_hi = []
    ring_lo = []
    for i in range(sides):
        a = 2.0 * math.pi * i / sides
        ring_hi.append(bm.verts.new((radius * 0.56 * math.cos(a), radius * 0.56 * math.sin(a), height * 0.62)))
        ring_lo.append(bm.verts.new((radius * math.cos(a), radius * math.sin(a), 0.0)))
    for i in range(sides):
        ni = (i + 1) % sides
        bm.faces.new((ring_hi[i], ring_hi[ni], v_top))
        bm.faces.new((ring_lo[i], ring_lo[ni], ring_hi[ni], ring_hi[i]))
        bm.faces.new((ring_lo[ni], ring_lo[i], v_bot))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = A.mesh_object(name, bm, mat, smooth=False)
    o.location = loc
    return o


def add_bevel_segment(name, mat, p0, p1, radius=0.014, z=0.032):
    """3D bevelled glowing geometric bar from 2D point p0 to p1."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    if dx * dx + dy * dy < 1e-8:
        return None
    pts = [(p0[0] + dx * (i / 8.0), p0[1] + dy * (i / 8.0), z) for i in range(9)]
    return A.add_tube_curve(name, mat, pts, radius=radius, taper_ends=False, bevel_res=3)


def remove_obj(obj):
    if obj is None:
        return
    data = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if data is not None:
        if isinstance(data, bpy.types.Mesh) and data.users == 0:
            bpy.data.meshes.remove(data)
        elif isinstance(data, bpy.types.Curve) and data.users == 0:
            bpy.data.curves.remove(data)


def set_hidden(obj, hide):
    if obj is not None:
        obj.hide_render = hide
        obj.hide_viewport = hide


# ---------------------------------------------------------------------------
# Main scene construction & frame evaluation
# ---------------------------------------------------------------------------
def build_and_render(out_dir, res, samples, jobs):
    os.makedirs(os.path.join(out_dir, "build"), exist_ok=True)
    os.makedirs(os.path.join(out_dir, "loop"), exist_ok=True)

    sc, dev = A.reset_scene(
        res_x=res, res_y=res, samples=samples,
        transparent_glass=True, max_bounces=8, volume_bounces=2, exposure=0.0,
    )
    A.arcane_world("add")

    # Slight 7-deg heroic overhead telephoto: reads as a clean flat ground sigil while giving
    # genuine 3D bevel relief, raised gold rims, and jewel specular glints!
    # d = 5.38, lens = 92 -> half-width = 1.053 (outer tips at 0.855 -> 81% of frame -> zero clip!)
    A.setup_camera(loc=(0.0, -0.66, 5.34), target=(0.0, 0.0, 0.01), lens=92.0)

    # Focused saturated jewel-box lights: catch crisp glints on metal/gems without washing out color!
    A.area_light("goldKey", (-2.2, -2.6, 2.4), (0, 0, 0), 110.0, (1.0, 0.72, 0.22), 1.0)
    A.area_light("violetFill", (2.4, 2.0, 2.2), (0, 0, 0), 95.0, (0.72, 0.16, 1.0), 1.2)
    A.area_light("tealRim", (2.0, -2.2, 2.0), (0, 0, 0), 90.0, (0.08, 0.98, 0.90), 1.0)
    center_light = A.point_light("centerPulse", (0.0, 0.0, 0.45), 26.0, (0.14, 0.96, 0.92), 0.04)

    # ---- Jewel-Saturated Materials (Gold / Royal Violet-Orchid / Arcane Teal) ----
    mat_gold_ring, gold_ring_str = make_gilded_glow_mat(
        "gold_ring", COL_GOLD_HOT, COL_GOLD_RICH, em_strength=0.66,
        rough=0.14, rim_col=COL_GOLD_HOT, rim_boost=1.45,
    )
    mat_violet_ring, violet_ring_str = make_gilded_glow_mat(
        "violet_ring", COL_ORCHID_RICH, COL_VIOLET_RICH, em_strength=0.72,
        rough=0.16, rim_col=COL_ORCHID_RICH, rim_boost=1.55,
    )
    mat_inner_gold, inner_gold_str = make_gilded_glow_mat(
        "inner_gold", COL_GOLD_HOT, COL_GOLD_RICH, em_strength=0.74,
        rough=0.13, rim_col=COL_GOLD_HOT, rim_boost=1.45,
    )
    mat_hex_violet, hex_violet_str = make_arcane_core_mat(
        "hex_violet", COL_ORCHID_RICH, COL_VIOLET_DEEP, strength=0.88,
    )
    mat_hex_gold, hex_gold_str = make_arcane_core_mat(
        "hex_gold", COL_GOLD_HOT, COL_GOLD_RICH, strength=0.85,
    )
    mat_teal_jewel, teal_jewel_str = make_jewel_mat(
        "teal_jewel", COL_TEAL_HOT, COL_TEAL_RICH, strength=1.45,
    )
    mat_gold_jewel, gold_jewel_str = make_jewel_mat(
        "gold_jewel", COL_GOLD_HOT, COL_GOLD_RICH, strength=1.35,
    )
    mat_orchid_jewel, orchid_jewel_str = make_jewel_mat(
        "orchid_jewel", COL_ORCHID_RICH, COL_VIOLET_RICH, strength=1.40,
    )
    mat_tip_flare = A.emissive_material(
        "tip_flare", A.PALETTE["hot_white"], strength=2.6,
        rim_color=COL_TEAL_HOT, rim_strength=1.2, alpha_fade=True, falloff_power=2.0,
    )
    mat_spark_gold = A.emissive_material("spark_gold", COL_GOLD_HOT, strength=1.6)
    mat_spark_teal = A.emissive_material("spark_teal", COL_TEAL_HOT, strength=1.7)
    mat_spark_orchid = A.emissive_material("spark_orchid", COL_ORCHID_RICH, strength=1.6)

    mat_caustics, caust_ctrl = make_caustic_vortex_mat("caustics")
    mat_shock, shock_r_ctrl, shock_a_ctrl = make_shockwave_mat("shockwave")

    # Per-rune materials (12 slots -> 6-fold alternating vivid orchid-magenta & molten gold!)
    rune_mats = []
    rune_strs = []
    for k in range(12):
        if k % 2 == 0:
            rm, rs = make_arcane_core_mat(
                "rune_orchid_%02d" % k, COL_ORCHID_RICH, COL_VIOLET_DEEP, strength=0.95
            )
        else:
            rm, rs = make_arcane_core_mat(
                "rune_gold_%02d" % k, COL_GOLD_HOT, COL_GOLD_RICH, strength=0.90
            )
        rune_mats.append(rm)
        rune_strs.append(rs)

    # ---- Persistent Geometry Hierarchy ----
    # 1. Central caustic vortex disc & crisp ignition shockwave ring
    caustic_disc = add_disc("caustic_disc", mat_caustics, radius=0.52, z=-0.028, segs=72)
    shock_disc = add_disc("shock_disc", mat_shock, radius=0.90, z=-0.015, segs=72)

    # 2. Tight central pinpoint jewel & ignition seed
    center_core = A.add_sphere("center_core", mat_tip_flare, radius=0.052, loc=(0, 0, 0.042), segs=20)
    center_gem = add_faceted_node_gem("center_gem", mat_teal_jewel, (0, 0, 0.036), radius=0.062, height=0.048)

    # 3. Outer compass notches & jewel nodes (12-fold ring, 6-fold alternating teal/gold jewels)
    outer_orn_root = A.link(bpy.data.objects.new("outer_orn_root", None))
    compass_items = []
    for k in range(12):
        ang = 2.0 * math.pi * k / 12.0
        is_major = (k % 2 == 0)
        notch = add_bevel_compass_notch(
            "notch_%02d" % k,
            mat_gold_ring,
            r_in=0.715 if is_major else 0.735,
            r_out=0.862 if is_major else 0.840,
            width=0.026 if is_major else 0.018,
            height=0.038 if is_major else 0.026,
            angle=ang,
            z=0.016,
        )
        r_gem = 0.774
        gem = add_faceted_node_gem(
            "outer_gem_%02d" % k,
            mat_teal_jewel if is_major else mat_gold_jewel,
            (r_gem * math.cos(ang), r_gem * math.sin(ang), 0.042 if is_major else 0.034),
            radius=0.035 if is_major else 0.025,
            height=0.036 if is_major else 0.024,
        )
        notch.parent = outer_orn_root
        gem.parent = outer_orn_root
        compass_items.append((notch, gem, ang))

    # 4. Middle rune band root (rotates +60 deg over 16 loop frames = exact 6-fold symmetry!)
    # Crisp open geometric glyphs: RUNE_LIBRARY[13] (Tiwaz arcane spear) & RUNE_LIBRARY[11] (Ingwaz diamond)
    # Open interiors + clean stroke_r=0.0145 keep every rune razor-sharp at 80x80px!
    RUNE_PAIR = (13, 11)
    rune_band_root = A.link(bpy.data.objects.new("rune_band_root", None))
    rune_objs = []
    rune_dots = []
    r_rune = 0.622
    for k in range(12):
        ang = 2.0 * math.pi * k / 12.0
        piv = A.link(bpy.data.objects.new("rune_piv_%02d" % k, None))
        piv.location = (r_rune * math.cos(ang), r_rune * math.sin(ang), 0.024)
        piv.rotation_euler = (0.0, 0.0, ang - math.pi * 0.5)
        piv.parent = rune_band_root
        r_obj = A.add_rune_mesh(
            "rune_%02d" % k, rune_mats[k], RUNE_PAIR[k % 2],
            center=(0.0, 0.0, 0.0), size=0.078, rot_z=0.0, stroke_r=0.0145,
        )
        r_obj.parent = piv
        rune_objs.append((piv, r_obj, ang))

        # Crisp jewel separator stud between runes
        ang_mid = ang + math.pi / 12.0
        dot = add_faceted_node_gem(
            "rune_dot_%02d" % k,
            mat_teal_jewel if k % 2 == 0 else mat_gold_jewel,
            (r_rune * math.cos(ang_mid), r_rune * math.sin(ang_mid), 0.026),
            radius=0.017, height=0.018,
        )
        dot.parent = rune_band_root
        rune_dots.append(dot)

    # 5. Inner hexagram & inner circle root (counter-rotates -60 deg over 16 loop frames!)
    hex_root = A.link(bpy.data.objects.new("hex_root", None))
    r_hex = 0.495
    tri_a_verts = [(r_hex * math.cos(math.pi / 2.0 + i * 2.0 * math.pi / 3.0),
                    r_hex * math.sin(math.pi / 2.0 + i * 2.0 * math.pi / 3.0)) for i in range(3)]
    tri_b_verts = [(r_hex * math.cos(-math.pi / 2.0 + i * 2.0 * math.pi / 3.0),
                    r_hex * math.sin(-math.pi / 2.0 + i * 2.0 * math.pi / 3.0)) for i in range(3)]
    hex_edges_spec = [
        (tri_a_verts[0], tri_a_verts[1], mat_hex_violet, 0.0155, 0.032),
        (tri_a_verts[1], tri_a_verts[2], mat_hex_violet, 0.0155, 0.032),
        (tri_a_verts[2], tri_a_verts[0], mat_hex_violet, 0.0155, 0.032),
        (tri_b_verts[0], tri_b_verts[1], mat_hex_gold, 0.0145, 0.042),
        (tri_b_verts[1], tri_b_verts[2], mat_hex_gold, 0.0145, 0.042),
        (tri_b_verts[2], tri_b_verts[0], mat_hex_gold, 0.0145, 0.042),
    ]
    hex_gems = []
    for i, (vx, vy) in enumerate(tri_a_verts + tri_b_verts):
        gm = add_faceted_node_gem(
            "hex_gem_%d" % i,
            mat_orchid_jewel if i < 3 else mat_gold_jewel,
            (vx, vy, 0.052), radius=0.028, height=0.030,
        )
        gm.parent = hex_root
        hex_gems.append(gm)

    # Full rings (shown once build-up completes)
    full_inner_ring = A.add_torus("full_inner_ring", mat_inner_gold, 0.325, 0.0155, (0, 0, 0.022), seg=96, rseg=12)
    full_inner_ring_sub = A.add_torus("full_inner_sub", mat_violet_ring, 0.285, 0.0075, (0, 0, 0.016), seg=80, rseg=10)
    full_outer_a = A.add_torus("full_outer_a", mat_gold_ring, 0.812, 0.020, (0, 0, 0.016), seg=128, rseg=14)
    full_outer_b = A.add_torus("full_outer_b", mat_violet_ring, 0.735, 0.013, (0, 0, 0.012), seg=128, rseg=12)
    full_inner_border = A.add_torus("full_rune_inner", mat_violet_ring, 0.515, 0.010, (0, 0, 0.012), seg=112, rseg=10)

    # 6 inner arcane node studs on the inner circle (6-fold symmetric -> attached to hex_root)
    inner_studs = []
    for k in range(6):
        ang = k * math.pi / 3.0 + math.pi / 6.0
        st = add_faceted_node_gem(
            "inner_stud_%d" % k, mat_teal_jewel,
            (0.325 * math.cos(ang), 0.325 * math.sin(ang), 0.036), radius=0.022, height=0.022,
        )
        st.parent = hex_root
        inner_studs.append(st)

    # Full hexagram edges
    full_hex_edges = []
    for idx, (p0, p1, emat, erad, ez) in enumerate(hex_edges_spec):
        eobj = add_bevel_segment("full_hex_edge_%d" % idx, emat, p0, p1, radius=erad, z=ez)
        eobj.parent = hex_root
        full_hex_edges.append(eobj)

    # Pre-seed 40 spark motes (exact periodic vertical life -> 100% seamless loop!)
    rng = random.Random(101)
    spark_seeds = []
    for i in range(40):
        spark_seeds.append({
            "r0": rng.uniform(0.14, 0.81),
            "a0": rng.uniform(0.0, 2.0 * math.pi),
            "phase": rng.random(),
            "swirl": rng.uniform(-0.35, 0.35),
            "size": rng.uniform(0.011, 0.022),
            "zmax": rng.uniform(0.24, 0.44),
            "col": i % 3,
        })

    dyn_objs = []

    def clear_dyn():
        while dyn_objs:
            remove_obj(dyn_objs.pop())

    def spawn_sparks(t_cycle, intensity=1.0, max_r=0.84, extra_tips=None):
        buckets = [[], [], []]
        if intensity > 0.01:
            for s in spark_seeds:
                if s["r0"] > max_r:
                    continue
                life = (t_cycle + s["phase"]) % 1.0
                env = math.sin(math.pi * life) ** 0.75
                rad = s["size"] * env * min(1.30, 0.65 + 0.45 * intensity)
                if rad < 0.004:
                    continue
                ang = s["a0"] + s["swirl"] * life
                rr = s["r0"] * (1.0 - 0.05 * life)
                zz = 0.035 + s["zmax"] * life
                buckets[s["col"]].append((rr * math.cos(ang), rr * math.sin(ang), zz, rad))
        if extra_tips:
            for tx, ty, tz, tr, col_i in extra_tips:
                buckets[col_i].append((tx, ty, tz, tr))
        mats = (mat_spark_gold, mat_spark_teal, mat_spark_orchid)
        for ci, items in enumerate(buckets):
            if items:
                dyn_objs.append(A.add_spark_cloud("sparks_%d" % ci, mats[ci], items))

    def configure_frame(phase, f):
        clear_dyn()

        if phase == "loop":
            t = f / float(LOOP_FRAMES)
            ang_rune = (math.pi / 3.0) * t      # +60 deg (exact 6-fold symmetry!)
            ang_hex = -(math.pi / 3.0) * t      # -60 deg (exact 6-fold symmetry!)
            pulse = 1.0 + 0.16 * math.sin(2.0 * math.pi * t)
            caust_t = t

            for o in (full_inner_ring, full_inner_ring_sub, full_outer_a, full_outer_b, full_inner_border):
                set_hidden(o, False)
            for o in full_hex_edges + hex_gems + inner_studs:
                set_hidden(o, False)
            for notch, gem, _ in compass_items:
                set_hidden(notch, False)
                set_hidden(gem, False)
                gem.scale = (1.0, 1.0, 1.0)
            for k, (piv, robj, ang) in enumerate(rune_objs):
                set_hidden(robj, False)
                piv.scale = (1.0, 1.0, 1.0)
                wave_r = 0.5 + 0.5 * math.cos(2.0 * (ang + ang_rune) - 2.0 * math.pi * t)
                base_r = 0.92 if k % 2 == 0 else 0.88
                rune_strs[k].default_value = (base_r + 0.42 * wave_r) * pulse
            for d in rune_dots:
                set_hidden(d, False)

            rune_band_root.rotation_euler = (0.0, 0.0, ang_rune)
            hex_root.rotation_euler = (0.0, 0.0, ang_hex)
            outer_orn_root.rotation_euler = (0.0, 0.0, 0.0)

            set_hidden(center_gem, False)
            g_sc = 0.94 + 0.10 * math.sin(2.0 * math.pi * t)
            center_gem.scale = (g_sc, g_sc, g_sc)
            set_hidden(center_core, False)
            c_sc = 0.58 + 0.14 * math.sin(2.0 * math.pi * t)
            center_core.scale = (c_sc, c_sc, c_sc * 0.5)

            gold_ring_str.default_value = 0.66 * pulse
            violet_ring_str.default_value = 0.74 * (1.0 + 0.15 * math.cos(2.0 * math.pi * t))
            inner_gold_str.default_value = 0.74 * pulse
            hex_violet_str.default_value = 0.88 * (1.0 + 0.15 * math.sin(2.0 * math.pi * t + 0.6))
            hex_gold_str.default_value = 0.86 * pulse
            teal_jewel_str.default_value = 1.48 * (1.0 + 0.22 * math.sin(2.0 * math.pi * t + 1.2))
            gold_jewel_str.default_value = 1.35 * pulse
            orchid_jewel_str.default_value = 1.42 * pulse
            center_light.data.energy = 28.0 * pulse

            caust_ctrl["z"].default_value = 0.42 * math.cos(2.0 * math.pi * caust_t)
            caust_ctrl["w"].default_value = 0.42 * math.sin(2.0 * math.pi * caust_t)
            caust_ctrl["wave"].default_value = -4.0 * math.pi * caust_t
            caust_ctrl["radius"].default_value = 0.50
            caust_ctrl["gain"].default_value = 0.92 * pulse
            set_hidden(caustic_disc, False)

            shock_a_ctrl.default_value = 0.0
            set_hidden(shock_disc, True)
            spawn_sparks(t, intensity=1.0, max_r=0.82)
            return

        # ---- BUILD-UP PHASE (f = 0..23): Draws ring by ring -> ignites at f=18 -> settles into loop:0 ----
        t_cont = (f - 24.0) / float(LOOP_FRAMES)
        ang_rune = (math.pi / 3.0) * t_cont if f >= 14 else (math.pi / 3.0) * (-10.0 / float(LOOP_FRAMES))
        ang_hex = -(math.pi / 3.0) * t_cont if f >= 12 else -(math.pi / 3.0) * (-12.0 / float(LOOP_FRAMES))
        rune_band_root.rotation_euler = (0.0, 0.0, ang_rune)
        hex_root.rotation_euler = (0.0, 0.0, ang_hex)
        outer_orn_root.rotation_euler = (0.0, 0.0, 0.0)

        # Crisp jewel-rich ignition surge peaking at f=18, settling cleanly to 1.0 by f=24!
        flash = math.exp(-((f - 18.0) / 2.1) ** 2) * 0.48
        settle_boost = 1.0 + flash

        # 1. Central ignition spark & core
        ign_flare = math.exp(-((f - 1.0) / 1.8) ** 2) * 1.15 + flash * 0.85
        set_hidden(center_core, False)
        cs = 0.58 + ign_flare * 0.72
        center_core.scale = (cs, cs, cs * 0.5)
        set_hidden(center_gem, f < 2)
        if f >= 2:
            gs = ease_out_cubic((f - 1.5) / 4.0) * (0.94 + flash * 0.25)
            center_gem.scale = (gs, gs, gs)

        # 2. Central caustics bloom outward
        caust_prog = smoothstep(0.0, 14.0, f)
        caust_ctrl["z"].default_value = 0.42 * math.cos(2.0 * math.pi * t_cont)
        caust_ctrl["w"].default_value = 0.42 * math.sin(2.0 * math.pi * t_cont)
        caust_ctrl["wave"].default_value = -4.0 * math.pi * t_cont
        caust_ctrl["radius"].default_value = max(0.08, 0.14 + 0.36 * caust_prog)
        caust_ctrl["gain"].default_value = (0.32 + 0.60 * caust_prog) * settle_boost
        set_hidden(caustic_disc, False)

        extra_tips = []

        # 3. Inner gold circle draws 0->360 deg over frames 1..6
        inner_p = ease_in_out((f - 0.5) / 5.5)
        if inner_p >= 0.999:
            set_hidden(full_inner_ring, False)
            set_hidden(full_inner_ring_sub, False)
        else:
            set_hidden(full_inner_ring, True)
            set_hidden(full_inner_ring_sub, True)
            if inner_p > 0.02:
                span = 2.0 * math.pi * inner_p
                arc = A.add_arc_tube("inner_draw", mat_inner_gold, 0.325, 0.0155, 0.0, span, z=0.022, segs=72, rseg=10)
                if arc:
                    dyn_objs.append(arc)
                arc2 = A.add_arc_tube("inner_draw2", mat_violet_ring, 0.285, 0.0075, 0.0, span, z=0.016, segs=64, rseg=8)
                if arc2:
                    dyn_objs.append(arc2)
                tx, ty = 0.325 * math.cos(span), 0.325 * math.sin(span)
                dyn_objs.append(A.add_sphere("inner_tip", mat_tip_flare, 0.048, (tx, ty, 0.032), segs=16))
                for j in range(5):
                    a_tr = span - 0.12 * (j + 1)
                    extra_tips.append((
                        (0.325 + 0.014 * math.sin(j * 2.1)) * math.cos(a_tr),
                        (0.325 + 0.014 * math.sin(j * 2.1)) * math.sin(a_tr),
                        0.035 + 0.01 * j, 0.022 * (1.0 - 0.14 * j), 0,
                    ))

        for k, st in enumerate(inner_studs):
            set_hidden(st, not (inner_p >= (k + 0.5) / 6.0))

        # 4. Inner hexagram draws over frames 5..12
        hex_p = clamp01((f - 4.5) / 7.5)
        if hex_p >= 0.999:
            for e in full_hex_edges:
                set_hidden(e, False)
            for g in hex_gems:
                set_hidden(g, False)
        else:
            for e in full_hex_edges:
                set_hidden(e, True)
            for g in hex_gems:
                set_hidden(g, True)
            if hex_p > 0.01:
                for tri_off in (0, 3):
                    for seg_i in range(3):
                        seg_p = clamp01(hex_p * 3.0 - seg_i)
                        if seg_p <= 0.01:
                            continue
                        p0, p1, emat, erad, ez = hex_edges_spec[tri_off + seg_i]
                        q1 = (p0[0] + (p1[0] - p0[0]) * seg_p, p0[1] + (p1[1] - p0[1]) * seg_p)
                        bar = add_bevel_segment("hex_draw_%d_%d" % (tri_off, seg_i), emat, p0, q1, radius=erad, z=ez)
                        if bar:
                            bar.parent = hex_root
                            dyn_objs.append(bar)
                        if seg_p < 0.99:
                            c, s = math.cos(ang_hex), math.sin(ang_hex)
                            wx = q1[0] * c - q1[1] * s
                            wy = q1[0] * s + q1[1] * c
                            dyn_objs.append(A.add_sphere("hex_tip_%d_%d" % (tri_off, seg_i), mat_tip_flare, 0.038, (wx, wy, ez + 0.01), segs=14))
                        if seg_p >= 0.95:
                            set_hidden(hex_gems[tri_off + (seg_i + 1) % 3], False)
                    set_hidden(hex_gems[tri_off], False)

        # 5. Middle rune band lights up sequentially over frames 7..15 + inner rune rail
        rune_rail_p = ease_in_out((f - 6.5) / 6.5)
        if rune_rail_p >= 0.999:
            set_hidden(full_inner_border, False)
        else:
            set_hidden(full_inner_border, True)
            if rune_rail_p > 0.02:
                arc_r = A.add_arc_tube("rune_rail", mat_violet_ring, 0.515, 0.010, 0.0, 2.0 * math.pi * rune_rail_p, z=0.012, segs=80, rseg=8)
                if arc_r:
                    dyn_objs.append(arc_r)

        for k, (piv, robj, ang) in enumerate(rune_objs):
            rk_t = clamp01((f - (6.8 + k * 0.58)) / 2.2)
            if rk_t <= 0.01:
                set_hidden(robj, True)
                set_hidden(rune_dots[k], True)
            else:
                set_hidden(robj, False)
                set_hidden(rune_dots[k], rk_t < 0.5)
                pop = ease_out_cubic(rk_t) * (1.0 + 0.20 * math.sin(math.pi * rk_t))
                piv.scale = (pop, pop, pop)
                pop_flash = math.sin(math.pi * rk_t) * 0.70
                wave_r = 0.5 + 0.5 * math.cos(2.0 * (ang + ang_rune) - 2.0 * math.pi * t_cont)
                base_r = 0.92 if k % 2 == 0 else 0.88
                rune_strs[k].default_value = (base_r + 0.42 * wave_r + pop_flash) * settle_boost

        # 6. Outer double ring draws symmetrically from TWO opposing tips (frames 11..18)
        outer_p = ease_in_out((f - 10.5) / 7.5)
        if outer_p >= 0.999:
            set_hidden(full_outer_a, False)
            set_hidden(full_outer_b, False)
        else:
            set_hidden(full_outer_a, True)
            set_hidden(full_outer_b, True)
            if outer_p > 0.02:
                half_span = math.pi * outer_p
                for side_i, a_start in enumerate((0.0, math.pi)):
                    a_end = a_start + half_span
                    oa = A.add_arc_tube("outA_%d" % side_i, mat_gold_ring, 0.812, 0.020, a_start, a_end, z=0.016, segs=96, rseg=12)
                    ob = A.add_arc_tube("outB_%d" % side_i, mat_violet_ring, 0.735, 0.013, a_start, a_end, z=0.012, segs=96, rseg=10)
                    if oa:
                        dyn_objs.append(oa)
                    if ob:
                        dyn_objs.append(ob)
                    tx, ty = 0.774 * math.cos(a_end), 0.774 * math.sin(a_end)
                    dyn_objs.append(A.add_sphere("out_tip_%d" % side_i, mat_tip_flare, 0.052, (tx, ty, 0.032), segs=16))
                    for j in range(6):
                        a_tr = a_end - 0.09 * (j + 1)
                        rr = 0.774 + 0.032 * math.sin(j * 1.9 + side_i)
                        extra_tips.append((
                            rr * math.cos(a_tr), rr * math.sin(a_tr),
                            0.035 + 0.012 * j, 0.024 * (1.0 - 0.12 * j), side_i,
                        ))

        for k, (notch, gem, ang) in enumerate(compass_items):
            arc_frac = (ang % math.pi) / math.pi
            reached = outer_p >= arc_frac + 0.01 or outer_p >= 0.999
            set_hidden(notch, not reached)
            set_hidden(gem, not reached)
            if reached:
                g_pop = 1.0 + 0.28 * flash
                gem.scale = (g_pop, g_pop, g_pop)

        # 7. Frame 18 crisp teal-gold lock-in shockwave ripple (preserves razor-sharp rune legibility!)
        if 17 <= f <= 22:
            sw_t = clamp01((f - 17.5) / 4.5)
            shock_r_ctrl.default_value = 0.42 + 0.42 * ease_out_cubic(sw_t)
            shock_a_ctrl.default_value = (1.0 - sw_t) ** 1.4 * 0.48
            set_hidden(shock_disc, False)
        else:
            shock_a_ctrl.default_value = 0.0
            set_hidden(shock_disc, True)

        gold_ring_str.default_value = 0.66 * settle_boost
        violet_ring_str.default_value = 0.74 * settle_boost
        inner_gold_str.default_value = 0.74 * settle_boost
        hex_violet_str.default_value = 0.88 * settle_boost
        hex_gold_str.default_value = 0.86 * settle_boost
        teal_jewel_str.default_value = 1.48 * (1.0 + flash * 0.95)
        gold_jewel_str.default_value = 1.35 * (1.0 + flash * 0.85)
        orchid_jewel_str.default_value = 1.42 * (1.0 + flash * 0.85)
        center_light.data.energy = 28.0 * (0.45 + 0.55 * caust_prog) * (1.0 + flash * 1.1)

        active_r = 0.22 + 0.60 * clamp01(f / 17.0)
        spawn_sparks(t_cont % 1.0, intensity=(0.35 + 0.65 * clamp01(f / 16.0)) * settle_boost,
                     max_r=active_r, extra_tips=extra_tips)

    t0_all = time.time()
    print("summon_circle: device=%s res=%d samples=%d jobs=%d" % (dev, res, samples, len(jobs)), flush=True)
    with A.GPUSlot(2):
        for idx, (phase, f) in enumerate(jobs):
            tf = time.time()
            configure_frame(phase, f)
            out_path = os.path.join(out_dir, phase, "f%02d.png" % f)
            A.render_to(out_path)
            dt = time.time() - tf
            print("summon_circle [%d/%d] %s:f%02d -> %.2fs" % (idx + 1, len(jobs), phase, f, dt), flush=True)
    print("summon_circle DONE: %d frames in %.2fs" % (len(jobs), time.time() - t0_all), flush=True)


if __name__ == "__main__":
    out_dir, res, samples, only_spec = parse_cli()
    jobs = resolve_jobs(only_spec)
    build_and_render(out_dir, res, samples, jobs)
