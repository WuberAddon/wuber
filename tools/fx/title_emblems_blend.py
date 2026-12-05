"""Wuber Arcane FX Pack - Item 7 (Round 2): Title Emblems (BLEND, 6 x 10 = 60 frames).

(2.6.0) No longer the shipped art: tools/make_media.py draws title_emblems.tga as flat phone medals.

Six distinctive, double-sided jewelled 3D heraldic title emblems rendered in Cycles GPU,
escalating unmistakably in material richness, silhouette complexity, and prestige from
Tier 1 to Tier 6 (all razor-sharp at 60x60 game-cell resolution):

  1. learner   : Warm hammered bronze crescent-scroll, lush glowing emerald-green crystal,
                 humble rising golden spark-star
  2. cabbie    : Crisp polished silver winged compass crest, gold N/S/E/W spikes, radiant
                 deep sapphire-blue faceted diamond gem
  3. black_cab : Sleek blackened onyx-obsidian & 24k gold shield crest with low-profile
                 amber cab-lantern crown, intense glowing royal amethyst emerald-cut gem
  4. chauffeur : Opulent rose-gold & mirror platinum ornate laurel wings, double pearls,
                 blazing imperial crimson-ruby marquise gem
  5. knowledge : Sculptural burnished-gold 8-point star-astrolabe with interlocking 3D
                 orbital rings, prismatic diamond crystal, and a glowing golden arcane rune
                 orbiting seamlessly around the emblem over the 10-frame loop
  6. founder   : Grand mirror-gold crowned sunburst with 12 bold radial gold rays/filigree
                 over deep midnight-violet velvet, unified sculpted 3-point royal coronet,
                 and blazing sun-citrine core gem

All 6 emblems feature a travelling specular glint sweep and subtle jewel sparkle pulse
across the 10-frame seamless eased half-turn (hero dead-on front view at frame 0).

Usage:
    blender --background --factory-startup --python tools/fx/title_emblems_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]
"""
import math
import os
import sys
import time

import bpy  # noqa: I001 (bpy first: provides bmesh and mathutils)
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common as A  # noqa: E402

FRAMES = 10
EMBLEM_ORDER = ("learner", "cabbie", "black_cab", "chauffeur", "knowledge", "founder")


def parse_args():
    raw = A.script_args()
    pos = []
    only_spec = None
    i = 0
    while i < len(raw):
        tok = raw[i]
        if tok == "--only-frame" and i + 1 < len(raw):
            only_spec = raw[i + 1].strip()
            i += 2
        elif tok.startswith("--only-frame="):
            only_spec = tok.split("=", 1)[1].strip()
            i += 1
        else:
            pos.append(tok)
            i += 1
    out_dir = pos[0] if len(pos) > 0 else os.path.join("renders", "title_emblems")
    res = int(pos[1]) if len(pos) > 1 else 384
    samples = int(pos[2]) if len(pos) > 2 else 128

    if only_spec is None:
        jobs = [(eid, list(range(FRAMES))) for eid in EMBLEM_ORDER]
    elif ":" in only_spec:
        who, fpart = only_spec.split(":", 1)
        flist = [int(x) for x in fpart.split(",") if x.strip() != ""]
        if who.lower() == "all":
            jobs = [(eid, flist) for eid in EMBLEM_ORDER]
        else:
            eids = [w.strip() for w in who.split(",") if w.strip() in EMBLEM_ORDER]
            if not eids:
                raise ValueError("Unknown emblem id in --only-frame: %s" % only_spec)
            jobs = [(eid, flist) for eid in eids]
    else:
        flist = [int(x) for x in only_spec.split(",") if x.strip() != ""]
        jobs = [(eid, flist) for eid in EMBLEM_ORDER]
    return out_dir, res, samples, jobs


# ---------------------------------------------------------------------------
# Pure-Python 3D Sculpted Heraldic Geometry Builders (180-deg Z-symmetric!)
# ---------------------------------------------------------------------------
def add_domed_plate(name, mat, profile_pts, edge_half_y=0.05, center_half_y=0.13, loc=(0, 0, 0)):
    """Double-sided domed metallic/enamel plate centered cleanly at the profile centroid."""
    bm = bmesh.new()
    n = len(profile_pts)
    cx = sum(p[0] for p in profile_pts) / float(n)
    cz = sum(p[1] for p in profile_pts) / float(n)
    r_f = [bm.verts.new((x, -edge_half_y, z)) for (x, z) in profile_pts]
    r_b = [bm.verts.new((x, edge_half_y, z)) for (x, z) in profile_pts]
    m_f = [bm.verts.new((cx + (x - cx) * 0.58, -center_half_y * 0.86, cz + (z - cz) * 0.58))
           for (x, z) in profile_pts]
    m_b = [bm.verts.new((cx + (x - cx) * 0.58, center_half_y * 0.86, cz + (z - cz) * 0.58))
           for (x, z) in profile_pts]
    c_f = bm.verts.new((cx, -center_half_y, cz))
    c_b = bm.verts.new((cx, center_half_y, cz))
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((r_f[i], r_f[ni], r_b[ni], r_b[i]))
        bm.faces.new((m_f[i], m_f[ni], r_f[ni], r_f[i]))
        bm.faces.new((r_b[i], r_b[ni], m_b[ni], m_b[i]))
        bm.faces.new((c_f, m_f[ni], m_f[i]))
        bm.faces.new((c_b, m_b[i], m_b[ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = A.mesh_object(name, bm, mat, smooth=True)
    o.location = loc
    return o


def add_sculpted_crescent(name, mat, n_seg=48, r_mid=0.72, max_half_w=0.16, max_half_y=0.14,
                          a_start_deg=32.0, a_end_deg=-212.0, z_shift=-0.04):
    """True 3D plump horned crescent with diamond-domed cross-section."""
    bm = bmesh.new()
    a0 = math.radians(a_start_deg)
    a1 = math.radians(a_end_deg)
    rings = []
    cs_angles = [2.0 * math.pi * j / 8.0 for j in range(8)]
    v_start = None
    v_end = None
    for i in range(n_seg + 1):
        u = i / float(n_seg)
        a = a0 + (a1 - a0) * u
        ca, sa = math.cos(a), math.sin(a)
        env = math.sin(u * math.pi) ** 0.72
        keel = 0.055 * (max(0.0, -sa) ** 2.4)
        rc = r_mid + keel
        cx, cz = rc * ca, rc * sa + z_shift
        if i == 0:
            v_start = bm.verts.new((cx, 0.0, cz))
            continue
        if i == n_seg:
            v_end = bm.verts.new((cx, 0.0, cz))
            continue
        hw = max(0.014, max_half_w * env)
        hy = max(0.014, max_half_y * env)
        ring = []
        for b in cs_angles:
            dr = hw * math.cos(b)
            dy = hy * math.sin(b)
            ring.append(bm.verts.new(((rc + dr) * ca, dy, (rc + dr) * sa + z_shift)))
        rings.append(ring)

    for j in range(8):
        nj = (j + 1) % 8
        bm.faces.new((v_start, rings[0][nj], rings[0][j]))
        bm.faces.new((v_end, rings[-1][j], rings[-1][nj]))
    for i in range(len(rings) - 1):
        for j in range(8):
            nj = (j + 1) % 8
            bm.faces.new((rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=True)


def add_cut_gem(name, mat, profile_pts, depth=0.22, table_scale=0.54, table_y=0.82,
                girdle_y=0.14, loc=(0, 0, 0), bevel_width=0.010):
    """Double-sided faceted jewel-cut gemstone facing both -Y and +Y symmetrically."""
    bm = bmesh.new()
    n = len(profile_pts)
    hy = depth * 0.5
    gy = hy * girdle_y
    ty = hy * table_y

    g_f = [bm.verts.new((x, -gy, z)) for (x, z) in profile_pts]
    g_b = [bm.verts.new((x, gy, z)) for (x, z) in profile_pts]
    t_f = [bm.verts.new((x * table_scale, -ty, z * table_scale)) for (x, z) in profile_pts]
    t_b = [bm.verts.new((x * table_scale, ty, z * table_scale)) for (x, z) in profile_pts]
    c_f = bm.verts.new((0.0, -hy, 0.0))
    c_b = bm.verts.new((0.0, hy, 0.0))

    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((g_f[i], g_f[ni], g_b[ni], g_b[i]))
        bm.faces.new((t_f[i], t_f[ni], g_f[ni], g_f[i]))
        bm.faces.new((g_b[i], g_b[ni], t_b[ni], t_b[i]))
        bm.faces.new((c_f, t_f[ni], t_f[i]))
        bm.faces.new((c_b, t_b[i], t_b[ni]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_width, segments=1, affect="EDGES")
    o = A.mesh_object(name, bm, mat, smooth=False)
    o.location = loc
    return o


def oval_profile(rx, rz, segs=12):
    return [(rx * math.cos(2.0 * math.pi * i / segs), rz * math.sin(2.0 * math.pi * i / segs))
            for i in range(segs)]


def emerald_cut_profile(rx, rz, chamfer=0.28):
    cx = rx * (1.0 - chamfer)
    cz = rz * (1.0 - chamfer)
    return [
        (cx, rz), (rx, cz), (rx, -cz), (cx, -rz),
        (-cx, -rz), (-rx, -cz), (-rx, cz), (-cx, rz),
    ]


def lozenge_profile(rx, rz):
    return [(0.0, rz), (rx * 0.62, rz * 0.44), (rx, 0.0), (rx * 0.62, -rz * 0.44),
            (0.0, -rz), (-rx * 0.62, -rz * 0.44), (-rx, 0.0), (-rx * 0.62, rz * 0.44)]


def marquise_profile(rx, rz, segs=16):
    pts = []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        s = math.sin(a)
        c = math.cos(a)
        x = rx * (abs(c) ** 1.15) * (1.0 if c >= 0 else -1.0) * (1.0 - 0.12 * s * s)
        z = rz * s
        pts.append((x, z))
    return pts


def star_profile(r_out, r_in, points=8, phase=0.0):
    pts = []
    for i in range(points * 2):
        a = phase + math.pi * i / points
        r = r_out if i % 2 == 0 else r_in
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts


def add_faceted_star_3d(name, mat, cx, cz, r_out, r_in, depth=0.14, points=4, phase=math.pi / 2.0):
    """Crisp double-sided 3D faceted star."""
    bm = bmesh.new()
    ring = []
    for i in range(points * 2):
        a = phase + math.pi * i / points
        r = r_out if i % 2 == 0 else r_in
        ring.append(bm.verts.new((cx + r * math.cos(a), 0.0, cz + r * math.sin(a))))
    vf = bm.verts.new((cx, -depth * 0.5, cz))
    vb = bm.verts.new((cx, depth * 0.5, cz))
    n = len(ring)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((vf, ring[ni], ring[i]))
        bm.faces.new((vb, ring[i], ring[ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=False)


def add_sculpted_blade(name, mat, cx, cz, angle, length, width, thick=0.075, smooth=True,
                       skew=0.0):
    """Plump 3D ridged feather / laurel leaf / sunburst ray blade."""
    bm = bmesh.new()
    ca, sa = math.cos(angle), math.sin(angle)

    def to_w(lx, ly, lz):
        return (cx + lx * ca - lz * sa, ly, cz + lx * sa + lz * ca)

    v_base = bm.verts.new(to_w(0.0, 0.0, 0.0))
    v_tip = bm.verts.new(to_w(length, 0.0, skew * length))
    rings = []
    for u, w_s, t_s in ((0.28, 0.85, 0.96), (0.62, 0.96, 0.78), (0.84, 0.52, 0.45)):
        x = length * u
        w = width * 0.5 * w_s
        t = thick * 0.5 * t_s
        sk = skew * length * (u * u)
        rings.append([
            bm.verts.new(to_w(x, 0.0, sk + w)),
            bm.verts.new(to_w(x, -t, sk)),
            bm.verts.new(to_w(x, 0.0, sk - w)),
            bm.verts.new(to_w(x, t, sk)),
        ])
    for j in range(4):
        nj = (j + 1) % 4
        bm.faces.new((v_base, rings[0][j], rings[0][nj]))
        for k in range(len(rings) - 1):
            bm.faces.new((rings[k][j], rings[k + 1][j], rings[k + 1][nj], rings[k][nj]))
        bm.faces.new((rings[-1][j], v_tip, rings[-1][nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=smooth)


def add_torus_by_normal(name, mat, major, minor, normal, loc=(0, 0, 0), seg=72, rseg=14):
    n = Vector(normal).normalized()
    rot = n.to_track_quat("Z", "Y").to_euler()
    return A.add_torus(name, mat, major, minor, loc=loc, rot=rot, seg=seg, rseg=rseg)


def add_hero_gem_bundle(prefix, outer_mat, core_mat, profile_pts, depth, loc,
                        light_col, light_energy=22.0, table_scale=0.54):
    """Main dispersive faceted gemstone + glowing inner heart crystal + internal jewel light."""
    objs = []
    outer = add_cut_gem(prefix + "_outer", outer_mat, profile_pts, depth=depth,
                        table_scale=table_scale, loc=loc, bevel_width=0.010)
    objs.append(outer)
    inner_pts = [(x * 0.62, z * 0.62) for (x, z) in profile_pts]
    inner = add_cut_gem(prefix + "_core", core_mat, inner_pts, depth=depth * 0.78,
                        table_scale=0.45, loc=loc, bevel_width=0.0)
    objs.append(inner)
    pl = None
    if light_energy > 0:
        pl = A.point_light(prefix + "_light", loc, light_energy, light_col, 0.07)
        objs.append(pl)
    return objs, pl, light_energy


def make_velvet_material(name, base=(0.025, 0.003, 0.11), sheen_col=(0.36, 0.07, 0.74)):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*base, 1.0))
    A._set(bsdf, "Roughness", 0.82)
    A._set(bsdf, "Coat Weight", 0.05)
    A._set(bsdf, "Coat Roughness", 0.25)
    A._set(bsdf, "Sheen Weight", 0.26)
    A._set(bsdf, "Sheen Tint", (*sheen_col, 1.0))
    A._set(bsdf, "Emission Color", (0.12, 0.012, 0.34, 1.0))
    A._set(bsdf, "Emission Strength", 0.05)
    return m


def make_pearl_material(name="pearl"):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (0.99, 0.95, 0.94, 1.0))
    A._set(bsdf, "Roughness", 0.12)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.03)
    A._set(bsdf, "Thin Film Thickness", 380.0)
    A._set(bsdf, "Thin Film IOR", 1.38)
    A._set(bsdf, "Emission Color", (1.00, 0.94, 0.96, 1.0))
    A._set(bsdf, "Emission Strength", 0.22)
    return m


# ---------------------------------------------------------------------------
# Tier 1: LEARNER (Warm Hammered Bronze Crescent-Scroll + Lush Emerald Crystal)
# ---------------------------------------------------------------------------
def build_learner():
    objs = []
    bronze = A.metal_material("hammered_bronze", tint=(0.82, 0.42, 0.16), rough=0.25, aniso=0.22,
                              bump_strength=0.042, bump_scale=28.0, coat=0.16)
    bronze_dark = A.metal_material("aged_bronze", tint=(0.56, 0.26, 0.09), rough=0.32, aniso=0.28,
                                   bump_strength=0.038, bump_scale=32.0, coat=0.10)
    gold_star = A.metal_material("apprentice_gold", tint=(1.00, 0.78, 0.22), rough=0.15,
                                 emission=(1.00, 0.74, 0.18), estrength=0.72)
    # Lush deep emerald-green crystal (vivid jewel green, NOT pale mint!)
    emerald_glass = A.dispersive_glass_material(
        "lush_emerald", tint=(0.04, 0.86, 0.30), ior=1.68, dispersion=0.056,
        rough=0.012, rim_glow=(0.10, 0.98, 0.46), rim_strength=0.45, thin_film=440.0,
    )
    emerald_core = A.subsurface_crystal_material(
        "emerald_core", base_color=(0.01, 0.36, 0.10), sss_color=(0.08, 0.96, 0.36),
        emission_color=(0.04, 0.88, 0.32), estrength=1.15, ior=1.76, rough=0.05, transmission=0.30,
    )
    spark_glow = A.emissive_material("learner_spark", (1.00, 0.88, 0.32), strength=4.6,
                                     rim_color=(0.12, 0.98, 0.48), rim_strength=3.0)

    # Clean, humble sculpted hammered-bronze crescent horn opening upward
    objs.append(add_sculpted_crescent("learner_crescent", bronze, n_seg=48, r_mid=0.71,
                                      max_half_w=0.160, max_half_y=0.140,
                                      a_start_deg=32.0, a_end_deg=-212.0, z_shift=-0.04))

    # Subtle bronze crescent-scroll cheek ribs + crisp horn finial beads (cleanest tier silhouette!)
    for sx in (-1.0, 1.0):
        s_pts = []
        s_rads = []
        for k in range(18):
            u = k / 17.0
            a = math.radians(-84.0 + 98.0 * u)
            rr = 0.82 + 0.03 * math.sin(u * math.pi)
            s_pts.append((sx * rr * math.cos(a), 0.0, rr * math.sin(a) - 0.04))
            s_rads.append(0.032 * (1.0 - 0.35 * u))
        objs.append(A.add_tube_curve("scroll_spine_%d" % (sx > 0), bronze_dark, s_pts, radius=1.0,
                                     bevel_res=4, radii=s_rads))
        ha = math.radians(32.0)
        objs.append(A.add_sphere("horn_bead_%d" % (sx > 0), gold_star, 0.060,
                                 (sx * 0.71 * math.cos(ha), 0.0, 0.71 * math.sin(ha) - 0.04), segs=14))
    objs.append(add_sculpted_blade("bottom_fleur", bronze_dark, 0.0, -0.80, -math.pi / 2.0, 0.16, 0.11, thick=0.085))

    # Central Lush Emerald-Green Oval Faceted Crystal + Hammered Bronze Bezel & Prongs
    gem_loc = (0.0, 0.0, -0.04)
    prof = oval_profile(0.41, 0.47, segs=12)
    gem_objs, gem_light, gem_e = add_hero_gem_bundle(
        "learner_gem", emerald_glass, emerald_core, prof, depth=0.36,
        loc=gem_loc, light_col=(0.06, 0.94, 0.38), light_energy=22.0,
    )
    objs.extend(gem_objs)
    bez = A.add_torus("learner_bezel", bronze, 0.43, 0.046, gem_loc, (math.pi / 2.0, 0.0, 0.0), seg=56, rseg=14)
    bez.scale = (1.0, 1.0, 1.13)
    objs.append(bez)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            objs.append(A.add_sphere("prong_%d_%d" % (sx > 0, sz > 0), bronze_dark, 0.050,
                                     (sx * 0.31, 0.0, -0.04 + sz * 0.35), segs=12))

    # Humble rising 4-point golden apprentice spark-star above the emerald
    objs.append(add_faceted_star_3d("apprentice_star", gold_star, 0.0, 0.65, 0.28, 0.090, depth=0.16, points=4))
    objs.append(add_faceted_star_3d("apprentice_star_core", spark_glow, 0.0, 0.65, 0.13, 0.048, depth=0.18, points=4))
    return objs, {"gem_light": gem_light, "gem_energy": gem_e, "sparkle_col": (0.28, 1.00, 0.54),
                  "sparkle_locs": [(0.26, -0.18, 0.56), (-0.26, -0.18, 0.56)]}


# ---------------------------------------------------------------------------
# Tier 2: CABBIE (Crisp Polished Silver Winged Compass + Deep Sapphire Diamond)
# ---------------------------------------------------------------------------
def build_cabbie():
    objs = []
    silver = A.metal_material("polished_silver", tint=(0.90, 0.94, 1.00), rough=0.14, aniso=0.30,
                              bump_strength=0.015, coat=0.30)
    steel_dark = A.metal_material("brushed_steel", tint=(0.24, 0.30, 0.42), rough=0.25, aniso=0.32,
                                  bump_strength=0.020, coat=0.14)
    gold = A.metal_material("compass_gold", tint=(1.00, 0.72, 0.16), rough=0.16, aniso=0.24,
                            bump_strength=0.016, coat=0.24)
    # Radiant deep royal sapphire-blue faceted diamond gem!
    sapphire = A.dispersive_glass_material(
        "deep_sapphire", tint=(0.04, 0.40, 1.00), ior=1.76, dispersion=0.064,
        rough=0.011, rim_glow=(0.14, 0.68, 1.00), rim_strength=0.58, thin_film=440.0,
    )
    sapphire_core = A.subsurface_crystal_material(
        "sapphire_core", base_color=(0.01, 0.14, 0.70), sss_color=(0.08, 0.58, 1.00),
        emission_color=(0.06, 0.52, 1.00), estrength=1.65, ior=1.80, rough=0.04, transmission=0.34,
    )

    objs.append(A.add_torus("wheel_outer", silver, 0.56, 0.072, (0, 0, 0), (math.pi / 2.0, 0, 0), seg=64, rseg=16))
    objs.append(A.add_torus("wheel_inner", steel_dark, 0.44, 0.044, (0, 0, 0), (math.pi / 2.0, 0, 0), seg=56, rseg=12))
    objs.append(add_domed_plate("wheel_plate", steel_dark, oval_profile(0.45, 0.45, 32),
                                edge_half_y=0.04, center_half_y=0.085))
    for k in range(8):
        a = k * math.pi / 4.0 + math.pi / 8.0
        objs.append(A.add_sphere("wheel_stud_%d" % k, gold, 0.040,
                                 (0.56 * math.cos(a), 0.0, 0.56 * math.sin(a)), segs=12))

    # 4 Bold Faceted Gold Directional Compass Spikes (N, S, E, W)
    spike_specs = [
        (0.0, 0.52, math.pi / 2.0, 0.44, 0.22),
        (0.0, -0.52, -math.pi / 2.0, 0.42, 0.20),
        (0.52, 0.0, 0.0, 0.36, 0.18),
        (-0.52, 0.0, math.pi, 0.36, 0.18),
    ]
    for idx, (x0, z0, ang, length, w) in enumerate(spike_specs):
        objs.append(add_sculpted_blade("compass_spike_%d" % idx, gold, x0, z0, ang, length, w,
                                       thick=0.12, smooth=False))

    # Crisp Swept Polished-Silver 3-Feather Wings
    feather_specs = [
        (0.16, 22.0, 0.58, 0.20, 0.092, silver),
        (0.00, 8.0, 0.52, 0.18, 0.082, silver),
        (-0.14, -8.0, 0.43, 0.16, 0.074, steel_dark),
    ]
    for sx in (-1.0, 1.0):
        for t_idx, (zr, adeg, flen, fw, ft, fmat) in enumerate(feather_specs):
            ang = math.radians(adeg) if sx > 0 else math.pi - math.radians(adeg)
            objs.append(add_sculpted_blade("wing_%d_%d" % (sx > 0, t_idx), fmat,
                                           sx * 0.48, zr, ang, flen, fw, thick=ft, smooth=False))
        pts = [(sx * 0.50, 0.0, 0.24), (sx * 0.74, 0.0, 0.36), (sx * 0.96, 0.0, 0.42)]
        objs.append(A.add_tube_curve("wing_gold_%d" % (sx > 0), gold, pts, radius=0.028, bevel_res=4))

    # Radiant Deep Sapphire-Blue Faceted Diamond Lozenge Gem + Gold Bezel
    prof = lozenge_profile(0.37, 0.47)
    gem_objs, gem_light, gem_e = add_hero_gem_bundle(
        "cabbie_gem", sapphire, sapphire_core, prof, depth=0.38,
        loc=(0.0, 0.0, 0.0), light_col=(0.08, 0.58, 1.00), light_energy=28.0,
    )
    objs.extend(gem_objs)
    bez_pts = [(x * 1.08, 0.0, z * 1.08) for (x, z) in prof]
    objs.append(A.add_tube_curve("cabbie_bezel", gold, bez_pts, radius=0.036, bevel_res=4, cyclic=True))
    return objs, {"gem_light": gem_light, "gem_energy": gem_e, "sparkle_col": (0.28, 0.78, 1.00),
                  "sparkle_locs": [(0.0, -0.22, 0.44), (0.0, -0.22, -0.44)]}


# ---------------------------------------------------------------------------
# Tier 3: BLACK CAB (Sleek Blackened Onyx-Obsidian & Gold Shield + Amethyst)
# ---------------------------------------------------------------------------
def build_black_cab():
    objs = []
    # Deep glossy blackened onyx-obsidian with crisp specular coat
    onyx = A.metal_material("blackened_onyx", tint=(0.026, 0.022, 0.048), rough=0.14, aniso=0.18,
                            bump_strength=0.014, coat=0.78)
    gold = A.metal_material("cab_gold", tint=(1.00, 0.72, 0.16), rough=0.17, aniso=0.24,
                            bump_strength=0.016, coat=0.25)
    gold_dark = A.metal_material("cab_gold_deep", tint=(0.76, 0.48, 0.10), rough=0.24, coat=0.16)
    beacon_glow = A.emissive_material("cab_beacon", (1.00, 0.62, 0.06), strength=3.0,
                                      rim_color=(1.00, 0.86, 0.24), rim_strength=3.6)
    # Intense blazing royal amethyst emerald-cut gemstone!
    amethyst = A.dispersive_glass_material(
        "royal_amethyst", tint=(0.64, 0.08, 1.00), ior=1.74, dispersion=0.068,
        rough=0.011, rim_glow=(0.94, 0.24, 1.00), rim_strength=0.72, thin_film=480.0,
    )
    amethyst_core = A.subsurface_crystal_material(
        "amethyst_core", base_color=(0.32, 0.02, 0.78), sss_color=(0.88, 0.20, 1.00),
        emission_color=(0.84, 0.16, 1.00), estrength=2.45, ior=1.80, rough=0.04, transmission=0.35,
    )

    # Cleaner, bolder, razor-sharp Gothic heater-shield silhouette at 60x60!
    def shield_pts(scale=1.0):
        pts = [
            (0.0, 0.56), (0.42, 0.52), (0.72, 0.40), (0.72, 0.12),
            (0.66, -0.18), (0.52, -0.48), (0.28, -0.74), (0.0, -0.92),
            (-0.28, -0.74), (-0.52, -0.48), (-0.66, -0.18), (-0.72, 0.12),
            (-0.72, 0.40), (-0.42, 0.52),
        ]
        return [(x * scale, z * scale - 0.04) for (x, z) in pts]

    objs.append(add_domed_plate("shield_body", onyx, shield_pts(0.95),
                                edge_half_y=0.052, center_half_y=0.088))
    rim_pts = [(x, 0.0, z) for (x, z) in shield_pts(1.01)]
    objs.append(A.add_tube_curve("shield_gold_rim", gold, rim_pts, radius=0.072, bevel_res=5, cyclic=True))
    # Crisp bottom spear gold filigree + gold corner shield bosses
    for ysign in (-1.0, 1.0):
        yf = ysign * 0.095
        objs.append(A.add_tube_curve("filigree_bot_%d" % (ysign > 0), gold,
                                     [(0.0, yf, -0.54), (0.0, yf, -0.88)], radius=0.028, bevel_res=3))
        for sx in (-1.0, 1.0):
            rib = [(sx * 0.46, yf, 0.26), (sx * 0.56, yf, 0.04), (sx * 0.46, yf, -0.36)]
            objs.append(A.add_tube_curve("filigree_%d_%d" % (ysign > 0, sx > 0), gold_dark, rib,
                                         radius=0.022, bevel_res=3))
    for sx in (-1.0, 1.0):
        objs.append(A.add_sphere("shoulder_stud_%d" % (sx > 0), gold, 0.062, (sx * 0.70, 0.0, 0.34), segs=12))

    # Sleek, cohesive low-profile cab-lantern crest integrated cleanly into top of shield!
    hood_pts = [(-0.38, 0.50), (0.38, 0.50), (0.31, 0.74), (0.16, 0.81), (-0.16, 0.81), (-0.31, 0.74)]
    objs.append(add_domed_plate("lantern_hood", onyx, hood_pts, edge_half_y=0.052, center_half_y=0.105))
    objs.append(A.add_tube_curve("lantern_eave_bot", gold, [(-0.44, 0.0, 0.49), (0.44, 0.0, 0.49)],
                                 radius=0.042, bevel_res=4))
    objs.append(A.add_tube_curve("lantern_eave_top", gold,
                                 [(-0.34, 0.0, 0.74), (-0.16, 0.0, 0.83), (0.16, 0.0, 0.83), (0.34, 0.0, 0.74)],
                                 radius=0.036, bevel_res=4))
    objs.append(A.add_sphere("lantern_finial", gold, 0.056, (0.0, 0.0, 0.88), segs=14))
    beacon_pts = [(-0.22, 0.54), (0.22, 0.54), (0.19, 0.69), (-0.19, 0.69)]
    objs.append(add_domed_plate("cab_beacon_bar", beacon_glow, beacon_pts, edge_half_y=0.095, center_half_y=0.130))

    # Intense Glowing Royal Amethyst Emerald-Cut Center Gemstone (larger for crisp 60px punch!)
    gem_loc = (0.0, 0.0, -0.07)
    prof = emerald_cut_profile(0.39, 0.47, chamfer=0.28)
    gem_objs, gem_light, gem_e = add_hero_gem_bundle(
        "black_cab_gem", amethyst, amethyst_core, prof, depth=0.40,
        loc=gem_loc, light_col=(0.86, 0.18, 1.00), light_energy=42.0, table_scale=0.56,
    )
    objs.extend(gem_objs)
    bez_pts = [(x * 1.09, 0.0, z * 1.09 - 0.07) for (x, z) in prof]
    objs.append(A.add_tube_curve("black_cab_bezel", gold, bez_pts, radius=0.040, bevel_res=4, cyclic=True))
    return objs, {"gem_light": gem_light, "gem_energy": gem_e, "sparkle_col": (0.94, 0.36, 1.00),
                  "sparkle_locs": [(0.26, -0.22, 0.24), (-0.26, -0.22, -0.34)]}


# ---------------------------------------------------------------------------
# Tier 4: CHAUFFEUR (Opulent Rose-Gold & Platinum Laurel Wings + Imperial Ruby)
# ---------------------------------------------------------------------------
def build_chauffeur():
    objs = []
    platinum = A.metal_material("mirror_platinum", tint=(0.95, 0.96, 1.00), rough=0.13, aniso=0.24,
                                bump_strength=0.015, coat=0.34)
    rose_gold = A.metal_material("rich_rose_gold", tint=(1.00, 0.48, 0.36), rough=0.15, aniso=0.26,
                                 bump_strength=0.016, coat=0.28)
    pearl = make_pearl_material("chauffeur_pearl")
    # Blazing imperial crimson-ruby marquise gem (deep pigeon-blood ruby fire!)
    ruby = A.dispersive_glass_material(
        "imperial_ruby", tint=(0.98, 0.03, 0.20), ior=1.78, dispersion=0.062,
        rough=0.011, rim_glow=(1.00, 0.18, 0.36), rim_strength=0.58, thin_film=440.0,
    )
    ruby_core = A.subsurface_crystal_material(
        "ruby_core", base_color=(0.56, 0.01, 0.08), sss_color=(1.00, 0.08, 0.22),
        emission_color=(1.00, 0.08, 0.22), estrength=1.55, ior=1.80, rough=0.04, transmission=0.32,
    )

    # Opulent Swept Mirror-Platinum 4-Tier Wing Plumes cradling the rose-gold laurel wreath
    for sx in (-1.0, 1.0):
        wing_specs = [
            (0.32, 42.0, 0.54, 0.16, 0.078),
            (0.12, 26.0, 0.56, 0.165, 0.080),
            (-0.08, 10.0, 0.50, 0.155, 0.074),
            (-0.26, -6.0, 0.42, 0.14, 0.068),
        ]
        for idx, (zr, adeg, flen, fw, ft) in enumerate(wing_specs):
            ang = math.radians(adeg) if sx > 0 else math.pi - math.radians(adeg)
            objs.append(add_sculpted_blade("plat_plume_%d_%d" % (sx > 0, idx), platinum,
                                           sx * 0.50, zr, ang, flen, fw, thick=ft, smooth=False))

    # Lush Rose-Gold & Platinum Ornate Laurel Wreath (7 paired 3D leaves per side!)
    for sx in (-1.0, 1.0):
        stem = []
        for k in range(18):
            u = k / 17.0
            a = math.radians(-82.0 + 148.0 * u)
            stem.append((sx * 0.60 * math.cos(a), 0.0, 0.68 * math.sin(a) + 0.04))
        objs.append(A.add_tube_curve("laurel_stem_%d" % (sx > 0), rose_gold, stem, radius=0.034, bevel_res=4))

        for k in range(7):
            u = (k + 0.28) / 7.0
            a = math.radians(-70.0 + 136.0 * u)
            cx = sx * 0.60 * math.cos(a)
            cz = 0.68 * math.sin(a) + 0.04
            tang = math.atan2(0.68 * math.cos(a), -sx * 0.60 * math.sin(a))
            objs.append(add_sculpted_blade("leaf_rg_%d_%d" % (sx > 0, k), rose_gold,
                                           cx, cz, tang - sx * 0.34, 0.29, 0.150, thick=0.084, smooth=True))
            objs.append(add_sculpted_blade("leaf_pl_%d_%d" % (sx > 0, k), platinum,
                                           cx, cz, tang + sx * 0.26, 0.23, 0.112, thick=0.070, smooth=True))

        tail = [(0.0, 0.0, -0.66), (sx * 0.20, 0.0, -0.78), (sx * 0.38, 0.0, -0.89)]
        objs.append(A.add_tube_curve("ribbon_tail_%d" % (sx > 0), rose_gold, tail,
                                     radius=1.0, bevel_res=4, radii=[0.054, 0.044, 0.030]))
    objs.append(A.add_sphere("ribbon_knot", rose_gold, 0.098, (0.0, 0.0, -0.68), segs=16))
    objs.append(add_faceted_star_3d("top_diamond", platinum, 0.0, 0.84, 0.18, 0.075, depth=0.14, points=4))

    # Blazing Imperial Crimson-Ruby Marquise Gemstone in Platinum Bezel
    gem_loc = (0.0, 0.0, 0.04)
    prof = marquise_profile(0.36, 0.56, segs=16)
    gem_objs, gem_light, gem_e = add_hero_gem_bundle(
        "chauffeur_gem", ruby, ruby_core, prof, depth=0.38,
        loc=gem_loc, light_col=(1.00, 0.10, 0.26), light_energy=26.0,
    )
    objs.extend(gem_objs)
    bez_pts = [(x * 1.09, 0.0, z * 1.08 + 0.04) for (x, z) in prof]
    objs.append(A.add_tube_curve("chauffeur_bezel", platinum, bez_pts, radius=0.038, bevel_res=4, cyclic=True))

    # Double Lustrous Akoya Pearl Accents set in rose-gold collars
    for sx in (-1.0, 1.0):
        for tag, px, pz, pr in (("hi", sx * 0.42, 0.44, 0.096), ("lo", sx * 0.42, -0.34, 0.088)):
            objs.append(A.add_sphere("pearl_%s_%d" % (tag, sx > 0), pearl, pr, (px, 0.0, pz), segs=18))
            objs.append(A.add_torus("pcol_%s_%d" % (tag, sx > 0), rose_gold, pr * 0.92, 0.022,
                                    (px, 0.0, pz), (math.pi / 2.0, 0.0, 0.0), seg=28, rseg=10))
    return objs, {"gem_light": gem_light, "gem_energy": gem_e, "sparkle_col": (1.00, 0.42, 0.52),
                  "sparkle_locs": [(0.0, -0.22, 0.56), (0.0, -0.22, -0.48)]}


# ---------------------------------------------------------------------------
# Tier 5: KNOWLEDGE (Burnished Gold Star-Astrolabe + Prismatic Diamond + Orbiting Rune!)
# ---------------------------------------------------------------------------
def build_knowledge():
    objs = []
    gold = A.metal_material("astrolabe_gold", tint=(1.00, 0.72, 0.16), rough=0.16, aniso=0.25,
                            bump_strength=0.016, coat=0.28)
    gold_deep = A.metal_material("astrolabe_gold_deep", tint=(0.76, 0.46, 0.10), rough=0.24, coat=0.16)
    # Prismatic diamond crystal with blazing spectral RGB dispersion fire!
    diamond_glass = A.dispersive_glass_material(
        "prismatic_diamond", tint=(0.84, 0.96, 1.00), ior=1.92, dispersion=0.095,
        rough=0.008, rim_glow=(0.68, 0.94, 1.00), rim_strength=0.72, thin_film=580.0,
    )
    diamond_core = A.subsurface_crystal_material(
        "diamond_core", base_color=(0.30, 0.78, 1.00), sss_color=(0.70, 0.98, 1.00),
        emission_color=(0.45, 0.96, 1.00), estrength=1.60, ior=1.88, rough=0.03, transmission=0.40,
    )
    opal_violet_ring = A.emissive_material(
        "opal_violet_ring", color=(0.78, 0.22, 1.00), strength=3.8,
        rim_color=(0.14, 0.98, 0.94), rim_strength=4.4,
    )
    orbit_rune_mat = A.emissive_material(
        "orbit_rune_gold", color=(1.00, 0.88, 0.30), strength=7.5,
        rim_color=(1.00, 0.62, 0.10), rim_strength=4.5,
    )

    # 8-Point Celestial Golden Compass-Star backing
    objs.append(add_faceted_star_3d("star_cardinal", gold, 0.0, 0.0, 0.92, 0.22, depth=0.15, points=4, phase=math.pi / 2.0))
    objs.append(add_faceted_star_3d("star_diagonal", gold_deep, 0.0, 0.0, 0.74, 0.20, depth=0.12, points=4, phase=math.pi / 4.0))

    # Outer golden astrolabe meridian ring + 8 studs
    objs.append(A.add_torus("astro_outer_ring", gold, 0.68, 0.046, (0, 0, 0), (math.pi / 2.0, 0, 0), seg=72, rseg=14))
    for k in range(8):
        a = k * math.pi / 4.0
        objs.append(A.add_sphere("astro_stud_%d" % k, gold_deep, 0.044,
                                 (0.68 * math.cos(a), 0.0, 0.68 * math.sin(a)), segs=12))

    # Interlocking X-crossed 3D orbital astrolabe rings (180-deg Z-invariant!)
    ring_normals = ((0.55, 0.62, 0.56), (0.55, 0.62, -0.56))
    for idx, norm in enumerate(ring_normals):
        r_ring = 0.80 if idx == 0 else 0.76
        objs.append(add_torus_by_normal("astro_orbit_%d" % idx, gold if idx == 0 else gold_deep,
                                        r_ring, 0.032, norm, seg=72, rseg=12))

    objs.append(A.add_torus("astro_halo_inner", opal_violet_ring, 0.43, 0.026, (0, 0, 0),
                            (math.pi / 2.0, 0, 0), seg=56, rseg=10))

    # Prismatic 8-Point Star-Cut Diamond Crystal
    prof = star_profile(0.42, 0.30, points=8, phase=0.0)
    gem_objs, gem_light, gem_e = add_hero_gem_bundle(
        "knowledge_gem", diamond_glass, diamond_core, prof, depth=0.40,
        loc=(0.0, 0.0, 0.0), light_col=(0.56, 0.96, 1.00), light_energy=28.0, table_scale=0.50,
    )
    objs.extend(gem_objs)

    # WORLD-SPACE ORBITING GLOWING GOLDEN ARCANE RUNE (orbits full 360 deg over 10 frames -> ZERO SEAM!)
    # Not parented to `root` so its 360-deg elliptical world orbit returns identically at frame 10 = frame 0!
    orb_rune_piv = A.link(bpy.data.objects.new("orbit_rune_pivot", None))
    rune_mesh = A.add_rune_mesh("orbiting_gold_rune", orbit_rune_mat, glyph_idx=13,
                                center=(0, 0, 0), size=0.125, rot_z=0.0, stroke_r=0.024)
    rune_mesh.rotation_euler = (math.pi / 2.0, 0.0, 0.0)
    rune_mesh.parent = orb_rune_piv
    rune_halo = A.add_torus("orbit_rune_halo", orbit_rune_mat, 0.145, 0.013, (0, 0, 0),
                            (math.pi / 2.0, 0, 0), seg=32, rseg=8)
    rune_halo.parent = orb_rune_piv
    rune_light = A.point_light("orbit_rune_light", (0, 0, 0), 14.0, (1.00, 0.84, 0.25), 0.04)
    rune_light.parent = orb_rune_piv

    return objs, {
        "gem_light": gem_light,
        "gem_energy": gem_e,
        "orbit_rune": orb_rune_piv,
        "sparkle_col": (0.72, 0.98, 1.00),
        "sparkle_locs": [(0.34, -0.22, 0.34), (-0.34, -0.22, -0.34)],
    }


# ---------------------------------------------------------------------------
# Tier 6: FOUNDER (Grand Mirror-Gold Crowned Sunburst + Deep Relief Filigree + Citrine)
# ---------------------------------------------------------------------------
def add_sculpted_coronet(name, mat, base_z=0.38, half_w=0.54, h_side=0.38, h_mid=0.50,
                         h_val=0.22, thick=0.18):
    """Unified, continuous 3D sculpted 3-point royal crown (zero detached pegs, zero flat faces)."""
    bm = bmesh.new()
    cols = 28
    rows = 6
    front_grid = []
    back_grid = []
    for i in range(cols + 1):
        u = -1.0 + 2.0 * (i / float(cols))
        c_peak = math.exp(-((u / 0.28) ** 2))
        s_peak = math.exp(-(((abs(u) - 0.96) / 0.26) ** 2))
        h = h_val + (h_mid - h_val) * c_peak + (h_side - h_val) * s_peak
        x_base = u * half_w * 0.88
        x_top = u * half_w * 1.08
        f_col = []
        b_col = []
        for j in range(rows + 1):
            v = j / float(rows)
            x = x_base + (x_top - x_base) * (v ** 1.15)
            z = base_z + h * v
            dome = math.sin(v * math.pi * 0.82 + 0.18)
            hy = thick * 0.5 * (0.34 + 0.66 * dome) * (0.85 + 0.15 * max(c_peak, s_peak))
            f_col.append(bm.verts.new((x, -hy, z)))
            b_col.append(bm.verts.new((x, hy, z)))
        front_grid.append(f_col)
        back_grid.append(b_col)

    for i in range(cols):
        for j in range(rows):
            bm.faces.new((front_grid[i][j], front_grid[i + 1][j],
                          front_grid[i + 1][j + 1], front_grid[i][j + 1]))
            bm.faces.new((back_grid[i + 1][j], back_grid[i][j],
                          back_grid[i][j + 1], back_grid[i + 1][j + 1]))
        bm.faces.new((front_grid[i][rows], front_grid[i + 1][rows],
                      back_grid[i + 1][rows], back_grid[i][rows]))
        bm.faces.new((back_grid[i][0], back_grid[i + 1][0],
                      front_grid[i + 1][0], front_grid[i][0]))
    for j in range(rows):
        bm.faces.new((back_grid[0][j], front_grid[0][j], front_grid[0][j + 1], back_grid[0][j + 1]))
        bm.faces.new((front_grid[cols][j], back_grid[cols][j], back_grid[cols][j + 1], front_grid[cols][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=True)


def build_founder():
    objs = []
    gold = A.metal_material("mirror_gold", tint=(1.00, 0.76, 0.18), rough=0.14, aniso=0.22,
                            bump_strength=0.015, coat=0.34)
    gold_deep = A.metal_material("royal_gold_deep", tint=(0.76, 0.46, 0.08), rough=0.22, coat=0.20)
    # Ultra-deep royal midnight-violet velvet bed so raised gold filigree pops dramatically!
    velvet = make_velvet_material("founder_velvet", base=(0.022, 0.002, 0.10), sheen_col=(0.32, 0.06, 0.72))
    pearl = make_pearl_material("founder_pearl")
    citrine = A.dispersive_glass_material(
        "sun_citrine", tint=(1.00, 0.82, 0.12), ior=1.78, dispersion=0.078,
        rough=0.009, rim_glow=(1.00, 0.90, 0.32), rim_strength=0.80, thin_film=480.0,
    )
    citrine_core = A.subsurface_crystal_material(
        "citrine_core", base_color=(1.00, 0.70, 0.08), sss_color=(1.00, 0.94, 0.42),
        emission_color=(1.00, 0.86, 0.28), estrength=3.4, ior=1.84, rough=0.03, transmission=0.35,
    )
    violet_gem = A.subsurface_crystal_material(
        "founder_violet_gem", base_color=(0.46, 0.04, 1.00), sss_color=(0.90, 0.24, 1.00),
        emission_color=(0.82, 0.18, 1.00), estrength=2.4, ior=1.76, rough=0.03, transmission=0.45,
    )

    med_z = -0.17
    objs.append(add_domed_plate("founder_velvet_disc", velvet, oval_profile(0.58, 0.58, 48),
                                edge_half_y=0.042, center_half_y=0.075, loc=(0.0, 0.0, med_z)))

    # Grand concentric mirror-gold outer bezel + deeply sculpted mid filigree ring
    objs.append(A.add_torus("founder_rim_outer", gold, 0.61, 0.070, (0, 0, med_z), (math.pi / 2.0, 0, 0), seg=72, rseg=16))
    objs.append(A.add_torus("founder_rim_mid", gold_deep, 0.53, 0.034, (0, 0, med_z), (math.pi / 2.0, 0, 0), seg=64, rseg=12))

    # Deep-relief radial cathedral gold spokes + bold 12-ray sunburst + alternating violet inlays!
    for k in range(12):
        a = math.radians(-90.0 + k * 30.0)
        ca, sa = math.cos(a), math.sin(a)
        is_major = (k % 2 == 0)
        # Bold high-relief radial gold filigree rays spanning the velvet ring (front & back!)
        objs.append(add_sculpted_blade("inner_rib_%d" % k, gold if is_major else gold_deep,
                                       0.38 * ca, med_z + 0.38 * sa, a, 0.23,
                                       0.090 if is_major else 0.062,
                                       thick=0.22 if is_major else 0.18, smooth=False))
        # Mid-channel jewel stud or gold bead breaking up every sector of the violet ring
        objs.append(A.add_sphere("field_jewel_%d" % k, violet_gem if not is_major else gold,
                                 0.044 if not is_major else 0.038,
                                 (0.51 * ca, 0.0, med_z + 0.51 * sa), segs=12))
        if sa < 0.72:
            ray_len = 0.37 if is_major else 0.27
            ray_w = 0.185 if is_major else 0.145
            objs.append(add_sculpted_blade("sunray_%d" % k, gold if is_major else gold_deep,
                                           0.57 * ca, med_z + 0.57 * sa, a, ray_len, ray_w,
                                           thick=0.135 if is_major else 0.110, smooth=False))
            if not is_major:
                objs.append(A.add_sphere("rim_violet_%d" % k, violet_gem, 0.066,
                                         (0.60 * ca, 0.0, med_z + 0.60 * sa), segs=14))
            else:
                objs.append(A.add_sphere("rim_bead_%d" % k, gold, 0.056,
                                         (0.61 * ca, 0.0, med_z + 0.61 * sa), segs=12))

    # Grand Unified 3-Point Royal Coronet crowning the sunburst medallion!
    cb_z = 0.38
    objs.append(add_sculpted_coronet("royal_coronet", gold, base_z=cb_z,
                                     half_w=0.54, h_side=0.39, h_mid=0.51, h_val=0.23, thick=0.19))
    objs.append(A.add_tube_curve("coronet_band_lo", gold,
                                 [(-0.52, 0.0, cb_z + 0.01), (-0.26, 0.0, cb_z - 0.02),
                                  (0.0, 0.0, cb_z - 0.03), (0.26, 0.0, cb_z - 0.02), (0.52, 0.0, cb_z + 0.01)],
                                 radius=0.068, bevel_res=5))
    objs.append(A.add_tube_curve("coronet_band_hi", gold_deep,
                                 [(-0.50, 0.0, cb_z + 0.13), (0.0, 0.0, cb_z + 0.11), (0.50, 0.0, cb_z + 0.13)],
                                 radius=0.038, bevel_res=4))
    for ysign in (-1.0, 1.0):
        for x_g, sz_g in ((-0.28, 0.052), (0.0, 0.064), (0.28, 0.052)):
            objs.append(A.add_sphere("coronet_gem_%d_%d" % (ysign > 0, int(x_g * 10)), violet_gem, sz_g,
                                     (x_g, ysign * 0.078, cb_z + 0.06), segs=12))
    objs.append(A.add_sphere("coronet_pearl_L", pearl, 0.080, (-0.56, 0.0, cb_z + 0.41), segs=16))
    objs.append(A.add_sphere("coronet_pearl_R", pearl, 0.080, (0.56, 0.0, cb_z + 0.41), segs=16))
    objs.append(A.add_sphere("coronet_orb_C", violet_gem, 0.090, (0.0, 0.0, cb_z + 0.55), segs=16))

    # Blazing 12-Faceted Imperial Sun-Gold Citrine Core + Glowing Royal Violet Collar
    objs.append(A.add_torus("founder_violet_halo", violet_gem, 0.46, 0.044, (0, 0, med_z),
                            (math.pi / 2.0, 0, 0), seg=56, rseg=14))
    objs.append(A.add_torus("founder_gold_bezel", gold, 0.42, 0.034, (0, 0, med_z),
                            (math.pi / 2.0, 0, 0), seg=56, rseg=12))
    prof = star_profile(0.43, 0.37, points=12, phase=0.0)
    gem_objs, gem_light, gem_e = add_hero_gem_bundle(
        "founder_citrine", citrine, citrine_core, prof, depth=0.48,
        loc=(0.0, 0.0, med_z), light_col=(1.00, 0.88, 0.28), light_energy=54.0, table_scale=0.45,
    )
    objs.extend(gem_objs)
    return objs, {"gem_light": gem_light, "gem_energy": gem_e, "sparkle_col": (1.00, 0.90, 0.38),
                  "sparkle_locs": [(0.30, -0.24, 0.14), (-0.30, -0.24, -0.46)]}


BUILDERS = {
    "learner": build_learner,
    "cabbie": build_cabbie,
    "black_cab": build_black_cab,
    "chauffeur": build_chauffeur,
    "knowledge": build_knowledge,
    "founder": build_founder,
}


def render_emblem(out_dir, eid, frames, res, samples):
    # CRITICAL: transparent_glass=False keeps solid gemstones deep, rich, and saturated!
    sc, dev = A.reset_scene(
        res_x=res,
        res_y=res,
        samples=samples,
        transparent_glass=False,
        max_bounces=12,
        volume_bounces=2,
        exposure=-0.05,
    )
    A.arcane_world("blend", strength=1.18)
    A.arcane_studio_lights(scale=0.95, teal_accent=True)
    # Warm ivory front-upper softbox so metals reflect gleaming warm studio light
    A.area_light("warm_front_box", (-0.6, -5.0, 2.2), (0, 0, 0), 500.0, (1.00, 0.93, 0.80), 4.2)
    # Travelling hard specular glint sweep light + cool diamond counter-glint
    sweep_glint = A.point_light("sweep_glint", (-1.8, -3.5, 2.1), 240.0, (1.00, 0.96, 0.84), 0.015)
    A.point_light("jewel_catch_R", (2.1, -3.4, 1.5), 110.0, (0.72, 0.92, 1.00), 0.02)

    objs, anim = BUILDERS[eid]()
    root = A.link(bpy.data.objects.new("emblem_" + eid, None))
    A.parent_all(root, objs)

    # Subtle twinkling jewel sparkle star-glints (pulsed cleanly across the 10-frame cycle!)
    sparkle_mat = A.emissive_material("glint_sparkle", anim["sparkle_col"], strength=6.0)
    sparkle_objs = []
    for idx, sloc in enumerate(anim.get("sparkle_locs", [])):
        so = add_faceted_star_3d("glint_star_%d" % idx, sparkle_mat, 0.0, 0.0, 0.070, 0.018, depth=0.05, points=4)
        so.location = sloc
        so.parent = root
        sparkle_objs.append((so, idx * math.pi))

    # Elevated telephoto hero view: crisp 3D relief with consistent ~82% frame fill
    A.setup_camera(loc=(0.0, -6.3, 1.12), target=(0.0, 0.0, 0.0), lens=91.0)

    emblem_dir = os.path.join(out_dir, eid)
    os.makedirs(emblem_dir, exist_ok=True)
    for f in frames:
        ft0 = time.time()
        t = f / float(FRAMES)
        phase = 2.0 * math.pi * t
        # 180-degree eased slow turn (lingers face-on, turns smoothly past edge, zero seam!)
        ang = 180.0 * (t - 0.75 * math.sin(phase) / (2.0 * math.pi))
        root.rotation_euler = (0.0, 0.0, math.radians(ang))

        # Travelling specular glint sweep across all 10 frames (100% periodic f09 -> f00!)
        sweep_glint.location = (
            2.6 * math.cos(phase - 2.35),
            -3.4 + 0.55 * math.sin(phase),
            1.75 + 1.05 * math.sin(phase - 0.6),
        )
        # Subtle internal jewel sparkle pulse
        if anim.get("gem_light") is not None:
            anim["gem_light"].data.energy = anim["gem_energy"] * (1.0 + 0.16 * math.sin(phase))
        for so, sp_ph in sparkle_objs:
            s_val = 0.52 + 0.58 * (0.5 + 0.5 * math.sin(phase + sp_ph))
            so.scale = (s_val, s_val, s_val)
            so.rotation_euler = (0.0, 0.35 * math.sin(phase + sp_ph), 0.0)

        # Tier 5 `knowledge`: glowing golden arcane rune orbiting seamlessly 360 deg around crystal!
        orb = anim.get("orbit_rune")
        if orb is not None:
            oa = phase - math.radians(42.0)
            orb.location = (
                0.82 * math.cos(oa),
                -0.32 * math.sin(oa) - 0.18,
                0.56 * math.sin(oa),
            )
            orb.rotation_euler = (0.0, 0.0, 0.18 * math.sin(oa))

        out_path = os.path.join(emblem_dir, "f%02d.png" % f)
        A.render_to(out_path)
        print("emblem %-10s frame %02d/%02d (%s, %dx%d, %dsmp) in %.2fs"
              % (eid, f, FRAMES, dev, res, res, samples, time.time() - ft0), flush=True)


def main():
    out_dir, res, samples, jobs = parse_args()
    os.makedirs(out_dir, exist_ok=True)
    t0 = time.time()
    total_frames = sum(len(flist) for _, flist in jobs)
    with A.GPUSlot(2):
        for eid, flist in jobs:
            render_emblem(out_dir, eid, flist, res, samples)
    print("title_emblems complete: %d frame(s) across %d emblem(s) in %.2fs -> %s"
          % (total_frames, len(jobs), time.time() - t0, out_dir), flush=True)


if __name__ == "__main__":
    main()
