"""Builds the OBS scene collections for the Wuber Streamer Kit. Nothing here touches OBS: it only writes .json files you import.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)

  python build_collection.py                      writes Wuber-stream-1080p.json and Wuber-stream-4k.json next to this script,
                                                  with the placeholder folder name WUBER_KIT_FOLDER (set-kit-folder.ps1 fills it in)
  python build_collection.py --overlay "<full path of the overlay folder, forward slashes>"
                                                  writes Wuber-stream-1080p-READY.json and Wuber-stream-4k-READY.json that point at your overlay folder
  python build_collection.py --canvas 2560x1440 --name "Wuber stream 1440p" --out my.json

Most people never run this: double-clicking START HERE in the kit folder writes the collection for their own canvas straight into OBS
(setup/wuber-kit.ps1 holds the same layout in PowerShell; tests/test_setup_tool.py proves the two give the same collection).

Scenes: Wuber - Live (the game feed, the login cover, masks, panel, game audio, mic), Wuber - Starting soon, Wuber - Be right back (the AFK scene: a Back soon
card and the panel over the away videos, no game, no mic), Wuber - Auto away (a copy of Be right back that only the auto-protect macros use), Wuber - Privacy screen, and the nested
Wuber - Masks, Wuber - Game feed (the game capture, held back DELAY_MS by a Render Delay filter) and Wuber - Login cover.
The login cover (fail closed): Wuber - Login cover sits above the game feed in Live and is ON in the saved file. Only the helper's watcher
takes it off, while it sees Wuber's in-world marker in the game capture; a page under it ("Login cover backup") covers the game by
itself whenever the watcher's heartbeat stops. The masks and the bottom bar stay above both.
The bottom bar sits on top in Live, Starting soon, Be right back and Auto away (it hides where the Windows taskbar pops up).

Safety by construction:
  * the game is a Game Capture of the one WoW window; no Display Capture, no Window Capture, no web browser anywhere
    (tools/check_collection.py fails if one appears);
  * the only Browser Sources are LOCAL HTML FILES of this kit (panel, masks, banner, bottom bar): they are OBS's own embedded pages, not a web browser;
  * the game audio and the mic sit INSIDE the Live scene, so in every other scene they are not mixed at all: OBS mixes only the
    sources of the scene on air;
  * the mic starts on a made-up device name, so no microphone is on air until the streamer picks one by name
    (never "Windows default", which may be a headset in phone quality);
  * the masks page is as big as the canvas and works out by itself where the game picture sits (the game is fitted inside the
    canvas, centred), so there is no size to type and the boxes follow the canvas.
"""
import argparse, json, os, uuid

HERE = os.path.dirname(os.path.abspath(__file__))
OVERLAY = "WUBER_KIT_FOLDER/overlay"   # placeholder; --overlay or set-kit-folder.ps1 replaces it
WINDOW = "World of Warcraft:GxWindowClass:Wow.exe"
MIC = "wuber-kit-pick-your-microphone"   # not a real device: OBS opens no microphone until one is picked
# The login cover: the game picture reaches the stream this much later than OBS sees it, so the helper's watcher (setup/wuber-kit.ps1)
# has time to put the cover up before a frame without Wuber's in-world marker (a login screen) can reach viewers. The game sound
# is held back by the same amount so picture and sound stay together.
DELAY_MS = 500
# OBS's own numbers (1.0 = the slider at the top): game sound about 8 dB down; the music 9 dB down on the waiting scenes, and
# overlay/music-core.js takes another 8 dB off in Wuber - Live (setup/wuber-kit.ps1 has the same two numbers).
GAME_VOLUME = 0.398
MUSIC_VOLUME = 0.355


def abgr(hexrgb):
    r, g, b = int(hexrgb[0:2], 16), int(hexrgb[2:4], 16), int(hexrgb[4:6], 16)
    return (255 << 24) | (b << 16) | (g << 8) | r


NIGHT, GOLD = abgr("0B0B16"), abgr("F9C53E")
U = lambda: str(uuid.uuid4())


def build(CW, CH, name, mic=MIC):
    K = min(CW / 1920.0, CH / 1080.0)       # everything below is written for 1920x1080 and multiplied by K
    HALF = CH / 2.0                         # OBS relative units are pixels / (canvas height / 2)

    def source(nm, sid, settings, muted=False, extra=None):
        d = {
            "prev_ver": 520093699, "name": nm, "uuid": U(), "id": sid, "versioned_id": sid,
            "settings": settings, "mixers": 255, "sync": 0, "flags": 0, "volume": 1.0, "balance": 0.5,
            "enabled": True, "muted": muted, "push-to-mute": False, "push-to-mute-delay": 0,
            "push-to-talk": False, "push-to-talk-delay": 0,
            "hotkeys": {"libobs.mute": [], "libobs.unmute": [], "libobs.push-to-mute": [], "libobs.push-to-talk": []},
            "deinterlace_mode": 0, "deinterlace_field_order": 0, "monitoring_type": 0, "private_settings": {},
        }
        if sid == "browser_source":
            d["hotkeys"]["ObsBrowser.Refresh"] = []
        if extra:
            d.update(extra)
        return d

    def item(src, idn, x=0, y=0, w=None, h=None, fit=False, visible=True):
        """Scene item. fit=True stretches to the whole canvas (scale inside, keeps the ratio); else x,y,w,h in canvas pixels."""
        if fit:
            x, y, w, h, bt = 0, 0, CW, CH, 2
        else:
            bt = 2 if w else 0
        bw, bh = (w or 0), (h or 0)
        return {
            "name": src["name"], "source_uuid": src["uuid"], "visible": visible, "locked": False, "rot": 0.0,
            "scale_ref": {"x": float(CW), "y": float(CH)}, "align": 5,
            "bounds_type": bt, "bounds_align": 0, "bounds_crop": False,
            "crop_left": 0, "crop_top": 0, "crop_right": 0, "crop_bottom": 0,
            "id": idn, "group_item_backup": False,
            "pos": {"x": float(x), "y": float(y)},
            "pos_rel": {"x": (x - CW / 2.0) / HALF, "y": (y - CH / 2.0) / HALF},
            "scale": {"x": 1.0, "y": 1.0}, "scale_rel": {"x": 1.0, "y": 1.0},
            "bounds": {"x": float(bw), "y": float(bh)},
            "bounds_rel": {"x": bw / HALF, "y": bh / HALF},
            "scale_filter": "disable", "blend_method": "default", "blend_type": "normal",
            "show_transition": {"duration": 0}, "hide_transition": {"duration": 0}, "private_settings": {},
        }

    def delay_filter():
        return {"prev_ver": 520093699, "name": "Login cover delay", "uuid": U(), "id": "gpu_delay", "versioned_id": "gpu_delay",
                "settings": {"delay_ms": DELAY_MS}, "mixers": 0, "sync": 0, "flags": 0, "volume": 1.0, "balance": 0.5,
                "enabled": True, "muted": False, "push-to-mute": False, "push-to-mute-delay": 0, "push-to-talk": False,
                "push-to-talk-delay": 0, "hotkeys": {}, "deinterlace_mode": 0, "deinterlace_field_order": 0, "monitoring_type": 0,
                "private_settings": {}}

    def scene(nm, items):
        return source(nm, "scene", {"id_counter": len(items), "custom_size": False, "items": items},
                      extra={"mixers": 0, "private_settings": {}})

    css = "body { background-color: rgba(0, 0, 0, 0); margin: 0px auto; overflow: hidden; }"
    zoom = " html { zoom: %s; }" % (("%.5f" % K).rstrip("0").rstrip(".")) if K != 1 else ""

    def local_page(nm, fname, w, h, zoomed=False):
        return source(nm, "browser_source", {
            "is_local_file": True, "local_file": OVERLAY + "/" + fname, "width": int(w), "height": int(h),
            "fps_custom": False, "shutdown": False, "restart_when_active": False, "reroute_audio": False,
            "css": css + (zoom if zoomed else "")}, muted=True)

    # ---- sources
    game = source("Wow game capture", "game_capture", {
        "capture_mode": "window", "window": WINDOW, "priority": 2, "capture_cursor": True,
        "allow_transparency": False, "limit_framerate": False, "capture_overlays": False,
        "anti_cheat_hook": True, "hook_rate": 1})
    # canvas sized: masks.html places the boxes on the game picture itself (see the module note)
    masks = local_page("Privacy masks", "masks.html", CW, CH)
    panic = local_page("Privacy masks - PANIC", "masks-panic.html", CW, CH)
    panel = local_page("Wuber panel", "panel.html", 640 * K, 200 * K, zoomed=True)
    banner = local_page("Back soon banner", "brb-banner.html", 480 * K, 300 * K, zoomed=True)
    # the strip over the bottom of the picture: canvas size, only the strip is drawn; it is the last item of its scenes (on top)
    bar = local_page("Wuber bottom bar", "bottom-bar.html", CW, CH)
    night = source("Night background", "color_source_v3", {"color": NIGHT, "width": CW, "height": CH})
    night2 = source("Night cover", "color_source_v3", {"color": NIGHT, "width": CW, "height": CH})
    night3 = source("Night away", "color_source_v3", {"color": NIGHT, "width": CW, "height": CH})
    soon = source("Starting soon text", "text_gdiplus_v3", {
        "text": "Starting soon\nWoW Forever with Wuber", "align": "center", "valign": "center",
        "color": GOLD, "font": {"face": "Segoe UI", "size": int(72 * K), "style": "Bold", "flags": 1}, "extents": False})
    back = source("Back in a moment text", "text_gdiplus_v3", {
        "text": "Back in a moment", "align": "center", "valign": "center",
        "color": GOLD, "font": {"face": "Segoe UI", "size": int(110 * K), "style": "Bold", "flags": 1}, "extents": False})
    # Audio sources: they live INSIDE the Live scene (see the module note), they are not global devices.
    game_audio = source("Game audio", "wasapi_process_output_capture", {"window": WINDOW, "priority": 2},
                        extra={"sync": DELAY_MS * 1000000, "volume": GAME_VOLUME})
    # the music: the kit's own player page, its sound mixed by OBS as a source of its own (never Desktop Audio)
    music = source("Music", "browser_source", {
        "is_local_file": True, "local_file": OVERLAY + "/music.html", "width": 16, "height": 16, "fps_custom": False,
        "shutdown": False, "restart_when_active": False, "reroute_audio": True, "webpage_control_level": 2, "css": css},
        extra={"volume": MUSIC_VOLUME})
    # the away videos (Be right back and Auto away only): 1920 wide at most, OBS scales the page up. "shutdown" closes the page in every
    # scene that does not show it, so it costs nothing while you play.
    s = min(1.0, 1920.0 / CW)
    videos = source("Away videos", "browser_source", {
        "is_local_file": True, "local_file": OVERLAY + "/videos.html", "width": int(CW * s + 0.5), "height": int(CH * s + 0.5),
        "fps_custom": False, "shutdown": True, "restart_when_active": False, "reroute_audio": True, "webpage_control_level": 2, "css": css},
        extra={"volume": MUSIC_VOLUME})
    # the login cover's backup: a page that covers the whole picture unless the helper's watcher says, several times a second, that
    # it sees Wuber's marker (if the helper stops or hangs, this page covers the game by itself)
    cover_page = local_page("Login cover backup", "cover.html", CW, CH)
    mic = source("Mic/Aux", "wasapi_input_capture", {"device_id": mic})

    # ---- scenes (every position below is a 1920x1080 value times K)
    s_masks = scene("Wuber - Masks", [item(masks, 1, fit=True), item(panic, 2, fit=True, visible=False)])
    PW, PH = 640 * K, 200 * K
    MX, MY, MW, MH = 0.1 * CW, 0.1 * CH, 0.8 * CW, 0.8 * CH     # the big texts keep a 10% margin on every side
    # the game, held back by the login cover delay (the watcher looks at the game capture itself, which is not delayed)
    s_feed = scene("Wuber - Game feed", [item(game, 1, fit=True)])
    s_feed["filters"] = [delay_filter()]
    # the login cover: ON in the saved file, so with nothing running the game is hidden; only the watcher takes it off
    s_cover = scene("Wuber - Login cover", [item(night2, 1, fit=True), item(back, 2, MX, MY, MW, MH),
                                            item(panel, 3, (CW - PW) / 2, CH - 260 * K, PW, PH)])
    # the cover (and its backup page) sit above the masks and the panel: while it is up, viewers see one clean "Back in a moment" card
    s_live = scene("Wuber - Live", [item(s_feed, 1, fit=True), item(s_masks, 4, fit=True),
                                    item(panel, 5, CW - PW - 20 * K, CH - PH - 68 * K, PW, PH),
                                    item(cover_page, 2, fit=True), item(s_cover, 3, fit=True),
                                    item(game_audio, 6), item(mic, 7), item(music, 9, 0, 0, 16, 16), item(bar, 8, fit=True)])
    s_soon = scene("Wuber - Starting soon", [item(night, 1, fit=True), item(soon, 2, MX, MY, MW, MH),
                                             item(panel, 3, (CW - PW) / 2, CH - 260 * K, PW, PH), item(music, 5, 0, 0, 16, 16),
                                             item(bar, 4, fit=True)])
    s_priv = scene("Wuber - Privacy screen", [item(night2, 1, fit=True), item(back, 2, MX, MY, MW, MH),
                                              item(panel, 3, (CW - PW) / 2, CH - 260 * K, PW, PH), item(music, 4, 0, 0, 16, 16)])
    # AFK scene: no game source, no mic source, no game audio source in it at all.
    def away(nm):
        return scene(nm, [item(night3, 1, fit=True), item(videos, 6, fit=True),
                          item(banner, 2, (CW - 480 * K) / 2, 250 * K, 480 * K, 300 * K),
                          item(panel, 3, (CW - PW) / 2, CH - PH - 120 * K, PW, PH),
                          item(music, 5, 0, 0, 16, 16), item(bar, 4, fit=True)])

    s_brb = away("Wuber - Be right back")
    # The auto-protect macros switch to and from this one only, so they never undo your own AFK key.
    s_auto = away("Wuber - Auto away")

    sources = [s_live, s_soon, s_brb, s_auto, s_priv, s_masks, s_feed, s_cover, game, masks, panic, panel, banner, bar,
               night, night2, night3, soon, back, cover_page, game_audio, music, videos, mic]
    order = ["Wuber - Live", "Wuber - Starting soon", "Wuber - Be right back", "Wuber - Auto away", "Wuber - Privacy screen",
             "Wuber - Masks", "Wuber - Game feed", "Wuber - Login cover"]
    return {
        "current_scene": "Wuber - Starting soon", "current_program_scene": "Wuber - Starting soon",
        "scene_order": [{"name": n} for n in order],
        "name": name,
        "sources": sources,
        "groups": [], "quick_transitions": [], "transitions": [], "saved_projectors": [],
        "current_transition": "Fade", "transition_duration": 300, "preview_locked": False,
        "scaling_enabled": False, "scaling_level": 0, "scaling_off_x": 0.0, "scaling_off_y": 0.0,
        "virtual-camera": {"type2": 3}, "modules": {}, "resolution": {"x": CW, "y": CH}, "version": 2,
    }


def size(s):
    w, h = s.lower().split("x")
    return int(w), int(h)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--canvas")
    ap.add_argument("--name")
    ap.add_argument("--out")
    ap.add_argument("--overlay", help="folder that holds panel.html, masks.html and the other pages (forward slashes)")
    a = ap.parse_args()
    global OVERLAY
    if a.overlay:
        OVERLAY = a.overlay.replace("\\", "/").rstrip("/")
    if a.canvas:
        cw, ch = size(a.canvas)
        jobs = [(cw, ch, a.name or "Wuber stream", a.out or "Wuber-stream-custom.json")]
    else:
        jobs = [(1920, 1080, "Wuber stream", "Wuber-stream-1080p.json"),
                (3840, 2160, "Wuber stream 4K", "Wuber-stream-4k.json")]
    for cw, ch, name, fn in jobs:
        if a.overlay and not a.out:
            fn = fn.replace(".json", "-READY.json")
        out = fn if os.path.isabs(fn) else os.path.join(HERE, fn)
        with open(out, "w", encoding="utf-8") as f:
            json.dump(build(cw, ch, name), f, indent=4)
        print("wrote", out)


if __name__ == "__main__":
    main()
