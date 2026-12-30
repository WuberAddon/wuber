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

### Clips on green (--green-key, --crop)

- --green-key is for clips on #00FF00: alpha from the colour distance to pure green (soft over a small band), green
  spill pulled down to max(r, b) on the edges, dark parts stay solid. Use blend "BLEND" in the game. Not with --black-alpha.
  With --square fit the bars are green, so they key clear.
- --crop x:y:w:h cuts that box out of every source frame first, before the square crop or fit (one badge out of a
  clip of six, say; badge_split.py stills prints the box for each badge).

## Green stills (greenkey.py)

    python tools/art/greenkey.py in.png 64 out.tga

The same key as --green-key, for one picture. Not square: padded with green to a square first (nothing is cut off).

## The six badges (badge_split.py)

    python tools/art/badge_split.py stills badges.png outdir        # badge_bolt.tga ... badge_skull.tga, 64 px
    python tools/art/badge_split.py sheet bolt.tga star.tga flame.tga moon.tga crystal.tga skull.tga --out badges.tga

- stills finds the six badges left to right on green (in the order bolt, star, flame, moon, crystal, skull), squares
  each with a margin, keys it and resizes it. It prints each box and the --crop to use for that badge's clip frames.
- sheet takes six 10-frame flipbook sheets (flipbook.py --frames 10 --cell 64 --green-key) and puts them at frames
  0, 10, 20, 30, 40, 50 of a 512 x 512 sheet of 64 px cells, 8 columns: BADGE_FIRST in Wuber/FX/Effects.lua.

## The coin (coin_paste.py)

    python tools/art/flipbook.py coin.mp4 --green-key --frames 8 --cell 64 --cols 8 --out coin.tga
    python tools/art/coin_paste.py coin.tga parts.tga --out new_parts.tga

Writes the 512 x 64 strip into rows 192-255 of parts.tga (SHEETS.coins y0 = 192). The header and rows 0-191 stay
byte-equal. Without --out it changes parts.tga in place.

## Still picture portal (still.py)

The ride screen's portal is a still picture that turns, not a flipbook. That is made by tools/art/still.py
(written by another group).

## The logo's crest (crest.py)

The Ride done picture (62 px) and the Confirm radar (74 px) draw Media/crest.tga: a round cut of the brand logo
(brand/Wuberlogo-square-512.png) round the gold shield and the portal, the wordmark left out (it does not read that
small). The Driver Build welcome (132 px) draws the whole logo, Media/badge.tga.

    python tools/art/crest.py brand/Wuberlogo-square-512.png 128 out/crest.tga [--box x:y:w]

- --box is the square taken from the logo (default 100:26:312, picked from the previews). Alpha is a circle mask with a
  2 px soft edge; the logo's dark sky inside the circle stays opaque (normal blend; not still.py, which would make dark
  parts see-through).
- It writes previews at 62, 74 and 132 px beside the TGA (out/crest-62.png ...): write it outside the addon, look, then
  copy the TGA to Wuber/Media/crest.tga.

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

    python -m unittest tools.art.test_flipbook
    python -m unittest tools.art.test_greenkey tools.art.test_flipbook_flags tools.art.test_badge_split tools.art.test_coin_paste
    python -m unittest tools.art.test_crest

test_flipbook makes its own small test clip with ffmpeg. The other four build synthetic pictures in a temp folder
and need no ffmpeg. The Lua suite (tests/run.lua) does not run python tests, so run this by hand.

## Wuber Eats: the gnome courier (make_eats_art.py)

Python 3 with Pillow.

    python tools/art/make_eats_art.py            writes the three textures and checks each (tools/make_media.py's check)
    python tools/art/make_eats_art.py --sheet look.png   also a look sheet: every size, real pixels, on dark and light

- Source: tools/art/eats-gnome-source.jpg, a 560 x 560 crop of the approved gnome courier painting (water flask and bread).
- Wuber/Media/eats_gnome.tga, 128 x 128: the card picture (Eats.Picture: the Ride home card, the Mage's first look, the
  "Wuber Eats is here" card), rounded corners.
- Wuber/Media/eats_head.tga, 64 x 64: the painted head in a gold ring (Eats.Mark above 24 px).
- Wuber/Media/eats_head_flat.tga, 32 x 32: the same head drawn in plain shapes (Eats.Mark up to 24 px: the "Wuber Eats"
  row, the minimap mark). The painted head does not read at 16 px.
- Wuber/Media/eats_sign.tga, 256 x 128: the painted "Wuber Eats" sign of site/assets/img/eats-banner-1280.webp, cut out along
  its frame (the Eats tab).
- 32-bit TGA, powers of two, as tools/make_media.py writes. A new media file needs a full game restart.

## Wuber Eats: the 2.8.0 card pictures (make_280_art.py)

Python 3 with Pillow.

    python tools/art/make_280_art.py             writes the five card textures from tools/art/picks-280.txt

- Wuber/Media/eats_pic_hungry.tga: the food card. eats_pic_thirsty.tga: the water card. eats_pic_here.tga: the "Wuber Eats
  is here" card and the card for both kinds. eats_pic_magetip.tga: the Mage tip. eats_pic_mage.tga: the Mage's first look.
- Each is 128 x 128, 32-bit TGA (Eats.Picture(parent, size, kind) picks eats_pic_<kind>; no kind = eats_gnome, the Ride
  home card). A new media file needs a full game restart.
