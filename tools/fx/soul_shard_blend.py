"""Wuber Arcane FX Pack - Item 3 (Round 2): Soul-Shard Crystal (BLEND, 32-frame loop).

A Cartier/Faberge high-fantasy Warlock Soul Shard rendered in Cycles GPU:
- Deep dark-amethyst double-terminated 6-sided faceted dispersive crystal with sharp
  bevelled ridges catching blazing violet, gold, and arcane-teal Fresnel rim highlights
  (zero washed-out pastel lavender!)
- Transparent internal chamber revealing a counter-rotating 3D Cycles volumetric nebula
  (vivid electric teal & hot magenta filaments), golden volumetric light shafts radiating
  from a hot solar-amethyst heart, twin helical soul veins, and suspended stardust
- Burnished-gold filigree cradle with curved arcane prongs, teal cabochons, crown collar,
  and lower teardrop finial
- TWO delicate golden rune rings orbiting at distinctly different opposing gyroscopic
  cross-tilts (100% seamless counter-rotation over 32 frames)
- Subtle warm violet-teal floating reflection/under-glow pool hovering softly beneath the
  bottom finial (fading smoothly to transparent well before the cell border)

Usage:
    blender --background --factory-startup --python tools/fx/soul_shard_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame N[,N...]]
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


def parse_args():
    raw = A.script_args()
    pos = []
    only_frames = None
    i = 0
    while i < len(raw):
        tok = raw[i]
        if tok == "--only-frame" and i + 1 < len(raw):
            spec = raw[i + 1].strip()
            only_frames = [int(x) for x in spec.split(",") if x.strip() != ""]
            i += 2
        elif tok.startswith("--only-frame="):
            spec = tok.split("=", 1)[1].strip()
            only_frames = [int(x) for x in spec.split(",") if x.strip() != ""]
            i += 1
        else:
            pos.append(tok)
            i += 1
    out_dir = pos[0] if len(pos) > 0 else os.path.join("renders", "soul_shard")
    res = int(pos[1]) if len(pos) > 1 else 448
    samples = int(pos[2]) if len(pos) > 2 else 160
    return out_dir, res, samples, only_frames


def make_loopable_nebula(name):
    """High-contrast swirling electric-teal & magenta 3D volumetric nebula (seamless circle offset)."""
    mat, noise = A.volumetric_nebula_material(
        name,
        col_a=(0.82, 0.06, 1.00),
        col_b=(0.02, 1.00, 0.90),
        density=3.6,
        emission_strength=7.2,
        scale=4.0,
        detail=6.0,
        w_phase=0.0,
        radius=0.47,
    )
    nt = mat.node_tree
    tc = None
    for n in nt.nodes:
        if n.type == "TEX_COORD":
            tc = n
        elif n.type == "MAP_RANGE" and abs(n.inputs["From Min"].default_value - 0.34) < 0.05:
            # Sharper wispy contrast so dark amethyst gaps stay rich and deep!
            n.inputs["From Min"].default_value = 0.44
            n.inputs["From Max"].default_value = 0.77
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1.18, 1.18, 0.72)
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    return mat, mapping, noise


def make_golden_shaft_volume(name="gold_shaft_vol"):
    """True volumetric golden light-shaft material radiating from inside the crystal core."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Anisotropy"].default_value = 0.65
    vol.inputs["Color"].default_value = (1.00, 0.82, 0.24, 1.0)
    vol.inputs["Emission Color"].default_value = (1.00, 0.80, 0.22, 1.0)

    tc = nt.nodes.new("ShaderNodeTexCoord")
    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = "LENGTH"
    nt.links.new(tc.outputs["Object"], vlen.inputs[0])
    fade = nt.nodes.new("ShaderNodeMapRange")
    fade.clamp = True
    fade.inputs["From Min"].default_value = 0.0
    fade.inputs["From Max"].default_value = 0.82
    fade.inputs["To Min"].default_value = 1.0
    fade.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], fade.inputs["Value"])

    d_mul = nt.nodes.new("ShaderNodeMath")
    d_mul.operation = "MULTIPLY"
    d_mul.inputs[1].default_value = 1.8
    nt.links.new(fade.outputs["Result"], d_mul.inputs[0])
    nt.links.new(d_mul.outputs["Value"], vol.inputs["Density"])

    e_mul = nt.nodes.new("ShaderNodeMath")
    e_mul.operation = "MULTIPLY"
    e_mul.inputs[1].default_value = 9.5
    nt.links.new(fade.outputs["Result"], e_mul.inputs[0])
    nt.links.new(e_mul.outputs["Value"], vol.inputs["Emission Strength"])

    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])
    return m


def make_reflection_pool_material(name="under_glow_pool"):
    """Subtle warm violet-teal caustic reflection pool fading cleanly to zero well before edges."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    # Object-space XY radius (disc radius = 0.56 -> fades to exact 0.0 by 0.52!)
    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = "LENGTH"
    nt.links.new(tc.outputs["Object"], vlen.inputs[0])

    rad_env = nt.nodes.new("ShaderNodeMapRange")
    rad_env.clamp = True
    rad_env.interpolation_type = "SMOOTHSTEP"
    rad_env.inputs["From Min"].default_value = 0.06
    rad_env.inputs["From Max"].default_value = 0.52
    rad_env.inputs["To Min"].default_value = 1.0
    rad_env.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], rad_env.inputs["Value"])

    # Soft caustic shimmer rings on the pool
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "Z"
    wave.inputs["Scale"].default_value = 4.2
    wave.inputs["Distortion"].default_value = 2.6
    wave.inputs["Detail"].default_value = 3.0
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])

    # Color gradient: bright teal-gold inner highlight -> warm royal violet outer pool
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.08
    cr.color_ramp.elements[0].color = (0.30, 0.96, 0.90, 1.0)
    mid = cr.color_ramp.elements.new(0.42)
    mid.color = (0.68, 0.22, 1.00, 1.0)
    cr.color_ramp.elements[-1].position = 0.85
    cr.color_ramp.elements[-1].color = (0.28, 0.06, 0.65, 1.0)
    nt.links.new(vlen.outputs["Value"], cr.inputs["Fac"])

    # Combine radial falloff with subtle wave modulation (keep pool subtle: alpha max ~0.38!)
    w_map = nt.nodes.new("ShaderNodeMapRange")
    w_map.inputs["To Min"].default_value = 0.58
    w_map.inputs["To Max"].default_value = 1.00
    nt.links.new(wave.outputs["Fac"], w_map.inputs["Value"])

    env_sq = nt.nodes.new("ShaderNodeMath")
    env_sq.operation = "POWER"
    env_sq.inputs[1].default_value = 1.85
    nt.links.new(rad_env.outputs["Result"], env_sq.inputs[0])

    alpha_mul = nt.nodes.new("ShaderNodeMath")
    alpha_mul.operation = "MULTIPLY"
    nt.links.new(env_sq.outputs["Value"], alpha_mul.inputs[0])
    nt.links.new(w_map.outputs["Result"], alpha_mul.inputs[1])

    alpha_cap = nt.nodes.new("ShaderNodeMath")
    alpha_cap.operation = "MULTIPLY"
    alpha_cap.inputs[1].default_value = 0.42
    nt.links.new(alpha_mul.outputs["Value"], alpha_cap.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 2.2
    nt.links.new(cr.outputs["Color"], em.inputs["Color"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(alpha_cap.outputs["Value"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    return m


def add_curved_claw(name, mat, base_angle, r_start, r_mid, r_end,
                    z_start, z_end, twist=0.22, thickness=0.038, curl_tip=True):
    """Sculpted sweeping gold filigree prong hugging the crystal facets."""
    steps = 26
    pts = []
    radii = []
    for i in range(steps):
        u = i / (steps - 1)
        r = (1.0 - u) ** 2 * r_start + 2.0 * (1.0 - u) * u * r_mid + u ** 2 * r_end
        z = z_start + (z_end - z_start) * (u ** 0.92)
        if curl_tip and u > 0.82:
            k = (u - 0.82) / 0.18
            r += 0.042 * math.sin(k * math.pi)
            z += 0.026 * math.sin(k * math.pi * 0.5)
        ang = base_angle + twist * math.sin(u * math.pi * 0.85)
        pts.append((r * math.cos(ang), r * math.sin(ang), z))
        rad = thickness * (1.15 - 0.62 * u + 0.18 * math.sin(u * math.pi))
        radii.append(max(0.010, rad))
    return A.add_tube_curve(name, mat, pts, radius=1.0, bevel_res=5, radii=radii)


def add_filigree_arch(name, mat, ang_a, ang_b, r_base, z_base, r_peak, z_peak, thickness=0.021):
    steps = 19
    pts = []
    radii = []
    for i in range(steps):
        u = i / (steps - 1)
        ang = ang_a + (ang_b - ang_a) * u
        arch = math.sin(u * math.pi) ** 1.25
        r = r_base + (r_peak - r_base) * arch
        z = z_base + (z_peak - z_base) * arch
        pts.append((r * math.cos(ang), r * math.sin(ang), z))
        radii.append(thickness * (0.75 + 0.35 * arch))
    return A.add_tube_curve(name, mat, pts, radius=1.0, bevel_res=4, radii=radii)


def add_faceted_teardrop(name, mat, radius, length, loc):
    bm = bmesh.new()
    segs = 12
    rings = [
        (0.0, radius * 0.55),
        (-length * 0.25, radius * 0.98),
        (-length * 0.55, radius * 0.72),
        (-length * 0.82, radius * 0.32),
    ]
    v_top = bm.verts.new((0, 0, length * 0.10))
    v_bot = bm.verts.new((0, 0, -length))
    ring_vs = []
    for z, r in rings:
        row = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
        ring_vs.append(row)
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((ring_vs[0][i], ring_vs[0][ni], v_top))
        for k in range(len(ring_vs) - 1):
            bm.faces.new((ring_vs[k + 1][i], ring_vs[k + 1][ni], ring_vs[k][ni], ring_vs[k][i]))
        bm.faces.new((ring_vs[-1][ni], ring_vs[-1][i], v_bot))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = A.mesh_object(name, bm, mat, smooth=True)
    o.location = loc
    return o


def add_rune_band(prefix, parent, gold_mat, stud_mat, rune_mat, radius, rail_half_z,
                  rail_thick, glyph_ids, rune_size, stroke_r, angle_offset_deg):
    """Build a sculpted double-rail golden orbital ring carrying glowing tangential arcane runes."""
    objs = [
        A.add_torus(prefix + "_top", gold_mat, radius, rail_thick, (0, 0, rail_half_z), seg=96, rseg=12),
        A.add_torus(prefix + "_bot", gold_mat, radius, rail_thick, (0, 0, -rail_half_z), seg=96, rseg=12),
    ]
    n = len(glyph_ids)
    for idx, gid in enumerate(glyph_ids):
        a = 2.0 * math.pi * idx / float(n) + math.radians(angle_offset_deg)
        cx = (radius + 0.010) * math.cos(a)
        cy = (radius + 0.010) * math.sin(a)
        rm = A.add_rune_mesh("%s_rune_%d" % (prefix, idx), rune_mat, gid,
                             center=(0, 0, 0), size=rune_size, rot_z=0.0, stroke_r=stroke_r)
        rm.location = (cx, cy, 0.0)
        rm.rotation_euler = (math.pi / 2.0, 0.0, a + math.pi / 2.0)
        objs.append(rm)
        a_stud = a + math.pi / float(n)
        objs.append(A.add_sphere("%s_stud_%d" % (prefix, idx), stud_mat, rail_thick * 1.25,
                                 (radius * math.cos(a_stud), radius * math.sin(a_stud), 0.0), segs=10))
    A.parent_all(parent, objs)
    return objs


def build_scene(res, samples):
    # CRITICAL: transparent_glass=False keeps solid amethyst jewel deep & saturated over night!
    sc, dev = A.reset_scene(
        res_x=res,
        res_y=res,
        samples=samples,
        transparent_glass=False,
        max_bounces=14,
        volume_bounces=4,
        exposure=-0.12,
    )
    A.arcane_world("blend", strength=1.12)
    A.arcane_studio_lights(scale=0.92, teal_accent=True)
    # Razor-sharp Fresnel/rim lights carving internal bevelled facet edges!
    A.area_light("edge_rim_gold", (-3.1, 2.5, 2.7), (0, 0, 0.1), 880.0, (1.00, 0.82, 0.34), 0.72)
    A.area_light("edge_rim_teal", (3.3, 2.1, 1.3), (0, 0, 0.0), 820.0, (0.06, 1.00, 0.92), 0.72)
    A.area_light("crystal_back", (0.0, 3.8, 0.9), (0, 0, 0.0), 320.0, (0.50, 0.12, 1.00), 1.3)
    # Soft violet-teal upward bounce from the floating reflection pool beneath the finial
    A.point_light("pool_bounce", (0.0, -0.35, -1.10), 26.0, (0.34, 0.62, 1.00), 0.18)

    # --- Materials ---
    # Deep dark-amethyst outer dispersive crystal (ZERO pastel lavender! High spectral contrast!)
    crystal_mat = A.dispersive_glass_material(
        "soul_crystal_glass",
        tint=(0.38, 0.06, 0.88),
        ior=1.74,
        dispersion=0.072,
        rough=0.008,
        rim_glow=(0.64, 0.14, 1.00),
        rim_strength=0.34,
        thin_film=520.0,
    )
    # Slim deep midnight-violet inner shadow spine so transparent facets reveal swirling cosmos!
    heart_mat = A.subsurface_crystal_material(
        "soul_heart",
        base_color=(0.032, 0.003, 0.12),
        sss_color=(0.42, 0.06, 0.90),
        emission_color=(0.24, 0.02, 0.70),
        estrength=0.22,
        ior=1.82,
        rough=0.08,
        transmission=0.28,
        sss_weight=0.40,
        thin_film=360.0,
    )
    nebula_mat, nebula_map, _ = make_loopable_nebula("soul_nebula")
    shaft_vol_mat = make_golden_shaft_volume("soul_gold_shafts")
    pool_mat = make_reflection_pool_material("under_glow_pool")

    # Twin braided luminous soul-energy veins + blazing solar-gold core spark
    vein_magenta = A.emissive_material(
        "vein_magenta", color=(0.98, 0.18, 1.00), strength=6.8,
        rim_color=(0.62, 0.04, 0.98), rim_strength=3.2,
    )
    vein_teal = A.emissive_material(
        "vein_teal", color=(0.06, 1.00, 0.92), strength=7.8,
        rim_color=(0.02, 0.78, 0.86), rim_strength=3.8,
    )
    heart_gold_mat = A.emissive_material(
        "heart_gold_star", color=(1.00, 0.90, 0.42), strength=14.0,
        rim_color=(1.00, 0.68, 0.14), rim_strength=6.0,
    )
    stardust_gold = A.emissive_material("stardust_gold", (1.00, 0.80, 0.24), strength=6.5)
    stardust_teal = A.emissive_material("stardust_teal", (0.10, 1.00, 0.90), strength=6.2)
    stardust_orchid = A.emissive_material("stardust_orchid", (0.94, 0.26, 1.00), strength=5.6)

    # Cartier/Faberge burnished metals
    gold = A.metal_material(
        "burnished_gold", tint=(1.00, 0.68, 0.14), rough=0.15, aniso=0.26,
        bump_strength=0.013, bump_scale=44.0, coat=0.26,
    )
    gold_deep = A.metal_material(
        "antique_gold", tint=(0.74, 0.44, 0.09), rough=0.25, aniso=0.32,
        bump_strength=0.018, bump_scale=36.0, coat=0.14,
    )
    accent_teal_gem = A.subsurface_crystal_material(
        "accent_teal_gem", base_color=(0.03, 0.84, 0.76), sss_color=(0.14, 1.00, 0.90),
        emission_color=(0.06, 0.98, 0.88), estrength=1.7, ior=1.76, rough=0.025, transmission=0.60,
    )
    rune_teal_glow = A.emissive_material(
        "rune_teal_glow", color=(0.16, 1.00, 0.92), strength=4.8,
        rim_color=(1.00, 0.82, 0.24), rim_strength=2.8,
    )
    rune_gold_glow = A.emissive_material(
        "rune_gold_glow", color=(1.00, 0.84, 0.26), strength=5.2,
        rim_color=(0.94, 0.34, 1.00), rim_strength=2.8,
    )

    # --- Root assembly ---
    root = A.link(bpy.data.objects.new("soul_shard_root", None))
    crystal_group = A.link(bpy.data.objects.new("crystal_group", None))
    crystal_group.parent = root

    # 1. Outer deep-amethyst double-terminated 6-sided crystal with bold bevelled edges
    outer_crystal = A.add_faceted_crystal(
        "outer_crystal", crystal_mat, height=2.04, radius=0.51, sides=6,
        tip_ratio=0.34, bevel_width=0.025, seed=77, asym=0.065,
    )
    outer_crystal.parent = crystal_group

    # 2. Slim deep midnight-amethyst spine (leaves generous transparent room for nebula & shafts!)
    inner_heart = A.add_faceted_crystal(
        "inner_heart", heart_mat, height=1.08, radius=0.17, sides=6,
        tip_ratio=0.36, bevel_width=0.008, seed=91, asym=0.05,
    )
    inner_heart.rotation_euler = (0.0, 0.0, math.radians(30.0))
    inner_heart.parent = crystal_group

    # 3. Counter-rotating inner cosmos: swirling nebula + golden volumetric light shafts + veins!
    nebula_group = A.link(bpy.data.objects.new("nebula_group", None))
    nebula_group.parent = crystal_group
    nebula_shell = A.add_faceted_crystal(
        "nebula_volume", nebula_mat, height=1.74, radius=0.44, sides=6,
        tip_ratio=0.33, bevel_width=0.0, seed=77, asym=0.04,
    )
    nebula_shell.parent = nebula_group

    # Blazing golden heart star + 3 intersecting internal volumetric golden light shafts!
    heart_star = A.add_spark_cloud("golden_heart_star", heart_gold_mat, [(0.0, 0.0, 0.02, 0.085)])
    heart_star.parent = nebula_group
    shaft_tilts = (
        (math.radians(32.0), math.radians(18.0), math.radians(10.0)),
        (math.radians(-28.0), math.radians(36.0), math.radians(130.0)),
        (math.radians(16.0), math.radians(-38.0), math.radians(245.0)),
    )
    for idx, rot in enumerate(shaft_tilts):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.095, radius2=0.032, depth=1.22)
        sh = A.mesh_object("gold_light_shaft_%d" % idx, bm, shaft_vol_mat, smooth=True)
        sh.rotation_euler = rot
        sh.parent = nebula_group

    # Twin braided soul-energy filaments inside the crystal (hot magenta & blazing electric teal!)
    for strand_idx, (phase, mat) in enumerate(((0.0, vein_magenta), (math.pi, vein_teal))):
        pts = []
        radii = []
        n_pts = 44
        for i in range(n_pts):
            u = i / (n_pts - 1)
            z = -0.68 + 1.36 * u
            env = math.sin(u * math.pi) ** 0.78
            rr = 0.25 * env + 0.022
            ang = phase + u * 2.4 * math.pi
            pts.append((rr * math.cos(ang), rr * math.sin(ang), z))
            radii.append(0.013 * env + 0.003)
        v_obj = A.add_tube_curve("soul_vein_%d" % strand_idx, mat, pts, radius=1.0, bevel_res=4, radii=radii)
        v_obj.parent = nebula_group

    # Suspended golden & teal stardust specks inside crystal
    rng = random.Random(303)
    in_gold, in_teal = [], []
    for _ in range(30):
        z = rng.uniform(-0.58, 0.58)
        env = max(0.15, 1.0 - abs(z) / 0.74)
        rr = rng.uniform(0.08, 0.32) * env
        ang = rng.uniform(0.0, 2.0 * math.pi)
        sz = rng.uniform(0.015, 0.028)
        item = (rr * math.cos(ang), rr * math.sin(ang), z, sz)
        if rng.random() < 0.56:
            in_gold.append(item)
        else:
            in_teal.append(item)
    A.add_spark_cloud("inner_stardust_gold", stardust_gold, in_gold).parent = nebula_group
    A.add_spark_cloud("inner_stardust_teal", stardust_teal, in_teal).parent = nebula_group

    # Internal golden-teal core lights illuminating the crystal facets & cradle from within
    l_core = A.point_light("shard_core_gold", (0.0, 0.0, 0.04), 22.0, (1.00, 0.78, 0.28), 0.10)
    l_core.parent = crystal_group
    l_teal = A.point_light("shard_teal_glow", (0.0, -0.14, 0.28), 18.0, (0.06, 1.00, 0.90), 0.08)
    l_teal.parent = crystal_group

    # 4. Ornate Burnished-Gold Filigree Cradle & Crown Collar
    cradle_objs = [
        A.add_torus("lower_collar_main", gold, 0.32, 0.042, (0, 0, -0.60), seg=64, rseg=14),
        A.add_torus("lower_collar_rim", gold_deep, 0.23, 0.032, (0, 0, -0.73), seg=48, rseg=12),
        add_faceted_teardrop("bottom_finial", gold, 0.068, 0.21, (0, 0, -0.84)),
    ]
    for k in range(3):
        a = math.radians(k * 120.0 + 18.0)
        cradle_objs.append(add_curved_claw(
            "major_claw_%d" % k, gold, base_angle=a, r_start=0.31, r_mid=0.60, r_end=0.47,
            z_start=-0.64, z_end=0.44, twist=0.18, thickness=0.039, curl_tip=True,
        ))
        wa = a + 0.18 * math.sin(0.5 * math.pi * 0.85)
        wr = 0.550
        wz = -0.07
        cradle_objs.append(A.add_sphere("waist_gem_%d" % k, accent_teal_gem, 0.056,
                                        (wr * math.cos(wa), wr * math.sin(wa), wz), segs=16))
        cradle_objs.append(A.add_torus("waist_bezel_%d" % k, gold_deep, 0.060, 0.016,
                                       (wr * math.cos(wa), wr * math.sin(wa), wz),
                                       (0.0, math.pi / 2.0, wa), seg=32, rseg=10))
        a_mid = a + math.radians(60.0)
        cradle_objs.append(add_curved_claw(
            "minor_claw_%d" % k, gold_deep, base_angle=a_mid, r_start=0.32, r_mid=0.56, r_end=0.53,
            z_start=-0.60, z_end=0.04, twist=-0.12, thickness=0.027, curl_tip=True,
        ))
        cradle_objs.append(add_filigree_arch(
            "arch_a_%d" % k, gold, a + 0.05, a_mid - 0.05,
            r_base=0.50, z_base=-0.36, r_peak=0.56, z_peak=-0.17, thickness=0.020,
        ))
        cradle_objs.append(add_filigree_arch(
            "arch_b_%d" % k, gold, a_mid + 0.05, a + math.radians(120.0) - 0.05,
            r_base=0.50, z_base=-0.36, r_peak=0.56, z_peak=-0.17, thickness=0.020,
        ))
    cradle_objs.append(A.add_torus("upper_collar", gold, 0.41, 0.026, (0, 0, 0.42), seg=64, rseg=12))
    for k in range(6):
        a = math.radians(k * 60.0 + 30.0)
        cradle_objs.append(A.add_sphere("upper_pearl_%d" % k, gold_deep, 0.029,
                                        (0.425 * math.cos(a), 0.425 * math.sin(a), 0.44), segs=12))
    A.parent_all(crystal_group, cradle_objs)

    # 5. TWO DELICATE GOLDEN RUNE RINGS ORBITING AT DISTINCT OPPOSING GYROSCOPIC TILTS!
    # Ring A (Outer): tilted (+24 deg, -16 deg), cyan-teal glowing runes, counter-spins -360 deg
    ring_a_tilt = A.link(bpy.data.objects.new("rune_ring_a_tilt", None))
    ring_a_tilt.parent = root
    ring_a_spin = A.link(bpy.data.objects.new("rune_ring_a_spin", None))
    ring_a_spin.parent = ring_a_tilt
    add_rune_band("ringA", ring_a_spin, gold, gold_deep, rune_teal_glow,
                  radius=0.80, rail_half_z=0.068, rail_thick=0.017,
                  glyph_ids=(0, 4, 11, 13, 17, 20), rune_size=0.068, stroke_r=0.014,
                  angle_offset_deg=30.0)

    # Ring B (Inner opposing cross-tilt!): tilted (-28 deg, +22 deg), molten-gold runes, spins +360 deg!
    ring_b_tilt = A.link(bpy.data.objects.new("rune_ring_b_tilt", None))
    ring_b_tilt.parent = root
    ring_b_spin = A.link(bpy.data.objects.new("rune_ring_b_spin", None))
    ring_b_spin.parent = ring_b_tilt
    add_rune_band("ringB", ring_b_spin, gold_deep, gold, rune_gold_glow,
                  radius=0.69, rail_half_z=0.052, rail_thick=0.013,
                  glyph_ids=(2, 6, 9, 14, 18, 22), rune_size=0.054, stroke_r=0.012,
                  angle_offset_deg=0.0)

    # 6. Subtle Warm Violet-Teal Floating Under-Glow Reflection Pool beneath bottom finial!
    bm_pool = bmesh.new()
    bmesh.ops.create_circle(bm_pool, cap_ends=True, radius=0.56, segments=48)
    pool_obj = A.mesh_object("under_glow_pool", bm_pool, pool_mat, smooth=True)
    pool_obj.location = (0.0, 0.0, -1.17)

    # 7. Drifting External Arcane Star-Motes
    mote_specs = []
    rng_m = random.Random(519)
    for k in range(18):
        base_a = 2.0 * math.pi * k / 18.0 + rng_m.uniform(-0.15, 0.15)
        r0 = rng_m.uniform(0.72, 0.94)
        z0 = rng_m.uniform(-0.74, 0.78)
        sz = rng_m.uniform(0.018, 0.034)
        freq_z = rng_m.choice((1, 2))
        phase_z = rng_m.uniform(0.0, 2.0 * math.pi)
        mote_specs.append((base_a, r0, z0, sz, freq_z, phase_z, k % 3))

    # Camera framed cleanly so crystal + both gyroscopic rings + subtle reflection pool never clip!
    A.setup_camera(loc=(0.0, -7.2, 0.96), target=(0.0, 0.0, -0.07), lens=78.0)

    return {
        "dev": dev,
        "root": root,
        "crystal_group": crystal_group,
        "nebula_group": nebula_group,
        "nebula_map": nebula_map,
        "ring_a_tilt": ring_a_tilt,
        "ring_a_spin": ring_a_spin,
        "ring_b_tilt": ring_b_tilt,
        "ring_b_spin": ring_b_spin,
        "pool_obj": pool_obj,
        "mote_specs": mote_specs,
        "mote_mats": (stardust_gold, stardust_teal, stardust_orchid),
    }


def update_motes(prev_objs, mote_specs, mote_mats, ang):
    for o in prev_objs:
        me = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    buckets = [[], [], []]
    for base_a, r0, z0, sz, freq_z, phase_z, kind in mote_specs:
        a = base_a + ang * (1.0 if kind != 1 else -1.0)
        r = r0 + 0.045 * math.sin(ang + phase_z)
        z = z0 + 0.060 * math.sin(freq_z * ang + phase_z)
        twinkle = 0.72 + 0.38 * (0.5 + 0.5 * math.sin(2.0 * ang + phase_z))
        buckets[kind].append((r * math.cos(a), r * math.sin(a), z, sz * twinkle))
    return [A.add_spark_cloud("ext_motes_%d" % k, mote_mats[k], items) for k, items in enumerate(buckets)]


def main():
    out_dir, res, samples, only_frames = parse_args()
    os.makedirs(out_dir, exist_ok=True)
    frames = only_frames if only_frames is not None else list(range(FRAMES))

    t0 = time.time()
    with A.GPUSlot(2):
        ctx = build_scene(res, samples)
        mote_objs = []
        for f in frames:
            ft0 = time.time()
            t = f / float(FRAMES)
            ang = 2.0 * math.pi * t

            # Gentle levitation bob + aristocratic sway + full 360-deg crystal turn (100% seamless)
            bob = 0.042 * math.sin(ang)
            ctx["root"].location = (0.0, 0.0, bob)
            ctx["crystal_group"].rotation_euler = (
                math.radians(3.5) * math.sin(ang),
                math.radians(3.5) * math.cos(ang),
                ang,
            )
            # Counter-rotating inner nebula & golden shafts + circular 3D noise offset (ZERO seam!)
            ctx["nebula_group"].rotation_euler = (0.0, 0.0, -2.0 * ang)
            ctx["nebula_map"].inputs["Location"].default_value = (
                0.38 * math.cos(ang),
                0.38 * math.sin(ang),
                0.22 * math.sin(ang),
            )
            # Twin gyroscopic rune rings spinning in opposite directions at distinct cross-tilts!
            ctx["ring_a_tilt"].rotation_euler = (
                math.radians(24.0 + 3.0 * math.sin(ang)),
                math.radians(-16.0 + 2.5 * math.cos(ang)),
                0.0,
            )
            ctx["ring_a_spin"].rotation_euler = (0.0, 0.0, -ang)

            ctx["ring_b_tilt"].rotation_euler = (
                math.radians(-28.0 - 3.0 * math.cos(ang)),
                math.radians(22.0 + 2.5 * math.sin(ang)),
                0.0,
            )
            ctx["ring_b_spin"].rotation_euler = (0.0, 0.0, ang)

            # Subtle breathing scale & rotation on the floating reflection pool beneath the finial
            ps = 1.0 - 0.08 * math.sin(ang)
            ctx["pool_obj"].scale = (ps, ps, 1.0)
            ctx["pool_obj"].rotation_euler = (0.0, 0.0, ang)

            mote_objs = update_motes(mote_objs, ctx["mote_specs"], ctx["mote_mats"], ang)

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("soul_shard frame %02d/%02d (%s, %dx%d, %dsmp) in %.2fs"
                  % (f, FRAMES, ctx["dev"], res, res, samples, time.time() - ft0), flush=True)
    print("soul_shard complete: %d frame(s) in %.2fs -> %s"
          % (len(frames), time.time() - t0, out_dir), flush=True)


if __name__ == "__main__":
    main()
