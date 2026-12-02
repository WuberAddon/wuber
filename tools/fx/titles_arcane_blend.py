"""Wuber title emblems (BLEND), round 2: six jewelled emblems for the rider titles, each tier a new
silhouette, a new metal and a new gem, and plainly grander than the one before:

    Learner           bronze roundel, green cabochon                   (plain round disc)
    Cabbie            silver heater shield, blue sapphire              (shield)
    Black Cab         onyx hexagon in gunmetal, amethyst               (hexagon, black face)
    Chauffeur         rose-gold eight-point star, ruby                 (star)
    Has The Knowledge gold twelve-point starburst, diamond, a tiny rune orbiting
    Founder           crowned gold sunburst, violet diamond, a crown on top

A neutral studio (grey world, white strips, warm key, cool rim) so silver reads silver and gold reads
gold. The emblem sways a little to catch the light (a seamless 10-frame loop); the glint sweep and the
sparkle pulse are added by tools/fx_arcane.py.

    blender -b --python tools/fx/titles_arcane_blend.py -- OUTDIR [frames=10] [res=384] [samples=384] [only]"""
import math
import os
import random
import sys

import bpy  # noqa: I001
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arcane_common_blend as A  # noqa: E402
import common_blend as C  # noqa: E402

OUT, FRAMES, RES, SAMPLES, ONLY = A.args("/tmp/fxr_arcane/titles", 10, 384, 384)
rng = random.Random(48497)
ORDER = ["learner", "cabbie", "blackcab", "chauffeur", "knowledge", "founder"]


def neutral_world():
    world = bpy.data.worlds.new("neutral")
    bpy.context.scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1.0
    mr.inputs["From Max"].default_value = 1.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    cr = ramp.color_ramp
    stops = [(0.0, (0.01, 0.01, 0.012)), (0.36, (0.04, 0.04, 0.045)), (0.40, (0.9, 0.86, 0.8)), (0.44, (0.02, 0.02, 0.025)),
             (0.52, (0.10, 0.10, 0.11)), (0.60, (0.02, 0.02, 0.025)), (0.66, (1.8, 1.75, 1.65)), (0.71, (0.03, 0.03, 0.035)),
             (0.88, (0.08, 0.085, 0.10)), (0.93, (1.2, 1.22, 1.3)), (1.0, (0.2, 0.21, 0.23))]
    cr.elements[0].position, cr.elements[0].color = stops[0][0], (*stops[0][1], 1)
    cr.elements[1].position, cr.elements[1].color = stops[-1][0], (*stops[-1][1], 1)
    for p, c in stops[1:-1]:
        e = cr.elements.new(p)
        e.color = (*c, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.0
    nt.links.new(bg.outputs[0], out.inputs["Surface"])


def lights():
    C.area_light("key", (-2.5, -4.0, 3.5), (0, 0, 0), 260, (1.0, 0.96, 0.9), 1.5)
    C.area_light("fill", (3.0, -3.5, 0.5), (0, 0, 0), 70, (0.85, 0.9, 1.0), 3.0)
    C.area_light("rim", (0.5, 3.0, 2.5), (0, 0, 0), 300, (1.0, 1.0, 1.0), 1.5)


def metal(name, tint, rough):
    return C.principled(name, tint, metallic=1.0, rough=rough, spec=0.7)


def circle(r, n=96, start=0.0):
    return [(r * math.cos(start + 2 * math.pi * i / n), r * math.sin(start + 2 * math.pi * i / n)) for i in range(n)]


def star(n, ro, ri, start=math.pi / 2, round_=0.0):
    pts = []
    for i in range(2 * n):
        a = start + math.pi * i / n
        r = ro if i % 2 == 0 else ri
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts


def scale(loop, s, dy=0.0):
    return [(x * s, y * s + dy) for x, y in loop]


def shield(s=1.0):
    pts = []
    for i in range(41):                 # a gently arched top
        x = -0.78 + 1.56 * i / 40
        pts.append((x, 0.70 + 0.06 * (1 - (x / 0.78) ** 2)))
    for i in range(2, 60):              # sides curving to the point at the bottom
        u = i / 60
        x = 0.78 * math.cos(u * math.pi / 2) ** 0.8
        y = 0.70 - 1.70 * u ** 1.25
        pts.append((x, y))
    pts.append((0.0, -1.0))
    for i in range(59, 1, -1):
        u = i / 60
        x = 0.78 * math.cos(u * math.pi / 2) ** 0.8
        y = 0.70 - 1.70 * u ** 1.25
        pts.append((-x, y))
    return scale(pts, s, 0.08 * s)


def plate(name, mat, loops, depth, bevel, y):
    o = C.outline_object(name, mat, loops, depth, bevel)
    o.rotation_euler = (math.pi / 2, 0, 0)
    o.location = (0, y, 0)
    return o


def brilliant(name, mat, s, loc, table=0.55, depth=0.45, seg=8):
    bm = bmesh.new()
    for k in range(seg):
        a = 2 * math.pi * k / seg
        bm.verts.new((table * s * math.cos(a), -0.30 * s, table * s * math.sin(a)))
    for k in range(seg):
        a = 2 * math.pi * (k + 0.5) / seg
        bm.verts.new((0.82 * s * math.cos(a), -0.17 * s, 0.82 * s * math.sin(a)))
    for k in range(2 * seg):
        a = 2 * math.pi * k / (2 * seg)
        bm.verts.new((s * math.cos(a), 0, s * math.sin(a)))
    bm.verts.new((0, depth * s * 1.6, 0))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    o = C.mesh_object(name, bm, mat, smooth=False)
    o.location = loc
    return o


def cabochon(name, mat, s, loc):
    o = C.sphere(name, mat, s, loc, 32)
    o.scale = (1.0, 0.55, 1.0)
    return o


def gem_mat(name, col, ior=1.9, glow=0.35, disp=0.5):
    return A.crystal_mat(name, col, ior, disp, 0.05, glow)


def dots(name, mat, r, n, size, y, start=0.0):
    return [C.sphere("%s%d" % (name, k), mat, size, (r * math.cos(start + 2 * math.pi * k / n), y, r * math.sin(start + 2 * math.pi * k / n)), 10)
            for k in range(n)]


def build(tid):
    A.stage(RES, RES, SAMPLES, light=False)
    neutral_world()
    lights()
    objs, extra = [], {}
    if tid == "learner":
        br = metal("bronze", (0.72, 0.42, 0.20), 0.22)
        br2 = metal("bronze2", (0.42, 0.24, 0.11), 0.38)
        g = gem_mat("emerald", (0.05, 0.85, 0.30), 1.6, 0.5, 0.2)
        objs.append(plate("disc", br2, [circle(0.66)], 0.05, 0.02, 0.0))
        objs.append(C.torus("rim", br, 0.66, 0.06, (0, 0, 0), (math.pi / 2, 0, 0), 96, 12))
        objs += dots("rivet", br, 0.52, 8, 0.03, -0.06, math.pi / 8)
        objs.append(C.torus("bezel", br, 0.22, 0.03, (0, -0.06, 0), (math.pi / 2, 0, 0), 64, 10))
        objs.append(cabochon("gem", g, 0.2, (0, -0.06, 0)))
        cam_scale = 2.45
    elif tid == "cabbie":
        si = metal("silver", (0.93, 0.94, 0.97), 0.12)
        si2 = metal("silver2", (0.62, 0.65, 0.72), 0.30)
        g = gem_mat("sapphire", (0.08, 0.28, 1.0), 1.77, 0.4, 0.4)
        sh = shield(0.92)
        objs.append(plate("shield", si, [sh], 0.07, 0.03, 0.0))
        objs.append(plate("inlay", si2, [scale(shield(0.92), 0.82, 0.0)], 0.07, 0.015, -0.03))
        # a chevron band across the shield
        objs.append(C.tube_along("chev", si, [(-0.55, -0.12, 0.05), (0.0, -0.12, -0.25), (0.55, -0.12, 0.05)], 0.035))
        objs.append(C.torus("bezel", si, 0.24, 0.035, (0, -0.12, 0.30), (math.pi / 2, 0, 0), 64, 10))
        objs.append(brilliant("gem", g, 0.22, (0, -0.12, 0.30)))
        cam_scale = 2.35
    elif tid == "blackcab":
        gun = metal("gunmetal", (0.42, 0.43, 0.47), 0.18)
        on = C.principled("onyx", (0.004, 0.004, 0.006), rough=0.10, coat=0.5, spec=0.35, ior=1.45)
        g = gem_mat("amethyst", (0.55, 0.12, 1.0), 1.9, 0.6, 0.5)
        hexo = circle(0.86, 6, math.pi / 6)
        objs.append(plate("frame", gun, [hexo], 0.08, 0.03, 0.0))
        objs.append(plate("onyx", on, [circle(0.72, 6, math.pi / 6)], 0.08, 0.02, -0.04))
        for k in range(6):
            a = math.pi / 6 + 2 * math.pi * k / 6
            objs.append(brilliant("acc%d" % k, gem_mat("am%d" % k, (0.6, 0.2, 1.0), 1.9, 0.5), 0.055,
                                  (0.80 * math.cos(a), -0.10, 0.80 * math.sin(a))))
        objs.append(C.torus("bezel", gun, 0.30, 0.04, (0, -0.10, 0), (math.pi / 2, 0, 0), 64, 10))
        objs.append(brilliant("gem", g, 0.29, (0, -0.12, 0)))
        cam_scale = 2.3
    elif tid == "chauffeur":
        rg = metal("rosegold", (1.0, 0.62, 0.52), 0.12)
        rg2 = metal("rosegold2", (0.80, 0.42, 0.36), 0.3)
        g = gem_mat("ruby", (0.95, 0.03, 0.10), 1.77, 0.5, 0.4)
        objs.append(plate("star", rg, [star(8, 0.98, 0.58, math.pi / 2)], 0.07, 0.025, 0.0))
        objs.append(plate("star2", rg2, [star(8, 0.74, 0.46, math.pi / 2 + math.pi / 8)], 0.07, 0.02, -0.04))
        objs.append(C.torus("ring", rg, 0.42, 0.035, (0, -0.09, 0), (math.pi / 2, 0, 0), 96, 10))
        objs += dots("pearl", rg, 0.42, 16, 0.022, -0.12)
        objs.append(C.torus("bezel", rg, 0.28, 0.035, (0, -0.10, 0), (math.pi / 2, 0, 0), 64, 10))
        objs.append(brilliant("gem", g, 0.27, (0, -0.12, 0)))
        cam_scale = 2.2
    elif tid == "knowledge":
        go = metal("gold", (1.0, 0.77, 0.32), 0.08)
        go2 = metal("gold2", (0.85, 0.58, 0.20), 0.25)
        g = A.crystal_mat("diamond", (0.98, 0.98, 1.0), 2.42, 1.0, 0.0, 0.35)
        objs.append(plate("burst", go, [star(12, 0.98, 0.66, math.pi / 2)], 0.07, 0.025, 0.0))
        objs.append(plate("burst2", go2, [star(12, 0.80, 0.60, math.pi / 2 + math.pi / 12)], 0.07, 0.02, -0.04))
        objs.append(C.torus("ring", go, 0.50, 0.04, (0, -0.09, 0), (math.pi / 2, 0, 0), 96, 12))
        tl = A.crystal_mat("topaz", (0.2, 0.9, 0.8), 1.9, 0.6, 0.0, 0.5)
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            objs.append(brilliant("acc%d" % k, tl, 0.06, (0.50 * math.cos(a), -0.12, 0.50 * math.sin(a))))
        objs.append(C.torus("bezel", go, 0.32, 0.04, (0, -0.10, 0), (math.pi / 2, 0, 0), 64, 10))
        objs.append(brilliant("gem", g, 0.31, (0, -0.12, 0), 0.5, 0.5, 12))
        # the tiny rune that orbits (kept outside the root: it does not sway)
        rm, re_ = A.emit("rune", (0.25, 1.0, 0.85), 18.0)
        rune = C.link(bpy.data.objects.new("runeRoot", None))
        parts = []
        for k, (p0, p1) in enumerate((((-0.05, -0.06), (0.0, 0.07)), ((0.0, 0.07), (0.05, -0.06)), ((-0.035, -0.01), (0.035, -0.01)))):
            parts.append(C.tube_along("runeS%d" % k, rm, [(2.2 * p0[0], 0, 2.2 * p0[1]), (2.2 * p1[0], 0, 2.2 * p1[1])], 0.03))
        C.parent_all(rune, parts)
        extra["rune"] = rune
        cam_scale = 2.35
    else:  # founder: crowned sunburst
        go = metal("gold", (1.0, 0.78, 0.30), 0.06)
        go2 = metal("gold2", (0.9, 0.6, 0.2), 0.22)
        g = A.crystal_mat("violetDiamond", (0.42, 0.10, 1.0), 2.42, 1.0, 0.0, 0.7)
        rays = []
        for i in range(32):
            a = math.pi / 2 + math.pi * i / 16
            r = (0.92 if i % 4 == 0 else (0.80 if i % 2 == 0 else 0.56))
            rays.append((r * math.cos(a), r * math.sin(a) - 0.08))
        objs.append(plate("sun", go, [rays], 0.06, 0.02, 0.0))
        objs.append(plate("disc", go2, [scale(circle(0.50), 1.0, -0.08)], 0.07, 0.025, -0.03))
        objs.append(C.torus("ring", go, 0.50, 0.04, (0, -0.10, -0.08), (math.pi / 2, 0, 0), 96, 12))
        objs += [o for o in dots("pearl", go, 0.43, 12, 0.026, -0.12)]
        for o in objs[-12:]:
            o.location.z -= 0.08
        objs.append(brilliant("gem", g, 0.30, (0, -0.13, -0.08), 0.5, 0.5, 12))
        # the crown: a band with five points, a pearl on each, a ruby in the band
        cr = [(-0.42, 0.50), (0.42, 0.50), (0.46, 0.66), (0.40, 0.92), (0.22, 0.72), (0.0, 1.0), (-0.22, 0.72), (-0.40, 0.92), (-0.46, 0.66)]
        objs.append(plate("crown", go2, [scale(cr, 1.0, 0.0)], 0.08, 0.025, -0.10))
        for k, (x, z) in enumerate(((0.40, 0.95), (0.0, 1.04), (-0.40, 0.95), (0.22, 0.75), (-0.22, 0.75))):
            objs.append(C.sphere("cp%d" % k, go if k > 2 else A.crystal_mat("cpg%d" % k, (1.0, 0.95, 0.9), 2.0, 0.3, 0.0, 0.6), 0.05, (x, -0.16, z), 14))
        for k, x in enumerate((-0.24, 0.0, 0.24)):
            objs.append(brilliant("cg%d" % k, gem_mat("ruby%d" % k, (0.95, 0.05, 0.12), 1.8, 0.5), 0.05, (x, -0.17, 0.585)))
        cam_scale = 2.3
    root = C.link(bpy.data.objects.new("token", None))
    C.parent_all(root, objs)
    root.location = (0, 0, 0.04 if tid == "cabbie" else 0.0)
    if tid == "founder":
        root.location = (0, 0, -0.04)
    C.camera((0, -9.0, 0.9), (0, 0, 0), ortho=cam_scale)
    out = os.path.join(OUT, tid)
    os.makedirs(out, exist_ok=True)
    for f in A.frames_wanted(FRAMES):
        t = f / FRAMES
        root.rotation_euler = (math.radians(4.0 * math.cos(2 * math.pi * t)), 0, math.radians(16.0 * math.sin(2 * math.pi * t)))
        if "rune" in extra:
            a = 2 * math.pi * t + math.pi / 2
            extra["rune"].location = (0.80 * math.cos(a), -0.6, 0.80 * math.sin(a))
            extra["rune"].rotation_euler = (0, -a + math.pi / 2, 0)
        C.render_to(os.path.join(out, "f%02d.png" % f))
    print("done", tid, flush=True)


for tid in ORDER:
    if ONLY and tid not in ONLY:
        continue
    build(tid)
