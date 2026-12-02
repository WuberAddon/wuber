"""Shared Blender 5.x Cycles GPU helpers for the Wuber Arcane FX Pack.

Provides:
- GPU Cycles setup (CUDA/OptiX on NVIDIA RTX with CPU fallback + OpenImageDenoise)
- Blender 5.x node helpers (no deprecated Material.use_nodes calls)
- Wuber signature palette (royal violet, orchid, magenta, burnished gold, arcane teal, fel green)
- Physically based shaders: trichromatic dispersive glass, subsurface crystal, 3D volumetric
  nebula/caustics, brushed/hammered metals, Fresnel-boosted arcane emission
- Pure-Python 3D geometry builders (no PIL/skimage required inside Blender): bevelled rings,
  arc segments, 3D engraved/glowing runes, faceted crystals, tapered ribbons, merged spark clouds

Runs either via `blender --background --factory-startup --python <script> -- <args>`
or via plain Python when `bpy` is installed as a module.
"""
import math
import os
import random
import sys
import tempfile
import time

import bpy  # noqa: I001 (bpy first: provides bmesh and mathutils)
import bmesh
from mathutils import Euler, Matrix, Vector


# ---------------------------------------------------------------------------
# Cross-process 2-slot GPU render gate (keeps at most 2 heavy Cycles jobs live)
# ---------------------------------------------------------------------------
class GPUSlot:
    """File-locked semaphore allowing at most `slots` concurrent GPU renders."""

    def __init__(self, slots=2, poll=0.5):
        self.slots = slots
        self.poll = poll
        self.slot_dir = os.path.join(tempfile.gettempdir(), "wuber_fx_gpu_slots")
        self.lock_path = None
        self._fd = None

    def _pid_alive(self, pid):
        if pid <= 0:
            return False
        if os.name == "nt":
            try:
                import ctypes
                h = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid)
                if not h:
                    return False
                code = ctypes.c_ulong()
                ok = ctypes.windll.kernel32.GetExitCodeProcess(h, ctypes.byref(code))
                ctypes.windll.kernel32.CloseHandle(h)
                return bool(ok and code.value == 259)
            except Exception:
                return True
        try:
            os.kill(pid, 0)
            return True
        except OSError:
            return False

    def __enter__(self):
        os.makedirs(self.slot_dir, exist_ok=True)
        while True:
            for i in range(self.slots):
                p = os.path.join(self.slot_dir, "slot_%d.lock" % i)
                try:
                    fd = os.open(p, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                    os.write(fd, str(os.getpid()).encode("ascii"))
                    os.close(fd)
                    self.lock_path = p
                    return self
                except FileExistsError:
                    try:
                        with open(p, "r", encoding="ascii") as f:
                            pid = int(f.read().strip() or "0")
                        age = time.time() - os.path.getmtime(p)
                        if (not self._pid_alive(pid)) or age > 1800:
                            os.remove(p)
                    except OSError:
                        pass
            time.sleep(self.poll)

    def __exit__(self, exc_type, exc, tb):
        if self.lock_path:
            try:
                os.remove(self.lock_path)
            except OSError:
                pass
            self.lock_path = None
        return False

# ---------------------------------------------------------------------------
# Wuber Arcane Palette (linear-friendly vibrant RGB tuples)
# ---------------------------------------------------------------------------
PALETTE = {
    "night": (0.004, 0.004, 0.012),
    "deep_violet": (0.14, 0.025, 0.38),
    "violet": (0.42, 0.09, 0.85),
    "orchid": (0.62, 0.24, 0.96),
    "magenta": (0.88, 0.16, 0.96),
    "gold": (0.98, 0.64, 0.10),
    "gold_light": (1.00, 0.82, 0.30),
    "gold_deep": (0.62, 0.36, 0.08),
    "teal": (0.06, 0.84, 0.72),
    "teal_bright": (0.28, 0.98, 0.90),
    "fel": (0.12, 0.98, 0.22),
    "fel_hot": (0.72, 1.00, 0.45),
    "hot_white": (1.00, 0.94, 1.00),
    "pure_white": (1.00, 1.00, 1.00),
    "platinum": (0.86, 0.88, 0.94),
    "copper": (0.86, 0.42, 0.22),
    "obsidian": (0.05, 0.04, 0.09),
}


# ---------------------------------------------------------------------------
# CLI argument helper (supports both `blender ... -- args` and `python ... args`)
# ---------------------------------------------------------------------------
def script_args():
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1:]
    return sys.argv[1:]


# ---------------------------------------------------------------------------
# Scene & Cycles GPU setup
# ---------------------------------------------------------------------------
def enable_gpu(sc, prefer=("CUDA", "OPTIX")):
    """Enable Cycles GPU (CUDA preferred on RTX for fast startup; falls back to OptiX then CPU)."""
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
    except Exception:
        sc.cycles.device = "CPU"
        return "CPU"
    for dtype in prefer:
        try:
            prefs.compute_device_type = dtype
            prefs.get_devices()
            matched = [d for d in prefs.devices if d.type == dtype]
            if matched:
                for d in prefs.devices:
                    d.use = (d.type == dtype)
                sc.cycles.device = "GPU"
                return dtype
        except Exception:
            continue
    sc.cycles.device = "CPU"
    return "CPU"


def reset_scene(res_x=320, res_y=None, samples=64, transparent_glass=True,
                max_bounces=12, volume_bounces=4, exposure=0.0):
    """Create a clean Cycles GPU scene with OpenImageDenoise and RGBA transparent film."""
    if res_y is None:
        res_y = res_x
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    dev = enable_gpu(sc)

    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.015
    sc.cycles.max_bounces = max_bounces
    sc.cycles.diffuse_bounces = 4
    sc.cycles.glossy_bounces = 6
    sc.cycles.transmission_bounces = max_bounces
    sc.cycles.transparent_max_bounces = max_bounces
    sc.cycles.volume_bounces = volume_bounces
    if hasattr(sc.cycles, "volume_step_rate"):
        sc.cycles.volume_step_rate = 0.5
    sc.cycles.sample_clamp_direct = 18.0
    sc.cycles.sample_clamp_indirect = 8.0
    if hasattr(sc.cycles, "film_transparent_glass"):
        sc.cycles.film_transparent_glass = transparent_glass
    if hasattr(sc.cycles, "caustics_reflective"):
        sc.cycles.caustics_reflective = True
    if hasattr(sc.cycles, "caustics_refractive"):
        sc.cycles.caustics_refractive = True
    try:
        sc.cycles.use_denoising = True
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
        if hasattr(sc.cycles, "denoising_input_passes"):
            sc.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    except Exception:
        pass

    sc.render.resolution_x = int(res_x)
    sc.render.resolution_y = int(res_y)
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "8"
    sc.view_settings.exposure = exposure
    try:
        sc.view_settings.view_transform = "Standard"
        sc.view_settings.look = "None"
    except Exception:
        pass
    return sc, dev


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def look_at(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def setup_camera(loc, target=(0, 0, 0), lens=65.0, ortho=None, dof_dist=None, fstop=2.8):
    cam = bpy.data.cameras.new("cam")
    if ortho is not None:
        cam.type = "ORTHO"
        cam.ortho_scale = ortho
    else:
        cam.lens = lens
    cam.clip_start = 0.05
    cam.clip_end = 200.0
    if dof_dist is not None:
        cam.dof.use_dof = True
        cam.dof.focus_distance = dof_dist
        cam.dof.aperture_fstop = fstop
    o = link(bpy.data.objects.new("cam", cam))
    o.location = loc
    look_at(o, target)
    bpy.context.scene.camera = o
    return o


def area_light(name, loc, target, energy, color, size, size_y=None):
    l = bpy.data.lights.new(name, "AREA")
    l.energy = energy
    l.color = color
    l.size = size
    if size_y is not None:
        l.shape = "RECTANGLE"
        l.size_y = size_y
    o = link(bpy.data.objects.new(name, l))
    o.location = loc
    look_at(o, target)
    return o


def point_light(name, loc, energy, color, radius=0.04):
    l = bpy.data.lights.new(name, "POINT")
    l.energy = energy
    l.color = color
    l.shadow_soft_size = radius
    o = link(bpy.data.objects.new(name, l))
    o.location = loc
    return o


def _ensure_tree(datablock):
    if datablock.node_tree is None:
        datablock.use_nodes = True
    return datablock.node_tree


def arcane_world(mode="blend", strength=1.15):
    """Studio reflection world for BLEND jewel/glass objects, or pure black for ADD light FX."""
    world = bpy.data.worlds.new("arcane_world_" + mode)
    bpy.context.scene.world = world
    nt = _ensure_tree(world)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    if mode == "add":
        # Pitch-black opaque film preserves 100% of additive volumetric & transparent-emissive glow
        # (straight-alpha 8-bit PNG clamps RGB <= Alpha when film_transparent=True).
        bpy.context.scene.render.film_transparent = False
        bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        bg.inputs["Strength"].default_value = 0.0
        nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
        return world

    bg.inputs["Strength"].default_value = strength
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
    cr.interpolation = "LINEAR"
    stops = [
        (0.00, (0.06, 0.02, 0.14, 1.0)),
        (0.24, (0.28, 0.08, 0.56, 1.0)),
        (0.34, (3.20, 2.30, 1.15, 1.0)),   # warm gold lower reflection strip
        (0.41, (0.18, 0.07, 0.36, 1.0)),
        (0.49, (0.35, 1.45, 1.40, 1.0)),   # arcane teal horizon bounce
        (0.55, (0.22, 0.08, 0.44, 1.0)),
        (0.64, (4.80, 3.80, 2.20, 1.0)),   # bright warm studio softbox strip
        (0.71, (0.38, 0.14, 0.72, 1.0)),
        (0.84, (0.55, 0.25, 1.05, 1.0)),
        (0.91, (4.20, 4.00, 4.60, 1.0)),   # crisp diamond zenith strip
        (1.00, (1.20, 1.00, 1.50, 1.0)),
    ]
    cr.elements[0].position, cr.elements[0].color = stops[0]
    cr.elements[1].position, cr.elements[1].color = stops[-1]
    for pos, col in stops[1:-1]:
        e = cr.elements.new(pos)
        e.color = col
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    return world


def arcane_studio_lights(scale=1.0, teal_accent=True):
    """Jewel-box studio lighting: warm gold key, violet fill, magenta & teal rims, sparkle points."""
    s = scale
    s2 = s * s
    lights = [
        area_light("key", (-3.0 * s, -4.5 * s, 3.8 * s), (0, 0, 0.2 * s), 950 * s2, (1.0, 0.93, 0.80), 2.4 * s),
        area_light("fill", (4.0 * s, -3.2 * s, 1.4 * s), (0, 0, 0.2 * s), 320 * s2, (0.72, 0.45, 1.0), 3.0 * s),
        area_light("rimL", (-3.4 * s, 3.4 * s, 2.4 * s), (0, 0, 0.3 * s), 800 * s2, (0.90, 0.30, 1.0), 1.3 * s),
        area_light("rimR", (3.6 * s, 3.0 * s, 2.8 * s), (0, 0, 0.3 * s),
                   720 * s2, (0.20, 0.95, 0.88) if teal_accent else (0.55, 0.30, 1.0), 1.3 * s),
        area_light("top", (0, -0.4 * s, 5.8 * s), (0, 0, 0), 380 * s2, (1.0, 0.96, 0.92), 2.0 * s),
        point_light("glintA", (-1.5 * s, -3.0 * s, 2.5 * s), 160 * s2, (1.0, 0.97, 0.88), 0.015 * s),
        point_light("glintB", (1.9 * s, -2.5 * s, 2.1 * s), 110 * s2, (0.75, 0.95, 1.0), 0.015 * s),
    ]
    return lights


# ---------------------------------------------------------------------------
# Physically based Cycles shader builders
# ---------------------------------------------------------------------------
def _set(node, name, val):
    if name in node.inputs:
        node.inputs[name].default_value = val


def metal_material(name, tint=None, rough=0.18, aniso=0.2, bump_strength=0.015, bump_scale=35.0,
                   coat=0.15, emission=None, estrength=0.0):
    """Rich metallic shader with subtle procedural micro-texture so edges catch crisp glints."""
    if tint is None:
        tint = PALETTE["gold"]
    m = bpy.data.materials.new(name)
    nt = _ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    _set(bsdf, "Base Color", (*tint, 1.0))
    _set(bsdf, "Metallic", 1.0)
    _set(bsdf, "Roughness", rough)
    _set(bsdf, "Anisotropic", aniso)
    _set(bsdf, "Coat Weight", coat)
    _set(bsdf, "Coat Roughness", 0.04)
    if emission is not None and estrength > 0:
        _set(bsdf, "Emission Color", (*emission, 1.0))
        _set(bsdf, "Emission Strength", estrength)
    if bump_strength > 0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = bump_scale
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.55
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.004
        nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def dispersive_glass_material(name, tint=(0.88, 0.72, 1.0), ior=1.58, dispersion=0.048,
                              rough=0.018, rim_glow=None, rim_strength=0.65, thin_film=0.0):
    """True spectral RGB dispersion glass (3 Glass BSDFs at offset IORs) + glossy/Fresnel rim glow.

    Keeps glass jewel-bright over transparent film without going dark or muddy.
    """
    m = bpy.data.materials.new(name)
    nt = _ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")

    # 3 monochromatic Glass BSDFs at R, G, B IORs -> real chromatic dispersion fire!
    g_r = nt.nodes.new("ShaderNodeBsdfGlass")
    g_g = nt.nodes.new("ShaderNodeBsdfGlass")
    g_b = nt.nodes.new("ShaderNodeBsdfGlass")
    g_r.inputs["Color"].default_value = (min(1.0, tint[0] * 1.15), 0.0, 0.0, 1.0)
    g_g.inputs["Color"].default_value = (0.0, min(1.0, tint[1] * 1.15), 0.0, 1.0)
    g_b.inputs["Color"].default_value = (0.0, 0.0, min(1.0, tint[2] * 1.15), 1.0)
    g_r.inputs["Roughness"].default_value = rough
    g_g.inputs["Roughness"].default_value = rough
    g_b.inputs["Roughness"].default_value = rough
    g_r.inputs["IOR"].default_value = max(1.05, ior - dispersion)
    g_g.inputs["IOR"].default_value = ior
    g_b.inputs["IOR"].default_value = ior + dispersion

    add_rg = nt.nodes.new("ShaderNodeAddShader")
    add_rgb = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(g_r.outputs["BSDF"], add_rg.inputs[0])
    nt.links.new(g_g.outputs["BSDF"], add_rg.inputs[1])
    nt.links.new(add_rg.outputs["Shader"], add_rgb.inputs[0])
    nt.links.new(g_b.outputs["BSDF"], add_rgb.inputs[1])

    # Crisp Fresnel specular coat so facet edges sparkle sharply
    gloss = nt.nodes.new("ShaderNodeBsdfGlossy")
    gloss.inputs["Color"].default_value = (1.0, 0.96, 1.0, 1.0)
    gloss.inputs["Roughness"].default_value = max(0.01, rough * 0.7)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.28
    mix_coat = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(lw.outputs["Fresnel"], mix_coat.inputs["Fac"])
    nt.links.new(add_rgb.outputs["Shader"], mix_coat.inputs[1])
    nt.links.new(gloss.outputs["BSDF"], mix_coat.inputs[2])

    final_shader = mix_coat.outputs["Shader"]

    if rim_glow is not None and rim_strength > 0:
        lw_rim = nt.nodes.new("ShaderNodeLayerWeight")
        lw_rim.inputs["Blend"].default_value = 0.42
        pw = nt.nodes.new("ShaderNodeMath")
        pw.operation = "POWER"
        pw.inputs[1].default_value = 2.4
        nt.links.new(lw_rim.outputs["Facing"], pw.inputs[0])
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = rim_strength
        nt.links.new(pw.outputs["Value"], mul.inputs[0])
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (*rim_glow, 1.0)
        nt.links.new(mul.outputs["Value"], em.inputs["Strength"])
        add_em = nt.nodes.new("ShaderNodeAddShader")
        nt.links.new(final_shader, add_em.inputs[0])
        nt.links.new(em.outputs["Emission"], add_em.inputs[1])
        final_shader = add_em.outputs["Shader"]

    if thin_film > 0:
        tf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        _set(tf, "Base Color", (*tint, 1.0))
        _set(tf, "Roughness", 0.04)
        _set(tf, "Transmission Weight", 0.95)
        _set(tf, "IOR", ior)
        _set(tf, "Thin Film Thickness", thin_film)
        _set(tf, "Thin Film IOR", 1.38)
        mix_tf = nt.nodes.new("ShaderNodeMixShader")
        mix_tf.inputs["Fac"].default_value = 0.25
        nt.links.new(final_shader, mix_tf.inputs[1])
        nt.links.new(tf.outputs["BSDF"], mix_tf.inputs[2])
        final_shader = mix_tf.outputs["Shader"]

    # Let 80% of direct light pass through glass shadow rays so inner cores/star-sand shine brightly
    lp = nt.nodes.new("ShaderNodeLightPath")
    sh_mul = nt.nodes.new("ShaderNodeMath")
    sh_mul.operation = "MULTIPLY"
    sh_mul.inputs[1].default_value = 0.80
    nt.links.new(lp.outputs["Is Shadow Ray"], sh_mul.inputs[0])
    sh_trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    sh_trans.inputs["Color"].default_value = (
        min(1.0, tint[0] * 0.65 + 0.35),
        min(1.0, tint[1] * 0.65 + 0.35),
        min(1.0, tint[2] * 0.65 + 0.35),
        1.0,
    )
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(sh_mul.outputs["Value"], mix_sh.inputs["Fac"])
    nt.links.new(final_shader, mix_sh.inputs[1])
    nt.links.new(sh_trans.outputs["BSDF"], mix_sh.inputs[2])

    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return m


def subsurface_crystal_material(name, base_color, sss_color=None, emission_color=None,
                                estrength=0.55, ior=1.72, rough=0.04, transmission=0.68,
                                sss_weight=0.45, thin_film=420.0):
    """Luminous faceted gemstone with Cycles subsurface scattering, refraction, and thin-film sheen."""
    m = bpy.data.materials.new(name)
    nt = _ensure_tree(m)
    bsdf = nt.nodes.get("Principled BSDF")
    _set(bsdf, "Base Color", (*base_color, 1.0))
    _set(bsdf, "Roughness", rough)
    _set(bsdf, "IOR", ior)
    _set(bsdf, "Transmission Weight", transmission)
    _set(bsdf, "Subsurface Weight", sss_weight)
    _set(bsdf, "Subsurface Scale", 0.18)
    if sss_color is not None:
        _set(bsdf, "Subsurface Radius", sss_color)
    _set(bsdf, "Coat Weight", 1.0)
    _set(bsdf, "Coat Roughness", 0.02)
    _set(bsdf, "Specular IOR Level", 1.0)
    _set(bsdf, "Thin Film Thickness", thin_film)
    _set(bsdf, "Thin Film IOR", 1.42)
    if emission_color is not None and estrength > 0:
        # Subtle Fresnel-weighted glow so crystal edges shimmer while centers stay deep
        lw = nt.nodes.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.35
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.0
        mr.inputs["From Max"].default_value = 1.0
        mr.inputs["To Min"].default_value = estrength * 0.45
        mr.inputs["To Max"].default_value = estrength * 1.45
        nt.links.new(lw.outputs["Facing"], mr.inputs["Value"])
        _set(bsdf, "Emission Color", (*emission_color, 1.0))
        nt.links.new(mr.outputs["Result"], bsdf.inputs["Emission Strength"])
    return m


def emissive_material(name, color, strength=5.0, rim_color=None, rim_strength=None,
                      falloff_power=0.0, alpha_fade=False):
    """Glowing arcane energy shader; supports Fresnel rim tinting and transparent silhouette fade."""
    m = bpy.data.materials.new(name)
    nt = _ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")

    if rim_color is not None:
        lw = nt.nodes.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.38
        mix_c = nt.nodes.new("ShaderNodeMix")
        mix_c.data_type = "RGBA"
        mix_c.inputs[6].default_value = (*color, 1.0)
        mix_c.inputs[7].default_value = (*rim_color, 1.0)
        nt.links.new(lw.outputs["Facing"], mix_c.inputs[0])
        nt.links.new(mix_c.outputs[2], em.inputs["Color"])
        if rim_strength is not None:
            mr = nt.nodes.new("ShaderNodeMapRange")
            mr.inputs["To Min"].default_value = strength
            mr.inputs["To Max"].default_value = rim_strength
            nt.links.new(lw.outputs["Facing"], mr.inputs["Value"])
            nt.links.new(mr.outputs["Result"], em.inputs["Strength"])
        else:
            em.inputs["Strength"].default_value = strength
    else:
        em.inputs["Color"].default_value = (*color, 1.0)
        em.inputs["Strength"].default_value = strength

    if alpha_fade and falloff_power > 0:
        lw2 = nt.nodes.new("ShaderNodeLayerWeight")
        lw2.inputs["Blend"].default_value = 0.5
        inv = nt.nodes.new("ShaderNodeMath")
        inv.operation = "SUBTRACT"
        inv.inputs[0].default_value = 1.0
        nt.links.new(lw2.outputs["Facing"], inv.inputs[1])
        pw = nt.nodes.new("ShaderNodeMath")
        pw.operation = "POWER"
        pw.inputs[1].default_value = falloff_power
        nt.links.new(inv.outputs["Value"], pw.inputs[0])
        trans = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix_s = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(pw.outputs["Value"], mix_s.inputs["Fac"])
        nt.links.new(trans.outputs["BSDF"], mix_s.inputs[1])
        nt.links.new(em.outputs["Emission"], mix_s.inputs[2])
        nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    else:
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def volumetric_nebula_material(name, col_a=None, col_b=None, density=2.2, emission_strength=4.5,
                               scale=3.0, detail=6.0, w_phase=0.0, radius=1.0):
    """True 3D Cycles volumetric nebula shader with 4D animated noise & radial containment falloff."""
    if col_a is None:
        col_a = PALETTE["violet"]
    if col_b is None:
        col_b = PALETTE["teal_bright"]
    m = bpy.data.materials.new(name)
    nt = _ensure_tree(m)
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Anisotropy"].default_value = 0.45

    tc = nt.nodes.new("ShaderNodeTexCoord")
    # Radial distance in Object space so nebula fades cleanly inside its bounding shell
    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = "LENGTH"
    nt.links.new(tc.outputs["Object"], vlen.inputs[0])
    rad_fade = nt.nodes.new("ShaderNodeMapRange")
    rad_fade.clamp = True
    rad_fade.inputs["From Min"].default_value = 0.0
    rad_fade.inputs["From Max"].default_value = radius
    rad_fade.inputs["To Min"].default_value = 1.0
    rad_fade.inputs["To Max"].default_value = 0.0
    nt.links.new(vlen.outputs["Value"], rad_fade.inputs["Value"])

    # 4D swirling noise for nebula clouds
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "4D"
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = detail
    noise.inputs["Roughness"].default_value = 0.62
    noise.inputs["Distortion"].default_value = 1.8
    noise.inputs["W"].default_value = w_phase
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    # Contrast ramp for wispy filaments
    d_ramp = nt.nodes.new("ShaderNodeMapRange")
    d_ramp.clamp = True
    d_ramp.inputs["From Min"].default_value = 0.34
    d_ramp.inputs["From Max"].default_value = 0.78
    d_ramp.inputs["To Min"].default_value = 0.0
    d_ramp.inputs["To Max"].default_value = 1.0
    nt.links.new(noise.outputs["Fac"], d_ramp.inputs["Value"])

    mask = nt.nodes.new("ShaderNodeMath")
    mask.operation = "MULTIPLY"
    nt.links.new(d_ramp.outputs["Result"], mask.inputs[0])
    nt.links.new(rad_fade.outputs["Result"], mask.inputs[1])

    dens_mul = nt.nodes.new("ShaderNodeMath")
    dens_mul.operation = "MULTIPLY"
    dens_mul.inputs[1].default_value = density
    nt.links.new(mask.outputs["Value"], dens_mul.inputs[0])
    nt.links.new(dens_mul.outputs["Value"], vol.inputs["Density"])

    em_mul = nt.nodes.new("ShaderNodeMath")
    em_mul.operation = "MULTIPLY"
    em_mul.inputs[1].default_value = emission_strength
    nt.links.new(mask.outputs["Value"], em_mul.inputs[0])
    nt.links.new(em_mul.outputs["Value"], vol.inputs["Emission Strength"])

    # Two-tone nebula color ramp (violet -> bright orchid/teal -> hot core)
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.25
    cr.color_ramp.elements[0].color = (*col_a, 1.0)
    mid = cr.color_ramp.elements.new(0.62)
    mid.color = (*col_b, 1.0)
    cr.color_ramp.elements[-1].position = 0.90
    cr.color_ramp.elements[-1].color = (1.0, 0.94, 1.0, 1.0)
    nt.links.new(noise.outputs["Fac"], cr.inputs["Fac"])
    nt.links.new(cr.outputs["Color"], vol.inputs["Color"])
    nt.links.new(cr.outputs["Color"], vol.inputs["Emission Color"])

    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])
    return m, noise


# ---------------------------------------------------------------------------
# Pure-Python 3D Geometry Builders (zero PIL/skimage dependency inside Blender)
# ---------------------------------------------------------------------------
def mesh_object(name, bm, mat=None, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    o = link(bpy.data.objects.new(name, me))
    if mat is not None:
        o.data.materials.append(mat)
    return o


def parent_all(root, objs):
    for o in objs:
        if o is not None and o is not root:
            o.parent = root


def add_sphere(name, mat, radius, loc=(0, 0, 0), segs=24, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs // 2), radius=radius)
    o = mesh_object(name, bm, mat, smooth=smooth)
    o.location = loc
    return o


def add_torus(name, mat, major, minor, loc=(0, 0, 0), rot=(0, 0, 0), seg=96, rseg=16):
    bm = bmesh.new()
    verts = []
    for i in range(seg):
        a = 2.0 * math.pi * i / seg
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for j in range(rseg):
            b = 2.0 * math.pi * j / rseg
            r = major + minor * math.cos(b)
            ring.append(bm.verts.new((r * ca, r * sa, minor * math.sin(b))))
        verts.append(ring)
    for i in range(seg):
        ni = (i + 1) % seg
        for j in range(rseg):
            nj = (j + 1) % rseg
            bm.faces.new((verts[i][j], verts[i][nj], verts[ni][nj], verts[ni][j]))
    o = mesh_object(name, bm, mat, smooth=True)
    o.location = loc
    o.rotation_euler = rot
    return o


def add_arc_tube(name, mat, radius, thickness, a0, a1, z=0.0, segs=64, rseg=10, cap=True):
    """3D glowing/metallic circular arc segment in the XY plane (ideal for drawing rings!)."""
    span = a1 - a0
    if abs(span) < 1e-4:
        return None
    full = abs(span) >= 2.0 * math.pi - 1e-4
    n = max(4, int(segs * abs(span) / (2.0 * math.pi)))
    bm = bmesh.new()
    rings = []
    count = n if full else n + 1
    for i in range(count):
        t = i / n
        a = a0 + span * t
        ca, sa = math.cos(a), math.sin(a)
        # Subtle tip taper on partial arcs
        scale = 1.0
        if not full and cap:
            edge = min(t, 1.0 - t)
            if edge < 0.05:
                scale = 0.35 + 0.65 * (edge / 0.05)
        r_th = thickness * scale
        ring = []
        for j in range(rseg):
            b = 2.0 * math.pi * j / rseg
            rr = radius + r_th * math.cos(b)
            ring.append(bm.verts.new((rr * ca, rr * sa, z + r_th * math.sin(b))))
        rings.append(ring)
    for i in range(n):
        ni = (i + 1) % count
        for j in range(rseg):
            nj = (j + 1) % rseg
            bm.faces.new((rings[i][j], rings[i][nj], rings[ni][nj], rings[ni][j]))
    if not full and cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    return mesh_object(name, bm, mat, smooth=True)


def add_tube_curve(name, mat, points, radius=0.02, taper_ends=False, bevel_res=4, cyclic=False,
                   radii=None):
    """Smooth 3D bevelled curve tube through `points` (optional per-point radii or tapered tips)."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = bevel_res
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    n = len(points)
    for i, p in enumerate(points):
        sp.points[i].co = (p[0], p[1], p[2], 1.0)
        if radii is not None:
            sp.points[i].radius = radii[i]
        elif taper_ends and n > 2:
            u = i / (n - 1)
            sp.points[i].radius = math.sin(math.pi * u) ** 0.55
    sp.use_cyclic_u = cyclic
    o = link(bpy.data.objects.new(name, cu))
    if mat is not None:
        o.data.materials.append(mat)
    return o


# Crisp geometric arcane glyph library (normalized -1..1 coordinates, list of polylines)
RUNE_LIBRARY = [
    [[(0, -1), (0, 1)], [(0, 0.9), (0.65, 0.35)], [(0, 0.25), (0.65, -0.30)]],           # Fehu-arcane
    [[(-0.5, -1), (-0.5, 1), (0.5, 0.3), (0.5, -1)]],                                    # Uruz-arch
    [[(-0.35, -1), (-0.35, 1)], [(-0.35, 0.55), (0.55, 0.05), (-0.35, -0.45)]],          # Thurisaz
    [[(-0.3, -1), (-0.3, 1)], [(-0.3, 0.9), (0.5, 0.45)], [(-0.3, 0.2), (0.5, -0.25)]],  # Ansuz
    [[(-0.4, -1), (-0.4, 1), (0.45, 0.45), (-0.4, 0.0), (0.5, -1)]],                     # Raido
    [[(0.45, 0.85), (-0.45, 0.0), (0.45, -0.85)], [(0.1, 0.2), (0.55, 0.0), (0.1, -0.2)]],
    [[(-0.55, -0.9), (0.55, 0.9)], [(0.55, -0.9), (-0.55, 0.9)]],                        # Gebo-X
    [[(0, -1), (0, 1)], [(0, 0.9), (0.6, 0.4), (0, -0.05)], [(-0.45, -0.6), (0.45, -0.6)]],
    [[(-0.5, -1), (-0.5, 1)], [(0.5, -1), (0.5, 1)], [(-0.5, 0.4), (0.5, -0.4)]],        # Hagalaz
    [[(0, -1), (0, 1)], [(-0.55, 0.4), (0.55, -0.4)], [(-0.4, 0.9), (0.4, 0.9)]],        # Nauthiz
    [[(0, -1), (0, 1)], [(-0.5, 0.5), (0, 0.1), (0.5, 0.5)], [(-0.45, -0.55), (0.45, -0.55)]],
    [[(0, 0.95), (0.6, 0.0), (0, -0.95), (-0.6, 0.0), (0, 0.95)]],                       # Ingwaz diamond
    [[(-0.5, 0.9), (0.5, 0.9), (0, 0.0), (0.5, -0.9), (-0.5, -0.9)]],                    # Hourglass glyph
    [[(0, -1), (0, 1)], [(-0.6, 0.4), (0, 1), (0.6, 0.4)]],                              # Tiwaz spear
    [[(-0.45, -1), (-0.45, 1), (0.4, 0.5), (-0.45, 0.0), (0.45, -0.5), (-0.45, -1)]],    # Berkano
    [[(-0.55, -1), (-0.55, 1), (0, 0.35), (0.55, 1), (0.55, -1)]],                       # Ehwaz-M
    [[(-0.5, -0.9), (0, 0.9), (0.5, -0.9)], [(-0.5, 0.25), (0.5, 0.25)]],                # Arcane A
    [[(0, -1), (0, 1)], [(-0.55, 0.65), (0, 0.1), (0.55, 0.65)], [(-0.45, -0.5), (0, -0.95), (0.45, -0.5)]],
    [[(-0.55, 0.85), (0.55, 0.85), (-0.55, -0.85), (0.55, -0.85)]],                      # Z-sigil
    [[(-0.5, 0.0), (0, 0.95), (0.5, 0.0), (0, -0.95), (-0.5, 0.0)], [(0, 0.95), (0, -0.95)]],
    [[(-0.5, -0.9), (-0.5, 0.5), (0, 0.95), (0.5, 0.5), (0.5, -0.9)], [(-0.5, 0.0), (0.5, 0.0)]],
    [[(-0.55, 0.8), (0.0, 0.1), (0.55, 0.8)], [(-0.55, -0.8), (0.0, -0.1), (0.55, -0.8)], [(0, -0.95), (0, 0.95)]],
    [[(-0.55, 0.3), (0.55, 0.3)], [(-0.55, -0.3), (0.55, -0.3)], [(0, -0.95), (0, 0.95)]],
    [[(-0.45, -0.95), (0.45, 0.0), (-0.45, 0.95)], [(0.45, -0.95), (-0.45, 0.0), (0.45, 0.95)]],
]


def add_rune_mesh(name, mat, glyph_idx, center=(0, 0, 0), size=0.14, rot_z=0.0, stroke_r=0.014):
    """Build a crisp 3D bevelled arcane glyph as a single Curve object in the XY plane."""
    strokes = RUNE_LIBRARY[glyph_idx % len(RUNE_LIBRARY)]
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = stroke_r
    cu.bevel_resolution = 2
    cu.use_fill_caps = True
    c, s = math.cos(rot_z), math.sin(rot_z)
    cx, cy, cz = center
    for poly in strokes:
        sp = cu.splines.new("POLY")
        sp.points.add(len(poly) - 1)
        for i, (lx, ly) in enumerate(poly):
            sx, sy = lx * size, ly * size
            wx = cx + sx * c - sy * s
            wy = cy + sx * s + sy * c
            sp.points[i].co = (wx, wy, cz, 1.0)
    o = link(bpy.data.objects.new(name, cu))
    if mat is not None:
        o.data.materials.append(mat)
    return o


def add_faceted_crystal(name, mat, height=1.7, radius=0.52, sides=6, tip_ratio=0.30,
                        bevel_width=0.014, seed=42, asym=0.08):
    """Natural-yet-jewelled double-terminated crystal prism with sharp bevelled facet edges."""
    rng = random.Random(seed)
    bm = bmesh.new()
    h_body = height * (1.0 - 2.0 * tip_ratio) * 0.5
    h_tip = height * 0.5

    # Slight artisanal asymmetry on each prism edge for authentic mineral look
    radii = [radius * (1.0 + rng.uniform(-asym, asym)) for _ in range(sides)]
    angles = [2.0 * math.pi * i / sides + rng.uniform(-0.04, 0.04) for i in range(sides)]

    # Mid-girdle slightly swelled for extra faceted refraction angles
    ring_bot = [bm.verts.new((radii[i] * 0.92 * math.cos(angles[i]),
                              radii[i] * 0.92 * math.sin(angles[i]), -h_body)) for i in range(sides)]
    ring_mid = [bm.verts.new((radii[i] * 1.04 * math.cos(angles[i] + 0.03),
                              radii[i] * 1.04 * math.sin(angles[i] + 0.03), 0.0)) for i in range(sides)]
    ring_top = [bm.verts.new((radii[i] * 0.90 * math.cos(angles[i]),
                              radii[i] * 0.90 * math.sin(angles[i]), h_body)) for i in range(sides)]
    v_top = bm.verts.new((rng.uniform(-0.02, 0.02) * radius, rng.uniform(-0.02, 0.02) * radius, h_tip))
    v_bot = bm.verts.new((rng.uniform(-0.02, 0.02) * radius, rng.uniform(-0.02, 0.02) * radius, -h_tip * 0.92))

    for i in range(sides):
        ni = (i + 1) % sides
        bm.faces.new((ring_bot[i], ring_bot[ni], ring_mid[ni], ring_mid[i]))
        bm.faces.new((ring_mid[i], ring_mid[ni], ring_top[ni], ring_top[i]))
        bm.faces.new((ring_top[i], ring_top[ni], v_top))
        bm.faces.new((ring_bot[ni], ring_bot[i], v_bot))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_width, segments=1, affect="EDGES")
    return mesh_object(name, bm, mat, smooth=False)


def add_spark_cloud(name, mat, items):
    """Merge many glowing motes/octahedral star-sparks [(x,y,z,r), ...] into ONE fast mesh."""
    bm = bmesh.new()
    for x, y, z, r in items:
        if r <= 1e-5:
            continue
        # Sharp 6-vertex octahedron catches crisp glints and builds fast
        vs = [
            bm.verts.new((x + r, y, z)),
            bm.verts.new((x - r, y, z)),
            bm.verts.new((x, y + r, z)),
            bm.verts.new((x, y - r, z)),
            bm.verts.new((x, y, z + r * 1.35)),
            bm.verts.new((x, y, z - r * 1.35)),
        ]
        bm.faces.new((vs[0], vs[2], vs[4]))
        bm.faces.new((vs[2], vs[1], vs[4]))
        bm.faces.new((vs[1], vs[3], vs[4]))
        bm.faces.new((vs[3], vs[0], vs[4]))
        bm.faces.new((vs[2], vs[0], vs[5]))
        bm.faces.new((vs[1], vs[2], vs[5]))
        bm.faces.new((vs[3], vs[1], vs[5]))
        bm.faces.new((vs[0], vs[3], vs[5]))
    return mesh_object(name, bm, mat, smooth=False)


def render_to(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
