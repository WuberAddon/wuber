-- Wuber 2.7.0 translations ahead: ruRU
-- Terms: Водитель, Пассажир, Призыв, Портал, Команда, Смена, Тариф, Чаевые,
--        Карта перелётов, Точка перелёта, Распорядитель полётов, Награда, Настройки, Бой, Безбилетник/Безбилетники, Список пассажиров.
-- Orthography: consistent use of 'ё' per TRANSLATION-REVIEW-265.md.
-- Includes Russian 2-4 'plural few:' forms for lines 8 and 50.
-- Creature names (Fizzle, Hitch, Shortcut, Backseat, Roundabout, Detour, Layover, Jetlag) stay in English.
-- Towns/commands in /wuber tanaris and /ride booty bay stay in English per WORDS-270.md #104.

return {
  -- A. Ride page: the Explore card (WORDS-270 #1-#9)
  ["FLIGHT MAP"] = "КАРТА ПЕРЕЛЁТОВ", -- LEN>1.4x (15/10 = 1.50x)
  ["EXPLORE"] = "ОБЗОР",
  ["%d of %d flight paths"] = "%d из %d перелётов",
  ["%d to go · %d with a driver open now"] = "Осталось %d · %d с открытым водителем",
  ["%s: %d of %d. %s: open a flight map there to count it."] = "%s: %d из %d. %s: откройте там карту перелётов для подсчёта.",
  ["Fill my flight map"] = "Открыть все перелёты",
  ["All %d flight paths. Nice one!"] = "Все %d перелётов. Отлично!",
  ["Flight map %d of %d · %d Stowaways out today"] = "Перелёты %d из %d · сегодня %d безбилетников",
  ["plural few: Flight map %d of %d · %d Stowaways out today"] = "Перелёты %d из %d · сегодня %d безбилетника",
  ["Flight map %d of %d · 1 Stowaway out today"] = "Перелёты %d из %d · сегодня 1 безбилетник",
  ["Open any flight map and Wuber starts counting"] = "Откройте карту перелётов, и Wuber начнёт подсчёт",

  -- B. Explore page: the flight map (WORDS-270 #10-#23)
  ["Explore"] = "Обзор",
  ["Flight map"] = "Карта перелётов", -- LEN>1.4x (15/10 = 1.50x)
  ["%s: counted"] = "%s: учтено",
  ["%s: not counted yet"] = "%s: ещё не учтено",
  ["Driver open now"] = "Водитель открыт",
  ["No driver right now"] = "Сейчас нет водителя",
  ["%s, %d yards away"] = "%s, в %d м",
  ["From %s, your nearest flight path: a ride of at least %d min"] = "От %s, ближайшего перелёта: верхом не меньше %d мин",
  ["Nobody summons there right now"] = "Сейчас туда никто не призывает",
  ["Get me there"] = "Добраться туда",
  ["Pin a bounty"] = "Закрепить награду", -- LEN>1.4x (17/12 = 1.42x)
  ["Wuber counts your flight paths when you open a flight map. Nothing is sent."] = "Wuber считает ваши перелёты при открытии карты перелётов. Ничего не отправляется.",
  ["Got one of these already? Open the flight map there and it's ticked off."] = "Уже открыли какую-то из них? Откройте там карту перелётов, и она отметится.",
  ["%s: a flight path and %s, %s. One trip, two wins."] = "%s: перелёт и %s, %s. Одна поездка, две цели.",

  -- C. Place page: time is gold (WORDS-270 #24-#40)
  ["On your own"] = "Своим ходом",
  ["Fly to %s: about %s"] = "Перелёт в %s: около %s",
  ["Fly to %s: %s"] = "Перелёт в %s: %s",
  ["Then ride: at least %s"] = "Дальше верхом: от %s",
  ["In all: at least %s"] = "Всего: не меньше %s",
  ["By summon"] = "Призывом",
  ["Usually about %s once your driver is ready"] = "Обычно около %s, когда водитель готов",
  ["Saves at least %s"] = "Экономит от %s",
  ["Worth at least %s of your time"] = "Не меньше %s вашего времени",
  ["At most %s for each minute saved"] = "Не более %s за сэкономленную минуту",
  ["Worth it at your rate"] = "Выгодно по вашей ставке",
  ["Costs more than the time it saves, at your rate"] = "Дороже сэкономленного времени по вашей ставке",
  ["Your time: %s an hour. Change it in Settings."] = "Ваше время: %s в час. Измените в Настройках.",
  ["Your time: %s an hour to start with. Set \"My time is worth\" in Settings."] = "Ваше время: %s в час по умолчанию. Задайте «Моё время стоит» в Настройках.",
  ["Next time, fly here: about %s from %s."] = "В следующий раз сюда перелётом: около %s из %s.",
  ["\"About\" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer."] = "Время с «около» рассчитано по маршрутам, не по таймеру. Поездка верхом — по прямой: реальная дорога длиннее.",
  ["On your own: fly to %s, about %s, then ride at least %s."] = "Своим ходом: перелёт в %s, около %s, затем верхом от %s.",
  ["By summon: %s, usually about %s."] = "Призывом: %s, обычно около %s.",

  -- D. Settings (WORDS-270 #41-#48)
  ["My time is worth"] = "Моё время стоит",
  ["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."] = "Сколько стоит час вашего времени в золоте. Wuber подскажет до заказа, выгоден ли тариф. Это ваша цифра — задайте любую.",
  ["Flight map card"] = "Карточка перелётов",
  ["Shows the flight paths you're missing and who can summon you there. Nothing is sent."] = "Показывает неоткрытые перелёты и кто может туда призвать. Ничего не отправляется.",
  ["Stowaways"] = "Безбилетники",
  ["Little portal creatures to pick up around the world, in new spots every day. Nothing is sent."] = "Маленькие существа из порталов по всему миру, каждый день в новых местах. Ничего не отправляется.",
  ["Easy pickups"] = "Лёгкий подбор",
  ["Easier games, every time. You can still pick up every Stowaway."] = "Игры всегда проще. Вы всё равно сможете подобрать каждого безбилетника.",

  -- E. Explore page: Stowaways (WORDS-270 #49-#67)
  ["STOWAWAYS"] = "БЕЗБИЛЕТНИКИ",
  ["%d Stowaways out today"] = "Сегодня %d безбилетников",
  ["plural few: %d Stowaways out today"] = "Сегодня %d безбилетника",
  ["1 Stowaway out today"] = "Сегодня 1 безбилетник",
  ["Rare: %s, %s to %s"] = "Редкий: %s, с %s до %s",
  ["A Stowaway is here!"] = "Безбилетник здесь!",
  ["Pick it up"] = "Подобрать",
  ["Signal: %d of 5"] = "Сигнал: %d из 5",
  ["Anywhere in %s"] = "Где угодно в %s",
  ["Picked up here today"] = "Подобран здесь сегодня",
  ["Step outside to look"] = "Выйдите наружу для поиска",
  ["Land first"] = "Сначала приземлитесь", -- LEN>1.4x (20/10 = 2.00x)
  ["On another continent"] = "На другом континенте",
  ["Finding you..."] = "Ищем вас...",
  ["Not in combat."] = "Не в бою.",
  ["Back on your feet first"] = "Сначала встаньте на ноги",
  ["Common"] = "Обычный",
  ["Uncommon"] = "Необычный",
  ["Rare"] = "Редкий", -- LEN>1.4x (6/4 = 1.50x)
  ["Wait. There's another one!"] = "Стойте. Тут ещё один!",

  -- F. The two games (WORDS-270 #68-#77)
  ["Give it a lift"] = "Подбрось его",
  ["Hold the mouse button to lift the pad. Keep it under %s."] = "Удерживайте кнопку мыши, чтобы поднять площадку. Держите её под %s.",
  ["Repeat the address"] = "Повтори адрес",
  ["Watch the runes, then click them in the same order."] = "Следите за рунами, затем нажмите их в том же порядке.",
  ["Nice one!"] = "Отлично!",
  ["Perfect!"] = "Идеально!",
  ["Not quite"] = "Почти",
  ["It giggles. Let's make it easier."] = "Оно хихикает. Сделаем проще.",
  ["Paused: you're in combat"] = "Пауза: вы в бою",
  ["Click to carry on"] = "Нажмите для продолжения",

  -- G. Picked up, and the Passenger list (WORDS-270 #78-#102)
  ["Picked up!"] = "Подобран!",
  ["Clean pickup"] = "Чистый подбор",
  ["Best time: %s"] = "Лучшее время: %s",
  ["%s joined your Passenger list"] = "%s теперь в вашем Списке пассажиров",
  ["Passenger list"] = "Список пассажиров",
  ["%d of %d picked up"] = "Подобрано %d из %d",
  ["x%d"] = "x%d",
  ["First picked up: %s, %s"] = "Первый подбор: %s, %s",
  ["Still out there"] = "Всё ещё где-то там",
  ["Likes thunderstorms. Out all day."] = "Любит грозы. Гуляет весь день.",
  ["Waits where the roads meet."] = "Ждёт на перекрёстке дорог.",
  ["Knows a quicker way. Always."] = "Знает путь короче. Всегда.",
  ["Has a map. Has opinions."] = "Есть карта. Есть мнение.",
  ["Goes round and round the hills."] = "Кружит и кружит по холмам.",
  ["Never takes the straight road."] = "Никогда не идёт по прямой.",
  ["Naps wherever it lands."] = "Дремлет там, где приземлится.",
  ["Only out when it should be asleep."] = "Выходит лишь когда пора спать.",
  ["\"Did someone order a spark?\""] = "«Кто заказывал искру?»",
  ["\"Going my way?\""] = "«Нам по пути?»",
  ["\"Trust me, it's faster.\""] = "«Верь мне, так быстрее.»",
  ["\"You missed the turn.\""] = "«Ты пропустил поворот.»",
  ["\"Wheee! Again!\""] = "«Уиии! Ещё!»",
  ["\"Scenic route it is.\""] = "«Значит, живописный маршрут.»",
  ["\"Five more minutes.\""] = "«Ещё пять минуток.»",
  ["\"What day is it?\""] = "«Какой сегодня день?»",

  -- H & I. /wuber <place> & What's new card (WORDS-270 #103, #105-#108)
  -- Slash commands and town names (/wuber tanaris, /ride booty bay) stay in English per WORDS-270.md #104.
  ["Know where you're going? Type /wuber tanaris or /ride booty bay."] = "Знаете, куда ехать? Введите /wuber tanaris или /ride booty bay.",
  ["What's new in Wuber 2.7"] = "Что нового в Wuber 2.7",
  ["Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time."] = "Обзор: смотрите неоткрытые перелёты, кто может туда призвать и стоит ли тариф вашего времени.",
  ["Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list."] = "Безбилетники: маленькие существа из порталов появляются по миру каждый день. Найдите одного, выиграйте его игру и добавьте в Список пассажиров.",
  ["Exit the game completely and start it again once: this update adds new files."] = "Полностью выйдите из игры и запустите ее заново один раз: это обновление добавляет новые файлы.",

  -- Approved 14 Dec fallback wordings (WORDS-270 suggested-change pairs)
  ["Find a summon"] = "Найти призыв",
  ["Daily creatures to pick up at places around the world. Nothing is sent to anyone."] = "Ежедневные существа для подбора по всему миру. Никому ничего не отправляется.",
  ["Easier games, always. You can still earn every creature."] = "Игры всегда проще. Вы всё равно сможете получить каждое существо.",
  ["Already picked up here today"] = "Уже подобран здесь сегодня",
  ["Other continent"] = "Другой континент",
  ["Not in a fight"] = "Не в бою",
  ["Wait. There is another one."] = "Стойте. Тут ещё один.",
  ["Hold the mouse button to raise the pad. Keep it under %s."] = "Удерживайте кнопку мыши, чтобы поднять площадку. Держите её под %s.",
  ["Hit!"] = "Попал!", -- LEN>1.4x (6/4 = 1.50x)
  ["Missed"] = "Мимо",
  ["Paused: you are in a fight"] = "Пауза: вы в бою",
  ["Not picked up yet"] = "Ещё не подобран",
  ["\"Wheee. Again!\""] = "«Уиии. Ещё!»",

  -- STOWAWAYS-WORLD-270.md Section 1: 8 bios + 32 game lines (40 lines)
  ["Fell out of a summon in a thunderstorm and kept the spark."] = "Выпало из призыва в грозу и сохранило искру.",
  ["\"Zap! Going up!\""] = "«Бзз! Вверх!»",
  ["\"Ooh, do that again!\""] = "«Ой, давай ещё раз!»",
  ["\"Too quick for you!\""] = "«Слишком быстро для тебя!»",
  ["\"Whoops. Static.\""] = "«Ой. Статика.»",

  ["Has had its thumb out since the very first summon. Not fussy where to."] = "Голосует у дороги с самого первого призыва. Куда угодно.",
  ["\"A lift! Knew you'd stop.\""] = "«Подвезёшь! Я знал, что ты остановишься.»", -- LEN>1.4x (41/26 = 1.58x)
  ["\"Thumbs up! Let's go.\""] = "«Палец вверх! Поехали.»",
  ["\"No rush. I can wait.\""] = "«Не спеши. Я подожду.»",
  ["\"Next one, maybe.\""] = "«Может, в следующий раз.»",

  ["Knows a quicker way to everywhere. Has never once timed it."] = "Знает короткий путь куда угодно. Ни разу не засекало время.",
  ["\"Correct. I'm impressed.\""] = "«Верно. Впечатляет.»",
  ["\"See? Quicker than walking.\""] = "«Видишь? Быстрее, чем пешком.»",
  ["\"Not that one. Think.\""] = "«Не та. Подумай.»",
  ["\"Wrong turn. I'd know.\""] = "«Не туда. Я-то знаю.»",

  ["Holds the map upside down and still tells you where to turn."] = "Держит карту вверх ногами, но всё равно командует, куда свернуть.",
  ["\"Finally, someone who listens!\""] = "«Наконец-то кто-то слушает!»",
  ["\"Left, left, right. Perfect.\""] = "«Налево, налево, направо. Идеально.»",
  ["\"No, no. The OTHER one.\""] = "«Нет, нет. ДРУГУЮ.»",
  ["\"I did say second rune.\""] = "«Я же сказал — вторая руна.»",

  ["Took a roundabout once and never looked for the way off."] = "Заехало однажды на кольцо и так и не искало съезд.",
  ["\"Wheee! Up we go!\""] = "«Уиии! Полетели вверх!»",
  ["\"Round and up! Again?\""] = "«По кругу вверх! Ещё?»",
  ["\"Whoops! Round again!\""] = "«Ой! Ещё кружок!»",
  ["\"Dizzy? Me too!\""] = "«Кружится голова? У меня тоже!»", -- LEN>1.4x (31/16 = 1.94x)

  ["Wears a cone so it can close any road it likes. Usually the short one."] = "Носит конус, чтобы перекрыть любую дорогу. Обычно короткую.",
  ["\"Oh! The long way worked.\""] = "«О! Обходной путь сработал.»",
  ["\"Lovely route. Shall we?\""] = "«Чудесный маршрут. Поехали?»",
  ["\"Hmm. Road closed. Again?\""] = "«Хм. Дорога закрыта. Ещё?»",
  ["\"Wrong turning. Nice view, though.\""] = "«Не тот поворот. Зато вид какой.»",

  ["Missed its connection long ago and got comfy instead."] = "Давно опоздало на пересадку и просто устроилось поудобнее.",
  ["\"Mmm. Carry me.\""] = "«Ммм. Понеси меня.»",
  ["\"Wake me when we land.\""] = "«Разбуди, когда сядем.»",
  ["\"Zzz... huh? Again?\""] = "«Хрр... а? Ещё?»",
  ["\"Too bumpy. Gently...\""] = "«Трясёт. Помягче...»",

  ["Came from somewhere it was already tomorrow. Hasn't slept since."] = "Прибыло оттуда, где уже было завтра. С тех пор не спит.",
  ["\"Is it morning? Let's go!\""] = "«Уже утро? Поехали!»",
  ["\"At last. I was wide awake.\""] = "«Наконец-то. Я ни в одном глазу.»",
  ["\"No... or was that yesterday?\""] = "«Нет... или это было вчера?»",
  ["\"Too early. Or too late.\""] = "«Слишком рано. Или поздно.»",
}
