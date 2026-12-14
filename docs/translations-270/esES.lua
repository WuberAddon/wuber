-- Wuber 2.7.0 translations ahead: esES
-- Terms: Conductor, Pasajero, Invocar/Invocación, Portal, Equipo, Turno, Tarifa, Propina,
--        Mapa de vuelo, Ruta de vuelo, Maestro de vuelo, Recompensa, Ajustes, Combate, Polizón/Polizones, Lista de pasajeros.
-- Creature names (Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag) stay in English.
-- Towns/commands in /wuber tanaris and /ride booty bay stay in English per WORDS-270.md #104.

return {
  -- A. Ride page: the Explore card (WORDS-270 #1-#9)
  ["FLIGHT MAP"] = "MAPA DE VUELO",
  ["EXPLORE"] = "EXPLORAR",
  ["%d of %d flight paths"] = "%d de %d rutas de vuelo",
  ["%d to go · %d with a driver open now"] = "Faltan %d · %d con conductor abierto",
  ["%s: %d of %d. %s: open a flight map there to count it."] = "%s: %d de %d. %s: abre un mapa de vuelo allí para contarlo.",
  ["Fill my flight map"] = "Completar mapa de vuelo",
  ["All %d flight paths. Nice one!"] = "Las %d rutas de vuelo. ¡Bien hecho!",
  ["Flight map %d of %d · %d Stowaways out today"] = "Mapa de vuelo %d de %d · %d polizones hoy",
  ["Flight map %d of %d · 1 Stowaway out today"] = "Mapa de vuelo %d de %d · 1 polizón hoy",
  ["Open any flight map and Wuber starts counting"] = "Abre cualquier mapa de vuelo y Wuber empieza a contar",

  -- B. Explore page: the flight map (WORDS-270 #10-#23)
  ["Explore"] = "Explorar",
  ["Flight map"] = "Mapa de vuelo",
  ["%s: counted"] = "%s: contado",
  ["%s: not counted yet"] = "%s: aún sin contar",
  ["Driver open now"] = "Conductor abierto",
  ["No driver right now"] = "Sin conductor ahora",
  ["%s, %d yards away"] = "%s, a %d m",
  ["From %s, your nearest flight path: a ride of at least %d min"] = "Desde %s, tu ruta más cercana: al menos %d min en montura",
  ["Nobody summons there right now"] = "Ahora mismo nadie invoca allí",
  ["Get me there"] = "Llévame allí",
  ["Pin a bounty"] = "Fijar una recompensa", -- LEN>1.4x (20/12 = 1.67x)
  ["Wuber counts your flight paths when you open a flight map. Nothing is sent."] = "Wuber cuenta tus rutas de vuelo al abrir un mapa de vuelo. No se envía nada.",
  ["Got one of these already? Open the flight map there and it's ticked off."] = "¿Ya tienes alguna de estas? Abre el mapa de vuelo allí y quedará marcada.",
  ["%s: a flight path and %s, %s. One trip, two wins."] = "%s: una ruta de vuelo y %s, %s. Un viaje, dos logros.",

  -- C. Place page: time is gold (WORDS-270 #24-#40)
  ["On your own"] = "Por tu cuenta",
  ["Fly to %s: about %s"] = "Vuelo a %s: unos %s",
  ["Fly to %s: %s"] = "Vuelo a %s: %s",
  ["Then ride: at least %s"] = "Luego en montura: al menos %s",
  ["In all: at least %s"] = "En total: al menos %s",
  ["By summon"] = "Por invocación", -- LEN>1.4x (14/9 = 1.56x)
  ["Usually about %s once your driver is ready"] = "Suele ser unos %s cuando el conductor está listo",
  ["Saves at least %s"] = "Ahorra al menos %s",
  ["Worth at least %s of your time"] = "Vale al menos %s de tu tiempo",
  ["At most %s for each minute saved"] = "Como mucho %s por cada minuto ahorrado",
  ["Worth it at your rate"] = "Merece la pena a tu tarifa",
  ["Costs more than the time it saves, at your rate"] = "Cuesta más que el tiempo que ahorra, a tu tarifa",
  ["Your time: %s an hour. Change it in Settings."] = "Tu tiempo: %s la hora. Cámbialo en Ajustes.",
  ["Your time: %s an hour to start with. Set \"My time is worth\" in Settings."] = "Tu tiempo: %s la hora al principio. Configura \"Mi tiempo vale\" en Ajustes.",
  ["Next time, fly here: about %s from %s."] = "La próxima vez, vuela aquí: unos %s desde %s.",
  ["\"About\" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer."] = "Los tiempos con \"unos\" se calculan con las rutas de vuelo, no se cronometran. En montura es línea recta: el camino real es más largo.",
  ["On your own: fly to %s, about %s, then ride at least %s."] = "Por tu cuenta: vuela a %s, unos %s, y luego al menos %s en montura.",
  ["By summon: %s, usually about %s."] = "Por invocación: %s, suele ser unos %s.",

  -- D. Settings (WORDS-270 #41-#48)
  ["My time is worth"] = "Mi tiempo vale",
  ["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."] = "Cuánto vale una hora de tu tiempo, en oro. Wuber lo usa para decirte si una tarifa merece la pena antes de reservar. Es tu cifra: ajústala a tu gusto.",
  ["Flight map card"] = "Tarjeta de mapa de vuelo", -- LEN>1.4x (24/15 = 1.60x)
  ["Shows the flight paths you're missing and who can summon you there. Nothing is sent."] = "Muestra las rutas de vuelo que te faltan y quién puede invocarte allí. No se envía nada.",
  ["Stowaways"] = "Polizones",
  ["Little portal creatures to pick up around the world, in new spots every day. Nothing is sent."] = "Pequeñas criaturas de portal para recoger por el mundo, en sitios nuevos cada día. No se envía nada.",
  ["Easy pickups"] = "Recogidas fáciles", -- LEN>1.4x (17/12 = 1.42x)
  ["Easier games, every time. You can still pick up every Stowaway."] = "Juegos más fáciles, siempre. Aún puedes recoger a todos los polizones.",

  -- E. Explore page: Stowaways (WORDS-270 #49-#67)
  ["STOWAWAYS"] = "POLIZONES",
  ["%d Stowaways out today"] = "%d polizones sueltos hoy",
  ["1 Stowaway out today"] = "1 polizón suelto hoy",
  ["Rare: %s, %s to %s"] = "Raro: %s, de %s a %s",
  ["A Stowaway is here!"] = "¡Hay un polizón aquí!",
  ["Pick it up"] = "Recogerlo",
  ["Signal: %d of 5"] = "Señal: %d de 5",
  ["Anywhere in %s"] = "En cualquier punto de %s", -- LEN>1.4x (24/14 = 1.71x)
  ["Picked up here today"] = "Recogido aquí hoy",
  ["Step outside to look"] = "Sal fuera para buscar",
  ["Land first"] = "Aterriza primero", -- LEN>1.4x (16/10 = 1.60x)
  ["On another continent"] = "En otro continente",
  ["Finding you..."] = "Buscándote...",
  ["Not in combat."] = "No en combate.",
  ["Back on your feet first"] = "Primero ponte en pie",
  ["Common"] = "Común",
  ["Uncommon"] = "Poco común",
  ["Rare"] = "Raro",
  ["Wait. There's another one!"] = "¡Espera! ¡Hay otro más!",

  -- F. The two games (WORDS-270 #68-#77)
  ["Give it a lift"] = "Súbelo arriba",
  ["Hold the mouse button to lift the pad. Keep it under %s."] = "Mantén pulsado el ratón para subir la plataforma. Mantenla bajo %s.",
  ["Repeat the address"] = "Repite la dirección",
  ["Watch the runes, then click them in the same order."] = "Fíjate en las runas y haz clic en ellas en el mismo orden.",
  ["Nice one!"] = "¡Bien hecho!",
  ["Perfect!"] = "¡Perfecto!",
  ["Not quite"] = "Casi",
  ["It giggles. Let's make it easier."] = "Se ríe. Hagámoslo más fácil.",
  ["Paused: you're in combat"] = "En pausa: estás en combate",
  ["Click to carry on"] = "Haz clic para seguir",

  -- G. Picked up, and the Passenger list (WORDS-270 #78-#102)
  ["Picked up!"] = "¡Recogido!",
  ["Clean pickup"] = "Recogida limpia",
  ["Best time: %s"] = "Mejor tiempo: %s",
  ["%s joined your Passenger list"] = "%s se unió a tu Lista de pasajeros",
  ["Passenger list"] = "Lista de pasajeros",
  ["%d of %d picked up"] = "%d de %d recogidos",
  ["x%d"] = "x%d",
  ["First picked up: %s, %s"] = "Primera recogida: %s, %s",
  ["Still out there"] = "Aún por ahí",
  ["Likes thunderstorms. Out all day."] = "Le gustan las tormentas. Fuera todo el día.",
  ["Waits where the roads meet."] = "Espera donde se cruzan los caminos.",
  ["Knows a quicker way. Always."] = "Conoce un atajo. Siempre.",
  ["Has a map. Has opinions."] = "Tiene mapa. Tiene opiniones.",
  ["Goes round and round the hills."] = "Da vueltas y vueltas por las colinas.",
  ["Never takes the straight road."] = "Nunca toma el camino recto.",
  ["Naps wherever it lands."] = "Echa una siesta donde aterriza.",
  ["Only out when it should be asleep."] = "Solo sale cuando debería estar durmiendo.",
  ["\"Did someone order a spark?\""] = "\"¿Alguien pidió una chispa?\"",
  ["\"Going my way?\""] = "\"¿Vas en mi dirección?\"", -- LEN>1.4x (23/15 = 1.53x)
  ["\"Trust me, it's faster.\""] = "\"Créeme, es más rápido.\"",
  ["\"You missed the turn.\""] = "\"Te pasaste el desvío.\"",
  ["\"Wheee! Again!\""] = "\"¡Yuju! ¡Otra vez!\"",
  ["\"Scenic route it is.\""] = "\"Pues ruta panorámica.\"",
  ["\"Five more minutes.\""] = "\"Cinco minutos más.\"",
  ["\"What day is it?\""] = "\"¿Qué día es hoy?\"",

  -- H & I. /wuber <place> & What's new card (WORDS-270 #103, #105-#108)
  -- Slash commands and town names (/wuber tanaris, /ride booty bay) stay in English per WORDS-270.md #104.
  ["Know where you're going? Type /wuber tanaris or /ride booty bay."] = "¿Sabes adónde vas? Escribe /wuber tanaris o /ride booty bay.",
  ["What's new in Wuber 2.7"] = "Novedades de Wuber 2.7",
  ["Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time."] = "Explorar: consulta las rutas de vuelo que te faltan, quién puede invocarte allí y si la tarifa merece tu tiempo.",
  ["Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list."] = "Polizones: pequeñas criaturas de portal aparecen por el mundo cada día. Encuentra una, gana su juego y añádela a tu Lista de pasajeros.",
  ["Exit the game completely and start it again once: this update adds new files."] = "Sal del juego por completo y vuelve a iniciarlo una vez: esta actualización añade archivos nuevos.",

  -- Approved 14 Dec fallback wordings (WORDS-270 suggested-change pairs)
  ["Find a summon"] = "Buscar invocación",
  ["Daily creatures to pick up at places around the world. Nothing is sent to anyone."] = "Criaturas diarias para recoger por todo el mundo. No se envía nada a nadie.",
  ["Easier games, always. You can still earn every creature."] = "Juegos más fáciles, siempre. Aún puedes conseguir cada criatura.",
  ["Already picked up here today"] = "Ya recogido aquí hoy",
  ["Other continent"] = "Otro continente",
  ["Not in a fight"] = "No en combate",
  ["Wait. There is another one."] = "Espera. Hay otro más.",
  ["Hold the mouse button to raise the pad. Keep it under %s."] = "Mantén pulsado el ratón para subir la plataforma. Mantenla bajo %s.",
  ["Hit!"] = "¡Acierto!", -- LEN>1.4x (9/4 = 2.25x)
  ["Missed"] = "Fallaste",
  ["Paused: you are in a fight"] = "En pausa: estás en combate",
  ["Not picked up yet"] = "Aún sin recoger",
  ["\"Wheee. Again!\""] = "\"¡Yuju! Otra vez.\"",

  -- STOWAWAYS-WORLD-270.md Section 1: 8 bios + 32 game lines (40 lines)
  ["Fell out of a summon in a thunderstorm and kept the spark."] = "Cayó de una invocación en plena tormenta y se quedó la chispa.",
  ["\"Zap! Going up!\""] = "\"¡Zas! ¡Para arriba!\"",
  ["\"Ooh, do that again!\""] = "\"¡Oh, hazlo otra vez!\"",
  ["\"Too quick for you!\""] = "\"¡Demasiado rápido para ti!\"",
  ["\"Whoops. Static.\""] = "\"Uy. Estática.\"",

  ["Has had its thumb out since the very first summon. Not fussy where to."] = "Lleva haciendo dedo desde la primera invocación. No le importa el destino.",
  ["\"A lift! Knew you'd stop.\""] = "\"¡Un viaje! Sabía que pararías.\"",
  ["\"Thumbs up! Let's go.\""] = "\"¡Pulgar arriba! Vamos.\"",
  ["\"No rush. I can wait.\""] = "\"Sin prisa. Puedo esperar.\"",
  ["\"Next one, maybe.\""] = "\"La próxima, quizá.\"",

  ["Knows a quicker way to everywhere. Has never once timed it."] = "Conoce un atajo a todas partes. Nunca lo ha cronometrado.",
  ["\"Correct. I'm impressed.\""] = "\"Correcto. Me impresionas.\"",
  ["\"See? Quicker than walking.\""] = "\"¿Ves? Más rápido que andando.\"",
  ["\"Not that one. Think.\""] = "\"Esa no. Piensa.\"",
  ["\"Wrong turn. I'd know.\""] = "\"Desvío equivocado. Lo sé bien.\"",

  ["Holds the map upside down and still tells you where to turn."] = "Sujeta el mapa al revés y aun así te dice dónde girar.",
  ["\"Finally, someone who listens!\""] = "\"¡Por fin alguien que escucha!\"",
  ["\"Left, left, right. Perfect.\""] = "\"Izquierda, izquierda, derecha. Perfecto.\"", -- LEN>1.4x (42/29 = 1.45x)
  ["\"No, no. The OTHER one.\""] = "\"No, no. La OTRA.\"",
  ["\"I did say second rune.\""] = "\"Ya dije la segunda runa.\"",

  ["Took a roundabout once and never looked for the way off."] = "Entró en una rotonda una vez y nunca buscó la salida.",
  ["\"Wheee! Up we go!\""] = "\"¡Yuju! ¡Arriba!\"",
  ["\"Round and up! Again?\""] = "\"¡Girando hacia arriba! ¿Otra vez?\"", -- LEN>1.4x (35/22 = 1.59x)
  ["\"Whoops! Round again!\""] = "\"¡Uy! ¡Otra vuelta!\"",
  ["\"Dizzy? Me too!\""] = "\"¿Mareado? ¡Yo también!\"", -- LEN>1.4x (24/16 = 1.50x)

  ["Wears a cone so it can close any road it likes. Usually the short one."] = "Lleva un cono para cortar cualquier camino. Casi siempre el corto.",
  ["\"Oh! The long way worked.\""] = "\"¡Oh! El rodeo funcionó.\"",
  ["\"Lovely route. Shall we?\""] = "\"Bonita ruta. ¿Vamos?\"",
  ["\"Hmm. Road closed. Again?\""] = "\"Hmm. Camino cortado. ¿Otra vez?\"",
  ["\"Wrong turning. Nice view, though.\""] = "\"Giro equivocado. Buena vista, eso sí.\"",

  ["Missed its connection long ago and got comfy instead."] = "Perdió su conexión hace mucho y prefirió ponerse cómodo.",
  ["\"Mmm. Carry me.\""] = "\"Mmm. Llévame.\"",
  ["\"Wake me when we land.\""] = "\"Despiértame al aterrizar.\"",
  ["\"Zzz... huh? Again?\""] = "\"Zzz... ¿eh? ¿Otra vez?\"",
  ["\"Too bumpy. Gently...\""] = "\"Demasiados baches. Despacio...\"", -- LEN>1.4x (32/22 = 1.45x)

  ["Came from somewhere it was already tomorrow. Hasn't slept since."] = "Vino de un lugar donde ya era mañana. No ha dormido desde entonces.",
  ["\"Is it morning? Let's go!\""] = "\"¿Ya es de día? ¡Vamos!\"",
  ["\"At last. I was wide awake.\""] = "\"Por fin. Estaba bien despierto.\"",
  ["\"No... or was that yesterday?\""] = "\"No... ¿o eso fue ayer?\"",
  ["\"Too early. Or too late.\""] = "\"Demasiado pronto. O demasiado tarde.\"", -- LEN>1.4x (38/25 = 1.52x)
}
