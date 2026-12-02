"""Wuber Hourglass of Stars (Item 6): 3D enchanted glass hourglass in Blender Cycles.

24-frame seamless BLEND flipbook (64x64 cell -> 60x60 content):
- Frames  0..15: Upright hourglass gently levitating; sparkling gold-violet star-sand drains
  from the upper crystal bulb as a luminous falling star-stream through a blazing cosmic neck,
  building a radiant star-sand mound in the lower bulb.
- Frames 16..23: Graceful 180-degree magic flip around the Y axis with a waist starlight flare;
  because the gilded frame, 3 fluted pillars, inlaid micro-gems, and double-bulb crystal glass
  are strictly 180-degree Y-symmetric and the sand shifts smoothly into the upper funnel as
  gravity inverts, frame 24 equals frame 0 with zero seam.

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
    res = int(pos[1]) if len(pos) > 1 else 320
    samples = int(pos[2]) if len(pos) > 2 else 128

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
    return 0.068 + 0.312 * bulge + collar


def glass_inner_radius(z):
    """Inner cavity radius (sleek crystal wall thickness ~0.014)."""
    u = abs(z) / 0.75
    wall = 0.012 + 0.004 * math.sin(math.pi * min(1.0, u))
    return max(0.044, glass_outer_radius(z) - wall)


# ---------------------------------------------------------------------------
# Shaders (Clean Crystal-Clear Glass + Sparkling Cosmic Star-Sand + Royal Gold)
# ---------------------------------------------------------------------------
def make_clear_crystal_glass(name="hg_crystal_glass"):
    """Firefly-free crystal-clear hourglass glass with Fresnel reflections & prismatic rim glints.

    Straight-through camera rays pass cleanly through subtle lavender-tinted crystal transparency
    (so empty bulbs stay crystal-clear over #0B0B16 with zero caustic speckles), while curved
    grazing walls catch sharp studio specular highlights, orchid/teal iridescent reflections, and
    real dispersive glass refraction along the thick curved shoulders!
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")

    # Crystal-clear tinted Transparent BSDF for clean center see-through
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    trans.inputs["Color"].default_value = (0.94, 0.90, 1.0, 1.0)

    # Smooth low-noise refractive Glass BSDF for curved shoulder refraction
    glass = nt.nodes.new("ShaderNodeBsdfGlass")
    glass.inputs["Color"].default_value = (0.92, 0.88, 1.0, 1.0)
    glass.inputs["Roughness"].default_value = 0.025
    glass.inputs["IOR"].default_value = 1.48

    # Crisp diamond-white + arcane-teal glossy reflection coat along curved edges
    gloss_w = nt.nodes.new("ShaderNodeBsdfGlossy")
    gloss_w.inputs["Color"].default_value = (1.0, 0.96, 1.0, 1.0)
    gloss_w.inputs["Roughness"].default_value = 0.022

    gloss_t = nt.nodes.new("ShaderNodeBsdfGlossy")
    gloss_t.inputs["Color"].default_value = (0.45, 0.95, 1.0, 1.0)
    gloss_t.inputs["Roughness"].default_value = 0.055

    # Facing curves: center ~0 (clean clear crystal), curved edges ~1 (bright glassy rim!)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.36

    pw_edge = nt.nodes.new("ShaderNodeMath")
    pw_edge.operation = "POWER"
    pw_edge.inputs[1].default_value = 2.0
    nt.links.new(lw.outputs["Facing"], pw_edge.inputs[0])

    # Blend subtle refraction + clean transparency in body -> strong glossy rim at silhouette!
    mix_body = nt.nodes.new("ShaderNodeMixShader")
    mix_body.inputs["Fac"].default_value = 0.22
    nt.links.new(trans.outputs["BSDF"], mix_body.inputs[1])
    nt.links.new(glass.outputs["BSDF"], mix_body.inputs[2])

    # Combine crisp white specular + teal-iridescent grazing glint
    mix_gloss = nt.nodes.new("ShaderNodeMixShader")
    mix_gloss.inputs["Fac"].default_value = 0.42
    nt.links.new(gloss_w.outputs["BSDF"], mix_gloss.inputs[1])
    nt.links.new(gloss_t.outputs["BSDF"], mix_gloss.inputs[2])

    # Edge reflection weight: 0.06 at dead center, climbing smoothly to 0.88 at curved crystal rim
    mr_refl = nt.nodes.new("ShaderNodeMapRange")
    mr_refl.clamp = True
    mr_refl.inputs["From Min"].default_value = 0.0
    mr_refl.inputs["From Max"].default_value = 1.0
    mr_refl.inputs["To Min"].default_value = 0.05
    mr_refl.inputs["To Max"].default_value = 0.86
    nt.links.new(pw_edge.outputs["Value"], mr_refl.inputs["Value"])

    mix_surf = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mr_refl.outputs["Result"], mix_surf.inputs["Fac"])
    nt.links.new(mix_body.outputs["Shader"], mix_surf.inputs[1])
    nt.links.new(mix_gloss.outputs["Shader"], mix_surf.inputs[2])

    # Pass 92% of shadow rays straight through so studio lights richly illuminate inner star-sand!
    lp = nt.nodes.new("ShaderNodeLightPath")
    sh_mul = nt.nodes.new("ShaderNodeMath")
    sh_mul.operation = "MULTIPLY"
    sh_mul.inputs[1].default_value = 0.92
    nt.links.new(lp.outputs["Is Shadow Ray"], sh_mul.inputs[0])

    sh_trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    sh_trans.inputs["Color"].default_value = (1.0, 0.98, 1.0, 1.0)

    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(sh_mul.outputs["Value"], mix_sh.inputs["Fac"])
    nt.links.new(mix_surf.outputs["Shader"], mix_sh.inputs[1])
    nt.links.new(sh_trans.outputs["BSDF"], mix_sh.inputs[2])

    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return m


def make_star_sand_material(name="hg_star_sand"):
    """Rich enchanted star-sand: glowing golden-amber & cosmic royal-violet dusted with crisp stars!

    Calibrated so the sand body never blows out to flat white: deep violet-gold 3D shading with
    sharp twinkling star-grains sparkling across the surface.
    """
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Metallic", 0.42)
    A._set(bsdf, "Roughness", 0.30)
    A._set(bsdf, "Coat Weight", 0.65)
    A._set(bsdf, "Coat Roughness", 0.10)

    tc = nt.nodes.new("ShaderNodeTexCoord")

    # Fine sand grain texture for tactile 3D sparkle bump
    v_fine = nt.nodes.new("ShaderNodeTexVoronoi")
    v_fine.inputs["Scale"].default_value = 54.0
    nt.links.new(tc.outputs["Object"], v_fine.inputs["Vector"])

    # Individual embedded star flecks (crisp sparkling gold & teal star dots!)
    v_star = nt.nodes.new("ShaderNodeTexVoronoi")
    v_star.inputs["Scale"].default_value = 22.0
    nt.links.new(tc.outputs["Object"], v_star.inputs["Vector"])

    # Swirling nebula-gold bands inside the sand volume
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 4.2
    noise.inputs["Detail"].default_value = 5.0
    noise.inputs["Distortion"].default_value = 0.8
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    # Base color: lush warm gold swirling through deep cosmic violet-indigo
    cr_base = nt.nodes.new("ShaderNodeValToRGB")
    cr_base.color_ramp.elements[0].position = 0.28
    cr_base.color_ramp.elements[0].color = (0.16, 0.04, 0.42, 1.0)     # cosmic royal violet shadow
    e1 = cr_base.color_ramp.elements.new(0.50)
    e1.color = (0.78, 0.38, 0.06, 1.0)                                 # deep burnished amber-gold
    cr_base.color_ramp.elements[-1].position = 0.74
    cr_base.color_ramp.elements[-1].color = (1.00, 0.74, 0.18, 1.0)    # luminous star-gold
    nt.links.new(noise.outputs["Fac"], cr_base.inputs["Fac"])
    nt.links.new(cr_base.outputs["Color"], bsdf.inputs["Base Color"])

    # Emission color: hot gold/white pinpoint stars + teal micro-glints over soft golden-violet bed
    cr_spark = nt.nodes.new("ShaderNodeValToRGB")
    cr_spark.color_ramp.elements[0].position = 0.0
    cr_spark.color_ramp.elements[0].color = (1.0, 0.94, 0.58, 1.0)     # pinpoint gold-white star
    e_s1 = cr_spark.color_ramp.elements.new(0.16)
    e_s1.color = (1.0, 0.66, 0.08, 1.0)                                # warm gold sparkle
    e_s2 = cr_spark.color_ramp.elements.new(0.28)
    e_s2.color = (0.08, 0.92, 0.88, 1.0)                               # arcane teal star glint
    cr_spark.color_ramp.elements[-1].position = 0.44
    cr_spark.color_ramp.elements[-1].color = (0.62, 0.30, 0.88, 1.0)   # subtle cosmic violet glow
    nt.links.new(v_star.outputs["Distance"], cr_spark.inputs["Fac"])
    nt.links.new(cr_spark.outputs["Color"], bsdf.inputs["Emission Color"])

    # Carefully controlled emission: 0.38 warm bed + 3.2 bright pinpoints (NEVER blows out!)
    mr_em = nt.nodes.new("ShaderNodeMapRange")
    mr_em.clamp = True
    mr_em.inputs["From Min"].default_value = 0.0
    mr_em.inputs["From Max"].default_value = 0.22
    mr_em.inputs["To Min"].default_value = 3.2
    mr_em.inputs["To Max"].default_value = 0.42
    nt.links.new(v_star.outputs["Distance"], mr_em.inputs["Value"])
    nt.links.new(mr_em.outputs["Result"], bsdf.inputs["Emission Strength"])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.30
    bump.inputs["Distance"].default_value = 0.008
    nt.links.new(v_fine.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def make_enamel_material(name="hg_enamel"):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (0.14, 0.025, 0.38, 1.0))
    A._set(bsdf, "Metallic", 0.25)
    A._set(bsdf, "Roughness", 0.14)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.04)
    A._set(bsdf, "Emission Color", (0.48, 0.12, 0.94, 1.0))
    A._set(bsdf, "Emission Strength", 0.25)
    return m


def make_neck_halo_material(name="hg_neck_halo", strength=2.6):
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
    pw.inputs[1].default_value = 2.8
    nt.links.new(inv.outputs["Value"], pw.inputs[0])

    mix_c = nt.nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs[6].default_value = (*A.PALETTE["teal_bright"], 1.0)
    mix_c.inputs[7].default_value = (1.0, 0.84, 0.38, 1.0)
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
        (0.550, 0.775),
        (0.576, 0.808),   # bold rolled burnished-gold rim
        (0.562, 0.848),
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

    # Rich dark-violet enamel bevel ring & recessed medallion plate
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

    # Rolled decorative gold bead-collar hugging the glass ampoule entry
    objs.append(A.add_torus(name + "_collar", gold_mat, 0.34, 0.026,
                            loc=(0.0, 0.0, sign * 0.750), seg=56, rseg=12))

    # 6 faceted micro-gems set around the cap rim (Y-reflection symmetric)
    for idx, deg in enumerate((30.0, 90.0, 150.0, 210.0, 270.0, 330.0)):
        ang = math.radians(deg)
        gx = 0.556 * math.cos(ang)
        gy = 0.556 * math.sin(ang)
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
    """3 slender fluted gold pillars (90, 210, 330 deg) — strictly 180-deg Y-symmetric."""
    objs = []
    half_prof = [
        (0.072, 0.000),
        (0.062, 0.038),
        (0.046, 0.070),
        (0.058, 0.098),
        (0.044, 0.128),
        (0.039, 0.340),
        (0.042, 0.580),
        (0.060, 0.660),
        (0.048, 0.700),
        (0.068, 0.745),
        (0.070, 0.775),
    ]
    full_prof = [(r, -z) for (r, z) in reversed(half_prof[1:])] + half_prof
    full_prof = [(0.0, -0.775)] + full_prof + [(0.0, 0.775)]

    R_pil = 0.486
    for idx, deg in enumerate((90.0, 210.0, 330.0)):
        ang = math.radians(deg)
        px = R_pil * math.cos(ang)
        py = R_pil * math.sin(ang)
        p = build_lathe("pillar_%d" % idx, gold_mat, full_prof, segs=32, closed=False,
                        flute_amp=0.085, flute_n=8, smooth=True)
        p.location = (px, py, 0.0)
        objs.append(p)
        ring = A.add_torus("pillar_waist_%d" % idx, bead_mat, 0.076, 0.012,
                           loc=(px, py, 0.0), seg=24, rseg=8)
        objs.append(ring)
    return objs


def build_sand_bulb_mesh(name, mat, side, z_lo, z_hi, dip=0.0, peak=0.0, segs=44):
    """Sculpted star-sand reservoir or mound hugging the inner glass wall."""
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


def add_star_flare_3d(name, mat, radius, thickness=0.018, loc=(0, 0, 0)):
    """Crisp 3D 6-point octahedral star flare at the glowing cosmic neck."""
    bm = bmesh.new()
    cx, cy, cz = loc
    for axis in range(3):
        a = radius if axis == 0 else thickness
        b = radius if axis == 1 else thickness
        c = radius if axis == 2 else thickness
        vs = [
            bm.verts.new((cx + a, cy, cz)),
            bm.verts.new((cx - a, cy, cz)),
            bm.verts.new((cx, cy + b, cz)),
            bm.verts.new((cx, cy - b, cz)),
            bm.verts.new((cx, cy, cz + c)),
            bm.verts.new((cx, cy, cz - c)),
        ]
        bm.faces.new((vs[0], vs[2], vs[4]))
        bm.faces.new((vs[2], vs[1], vs[4]))
        bm.faces.new((vs[1], vs[3], vs[4]))
        bm.faces.new((vs[3], vs[0], vs[4]))
        bm.faces.new((vs[2], vs[0], vs[5]))
        bm.faces.new((vs[1], vs[2], vs[5]))
        bm.faces.new((vs[3], vs[1], vs[5]))
        bm.faces.new((vs[0], vs[3], vs[5]))
    return A.mesh_object(name, bm, mat, smooth=False)


# ---------------------------------------------------------------------------
# Per-Frame Dynamic Elements (Sand, Falling Stream, Star-Grains, Flip Sparks)
# ---------------------------------------------------------------------------
def build_dynamic_contents(frame, mats):
    """Build frame-specific sand reservoirs, falling star-stream, and magical sparks."""
    objs = []
    t_all = frame / float(TOTAL_FRAMES)
    z_bob = 0.016 * math.sin(2.0 * math.pi * t_all)
    rot_z = math.radians(4.5 * math.sin(2.0 * math.pi * t_all))

    if frame < POUR_FRAMES:
        u = frame / float(POUR_FRAMES)
        rot_y = 0.0
        flip_s = 0.0
        pouring = True
        top_lo = 0.055
        top_hi = 0.595 * (1.0 - 0.80 * u) + 0.045 * u
        top_dip = 0.062 * (1.0 - 0.45 * u)
        bot_lo = -0.715
        bot_hi = -0.645 + 0.445 * (u ** 0.92)
        bot_peak = 0.045 + 0.145 * (u ** 0.78)
        neck_boost = 1.0 + 0.18 * math.sin(2.0 * math.pi * u * 2.0)
    else:
        s = (frame - 15) / 9.0
        es = smootherstep(s)
        rot_y = math.pi * es
        flip_s = s
        pouring = False
        z_bob += 0.022 * math.sin(math.pi * es)

        shift = smootherstep(max(0.0, min(1.0, (s - 0.30) / 0.70)))

        bot_lo = -0.715 * (1.0 - shift) + (-0.595) * shift
        bot_hi = -0.200 * (1.0 - shift) + (-0.055) * shift
        bot_peak = 0.190 * (1.0 - shift) + 0.025 * shift

        top_lo = 0.055 * (1.0 - shift) + 0.645 * shift
        top_hi = 0.140 * (1.0 - shift) + 0.715 * shift
        top_dip = 0.030 * (1.0 - shift) + (-0.045) * shift

        neck_boost = 1.0 + 1.25 * (math.sin(math.pi * es) ** 1.3)

    top_sand = build_sand_bulb_mesh("sand_top", mats["star_sand"], +1, top_lo, top_hi,
                                    dip=max(0.0, top_dip), peak=0.0)
    bot_sand = build_sand_bulb_mesh("sand_bot", mats["star_sand"], -1, bot_lo, bot_hi,
                                    dip=0.0, peak=max(0.0, bot_peak))
    if top_sand:
        objs.append(top_sand)
    if bot_sand:
        objs.append(bot_sand)

    # Crisp 3D golden & teal star-grains nestled on the outer front of both sand volumes
    rng = random.Random(2026)
    grains_g, grains_t = [], []
    for i in range(30):
        ang = rng.uniform(-math.pi * 0.92, -math.pi * 0.08)  # bias toward front camera hemisphere
        zf = top_lo + (top_hi - top_lo) * rng.uniform(0.18, 0.98)
        r_surf = max(0.015, glass_inner_radius(zf) - 0.014)
        rr = r_surf * rng.uniform(0.86, 1.00)
        item = (rr * math.cos(ang), rr * math.sin(ang), zf, rng.uniform(0.011, 0.022))
        (grains_g if i % 3 != 0 else grains_t).append(item)
    for i in range(34):
        ang = rng.uniform(-math.pi * 0.92, -math.pi * 0.08)
        zf = bot_lo + (bot_hi - bot_lo) * rng.uniform(0.15, 0.98)
        r_surf = max(0.015, glass_inner_radius(zf) - 0.014)
        rr = r_surf * rng.uniform(0.86, 1.00)
        item = (rr * math.cos(ang), rr * math.sin(ang), zf, rng.uniform(0.011, 0.023))
        (grains_g if i % 3 != 0 else grains_t).append(item)

    if grains_g:
        objs.append(A.add_spark_cloud("sand_stars_g", mats["spark_gold"], grains_g))
    if grains_t:
        objs.append(A.add_spark_cloud("sand_stars_t", mats["spark_teal"], grains_t))

    # Luminous falling golden star-sand stream (pouring frames 0..15)
    if pouring:
        mound_apex_z = bot_hi + bot_peak * 0.92
        stream_pts, stream_r = [], []
        n_s = 18
        for k in range(n_s):
            tf = k / (n_s - 1)
            z = 0.08 * (1.0 - tf) + mound_apex_z * tf
            wob = 0.005 * math.sin(2.0 * math.pi * (tf * 2.0 - t_all * 4.0))
            stream_pts.append((wob, -0.015, z))
            r = 0.016 + 0.010 * (tf ** 2.0) + 0.004 * (1.0 - min(1.0, abs(z) * 8.0))
            stream_r.append(r)
        objs.append(A.add_tube_curve("star_stream", mats["stream_core"], stream_pts,
                                     radius=1.0, bevel_res=4, radii=stream_r))

        fall_g, fall_t = [], []
        n_drop = 15
        for i in range(n_drop):
            p_fall = ((i / float(n_drop)) + (frame / float(POUR_FRAMES)) * 3.0) % 1.0
            z = 0.07 * (1.0 - p_fall) + mound_apex_z * p_fall
            ang = i * 2.39996 + frame * 0.55
            rad = 0.008 + 0.022 * (p_fall ** 1.2)
            sz = 0.016 + 0.010 * math.sin(math.pi * p_fall)
            item = (rad * math.cos(ang), -0.015 + rad * math.sin(ang), z, sz)
            (fall_g if i % 3 != 0 else fall_t).append(item)

        # Tiny glittering bounce sparks right off the lower mound peak
        for i in range(8):
            ph = ((i / 8.0) + (frame / float(POUR_FRAMES)) * 2.0) % 1.0
            a = i * 1.618 * math.pi + frame * 0.35
            rr = 0.025 + 0.12 * ph
            zz = mound_apex_z + 0.048 * math.sin(math.pi * ph) - 0.03 * ph
            item = (rr * math.cos(a), rr * math.sin(a), zz, 0.016 * (1.0 - 0.45 * ph))
            (fall_g if i % 2 == 0 else fall_t).append(item)

        objs.append(A.add_spark_cloud("stream_grains_g", mats["spark_gold"], fall_g))
        objs.append(A.add_spark_cloud("stream_grains_t", mats["spark_teal"], fall_t))
        objs.append(A.add_sphere("mound_impact_glow", mats["stream_core"], 0.034,
                                 loc=(0.0, -0.01, mound_apex_z + 0.005), segs=16))
    else:
        es = smootherstep(flip_s)
        burst = math.sin(math.pi * es)
        swirl_g, swirl_t = [], []
        for i in range(18):
            a = 2.0 * math.pi * i / 18.0 + es * math.pi * 2.0
            rr = (0.14 + 0.40 * (i % 4) / 3.0) * (0.55 + 0.45 * burst)
            zz = 0.30 * math.sin(a * 1.5 + i) * burst
            sz = (0.014 + 0.014 * ((i % 3) / 2.0)) * (0.35 + 0.65 * burst)
            item = (rr * math.cos(a), rr * math.sin(a), zz, sz)
            (swirl_g if i % 2 == 0 else swirl_t).append(item)
        objs.append(A.add_spark_cloud("flip_sparks_g", mats["spark_gold"], swirl_g))
        objs.append(A.add_spark_cloud("flip_sparks_t", mats["spark_teal"], swirl_t))

    # Subtle celestial star-motes orbiting outside the hourglass (seamless 24-frame loop)
    ext_g, ext_o = [], []
    for i in range(10):
        a = 2.0 * math.pi * (i / 10.0 + t_all)
        rr = 0.59 + 0.05 * math.sin(2.0 * math.pi * t_all + i * 1.7)
        zz = 0.44 * math.sin(a * 2.0 + i * 0.9)
        sz = 0.014 + 0.008 * (0.5 + 0.5 * math.sin(2.0 * math.pi * t_all * 2.0 + i))
        item = (rr * math.cos(a), rr * math.sin(a) * 0.50, zz, sz)
        (ext_g if i % 2 == 0 else ext_o).append(item)
    objs.append(A.add_spark_cloud("orbit_motes_g", mats["spark_gold"], ext_g))
    objs.append(A.add_spark_cloud("orbit_motes_o", mats["spark_orchid"], ext_o))

    return objs, rot_y, rot_z, z_bob, neck_boost, flip_s


# ---------------------------------------------------------------------------
# Scene Assembly & Rendering
# ---------------------------------------------------------------------------
def build_static_hourglass(res, samples):
    sc, dev = A.reset_scene(res_x=res, res_y=res, samples=samples,
                            transparent_glass=True, max_bounces=10, volume_bounces=2)
    # Clean, firefly-free specular & crystal rendering with rich AgX tone mapping!
    sc.cycles.caustics_reflective = False
    sc.cycles.caustics_refractive = False
    sc.cycles.sample_clamp_direct = 9.0
    sc.cycles.sample_clamp_indirect = 3.5
    if hasattr(sc.cycles, "blur_glossy"):
        sc.cycles.blur_glossy = 0.6
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    A.arcane_world("blend", strength=0.95)
    A.arcane_studio_lights(scale=0.82, teal_accent=True)

    # Focused tall reflection strips for clean curved crystal-glass highlights on left & right walls
    A.area_light("glass_strip_L", (-3.8, -1.6, 0.5), (0, 0, 0), 340, (0.82, 0.52, 1.0), 0.55, 3.4)
    A.area_light("glass_strip_R", (3.8, -1.6, 0.5), (0, 0, 0), 380, (0.28, 0.98, 0.92), 0.55, 3.4)

    # Heroic telephoto framing: upright ~78% height, 45-deg flip peak ~82% (zero clipping!)
    A.setup_camera(loc=(0.0, -5.95, 0.82), target=(0.0, 0.0, 0.0), lens=85.0)

    mats = {
        "gold": A.metal_material(
            "hg_gold", tint=(0.98, 0.62, 0.12), rough=0.18, aniso=0.25,
            bump_strength=0.012, bump_scale=38.0, coat=0.25,
        ),
        "enamel": make_enamel_material("hg_enamel"),
        "glass": make_clear_crystal_glass("hg_glass"),
        "star_sand": make_star_sand_material("hg_star_sand"),
        "gem_amethyst": A.subsurface_crystal_material(
            "hg_gem_amethyst", (0.58, 0.12, 0.98), sss_color=(0.75, 0.25, 1.0),
            emission_color=A.PALETTE["magenta"], estrength=1.1, ior=1.76,
        ),
        "gem_teal": A.subsurface_crystal_material(
            "hg_gem_teal", (0.06, 0.88, 0.84), sss_color=(0.20, 1.0, 0.95),
            emission_color=A.PALETTE["teal_bright"], estrength=1.2, ior=1.74,
        ),
        "waist_bead": A.emissive_material(
            "hg_waist_bead", A.PALETTE["teal_bright"], strength=2.6,
            rim_color=A.PALETTE["gold_light"], rim_strength=3.8,
        ),
        "neck_ring": A.emissive_material(
            "hg_neck_ring", A.PALETTE["gold_light"], strength=5.2,
            rim_color=A.PALETTE["teal_bright"], rim_strength=6.8,
        ),
        "stream_core": A.emissive_material(
            "hg_stream_core", (1.0, 0.90, 0.45), strength=6.5,
            rim_color=A.PALETTE["gold"], rim_strength=4.2,
        ),
        "spark_gold": A.emissive_material("hg_spark_gold", (1.0, 0.82, 0.26), strength=6.0),
        "spark_teal": A.emissive_material("hg_spark_teal", A.PALETTE["teal_bright"], strength=5.5),
        "spark_orchid": A.emissive_material("hg_spark_orchid", (0.94, 0.44, 1.0), strength=5.0),
    }
    neck_halo_mat, neck_halo_em = make_neck_halo_material("hg_neck_halo", strength=2.8)
    mats["neck_halo"] = neck_halo_mat

    root = A.link(bpy.data.objects.new("hourglass_root", None))
    static_objs = []

    static_objs.extend(build_ornate_cap(
        "cap_top", +1, mats["gold"], mats["enamel"], mats["gem_amethyst"], mats["gem_teal"]))
    static_objs.extend(build_ornate_cap(
        "cap_bot", -1, mats["gold"], mats["enamel"], mats["gem_amethyst"], mats["gem_teal"]))
    static_objs.extend(build_pillars(mats["gold"], mats["waist_bead"]))
    static_objs.append(build_glass_ampoule(mats["glass"]))

    # Blazing cosmic neck collar + pinched starlight core + soft radial halo + caustic flare
    static_objs.append(A.add_torus("neck_collar", mats["neck_ring"], 0.090, 0.016,
                                   loc=(0.0, 0.0, 0.0), seg=48, rseg=10))
    static_objs.append(A.add_sphere("neck_core", mats["stream_core"], 0.042,
                                    loc=(0.0, 0.0, 0.0), segs=20))
    neck_halo = A.add_sphere("neck_halo", mats["neck_halo"], 0.16,
                             loc=(0.0, 0.0, 0.0), segs=24)
    static_objs.append(neck_halo)
    neck_flare = add_star_flare_3d("neck_flare", mats["neck_ring"], 0.21, thickness=0.022)
    static_objs.append(neck_flare)

    # Warm internal golden-teal lights illuminating glass walls & gold pillars from within
    neck_light = A.point_light("neck_light", (0.0, 0.0, 0.0), 16.0, (1.0, 0.80, 0.36), radius=0.05)
    bulb_light_top = A.point_light("bulb_light_top", (0.0, -0.08, 0.38), 6.0, (1.0, 0.72, 0.25), radius=0.10)
    bulb_light_bot = A.point_light("bulb_light_bot", (0.0, -0.08, -0.38), 6.0, (0.35, 0.92, 0.96), radius=0.10)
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
            dyn_objs, rot_y, rot_z, z_bob, neck_boost, flip_s = build_dynamic_contents(f, mats)
            A.parent_all(root, dyn_objs)

            root.location = (0.0, 0.0, z_bob)
            root.rotation_euler = (0.0, rot_y, rot_z)

            neck_halo_em.inputs["Strength"].default_value = 2.8 * neck_boost
            s_halo = 1.0 + 0.32 * (neck_boost - 1.0)
            neck_halo.scale = (s_halo, s_halo, s_halo)
            s_fl = 0.85 + 0.50 * (neck_boost - 0.8)
            neck_flare.scale = (s_fl, s_fl, s_fl)
            neck_flare.rotation_euler = (0.0, 0.0, 2.0 * math.pi * f / TOTAL_FRAMES)
            neck_light.data.energy = 16.0 * neck_boost

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            cleanup_objects(dyn_objs)
            print("hourglass f%02d (%s, samples=%d) -> %s in %.2fs"
                  % (f, dev, samples, out_path, time.time() - t0), flush=True)

    print("hourglass DONE (%d frames) in %.2fs" % (len(frames), time.time() - t_all), flush=True)


if __name__ == "__main__":
    main()
