# tools/art: pictures for the addon

## Flow clip to flipbook sheet (flipbook.py)

Python 3 with Pillow and numpy; ffmpeg and ffprobe on PATH.

    python tools/art/flipbook.py clip.mp4 --frames 32 --cell 256 --cols 8 --black-alpha --out sheet.tga --png preview.png

- It samples the WHOLE clip (or --start/--end seconds), evenly. It never cuts the loop short to hide the join.
- It mends the join by cross-fading: it takes N + K frames, and the first K output frames are mixes of the early frame
  and the late one. --blend K sets K (default about N/8; 0 = none).
- --black-alpha is for clips on black: alpha comes from brightness and the colour is un-multiplied (use blend "ADD" in the game).
- --square crop (default, centre crop) or fit (black bars). A folder of numbered png frames works too (--fps-in, default 24).
- Too short a clip, or too many frames for one 2048 x 2048 sheet, is refused in plain words. --split writes several sheets.
- `python tools/art/flipbook.py --plans` prints the 32 versus 64 frame comparison (no clip needed).

### What the numbers mean

- sheet: width x height, a power of two, at most 2048 x 2048. File: 32-bit TGA, as tools/make_media.py writes.
- memory in the game: width x height x 4 bytes, held while the texture is loaded.
- seconds per loop: frames / fps. The addon steps flipbooks 20 times a second (FX/Effects.lua), at most 12 moving at once.
- seam: the change from the last frame to the first, against the average change between neighbours. Ratio 1 means the
  join looks like any other step. The tool prints it before and after mending, and suggests a longer --blend when it is
  still high. The gap between the two ends is shared over K + 1 steps, so a clip that grows all the way through needs a
  long cross-fade, and the faded frames look double-exposed. A clip made to loop (same picture at both ends) is better than any mend.
- report: written beside the sheet as .json.

### Where a sheet goes

The tool writes nothing into the addon. A sheet would be copied to Wuber/Media/fx/ and the printed line pasted into
the SHEETS table in Wuber/FX/Effects.lua, with a BOOKS entry using the same count. A new media file needs a full game restart.

## Still picture portal (still.py)

The ride screen's portal is a still picture that turns, not a flipbook. That is made by tools/art/still.py
(written by another group).

## Checks before art goes in (clipcheck.py, contact.py, budget.py)

    python tools/art/contact.py clip.mp4 contact.png                 # 16 tiles, one each half second: find --start, --end, the still time
    python tools/art/clipcheck.py sheet.tga --kind oneshot --book arrival
    python tools/art/clipcheck.py sheet.tga --kind loop --frames 16 --cell 64 --cols 8
    python tools/art/clipcheck.py Wuber/Media/portal_still.tga --kind still --corners --preview-dir scratch
    python tools/art/budget.py                                         # zip of Wuber/ at HEAD; fails over 16 MB

- clipcheck.py, every file: uncompressed 32-bit TGA, 8 alpha bits, power-of-two sides (at most 2048), size = w x h x 4 + 18.
- --book reads the BOOKS entry and its SHEETS entry from Wuber/FX/Effects.lua with Lua 5.1 (lua5.1 on PATH or WUBER_LUA):
  the sheet size must match the file, and --frames, --cell, --cols (when given) must match the book.
- oneshot: the last frame's mean alpha is under 4. loop: the seam ratio is under 1.5, read from flipbook.py's .json beside the
  sheet (or --report), else worked out from the sheet. still: 16 and 40 px previews; for a file inside Wuber/ they go to the
  temp folder (or --preview-dir), never into the addon. --corners: the d4 portal rule (corners alpha 0, middle over 200).
- Exit 0 all pass, 1 a check failed, 2 bad use. budget.py: 1 MB = 1,048,576 bytes; commit first, it measures a commit.

## Tests

    python -m unittest tools.art.test_flipbook tools.art.test_clipcheck tools.art.test_contact tools.art.test_budget

test_flipbook makes its own small test clip with ffmpeg; test_contact skips when ffmpeg is missing, test_budget without git,
and the Effects.lua parts of test_clipcheck without Lua 5.1. The Lua suite (tests/run.lua) does not run python tests, so run these by hand.
