-- Wuber 2.7.0 translations ahead: ptBR
-- Terms: Motorista, Passageiro, Evocar/Evocação, Portal, Equipe, Turno, Tarifa, Gorjeta,
--        Mapa de voo, Rota de voo, Mestre de voo, Recompensa, Configurações, Combate, Clandestino/Clandestinos, Lista de passageiros.
-- Gender: Wuber is masculine (o Wuber, do Wuber) per TRANSLATION-REVIEW-265.md.
-- Creature names (Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag) stay in English.
-- Towns/commands in /wuber tanaris and /ride booty bay stay in English per WORDS-270.md #104.

return {
  -- A. Ride page: the Explore card (WORDS-270 #1-#9)
  ["FLIGHT MAP"] = "MAPA DE VOO",
  ["EXPLORE"] = "EXPLORAR",
  ["%d of %d flight paths"] = "%d de %d rotas de voo",
  ["%d to go · %d with a driver open now"] = "Faltam %d · %d com motorista aberto",
  ["%s: %d of %d. %s: open a flight map there to count it."] = "%s: %d de %d. %s: abra um mapa de voo lá para contar.",
  ["Fill my flight map"] = "Completar mapa de voo",
  ["All %d flight paths. Nice one!"] = "Todas as %d rotas de voo. Muito bem!",
  ["Flight map %d of %d · %d Stowaways out today"] = "Mapa de voo %d de %d · %d clandestinos hoje",
  ["Flight map %d of %d · 1 Stowaway out today"] = "Mapa de voo %d de %d · 1 clandestino hoje",
  ["Open any flight map and Wuber starts counting"] = "Abra qualquer mapa de voo e o Wuber começa a contar",

  -- B. Explore page: the flight map (WORDS-270 #10-#23)
  ["Explore"] = "Explorar",
  ["Flight map"] = "Mapa de voo",
  ["%s: counted"] = "%s: contado",
  ["%s: not counted yet"] = "%s: ainda não contado",
  ["Driver open now"] = "Motorista aberto",
  ["No driver right now"] = "Sem motorista agora",
  ["%s, %d yards away"] = "%s, a %d metros",
  ["From %s, your nearest flight path: a ride of at least %d min"] = "De %s, sua rota mais próxima: ao menos %d min de montaria",
  ["Nobody summons there right now"] = "Ninguém evoca para lá agora",
  ["Get me there"] = "Leve-me lá",
  ["Pin a bounty"] = "Fixar uma recompensa", -- LEN>1.4x (20/12 = 1.67x)
  ["Wuber counts your flight paths when you open a flight map. Nothing is sent."] = "O Wuber conta suas rotas de voo quando você abre um mapa de voo. Nada é enviado.",
  ["Got one of these already? Open the flight map there and it's ticked off."] = "Já tem uma dessas? Abra o mapa de voo lá para marcá-la.",
  ["%s: a flight path and %s, %s. One trip, two wins."] = "%s: uma rota de voo e %s, %s. Uma viagem, duas conquistas.",

  -- C. Place page: time is gold (WORDS-270 #24-#40)
  ["On your own"] = "Por conta própria", -- LEN>1.4x (17/11 = 1.55x)
  ["Fly to %s: about %s"] = "Voo para %s: cerca de %s",
  ["Fly to %s: %s"] = "Voo para %s: %s",
  ["Then ride: at least %s"] = "Depois montaria: ao menos %s",
  ["In all: at least %s"] = "No total: ao menos %s",
  ["By summon"] = "Por evocação",
  ["Usually about %s once your driver is ready"] = "Em geral cerca de %s quando o motorista está pronto",
  ["Saves at least %s"] = "Poupa ao menos %s",
  ["Worth at least %s of your time"] = "Vale ao menos %s do seu tempo",
  ["At most %s for each minute saved"] = "No máximo %s por minuto poupado",
  ["Worth it at your rate"] = "Vale a pena na sua taxa",
  ["Costs more than the time it saves, at your rate"] = "Custa mais do que o tempo que poupa, na sua taxa",
  ["Your time: %s an hour. Change it in Settings."] = "Seu tempo: %s por hora. Mude em Configurações.",
  ["Your time: %s an hour to start with. Set \"My time is worth\" in Settings."] = "Seu tempo: %s por hora de início. Ajuste \"Meu tempo vale\" em Configurações.",
  ["Next time, fly here: about %s from %s."] = "Da próxima vez, voe para cá: cerca de %s de %s.",
  ["\"About\" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer."] = "Tempos com \"cerca de\" são calculados pelas rotas de voo, não cronometrados. De montaria é linha reta: o caminho real é maior.",
  ["On your own: fly to %s, about %s, then ride at least %s."] = "Por conta própria: voe para %s, cerca de %s, depois ao menos %s de montaria.",
  ["By summon: %s, usually about %s."] = "Por evocação: %s, em geral cerca de %s.",

  -- D. Settings (WORDS-270 #41-#48)
  ["My time is worth"] = "Meu tempo vale",
  ["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."] = "Quanto vale uma hora do seu tempo, em ouro. O Wuber usa isso para dizer se uma tarifa compensa antes de pedir. O valor é seu: ajuste como quiser.",
  ["Flight map card"] = "Cartão do mapa de voo",
  ["Shows the flight paths you're missing and who can summon you there. Nothing is sent."] = "Mostra as rotas de voo que faltam e quem pode evocar você lá. Nada é enviado.",
  ["Stowaways"] = "Clandestinos",
  ["Little portal creatures to pick up around the world, in new spots every day. Nothing is sent."] = "Pequenas criaturas de portal para recolher pelo mundo, em novos pontos todo dia. Nada é enviado.",
  ["Easy pickups"] = "Recolhas fáceis",
  ["Easier games, every time. You can still pick up every Stowaway."] = "Jogos mais fáceis, sempre. Você ainda pode recolher todos os clandestinos.",

  -- E. Explore page: Stowaways (WORDS-270 #49-#67)
  ["STOWAWAYS"] = "CLANDESTINOS",
  ["%d Stowaways out today"] = "%d clandestinos à solta hoje",
  ["1 Stowaway out today"] = "1 clandestino à solta hoje",
  ["Rare: %s, %s to %s"] = "Raro: %s, de %s a %s",
  ["A Stowaway is here!"] = "Há um clandestino aqui!",
  ["Pick it up"] = "Recolher",
  ["Signal: %d of 5"] = "Sinal: %d de 5",
  ["Anywhere in %s"] = "Em qualquer lugar de %s", -- LEN>1.4x (23/14 = 1.64x)
  ["Picked up here today"] = "Recolhido aqui hoje",
  ["Step outside to look"] = "Saia para procurar",
  ["Land first"] = "Pouse primeiro",
  ["On another continent"] = "Em outro continente",
  ["Finding you..."] = "Localizando você...",
  ["Not in combat."] = "Não em combate.",
  ["Back on your feet first"] = "Levante-se primeiro",
  ["Common"] = "Comum",
  ["Uncommon"] = "Incomum",
  ["Rare"] = "Raro",
  ["Wait. There's another one!"] = "Espere. Tem mais um!",

  -- F. The two games (WORDS-270 #68-#77)
  ["Give it a lift"] = "Dê uma carona",
  ["Hold the mouse button to lift the pad. Keep it under %s."] = "Segure o botão do mouse para subir a plataforma. Mantenha-a sob %s.",
  ["Repeat the address"] = "Repita o endereço",
  ["Watch the runes, then click them in the same order."] = "Observe as runas e clique nelas na mesma ordem.",
  ["Nice one!"] = "Muito bem!",
  ["Perfect!"] = "Perfeito!",
  ["Not quite"] = "Quase lá",
  ["It giggles. Let's make it easier."] = "Ele dá risadinha. Vamos facilitar.",
  ["Paused: you're in combat"] = "Pausado: você está em combate",
  ["Click to carry on"] = "Clique para continuar",

  -- G. Picked up, and the Passenger list (WORDS-270 #78-#102)
  ["Picked up!"] = "Recolhido!",
  ["Clean pickup"] = "Recolha limpa",
  ["Best time: %s"] = "Melhor tempo: %s",
  ["%s joined your Passenger list"] = "%s entrou na sua Lista de passageiros",
  ["Passenger list"] = "Lista de passageiros", -- LEN>1.4x (20/14 = 1.43x)
  ["%d of %d picked up"] = "%d de %d recolhidos",
  ["x%d"] = "x%d",
  ["First picked up: %s, %s"] = "Primeiro recolhido: %s, %s",
  ["Still out there"] = "Ainda por aí",
  ["Likes thunderstorms. Out all day."] = "Gosta de tempestades. Fora o dia todo.",
  ["Waits where the roads meet."] = "Espera onde as estradas se cruzam.",
  ["Knows a quicker way. Always."] = "Conhece um atalho. Sempre.",
  ["Has a map. Has opinions."] = "Tem mapa. Tem opiniões.",
  ["Goes round and round the hills."] = "Dá voltas e voltas pelas colinas.",
  ["Never takes the straight road."] = "Nunca pega o caminho reto.",
  ["Naps wherever it lands."] = "Tira um cochilo onde pousa.",
  ["Only out when it should be asleep."] = "Só sai quando devia estar dormindo.",
  ["\"Did someone order a spark?\""] = "\"Alguém pediu uma faísca?\"",
  ["\"Going my way?\""] = "\"Indo na minha direção?\"", -- LEN>1.4x (24/15 = 1.60x)
  ["\"Trust me, it's faster.\""] = "\"Confia, é mais rápido.\"",
  ["\"You missed the turn.\""] = "\"Você perdeu a curva.\"",
  ["\"Wheee! Again!\""] = "\"Uhuu! De novo!\"",
  ["\"Scenic route it is.\""] = "\"Então vamos pela vista.\"",
  ["\"Five more minutes.\""] = "\"Só mais cinco minutos.\"",
  ["\"What day is it?\""] = "\"Que dia é hoje?\"",

  -- H & I. /wuber <place> & What's new card (WORDS-270 #103, #105-#108)
  -- Slash commands and town names (/wuber tanaris, /ride booty bay) stay in English per WORDS-270.md #104.
  ["Know where you're going? Type /wuber tanaris or /ride booty bay."] = "Sabe para onde vai? Digite /wuber tanaris ou /ride booty bay.",
  ["What's new in Wuber 2.7"] = "Novidades do Wuber 2.7",
  ["Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time."] = "Explorar: veja as rotas de voo que faltam, quem pode evocar você lá e se a tarifa vale seu tempo.",
  ["Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list."] = "Clandestinos: pequenas criaturas de portal surgem pelo mundo todo dia. Ache uma, vença o jogo e adicione à Lista de passageiros.",
  ["Exit the game completely and start it again once: this update adds new files."] = "Saia do jogo por completo e abra-o de novo uma vez: esta atualização adiciona arquivos novos.",

  -- Approved 14 Dec fallback wordings (WORDS-270 suggested-change pairs)
  ["Find a summon"] = "Buscar evocação",
  ["Daily creatures to pick up at places around the world. Nothing is sent to anyone."] = "Criaturas diárias para recolher pelo mundo. Nada é enviado a ninguém.",
  ["Easier games, always. You can still earn every creature."] = "Jogos mais fáceis, sempre. Você ainda pode obter todas as criaturas.",
  ["Already picked up here today"] = "Já recolhido aqui hoje",
  ["Other continent"] = "Outro continente",
  ["Not in a fight"] = "Não em combate",
  ["Wait. There is another one."] = "Espere. Tem mais um.",
  ["Hold the mouse button to raise the pad. Keep it under %s."] = "Segure o botão do mouse para subir a plataforma. Mantenha-a sob %s.",
  ["Hit!"] = "Acertou!", -- LEN>1.4x (8/4 = 2.00x)
  ["Missed"] = "Errou",
  ["Paused: you are in a fight"] = "Pausado: você está em combate",
  ["Not picked up yet"] = "Ainda não recolhido",
  ["\"Wheee. Again!\""] = "\"Uhuu. De novo!\"",

  -- STOWAWAYS-WORLD-270.md Section 1: 8 bios + 32 game lines (40 lines)
  ["Fell out of a summon in a thunderstorm and kept the spark."] = "Caiu de uma evocação numa tempestade e ficou com a faísca.",
  ["\"Zap! Going up!\""] = "\"Zap! Subindo!\"",
  ["\"Ooh, do that again!\""] = "\"Uau, faz de novo!\"",
  ["\"Too quick for you!\""] = "\"Rápido demais para você!\"",
  ["\"Whoops. Static.\""] = "\"Ops. Estática.\"",

  ["Has had its thumb out since the very first summon. Not fussy where to."] = "Pede carona desde a primeira evocação. Não liga para o destino.",
  ["\"A lift! Knew you'd stop.\""] = "\"Carona! Sabia que ia parar.\"",
  ["\"Thumbs up! Let's go.\""] = "\"Joinha! Vamos lá.\"",
  ["\"No rush. I can wait.\""] = "\"Sem pressa. Posso esperar.\"",
  ["\"Next one, maybe.\""] = "\"Na próxima, talvez.\"",

  ["Knows a quicker way to everywhere. Has never once timed it."] = "Conhece um atalho para todo lugar. Nunca cronometrou nenhum.",
  ["\"Correct. I'm impressed.\""] = "\"Certo. Estou impressionado.\"",
  ["\"See? Quicker than walking.\""] = "\"Viu? Mais rápido que a pé.\"",
  ["\"Not that one. Think.\""] = "\"Essa não. Pense.\"",
  ["\"Wrong turn. I'd know.\""] = "\"Curva errada. Eu sei bem.\"",

  ["Holds the map upside down and still tells you where to turn."] = "Segura o mapa de ponta-cabeça e ainda diz onde virar.",
  ["\"Finally, someone who listens!\""] = "\"Finalmente alguém que ouve!\"",
  ["\"Left, left, right. Perfect.\""] = "\"Esquerda, esquerda, direita. Perfeito.\"",
  ["\"No, no. The OTHER one.\""] = "\"Não, não. A OUTRA.\"",
  ["\"I did say second rune.\""] = "\"Eu disse segunda runa.\"",

  ["Took a roundabout once and never looked for the way off."] = "Entrou numa rotatória uma vez e nunca procurou a saída.",
  ["\"Wheee! Up we go!\""] = "\"Uhuu! Lá vamos nós!\"",
  ["\"Round and up! Again?\""] = "\"Girando para cima! De novo?\"",
  ["\"Whoops! Round again!\""] = "\"Ops! Mais uma volta!\"",
  ["\"Dizzy? Me too!\""] = "\"Tonto? Eu também!\"",

  ["Wears a cone so it can close any road it likes. Usually the short one."] = "Usa um cone para fechar qualquer estrada. Quase sempre a curta.",
  ["\"Oh! The long way worked.\""] = "\"Oh! O caminho longo deu certo.\"",
  ["\"Lovely route. Shall we?\""] = "\"Bela rota. Vamos?\"",
  ["\"Hmm. Road closed. Again?\""] = "\"Hmm. Estrada fechada. De novo?\"",
  ["\"Wrong turning. Nice view, though.\""] = "\"Curva errada. Mas bela vista.\"",

  ["Missed its connection long ago and got comfy instead."] = "Perdeu a conexão há muito tempo e preferiu se acomodar.",
  ["\"Mmm. Carry me.\""] = "\"Mmm. Me carrega.\"",
  ["\"Wake me when we land.\""] = "\"Me acorde quando pousar.\"",
  ["\"Zzz... huh? Again?\""] = "\"Zzz... hã? De novo?\"",
  ["\"Too bumpy. Gently...\""] = "\"Muito solavanco. Devagar...\"",

  ["Came from somewhere it was already tomorrow. Hasn't slept since."] = "Veio de onde já era amanhã. Não dorme desde então.",
  ["\"Is it morning? Let's go!\""] = "\"Já é manhã? Vamos lá!\"",
  ["\"At last. I was wide awake.\""] = "\"Enfim. Eu estava bem acordado.\"",
  ["\"No... or was that yesterday?\""] = "\"Não... ou isso foi ontem?\"",
  ["\"Too early. Or too late.\""] = "\"Cedo demais. Ou tarde demais.\"",
}
