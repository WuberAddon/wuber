"""Wuber Arcane FX Pack — Item 5: Wisp Swarm (16-frame seamless ADD loop).

A living 3D swarm of electric fel-fire emerald-lime and luminous arcane-teal
wisps accented with violet-gold arcane sparks. Seven sculpted wisps swoop along
braided 3D helical and Lissajous paths with true perspective depth, delicate
Cycles depth of field, sleek double-layer UV-fading luminous ribbon trails that
dissolve smoothly into smoky ethereal threads, and 64 periodic micro-embers
shedding with 100% mathematical seamlessness from frame 15 back to frame 0.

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
    res = int(pos[1]) if len(pos) > 1 else 320
    samples = int(pos[2]) if len(pos) > 2 else 112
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
# 7 Sculpted 3D Wisp Parametric Orbits (100% exact integer harmonics -> seamless)
# Balanced angular spacing so every frame reads as a rich sweeping vortex!
# ---------------------------------------------------------------------------
WISP_SPECS = [
    dict(
        kind="fel", radius=0.72, base_ang=0.20, dir=1, z_tilt=0.95,
        depth_amp=0.68, depth_freq=1, depth_ph=0.3,
        liss_x=0.14, liss_z=0.13, liss_freq=2, liss_ph=0.4,
        pulse_ph=0.0, core_r=0.034, trail_span=0.52 * TWO_PI,
        wave_amp=0.056, wave_k=2.8, wave_n=2, halo=True, halo_col="gold",
    ),
    dict(
        kind="teal", radius=0.68, base_ang=1.18, dir=1, z_tilt=0.98,
        depth_amp=0.72, depth_freq=2, depth_ph=1.6,
        liss_x=0.15, liss_z=0.14, liss_freq=2, liss_ph=2.2,
        pulse_ph=0.8, core_r=0.032, trail_span=0.54 * TWO_PI,
        wave_amp=0.058, wave_k=3.0, wave_n=2, halo=True, halo_col="gold",
    ),
    dict(
        kind="fel", radius=0.62, base_ang=2.12, dir=1, z_tilt=0.92,
        depth_amp=0.62, depth_freq=2, depth_ph=2.8,
        liss_x=0.16, liss_z=0.15, liss_freq=3, liss_ph=1.1,
        pulse_ph=1.7, core_r=0.030, trail_span=0.48 * TWO_PI,
        wave_amp=0.052, wave_k=2.6, wave_n=3, halo=True, halo_col="orchid",
    ),
    dict(
        kind="teal", radius=0.74, base_ang=3.18, dir=1, z_tilt=0.94,
        depth_amp=0.64, depth_freq=1, depth_ph=3.9,
        liss_x=0.14, liss_z=0.15, liss_freq=2, liss_ph=4.2,
        pulse_ph=2.5, core_r=0.032, trail_span=0.54 * TWO_PI,
        wave_amp=0.060, wave_k=3.2, wave_n=2, halo=True, halo_col="gold",
    ),
    dict(
        kind="fel", radius=0.52, base_ang=4.22, dir=-1, z_tilt=1.02,
        depth_amp=0.76, depth_freq=2, depth_ph=5.0,
        liss_x=0.19, liss_z=0.17, liss_freq=2, liss_ph=0.9,
        pulse_ph=3.3, core_r=0.028, trail_span=0.46 * TWO_PI,
        wave_amp=0.048, wave_k=2.8, wave_n=2, halo=False, halo_col="orchid",
    ),
    dict(
        kind="teal", radius=0.48, base_ang=5.28, dir=-1, z_tilt=0.92,
        depth_amp=0.68, depth_freq=1, depth_ph=0.9,
        liss_x=0.18, liss_z=0.18, liss_freq=3, liss_ph=3.3,
        pulse_ph=4.2, core_r=0.027, trail_span=0.48 * TWO_PI,
        wave_amp=0.050, wave_k=2.6, wave_n=3, halo=False, halo_col="gold",
    ),
    dict(
        kind="fel", radius=0.32, base_ang=0.72, dir=1, z_tilt=1.04,
        depth_amp=0.56, depth_freq=3, depth_ph=2.1,
        liss_x=0.18, liss_z=0.16, liss_freq=2, liss_ph=5.1,
        pulse_ph=5.0, core_r=0.027, trail_span=0.44 * TWO_PI,
        wave_amp=0.042, wave_k=3.2, wave_n=2, halo=False, halo_col="orchid",
    ),
]


def swarm_pulse(u):
    """Global dynamic breathing: tight swirling vortex -> glowing wide scatter (peaks f=6) -> vortex."""
    return 0.78 + 0.24 * math.sin(u - 0.785398)


def wisp_pos(spec, u):
    """Exact 100%-periodic 3D position (x, y, z) at loop phase u in [0, 2*pi)."""
    mod = swarm_pulse(u) * (1.0 + 0.12 * math.sin(u + spec["pulse_ph"]))
    r = spec["radius"] * mod
    ang = spec["base_ang"] + spec["dir"] * u + 0.24 * math.sin(2.0 * u + spec["liss_ph"])
    x = r * math.cos(ang) + spec["liss_x"] * mod * math.cos(spec["liss_freq"] * u + spec["liss_ph"])
    z = r * math.sin(ang) * spec["z_tilt"] + spec["liss_z"] * mod * math.sin(
        (spec["liss_freq"] + 1) * u + spec["liss_ph"] * 0.7
    )
    y = spec["depth_amp"] * math.sin(spec["depth_freq"] * u + spec["depth_ph"])

    # Soft containment ceiling well inside frame radius 0.82
    rr = math.hypot(x, z)
    if rr > 0.93:
        scale = 0.93 / rr
        x *= scale
        z *= scale
    return (x, y, z)


def wisp_trail_points(spec, theta, n_pts=52):
    """Sample a graceful, undulating 3D comet-ribbon trail behind the wisp head."""
    pts = []
    radii_core = []
    radii_aura = []
    span = spec["trail_span"]
    for i in range(n_pts):
        t = i / (n_pts - 1)  # 0 at head -> 1 at tail tip
        u = theta - span * t
        px, py, pz = wisp_pos(spec, u)
        eps = 0.018
        nx, ny, nz = wisp_pos(spec, u + eps)
        tx, ty, tz = nx - px, ny - py, nz - pz
        tlen = math.sqrt(tx * tx + ty * ty + tz * tz) + 1e-6
        tx, ty, tz = tx / tlen, ty / tlen, tz / tlen
        perp_x, perp_z = -tz, tx
        plen = math.hypot(perp_x, perp_z) + 1e-6
        perp_x /= plen
        perp_z /= plen
        # Serpentine flame-wisp wave growing smoothly from head -> tail
        env_w = (t ** 0.85) * (1.0 - 0.20 * t)
        wave = spec["wave_amp"] * env_w * math.sin(
            spec["wave_k"] * TWO_PI * t - spec["wave_n"] * theta + spec["pulse_ph"]
        )
        wave_y = spec["wave_amp"] * 0.7 * env_w * math.cos(
            spec["wave_k"] * TWO_PI * t - spec["wave_n"] * theta + spec["depth_ph"]
        )
        wx = px + perp_x * wave
        wy = py + wave_y
        wz = pz + perp_z * wave
        rr = math.hypot(wx, wz)
        if rr > 0.95:
            sc = 0.95 / rr
            wx *= sc
            wz *= sc
        pts.append((wx, wy, wz))

        # Sleek aerodynamic teardrop-comet profile: blends smoothly into head, tapers finely to tip!
        head_blend = 0.82 + 0.18 * smoothstep(0.0, 0.07, t)
        radii_core.append(max(0.04, head_blend * ((1.0 - t) ** 1.45) * (0.90 + 0.10 * math.sin(t * 14.0 - theta * 2.0))))
        radii_aura.append(max(0.06, head_blend * ((1.0 - t) ** 0.95) * (0.85 + 0.15 * math.cos(t * 11.0 - theta * 2.0))))
    return pts, radii_core, radii_aura


# ---------------------------------------------------------------------------
# Color-disciplined Cycles Shaders (vivid fel-green & electric teal, zero blowout!)
# ---------------------------------------------------------------------------
def ribbon_trail_material(name, col_head, col_mid, col_tail, strength=1.8,
                          power_u=2.0, radial_power=1.8, noise_amp=0.40, is_aura=False):
    """Tapered UV-gradient ribbon shader fading from incandescent head (UV.x=0) to smoky tip (UV.x=1)."""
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

    clamp_u = nt.nodes.new("ShaderNodeClamp")
    nt.links.new(inv_u.outputs["Value"], clamp_u.inputs["Value"])

    u_pow = nt.nodes.new("ShaderNodeMath")
    u_pow.operation = "POWER"
    u_pow.inputs[1].default_value = power_u
    nt.links.new(clamp_u.outputs["Result"], u_pow.inputs[0])

    # Seamless circular phase vector (cos(theta), sin(theta)) for living ethereal flame texture
    phase_node = nt.nodes.new("ShaderNodeCombineXYZ")
    phase_node.name = "loop_phase_vec"
    phase_node.inputs["X"].default_value = 0.0
    phase_node.inputs["Y"].default_value = 0.9
    phase_node.inputs["Z"].default_value = 0.0

    u_scale = nt.nodes.new("ShaderNodeMath")
    u_scale.operation = "MULTIPLY"
    u_scale.inputs[1].default_value = 6.0
    nt.links.new(sep.outputs["X"], u_scale.inputs[0])

    v_scale = nt.nodes.new("ShaderNodeMath")
    v_scale.operation = "MULTIPLY"
    v_scale.inputs[1].default_value = 2.0
    nt.links.new(sep.outputs["Y"], v_scale.inputs[0])

    uv_vec = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(u_scale.outputs["Value"], uv_vec.inputs["X"])
    nt.links.new(v_scale.outputs["Value"], uv_vec.inputs["Y"])

    vec_add = nt.nodes.new("ShaderNodeVectorMath")
    vec_add.operation = "ADD"
    nt.links.new(uv_vec.outputs["Vector"], vec_add.inputs[0])
    nt.links.new(phase_node.outputs["Vector"], vec_add.inputs[1])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "3D"
    noise.inputs["Scale"].default_value = 1.8
    noise.inputs["Detail"].default_value = 4.5
    noise.inputs["Roughness"].default_value = 0.60
    noise.inputs["Distortion"].default_value = 1.1
    nt.links.new(vec_add.outputs["Vector"], noise.inputs["Vector"])

    n_mr = nt.nodes.new("ShaderNodeMapRange")
    n_mr.clamp = True
    n_mr.inputs["From Min"].default_value = 0.22
    n_mr.inputs["From Max"].default_value = 0.84
    n_mr.inputs["To Min"].default_value = max(0.15, 1.0 - noise_amp)
    n_mr.inputs["To Max"].default_value = 1.0 + noise_amp * 0.75
    nt.links.new(noise.outputs["Fac"], n_mr.inputs["Value"])

    # Rich color gradient along length u
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.interpolation = "B_SPLINE"
    cr.color_ramp.elements[0].position = 0.0
    cr.color_ramp.elements[0].color = (*col_head, 1.0)
    e1 = cr.color_ramp.elements.new(0.20)
    e1.color = (*col_mid, 1.0)
    cr.color_ramp.elements[-1].position = 0.82
    cr.color_ramp.elements[-1].color = (*col_tail, 1.0)
    nt.links.new(sep.outputs["X"], cr.inputs["Fac"])

    # Soft radial silhouette falloff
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

    # Intensity = strength * u_pow * noise * radial
    em_mod = nt.nodes.new("ShaderNodeMath")
    em_mod.operation = "MULTIPLY"
    nt.links.new(u_pow.outputs["Value"], em_mod.inputs[0])
    nt.links.new(n_mr.outputs["Result"], em_mod.inputs[1])

    em_str = nt.nodes.new("ShaderNodeMath")
    em_str.operation = "MULTIPLY"
    em_str.inputs[1].default_value = strength
    nt.links.new(em_mod.outputs["Value"], em_str.inputs[0])

    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(cr.outputs["Color"], em.inputs["Color"])
    nt.links.new(em_str.outputs["Value"], em.inputs["Strength"])

    # Translucent mix so overlapping 3D ribbons weave cleanly like glowing luminous silk!
    u_alpha = nt.nodes.new("ShaderNodeMath")
    u_alpha.operation = "POWER"
    u_alpha.inputs[1].default_value = 0.85 if is_aura else 0.55
    nt.links.new(clamp_u.outputs["Result"], u_alpha.inputs[0])

    alpha_mul = nt.nodes.new("ShaderNodeMath")
    alpha_mul.operation = "MULTIPLY"
    nt.links.new(u_alpha.outputs["Value"], alpha_mul.inputs[0])
    nt.links.new(f_pow.outputs["Value"], alpha_mul.inputs[1])

    alpha_cap = nt.nodes.new("ShaderNodeMath")
    alpha_cap.operation = "MULTIPLY"
    alpha_cap.inputs[1].default_value = 0.52 if is_aura else 0.88
    nt.links.new(alpha_mul.outputs["Value"], alpha_cap.inputs[0])

    alpha_clamp = nt.nodes.new("ShaderNodeClamp")
    nt.links.new(alpha_cap.outputs["Value"], alpha_clamp.inputs["Value"])

    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(alpha_clamp.outputs["Result"], mix_s.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
    nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])

    return m, phase_node


def build_uv_tapered_ribbon(name, mat, points, base_radius, radii, rseg=10):
    """Build a parallel-transport 3D tube mesh with exact UV.x = 0 (head) -> 1 (tail)."""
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

    rings = []
    u_vals = []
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
            vx = px + rr * (ca * nx + sa * bx)
            vy = py + rr * (ca * ny + sa * by)
            vz = pz + rr * (ca * nz + sa * bz)
            ring.append(bm.verts.new((vx, vy, vz)))
        rings.append(ring)
        u_vals.append(i / (n - 1))

    for i in range(n - 1):
        u0, u1 = u_vals[i], u_vals[i + 1]
        for j in range(rseg):
            nj = (j + 1) % rseg
            v0, v1 = j / rseg, (j + 1) / rseg
            f = bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][nj], rings[i][nj]))
            loops = f.loops
            loops[0][uv_layer].uv = (u0, v0)
            loops[1][uv_layer].uv = (u1, v0)
            loops[2][uv_layer].uv = (u1, v1)
            loops[3][uv_layer].uv = (u0, v1)

    head_cap = bm.faces.new(list(reversed(rings[0])))
    for loop in head_cap.loops:
        loop[uv_layer].uv = (0.0, 0.5)

    return A.mesh_object(name, bm, mat, smooth=True)


def build_four_point_glint(name, mat, glints):
    """Crisp 3D 4-point star sparkles [(x, y, z, r), ...] for wisp head catchlights."""
    bm = bmesh.new()
    for x, y, z, r in glints:
        if r <= 1e-5:
            continue
        t = r * 0.20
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
# Periodic Micro-Ember & Arcane Mote Population (64 motes, 100% seamless)
# ---------------------------------------------------------------------------
def init_embers(count=64):
    rng = random.Random(5524)
    embers = []
    for i in range(count):
        wisp_idx = i % len(WISP_SPECS)
        spec = WISP_SPECS[wisp_idx]
        birth = rng.uniform(0.0, 1.0)
        cycles = 1 if i % 3 != 0 else 2
        drift_ang = rng.uniform(0.0, TWO_PI)
        drift_spd = rng.uniform(0.15, 0.36)
        drift_y = rng.uniform(-0.24, 0.24)
        size = rng.uniform(0.015, 0.032)
        tw_ph = rng.uniform(0.0, TWO_PI)
        tw_n = rng.choice([2, 3])
        if i % 5 == 0:
            col_group = "gold"
        elif i % 7 == 0:
            col_group = "orchid"
        else:
            col_group = spec["kind"]
        embers.append(dict(
            wisp_idx=wisp_idx,
            birth=birth,
            cycles=cycles,
            dx=math.cos(drift_ang) * drift_spd,
            dy=drift_y,
            dz=math.sin(drift_ang) * drift_spd,
            size=size,
            tw_ph=tw_ph,
            tw_n=tw_n,
            col_group=col_group,
        ))
    return embers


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

    # Camera with delicate 3D depth of field so foreground/background crossing trails feel truly 3D!
    A.setup_camera((0.0, -5.15, 0.32), (0.0, 0.0, 0.0), lens=80.0, dof_dist=5.15, fstop=1.8)

    # Color-disciplined shaders: pinpoint white-hot core + ULTRA-SATURATED fel emerald & arcane teal!
    mat_fel_core = A.emissive_material(
        "fel_core",
        color=(0.94, 1.00, 0.80),
        strength=2.8,
        rim_color=(0.06, 1.00, 0.10),
        rim_strength=1.5,
    )
    mat_fel_corona = A.emissive_material(
        "fel_corona",
        color=(0.04, 1.00, 0.08),
        strength=1.45,
        rim_color=(0.01, 0.72, 0.06),
        rim_strength=0.65,
        falloff_power=3.0,
        alpha_fade=True,
    )
    mat_teal_core = A.emissive_material(
        "teal_core",
        color=(0.86, 1.00, 1.00),
        strength=2.8,
        rim_color=(0.02, 0.94, 0.96),
        rim_strength=1.5,
    )
    mat_teal_corona = A.emissive_material(
        "teal_corona",
        color=(0.01, 0.88, 0.96),
        strength=1.45,
        rim_color=(0.01, 0.56, 0.82),
        rim_strength=0.65,
        falloff_power=3.0,
        alpha_fade=True,
    )

    # Crisp accent mini-halos (warm burnished gold & vivid orchid)
    mat_halo_gold = A.emissive_material(
        "halo_gold", color=(1.0, 0.68, 0.06), strength=1.6,
        rim_color=(0.95, 0.42, 0.02), rim_strength=0.9,
    )
    mat_halo_orchid = A.emissive_material(
        "halo_orchid", color=(0.88, 0.14, 1.0), strength=1.5,
        rim_color=(0.52, 0.05, 0.95), rim_strength=0.8,
    )

    # Double-layer UV-fading tapered ribbon shaders:
    # Fel: luminous lime-hot head -> electric fel emerald mid -> deep emerald-teal smoky tail
    mat_fel_rib_core, ph_fc = ribbon_trail_material(
        "fel_ribbon_core",
        col_head=(0.62, 1.00, 0.24),
        col_mid=(0.03, 0.98, 0.09),
        col_tail=(0.01, 0.48, 0.28),
        strength=1.95, power_u=1.85, radial_power=1.35, noise_amp=0.30, is_aura=False,
    )
    mat_fel_rib_aura, ph_fa = ribbon_trail_material(
        "fel_ribbon_aura",
        col_head=(0.04, 0.96, 0.10),
        col_mid=(0.02, 0.68, 0.22),
        col_tail=(0.24, 0.04, 0.68),
        strength=0.95, power_u=1.55, radial_power=2.45, noise_amp=0.52, is_aura=True,
    )
    # Teal: bright cyan-white head -> electric arcane teal mid -> mystical royal violet smoky tail
    mat_teal_rib_core, ph_tc = ribbon_trail_material(
        "teal_ribbon_core",
        col_head=(0.58, 1.00, 0.98),
        col_mid=(0.01, 0.90, 0.96),
        col_tail=(0.32, 0.10, 0.92),
        strength=1.95, power_u=1.85, radial_power=1.35, noise_amp=0.30, is_aura=False,
    )
    mat_teal_rib_aura, ph_ta = ribbon_trail_material(
        "teal_ribbon_aura",
        col_head=(0.02, 0.86, 0.94),
        col_mid=(0.08, 0.45, 0.88),
        col_tail=(0.45, 0.05, 0.88),
        strength=0.95, power_u=1.55, radial_power=2.45, noise_amp=0.52, is_aura=True,
    )

    # Ember & arcane sparkle shaders (vividly saturated!)
    mat_emb_fel = A.emissive_material("emb_fel", (0.12, 1.00, 0.14), strength=2.6)
    mat_emb_teal = A.emissive_material("emb_teal", (0.04, 0.96, 0.98), strength=2.6)
    mat_emb_gold = A.emissive_material("emb_gold", (1.00, 0.72, 0.06), strength=2.8)
    mat_emb_orchid = A.emissive_material("emb_orchid", (0.92, 0.16, 1.00), strength=2.5)
    mat_glint_fel = A.emissive_material("glint_fel", (0.80, 1.00, 0.65), strength=2.8)
    mat_glint_teal = A.emissive_material("glint_teal", (0.72, 1.00, 1.00), strength=2.8)

    phase_nodes = [ph_fc, ph_fa, ph_tc, ph_ta]
    embers = init_embers(64)

    print(
        "wisp_swarm: device=%s res=%d samples=%d frames=%d" % (dev, res, samples, len(frames)),
        flush=True,
    )

    with A.GPUSlot(2):
        for f in frames:
            t_f = time.time()
            theta = TWO_PI * f / FRAMES
            dynamic_objs = []

            # Circular seamless phase vector on all ribbon shaders
            cx_ph = 0.9 * math.cos(theta)
            cz_ph = 0.9 * math.sin(theta)
            for pnode in phase_nodes:
                pnode.inputs["Y"].default_value = cx_ph
                pnode.inputs["Z"].default_value = cz_ph

            # Build all 7 sculpted 3D wisps + double-layer tapered luminous ribbons
            glints_fel, glints_teal = [], []
            for k, spec in enumerate(WISP_SPECS):
                hx, hy, hz = wisp_pos(spec, theta)
                is_fel = (spec["kind"] == "fel")
                m_core = mat_fel_core if is_fel else mat_teal_core
                m_cor = mat_fel_corona if is_fel else mat_teal_corona
                m_rc = mat_fel_rib_core if is_fel else mat_teal_rib_core
                m_ra = mat_fel_rib_aura if is_fel else mat_teal_rib_aura

                beat = 1.0 + 0.12 * math.sin(2.0 * theta + spec["pulse_ph"])
                cr = spec["core_r"] * beat

                # 1. Jewel-crisp white-hot pinpoint core orb
                dynamic_objs.append(A.add_sphere("wisp_core_%d" % k, m_core, cr, loc=(hx, hy, hz), segs=20))
                # 2. Vivid saturated Fresnel flame-corona halo
                dynamic_objs.append(A.add_sphere("wisp_cor_%d" % k, m_cor, cr * 2.55, loc=(hx, hy, hz), segs=20))

                # 3. Delicate tumbling golden/orchid inner halo ring on the 4 hero wisps
                if spec["halo"]:
                    m_halo = mat_halo_gold if spec["halo_col"] == "gold" else mat_halo_orchid
                    rot_x = theta * 1.0 + spec["pulse_ph"]
                    rot_y = theta * 2.0 + spec["depth_ph"]
                    rot_z = theta * 1.0 * spec["dir"]
                    dynamic_objs.append(
                        A.add_torus(
                            "wisp_halo_%d" % k,
                            m_halo,
                            major=cr * 1.85,
                            minor=0.0085,
                            loc=(hx, hy, hz),
                            rot=(rot_x, rot_y, rot_z),
                            seg=36,
                            rseg=10,
                        )
                    )
                    gl_item = (hx, hy - cr * 0.7, hz, cr * 1.55 * (0.85 + 0.25 * math.sin(2.0 * theta + k)))
                    if is_fel:
                        glints_fel.append(gl_item)
                    else:
                        glints_teal.append(gl_item)

                # 4. Long, graceful, tapered, undulating 3D double-layer ribbon trail
                t_pts, r_core, r_aura = wisp_trail_points(spec, theta, n_pts=52)
                dynamic_objs.append(
                    build_uv_tapered_ribbon("wisp_trail_c_%d" % k, m_rc, t_pts, cr * 0.90, r_core, rseg=10)
                )
                dynamic_objs.append(
                    build_uv_tapered_ribbon("wisp_trail_a_%d" % k, m_ra, t_pts, cr * 2.18, r_aura, rseg=10)
                )

            if glints_fel:
                dynamic_objs.append(build_four_point_glint("wisp_glints_f", mat_glint_fel, glints_fel))
            if glints_teal:
                dynamic_objs.append(build_four_point_glint("wisp_glints_t", mat_glint_teal, glints_teal))

            # 64 Periodic micro-embers & violet-gold arcane motes shedding seamlessly off the trails
            buckets = dict(fel=[], teal=[], gold=[], orchid=[])
            t_norm = f / float(FRAMES)
            for emb in embers:
                age = ((t_norm * emb["cycles"]) - emb["birth"]) % 1.0
                if emb["cycles"] == 2:
                    half_idx = int((t_norm * 2.0 - emb["birth"]) // 1.0) % 2
                    spawn_u = TWO_PI * ((emb["birth"] + half_idx) * 0.5)
                else:
                    spawn_u = TWO_PI * emb["birth"]
                sx, sy, sz = wisp_pos(WISP_SPECS[emb["wisp_idx"]], spawn_u)
                drift_fac = age ** 0.80
                px = sx + emb["dx"] * drift_fac
                py = sy + emb["dy"] * drift_fac
                pz = sz + emb["dz"] * drift_fac
                rr = math.hypot(px, pz)
                if rr > 0.94:
                    sc_r = 0.94 / rr
                    px *= sc_r
                    pz *= sc_r
                env = smoothstep(0.0, 0.12, age) * ((1.0 - age) ** 1.15)
                tw = 0.55 + 0.45 * math.sin(emb["tw_ph"] + emb["tw_n"] * theta)
                rad = emb["size"] * env * tw
                if rad > 0.0018:
                    buckets[emb["col_group"]].append((px, py, pz, rad))

            if buckets["fel"]:
                dynamic_objs.append(A.add_spark_cloud("embers_fel", mat_emb_fel, buckets["fel"]))
            if buckets["teal"]:
                dynamic_objs.append(A.add_spark_cloud("embers_teal", mat_emb_teal, buckets["teal"]))
            if buckets["gold"]:
                dynamic_objs.append(A.add_spark_cloud("embers_gold", mat_emb_gold, buckets["gold"]))
            if buckets["orchid"]:
                dynamic_objs.append(A.add_spark_cloud("embers_orchid", mat_emb_orchid, buckets["orchid"]))

            out_path = os.path.join(out_dir, "f%02d.png" % f)
            A.render_to(out_path)
            print("wisp_swarm f%02d done in %.2fs" % (f, time.time() - t_f), flush=True)

            remove_objects(dynamic_objs)

    print("wisp_swarm total=%.2fs" % (time.time() - t_start), flush=True)


if __name__ == "__main__":
    main()
