"""Wuber arcane tether (ADD), round 2: four looks on the same grid, each in three parts that join
seamlessly: a start cap (a rune node the beam leaves), a middle strip that tiles sideways any number of
times, and an end cap (an impact flare). 4 frames per look; every ribbon and pulse moves a whole
number of periods per loop (seamless), the bolts change every frame.

    variant 0  arcane   a living lightning bolt twined with violet and gold ribbons (the round-1 look)
    variant 1  calm     two warm gold ribbons twisting slowly round a soft thread, a few drifting motes
    variant 2  storm    three violent jagged arcs with forks, white-blue and violet, flickering hard
    variant 3  pulse    the arcane bolt with bright pulses of light running from start to end

Units: one row is 1.0 high (28 px of content); caps are 60/28 wide, the strip 380/28 wide, and
everything is periodic in the strip's width, so cap | strip | strip | ... | cap joins up.

    blender -b --python tools/fx/tether_arcane_blend.py -- OUTDIR [frames=4] [scale=6] [samples=192]"""
import math
import os
import random
import sys

import bpy  # noqa: I001
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/tether", 4, 6, 192)
VARIANTS = [0, 1, 2, 3] if not ONLY else [int(v) for v in ONLY]
rng = random.Random(866889)

CAPW, STRIPW = 60 / 28, 380 / 28
P = STRIPW / 2
X0, X1 = CAPW, CAPW + STRIPW            # the strip; the end cap is drawn right after it
NODE_S, NODE_E = CAPW * 0.42, X1 + CAPW * 0.58
PX = 28 * RES                           # pixels per unit (RES = supersampling scale)
A.stage(int(60 * RES), int(28 * RES), SAMPLES, light=True)
CORE, CORE_E = A.emit("core", (0.85, 1.0, 1.0), 30.0)
GLOW, _ = A.emit("glow", A.TEAL, 3.0)
GLOW2, _ = A.emit("glow2", A.VIOLET, 2.0)
RIB, RIB_E = A.fade_emit("ribbon", A.MAGENTA, 6.0, 1.0)
RIB2, _ = A.fade_emit("ribbon2", A.GOLD, 5.0, 1.0)
NODE, NODE_EM = A.emit("node", (1.0, 0.9, 1.0), 40.0)
GOLDR, _ = A.fade_emit("goldRib", (1.0, 0.72, 0.25), 5.0, 1.0)
GOLDR2, _ = A.fade_emit("goldRib2", (1.0, 0.86, 0.5), 4.0, 1.0)
THREAD, _ = A.emit("thread", (1.0, 0.85, 0.55), 6.0)
THREADG, _ = A.emit("threadG", (1.0, 0.6, 0.2), 1.2)
MOTE, _ = A.emit("mote", (1.0, 0.9, 0.6), 18.0)
STORM, STORM_E = A.emit("storm", (0.85, 0.92, 1.0), 45.0)
STORMG, _ = A.emit("stormG", (0.35, 0.55, 1.0), 4.0)
STORMV, _ = A.emit("stormV", (0.65, 0.3, 1.0), 3.0)
PULSE, PULSE_E = A.emit("pulse", (1.0, 0.95, 1.0), 60.0)
PULSEG, _ = A.emit("pulseG", A.MAGENTA, 5.0)
RING, _ = A.emit("ring", A.GOLD, 8.0)
RINGV, _ = A.emit("ringV", A.BRIGHT, 6.0)
cam = C.camera((0, 0, 5), (0, 0, 0), ortho=1.0)


def env(x):
    """0 at the nodes, 1 in the strip: the bolt is pinned to the nodes."""
    if x < X0:
        return A.smooth01((x - NODE_S) / (X0 - NODE_S))
    if x > X1:
        return A.smooth01((NODE_E - x) / (NODE_E - X1))
    return 1.0


def bolt(name, r2, xs, amp, kmax, core, glow, rc, rg, clamp=0.3):
    harm = [(k, r2.uniform(-1, 1) * amp / k ** 0.85, r2.uniform(0, 2 * math.pi)) for k in range(1, kmax)]
    ys = []
    for x in xs:
        y = sum(a * math.sin(2 * math.pi * k * (x - X0) / P + p) for k, a, p in harm)
        ys.append(max(-clamp, min(clamp, y)) * env(x))
    pts = [(x, y, 0.0) for x, y in zip(xs, ys)]
    A.tube_mesh(name + "c", core, pts, [rc] * len(pts), 6)
    A.tube_mesh(name + "g", glow, pts, [rg] * len(pts), 6)
    return ys


def nodes(f, r2, ring=RING, dots=RINGV, k=40.0):
    C.sphere("tt_nodeS", NODE, 0.07, (NODE_S, 0, 0), 16)
    C.sphere("tt_nodeE", NODE, 0.09, (NODE_E, 0, 0), 16)
    for x, rr in ((NODE_S, 0.24), (NODE_E, 0.3)):
        C.torus("tt_r%.1f" % x, ring, rr, 0.012, (x, 0, 0), (0, 0, f * 0.6), 64, 6)
        for j in range(6):
            a = 2 * math.pi * j / 6 + f * 2 * math.pi / 6 / FRAMES   # one dot step per loop: seamless
            C.sphere("tt_d%.1f_%d" % (x, j), dots, 0.018, (x + (rr + 0.07) * math.cos(a), (rr + 0.07) * math.sin(a), 0), 8)
    NODE_EM.inputs["Strength"].default_value = k * (1 + 0.3 * r2.random())


def build_calm(f):
    A.clear_objects("tt_")
    r2 = random.Random(2000 + f)
    xs = [NODE_S + (NODE_E - NODE_S) * i / 1400 for i in range(1401)]
    A.tube_mesh("tt_thread", THREAD, [(x, 0, 0) for x in xs[::4]], [0.008 * (0.3 + 0.7 * env(x)) for x in xs[::4]], 6)
    A.tube_mesh("tt_threadG", THREADG, [(x, 0, -0.02) for x in xs[::4]], [0.05 * env(x) + 0.01 for x in xs[::4]], 6)
    for j, (mat, sh) in enumerate(((GOLDR, 0.0), (GOLDR2, 0.5))):
        pts, w, fd = [], [], []
        for x in xs[::2]:
            u = 1 * (x - X0) / P - f / FRAMES + sh      # one wave per half strip, one wave per loop
            y = 0.16 * math.sin(2 * math.pi * u) * env(x)
            pts.append((x, y, -0.05 + 0.01 * j))
            w.append((0.035 + 0.055 * abs(math.cos(2 * math.pi * u))) * (0.2 + 0.8 * env(x)))
            fd.append(0.55 + 0.45 * abs(math.cos(2 * math.pi * u)))
        A.strip_mesh("tt_grib%d" % j, mat, pts, w, (0, 0, 1), fd)
    for k in range(6):                                   # motes drifting along, one period per loop
        x = X0 + ((k + f / FRAMES) % 6) / 6 * STRIPW
        y = 0.12 * math.sin(2 * math.pi * k / 6 * 3 + 1.3)
        for x2 in (x - STRIPW, x, x + STRIPW):
            if NODE_S < x2 < NODE_E:
                C.sphere("tt_m%d_%.2f" % (k, x2), MOTE, 0.018 * env(x2) + 0.002, (x2, y * env(x2), 0.02), 8)
    nodes(f, r2, RING, RING, 30.0)


def build_storm(f):
    A.clear_objects("tt_")
    r2 = random.Random(3000 + f)
    xs = [NODE_S + (NODE_E - NODE_S) * i / 1400 for i in range(1401)]
    STORM_E.inputs["Strength"].default_value = 45.0 * r2.uniform(0.7, 1.3)
    for b in range(3):
        ys = bolt("tt_sb%d" % b, r2, xs, 0.26, 60, STORM, STORMG if b != 1 else STORMV, 0.013 if b == 0 else 0.008, 0.045,
                  0.38)
        # forks: short jagged branches, kept inside the strip so it still tiles
        for k in range(4):
            x0 = X0 + r2.uniform(0.08, 0.92) * STRIPW
            i = min(range(len(xs)), key=lambda q: abs(xs[q] - x0))
            p = [(xs[i], ys[i], 0.0)]
            d = r2.choice((-1, 1))
            for s in range(5):
                p.append((p[-1][0] + r2.uniform(0.04, 0.12), p[-1][1] + d * r2.uniform(0.02, 0.07), 0.0))
            p = [(min(X1 - 0.05, q[0]), max(-0.42, min(0.42, q[1])), 0.0) for q in p]
            A.tube_mesh("tt_sf%d_%d" % (b, k), STORM, p, [0.006 * (1 - s / 6) + 0.002 for s in range(6)], 5)
            A.tube_mesh("tt_sfg%d_%d" % (b, k), STORMG, p, [0.025 * (1 - s / 6) + 0.005 for s in range(6)], 5)
    for k in range(10):                                  # sparks spat off the arcs
        x = X0 + r2.uniform(0.03, 0.97) * STRIPW
        C.sphere("tt_sp%d" % k, STORM, r2.uniform(0.008, 0.016), (x, r2.uniform(-0.38, 0.38), 0.02), 6)
    nodes(f, r2, STORMG, STORM, 60.0)


def build_pulse(f):
    build(f, 0.5)
    for k in range(2):                                   # two pulses per strip, a quarter spacing per frame
        for rep in range(-2, 3):
            x = X0 + (k + f / FRAMES + 0.125) * STRIPW / 2 + rep * STRIPW
            if NODE_S - 0.2 < x < NODE_E + 0.2:
                e = env(x)
                if e < 0.05:
                    continue
                C.sphere("tt_p%d_%d" % (k, rep), PULSE, 0.11 * e, (x, 0, 0.03), 16)
                xs = [x + 1.4 * (q / 30 - 0.5) for q in range(31)]
                A.tube_mesh("tt_pg%d_%d" % (k, rep), PULSEG, [(q, 0, 0.0) for q in xs],
                            [0.17 * e * math.exp(-((q - x) / 0.32) ** 2) + 0.002 for q in xs], 8)


def build(f, rib_scale=1.0):
    A.clear_objects("tt_")
    r2 = random.Random(1000 + f)
    xs = [NODE_S + (NODE_E - NODE_S) * i / 1400 for i in range(1401)]
    for bolt in range(2):
        harm = [(k, r2.uniform(-1, 1) * 0.16 / k ** 0.85, r2.uniform(0, 2 * math.pi)) for k in range(1, 40)]
        ys = []
        for x in xs:
            y = sum(a * math.sin(2 * math.pi * k * (x - X0) / P + p) for k, a, p in harm)
            ys.append(max(-0.3, min(0.3, y * (0.9 if bolt == 0 else 0.6))) * env(x))
        pts = [(x, y, 0.0) for x, y in zip(xs, ys)]
        A.tube_mesh("tt_core%d" % bolt, CORE, pts, [0.014 if bolt == 0 else 0.008] * len(pts), 6)
        A.tube_mesh("tt_glow%d" % bolt, GLOW if bolt == 0 else GLOW2, pts, [0.05] * len(pts), 6)
    for j, (mat, sh) in enumerate(((RIB, 0.0), (RIB2, 0.5))):
        pts, w, fd = [], [], []
        for x in xs[::2]:
            u = 2 * (x - X0) / P - f / FRAMES + sh
            y = 0.22 * math.sin(2 * math.pi * u) * env(x)
            pts.append((x, y, -0.05))
            w.append((0.05 + 0.05 * abs(math.cos(2 * math.pi * u))) * (0.2 + 0.8 * env(x)))
            fd.append((0.35 + 0.65 * (0.5 + 0.5 * math.sin(2 * math.pi * (u * 0.5))) ** 2) * rib_scale)
        A.strip_mesh("tt_rib%d" % j, mat, pts, w, (0, 0, 1), fd)
    nodes(f, r2)


sc = bpy.context.scene
BUILD = {0: build, 1: build_calm, 2: build_storm, 3: build_pulse}
for v in VARIANTS:
    for f in A.frames_wanted(FRAMES):
        BUILD[v](f)
        for part, cx, w in (("s", CAPW / 2, CAPW), ("m", X0 + STRIPW / 2, STRIPW), ("e", X1 + CAPW / 2, CAPW)):
            sc.render.resolution_x = int(round(w * PX))
            sc.render.resolution_y = int(28 * RES)
            cam.data.ortho_scale = w
            cam.location = (cx, 0, 5)
            A.save_light(os.path.join(OUT, "%s%d%02d.npy" % (part, v, f)))
        print("tether variant", v, "frame", f, flush=True)
