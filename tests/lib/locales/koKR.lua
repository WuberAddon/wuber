-- Locale data for Wuber's offline fake game: koKR (Korean).
-- What a Classic-era World of Warcraft client (WoW: Forever, interface 1.15/16001) shows in this language.
-- Sources: Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) generated map/taxi/subzone/item names from the client's own tables;
-- Questie and MapUtils locale files (zone, class, race names); warcraft.wiki.gg Localization info (channels, classes, races);
-- a public GlobalStrings dump (tekkub/wow-globalstrings; a recent build, so a few lines may differ from the Classic-era client);
-- Babble-Spell-2.2 (spell names); Leatrix Plus, LFGBulletinBoard and EllesmereUI locale files (channel names).
-- Each entry is { text, status }: CONFIRMED means the exact string was seen in a source, UNCONFIRMED means best knowledge.
-- Names and texts of the game belong to Blizzard Entertainment.

return {
	locale = "koKR", language = "Korean",
	credits = "Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) map/taxi/subzone names; Questie and MapUtils locale files; warcraft.wiki.gg Localization info; GlobalStrings dump (tekkub/wow-globalstrings); Babble-Spell-2.2; Leatrix Plus, LFGBulletinBoard, EllesmereUI locale files",
	channels = {
		general = { { "공개", "CONFIRMED warcraft.wiki.gg Localization info" }, { "공개", "CONFIRMED Leatrix Plus Leatrix_Plus.lua" } },
		trade = { { "거래", "CONFIRMED warcraft.wiki.gg Localization info" }, { "거래", "CONFIRMED warcraft.wiki.gg Localization info" } },
		localdefense = { { "수비", "CONFIRMED warcraft.wiki.gg Localization info" }, { "수비", "CONFIRMED warcraft.wiki.gg Localization info" } },
		lookingforgroup = { { "파티찾기", "CONFIRMED warcraft.wiki.gg Localization info" }, { "파티찾기", "CONFIRMED warcraft.wiki.gg Localization info" } },
		worlddefense = { { "전쟁", "CONFIRMED warcraft.wiki.gg Localization info" }, { "전쟁", "CONFIRMED warcraft.wiki.gg Localization info" } },
		services = { { "거래 (서비스)", "UNCONFIRMED not on any source seen; best guess" }, { "거래 (서비스)", "UNCONFIRMED same guess" } },
	},
	cityWord = { { "도시", "UNCONFIRMED best guess for the Trade zone part in a capital" }, { "도시", "UNCONFIRMED same guess" } },
	classes = {
		WARRIOR = { male = "전사", female = "전사", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		PALADIN = { male = "성기사", female = "성기사", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		HUNTER = { male = "사냥꾼", female = "사냥꾼", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		ROGUE = { male = "도적", female = "도적", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		PRIEST = { male = "사제", female = "사제", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		SHAMAN = { male = "주술사", female = "주술사", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		MAGE = { male = "마법사", female = "마법사", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		WARLOCK = { male = "흑마법사", female = "흑마법사", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
		DRUID = { male = "드루이드", female = "드루이드", src = "CONFIRMED Questie Classes and warcraft.wiki.gg (same for both genders)" },
	},
	races = {
		Human = { male = "인간", female = "인간", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Orc = { male = "오크", female = "오크", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Dwarf = { male = "드워프", female = "드워프", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		NightElf = { male = "나이트 엘프", female = "나이트 엘프", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Scourge = { male = "언데드", female = "언데드", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Tauren = { male = "타우렌", female = "타우렌", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Gnome = { male = "노움", female = "노움", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
		Troll = { male = "트롤", female = "트롤", src = "CONFIRMED Questie Races and warcraft.wiki.gg (same for both genders)" },
	},
	maps = {
		[1411] = { "듀로타", "CONFIRMED Questie zones" }, -- Durotar
		[1412] = { "멀고어", "CONFIRMED Questie zones" }, -- Mulgore
		[1413] = { "불모의 땅", "CONFIRMED Questie zones" }, -- The Barrens
		[1414] = { "칼림도어", "CONFIRMED Questie zones" }, -- Kalimdor
		[1415] = { "동부 왕국", "CONFIRMED Questie zones" }, -- Eastern Kingdoms
		[1416] = { "알터랙 산맥", "CONFIRMED Questie zones" }, -- Alterac Mountains
		[1417] = { "아라시 고원", "CONFIRMED Questie zones" }, -- Arathi Highlands
		[1418] = { "황야의 땅", "CONFIRMED Questie zones" }, -- Badlands
		[1419] = { "저주받은 땅", "CONFIRMED Questie zones" }, -- Blasted Lands
		[1420] = { "티리스팔 숲", "CONFIRMED Questie zones" }, -- Tirisfal Glades
		[1421] = { "은빛소나무 숲", "CONFIRMED Questie zones" }, -- Silverpine Forest
		[1422] = { "서부 역병지대", "CONFIRMED Questie zones" }, -- Western Plaguelands
		[1423] = { "동부 역병지대", "CONFIRMED Questie zones" }, -- Eastern Plaguelands
		[1424] = { "힐스브래드 구릉지", "CONFIRMED Questie zones" }, -- Hillsbrad Foothills
		[1425] = { "동부 내륙지", "CONFIRMED Questie zones" }, -- The Hinterlands
		[1426] = { "던 모로", "CONFIRMED Questie zones" }, -- Dun Morogh
		[1427] = { "이글거리는 협곡", "CONFIRMED Questie zones" }, -- Searing Gorge
		[1428] = { "불타는 평원", "CONFIRMED Questie zones" }, -- Burning Steppes
		[1429] = { "엘윈 숲", "CONFIRMED Questie zones" }, -- Elwynn Forest
		[1434] = { "가시덤불 골짜기", "CONFIRMED Questie zones" }, -- Stranglethorn Vale
		[1435] = { "슬픔의 늪", "CONFIRMED Questie zones" }, -- Swamp of Sorrows
		[1437] = { "저습지", "CONFIRMED Questie zones" }, -- Wetlands
		[1438] = { "텔드랏실", "CONFIRMED Questie zones" }, -- Teldrassil
		[1439] = { "어둠의 해안", "CONFIRMED Questie zones" }, -- Darkshore
		[1440] = { "잿빛 골짜기", "CONFIRMED Questie zones" }, -- Ashenvale
		[1441] = { "버섯구름 봉우리", "CONFIRMED Questie zones" }, -- Thousand Needles
		[1442] = { "돌발톱 산맥", "CONFIRMED Questie zones" }, -- Stonetalon Mountains
		[1443] = { "잊혀진 땅", "CONFIRMED Questie zones" }, -- Desolace
		[1444] = { "페랄라스", "CONFIRMED Questie zones" }, -- Feralas
		[1445] = { "먼지진흙 습지대", "CONFIRMED Polestar taxi 32 (zone part)" }, -- Dustwallow Marsh
		[1446] = { "타나리스", "CONFIRMED Questie zones" }, -- Tanaris
		[1447] = { "아즈샤라", "CONFIRMED Questie zones" }, -- Azshara
		[1448] = { "악령의 숲", "CONFIRMED Questie zones" }, -- Felwood
		[1449] = { "운고로 분화구", "CONFIRMED Questie zones" }, -- Un'Goro Crater
		[1450] = { "달의 숲", "CONFIRMED Questie zones" }, -- Moonglade
		[1451] = { "실리더스", "CONFIRMED Questie zones" }, -- Silithus
		[1452] = { "여명의 설원", "CONFIRMED Questie zones" }, -- Winterspring
		[1453] = { "스톰윈드", "CONFIRMED Questie zones" }, -- Stormwind City
		[1454] = { "오그리마", "CONFIRMED Questie zones" }, -- Orgrimmar
		[1455] = { "아이언포지", "CONFIRMED Questie zones" }, -- Ironforge
		[1456] = { "썬더 블러프", "CONFIRMED Questie zones" }, -- Thunder Bluff
		[1457] = { "다르나서스", "CONFIRMED Polestar Subzones (area named Darnassus)" }, -- Darnassus
		[1458] = { "언더시티", "CONFIRMED Questie zones" }, -- Undercity
	[1430] = { "죽음의 고개", "CONFIRMED Questie zone translations" },  -- Deadwind Pass
	[1431] = { "그늘숲", "CONFIRMED Questie zone translations" },  -- Duskwood
	[1432] = { "모단 호수", "CONFIRMED Questie zone translations" },  -- Loch Modan
	[1433] = { "붉은마루 산맥", "CONFIRMED Questie zone translations" },  -- Redridge Mountains
	[1436] = { "서부 몰락지대", "CONFIRMED Questie zone translations" },  -- Westfall
	[2482] = { "하이잘 산", "CONFIRMED Questie zone translations" },  -- Mount Hyjal
	[2521] = { "제프라스 섬", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	[2548] = { "강물터", "CONFIRMED Questie zone translations" },  -- Riverglades
	[2652] = { "셴드랄라스", "CONFIRMED Questie zone translations" },  -- Shen'dralas
	[2665] = { "제프라스 섬", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	},
	places = {
		["Undercity"] = { "언더시티", "CONFIRMED Questie zones" },
		["Orgrimmar"] = { "오그리마", "CONFIRMED Questie zones" },
		["Thunder Bluff"] = { "썬더 블러프", "CONFIRMED Questie zones" },
		["Stormwind"] = { "스톰윈드", "CONFIRMED MapUtils names" },
		["Ironforge"] = { "아이언포지", "CONFIRMED Questie zones" },
		["Darnassus"] = { "다르나서스", "CONFIRMED Polestar Subzones (area named Darnassus)" },
		["Ratchet"] = { "톱니항", "CONFIRMED Polestar taxi 80" },
		["Crossroads"] = { "크로스로드", "CONFIRMED Polestar taxi 25" },
		["Gadgetzan"] = { "가젯잔", "CONFIRMED Polestar taxi 39" },
		["Everlook"] = { "눈망루 마을", "CONFIRMED Polestar taxi 52" },
		["Cenarion Hold"] = { "세나리온 요새", "CONFIRMED Polestar taxi 72" },
		["Camp Mojache"] = { "모자케 야영지", "CONFIRMED Polestar taxi 42" },
		["Feathermoon Stronghold"] = { "페더문 요새", "CONFIRMED Polestar taxi 41" },
		["Brackenwall Village"] = { "담쟁이 마을", "CONFIRMED Polestar taxi 55" },
		["Theramore"] = { "테라모어 섬", "CONFIRMED Polestar taxi 32" },
		["Splintertree Post"] = { "토막나무 주둔지", "CONFIRMED Polestar taxi 61" },
		["Sun Rock Retreat"] = { "해바위 야영지", "CONFIRMED Polestar taxi 29" },
		["Shadowprey Village"] = { "그늘수렵 마을", "CONFIRMED Polestar taxi 38" },
		["Freewind Post"] = { "높새바람 봉우리", "CONFIRMED Polestar taxi 30" },
		["Marshal's Refuge"] = { "마샬의 야영지", "CONFIRMED Polestar taxi 79" },
		["Nighthaven"] = { "나이트헤이븐", "CONFIRMED Polestar taxi 62" },
		["Valormok"] = { "발로르모크", "CONFIRMED Polestar taxi 44" },
		["Auberdine"] = { "아우버다인", "CONFIRMED Polestar taxi 26" },
		["Booty Bay"] = { "무법항", "CONFIRMED Polestar taxi 18" },
		["Grom'gol"] = { "그롬골", "CONFIRMED Polestar taxi 20" },
		["Tarren Mill"] = { "타렌 밀농장", "CONFIRMED Polestar taxi 13" },
		["Southshore"] = { "사우스쇼어", "CONFIRMED Polestar taxi 14" },
		["Light's Hope Chapel"] = { "희망의 빛 예배당", "CONFIRMED Polestar taxi 67" },
		["Kargath"] = { "카르가스", "CONFIRMED Polestar taxi 21" },
		["Stonard"] = { "스토나드", "CONFIRMED Polestar taxi 56" },
		["Hammerfall"] = { "해머폴", "CONFIRMED Polestar taxi 17" },
		["Revantusk Village"] = { "레반터스크 마을", "CONFIRMED Polestar taxi 76" },
		["Thorium Point"] = { "토륨 조합 거점", "CONFIRMED Polestar taxi 74" },
		["Menethil Harbor"] = { "메네실 항구", "CONFIRMED Polestar taxi 7" },
		["Blackrock Mountain"] = { "검은바위 산", "CONFIRMED Questie zones" },
		["Zul'Farrak"] = { "줄파락", "CONFIRMED Polestar map 209" },
		["Dire Maul"] = { "혈투의 전장", "CONFIRMED Polestar map 429" },
		["Maraudon"] = { "마라우돈", "CONFIRMED Polestar map 349" },
		["Scarlet Monastery"] = { "붉은십자군 수도원", "CONFIRMED Polestar map 189" },
		["Razorfen Kraul"] = { "가시덩굴 우리", "CONFIRMED Polestar map 47" },
		["Razorfen Downs"] = { "가시덩굴 구릉", "CONFIRMED Polestar map 129" },
		["Wailing Caverns"] = { "통곡의 동굴", "CONFIRMED Polestar map 43" },
		["Stratholme"] = { "스트라솔름", "CONFIRMED Polestar map 329" },
		["Scholomance"] = { "스칼로맨스", "CONFIRMED Polestar map 289" },
		["Uldaman"] = { "울다만", "CONFIRMED Polestar map 70" },
		["Sunken Temple"] = { "가라앉은 사원", "CONFIRMED Polestar map 109" },
		["Shadowfang Keep"] = { "그림자송곳니 성채", "CONFIRMED Polestar map 33" },
		["Gnomeregan"] = { "놈리건", "CONFIRMED Polestar map 90" },
		["Blackfathom Deeps"] = { "검은심연 나락", "CONFIRMED Polestar map 48" },
		["Zul'Gurub"] = { "줄구룹", "CONFIRMED Polestar map 309" },
		["Onyxia's Lair"] = { "오닉시아의 둥지", "CONFIRMED Polestar map 249" },
		["Ahn'Qiraj"] = { "안퀴라즈 사원", "CONFIRMED Polestar map 531" },
		["The Barrens"] = { "불모의 땅", "CONFIRMED Questie zones" },
		["Tanaris"] = { "타나리스", "CONFIRMED Questie zones" },
		["Winterspring"] = { "여명의 설원", "CONFIRMED Questie zones" },
		["Silithus"] = { "실리더스", "CONFIRMED Questie zones" },
		["Feralas"] = { "페랄라스", "CONFIRMED Questie zones" },
		["Desolace"] = { "잊혀진 땅", "CONFIRMED Questie zones" },
		["Dustwallow Marsh"] = { "먼지진흙 습지대", "CONFIRMED Polestar taxi 32 (zone part)" },
		["Thousand Needles"] = { "버섯구름 봉우리", "CONFIRMED Questie zones" },
		["Stonetalon Mountains"] = { "돌발톱 산맥", "CONFIRMED Questie zones" },
		["Ashenvale"] = { "잿빛 골짜기", "CONFIRMED Questie zones" },
		["Un'Goro Crater"] = { "운고로 분화구", "CONFIRMED Questie zones" },
		["Felwood"] = { "악령의 숲", "CONFIRMED Questie zones" },
		["Azshara"] = { "아즈샤라", "CONFIRMED Questie zones" },
		["Stranglethorn Vale"] = { "가시덤불 골짜기", "CONFIRMED Questie zones" },
		["Hillsbrad Foothills"] = { "힐스브래드 구릉지", "CONFIRMED Questie zones" },
		["Eastern Plaguelands"] = { "동부 역병지대", "CONFIRMED Questie zones" },
		["Western Plaguelands"] = { "서부 역병지대", "CONFIRMED Questie zones" },
		["Burning Steppes"] = { "불타는 평원", "CONFIRMED Questie zones" },
		["Searing Gorge"] = { "이글거리는 협곡", "CONFIRMED Questie zones" },
		["Badlands"] = { "황야의 땅", "CONFIRMED Questie zones" },
		["Swamp of Sorrows"] = { "슬픔의 늪", "CONFIRMED Questie zones" },
		["Blasted Lands"] = { "저주받은 땅", "CONFIRMED Questie zones" },
		["Arathi Highlands"] = { "아라시 고원", "CONFIRMED Questie zones" },
		["The Hinterlands"] = { "동부 내륙지", "CONFIRMED Questie zones" },
		["Tirisfal Glades"] = { "티리스팔 숲", "CONFIRMED Questie zones" },
		["Silverpine Forest"] = { "은빛소나무 숲", "CONFIRMED Questie zones" },
	["Aerie Peak"] = { "맹금의 봉우리", "CONFIRMED Polestar flight node name" },
	["Alcaz Prison"] = { "Alcaz Prison", "UNCONFIRMED no source found: English" },
	["Alterac Mountains"] = { "알터랙 산맥", "CONFIRMED Questie zone translations" },
	["Astranaar"] = { "아스트라나르", "CONFIRMED Polestar flight node name" },
	["Blackmaw Hold"] = { "Blackmaw Hold", "UNCONFIRMED no source found: English" },
	["Bloodvenom Post"] = { "피멍울 초소", "CONFIRMED Polestar flight node name" },
	["Camp Taurajo"] = { "타우라조 야영지", "CONFIRMED Polestar flight node name" },
	["Chillwind Camp"] = { "서리바람 야영지", "CONFIRMED Polestar flight node name" },
	["City of Dalaran"] = { "달라란", "CONFIRMED Questie zone translations" },
	["Darkshire"] = { "다크샤이어", "CONFIRMED Polestar flight node name" },
	["Darkshore"] = { "어둠의 해안", "CONFIRMED Questie zone translations" },
	["Deadwind Pass"] = { "죽음의 고개", "CONFIRMED Questie zone translations" },
	["Dun Morogh"] = { "던 모로", "CONFIRMED Questie zone translations" },
	["Durotar"] = { "듀로타", "CONFIRMED Questie zone translations" },
	["Duskwood"] = { "그늘숲", "CONFIRMED Questie zone translations" },
	["Elwynn Forest"] = { "엘윈 숲", "CONFIRMED Questie zone translations" },
	["Excavation Site: Wetlands"] = { "발굴 현장: 저습지", "CONFIRMED Questie zone translations" },
	["Farholde Keep"] = { "파홀드 성채", "CONFIRMED Polestar flight node name" },
	["Flame Crest"] = { "화염 마루", "CONFIRMED Polestar flight node name" },
	["Krol'dok Stronghold"] = { "Krol'dok Stronghold", "UNCONFIRMED no source found: English" },
	["Lakeshire"] = { "레이크샤이어", "CONFIRMED Polestar flight node name" },
	["Loch Modan"] = { "모단 호수", "CONFIRMED Questie zone translations" },
	["Morgan's Vigil"] = { "모건의 망루", "CONFIRMED Polestar flight node name" },
	["Mount Hyjal"] = { "하이잘 산", "CONFIRMED Questie zone translations" },
	["Mulgore"] = { "멀고어", "CONFIRMED Questie zone translations" },
	["Nethergarde Keep"] = { "네더가드 요새", "CONFIRMED Polestar flight node name" },
	["Nijel's Point"] = { "나이젤의 야영지", "CONFIRMED Polestar flight node name" },
	["Powderfuse Port"] = { "Powderfuse Port", "UNCONFIRMED no source found: English" },
	["Ragefire Chasm"] = { "성난불길 협곡", "CONFIRMED Questie zone translations" },
	["Redridge Mountains"] = { "붉은마루 산맥", "CONFIRMED Questie zone translations" },
	["Refuge Pointe"] = { "임시 주둔지", "CONFIRMED Polestar flight node name" },
	["Rog'mar"] = { "로그마", "CONFIRMED Polestar flight node name" },
	["Ruins of Lordaeron"] = { "로데론의 폐허", "CONFIRMED Questie zone translations" },
	["Rut'theran Village"] = { "루테란 마을", "CONFIRMED Polestar flight node name" },
	["Sentinel Hill"] = { "감시의 언덕", "CONFIRMED Polestar flight node name" },
	["Shen'dralas"] = { "셴드랄라스", "CONFIRMED Questie zone translations" },
	["Stonetalon Peak"] = { "돌발톱 봉우리", "CONFIRMED Polestar flight node name" },
	["Stormwind Stockade"] = { "스톰윈드 지하감옥", "CONFIRMED Questie zone translations" },
	["Summit of Eternity"] = { "영원의 정상", "CONFIRMED Polestar flight node name" },
	["Tainted Foothills"] = { "오염된 기슭", "CONFIRMED Polestar flight node name" },
	["Talonbranch Glade"] = { "갈퀴가지 숲", "CONFIRMED Polestar flight node name" },
	["Talrendis Point"] = { "탈렌드리스 초소", "CONFIRMED Polestar flight node name" },
	["Teldrassil"] = { "텔드랏실", "CONFIRMED Questie zone translations" },
	["Thalanaar"] = { "탈라나르", "CONFIRMED Polestar flight node name" },
	["The Deadmines"] = { "죽음의 폐광", "CONFIRMED Questie zone translations" },
	["The Drowned City"] = { "The Drowned City", "UNCONFIRMED no source found: English" },
	["The Hall of Thanes"] = { "영주의 전당", "CONFIRMED Questie zone translations" },
	["The Riverglades"] = { "강물터", "CONFIRMED Questie zone translations" },
	["The Sepulcher"] = { "공동묘지", "CONFIRMED Polestar flight node name" },
	["The Shaper's Terrace"] = { "The Shaper's Terrace", "UNCONFIRMED no source found: English" },
	["Thelsamar"] = { "텔사마", "CONFIRMED Polestar flight node name" },
	["Tidegear Coast"] = { "Tidegear Coast", "UNCONFIRMED no source found: English" },
	["Valanaar"] = { "Valanaar", "UNCONFIRMED no source found: English" },
	["Westfall"] = { "서부 몰락지대", "CONFIRMED Questie zone translations" },
	["Wetlands"] = { "저습지", "CONFIRMED Questie zone translations" },
	["Zephras Isle"] = { "제프라스 섬", "CONFIRMED Questie zone translations" },
	["Zoram'gar Outpost"] = { "조람가르 전초기지", "CONFIRMED Polestar flight node name" },
	},
	subzones = {
		["Ratchet"] = { "톱니항", "CONFIRMED Polestar taxi 80" },
		["The Crossroads"] = { "크로스로드", "CONFIRMED Polestar taxi 25" },
		["Valley of Strength"] = { "힘의 골짜기", "CONFIRMED Polestar Subzones (matched by meaning)" },
		["Trade District"] = { "상업 지구", "CONFIRMED Polestar Subzones (Stormwind Trade District)" },
		["Booty Bay"] = { "무법항", "CONFIRMED Polestar taxi 18" },
		["Gadgetzan"] = { "가젯잔", "CONFIRMED Polestar taxi 39" },
		["Tarren Mill"] = { "타렌 밀농장", "CONFIRMED Polestar taxi 13" },
		["Everlook"] = { "눈망루 마을", "CONFIRMED Polestar taxi 52" },
		["Blackrock Mountain"] = { "검은바위 산", "CONFIRMED Questie zones" },
	["Theramore Isle"] = { "테라모어 섬", "UNCONFIRMED taken equal to the place's name" },
	["Grom'gol Base Camp"] = { "그롬골", "UNCONFIRMED taken equal to the place's name" },
	["The Stockade"] = { "스톰윈드 지하감옥", "CONFIRMED Questie zone translations" },
	["Blackrock Depths"] = { "검은바위 나락", "CONFIRMED Questie zone translations" },
	["Blackrock Spire"] = { "검은바위 첨탑", "CONFIRMED Questie zone translations" },
	["Molten Core"] = { "화산 심장부", "CONFIRMED Questie zone translations" },
	["Blackwing Lair"] = { "검은날개 둥지", "CONFIRMED Questie zone translations" },
	["Ruins of Ahn'Qiraj"] = { "안퀴라즈 폐허", "CONFIRMED Questie zone translations" },
	["The Temple of Atal'Hakkar"] = { "아탈학카르 신전", "CONFIRMED Questie zone translations" },
	["Moonglade"] = { "달의 숲", "CONFIRMED Questie zone translations" },
	},
	money = {
		GOLD_AMOUNT = { "%d 골드", "CONFIRMED GlobalStrings dump GOLD_AMOUNT (tekkub/wow-globalstrings)" },
		SILVER_AMOUNT = { "%d 실버", "CONFIRMED GlobalStrings dump SILVER_AMOUNT (tekkub/wow-globalstrings)" },
		COPPER_AMOUNT = { "%d 코퍼", "CONFIRMED GlobalStrings dump COPPER_AMOUNT (tekkub/wow-globalstrings)" },
		GOLD_AMOUNT_SYMBOL = { "골", "CONFIRMED GlobalStrings dump GOLD_AMOUNT_SYMBOL (tekkub/wow-globalstrings)" },
		SILVER_AMOUNT_SYMBOL = { "실", "CONFIRMED GlobalStrings dump SILVER_AMOUNT_SYMBOL (tekkub/wow-globalstrings)" },
		COPPER_AMOUNT_SYMBOL = { "코", "CONFIRMED GlobalStrings dump COPPER_AMOUNT_SYMBOL (tekkub/wow-globalstrings)" },
	},
	globals = {
		ERR_TRADE_COMPLETE = { "거래가 완료되었습니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_COMPLETE (tekkub/wow-globalstrings)" },
		ERR_TRADE_CANCELLED = { "거래가 취소되었습니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_CANCELLED (tekkub/wow-globalstrings)" },
		ERR_TRADE_BAG_FULL = { "충분한 공간이 없어 거래가 취소됩니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_BAG_FULL (tekkub/wow-globalstrings)" },
		ERR_TRADE_TARGET_BAG_FULL = { "상대방이 충분한 공간이 없어 거래가 취소됩니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_TARGET_BAG_FULL (tekkub/wow-globalstrings)" },
		ERR_TRADE_TOO_FAR = { "거래 대상이 너무 멀리 있습니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_TOO_FAR (tekkub/wow-globalstrings)" },
		ERR_TRADE_TARGET_DEAD = { "죽은 플레이어와는 거래할 수 없습니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_TARGET_DEAD (tekkub/wow-globalstrings)" },
		ERR_TRADE_SELF = { "자기 자신과 거래할 수 없습니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_SELF (tekkub/wow-globalstrings)" },
		ERR_TRADE_WRONG_REALM = { "다른 서버의 플레이어와는 창조된 아이템만 교환할 수 있습니다.", "CONFIRMED GlobalStrings dump ERR_TRADE_WRONG_REALM (tekkub/wow-globalstrings)" },
		JOINED_PARTY = { "%s 님이 파티에 합류했습니다.", "CONFIRMED GlobalStrings dump JOINED_PARTY (tekkub/wow-globalstrings)" },
		LEFT_PARTY = { "%s 님이 파티를 떠났습니다.", "CONFIRMED GlobalStrings dump LEFT_PARTY (tekkub/wow-globalstrings)" },
		ERR_UNINVITE_YOU = { "당신은 파티에서 제외되었습니다.", "CONFIRMED GlobalStrings dump ERR_UNINVITE_YOU (tekkub/wow-globalstrings)" },
		ERR_LEFT_GROUP_YOU = { "당신은 파티를 떠났습니다.", "CONFIRMED GlobalStrings dump ERR_LEFT_GROUP_YOU (tekkub/wow-globalstrings)" },
		ERR_GROUP_DISBANDED = { "파티가 해체되었습니다.", "CONFIRMED GlobalStrings dump ERR_GROUP_DISBANDED (tekkub/wow-globalstrings)" },
		ERR_NEW_LEADER_S = { "이제부터 %s 님이 파티장입니다.", "CONFIRMED GlobalStrings dump ERR_NEW_LEADER_S (tekkub/wow-globalstrings)" },
		ERR_INITIATE_TRADE_S = { "%s 님에게 거래를 요청했습니다.", "CONFIRMED GlobalStrings dump ERR_INITIATE_TRADE_S (tekkub/wow-globalstrings)" },
		ERR_SET_LOOT_GROUP = { "아이템 획득 방식이 변경되었습니다: 주사위 굴림", "CONFIRMED GlobalStrings dump ERR_SET_LOOT_GROUP (tekkub/wow-globalstrings)" },
		ERR_DECLINE_GROUP_S = { "%s 님이 초대를 사양했습니다.", "CONFIRMED GlobalStrings dump ERR_DECLINE_GROUP_S (tekkub/wow-globalstrings)" },
		ERR_ALREADY_IN_GROUP_S = { "%s 님은 이미 파티에 속해 있습니다.", "CONFIRMED GlobalStrings dump ERR_ALREADY_IN_GROUP_S (tekkub/wow-globalstrings)" },
		ERR_BAD_PLAYER_NAME_S = { "%s 님을 찾을 수 없습니다.", "CONFIRMED GlobalStrings dump ERR_BAD_PLAYER_NAME_S (tekkub/wow-globalstrings)" },
		ERR_IGNORING_YOU_S = { "%s 님은 당신을 차단했습니다.", "CONFIRMED GlobalStrings dump ERR_IGNORING_YOU_S (tekkub/wow-globalstrings)" },
		ERR_GROUP_FULL = { "파티 인원이 가득 찼습니다.", "CONFIRMED GlobalStrings dump ERR_GROUP_FULL (tekkub/wow-globalstrings)" },
		ERR_CHAT_PLAYER_NOT_FOUND_S = { "현재 %s|1이라는;라는; 플레이어는 게임에 접속해 있지 않습니다.", "CONFIRMED GlobalStrings dump ERR_CHAT_PLAYER_NOT_FOUND_S (tekkub/wow-globalstrings)" },
		ERR_INVITE_PLAYER_S = { "%s 님을 파티에 초대했습니다.", "CONFIRMED GlobalStrings dump ERR_INVITE_PLAYER_S (tekkub/wow-globalstrings)" },
		ERR_NOT_LEADER = { "당신은 파티장이 아닙니다.", "CONFIRMED GlobalStrings dump ERR_NOT_LEADER (tekkub/wow-globalstrings)" },
		UNKNOWNOBJECT = { "무엇인가", "CONFIRMED GlobalStrings dump UNKNOWNOBJECT (tekkub/wow-globalstrings)" },
		UNKNOWN = { "알 수 없음", "CONFIRMED GlobalStrings dump UNKNOWN (tekkub/wow-globalstrings)" },
		CONVERT_TO_RAID = { "공격대 구성", "CONFIRMED GlobalStrings dump CONVERT_TO_RAID (tekkub/wow-globalstrings)" },
	},
	spells = {
		RITUAL_OF_SUMMONING = { "소환 의식", "CONFIRMED Babble-Spell-2.2 Ritual of Summoning" },
		HEARTHSTONE = { "귀환석", "UNCONFIRMED spell name assumed equal to the item name (item 6948 CONFIRMED Polestar)" },
	},
}
