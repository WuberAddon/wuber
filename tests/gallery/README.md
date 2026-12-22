# The gallery

Draws Wuber's screens outside the game, from made-up data, and checks their layout.

```
python tools/gallery.py trips.            your screen: both widths, English and the nine languages, drawn and checked
python tools/gallery.py trips. --quick    English only, a few seconds
python tools/gallery.py --help            sizes, themes, looks, everything
```

It ends with the path of a page, `index.html`, to browse the pictures. Problems are printed one a line. Exit code: 0 no problems,
1 layout problems, 2 something could not run.

`trips.` with the dot is the declared screen only; `trips` also takes the photo tour's shots of that name. The same
screens run in `lua5.1 tools/layout-check.lua` (`--sizes`, `--locales all`, `--files <your files>`).

## Add a screen

One new file, `tests/gallery/screens/<id>.lua`. There is no list to edit. `trips.lua` in that folder is a full example.

```lua
return {
	id = "trips",                               -- the file's name
	files = { "UI/Rider/Trips.lua" },           -- the files under Wuber/ that draw it
	open = function(g) g.UI.SelectTab("Trips") end,           -- the way a player gets there
	frame = function(g) return g.UI.GetTab("Trips") end,      -- the screen's own frame, as Wuber made it
	data = function(g) g.W.db.rides = {} end,                 -- made-up data, before the window opens
	states = {
		{ id = "empty", shows = { "Trips", "New rider" } },
		{ id = "many", data = 40, shows = { "Time saved" } }, -- data: g.data in the functions
	},
}
```

| Field | Meaning |
|---|---|
| `parent` | `"window"` (default): inside Wuber's window. `"screen"`: a window of its own. Or a function that returns the frame it must stand in |
| `views` | `{ "folded" }` or `{ "unfolded" }` for a screen (or a state) with one width only; default both |
| `side`, `class`, `spot`, `name`, `title` | rider, driver or settings; the made-up player's class, place and name; a title |
| `fresh = true` | a player's first login, with its first-run marks |
| `allow` | meant to be so: `{ kind = "outside", key = "^Trips%.lua", reason = "why" }`, with `state`, `detail` or `locale = "deDE,frFR"` to narrow it. `known = "why"` in place of `reason`: a real problem, not fixed yet; it is still told, and does not fail |
| `words` | the most words it may show: `{ folded = 70, unfolded = 120 }` |

In a state: `id`, `title`, `data` (a value, or a function), `after` (a function: clicks, a message, a wait), `shows`, `views`, `words`.
The functions get `g`: `W`, `UI`, `env`, `state`, `view`, `data`, `g.wait(seconds)`, `g.click(button)`.

## The rules it holds you to

- **The real parent.** Open the screen as the player does. A declaration may not make, move, size, show or hide a frame, and the
  frame it names must be Wuber's own, visible, and inside its parent. Otherwise the run fails with `parent`, or stops.
- **`shows`** are the words (English keys) a player must be able to see in that state, in every language. Covered, hidden or
  scrolled away counts as `missing`. Name each main button here.
- **Nothing outside its parent** (`outside`), cut off (`cut`), overlapping (`overlap`), or under something else (`covered`).
- A broken declaration stops the run: it is never skipped.

Themes come from `W.Theme.THEMES`. Looks come from `W.Theme.LOOKS`, `LOOK_ORDER` and `SetLook(id)` once Wuber has them; until then
`--looks all` draws today's look and naming one is an error.

Not in a picture: 3D models, movement, glows under the mouse. The game's own art is a grey block.
