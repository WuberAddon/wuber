"""Wuber Arcane FX Pack — Item 8: Constellation Ring (ADD, 16-frame seamless loop).

Heroic 3D celestial astrolabe & arcane constellation halo rendered in Cycles GPU:
- 8 jewel-like 3D faceted 8-point star crystals arranged on an undulating 3D orbital ring
  (r=0.70), each framed by a sculpted burnished-gold bezel halo and paired with a crisp
  miniature 3D arcane rune sigil floating cleanly inside (r=0.565)
- Twin intertwined gossamer golden-and-teal constellation filaments helically weaving around
  the orbital ring + delicate chord connections + secondary gilded zodiacal inner arc ring (r=0.47)
- Open luminous center (r < 0.44 kept airy) so the halo frames UI cards/badges cleanly
- 16-frame 100% mathematically seamless animation: whole 8-fold symmetric astrolabe rotates
  +45 deg (1/8th turn) while a dramatic luminous teal-gold travelling wave + orbiting specular
  point light sweeps 360 deg around the ring — resting stars glow deep royal amethyst-violet
  while the wave crest ignites blazing molten gold & electric teal starburst flares!

Usage:
    blender --background --factory-startup --python tools/fx/constellation_ring_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame SPEC]

Examples:
    --only-frame 4
    --only-frame 0,4,8,12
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

LOOP_FRAMES = 16
N_STARS = 8

# Rich deep linear RGB colors calibrated for Standard sRGB + ADD bloom (no pastel white-out!)
COL_GOLD_DEEP = (0.85, 0.30, 0.01)
COL_GOLD_RICH = (1.00, 0.42, 0.02)
COL_GOLD_HOT = (1.00, 0.72, 0.16)
COL_VIOLET_DEEP = (0.26, 0.02, 0.84)
COL_VIOLET_RICH = (0.50, 0.04, 1.00)
COL_ORCHID_RICH = (0.84, 0.09, 1.00)
COL_TEAL_RICH = (0.015, 0.80, 0.72)
COL_TEAL_HOT = (0.16, 1.00, 0.92)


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
    res = int(pos[1]) if len(pos) > 1 else 320
    samples = int(pos[2]) if len(pos) > 2 else 112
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


# ---------------------------------------------------------------------------
# Color mixing helper
# ---------------------------------------------------------------------------
def lerp_col(c0, c1, t):
    u = 0.0 if t < 0.0 else (1.0 if t > 1.0 else t)
    return (
        c0[0] + (c1[0] - c0[0]) * u,
        c0[1] + (c1[1] - c0[1]) * u,
        c0[2] + (c1[2] - c0[2]) * u,
    )


# ---------------------------------------------------------------------------
# Custom Cycles Materials (jewel-saturated ADD shading + dramatic 3D facets)
# ---------------------------------------------------------------------------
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
    mr.inputs["To Max"].default_value = 0.45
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


def make_filament_mat(name, col_a, col_b, strength=0.68):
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


def make_astrolabe_ring_mat(name, metal_col, em_col, em_strength=0.48):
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
    """Soft radial celestial glow halo behind each star node (MixShader Transparent+Emission)."""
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
    mr.inputs["From Max"].default_value = 0.135
    mr.inputs["To Min"].default_value = 1.0
    mr.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], mr.inputs["Value"])

    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.6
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
def add_star_octahedron(name, mat, outer_r=0.098, diag_r=0.056, waist_r=0.026, z_h=0.048):
    """Jewel-like 3D faceted 8-point celestial star crystal (4 major + 4 minor diamond spikes)."""
    bm = bmesh.new()
    v_top = bm.verts.new((0.0, 0.0, z_h))
    v_bot = bm.verts.new((0.0, 0.0, -z_h * 0.72))

    ring = []
    for i in range(16):
        ang = 2.0 * math.pi * i / 16.0
        if i % 4 == 0:
            rr, zz = outer_r, 0.0
        elif i % 4 == 2:
            rr, zz = diag_r, 0.006
        else:
            rr, zz = waist_r, 0.014
        ring.append(bm.verts.new((rr * math.cos(ang), rr * math.sin(ang), zz)))

    for i in range(16):
        ni = (i + 1) % 16
        bm.faces.new((ring[i], ring[ni], v_top))
        bm.faces.new((ring[ni], ring[i], v_bot))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return A.mesh_object(name, bm, mat, smooth=False)


def add_starburst_rays(name, mat, ray_len=0.125, ray_w=0.011):
    """Crisp 4-point celestial diffraction flare spikes extending when the wave crests."""
    bm = bmesh.new()
    for i in range(4):
        ang = i * math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa * ray_w, ca * ray_w
        v_c = bm.verts.new((0.0, 0.0, 0.018))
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


def add_halo_disc(name, mat, radius=0.14, segs=32):
    bm = bmesh.new()
    c = bm.verts.new((0.0, 0.0, 0.0))
    ring = [bm.verts.new((radius * math.cos(2.0 * math.pi * i / segs),
                          radius * math.sin(2.0 * math.pi * i / segs), 0.0)) for i in range(segs)]
    for i in range(segs):
        bm.faces.new((c, ring[i], ring[(i + 1) % segs]))
    return A.mesh_object(name, bm, mat, smooth=True)


def add_celestial_glyph(name, mat, size=0.052, stroke_r=0.011):
    """Crisp 3D arcane celestial star-diamond glyph floating cleanly inside the star ring."""
    strokes = [
        [(0.0, -1.0), (0.0, 1.0)],
        [(-0.62, 0.0), (0.0, 0.72), (0.62, 0.0), (0.0, -0.72), (-0.62, 0.0)],
    ]
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = stroke_r
    cu.bevel_resolution = 2
    cu.use_fill_caps = True
    for poly in strokes:
        sp = cu.splines.new("POLY")
        sp.points.add(len(poly) - 1)
        for i, (lx, ly) in enumerate(poly):
            sp.points[i].co = (lx * size, ly * size, 0.0, 1.0)
    o = A.link(bpy.data.objects.new(name, cu))
    o.data.materials.append(mat)
    return o


def orbital_pos(theta, r_base=0.70, z_amp=0.060):
    """8-fold symmetric undulating 3D orbital curve (peaks at every star node k*45 deg)."""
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
# Main scene construction & seamless 16-frame render loop
# ---------------------------------------------------------------------------
def build_and_render(out_dir, res, samples, frames):
    os.makedirs(out_dir, exist_ok=True)

    sc, dev = A.reset_scene(
        res_x=res, res_y=res, samples=samples,
        transparent_glass=True, max_bounces=8, volume_bounces=2, exposure=0.0,
    )
    A.arcane_world("add")

    # Clean circular face-on astrolabe with gentle 7-deg heroic relief; pulled back so even peak
    # starburst tips stay <= 0.82 of frame radius -> ZERO border clipping!
    # d = 5.56, lens = 92 -> half-width = 1.088 (peak ray at r=0.87 -> 80% of half-frame!)
    A.setup_camera(loc=(0.0, -0.68, 5.52), target=(0.0, 0.0, 0.0), lens=92.0)

    # Focused jewel-box lights + travelling specular wave crest light!
    A.area_light("goldKey", (-2.2, -2.6, 2.8), (0, 0, 0), 115.0, (1.0, 0.72, 0.22), 1.1)
    A.area_light("tealRim", (2.4, -2.0, 2.4), (0, 0, 0), 95.0, (0.08, 0.98, 0.90), 1.0)
    A.area_light("violetBack", (0.2, 2.8, 2.2), (0, 0, 0), 90.0, (0.72, 0.16, 1.0), 1.3)
    wave_light = A.point_light("waveCrestLight", (0.70, 0.0, 0.36), 68.0, (0.25, 0.98, 0.90), 0.04)
    echo_light = A.point_light("waveEchoLight", (-0.70, 0.0, 0.28), 36.0, (1.00, 0.68, 0.18), 0.05)

    # ---- Shared Astrolabe Materials ----
    mat_gold_ring, gold_ring_str = make_astrolabe_ring_mat(
        "astrolabe_gold", COL_GOLD_HOT, COL_GOLD_DEEP, em_strength=0.42,
    )
    mat_violet_ring, violet_ring_str = make_astrolabe_ring_mat(
        "astrolabe_violet", COL_ORCHID_RICH, COL_VIOLET_DEEP, em_strength=0.46,
    )
    mat_outer_halo, _ = make_astrolabe_ring_mat(
        "outer_halo_ring", COL_TEAL_RICH, COL_VIOLET_DEEP, em_strength=0.38,
    )
    mat_spark_gold = A.emissive_material("spark_gold", COL_GOLD_HOT, strength=1.45)
    mat_spark_teal = A.emissive_material("spark_teal", COL_TEAL_HOT, strength=1.55)
    mat_spark_orchid = A.emissive_material("spark_orchid", COL_ORCHID_RICH, strength=1.35)

    # ---- Rotating 8-Fold Symmetric Astrolabe Root ----
    ring_root = A.link(bpy.data.objects.new("constellation_root", None))

    # 1. Secondary zodiacal inner calibration ring (r=0.475) + outer gossamer ring (r=0.790)
    inner_ring = A.add_torus("inner_zodiac", mat_gold_ring, 0.475, 0.010, (0, 0, -0.025), seg=96, rseg=10)
    inner_ring.parent = ring_root
    outer_ring = A.add_torus("outer_gossamer", mat_outer_halo, 0.790, 0.0075, (0, 0, -0.032), seg=112, rseg=10)
    outer_ring.parent = ring_root

    # 16 fine zodiacal tick marks on the inner ring (8-fold symmetric!)
    for k in range(16):
        ang = 2.0 * math.pi * k / 16.0
        r0 = 0.442 if (k % 2 == 0) else 0.456
        r1 = 0.488
        pts = [(r0 * math.cos(ang), r0 * math.sin(ang), -0.022),
               (r1 * math.cos(ang), r1 * math.sin(ang), -0.022)]
        tk = A.add_tube_curve("tick_%02d" % k, mat_gold_ring if k % 2 == 0 else mat_violet_ring, pts,
                              radius=0.0068 if k % 2 == 0 else 0.0050, bevel_res=2)
        tk.parent = ring_root

    # 2. Per-sector undulating gossamer braided ribbons & constellation chords (8 sectors!)
    seg_gold_ctrls = []
    seg_teal_ctrls = []
    chord_ctrls = []
    cross_ctrls = []

    for k in range(N_STARS):
        a0 = 2.0 * math.pi * k / N_STARS
        a1 = 2.0 * math.pi * (k + 1) / N_STARS
        a_mid = 0.5 * (a0 + a1)

        # Distinct rich molten gold braid & electric arcane teal braid!
        m_g, c_g = make_filament_mat("braid_gold_%d" % k, COL_GOLD_HOT, COL_GOLD_RICH, 0.55)
        m_t, c_t = make_filament_mat("braid_teal_%d" % k, COL_TEAL_HOT, COL_TEAL_RICH, 0.52)
        seg_gold_ctrls.append((c_g, a_mid))
        seg_teal_ctrls.append((c_t, a_mid))

        pts_g, pts_t, rad_b = [], [], []
        sub = 18
        for j in range(sub + 1):
            u = j / float(sub)
            th = a0 + (a1 - a0) * u
            r_g = 0.700 + 0.044 * math.sin(2.0 * math.pi * u)
            z_g = 0.060 * math.cos(N_STARS * th) + 0.036 * math.cos(2.0 * math.pi * u)
            r_t = 0.700 - 0.044 * math.sin(2.0 * math.pi * u)
            z_t = 0.060 * math.cos(N_STARS * th) - 0.036 * math.cos(2.0 * math.pi * u)
            pts_g.append((r_g * math.cos(th), r_g * math.sin(th), z_g))
            pts_t.append((r_t * math.cos(th), r_t * math.sin(th), z_t))
            rad_b.append(0.80 + 0.35 * abs(math.cos(math.pi * u)))

        og = A.add_tube_curve("braid_g_%d" % k, m_g, pts_g, radius=0.0092, bevel_res=3, radii=rad_b)
        ot = A.add_tube_curve("braid_t_%d" % k, m_t, pts_t, radius=0.0086, bevel_res=3, radii=rad_b)
        og.parent = ring_root
        ot.parent = ring_root

        # Crisp constellation line joining Star k -> Star k+1
        p0 = orbital_pos(a0)
        p1 = orbital_pos(a1)
        m_ch, c_ch = make_filament_mat("chord_%d" % k, COL_TEAL_HOT, COL_VIOLET_RICH, 0.58)
        chord_ctrls.append((c_ch, a_mid))
        pts_ch = []
        rad_ch = []
        for j in range(9):
            u = j / 8.0
            bow = 1.0 + 0.025 * math.sin(math.pi * u)
            px = (p0[0] + (p1[0] - p0[0]) * u) * bow
            py = (p0[1] + (p1[1] - p0[1]) * u) * bow
            pz = p0[2] + (p1[2] - p0[2]) * u + 0.012 * math.sin(math.pi * u)
            pts_ch.append((px, py, pz))
            rad_ch.append(0.68 + 0.42 * math.sin(math.pi * u))
        och = A.add_tube_curve("chord_%d" % k, m_ch, pts_ch, radius=0.0095, bevel_res=3, radii=rad_ch)
        och.parent = ring_root

        # Delicate royal-violet astrolabe cross-chord skipping 2 stars (r_min = 0.495 -> center open!)
        p2 = orbital_pos(2.0 * math.pi * ((k + 2) % N_STARS) / N_STARS)
        m_cr, c_cr = make_filament_mat("cross_%d" % k, COL_ORCHID_RICH, COL_VIOLET_DEEP, 0.34)
        cross_ctrls.append((c_cr, a0 + math.pi * 0.25))
        pts_cr = [(p0[0] + (p2[0] - p0[0]) * (j / 6.0),
                   p0[1] + (p2[1] - p0[1]) * (j / 6.0),
                   -0.038) for j in range(7)]
        ocr = A.add_tube_curve("cross_%d" % k, m_cr, pts_cr, radius=0.0052, bevel_res=2)
        ocr.parent = ring_root

        # Mid-sector satellite moon bead between stars on the outer gossamer ring
        moon = A.add_sphere("moon_%d" % k, m_t, radius=0.018,
                            loc=(0.790 * math.cos(a_mid), 0.790 * math.sin(a_mid), -0.020), segs=12)
        moon.parent = ring_root

    # 3. 8 Jewel-Like 3D Star-Glyph Nodes (Star Crystal + Gold Bezel + Starburst Flare + Arcane Rune)
    star_nodes = []
    for k in range(N_STARS):
        ang = 2.0 * math.pi * k / N_STARS
        sx, sy, sz = orbital_pos(ang)

        spiv = A.link(bpy.data.objects.new("star_piv_%d" % k, None))
        spiv.location = (sx, sy, sz)
        spiv.rotation_euler = (0.0, 0.0, ang)
        spiv.parent = ring_root

        m_star, star_ctrl = make_star_crystal_mat("star_mat_%d" % k)
        star_mesh = add_star_octahedron("star_crys_%d" % k, m_star, outer_r=0.098, diag_r=0.056, waist_r=0.026, z_h=0.048)
        star_mesh.parent = spiv

        m_ray, ray_ctrl = make_filament_mat("ray_mat_%d" % k, A.PALETTE["hot_white"], COL_GOLD_HOT, 1.5)
        ray_mesh = add_starburst_rays("star_ray_%d" % k, m_ray, ray_len=0.128, ray_w=0.011)
        ray_mesh.parent = spiv

        bez = A.add_torus("star_bez_%d" % k, mat_gold_ring, 0.056, 0.009, (0, 0, -0.008), seg=36, rseg=8)
        bez.parent = spiv

        m_halo, halo_col_in, halo_a_in = make_star_halo_mat("star_halo_%d" % k)
        halo_disc = add_halo_disc("star_halo_%d" % k, m_halo, radius=0.140, segs=32)
        halo_disc.location = (0.0, 0.0, -0.024)
        halo_disc.parent = spiv

        # Crisp miniature 3D arcane rune sigil floating cleanly in the channel r=0.562!
        rpiv = A.link(bpy.data.objects.new("glyph_piv_%d" % k, None))
        rpiv.location = (0.562 * math.cos(ang), 0.562 * math.sin(ang), 0.014)
        rpiv.rotation_euler = (0.0, 0.0, ang - math.pi * 0.5)
        rpiv.parent = ring_root

        m_rune, rune_ctrl = make_filament_mat("glyph_mat_%d" % k, COL_GOLD_HOT, COL_ORCHID_RICH, 0.85)
        rune_mesh = add_celestial_glyph("glyph_%d" % k, m_rune, size=0.052, stroke_r=0.0115)
        rune_mesh.parent = rpiv

        star_nodes.append({
            "ang": ang,
            "star_mesh": star_mesh,
            "ray_mesh": ray_mesh,
            "star_ctrl": star_ctrl,
            "ray_ctrl": ray_ctrl,
            "halo_col": halo_col_in,
            "halo_a": halo_a_in,
            "rune_ctrl": rune_ctrl,
            "rpiv": rpiv,
        })

    # ---- Drifting 3D Starfield Dust (8-fold symmetric orbital dust + stationary harmonic twinkle) ----
    rng = random.Random(808)
    orb_dust_seeds = []
    for i in range(7):
        orb_dust_seeds.append({
            "r": rng.uniform(0.45, 0.83),
            "a": rng.uniform(0.0, 2.0 * math.pi / N_STARS),
            "z": rng.uniform(-0.18, 0.22),
            "size": rng.uniform(0.010, 0.020),
            "phase": rng.random() * 2.0 * math.pi,
            "freq": rng.choice((1, 2)),
            "col": i % 3,
        })
    bg_dust_seeds = []
    for i in range(20):
        rr = rng.uniform(0.22, 0.42) if i < 6 else rng.uniform(0.47, 0.82)
        bg_dust_seeds.append({
            "r": rr,
            "a": rng.uniform(0.0, 2.0 * math.pi),
            "z": rng.uniform(-0.22, 0.24),
            "bob": rng.uniform(0.012, 0.030),
            "size": rng.uniform(0.007, 0.014) if i < 6 else rng.uniform(0.010, 0.018),
            "phase": rng.random() * 2.0 * math.pi,
            "col": i % 3,
        })

    dyn_sparks = []

    def configure_frame(f):
        while dyn_sparks:
            remove_obj(dyn_sparks.pop())

        t = f / float(LOOP_FRAMES)
        rot_z = (2.0 * math.pi / N_STARS) * t   # 0 -> +45 deg (exact 8-fold seamless!)
        wave_ang = 2.0 * math.pi * t            # 0 -> 360 deg travelling wave

        ring_root.rotation_euler = (0.0, 0.0, rot_z)

        wave_light.location = (0.70 * math.cos(wave_ang), 0.70 * math.sin(wave_ang), 0.36)
        echo_light.location = (0.70 * math.cos(wave_ang + math.pi), 0.70 * math.sin(wave_ang + math.pi), 0.28)

        # High-contrast travelling wave: resting deep royal violet/orchid -> rising arcane teal -> blazing gold!
        for nd in star_nodes:
            w_ang = nd["ang"] + rot_z
            crest = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 3.2
            shoulder = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 1.4
            echo = (0.5 + 0.5 * math.cos(w_ang - wave_ang + math.pi)) ** 2.6

            # Color progression: resting amethyst-orchid -> shoulder electric teal -> crest molten gold!
            edge_c = lerp_col(COL_VIOLET_RICH, COL_TEAL_HOT, shoulder)
            edge_c = lerp_col(edge_c, COL_GOLD_HOT, crest)
            core_c = lerp_col(COL_ORCHID_RICH, COL_TEAL_HOT, shoulder)
            core_c = lerp_col(core_c, A.PALETTE["hot_white"], crest * 0.85)

            nd["star_ctrl"]["core_col"].default_value = (*core_c, 1.0)
            nd["star_ctrl"]["edge_col"].default_value = (*edge_c, 1.0)
            nd["star_ctrl"]["base_col"].default_value = (*edge_c, 1.0)
            nd["star_ctrl"]["strength"].default_value = 0.52 + 1.45 * crest + 0.35 * shoulder + 0.28 * echo

            s_sc = 0.84 + 0.38 * crest + 0.08 * echo
            nd["star_mesh"].scale = (s_sc, s_sc, s_sc)

            # Starburst rays stay tucked on resting stars and blaze outward right at the wave crest!
            r_sc = 0.12 + 1.05 * crest + 0.16 * echo
            nd["ray_mesh"].scale = (r_sc, r_sc, r_sc)
            ray_col = lerp_col(COL_TEAL_HOT, COL_GOLD_HOT, crest)
            nd["ray_ctrl"]["col_a"].default_value = (*core_c, 1.0)
            nd["ray_ctrl"]["col_b"].default_value = (*ray_col, 1.0)
            nd["ray_ctrl"]["strength"].default_value = 0.15 + 1.85 * crest + 0.25 * echo

            nd["halo_col"].default_value = (*edge_c, 1.0)
            nd["halo_a"].default_value = 0.12 + 0.52 * crest + 0.14 * echo

            # Paired arcane runes alternate rich orchid -> molten gold as the wave sweeps past!
            rune_a = lerp_col(COL_ORCHID_RICH, COL_GOLD_HOT, min(1.0, 0.20 + 0.80 * crest))
            rune_b = lerp_col(COL_VIOLET_DEEP, COL_TEAL_RICH, shoulder)
            nd["rune_ctrl"]["col_a"].default_value = (*rune_a, 1.0)
            nd["rune_ctrl"]["col_b"].default_value = (*rune_b, 1.0)
            nd["rune_ctrl"]["strength"].default_value = 0.58 + 0.92 * crest + 0.22 * echo
            g_sc = 0.94 + 0.15 * crest
            nd["rpiv"].scale = (g_sc, g_sc, g_sc)

        # Distinct gold & teal braided filaments brighten sequentially as wave zips past!
        for c_g, a_mid in seg_gold_ctrls:
            w_ang = a_mid + rot_z
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.4
            c_g["strength"].default_value = 0.38 + 0.85 * cr
            c_g["col_a"].default_value = (*lerp_col(COL_GOLD_RICH, COL_GOLD_HOT, cr), 1.0)

        for c_t, a_mid in seg_teal_ctrls:
            w_ang = a_mid + rot_z
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.4
            c_t["strength"].default_value = 0.34 + 0.88 * cr
            c_t["col_a"].default_value = (*lerp_col(COL_TEAL_RICH, COL_TEAL_HOT, cr), 1.0)

        for c_ch, a_mid in chord_ctrls:
            w_ang = a_mid + rot_z
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.8
            c_ch["strength"].default_value = 0.28 + 1.05 * cr
            c_ch["col_a"].default_value = (*lerp_col(COL_ORCHID_RICH, COL_TEAL_HOT, cr), 1.0)
            c_ch["col_b"].default_value = (*lerp_col(COL_VIOLET_DEEP, COL_GOLD_HOT, cr), 1.0)

        for c_cr, a_mid in cross_ctrls:
            w_ang = a_mid + rot_z
            cr = (0.5 + 0.5 * math.cos(w_ang - wave_ang)) ** 2.0
            c_cr["strength"].default_value = 0.22 + 0.48 * cr

        breath = 1.0 + 0.12 * math.sin(2.0 * math.pi * t)
        gold_ring_str.default_value = 0.44 * breath
        violet_ring_str.default_value = 0.46 * breath

        # Build seamless 3D starfield dust clouds
        buckets = [[], [], []]
        for s in orb_dust_seeds:
            for k in range(N_STARS):
                w_ang = s["a"] + 2.0 * math.pi * k / N_STARS + rot_z
                tw = 0.35 + 0.65 * (0.5 + 0.5 * math.cos(s["freq"] * (w_ang - wave_ang) + s["phase"]))
                rad = s["size"] * tw
                zz = s["z"] + 0.025 * math.sin(w_ang - wave_ang + s["phase"])
                buckets[s["col"]].append((s["r"] * math.cos(w_ang), s["r"] * math.sin(w_ang), zz, rad))

        for s in bg_dust_seeds:
            tw = 0.30 + 0.70 * (0.5 + 0.5 * math.sin(2.0 * math.pi * t + s["phase"]))
            rad = s["size"] * tw
            zz = s["z"] + s["bob"] * math.cos(2.0 * math.pi * t + s["phase"])
            buckets[s["col"]].append((s["r"] * math.cos(s["a"]), s["r"] * math.sin(s["a"]), zz, rad))

        mats = (mat_spark_gold, mat_spark_teal, mat_spark_orchid)
        for ci, items in enumerate(buckets):
            if items:
                dyn_sparks.append(A.add_spark_cloud("dust_%d" % ci, mats[ci], items))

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
