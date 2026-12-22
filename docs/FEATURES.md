# Adding a feature

A new feature is one folder, `Wuber/Features/<Name>/`. It declares itself once, in `Feature.lua`; the load order, the settings rows and their search, the on/off switch, the card, the words, the test list and the documentation follow from that. You edit no other file.

```
Wuber/Features/TeaTime/
  Feature.lua            the declaration: data only, no code
  Tea.lua                the code
  tests/tea_test.lua     its tests (never shipped to players)
```

When the folder is there, or its `files` changed, run `lua5.1 tools/features.lua --write`. It writes two generated lists, the end of `Wuber/Wuber.toc` and `W.FEATURE_PARTS` in `Wuber/Core/Registry.lua`; commit them with the folder. If two branches that each add a feature clash there, run it again on the merged tree and the clash is gone. `lua5.1 tools/check.lua` fails while the lists are behind.

## The declaration

```lua
local _, W = ...
local Mod = W.Module("Features.TeaTime.Feature", {})

W.Feature({
	id = "teatime",
	folder = "TeaTime",
	about = "A cup beside your name at five o'clock.",
	unfinished = true,
	files = { "Tea" },
	switch = { page = "window", label = "Tea time", sub = "A cup at five.", tip = "Shows a cup at five o'clock.", find = "tea cup" },
	settings = { { key = "teaMilk", page = "window", label = "Milk", tip = "Draws milk in it.", default = true } },
	cards = { home = "Card" },
	words = { deDE = { ["Tea time"] = "Teezeit" } },
})
```

| Field | What it is |
|---|---|
| `id` | Small letters and digits. The name its saved switch and `/wuber feature <id>` use: never change it. |
| `folder` | The folder's name. |
| `about` | What it does, in a sentence. This is its documentation. Name another addon it works with here. |
| `on` | `true`: a player who never chose has it. `false`: off until they switch it on. |
| `unfinished` | `true` in place of `on`: ships switched off, with no row in Settings. `/wuber feature <id> on` switches it on, on that PC only. If Settings was open before that, its rows come after a `/reload` (the command says so). |
| `files` | Its code files without `.lua`, in load order, all in the folder itself (no code in folders inside it). The first one holds every function named below. |
| `globals` | Names of the game or of another addon that no other Wuber file reads. |
| `switch` | Its on/off row in Settings: `page` (`riding`, `driving`, `map`, `sound` or `window`), `label`, `tip`, and if wanted `sub` (the line under the label) and `find` (more words for the search). |
| `settings` | More on/off rows, each with a `key` (its name in the saved settings; put the feature's name in front) and a `default`. A feature that moves here from old code keeps its old key, and so the player's choice. Read one with `W.FeatureSetting("teaMilk")`: the player's choice, else the default. (`W.db.teaMilk` is nil until the player changes it, so the check refuses it.) |
| `saved` | Names of anything else it keeps in the saved settings, without a row: `saved = { "teaCups" }`. It may write `W.db` only under these names and its settings' keys. |
| `cards` | `home`: the function that draws its card on the Ride page: `Card(parent, width, pad, top)` returns the height it took and its frame, or 0. It is called on each redraw. |
| `messages` | Message kinds it hears: `kind` (a capital letter), `heard` (the function), `channel`, `whisperToo`, `limit` (how often it is sent at most). All 26 letters are in use today, so the check refuses any new one: a feature that needs a message needs the maintainer first. |
| `words` | Its own texts in the nine languages, by English text. A text Wuber's language files already hold is not repeated here. |

## The code

- The first file has `Mod.Start()`. It runs at login if the feature is on, and when the player switches it on. Register events and make frames there, not while the file loads: a file loads for every player, also with the feature switched off. While it loads, a file may only call `W.Module`, `W.Mod` and `W.LWords`.
- `Mod.Stop()` undoes that: it hides what is shown and does nothing more. A feature with a `switch` must have one. Without it, switching off counts after a `/reload`.
- `Start` can run again after `Stop`, so register an event only the first time.
- Texts go through `W.L`, `W.Lf` and `W.Plural` as everywhere.
- The feature writes only into its own tables and frames, never into `W`, `W.UI` or another module.
- An example of a setting: `if W.FeatureSetting("teaMilk") then milk:Show() end`.

## What the check holds you to

`lua5.1 tools/features.lua --check` (part of `tools/check.lua`):

- Nothing outside the folder names the feature, and it names no other feature. After an update with only a `/reload` the game does not load new files, so the rest of Wuber must work without it. The "Restart the game" message comes by itself. A feature starts only when all its files are there, so one that gets a second file later is off until the restart.
- Only the feature's Settings row and `/wuber feature` switch it. Nothing another player sends can.
- A setting's key and a message's letter have one owner. Only the declaration registers a message; a letter that is taken stays with its owner in the game too.
- Nothing runs while its files load, and it changes no other part of Wuber. (The check follows `local d = W.db` and the like. It can't follow a table kept in a local that another function fills, or one passed to a function, so a reviewer still reads for that.)
- Every text is there in nine languages and fits its English. An unfinished feature may still lack some, and may still hold plain English.
- It has a test, and the file holds at least one `test(...)`. `lua5.1 tests/run.lua --files=features/TeaTime/tea_test` runs it alone.
