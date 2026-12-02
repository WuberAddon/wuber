"""Wuber Arcane FX Pack - Item 3: Soul-Shard Crystal (BLEND, 32-frame seamless loop).

A Cartier/Faberge high-fantasy Warlock Soul Shard rendered in Cycles GPU:
- Double-terminated 6-sided faceted dispersive amethyst crystal with sharp bevelled facets,
  chromatic RGB dispersion fire, and iridescent magenta-teal Fresnel rim sheen
- Deep violet jewel core wrapped in a counter-rotating 3D Cycles volumetric nebula
  (orchid-magenta & arcane-teal swirling filaments), twin helical soul-energy veins,
  and suspended golden-white stardust
- Sculpted burnished-gold filigree cradle with curved arcane prongs, crown collar,
  lower lotus finial, orbiting tilted golden rune-band ring, and drifting star-motes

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
from mathutils import Euler, Matrix, Vector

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
    res = int(pos[1]) if len(pos) > 1 else 320
    samples = int(pos[2]) if len(pos) > 2 else 128
    return out_dir, res, samples, only_frames


def make_loopable_nebula(name):
    """3D Cycles volumetric swirling nebula whose 4D noise offset loops seamlessly on a circle."""
    mat, noise = A.volumetric_nebula_material(
        name,
        col_a=(0.48, 0.05, 0.98),
        col_b=(0.04, 0.92, 0.86),
        density=2.8,
        emission_strength=3.8,
        scale=3.8,
        detail=6.0,
        w_phase=0.0,
        radius=0.48,
    )
    nt = mat.node_tree
    tc = None
    for n in nt.nodes:
        if n.type == "TEX_COORD":
            tc = n
            break
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1.15, 1.15, 0.72)
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    return mat, mapping, noise


def add_curved_claw(name, mat, base_angle, height_span, r_start, r_mid, r_end,
                    z_start, z_end, twist=0.22, thickness=0.036, curl_tip=True):
    """Sculpted sweeping gold filigree prong hugging the crystal facets."""
    steps = 26
    pts = []
    radii = []
    for i in range(steps):
        u = i / (steps - 1)
        # Smooth organic S-curve following the crystal waist bulge
        r = (1.0 - u) ** 2 * r_start + 2.0 * (1.0 - u) * u * r_mid + u ** 2 * r_end
        z = z_start + (z_end - z_start) * (u ** 0.92)
        if curl_tip and u > 0.82:
            k = (u - 0.82) / 0.18
            r += 0.045 * math.sin(k * math.pi)
            z += 0.028 * math.sin(k * math.pi * 0.5)
        ang = base_angle + twist * math.sin(u * math.pi * 0.85)
        pts.append((r * math.cos(ang), r * math.sin(ang), z))
        # Taper cleanly from sturdy collar root to crisp jewelled tip
        rad = thickness * (1.15 - 0.62 * u + 0.18 * math.sin(u * math.pi))
        radii.append(max(0.010, rad))
    return A.add_tube_curve(name, mat, pts, radius=1.0, bevel_res=5, radii=radii)


def add_filigree_arch(name, mat, ang_a, ang_b, r_base, z_base, r_peak, z_peak, thickness=0.022):
    """Delicate gothic filigree arch bridging two neighboring prongs."""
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
    """Hanging gold finial teardrop beneath the lower cradle cup."""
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


def build_scene(res, samples):
    # CRITICAL: transparent_glass=False keeps solid crystal jewel-deep & saturated over night!
    sc, dev = A.reset_scene(
        res_x=res,
        res_y=res,
        samples=samples,
        transparent_glass=False,
        max_bounces=14,
        volume_bounces=4,
        exposure=-0.08,
    )
    A.arcane_world("blend", strength=1.18)
    A.arcane_studio_lights(scale=0.95, teal_accent=True)
    # Crisp violet & teal rim accents to carve deep facet contrast and dispersion fire
    A.area_light("crystal_back", (0.0, 3.8, 1.1), (0, 0, 0), 340.0, (0.58, 0.18, 1.0), 1.4)
    A.point_light("crystal_edge_teal", (2.3, -1.7, -1.1), 130.0, (0.12, 0.96, 0.88), 0.03)

    # --- Materials ---
    # Outer Warlock Soul-Shard crystal: deep royal amethyst dispersive glass + chromatic fire
    crystal_mat = A.dispersive_glass_material(
        "soul_crystal_glass",
        tint=(0.54, 0.14, 0.96),
        ior=1.70,
        dispersion=0.062,
        rough=0.012,
        rim_glow=(0.76, 0.16, 1.00),
        rim_strength=0.42,
        thin_film=460.0,
    )
    # Deep velvet-amethyst inner spine so facets show rich dark jewel depth against bright glints
    heart_mat = A.subsurface_crystal_material(
        "soul_heart",
        base_color=(0.07, 0.008, 0.24),
        sss_color=(0.55, 0.10, 0.95),
        emission_color=(0.38, 0.04, 0.86),
        estrength=0.38,
        ior=1.80,
        rough=0.08,
        transmission=0.22,
        sss_weight=0.45,
        thin_film=360.0,
    )
    nebula_mat, nebula_map, nebula_noise = make_loopable_nebula("soul_nebula")

    # Twin swirling soul-vein energy ribbons inside crystal (vibrant orchid & electric teal)
    vein_orchid = A.emissive_material(
        "vein_orchid",
        color=(0.95, 0.24, 1.00),
        strength=5.2,
        rim_color=(0.68, 0.08, 0.98),
        rim_strength=2.8,
    )
    vein_teal = A.emissive_material(
        "vein_teal",
        color=(0.14, 0.98, 0.90),
        strength=6.2,
        rim_color=(0.04, 0.78, 0.84),
        rim_strength=3.2,
    )
    stardust_gold = A.emissive_material("stardust_gold", (1.00, 0.78, 0.22), strength=5.8)
    stardust_teal = A.emissive_material("stardust_teal", (0.14, 0.98, 0.88), strength=5.4)
    stardust_orchid = A.emissive_material("stardust_orchid", (0.92, 0.28, 1.00), strength=5.0)

    # Cartier/Faberge burnished metals
    gold = A.metal_material(
        "burnished_gold",
        tint=(0.98, 0.66, 0.14),
        rough=0.16,
        aniso=0.26,
        bump_strength=0.014,
        bump_scale=42.0,
        coat=0.22,
    )
    gold_deep = A.metal_material(
        "antique_gold",
        tint=(0.74, 0.44, 0.10),
        rough=0.26,
        aniso=0.32,
        bump_strength=0.018,
        bump_scale=36.0,
        coat=0.12,
    )
    accent_teal_gem = A.subsurface_crystal_material(
        "accent_teal_gem",
        base_color=(0.04, 0.82, 0.74),
        sss_color=(0.16, 0.98, 0.88),
        emission_color=(0.08, 0.96, 0.86),
        estrength=1.5,
        ior=1.74,
        rough=0.03,
        transmission=0.60,
    )
    rune_glow = A.emissive_material(
        "rune_glow",
        color=(0.18, 1.00, 0.92),
        strength=4.2,
        rim_color=(1.00, 0.80, 0.24),
        rim_strength=2.6,
    )

    # --- Root assembly (levitates & spins smoothly 360 deg over 32 frames) ---
    root = A.link(bpy.data.objects.new("soul_shard_root", None))
    crystal_group = A.link(bpy.data.objects.new("crystal_group", None))
    crystal_group.parent = root

    # 1. Outer double-terminated 6-sided faceted crystal (sleek iconic Warlock Soul Shard cut)
    outer_crystal = A.add_faceted_crystal(
        "outer_crystal",
        crystal_mat,
        height=2.04,
        radius=0.51,
        sides=6,
        tip_ratio=0.34,
        bevel_width=0.022,
        seed=77,
        asym=0.065,
    )
    outer_crystal.parent = crystal_group

    # 2. Inner deep-amethyst faceted spine (twisted 30 deg for rich double-refraction depth)
    inner_heart = A.add_faceted_crystal(
        "inner_heart",
        heart_mat,
        height=1.26,
        radius=0.24,
        sides=6,
        tip_ratio=0.36,
        bevel_width=0.010,
        seed=91,
        asym=0.05,
    )
    inner_heart.rotation_euler = (0.0, 0.0, math.radians(30.0))
    inner_heart.parent = crystal_group

    # 3. Inner 3D volumetric swirling nebula shell (counter-rotates inside the crystal!)
    nebula_group = A.link(bpy.data.objects.new("nebula_group", None))
    nebula_group.parent = crystal_group
    nebula_shell = A.add_faceted_crystal(
        "nebula_volume",
        nebula_mat,
        height=1.68,
        radius=0.42,
        sides=6,
        tip_ratio=0.33,
        bevel_width=0.0,
        seed=77,
        asym=0.04,
    )
    nebula_shell.parent = nebula_group

    # Twin braided soul-energy filaments inside the crystal
    for strand_idx, (phase, mat) in enumerate(((0.0, vein_orchid), (math.pi, vein_teal))):
        pts = []
        radii = []
        n_pts = 44
        for i in range(n_pts):
            u = i / (n_pts - 1)
            z = -0.68 + 1.36 * u
            env = math.sin(u * math.pi) ** 0.78
            rr = 0.24 * env + 0.022
            ang = phase + u * 2.4 * math.pi
            pts.append((rr * math.cos(ang), rr * math.sin(ang), z))
            radii.append(0.013 * env + 0.003)
        v_obj = A.add_tube_curve("soul_vein_%d" % strand_idx, mat, pts, radius=1.0, bevel_res=4, radii=radii)
        v_obj.parent = nebula_group

    # Suspended internal golden & teal stardust specks
    rng = random.Random(303)
    in_gold, in_teal = [], []
    for _ in range(28):
        z = rng.uniform(-0.56, 0.56)
        env = max(0.15, 1.0 - abs(z) / 0.72)
        rr = rng.uniform(0.08, 0.31) * env
        ang = rng.uniform(0.0, 2.0 * math.pi)
        sz = rng.uniform(0.014, 0.026)
        item = (rr * math.cos(ang), rr * math.sin(ang), z, sz)
        if rng.random() < 0.58:
            in_gold.append(item)
        else:
            in_teal.append(item)
    sg_in = A.add_spark_cloud("inner_stardust_gold", stardust_gold, in_gold)
    st_in = A.add_spark_cloud("inner_stardust_teal", stardust_teal, in_teal)
    sg_in.parent = nebula_group
    st_in.parent = nebula_group

    # Subtle internal core lights so the shard illuminates its gold filigree cradle from within
    l_core = A.point_light("shard_core_glow", (0.0, 0.0, 0.02), 18.0, (0.76, 0.16, 1.0), 0.12)
    l_core.parent = crystal_group
    l_teal = A.point_light("shard_teal_glow", (0.0, -0.15, 0.28), 14.0, (0.08, 0.96, 0.88), 0.08)
    l_teal.parent = crystal_group

    # 4. Ornate Burnished-Gold Filigree Cradle & Crown Collar
    cradle_objs = []
    # Lower chalice collar embracing bottom taper
    cradle_objs.append(A.add_torus("lower_collar_main", gold, 0.32, 0.042, (0, 0, -0.60), seg=64, rseg=14))
    cradle_objs.append(A.add_torus("lower_collar_rim", gold_deep, 0.23, 0.032, (0, 0, -0.73), seg=48, rseg=12))
    cradle_objs.append(add_faceted_teardrop("bottom_finial", gold, 0.068, 0.21, (0, 0, -0.84)))

    # 3 Major sweeping arcane prongs rising from lower chalice up past the waist to upper crown
    for k in range(3):
        a = math.radians(k * 120.0 + 18.0)
        claw = add_curved_claw(
            "major_claw_%d" % k,
            gold,
            base_angle=a,
            height_span=1.22,
            r_start=0.31,
            r_mid=0.61,
            r_end=0.47,
            z_start=-0.64,
            z_end=0.44,
            twist=0.18,
            thickness=0.040,
            curl_tip=True,
        )
        cradle_objs.append(claw)
        # Sculpted bead-stud & glowing teal cabochon at the waist of each major prong
        wa = a + 0.18 * math.sin(0.5 * math.pi * 0.85)
        wr = 0.555
        wz = -0.07
        cradle_objs.append(A.add_sphere("waist_gem_%d" % k, accent_teal_gem, 0.056,
                                        (wr * math.cos(wa), wr * math.sin(wa), wz), segs=16))
        bez = A.add_torus("waist_bezel_%d" % k, gold_deep, 0.060, 0.016,
                          (wr * math.cos(wa), wr * math.sin(wa), wz),
                          (0.0, math.pi / 2.0, wa), seg=32, rseg=10)
        cradle_objs.append(bez)

        # Minor secondary prong nestled between major prongs (embracing lower waist)
        a_mid = a + math.radians(60.0)
        minor = add_curved_claw(
            "minor_claw_%d" % k,
            gold_deep,
            base_angle=a_mid,
            height_span=0.68,
            r_start=0.32,
            r_mid=0.57,
            r_end=0.53,
            z_start=-0.60,
            z_end=0.04,
            twist=-0.12,
            thickness=0.028,
            curl_tip=True,
        )
        cradle_objs.append(minor)

        # Gothic filigree arches linking the major and minor prongs at the lower shoulder
        cradle_objs.append(add_filigree_arch(
            "arch_a_%d" % k, gold, a + 0.05, a_mid - 0.05,
            r_base=0.50, z_base=-0.36, r_peak=0.56, z_peak=-0.17, thickness=0.021,
        ))
        cradle_objs.append(add_filigree_arch(
            "arch_b_%d" % k, gold, a_mid + 0.05, a + math.radians(120.0) - 0.05,
            r_base=0.50, z_base=-0.36, r_peak=0.56, z_peak=-0.17, thickness=0.021,
        ))

    # Delicate upper crown filigree band framing the upper crystal shoulder (keeps sharp tip exposed!)
    cradle_objs.append(A.add_torus("upper_collar", gold, 0.41, 0.027, (0, 0, 0.42), seg=64, rseg=12))
    for k in range(6):
        a = math.radians(k * 60.0 + 30.0)
        r = 0.425
        cradle_objs.append(A.add_sphere("upper_pearl_%d" % k, gold_deep, 0.030,
                                        (r * math.cos(a), r * math.sin(a), 0.44), segs=12))
    A.parent_all(crystal_group, cradle_objs)

    # 5. Orbiting Tilted Golden Rune-Band Ring (counter-rotates smoothly around crystal waist!)
    rune_ring_tilt = A.link(bpy.data.objects.new("rune_ring_tilt", None))
    rune_ring_tilt.parent = root
    rune_ring_tilt.rotation_euler = (math.radians(22.0), math.radians(-12.0), 0.0)
    rune_ring_spin = A.link(bpy.data.objects.new("rune_ring_spin", None))
    rune_ring_spin.parent = rune_ring_tilt

    ring_r = 0.76
    ring_objs = [
        A.add_torus("rune_band_top", gold, ring_r, 0.019, (0, 0, 0.072), seg=96, rseg=12),
        A.add_torus("rune_band_bot", gold, ring_r, 0.019, (0, 0, -0.072), seg=96, rseg=12),
    ]
    # 6 crisp glowing arcane glyphs standing tangentially around the golden band (front hero glyph at -Y!)
    glyph_ids = (0, 4, 11, 13, 17, 20)
    for idx, gid in enumerate(glyph_ids):
        a = 2.0 * math.pi * idx / len(glyph_ids) + math.radians(30.0)
        cx = (ring_r + 0.012) * math.cos(a)
        cy = (ring_r + 0.012) * math.sin(a)
        rm = A.add_rune_mesh("ring_rune_%d" % idx, rune_glow, gid,
                             center=(0, 0, 0), size=0.072, rot_z=0.0, stroke_r=0.015)
        rm.location = (cx, cy, 0.0)
        # Stand upright facing outward radially
        rm.rotation_euler = (math.pi / 2.0, 0.0, a + math.pi / 2.0)
        ring_objs.append(rm)
        # Small gold rivet stud between runes
        a_stud = a + math.pi / len(glyph_ids)
        ring_objs.append(A.add_sphere("ring_stud_%d" % idx, gold_deep, 0.024,
                                      (ring_r * math.cos(a_stud), ring_r * math.sin(a_stud), 0.0), segs=10))
    A.parent_all(rune_ring_spin, ring_objs)

    # 6. Drifting External Arcane Star-Motes (built cleanly each frame for exact periodic motion)
    mote_specs = []
    rng_m = random.Random(519)
    for k in range(18):
        base_a = 2.0 * math.pi * k / 18.0 + rng_m.uniform(-0.15, 0.15)
        r0 = rng_m.uniform(0.68, 0.90)
        z0 = rng_m.uniform(-0.72, 0.76)
        sz = rng_m.uniform(0.018, 0.035)
        freq_z = rng_m.choice((1, 2))
        phase_z = rng_m.uniform(0.0, 2.0 * math.pi)
        kind = k % 3
        mote_specs.append((base_a, r0, z0, sz, freq_z, phase_z, kind))

    # Camera: crisp slightly elevated hero shot, crystal fills ~80% of frame height with clean margin
    A.setup_camera(loc=(0.0, -6.9, 0.85), target=(0.0, 0.0, -0.02), lens=83.0)

    return {
        "dev": dev,
        "root": root,
        "crystal_group": crystal_group,
        "nebula_group": nebula_group,
        "nebula_map": nebula_map,
        "rune_ring_tilt": rune_ring_tilt,
        "rune_ring_spin": rune_ring_spin,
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
        z = z0 + 0.065 * math.sin(freq_z * ang + phase_z)
        twinkle = 0.72 + 0.38 * (0.5 + 0.5 * math.sin(2.0 * ang + phase_z))
        buckets[kind].append((r * math.cos(a), r * math.sin(a), z, sz * twinkle))
    new_objs = []
    for k, items in enumerate(buckets):
        new_objs.append(A.add_spark_cloud("ext_motes_%d" % k, mote_mats[k], items))
    return new_objs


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

            # Gentle vertical levitation bob + aristocratic sway + full 360 deg turn (100% seamless)
            ctx["root"].location = (0.0, 0.0, 0.045 * math.sin(ang))
            ctx["crystal_group"].rotation_euler = (
                math.radians(3.5) * math.sin(ang),
                math.radians(3.5) * math.cos(ang),
                ang,
            )
            # Counter-rotating inner nebula & swirling circular 3D noise offset (100% seamless!)
            ctx["nebula_group"].rotation_euler = (0.0, 0.0, -2.0 * ang)
            ctx["nebula_map"].inputs["Location"].default_value = (
                0.38 * math.cos(ang),
                0.38 * math.sin(ang),
                0.22 * math.sin(ang),
            )
            # Orbiting golden rune band spins opposite to the crystal with subtle nod
            ctx["rune_ring_tilt"].rotation_euler = (
                math.radians(22.0 + 3.5 * math.sin(ang)),
                math.radians(-12.0 + 3.0 * math.cos(ang)),
                0.0,
            )
            ctx["rune_ring_spin"].rotation_euler = (0.0, 0.0, -ang)

            mote_objs = update_motes(mote_objs, ctx["mote_specs"], ctx["mote_mats"], ang)

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("soul_shard frame %02d/%02d (%s, %dx%d, %dsmp) in %.2fs"
                  % (f, FRAMES, ctx["dev"], res, res, samples, time.time() - ft0), flush=True)
    print("soul_shard complete: %d frame(s) in %.2fs -> %s"
          % (len(frames), time.time() - t0, out_dir), flush=True)


if __name__ == "__main__":
    main()
