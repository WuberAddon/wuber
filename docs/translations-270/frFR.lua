-- Wuber 2.7.0 translations ahead: frFR
-- Terms: Chauffeur, Passager, Invocation, Portail, Équipe, Service, Tarif, Pourboire,
--        Carte de vol, Trajet de vol, Maître de vol, Prime, Paramètres, Combat, Passager clandestin / Passagers clandestins, Liste des passagers.
-- Creature names (Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag) stay in English.
-- Towns/commands in /wuber tanaris and /ride booty bay stay in English per WORDS-270.md #104.

return {
  -- A. Ride page: the Explore card (WORDS-270 #1-#9)
  ["FLIGHT MAP"] = "CARTE DE VOL",
  ["EXPLORE"] = "EXPLORER",
  ["%d of %d flight paths"] = "%d sur %d trajets de vol",
  ["%d to go · %d with a driver open now"] = "%d restants · %d avec chauffeur ouvert",
  ["%s: %d of %d. %s: open a flight map there to count it."] = "%s : %d sur %d. %s : ouvrez une carte de vol là-bas pour compter.",
  ["Fill my flight map"] = "Compléter ma carte",
  ["All %d flight paths. Nice one!"] = "Tous les %d trajets de vol. Bravo !",
  ["Flight map %d of %d · %d Stowaways out today"] = "Carte %d sur %d · %d passagers clandestins aujourd'hui",
  ["Flight map %d of %d · 1 Stowaway out today"] = "Carte %d sur %d · 1 passager clandestin aujourd'hui",
  ["Open any flight map and Wuber starts counting"] = "Ouvrez une carte de vol et Wuber commence à compter",

  -- B. Explore page: the flight map (WORDS-270 #10-#23)
  ["Explore"] = "Explorer",
  ["Flight map"] = "Carte de vol",
  ["%s: counted"] = "%s : compté",
  ["%s: not counted yet"] = "%s : pas encore compté",
  ["Driver open now"] = "Chauffeur ouvert",
  ["No driver right now"] = "Aucun chauffeur",
  ["%s, %d yards away"] = "%s, à %d mètres",
  ["From %s, your nearest flight path: a ride of at least %d min"] = "Depuis %s, votre trajet le plus proche : au moins %d min à monture",
  ["Nobody summons there right now"] = "Personne n'invoque là-bas pour l'instant",
  ["Get me there"] = "M'y emmener",
  ["Pin a bounty"] = "Épingler une prime", -- LEN>1.4x (18/12 = 1.50x)
  ["Wuber counts your flight paths when you open a flight map. Nothing is sent."] = "Wuber compte vos trajets quand vous ouvrez une carte de vol. Rien n'est envoyé.",
  ["Got one of these already? Open the flight map there and it's ticked off."] = "Vous en avez déjà un ? Ouvrez la carte de vol là-bas pour le cocher.",
  ["%s: a flight path and %s, %s. One trip, two wins."] = "%s : un trajet de vol et %s, %s. Une course, deux gains.",

  -- C. Place page: time is gold (WORDS-270 #24-#40)
  ["On your own"] = "Par vous-même",
  ["Fly to %s: about %s"] = "Vol vers %s : env. %s",
  ["Fly to %s: %s"] = "Vol vers %s : %s",
  ["Then ride: at least %s"] = "Puis monture : au moins %s",
  ["In all: at least %s"] = "Au total : au moins %s",
  ["By summon"] = "Par invocation", -- LEN>1.4x (14/9 = 1.56x)
  ["Usually about %s once your driver is ready"] = "En général env. %s une fois le chauffeur prêt",
  ["Saves at least %s"] = "Gagne au moins %s",
  ["Worth at least %s of your time"] = "Vaut au moins %s de votre temps",
  ["At most %s for each minute saved"] = "Au plus %s par minute gagnée",
  ["Worth it at your rate"] = "Rentable à votre tarif",
  ["Costs more than the time it saves, at your rate"] = "Coûte plus que le temps gagné, à votre tarif",
  ["Your time: %s an hour. Change it in Settings."] = "Votre temps : %s de l'heure. Modifiez-le dans Paramètres.",
  ["Your time: %s an hour to start with. Set \"My time is worth\" in Settings."] = "Votre temps : %s de l'heure au départ. Réglez « Valeur de mon temps » dans Paramètres.",
  ["Next time, fly here: about %s from %s."] = "La prochaine fois, volez ici : env. %s depuis %s.",
  ["\"About\" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer."] = "Les durées « env. » sont calculées d'après les trajets, non chronométrées. Les trajets à monture sont en ligne droite : la vraie route est plus longue.",
  ["On your own: fly to %s, about %s, then ride at least %s."] = "Seul : vol vers %s, env. %s, puis au moins %s à monture.",
  ["By summon: %s, usually about %s."] = "Par invocation : %s, en général env. %s.",

  -- D. Settings (WORDS-270 #41-#48)
  ["My time is worth"] = "Valeur de mon temps",
  ["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."] = "Ce que vaut une heure de votre temps, en or. Wuber s'en sert pour vous dire si un tarif vaut le coup avant de réserver. C'est votre chiffre : réglez-le à votre guise.",
  ["Flight map card"] = "Carte des trajets",
  ["Shows the flight paths you're missing and who can summon you there. Nothing is sent."] = "Affiche vos trajets de vol manquants et qui peut vous y invoquer. Rien n'est envoyé.",
  ["Stowaways"] = "Passagers clandestins", -- LEN>1.4x (21/9 = 2.33x)
  ["Little portal creatures to pick up around the world, in new spots every day. Nothing is sent."] = "Petites créatures de portail à recueillir dans le monde, à de nouveaux endroits chaque jour. Rien n'est envoyé.",
  ["Easy pickups"] = "Prises faciles",
  ["Easier games, every time. You can still pick up every Stowaway."] = "Jeux plus faciles, à chaque fois. Vous pouvez toujours recueillir chaque passager clandestin.", -- LEN>1.4x (93/63 = 1.48x)

  -- E. Explore page: Stowaways (WORDS-270 #49-#67)
  ["STOWAWAYS"] = "PASSAGERS CLANDESTINS", -- LEN>1.4x (21/9 = 2.33x)
  ["%d Stowaways out today"] = "%d passagers clandestins dehors aujourd'hui", -- LEN>1.4x (43/22 = 1.95x)
  ["1 Stowaway out today"] = "1 passager clandestin dehors aujourd'hui", -- LEN>1.4x (40/20 = 2.00x)
  ["Rare: %s, %s to %s"] = "Rare : %s, %s à %s",
  ["A Stowaway is here!"] = "Un passager clandestin est ici !", -- LEN>1.4x (32/19 = 1.68x)
  ["Pick it up"] = "Le recueillir",
  ["Signal: %d of 5"] = "Signal : %d sur 5",
  ["Anywhere in %s"] = "N'importe où en %s",
  ["Picked up here today"] = "Recueilli ici aujourd'hui",
  ["Step outside to look"] = "Sortez pour chercher",
  ["Land first"] = "Atterrissez d'abord", -- LEN>1.4x (19/10 = 1.90x)
  ["On another continent"] = "Sur un autre continent",
  ["Finding you..."] = "Localisation...",
  ["Not in combat."] = "Pas en combat.",
  ["Back on your feet first"] = "Relevez-vous d'abord",
  ["Common"] = "Commun",
  ["Uncommon"] = "Inhabituel",
  ["Rare"] = "Rare",
  ["Wait. There's another one!"] = "Attendez. Il y en a un autre !",

  -- F. The two games (WORDS-270 #68-#77)
  ["Give it a lift"] = "Fais-le monter",
  ["Hold the mouse button to lift the pad. Keep it under %s."] = "Maintenez le clic pour lever la plateforme. Gardez-la sous %s.",
  ["Repeat the address"] = "Répète l'adresse",
  ["Watch the runes, then click them in the same order."] = "Observez les runes, puis cliquez dessus dans le même ordre.",
  ["Nice one!"] = "Bravo !",
  ["Perfect!"] = "Parfait !",
  ["Not quite"] = "Pas tout à fait", -- LEN>1.4x (15/9 = 1.67x)
  ["It giggles. Let's make it easier."] = "Il glousse. Rendons cela plus facile.",
  ["Paused: you're in combat"] = "En pause : vous êtes en combat",
  ["Click to carry on"] = "Cliquez pour continuer",

  -- G. Picked up, and the Passenger list (WORDS-270 #78-#102)
  ["Picked up!"] = "Recueilli !",
  ["Clean pickup"] = "Prise sans faute",
  ["Best time: %s"] = "Meilleur temps : %s", -- LEN>1.4x (19/13 = 1.46x)
  ["%s joined your Passenger list"] = "%s a rejoint votre Liste des passagers",
  ["Passenger list"] = "Liste des passagers",
  ["%d of %d picked up"] = "%d sur %d recueillis",
  ["x%d"] = "x%d",
  ["First picked up: %s, %s"] = "Premier recueil : %s, %s",
  ["Still out there"] = "Toujours dehors",
  ["Likes thunderstorms. Out all day."] = "Aime les orages. Dehors toute la journée.",
  ["Waits where the roads meet."] = "Attend là où les routes se croisent.",
  ["Knows a quicker way. Always."] = "Connaît un raccourci. Toujours.",
  ["Has a map. Has opinions."] = "A une carte. A des avis.",
  ["Goes round and round the hills."] = "Tourne en rond dans les collines.",
  ["Never takes the straight road."] = "Ne prend jamais la ligne droite.",
  ["Naps wherever it lands."] = "Fait la sieste où qu'il atterrisse.", -- LEN>1.4x (35/23 = 1.52x)
  ["Only out when it should be asleep."] = "Ne sort que quand il devrait dormir.",
  ["\"Did someone order a spark?\""] = "« Quelqu'un a commandé une étincelle ? »", -- LEN>1.4x (40/28 = 1.43x)
  ["\"Going my way?\""] = "« Même direction ? »",
  ["\"Trust me, it's faster.\""] = "« Crois-moi, c'est plus rapide. »",
  ["\"You missed the turn.\""] = "« Tu as raté le virage. »",
  ["\"Wheee! Again!\""] = "« Youpi ! Encore ! »",
  ["\"Scenic route it is.\""] = "« Va pour la route panoramique. »", -- LEN>1.4x (33/21 = 1.57x)
  ["\"Five more minutes.\""] = "« Encore cinq minutes. »",
  ["\"What day is it?\""] = "« On est quel jour ? »",

  -- H & I. /wuber <place> & What's new card (WORDS-270 #103, #105-#108)
  -- Slash commands and town names (/wuber tanaris, /ride booty bay) stay in English per WORDS-270.md #104.
  ["Know where you're going? Type /wuber tanaris or /ride booty bay."] = "Vous savez où aller ? Tapez /wuber tanaris ou /ride booty bay.",
  ["What's new in Wuber 2.7"] = "Nouveautés de Wuber 2.7",
  ["Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time."] = "Explorer : voyez les trajets de vol manquants, qui peut vous y invoquer et si le tarif vaut votre temps.",
  ["Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list."] = "Passagers clandestins : de petites créatures de portail apparaissent chaque jour. Trouvez-en une, gagnez son jeu et ajoutez-la à votre Liste des passagers.",
  ["Exit the game completely and start it again once: this update adds new files."] = "Quittez complètement le jeu et relancez-le une fois : cette mise à jour ajoute de nouveaux fichiers.",

  -- Approved 14 Dec fallback wordings (WORDS-270 suggested-change pairs)
  ["Find a summon"] = "Trouver une invocation", -- LEN>1.4x (22/13 = 1.69x)
  ["Daily creatures to pick up at places around the world. Nothing is sent to anyone."] = "Des créatures quotidiennes à recueillir partout dans le monde. Rien n'est envoyé à personne.",
  ["Easier games, always. You can still earn every creature."] = "Jeux plus faciles, toujours. Vous pouvez toujours obtenir chaque créature.",
  ["Already picked up here today"] = "Déjà recueilli ici aujourd'hui",
  ["Other continent"] = "Autre continent",
  ["Not in a fight"] = "Pas en combat",
  ["Wait. There is another one."] = "Attendez. Il y en a un autre.",
  ["Hold the mouse button to raise the pad. Keep it under %s."] = "Maintenez le clic pour lever la plateforme. Gardez-la sous %s.",
  ["Hit!"] = "Touché !", -- LEN>1.4x (8/4 = 2.00x)
  ["Missed"] = "Raté",
  ["Paused: you are in a fight"] = "En pause : vous êtes en combat",
  ["Not picked up yet"] = "Pas encore recueilli",
  ["\"Wheee. Again!\""] = "« Youpi. Encore ! »",

  -- STOWAWAYS-WORLD-270.md Section 1: 8 bios + 32 game lines (40 lines)
  ["Fell out of a summon in a thunderstorm and kept the spark."] = "Tombé d'une invocation sous l'orage, et il a gardé l'étincelle.",
  ["\"Zap! Going up!\""] = "« Zap ! On monte ! »",
  ["\"Ooh, do that again!\""] = "« Oh, refais ça ! »",
  ["\"Too quick for you!\""] = "« Trop rapide pour toi ! »",
  ["\"Whoops. Static.\""] = "« Oups. Statique. »",

  ["Has had its thumb out since the very first summon. Not fussy where to."] = "Lève le pouce depuis la toute première invocation. Peu importe où.",
  ["\"A lift! Knew you'd stop.\""] = "« Un trajet ! Je savais que tu t'arrêterais. »", -- LEN>1.4x (46/26 = 1.77x)
  ["\"Thumbs up! Let's go.\""] = "« Pouce levé ! On y va. »",
  ["\"No rush. I can wait.\""] = "« Rien ne presse. Je peux attendre. »", -- LEN>1.4x (37/22 = 1.68x)
  ["\"Next one, maybe.\""] = "« La prochaine, peut-être. »", -- LEN>1.4x (28/18 = 1.56x)

  ["Knows a quicker way to everywhere. Has never once timed it."] = "Connaît un chemin plus court vers partout. Ne l'a jamais chronométré.",
  ["\"Correct. I'm impressed.\""] = "« Exact. Je suis impressionné. »",
  ["\"See? Quicker than walking.\""] = "« Tu vois ? Plus vite qu'à pied. »",
  ["\"Not that one. Think.\""] = "« Pas celle-là. Réfléchis. »",
  ["\"Wrong turn. I'd know.\""] = "« Mauvais virage. Je m'y connais. »", -- LEN>1.4x (35/23 = 1.52x)

  ["Holds the map upside down and still tells you where to turn."] = "Tient la carte à l'envers et vous dit quand même où tourner.",
  ["\"Finally, someone who listens!\""] = "« Enfin quelqu'un qui écoute ! »",
  ["\"Left, left, right. Perfect.\""] = "« Gauche, gauche, droite. Parfait. »",
  ["\"No, no. The OTHER one.\""] = "« Non, non. L'AUTRE. »",
  ["\"I did say second rune.\""] = "« J'avais bien dit la deuxième rune. »", -- LEN>1.4x (38/24 = 1.58x)

  ["Took a roundabout once and never looked for the way off."] = "A pris un rond-point une fois et n'a jamais cherché la sortie.",
  ["\"Wheee! Up we go!\""] = "« Youpi ! On monte ! »",
  ["\"Round and up! Again?\""] = "« En rond vers le haut ! Encore ? »", -- LEN>1.4x (35/22 = 1.59x)
  ["\"Whoops! Round again!\""] = "« Oups ! Encore un tour ! »",
  ["\"Dizzy? Me too!\""] = "« Le tournis ? Moi aussi ! »", -- LEN>1.4x (28/16 = 1.75x)

  ["Wears a cone so it can close any road it likes. Usually the short one."] = "Porte un cône pour fermer la route qu'il veut. Souvent la plus courte.",
  ["\"Oh! The long way worked.\""] = "« Oh ! Le détour a marché. »",
  ["\"Lovely route. Shall we?\""] = "« Jolie route. On y va ? »",
  ["\"Hmm. Road closed. Again?\""] = "« Hmm. Route barrée. Encore ? »",
  ["\"Wrong turning. Nice view, though.\""] = "« Mauvaise bifurcation. Belle vue, cela dit. »",

  ["Missed its connection long ago and got comfy instead."] = "A raté sa correspondance il y a longtemps et s'est installé.",
  ["\"Mmm. Carry me.\""] = "« Mmm. Porte-moi. »",
  ["\"Wake me when we land.\""] = "« Réveille-moi à l'atterrissage. »", -- LEN>1.4x (34/23 = 1.48x)
  ["\"Zzz... huh? Again?\""] = "« Zzz... hein ? Encore ? »",
  ["\"Too bumpy. Gently...\""] = "« Trop de secousses. Doucement... »", -- LEN>1.4x (35/22 = 1.59x)

  ["Came from somewhere it was already tomorrow. Hasn't slept since."] = "Vient d'un endroit où c'était déjà demain. N'a pas dormi depuis.",
  ["\"Is it morning? Let's go!\""] = "« C'est le matin ? On y va ! »",
  ["\"At last. I was wide awake.\""] = "« Enfin. J'étais bien réveillé. »",
  ["\"No... or was that yesterday?\""] = "« Non... ou c'était hier ? »",
  ["\"Too early. Or too late.\""] = "« Trop tôt. Ou trop tard. »",
}
