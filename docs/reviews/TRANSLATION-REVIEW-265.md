# Translation review, 2.6.4 to 2.6.5: what was done

A nine-language read of every locale value added or changed between 2.6.4 and 2.6.5 was written first as a report. This copy keeps the outcome against main on 15 Dec 2026. The English text is the reference; no placeholder (%s, %d) was found wrong in any of the 488 entries read.

## Fixed (edits of existing keys only, no sync)

- The two 2.6.5 What's New bullets ("New effects for every ride..." and "Riders find drivers faster and more reliably...") were still the English text in all nine files; they are now translated in each language (18 entries).
- deDE: "geholfene Fahrgäste" is not German; it now reads "unterstützte Fahrgäste", and the Pioneer Driver progress keeps the word "Fahrer".
- frFR: "progression Pionnier" is now "progression Chauffeur pionnier", the word used everywhere else; "Portal clickers" keeps "de portail".
- esES: "Sigue probando" (keeps testing) is now "Sigue intentando" (keeps trying).
- ptBR: "com a Wuber" is now "com o Wuber", as in 230 other lines (Wuber is masculine in this file).
- zhCN and zhTW: "first shift" is "首个班次" (the word used on the shift card), "Portal clickers" and "clicker request toasts" keep their words, and zhCN "Bounty offers" keeps "报价" as zhTW does.
- ruRU: "отчет", "имен" and "еще" are written with "ё" like the lines next to them.
- koKR: "tonight" in "Riders you've helped" is "오늘 밤", as in the other Tonight lines.

## Looked at and left alone

- Length-only remarks on short labels ("Set goal", "Tonight: off", "Tonight: %s", "Can't send", "See how", "Issue coupon", "Taller lists show more rows."): the text fit check and the layout check pass for every language, so no line was cut or overflowing, and the shorter proposals read worse than the current text. Revisit only if the layout check starts failing on one of them.
- deDE "Melden, falls Fahrgäste warten", ruRU "не возите", zhTW "發送" against "傳送": style preferences, no error.
- esES and esMX "%s necesita un clicker": the files mix "clicker", "clics" and "ayudante de portal" already; changing one line would not fix that. A single pass over the term is the right fix.
- esMX "sin unir: %s": the proposal "sin unirse" is an infinitive and does not read better; "no unido" would need to know what %s is. Left until someone who reads Spanish confirms the wording.
