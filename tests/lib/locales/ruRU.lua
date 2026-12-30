-- Locale data for Wuber's offline fake game: ruRU (Russian).
-- What a Classic-era World of Warcraft client (WoW: Forever, interface 1.15/16001) shows in this language.
-- Sources: Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) generated map/taxi/subzone/item names from the client's own tables;
-- Questie and MapUtils locale files (zone, class, race names); warcraft.wiki.gg Localization info (channels, classes, races);
-- a public GlobalStrings dump (tekkub/wow-globalstrings; a recent build, so a few lines may differ from the Classic-era client);
-- Babble-Spell-2.2 (spell names); Leatrix Plus, LFGBulletinBoard and EllesmereUI locale files (channel names).
-- Each entry is { text, status }: CONFIRMED means the exact string was seen in a source, UNCONFIRMED means best knowledge.
-- Names and texts of the game belong to Blizzard Entertainment.

return {
	locale = "ruRU", language = "Russian",
	credits = "Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) map/taxi/subzone names; Questie and MapUtils locale files; warcraft.wiki.gg Localization info; GlobalStrings dump (tekkub/wow-globalstrings); Babble-Spell-2.2; Leatrix Plus, LFGBulletinBoard, EllesmereUI locale files",
	channels = {
		general = { { "Общий", "CONFIRMED warcraft.wiki.gg Localization info" }, { "Общий", "CONFIRMED Leatrix Plus locale file" } },
		trade = { { "Торговля", "CONFIRMED warcraft.wiki.gg Localization info" }, { "Торговля", "CONFIRMED EllesmereUI ruRU locale text" } },
		localdefense = { { "ОборонаЛокальный", "CONFIRMED warcraft.wiki.gg Localization info" }, { "ОборонаЛокальный", "CONFIRMED EllesmereUI ruRU locale text (Оборона: локальный)" } },
		lookingforgroup = { { "ПоискСпутников", "CONFIRMED warcraft.wiki.gg Localization info" }, { "ПоискСпутников", "CONFIRMED LFGBulletinBoard Localization.lua" } },
		worlddefense = { { "ОборонаГлобальный", "UNCONFIRMED wiki lists no Russian name; built from EllesmereUI text Оборона: глобальный" }, { "ОборонаГлобальный", "UNCONFIRMED same guess" } },
		services = { { "Торговля (Услуги)", "UNCONFIRMED not on any source seen; best guess" }, { "Торговля (Услуги)", "UNCONFIRMED same guess" } },
	},
	cityWord = { { "Город", "UNCONFIRMED best guess for the Trade zone part in a capital" }, { "Город", "UNCONFIRMED same guess" } },
	classes = {
		WARRIOR = { male = "Воин", female = "Воин", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		PALADIN = { male = "Паладин", female = "Паладин", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		HUNTER = { male = "Охотник", female = "Охотница", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Classes and warcraft.wiki.gg" },
		ROGUE = { male = "Разбойник", female = "Разбойница", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Classes and warcraft.wiki.gg" },
		PRIEST = { male = "Жрец", female = "Жрица", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Classes and warcraft.wiki.gg" },
		SHAMAN = { male = "Шаман", female = "Шаманка", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Classes and warcraft.wiki.gg" },
		MAGE = { male = "Маг", female = "Маг", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		WARLOCK = { male = "Чернокнижник", female = "Чернокнижница", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Classes and warcraft.wiki.gg" },
		DRUID = { male = "Друид", female = "Друид", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
	},
	races = {
		Human = { male = "Человек", female = "Человек", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Orc = { male = "Орк", female = "Орк", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Dwarf = { male = "Дворф", female = "Дворф", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		NightElf = { male = "Ночной эльф", female = "Ночная эльфийка", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Races and warcraft.wiki.gg" },
		Scourge = { male = "Нежить", female = "Нежить", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Tauren = { male = "Таурен", female = "Тауренка", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Races and warcraft.wiki.gg" },
		Gnome = { male = "Гном", female = "Гномка", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Races and warcraft.wiki.gg" },
		Troll = { male = "Тролль", female = "Тролльша", src = "UNCONFIRMED female form from memory; male CONFIRMED Questie Races and warcraft.wiki.gg" },
	},
	maps = {
		[1411] = { "Дуротар", "CONFIRMED Questie zones" }, -- Durotar
		[1412] = { "Мулгор", "CONFIRMED Questie zones" }, -- Mulgore
		[1413] = { "Степи", "CONFIRMED Questie zones" }, -- The Barrens
		[1414] = { "Калимдор", "CONFIRMED Questie zones" }, -- Kalimdor
		[1415] = { "Восточные Королевства", "CONFIRMED Questie zones" }, -- Eastern Kingdoms
		[1416] = { "Альтеракские горы", "CONFIRMED Questie zones" }, -- Alterac Mountains
		[1417] = { "Нагорье Арати", "CONFIRMED Questie zones" }, -- Arathi Highlands
		[1418] = { "Бесплодные земли", "CONFIRMED Questie zones" }, -- Badlands
		[1419] = { "Выжженные земли", "CONFIRMED Questie zones" }, -- Blasted Lands
		[1420] = { "Тирисфальские леса", "CONFIRMED Questie zones" }, -- Tirisfal Glades
		[1421] = { "Серебряный бор", "CONFIRMED Questie zones" }, -- Silverpine Forest
		[1422] = { "Западные Чумные земли", "CONFIRMED Questie zones" }, -- Western Plaguelands
		[1423] = { "Восточные Чумные земли", "CONFIRMED Questie zones" }, -- Eastern Plaguelands
		[1424] = { "Предгорья Хилсбрада", "CONFIRMED Questie zones" }, -- Hillsbrad Foothills
		[1425] = { "Внутренние земли", "CONFIRMED Questie zones" }, -- The Hinterlands
		[1426] = { "Дун Морог", "CONFIRMED Questie zones" }, -- Dun Morogh
		[1427] = { "Тлеющее ущелье", "CONFIRMED Questie zones" }, -- Searing Gorge
		[1428] = { "Пылающие степи", "CONFIRMED Questie zones" }, -- Burning Steppes
		[1429] = { "Элвиннский лес", "CONFIRMED Questie zones" }, -- Elwynn Forest
		[1434] = { "Тернистая долина", "CONFIRMED Questie zones" }, -- Stranglethorn Vale
		[1435] = { "Болото Печали", "CONFIRMED Questie zones" }, -- Swamp of Sorrows
		[1437] = { "Болотина", "CONFIRMED Questie zones" }, -- Wetlands
		[1438] = { "Тельдрассил", "CONFIRMED Questie zones" }, -- Teldrassil
		[1439] = { "Темные берега", "CONFIRMED Questie zones" }, -- Darkshore
		[1440] = { "Ясеневый лес", "CONFIRMED Questie zones" }, -- Ashenvale
		[1441] = { "Тысяча Игл", "CONFIRMED Questie zones" }, -- Thousand Needles
		[1442] = { "Когтистые горы", "CONFIRMED Questie zones" }, -- Stonetalon Mountains
		[1443] = { "Пустоши", "CONFIRMED Questie zones" }, -- Desolace
		[1444] = { "Фералас", "CONFIRMED Questie zones" }, -- Feralas
		[1445] = { "Пылевые топи", "CONFIRMED Questie zones" }, -- Dustwallow Marsh
		[1446] = { "Танарис", "CONFIRMED Questie zones" }, -- Tanaris
		[1447] = { "Азшара", "CONFIRMED Questie zones" }, -- Azshara
		[1448] = { "Оскверненный лес", "CONFIRMED Questie zones" }, -- Felwood
		[1449] = { "Кратер Ун'Горо", "CONFIRMED Questie zones" }, -- Un'Goro Crater
		[1450] = { "Лунная поляна", "CONFIRMED Questie zones" }, -- Moonglade
		[1451] = { "Силитус", "CONFIRMED Questie zones" }, -- Silithus
		[1452] = { "Зимние Ключи", "CONFIRMED Questie zones" }, -- Winterspring
		[1453] = { "Штормград", "CONFIRMED Questie zones" }, -- Stormwind City
		[1454] = { "Оргриммар", "CONFIRMED Questie zones" }, -- Orgrimmar
		[1455] = { "Стальгорн", "CONFIRMED Questie zones" }, -- Ironforge
		[1456] = { "Громовой Утес", "CONFIRMED Questie zones" }, -- Thunder Bluff
		[1457] = { "Дарнасс", "CONFIRMED Polestar Subzones (area named Darnassus)" }, -- Darnassus
		[1458] = { "Подгород", "CONFIRMED Questie zones" }, -- Undercity
	[1430] = { "Перевал Мертвого Ветра", "CONFIRMED Questie zone translations" },  -- Deadwind Pass
	[1431] = { "Сумеречный лес", "CONFIRMED Questie zone translations" },  -- Duskwood
	[1432] = { "Лок Модан", "CONFIRMED Questie zone translations" },  -- Loch Modan
	[1433] = { "Красногорье", "CONFIRMED Questie zone translations" },  -- Redridge Mountains
	[1436] = { "Западный Край", "CONFIRMED Questie zone translations" },  -- Westfall
	[2482] = { "Хиджал", "CONFIRMED Questie zone translations" },  -- Mount Hyjal
	[2521] = { "Остров Зефрис", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	[2548] = { "Лесоречье", "CONFIRMED Questie zone translations" },  -- Riverglades
	[2652] = { "Шен'дралас", "CONFIRMED Questie zone translations" },  -- Shen'dralas
	[2665] = { "Остров Зефрис", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	},
	places = {
		["Undercity"] = { "Подгород", "CONFIRMED Questie zones" },
		["Orgrimmar"] = { "Оргриммар", "CONFIRMED Questie zones" },
		["Thunder Bluff"] = { "Громовой Утес", "CONFIRMED Questie zones" },
		["Stormwind"] = { "Штормград", "CONFIRMED MapUtils names" },
		["Ironforge"] = { "Стальгорн", "CONFIRMED Questie zones" },
		["Darnassus"] = { "Дарнасс", "CONFIRMED Polestar Subzones (area named Darnassus)" },
		["Ratchet"] = { "Кабестан", "CONFIRMED Polestar taxi 80" },
		["Crossroads"] = { "Перекресток", "CONFIRMED Polestar taxi 25" },
		["Gadgetzan"] = { "Прибамбасск", "CONFIRMED Polestar taxi 39" },
		["Everlook"] = { "Круговзор", "CONFIRMED Polestar taxi 52" },
		["Cenarion Hold"] = { "Крепость Кенария", "CONFIRMED Polestar taxi 72" },
		["Camp Mojache"] = { "Лагерь Мохаче", "CONFIRMED Polestar taxi 42" },
		["Feathermoon Stronghold"] = { "Лунное Перо", "CONFIRMED Polestar taxi 41" },
		["Brackenwall Village"] = { "Деревня Гиблотопь", "CONFIRMED Polestar taxi 55" },
		["Theramore"] = { "Терамор", "CONFIRMED Polestar taxi 32" },
		["Splintertree Post"] = { "Застава Расщепленного Древа", "CONFIRMED Polestar taxi 61" },
		["Sun Rock Retreat"] = { "Приют у Солнечного Камня", "CONFIRMED Polestar taxi 29" },
		["Shadowprey Village"] = { "Деревня Ночных Охотников", "CONFIRMED Polestar taxi 38" },
		["Freewind Post"] = { "Застава Вольный Ветер", "CONFIRMED Polestar taxi 30" },
		["Marshal's Refuge"] = { "Укрытие Маршалла", "CONFIRMED Polestar taxi 79" },
		["Nighthaven"] = { "Ночная Гавань", "CONFIRMED Polestar taxi 62" },
		["Valormok"] = { "Храбростан", "CONFIRMED Polestar taxi 44" },
		["Auberdine"] = { "Аубердин", "CONFIRMED Polestar taxi 26" },
		["Booty Bay"] = { "Пиратская бухта", "CONFIRMED Polestar taxi 18" },
		["Grom'gol"] = { "Гром'гол", "CONFIRMED Polestar taxi 20" },
		["Tarren Mill"] = { "Мельница Таррен", "CONFIRMED Polestar taxi 13" },
		["Southshore"] = { "Южнобережье", "CONFIRMED Polestar taxi 14" },
		["Light's Hope Chapel"] = { "Часовня Последней Надежды", "CONFIRMED Polestar taxi 67" },
		["Kargath"] = { "Каргат", "CONFIRMED Polestar taxi 21" },
		["Stonard"] = { "Каменор", "CONFIRMED Polestar taxi 56" },
		["Hammerfall"] = { "Павший Молот", "CONFIRMED Polestar taxi 17" },
		["Revantusk Village"] = { "Деревня Сломанного Клыка", "CONFIRMED Polestar taxi 76" },
		["Thorium Point"] = { "Лагерь Братства Тория", "CONFIRMED Polestar taxi 74" },
		["Menethil Harbor"] = { "Гавань Менетилов", "CONFIRMED Polestar taxi 7" },
		["Blackrock Mountain"] = { "Черная гора", "CONFIRMED Questie zones" },
		["Zul'Farrak"] = { "Зул'Фаррак", "CONFIRMED Polestar map 209" },
		["Dire Maul"] = { "Забытый Город", "CONFIRMED Polestar map 429" },
		["Maraudon"] = { "Мародон", "CONFIRMED Polestar map 349" },
		["Scarlet Monastery"] = { "Монастырь Алого ордена", "CONFIRMED Polestar map 189" },
		["Razorfen Kraul"] = { "Лабиринты Иглошкурых", "CONFIRMED Polestar map 47" },
		["Razorfen Downs"] = { "Курганы Иглошкурых", "CONFIRMED Polestar map 129" },
		["Wailing Caverns"] = { "Пещеры Стенаний", "CONFIRMED Polestar map 43" },
		["Stratholme"] = { "Стратхольм", "CONFIRMED Polestar map 329" },
		["Scholomance"] = { "Некроситет", "CONFIRMED Polestar map 289" },
		["Uldaman"] = { "Ульдаман", "CONFIRMED Polestar map 70" },
		["Sunken Temple"] = { "Затонувший храм", "CONFIRMED Polestar map 109" },
		["Shadowfang Keep"] = { "Крепость Темного Клыка", "CONFIRMED Polestar map 33" },
		["Gnomeregan"] = { "Гномреган", "CONFIRMED Polestar map 90" },
		["Blackfathom Deeps"] = { "Непроглядная Пучина", "CONFIRMED Polestar map 48" },
		["Zul'Gurub"] = { "Зул'Гуруб", "CONFIRMED Polestar map 309" },
		["Onyxia's Lair"] = { "Логово Ониксии", "CONFIRMED Polestar map 249" },
		["Ahn'Qiraj"] = { "Храм Ан'Киража", "CONFIRMED Polestar map 531" },
		["The Barrens"] = { "Степи", "CONFIRMED Questie zones" },
		["Tanaris"] = { "Танарис", "CONFIRMED Questie zones" },
		["Winterspring"] = { "Зимние Ключи", "CONFIRMED Questie zones" },
		["Silithus"] = { "Силитус", "CONFIRMED Questie zones" },
		["Feralas"] = { "Фералас", "CONFIRMED Questie zones" },
		["Desolace"] = { "Пустоши", "CONFIRMED Questie zones" },
		["Dustwallow Marsh"] = { "Пылевые топи", "CONFIRMED Questie zones" },
		["Thousand Needles"] = { "Тысяча Игл", "CONFIRMED Questie zones" },
		["Stonetalon Mountains"] = { "Когтистые горы", "CONFIRMED Questie zones" },
		["Ashenvale"] = { "Ясеневый лес", "CONFIRMED Questie zones" },
		["Un'Goro Crater"] = { "Кратер Ун'Горо", "CONFIRMED Questie zones" },
		["Felwood"] = { "Оскверненный лес", "CONFIRMED Questie zones" },
		["Azshara"] = { "Азшара", "CONFIRMED Questie zones" },
		["Stranglethorn Vale"] = { "Тернистая долина", "CONFIRMED Questie zones" },
		["Hillsbrad Foothills"] = { "Предгорья Хилсбрада", "CONFIRMED Questie zones" },
		["Eastern Plaguelands"] = { "Восточные Чумные земли", "CONFIRMED Questie zones" },
		["Western Plaguelands"] = { "Западные Чумные земли", "CONFIRMED Questie zones" },
		["Burning Steppes"] = { "Пылающие степи", "CONFIRMED Questie zones" },
		["Searing Gorge"] = { "Тлеющее ущелье", "CONFIRMED Questie zones" },
		["Badlands"] = { "Бесплодные земли", "CONFIRMED Questie zones" },
		["Swamp of Sorrows"] = { "Болото Печали", "CONFIRMED Questie zones" },
		["Blasted Lands"] = { "Выжженные земли", "CONFIRMED Questie zones" },
		["Arathi Highlands"] = { "Нагорье Арати", "CONFIRMED Questie zones" },
		["The Hinterlands"] = { "Внутренние земли", "CONFIRMED Questie zones" },
		["Tirisfal Glades"] = { "Тирисфальские леса", "CONFIRMED Questie zones" },
		["Silverpine Forest"] = { "Серебряный бор", "CONFIRMED Questie zones" },
	["Aerie Peak"] = { "Заоблачный пик", "CONFIRMED Polestar flight node name" },
	["Alcaz Prison"] = { "Alcaz Prison", "UNCONFIRMED no source found: English" },
	["Alterac Mountains"] = { "Альтеракские горы", "CONFIRMED Questie zone translations" },
	["Astranaar"] = { "Астранаар", "CONFIRMED Polestar flight node name" },
	["Blackmaw Hold"] = { "Blackmaw Hold", "UNCONFIRMED no source found: English" },
	["Bloodvenom Post"] = { "Застава Отравленной Крови", "CONFIRMED Polestar flight node name" },
	["Camp Taurajo"] = { "Лагерь Таурахо", "CONFIRMED Polestar flight node name" },
	["Chillwind Camp"] = { "Лагерь Промозглого Ветра", "CONFIRMED Polestar flight node name" },
	["City of Dalaran"] = { "Даларан", "CONFIRMED Questie zone translations" },
	["Darkshire"] = { "Темнолесье", "CONFIRMED Polestar flight node name" },
	["Darkshore"] = { "Темные берега", "CONFIRMED Questie zone translations" },
	["Deadwind Pass"] = { "Перевал Мертвого Ветра", "CONFIRMED Questie zone translations" },
	["Dun Morogh"] = { "Дун Морог", "CONFIRMED Questie zone translations" },
	["Durotar"] = { "Дуротар", "CONFIRMED Questie zone translations" },
	["Duskwood"] = { "Сумеречный лес", "CONFIRMED Questie zone translations" },
	["Elwynn Forest"] = { "Элвиннский лес", "CONFIRMED Questie zone translations" },
	["Excavation Site: Wetlands"] = { "Раскопки: Болотина", "CONFIRMED Questie zone translations" },
	["Farholde Keep"] = { "Крепость Фархолд", "CONFIRMED Polestar flight node name" },
	["Flame Crest"] = { "Пламенеющий Стяг", "CONFIRMED Polestar flight node name" },
	["Krol'dok Stronghold"] = { "Krol'dok Stronghold", "UNCONFIRMED no source found: English" },
	["Lakeshire"] = { "Приозерье", "CONFIRMED Polestar flight node name" },
	["Loch Modan"] = { "Лок Модан", "CONFIRMED Questie zone translations" },
	["Morgan's Vigil"] = { "Дозор Моргана", "CONFIRMED Polestar flight node name" },
	["Mount Hyjal"] = { "Хиджал", "CONFIRMED Questie zone translations" },
	["Mulgore"] = { "Мулгор", "CONFIRMED Questie zone translations" },
	["Nethergarde Keep"] = { "Крепость Стражей Пустоты", "CONFIRMED Polestar flight node name" },
	["Nijel's Point"] = { "Высота Найджела", "CONFIRMED Polestar flight node name" },
	["Powderfuse Port"] = { "Powderfuse Port", "UNCONFIRMED no source found: English" },
	["Ragefire Chasm"] = { "Огненная пропасть", "CONFIRMED Questie zone translations" },
	["Redridge Mountains"] = { "Красногорье", "CONFIRMED Questie zone translations" },
	["Refuge Pointe"] = { "Опорный пункт", "CONFIRMED Polestar flight node name" },
	["Rog'mar"] = { "Рог'мар", "CONFIRMED Polestar flight node name" },
	["Ruins of Lordaeron"] = { "Руины Лордерона", "CONFIRMED Questie zone translations" },
	["Rut'theran Village"] = { "Деревня Рут'теран", "CONFIRMED Polestar flight node name" },
	["Sentinel Hill"] = { "Сторожевой холм", "CONFIRMED Polestar flight node name" },
	["Shen'dralas"] = { "Шен'дралас", "CONFIRMED Questie zone translations" },
	["Stonetalon Peak"] = { "Пик Каменного Когтя", "CONFIRMED Polestar flight node name" },
	["Stormwind Stockade"] = { "Тюрьма", "CONFIRMED Questie zone translations" },
	["Summit of Eternity"] = { "Вершина Вечности", "CONFIRMED Polestar flight node name" },
	["Tainted Foothills"] = { "Оскверненные предгорья", "CONFIRMED Polestar flight node name" },
	["Talonbranch Glade"] = { "Поляна Когтистых Ветвей", "CONFIRMED Polestar flight node name" },
	["Talrendis Point"] = { "Застава Талрендис", "CONFIRMED Polestar flight node name" },
	["Teldrassil"] = { "Тельдрассил", "CONFIRMED Questie zone translations" },
	["Thalanaar"] = { "Таланаар", "CONFIRMED Polestar flight node name" },
	["The Deadmines"] = { "Мертвые Копи", "CONFIRMED Questie zone translations" },
	["The Drowned City"] = { "The Drowned City", "UNCONFIRMED no source found: English" },
	["The Hall of Thanes"] = { "Чертоги танов", "CONFIRMED Questie zone translations" },
	["The Riverglades"] = { "Лесоречье", "CONFIRMED Questie zone translations" },
	["The Sepulcher"] = { "Гробница", "CONFIRMED Polestar flight node name" },
	["The Shaper's Terrace"] = { "The Shaper's Terrace", "UNCONFIRMED no source found: English" },
	["Thelsamar"] = { "Телcамар", "CONFIRMED Polestar flight node name" },
	["Tidegear Coast"] = { "Tidegear Coast", "UNCONFIRMED no source found: English" },
	["Valanaar"] = { "Valanaar", "UNCONFIRMED no source found: English" },
	["Westfall"] = { "Западный Край", "CONFIRMED Questie zone translations" },
	["Wetlands"] = { "Болотина", "CONFIRMED Questie zone translations" },
	["Zephras Isle"] = { "Остров Зефрис", "CONFIRMED Questie zone translations" },
	["Zoram'gar Outpost"] = { "Форт Зорам'гар", "CONFIRMED Polestar flight node name" },
	},
	subzones = {
		["Ratchet"] = { "Кабестан", "CONFIRMED Polestar taxi 80" },
		["The Crossroads"] = { "Перекресток", "CONFIRMED Polestar taxi 25" },
		["Valley of Strength"] = { "Аллея Силы", "CONFIRMED Polestar Subzones (matched by meaning)" },
		["Trade District"] = { "Торговый квартал", "CONFIRMED Polestar Subzones (Stormwind Trade District)" },
		["Booty Bay"] = { "Пиратская бухта", "CONFIRMED Polestar taxi 18" },
		["Gadgetzan"] = { "Прибамбасск", "CONFIRMED Polestar taxi 39" },
		["Tarren Mill"] = { "Мельница Таррен", "CONFIRMED Polestar taxi 13" },
		["Everlook"] = { "Круговзор", "CONFIRMED Polestar taxi 52" },
		["Blackrock Mountain"] = { "Черная гора", "CONFIRMED Questie zones" },
	["Theramore Isle"] = { "Терамор", "UNCONFIRMED taken equal to the place's name" },
	["Grom'gol Base Camp"] = { "Гром'гол", "UNCONFIRMED taken equal to the place's name" },
	["The Stockade"] = { "Тюрьма", "CONFIRMED Questie zone translations" },
	["Blackrock Depths"] = { "Глубины Черной Горы", "CONFIRMED Questie zone translations" },
	["Blackrock Spire"] = { "Вершина Черной Горы", "CONFIRMED Questie zone translations" },
	["Molten Core"] = { "Огненные Недра", "CONFIRMED Questie zone translations" },
	["Blackwing Lair"] = { "Логово Крыла Тьмы", "CONFIRMED Questie zone translations" },
	["Ruins of Ahn'Qiraj"] = { "Руины Ан'Киража", "CONFIRMED Questie zone translations" },
	["The Temple of Atal'Hakkar"] = { "Храм Атал'Хаккар", "CONFIRMED Questie zone translations" },
	["Moonglade"] = { "Лунная поляна", "CONFIRMED Questie zone translations" },
	},
	money = {
		GOLD_AMOUNT = { "%d |4золотая:золотые:золотых;", "CONFIRMED GlobalStrings dump GOLD_AMOUNT (tekkub/wow-globalstrings)" },
		SILVER_AMOUNT = { "%d |4серебряная:серебряные:серебряных;", "CONFIRMED GlobalStrings dump SILVER_AMOUNT (tekkub/wow-globalstrings)" },
		COPPER_AMOUNT = { "%d |4медная монета:медные монеты:медных монет;", "CONFIRMED GlobalStrings dump COPPER_AMOUNT (tekkub/wow-globalstrings)" },
		GOLD_AMOUNT_SYMBOL = { "з", "CONFIRMED GlobalStrings dump GOLD_AMOUNT_SYMBOL (tekkub/wow-globalstrings)" },
		SILVER_AMOUNT_SYMBOL = { "с", "CONFIRMED GlobalStrings dump SILVER_AMOUNT_SYMBOL (tekkub/wow-globalstrings)" },
		COPPER_AMOUNT_SYMBOL = { "м", "CONFIRMED GlobalStrings dump COPPER_AMOUNT_SYMBOL (tekkub/wow-globalstrings)" },
	},
	globals = {
		ERR_TRADE_COMPLETE = { "Сделка совершена.", "CONFIRMED GlobalStrings dump ERR_TRADE_COMPLETE (tekkub/wow-globalstrings)" },
		ERR_TRADE_CANCELLED = { "Сделка отменена.", "CONFIRMED GlobalStrings dump ERR_TRADE_CANCELLED (tekkub/wow-globalstrings)" },
		ERR_TRADE_BAG_FULL = { "Сделка невыполнима: в сумке недостаточно места.", "CONFIRMED GlobalStrings dump ERR_TRADE_BAG_FULL (tekkub/wow-globalstrings)" },
		ERR_TRADE_TARGET_BAG_FULL = { "Сделка невыполнима: в сумке недостаточно места.", "CONFIRMED GlobalStrings dump ERR_TRADE_TARGET_BAG_FULL (tekkub/wow-globalstrings)" },
		ERR_TRADE_TOO_FAR = { "Предмет сделки слишком далеко.", "CONFIRMED GlobalStrings dump ERR_TRADE_TOO_FAR (tekkub/wow-globalstrings)" },
		ERR_TRADE_TARGET_DEAD = { "С мертвыми игроками нельзя обменяться.", "CONFIRMED GlobalStrings dump ERR_TRADE_TARGET_DEAD (tekkub/wow-globalstrings)" },
		ERR_TRADE_SELF = { "Вы не можете обмениваться с собой.", "CONFIRMED GlobalStrings dump ERR_TRADE_SELF (tekkub/wow-globalstrings)" },
		ERR_TRADE_WRONG_REALM = { "Вы можете передавать игрокам из других миров только сотворенные предметы.", "CONFIRMED GlobalStrings dump ERR_TRADE_WRONG_REALM (tekkub/wow-globalstrings)" },
		JOINED_PARTY = { "%s вступает в группу.", "CONFIRMED GlobalStrings dump JOINED_PARTY (tekkub/wow-globalstrings)" },
		LEFT_PARTY = { "%s покидает группу.", "CONFIRMED GlobalStrings dump LEFT_PARTY (tekkub/wow-globalstrings)" },
		ERR_UNINVITE_YOU = { "Вы покинули группу или были исключены из нее.", "CONFIRMED GlobalStrings dump ERR_UNINVITE_YOU (tekkub/wow-globalstrings)" },
		ERR_LEFT_GROUP_YOU = { "Вы покидаете группу.", "CONFIRMED GlobalStrings dump ERR_LEFT_GROUP_YOU (tekkub/wow-globalstrings)" },
		ERR_GROUP_DISBANDED = { "Ваша группа расформирована.", "CONFIRMED GlobalStrings dump ERR_GROUP_DISBANDED (tekkub/wow-globalstrings)" },
		ERR_NEW_LEADER_S = { "%s становится лидером группы.", "CONFIRMED GlobalStrings dump ERR_NEW_LEADER_S (tekkub/wow-globalstrings)" },
		ERR_INITIATE_TRADE_S = { "Вы предложили |3-2(%s) обмен.", "CONFIRMED GlobalStrings dump ERR_INITIATE_TRADE_S (tekkub/wow-globalstrings)" },
		ERR_SET_LOOT_GROUP = { "Разделение добычи производится по системе \"Групповая очередь\".", "CONFIRMED GlobalStrings dump ERR_SET_LOOT_GROUP (tekkub/wow-globalstrings)" },
		ERR_DECLINE_GROUP_S = { "%s отклоняет приглашение в группу.", "CONFIRMED GlobalStrings dump ERR_DECLINE_GROUP_S (tekkub/wow-globalstrings)" },
		ERR_ALREADY_IN_GROUP_S = { "%s уже состоит в группе.", "CONFIRMED GlobalStrings dump ERR_ALREADY_IN_GROUP_S (tekkub/wow-globalstrings)" },
		ERR_BAD_PLAYER_NAME_S = { "Игрок с именем \"%s\" не найден.", "CONFIRMED GlobalStrings dump ERR_BAD_PLAYER_NAME_S (tekkub/wow-globalstrings)" },
		ERR_IGNORING_YOU_S = { "%s вас игнорирует.", "CONFIRMED GlobalStrings dump ERR_IGNORING_YOU_S (tekkub/wow-globalstrings)" },
		ERR_GROUP_FULL = { "Ваша группа набрана.", "CONFIRMED GlobalStrings dump ERR_GROUP_FULL (tekkub/wow-globalstrings)" },
		ERR_CHAT_PLAYER_NOT_FOUND_S = { "Персонаж по имени \"%s\" в игре не найден.", "CONFIRMED GlobalStrings dump ERR_CHAT_PLAYER_NOT_FOUND_S (tekkub/wow-globalstrings)" },
		ERR_INVITE_PLAYER_S = { "%s приглашается в вашу группу.", "CONFIRMED GlobalStrings dump ERR_INVITE_PLAYER_S (tekkub/wow-globalstrings)" },
		ERR_NOT_LEADER = { "Вы не лидер группы.", "CONFIRMED GlobalStrings dump ERR_NOT_LEADER (tekkub/wow-globalstrings)" },
		UNKNOWNOBJECT = { "Неизвестно", "CONFIRMED GlobalStrings dump UNKNOWNOBJECT (tekkub/wow-globalstrings)" },
		UNKNOWN = { "Неизвестно", "CONFIRMED GlobalStrings dump UNKNOWN (tekkub/wow-globalstrings)" },
		CONVERT_TO_RAID = { "Создать рейд", "CONFIRMED GlobalStrings dump CONVERT_TO_RAID (tekkub/wow-globalstrings)" },
	},
	spells = {
		RITUAL_OF_SUMMONING = { "Ритуал призыва", "CONFIRMED Babble-Spell-2.2 Ritual of Summoning" },
		HEARTHSTONE = { "Камень возвращения", "UNCONFIRMED spell name assumed equal to the item name (item 6948 CONFIRMED Polestar)" },
	},
}
