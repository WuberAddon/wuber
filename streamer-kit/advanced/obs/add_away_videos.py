"""Adds the kit's away videos to an OBS scene collection you already use: one Browser source, "Away videos", in Wuber - Be right back and
Wuber - Auto away, right under the Back soon banner. Nothing else in the file changes.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)

  python add_away_videos.py "<scene collection .json>" --dry      says what it would do and writes nothing
  python add_away_videos.py "<scene collection .json>"            does it (a dated backup is written first)
  python add_away_videos.py "<scene collection .json>" --remove   takes exactly that source out again

  --overlay FOLDER   the kit's overlay folder (default: the one the Back soon banner in the file uses)
  --backups FOLDER   where the backup goes (default: the file's own folder)

OBS keeps its collections in %APPDATA%/obs-studio/basic/scenes and writes them again when it closes, so this refuses to work while OBS runs.
Exit 0: done, or nothing to do. 1: refused (the reason is printed). 2: bad usage."""
import argparse
import copy
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

NAME = "Away videos"
SCENES = ("Wuber - Be right back", "Wuber - Auto away")
BANNER, BAR = "Back soon banner", "Wuber bottom bar"
CSS = "body { background-color: rgba(0, 0, 0, 0); margin: 0px auto; overflow: hidden; }"
VOLUME = 0.355          # as the music in build_collection.py; a collection with a Music source gives its own


class Refused(Exception):
    pass


def obs_runs():
    r = subprocess.run(["tasklist", "/FI", "IMAGENAME eq obs64.exe", "/NH"], capture_output=True, text=True)
    if r.returncode != 0:
        raise Refused("cannot tell whether OBS is running (tasklist failed)")
    return "obs64.exe" in r.stdout.lower()


def by_name(col, name):
    found = [s for s in col.get("sources", []) if s.get("name") == name]
    if len(found) > 1:
        raise Refused("there are %d sources called %s" % (len(found), name))
    return found[0] if found else None


def remove(col):
    """The collection without the Away videos source and its scene items, and what was taken out."""
    new, said = copy.deepcopy(col), []
    for s in new.get("sources", []):
        if s.get("id") == "scene":
            items = s["settings"].get("items", [])
            keep = [i for i in items if i.get("name") != NAME]
            if len(keep) != len(items):
                s["settings"]["items"] = keep
                said.append("%s: the item %s is taken out" % (s["name"], NAME))
    if by_name(new, NAME):
        new["sources"] = [s for s in new["sources"] if s.get("name") != NAME]
        said.append("the source %s is taken out" % NAME)
    return new, said


def add(col, overlay=None):
    """The collection with the Away videos source in the two away scenes, and what was added. Nothing to add: no words."""
    new, said = copy.deepcopy(col), []
    banner, music = by_name(new, BANNER), by_name(new, "Music")
    if not banner:
        raise Refused("no source called %s: this is not a Wuber scene collection" % BANNER)
    src = by_name(new, NAME)
    if src and src.get("id") != "browser_source":
        raise Refused("there is already something else called %s" % NAME)
    if not src:
        overlay = (overlay or os.path.dirname(banner["settings"].get("local_file", ""))).replace("\\", "/").rstrip("/")
        if not os.path.isfile(overlay + "/videos.html"):
            raise Refused("no videos.html in the overlay folder %s" % (overlay or "(none)"))
    for name in SCENES:
        scene = by_name(new, name)
        if not scene or scene.get("id") != "scene":
            raise Refused("no scene called %s" % name)
        st = scene["settings"]
        items = st["items"]
        names = [i.get("name") for i in items]
        if NAME in names:
            continue
        if names.count(BANNER) != 1 or names.count(BAR) != 1 or names.index(BAR) < names.index(BANNER):
            raise Refused("%s: the banner and the bottom bar are not where the kit puts them" % name)
        full = items[names.index(BAR)]                     # the bottom bar fills the whole canvas: the same place and size
        if full.get("bounds_type") != 2 or (full["pos"]["x"], full["pos"]["y"]) != (0, 0):
            raise Refused("%s: the bottom bar does not fill the picture, so the size is not known" % name)
        if not src:
            cw, ch = full["bounds"]["x"], full["bounds"]["y"]
            k = min(1.0, 1920.0 / cw)
            src = copy.deepcopy(banner)                    # a Browser source as this OBS version writes it
            src.update({"name": NAME, "uuid": str(uuid.uuid4()), "volume": music["volume"] if music else VOLUME, "muted": False,
                        "monitoring_type": 0, "filters": [], "settings": {
                            "is_local_file": True, "local_file": overlay + "/videos.html",
                            "width": int(cw * k + 0.5), "height": int(ch * k + 0.5), "fps_custom": False, "shutdown": True,
                            "restart_when_active": False, "reroute_audio": True, "webpage_control_level": 2, "css": CSS}})
            src["hotkeys"] = {key: [] for key in src.get("hotkeys", {})}
            if "filters" not in banner:
                del src["filters"]
            new["sources"].append(src)
            said.append("new Browser source %s: %s, %d x %d, volume %.3f" % (
                NAME, src["settings"]["local_file"], src["settings"]["width"], src["settings"]["height"], src["volume"]))
        it = copy.deepcopy(full)
        st["id_counter"] = max([st.get("id_counter", 0)] + [i["id"] for i in items]) + 1
        it.update({"name": NAME, "source_uuid": src["uuid"], "id": st["id_counter"], "visible": True, "locked": False})
        items.insert(names.index(BANNER), it)              # OBS draws the list from the bottom up: right under the banner
        said.append("%s: %s goes in under %s" % (name, NAME, BANNER))
    return new, said


def write(path, col, backups):
    stamp = time.strftime("%Y%m%d-%H%M%S")
    stem = os.path.join(backups, "%s.before-away-videos-%s" % (os.path.basename(path), stamp))
    kept, n = stem, 1
    while os.path.exists(kept):
        n += 1
        kept = "%s-%d" % (stem, n)
    os.makedirs(backups, exist_ok=True)
    shutil.copy2(path, kept)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(path)), suffix=".tmp")
    with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(col, fh, indent=4, ensure_ascii=False)
    os.replace(tmp, path)                                  # in one step: never half a file
    return kept


def main(argv=None):
    ap = argparse.ArgumentParser(description="Adds the away videos to a Wuber scene collection (OBS closed).")
    ap.add_argument("collection")
    ap.add_argument("--dry", action="store_true", help="only say what would change")
    ap.add_argument("--remove", action="store_true", help="take the Away videos source out again")
    ap.add_argument("--overlay", help="the kit's overlay folder")
    ap.add_argument("--backups", help="folder for the backup")
    a = ap.parse_args(argv)
    try:
        if obs_runs():
            raise Refused("OBS is running. Close OBS first: it would write its own copy over this one.")
        try:
            with open(a.collection, encoding="utf-8") as fh:
                col = json.load(fh)
        except (OSError, ValueError) as e:
            raise Refused("cannot read the scene collection: %s" % e)
        new, said = remove(col) if a.remove else add(col, a.overlay)
        for line in said:
            print(("would do: " if a.dry else "") + line)
        if not said:
            print("Nothing to do: %s is %s." % (NAME, "not in this collection" if a.remove else "already in both scenes"))
        elif a.dry:
            print("Nothing written (--dry).")
        else:
            kept = write(a.collection, new, a.backups or os.path.dirname(os.path.abspath(a.collection)))
            print("Written: %s\nBackup:  %s" % (a.collection, kept))
    except Refused as e:
        print("Refused: %s Nothing was changed." % (str(e).rstrip(".") + "."))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
