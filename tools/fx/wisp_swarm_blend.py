"""Wuber Arcane FX Pack — Item 5: Wisp Swarm (Round 2, 16-frame seamless ADD loop).

A lively 3D swarm of 7 distinct glowing arcane spirits of varied sizes, colours,
and orbital speeds (swooping inward into a bright swirl then scattering outward
in a 100% periodic 16-frame loop):
- Big luminous blazing spherical core heads + plush multi-layer soft spherical halos
- Short-to-medium, plush, wide-to-dust tapering comet tails (bright near head,
  dissolving smoothly into luminous stardust — zero tangled wire loops!)
- Rich Wuber colour variety across arcane teal, royal violet/orchid, warm gold,
  and vivid fel-emerald highlights
- 76 fading sparkling stardust motes trailing seamlessly behind the spirits

Usage:
    blender --background --factory-startup --python tools/fx/wisp_swarm_blend.py -- \\
        <OUTDIR> [res] [samples] [--only-frame N]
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

FRAMES = 16
TWO_PI = 2.0 * math.pi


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
    out_dir = pos[0] if len(pos) > 0 else "out_wisp_swarm"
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
# 7 Distinct Glowing Spirit Wisps (varied sizes, colours & integer harmonic speeds)
# Rich Wuber palette: arcane teal, warm gold, royal violet/orchid, fel-emerald accents!
# ---------------------------------------------------------------------------
WISP_SPECS = [
    # 1. Hero Arcane Teal spirit (large plush head, graceful wide comet tail)
    dict(
        theme="teal", radius=0.70, base_ang=0.25, speed=1, z_tilt=0.96,
        depth_amp=0.58, depth_freq=1, depth_ph=0.4,
        liss_x=0.12, liss_z=0.11, liss_freq=2, liss_ph=0.3,
        pulse_ph=0.0, core_r=0.062, trail_span=0.24 * TWO_PI,
        wave_amp=0.032, wave_k=2.2, wave_n=2, star_glint=True,
    ),
    # 2. Hero Warm Burnished Gold spirit (radiant star-wisp)
    dict(
        theme="gold", radius=0.62, base_ang=1.42, speed=1, z_tilt=0.94,
        depth_amp=0.64, depth_freq=2, depth_ph=1.7,
        liss_x=0.13, liss_z=0.12, liss_freq=2, liss_ph=2.1,
        pulse_ph=0.9, core_r=0.058, trail_span=0.23 * TWO_PI,
        wave_amp=0.030, wave_k=2.4, wave_n=2, star_glint=True,
    ),
    # 3. Hero Royal Violet / Electric Orchid spirit
    dict(
        theme="orchid", radius=0.68, base_ang=2.58, speed=1, z_tilt=0.98,
        depth_amp=0.60, depth_freq=1, depth_ph=3.1,
        liss_x=0.14, liss_z=0.12, liss_freq=2, liss_ph=4.0,
        pulse_ph=1.8, core_r=0.056, trail_span=0.24 * TWO_PI,
        wave_amp=0.032, wave_k=2.2, wave_n=2, star_glint=True,
    ),
    # 4. Medium Vivid Fel-Emerald highlight spirit (counter-swooping!)
    dict(
        theme="fel", radius=0.56, base_ang=3.75, speed=-1, z_tilt=1.02,
        depth_amp=0.66, depth_freq=2, depth_ph=4.6,
        liss_x=0.16, liss_z=0.14, liss_freq=2, liss_ph=1.2,
        pulse_ph=2.6, core_r=0.050, trail_span=0.22 * TWO_PI,
        wave_amp=0.028, wave_k=2.5, wave_n=2, star_glint=True,
    ),
    # 5. Medium-Small Swift Arcane Teal darting spirit (faster 2-orbit harmonic!)
    dict(
        theme="teal", radius=0.46, base_ang=4.90, speed=2, z_tilt=0.92,
        depth_amp=0.52, depth_freq=2, depth_ph=0.8,
        liss_x=0.14, liss_z=0.15, liss_freq=1, liss_ph=3.2,
        pulse_ph=3.5, core_r=0.044, trail_span=0.18 * TWO_PI,
        wave_amp=0.024, wave_k=2.0, wave_n=2, star_glint=False,
    ),
    # 6. Small-Medium Royal Violet / Magenta fairy-wisp
    dict(
        theme="orchid", radius=0.42, base_ang=5.85, speed=-1, z_tilt=1.04,
        depth_amp=0.56, depth_freq=1, depth_ph=2.2,
        liss_x=0.17, liss_z=0.16, liss_freq=3, liss_ph=5.0,
        pulse_ph=4.4, core_r=0.042, trail_span=0.20 * TWO_PI,
        wave_amp=0.026, wave_k=2.4, wave_n=3, star_glint=False,
    ),
    # 7. Small Energetic Fel-Lime / Gold inner dancer (brisk 2-orbit inner swirl)
    dict(
        theme="fel", radius=0.30, base_ang=0.85, speed=2, z_tilt=0.96,
        depth_amp=0.48, depth_freq=3, depth_ph=3.8,
        liss_x=0.15, liss_z=0.14, liss_freq=1, liss_ph=1.9,
        pulse_ph=5.2, core_r=0.038, trail_span=0.17 * TWO_PI,
        wave_amp=0.022, wave_k=2.0, wave_n=2, star_glint=False,
    ),
]


def swarm_pulse(u):
    """Dynamic swarm choreography: swoop inward into tight glowing cluster -> scatter wide (f=6..8) -> inward."""
    return 0.70 + 0.30 * math.sin(u - 0.785398)


def wisp_pos(spec, u):
    """Exact 100%-periodic 3D spirit orbit at loop phase u in [0, 2*pi)."""
    mod = swarm_pulse(u) * (1.0 + 0.13 * math.sin(u + spec["pulse_ph"]))
    r = spec["radius"] * mod
    ang = spec["base_ang"] + spec["speed"] * u + 0.22 * math.sin(2.0 * u + spec["liss_ph"])
    x = r * math.cos(ang) + spec["liss_x"] * mod * math.cos(spec["liss_freq"] * u + spec["liss_ph"])
    z = r * math.sin(ang) * spec["z_tilt"] + spec["liss_z"] * mod * math.sin(
        (spec["liss_freq"] + 1) * u + spec["liss_ph"] * 0.7
    )
    y = spec["depth_amp"] * math.sin(spec["depth_freq"] * u + spec["depth_ph"])

    # Clean radial containment ceiling so plush halos never clip cell edges!
    rr = math.hypot(x, z)
    if rr > 0.86:
        scale = 0.86 / rr
        x *= scale
        z *= scale
    return (x, y, z)


def wisp_comet_points(spec, theta, n_pts=36):
    """Sample a short-to-medium, plush wide-to-dust tapering comet tail behind the spirit head."""
    pts = []
    radii_core = []
    radii_plush = []
    # Scale span inversely for 2x-speed wisps so all trails stay gracefully compact & tangle-free!
    span = spec["trail_span"] / max(1, abs(spec["speed"]) * 0.75)
    for i in range(n_pts):
        t = i / (n_pts - 1)  # 0 at head -> 1 at dissolved tail tip
        u = theta - span * t
        px, py, pz = wisp_pos(spec, u)
        eps = 0.015
        nx, ny, nz = wisp_pos(spec, u + eps)
        tx, ty, tz = nx - px, ny - py, nz - pz
        tlen = math.sqrt(tx * tx + ty * ty + tz * tz) + 1e-6
        tx, ty, tz = tx / tlen, ty / tlen, tz / tlen
        perp_x, perp_z = -tz, tx
        plen = math.hypot(perp_x, perp_z) + 1e-6
        perp_x /= plen
        perp_z /= plen
        # Gentle organic flame flutter growing softly toward the dissolving tail tip
        env_w = (t ** 1.1) * (1.0 - 0.15 * t)
        wave = spec["wave_amp"] * env_w * math.sin(
            spec["wave_k"] * TWO_PI * t - spec["wave_n"] * theta + spec["pulse_ph"]
        )
        wave_y = spec["wave_amp"] * 0.65 * env_w * math.cos(
            spec["wave_k"] * TWO_PI * t - spec["wave_n"] * theta + spec["depth_ph"]
        )
        wx = px + perp_x * wave
        wy = py + wave_y
        wz = pz + perp_z * wave
        rr = math.hypot(wx, wz)
        if rr > 0.89:
            sc = 0.89 / rr
            wx *= sc
            wz *= sc
        pts.append((wx, wy, wz))

        # Plush wide teardrop comet taper: fat & velvety behind head, rapidly tapering to fine dust!
        radii_core.append(max(0.02, ((1.0 - t) ** 1.75)))
        radii_plush.append(max(0.03, ((1.0 - t) ** 1.35) * (0.90 + 0.10 * math.cos(t * 9.0 - theta * 2.0))))
    return pts, radii_core, radii_plush


# ---------------------------------------------------------------------------
# Shaders: plush spherical halos & wide-to-dust tapering comet tails
# ---------------------------------------------------------------------------
def comet_tail_material(name, col_head, col_mid, col_tail, strength=1.8,
                        power_u=2.6, radial_power=2.2, noise_amp=0.42, is_plush=False):
    """Soft wide tapering comet tail shader dissolving cleanly from head (UV.x=0) into stardust (UV.x=1)."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["UV"], sep.inputs["Vector"])

    inv_u = nt.nodes.new("ShaderNodeMath")
    inv_u.operation = "SUBTRACT"
    inv_u.inputs[0].default_value = 1.0
    nt.links.new(sep.outputs["X"], inv_u.inputs[1])
    cl_u = nt.nodes.new("ShaderNodeClamp")
    nt.links.new(inv_u.outputs["Value"], cl_u.inputs["Value"])

    u_pow = nt.nodes.new("ShaderNodeMath")
    u_pow.operation = "POWER"
    u_pow.inputs[1].default_value = power_u
    nt.links.new(cl_u.outputs["Result"], u_pow.inputs[0])

    # Seamless circular phase vector (cos(theta), sin(theta)) for living comet-dust vapor
    phase_node = nt.nodes.new("ShaderNodeCombineXYZ")
    phase_node.name = "loop_phase_vec"
    phase_node.inputs["X"].default_value = 0.0
    phase_node.inputs["Y"].default_value = 0.85
    phase_node.inputs["Z"].default_value = 0.0

    u_sc = nt.nodes.new("ShaderNodeMath")
    u_sc.operation = "MULTIPLY"
    u_sc.inputs[1].default_value = 5.0
    nt.links.new(sep.outputs["X"], u_sc.inputs[0])

    v_sc = nt.nodes.new("ShaderNodeMath")
    v_sc.operation = "MULTIPLY"
    v_sc.inputs[1].default_value = 2.0
    nt.links.new(sep.outputs["Y"], v_sc.inputs[0])

    uv_vec = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(u_sc.outputs["Value"], uv_vec.inputs["X"])
    nt.links.new(v_sc.outputs["Value"], uv_vec.inputs["Y"])

    vec_add = nt.nodes.new("ShaderNodeVectorMath")
    vec_add.operation = "ADD"
    nt.links.new(uv_vec.outputs["Vector"], vec_add.inputs[0])
    nt.links.new(phase_node.outputs["Vector"], vec_add.inputs[1])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "3D"
    noise.inputs["Scale"].default_value = 2.2
    noise.inputs["Detail"].default_value = 4.5
    noise.inputs["Roughness"].default_value = 0.62
    noise.inputs["Distortion"].default_value = 1.2
    nt.links.new(vec_add.outputs["Vector"], noise.inputs["Vector"])

    n_mr = nt.nodes.new("ShaderNodeMapRange")
    n_mr.clamp = True
    n_mr.inputs["From Min"].default_value = 0.22
    n_mr.inputs["From Max"].default_value = 0.85
    n_mr.inputs["To Min"].default_value = max(0.15, 1.0 - noise_amp)
    n_mr.inputs["To Max"].default_value = 1.0 + noise_amp * 0.75
    nt.links.new(noise.outputs["Fac"], n_mr.inputs["Value"])

    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "B_SPLINE"
    cr.color_ramp.elements[0].position = 0.0
    cr.color_ramp.elements[0].color = (*col_head, 1.0)
    e1 = cr.color_ramp.elements.new(0.26)
    e1.color = (*col_mid, 1.0)
    cr.color_ramp.elements[-1].position = 0.80
    cr.color_ramp.elements[-1].color = (*col_tail, 1.0)
    nt.links.new(sep.outputs["X"], cr.inputs["Fac"])

    # Very soft plush radial falloff so tails NEVER look like hard plastic wires!
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    inv_f = nt.nodes.new("ShaderNodeMath")
    inv_f.operation = "SUBTRACT"
    inv_f.inputs[0].default_value = 1.0
    nt.links.new(lw.outputs["Facing"], inv_f.inputs[1])
    f_pow = nt.nodes.new("ShaderNodeMath")
    f_pow.operation = "POWER"
    f_pow.inputs[1].default_value = radial_power
    nt.links.new(inv_f.outputs["Value"], f_pow.inputs[0])

    # Intensity = strength * u_pow * noise * f_pow
    em_m1 = nt.nodes.new("ShaderNodeMath")
    em_m1.operation = "MULTIPLY"
    nt.links.new(u_pow.outputs["Value"], em_m1.inputs[0])
    nt.links.new(n_mr.outputs["Result"], em_m1.inputs[1])

    em_m2 = nt.nodes.new("ShaderNodeMath")
    em_m2.operation = "MULTIPLY"
    nt.links.new(em_m1.outputs["Value"], em_m2.inputs[0])
    nt.links.new(f_pow.outputs["Value"], em_m2.inputs[1])

    em_str = nt.nodes.new("ShaderNodeMath")
    em_str.operation = "MULTIPLY"
    em_str.inputs[1].default_value = strength
    nt.links.new(em_m2.outputs["Value"], em_str.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(cr.outputs["Color"], em.inputs["Color"])
    nt.links.new(em_str.outputs["Value"], em.inputs["Strength"])

    # Pure additive transparent mix -> overlapping comet tails glow like luminous stardust clouds!
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    add_s = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(trans.outputs["BSDF"], add_s.inputs[0])
    nt.links.new(em.outputs["Emission"], add_s.inputs[1])
    nt.links.new(add_s.outputs["Shader"], out.inputs["Surface"])

    return m, phase_node


def plush_halo_material(name, color, strength=1.2, falloff=3.0):
    """Velvety additive spherical spirit halo (transparent center-peaked glow, zero hard rim!)."""
    m = bpy.data.materials.new(name)
    nt = A._ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(lw.outputs["Facing"], inv.inputs[1])
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = falloff
    nt.links.new(inv.outputs["Value"], pw.inputs[0])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = strength
    nt.links.new(pw.outputs["Value"], mul.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*color, 1.0)
    nt.links.new(mul.outputs["Value"], em.inputs["Strength"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    add_s = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(trans.outputs["BSDF"], add_s.inputs[0])
    nt.links.new(em.outputs["Emission"], add_s.inputs[1])
    nt.links.new(add_s.outputs["Shader"], out.inputs["Surface"])
    return m


def build_uv_tapered_comet(name, mat, points, base_radius, radii, rseg=12):
    """Build a parallel-transport 3D comet plume mesh with exact UV.x = 0 (head) -> 1 (tail tip)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n = len(points)
    if n < 2:
        return A.mesh_object(name, bm, mat, smooth=True)

    tans = []
    for i in range(n):
        p0 = points[max(0, i - 1)]
        p1 = points[min(n - 1, i + 1)]
        dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
        d = math.sqrt(dx * dx + dy * dy + dz * dz) + 1e-8
        tans.append((dx / d, dy / d, dz / d))

    tx, ty, tz = tans[0]
    ref = (0.0, 1.0, 0.0) if abs(ty) < 0.85 else (1.0, 0.0, 0.0)
    nx = ty * ref[2] - tz * ref[1]
    ny = tz * ref[0] - tx * ref[2]
    nz = tx * ref[1] - ty * ref[0]
    nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    nx, ny, nz = nx / nl, ny / nl, nz / nl

    rings, u_vals = [], []
    for i in range(n):
        tx, ty, tz = tans[i]
        dot = nx * tx + ny * ty + nz * tz
        nx -= dot * tx
        ny -= dot * ty
        nz -= dot * tz
        nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
        nx, ny, nz = nx / nl, ny / nl, nz / nl
        bx = ty * nz - tz * ny
        by = tz * nx - tx * nz
        bz = tx * ny - ty * nx

        px, py, pz = points[i]
        rr = base_radius * radii[i]
        ring = []
        for j in range(rseg):
            ang = TWO_PI * j / rseg
            ca, sa = math.cos(ang), math.sin(ang)
            ring.append(bm.verts.new((
                px + rr * (ca * nx + sa * bx),
                py + rr * (ca * ny + sa * by),
                pz + rr * (ca * nz + sa * bz),
            )))
        rings.append(ring)
        u_vals.append(i / (n - 1))

    for i in range(n - 1):
        u0, u1 = u_vals[i], u_vals[i + 1]
        for j in range(rseg):
            nj = (j + 1) % rseg
            v0, v1 = j / rseg, (j + 1) / rseg
            f = bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][nj], rings[i][nj]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    return A.mesh_object(name, bm, mat, smooth=True)


def build_four_point_glint(name, mat, glints):
    """Crisp 3D 4-point star sparkles [(x, y, z, r), ...] for spirit head catchlights."""
    bm = bmesh.new()
    for x, y, z, r in glints:
        if r <= 1e-5:
            continue
        t = r * 0.19
        dy = r * 0.18
        cf = bm.verts.new((x, y - dy, z))
        cb = bm.verts.new((x, y + dy, z))
        ring = [
            bm.verts.new((x + r * 1.85, y, z)),
            bm.verts.new((x + t, y, z + t)),
            bm.verts.new((x, y, z + r * 1.85)),
            bm.verts.new((x - t, y, z + t)),
            bm.verts.new((x - r * 1.85, y, z)),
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
# 76 Seamless Periodic Fading Stardust Sparks Trailing Behind Each Wisp
# ---------------------------------------------------------------------------
def init_trailing_sparks(count=76):
    rng = random.Random(6632)
    sparks = []
    for i in range(count):
        wisp_idx = i % len(WISP_SPECS)
        spec = WISP_SPECS[wisp_idx]
        # Spawned along the wisp's wake with cyclic age in [0, 1) -> 100% seamless loop!
        birth = rng.uniform(0.0, 1.0)
        cycles = 2 if i % 2 == 0 else 1  # integer cycles per 16 frames -> exact wrap!
        drift_ang = rng.uniform(0.0, TWO_PI)
        drift_spd = rng.uniform(0.08, 0.24)
        drift_y = rng.uniform(-0.18, 0.18)
        size = rng.uniform(0.013, 0.029)
        tw_ph = rng.uniform(0.0, TWO_PI)
        tw_n = rng.choice([2, 3])
        # Mostly parent spirit theme + golden star-dust accents!
        theme = "gold" if (i % 5 == 0) else spec["theme"]
        sparks.append(dict(
            wisp_idx=wisp_idx,
            birth=birth,
            cycles=cycles,
            dx=math.cos(drift_ang) * drift_spd,
            dy=drift_y,
            dz=math.sin(drift_ang) * drift_spd,
            size=size,
            tw_ph=tw_ph,
            tw_n=tw_n,
            theme=theme,
        ))
    return sparks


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

    sc, dev = A.reset_scene(
        res_x=res,
        res_y=res,
        samples=samples,
        transparent_glass=True,
        max_bounces=8,
        volume_bounces=2,
        exposure=0.0,
    )
    A.arcane_world("add")

    # Crisp 3D framing with delicate depth of field so spirits pop at 80x80 with generous margin!
    A.setup_camera((0.0, -5.25, 0.30), (0.0, 0.0, 0.0), lens=80.0, dof_dist=5.25, fstop=2.2)

    # Four rich Wuber spirit colour palettes (arcane teal, warm gold, royal orchid, fel emerald)
    THEMES = dict(
        teal=dict(
            core=((0.90, 1.00, 1.00), (0.02, 0.94, 0.98)),
            halo_in=(0.02, 0.92, 0.98),
            halo_out=(0.06, 0.55, 0.95),
            tail_c=((0.68, 1.00, 1.00), (0.02, 0.92, 0.98), (0.35, 0.12, 0.95)),
            tail_p=((0.02, 0.88, 0.96), (0.08, 0.48, 0.92), (0.42, 0.06, 0.88)),
            spark=(0.08, 0.98, 1.00),
            glint=(0.80, 1.00, 1.00),
        ),
        gold=dict(
            core=((1.00, 0.98, 0.86), (1.00, 0.72, 0.08)),
            halo_in=(1.00, 0.70, 0.06),
            halo_out=(0.95, 0.42, 0.04),
            tail_c=((1.00, 0.92, 0.55), (1.00, 0.68, 0.06), (0.85, 0.22, 0.78)),
            tail_p=((1.00, 0.64, 0.08), (0.92, 0.36, 0.22), (0.52, 0.08, 0.88)),
            spark=(1.00, 0.78, 0.12),
            glint=(1.00, 0.94, 0.68),
        ),
        orchid=dict(
            core=((1.00, 0.92, 1.00), (0.94, 0.18, 1.00)),
            halo_in=(0.88, 0.14, 1.00),
            halo_out=(0.44, 0.06, 0.96),
            tail_c=((1.00, 0.74, 1.00), (0.92, 0.16, 1.00), (0.36, 0.08, 0.94)),
            tail_p=((0.84, 0.14, 1.00), (0.48, 0.06, 0.94), (0.08, 0.52, 0.88)),
            spark=(0.96, 0.24, 1.00),
            glint=(1.00, 0.80, 1.00),
        ),
        fel=dict(
            core=((0.94, 1.00, 0.84), (0.08, 1.00, 0.14)),
            halo_in=(0.05, 0.98, 0.12),
            halo_out=(0.02, 0.74, 0.22),
            tail_c=((0.74, 1.00, 0.36), (0.04, 0.98, 0.12), (0.02, 0.62, 0.48)),
            tail_p=((0.06, 0.92, 0.16), (0.02, 0.66, 0.34), (0.18, 0.10, 0.78)),
            spark=(0.18, 1.00, 0.22),
            glint=(0.84, 1.00, 0.68),
        ),
    )

    mats = {}
    phase_nodes = []
    for tname, cfg in THEMES.items():
        m_core = A.emissive_material(
            "core_" + tname, color=cfg["core"][0], strength=3.1,
            rim_color=cfg["core"][1], rim_strength=1.7,
        )
        m_hin = plush_halo_material("halo_in_" + tname, cfg["halo_in"], strength=1.75, falloff=3.4)
        m_hout = plush_halo_material("halo_out_" + tname, cfg["halo_out"], strength=0.68, falloff=4.2)
        m_tc, p_tc = comet_tail_material(
            "tail_c_" + tname, cfg["tail_c"][0], cfg["tail_c"][1], cfg["tail_c"][2],
            strength=2.25, power_u=2.3, radial_power=1.8, noise_amp=0.35, is_plush=False,
        )
        m_tp, p_tp = comet_tail_material(
            "tail_p_" + tname, cfg["tail_p"][0], cfg["tail_p"][1], cfg["tail_p"][2],
            strength=1.28, power_u=1.95, radial_power=2.5, noise_amp=0.52, is_plush=True,
        )
        m_sp = A.emissive_material("spark_" + tname, cfg["spark"], strength=2.7)
        m_gl = A.emissive_material("glint_" + tname, cfg["glint"], strength=3.0)
        mats[tname] = dict(core=m_core, hin=m_hin, hout=m_hout, tc=m_tc, tp=m_tp, sp=m_sp, gl=m_gl)
        phase_nodes.extend([p_tc, p_tp])

    sparks = init_trailing_sparks(76)

    print(
        "wisp_swarm(R2): device=%s res=%d samples=%d frames=%d" % (dev, res, samples, len(frames)),
        flush=True,
    )

    with A.GPUSlot(2):
        for f in frames:
            t_f = time.time()
            theta = TWO_PI * f / FRAMES
            dynamic_objs = []

            cx_ph = 0.85 * math.cos(theta)
            cz_ph = 0.85 * math.sin(theta)
            for pnode in phase_nodes:
                pnode.inputs["Y"].default_value = cx_ph
                pnode.inputs["Z"].default_value = cz_ph

            glints_by_theme = {t: [] for t in THEMES}
            for k, spec in enumerate(WISP_SPECS):
                hx, hy, hz = wisp_pos(spec, theta)
                tname = spec["theme"]
                mt = mats[tname]

                beat = 1.0 + 0.13 * math.sin(2.0 * theta + spec["pulse_ph"])
                cr = spec["core_r"] * beat

                # 1. Big luminous blazing spherical core head
                dynamic_objs.append(A.add_sphere("wisp_core_%d" % k, mt["core"], cr, loc=(hx, hy, hz), segs=22))
                # 2. Plush velvety twin-layer spherical spirit halo
                dynamic_objs.append(A.add_sphere("wisp_hin_%d" % k, mt["hin"], cr * 2.15, loc=(hx, hy, hz), segs=22))
                dynamic_objs.append(A.add_sphere("wisp_hout_%d" % k, mt["hout"], cr * 3.35, loc=(hx, hy, hz), segs=20))

                # 3. Crisp 4-point catchlight on the 4 hero spirits
                if spec["star_glint"]:
                    gl_r = cr * 1.28 * (0.85 + 0.25 * math.sin(2.0 * theta + k))
                    glints_by_theme[tname].append((hx, hy - cr * 0.75, hz, gl_r))

                # 4. Short-to-medium, wide-to-dust plush tapering comet tail
                t_pts, r_core, r_plush = wisp_comet_points(spec, theta, n_pts=36)
                dynamic_objs.append(
                    build_uv_tapered_comet("wisp_tc_%d" % k, mt["tc"], t_pts, cr * 0.78, r_core, rseg=12)
                )
                dynamic_objs.append(
                    build_uv_tapered_comet("wisp_tp_%d" % k, mt["tp"], t_pts, cr * 1.68, r_plush, rseg=12)
                )

            for tname, g_list in glints_by_theme.items():
                if g_list:
                    dynamic_objs.append(build_four_point_glint("glints_" + tname, mats[tname]["gl"], g_list))

            # 76 Fading sparkling stardust particles trailing behind the wisps (100% periodic!)
            buckets = {t: [] for t in THEMES}
            t_norm = f / float(FRAMES)
            for sp in sparks:
                age = ((t_norm * sp["cycles"]) - sp["birth"]) % 1.0
                if sp["cycles"] == 2:
                    half_idx = int((t_norm * 2.0 - sp["birth"]) // 1.0) % 2
                    spawn_u = TWO_PI * ((sp["birth"] + half_idx) * 0.5)
                else:
                    spawn_u = TWO_PI * sp["birth"]
                sx, sy, sz = wisp_pos(WISP_SPECS[sp["wisp_idx"]], spawn_u)
                drift = age ** 0.85
                px = sx + sp["dx"] * drift
                py = sy + sp["dy"] * drift
                pz = sz + sp["dz"] * drift
                rr = math.hypot(px, pz)
                if rr > 0.90:
                    sc_r = 0.90 / rr
                    px *= sc_r
                    pz *= sc_r
                env = smoothstep(0.0, 0.10, age) * ((1.0 - age) ** 1.35)
                tw = 0.55 + 0.45 * math.sin(sp["tw_ph"] + sp["tw_n"] * theta)
                rad = sp["size"] * env * tw
                if rad > 0.002:
                    buckets[sp["theme"]].append((px, py, pz, rad))

            for tname, items in buckets.items():
                if items:
                    dynamic_objs.append(A.add_spark_cloud("sparks_" + tname, mats[tname]["sp"], items))

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("wisp_swarm(R2) f%02d done in %.2fs" % (f, time.time() - t_f), flush=True)

            remove_objects(dynamic_objs)

    print("wisp_swarm(R2) total=%.2fs" % (time.time() - t_start), flush=True)


if __name__ == "__main__":
    main()
