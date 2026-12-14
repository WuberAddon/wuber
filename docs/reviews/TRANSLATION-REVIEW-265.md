# Translation Review: v2.6.4 to v2.6.5

Report-only audit of every locale value added or changed between `v2.6.4` and `v2.6.5` across all nine non-English locales (`deDE`, `frFR`, `esES`, `esMX`, `ruRU`, `koKR`, `zhCN`, `zhTW`, `ptBR`). No locale files were modified.

## Source Command

```sh
git diff v2.6.4 v2.6.5 -- Wuber/Locales
```

## Summary

- **Entries reviewed:** 488 added or changed locale entries across 9 languages (61 unique English keys; each changed key appears once in its language table below).
- **Findings:** 56 total (27 high confidence, 10 medium confidence, 19 low confidence).
- **Placeholder check (`%s`, `%d`, `%%`, order & count):** 0 mismatches across all 488 entries.
- **Top systemic issue (18 high-confidence entries):** The two v2.6.5 What's New bullet strings (`New effects for every ride...` and `Riders find drivers faster and more reliably...`) were added as verbatim English in all 9 locale files.
- **Other high-confidence issues:**
  - `deDE`: ungrammatical passive participle `geholfene Fahrgäste` and dropped `Fahrer` in `Pionier-Fortschritt`.
  - `frFR`: `Set goal` (`Définir l'objectif`, 2.25x English length) expands the Earnings goal pill and crowds `Tonight: off` on the same row.
  - `esES` / `esMX` / `ptBR` / `ruRU`: `Tonight: off` (and `ruRU` `Tonight: %s`) are 1.73x-1.92x English length on the tight Earnings goal row (with gender disagreement in `esMX` and `ptBR`).
  - `esMX`: `not joined: %s` -> `sin unir: %s` omits reflexive `se` (`sin unirse: %s`).
  - `ptBR`: `Thanks for riding with Wuber` uses feminine `com a Wuber`, contradicting masculine `o Wuber` / `do Wuber` everywhere else in `ptBR`.

## Established Terminology Baseline

Terms audited for consistency against existing entries in each `Wuber/Locales/<locale>.lua` file:

| Locale | driver | rider | summon | portal | crew | clicker | shift | fare | tip |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `deDE` | Fahrer | Fahrgast / Fahrgäste | Beschwören / Beschwörung | Portal | Crew | Klicker | Schicht | Fahrpreis | Trinkgeld |
| `frFR` | Chauffeur | Passager | Invocation | Portail | Équipe | Cliqueur | Service | Tarif | Pourboire |
| `esES` | Conductor | Pasajero | Invocar / Invocación | Portal | Equipo | Clics / ayudante de portal (mixed) | Turno | Tarifa | Propina |
| `esMX` | Conductor | Pasajero | Invocar / Invocación | Portal | Equipo | Clics / ayudante de portal (mixed) | Turno | Tarifa | Propina |
| `ruRU` | Водитель | Пассажир | Призыв | Портал | Команда | Кликер / помощник | Смена | Тариф | Чаевые |
| `koKR` | 기사 | 승객 | 소환 | 차원문 | 크루 | 도우미 / 클릭 도우미 | 근무 | 요금 | 팁 |
| `zhCN` | 司机 | 乘客 | 召唤 | 传送门 | 车队 | 点击者 | 班次 | 车费 | 小费 |
| `zhTW` | 司機 | 乘客 | 召喚 | 傳送門 | 車隊 | 點擊者 | 班次 / 輪班 | 車資 | 小費 |
| `ptBR` | Motorista | Passageiro | Evocar / Evocação | Portal | Equipe | Cliques / clicador | Turno | Tarifa | Gorjeta |

## deDE (54 keys, 5 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | Kein Senden | None | — | — |
| Can't send right now | Senden gerade nicht möglich | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber kann gerade keine Nachrichten senden. Es versucht es weiter; Anzeigen von Fahrern im Chat erscheinen weiterhin. | None | — | — |
| Bounty offers: Wuber can't send messages right now. | Kopfgeld-Angebote: Wuber kann gerade keine Nachrichten senden. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber kann noch keine Nachrichten senden. Es versucht es von selbst weiter. | None | — | — |
| Open my shift | Schicht öffnen | None | — | — |
| Drivers wanted: %s. Nobody is open there. | Fahrer gesucht: %s. Dort ist niemand offen. | None | — | — |
| and %d more | und %d weitere | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | Fahrer gesucht: %d Fahrgäste fragten an, niemand ist offen. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d Fahrgäste suchen eine Fahrt. Niemand ist offen. | None | — | — |
| Open up | Öffnen | None | — | — |
| See how | Ansehen | None | — | — |
| Tell me when riders are waiting | Melden, falls Fahrgäste warten | Slightly ambiguous wording: 'Melden' can read as 'Report' rather than 'Notify me'. | Hinweis, wenn Fahrgäste warten | medium |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | Wenn du nicht fährst und mindestens zwei Fahrgäste dort warten, wo kein Fahrer offen ist, erscheint ein goldener Punkt am Minikartenknopf und am Reiter „Fahren“ sowie höchstens ein Hinweis alle 2 Stunden (zweimal am Tag), nie im Kampf oder in einer Instanz. Aus: kein Punkt und kein Hinweis. | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber kann gerade keine Nachrichten senden, daher sehen Fahrgäste dich vielleicht nicht. Deine Anzeigen im Chat funktionieren weiterhin. | None | — | — |
| Wuber can't send messages right now. | Wuber kann gerade keine Nachrichten senden. | None | — | — |
| Wuber channel (optional) | Wuber-Kanal (optional) | None | — | — |
| Chat channel slots free: %d of 3 wanted | Freie Chatkanalplätze: %d von 3 gewünschten | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Wuber läuft am besten mit 3 freien Chatkanalplätzen. Gerade frei: %d. Verlasse einen Kanal, den du nicht nutzt (gib /leave und seine Nummer ein), damit Neues von Fahrern schneller ankommt. | None | — | — |
| not joined: %s | nicht beigetreten: %s | None | — | — |
| New drivers see their first shift in five steps, plus ten driving medals, riders helped, Pioneer Driver progress, and remembered realm type in Settings. | Neue Fahrer sehen ihre erste Schicht in fünf Schritten, dazu zehn Fahrmedaillen, geholfene Fahrgäste, Pionier-Fortschritt und den gemerkten Realmtyp in den Einstellungen. | Grammar & term inconsistency: 'geholfene Fahrgäste' is ungrammatical (dative verb 'helfen' cannot form passive participle); 'Pionier-Fortschritt' drops 'Fahrer' from established 'Pionier-Fahrer'. | Neue Fahrer sehen ihre erste Schicht in fünf Schritten, dazu zehn Fahrmedaillen, unterstützte Fahrgäste, Pionier-Fahrer-Fortschritt und den gemerkten Realmtyp in den Einstellungen. | high |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | Portal-Klicker erhalten ihren Klickzähler, eine Schicht-Zusammenfassung, Klicker-Hinweise und eine Bleiben-Option zwischen Portalen, während Fahrgäste offene Fahrer schneller sehen. | None | — | — |
| Goal reached | Ziel erreicht | None | — | — |
| Thanks for riding with Wuber | Danke, dass du mit Wuber gefahren bist | None | — | — |
| Set goal | Ziel setzen | None | — | — |
| Tonight's goal | Ziel für heute | None | — | — |
| Tonight: %s | Heute: %s | None | — | — |
| Tonight: off | Heute: aus | None | — | — |
| Cleared the unsure-requests list. | Liste unsicherer Anfragen geleert. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | Kopiere dies (Alles auswählen, Strg+C), um Beispiele zu teilen. Wuber sendet nichts; Spielernamen sind durch <name> ersetzt. | None | — | — |
| No unsure requests recorded yet. | Noch keine unsicheren Anfragen gespeichert. | None | — | — |
| Requests Wuber was unsure about | Anfragen, bei denen Wuber unsicher war | None | — | — |
| Type /wuber improve clear to empty this list. | Tippe /wuber improve clear, um diese Liste zu leeren. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport: ein Netzwerkbericht zum Kopieren und Teilen (nur Zahlen, keine Namen) | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | Wie Wubers Nachrichten in dieser Sitzung liefen, nur als Zahlen: keine Spielernamen. Wuber sendet das nie irgendwohin. Kopiere es und füge es ein, wo du willst, zum Beispiel im Wuber-Discord, um Wuber schneller zu machen. | None | — | — |
| Network report | Netzwerkbericht | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | Noch nichts zu berichten. Spiele etwas länger und versuche es dann erneut. | None | — | — |
| Coupon available | Coupon verfügbar | None | — | — |
| Coupon redeemed | Coupon eingelöst | None | — | — |
| Issue coupon | Coupon ausstellen | Length (17 vs 12 EN, 1.42x) on a pill button; fits wide pill (168 px) but tight in compact contexts. | Coupon ausgeben | low |
| Marks this summon paid at no charge | Markiert diese Beschwörung ohne Gebühr als bezahlt | None | — | — |
| One complimentary future summon | Eine künftige Beschwörung ohne Gebühr | None | — | — |
| Redeem coupon | Coupon einlösen | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | Auf diesem Account für deine Hexenmeister gespeichert. Wird nie an andere gesendet. | None | — | — |
| Normal | Normal | None | — | — |
| Not enough room for Tall. | Nicht genug Platz für Hoch. | None | — | — |
| Size %d%% · tall | Größe %d%% · hoch | None | — | — |
| Tall | Hoch | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | Hoch macht das Fenster höher, damit Listen mehr Zeilen zeigen, passend zur Bildschirmhöhe. | None | — | — |
| Taller lists show more rows. | Höhere Listen zeigen mehr Zeilen. | None | — | — |
| Window height | Fensterhöhe | None | — | — |
| Window height changes after combat | Fensterhöhe ändert sich nach dem Kampf | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | Neue Effekte für jede Fahrt: eine neue Portalöffnung, hochgebeamte Fahrgäste, ein „Danke“-Moment und goldene Effekte für Gründer. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | Fahrgäste finden Fahrer schneller und zuverlässiger: Wuber nutzt zuerst den Kanal deiner Fraktion und weicht auf Flüstern aus, wenn Kanäle ausfallen. | high |

## frFR (54 keys, 11 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | Envoi impossible | Too long for map chip (16 vs 10 EN, 1.60x) in HomeMap. | Envoi bloqué | medium |
| Can't send right now | Impossible d'envoyer pour le moment | Long for toast (35 vs 20 EN, 1.75x). | Envoi impossible pour l'instant | low |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber ne peut rien envoyer pour l'instant. Il réessaie ; les annonces des chauffeurs restent dans le chat. | None | — | — |
| Bounty offers: Wuber can't send messages right now. | Offres de prime : Wuber ne peut pas envoyer de messages pour le moment. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber ne peut pas encore envoyer de messages. Il continue d'essayer tout seul. | None | — | — |
| Open my shift | Prendre service | None | — | — |
| Drivers wanted: %s. Nobody is open there. | Chauffeurs recherchés : %s. Personne n'est ouvert là-bas. | None | — | — |
| and %d more | et %d de plus | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | Chauffeurs recherchés : %d passagers ont demandé, personne n'est ouvert. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d passagers cherchent une course. Personne n'est ouvert. | None | — | — |
| Open up | Ouvrir | None | — | — |
| See how | Voir comment | Long for toast action pill (12 vs 7 EN, 1.71x) alongside 'Pas maintenant'. | Comment ? | low |
| Tell me when riders are waiting | Alerte : passagers en attente | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | Quand vous ne conduisez pas et qu'au moins deux passagers attendent là où aucun chauffeur n'est ouvert, affiche un point doré sur le bouton de la minicarte et l'onglet Conduire, et au plus une note toutes les 2 heures (deux fois par jour), jamais en combat ni en instance. Désactivé : ni point ni note. | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber ne peut pas envoyer de messages pour le moment, les passagers risquent donc de ne pas vous voir. Vos annonces dans le chat fonctionnent toujours. | None | — | — |
| Wuber can't send messages right now. | Wuber ne peut pas envoyer de messages pour le moment. | None | — | — |
| Wuber channel (optional) | Canal Wuber (facultatif) | None | — | — |
| Chat channel slots free: %d of 3 wanted | Emplacements de canal libres : %d sur 3 souhaités | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Wuber fonctionne mieux avec 3 emplacements de canal de discussion libres. Libres en ce moment : %d. Quittez un canal que vous n'utilisez pas (tapez /leave puis son numéro) pour recevoir plus vite les nouvelles des chauffeurs. | None | — | — |
| not joined: %s | non rejoint : %s | None | — | — |
| New drivers see their first shift in five steps, plus ten driving medals, riders helped, Pioneer Driver progress, and remembered realm type in Settings. | Les nouveaux chauffeurs voient leur premier service en cinq étapes, plus dix médailles de conduite, les passagers aidés, la progression Pionnier et le type de royaume mémorisé dans les réglages. | Term inconsistency: 'progression Pionnier' drops 'Chauffeur' from established 'Chauffeur pionnier'. | Les nouveaux chauffeurs voient leur premier service en cinq étapes, plus dix médailles de conduite, les passagers aidés, la progression Chauffeur pionnier et le type de royaume mémorisé dans les réglages. | medium |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | Les cliqueurs obtiennent leur compteur de clics, une carte de fin de service, des alertes de besoin de cliqueurs et l'option Rester entre les portails, et les passagers voient plus vite les chauffeurs ouverts. | Minor omission: 'Les cliqueurs' omits 'de portail' from 'Portal clickers'. | Les cliqueurs de portail obtiennent leur compteur de clics, une carte de fin de service, des alertes de besoin de cliqueurs et l'option Rester entre les portails, et les passagers voient plus vite les chauffeurs ouverts. | low |
| Goal reached | Objectif atteint | None | — | — |
| Thanks for riding with Wuber | Merci d'avoir voyagé avec Wuber | None | — | — |
| Set goal | Définir l'objectif | Too long for Earnings goal pill (18 vs 8 EN, 2.25x); expands button up to 148 px and squeezes 'Tonight: off' on the same row. | Fixer objectif | high |
| Tonight's goal | Objectif de ce soir | None | — | — |
| Tonight: %s | Ce soir : %s | None | — | — |
| Tonight: off | Ce soir : désactivé | Long for Earnings goal row (19 vs 12 EN, 1.58x) beside 'Set goal' pill. | Ce soir : arrêt | medium |
| Cleared the unsure-requests list. | Liste des demandes incertaines vidée. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | Copiez ceci (Tout sélectionner, Ctrl+C) pour partager des exemples. Wuber n'envoie rien ; les noms des joueurs sont remplacés par <name>. | None | — | — |
| No unsure requests recorded yet. | Aucune demande incertaine enregistrée pour le moment. | None | — | — |
| Requests Wuber was unsure about | Demandes dont Wuber n'était pas sûr | None | — | — |
| Type /wuber improve clear to empty this list. | Tapez /wuber improve clear pour vider cette liste. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport : un rapport réseau à copier et partager (des chiffres seulement, aucun nom) | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | Le parcours des messages de Wuber pendant cette session, en chiffres seulement : aucun nom de joueur. Wuber n'envoie jamais ceci où que ce soit. Copiez-le et collez-le où vous voulez, par exemple sur le Discord de Wuber, pour aider à rendre Wuber plus rapide. | None | — | — |
| Network report | Rapport réseau | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | Rien à signaler pour l'instant. Jouez encore un peu, puis réessayez. | None | — | — |
| Coupon available | Coupon disponible | None | — | — |
| Coupon redeemed | Coupon utilisé | None | — | — |
| Issue coupon | Émettre un coupon | Inconsistent article vs 'Utiliser coupon' (17 vs 12 EN, 1.42x). | Émettre coupon | low |
| Marks this summon paid at no charge | Marque cette invocation comme payée, sans frais | None | — | — |
| One complimentary future summon | Une future invocation sans frais | None | — | — |
| Redeem coupon | Utiliser coupon | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | Enregistré sur ce compte pour vos démonistes. Jamais envoyé aux autres joueurs. | None | — | — |
| Normal | Normal | None | — | — |
| Not enough room for Tall. | Pas assez de place pour Haut. | None | — | — |
| Size %d%% · tall | Taille %d %% · haut | None | — | — |
| Tall | Haut | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | Haut agrandit la fenêtre en hauteur pour afficher plus de lignes dans les listes, selon votre écran. | None | — | — |
| Taller lists show more rows. | Les listes plus hautes montrent plus de lignes. | Long for Settings row subtitle (47 vs 28 EN, 1.68x). | Plus de lignes affichées dans les listes. | low |
| Window height | Hauteur de fenêtre | None | — | — |
| Window height changes after combat | La hauteur change après le combat | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | Nouveaux effets pour chaque course : nouvelle ouverture de portail, passagers téléportés, moment de remerciement et effets dorés pour les Fondateurs. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | Les passagers trouvent des chauffeurs plus vite et plus sûrement : Wuber utilise d'abord le canal de votre faction et continue par chuchotement si les canaux échouent. | high |

## esES (54 keys, 7 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | Sin envío | None | — | — |
| Can't send right now | No se puede enviar ahora mismo | Long for toast (30 vs 20 EN, 1.50x). | No se puede enviar ahora | low |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber no puede enviar mensajes ahora mismo. Sigue probando; los anuncios de conductores aún salen en el chat. | Slight meaning nuance: 'Sigue probando' reads as 'keeps testing' rather than 'keeps trying' (cf. esMX 'Sigue intentando'). | Wuber no puede enviar mensajes ahora mismo. Sigue intentando; los anuncios de conductores aún salen en el chat. | medium |
| Bounty offers: Wuber can't send messages right now. | Ofertas de recompensa: Wuber no puede enviar mensajes ahora mismo. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber aún no puede enviar mensajes. Sigue intentándolo solo. | None | — | — |
| Open my shift | Abrir mi turno | None | — | — |
| Drivers wanted: %s. Nobody is open there. | Se buscan conductores: %s. Nadie está abierto allí. | None | — | — |
| and %d more | y %d más | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | Se buscan conductores: %d pasajeros pidieron viaje, nadie está abierto. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d pasajeros buscan viaje. Nadie está abierto. | None | — | — |
| Open up | Abrir | None | — | — |
| See how | Ver cómo | None | — | — |
| Tell me when riders are waiting | Avisar si esperan pasajeros | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | Cuando no conduces y dos o más pasajeros esperan donde ningún conductor está abierto, muestra un punto dorado en el botón del minimapa y en la pestaña Conducir, y como mucho un aviso cada 2 horas (dos veces al día), nunca en combate ni en una instancia. Desactivado: ni punto ni aviso. | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber no puede enviar mensajes ahora mismo, así que puede que los pasajeros no te vean. Tus anuncios en el chat siguen funcionando. | None | — | — |
| Wuber can't send messages right now. | Wuber no puede enviar mensajes ahora mismo. | None | — | — |
| Wuber channel (optional) | Canal de Wuber (opcional) | None | — | — |
| Chat channel slots free: %d of 3 wanted | Huecos de canal de chat libres: %d de 3 deseados | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Wuber funciona mejor con 3 huecos de canal de chat libres. Libres ahora: %d. Sal de un canal que no uses (escribe /leave y su número) para que las novedades de los conductores lleguen antes. | None | — | — |
| not joined: %s | sin unirse: %s | None | — | — |
| %s needs a clicker. | %s necesita un clicker. | Term inconsistency: uses untranslated English 'clicker', while the next key uses 'ayudantes de portal' and Clickers board uses 'Clics' / 'quienes hacen clic'. | %s necesita un ayudante de clic. | medium |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | Los ayudantes de portal ven su conteo de clics, tarjeta de fin de turno, avisos de clic y una opción Quedarse entre portales, mientras los pasajeros ven antes a los conductores abiertos. | None | — | — |
| Goal reached | Objetivo alcanzado | None | — | — |
| Thanks for riding with Wuber | Gracias por viajar con Wuber | None | — | — |
| Set goal | Fijar objetivo | Long for Earnings goal pill (14 vs 8 EN, 1.75x); squeezes left label on the same row (cf. esMX 'Fijar meta'). | Fijar meta | medium |
| Tonight's goal | Objetivo de esta noche | None | — | — |
| Tonight: %s | Esta noche: %s | None | — | — |
| Tonight: off | Esta noche: desactivado | Too long for Earnings goal row (23 vs 12 EN, 1.92x) beside 'Set goal' pill. | Esta noche: no | high |
| Cleared the unsure-requests list. | Lista de peticiones dudosas vaciada. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | Copia esto (Seleccionar todo, Ctrl+C) para compartir ejemplos. Wuber no envía nada; los nombres de los jugadores se sustituyen por <name>. | None | — | — |
| No unsure requests recorded yet. | Aún no se han registrado peticiones dudosas. | None | — | — |
| Requests Wuber was unsure about | Peticiones de las que Wuber no estaba seguro | None | — | — |
| Type /wuber improve clear to empty this list. | Escribe /wuber improve clear para vaciar esta lista. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport: un informe de red para copiar y compartir (solo cifras, sin nombres) | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | Cómo han ido los mensajes de Wuber en esta sesión, solo en cifras: sin nombres de jugadores. Wuber nunca envía esto a ningún sitio. Cópialo y pégalo donde quieras, por ejemplo en el Discord de Wuber, para ayudar a que Wuber sea más rápido. | None | — | — |
| Network report | Informe de red | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | Aún no hay nada que informar. Juega un poco más y vuelve a intentarlo. | None | — | — |
| Coupon available | Cupón disponible | None | — | — |
| Coupon redeemed | Cupón canjeado | None | — | — |
| Issue coupon | Emitir cupón | None | — | — |
| Marks this summon paid at no charge | Marca esta invocación como pagada sin cargo | None | — | — |
| One complimentary future summon | Una invocación futura sin cargo | None | — | — |
| Redeem coupon | Canjear cupón | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | Guardado en esta cuenta para tus brujos. Nunca se envía a otros jugadores. | None | — | — |
| Normal | Normal | None | — | — |
| Not enough room for Tall. | No hay espacio para Alta. | None | — | — |
| Size %d%% · tall | Tamaño %d%% · alta | None | — | — |
| Tall | Alta | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | Alta hace la ventana más alta para que las listas muestren más filas, dentro de la altura de tu pantalla. | None | — | — |
| Taller lists show more rows. | Las listas más altas muestran más filas. | None | — | — |
| Window height | Altura de ventana | None | — | — |
| Window height changes after combat | La altura de ventana cambia tras el combate | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | Nuevos efectos en cada viaje: nueva apertura de portal, pasajeros teletransportados, un momento de agradecimiento y efectos dorados para Fundadores. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | Los pasajeros encuentran conductores más rápido y con mayor fiabilidad: Wuber usa primero el canal de tu facción y sigue por susurro si fallan los canales. | high |

## esMX (54 keys, 5 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | Sin envío | None | — | — |
| Can't send right now | No se puede enviar ahora | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber no puede enviar mensajes por ahora. Sigue intentando; los anuncios de conductores aún salen en el chat. | None | — | — |
| Bounty offers: Wuber can't send messages right now. | Ofertas de recompensa: Wuber no puede enviar mensajes por ahora. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber aún no puede enviar mensajes. Sigue intentando solo. | None | — | — |
| Open my shift | Abrir mi turno | None | — | — |
| Drivers wanted: %s. Nobody is open there. | Se buscan conductores: %s. Nadie está abierto ahí. | None | — | — |
| and %d more | y %d más | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | Se buscan conductores: %d pasajeros pidieron viaje, nadie está abierto. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d pasajeros buscan viaje. Nadie está abierto. | None | — | — |
| Open up | Abrir | None | — | — |
| See how | Ver cómo | None | — | — |
| Tell me when riders are waiting | Avisar si esperan pasajeros | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | Cuando no conduces y dos o más pasajeros esperan donde ningún conductor está abierto, muestra un punto dorado en el botón del minimapa y en la pestaña Conducir, y como máximo un aviso cada 2 horas (dos veces al día), nunca en combate ni en una instancia. Desactivado: ni punto ni aviso. | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber no puede enviar mensajes por ahora, así que quizá los pasajeros no te vean. Tus anuncios en el chat siguen funcionando. | None | — | — |
| Wuber can't send messages right now. | Wuber no puede enviar mensajes por ahora. | None | — | — |
| Wuber channel (optional) | Canal de Wuber (opcional) | None | — | — |
| Chat channel slots free: %d of 3 wanted | Espacios de canal de chat libres: %d de 3 deseados | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Wuber funciona mejor con 3 espacios de canal de chat libres. Libres ahora: %d. Sal de un canal que no uses (escribe /leave y su número) para que las novedades de los conductores lleguen más rápido. | None | — | — |
| not joined: %s | sin unir: %s | Grammar: missing reflexive pronoun ('sin unir' = 'without joining [something]' rather than 'not joined'). | sin unirse: %s | high |
| %s needs a clicker. | %s necesita un clicker. | Term inconsistency: uses untranslated English 'clicker', while the next key uses 'ayudantes de portal' and Clickers board uses 'Clics' / 'quienes hacen clic'. | %s necesita un ayudante de clic. | medium |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | Los ayudantes de portal ven su conteo de clics, tarjeta de fin de turno, avisos de clic y una opción Quedarse entre portales, mientras los pasajeros ven antes a los conductores abiertos. | None | — | — |
| Goal reached | Meta alcanzada | None | — | — |
| Thanks for riding with Wuber | Gracias por viajar con Wuber | None | — | — |
| Set goal | Fijar meta | None | — | — |
| Tonight's goal | Meta de esta noche | None | — | — |
| Tonight: %s | Esta noche: %s | None | — | — |
| Tonight: off | Esta noche: desactivado | Too long for Earnings goal row (23 vs 12 EN, 1.92x) and masculine 'desactivado' disagrees with feminine 'Meta' in 'Meta de esta noche'. | Esta noche: no | high |
| Cleared the unsure-requests list. | Se vació la lista de solicitudes dudosas. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | Copia esto (Seleccionar todo, Ctrl+C) para compartir ejemplos. Wuber no envía nada; los nombres de los jugadores se reemplazan por <name>. | None | — | — |
| No unsure requests recorded yet. | Aún no hay solicitudes dudosas registradas. | None | — | — |
| Requests Wuber was unsure about | Solicitudes de las que Wuber no estaba seguro | None | — | — |
| Type /wuber improve clear to empty this list. | Escribe /wuber improve clear para vaciar esta lista. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport: un informe de red para copiar y compartir (solo cifras, sin nombres) | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | Cómo les fue a los mensajes de Wuber en esta sesión, solo en cifras: sin nombres de jugadores. Wuber nunca envía esto a ningún lado. Cópialo y pégalo donde quieras, por ejemplo en el Discord de Wuber, para ayudar a que Wuber sea más rápido. | None | — | — |
| Network report | Informe de red | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | Todavía no hay nada que informar. Juega un poco más y vuelve a intentarlo. | None | — | — |
| Coupon available | Cupón disponible | None | — | — |
| Coupon redeemed | Cupón canjeado | None | — | — |
| Issue coupon | Emitir cupón | None | — | — |
| Marks this summon paid at no charge | Marca esta invocación como pagada sin cargo | None | — | — |
| One complimentary future summon | Una invocación futura sin cargo | None | — | — |
| Redeem coupon | Canjear cupón | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | Guardado en esta cuenta para tus brujos. Nunca se envía a otros jugadores. | None | — | — |
| Normal | Normal | None | — | — |
| Not enough room for Tall. | No hay espacio para Alta. | None | — | — |
| Size %d%% · tall | Tamaño %d%% · alta | None | — | — |
| Tall | Alta | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | Alta hace la ventana más alta para que las listas muestren más filas, dentro de la altura de tu pantalla. | None | — | — |
| Taller lists show more rows. | Las listas más altas muestran más filas. | None | — | — |
| Window height | Altura de ventana | None | — | — |
| Window height changes after combat | La altura cambia después del combate | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | Nuevos efectos en cada viaje: nueva apertura de portal, pasajeros teletransportados, un momento de agradecimiento y efectos dorados para Fundadores. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | Los pasajeros encuentran conductores más rápido y con mayor confiabilidad: Wuber usa primero el canal de tu facción y sigue por susurro si fallan los canales. | high |

## ruRU (55 keys, 10 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | Нет отправки | None | — | — |
| Can't send right now | Сейчас нельзя отправить | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber сейчас не может отправлять сообщения. Попытки продолжаются; объявления водителей в чате по-прежнему видны. | None | — | — |
| Bounty offers: Wuber can't send messages right now. | Предложения наград: Wuber сейчас не может отправлять сообщения. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber пока не может отправлять сообщения. Попытки продолжаются автоматически. | None | — | — |
| Open my shift | Открыть смену | None | — | — |
| Drivers wanted: %s. Nobody is open there. | Нужны водители: %s. Там никто не открыт. | None | — | — |
| and %d more | и ещё %d | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | Нужны водители: %d пассажиров запросили призыв, никто не открыт. | None | — | — |
| plural few: Drivers wanted: %d riders asked, nobody is open. | Нужны водители: %d пассажира запросили призыв, никто не открыт. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d пассажиров ищут поездку. Никто не открыт. | None | — | — |
| plural few: %d riders are looking for a ride. Nobody is open. | %d пассажира ищут поездку. Никто не открыт. | None | — | — |
| Open up | Открыться | None | — | — |
| See how | Узнать как | None | — | — |
| Tell me when riders are waiting | Сигнал о ждущих пассажирах | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | Когда вы не возите и два или более пассажира ждут там, где нет открытых водителей, показывает золотую точку на кнопке у мини-карты и на вкладке «Вождение», а также не более одного уведомления раз в 2 часа (дважды в день), никогда в бою и в подземелье. Выкл.: без точки и уведомления. | Minor style: 'не возите' is colloquial compared to established 'Вождение' / 'за рулём'. | Когда вы не на смене и два или более пассажира ждут там, где нет открытых водителей, показывает золотую точку на кнопке у мини-карты и на вкладке «Вождение», а также не более одного уведомления раз в 2 часа (дважды в день), никогда в бою и в подземелье. Выкл.: без точки и уведомления. | low |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber сейчас не может отправлять сообщения, поэтому пассажиры могут вас не видеть. Ваши объявления в чате по-прежнему работают. | None | — | — |
| Wuber can't send messages right now. | Wuber сейчас не может отправлять сообщения. | None | — | — |
| Wuber channel (optional) | Канал Wuber (необязательно) | None | — | — |
| Chat channel slots free: %d of 3 wanted | Свободные места для каналов чата: %d из 3 нужных | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Wuber лучше всего работает, когда свободны 3 места для каналов чата. Сейчас свободно: %d. Выйдите из ненужного канала (введите /leave и его номер), чтобы вести от водителей приходили быстрее. | None | — | — |
| not joined: %s | не подключён: %s | None | — | — |
| Pathfinder | Следопыт | None | — | — |
| Goal reached | Цель достигнута | None | — | — |
| Thanks for riding with Wuber | Спасибо, что выбрали Wuber | None | — | — |
| Set goal | Задать цель | None | — | — |
| Tonight's goal | Цель на вечер | None | — | — |
| Tonight: %s | Сегодня вечером: %s | Too long for Earnings goal row & Build leftText (19 vs 11 EN, 1.73x); also inconsistent with 'Цель на вечер' above. | На вечер: %s | high |
| Tonight: off | Сегодня вечером: выкл. | Too long for Earnings goal row (22 vs 12 EN, 1.83x) beside 'Задать цель' pill. | На вечер: выкл. | high |
| Cleared the unsure-requests list. | Список неясных запросов очищен. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | Скопируйте это (Выделить всё, Ctrl+C), чтобы поделиться примерами. Wuber ничего не отправляет; имена игроков заменены на <name>. | None | — | — |
| No unsure requests recorded yet. | Неясных запросов пока не записано. | None | — | — |
| Requests Wuber was unsure about | Запросы, в которых Wuber не уверен | None | — | — |
| Type /wuber improve clear to empty this list. | Введите /wuber improve clear, чтобы очистить этот список. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport: отчет о сети, чтобы скопировать и поделиться (только цифры, без имен) | Minor orthography: uses 'отчет'/'имен' without 'ё', while adjacent strings use 'ё' ('подключён', 'всё', 'ещё', 'учётной'). | /wuber netreport: отчёт о сети, чтобы скопировать и поделиться (только цифры, без имён) | low |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | Как проходили сообщения Wuber за этот сеанс, только в цифрах: без имен игроков. Wuber никуда это не отправляет. Скопируйте и вставьте куда угодно, например в Discord Wuber, чтобы помочь сделать Wuber быстрее. | Minor orthography: uses 'имен' without 'ё' (inconsistent with 'ё' used in nearby strings). | Как проходили сообщения Wuber за этот сеанс, только в цифрах: без имён игроков. Wuber никуда это не отправляет. Скопируйте и вставьте куда угодно, например в Discord Wuber, чтобы помочь сделать Wuber быстрее. | low |
| Network report | Отчет о сети | Minor orthography: uses 'Отчет' without 'ё'. | Отчёт о сети | low |
| Nothing to report yet. Play a little longer, then try again. | Пока нечего сообщить. Поиграйте еще немного и попробуйте снова. | Minor orthography: uses 'еще' without 'ё'. | Пока нечего сообщить. Поиграйте ещё немного и попробуйте снова. | low |
| Coupon available | Купон доступен | None | — | — |
| Coupon redeemed | Купон погашен | None | — | — |
| Issue coupon | Выдать купон | None | — | — |
| Marks this summon paid at no charge | Отмечает этот призыв оплаченным, плата не взимается | None | — | — |
| One complimentary future summon | Один будущий призыв без оплаты | None | — | — |
| Redeem coupon | Погасить купон | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | Хранится на этой учётной записи для ваших чернокнижников. Никогда не отправляется другим игрокам. | None | — | — |
| Normal | Обычная | None | — | — |
| Not enough room for Tall. | Недостаточно места для высокой. | None | — | — |
| Size %d%% · tall | Размер %d%% · высокая | None | — | — |
| Tall | Высокая | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | Высокое окно вмещает больше строк в списках в пределах высоты экрана. | None | — | — |
| Taller lists show more rows. | В высоком окне списки показывают больше строк. | Long for Settings row subtitle (46 vs 28 EN, 1.64x). | Высокие списки вмещают больше строк. | low |
| Window height | Высота окна | None | — | — |
| Window height changes after combat | Высота окна изменится после боя | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | Новые эффекты для каждой поездки: новое открытие портала, лучи призыва для пассажиров, момент благодарности и золотые эффекты для Основателей. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | Пассажиры находят водителей быстрее и надёжнее: Wuber сначала использует канал вашей фракции и переходит на шёпот, если каналы недоступны. | high |

## koKR (55 keys, 3 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | 전송 불가 | None | — | — |
| Can't send right now | 지금은 보낼 수 없습니다 | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | 지금은 Wuber가 메시지를 보낼 수 없습니다. 계속 시도합니다. 채팅에 올라온 기사 홍보는 계속 표시됩니다. | None | — | — |
| Bounty offers: Wuber can't send messages right now. | 현상금 제안: 지금은 Wuber가 메시지를 보낼 수 없습니다. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | 아직 Wuber가 메시지를 보낼 수 없습니다. 자동으로 계속 시도합니다. | None | — | — |
| Open my shift | 내 근무 열기 | None | — | — |
| Drivers wanted: %s. Nobody is open there. | 기사 구함: %s. 그곳에 예약 가능한 기사가 없습니다. | None | — | — |
| and %d more | 외 %d곳 | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | 기사 구함: 승객 %d명이 요청했으나 예약 가능한 기사가 없습니다. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | 승객 %d명이 탑승을 찾고 있습니다. 예약 가능한 기사가 없습니다. | None | — | — |
| Open up | 열기 | None | — | — |
| See how | 방법 보기 | None | — | — |
| Tell me when riders are waiting | 기다리는 승객이 있으면 알림 | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | 운행 중이 아닐 때 예약 가능한 기사가 없는 곳에서 승객 두 명 이상이 기다리면 미니맵 버튼과 운행 탭에 금색 점을 표시하고, 2시간마다 최대 한 번(하루 두 번) 알림을 보여 줍니다. 전투 중이나 인스턴스 안에서는 표시하지 않습니다. 끔: 점과 알림을 표시하지 않습니다. | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | 지금은 Wuber가 메시지를 보낼 수 없어 승객에게 보이지 않을 수 있습니다. 채팅에 올리는 홍보는 계속 작동합니다. | None | — | — |
| Wuber can't send messages right now. | 지금은 Wuber가 메시지를 보낼 수 없습니다. | None | — | — |
| Wuber channel (optional) | Wuber 채널 (선택 사항) | None | — | — |
| Chat channel slots free: %d of 3 wanted | 빈 대화 채널 자리: 원하는 3개 중 %d개 | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | Wuber는 대화 채널 자리 3개가 비어 있을 때 가장 잘 작동합니다. 현재 빈 자리: %d개. 안 쓰는 채널에서 나가면(/leave 뒤에 채널 번호 입력) 기사 소식이 더 빨리 옵니다. | None | — | — |
| not joined: %s | 가입하지 않음: %s | None | — | — |
| Riders you've helped: %d (+%d tonight) | 도움을 준 승객: %d (오늘 +%d) | Minor term inconsistency: translates 'tonight' as '오늘' (today), while 'Tonight's goal' / 'Tonight: %s' / 'Tonight: off' use '오늘 밤'. | 도움을 준 승객: %d (오늘 밤 +%d) | low |
| New drivers see their first shift in five steps, plus ten driving medals, riders helped, Pioneer Driver progress, and remembered realm type in Settings. | 새 기사는 첫 근무를 5단계로 보고, 운전 메달 10종, 도운 승객 수, 개척자 기사 진행도, 설정의 서버 유형 기억 기능이 추가됩니다. | None | — | — |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | 차원문 클릭 도우미는 클릭 횟수, 근무 요약 카드, 도우미 요청 알림, 차원문 사이의 남기 옵션을 받고, 승객은 예약 가능한 기사를 더 빨리 봅니다. | None | — | — |
| Goal reached | 목표 달성 | None | — | — |
| Thanks for riding with Wuber | Wuber를 이용해 주셔서 감사합니다 | None | — | — |
| Set goal | 목표 설정 | None | — | — |
| Tonight's goal | 오늘 밤 목표 | None | — | — |
| Tonight: %s | 오늘 밤: %s | None | — | — |
| Tonight: off | 오늘 밤: 꺼짐 | None | — | — |
| Cleared the unsure-requests list. | 불확실한 요청 목록을 비웠습니다. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | 예시를 공유하려면 이 내용을 복사(모두 선택, Ctrl+C)하세요. Wuber는 아무것도 전송하지 않으며, 플레이어 이름은 <name>으로 바뀝니다. | None | — | — |
| No unsure requests recorded yet. | 아직 기록된 불확실한 요청이 없습니다. | None | — | — |
| Requests Wuber was unsure about | Wuber가 확신하지 못한 요청 | None | — | — |
| Type /wuber improve clear to empty this list. | 이 목록을 비우려면 /wuber improve clear를 입력하세요. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport: 복사해서 공유할 네트워크 보고서 (수치만, 이름 없음) | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | 이번 접속 동안 Wuber 메시지가 어떻게 오갔는지 수치로만 보여 줍니다. 플레이어 이름은 없습니다. Wuber는 이 내용을 어디에도 보내지 않습니다. 복사해서 원하는 곳(예: Wuber Discord)에 붙여 넣으면 Wuber를 더 빠르게 만드는 데 도움이 됩니다. | None | — | — |
| Network report | 네트워크 보고서 | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | 아직 보고할 내용이 없습니다. 조금 더 플레이한 뒤 다시 해 보세요. | None | — | — |
| Coupon available | 쿠폰 사용 가능 | None | — | — |
| Coupon redeemed | 쿠폰 사용됨 | None | — | — |
| Issue coupon | 쿠폰 발급 | None | — | — |
| Marks this summon paid at no charge | 이 소환을 비용 없이 결제 완료로 표시합니다 | None | — | — |
| One complimentary future summon | 향후 소환 1회 비용 면제 | None | — | — |
| Redeem coupon | 쿠폰 사용 | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | 이 계정의 흑마법사 캐릭터에 저장됩니다. 다른 플레이어에게 전송되지 않습니다. | None | — | — |
| Normal | 보통 | None | — | — |
| Not enough room for Tall. | 높게 표시할 공간이 부족합니다. | None | — | — |
| Size %d%% · tall | 크기 %d%% · 높게 | None | — | — |
| Tall | 높게 | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | 높게를 선택하면 화면 높이 내에서 창이 길어져 목록에 더 많은 줄이 표시됩니다. | None | — | — |
| Taller lists show more rows. | 목록이 길어져 더 많은 줄이 보입니다. | None | — | — |
| Window height | 창 높이 | None | — | — |
| Window height changes after combat | 전투 후에 창 높이가 변경됩니다 | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | 모든 탑승에 새 효과가 추가됩니다: 새 차원문 열림, 승객 전송 연출, 감사 인사 순간, 창립자용 황금 효과. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | 승객이 기사를 더 빠르고 안정적으로 찾습니다: Wuber는 먼저 내 진영 채널을 사용하고, 채널이 실패하면 귓속말로 이어 갑니다. | high |

## zhCN (54 keys, 5 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | 无法发送 | None | — | — |
| Can't send right now | 现在无法发送 | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber暂时无法发送消息。它会继续尝试；聊天中的司机广告仍会显示。 | None | — | — |
| Bounty offers: Wuber can't send messages right now. | 悬赏：Wuber暂时无法发送消息。 | Minor omission: '悬赏：' drops 'offers' ('报价', cf. zhTW '懸賞報價：'). | 悬赏报价：Wuber暂时无法发送消息。 | low |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber还无法发送消息。它会自动继续尝试。 | None | — | — |
| Open my shift | 开启我的班次 | None | — | — |
| Drivers wanted: %s. Nobody is open there. | 需要司机：%s。那里没有人开放。 | None | — | — |
| and %d more | 以及另外%d处 | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | 需要司机：%d位乘客请求召唤，没有人开放。 | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d位乘客正在找行程。没有人开放。 | None | — | — |
| Open up | 开放 | None | — | — |
| See how | 查看方法 | None | — | — |
| Tell me when riders are waiting | 有乘客等待时通知我 | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | 当你未在驾驶，且有两位或更多乘客在没有司机开放的地点等待时，在微缩地图按钮和“驾驶”标签上显示金色圆点，并每 2 小时最多显示一条提醒（每天两次），战斗中或副本中从不显示。关闭：不显示圆点和提醒。 | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber暂时无法发送消息，所以乘客可能看不到你。你在聊天中的广告仍然有效。 | None | — | — |
| Wuber can't send messages right now. | Wuber暂时无法发送消息。 | None | — | — |
| Wuber channel (optional) | Wuber频道（可选） | None | — | — |
| Chat channel slots free: %d of 3 wanted | 空闲聊天频道位：%d（需要3个） | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | 空出3个聊天频道位时，Wuber运行得最好。当前空闲：%d个。退出一个你不用的频道（输入 /leave 加频道编号），司机动态会更新得更快。 | None | — | — |
| not joined: %s | 未加入：%s | None | — | — |
| New drivers see their first shift in five steps, plus ten driving medals, riders helped, Pioneer Driver progress, and remembered realm type in Settings. | 新司机可按五步完成首次出车，并新增十枚驾驶奖章、已帮助乘客数、先驱司机进度及设置中的服务器类型记忆。 | Term inconsistency: uses '首次出车' for 'first shift' instead of established '班次' (used in '开启我的班次' and '班次总结卡'). | 新司机可按五步完成首个班次，并新增十枚驾驶奖章、已帮助乘客数、先驱司机进度及设置中的服务器类型记忆。 | medium |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | 点击者可查看点击次数、班次总结卡、求助提示及传送门间的“留下”选项，乘客也能更快看到开放的司机。 | Minor omission: '点击者' drops '传送门' from 'Portal clickers', and '求助提示' drops '点击者' from 'clicker request toasts'. | 传送门点击者可查看点击次数、班次总结卡、点击者请求提示及传送门间的“留下”选项，乘客也能更快看到开放的司机。 | low |
| Goal reached | 目标已达成 | None | — | — |
| Thanks for riding with Wuber | 感谢乘坐 Wuber | None | — | — |
| Set goal | 设置目标 | None | — | — |
| Tonight's goal | 今晚目标 | None | — | — |
| Tonight: %s | 今晚：%s | None | — | — |
| Tonight: off | 今晚：关 | None | — | — |
| Cleared the unsure-requests list. | 不确定的请求列表已清空。 | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | 复制这段内容（全选，Ctrl+C）即可分享示例。Wuber不会发送任何内容；玩家名字已替换为<name>。 | None | — | — |
| No unsure requests recorded yet. | 尚未记录到不确定的请求。 | None | — | — |
| Requests Wuber was unsure about | Wuber不确定的请求 | None | — | — |
| Type /wuber improve clear to empty this list. | 输入 /wuber improve clear 可清空此列表。 | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport：可复制分享的网络报告（只有数字，没有名字） | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | 本次游戏中Wuber消息的收发情况，只有数字，没有玩家名字。Wuber绝不会把它发送到任何地方。复制后粘贴到你喜欢的地方，例如Wuber的Discord，帮助让Wuber变得更快。 | None | — | — |
| Network report | 网络报告 | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | 暂时没有可报告的内容。再玩一会儿，然后重试。 | None | — | — |
| Coupon available | 有可用礼券 | None | — | — |
| Coupon redeemed | 礼券已使用 | None | — | — |
| Issue coupon | 发放礼券 | None | — | — |
| Marks this summon paid at no charge | 将此次召唤标记为已付款，不收费 | None | — | — |
| One complimentary future summon | 一次后续不收费召唤 | None | — | — |
| Redeem coupon | 使用礼券 | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | 保存在此账号供你的术士使用，绝不会发送给其他玩家。 | None | — | — |
| Normal | 标准 | None | — | — |
| Not enough room for Tall. | 空间不足，无法切换为加高。 | None | — | — |
| Size %d%% · tall | 大小%d%% · 加高 | None | — | — |
| Tall | 加高 | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | 加高会让窗口更高，在屏幕高度内让列表显示更多行。 | None | — | — |
| Taller lists show more rows. | 更高的列表可显示更多行。 | None | — | — |
| Window height | 窗口高度 | None | — | — |
| Window height changes after combat | 窗口高度将在战斗后更改 | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | 每次行程均有全新特效：全新的传送门开启效果、乘客传送光束、感谢乘坐时刻，以及创始人专属金色特效。 | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | 乘客能更快、更稳定地找到司机：Wuber会优先使用本阵营频道，频道不可用时通过密语继续通信。 | high |

## zhTW (56 keys, 5 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | 無法傳送 | None | — | — |
| Can't send right now | 現在無法傳送 | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | Wuber 目前無法傳送訊息。它會持續嘗試；聊天中的司機廣告仍會顯示。 | None | — | — |
| Bounty offers: Wuber can't send messages right now. | 懸賞報價：Wuber 目前無法傳送訊息。 | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | Wuber 還無法傳送訊息。它會自動持續嘗試。 | None | — | — |
| Open my shift | 開啟我的班次 | None | — | — |
| Drivers wanted: %s. Nobody is open there. | 需要司機：%s。那裡沒有人開放。 | None | — | — |
| and %d more | 以及另外 %d 處 | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | 需要司機：有 %d 位乘客請求召喚，目前沒有人開放。 | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d 位乘客正在找行程。目前沒有人開放。 | None | — | — |
| Open up | 開放 | None | — | — |
| See how | 查看方法 | None | — | — |
| Tell me when riders are waiting | 有乘客等待時通知我 | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | 當你未在駕駛，且有兩位以上的乘客在沒有司機開放的地點等待時，會在小地圖按鈕與「駕駛」分頁顯示金色圓點，並每 2 小時最多顯示一則通知（每天兩次），戰鬥中或副本中絕不顯示。關閉：不顯示圓點與通知。 | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | Wuber 目前無法傳送訊息，所以乘客可能看不到你。你在聊天中的廣告仍然有效。 | None | — | — |
| Wuber can't send messages right now. | Wuber 目前無法傳送訊息。 | None | — | — |
| Wuber channel (optional) | Wuber 頻道（選用） | None | — | — |
| Chat channel slots free: %d of 3 wanted | 空閒聊天頻道欄位：%d（需要 3 個） | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | 空出 3 個聊天頻道欄位時，Wuber 運作最好。目前空閒：%d 個。退出一個你用不到的頻道（輸入 /leave 加頻道編號），司機動態會更新得更快。 | None | — | — |
| not joined: %s | 未加入：%s | None | — | — |
| Send feedback | 發送回饋 | None | — | — |
| Send an idea or feedback from inside the game. The Wuber Helper delivers it. | 從遊戲內發送想法或回饋。Wuber Helper 會將其送達。 | None | — | — |
| New drivers see their first shift in five steps, plus ten driving medals, riders helped, Pioneer Driver progress, and remembered realm type in Settings. | 新司機可按五步完成首次出車，並新增十枚駕駛獎章、已幫助乘客數、先驅司機進度及設定中的伺服器類型記憶。 | Term inconsistency: uses '首次出車' for 'first shift' instead of '班次' (used in '開啟我的班次' and '班次總結卡'; note zhTW also mixes '班次' and '輪班' elsewhere). | 新司機可按五步完成首個班次，並新增十枚駕駛獎章、已幫助乘客數、先驅司機進度及設定中的伺服器類型記憶。 | medium |
| Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner. | 點擊者可查看點擊次數、班次總結卡、求助提示及傳送門間的「留下」選項，乘客也能更快看到開放的司機。 | Minor omission: '點擊者' drops '傳送門' from 'Portal clickers', and '求助提示' drops '點擊者' from 'clicker request toasts'. | 傳送門點擊者可查看點擊次數、班次總結卡、點擊者請求提示及傳送門間的「留下」選項，乘客也能更快看到開放的司機。 | low |
| Goal reached | 目標已達成 | None | — | — |
| Thanks for riding with Wuber | 感謝搭乘 Wuber | None | — | — |
| Set goal | 設定目標 | None | — | — |
| Tonight's goal | 今晚目標 | None | — | — |
| Tonight: %s | 今晚：%s | None | — | — |
| Tonight: off | 今晚：關 | None | — | — |
| Cleared the unsure-requests list. | 不確定的請求清單已清空。 | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | 複製這段內容（全選，Ctrl+C）即可分享範例。Wuber 不會送出任何內容；玩家名字已替換為 <name>。 | None | — | — |
| No unsure requests recorded yet. | 尚未記錄到不確定的請求。 | None | — | — |
| Requests Wuber was unsure about | Wuber 不確定的請求 | None | — | — |
| Type /wuber improve clear to empty this list. | 輸入 /wuber improve clear 可清空此清單。 | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport：可複製分享的網路報告（只有數字，沒有名字） | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | 本次遊戲中 Wuber 訊息的收發情況，只有數字，沒有玩家名字。Wuber 絕不會把它送到任何地方。複製後貼到你喜歡的地方，例如 Wuber 的 Discord，幫助讓 Wuber 變得更快。 | None | — | — |
| Network report | 網路報告 | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | 目前還沒有可報告的內容。再玩一會兒，然後再試一次。 | None | — | — |
| Coupon available | 有可用禮券 | None | — | — |
| Coupon redeemed | 禮券已使用 | None | — | — |
| Issue coupon | 發放禮券 | None | — | — |
| Marks this summon paid at no charge | 將此次召喚標記為已付款，不收費 | None | — | — |
| One complimentary future summon | 一次後續不收費召喚 | None | — | — |
| Redeem coupon | 使用禮券 | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | 儲存在此帳號供你的術士使用，絕不會發送給其他玩家。 | Minor term inconsistency: uses '發送' here while adjacent strings in zhTW use '傳送' for 'send'. | 儲存在此帳號供你的術士使用，絕不會傳送給其他玩家。 | low |
| Normal | 標準 | None | — | — |
| Not enough room for Tall. | 空間不足，無法切換為加高。 | None | — | — |
| Size %d%% · tall | 大小 %d%% · 加高 | None | — | — |
| Tall | 加高 | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | 加高會讓視窗更高，在螢幕高度內讓清單顯示更多列。 | None | — | — |
| Taller lists show more rows. | 更高的清單可顯示更多列。 | None | — | — |
| Window height | 視窗高度 | None | — | — |
| Window height changes after combat | 視窗高度將在戰鬥後變更 | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | 每次行程皆有全新特效：全新的傳送門開啟效果、乘客傳送光束、感謝搭乘時刻，以及創始人專屬金色特效。 | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | 乘客能更快、更穩定地找到司機：Wuber 會優先使用本陣營頻道，頻道無法使用時會改以密語繼續通訊。 | high |

## ptBR (52 keys, 5 findings)

| key | current value | problem | proposed value | confidence |
| --- | --- | --- | --- | --- |
| Can't send | Sem envio | None | — | — |
| Can't send right now | Não é possível enviar agora | None | — | — |
| Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show. | O Wuber não consegue enviar mensagens agora. Ele continua tentando; os anúncios de motoristas no chat ainda aparecem. | None | — | — |
| Bounty offers: Wuber can't send messages right now. | Ofertas de recompensa: o Wuber não consegue enviar mensagens agora. | None | — | — |
| Wuber can't send messages yet. It keeps trying by itself. | O Wuber ainda não consegue enviar mensagens. Ele continua tentando sozinho. | None | — | — |
| Open my shift | Abrir meu turno | None | — | — |
| Drivers wanted: %s. Nobody is open there. | Procuram-se motoristas: %s. Ninguém está aberto lá. | None | — | — |
| and %d more | e mais %d | None | — | — |
| Drivers wanted: %d riders asked, nobody is open. | Procuram-se motoristas: %d passageiros pediram, ninguém está aberto. | None | — | — |
| %d riders are looking for a ride. Nobody is open. | %d passageiros estão procurando corrida. Ninguém está aberto. | None | — | — |
| Open up | Abrir | None | — | — |
| See how | Ver como | None | — | — |
| Tell me when riders are waiting | Alerta: passageiros à espera | None | — | — |
| When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note. | Quando você não está dirigindo e dois ou mais passageiros estão esperando onde nenhum motorista está aberto, mostra um ponto dourado no botão do minimapa e na aba Dirigir, e no máximo um aviso a cada 2 horas (duas vezes por dia), nunca em combate nem em uma instância. Desligado: sem ponto nem aviso. | None | — | — |
| Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work. | O Wuber não consegue enviar mensagens agora, então os passageiros podem não ver você. Seus anúncios no chat continuam funcionando. | None | — | — |
| Wuber can't send messages right now. | O Wuber não consegue enviar mensagens agora. | None | — | — |
| Wuber channel (optional) | Canal do Wuber (opcional) | None | — | — |
| Chat channel slots free: %d of 3 wanted | Vagas de canal de chat livres: %d de 3 desejadas | None | — | — |
| Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates. | O Wuber funciona melhor com 3 vagas de canal de chat livres. Livres agora: %d. Saia de um canal que você não usa (digite /leave e o número dele) para receber as novidades dos motoristas mais rápido. | None | — | — |
| not joined: %s | não entrou: %s | None | — | — |
| Goal reached | Meta atingida | None | — | — |
| Thanks for riding with Wuber | Obrigado por viajar com a Wuber | Gender/article inconsistency: uses feminine 'com a Wuber', whereas every other ptBR string treats Wuber as masculine ('o Wuber', 'do Wuber'). | Obrigado por viajar com o Wuber | high |
| Set goal | Definir meta | Slightly long for Earnings goal pill (12 vs 8 EN, 1.50x); fits pill (max 148 px) if 'Tonight: off' is shortened. | Definir meta | low |
| Tonight's goal | Meta desta noite | None | — | — |
| Tonight: %s | Esta noite: %s | None | — | — |
| Tonight: off | Esta noite: desligado | Too long for Earnings goal row (21 vs 12 EN, 1.75x) beside 'Definir meta' pill; also masculine 'desligado' vs feminine 'Meta'. | Esta noite: não | high |
| Cleared the unsure-requests list. | Lista de pedidos incertos limpa. | None | — | — |
| Copy this (Select all, Ctrl+C) to share examples. Nothing is sent by Wuber; player names are replaced by <name>. | Copie isto (Selecionar tudo, Ctrl+C) para compartilhar exemplos. O Wuber não envia nada; os nomes dos jogadores são substituídos por <name>. | None | — | — |
| No unsure requests recorded yet. | Nenhum pedido incerto registrado ainda. | None | — | — |
| Requests Wuber was unsure about | Pedidos de que o Wuber não teve certeza | None | — | — |
| Type /wuber improve clear to empty this list. | Digite /wuber improve clear para esvaziar esta lista. | None | — | — |
| /wuber netreport: a network report to copy and share (counts only, no names) | /wuber netreport: um relatório de rede para copiar e compartilhar (só números, sem nomes) | None | — | — |
| How Wuber's messages went this session, as counts only: no player names. Wuber never sends this anywhere. Copy it and paste it where you like, for example the Wuber Discord, to help make Wuber faster. | Como foram as mensagens do Wuber nesta sessão, só em números: sem nomes de jogadores. O Wuber nunca envia isto a lugar nenhum. Copie e cole onde quiser, por exemplo no Discord do Wuber, para ajudar a deixar o Wuber mais rápido. | None | — | — |
| Network report | Relatório de rede | None | — | — |
| Nothing to report yet. Play a little longer, then try again. | Ainda não há nada a relatar. Jogue mais um pouco e tente de novo. | None | — | — |
| Coupon available | Cupom disponível | None | — | — |
| Coupon redeemed | Cupom resgatado | None | — | — |
| Issue coupon | Emitir cupom | None | — | — |
| Marks this summon paid at no charge | Marca esta evocação como paga sem cobrança | None | — | — |
| One complimentary future summon | Uma evocação futura sem cobrança | None | — | — |
| Redeem coupon | Resgatar cupom | None | — | — |
| Saved on this account for your Warlocks. Never sent to other players. | Salvo nesta conta para seus bruxos. Nunca enviado a outros jogadores. | None | — | — |
| Normal | Normal | None | — | — |
| Not enough room for Tall. | Sem espaço para Alta. | None | — | — |
| Size %d%% · tall | Tamanho %d%% · alta | None | — | — |
| Tall | Alta | None | — | — |
| Tall makes the window taller so lists show more rows, within your screen height. | Alta deixa a janela mais alta para as listas mostrarem mais linhas, dentro da altura da tela. | None | — | — |
| Taller lists show more rows. | Listas mais altas mostram mais linhas. | None | — | — |
| Window height | Altura da janela | None | — | — |
| Window height changes after combat | A altura da janela muda após o combate | None | — | — |
| New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders. | Untranslated: verbatim English. | Novos efeitos em cada corrida: nova abertura de portal, passageiros teleportados, um momento de agradecimento e efeitos dourados para Fundadores. | high |
| Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail. | Untranslated: verbatim English. | Passageiros encontram motoristas mais rápido e com mais confiabilidade: o Wuber usa primeiro o canal da sua facção e continua por sussurro se os canais falharem. | high |
