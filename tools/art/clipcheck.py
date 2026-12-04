#!/usr/bin/env python3
"""Wuber: checks one art file before it goes into the addon (the per-file checks of the convert plan).

    python tools/art/clipcheck.py <file.tga> --kind still|loop|oneshot [--frames N --cell C --cols K] [--book name]
    python tools/art/clipcheck.py Wuber/Media/fx/arrival.tga --kind oneshot --book arrival
    python tools/art/clipcheck.py Wuber/Media/portal_still.tga --kind still --corners --preview-dir scratch

Every file:  uncompressed true-colour TGA, 32 bits, 8 alpha bits, power-of-two sides, file size = w * h * 4 + 18.
--book name: the BOOKS entry and its SHEETS entry are read from Wuber/FX/Effects.lua with a tiny Lua 5.1 call
             (lua5.1, or $WUBER_LUA). The sheet size must equal the file's; the frame count, cell and columns
             must equal any --frames, --cell, --cols given; the book's frames must fit the grid.
oneshot:     the last frame ends near black (mean alpha under 4).
loop:        seam ratio (last frame to first, against an ordinary step) under 1.5. Read from flipbook.py's .json
             beside the sheet (or --report); with no report it is worked out from the sheet's frames.
still:       a 16 x 16 and a 40 x 40 preview png (over dark grey), to look at the way the game shows it small.
             Written beside the file, except for a file inside a Wuber/ folder: then into the system temp
             folder (never into the addon), or --preview-dir.
--corners:   the four corner pixels are fully clear and the middle is opaque (alpha over 200), the rule of
             tests/d4/d4_a_portal_test.lua for portal_still.

Prints one PASS or FAIL line per check. Exit 0 when all pass, 1 when any fails, 2 for bad use or an unreadable file.
Needs Python 3, Pillow and numpy. Tool only: it writes nothing into Wuber/.
"""
import argparse
import json
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
EFFECTS = os.path.join(ROOT, "Wuber", "FX", "Effects.lua")

ONESHOT_ALPHA = 4.0  # mean alpha of the last frame of a one-shot must be under this
SEAM_MAX = 1.5       # a loop's seam ratio must be under this
PREVIEWS = (16, 40)


class CheckError(Exception):
    pass


# ----- the Effects.lua tables, read with Lua ---------------------------------------------------------

# Runs the part of Effects.lua from "local SHEETS = {" up to "function FX.SheetInfo" (the art tables and the loops
# that add the badge and title books) in a bare environment, and prints every SHEETS and BOOKS entry as
# kind<TAB>name<TAB>key=value...
LUA_TABLES = r"""
local path = arg[1]
local f = io.open(path, "rb")
if not f then io.stderr:write("cannot open " .. tostring(path) .. "\n") os.exit(3) end
local src = f:read("*a")
f:close()
local s = src:find("\nlocal SHEETS = {", 1, true)
local e = src:find("\nfunction FX.SheetInfo", 1, true)
if not s or not e or e < s then
	io.stderr:write("Effects.lua: 'local SHEETS = {' followed by 'function FX.SheetInfo' not found\n") os.exit(3)
end
local fn, err = loadstring(src:sub(s + 1, e) .. "\nreturn SHEETS, BOOKS\n", "=Effects.lua tables")
if not fn then io.stderr:write(tostring(err) .. "\n") os.exit(3) end
local stub = setmetatable({}, { __index = function() return function() end end })
setfenv(fn, setmetatable({ W = stub, FX = {} }, { __index = _G }))
local ok, SHEETS, BOOKS = pcall(fn)
if not ok then io.stderr:write(tostring(SHEETS) .. "\n") os.exit(3) end
local function dump(kind, t)
	local names = {}
	for k in pairs(t) do names[#names + 1] = k end
	table.sort(names)
	for _, n in ipairs(names) do
		local keys, parts = {}, { kind, n }
		for k in pairs(t[n]) do keys[#keys + 1] = k end
		table.sort(keys)
		for _, k in ipairs(keys) do
			local v = t[n][k]
			if type(v) == "number" or type(v) == "string" or type(v) == "boolean" then parts[#parts + 1] = k .. "=" .. tostring(v) end
		end
		io.write(table.concat(parts, "\t"), "\n")
	end
end
dump("sheet", SHEETS)
dump("book", BOOKS)
"""


def find_lua():
    for name in (os.environ.get("WUBER_LUA"), "lua5.1", "lua"):
        if name and shutil.which(name):
            return shutil.which(name)
    return None


def _value(v):
    if v == "true":
        return True
    if v == "false":
        return False
    try:
        return int(v)
    except ValueError:
        try:
            return float(v)
        except ValueError:
            return v


def read_tables(effects=EFFECTS, lua=None):
    """{"sheets": {name: {...}}, "books": {name: {...}}} from Effects.lua, through Lua 5.1."""
    lua = lua or find_lua()
    if not lua:
        raise CheckError("no Lua 5.1 found (lua5.1 on PATH, or set WUBER_LUA): it is needed for --book")
    out = subprocess.run([lua, "-", effects], input=LUA_TABLES, capture_output=True, text=True)
    if out.returncode != 0:
        raise CheckError("could not read the tables of %s: %s" % (effects, (out.stderr or out.stdout).strip()))
    res = {"sheets": {}, "books": {}}
    for line in out.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        entry = {}
        for p in parts[2:]:
            k, _, v = p.partition("=")
            entry[k] = _value(v)
        res["sheets" if parts[0] == "sheet" else "books"][parts[1]] = entry
    if not res["sheets"] or not res["books"]:
        raise CheckError("no SHEETS or BOOKS entries read from " + effects)
    return res


# ----- the TGA -----------------------------------------------------------------------------------------

def read_tga(path):
    """(header dict, RGBA array top row first or None when the pixels cannot be read as 32-bit uncompressed)."""
    try:
        with open(path, "rb") as f:
            data = f.read()
    except OSError as e:
        raise CheckError("cannot read %s: %s" % (path, e))
    if len(data) < 18:
        raise CheckError("%s is too short to be a TGA (%d bytes)" % (path, len(data)))
    idlen, cmap, itype = data[0], data[1], data[2]
    w, h = struct.unpack("<HH", data[12:16])
    bpp, desc = data[16], data[17]
    hdr = {"id_length": idlen, "colour_map": cmap, "image_type": itype, "width": w, "height": h,
           "bits": bpp, "alpha_bits": desc & 0x0F, "top_down": bool(desc & 0x20), "bytes": len(data)}
    px = None
    start = 18 + idlen
    if itype == 2 and cmap == 0 and bpp == 32 and len(data) >= start + w * h * 4 and w and h:
        px = np.frombuffer(data[start:start + w * h * 4], dtype=np.uint8).reshape(h, w, 4)
        if not hdr["top_down"]:
            px = px[::-1]
        px = px[..., [2, 1, 0, 3]]  # BGRA to RGBA
    return hdr, px


def is_pow2(n):
    return n > 0 and (n & (n - 1)) == 0


# ----- the checks --------------------------------------------------------------------------------------

class Report:
    def __init__(self):
        self.lines = []
        self.failed = 0

    def check(self, name, good, detail):
        self.lines.append(("PASS" if good else "FAIL") + " " + name + ": " + detail)
        if not good:
            self.failed += 1
        return good

    def note(self, text):
        self.lines.append("NOTE " + text)


def file_checks(rep, hdr):
    rep.check("format", hdr["image_type"] == 2 and hdr["colour_map"] == 0,
              "image type %d, colour map %d (want 2 and 0: uncompressed true colour)" % (hdr["image_type"], hdr["colour_map"]))
    rep.check("bits", hdr["bits"] == 32, "%d bits a pixel (want 32)" % hdr["bits"])
    rep.check("alpha", hdr["alpha_bits"] == 8, "%d alpha bits (want 8)" % hdr["alpha_bits"])
    w, h = hdr["width"], hdr["height"]
    rep.check("sides", is_pow2(w) and is_pow2(h) and w <= 2048 and h <= 2048,
              "%d x %d (want powers of two, at most 2048)" % (w, h))
    want = w * h * 4 + 18
    rep.check("size", hdr["bytes"] == want, "%d bytes (want %d = %d x %d x 4 + 18)" % (hdr["bytes"], want, w, h))


def grid_from_args(args, hdr, tables, rep):
    """The frame grid to check against: {first, count, cell, cols, y0} or None."""
    grid = None
    if args.book:
        book = tables["books"].get(args.book)
        if not book:
            raise CheckError("no BOOKS entry named %r in Effects.lua" % args.book)
        sheet = tables["sheets"].get(book.get("sheet"))
        if not sheet:
            raise CheckError("BOOKS.%s names sheet %r, which SHEETS does not have" % (args.book, book.get("sheet")))
        grid = {"first": int(book.get("first", 0)), "count": int(book["count"]), "cell": int(sheet["cell"]),
                "cols": int(sheet["cols"]), "y0": int(sheet.get("y0", 0))}
        rep.check("sheet size", (sheet["w"], sheet["h"]) == (hdr["width"], hdr["height"]),
                  "SHEETS.%s says %d x %d, the file is %d x %d" % (book["sheet"], sheet["w"], sheet["h"], hdr["width"], hdr["height"]))
        for key, given in (("count", args.frames), ("cell", args.cell), ("cols", args.cols)):
            if given is not None:
                rep.check("book " + key, given == grid[key], "given %d, Effects.lua has %d (BOOKS.%s / SHEETS.%s)"
                          % (given, grid[key], args.book, book["sheet"]))
    elif args.frames is not None and args.cell is not None and args.cols is not None:
        grid = {"first": 0, "count": args.frames, "cell": args.cell, "cols": args.cols, "y0": 0}
    if grid:
        rows_fit = (hdr["height"] - grid["y0"]) // grid["cell"] if grid["cell"] > 0 else 0
        cap = (grid["cols"] * rows_fit) if grid["cols"] * grid["cell"] <= hdr["width"] else 0
        last = grid["first"] + grid["count"]
        rep.check("grid", grid["count"] > 0 and last <= cap,
                  "frames %d to %d of a %d-column grid of %d px cells (from y %d) that holds %d"
                  % (grid["first"], last - 1, grid["cols"], grid["cell"], grid["y0"], cap))
    return grid


def frame(px, grid, i):
    r, c = divmod(grid["first"] + i, grid["cols"])
    cell, y0 = grid["cell"], grid["y0"]
    return px[y0 + r * cell:y0 + (r + 1) * cell, c * cell:(c + 1) * cell]


def seam_from_frames(frames):
    """Same measure as flipbook.py's seam_score, on colour times alpha (what the game draws)."""
    f = [fr[..., :3].astype(np.float64) * (fr[..., 3:4].astype(np.float64) / 255.0) for fr in frames]
    steps = [float(np.mean(np.abs(f[i + 1] - f[i]))) for i in range(len(f) - 1)]
    mean_step = sum(steps) / len(steps) if steps else 0.0
    seam = float(np.mean(np.abs(f[-1] - f[0])))
    return seam / mean_step if mean_step > 0 else 0.0


def preview_dir_for(path, given):
    if given:
        return given
    parts = os.path.normpath(os.path.abspath(path)).split(os.sep)
    if "Wuber" in parts[:-1]:
        return tempfile.gettempdir()
    return os.path.dirname(os.path.abspath(path))


def run(args):
    rep = Report()
    hdr, px = read_tga(args.file)
    file_checks(rep, hdr)
    if px is None:
        rep.note("the pixels were not read (not an uncompressed 32-bit TGA), so the picture checks were skipped")
        return rep
    tables = read_tables(args.effects) if args.book else None
    if args.book and args.kind == "still":
        raise CheckError("--book is for sheets (loop or oneshot), not for a still")
    grid = grid_from_args(args, hdr, tables, rep)
    if args.kind in ("loop", "oneshot") and grid is None:
        raise CheckError("a %s needs --book, or all of --frames, --cell and --cols" % args.kind)
    grid_ok = not any(l.startswith("FAIL grid") for l in rep.lines)

    if args.kind == "oneshot" and grid_ok:
        last = frame(px, grid, grid["count"] - 1)
        mean_a = float(np.mean(last[..., 3]))
        rep.check("ends dark", mean_a < ONESHOT_ALPHA, "last frame mean alpha %.2f (want under %g)" % (mean_a, ONESHOT_ALPHA))
    if args.kind == "loop" and grid_ok:
        report = args.report or os.path.splitext(args.file)[0] + ".json"
        if os.path.isfile(report):
            with open(report) as f:
                data = json.load(f)
            try:
                ratio = float(data["seam_after"]["ratio"])
            except (KeyError, TypeError, ValueError):
                raise CheckError("%s has no seam_after.ratio (is it a flipbook.py report?)" % report)
            src = "from " + os.path.basename(report)
        else:
            ratio = seam_from_frames([frame(px, grid, i) for i in range(grid["count"])])
            src = "worked out from the sheet (no flipbook.py report beside it)"
        rep.check("seam", ratio < SEAM_MAX, "ratio %.2f %s (want under %g)" % (ratio, src, SEAM_MAX))
    if args.kind == "still":
        out_dir = preview_dir_for(args.file, args.preview_dir)
        os.makedirs(out_dir, exist_ok=True)
        stem = os.path.splitext(os.path.basename(args.file))[0]
        img = Image.fromarray(np.ascontiguousarray(px), "RGBA")
        made = []
        for s in PREVIEWS:
            small = img.resize((s, s), Image.LANCZOS)
            bg = Image.new("RGBA", (s, s), (40, 40, 40, 255))
            bg.alpha_composite(small)
            p = os.path.join(out_dir, "%s_%d.png" % (stem, s))
            bg.convert("RGB").save(p)
            made.append(p)
        rep.note("previews to look at: " + ", ".join(made))
    if args.corners:
        w, h = hdr["width"], hdr["height"]
        corners = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
        bad = ["%d,%d=%d" % (x, y, px[y, x, 3]) for x, y in corners if px[y, x, 3] != 0]
        rep.check("corners", not bad, "all four corners alpha 0" if not bad else "not clear: " + ", ".join(bad))
        mid = int(px[h // 2, w // 2, 3])
        rep.check("middle", mid > 200, "alpha %d at the middle (want over 200)" % mid)
    return rep


def main(argv=None):
    ap = argparse.ArgumentParser(description="Per-file checks for an addon texture (still, loop or one-shot sheet).")
    ap.add_argument("file", help="the .tga")
    ap.add_argument("--kind", choices=("still", "loop", "oneshot"), required=True)
    ap.add_argument("--frames", type=int, default=None)
    ap.add_argument("--cell", type=int, default=None)
    ap.add_argument("--cols", type=int, default=None)
    ap.add_argument("--book", default=None, help="a BOOKS name in Wuber/FX/Effects.lua to check the grid against")
    ap.add_argument("--effects", default=EFFECTS, help="the Effects.lua to read (default the repository's)")
    ap.add_argument("--report", default=None, help="flipbook.py's .json for a loop (default the .json beside the file)")
    ap.add_argument("--corners", action="store_true", help="corners clear, middle opaque (portal_still)")
    ap.add_argument("--preview-dir", default=None, help="where a still's 16 and 40 px previews go")
    args = ap.parse_args(argv)
    try:
        rep = run(args)
    except CheckError as e:
        print("clipcheck: " + str(e), file=sys.stderr)
        return 2
    print("\n".join(rep.lines))
    print("clipcheck: %s %s (%s)" % (os.path.basename(args.file), "PASS" if rep.failed == 0 else "FAIL", args.kind)
          + ("" if rep.failed == 0 else ", %d check(s) failed" % rep.failed))
    return 0 if rep.failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
