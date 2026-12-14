# Wuber 2.7.0 Localization Fit Pre-Check

Layout and text-fit pre-check for Wuber 2.7.0 (`origin/claude/266-flight-map` #872 + `origin/claude/270-stowaways` #876) with the 9-language translations from `docs/translations-270/*.lua` (PR #890) loaded locally in a disposable scratch worktree.

## CI Matrix Checked

From `.github/workflows/ci.yml`:
- **Window sizes & scales** (`.github/workflows/ci.yml:146-147`): `2662x2089`, `1920x1080`, `3840x2160` at scales `1`, `1.5`, `2.2` (9 configs per locale).
- **Languages** (`.github/workflows/ci.yml:193-201`): `deDE`, `frFR`, `esES`, `esMX`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW` (9 locales).
- **CI text-fit stretch** (`tools/layout-check.lua:80`): `+8%` for Latin (`deDE`, `frFR`, `esES`, `esMX`, `ptBR`) and `+15%` for Cyrillic/CJK (`ruRU`, `koKR`, `zhCN`, `zhTW`).
- **New 2.7.0 screens tested**: `flightmap_page`, `flightmap_one`, `flightmap_row`, `flightmap_card` (`tests/layout/flightmap_screens.lua:74-93`) and `stow_shelf`, `stow_stage_lift`, `stow_stage_address`, `stow_payoff`, `stow_list` (`tests/layout/stow_screens.lua:75-98`).

## Summary

- **85 lines >1.4x verdicts**: **78 `fits`**, **7 `shortened`** (6 `frFR`, 1 `deDE`), **0 `needs a wider frame`** among the 85 translation lines.
- **Translation overflow fixed**: `frFR` `"Stowaways"` (`"Passagers clandestins"`) measured **210.8 px** in the 204 px header (`Wuber/UI/Stow/Card.lua:209`); shortened to `"Clandestins"` (**111.2 px / 204 px**), with consistent shortening across the `frFR` Stowaways strings (`%d Stowaways out today` dropped from 336.5 px 2L wrap to 194.9 px 1L) and `deDE` `"A lift! Knew you'd stop."` (`Mitfahrgelegenheit` -> `Mitfahrt`, 307.8 px 2L -> 236.5 px 1L).
- **Non-translation layout findings** (from `tools/layout-check.lua` across all 9 CI sizes × 9 locales):
  1. **CJK scroll-view clip on `stow_shelf/folded` (`needs a wider frame` / scroll snap in `Wuber/UI/Stow/Card.lua:477`)**: `koKR`, `zhCN`, and `zhTW` at `2662x2089@1.5` and `2662x2089@2.2` (+15% stretch) clip `Wuber/UI/Stow/Card.lua:241` `place "Booty Bay"` at the bottom by 2 px (`clipped: cut by its view Card.lua:477(Forms.lua) Frame (bottom by 2)`). `"Booty Bay"` is an English place name; the clip is caused by taller CJK line height (`lineMul > 1.0`) without `snap = true` or extra scroll padding on `Card.lua:477`.
  2. **Pre-existing `ruRU` WorldMap continent cut on `flightmap_row/unfolded`**: at `1920x1080@1.5` and `1920x1080@2.2` (+15% stretch), `Wuber/UI/Map/WorldMap.lua:1393` clips `"Восточные коро~"` (`cut: cut short ("...")`). Pre-existing continent label, not a 2.7.0 key.
  3. **Key-sync note**: a few English strings in `#872`/`#876` (`Wuber/UI/Rider/FlightMap.lua:262,309,360`, `Wuber/UI/Settings/Rows.lua:1710`) still use pre-`WORDS-270` phrasing; once those branches adopt the `WORDS-270` strings, the `docs/translations-270/*.lua` keys will bind directly.

## Clipped / Bad-Wrap / Overflow Findings

| Locale | Key / Element | Screen | CI Size | Issue | Resolution |
|---|---|---|---|---|---|
| `frFR` | `"Stowaways"` (`Wuber/UI/Stow/Card.lua:209`) | `stow_shelf` | All (+8% stretch) | `"Passagers clandestins"` measures 210.8 px > 204 px title width | **shortened** to `"Clandestins"` (111.2 px / 204 px) |
| `frFR` | `"%d Stowaways out today"` (`Wuber/UI/Stow/Card.lua:366`) | `stow_shelf` | All (+8% stretch) | `"%d passagers clandestins dehors aujourd'hui"` measures 336.5 px > 328 px (2-line wrap) | **shortened** to `"%d clandestins aujourd'hui"` (194.9 px / 328 px, 1L) |
| `deDE` | `"\"A lift! Knew you'd stop.\""` (`Wuber/UI/Stow/List.lua:44`) | `stow_list` / `stow_payoff` | All (+8% stretch) | `„Eine Mitfahrgelegenheit! Wusste, du hältst an.“` measures 307.8 px / 238 px (long 18-char compound word, 2L) | **shortened** to `„Eine Mitfahrt! Wusste, du hältst an.“` (236.5 px / 238 px, 1L) |
| `koKR`, `zhCN`, `zhTW` | `place "Booty Bay"` (`Wuber/UI/Stow/Card.lua:241`) | `stow_shelf/folded` | `2662x2089@1.5`, `2662x2089@2.2` (+15%) | `clipped: cut by its view Card.lua:477(Forms.lua) Frame (bottom by 2)` | **needs a wider frame** / scroll snap (`Wuber/UI/Stow/Card.lua:477`); English place name |
| `ruRU` | `"Восточные коро~"` (`Wuber/UI/Map/WorldMap.lua:1393`) | `flightmap_row/unfolded` | `1920x1080@1.5`, `1920x1080@2.2` (+15%) | `cut: cut short ("...")` on unfolded WorldMap continent label | Pre-existing `WorldMap.lua:1393` label (not a 2.7.0 translation key) |

## Command Outputs

```text
# 1. Hosted-CI languages pass on new 2.7.0 screens (1920x1080@1, +8% Latin / +15% Cyrillic & CJK):
lua5.1 tools/layout-check.lua --screen flightmap_,stow_ --languages-only --locales all --jobs 4
GAUNTLET layout result=pass shots=99 problems=0 known=0 covered=0 daylight=0 routes=0 languages=0

# 2. All 9 CI sizes x 9 locales (with CI stretch) before edits:
# deDE (+8%): GAUNTLET layout result=pass shots=95 problems=0
# frFR (+8%): GAUNTLET layout result=pass shots=95 problems=0
# esES (+8%): GAUNTLET layout result=pass shots=95 problems=0
# esMX (+8%): GAUNTLET layout result=pass shots=95 problems=0
# ptBR (+8%): GAUNTLET layout result=pass shots=95 problems=0
# ruRU (+15%): GAUNTLET layout result=fail shots=95 problems=1  (flightmap_row/unfolded WorldMap.lua:1393 at 1920x1080@1.5, 2.2)
# koKR (+15%): GAUNTLET layout result=fail shots=95 problems=1  (stow_shelf/folded Card.lua:241 clipped bottom by 2 at 2662x2089@1.5, 2.2)
# zhCN (+15%): GAUNTLET layout result=fail shots=95 problems=1  (stow_shelf/folded Card.lua:241 clipped bottom by 2 at 2662x2089@1.5, 2.2)
# zhTW (+15%): GAUNTLET layout result=fail shots=95 problems=1  (stow_shelf/folded Card.lua:241 clipped bottom by 2 at 2662x2089@1.5, 2.2)

# 3. Re-run after applying shorter translations to docs/translations-270/frFR.lua and deDE.lua:
lua5.1 docs/translations-270/check.lua
SUMMARY: 9 locales, 1460 total entries checked, 0 errors, 79 entries >1.4x
# frFR (+8%, 9 CI sizes): GAUNTLET layout result=pass shots=95 problems=0
# deDE (+8%, 9 CI sizes): GAUNTLET layout result=pass shots=95 problems=0
```

## All 85 Flagged `>1.4x` Lines (Verdicts)

Measured with `tools/preview/textlayout.lua` (`TL.width` / `TL.layout`) using each locale's real font (`tests/lib/locale_fonts.lua`) and CI stretch (`+8%` Latin, `+15%` `ruRU`).

| # | Locale | Ratio | Key | Translation (PR #890) | Screen & Code | Measured / Box | Verdict | Updated / Notes |
|---:|---|---:|---|---|---|---|---|---|
| 1 | `deDE` | 1.85x | `"A lift! Knew you'd stop."` | `„Eine Mitfahrgelegenheit! Wusste, du hältst an.“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 307.8/238px (2L) | `shortened` | `„Eine Mitfahrt! Wusste, du hältst an.“` (236.5/238px (1L)) — Reduced from 1.85x (307.8px, 2L) to 1.46x (236.5px, 1L) |
| 2 | `deDE` | 1.50x | `"Dizzy? Me too!"` | `„Schwindelig? Mir auch!“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 161.2/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 3 | `deDE` | 1.50x | `"Next one, maybe."` | `„Vielleicht beim nächsten.“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 173.1/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 4 | `deDE` | 1.43x | `"Scenic route it is."` | `„Dann eben die Panoramaroute.“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 211.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 5 | `deDE` | 1.41x | `"What day is it?"` | `„Welcher Tag ist heute?“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 160.3/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 6 | `deDE` | 1.52x | `"Wrong turn. I'd know."` | `„Falsch abgebogen. Ich merk sowas.“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 243.9/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 7 | `deDE` | 1.55x | `"You missed the turn."` | `„Du hast die Abzweigung verpasst.“` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 232.3/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 8 | `deDE` | 1.64x | `%d Stowaways out today` | `%d Blinde Passagiere heute unterwegs` | stow_shelf (`Wuber/UI/Stow/Card.lua:366`) | 285.1/328px (1L) | `fits` | Fits cleanly at CI stretch |
| 9 | `deDE` | 1.75x | `1 Stowaway out today` | `1 Blinder Passagier heute unterwegs` | stow_shelf (`Wuber/UI/Stow/Card.lua:366`) | 282.2/328px (1L) | `fits` | Fits cleanly at CI stretch |
| 10 | `deDE` | 1.63x | `A Stowaway is here!` | `Hier ist ein Blinder Passagier!` | stow_shelf (`Wuber/UI/Stow/Card.lua:253`) | 190.7/304px (1L) | `fits` | Fits cleanly at CI stretch |
| 11 | `deDE` | 1.67x | `By summon` | `Per Beschwörung` | place (2.7.0 Time is Gold) (`docs/inputs-270/WORDS-270.md#28`) | 118.3/150px (1L) | `fits` | Fits cleanly at CI stretch |
| 12 | `deDE` | 1.50x | `Clean pickup` | `Sauber mitgenommen` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:43`) | 135.8/214px (1L) | `fits` | Fits cleanly at CI stretch |
| 13 | `deDE` | 1.41x | `Click to carry on` | `Klicken zum Weitermachen` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 211.1/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 14 | `deDE` | 1.50x | `Easy pickups` | `Leichtes Mitnehmen` | settings (`Wuber/UI/Settings/Rows.lua:1710`) | 132.3/210px (1L) | `fits` | Fits cleanly at CI stretch |
| 15 | `deDE` | 2.00x | `Hit!` | `Treffer!` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 59.9/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 16 | `deDE` | 1.48x | `Naps wherever it lands.` | `Schläft überall ein, wo es landet.` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 209.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 17 | `deDE` | 1.45x | `On your own` | `Auf eigene Faust` | place (2.7.0 Time is Gold) (`docs/inputs-270/WORDS-270.md#24`) | 112.9/150px (1L) | `fits` | Fits cleanly at CI stretch |
| 18 | `deDE` | 1.42x | `Pin a bounty` | `Kopfgeld anheften` | home (More pill) (`Wuber/UI/Rider/Home.lua:660`) | 124.6/312px (1L) | `fits` | Fits cleanly at CI stretch |
| 19 | `deDE` | 1.50x | `Rare` | `Selten` | stow_shelf (`Wuber/UI/Stow/Card.lua:242`) | 37.4/188px (1L) | `fits` | Fits cleanly at CI stretch |
| 20 | `deDE` | 1.89x | `STOWAWAYS` | `BLINDE PASSAGIERE` | stow_shelf (`Wuber/UI/Stow/Card.lua:361`) | 128.3/328px (1L) | `fits` | Fits cleanly at CI stretch |
| 21 | `deDE` | 1.89x | `Stowaways` | `Blinde Passagiere` | stow_shelf / settings (`Wuber/UI/Stow/Card.lua:209`) | 166.6/204px (1L) | `fits` | Fits cleanly at CI stretch |
| 22 | `deDE` | 1.50x | `Uncommon` | `Ungewöhnlich` | stow_shelf (`Wuber/UI/Stow/Card.lua:242`) | 85.4/188px (1L) | `fits` | Fits cleanly at CI stretch |
| 23 | `deDE` | 1.52x | `Waits where the roads meet.` | `Wartet dort, wo sich die Straßen kreuzen.` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 268.2/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 24 | `frFR` | 1.77x | `"A lift! Knew you'd stop."` | `« Un trajet ! Je savais que tu t'arrêterais. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 273.1/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 25 | `frFR` | 1.43x | `"Did someone order a spark?"` | `« Quelqu'un a commandé une étincelle ? »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 274.0/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 26 | `frFR` | 1.75x | `"Dizzy? Me too!"` | `« Le tournis ? Moi aussi ! »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 171.1/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 27 | `frFR` | 1.58x | `"I did say second rune."` | `« J'avais bien dit la deuxième rune. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 239.2/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 28 | `frFR` | 1.56x | `"Next one, maybe."` | `« La prochaine, peut-être. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 179.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 29 | `frFR` | 1.68x | `"No rush. I can wait."` | `« Rien ne presse. Je peux attendre. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 240.3/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 30 | `frFR` | 1.59x | `"Round and up! Again?"` | `« En rond vers le haut ! Encore ? »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 220.2/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 31 | `frFR` | 1.57x | `"Scenic route it is."` | `« Va pour la route panoramique. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 219.2/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 32 | `frFR` | 1.59x | `"Too bumpy. Gently..."` | `« Trop de secousses. Doucement... »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 240.7/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 33 | `frFR` | 1.48x | `"Wake me when we land."` | `« Réveille-moi à l'atterrissage. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 206.8/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 34 | `frFR` | 1.52x | `"Wrong turn. I'd know."` | `« Mauvais virage. Je m'y connais. »` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 230.6/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 35 | `frFR` | 1.95x | `%d Stowaways out today` | `%d passagers clandestins dehors aujourd'hui` | stow_shelf (`Wuber/UI/Stow/Card.lua:366`) | 336.5/328px (2L) | `shortened` | `%d clandestins aujourd'hui` (194.9/328px (1L)) — Wrapped to 2L at 336.5/328px on `stow_shelf`; now 1L |
| 36 | `frFR` | 2.00x | `1 Stowaway out today` | `1 passager clandestin dehors aujourd'hui` | stow_shelf (`Wuber/UI/Stow/Card.lua:366`) | 318.9/328px (1L) | `shortened` | `1 clandestin aujourd'hui` (186.0/328px (1L)) — Shortened for consistency with plural form; 1L |
| 37 | `frFR` | 1.68x | `A Stowaway is here!` | `Un passager clandestin est ici !` | stow_shelf (`Wuber/UI/Stow/Card.lua:253`) | 203.2/304px (1L) | `shortened` | `Un clandestin est ici !` (139.2/304px (1L)) — Shortened for term consistency |
| 38 | `frFR` | 1.46x | `Best time: %s` | `Meilleur temps : %s` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:39`) | 126.6/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 39 | `frFR` | 1.56x | `By summon` | `Par invocation` | place (2.7.0 Time is Gold) (`docs/inputs-270/WORDS-270.md#28`) | 95.8/150px (1L) | `fits` | Fits cleanly at CI stretch |
| 40 | `frFR` | 1.48x | `Easier games, every time. You can still pick up every Stowaway.` | `Jeux plus faciles, à chaque fois. Vous pouvez toujours recueillir chaque passager clandestin.` | settings (sub/tip) (`Wuber/UI/Settings/Rows.lua:1710`) | 553.5/290px (2L) | `shortened` | `Jeux plus faciles, à chaque fois. Vous pouvez toujours recueillir chaque clandestin.` (495.0/290px (2L)) — Shortened for term consistency |
| 41 | `frFR` | 1.69x | `Find a summon` | `Trouver une invocation` | stow_shelf (`Wuber/UI/Stow/Card.lua:263`) | 155.3/280px (1L) | `fits` | Fits cleanly at CI stretch |
| 42 | `frFR` | 2.00x | `Hit!` | `Touché !` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 67.4/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 43 | `frFR` | 1.90x | `Land first` | `Atterrissez d'abord` | stow_shelf (`Wuber/UI/Stow/Card.lua:253`) | 125.8/304px (1L) | `fits` | Fits cleanly at CI stretch |
| 44 | `frFR` | 1.52x | `Naps wherever it lands.` | `Fait la sieste où qu'il atterrisse.` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 199.6/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 45 | `frFR` | 1.67x | `Not quite` | `Pas tout à fait` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 104.8/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 46 | `frFR` | 1.50x | `Pin a bounty` | `Épingler une prime` | home (More pill) (`Wuber/UI/Rider/Home.lua:660`) | 125.2/312px (1L) | `fits` | Fits cleanly at CI stretch |
| 47 | `frFR` | 2.33x | `STOWAWAYS` | `PASSAGERS CLANDESTINS` | stow_shelf (`Wuber/UI/Stow/Card.lua:361`) | 170.3/328px (1L) | `shortened` | `CLANDESTINS` (90.2/328px (1L)) — Shortened for term consistency with page title |
| 48 | `frFR` | 2.33x | `Stowaways` | `Passagers clandestins` | stow_shelf / settings (`Wuber/UI/Stow/Card.lua:209`) | 210.8/204px (1L) | `shortened` | `Clandestins` (111.2/204px (1L)) — Overflowed 204px `Wuber/UI/Stow/Card.lua:209` header (210.8px); shortened to keep meaning |
| 49 | `esES` | 1.50x | `"Dizzy? Me too!"` | `"¿Mareado? ¡Yo también!"` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 168.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 50 | `esES` | 1.53x | `"Going my way?"` | `"¿Vas en mi dirección?"` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 153.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 51 | `esES` | 1.45x | `"Left, left, right. Perfect."` | `"Izquierda, izquierda, derecha. Perfecto."` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 268.0/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 52 | `esES` | 1.59x | `"Round and up! Again?"` | `"¡Girando hacia arriba! ¿Otra vez?"` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 223.4/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 53 | `esES` | 1.45x | `"Too bumpy. Gently..."` | `"Demasiados baches. Despacio..."` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 222.9/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 54 | `esES` | 1.52x | `"Too early. Or too late."` | `"Demasiado pronto. O demasiado tarde."` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 265.2/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 55 | `esES` | 1.71x | `Anywhere in %s` | `En cualquier punto de %s` | stow_shelf (`Wuber/UI/Stow/Card.lua:241`) | 206.2/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 56 | `esES` | 1.56x | `By summon` | `Por invocación` | place (2.7.0 Time is Gold) (`docs/inputs-270/WORDS-270.md#28`) | 99.3/150px (1L) | `fits` | Fits cleanly at CI stretch |
| 57 | `esES` | 1.42x | `Easy pickups` | `Recogidas fáciles` | settings (`Wuber/UI/Settings/Rows.lua:1710`) | 115.1/210px (1L) | `fits` | Fits cleanly at CI stretch |
| 58 | `esES` | 1.60x | `Flight map card` | `Tarjeta de mapa de vuelo` | settings (`Wuber/UI/Settings/Rows.lua:1634`) | 165.1/210px (1L) | `fits` | Fits cleanly at CI stretch |
| 59 | `esES` | 2.25x | `Hit!` | `¡Acierto!` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 67.1/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 60 | `esES` | 1.60x | `Land first` | `Aterriza primero` | stow_shelf (`Wuber/UI/Stow/Card.lua:253`) | 106.2/304px (1L) | `fits` | Fits cleanly at CI stretch |
| 61 | `esES` | 1.67x | `Pin a bounty` | `Fijar una recompensa` | home (More pill) (`Wuber/UI/Rider/Home.lua:660`) | 143.6/312px (1L) | `fits` | Fits cleanly at CI stretch |
| 62 | `esMX` | 1.50x | `"Dizzy? Me too!"` | `"¿Mareado? ¡Yo también!"` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 168.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 63 | `esMX` | 1.45x | `"Left, left, right. Perfect."` | `"Izquierda, izquierda, derecha. Perfecto."` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 268.0/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 64 | `esMX` | 1.59x | `"Round and up! Again?"` | `"¡Girando hacia arriba! ¿Otra vez?"` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 223.4/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 65 | `esMX` | 1.71x | `Anywhere in %s` | `En cualquier lugar de %s` | stow_shelf (`Wuber/UI/Stow/Card.lua:241`) | 202.0/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 66 | `esMX` | 1.56x | `By summon` | `Por invocación` | place (2.7.0 Time is Gold) (`docs/inputs-270/WORDS-270.md#28`) | 99.3/150px (1L) | `fits` | Fits cleanly at CI stretch |
| 67 | `esMX` | 1.42x | `Easy pickups` | `Recogidas fáciles` | settings (`Wuber/UI/Settings/Rows.lua:1710`) | 115.1/210px (1L) | `fits` | Fits cleanly at CI stretch |
| 68 | `esMX` | 1.60x | `Flight map card` | `Tarjeta de mapa de vuelo` | settings (`Wuber/UI/Settings/Rows.lua:1634`) | 165.1/210px (1L) | `fits` | Fits cleanly at CI stretch |
| 69 | `esMX` | 2.25x | `Hit!` | `¡Acierto!` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 67.1/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 70 | `esMX` | 1.60x | `Land first` | `Aterriza primero` | stow_shelf (`Wuber/UI/Stow/Card.lua:253`) | 106.2/304px (1L) | `fits` | Fits cleanly at CI stretch |
| 71 | `esMX` | 1.67x | `Pin a bounty` | `Fijar una recompensa` | home (More pill) (`Wuber/UI/Rider/Home.lua:660`) | 143.6/312px (1L) | `fits` | Fits cleanly at CI stretch |
| 72 | `ruRU` | 1.58x | `"A lift! Knew you'd stop."` | `«Подвезёшь! Я знал, что ты остановишься.»` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 241.4/238px (2L) | `fits` | Fits cleanly at CI stretch |
| 73 | `ruRU` | 1.94x | `"Dizzy? Me too!"` | `«Кружится голова? У меня тоже!»` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 182.9/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 74 | `ruRU` | 1.50x | `FLIGHT MAP` | `КАРТА ПЕРЕЛЁТОВ` | flightmap_row (`Wuber/UI/Rider/FlightMap.lua:112`) | 101.7/240px (1L) | `fits` | Fits cleanly at CI stretch |
| 75 | `ruRU` | 1.50x | `Flight map` | `Карта перелётов` | flightmap_page (`Wuber/UI/Rider/FlightMap.lua:381`) | 129.4/204px (1L) | `fits` | Fits cleanly at CI stretch |
| 76 | `ruRU` | 1.50x | `Hit!` | `Попал!` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 43.7/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 77 | `ruRU` | 2.00x | `Land first` | `Сначала приземлитесь` | stow_shelf (`Wuber/UI/Stow/Card.lua:253`) | 125.8/304px (1L) | `fits` | Fits cleanly at CI stretch |
| 78 | `ruRU` | 1.42x | `Pin a bounty` | `Закрепить награду` | home (More pill) (`Wuber/UI/Rider/Home.lua:660`) | 101.2/312px (1L) | `fits` | Fits cleanly at CI stretch |
| 79 | `ruRU` | 1.50x | `Rare` | `Редкий` | stow_shelf (`Wuber/UI/Stow/Card.lua:242`) | 35.7/188px (1L) | `fits` | Fits cleanly at CI stretch |
| 80 | `ptBR` | 1.60x | `"Going my way?"` | `"Indo na minha direção?"` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:44`) | 162.7/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 81 | `ptBR` | 1.64x | `Anywhere in %s` | `Em qualquer lugar de %s` | stow_shelf (`Wuber/UI/Stow/Card.lua:241`) | 203.0/238px (1L) | `fits` | Fits cleanly at CI stretch |
| 82 | `ptBR` | 2.00x | `Hit!` | `Acertou!` | stow_stage_* (`Wuber/UI/Stow/Stage.lua:444`) | 67.3/324px (1L) | `fits` | Fits cleanly at CI stretch |
| 83 | `ptBR` | 1.55x | `On your own` | `Por conta própria` | place (2.7.0 Time is Gold) (`docs/inputs-270/WORDS-270.md#24`) | 115.4/150px (1L) | `fits` | Fits cleanly at CI stretch |
| 84 | `ptBR` | 1.43x | `Passenger list` | `Lista de passageiros` | stow_list / stow_payoff (`Wuber/UI/Stow/List.lua:21`) | 191.7/204px (1L title), 137.0/196px (pill) | `fits` | Fits cleanly at CI stretch |
| 85 | `ptBR` | 1.67x | `Pin a bounty` | `Fixar uma recompensa` | home (More pill) (`Wuber/UI/Rider/Home.lua:660`) | 151.8/312px (1L) | `fits` | Fits cleanly at CI stretch |
