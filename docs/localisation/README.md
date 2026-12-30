# Localisation (target release 2.5.0)

Wuber follows the game client's language: a German client reads Wuber in German, and any text without a
translation in English. The approach and much of the code come from Polestar (GPL-3.0, "Copyright (c) 2026 The
Polestar authors"; see docs/THIRD-PARTY.md): the key is the English text, a missing key shows itself, one file per
language, a sync tool and a check.

Languages: German (deDE), Spanish of Spain (esES), Latin American Spanish (esMX, falls back to esES line by
line), French (frFR), Korean (koKR), Brazilian Portuguese (ptBR), Russian (ruRU), Simplified Chinese (zhCN),
Traditional Chinese (zhTW). English clients (enUS, enGB) read the English. Another client (itIT) plays in English.

All nine are switched on for players in `W.Locale.ON` (Core/Locale.lua), one line per language: deleting a line
takes that one language off (its clients read English again, with no Settings row). A player who prefers English
turns on "Show Wuber in English" in Settings (This window) or types `/wuber language off`, then reloads; it is saved
as `WuberDB.showEnglish` and read at ADDON_LOADED. On a Russian, Korean or Chinese client that English is drawn in
the client's own font, chosen while the files load, not in Inter.

## Names of places

A place has one name in Wuber: the English one in `W.PLACES` (`Wuber/Core/Places.lua`). It is what is sent, saved and compared.

- **Shown:** `W.PlaceLabel(name)`, only where the player reads it (label, tooltip, chat line Wuber prints). Never send, save or compare
  its result. Cities and zones have the client's own map names in every language. Towns and dungeons have the game's own names too (by
  the numbers in `AREAS` and `W.INSTANCE_PLACE`) in the languages of `TOWN_LANGS`: the Spanish of Spain and of Latin America. No name is
  translated by us or kept in a language file, so the two Spanishes are right by themselves.
- **Read:** `W.ExactPlace`, `W.PlaceNamed`, `W.PlaceFromWords` and `W.SearchPlaces` know a place by its name in every language, never `==`
  on the text. In what a player types (`W.FindPlace`, `W.PlaceFromWords`, `W.SearchPlaces`) the accents may be left out ("bahia del botin").
- **A new place:** its area numbers in `AREAS`, or a dungeon's own number in `W.INSTANCE_PLACE`. Without one it is shown in English.
- **Another language with its own town names:** its code in `TOWN_LANGS`. Then look at the screens in it: the names are often longer. If
  "every name is found with all, some or none of its accents" fails for it, add the letter it names to `PLAIN`.

The tests: `tests/localisation/place_spanish_test.lua` and `place_names_test.lua`.

Every language is **machine translated, corrections welcome**: the translations were written by Claude (an AI)
from KEYS.md and GLOSSARY.md, not yet read by a native speaker. A native speaker who corrects a file helps every
player of that language: see "Translations" in CONTRIBUTING.md.

## The code

- `W.L["Open"]`: a label. The key is the English text, byte for byte. Write the literal where it is shown, never
  `W.L[variable]` (the tools find keys only as literals).
- `W.LC("menu", "Open")`: a word with more than one meaning; the key is `"menu: Open"`.
- `W.Lf("%s is on the way", name)`: a sentence with names or numbers is ONE key with places, never English pieces
  glued with `..`. A translation may number the places (`%2$s ... %1$d`); W.Format handles them in the game and in
  the fake game alike. A broken translation falls back to the English.
- `W.Plural(n, "%d Soul Shard", "%d Soul Shards")`: both English forms are keys; each language's rule picks the form
  (French and Portuguese: 0 and 1 singular; Russian: one / few / many, the few form is the key
  `"plural few: %d Soul Shards"`; Korean and Chinese: one form, the translation of the plural key).
- Keep the call on one line (the tools read the key from the line it is on).
- Never through W.L: addon messages and anything sent to other players' addons, saved variables, table keys,
  text compared with `==` or matched in chat (patterns, the blocked words in Core/Words.lua, place nicknames read from
  riders' chat), slash command names, the `[Wuber]` advert tag, debug and error-report text.
- Game terms the client names itself are taken from the client, never translated by hand: class names
  (`LOCALIZED_CLASS_NAMES_MALE`), spell names by spell id (`C_Spell.GetSpellName`), item names by item id, zone
  and subzone names (`C_Map.GetMapInfo`, `GetRealZoneText`), money symbols (`GOLD_AMOUNT_SYMBOL` ...), faction names.
- Fonts: Wuber's Inter is Latin-only. On a Russian, Korean or Chinese client Core/Locale.lua names the client's own
  font (`W.Locale.font`) and Theme/Tokens.lua draws with it, Inter off. Chinese or Korean text on a Latin client
  (a player's name) can take `W.Locale.ScriptFont(text)`.
- New files in Wuber.toc (the language files, Core/Locale.lua) need a full game restart, not a /reload.

## The files

`Wuber/Locales/<locale>.lua`, written by `lua5.1 tools/i18n/i18n.lua sync` (Polestar's layout):

    local _, W = ...
    local Mod = W.Module("Locales.deDE", {})
    W.LocalePacks = W.LocalePacks or {}
    W.LocalePacks.deDE = function(L)

    -- UI/Driver/Console.lua
    L["Open"] = "Geöffnet"
    -- L["Close"] = "Close"

    end

- A line starting `-- L[` is not translated yet: the English shows. To translate it, remove the `-- ` and write the
  translation in place of the English value. Never change the key.
- Keep every `%s` `%d` `%.1f` of the key, of the same kind, in the same order, or number them all. Keep
  `|cffRRGGBB...|r` colours, `|T...|t` pictures and `\n` line breaks. In a text with places write `%%` for a percent sign.
- Groups marked "(not converted yet)" are texts the code still shows in English; their English is the key the
  code will use once converted, so their translations count already.
- `-- No longer in the code` at the end keeps translations of texts the code lost: reuse or delete.
- Every key, where it shows, its kind and its places: KEYS.md (written by `i18n.lua keysmd`). Shared words:
  GLOSSARY.md (from glossary.lua).

## Commands

- `lua5.1 tools/i18n/i18n.lua sync`: adds every new key (commented, English value), keeps every translation, moves lost
  ones to the end block. Run it after converting code, then `keysmd`.
- `lua5.1 tools/i18n/i18n.lua check [<locale>...]`: FAIL on a missing, extra or doubled key, places that differ from
  the English, a lost colour code, picture or line break, a web address, a word for "free" the English does not
  have, a translation over its known width (widths.lua); WARN where the glossary's word is not used. The test
  suite runs it leniently (tests/locale/locale_test.lua: texts not converted yet may be missing).
- `lua5.1 tools/i18n/i18n.lua inventory --by-file`: the player-facing literals still to convert, per file.
- `lua5.1 tools/i18n/i18n.lua sample <locale> <file.lua>`: merge translations from a file of `L["en"] = "xx"` lines.

## Layout sweep

`lua5.1 tools/layout-check.lua` lays out every screen. Run it for German and Russian (the longest) and Chinese and
Korean: a client language is chosen with the harness option `locale` (tests/harness.lua). A cut or overflowing
line is a layout bug to fix in the frame; only when the frame cannot grow is the translation shortened, never the
English. What the fake game cannot prove (glyphs drawn with the client font) is in "Checked in the game".

## Checked in the game (the fake game cannot)

1. On a Russian client: Cyrillic draws in FontsARIALN.TTF (no boxes) on the driver console, the rider list and
   chat lines; the middle dot " · " and the arrow draw.
2. On a Korean, a Simplified and a Traditional Chinese client: the text draws (no boxes) in the client's font, and
   line heights and wrapping look right at Wuber sizes 1.0, 1.5 and 2.2, narrow and wide window.
3. On a German client: the summon macro casts Ritual of Summoning (the spell is named by id, not by English name),
   the place under the player is found (zone names come in German), adverts post and are seen by an English
   client's Wuber.
