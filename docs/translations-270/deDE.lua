-- Wuber 2.7.0 translations ahead: deDE
-- Terms: Fahrer, Fahrgast/Fahrgäste, Beschwören/Beschwörung, Portal, Crew, Schicht, Fahrpreis, Trinkgeld,
--        Flugkarte, Flugroute, Flugmeister, Kopfgeld, Einstellungen, Kampf, Blinder Passagier / Blinde Passagiere, Passagierliste.
-- Creature names (Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag) stay in English.
-- Towns/commands in /wuber tanaris and /ride booty bay stay in English per WORDS-270.md #104.

return {
  -- A. Ride page: the Explore card (WORDS-270 #1-#9)
  ["FLIGHT MAP"] = "FLUGKARTE",
  ["EXPLORE"] = "ERKUNDEN",
  ["%d of %d flight paths"] = "%d von %d Flugrouten",
  ["%d to go · %d with a driver open now"] = "%d offen · %d mit offenem Fahrer jetzt",
  ["%s: %d of %d. %s: open a flight map there to count it."] = "%s: %d von %d. %s: Öffne dort eine Flugkarte zum Zählen.",
  ["Fill my flight map"] = "Flugkarte füllen",
  ["All %d flight paths. Nice one!"] = "Alle %d Flugrouten. Gut gemacht!",
  ["Flight map %d of %d · %d Stowaways out today"] = "Flugkarte %d von %d · %d Blinde Passagiere heute",
  ["Flight map %d of %d · 1 Stowaway out today"] = "Flugkarte %d von %d · 1 Blinder Passagier heute",
  ["Open any flight map and Wuber starts counting"] = "Öffne eine Flugkarte und Wuber zählt mit",

  -- B. Explore page: the flight map (WORDS-270 #10-#23)
  ["Explore"] = "Erkunden",
  ["Flight map"] = "Flugkarte",
  ["%s: counted"] = "%s: gezählt",
  ["%s: not counted yet"] = "%s: noch nicht gezählt",
  ["Driver open now"] = "Fahrer jetzt offen",
  ["No driver right now"] = "Gerade kein Fahrer",
  ["%s, %d yards away"] = "%s, %d Meter entfernt",
  ["From %s, your nearest flight path: a ride of at least %d min"] = "Ab %s, deiner nächsten Flugroute: mindestens %d Min. Ritt",
  ["Nobody summons there right now"] = "Gerade beschwört niemand dorthin",
  ["Get me there"] = "Bring mich hin",
  ["Pin a bounty"] = "Kopfgeld anheften", -- LEN>1.4x (17/12 = 1.42x)
  ["Wuber counts your flight paths when you open a flight map. Nothing is sent."] = "Wuber zählt deine Flugrouten, wenn du eine Flugkarte öffnest. Nichts wird gesendet.",
  ["Got one of these already? Open the flight map there and it's ticked off."] = "Schon eine davon gelernt? Öffne dort die Flugkarte, dann wird sie abgehakt.",
  ["%s: a flight path and %s, %s. One trip, two wins."] = "%s: eine Flugroute und %s, %s. Eine Fahrt, zwei Treffer.",

  -- C. Place page: time is gold (WORDS-270 #24-#40)
  ["On your own"] = "Auf eigene Faust", -- LEN>1.4x (16/11 = 1.45x)
  ["Fly to %s: about %s"] = "Flug nach %s: etwa %s",
  ["Fly to %s: %s"] = "Flug nach %s: %s",
  ["Then ride: at least %s"] = "Dann reiten: mindestens %s",
  ["In all: at least %s"] = "Insgesamt: mindestens %s",
  ["By summon"] = "Per Beschwörung", -- LEN>1.4x (15/9 = 1.67x)
  ["Usually about %s once your driver is ready"] = "Meist etwa %s, sobald dein Fahrer bereit ist",
  ["Saves at least %s"] = "Spart mindestens %s",
  ["Worth at least %s of your time"] = "Mindestens %s deiner Zeit wert",
  ["At most %s for each minute saved"] = "Höchstens %s pro gesparter Minute",
  ["Worth it at your rate"] = "Lohnt sich zu deinem Satz",
  ["Costs more than the time it saves, at your rate"] = "Kostet mehr als die gesparte Zeit zu deinem Satz",
  ["Your time: %s an hour. Change it in Settings."] = "Deine Zeit: %s pro Stunde. Ändern in den Einstellungen.",
  ["Your time: %s an hour to start with. Set \"My time is worth\" in Settings."] = "Deine Zeit: anfangs %s pro Stunde. Stelle „Wert meiner Zeit“ in den Einstellungen ein.",
  ["Next time, fly here: about %s from %s."] = "Beim nächsten Mal hierher fliegen: etwa %s ab %s.",
  ["\"About\" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer."] = "„Etwa“-Zeiten sind aus Flugrouten berechnet, nicht gestoppt. Ritte sind Luftlinie im Reittempo: der echte Weg ist länger.",
  ["On your own: fly to %s, about %s, then ride at least %s."] = "Allein: Flug nach %s, etwa %s, dann mindestens %s reiten.",
  ["By summon: %s, usually about %s."] = "Per Beschwörung: %s, meist etwa %s.",

  -- D. Settings (WORDS-270 #41-#48)
  ["My time is worth"] = "Wert meiner Zeit",
  ["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."] = "Was dir eine Stunde deiner Zeit in Gold wert ist. Wuber zeigt dir damit vor der Buchung, ob sich ein Fahrpreis lohnt. Dein Wert: stelle ihn ein, wie du magst.",
  ["Flight map card"] = "Flugkarten-Karte",
  ["Shows the flight paths you're missing and who can summon you there. Nothing is sent."] = "Zeigt fehlende Flugrouten und wer dich dorthin beschwören kann. Nichts wird gesendet.",
  ["Stowaways"] = "Blinde Passagiere", -- LEN>1.4x (17/9 = 1.89x)
  ["Little portal creatures to pick up around the world, in new spots every day. Nothing is sent."] = "Kleine Portalwesen zum Mitnehmen überall in der Welt, jeden Tag an neuen Orten. Nichts wird gesendet.",
  ["Easy pickups"] = "Leichtes Mitnehmen", -- LEN>1.4x (18/12 = 1.50x)
  ["Easier games, every time. You can still pick up every Stowaway."] = "Immer leichtere Spiele. Du kannst trotzdem jeden Blinden Passagier mitnehmen.",

  -- E. Explore page: Stowaways (WORDS-270 #49-#67)
  ["STOWAWAYS"] = "BLINDE PASSAGIERE", -- LEN>1.4x (17/9 = 1.89x)
  ["%d Stowaways out today"] = "%d Blinde Passagiere heute unterwegs", -- LEN>1.4x (36/22 = 1.64x)
  ["1 Stowaway out today"] = "1 Blinder Passagier heute unterwegs", -- LEN>1.4x (35/20 = 1.75x)
  ["Rare: %s, %s to %s"] = "Selten: %s, %s bis %s",
  ["A Stowaway is here!"] = "Hier ist ein Blinder Passagier!", -- LEN>1.4x (31/19 = 1.63x)
  ["Pick it up"] = "Mitnehmen",
  ["Signal: %d of 5"] = "Signal: %d von 5",
  ["Anywhere in %s"] = "Irgendwo in %s",
  ["Picked up here today"] = "Heute hier mitgenommen",
  ["Step outside to look"] = "Geh zum Suchen nach draußen",
  ["Land first"] = "Erst landen",
  ["On another continent"] = "Auf anderem Kontinent",
  ["Finding you..."] = "Suche dich...",
  ["Not in combat."] = "Nicht im Kampf.",
  ["Back on your feet first"] = "Erst wieder auf die Beine",
  ["Common"] = "Häufig",
  ["Uncommon"] = "Ungewöhnlich", -- LEN>1.4x (12/8 = 1.50x)
  ["Rare"] = "Selten", -- LEN>1.4x (6/4 = 1.50x)
  ["Wait. There's another one!"] = "Warte. Da ist noch einer!",

  -- F. The two games (WORDS-270 #68-#77)
  ["Give it a lift"] = "Nimm es mit hoch",
  ["Hold the mouse button to lift the pad. Keep it under %s."] = "Maustaste gedrückt halten, um die Plattform zu heben. Halte sie unter %s.",
  ["Repeat the address"] = "Adresse wiederholen",
  ["Watch the runes, then click them in the same order."] = "Beobachte die Runen und klicke sie in derselben Reihenfolge an.",
  ["Nice one!"] = "Gut gemacht!",
  ["Perfect!"] = "Perfekt!",
  ["Not quite"] = "Nicht ganz",
  ["It giggles. Let's make it easier."] = "Es kichert. Machen wir es leichter.",
  ["Paused: you're in combat"] = "Pausiert: Du bist im Kampf",
  ["Click to carry on"] = "Klicken zum Weitermachen", -- LEN>1.4x (24/17 = 1.41x)

  -- G. Picked up, and the Passenger list (WORDS-270 #78-#102)
  ["Picked up!"] = "Mitgenommen!",
  ["Clean pickup"] = "Sauber mitgenommen", -- LEN>1.4x (18/12 = 1.50x)
  ["Best time: %s"] = "Bestzeit: %s",
  ["%s joined your Passenger list"] = "%s steht jetzt in deiner Passagierliste",
  ["Passenger list"] = "Passagierliste",
  ["%d of %d picked up"] = "%d von %d mitgenommen",
  ["x%d"] = "x%d",
  ["First picked up: %s, %s"] = "Zuerst mitgenommen: %s, %s",
  ["Still out there"] = "Noch da draußen",
  ["Likes thunderstorms. Out all day."] = "Mag Gewitter. Den ganzen Tag unterwegs.",
  ["Waits where the roads meet."] = "Wartet dort, wo sich die Straßen kreuzen.", -- LEN>1.4x (41/27 = 1.52x)
  ["Knows a quicker way. Always."] = "Kennt einen schnelleren Weg. Immer.",
  ["Has a map. Has opinions."] = "Hat eine Karte. Hat Meinungen.",
  ["Goes round and round the hills."] = "Dreht Runde um Runde durch die Hügel.",
  ["Never takes the straight road."] = "Nimmt nie den geraden Weg.",
  ["Naps wherever it lands."] = "Schläft überall ein, wo es landet.", -- LEN>1.4x (34/23 = 1.48x)
  ["Only out when it should be asleep."] = "Nur unterwegs, wenn es schlafen sollte.",
  ["\"Did someone order a spark?\""] = "„Hat jemand einen Funken bestellt?“",
  ["\"Going my way?\""] = "„Gleiche Richtung?“",
  ["\"Trust me, it's faster.\""] = "„Glaub mir, so geht's schneller.“",
  ["\"You missed the turn.\""] = "„Du hast die Abzweigung verpasst.“", -- LEN>1.4x (34/22 = 1.55x)
  ["\"Wheee! Again!\""] = "„Huiii! Nochmal!“",
  ["\"Scenic route it is.\""] = "„Dann eben die Panoramaroute.“", -- LEN>1.4x (30/21 = 1.43x)
  ["\"Five more minutes.\""] = "„Noch fünf Minuten.“",
  ["\"What day is it?\""] = "„Welcher Tag ist heute?“", -- LEN>1.4x (24/17 = 1.41x)

  -- H & I. /wuber <place> & What's new card (WORDS-270 #103, #105-#108)
  -- Slash commands and town names (/wuber tanaris, /ride booty bay) stay in English per WORDS-270.md #104.
  ["Know where you're going? Type /wuber tanaris or /ride booty bay."] = "Du weißt schon, wohin? Tippe /wuber tanaris oder /ride booty bay.",
  ["What's new in Wuber 2.7"] = "Neu in Wuber 2.7",
  ["Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time."] = "Erkunden: Sieh fehlende Flugrouten, wer dich dorthin beschwören kann und ob sich der Fahrpreis für deine Zeit lohnt.",
  ["Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list."] = "Blinde Passagiere: Kleine Portalwesen tauchen jeden Tag weltweit auf. Finde eines, gewinne sein Spiel und nimm es in deine Passagierliste auf.",
  ["Exit the game completely and start it again once: this update adds new files."] = "Beende das Spiel vollständig und starte es einmal neu: Dieses Update bringt neue Dateien.",

  -- Approved 14 Dec fallback wordings (WORDS-270 suggested-change pairs)
  ["Find a summon"] = "Beschwörung finden",
  ["Daily creatures to pick up at places around the world. Nothing is sent to anyone."] = "Tägliche Wesen zum Mitnehmen an Orten in aller Welt. Nichts wird an irgendwen gesendet.",
  ["Easier games, always. You can still earn every creature."] = "Immer leichtere Spiele. Du kannst trotzdem jedes Wesen bekommen.",
  ["Already picked up here today"] = "Heute hier schon mitgenommen",
  ["Other continent"] = "Anderer Kontinent",
  ["Not in a fight"] = "Nicht im Kampf",
  ["Wait. There is another one."] = "Warte. Da ist noch einer.",
  ["Hold the mouse button to raise the pad. Keep it under %s."] = "Maustaste gedrückt halten, um die Plattform zu heben. Halte sie unter %s.",
  ["Hit!"] = "Treffer!", -- LEN>1.4x (8/4 = 2.00x)
  ["Missed"] = "Daneben",
  ["Paused: you are in a fight"] = "Pausiert: Du bist im Kampf",
  ["Not picked up yet"] = "Noch nicht mitgenommen",
  ["\"Wheee. Again!\""] = "„Huiii. Nochmal!“",

  -- STOWAWAYS-WORLD-270.md Section 1: 8 bios + 32 game lines (40 lines)
  ["Fell out of a summon in a thunderstorm and kept the spark."] = "Fiel bei einem Gewitter aus einer Beschwörung und behielt den Funken.",
  ["\"Zap! Going up!\""] = "„Zapp! Aufwärts!“",
  ["\"Ooh, do that again!\""] = "„Ooh, mach das nochmal!“",
  ["\"Too quick for you!\""] = "„Zu schnell für dich!“",
  ["\"Whoops. Static.\""] = "„Ups. Statik.“",

  ["Has had its thumb out since the very first summon. Not fussy where to."] = "Hält seit der allerersten Beschwörung den Daumen raus. Ziel egal.",
  ["\"A lift! Knew you'd stop.\""] = "„Eine Mitfahrgelegenheit! Wusste, du hältst an.“", -- LEN>1.4x (48/26 = 1.85x)
  ["\"Thumbs up! Let's go.\""] = "„Daumen hoch! Los geht's.“",
  ["\"No rush. I can wait.\""] = "„Keine Eile. Ich kann warten.“",
  ["\"Next one, maybe.\""] = "„Vielleicht beim nächsten.“", -- LEN>1.4x (27/18 = 1.50x)

  ["Knows a quicker way to everywhere. Has never once timed it."] = "Kennt überallhin eine Abkürzung. Hat noch nie die Zeit gestoppt.",
  ["\"Correct. I'm impressed.\""] = "„Richtig. Bin beeindruckt.“",
  ["\"See? Quicker than walking.\""] = "„Siehst du? Schneller als laufen.“",
  ["\"Not that one. Think.\""] = "„Nicht die. Denk nach.“",
  ["\"Wrong turn. I'd know.\""] = "„Falsch abgebogen. Ich merk sowas.“", -- LEN>1.4x (35/23 = 1.52x)

  ["Holds the map upside down and still tells you where to turn."] = "Hält die Karte falsch herum und sagt dir trotzdem, wo du abbiegen sollst.",
  ["\"Finally, someone who listens!\""] = "„Endlich hört mal jemand zu!“",
  ["\"Left, left, right. Perfect.\""] = "„Links, links, rechts. Perfekt.“",
  ["\"No, no. The OTHER one.\""] = "„Nein, nein. Die ANDERE.“",
  ["\"I did say second rune.\""] = "„Ich sagte doch zweite Rune.“",

  ["Took a roundabout once and never looked for the way off."] = "Fuhr einmal in einen Kreisverkehr und suchte nie die Ausfahrt.",
  ["\"Wheee! Up we go!\""] = "„Huiii! Hoch geht's!“",
  ["\"Round and up! Again?\""] = "„Im Kreis nach oben! Nochmal?“",
  ["\"Whoops! Round again!\""] = "„Ups! Noch eine Runde!“",
  ["\"Dizzy? Me too!\""] = "„Schwindelig? Mir auch!“", -- LEN>1.4x (24/16 = 1.50x)

  ["Wears a cone so it can close any road it likes. Usually the short one."] = "Trägt ein Hütchen, um jede Straße zu sperren. Meist die kurze.",
  ["\"Oh! The long way worked.\""] = "„Oh! Der Umweg hat geklappt.“",
  ["\"Lovely route. Shall we?\""] = "„Schöne Strecke. Wollen wir?“",
  ["\"Hmm. Road closed. Again?\""] = "„Hmm. Straße gesperrt. Nochmal?“",
  ["\"Wrong turning. Nice view, though.\""] = "„Falsch abgebogen. Aber schöne Aussicht.“",

  ["Missed its connection long ago and got comfy instead."] = "Hat längst den Anschluss verpasst und es sich gemütlich gemacht.",
  ["\"Mmm. Carry me.\""] = "„Mmm. Trag mich.“",
  ["\"Wake me when we land.\""] = "„Weck mich bei der Landung.“",
  ["\"Zzz... huh? Again?\""] = "„Zzz... hä? Nochmal?“",
  ["\"Too bumpy. Gently...\""] = "„Zu holprig. Sanft...“",

  ["Came from somewhere it was already tomorrow. Hasn't slept since."] = "Kam von dort, wo schon morgen war. Hat seitdem nicht geschlafen.",
  ["\"Is it morning? Let's go!\""] = "„Ist schon Morgen? Los geht's!“",
  ["\"At last. I was wide awake.\""] = "„Endlich. Ich war hellwach.“",
  ["\"No... or was that yesterday?\""] = "„Nein... oder war das gestern?“",
  ["\"Too early. Or too late.\""] = "„Zu früh. Oder zu spät.“",
}
