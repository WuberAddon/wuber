"""Wuber Hourglass of Stars (Item 6 / R2): 3D enchanted crystal hourglass in Blender Cycles.

24-frame seamless BLEND flipbook (64x64 cell -> 60x60 content, rendered at 448x448 @ 160spp):
- Frames  0..15: Upright hourglass gently levitating; deep cosmic indigo-and-gold star-sand
  studded with sparkling golden & teal star specks drains from the upper crystal bulb in a
  razor-clear blazing golden-white falling thread through the glowing cosmic neck, building
  a glittering cosmic sand mound in the lower bulb.
- Frames 16..23: Graceful 180-degree magic flip around the Y axis punctuated by a crisp
  golden-teal starburst spark flash & expanding arcane waist ring right at the neck!
  Because the gilded caps, 4 fluted gallery pillars (leaving the central vertical axis 100%
  unobstructed behind the falling thread!), inlaid micro-gems, and double-bulb crystal glass
  are strictly 180-degree Y-symmetric, frame 24 equals frame 0 with zero seam.

Usage:
    blender --background --factory-startup --python tools/fx/hourglass_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]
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

TOTAL_FRAMES = 24
POUR_FRAMES = 16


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
    out_dir = pos[0] if len(pos) > 0 else "out_hourglass"
    res = int(pos[1]) if len(pos) > 1 else 448
    samples = int(pos[2]) if len(pos) > 2 else 160

    if only is None or only.lower() == "all":
        frames = list(range(TOTAL_FRAMES))
    else:
        frames = []
        for tok in only.split(","):
            tok = tok.strip()
            if not tok:
                continue
            if "-" in tok:
                a, b = tok.split("-", 1)
                for f in range(int(a), int(b) + 1):
                    if 0 <= f < TOTAL_FRAMES and f not in frames:
                        frames.append(f)
            else:
                f = int(tok)
                if 0 <= f < TOTAL_FRAMES and f not in frames:
                    frames.append(f)
    return out_dir, res, samples, frames


# ---------------------------------------------------------------------------
# Analytic Hourglass Profile & Curves
# ---------------------------------------------------------------------------
def smootherstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def glass_outer_radius(z):
    """Smooth voluptuous double-bulb crystal profile for z in [-0.75, +0.75]."""
    u = abs(z) / 0.75
    u = max(0.0, min(1.0, u))
    bulge = math.sin(math.pi * (u ** 0.82)) ** 1.18
    collar = 0.215 * (u ** 1.75)
    return 0.068 + 0.318 * bulge + collar


def glass_inner_radius(z):
    """Inner cavity radius (sleek crystal wall thickness ~0.013)."""
    u = abs(z) / 0.75
    wall = 0.011 + 0.004 * math.sin(math.pi * min(1.0, u))
    return max(0.044, glass_outer_radius(z) - wall)


# ---------------------------------------------------------------------------
# Shaders (Ultra-Clear Crystal Glass + Deep Cosmic Indigo-Gold Star-Sand + Gold)
# ---------------------------------------------------------------------------
def make_clear_crystal_glass(name="hg_crystal_glass"):
    """Ultra-clear museum crystal glass: 98% clear front window, gleaming curved Fresnel rims!

    Keeps the center of the bulb crystal-clear (zero milky specular wash over the cosmic indigo
    star-sand and golden falling thread!), while curved left/right shoulders catch sharp studio
    white-gold & orchid-teal reflections and subtle refractive depth.
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")

    # Crystal-clear slightly cool-lavender transparent window through the bulb center
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    trans.inputs["Color"].default_value = (0.95, 0.93, 1.0, 1.0)

    # Smooth low-noise refractive Glass BSDF mixed lightly for subtle curved-wall lensing
    glass = nt.nodes.new("ShaderNodeBsdfGlass")
    glass.inputs["Color"].default_value = (0.94, 0.92, 1.0, 1.0)
    glass.inputs["Roughness"].default_value = 0.020
    glass.inputs["IOR"].default_value = 1.48

    # Sharp diamond-white & arcane-teal glossy reflection coat concentrated on curved edges
    gloss_w = nt.nodes.new("ShaderNodeBsdfGlossy")
    gloss_w.inputs["Color"].default_value = (1.0, 0.97, 1.0, 1.0)
    gloss_w.inputs["Roughness"].default_value = 0.016

    gloss_t = nt.nodes.new("ShaderNodeBsdfGlossy")
    gloss_t.inputs["Color"].default_value = (0.36, 0.96, 1.0, 1.0)
    gloss_t.inputs["Roughness"].default_value = 0.045

    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.34

    # High power (2.9) pushes specular reflections cleanly to the curved glass silhouette!
    pw_edge = nt.nodes.new("ShaderNodeMath")
    pw_edge.operation = "POWER"
    pw_edge.inputs[1].default_value = 2.9
    nt.links.new(lw.outputs["Facing"], pw_edge.inputs[0])

    # Clear crystal body (only 12% glass refraction in center -> zero milky haze over sand!)
    mix_body = nt.nodes.new("ShaderNodeMixShader")
    mix_body.inputs["Fac"].default_value = 0.12
    nt.links.new(trans.outputs["BSDF"], mix_body.inputs[1])
    nt.links.new(glass.outputs["BSDF"], mix_body.inputs[2])

    mix_gloss = nt.nodes.new("ShaderNodeMixShader")
    mix_gloss.inputs["Fac"].default_value = 0.44
    nt.links.new(gloss_w.outputs["BSDF"], mix_gloss.inputs[1])
    nt.links.new(gloss_t.outputs["BSDF"], mix_gloss.inputs[2])

    mr_refl = nt.nodes.new("ShaderNodeMapRange")
    mr_refl.clamp = True
    mr_refl.inputs["From Min"].default_value = 0.0
    mr_refl.inputs["From Max"].default_value = 1.0
    mr_refl.inputs["To Min"].default_value = 0.015
    mr_refl.inputs["To Max"].default_value = 0.90
    nt.links.new(pw_edge.outputs["Value"], mr_refl.inputs["Value"])

    mix_surf = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mr_refl.outputs["Result"], mix_surf.inputs["Fac"])
    nt.links.new(mix_body.outputs["Shader"], mix_surf.inputs[1])
    nt.links.new(mix_gloss.outputs["Shader"], mix_surf.inputs[2])

    # Let 95% of direct shadow rays pass cleanly through to illuminate cosmic sand & gold sparks
    lp = nt.nodes.new("ShaderNodeLightPath")
    sh_mul = nt.nodes.new("ShaderNodeMath")
    sh_mul.operation = "MULTIPLY"
    sh_mul.inputs[1].default_value = 0.95
    nt.links.new(lp.outputs["Is Shadow Ray"], sh_mul.inputs[0])

    sh_trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    sh_trans.inputs["Color"].default_value = (1.0, 0.99, 1.0, 1.0)

    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(sh_mul.outputs["Value"], mix_sh.inputs["Fac"])
    nt.links.new(mix_surf.outputs["Shader"], mix_sh.inputs[1])
    nt.links.new(sh_trans.outputs["BSDF"], mix_sh.inputs[2])

    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return m


def make_star_sand_material(name="hg_star_sand"):
    """High-contrast cosmic indigo & molten-gold star-sand studded with crisp sparkling stars!

    Eliminates cloudy beige completely: rich deep galaxy-indigo & royal-violet sand bed laced
    with saturated burnished-gold cosmic currents and blazing pinpoint golden & teal stars!
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Metallic", 0.50)
    A._set(bsdf, "Roughness", 0.28)
    A._set(bsdf, "Coat Weight", 0.45)
    A._set(bsdf, "Coat Roughness", 0.12)

    tc = nt.nodes.new("ShaderNodeTexCoord")

    # Fine tactile sand grain micro-bump
    v_fine = nt.nodes.new("ShaderNodeTexVoronoi")
    v_fine.inputs["Scale"].default_value = 62.0
    nt.links.new(tc.outputs["Object"], v_fine.inputs["Vector"])

    # Two star-speck layers: primary golden star crystals + secondary electric-teal micro-stars
    v_star_g = nt.nodes.new("ShaderNodeTexVoronoi")
    v_star_g.inputs["Scale"].default_value = 26.0
    nt.links.new(tc.outputs["Object"], v_star_g.inputs["Vector"])

    v_star_t = nt.nodes.new("ShaderNodeTexVoronoi")
    v_star_t.inputs["Scale"].default_value = 34.0
    v_star_t.inputs["Randomness"].default_value = 0.92
    nt.links.new(tc.outputs["Object"], v_star_t.inputs["Vector"])

    # Swirling deep-galaxy indigo & rich molten-gold sand strata
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 4.6
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Distortion"].default_value = 1.1
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    cr_base = nt.nodes.new("ShaderNodeValToRGB")
    cr_base.color_ramp.elements[0].position = 0.30
    cr_base.color_ramp.elements[0].color = (0.025, 0.015, 0.18, 1.0)    # deep midnight cosmic indigo
    e1 = cr_base.color_ramp.elements.new(0.48)
    e1.color = (0.14, 0.025, 0.44, 1.0)                                 # velvety royal amethyst
    e2 = cr_base.color_ramp.elements.new(0.64)
    e2.color = (0.86, 0.44, 0.03, 1.0)                                  # rich burnished amber-gold vein
    cr_base.color_ramp.elements[-1].position = 0.78
    cr_base.color_ramp.elements[-1].color = (1.00, 0.72, 0.10, 1.0)     # bright molten star-gold
    nt.links.new(noise.outputs["Fac"], cr_base.inputs["Fac"])
    nt.links.new(cr_base.outputs["Color"], bsdf.inputs["Base Color"])

    # Crisp high-contrast emission: dark indigo bed (0.22) + razor-bright gold & teal star specks!
    cr_em = nt.nodes.new("ShaderNodeValToRGB")
    cr_em.color_ramp.elements[0].position = 0.0
    cr_em.color_ramp.elements[0].color = (1.0, 0.94, 0.56, 1.0)         # blazing white-gold star core
    es1 = cr_em.color_ramp.elements.new(0.11)
    es1.color = (1.0, 0.68, 0.06, 1.0)                                  # saturated gold star rim
    es2 = cr_em.color_ramp.elements.new(0.20)
    es2.color = (0.04, 0.96, 0.90, 1.0)                                 # electric teal micro-glint
    cr_em.color_ramp.elements[-1].position = 0.30
    cr_em.color_ramp.elements[-1].color = (0.16, 0.04, 0.48, 1.0)       # deep glowing cosmic indigo bed
    nt.links.new(v_star_g.outputs["Distance"], cr_em.inputs["Fac"])
    nt.links.new(cr_em.outputs["Color"], bsdf.inputs["Emission Color"])

    mr_em = nt.nodes.new("ShaderNodeMapRange")
    mr_em.clamp = True
    mr_em.inputs["From Min"].default_value = 0.0
    mr_em.inputs["From Max"].default_value = 0.17
    mr_em.inputs["To Min"].default_value = 6.5
    mr_em.inputs["To Max"].default_value = 0.24
    nt.links.new(v_star_g.outputs["Distance"], mr_em.inputs["Value"])
    nt.links.new(mr_em.outputs["Result"], bsdf.inputs["Emission Strength"])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.32
    bump.inputs["Distance"].default_value = 0.008
    nt.links.new(v_fine.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def make_enamel_material(name="hg_enamel"):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (0.10, 0.02, 0.34, 1.0))
    A._set(bsdf, "Metallic", 0.28)
    A._set(bsdf, "Roughness", 0.14)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.03)
    A._set(bsdf, "Emission Color", (0.42, 0.10, 0.92, 1.0))
    A._set(bsdf, "Emission Strength", 0.22)
    return m


def make_neck_halo_material(name="hg_neck_halo", strength=3.0):
    """Soft spherical radial starlight glow around the glowing cosmic neck."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.50

    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(lw.outputs["Facing"], inv.inputs[1])

    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.9
    nt.links.new(inv.outputs["Value"], pw.inputs[0])

    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (0.04, 0.96, 0.90, 1.0)
    mix_c.inputs[7].default_value = (1.0, 0.84, 0.30, 1.0)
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
    return m, em


# ---------------------------------------------------------------------------
# Lathe & 3D Geometry Builders
# ---------------------------------------------------------------------------
def build_lathe(name, mat, profile_rz, segs=56, closed=True, flute_amp=0.0, flute_n=0, smooth=True):
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        if r <= 1e-5:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for i in range(segs):
                a = 2.0 * math.pi * i / segs
                rr = r * (1.0 + flute_amp * math.cos(flute_n * a)) if flute_n > 0 else r
                ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
            rings.append(ring)

    n_rings = len(rings)
    limit = n_rings if closed else n_rings - 1
    for k in range(limit):
        r0 = rings[k]
        r1 = rings[(k + 1) % n_rings]
        if len(r0) == 1 and len(r1) == 1:
            continue
        elif len(r0) == 1:
            c = r0[0]
            for i in range(segs):
                bm.faces.new((c, r1[i], r1[(i + 1) % segs]))
        elif len(r1) == 1:
            c = r1[0]
            for i in range(segs):
                bm.faces.new((r0[i], c, r0[(i + 1) % segs]))
        else:
            for i in range(segs):
                ni = (i + 1) % segs
                bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=smooth)


def build_glass_ampoule(mat):
    """Thin-walled curved double-bulb crystal glass ampoule (180-deg Y-symmetric)."""
    n_steps = 48
    outer = []
    inner = []
    for i in range(n_steps + 1):
        z = -0.75 + 1.50 * (i / n_steps)
        outer.append((glass_outer_radius(z), z))
        inner.append((glass_inner_radius(z), z))
    profile = outer + list(reversed(inner))
    return build_lathe("glass_ampoule", mat, profile, segs=64, closed=True, smooth=True)


def build_ornate_cap(name, sign, gold_mat, enamel_mat, gem_amethyst, gem_teal):
    """Sculpted tiered burnished-gold cap with violet enamel band & 6 inlaid micro-gems."""
    objs = []
    prof_pos = [
        (0.24, 0.725),
        (0.32, 0.730),
        (0.37, 0.755),
        (0.45, 0.762),
        (0.552, 0.775),
        (0.578, 0.808),
        (0.564, 0.848),
        (0.515, 0.868),
        (0.455, 0.878),
        (0.432, 0.896),
        (0.360, 0.906),
        (0.145, 0.916),
        (0.105, 0.940),
        (0.068, 0.966),
        (0.000, 0.980),
        (0.000, 0.725),
    ]
    prof = [(r, sign * z) for (r, z) in prof_pos]
    if sign < 0:
        prof = list(reversed(prof))
    objs.append(build_lathe(name + "_gold", gold_mat, prof, segs=64, closed=True, smooth=True))

    en_pos = [
        (0.455, 0.866),
        (0.530, 0.858),
        (0.525, 0.884),
        (0.445, 0.896),
    ]
    en_prof = [(r, sign * z) for (r, z) in en_pos]
    if sign < 0:
        en_prof = list(reversed(en_prof))
    objs.append(build_lathe(name + "_enamel", enamel_mat, en_prof, segs=64, closed=True, smooth=True))

    objs.append(A.add_torus(name + "_collar", gold_mat, 0.34, 0.026,
                            loc=(0.0, 0.0, sign * 0.750), seg=56, rseg=12))

    # 6 faceted micro-gems around the cap rim (strictly Y-reflection symmetric)
    for idx, deg in enumerate((30.0, 90.0, 150.0, 210.0, 270.0, 330.0)):
        ang = math.radians(deg)
        gx = 0.558 * math.cos(ang)
        gy = 0.558 * math.sin(ang)
        gz = sign * 0.822
        is_teal = (idx in (1, 4))
        gmat = gem_teal if is_teal else gem_amethyst
        gem = A.add_faceted_crystal(
            "%s_gem_%d" % (name, idx), gmat,
            height=0.088, radius=0.042, sides=6, tip_ratio=0.36, bevel_width=0.003,
            seed=100 + idx, asym=0.0,
        )
        gem.location = (gx, gy, gz)
        gem.rotation_euler = (math.pi * 0.5, 0.0, ang - math.pi * 0.5)
        objs.append(gem)
    return objs


def build_pillars(gold_mat, bead_mat):
    """4 slender fluted gold gallery pillars at 28, 152, 208, 332 deg.

    - Strictly 180-deg Y-rotation symmetric (28<->152, 208<->332)!
    - Leaves the ENTIRE central vertical axis (x=0) 100% open & unobstructed behind the glass
      bulbs so the deep cosmic sand & blazing golden falling thread pop dramatically at 60x60!
    """
    objs = []
    half_prof = [
        (0.064, 0.000),
        (0.056, 0.036),
        (0.042, 0.068),
        (0.052, 0.095),
        (0.039, 0.125),
        (0.034, 0.340),
        (0.037, 0.580),
        (0.054, 0.660),
        (0.044, 0.700),
        (0.062, 0.745),
        (0.065, 0.775),
    ]
    full_prof = [(r, -z) for (r, z) in reversed(half_prof[1:])] + half_prof
    full_prof = [(0.0, -0.775)] + full_prof + [(0.0, 0.775)]

    R_pil = 0.492
    for idx, deg in enumerate((28.0, 152.0, 208.0, 332.0)):
        ang = math.radians(deg)
        px = R_pil * math.cos(ang)
        py = R_pil * math.sin(ang)
        p = build_lathe("pillar_%d" % idx, gold_mat, full_prof, segs=32, closed=False,
                        flute_amp=0.085, flute_n=8, smooth=True)
        p.location = (px, py, 0.0)
        objs.append(p)
        ring = A.add_torus("pillar_waist_%d" % idx, bead_mat, 0.068, 0.011,
                           loc=(px, py, 0.0), seg=24, rseg=8)
        objs.append(ring)
    return objs


def build_sand_bulb_mesh(name, mat, side, z_lo, z_hi, dip=0.0, peak=0.0, segs=44):
    """Sculpted cosmic star-sand volume hugging the inner glass wall."""
    if z_hi - z_lo < 0.015:
        return None
    bm = bmesh.new()
    n_v = 14
    margin = 0.012

    rings = []
    for k in range(n_v + 1):
        t = k / n_v
        z = z_lo + (z_hi - z_lo) * t
        r = max(0.015, glass_inner_radius(z) - margin)
        if k == 0 or k == n_v:
            r *= 0.96
        ring = [
            bm.verts.new((r * math.cos(2.0 * math.pi * i / segs),
                          r * math.sin(2.0 * math.pi * i / segs), z))
            for i in range(segs)
        ]
        rings.append(ring)

    for k in range(n_v):
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((rings[k][i], rings[k][ni], rings[k + 1][ni], rings[k + 1][i]))

    def cap_surface(edge_ring, z_edge, center_dz, flip):
        r_edge = math.hypot(edge_ring[0].co.x, edge_ring[0].co.y)
        mid_ring = [
            bm.verts.new((r_edge * 0.52 * math.cos(2.0 * math.pi * i / segs),
                          r_edge * 0.52 * math.sin(2.0 * math.pi * i / segs),
                          z_edge + center_dz * 0.45))
            for i in range(segs)
        ]
        vc = bm.verts.new((0.0, 0.0, z_edge + center_dz))
        for i in range(segs):
            ni = (i + 1) % segs
            if flip:
                bm.faces.new((edge_ring[ni], edge_ring[i], mid_ring[i], mid_ring[ni]))
                bm.faces.new((mid_ring[ni], mid_ring[i], vc))
            else:
                bm.faces.new((edge_ring[i], edge_ring[ni], mid_ring[ni], mid_ring[i]))
                bm.faces.new((mid_ring[i], mid_ring[ni], vc))

    if side > 0:
        cap_surface(rings[0], z_lo, -0.025, flip=True)
        cap_surface(rings[-1], z_hi, -dip, flip=False)
    else:
        cap_surface(rings[0], z_lo, -0.015, flip=True)
        cap_surface(rings[-1], z_hi, peak, flip=False)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=True)


def add_star_burst_3d(name, mat, r_long, r_diag, thickness=0.020, loc=(0, 0, 0)):
    """Crisp 3D multi-ray starburst spark flash right at the glowing cosmic neck!

    Includes orthogonal XYZ main rays + 4 diagonal XZ rays so it blazes like a jewel-cut
    8-point starburst flash during the 180-degree flip!
    """
    bm = bmesh.new()
    cx, cy, cz = loc

    def add_spike(dx, dy, dz, length, w):
        norm = math.sqrt(dx * dx + dy * dy + dz * dz)
        ux, uy, uz = dx / norm, dy / norm, dz / norm
        # Pick perpendicular basis (px, py, pz) and (qx, qy, qz)
        if abs(uy) < 0.9:
            ax, ay, az = 0.0, 1.0, 0.0
        else:
            ax, ay, az = 1.0, 0.0, 0.0
        px = uy * az - uz * ay
        py = uz * ax - ux * az
        pz = ux * ay - uy * ax
        pn = math.sqrt(px * px + py * py + pz * pz)
        px, py, pz = px / pn, py / pn, pz / pn
        qx = uy * pz - uz * py
        qy = uz * px - ux * pz
        qz = ux * py - uy * px

        tip_p = bm.verts.new((cx + ux * length, cy + uy * length, cz + uz * length))
        tip_n = bm.verts.new((cx - ux * length, cy - uy * length, cz - uz * length))
        ring = [
            bm.verts.new((cx + px * w, cy + py * w, cz + pz * w)),
            bm.verts.new((cx + qx * w, cy + qy * w, cz + qz * w)),
            bm.verts.new((cx - px * w, cy - py * w, cz - pz * w)),
            bm.verts.new((cx - qx * w, cy - qy * w, cz - qz * w)),
        ]
        for i in range(4):
            ni = (i + 1) % 4
            bm.faces.new((tip_p, ring[i], ring[ni]))
            bm.faces.new((tip_n, ring[ni], ring[i]))

    # 3 orthogonal primary rays + 2 XZ diagonal rays -> blazing 8-point front starburst!
    add_spike(1.0, 0.0, 0.0, r_long, thickness)
    add_spike(0.0, 0.0, 1.0, r_long * 1.12, thickness)
    add_spike(0.0, 1.0, 0.0, r_long * 0.65, thickness)
    add_spike(1.0, 0.0, 1.0, r_diag, thickness * 0.78)
    add_spike(1.0, 0.0, -1.0, r_diag, thickness * 0.78)
    return A.mesh_object(name, bm, mat, smooth=False)


# ---------------------------------------------------------------------------
# Per-Frame Dynamic Elements (Cosmic Sand, Razor Falling Thread, Flip Starburst!)
# ---------------------------------------------------------------------------
def build_dynamic_contents(frame, mats):
    """Build frame-specific cosmic sand, razor falling star-thread, and flip neck flash."""
    objs = []
    t_all = frame / float(TOTAL_FRAMES)
    z_bob = 0.015 * math.sin(2.0 * math.pi * t_all)
    rot_z = math.radians(4.0 * math.sin(2.0 * math.pi * t_all))

    if frame < POUR_FRAMES:
        u = frame / float(POUR_FRAMES)
        rot_y = 0.0
        flip_s = 0.0
        pouring = True
        top_lo = 0.055
        top_hi = 0.600 * (1.0 - 0.80 * u) + 0.045 * u
        top_dip = 0.065 * (1.0 - 0.45 * u)
        bot_lo = -0.715
        bot_hi = -0.645 + 0.445 * (u ** 0.92)
        bot_peak = 0.045 + 0.150 * (u ** 0.78)
        neck_boost = 1.0 + 0.16 * math.sin(2.0 * math.pi * u * 2.0)
        flip_flash = 0.0
    else:
        s = (frame - 15) / 9.0
        es = smootherstep(s)
        rot_y = math.pi * es
        flip_s = s
        pouring = False
        z_bob += 0.020 * math.sin(math.pi * es)

        shift = smootherstep(max(0.0, min(1.0, (s - 0.30) / 0.70)))

        bot_lo = -0.715 * (1.0 - shift) + (-0.600) * shift
        bot_hi = -0.200 * (1.0 - shift) + (-0.055) * shift
        bot_peak = 0.195 * (1.0 - shift) + 0.025 * shift

        top_lo = 0.055 * (1.0 - shift) + 0.645 * shift
        top_hi = 0.140 * (1.0 - shift) + 0.715 * shift
        top_dip = 0.030 * (1.0 - shift) + (-0.045) * shift

        # Crisp golden-teal starburst spark flash right at the neck during the 180-deg flip!
        flip_flash = math.sin(math.pi * es) ** 1.15
        neck_boost = 1.0 + 1.85 * flip_flash

    top_sand = build_sand_bulb_mesh("sand_top", mats["star_sand"], +1, top_lo, top_hi,
                                    dip=max(0.0, top_dip), peak=0.0)
    bot_sand = build_sand_bulb_mesh("sand_bot", mats["star_sand"], -1, bot_lo, bot_hi,
                                    dip=0.0, peak=max(0.0, bot_peak))
    if top_sand:
        objs.append(top_sand)
    if bot_sand:
        objs.append(bot_sand)

    # Golden shimmering top meniscus rim on the upper sand & lower mound crest (high-contrast gold!)
    if top_hi - top_lo > 0.06:
        r_men = max(0.04, glass_inner_radius(top_hi) - 0.022)
        objs.append(A.add_torus("top_gold_rim", mats["spark_gold"], r_men * 0.90, 0.011,
                                loc=(0.0, 0.0, top_hi - 0.015), seg=36, rseg=8))

    # Dense, crisp sparkling golden & electric-teal 3D star specks visible INSIDE the glass bulbs!
    rng = random.Random(2028)
    grains_g, grains_t = [], []
    for i in range(44):
        # Concentrate on front-facing hemisphere right inside the clear glass wall!
        ang = rng.uniform(-math.pi * 0.92, -math.pi * 0.08)
        zf = top_lo + (top_hi - top_lo) * rng.uniform(0.12, 0.98)
        r_surf = max(0.016, glass_inner_radius(zf) - 0.010)
        rr = r_surf * rng.uniform(0.90, 1.02)
        # Subtle periodic twinkle across frames
        tw = 0.72 + 0.45 * abs(math.sin(math.pi * t_all * 2.0 + i * 1.37))
        item = (rr * math.cos(ang), rr * math.sin(ang), zf, rng.uniform(0.013, 0.026) * tw)
        (grains_g if i % 3 != 0 else grains_t).append(item)
    for i in range(48):
        ang = rng.uniform(-math.pi * 0.92, -math.pi * 0.08)
        zf = bot_lo + (bot_hi - bot_lo) * rng.uniform(0.10, 0.98)
        r_surf = max(0.016, glass_inner_radius(zf) - 0.010)
        rr = r_surf * rng.uniform(0.90, 1.02)
        tw = 0.72 + 0.45 * abs(math.sin(math.pi * t_all * 2.0 + i * 1.61))
        item = (rr * math.cos(ang), rr * math.sin(ang), zf, rng.uniform(0.013, 0.027) * tw)
        (grains_g if i % 3 != 0 else grains_t).append(item)

    if grains_g:
        objs.append(A.add_spark_cloud("sand_stars_g", mats["spark_gold"], grains_g))
    if grains_t:
        objs.append(A.add_spark_cloud("sand_stars_t", mats["spark_teal"], grains_t))

    # RAZOR-CLEAR thin glowing golden-white falling thread through the neck (frames 0..15)!
    if pouring:
        mound_apex_z = bot_hi + bot_peak * 0.94
        stream_pts, core_r, aura_r = [], [], []
        n_s = 20
        for k in range(n_s):
            tf = k / (n_s - 1)
            z = 0.095 * (1.0 - tf) + mound_apex_z * tf
            wob = 0.003 * math.sin(2.0 * math.pi * (tf * 2.0 - t_all * 4.0))
            stream_pts.append((wob, -0.020, z))
            # Crisp thin incandescent core + soft golden glow jacket so it pops unmistakably at 60px!
            core_r.append(0.018 + 0.009 * (tf ** 1.8) + 0.004 * (1.0 - min(1.0, abs(z) * 8.0)))
            aura_r.append(0.036 + 0.016 * (tf ** 1.8))
        objs.append(A.add_tube_curve("star_stream_core", mats["stream_core"], stream_pts,
                                     radius=1.0, bevel_res=4, radii=core_r))
        objs.append(A.add_tube_curve("star_stream_aura", mats["stream_aura"], stream_pts,
                                     radius=1.0, bevel_res=5, radii=aura_r))

        # Cascading twinkling diamond star-grains gliding visibly down the golden thread!
        fall_g, fall_t = [], []
        n_drop = 16
        for i in range(n_drop):
            p_fall = ((i / float(n_drop)) + (frame / float(POUR_FRAMES)) * 3.0) % 1.0
            z = 0.08 * (1.0 - p_fall) + mound_apex_z * p_fall
            ang = i * 2.39996 + frame * 0.55
            rad = 0.006 + 0.020 * (p_fall ** 1.2)
            sz = 0.018 + 0.011 * math.sin(math.pi * p_fall)
            item = (rad * math.cos(ang), -0.022 + rad * math.sin(ang), z, sz)
            (fall_g if i % 3 != 0 else fall_t).append(item)

        # Crisp golden-teal impact sparks dancing off the growing lower sand mound apex
        for i in range(10):
            ph = ((i / 10.0) + (frame / float(POUR_FRAMES)) * 2.0) % 1.0
            a = i * 1.618 * math.pi + frame * 0.35
            rr = 0.024 + 0.13 * ph
            zz = mound_apex_z + 0.055 * math.sin(math.pi * ph) - 0.025 * ph
            item = (rr * math.cos(a), -0.015 + rr * math.sin(a), zz, 0.019 * (1.0 - 0.42 * ph))
            (fall_g if i % 2 == 0 else fall_t).append(item)

        objs.append(A.add_spark_cloud("stream_grains_g", mats["spark_gold"], fall_g))
        objs.append(A.add_spark_cloud("stream_grains_t", mats["spark_teal"], fall_t))
        objs.append(A.add_sphere("mound_impact_glow", mats["stream_core"], 0.042,
                                 loc=(0.0, -0.02, mound_apex_z + 0.006), segs=16))
    else:
        # Mid-flip: CRISP GOLDEN-TEAL STARBURST SPARK FLASH + expanding magic shock-ring at the neck!
        es = smootherstep(flip_s)
        burst = math.sin(math.pi * es)
        if burst > 0.08:
            # Tilted face-toward-camera waist rings so they open clearly on BOTH f19 AND f21!
            ring_r = 0.13 + 0.23 * burst
            objs.append(A.add_torus("flip_neck_ring_g", mats["flip_gold"], ring_r, 0.017 * burst,
                                    loc=(0.0, -0.04, 0.0), rot=(0.88, 0.25, es * math.pi), seg=48, rseg=10))
            objs.append(A.add_torus("flip_neck_ring_t", mats["flip_teal"], ring_r * 1.26, 0.013 * burst,
                                    loc=(0.0, -0.03, 0.0), rot=(0.62, -0.35, -es * math.pi), seg=48, rseg=10))
            # Razor-sharp secondary teal starburst rotated 22.5 deg behind golden neck burst
            sb_t = add_star_burst_3d("flip_star_t", mats["flip_teal"],
                                     0.46 * burst, 0.32 * burst, thickness=0.022 * burst, loc=(0.0, -0.04, 0.0))
            sb_t.rotation_euler = (0.0, math.radians(22.5), 0.0)
            objs.append(sb_t)

        # Swirling weightless stardust sparks bursting outward around the neck during the flip
        swirl_g, swirl_t = [], []
        for i in range(24):
            a = 2.0 * math.pi * i / 24.0 + es * math.pi * 2.0
            rr = (0.14 + 0.36 * (i % 4) / 3.0) * (0.45 + 0.55 * burst)
            zz = 0.28 * math.sin(a * 1.5 + i) * burst
            sz = (0.016 + 0.016 * ((i % 3) / 2.0)) * (0.35 + 0.65 * burst)
            item = (rr * math.cos(a), -0.03 + rr * math.sin(a) * 0.65, zz, sz)
            (swirl_g if i % 2 == 0 else swirl_t).append(item)
        objs.append(A.add_spark_cloud("flip_sparks_g", mats["spark_gold"], swirl_g))
        objs.append(A.add_spark_cloud("flip_sparks_t", mats["spark_teal"], swirl_t))

    # Subtle celestial star-motes orbiting outside the hourglass (seamless 24-frame loop)
    ext_g, ext_t = [], []
    for i in range(10):
        a = 2.0 * math.pi * (i / 10.0 + t_all)
        rr = 0.59 + 0.04 * math.sin(2.0 * math.pi * t_all + i * 1.7)
        zz = 0.44 * math.sin(a * 2.0 + i * 0.9)
        sz = 0.015 + 0.008 * (0.5 + 0.5 * math.sin(2.0 * math.pi * t_all * 2.0 + i))
        item = (rr * math.cos(a), rr * math.sin(a) * 0.48, zz, sz)
        (ext_g if i % 2 == 0 else ext_t).append(item)
    objs.append(A.add_spark_cloud("orbit_motes_g", mats["spark_gold"], ext_g))
    objs.append(A.add_spark_cloud("orbit_motes_t", mats["spark_teal"], ext_t))

    return objs, rot_y, rot_z, z_bob, neck_boost, flip_flash


# ---------------------------------------------------------------------------
# Scene Assembly & Rendering
# ---------------------------------------------------------------------------
def build_static_hourglass(res, samples):
    sc, dev = A.reset_scene(res_x=res, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=10, volume_bounces=2)
    sc.cycles.caustics_reflective = False
    sc.cycles.caustics_refractive = False
    sc.cycles.sample_clamp_direct = 10.0
    sc.cycles.sample_clamp_indirect = 3.5
    if hasattr(sc.cycles, "blur_glossy"):
        sc.cycles.blur_glossy = 0.55
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        try:
            sc.view_settings.view_transform = "AgX"
            sc.view_settings.look = "AgX - Medium High Contrast"
        except Exception:
            pass

    A.arcane_world("blend", strength=0.92)
    A.arcane_studio_lights(scale=0.80, teal_accent=True)

    # Focused tall rim reflection strips for razor-sharp curved glass edge highlights!
    A.area_light("glass_strip_L", (-3.8, -1.4, 0.4), (0, 0, 0), 340, (0.80, 0.45, 1.0), 0.50, 3.4)
    A.area_light("glass_strip_R", (3.8, -1.4, 0.4), (0, 0, 0), 380, (0.20, 0.98, 0.92), 0.50, 3.4)

    # Heroic telephoto framing: upright ~79% height, 45-deg flip peak <= 82% (zero clipping!)
    A.setup_camera(loc=(0.0, -6.0, 0.80), target=(0.0, 0.0, 0.0), lens=85.0)

    mats = {
        "gold": A.metal_material(
            "hg_gold", tint=(0.98, 0.62, 0.11), rough=0.18, aniso=0.25,
            bump_strength=0.012, bump_scale=38.0, coat=0.26,
        ),
        "enamel": make_enamel_material("hg_enamel"),
        "glass": make_clear_crystal_glass("hg_glass"),
        "star_sand": make_star_sand_material("hg_star_sand"),
        "gem_amethyst": A.subsurface_crystal_material(
            "hg_gem_amethyst", (0.58, 0.10, 0.98), sss_color=(0.75, 0.25, 1.0),
            emission_color=A.PALETTE["magenta"], estrength=1.2, ior=1.76,
        ),
        "gem_teal": A.subsurface_crystal_material(
            "hg_gem_teal", (0.04, 0.90, 0.86), sss_color=(0.20, 1.0, 0.95),
            emission_color=A.PALETTE["teal_bright"], estrength=1.3, ior=1.74,
        ),
        "waist_bead": A.emissive_material(
            "hg_waist_bead", A.PALETTE["teal_bright"], strength=2.8,
            rim_color=A.PALETTE["gold_light"], rim_strength=4.0,
        ),
        "neck_ring": A.emissive_material(
            "hg_neck_ring", (1.0, 0.82, 0.22), strength=6.5,
            rim_color=(0.12, 1.0, 0.94), rim_strength=8.5,
        ),
        "stream_core": A.emissive_material(
            "hg_stream_core", (1.0, 0.96, 0.72), strength=12.5,
            rim_color=(1.0, 0.72, 0.10), rim_strength=7.5,
        ),
        "stream_aura": A.emissive_material(
            "hg_stream_aura", (1.0, 0.72, 0.12), strength=4.2,
            rim_color=(0.10, 0.95, 0.90), rim_strength=1.8,
            falloff_power=2.2, alpha_fade=True,
        ),
        "flip_gold": A.emissive_material(
            "hg_flip_gold", (1.0, 0.92, 0.50), strength=11.0,
            rim_color=(1.0, 0.66, 0.08), rim_strength=7.0,
        ),
        "flip_teal": A.emissive_material(
            "hg_flip_teal", (0.16, 1.0, 0.94), strength=10.5,
            rim_color=(0.02, 0.76, 0.92), rim_strength=6.5,
        ),
        "spark_gold": A.emissive_material("hg_spark_gold", (1.0, 0.82, 0.20), strength=8.5),
        "spark_teal": A.emissive_material("hg_spark_teal", (0.08, 1.0, 0.92), strength=8.2),
    }
    neck_halo_mat, neck_halo_em = make_neck_halo_material("hg_neck_halo", strength=3.0)
    mats["neck_halo"] = neck_halo_mat

    root = A.link(bpy.data.objects.new("hourglass_root", None))
    static_objs = []

    static_objs.extend(build_ornate_cap(
        "cap_top", +1, mats["gold"], mats["enamel"], mats["gem_amethyst"], mats["gem_teal"]))
    static_objs.extend(build_ornate_cap(
        "cap_bot", -1, mats["gold"], mats["enamel"], mats["gem_amethyst"], mats["gem_teal"]))
    static_objs.extend(build_pillars(mats["gold"], mats["waist_bead"]))
    static_objs.append(build_glass_ampoule(mats["glass"]))

    # Blazing cosmic neck collar + pinched starlight core + soft radial halo + starburst flare
    static_objs.append(A.add_torus("neck_collar", mats["neck_ring"], 0.092, 0.016,
                                   loc=(0.0, 0.0, 0.0), seg=48, rseg=10))
    static_objs.append(A.add_sphere("neck_core", mats["stream_core"], 0.044,
                                    loc=(0.0, -0.015, 0.0), segs=20))
    neck_halo = A.add_sphere("neck_halo", mats["neck_halo"], 0.165,
                             loc=(0.0, -0.015, 0.0), segs=24)
    static_objs.append(neck_halo)
    neck_flare = add_star_burst_3d("neck_flare", mats["flip_gold"], 0.22, 0.14,
                                   thickness=0.020, loc=(0.0, -0.025, 0.0))
    static_objs.append(neck_flare)

    # Focused warm golden-teal internal light from the cosmic neck (keeps indigo sand contrast!)
    neck_light = A.point_light("neck_light", (0.0, -0.04, 0.0), 15.0, (1.0, 0.80, 0.34), radius=0.04)
    bulb_light_top = A.point_light("bulb_light_top", (0.0, -0.10, 0.38), 4.5, (1.0, 0.72, 0.22), radius=0.09)
    bulb_light_bot = A.point_light("bulb_light_bot", (0.0, -0.10, -0.38), 4.5, (0.20, 0.92, 0.96), radius=0.09)
    static_objs.extend([neck_light, bulb_light_top, bulb_light_bot])

    A.parent_all(root, static_objs)
    return dev, root, mats, neck_halo, neck_halo_em, neck_flare, neck_light


def cleanup_objects(objs):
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
    t_all = time.time()

    with A.GPUSlot(2):
        dev, root, mats, neck_halo, neck_halo_em, neck_flare, neck_light = build_static_hourglass(res, samples)
        for f in frames:
            t0 = time.time()
            dyn_objs, rot_y, rot_z, z_bob, neck_boost, flip_flash = build_dynamic_contents(f, mats)
            A.parent_all(root, dyn_objs)

            root.location = (0.0, 0.0, z_bob)
            root.rotation_euler = (0.0, rot_y, rot_z)

            neck_halo_em.inputs["Strength"].default_value = 3.0 * neck_boost
            s_halo = 1.0 + 0.45 * flip_flash
            neck_halo.scale = (s_halo, s_halo, s_halo)
            # Crisp subtle star during pour -> dramatic starburst flash right at the neck on flip!
            s_fl = 0.72 + 1.38 * flip_flash
            neck_flare.scale = (s_fl, s_fl, s_fl)
            neck_flare.rotation_euler = (0.0, 2.0 * math.pi * f / TOTAL_FRAMES, 0.0)
            neck_light.data.energy = 15.0 * neck_boost

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            cleanup_objects(dyn_objs)
            print("hourglass f%02d (%s, samples=%d) -> %s in %.2fs"
                  % (f, dev, samples, out_path, time.time() - t0), flush=True)

    print("hourglass DONE (%d frames) in %.2fs" % (len(frames), time.time() - t_all), flush=True)


if __name__ == "__main__":
    main()
