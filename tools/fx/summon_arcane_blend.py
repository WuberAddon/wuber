"""Wuber summoning circle: a flat, many-ringed ground sigil with engraved runes, rendered in
Cycles as light (ADD). It draws itself ring by ring (a hot pen of light runs round each ring),
ignites in a flash that lights a thin haze above it and sends a column of light motes rising from the
centre, then breathes: the rune rings counter-rotate (each by one repeat of its pattern per loop, so
the loop has no seam), radial pulse waves run out, glints travel round the rune bands and motes rise.
Round 2: bolder, denser runes in repeating patterns, counter-rotating rings, travelling glints, the
ignition column and a softer flash decay.

Frames 0..23 are the build-up, 24..39 the 16-frame idle loop (its own phase 0..15/16).

    blender -b --python tools/fx/summon_arcane_blend.py -- OUTDIR [frames=40] [res=368] [samples=512]
"""
import math
import os
import random
import sys

import bpy  # noqa: I001
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, _ = A.args("/tmp/fxr_arcane/summon", 40, 552, 384)
BUILD, LOOP = 24, 16
A.stage(RES, RES, SAMPLES, light=True)
rng = random.Random(20261202)


# --- shader: a ring element that reveals by angle, glows, pulses and shimmers -------------
def sigil_mat(name, color, base, direction=1.0, offset=0.0, shimmer_n=0.0):
    m, nt, out = A.nodes_mat(name)
    g = A.G(nt)
    x, y, _, _ = g.obj_xyz()
    rv = g.value("reveal", 0.0).outputs[0]
    gv = g.value("glow", 0.0).outputs[0]
    ph = g.value("phase", 0.0).outputs[0]
    wv = g.value("wave", 0.0).outputs[0]
    sv = g.value("shimmer", 0.0).outputs[0]
    ang = g.math("ARCTAN2", y, x)
    u = g.math("FRACT", g.math("ADD", g.math("DIVIDE", g.math("ADD", ang, math.pi), 2 * math.pi), offset))
    if direction < 0:
        u = g.math("SUBTRACT", 1.0, u)
    d = g.math("SUBTRACT", rv, u)                      # > 0 where the pen has passed
    mask = g.math("MULTIPLY", g.math("ADD", g.math("DIVIDE", d, 0.015), 0.0), 1.0, clamp=True)
    pen = g.math("EXPONENT", g.math("MULTIPLY", g.math("POWER", g.math("DIVIDE", d, 0.035), 2.0), -1.0))
    # the pen shows only while its ring is being drawn (round 1 lit it at angle 0 on rings not yet started)
    pen_on = g.math("MULTIPLY", g.math("LESS_THAN", rv, 0.999), g.math("GREATER_THAN", rv, 0.001))
    pen = g.math("MULTIPLY", pen, pen_on)
    # radial pulse waves running outwards: 1 + wave * sin(2 pi (phase - 1.5 r)) (seamless in phase)
    r = g.math("SQRT", g.math("ADD", g.math("MULTIPLY", x, x), g.math("MULTIPLY", y, y)))
    wave = g.math("SINE", g.math("MULTIPLY", g.math("SUBTRACT", ph, g.math("MULTIPLY", r, 1.5)), 2 * math.pi))
    wave = g.math("ADD", 1.0, g.math("MULTIPLY", wave, wv))
    # a shimmer that runs round the ring (shimmer_n bright spots, two turns per loop)
    sh = g.math("SINE", g.math("MULTIPLY", g.math("SUBTRACT", g.math("MULTIPLY", u, shimmer_n or 1.0), g.math("MULTIPLY", ph, 2.0)), 2 * math.pi))
    sh = g.math("ADD", 1.0, g.math("MULTIPLY", g.math("POWER", g.math("MAXIMUM", sh, 0.0), 6.0), sv))
    body = g.math("MULTIPLY", g.math("MULTIPLY", g.math("MULTIPLY", mask, gv), wave), sh)
    body = g.math("MULTIPLY", body, base)
    hot = g.math("MULTIPLY", pen, base * 5.0)
    e1 = nt.nodes.new("ShaderNodeEmission")
    e1.inputs["Color"].default_value = (*color, 1)
    g._in(e1.inputs["Strength"], body)
    e2 = nt.nodes.new("ShaderNodeEmission")
    e2.inputs["Color"].default_value = (1.0, 0.93, 1.0, 1)
    g._in(e2.inputs["Strength"], hot)
    add = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(e1.outputs[0], add.inputs[0])
    nt.links.new(e2.outputs[0], add.inputs[1])
    nt.links.new(add.outputs[0], out.inputs["Surface"])
    return m


def knobs(m):
    return {k: m.node_tree.nodes[k].outputs[0] for k in ("reveal", "glow", "phase", "wave", "shimmer")}


# --- geometry: flat quads on the ground (z = 0.003) ---------------------------------------
Z = 0.003


def quad(bm, a, b, w):
    """A stroke from a to b (2D), w wide."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy) or 1e-6
    nx, ny = -dy / L * w / 2, dx / L * w / 2
    ex, ey = dx / L * w / 2, dy / L * w / 2  # square caps
    vs = [bm.verts.new((a[0] - ex + nx, a[1] - ey + ny, Z)), bm.verts.new((a[0] - ex - nx, a[1] - ey - ny, Z)),
          bm.verts.new((b[0] + ex - nx, b[1] + ey - ny, Z)), bm.verts.new((b[0] + ex + nx, b[1] + ey + ny, Z))]
    bm.faces.new(vs)


def annulus(bm, r0, r1, seg=360):
    inner = [bm.verts.new((r0 * math.cos(2 * math.pi * i / seg), r0 * math.sin(2 * math.pi * i / seg), Z)) for i in range(seg)]
    outer = [bm.verts.new((r1 * math.cos(2 * math.pi * i / seg), r1 * math.sin(2 * math.pi * i / seg), Z)) for i in range(seg)]
    for i in range(seg):
        k = (i + 1) % seg
        bm.faces.new((inner[i], inner[k], outer[k], outer[i]))


def dots_ring(bm, r, n, size):
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        cx, cy = r * math.cos(a), r * math.sin(a)
        vs = [bm.verts.new((cx + size * math.cos(a + k * math.pi / 2), cy + size * math.sin(a + k * math.pi / 2), Z)) for k in range(4)]
        bm.faces.new(vs)


LAT = [(i / 2 - 0.5, j / 3 - 0.5) for i in range(3) for j in range(4)]


def make_rune():
    """A made-up rune: a spine or two posts plus 2-3 strokes on a 3x4 lattice."""
    strokes = [(LAT[1], LAT[10])] if rng.random() < 0.6 else [(LAT[0], LAT[3]), (LAT[8], LAT[11])]
    for _ in range(rng.randint(2, 3)):
        a, b = rng.sample(LAT, 2)
        strokes.append((a, b))
    return strokes


def glyph(bm, cx, cy, ang, h, w, strokes=None, bold=0.11):
    """Draw one rune, upright towards the centre."""
    strokes = strokes or make_rune()
    ca, sa = math.cos(ang), math.sin(ang)
    for (ax, ay), (bx, by) in strokes:
        p = []
        for (lx, ly) in ((ax, ay), (bx, by)):
            X, Y = lx * w, ly * h
            # local x along the tangent, local y outwards
            p.append((cx + (-sa) * X + ca * Y, cy + ca * X + sa * Y))
        quad(bm, p[0], p[1], h * bold)


def glyph_ring(bm, r, n, h, period=None, bold=0.11):
    """n runes round a ring; with a period the pattern repeats every 'period' runes, so turning the
    ring by period/n of a turn lands every rune on an identical one (a seamless loop)."""
    pat = [make_rune() for _ in range(period or n)]
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        glyph(bm, r * math.cos(a), r * math.sin(a), a, h, h * 0.62, pat[i % len(pat)], bold)


def ticks(bm, r0, r1, n, every=6):
    for i in range(n):
        a = 2 * math.pi * i / n
        rr = r1 + (0.03 if i % every == 0 else 0.0)
        quad(bm, (r0 * math.cos(a), r0 * math.sin(a)), (rr * math.cos(a), rr * math.sin(a)), 0.006)


def star_lines(bm, r, n, step, w):
    pts = [(r * math.cos(2 * math.pi * i / n + math.pi / 2), r * math.sin(2 * math.pi * i / n + math.pi / 2)) for i in range(n)]
    for i in range(n):
        quad(bm, pts[i], pts[(i + step) % n], w)


OBJ = {}


def element(name, build, color, base, direction=1.0, offset=0.0, shimmer_n=0.0):
    bm = bmesh.new()
    build(bm)
    m = sigil_mat(name + "M", color, base, direction, offset, shimmer_n)
    OBJ[name] = C.mesh_object(name, bm, m, smooth=False)
    return knobs(m)


# (knobs, build start frame, build end frame)
EL = []
EL.append((element("bandOut", lambda bm: (annulus(bm, 0.968, 0.982), annulus(bm, 0.898, 0.906)), A.BRIGHT, 3.2), 0, 7))
EL.append((element("runesOut", lambda bm: glyph_ring(bm, 0.937, 30, 0.052, 6, 0.14), A.GOLD, 4.2, 1.0, 0.0, 6.0), 2, 10))
EL.append((element("dotsOut", lambda bm: dots_ring(bm, 0.993, 72, 0.006), A.TEAL, 4.0, -1.0), 3, 9))
EL.append((element("tickRing", lambda bm: (annulus(bm, 0.792, 0.798), ticks(bm, 0.80, 0.835, 120)), A.TEAL, 3.0, -1.0, 0.25), 5, 12))
EL.append((element("hepta", lambda bm: (star_lines(bm, 0.775, 7, 3, 0.010), star_lines(bm, 0.775, 7, 2, 0.005)), A.MAGENTA, 3.0, 1.0, 0.5), 8, 15))
EL.append((element("innerRings", lambda bm: (annulus(bm, 0.455, 0.465), annulus(bm, 0.375, 0.381)), A.GOLD, 3.4, -1.0, 0.1), 11, 16))
EL.append((element("runesIn", lambda bm: glyph_ring(bm, 0.418, 15, 0.04, 5, 0.14), A.BRIGHT, 4.2, -1.0, 0.1, 3.0), 12, 17))
EL.append((element("runesMid", lambda bm: glyph_ring(bm, 0.62, 21, 0.03, 7, 0.13), A.TEAL, 2.6, 1.0, 0.3, 7.0), 10, 16))
EL.append((element("core", lambda bm: (star_lines(bm, 0.30, 6, 2, 0.008), annulus(bm, 0.115, 0.123), annulus(bm, 0.035, 0.05)), A.TEAL, 4.5, 1.0, 0.75), 14, 18))

# a dark polished floor that pools and reflects the light
floor_m = C.principled("floor", (0.012, 0.008, 0.02), rough=0.28, spec=0.6)
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, segments=96, radius=1.6)
C.mesh_object("floor", bm, floor_m, smooth=False)
# thin haze above the sigil: the ignition and the pen light it in soft beams
haze_m, haze = A.fog("haze", 0.0, (0.75, 0.6, 1.0), 0.5)
A.box("haze", haze_m, (2.3, 2.3, 1.4), (0, 0, 0.7))

# the pen: a small hot light riding the leading edge of the ring being drawn
pen_m, pen_e = A.emit("pen", (1.0, 0.9, 1.0), 0.0)
pen = C.sphere("pen", pen_m, 0.018, (0, 0, 0.03), 12)
# central ignition flare
fl_m, fl_e = A.emit("flare", (1.0, 0.85, 1.0), 0.0)
C.sphere("flare", fl_m, 0.06, (0, 0, 0.05), 16)

# motes of light rising (loop: each rises once per loop, offset in phase)
MOTES = []
for i in range(46):
    col = A.GOLD if i % 3 == 0 else (A.TEAL if i % 3 == 1 else A.BRIGHT)
    mm, me = A.emit("mote%d" % i, col, 0.0)
    r = rng.uniform(0.15, 0.95)
    a = rng.uniform(0, 2 * math.pi)
    o = C.sphere("mote%d" % i, mm, rng.uniform(0.006, 0.012), (r * math.cos(a), r * math.sin(a), 0.0), 8)
    MOTES.append((o, me, r, a, rng.random(), rng.uniform(0.35, 0.8)))

cam = C.camera((0, -2.55, 4.1), (0, 0.05, 0.08), lens=55)
A.dof(cam, (cam.location - bpy.data.objects["floor"].location).length, 3.2)


# counter-rotation per loop (a whole pattern repeat, so the loop is seamless)
SPIN = {"runesOut": 2 * math.pi * 6 / 30, "runesIn": -2 * math.pi * 5 / 15, "runesMid": -2 * math.pi * 7 / 21,
        "tickRing": 2 * math.pi * 6 / 120, "hepta": -2 * math.pi / 7, "dotsOut": -2 * math.pi * 2 / 72}

# glints travelling round the rune bands (seamless: whole laps per loop)
GLINTS = []
for i, (r, laps, n, col) in enumerate(((0.937, 1, 3, (1.0, 0.92, 0.7)), (0.418, -1, 2, (0.95, 0.85, 1.0)), (0.62, -2, 2, (0.7, 1.0, 0.95)))):
    gm, ge = A.emit("glint%d" % i, col, 0.0)
    for k in range(n):
        GLINTS.append((C.sphere("glint%d_%d" % (i, k), gm, 0.016, (r, 0, 0.01), 10), ge, r, laps, k / n))

# the ignition column: motes that rise high from the centre and a soft shaft of light, then fade
COLUMN = []
for i in range(30):
    col = A.GOLD if i % 3 == 0 else (A.TEAL if i % 3 == 1 else A.BRIGHT)
    mm, me = A.emit("cmote%d" % i, col, 0.0)
    r = 0.2 * rng.random() ** 0.7
    a = rng.uniform(0, 2 * math.pi)
    o = C.sphere("cmote%d" % i, mm, rng.uniform(0.008, 0.016), (r * math.cos(a), r * math.sin(a), 0.0), 8)
    COLUMN.append((o, me, r, a, rng.uniform(0.0, 0.35), rng.uniform(0.8, 1.6)))
shaft_m, shaft_nt, _ = A.nodes_mat("shaft")
sg = A.G(shaft_nt)
_, _, sz, _ = sg.obj_xyz()
sfade = sg.math("POWER", sg.math("SUBTRACT", 1.0, sz, clamp=True), 2.0)
she = shaft_nt.nodes.new("ShaderNodeEmission")
she.inputs["Color"].default_value = (0.85, 0.7, 1.0, 1)
shaft_k = sg.value("shaftK", 0.0).outputs[0]
sg._in(she.inputs["Strength"], sg.math("MULTIPLY", sfade, shaft_k))
st = shaft_nt.nodes.new("ShaderNodeBsdfTransparent")
sad = shaft_nt.nodes.new("ShaderNodeAddShader")
shaft_nt.links.new(she.outputs[0], sad.inputs[0])
shaft_nt.links.new(st.outputs[0], sad.inputs[1])
shaft_nt.links.new(sad.outputs[0], shaft_nt.nodes["Material Output"].inputs["Surface"])
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=False, segments=32, radius1=0.16, radius2=0.10, depth=1.0)
shaft_o = C.mesh_object("shaft", bm, shaft_m, smooth=True)
shaft_o.location = (0, 0, 0.5)


def set_column(f):
    """Frames 18..24: the column rises from the ignition and fades softly."""
    for o, me, r, a, delay, rise in COLUMN:
        u = (f - 18.5) / 6.0 - delay
        if u <= 0 or u >= 1:
            me.inputs["Strength"].default_value = 0.0
            continue
        o.location = (r * math.cos(a + u), r * math.sin(a + u), 0.03 + rise * u ** 0.8)
        me.inputs["Strength"].default_value = 14.0 * math.sin(math.pi * u) ** 1.2
    k = math.exp(-((f - 19.5) / 2.2) ** 2) if f < 26 else 0.0
    shaft_m.node_tree.nodes["shaftK"].outputs[0].default_value = 1.6 * k


def set_glints(phase, amount):
    for o, ge, r, laps, off in GLINTS:
        a = 2 * math.pi * (laps * phase + off)
        o.location = (r * math.cos(a), r * math.sin(a), 0.012)
        ge.inputs["Strength"].default_value = 70.0 * amount


def set_spin(phase):
    for name, turn in SPIN.items():
        OBJ[name].rotation_euler = (0, 0, turn * phase)


def set_motes(phase, amount):
    for o, me, r, a, off, rise in MOTES:
        u = (phase + off) % 1.0
        o.location = (r * math.cos(a + u * 0.6), r * math.sin(a + u * 0.6), 0.02 + rise * u)
        me.inputs["Strength"].default_value = 9.0 * amount * math.sin(math.pi * u) ** 1.5


def pen_position(f):
    """Where the hottest pen is (the element being drawn with the largest radius)."""
    for (k, f0, f1), r, off, d in zip(EL, (0.97, 0.937, 0.993, 0.80, 0.775, 0.46, 0.418, 0.12),
                                       (0.0, 0.0, 0.0, 0.25, 0.5, 0.1, 0.1, 0.75), (1, 1, -1, -1, 1, -1, -1, 1)):
        if f0 <= f < f1:
            u = (f - f0) / (f1 - f0)
            uu = u if d > 0 else 1 - u
            ang = (uu - off) * 2 * math.pi - math.pi
            return (r * math.cos(ang), r * math.sin(ang), 0.03)
    return None


for f in A.frames_wanted(FRAMES):
    if f < BUILD:
        # the flash: a sharp rise, then a soft, slow decay (round 2)
        ign = math.exp(-((f - 19.0) / 1.0) ** 2) if f < 19 else math.exp(-((f - 19.0) / 2.6) ** 1.6)
        settle = A.smooth01((f - 18.0) / 5.0)
        for k, f0, f1 in EL:
            k["reveal"].default_value = A.smooth01((f + 1 - f0) / (f1 - f0)) if f + 1 > f0 else 0.0
            k["glow"].default_value = 0.55 + 0.45 * settle + 2.2 * ign
            k["phase"].default_value = 0.0
            k["wave"].default_value = 0.35 * settle
            k["shimmer"].default_value = 1.2 * settle
        p = pen_position(f)
        if p:
            pen.location = p
            pen_e.inputs["Strength"].default_value = 60.0
        else:
            pen_e.inputs["Strength"].default_value = 0.0
        fl_e.inputs["Strength"].default_value = 110.0 * ign + 12.0 * A.smooth01((f - 13) / 5) * (1 - settle)
        haze.inputs["Density"].default_value = 0.22 * (0.35 + 0.65 * settle) + 0.22 * ign
        set_motes(0.0 + (f - 18) / LOOP if f >= 18 else 0.0, settle)
        set_column(f)
        set_spin(0.0)
        set_glints((f - BUILD) / LOOP, A.smooth01((f - 19.0) / 5.0))
    else:
        ph = (f - BUILD) / LOOP
        for k, f0, f1 in EL:
            k["reveal"].default_value = 1.0
            k["glow"].default_value = 1.0
            k["phase"].default_value = ph
            k["wave"].default_value = 0.35
            k["shimmer"].default_value = 1.2
        pen_e.inputs["Strength"].default_value = 0.0
        fl_e.inputs["Strength"].default_value = 0.0
        haze.inputs["Density"].default_value = 0.22
        set_motes(ph + (BUILD - 18) / LOOP, 1.0)
        set_column(-100)
        set_spin(ph)
        set_glints(ph, 1.0)
    A.save_light(os.path.join(OUT, "f%02d.npy" % f))
    print("summon frame", f, flush=True)
