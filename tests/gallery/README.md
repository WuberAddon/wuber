# The gallery

Draws Wuber's screens outside the game, from made-up data, and checks their layout.

```
python tools/gallery.py trips.            your screen: both widths, English and the nine languages, drawn and checked
python tools/gallery.py trips. --quick    English only, a few seconds
python tools/gallery.py --help            sizes, themes, looks, everything
```

It ends with the path of a page, `index.html`, to browse the pictures (a folder for each thing you ask for, under `tests/out/gallery`).
Each picture is drawn twice, over a night scene and over a snowy day (`backdrops.py`): glass, and the words on it, can only be judged over
the darkest and the lightest world. `--over night` draws one of them, `dusk` and `black` are plain. A pixel of the player's screen is 2 x 2
in the picture (`--zoom`), so a line one pixel thick looks like one; `--on 3840x2160@1` draws another monitor.
Problems are printed one a line; the last line also counts the known ones. Exit code: 0 no problems, 1 layout problems, 2 something could
not run (a Lua error in the screen is one, also when Wuber caught it itself).

`python tools/gallery.py --parts` draws the shared parts themselves instead of a screen (`parts.lua`): every kind of card, rows, buttons,
boxes to type in, sheets, floating cards and the portal, on nine pages. `--parts sheet,rows` draws some of them; `--looks`, `--themes`,
`--languages`, `--on` and `--over` go with it. Whoever changes a shared part looks at these pages first.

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
		{ id = "empty", shows = { "New rider", { "Drive", anywhere = true } } },
		{ id = "many", data = 40, shows = { "Time saved" } }, -- data: g.data in the functions
	},
}
```

| Field | Meaning |
|---|---|
| `parent` | `"window"` (default): inside Wuber's window. `"screen"`: a window of its own. Or a function that returns the frame it must stand in |
| `views` | `{ "folded" }` or `{ "unfolded" }` for a screen (or a state) with one width only; default both |
| `files` | what draws the screen. `--files <a changed file>` then checks this screen too. A file that other screens also use (`UI/Kit.lua`) still checks every screen |
| `side`, `class`, `spot`, `name`, `title` | rider, driver or settings; the made-up player's class, place and name; a title |
| `fresh = true` | a player's first login, with its first-run marks |
| `allow` | meant to be so: `{ kind = "cut", state = "empty,first", words = { "No trips yet" }, reason = "why" }`. It names its `state` and its `words` (written as in `shows`; for a problem that is not about words, a `key` that names the frame), and `locale = "deDE,frFR"` or `detail` narrow it. One that takes a whole file is refused; one that matches nothing any more is told. `known = "why"` in place of `reason`: a real problem, not fixed yet; it is counted, and does not fail |
| `words` | the most words it may show: `{ folded = 70, unfolded = 120 }` |

In a state: `id`, `title`, `data` (a value, or a function), `after` (a function: clicks, a message, a wait), `shows`, `views`, `words`.
The functions get `g`: `W`, `UI`, `env`, `state`, `view`, `data`, `g.wait(seconds)`, `g.click(button)`.

## The rules it holds you to

- **The real parent.** Open the screen as the player does. A declaration may not make, move, size, show or hide a frame, at once or in a
  timer, and the frame it names must be Wuber's own (not the whole window), visible, and inside its parent. Otherwise the run fails with
  `parent`, or stops.
- **`shows`** are the words (English keys) a player must be able to see in that state, in every language, theme and look. Covered, hidden or
  scrolled away counts as `missing`. Name each main button here. An entry is a whole text in the screen's own frame, where `%s` stands for
  anything: `"%s more to %s"`. `{ "Legend", part = true }` is a piece of a text; `{ "Trips", anywhere = true }` may stand outside the
  frame, as a tab's name does.
- **They must be readable** (`unreadable`): not covered, and not nearly the colour of what is behind them. This is judged in the picture,
  so `tools/gallery.py` tells it and `tools/layout-check.lua` alone does not.
- **Nothing outside its parent** (`outside`), cut off (`cut`), overlapping (`overlap`), or under something else (`covered`: the middle of a
  button and near each edge). Every button has a size and can be scrolled to (`reach`).
- Where the window has no room to unfold, the wide form is skipped with a note.
- A broken declaration stops the run: it is never skipped.

Themes come from `W.Theme.THEMES`. Looks come from `W.Theme.LOOKS`, `LOOK_ORDER` and `SetLook(id)` once Wuber has them; until then
`--looks all` draws today's look and naming one is an error.

Round masks, turned pictures and see-through glass are drawn as the game draws them. Not in a picture: 3D models, movement, glows under the
mouse. The game's own art is a grey block.

`borders.lua` is no screen: cards of every kind for `python tools/test_gallery.py Borders`, which measures that a thin line meets its corners.
