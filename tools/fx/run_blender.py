"""Starts Blender for one arcane generator: hidden, at below-normal priority, few CPU threads
(2 while the game runs), Cycles on the GPU (the generator picks it).

    python tools/fx/run_blender.py SCRIPT OUTDIR [frames] [res] [samples] [only]
    ARCANE_FRAMES=0,12 python tools/fx/run_blender.py ...   (just those frames: a quick look)

Blender is found from WUBER_BLENDER, then PATH, then the usual Windows install folder.
"""
import glob
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def find_blender():
    env = os.environ.get("WUBER_BLENDER")
    if env and os.path.exists(env):
        return env
    exe = shutil.which("blender")
    if exe:
        return exe
    cands = sorted(glob.glob(os.path.join(os.environ.get("ProgramFiles", "C:\\Program Files"), "Blender Foundation", "Blender*", "blender.exe")))
    return cands[-1] if cands else None


def game_running():
    if os.name != "nt":
        return False
    try:
        out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq Wow.exe", "/NH"], capture_output=True, text=True,
                             creationflags=0x08000000).stdout
        return "wow.exe" in out.lower()
    except OSError:
        return False


def run(script, outdir, *args, log=None):
    exe = find_blender()
    if not exe:
        raise SystemExit("Blender not found: set WUBER_BLENDER")
    threads = "2" if game_running() else "4"
    cmd = [exe, "-b", "--factory-startup", "--python-exit-code", "1", "-noaudio", "-t", threads, "--python", os.path.join(HERE, script), "--", outdir]
    cmd += [str(a) for a in args]
    flags = 0
    if os.name == "nt":
        flags = 0x00004000 | 0x08000000  # BELOW_NORMAL_PRIORITY_CLASS | CREATE_NO_WINDOW
    os.makedirs(outdir, exist_ok=True)
    logf = open(log or os.path.join(outdir, "blender.log"), "a", encoding="utf-8")
    try:
        r = subprocess.run(cmd, stdout=logf, stderr=subprocess.STDOUT, creationflags=flags)
    finally:
        logf.close()
    return r.returncode


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    sys.exit(run(sys.argv[1], sys.argv[2], *sys.argv[3:]))
