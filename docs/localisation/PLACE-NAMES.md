# Languages and names of places: the rules

Read this before you add or rename a place, map, zone or flight master, add or change a language, or write code that
shows, reads or sends the name of a place. It says what must stay true, how it is built, and the steps for each change.
How translations of Wuber's own text work: [README.md](README.md).

## The rules

1. **The English name is the place.** It is what is saved, sent, compared and looked up, in every language. That is why
   a player who reads "Bahía del Botín" finds a driver whose Wuber says "Booty Bay".
2. **A player searches in one language: their own.** Someone who plays in Spanish types and is offered Spanish
   names only; "Booty Bay" is no place in that search box, and "bahia" is none in an English one. Offering names of
   several languages at once makes wrong matches. Both Spanishes count as one language here. Short forms that every player
   uses whatever the language ("uc", "bb": three letters at most) work everywhere, typed whole.
   **What other players publish is understood in every language**, because it becomes the English name on arrival. So
   "bahia del botin" finds the driver who is at "Booty Bay", and "booty bay" the one who wrote "Bahía del Botín". A
   language added later joins by itself.
3. **`W.PlaceLabel(name)` only where the player sees it:** labels, tooltips, map pins, chat lines Wuber prints to the
   player. Never save its result, send it, compare it or use it as a table key.
4. **What a player types goes through `W.PlaceTyped(text)` before it is saved or sent.** It turns a name in
   any language into the English one and leaves any other text as typed.
5. **Lines to other players name places in English,** whatever the player reads. Text they are built from goes through
   `DR.SaidLf`, never `W.Lf`, so "Write to other players in English" is respected.
6. **Official names only.** A name is copied from the game's own tables, never translated by us or by a tool, not even
   when the official one looks odd. Every row says which table and id it came from.
7. **Both Spanishes, always.** Look up esES (Spain) and esMX (Latin America) separately. Write `esMX` only when it
   differs. Never assume that they match.
8. **Accents and capitals are optional when typing, never when showing.** "bahia del botin", "Bahía del Botín" and
   "Bahia del Botín" all find Booty Bay; the screen always shows the official spelling.
9. **Wuber follows the game's language.** Its text and the names of places are in the language of the player's game client,
   found out by itself: Spain's names on an esES client, Latin America's on an esMX one. There is no list of languages to
   pick from, and none is added: pickers for the text and for the names were built once and taken out again, because
   Wuber should only recognise the game it runs in. The one choice is "Show Wuber in English", which makes the names
   English too.
10. **One list of languages.** `W.PlaceNames.LANGUAGES`. Never write `esES` or `esMX` in the code that shows or finds a
    place: go through the functions below.

## How it works

The English name is the id of a place. A text is turned into that id once, on the way in; from there on only ids are
compared; the id is turned into a name again only to be drawn.

```
typed in the search box (the player's own language) ──┐
heard from another copy (any language) ───────────────┼──► English name (the id) ──► saved, sent, compared
read in a chat line (any language) ───────────────────┘            │
                                                                   └──► W.PlaceLabel ──► drawn in the player's language
```

It stays the English name, not a number, because the copies of Wuber players already have send and expect that name.

- `W.PlaceNames` is data only: the names, and the list of languages they are in.
- Searching (`W.SearchPlaces`, `W.PlaceFromWords`) reads the names of the player's own language (`namesOf`). For English,
  and for a client language without names here, that is the English names, the nicknames and the client's own map names.
- Recognising (`W.ExactPlace`, `W.ValidDest`, `W.PlaceTyped`, `DR.AskedPlaces`) takes a whole name in any language.
- A button that fills a search box writes `W.PlaceBox(name)` in it: the name as this player would type it.
- In a chat line a name in another language must be whole, never a typo of one: "entrance" is not "Entrañas".

## Where it is

| What | Where |
|---|---|
| The places, their nicknames and zones | `W.PLACES` in `Wuber/Core/Places.lua` |
| The languages, and the official names: one row per English name | `W.PlaceNames.LANGUAGES` and `NAMES` in `Wuber/Core/PlaceNames.lua`; read with `W.PlaceNames.Of(name, code)`, `W.PlaceNames.Every(name)` |
| The game's maps that are not places (continents, battlegrounds) | `W.PlaceNames.MAPS` in the same file |
| Flight masters | `W.TAXI.nodes` in `Wuber/Core/Flights.lua` (a generated block: only the maintainer regenerates it) |
| Showing, recognising and searching a name | `W.PlaceLabel`, `W.PlaceBox`, `W.ExactPlace`, `W.PlaceTyped`, `W.PlaceFromWords`, `W.SearchPlaces`, `W.ValidDest` (heard from another copy) in `Wuber/Core/Places.lua` |
| The language of the game, and which languages are switched on | `W.Locale.Code`, `W.Locale.Client`, `W.Locale.ON`, `W.Locale.FALLBACK` in `Wuber/Core/Locale.lua` |
| Lines to other players | `DR.SaidLf`, `DR.WritesEnglish` in `Wuber/Drive/Chat.lua` |
| Places in chat lines | `DR.AskedPlaces` in `Wuber/Drive/Places.lua` |
| The tests | `tests/locale/map_language_test.lua` |

## Add a place, zone, map or flight master

1. Add the place to `W.PLACES`, with its English name. Give nicknames in English only: the names in other
   languages come from the next steps, with and without accents.
2. Look up its official name in enUS, esES and esMX ("Where the official names come from", below).
3. Add its row to `NAMES`, with the table and id behind it:
   ```lua
   ["Booty Bay"] = { esES = "Bahía del Botín" }, -- AreaTable 35
   ["The Riverglades"] = { esES = "Clarofluvial", esMX = "Claros del Río" }, -- UiMap 2548
   ```
   Without `esMX`, Latin America reads the name of Spain. No other language falls back to another: without its name it
   shows the English one.
4. Its zone needs a row too, and so does a flight master whose name is not the place's ("Feathermoon" is a row of its
   own, beside "Feathermoon Stronghold").
5. A map of the game that is not a place of Wuber's: its row, and its uiMapID in `W.PlaceNames.MAPS`.
6. If the two Spanishes differ, add the place to `DIFFER` in the test and change the count in that test's name.
7. Renaming a place changes what is saved and sent: older copies of Wuber still know the old name. Do not do it to fix
   a label; ask the maintainer.

## Show, read or send a place in new code

- Showing it: `W.PlaceLabel(name)` at the draw call. Look at the tooltip as well as the label.
- A text box or slash command: `W.PlaceTyped(text)` before saving. To find a place in a sentence: `W.PlaceFromWords`.
- Putting a chosen place in a text box: `W.PlaceBox(name)`.
- A place that comes from another player: `W.ValidDest` or `W.ExactPlace`, never `==` on the text.
- When one value is both shown and sent, keep two: `dest()` (sent) and `destShown()` (shown) in
  `Wuber/Drive/Commands.lua` are the example.
- A name from the game itself (`GetRealZoneText`, `C_Map.GetMapInfo`) is in the client's language even while the player
  has "Show Wuber in English" on: pass it through `W.PlaceLabel` before showing it.
- Add a test on a client with `locale = "esES"` that checks both sides: what is shown is Spanish, what is
  saved or sent is English.

## Add the names of places in another language

1. Put its code in `LANGUAGES` in `Wuber/Core/PlaceNames.lua`, and its official name in every row of `NAMES`, for example
   `frFR = "Baie-du-Butin"`. Write the name even when it is the same as the English one: the tests fail for a name left out.
2. That is all the code. Players whose game is in that language read and search the names in it, and what is written in
   it is understood by everybody else. If you find yourself adding the language anywhere else, something is wrong.
3. Run the tests. They loop over `LANGUAGES`, so the new one is tested against all the others without a change. If "every
   accent in a Latin name may be left out" fails, add the letter it names to `PLAIN_OF` in `Wuber/Core/Places.lua`. If
   "no name is two places" fails, two places share a name in that language: ask the maintainer.
4. Two names of one language written in different ways (as in the two Spanishes): the second language's code, and a line in
   `FALLBACK` in `Wuber/Core/Locale.lua`.
5. Languages written without spaces (Chinese) or with endings joined to the name (Korean) are found when the name stands by
   itself, not inside a sentence. That needs work in `W.PlaceFromWords` first.

## Add or change a text of Wuber's

1. Write it as a literal `W.L["..."]` or `W.Lf("...", ...)`, and add the key to all nine files in `Wuber/Locales/`.
   esMX has its own line, even when it reads the same as esES.
2. `lua5.1 tools/i18n/i18n.lua sync` can rewrite lines you did not touch. Read the diff; if it does, undo it and add
   your keys by hand.
3. `lua5.1 tools/i18n/i18n.lua check` must not report more failures than main does.
4. Never put the name of a place in a language file. Its one home is `Wuber/Core/PlaceNames.lua`.

## Where the official names come from

The WoW Forever client tables, as published by wago.tools. The names here are from build **1.60.1.71619**. The list of
builds is at `https://wago.tools/api/builds` (product `wowf`).

    https://wago.tools/db2/<Table>/csv?build=<build>&locale=<enUS|esES|esMX|...>

| Table | Column | Use it for |
|---|---|---|
| `UiMap` | `Name_lang` | cities, zones, continents, battlegrounds |
| `AreaTable` | `AreaName_lang` | towns and smaller areas |
| `Map` | `MapName_lang` | dungeons and raids |
| `TaxiNodes` | `Name_lang` | flight masters: "Town, Zone", take the town |

Find the English name in the enUS file, then read the same id in esES and esMX. The same English name can stand on
several ids: check the zone or the parent before you choose one.

### Check every row against a build

Do this after adding rows and when the game has a new build. Download the four tables in English and every
language of `LANGUAGES` into one folder as `<Table>.<locale>.csv` (outside the repository), save this as a file there, and run it from the root of the
repository with Python 3 and the folder as its argument. It must print no `DIFF` line but the one for The Riverglades,
which `UiMap` writes without "The" in English.

```python
import csv, re, sys
COLUMN = {"UiMap": "Name_lang", "AreaTable": "AreaName_lang", "Map": "MapName_lang", "TaxiNodes": "Name_lang"}
FALLBACK = {"esMX": "esES"}
source = open("Wuber/Core/PlaceNames.lua", encoding="utf-8").read()
languages = re.findall(r'"(\w+)"', re.search(r"local LANGUAGES = \{(.*?)\}", source).group(1))
def load(table, locale):
    with open(f"{sys.argv[1]}/{table}.{locale}.csv", encoding="utf-8") as f:
        return {r["ID"]: r[COLUMN[table]] for r in csv.DictReader(f)}
game = {t: {l: load(t, l) for l in ["enUS"] + languages} for t in COLUMN}
rows = re.findall(r'\["([^"]+)"\] = \{ (.*?) \}, -- (\w+) (\d+)', source)
for english, names, table, id in rows:
    ours = dict(re.findall(r'(\w+) = "([^"]+)"', names), enUS=english)
    for l in ["enUS"] + languages:
        official = game[table][l].get(id, "(gone)")
        if table == "TaxiNodes":
            official = re.split(r", |，| \(", official)[0]
        if ours.get(l, ours.get(FALLBACK.get(l))) != official:
            print("DIFF", l, table, id, english, "ours:", ours.get(l), "game:", official)
print(len(rows), "rows checked in", ", ".join(languages))
```

When a name changed in a new build, change the row, the build number in this file and in the header of
`Wuber/Core/PlaceNames.lua`, and the test if the place is named there.

## What the tests catch, and what they do not

`tests/locale/map_language_test.lua` fails when:

- a place, a zone, a flight master or a map in `W.PlaceNames.MAPS` has no Spanish name;
- a place written in any language of `LANGUAGES` is not heard or saved as that place by a reader of any other, or a
  reader does not find it in their own;
- a reader is offered a place by its name in another language;
- adding a language takes more than the names file;
- the list of places that differ between the two Spanishes changes;
- an English word in a chat line is taken for a name in another language (the known cases);
- Wuber shows another language than the game's;
- this file is not linked from `AGENTS.md`, or names a file or function that is gone.

No test catches these. Check them by hand and say so in the pull request:

- **a new label or tooltip that forgets `W.PlaceLabel`**: open the screen on a Spanish client;
- **a name that is not the official one**: run the check above;
- **a new map of the game missing from `W.PlaceNames.MAPS`**: compare the `UiMap` table with the rows;
- **letters the game's font cannot draw**, and anything else only the real game shows.

## Known limits

- The game's own world map, zone text and flight map stay in the client's language: an addon cannot change them.
- Sellers in public chat who write in Spanish without Wuber ("Vendo invocación a Bahía del Botín") are not recognised.
- In chat lines a name in another language is read only when it is spelt right (accents aside).
- Names of places exist here in English and both Spanishes only. On any other client cities and zones have the client's
  own names, and towns and dungeons are in English.
- On those other clients a driver whose map position is not known yet may send a zone name nobody else understands:
  `tests/localisation/KNOWN-FAILURES.md` (`dest-name-shared`, `mixed-dest`).
- Four older lines to other players still use the player's language even with "Write to other players in English" on (rule
  5): "Know a Warlock?" (`Wuber/UI/Rider/Home.lua`), "Looking for 2 clickers" (`Wuber/UI/Driver/Wizard.lua`), the "wait at
  an Inn" whisper (`Wuber/UI/Eats/Shop.lua`) and the month's line (`Wuber/UI/Rider/Wrapped.lua`).
- Place names inside a line written to other players are English even when the line itself is in Spanish.

## Before you open the pull request

    lua5.1 tools/check.lua
    lua5.1 tests/run.lua "map language"
    lua5.1 tests/run.lua --files=localisation/localised_clients_test

Then the gate in `AGENTS.md`. A new Lua file needs a full restart of the game, and any wording players see needs the
maintainer's approval.
