# Stowaways textures

Built by `tools/make_stow_art.py`; do not edit the TGA files by hand. 32-bit RLE TGA, rows stored bottom-up.

## stow.tga (1024 x 1024, 128 px cells, 8 columns x 8 rows)

Columns, from 0: Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag (s1 to s8).

| Row | Picture |
|---:|---|
| 0 | body, calm |
| 1 | body, delighted |
| 2 | eye whites, calm |
| 3 | eye whites, delighted |
| 4 | pupils, calm |
| 5 | pupils, delighted |
| 6 | full face, blink |
| 7 | full face, cheeky |

Texture coordinates for column c, row r: `SetTexCoord(c/8, (c+1)/8, r/8, (r+1)/8)`.

## stow_top.tga (256 x 128, 128 px cells)

Shortcut's glasses only: column 0 calm `SetTexCoord(0, 0.5, 0, 1)`, column 1 delighted `SetTexCoord(0.5, 1, 0, 1)`.

## Drawing one creature

Back to front: body, white, pupil, then (Shortcut) the glasses, all the same size at the same anchor. Only the pupil
layer moves; its texture coordinates stay. For blink or cheeky, show the full-face cell alone.

## Pupil radius

The pupils have 4 px of travel in a 256 px drawing, so `radius = size / 64` at any drawn size, diagonals included.

| Drawn size | Radius |
|---:|---:|
| 48 | 0.75 |
| 64 | 1 |
| 96 | 1.5 |
| 128 | 2 |

## Eye midpoints

In 256ths of the drawn size, from the top left (the point the pupils look from).

| | Fizzle | Hitch | Shortcut | Backseat | Roundabout | Detour | Layover | Jetlag |
|---|---|---|---|---|---|---|---|---|
| calm | 128,154 | 116,146 | 151,137 | 127,125 | 128,157 | 128,155 | 116.5,119 | 128,151 |
| delighted | 128,154 | 116,146 | 151,137 | 127,125 | 128,157 | 128,155 | 117,116 | 128,151 |
