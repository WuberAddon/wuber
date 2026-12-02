"""Wuber Arcane FX Pack - Item 7: Title Emblems (BLEND, 6 emblems x 10 frames = 60 frames).

Six distinctive, double-sided jewelled 3D heraldic title emblems rendered in Cycles GPU,
each engineered with a unique silhouette, metal, gemstone cut, and motif that reads
unmistakably even at 60x60 game-cell resolution:

  1. learner   : Burnished copper/bronze crescent-scroll, peridot-jade gem, rising spark-star
  2. cabbie    : Brushed silver winged compass-wheel, gold N/S/E/W spikes, sapphire-teal lozenge
  3. black_cab : Blackened obsidian-gunmetal & gold heater-shield lantern, amethyst emerald-cut
  4. chauffeur : Polished platinum & rose-gold laurel wings, imperial ruby marquise, double pearls
  5. knowledge : Burnished gold interlocking astrolabe & 8-point star, prismatic opal-teal crystal
  6. founder   : Royal mirror-gold & velvet-violet crowned sunburst, 3-point coronet, sun-citrine

All six emblems are symmetric under 180-degree rotation around Z, so the 10-frame eased
half-turn (`ang = 180 * (t - 0.75 * sin(2*pi*t)/(2*pi))`) loops seamlessly with frame 0
facing dead-on front.

Usage:
    blender --background --factory-startup --python tools/fx/title_emblems_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]

    SPEC examples:
      all:0            -> frame 0 of all 6 emblems
      learner:0        -> frame 0 of learner only
      founder:0,4,5    -> frames 0, 4, 5 of founder
      0                -> frame 0 of all 6 emblems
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
    res = int(pos[1]) if len(pos) > 1 else 280
    samples = int(pos[2]) if len(pos) > 2 else 96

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
def add_xz_extrude(name, mat, loops, depth=0.12, bevel=0.028, y_off=0.0):
    """Bevelled 3D relief in the XZ plane, symmetric around Y = y_off."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    cu.extrude = depth * 0.5
    cu.bevel_depth = bevel
    cu.bevel_resolution = 5
    for loop in loops:
        sp = cu.splines.new("POLY")
        sp.points.add(len(loop) - 1)
        for idx, (x, z) in enumerate(loop):
            sp.points[idx].co = (x, z, 0.0, 1.0)
        sp.use_cyclic_u = True
    o = A.link(bpy.data.objects.new(name, cu))
    o.rotation_euler = (math.pi / 2.0, 0.0, 0.0)
    o.location = (0.0, y_off, 0.0)
    if mat is not None:
        o.data.materials.append(mat)
    return o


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


def add_sculpted_crescent(name, mat, n_seg=44, r_mid=0.73, max_half_w=0.16, max_half_y=0.13,
                          a_start_deg=34.0, a_end_deg=-214.0, z_shift=-0.04):
    """True 3D plump horned crescent with diamond-domed cross-section (zero flat mirror faces!)."""
    bm = bmesh.new()
    a0 = math.radians(a_start_deg)
    a1 = math.radians(a_end_deg)
    rings = []
    # Cross-section profile: 8-point rounded diamond so light wraps cleanly around the horn
    cs_angles = [2.0 * math.pi * j / 8.0 for j in range(8)]
    v_start = None
    v_end = None
    for i in range(n_seg + 1):
        u = i / float(n_seg)
        a = a0 + (a1 - a0) * u
        ca, sa = math.cos(a), math.sin(a)
        env = math.sin(u * math.pi) ** 0.72
        keel = 0.06 * (max(0.0, -sa) ** 2.4)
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


def add_cut_gem(name, mat, profile_pts, depth=0.22, table_scale=0.56, table_y=0.82,
                girdle_y=0.14, loc=(0, 0, 0), bevel_width=0.009):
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
    """Crisp double-sided 3D faceted star (radiating from front/back peaks to star tips)."""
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
    """Plump 3D ridged feather / laurel leaf / crown spire blade (catches rich highlights!)."""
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
    """Build a 3D torus whose axis points along `normal`."""
    n = Vector(normal).normalized()
    rot = n.to_track_quat("Z", "Y").to_euler()
    return A.add_torus(name, mat, major, minor, loc=loc, rot=rot, seg=seg, rseg=rseg)


def add_hero_gem_bundle(prefix, outer_mat, core_mat, profile_pts, depth, loc,
                        light_col, light_energy=18.0, table_scale=0.56):
    """Main dispersive faceted gemstone + glowing inner heart crystal + internal jewel light."""
    objs = []
    outer = add_cut_gem(prefix + "_outer", outer_mat, profile_pts, depth=depth,
                        table_scale=table_scale, loc=loc, bevel_width=0.009)
    objs.append(outer)
    inner_pts = [(x * 0.62, z * 0.62) for (x, z) in profile_pts]
    inner = add_cut_gem(prefix + "_core", core_mat, inner_pts, depth=depth * 0.76,
                        table_scale=0.46, loc=loc, bevel_width=0.0)
    objs.append(inner)
    if light_energy > 0:
        pl = A.point_light(prefix + "_light", loc, light_energy, light_col, 0.07)
        objs.append(pl)
    return objs


def make_velvet_material(name, base=(0.032, 0.004, 0.13), sheen_col=(0.36, 0.08, 0.72)):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (*base, 1.0))
    A._set(bsdf, "Roughness", 0.78)
    A._set(bsdf, "Coat Weight", 0.06)
    A._set(bsdf, "Coat Roughness", 0.25)
    A._set(bsdf, "Sheen Weight", 0.32)
    A._set(bsdf, "Sheen Tint", (*sheen_col, 1.0))
    A._set(bsdf, "Emission Color", (0.14, 0.015, 0.36, 1.0))
    A._set(bsdf, "Emission Strength", 0.05)
    return m


def make_pearl_material(name="pearl"):
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    A._set(bsdf, "Base Color", (0.99, 0.95, 0.94, 1.0))
    A._set(bsdf, "Roughness", 0.14)
    A._set(bsdf, "Coat Weight", 1.0)
    A._set(bsdf, "Coat Roughness", 0.04)
    A._set(bsdf, "Thin Film Thickness", 360.0)
    A._set(bsdf, "Thin Film IOR", 1.36)
    A._set(bsdf, "Emission Color", (1.00, 0.94, 0.96, 1.0))
    A._set(bsdf, "Emission Strength", 0.22)
    return m


# ---------------------------------------------------------------------------
# Emblem 1: LEARNER (Copper/Bronze Crescent-Scroll + Peridot-Jade + Spark-Star)
# ---------------------------------------------------------------------------
def build_learner():
    objs = []
    copper = A.metal_material("copper_main", tint=(0.94, 0.44, 0.18), rough=0.20, aniso=0.26,
                              bump_strength=0.020, coat=0.22)
    bronze = A.metal_material("bronze_trim", tint=(0.70, 0.32, 0.12), rough=0.26, aniso=0.30,
                              bump_strength=0.022, coat=0.14)
    gold_star = A.metal_material("apprentice_gold", tint=(1.00, 0.78, 0.22), rough=0.16,
                                 emission=(1.00, 0.74, 0.18), estrength=0.65)
    jade_glass = A.dispersive_glass_material(
        "peridot_jade", tint=(0.08, 0.88, 0.44), ior=1.68, dispersion=0.056,
        rough=0.014, rim_glow=(0.12, 0.96, 0.62), rim_strength=0.42, thin_film=440.0,
    )
    jade_core = A.subsurface_crystal_material(
        "peridot_core", base_color=(0.02, 0.34, 0.14), sss_color=(0.14, 0.96, 0.52),
        emission_color=(0.06, 0.86, 0.46), estrength=0.78, ior=1.76, rough=0.06, transmission=0.28,
    )
    spark_glow = A.emissive_material("learner_spark", (1.00, 0.88, 0.34), strength=4.2,
                                     rim_color=(0.16, 0.98, 0.66), rim_strength=2.8)

    # Plump sculpted 3D copper crescent horn opening upward (zero flat mirror faces!)
    objs.append(add_sculpted_crescent("learner_crescent", copper, n_seg=48, r_mid=0.72,
                                      max_half_w=0.165, max_half_y=0.145,
                                      a_start_deg=34.0, a_end_deg=-214.0, z_shift=-0.04))

    # Ornate antique-bronze lower scroll-volutes tucked gracefully into the crescent flanks
    for sx in (-1.0, 1.0):
        # Spiral scroll flourish curling outward at the lower crescent cheek
        s_pts = []
        s_rads = []
        for k in range(20):
            u = k / 19.0
            a = math.radians(-84.0 + 96.0 * u)
            rr = 0.85 + 0.05 * math.sin(u * math.pi)
            s_pts.append((sx * rr * math.cos(a), 0.0, rr * math.sin(a) - 0.04))
            s_rads.append(0.036 * (1.0 - 0.35 * u))
        objs.append(A.add_tube_curve("scroll_spine_%d" % (sx > 0), bronze, s_pts, radius=1.0,
                                     bevel_res=4, radii=s_rads))
        # Tight scroll-curl volute nestled along each flank
        objs.append(A.add_torus("scroll_curl_%d" % (sx > 0), bronze, 0.105, 0.032,
                                (sx * 0.78, 0.0, -0.34), (math.pi / 2.0, 0.0, 0.0), seg=32, rseg=10))
        # Horn-tip golden finial beads
        ha = math.radians(34.0)
        objs.append(A.add_sphere("horn_bead_%d" % (sx > 0), gold_star, 0.062,
                                 (sx * 0.72 * math.cos(ha), 0.0, 0.72 * math.sin(ha) - 0.04), segs=14))

    # Bottom bronze scroll finial teardrop
    objs.append(add_sculpted_blade("bottom_fleur", bronze, 0.0, -0.82, -math.pi / 2.0, 0.18, 0.12, thick=0.09))

    # Central Peridot / Arcane Emerald-Jade oval faceted gemstone + sculpted copper bezel & claws
    gem_loc = (0.0, 0.0, -0.04)
    prof = oval_profile(0.41, 0.47, segs=12)
    objs.extend(add_hero_gem_bundle("learner_gem", jade_glass, jade_core, prof, depth=0.35,
                                    loc=gem_loc, light_col=(0.10, 0.94, 0.54), light_energy=18.0))
    bez = A.add_torus("learner_bezel", copper, 0.43, 0.046, gem_loc, (math.pi / 2.0, 0.0, 0.0), seg=56, rseg=14)
    bez.scale = (1.0, 1.0, 1.13)
    objs.append(bez)
    # 4 curved bronze prongs holding the emerald jewel
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            objs.append(A.add_sphere("prong_%d_%d" % (sx > 0, sz > 0), bronze, 0.052,
                                     (sx * 0.31, 0.0, -0.04 + sz * 0.35), segs=12))

    # Rising 4-point Apprentice Spark-Star floating in the open crescent above the jade gem!
    objs.append(add_faceted_star_3d("apprentice_star", gold_star, 0.0, 0.67, 0.30, 0.095, depth=0.17, points=4))
    objs.append(add_faceted_star_3d("apprentice_star_core", spark_glow, 0.0, 0.67, 0.14, 0.052, depth=0.19, points=4))
    for sx in (-1.0, 1.0):
        objs.append(add_faceted_star_3d("mote_%d" % (sx > 0), spark_glow, sx * 0.34, 0.60, 0.088, 0.032, depth=0.09, points=4))
    return objs


# ---------------------------------------------------------------------------
# Emblem 2: CABBIE (Brushed Silver Winged Compass-Wheel + Sapphire-Teal Lozenge)
# ---------------------------------------------------------------------------
def build_cabbie():
    objs = []
    silver = A.metal_material("brushed_silver", tint=(0.86, 0.90, 0.96), rough=0.22, aniso=0.35,
                              bump_strength=0.022, coat=0.20)
    steel_dark = A.metal_material("dark_steel", tint=(0.28, 0.34, 0.44), rough=0.28, aniso=0.30,
                                  bump_strength=0.024, coat=0.12)
    gold = A.metal_material("compass_gold", tint=(1.00, 0.72, 0.16), rough=0.19, aniso=0.24,
                            bump_strength=0.018, coat=0.20)
    sapphire = A.dispersive_glass_material(
        "sapphire_teal", tint=(0.06, 0.68, 1.00), ior=1.72, dispersion=0.060,
        rough=0.014, rim_glow=(0.12, 0.92, 1.00), rim_strength=0.52, thin_film=420.0,
    )
    sapphire_core = A.subsurface_crystal_material(
        "sapphire_core", base_color=(0.02, 0.22, 0.66), sss_color=(0.08, 0.86, 1.00),
        emission_color=(0.06, 0.82, 1.00), estrength=1.35, ior=1.78, rough=0.05, transmission=0.32,
    )

    # Central double-rimmed brushed-silver compass wheel
    objs.append(A.add_torus("wheel_outer", silver, 0.56, 0.072, (0, 0, 0), (math.pi / 2.0, 0, 0), seg=64, rseg=16))
    objs.append(A.add_torus("wheel_inner", steel_dark, 0.44, 0.044, (0, 0, 0), (math.pi / 2.0, 0, 0), seg=56, rseg=12))
    # Domed dark-steel compass backing plate
    objs.append(add_domed_plate("wheel_plate", steel_dark, oval_profile(0.45, 0.45, 32),
                                edge_half_y=0.04, center_half_y=0.09))

    # 8 gold compass degree studs around the silver wheel rim
    for k in range(8):
        a = k * math.pi / 4.0 + math.pi / 8.0
        objs.append(A.add_sphere("wheel_stud_%d" % k, gold, 0.040,
                                 (0.56 * math.cos(a), 0.0, 0.56 * math.sin(a)), segs=12))

    # 4 Bold Faceted Gold Directional Compass Spikes (N, S, E, W)
    spike_specs = [
        (0.0, 0.52, math.pi / 2.0, 0.44, 0.22),    # North
        (0.0, -0.52, -math.pi / 2.0, 0.42, 0.20),  # South
        (0.52, 0.0, 0.0, 0.36, 0.18),              # East
        (-0.52, 0.0, math.pi, 0.36, 0.18),         # West
    ]
    for idx, (x0, z0, ang, length, w) in enumerate(spike_specs):
        objs.append(add_sculpted_blade("compass_spike_%d" % idx, gold, x0, z0, ang, length, w,
                                       thick=0.12, smooth=False))

    # Dynamic Swept Brushed-Silver 3-Feather Wings (sculpted 3D ridged blades, zero flat slabs!)
    feather_specs = [
        # (z_root, angle_deg, length, width, thick, mat)
        (0.16, 22.0, 0.56, 0.20, 0.090, silver),
        (0.00, 8.0, 0.50, 0.18, 0.080, silver),
        (-0.14, -8.0, 0.42, 0.16, 0.072, steel_dark),
    ]
    for sx in (-1.0, 1.0):
        for t_idx, (zr, adeg, flen, fw, ft, fmat) in enumerate(feather_specs):
            ang = math.radians(adeg) if sx > 0 else math.pi - math.radians(adeg)
            objs.append(add_sculpted_blade("wing_%d_%d" % (sx > 0, t_idx), fmat,
                                           sx * 0.48, zr, ang, flen, fw, thick=ft, smooth=False))
        # Crisp burnished-gold leading wing bar
        pts = [(sx * 0.50, 0.0, 0.24), (sx * 0.74, 0.0, 0.36), (sx * 0.96, 0.0, 0.42)]
        objs.append(A.add_tube_curve("wing_gold_%d" % (sx > 0), gold, pts, radius=0.028, bevel_res=4))

    # Vibrant Sapphire-Teal Faceted Lozenge Center Gemstone + Chunky Gold Bezel
    prof = lozenge_profile(0.36, 0.46)
    objs.extend(add_hero_gem_bundle("cabbie_gem", sapphire, sapphire_core, prof, depth=0.35,
                                    loc=(0.0, 0.0, 0.0), light_col=(0.08, 0.86, 1.0), light_energy=24.0))
    bez_pts = [(x * 1.08, 0.0, z * 1.08) for (x, z) in prof]
    objs.append(A.add_tube_curve("cabbie_bezel", gold, bez_pts, radius=0.036, bevel_res=4, cyclic=True))
    return objs


# ---------------------------------------------------------------------------
# Emblem 3: BLACK CAB (Obsidian-Gunmetal & Gold Shield/Lantern + Amethyst Emerald-Cut)
# ---------------------------------------------------------------------------
def build_black_cab():
    objs = []
    obsidian = A.metal_material("obsidian_gunmetal", tint=(0.045, 0.040, 0.078), rough=0.22, aniso=0.22,
                                bump_strength=0.025, coat=0.45)
    gold = A.metal_material("cab_gold", tint=(1.00, 0.72, 0.16), rough=0.20, aniso=0.25,
                            bump_strength=0.020, coat=0.22)
    gold_dark = A.metal_material("cab_gold_deep", tint=(0.74, 0.46, 0.10), rough=0.26, coat=0.14)
    beacon_glow = A.emissive_material("cab_beacon", (1.00, 0.58, 0.06), strength=2.6,
                                      rim_color=(1.00, 0.82, 0.22), rim_strength=3.4)
    amethyst = A.dispersive_glass_material(
        "royal_amethyst", tint=(0.64, 0.12, 1.00), ior=1.72, dispersion=0.064,
        rough=0.013, rim_glow=(0.90, 0.24, 1.00), rim_strength=0.68, thin_film=460.0,
    )
    amethyst_core = A.subsurface_crystal_material(
        "amethyst_core", base_color=(0.24, 0.02, 0.58), sss_color=(0.84, 0.20, 1.00),
        emission_color=(0.82, 0.18, 1.00), estrength=1.95, ior=1.78, rough=0.05, transmission=0.35,
    )

    def shield_pts(scale=1.0):
        pts = [
            (0.0, 0.50), (0.36, 0.48), (0.66, 0.36), (0.68, 0.14),
            (0.64, -0.14), (0.52, -0.44), (0.30, -0.72), (0.0, -0.90),
            (-0.30, -0.72), (-0.52, -0.44), (-0.64, -0.14), (-0.68, 0.14),
            (-0.66, 0.36), (-0.36, 0.48),
        ]
        return [(x * scale, z * scale - 0.06) for (x, z) in pts]

    # Sculpted domed dark obsidian-gunmetal heater shield body (thin enough so gem core blazes proudly!)
    objs.append(add_domed_plate("shield_body", obsidian, shield_pts(0.95),
                                edge_half_y=0.055, center_half_y=0.092))
    # Bold chunky 3D burnished-gold rounded-tube outer shield border (rich warm gold!)
    rim_pts = [(x, 0.0, z) for (x, z) in shield_pts(1.01)]
    objs.append(A.add_tube_curve("shield_gold_rim", gold, rim_pts, radius=0.066, bevel_res=5, cyclic=True))
    inner_rim = [(x, 0.0, z) for (x, z) in shield_pts(0.84)]
    objs.append(A.add_tube_curve("shield_gold_inner", gold_dark, inner_rim, radius=0.024, bevel_res=3, cyclic=True))

    # Miniature etched gold filigree chevron scrolls on front (-Y) and back (+Y)
    for ysign in (-1.0, 1.0):
        yf = ysign * 0.105
        for sx in (-1.0, 1.0):
            rib = [(sx * 0.42, yf, 0.24), (sx * 0.52, yf, 0.06), (sx * 0.44, yf, -0.34), (sx * 0.16, yf, -0.68)]
            objs.append(A.add_tube_curve("filigree_%d_%d" % (ysign > 0, sx > 0), gold, rib,
                                         radius=0.022, bevel_res=3))
        objs.append(A.add_tube_curve("filigree_bot_%d" % (ysign > 0), gold,
                                     [(0.0, yf, -0.54), (0.0, yf, -0.86)], radius=0.026, bevel_res=3))
    for sx in (-1.0, 1.0):
        objs.append(A.add_sphere("shoulder_stud_%d" % (sx > 0), gold, 0.058, (sx * 0.65, 0.0, 0.28), segs=12))

    # Iconic London Black-Cab Lantern Roof-Cap crowning the shield!
    hood_pts = [(-0.40, 0.46), (0.40, 0.46), (0.33, 0.72), (0.18, 0.80), (-0.18, 0.80), (-0.33, 0.72)]
    objs.append(add_domed_plate("lantern_hood", obsidian, hood_pts, edge_half_y=0.055, center_half_y=0.115))
    # Gold eaves, vertical mullions, and top carrying ring
    objs.append(A.add_tube_curve("lantern_eave_bot", gold, [(-0.45, 0.0, 0.44), (0.45, 0.0, 0.44)],
                                 radius=0.044, bevel_res=4))
    objs.append(A.add_tube_curve("lantern_eave_top", gold,
                                 [(-0.36, 0.0, 0.72), (-0.18, 0.0, 0.82), (0.18, 0.0, 0.82), (0.36, 0.0, 0.72)],
                                 radius=0.036, bevel_res=4))
    objs.append(A.add_torus("lantern_ring", gold, 0.088, 0.028, (0.0, 0.0, 0.90),
                            (math.pi / 2.0, 0.0, 0.0), seg=32, rseg=10))
    # Rich glowing warm-amber taxi lantern window proud of hood + vertical gold mullions
    beacon_pts = [(-0.22, 0.51), (0.22, 0.51), (0.19, 0.67), (-0.19, 0.67)]
    objs.append(add_domed_plate("cab_beacon_bar", beacon_glow, beacon_pts, edge_half_y=0.105, center_half_y=0.145))
    for ysign in (-1.0, 1.0):
        for xb in (-0.09, 0.09):
            objs.append(A.add_tube_curve("lantern_bar_%d_%d" % (ysign > 0, xb > 0), gold,
                                         [(xb, ysign * 0.135, 0.48), (xb, ysign * 0.135, 0.70)],
                                         radius=0.015, bevel_res=3))

    # Fierce Glowing Royal Amethyst Emerald-Cut Gemstone framed in chunky gold bezel
    gem_loc = (0.0, 0.0, -0.11)
    prof = emerald_cut_profile(0.36, 0.45, chamfer=0.28)
    objs.extend(add_hero_gem_bundle("black_cab_gem", amethyst, amethyst_core, prof, depth=0.36,
                                    loc=gem_loc, light_col=(0.82, 0.18, 1.0), light_energy=32.0, table_scale=0.58))
    bez_pts = [(x * 1.09, 0.0, z * 1.09 - 0.11) for (x, z) in prof]
    objs.append(A.add_tube_curve("black_cab_bezel", gold, bez_pts, radius=0.038, bevel_res=4, cyclic=True))
    return objs


# ---------------------------------------------------------------------------
# Emblem 4: CHAUFFEUR (Platinum & Rose-Gold Laurel Wings + Imperial Ruby + Pearls)
# ---------------------------------------------------------------------------
def build_chauffeur():
    objs = []
    platinum = A.metal_material("polished_platinum", tint=(0.92, 0.93, 0.98), rough=0.19, aniso=0.26,
                                bump_strength=0.018, coat=0.26)
    rose_gold = A.metal_material("rose_gold", tint=(0.98, 0.52, 0.40), rough=0.19, aniso=0.26,
                                 bump_strength=0.018, coat=0.24)
    pearl = make_pearl_material("chauffeur_pearl")
    ruby = A.dispersive_glass_material(
        "imperial_ruby", tint=(0.94, 0.04, 0.28), ior=1.76, dispersion=0.056,
        rough=0.013, rim_glow=(1.00, 0.16, 0.52), rim_strength=0.48, thin_film=420.0,
    )
    ruby_core = A.subsurface_crystal_material(
        "ruby_core", base_color=(0.36, 0.01, 0.10), sss_color=(0.96, 0.10, 0.36),
        emission_color=(0.92, 0.08, 0.32), estrength=0.92, ior=1.78, rough=0.05, transmission=0.30,
    )

    # Graceful Outer Swept Polished-Platinum Wing Plumes framing the laurel wreath
    for sx in (-1.0, 1.0):
        wing_specs = [
            (0.28, 38.0, 0.50, 0.16, 0.075),
            (0.06, 22.0, 0.50, 0.16, 0.075),
            (-0.16, 6.0, 0.44, 0.15, 0.070),
        ]
        for idx, (zr, adeg, flen, fw, ft) in enumerate(wing_specs):
            ang = math.radians(adeg) if sx > 0 else math.pi - math.radians(adeg)
            objs.append(add_sculpted_blade("plat_plume_%d_%d" % (sx > 0, idx), platinum,
                                           sx * 0.54, zr, ang, flen, fw, thick=ft, smooth=False))

    # Hero Sculpted Rose-Gold & Platinum Triumphal Laurel Wreath (7 lush 3D leaf pairs per side!)
    for sx in (-1.0, 1.0):
        stem = []
        for k in range(18):
            u = k / 17.0
            a = math.radians(-82.0 + 148.0 * u)
            stem.append((sx * 0.60 * math.cos(a), 0.0, 0.68 * math.sin(a) + 0.04))
        objs.append(A.add_tube_curve("laurel_stem_%d" % (sx > 0), rose_gold, stem, radius=0.032, bevel_res=4))

        for k in range(7):
            u = (k + 0.28) / 7.0
            a = math.radians(-70.0 + 136.0 * u)
            cx = sx * 0.60 * math.cos(a)
            cz = 0.68 * math.sin(a) + 0.04
            tang = math.atan2(0.68 * math.cos(a), -sx * 0.60 * math.sin(a))
            # Outer warm rose-gold leaf + inner polished platinum leaf
            objs.append(add_sculpted_blade("leaf_rg_%d_%d" % (sx > 0, k), rose_gold,
                                           cx, cz, tang - sx * 0.34, 0.28, 0.145, thick=0.080, smooth=True))
            objs.append(add_sculpted_blade("leaf_pl_%d_%d" % (sx > 0, k), platinum,
                                           cx, cz, tang + sx * 0.26, 0.22, 0.110, thick=0.068, smooth=True))

        # Crossed rose-gold ribbon bow & tails at the base of the laurel wreath
        tail = [(0.0, 0.0, -0.66), (sx * 0.19, 0.0, -0.78), (sx * 0.36, 0.0, -0.88)]
        objs.append(A.add_tube_curve("ribbon_tail_%d" % (sx > 0), rose_gold, tail,
                                     radius=1.0, bevel_res=4, radii=[0.052, 0.042, 0.028]))
    objs.append(A.add_sphere("ribbon_knot", rose_gold, 0.095, (0.0, 0.0, -0.68), segs=16))
    objs.append(add_faceted_star_3d("top_diamond", platinum, 0.0, 0.82, 0.17, 0.072, depth=0.14, points=4))

    # Radiant Imperial Ruby-Magenta Marquise Gemstone cradled in Platinum Bezel
    gem_loc = (0.0, 0.0, 0.04)
    prof = marquise_profile(0.35, 0.54, segs=16)
    objs.extend(add_hero_gem_bundle("chauffeur_gem", ruby, ruby_core, prof, depth=0.35,
                                    loc=gem_loc, light_col=(1.00, 0.12, 0.38), light_energy=18.0))
    bez_pts = [(x * 1.09, 0.0, z * 1.08 + 0.04) for (x, z) in prof]
    objs.append(A.add_tube_curve("chauffeur_bezel", platinum, bez_pts, radius=0.038, bevel_res=4, cyclic=True))

    # Double Lustrous Akoya Pearl Accents proudly set in rose-gold collars flanking the ruby!
    for sx in (-1.0, 1.0):
        for tag, px, pz, pr in (("hi", sx * 0.42, 0.44, 0.096), ("lo", sx * 0.42, -0.34, 0.088)):
            objs.append(A.add_sphere("pearl_%s_%d" % (tag, sx > 0), pearl, pr, (px, 0.0, pz), segs=18))
            objs.append(A.add_torus("pcol_%s_%d" % (tag, sx > 0), rose_gold, pr * 0.92, 0.022,
                                    (px, 0.0, pz), (math.pi / 2.0, 0.0, 0.0), seg=28, rseg=10))
    return objs


# ---------------------------------------------------------------------------
# Emblem 5: KNOWLEDGE (Ornate Gold Astrolabe & 8-Point Star + Prismatic Diamond)
# ---------------------------------------------------------------------------
def build_knowledge():
    objs = []
    gold = A.metal_material("astrolabe_gold", tint=(1.00, 0.72, 0.16), rough=0.18, aniso=0.25,
                            bump_strength=0.018, coat=0.24)
    gold_deep = A.metal_material("astrolabe_gold_deep", tint=(0.76, 0.46, 0.10), rough=0.25, coat=0.15)
    opal_glass = A.dispersive_glass_material(
        "prismatic_opal", tint=(0.72, 0.94, 1.00), ior=1.84, dispersion=0.086,
        rough=0.010, rim_glow=(0.56, 0.88, 1.00), rim_strength=0.62, thin_film=560.0,
    )
    opal_core = A.subsurface_crystal_material(
        "opal_core", base_color=(0.14, 0.62, 0.94), sss_color=(0.45, 0.98, 1.00),
        emission_color=(0.24, 0.92, 1.00), estrength=1.35, ior=1.80, rough=0.04, transmission=0.38,
    )
    opal_violet_ring = A.emissive_material(
        "opal_violet_ring", color=(0.76, 0.20, 1.00), strength=3.4,
        rim_color=(0.12, 0.98, 0.94), rim_strength=4.0,
    )

    # 8-Point Celestial Golden Compass-Star backing (cardinal + diagonal faceted rays)
    objs.append(add_faceted_star_3d("star_cardinal", gold, 0.0, 0.0, 0.92, 0.22, depth=0.15, points=4, phase=math.pi / 2.0))
    objs.append(add_faceted_star_3d("star_diagonal", gold_deep, 0.0, 0.0, 0.74, 0.20, depth=0.12, points=4, phase=math.pi / 4.0))

    # Outer golden astrolabe meridian ring in the XZ plane + 8 studs
    objs.append(A.add_torus("astro_outer_ring", gold, 0.68, 0.046, (0, 0, 0), (math.pi / 2.0, 0, 0), seg=72, rseg=14))
    for k in range(8):
        a = k * math.pi / 4.0
        objs.append(A.add_sphere("astro_stud_%d" % k, gold_deep, 0.044,
                                 (0.68 * math.cos(a), 0.0, 0.68 * math.sin(a)), segs=12))

    # TWO DRAMATIC INTERLOCKING X-CROSSED 3D ORBITAL ASTROLABE RINGS!
    # Normals (A, B, +C) and (A, B, -C) swap identically under 180-deg Z rotation -> ZERO SEAM!
    ring_normals = ((0.55, 0.62, 0.56), (0.55, 0.62, -0.56))
    for idx, norm in enumerate(ring_normals):
        r_ring = 0.80 if idx == 0 else 0.76
        objs.append(add_torus_by_normal("astro_orbit_%d" % idx, gold if idx == 0 else gold_deep,
                                        r_ring, 0.032, norm, seg=72, rseg=12))

    # Inner glowing violet-teal arcane halo hugging the central star crystal
    objs.append(A.add_torus("astro_halo_inner", opal_violet_ring, 0.43, 0.025, (0, 0, 0),
                            (math.pi / 2.0, 0, 0), seg=56, rseg=10))

    # Centerpiece Prismatic Opalescent Diamond-Teal & Violet 8-Point Star Crystal
    prof = star_profile(0.41, 0.29, points=8, phase=0.0)
    objs.extend(add_hero_gem_bundle("knowledge_gem", opal_glass, opal_core, prof, depth=0.38,
                                    loc=(0.0, 0.0, 0.0), light_col=(0.40, 0.94, 1.0), light_energy=22.0, table_scale=0.50))
    return objs


# ---------------------------------------------------------------------------
# Emblem 6: FOUNDER (Mirror-Gold & Velvet-Violet Crowned Sigil + 3-Point Coronet + Citrine)
# ---------------------------------------------------------------------------
def add_sculpted_coronet(name, mat, base_z=0.38, half_w=0.52, h_side=0.36, h_mid=0.48,
                         h_val=0.22, thick=0.17):
    """Unified, continuous 3D sculpted 3-point royal crown (zero detached pegs, zero flat faces)."""
    bm = bmesh.new()
    cols = 28
    rows = 6
    front_grid = []
    back_grid = []
    for i in range(cols + 1):
        u = -1.0 + 2.0 * (i / float(cols))  # -1..+1
        # Smooth continuous 3-peak royal crown profile (tall center, curved saddles, flared sides)
        c_peak = math.exp(-((u / 0.28) ** 2))
        s_peak = math.exp(-(((abs(u) - 0.96) / 0.26) ** 2))
        h = h_val + (h_mid - h_val) * c_peak + (h_side - h_val) * s_peak
        # Slight regal outward flare as the crown rises
        x_base = u * half_w * 0.88
        x_top = u * half_w * 1.08
        f_col = []
        b_col = []
        for j in range(rows + 1):
            v = j / float(rows)  # 0 base .. 1 crest
            x = x_base + (x_top - x_base) * (v ** 1.15)
            z = base_z + h * v
            # Domed 3D cross-section: plump royal belly tapering smoothly to a crisp bevelled crest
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
        # Top crest cap & bottom base cap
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
    gold = A.metal_material("mirror_gold", tint=(1.00, 0.74, 0.16), rough=0.17, aniso=0.24,
                            bump_strength=0.018, coat=0.28)
    gold_deep = A.metal_material("royal_gold_deep", tint=(0.78, 0.48, 0.08), rough=0.23, coat=0.18)
    velvet = make_velvet_material("founder_velvet", base=(0.045, 0.004, 0.18), sheen_col=(0.44, 0.10, 0.86))
    pearl = make_pearl_material("founder_pearl")
    citrine = A.dispersive_glass_material(
        "sun_citrine", tint=(1.00, 0.82, 0.14), ior=1.78, dispersion=0.075,
        rough=0.010, rim_glow=(1.00, 0.90, 0.34), rim_strength=0.78, thin_film=480.0,
    )
    citrine_core = A.subsurface_crystal_material(
        "citrine_core", base_color=(1.00, 0.72, 0.10), sss_color=(1.00, 0.94, 0.45),
        emission_color=(1.00, 0.86, 0.30), estrength=3.2, ior=1.82, rough=0.03, transmission=0.35,
    )
    violet_gem = A.subsurface_crystal_material(
        "founder_violet_gem", base_color=(0.44, 0.04, 1.00), sss_color=(0.88, 0.24, 1.00),
        emission_color=(0.78, 0.18, 1.00), estrength=2.2, ior=1.76, rough=0.03, transmission=0.45,
    )

    med_z = -0.17
    # Recessed deep royal velvet-violet medallion bed (framed tightly by gold sunburst filigree!)
    objs.append(add_domed_plate("founder_velvet_disc", velvet, oval_profile(0.58, 0.58, 48),
                                edge_half_y=0.045, center_half_y=0.082, loc=(0.0, 0.0, med_z)))

    # Chunky concentric mirror-gold outer & mid bevelled rings + beaded crown trim
    objs.append(A.add_torus("founder_rim_outer", gold, 0.61, 0.068, (0, 0, med_z), (math.pi / 2.0, 0, 0), seg=72, rseg=16))
    objs.append(A.add_torus("founder_rim_mid", gold_deep, 0.51, 0.030, (0, 0, med_z), (math.pi / 2.0, 0, 0), seg=64, rseg=12))

    # 12 Bold Sculpted Gold Radial Filigree Ribs gleaming across the violet enamel ring
    # + 9 Dramatic Outer Sunburst Rays (reaching r ~ 0.88 -> unmistakable royal sunburst silhouette!)
    for k in range(12):
        a = math.radians(-90.0 + k * 30.0)
        ca, sa = math.cos(a), math.sin(a)
        # Inner radial gold filigree rib across the violet enamel field (eliminates any flat patch!)
        objs.append(add_sculpted_blade("inner_rib_%d" % k, gold,
                                       0.41 * ca, med_z + 0.41 * sa, a, 0.20, 0.064,
                                       thick=0.19, smooth=False))
        # Outer sunburst rays everywhere except the top royal crown seat
        if sa < 0.72:
            is_major = (k % 2 == 0)
            ray_len = 0.34 if is_major else 0.25
            ray_w = 0.175 if is_major else 0.140
            objs.append(add_sculpted_blade("sunray_%d" % k, gold if is_major else gold_deep,
                                           0.57 * ca, med_z + 0.57 * sa, a, ray_len, ray_w,
                                           thick=0.125 if is_major else 0.105, smooth=False))
            # Alternating glowing violet cabochons & gold beads around the bezel
            if not is_major:
                objs.append(A.add_sphere("rim_violet_%d" % k, violet_gem, 0.064,
                                         (0.60 * ca, 0.0, med_z + 0.60 * sa), segs=14))
            else:
                objs.append(A.add_sphere("rim_bead_%d" % k, gold, 0.052,
                                         (0.61 * ca, 0.0, med_z + 0.61 * sa), segs=12))

    # UNIFIED, BOLD 3-POINT ROYAL CORONET crowning the top of the sunburst medallion!
    cb_z = 0.38
    objs.append(add_sculpted_coronet("royal_coronet", gold, base_z=cb_z,
                                     half_w=0.52, h_side=0.38, h_mid=0.50, h_val=0.22, thick=0.18))
    # Continuous thick rolled gold crown band + upper arch rim
    objs.append(A.add_tube_curve("coronet_band_lo", gold,
                                 [(-0.50, 0.0, cb_z + 0.01), (-0.25, 0.0, cb_z - 0.02),
                                  (0.0, 0.0, cb_z - 0.03), (0.25, 0.0, cb_z - 0.02), (0.50, 0.0, cb_z + 0.01)],
                                 radius=0.066, bevel_res=5))
    objs.append(A.add_tube_curve("coronet_band_hi", gold_deep,
                                 [(-0.48, 0.0, cb_z + 0.13), (0.0, 0.0, cb_z + 0.11), (0.48, 0.0, cb_z + 0.13)],
                                 radius=0.036, bevel_res=4))
    # Faceted violet crown band gems on front & back
    for ysign in (-1.0, 1.0):
        for x_g, sz_g in ((-0.28, 0.050), (0.0, 0.060), (0.28, 0.050)):
            objs.append(A.add_sphere("coronet_gem_%d_%d" % (ysign > 0, int(x_g * 10)), violet_gem, sz_g,
                                     (x_g, ysign * 0.072, cb_z + 0.06), segs=12))
    # Lustrous pearls tipping the side crown peaks & royal violet orb topping the center spire!
    objs.append(A.add_sphere("coronet_pearl_L", pearl, 0.078, (-0.54, 0.0, cb_z + 0.40), segs=16))
    objs.append(A.add_sphere("coronet_pearl_R", pearl, 0.078, (0.54, 0.0, cb_z + 0.40), segs=16))
    objs.append(A.add_sphere("coronet_orb_C", violet_gem, 0.088, (0.0, 0.0, cb_z + 0.54), segs=16))

    # ENLARGED (~1.6x) BLAZING SUN-GOLD CITRINE + ROYAL VIOLET TWIN-DISPERSIVE CORE GEM!
    objs.append(A.add_torus("founder_violet_halo", violet_gem, 0.48, 0.044, (0, 0, med_z),
                            (math.pi / 2.0, 0, 0), seg=56, rseg=14))
    objs.append(A.add_torus("founder_gold_bezel", gold, 0.44, 0.032, (0, 0, med_z),
                            (math.pi / 2.0, 0, 0), seg=56, rseg=12))
    # 12-faceted brilliant sunburst-cut citrine crystal with deep facets & blazing warm white-gold heart!
    prof = star_profile(0.44, 0.38, points=12, phase=0.0)
    objs.extend(add_hero_gem_bundle("founder_citrine", citrine, citrine_core, prof, depth=0.48,
                                    loc=(0.0, 0.0, med_z), light_col=(1.00, 0.88, 0.28),
                                    light_energy=52.0, table_scale=0.46))
    return objs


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
        exposure=-0.04,
    )
    A.arcane_world("blend", strength=1.18)
    A.arcane_studio_lights(scale=0.95, teal_accent=True)
    # Warm ivory front-upper softbox so gold/rose-gold/platinum reflect rich warm studio light
    # instead of the cool horizon strip!
    A.area_light("warm_front_box", (-0.6, -5.0, 2.2), (0, 0, 0), 520.0, (1.00, 0.93, 0.80), 4.2)
    A.point_light("jewel_catch_L", (-1.8, -3.6, 2.1), 160.0, (1.00, 0.95, 0.84), 0.02)
    A.point_light("jewel_catch_R", (2.0, -3.4, 1.5), 110.0, (0.70, 0.92, 1.00), 0.02)

    objs = BUILDERS[eid]()
    root = A.link(bpy.data.objects.new("emblem_" + eid, None))
    A.parent_all(root, objs)

    # Elevated telephoto hero view: catches crisp top-bevel highlights & rich 3D depth!
    A.setup_camera(loc=(0.0, -6.3, 1.10), target=(0.0, 0.0, 0.0), lens=92.0)

    emblem_dir = os.path.join(out_dir, eid)
    os.makedirs(emblem_dir, exist_ok=True)
    for f in frames:
        ft0 = time.time()
        t = f / float(FRAMES)
        # 180-degree eased slow turn (lingers face-on, turns smoothly past edge, zero seam!)
        ang = 180.0 * (t - 0.75 * math.sin(2.0 * math.pi * t) / (2.0 * math.pi))
        root.rotation_euler = (0.0, 0.0, math.radians(ang))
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
