"""Wuber Arcane FX Pack — Item 9: Portal Key (24-frame seamless BLEND loop).

An heirloom 3D Warlock summon key ("summon unlocked / ready to accept"):
- Ornate gothic burnished-gold & glossy obsidian trefoil/crescent bow cradling
  a luminous faceted dispersive amethyst-and-teal heart crystal with glowing
  internal nebula core and golden starlight flecks
- Turned gold collar rings studded with glowing violet rune beads above a bold
  helically-fluted gold-and-obsidian shaft tipped with a gothic drop-finial
- Distinct heroic skeleton-key bit sculpted as a stylized glowing arcane `W`
  runic ward catching sharp metallic speculars
- Seamless 24-frame 360-degree spin at a heroic 14-degree tilt with gentle
  levitation bob and luminous golden, orchid, and arcane-teal light droplets &
  star-sparks dripping periodically downward off the teeth and bow

Usage:
    blender --background --factory-startup --python tools/fx/portal_key_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]
"""
import math
import os
import random
import sys
import time

import bpy  # noqa: I001 (bpy first: provides bmesh and mathutils)
import bmesh
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common as A  # noqa: E402

FRAMES = 24
TWO_PI = 2.0 * math.pi
HERO_TILT = math.radians(-14.0)  # dynamic iconic slight diagonal hero slant
BASE_YAW = math.radians(-14.0)   # rich 3/4 bevel showcase right on f00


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
    out_dir = pos[0] if len(pos) > 0 else "out_portal_key"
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


# ---------------------------------------------------------------------------
# Shaders (Heirloom gold, glossy obsidian, deep dispersive amethyst + internal nebula)
# ---------------------------------------------------------------------------
def obsidian_material(name="key_obsidian"):
    """Polished jet-black volcanic obsidian with mirror clearcoat and subtle violet sheen."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (0.010, 0.005, 0.024, 1.0))
    A._set(bsdf, "Metallic", 0.20)
    A._set(bsdf, "Roughness", 0.10)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.02)
    A._set(bsdf, "Specular IOR Level", 0.90)
    A._set(bsdf, "Emission Color", (0.18, 0.03, 0.40, 1.0))
    A._set(bsdf, "Emission Strength", 0.02)
    return m


def heart_nebula_core_material(name="heart_nebula_core"):
    """High-contrast deep royal-amethyst & electric arcane-teal swirling nebula inside the gem."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    # Circular phase vector for 100% seamless swirling nebula inside the gem
    phase_node = nt.nodes.new("ShaderNodeCombineXYZ")
    phase_node.name = "loop_phase"
    phase_node.inputs["X"].default_value = 0.0
    phase_node.inputs["Y"].default_value = 0.8
    phase_node.inputs["Z"].default_value = 0.0

    v_add = nt.nodes.new("ShaderNodeVectorMath")
    v_add.operation = "ADD"
    nt.links.new(tc.outputs["Object"], v_add.inputs[0])
    nt.links.new(phase_node.outputs["Vector"], v_add.inputs[1])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "3D"
    noise.inputs["Scale"].default_value = 6.8
    noise.inputs["Detail"].default_value = 6.5
    noise.inputs["Roughness"].default_value = 0.62
    noise.inputs["Distortion"].default_value = 2.4
    nt.links.new(v_add.outputs["Vector"], noise.inputs["Vector"])

    # Deep royal amethyst abyss -> vivid violet-magenta -> blazing arcane teal core swirl!
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "B_SPLINE"
    stops = [
        (0.00, (0.04, 0.004, 0.16, 1.0)),
        (0.36, (0.24, 0.02, 0.65, 1.0)),
        (0.56, (0.78, 0.08, 0.96, 1.0)),
        (0.72, (0.02, 0.92, 0.94, 1.0)),
        (0.90, (0.65, 1.00, 0.98, 1.0)),
    ]
    cr.color_ramp.elements[0].position, cr.color_ramp.elements[0].color = stops[0]
    cr.color_ramp.elements[1].position, cr.color_ramp.elements[1].color = stops[-1]
    for pos, col in stops[1:-1]:
        e = cr.color_ramp.elements.new(pos)
        e.color = col
    nt.links.new(noise.outputs["Fac"], cr.inputs["Fac"])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(cr.outputs["Color"], em.inputs["Color"])
    em.inputs["Strength"].default_value = 2.05
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m, phase_node


def droplet_material(name, core_col, rim_col, strength=1.75):
    """Vividly saturated liquid-light arcane droplet (no white blowout in Standard transform)."""
    return A.emissive_material(
        name, color=core_col, strength=strength,
        rim_color=rim_col, rim_strength=strength * 0.65,
    )


# ---------------------------------------------------------------------------
# 3D Heirloom Key Geometry Builders (all in local key space, Z = longitudinal axis)
# ---------------------------------------------------------------------------
def build_bow_frame(gold_mat, gold_dark_mat, obs_mat, teal_mat, orchid_mat):
    """Build the ornate gothic burnished-gold & obsidian trefoil/crescent bow around z=+0.58."""
    objs = []
    zc = 0.56

    # 1. Outer sculpted chunky gold bow ring (slightly vertical almond-oval for regal key feel!)
    bm = bmesh.new()
    seg, rseg = 64, 14
    rx_maj, rz_maj = 0.345, 0.370
    r_w, r_d = 0.056, 0.064
    rings = []
    for i in range(seg):
        a = TWO_PI * i / seg
        ca, sa = math.cos(a), math.sin(a)
        # Subtle gothic pointed arch swell at top zenith (a = pi/2)
        zenith_lift = 0.055 * (max(0.0, sa) ** 4.0)
        cx = rx_maj * ca
        cz = zc + rz_maj * sa + zenith_lift
        # Local outward radial unit in XZ
        nx, nz = ca, sa
        ring = []
        for j in range(rseg):
            b = TWO_PI * j / rseg
            # Faceted octagonal-bevel cross-section so studio lights fire crisp gold bars!
            cb, sb = math.cos(b), math.sin(b)
            rr_xz = r_w * (0.94 + 0.10 * math.cos(4.0 * b))
            rr_y = r_d * (0.94 + 0.10 * math.cos(4.0 * b))
            ring.append(bm.verts.new((cx + nx * rr_xz * cb, rr_y * sb, cz + nz * rr_xz * cb)))
        rings.append(ring)
    for i in range(seg):
        ni = (i + 1) % seg
        for j in range(rseg):
            nj = (j + 1) % rseg
            bm.faces.new((rings[i][j], rings[i][nj], rings[ni][nj], rings[ni][j]))
    objs.append(A.mesh_object("bow_gold_ring", bm, gold_mat, smooth=True))

    # 2. Glossy black obsidian inlaid channel nested inside front & back of the gold bow ring
    bm_obs = bmesh.new()
    rings_o = []
    for i in range(seg):
        a = TWO_PI * i / seg
        ca, sa = math.cos(a), math.sin(a)
        zenith_lift = 0.048 * (max(0.0, sa) ** 4.0)
        cx = (rx_maj - 0.025) * ca
        cz = zc + (rz_maj - 0.025) * sa + zenith_lift
        ring = []
        for j in range(10):
            b = TWO_PI * j / 10
            ring.append(bm_obs.verts.new((cx + ca * 0.028 * math.cos(b), 0.070 * math.sin(b), cz + sa * 0.028 * math.cos(b))))
        rings_o.append(ring)
    for i in range(seg):
        ni = (i + 1) % seg
        for j in range(10):
            nj = (j + 1) % 10
            bm_obs.faces.new((rings_o[i][j], rings_o[i][nj], rings_o[ni][nj], rings_o[ni][j]))
    objs.append(A.mesh_object("bow_obsidian_inlay", bm_obs, obs_mat, smooth=True))

    # 3. Gothic swept Warlock crescent horns / filigree wings flanking left & right of bow
    for side in (-1.0, 1.0):
        pts, rads = [], []
        for k in range(20):
            u = k / 19.0
            # Sweep out from lower bow shoulder, curve dramatically up & inward like a gothic crescent!
            ang = math.radians(-22.0 + 112.0 * u)
            r_arm = 0.385 + 0.095 * math.sin(math.pi * u) + 0.025 * (u ** 2)
            px = side * (r_arm * math.cos(ang) + 0.02 * math.sin(math.pi * u))
            pz = zc + r_arm * math.sin(ang) + 0.04 * (u ** 1.5)
            py = 0.0
            pts.append((px, py, pz))
            rads.append(max(0.18, (1.0 - 0.72 * u) * (0.55 + 0.65 * math.sin(math.pi * u) ** 0.45)))
        objs.append(A.add_tube_curve("bow_horn_%s" % ("L" if side < 0 else "R"), gold_mat, pts, radius=0.044, radii=rads, bevel_res=4))

        # Lower decorative filigree scroll curl tucked under each horn
        pts2, rads2 = [], []
        for k in range(14):
            u = k / 13.0
            ang = math.radians(-58.0 + 52.0 * u)
            r_arm = 0.34 + 0.075 * math.sin(math.pi * u)
            pts2.append((side * r_arm * math.cos(ang), 0.0, zc + r_arm * math.sin(ang)))
            rads2.append(max(0.22, 0.85 * math.sin(math.pi * u) ** 0.5 + 0.2))
        objs.append(A.add_tube_curve("bow_scroll_%s" % ("L" if side < 0 else "R"), gold_dark_mat, pts2, radius=0.026, radii=rads2, bevel_res=3))

        # Glowing orchid-amethyst side jewel cabochon set into each outer shoulder
        sx = side * 0.415
        sz = zc + 0.06
        objs.append(A.add_sphere("bow_side_gem_%s" % ("L" if side < 0 else "R"), orchid_mat, 0.046, loc=(sx, 0.0, sz), segs=18))
        # Gold bezel cradling side gem
        bez = A.add_torus("bow_side_bez_%s" % ("L" if side < 0 else "R"), gold_mat, 0.052, 0.015, loc=(sx, 0.0, sz), rot=(math.pi / 2, 0.0, 0.0), seg=24, rseg=10)
        objs.append(bez)

    # 4. Top zenith gothic spire / royal trefoil finial crowned with a blazing arcane-teal orb!
    bm_sp = bmesh.new()
    # Sculpted diamond-faceted golden spire finial on top of bow
    z_base, z_tip = zc + 0.39, zc + 0.56
    ring_b = [bm_sp.verts.new((0.062 * math.cos(a), 0.045 * math.sin(a), z_base)) for a in [i * math.pi / 2 for i in range(4)]]
    ring_m = [bm_sp.verts.new((0.085 * math.cos(a), 0.052 * math.sin(a), z_base + 0.055)) for a in [i * math.pi / 2 for i in range(4)]]
    v_top = bm_sp.verts.new((0.0, 0.0, z_tip))
    v_bot = bm_sp.verts.new((0.0, 0.0, z_base - 0.04))
    for i in range(4):
        ni = (i + 1) % 4
        bm_sp.faces.new((ring_b[i], ring_b[ni], ring_m[ni], ring_m[i]))
        bm_sp.faces.new((ring_m[i], ring_m[ni], v_top))
        bm_sp.faces.new((ring_b[ni], ring_b[i], v_bot))
    bmesh.ops.recalc_face_normals(bm_sp, faces=bm_sp.faces)
    bmesh.ops.bevel(bm_sp, geom=list(bm_sp.edges), offset=0.008, segments=1, affect="EDGES")
    objs.append(A.mesh_object("bow_zenith_spire", bm_sp, gold_mat, smooth=False))
    objs.append(A.add_sphere("bow_zenith_gem", teal_mat, 0.042, loc=(0.0, 0.0, z_base + 0.055), segs=18))

    # 5. Four sculpted gold claw-prongs reaching inward to hold the central faceted amethyst heart!
    for ang_deg in (42.0, 138.0, 222.0, 318.0):
        a = math.radians(ang_deg)
        ca, sa = math.cos(a), math.sin(a)
        for y_side in (-1.0, 1.0):
            pts = [
                (ca * 0.31, y_side * 0.042, zc + sa * 0.33),
                (ca * 0.24, y_side * 0.082, zc + sa * 0.25),
                (ca * 0.17, y_side * 0.095, zc + sa * 0.18),
            ]
            objs.append(A.add_tube_curve("prong_%d_%d" % (int(ang_deg), int(y_side > 0)), gold_mat, pts, radius=0.022, radii=[1.1, 0.85, 0.45], bevel_res=3))

    return objs


def build_heart_crystal(amethyst_mat, core_mat, star_gold_mat):
    """Build the bold double-sided faceted dispersive amethyst heart crystal + glowing inner nebula core."""
    objs = []
    zc = 0.56

    # Outer double-sided faceted lozenge-cut diamond crystal (bold & crisp from all 360 degrees!)
    bm = bmesh.new()
    sides = 8
    rx, rz = 0.225, 0.265
    girdle_y = 0.048
    table_y = 0.145
    g_front, g_back, t_front, t_back = [], [], [], []
    for i in range(sides):
        a = TWO_PI * i / sides + math.pi / sides
        # Diamond/octagonal jewel silhouette (sharper top/bottom points!)
        ca, sa = math.cos(a), math.sin(a)
        pinch = 1.08 if abs(sa) > 0.7 else 0.96
        gx, gz = rx * ca * pinch, zc + rz * sa * pinch
        g_front.append(bm.verts.new((gx, -girdle_y, gz)))
        g_back.append(bm.verts.new((gx, girdle_y, gz)))
        t_front.append(bm.verts.new((gx * 0.50, -table_y, zc + (gz - zc) * 0.50)))
        t_back.append(bm.verts.new((gx * 0.50, table_y, zc + (gz - zc) * 0.50)))

    apex_f = bm.verts.new((0.0, -table_y * 1.18, zc))
    apex_b = bm.verts.new((0.0, table_y * 1.18, zc))
    for i in range(sides):
        ni = (i + 1) % sides
        bm.faces.new((g_front[i], g_back[i], g_back[ni], g_front[ni]))
        bm.faces.new((g_front[i], g_front[ni], t_front[ni], t_front[i]))
        bm.faces.new((g_back[ni], g_back[i], t_back[i], t_back[ni]))
        bm.faces.new((t_front[i], t_front[ni], apex_f))
        bm.faces.new((t_back[ni], t_back[i], apex_b))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.009, segments=1, affect="EDGES")
    objs.append(A.mesh_object("heart_amethyst_crystal", bm, amethyst_mat, smooth=False))

    # Glowing internal swirling nebula heart tucked cleanly inside the faceted crystal
    core = A.add_sphere("heart_nebula_core", core_mat, 1.0, loc=(0.0, 0.0, zc), segs=24)
    core.scale = (0.125, 0.068, 0.150)
    objs.append(core)

    # Tiny internal golden starlight specks suspended inside the heart crystal!
    rng = random.Random(909)
    inner_stars = []
    for _ in range(12):
        inner_stars.append((
            rng.uniform(-0.10, 0.10),
            rng.uniform(-0.045, 0.045),
            zc + rng.uniform(-0.13, 0.13),
            rng.uniform(0.011, 0.020),
        ))
    objs.append(A.add_spark_cloud("heart_inner_stars", star_gold_mat, inner_stars))
    return objs


def build_collar_and_shaft(gold_mat, gold_dark_mat, obs_mat, orchid_mat, teal_mat):
    """Build ornamental gold collar rings, glowing rune beads, helically-fluted barrel shaft, and gothic pommel."""
    objs = []

    # 1. Ornamental Collar at base of bow (z = +0.18 .. +0.25)
    objs.append(A.add_torus("collar_top", gold_mat, 0.128, 0.036, loc=(0.0, 0.0, 0.215), seg=48, rseg=14))
    objs.append(A.add_torus("collar_mid_obs", obs_mat, 0.108, 0.034, loc=(0.0, 0.0, 0.158), seg=48, rseg=12))
    objs.append(A.add_torus("collar_bot", gold_mat, 0.120, 0.030, loc=(0.0, 0.0, 0.106), seg=48, rseg=14))

    # 6 tiny glowing violet-orchid rune beads set around the obsidian collar waist!
    for i in range(6):
        a = TWO_PI * i / 6.0
        objs.append(
            A.add_sphere("collar_bead_%d" % i, orchid_mat, 0.028, loc=(0.132 * math.cos(a), 0.132 * math.sin(a), 0.158), segs=14)
        )

    # 2. Glossy blackened obsidian inner barrel shaft (z = -0.78 .. +0.12)
    bm_cyl = bmesh.new()
    segs_c, rows_c = 32, 16
    rings = []
    for iz in range(rows_c + 1):
        u = iz / rows_c
        z = -0.78 + 0.90 * u
        # Subtle graceful entasis taper toward lower finial
        r = 0.072 + 0.010 * math.sin(math.pi * u)
        rings.append([bm_cyl.verts.new((r * math.cos(TWO_PI * j / segs_c), r * math.sin(TWO_PI * j / segs_c), z)) for j in range(segs_c)])
    for iz in range(rows_c):
        for j in range(segs_c):
            nj = (j + 1) % segs_c
            bm_cyl.faces.new((rings[iz][j], rings[iz][nj], rings[iz + 1][nj], rings[iz + 1][j]))
    bm_cyl.faces.new(list(reversed(rings[0])))
    bm_cyl.faces.new(rings[-1])
    objs.append(A.mesh_object("shaft_obsidian_core", bm_cyl, obs_mat, smooth=True))

    # 3. Six bold helically-fluted burnished-gold ribs wrapping down the obsidian barrel!
    for r_idx in range(6):
        a0 = TWO_PI * r_idx / 6.0
        pts = []
        for k in range(24):
            u = k / 23.0
            z = -0.76 + 0.86 * u
            ang = a0 + math.radians(65.0) * u
            rr = 0.078 + 0.010 * math.sin(math.pi * u)
            pts.append((rr * math.cos(ang), rr * math.sin(ang), z))
        objs.append(A.add_tube_curve("shaft_flute_%d" % r_idx, gold_mat, pts, radius=0.020, bevel_res=3))

    # 4. Mid-shaft decorative gold waist collar with 4 tiny glowing arcane-teal micro-gems
    z_mid = -0.15
    objs.append(A.add_torus("shaft_waist_ring", gold_mat, 0.098, 0.026, loc=(0.0, 0.0, z_mid), seg=40, rseg=12))
    for i in range(4):
        a = TWO_PI * i / 4.0 + math.pi / 4.0
        objs.append(A.add_sphere("waist_gem_%d" % i, teal_mat, 0.024, loc=(0.118 * math.cos(a), 0.118 * math.sin(a), z_mid), segs=12))

    # 5. Sculpted bottom gothic finial / spike tip (z = -0.76 .. -0.96)
    objs.append(A.add_torus("tip_collar", gold_mat, 0.092, 0.024, loc=(0.0, 0.0, -0.77), seg=36, rseg=12))
    bm_tip = bmesh.new()
    tip_profile = [(-0.77, 0.088), (-0.82, 0.068), (-0.87, 0.048), (-0.93, 0.018)]
    t_rings = []
    for zt, rt in tip_profile:
        t_rings.append([bm_tip.verts.new((rt * math.cos(TWO_PI * j / 12), rt * math.sin(TWO_PI * j / 12), zt)) for j in range(12)])
    v_end = bm_tip.verts.new((0.0, 0.0, -0.965))
    for k in range(len(t_rings) - 1):
        for j in range(12):
            nj = (j + 1) % 12
            bm_tip.faces.new((t_rings[k][j], t_rings[k][nj], t_rings[k + 1][nj], t_rings[k + 1][j]))
    for j in range(12):
        nj = (j + 1) % 12
        bm_tip.faces.new((t_rings[-1][j], t_rings[-1][nj], v_end))
    bmesh.ops.recalc_face_normals(bm_tip, faces=bm_tip.faces)
    objs.append(A.mesh_object("shaft_tip_finial", bm_tip, gold_dark_mat, smooth=False))
    # Tiny glowing golden-teal magic collector bead at very bottom tip!
    objs.append(A.add_sphere("tip_drop_bead", teal_mat, 0.028, loc=(0.0, 0.0, -0.955), segs=14))

    return objs


def _extrude_bevel_slab(name, mat, poly_xz, half_y, bevel_off=0.012):
    """Extrude a crisp 2D XZ polygon symmetrically along +/-Y with bevelled metallic edges."""
    bm = bmesh.new()
    fv = [bm.verts.new((x, -half_y, z)) for x, z in poly_xz]
    bv = [bm.verts.new((x, half_y, z)) for x, z in poly_xz]
    bm.faces.new(fv)
    bm.faces.new(list(reversed(bv)))
    n = len(poly_xz)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((fv[i], bv[i], bv[ni], fv[ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_off > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_off, segments=1, affect="EDGES")
    return A.mesh_object(name, bm, mat, smooth=False)


def build_key_bit(gold_mat, obs_mat, teal_mat, orchid_mat):
    """Build the iconic skeleton-key bit sculpted as a bold stylized arcane `W` runic ward!"""
    objs = []

    # 1. Twin bevelled gold horizontal crossbars bridging from shaft (x=0.04) out to the ward (x=0.45)
    top_bar = [(0.04, -0.29), (0.43, -0.29), (0.46, -0.34), (0.42, -0.39), (0.04, -0.39)]
    bot_bar = [(0.04, -0.60), (0.43, -0.60), (0.46, -0.65), (0.41, -0.71), (0.04, -0.71)]
    objs.append(_extrude_bevel_slab("bit_top_bar", gold_mat, top_bar, 0.044, 0.012))
    objs.append(_extrude_bevel_slab("bit_bot_bar", gold_mat, bot_bar, 0.044, 0.012))

    # 2. Central obsidian web plate uniting the bars with crisp runic cut-out window
    mid_web = [(0.06, -0.37), (0.28, -0.37), (0.28, -0.62), (0.06, -0.62)]
    objs.append(_extrude_bevel_slab("bit_obs_web", obs_mat, mid_web, 0.032, 0.007))

    # 3. Stylized heroic arcane `W` / twin-prong skeleton-key ward teeth with crisp deep notches!
    w_outer = [
        (0.24, -0.32),
        (0.47, -0.32),
        (0.51, -0.40),
        (0.34, -0.44),
        (0.48, -0.50),
        (0.34, -0.56),
        (0.51, -0.61),
        (0.45, -0.69),
        (0.24, -0.69),
        (0.28, -0.58),
        (0.19, -0.50),
        (0.28, -0.42),
    ]
    objs.append(_extrude_bevel_slab("bit_w_ward", gold_mat, w_outer, 0.042, 0.010))

    # 4. Prominent glowing arcane-teal `W` rune inlay sitting cleanly proud on BOTH front & back!
    w_strokes = [
        (0.16, -0.35),
        (0.43, -0.39),
        (0.27, -0.50),
        (0.43, -0.61),
        (0.16, -0.65),
    ]
    for y_side in (-1.0, 1.0):
        pts = [(x, y_side * 0.052, z) for x, z in w_strokes]
        objs.append(A.add_tube_curve("bit_w_glow_%d" % int(y_side > 0), teal_mat, pts, radius=0.018, bevel_res=3))

    # Glowing orchid rune stud nestled in the obsidian inner notch of the bit
    objs.append(A.add_sphere("bit_rune_stud", orchid_mat, 0.038, loc=(0.15, 0.0, -0.50), segs=16))

    return objs


def build_teardrop_cloud(name, mat, drops):
    """Merge luminous elongated 3D liquid-light droplets [(x, y, z, r, stretch_z), ...] into ONE fast mesh."""
    bm = bmesh.new()
    segs = 10
    for x, y, z, r, stretch in drops:
        if r <= 1e-4:
            continue
        # Sculpted teardrop profile: plump round bottom, graceful tapering tail upward!
        prof = [
            (-r * 1.15, 0.0),
            (-r * 0.90, r * 0.72),
            (-r * 0.35, r * 1.00),
            (r * 0.35, r * 0.72),
            (r * 1.05 * stretch, r * 0.30),
            (r * 1.75 * stretch, 0.0),
        ]
        v_bot = bm.verts.new((x, y, z + prof[0][0]))
        v_top = bm.verts.new((x, y, z + prof[-1][0]))
        rings = []
        for dz, rad in prof[1:-1]:
            rings.append([
                bm.verts.new((x + rad * math.cos(TWO_PI * j / segs), y + rad * math.sin(TWO_PI * j / segs), z + dz))
                for j in range(segs)
            ])
        for j in range(segs):
            nj = (j + 1) % segs
            bm.faces.new((v_bot, rings[0][nj], rings[0][j]))
            bm.faces.new((rings[-1][j], rings[-1][nj], v_top))
        for k in range(len(rings) - 1):
            for j in range(segs):
                nj = (j + 1) % segs
                bm.faces.new((rings[k][j], rings[k][nj], rings[k + 1][nj], rings[k + 1][j]))
    return A.mesh_object(name, bm, mat, smooth=True)


def build_four_point_glint(name, mat, glints):
    """Crisp 3D 4-point star sparkles [(x, y, z, r), ...] floating around key & droplets."""
    bm = bmesh.new()
    for x, y, z, r in glints:
        if r <= 1e-4:
            continue
        t = r * 0.22
        dy = r * 0.22
        cf = bm.verts.new((x, y - dy, z))
        cb = bm.verts.new((x, y + dy, z))
        ring = [
            bm.verts.new((x + r * 1.65, y, z)),
            bm.verts.new((x + t, y, z + t)),
            bm.verts.new((x, y, z + r * 1.85)),
            bm.verts.new((x - t, y, z + t)),
            bm.verts.new((x - r * 1.65, y, z)),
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


# ---------------------------------------------------------------------------
# Key transform & Seamless 24-frame Periodic Dripping Magic Population
# ---------------------------------------------------------------------------
def key_world_matrix(theta):
    """Exact 4x4 transform matrix of the key root at seamless spin angle theta in [0, 2*pi)."""
    bob_z = 0.036 * math.sin(theta)
    # Slight heroic tilt around Y while spinning smoothly 360 deg around key's own local Z axis!
    m_trans = Matrix.Translation((0.0, 0.0, 0.05 + bob_z))
    m_tilt = Matrix.Rotation(HERO_TILT, 4, "Y")
    m_spin = Matrix.Rotation(BASE_YAW + theta, 4, "Z")
    return m_trans @ m_tilt @ m_spin


def init_dripping_magic():
    """Create 20 luminous droplets & 38 trailing star-sparks dripping seamlessly off teeth, tip & bow."""
    rng = random.Random(9924)

    # Local anchor emitters on the key (teeth tips, bottom spike, bow underside & horns)
    anchors = [
        (0.46, 0.0, -0.40),   # upper W tooth
        (0.46, 0.0, -0.50),   # mid W tooth
        (0.46, 0.0, -0.63),   # lower W tooth
        (0.32, 0.0, -0.69),   # bottom ward bar
        (0.00, 0.0, -0.95),   # bottom finial spike tip
        (0.00, 0.0, -0.95),   # extra drip frequency on bottom spike!
        (-0.36, 0.0, 0.36),   # left bow shoulder
        (0.36, 0.0, 0.36),    # right bow shoulder
        (-0.42, 0.0, 0.56),   # left crescent horn
        (0.42, 0.0, 0.56),    # right crescent horn
    ]

    droplets = []
    for i in range(22):
        anc = anchors[i % len(anchors)]
        droplets.append(dict(
            anchor=Vector(anc),
            birth=rng.uniform(0.0, 1.0),
            cycles=2 if i % 3 == 0 else 1,  # exact integer cycles per 24f -> 100% seamless!
            fall_dist=rng.uniform(0.26, 0.46),
            drift_x=rng.uniform(-0.09, 0.09),
            drift_y=rng.uniform(-0.06, 0.06),
            size=rng.uniform(0.030, 0.046),
            kind=i % 3,  # 0: gold, 1: teal, 2: orchid
        ))

    sparks = []
    for i in range(42):
        anc = anchors[i % len(anchors)]
        sparks.append(dict(
            anchor=Vector((
                anc[0] + rng.uniform(-0.09, 0.09),
                anc[1] + rng.uniform(-0.08, 0.08),
                anc[2] + rng.uniform(-0.08, 0.14),
            )),
            birth=rng.uniform(0.0, 1.0),
            cycles=2 if i % 2 == 0 else 1,
            fall_dist=rng.uniform(0.22, 0.48),
            drift_x=rng.uniform(-0.20, 0.20),
            drift_y=rng.uniform(-0.12, 0.12),
            size=rng.uniform(0.018, 0.034),
            tw_ph=rng.uniform(0.0, TWO_PI),
            tw_n=rng.choice([2, 3]),
            kind=i % 3,
            is_star=(i < 12),
        ))

    return droplets, sparks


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

    # transparent_glass=False keeps the dispersive amethyst crystal deeply jewel-saturated in BLEND!
    sc, dev = A.reset_scene(
        res_x=res,
        res_y=res,
        samples=samples,
        transparent_glass=False,
        max_bounces=12,
        volume_bounces=4,
        exposure=-0.10,
    )
    A.arcane_world("blend", 1.25)
    A.arcane_studio_lights(1.0, teal_accent=True)

    # Extra crisp travelling specular glint light orbiting seamlessly to make gold & crystal shimmer!
    glint_sweep = A.point_light("glint_sweep", (1.8, -2.8, 1.6), 220.0, (1.0, 0.94, 0.80), radius=0.02)
    # Subtle warm violet-teal underside fill illuminating the bottom key teeth & finial
    A.point_light("under_fill", (0.2, -2.2, -2.0), 110.0, (0.48, 0.28, 1.0), radius=0.35)

    # Heroic framing: key + dripping droplets comfortably fill ~82% of 60x60 cell (zero clipping!)
    A.setup_camera((0.0, -6.15, 0.68), (0.0, 0.0, -0.05), lens=82.0)

    # Heirloom materials (calibrated for rich warm burnished gold & deep royal amethyst contrast!)
    mat_gold = A.metal_material(
        "key_gold", tint=(0.96, 0.66, 0.16), rough=0.16, aniso=0.22,
        bump_strength=0.014, bump_scale=42.0, coat=0.22,
    )
    mat_gold_dark = A.metal_material(
        "key_gold_antique", tint=(0.76, 0.46, 0.11), rough=0.26, aniso=0.18,
        bump_strength=0.020, bump_scale=38.0, coat=0.14,
    )
    mat_obs = obsidian_material()

    # Deep jewel-saturated dispersive royal-amethyst crystal with crisp arcane-teal Fresnel fire
    mat_amethyst = A.dispersive_glass_material(
        "heart_amethyst",
        tint=(0.34, 0.04, 0.88),
        ior=1.78,
        dispersion=0.082,
        rough=0.014,
        rim_glow=(0.04, 0.96, 0.96),
        rim_strength=1.15,
        thin_film=520.0,
    )
    mat_heart_core, heart_phase = heart_nebula_core_material()

    # Vividly saturated glowing rune accents & dripping light droplets (no pastel/white clipping!)
    mat_teal_gem = A.emissive_material(
        "key_teal_glow", color=(0.04, 0.98, 0.95), strength=1.95,
        rim_color=(0.01, 0.72, 0.85), rim_strength=1.15,
    )
    mat_orchid_gem = A.emissive_material(
        "key_orchid_glow", color=(0.95, 0.14, 1.00), strength=1.85,
        rim_color=(0.56, 0.05, 0.95), rim_strength=1.05,
    )
    mat_drop_gold = droplet_material("drop_gold", (1.00, 0.76, 0.08), (0.98, 0.48, 0.02), strength=1.80)
    mat_drop_teal = droplet_material("drop_teal", (0.04, 0.98, 0.96), (0.01, 0.68, 0.88), strength=1.80)
    mat_drop_orchid = droplet_material("drop_orchid", (0.96, 0.16, 1.00), (0.58, 0.06, 0.96), strength=1.80)
    mat_star_gold = A.emissive_material("star_gold", (1.00, 0.78, 0.10), strength=2.2)
    mat_star_teal = A.emissive_material("star_teal", (0.06, 0.98, 0.96), strength=2.2)
    mat_star_orchid = A.emissive_material("star_orchid", (0.96, 0.22, 1.00), strength=2.1)

    # Assemble the static 3D key hierarchy under `root`
    root = A.link(bpy.data.objects.new("portal_key_root", None))
    key_parts = []
    key_parts.extend(build_bow_frame(mat_gold, mat_gold_dark, mat_obs, mat_teal_gem, mat_orchid_gem))
    key_parts.extend(build_heart_crystal(mat_amethyst, mat_heart_core, mat_star_gold))
    key_parts.extend(build_collar_and_shaft(mat_gold, mat_gold_dark, mat_obs, mat_orchid_gem, mat_teal_gem))
    key_parts.extend(build_key_bit(mat_gold, mat_obs, mat_teal_gem, mat_orchid_gem))
    A.parent_all(root, key_parts)

    droplets, sparks = init_dripping_magic()

    print(
        "portal_key: device=%s res=%d samples=%d frames=%d" % (dev, res, samples, len(frames)),
        flush=True,
    )

    with A.GPUSlot(2):
        for f in frames:
            t_f = time.time()
            theta = TWO_PI * f / FRAMES
            t_norm = f / float(FRAMES)
            dynamic_objs = []

            # Smooth 360-deg spin around key's tilted hero axis + gentle levitation bob
            root.matrix_world = key_world_matrix(theta)

            # Seamless circular swirl inside amethyst heart nebula + travelling glint light sweep
            heart_phase.inputs["Y"].default_value = 0.8 * math.cos(theta)
            heart_phase.inputs["Z"].default_value = 0.8 * math.sin(theta)
            glint_sweep.location = (
                2.4 * math.cos(theta + 0.6),
                -2.9 + 0.5 * math.sin(theta),
                1.5 + 0.7 * math.sin(2.0 * theta),
            )

            # Build periodic dripping golden, teal & orchid light droplets (100% seamless f23 -> f00!)
            drop_b = [[], [], []]
            for dr in droplets:
                age = ((t_norm * dr["cycles"]) - dr["birth"]) % 1.0
                if dr["cycles"] == 2:
                    h_idx = int((t_norm * 2.0 - dr["birth"]) // 1.0) % 2
                    spawn_u = TWO_PI * ((dr["birth"] + h_idx) * 0.5)
                else:
                    spawn_u = TWO_PI * dr["birth"]
                # Spawn right on the rotating key's exact anchor at birth time!
                sp_w = key_world_matrix(spawn_u) @ dr["anchor"]
                fall = dr["fall_dist"] * (age ** 1.72)
                px = sp_w.x + dr["drift_x"] * age
                py = sp_w.y + dr["drift_y"] * age
                pz = max(-1.12, sp_w.z - fall)
                # Swell cleanly at tip (0..0.16), hold teardrop, dissolve cleanly before frame edge!
                env = smoothstep(0.0, 0.16, age) * ((1.0 - age) ** 1.20)
                rad = dr["size"] * env
                stretch = 1.0 + 1.35 * (age ** 1.2)
                if rad > 0.003:
                    drop_b[dr["kind"]].append((px, py, pz, rad, stretch))

            if drop_b[0]:
                dynamic_objs.append(build_teardrop_cloud("drops_gold", mat_drop_gold, drop_b[0]))
            if drop_b[1]:
                dynamic_objs.append(build_teardrop_cloud("drops_teal", mat_drop_teal, drop_b[1]))
            if drop_b[2]:
                dynamic_objs.append(build_teardrop_cloud("drops_orchid", mat_drop_orchid, drop_b[2]))

            # Build periodic twinkling star-sparks & micro-motes shedding downward off teeth & bow
            sp_dots = [[], [], []]
            sp_stars = [[], [], []]
            for sp in sparks:
                age = ((t_norm * sp["cycles"]) - sp["birth"]) % 1.0
                if sp["cycles"] == 2:
                    h_idx = int((t_norm * 2.0 - sp["birth"]) // 1.0) % 2
                    spawn_u = TWO_PI * ((sp["birth"] + h_idx) * 0.5)
                else:
                    spawn_u = TWO_PI * sp["birth"]
                sp_w = key_world_matrix(spawn_u) @ sp["anchor"]
                fall = sp["fall_dist"] * (age ** 1.45)
                px = max(-0.95, min(0.95, sp_w.x + sp["drift_x"] * age))
                py = sp_w.y + sp["drift_y"] * age
                pz = max(-1.12, sp_w.z - fall)
                env = smoothstep(0.0, 0.14, age) * ((1.0 - age) ** 1.35)
                tw = 0.55 + 0.45 * math.sin(sp["tw_ph"] + sp["tw_n"] * theta)
                rad = sp["size"] * env * tw
                if rad > 0.0025:
                    if sp["is_star"]:
                        sp_stars[sp["kind"]].append((px, py, pz, rad * 1.45))
                    else:
                        sp_dots[sp["kind"]].append((px, py, pz, rad))

            for k_idx, mat_s in enumerate((mat_star_gold, mat_star_teal, mat_star_orchid)):
                if sp_dots[k_idx]:
                    dynamic_objs.append(A.add_spark_cloud("sparks_%d" % k_idx, mat_s, sp_dots[k_idx]))
                if sp_stars[k_idx]:
                    dynamic_objs.append(build_four_point_glint("glints_%d" % k_idx, mat_s, sp_stars[k_idx]))

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("portal_key f%02d done in %.2fs" % (f, time.time() - t_f), flush=True)

            remove_objects(dynamic_objs)

    print("portal_key total=%.2fs" % (time.time() - t_start), flush=True)


if __name__ == "__main__":
    main()
