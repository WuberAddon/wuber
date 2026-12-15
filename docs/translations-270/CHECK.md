# Wuber 2.7.0 Translations Check (L1)

Pre-built translations for Wuber 2.7.0 across all 9 non-English locales (`deDE`, `frFR`, `esES`, `esMX`, `ruRU`, `koKR`, `zhCN`, `zhTW`, `ptBR`), ready to merge into `Wuber/Locales/*.lua` once feature branches land.

## Key Coverage

- **Source 1:** `origin/claude/270-google-inputs:docs/inputs-270/WORDS-270.md` (all 115 rows accounted for):
  - **106** unique UI keys from the `My line` column (rows 1–103 and 105–108; row 52 shares the same key as row 19). Includes the 5 existing keys copied verbatim from `Wuber/Locales/*.lua` (`Pin a bounty`, `My time is worth`, `Not in combat.`, `Nice one!`, `Exit the game completely and start it again once: this update adds new files.`).
  - **3** builder-note twin/singular keys: `Fly to %s: %s` (#25 timed flight twin), `Flight map %d of %d · 1 Stowaway out today` (#8 singular), `1 Stowaway out today` (#50 singular).
  - **2** Russian `plural few:` (2–4) keys in `ruRU.lua`: `plural few: Flight map %d of %d · %d Stowaways out today` and `plural few: %d Stowaways out today`.
  - **13** approved-14-Dec fallback keys for the 15 suggested-change rows (so whichever wording the maintainer picks is already translated).
  - **Skipped (per `WORDS-270.md`):** row 104 (27 place names, kept in English in every language today) and rows 109–115 (7 English-only changelog/release text lines).
- **Source 2:** `origin/claude/270-google-inputs:docs/inputs-270/STOWAWAYS-WORLD-270.md` section 1:
  - **40** unique keys (8 creature bios + 16 picked-up lines + 16 miss lines). The 16 spare lines for the alternate games are excluded per section 1 ("not for translation now").
- **Total:** **162** keys in 8 locales + **164** keys in `ruRU.lua` = **1,460** verified translations.

## Terminology & Notes

- Followed existing `Wuber/Locales/*.lua` terminology and `origin/google/270-locales:docs/reviews/TRANSLATION-REVIEW-265.md` findings (no verbatim English, consistent `ё` in `ruRU`, masculine `o Wuber` in `ptBR`, `傳送` in `zhTW`).
- **Stowaway / Stowaways terms:** `deDE` Blinder Passagier / Blinde Passagiere, `frFR` Passager clandestin / Passagers clandestins, `esES`/`esMX` Polizón / Polizones, `ptBR` Clandestino / Clandestinos, `ruRU` Безбилетник / Безбилетники, `koKR` 밀항자, `zhCN` 偷渡客, `zhTW` 偷渡客.
- **Official game names / Blizzard UI source:** Checked Blizzard UI source (`_blizzard-ui-1.60.1.71037`, enUS UI source). The 8 Stowaway creature names stay in English per `WORDS-270.md`, and slash commands / town examples (`/wuber tanaris`, `/ride booty bay` in #103) stay in English per `WORDS-270.md` #104 (marked in comments in every locale file).

## Command & Output

```sh
lua5.1 docs/translations-270/check.lua
```

```text
OK   [deDE]: 162 keys verified, 0 errors, 23 entries >1.4x
OK   [frFR]: 162 keys verified, 0 errors, 25 entries >1.4x
OK   [esES]: 162 keys verified, 0 errors, 13 entries >1.4x
OK   [esMX]: 162 keys verified, 0 errors, 10 entries >1.4x
OK   [ruRU]: 164 keys verified, 0 errors, 8 entries >1.4x
OK   [koKR]: 162 keys verified, 0 errors, 0 entries >1.4x
OK   [zhCN]: 162 keys verified, 0 errors, 0 entries >1.4x
OK   [zhTW]: 162 keys verified, 0 errors, 0 entries >1.4x
OK   [ptBR]: 162 keys verified, 0 errors, 6 entries >1.4x

SUMMARY: 9 locales, 1460 total entries checked, 0 errors, 85 entries >1.4x

ENTRIES >1.4x (UTF-8 char length vs English):
  [deDE] (23):
    - 1.42x (17/12) [WORDS-270 #20] "Pin a bounty" => "Kopfgeld anheften"
    - 1.45x (16/11) [WORDS-270 #24] "On your own" => "Auf eigene Faust"
    - 1.67x (15/9) [WORDS-270 #28] "By summon" => "Per Beschwörung"
    - 1.89x (17/9) [WORDS-270 #45] "Stowaways" => "Blinde Passagiere"
    - 1.50x (18/12) [WORDS-270 #47] "Easy pickups" => "Leichtes Mitnehmen"
    - 1.89x (17/9) [WORDS-270 #49] "STOWAWAYS" => "BLINDE PASSAGIERE"
    - 1.64x (36/22) [WORDS-270 #50] "%d Stowaways out today" => "%d Blinde Passagiere heute unterwegs"
    - 1.63x (31/19) [WORDS-270 #53] "A Stowaway is here!" => "Hier ist ein Blinder Passagier!"
    - 1.50x (12/8) [WORDS-270 #65] "Uncommon" => "Ungewöhnlich"
    - 1.50x (6/4) [WORDS-270 #66] "Rare" => "Selten"
    - 1.41x (24/17) [WORDS-270 #77] "Click to carry on" => "Klicken zum Weitermachen"
    - 1.50x (18/12) [WORDS-270 #79] "Clean pickup" => "Sauber mitgenommen"
    - 1.52x (41/27) [WORDS-270 #88] "Waits where the roads meet." => "Wartet dort, wo sich die Straßen kreuzen."
    - 1.48x (34/23) [WORDS-270 #93] "Naps wherever it lands." => "Schläft überall ein, wo es landet."
    - 1.55x (34/22) [WORDS-270 #98] "\"You missed the turn.\"" => "„Du hast die Abzweigung verpasst.“"
    - 1.43x (30/21) [WORDS-270 #100] "\"Scenic route it is.\"" => "„Dann eben die Panoramaroute.“"
    - 1.41x (24/17) [WORDS-270 #102] "\"What day is it?\"" => "„Welcher Tag ist heute?“"
    - 1.75x (35/20) [WORDS-270 #50 singular] "1 Stowaway out today" => "1 Blinder Passagier heute unterwegs"
    - 2.00x (8/4) [WORDS-270 #72 approved-14Dec] "Hit!" => "Treffer!"
    - 1.85x (48/26) [STOWAWAYS-WORLD-270 Hitch picked up #1] "\"A lift! Knew you'd stop.\"" => "„Eine Mitfahrgelegenheit! Wusste, du hältst an.“"
    - 1.50x (27/18) [STOWAWAYS-WORLD-270 Hitch miss #2] "\"Next one, maybe.\"" => "„Vielleicht beim nächsten.“"
    - 1.52x (35/23) [STOWAWAYS-WORLD-270 Shortcut miss #2] "\"Wrong turn. I'd know.\"" => "„Falsch abgebogen. Ich merk sowas.“"
    - 1.50x (24/16) [STOWAWAYS-WORLD-270 Roundabout miss #2] "\"Dizzy? Me too!\"" => "„Schwindelig? Mir auch!“"
  [frFR] (25):
    - 1.50x (18/12) [WORDS-270 #20] "Pin a bounty" => "Épingler une prime"
    - 1.56x (14/9) [WORDS-270 #28] "By summon" => "Par invocation"
    - 2.33x (21/9) [WORDS-270 #45] "Stowaways" => "Passagers clandestins"
    - 1.48x (93/63) [WORDS-270 #48] "Easier games, every time. You can still pick up every Stowaway." => "Jeux plus faciles, à chaque fois. Vous pouvez toujours recueillir chaque passager clandestin."
    - 2.33x (21/9) [WORDS-270 #49] "STOWAWAYS" => "PASSAGERS CLANDESTINS"
    - 1.95x (43/22) [WORDS-270 #50] "%d Stowaways out today" => "%d passagers clandestins dehors aujourd'hui"
    - 1.68x (32/19) [WORDS-270 #53] "A Stowaway is here!" => "Un passager clandestin est ici !"
    - 1.90x (19/10) [WORDS-270 #59] "Land first" => "Atterrissez d'abord"
    - 1.67x (15/9) [WORDS-270 #74] "Not quite" => "Pas tout à fait"
    - 1.46x (19/13) [WORDS-270 #80] "Best time: %s" => "Meilleur temps : %s"
    - 1.52x (35/23) [WORDS-270 #93] "Naps wherever it lands." => "Fait la sieste où qu'il atterrisse."
    - 1.43x (40/28) [WORDS-270 #95] "\"Did someone order a spark?\"" => "« Quelqu'un a commandé une étincelle ? »"
    - 1.57x (33/21) [WORDS-270 #100] "\"Scenic route it is.\"" => "« Va pour la route panoramique. »"
    - 2.00x (40/20) [WORDS-270 #50 singular] "1 Stowaway out today" => "1 passager clandestin dehors aujourd'hui"
    - 1.69x (22/13) [WORDS-270 #19 approved-14Dec] "Find a summon" => "Trouver une invocation"
    - 2.00x (8/4) [WORDS-270 #72 approved-14Dec] "Hit!" => "Touché !"
    - 1.77x (46/26) [STOWAWAYS-WORLD-270 Hitch picked up #1] "\"A lift! Knew you'd stop.\"" => "« Un trajet ! Je savais que tu t'arrêterais. »"
    - 1.68x (37/22) [STOWAWAYS-WORLD-270 Hitch miss #1] "\"No rush. I can wait.\"" => "« Rien ne presse. Je peux attendre. »"
    - 1.56x (28/18) [STOWAWAYS-WORLD-270 Hitch miss #2] "\"Next one, maybe.\"" => "« La prochaine, peut-être. »"
    - 1.52x (35/23) [STOWAWAYS-WORLD-270 Shortcut miss #2] "\"Wrong turn. I'd know.\"" => "« Mauvais virage. Je m'y connais. »"
    - 1.58x (38/24) [STOWAWAYS-WORLD-270 Backseat miss #2] "\"I did say second rune.\"" => "« J'avais bien dit la deuxième rune. »"
    - 1.59x (35/22) [STOWAWAYS-WORLD-270 Roundabout picked up #2] "\"Round and up! Again?\"" => "« En rond vers le haut ! Encore ? »"
    - 1.75x (28/16) [STOWAWAYS-WORLD-270 Roundabout miss #2] "\"Dizzy? Me too!\"" => "« Le tournis ? Moi aussi ! »"
    - 1.48x (34/23) [STOWAWAYS-WORLD-270 Layover picked up #2] "\"Wake me when we land.\"" => "« Réveille-moi à l'atterrissage. »"
    - 1.59x (35/22) [STOWAWAYS-WORLD-270 Layover miss #2] "\"Too bumpy. Gently...\"" => "« Trop de secousses. Doucement... »"
  [esES] (13):
    - 1.67x (20/12) [WORDS-270 #20] "Pin a bounty" => "Fijar una recompensa"
    - 1.56x (14/9) [WORDS-270 #28] "By summon" => "Por invocación"
    - 1.60x (24/15) [WORDS-270 #43] "Flight map card" => "Tarjeta de mapa de vuelo"
    - 1.42x (17/12) [WORDS-270 #47] "Easy pickups" => "Recogidas fáciles"
    - 1.71x (24/14) [WORDS-270 #56] "Anywhere in %s" => "En cualquier punto de %s"
    - 1.60x (16/10) [WORDS-270 #59] "Land first" => "Aterriza primero"
    - 1.53x (23/15) [WORDS-270 #96] "\"Going my way?\"" => "\"¿Vas en mi dirección?\""
    - 2.25x (9/4) [WORDS-270 #72 approved-14Dec] "Hit!" => "¡Acierto!"
    - 1.45x (42/29) [STOWAWAYS-WORLD-270 Backseat picked up #2] "\"Left, left, right. Perfect.\"" => "\"Izquierda, izquierda, derecha. Perfecto.\""
    - 1.59x (35/22) [STOWAWAYS-WORLD-270 Roundabout picked up #2] "\"Round and up! Again?\"" => "\"¡Girando hacia arriba! ¿Otra vez?\""
    - 1.50x (24/16) [STOWAWAYS-WORLD-270 Roundabout miss #2] "\"Dizzy? Me too!\"" => "\"¿Mareado? ¡Yo también!\""
    - 1.45x (32/22) [STOWAWAYS-WORLD-270 Layover miss #2] "\"Too bumpy. Gently...\"" => "\"Demasiados baches. Despacio...\""
    - 1.52x (38/25) [STOWAWAYS-WORLD-270 Jetlag miss #2] "\"Too early. Or too late.\"" => "\"Demasiado pronto. O demasiado tarde.\""
  [esMX] (10):
    - 1.67x (20/12) [WORDS-270 #20] "Pin a bounty" => "Fijar una recompensa"
    - 1.56x (14/9) [WORDS-270 #28] "By summon" => "Por invocación"
    - 1.60x (24/15) [WORDS-270 #43] "Flight map card" => "Tarjeta de mapa de vuelo"
    - 1.42x (17/12) [WORDS-270 #47] "Easy pickups" => "Recogidas fáciles"
    - 1.71x (24/14) [WORDS-270 #56] "Anywhere in %s" => "En cualquier lugar de %s"
    - 1.60x (16/10) [WORDS-270 #59] "Land first" => "Aterriza primero"
    - 2.25x (9/4) [WORDS-270 #72 approved-14Dec] "Hit!" => "¡Acierto!"
    - 1.45x (42/29) [STOWAWAYS-WORLD-270 Backseat picked up #2] "\"Left, left, right. Perfect.\"" => "\"Izquierda, izquierda, derecha. Perfecto.\""
    - 1.59x (35/22) [STOWAWAYS-WORLD-270 Roundabout picked up #2] "\"Round and up! Again?\"" => "\"¡Girando hacia arriba! ¿Otra vez?\""
    - 1.50x (24/16) [STOWAWAYS-WORLD-270 Roundabout miss #2] "\"Dizzy? Me too!\"" => "\"¿Mareado? ¡Yo también!\""
  [ruRU] (8):
    - 1.50x (15/10) [WORDS-270 #1] "FLIGHT MAP" => "КАРТА ПЕРЕЛЁТОВ"
    - 1.50x (15/10) [WORDS-270 #11] "Flight map" => "Карта перелётов"
    - 1.42x (17/12) [WORDS-270 #20] "Pin a bounty" => "Закрепить награду"
    - 2.00x (20/10) [WORDS-270 #59] "Land first" => "Сначала приземлитесь"
    - 1.50x (6/4) [WORDS-270 #66] "Rare" => "Редкий"
    - 1.50x (6/4) [WORDS-270 #72 approved-14Dec] "Hit!" => "Попал!"
    - 1.58x (41/26) [STOWAWAYS-WORLD-270 Hitch picked up #1] "\"A lift! Knew you'd stop.\"" => "«Подвезёшь! Я знал, что ты остановишься.»"
    - 1.94x (31/16) [STOWAWAYS-WORLD-270 Roundabout miss #2] "\"Dizzy? Me too!\"" => "«Кружится голова? У меня тоже!»"
  [ptBR] (6):
    - 1.67x (20/12) [WORDS-270 #20] "Pin a bounty" => "Fixar uma recompensa"
    - 1.55x (17/11) [WORDS-270 #24] "On your own" => "Por conta própria"
    - 1.64x (23/14) [WORDS-270 #56] "Anywhere in %s" => "Em qualquer lugar de %s"
    - 1.43x (20/14) [WORDS-270 #82] "Passenger list" => "Lista de passageiros"
    - 1.60x (24/15) [WORDS-270 #96] "\"Going my way?\"" => "\"Indo na minha direção?\""
    - 2.00x (8/4) [WORDS-270 #72 approved-14Dec] "Hit!" => "Acertou!"
```
