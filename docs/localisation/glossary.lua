-- Wuber's shared words in each language (tools/i18n/i18n.lua check warns where a translation of a text holding
-- the English term does not use the word; docs/localisation/GLOSSARY.md explains each). source: "client" = the
-- game's own word for it (the translator must use it), "wuber" = Wuber's own word (a suggestion: keep one word
-- for it everywhere). Keys are the English term in lower case, matched as a whole word.
return {
	["warlock"] = { source = "client", deDE = "Hexenmeister", esES = "brujo", esMX = "brujo", frFR = "démoniste", koKR = "흑마법사", ptBR = "bruxo", ruRU = "чернокнижник", zhCN = "术士", zhTW = "術士" },
	["mage"] = { source = "client", deDE = "Magier", esES = "mago", esMX = "mago", frFR = "mage", koKR = "마법사", ptBR = "mago", ruRU = "маг", zhCN = "法师", zhTW = "法師" },
	["ritual of summoning"] = { source = "client", deDE = "Ritual der Beschwörung", esES = "Ritual de invocación", esMX = "Ritual de invocación", frFR = "Rituel d'invocation", koKR = "소환의 의식", ptBR = "Ritual de Evocação", ruRU = "Ритуал призыва", zhCN = "召唤仪式", zhTW = "召喚儀式" },
	["soul shard"] = { source = "client", deDE = "Seelensplitter", esES = "fragmento de alma", esMX = "fragmento de alma", frFR = "fragment d'âme", koKR = "영혼의 조각", ptBR = "fragmento de alma", ruRU = "осколок души", zhCN = "灵魂碎片", zhTW = "靈魂碎片" },
	["flight master"] = { source = "client", deDE = "Flugmeister", esES = "maestro de vuelo", esMX = "maestro de vuelo", frFR = "maître de vol", koKR = "비행 조련사", ptBR = "mestre de voo", ruRU = "распорядитель полетов", zhCN = "飞行管理员", zhTW = "飛行管理員" },
	["hearthstone"] = { source = "client", deDE = "Ruhestein", esES = "piedra de hogar", esMX = "piedra de hogar", frFR = "pierre de foyer", koKR = "귀환석", ptBR = "pedra de regresso", ruRU = "камень возвращения", zhCN = "炉石", zhTW = "爐石" },
	["raid"] = { source = "client", deDE = "Schlachtzug", esES = "banda", esMX = "banda", frFR = "raid", koKR = "공격대", ptBR = "raide", ruRU = "рейд", zhCN = "团队", zhTW = "團隊" },
	["party"] = { source = "client", deDE = "Gruppe", esES = "grupo", esMX = "grupo", frFR = "groupe", koKR = "파티", ptBR = "grupo", ruRU = "группа", zhCN = "小队", zhTW = "隊伍" },
	["whisper"] = { source = "client", deDE = "flüster", esES = "susurr", esMX = "susurr", frFR = "chuchot", koKR = "귓속말", ptBR = "sussurr", ruRU = "шепот", zhCN = "密语", zhTW = "密語" },
	["portal"] = { source = "client", deDE = "Portal", esES = "portal", esMX = "portal", frFR = "portail", koKR = "차원문", ptBR = "portal", ruRU = "портал", zhCN = "传送门", zhTW = "傳送門" },
	["summon"] = { source = "wuber", deDE = "beschwör", esES = "invoca", esMX = "invoca", frFR = "invoca", koKR = "소환", ptBR = "evoca", ruRU = "призыв", zhCN = "召唤", zhTW = "召喚" },
	["driver"] = { source = "wuber", deDE = "Fahrer", esES = "conductor", esMX = "conductor", frFR = "chauffeur", koKR = "기사", ptBR = "motorista", ruRU = "водител", zhCN = "司机", zhTW = "司機" },
	["rider"] = { source = "wuber", deDE = "Fahrgast", esES = "pasajero", esMX = "pasajero", frFR = "passager", koKR = "승객", ptBR = "passageiro", ruRU = "пассажир", zhCN = "乘客", zhTW = "乘客" },
	["crew"] = { source = "wuber", deDE = "Crew", esES = "equipo", esMX = "equipo", frFR = "équipe", koKR = "크루", ptBR = "equipe", ruRU = "команд", zhCN = "车队", zhTW = "車隊" },
	["fare"] = { source = "wuber", deDE = "Fahrpreis", esES = "tarifa", esMX = "tarifa", frFR = "tarif", koKR = "요금", ptBR = "tarifa", ruRU = "тариф", zhCN = "车费", zhTW = "車資" },
	["tip"] = { source = "wuber", deDE = "Trinkgeld", esES = "propina", esMX = "propina", frFR = "pourboire", koKR = "팁", ptBR = "gorjeta", ruRU = "чаев", zhCN = "小费", zhTW = "小費" },
	["ride"] = { source = "wuber", deDE = "Fahrt", esES = "viaje", esMX = "viaje", frFR = "course", koKR = "탑승", ptBR = "corrida", ruRU = "поездк", zhCN = "行程", zhTW = "行程" },
	["bounty"] = { source = "wuber", deDE = "Kopfgeld", esES = "recompensa", esMX = "recompensa", frFR = "prime", koKR = "현상금", ptBR = "recompensa", ruRU = "награда", zhCN = "悬赏", zhTW = "懸賞" },
	["station"] = { source = "wuber", deDE = "Station", esES = "parada", esMX = "parada", frFR = "station", koKR = "정류장", ptBR = "ponto", ruRU = "станци", zhCN = "站点", zhTW = "站點" },
	-- From Polestar's data/i18n/glossary/<locale>.json (GPL-3.0, The Polestar authors): the game client's words.
	["flight path"] = { source = "client", deDE = "Flugroute", esES = "Ruta de vuelo", esMX = "Ruta de vuelo", frFR = "Trajet aérien", koKR = "비행 경로", ptBR = "Rota de voo", ruRU = "Маршрут полета", zhCN = "飞行路线", zhTW = "飛行路線" },
	["innkeeper"] = { source = "client", deDE = "Gastwirt", esES = "Tabernero", esMX = "Tabernero", frFR = "Aubergiste", koKR = "여관주인", ptBR = "Estalajadeiro", ruRU = "Хозяин таверны", zhCN = "旅店老板", zhTW = "旅店老闆" },
	["inn"] = { source = "client", deDE = "Gasthaus", esES = "Posada", esMX = "Posada", frFR = "Auberge", koKR = "여관", ptBR = "Estalagem", ruRU = "Таверна", zhCN = "旅店", zhTW = "旅店" },
	["dungeon"] = { source = "client", deDE = "Dungeon", esES = "Mazmorra", esMX = "Calabozo", frFR = "Donjon", koKR = "던전", ptBR = "Masmorra", ruRU = "Подземелье", zhCN = "地下城", zhTW = "地城" },
	["group"] = { source = "client", deDE = "Gruppe", esES = "Grupo", esMX = "Grupo", frFR = "Groupe", koKR = "파티", ptBR = "Grupo", ruRU = "Группа", zhCN = "小队", zhTW = "小隊" },
	["mount"] = { source = "client", deDE = "Reittier", esES = "Montura", esMX = "Montura", frFR = "Monture", koKR = "탈것", ptBR = "Montaria", ruRU = "Транспорт", zhCN = "坐骑", zhTW = "坐騎" },
	["zone"] = { source = "client", deDE = "Gebiet", esES = "Zona", esMX = "Zona", frFR = "Zone", koKR = "지역", ptBR = "Zona", ruRU = "Зона", zhCN = "地区", zhTW = "地區" },
	["minimap"] = { source = "client", deDE = "Minikarte", esES = "Minimapa", esMX = "Minimapa", frFR = "Minicarte", koKR = "미니맵", ptBR = "Minimapa", ruRU = "Мини-карта", zhCN = "微缩地图", zhTW = "小地圖" },
	["world map"] = { source = "client", deDE = "Weltkarte", esES = "Mapa", esMX = "Mapa", frFR = "Carte", koKR = "지도", ptBR = "Mapa", ruRU = "Карта", zhCN = "地图", zhTW = "地圖" },
	["level"] = { source = "client", deDE = "Stufe", esES = "Nivel", esMX = "Nivel", frFR = "Niveau", koKR = "레벨", ptBR = "Nível", ruRU = "Уровень", zhCN = "等级", zhTW = "等級" },
	["boat"] = { source = "client", deDE = "Boot", esES = "Barco", esMX = "Barco", frFR = "Bateau", koKR = "배", ptBR = "Barco", ruRU = "Корабль", zhCN = "船", zhTW = "船" },
	["item"] = { source = "client", deDE = "Gegenstand", esES = "Objeto", esMX = "Objeto", frFR = "Objet", koKR = "아이템", ptBR = "Item", ruRU = "Предмет", zhCN = "物品", zhTW = "物品" },
	["vendor"] = { source = "client", deDE = "Händler", esES = "Mercader", esMX = "Mercader", frFR = "Marchand", koKR = "상인", ptBR = "Mercador", ruRU = "Торговец", zhCN = "商人", zhTW = "商人" },
}
