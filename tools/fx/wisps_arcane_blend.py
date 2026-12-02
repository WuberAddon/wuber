"""Wuber wisp swarm (ADD), round 2: seven distinct wisps (teal, violet and gold) with bright white-hot
heads and short tapered comet trails, each its own size and speed, orbiting on tilted paths, scattering
outwards and drawing back in, and shedding sparks that drift off and fade. Every orbit, swell and spark is
a whole number of cycles per loop, so the 16-frame loop has no seam.

    blender -b --python tools/fx/wisps_arcane_blend.py -- OUTDIR [frames=16] [res=384] [samples=256]"""
import math
import os
import random
import sys

import bpy  # noqa: I001

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/wisps", 16, 384, 256)
rng = random.Random(347675)

A.stage(RES, RES, SAMPLES, light=True)
haze_m, _ = A.fog("haze", 0.025, (0.7, 0.9, 1.0), 0.4)
A.box("haze", haze_m, (2.6, 2.6, 1.2), (0, 0, 0))
COLS = [A.TEAL, A.VIOLET, A.GOLD, A.TEAL, (0.62, 0.30, 1.0), A.GOLD, (0.35, 0.95, 1.0)]
# (orbit radius, turns per loop, head size, swell, trail span in loop time)
SPEC = [(0.62, 1, 0.090, 0.30, 0.16), (0.48, -2, 0.066, 0.42, 0.09), (0.74, 1, 0.075, 0.22, 0.14),
        (0.36, 3, 0.048, 0.50, 0.06), (0.56, -1, 0.082, 0.36, 0.16), (0.30, -2, 0.055, 0.55, 0.08),
        (0.68, 2, 0.058, 0.26, 0.08)]
WISPS = []
for i, (r, n, s, sw, span) in enumerate(SPEC):
    WISPS.append(dict(col=COLS[i], r=r, n=n, s=s, sw=sw, span=span, ph=rng.uniform(0, 2 * math.pi),
                      inc=rng.uniform(-1.0, 1.0), node=rng.uniform(0, math.pi), sp=rng.uniform(0, 2 * math.pi),
                      bob=rng.uniform(0, 2 * math.pi), swn=rng.choice((1, 2))))
def halo_mat(name, col, strength):
    """A see-through glow ball: bright where it faces the camera, nothing at its rim, never hides the head."""
    m, nt, out = A.nodes_mat(name)
    g = A.G(nt)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    k = g.math("POWER", g.math("SUBTRACT", 1.0, lw.outputs["Facing"], clamp=True), 3.0)
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (*col, 1)
    g._in(e.inputs["Strength"], g.math("MULTIPLY", k, strength))
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    ad = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(e.outputs[0], ad.inputs[0])
    nt.links.new(tr.outputs[0], ad.inputs[1])
    nt.links.new(ad.outputs[0], out.inputs["Surface"])
    return m, e


MATS = []
for i, w in enumerate(WISPS):
    tm, _ = A.fade_emit("trail%d" % i, w["col"], 5.0, 1.8)
    hm, he = A.emit("head%d" % i, (1.0, 0.98, 0.95), 30.0)
    gm, ge = halo_mat("halo%d" % i, w["col"], 5.0)
    sm, se = A.emit("spark%d" % i, tuple(0.5 + 0.5 * c for c in w["col"]), 25.0)
    MATS.append((tm, hm, he, gm, ge, sm))
cam = C.camera((0, -2.6, 2.4), (0, 0, 0), lens=56)
# sparks: each wisp sheds 6 per loop; a spark keeps the place it was shed, drifts out and dies
SPARKS = [(i, (k + rng.uniform(0, 0.6)) / 6.0, rng.uniform(0.04, 0.12), rng.uniform(0, 2 * math.pi)) for i in range(len(WISPS)) for k in range(6)]


def pos(w, t):
    a = w["ph"] + 2 * math.pi * w["n"] * t
    r = w["r"] * (1 + w["sw"] * math.sin(2 * math.pi * w["swn"] * t + w["sp"]))
    x, y, z = r * math.cos(a), r * math.sin(a), 0.10 * math.sin(2 * math.pi * 2 * t + w["bob"])
    ci, si = math.cos(w["inc"]), math.sin(w["inc"])
    y, z = y * ci - z * si, y * si + z * ci
    cn, sn = math.cos(w["node"]), math.sin(w["node"])
    return (x * cn - y * sn, x * sn + y * cn, z)


for f in A.frames_wanted(FRAMES):
    A.clear_objects("ws_")
    t = f / FRAMES
    for i, w in enumerate(WISPS):
        tm, hm, he, gm, ge, sm = MATS[i]
        K = 40
        pts = [pos(w, t - w["span"] * k / K) for k in range(K, -1, -1)]
        u = [k / K for k in range(K + 1)]
        A.tube_mesh("ws_t%d" % i, tm, pts, [w["s"] * (0.03 + 0.55 * uu ** 1.8) for uu in u], 8, u)
        pulse = 0.85 + 0.15 * math.sin(2 * math.pi * 3 * t + i * 1.7)
        C.sphere("ws_h%d" % i, hm, w["s"] * 0.55, pts[-1], 14)
        C.sphere("ws_g%d" % i, gm, w["s"] * 1.6, pts[-1], 16)
        he.inputs["Strength"].default_value = 30.0 * pulse
    for k, (i, t0, drift, ang) in enumerate(SPARKS):
        age = (t - t0) % 1.0
        life = 0.28
        if age > life:
            continue
        w = WISPS[i]
        p = pos(w, t0)
        d = drift * age / life
        q = (p[0] * (1 + d) + 0.03 * math.cos(ang) * age / life, p[1] * (1 + d) + 0.03 * math.sin(ang) * age / life,
             p[2] + 0.12 * age / life)
        s = 0.022 * (1 - age / life) + 0.008
        C.sphere("ws_s%d" % k, MATS[i][5], s, q, 6)
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("wisps frame", f, flush=True)
