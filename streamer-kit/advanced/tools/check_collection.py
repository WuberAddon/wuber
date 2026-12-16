#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Wuber Streamer Kit. Copyright (c) 2026 Anita Lift. See NOTICE.md.
"""check_collection.py: checks an OBS scene collection (.json) against the kit's "no browser, no Display Capture" rule.

    python tools/check_collection.py path/to/collection.json [more.json ...] [--overlay FOLDER]

Exit 0: the collection follows the rules. Exit 1: at least one problem (each one is printed). Exit 2: bad usage.
It only reads the file. To check a collection you already use: in OBS choose Scene Collection, Export, save the file, then run this on it.

The rules:
  * no Display Capture, Window Capture or Monitor Capture anywhere (they record everything on screen, toasts and browsers included);
  * no Desktop Audio (neither an Audio Output Capture source nor OBS's global Desktop Audio device): it carries every Windows sound;
  * no microphone set in Settings, Audio (OBS's global Mic/Auxiliary Audio): it would be on air in every scene, also Be right back;
  * Game Capture only in "Capture specific window" mode, and only of the WoW window;
  * a Browser Source only as a LOCAL .html file (OBS's own built-in page engine, not your web browser), never a web address;
    with --overlay FOLDER the file must be inside that folder;
  * no chat box: no page or text source that shows viewer chat (viewer chat stays on your own screen, never on the stream);
  * no web address in a media or VLC source; no setting anywhere that names a web browser (Chrome, Edge, Firefox, Opera, Brave and others).
"""
import json
import os
import re
import sys

BROWSER_WORDS = re.compile(r"chrome|msedge|edge\.exe|firefox|opera|brave|vivaldi|chromium|iexplore|waterfox|librewolf|safari", re.I)
FORBIDDEN_IDS = {"window_capture", "monitor_capture", "display_capture", "screen_capture", "xshm_input",
                 "pipewire-screen-capture-source", "pipewire-window-capture-source"}
# viewer chat stays off the stream: no page or text-from-file source that is a chat box or a chat feed
CHAT_WORDS = re.compile(r"chat|social[ _-]?stream|socialstream|\bssn\b", re.I)
DESKTOP_AUDIO_IDS = {"wasapi_output_capture", "pulse_output_capture", "coreaudio_output_capture"}
DESKTOP_AUDIO = "Desktop Audio is not allowed (it puts every Windows sound on the stream; set it to Disabled in Settings, Audio)"
GLOBAL_MIC = ("a microphone set in Settings, Audio is on air in every scene (set Mic/Auxiliary Audio to Disabled there; "
              "the kit's Mic/Aux lives inside Wuber - Live)")
GAME_EXES = ("wow.exe", "wowclassic.exe", "wow-64.exe", "wowb.exe")


def _strings(o):
    if isinstance(o, str):
        yield o
    elif isinstance(o, dict):
        for k, v in o.items():
            yield from _strings(k)
            yield from _strings(v)
    elif isinstance(o, list):
        for v in o:
            yield from _strings(v)


def check_collection(col, overlay=None, game_exes=GAME_EXES):
    """Problems found in an OBS scene collection (a loaded JSON dict). An empty list means it follows the rules."""
    problems = []
    ov = os.path.normcase(os.path.normpath(overlay)) if overlay else None
    for key in col:
        if str(key).startswith("DesktopAudioDevice"):
            problems.append("%s: %s" % (key, DESKTOP_AUDIO))
        if str(key).startswith("AuxAudioDevice"):
            problems.append("%s: %s" % (key, GLOBAL_MIC))
    for s in col.get("sources", []):
        sid, nm, st = s.get("id", ""), s.get("name", "?"), s.get("settings", {}) or {}
        shown = [nm]
        if sid == "browser_source":
            shown += [st.get("local_file", ""), st.get("url", "")]
        elif sid.startswith("text_") and (st.get("read_from_file") or st.get("from_file")):
            shown += [st.get("file", ""), st.get("text_file", "")]
        if (sid == "browser_source" or sid.startswith("text_")) and any(CHAT_WORDS.search(str(t or "")) for t in shown):
            problems.append("%s: a chat box is not allowed (viewer chat stays off the stream, on your own screen only)" % nm)
        if sid in DESKTOP_AUDIO_IDS:
            problems.append("%s: %s" % (nm, DESKTOP_AUDIO))
        if sid in FORBIDDEN_IDS:
            problems.append("%s: %s is not allowed (no Display, Window or Monitor Capture, ever)" % (nm, sid))
        if sid == "browser_source":
            lf = st.get("local_file", "") or ""
            if st.get("url"):
                problems.append("%s: browser source with a web address (only local files of the kit are allowed)" % nm)
            if not st.get("is_local_file") or not lf.lower().endswith(".html"):
                problems.append("%s: browser source must be a local .html file (tick 'Local file')" % nm)
            elif ov and not os.path.normcase(os.path.normpath(lf)).startswith(ov):
                problems.append("%s: browser source must be a local file inside %s" % (nm, overlay))
        elif sid == "game_capture":
            w = st.get("window") or ""
            if st.get("capture_mode") != "window":
                problems.append("%s: game capture must be 'Capture specific window' (not any fullscreen application)" % nm)
            if w and w.split(":")[-1].lower() not in game_exes:
                problems.append("%s: game capture window %r is not the WoW window" % (nm, w))
        elif sid == "vlc_source":
            for p in st.get("playlist", []):
                if "://" in p.get("value", ""):
                    problems.append("%s: playlist entry is a web address (use your own files)" % nm)
        elif sid in ("ffmpeg_source", "media_source"):
            if st.get("input") or st.get("is_local_file") is False:
                problems.append("%s: media source from a web address" % nm)
        if sid != "browser_source":
            for t in _strings(st):
                if BROWSER_WORDS.search(t):
                    problems.append("%s: a setting mentions a web browser (%r)" % (nm, t[:40]))
                    break
    return problems


def main(argv):
    args = argv[1:]
    overlay = None
    if "--overlay" in args:
        i = args.index("--overlay")
        if i + 1 >= len(args):
            print("--overlay needs a folder")
            return 2
        overlay = args[i + 1]
        del args[i:i + 2]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
        return 2
    bad = 0
    for path in args:
        try:
            with open(path, encoding="utf-8") as f:
                col = json.load(f)
        except (OSError, ValueError) as e:
            print("%s: cannot read it (%s)" % (path, e))
            return 2
        problems = check_collection(col, overlay)
        if problems:
            bad += 1
            print("%s: %d problem(s)" % (path, len(problems)))
            for p in problems:
                print("  - " + p)
        else:
            print("%s: OK (no Display Capture, no Window Capture, no web browser, no chat box, no Desktop Audio, only local pages)" % path)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
