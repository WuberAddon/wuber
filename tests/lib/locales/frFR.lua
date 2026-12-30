-- frFR (French) locale data for Wuber's offline fake game: what a Classic-era WoW client in this language shows.
-- Sources: Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) flight node names, subzone names, instance map names and NPC names;
-- Questie zone translations (Era entries) for zone and dungeon names; Attune quote texts; Tukui locale files for chat channel names;
-- the wow-globalstrings GlobalStrings dump for money words and system messages; Wowhead fr.classic for class, race and spell names.
-- Ding by Yendi (GPL-3.0) fixtures were checked and hold no names used here.
-- Every entry is { text, status }; status is "CONFIRMED <source>" when the exact string was seen in a source, else "UNCONFIRMED <why>".
-- Names and texts of the game belong to Blizzard Entertainment.
return {
	locale = "frFR", language = "French",
	credits = "Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) flight node, subzone, instance and NPC names; Questie zone translations; Attune quote texts; Tukui locale files; wow-globalstrings dump; Wowhead frFR classic; Names and texts of the game belong to Blizzard Entertainment.",
	channels = {
		general = { "Général", "CONFIRMED Tukui French locale" }, trade = { "Commerce", "CONFIRMED Tukui French locale" }, localdefense = { "DéfenseLocale", "CONFIRMED Tukui French locale" },
		lookingforgroup = { "RechercheDeGroupe", "CONFIRMED Tukui French locale" }, worlddefense = { "DéfenseUniverselle", "UNCONFIRMED from memory of the retail client" },
		services = { "Commerce (services)", "UNCONFIRMED pattern of the Trade channel name" },
	},
	cityWord = { "Ville", "UNCONFIRMED from memory of the client" },
	classes = {
		WARRIOR = { male = "Guerrier", female = "Guerrière", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		PALADIN = { male = "Paladin", female = "Paladin", src = "CONFIRMED Wowhead frFR classic (female form same as male)" },
		HUNTER = { male = "Chasseur", female = "Chasseresse", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		ROGUE = { male = "Voleur", female = "Voleuse", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		PRIEST = { male = "Prêtre", female = "Prêtresse", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		SHAMAN = { male = "Chaman", female = "Chamane", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		MAGE = { male = "Mage", female = "Mage", src = "CONFIRMED Wowhead frFR classic (female form same as male)" },
		WARLOCK = { male = "Démoniste", female = "Démoniste", src = "CONFIRMED Wowhead frFR classic (female form same as male)" },
		DRUID = { male = "Druide", female = "Druidesse", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
	},
	races = {
		Human = { male = "Humain", female = "Humaine", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		Orc = { male = "Orc", female = "Orque", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		Dwarf = { male = "Nain", female = "Naine", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		NightElf = { male = "Elfe de la nuit", female = "Elfe de la nuit", src = "CONFIRMED Wowhead frFR classic (female form same as male)" },
		Scourge = { male = "Mort-vivant", female = "Morte-vivante", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		Tauren = { male = "Tauren", female = "Taurène", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
		Gnome = { male = "Gnome", female = "Gnome", src = "CONFIRMED Wowhead frFR classic (female form same as male)" },
		Troll = { male = "Troll", female = "Trollesse", src = "male CONFIRMED Wowhead frFR classic; female UNCONFIRMED from language knowledge" },
	},
	maps = {
	[1414] = { "Kalimdor", "CONFIRMED Questie zone translations" },  -- Kalimdor
	[1415] = { "Royaumes de l'est", "CONFIRMED Questie zone translations" },  -- Eastern Kingdoms
	[1413] = { "Les Tarides", "CONFIRMED Questie zone translations" },  -- The Barrens
	[1411] = { "Durotar", "CONFIRMED Questie zone translations" },  -- Durotar
	[1454] = { "Orgrimmar", "CONFIRMED Questie zone translations" },  -- Orgrimmar
	[1412] = { "Mulgore", "CONFIRMED Questie zone translations" },  -- Mulgore
	[1456] = { "Les Pitons-du-Tonnerre", "CONFIRMED Questie zone translations" },  -- Thunder Bluff
	[1446] = { "Tanaris", "CONFIRMED Questie zone translations" },  -- Tanaris
	[1444] = { "Féralas", "CONFIRMED Questie zone translations" },  -- Feralas
	[1445] = { "Marécage d'Âprefange", "CONFIRMED Questie zone translations" },  -- Dustwallow Marsh
	[1443] = { "Désolace", "CONFIRMED Questie zone translations" },  -- Desolace
	[1442] = { "Les Serres-Rocheuses", "CONFIRMED Questie zone translations" },  -- Stonetalon Mountains
	[1440] = { "Orneval", "CONFIRMED Questie zone translations" },  -- Ashenvale
	[1441] = { "Mille pointes", "CONFIRMED Questie zone translations" },  -- Thousand Needles
	[1451] = { "Silithus", "CONFIRMED Questie zone translations" },  -- Silithus
	[1452] = { "Berceau-de-l'Hiver", "CONFIRMED Questie zone translations" },  -- Winterspring
	[1438] = { "Teldrassil", "CONFIRMED Questie zone translations" },  -- Teldrassil
	[1457] = { "Darnassus", "CONFIRMED Questie zone translations" },  -- Darnassus
	[1420] = { "Clairières de Tirisfal", "CONFIRMED Questie zone translations" },  -- Tirisfal Glades
	[1458] = { "Fossoyeuse", "CONFIRMED Questie zone translations" },  -- Undercity
	[1429] = { "Forêt d'Elwynn", "CONFIRMED Questie zone translations" },  -- Elwynn Forest
	[1453] = { "Hurlevent", "CONFIRMED Questie zone translations" },  -- Stormwind City
	[1426] = { "Dun Morogh", "CONFIRMED Questie zone translations" },  -- Dun Morogh
	[1455] = { "Forgefer", "CONFIRMED Questie zone translations" },  -- Ironforge
	[1434] = { "Vallée de Strangleronce", "CONFIRMED Questie zone translations" },  -- Stranglethorn Vale
	[1424] = { "Contreforts de Hautebrande", "CONFIRMED Questie zone translations" },  -- Hillsbrad Foothills
	[1423] = { "Maleterres de l'est", "CONFIRMED Questie zone translations" },  -- Eastern Plaguelands
	[1428] = { "Steppes ardentes", "CONFIRMED Questie zone translations" },  -- Burning Steppes
	[1418] = { "Terres ingrates", "CONFIRMED Questie zone translations" },  -- Badlands
	[1435] = { "Marais des Chagrins", "CONFIRMED Questie zone translations" },  -- Swamp of Sorrows
	[1417] = { "Hautes-terres d'Arathi", "CONFIRMED Questie zone translations" },  -- Arathi Highlands
	[1425] = { "Les Hinterlands", "CONFIRMED Questie zone translations" },  -- The Hinterlands
	[1416] = { "Montagnes d'Alterac", "CONFIRMED Questie zone translations" },  -- Alterac Mountains
	[1419] = { "Terres foudroyées", "CONFIRMED Questie zone translations" },  -- Blasted Lands
	[1421] = { "Forêt des Pins argentés", "CONFIRMED Questie zone translations" },  -- Silverpine Forest
	[1449] = { "Cratère d'Un'Goro", "CONFIRMED Questie zone translations" },  -- Un'Goro Crater
	[1450] = { "Reflet-de-Lune", "CONFIRMED Questie zone translations" },  -- Moonglade
	[1447] = { "Azshara", "CONFIRMED Questie zone translations" },  -- Azshara
	[1439] = { "Sombrivage", "CONFIRMED Questie zone translations" },  -- Darkshore
	[1427] = { "Gorge des Vents brûlants", "CONFIRMED Questie zone translations" },  -- Searing Gorge
	[1437] = { "Les Paluns", "CONFIRMED Questie zone translations" },  -- Wetlands
	[1422] = { "Maleterres de l'ouest", "CONFIRMED Questie zone translations" },  -- Western Plaguelands
	[1448] = { "Gangrebois", "CONFIRMED Questie zone translations" },  -- Felwood
	[1430] = { "Défilé de Deuillevent", "CONFIRMED Questie zone translations" },  -- Deadwind Pass
	[1431] = { "Bois de la Pénombre", "CONFIRMED Questie zone translations" },  -- Duskwood
	[1432] = { "Loch Modan", "CONFIRMED Questie zone translations" },  -- Loch Modan
	[1433] = { "Les Carmines", "CONFIRMED Questie zone translations" },  -- Redridge Mountains
	[1436] = { "Marche de l'Ouest", "CONFIRMED Questie zone translations" },  -- Westfall
	[2482] = { "Mont Hyjal", "CONFIRMED Questie zone translations" },  -- Mount Hyjal
	[2521] = { "Île de Zéphras", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	[2548] = { "Rives Claires", "CONFIRMED Questie zone translations" },  -- Riverglades
	[2652] = { "Shen’dralas", "CONFIRMED Questie zone translations" },  -- Shen'dralas
	[2665] = { "Île de Zéphras", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	},
	places = {
	["Undercity"] = { "Fossoyeuse", "CONFIRMED Questie zone translations" },
	["Orgrimmar"] = { "Orgrimmar", "CONFIRMED Questie zone translations" },
	["Thunder Bluff"] = { "Les Pitons-du-Tonnerre", "CONFIRMED Questie zone translations" },
	["Stormwind"] = { "Hurlevent", "CONFIRMED Questie zone translations" },
	["Ironforge"] = { "Forgefer", "CONFIRMED Questie zone translations" },
	["Darnassus"] = { "Darnassus", "CONFIRMED Questie zone translations" },
	["Ratchet"] = { "Ratchet", "CONFIRMED Polestar flight node name" },
	["Crossroads"] = { "La Croisée", "CONFIRMED Polestar flight node name" },
	["Gadgetzan"] = { "Gadgetzan", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Everlook"] = { "Long-guet", "CONFIRMED Polestar flight node name" },
	["Cenarion Hold"] = { "Fort cénarien", "CONFIRMED Polestar flight node name" },
	["Camp Mojache"] = { "Camp Mojache", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Feathermoon Stronghold"] = { "Bastion de Feathermoon", "UNCONFIRMED Era client keeps the English name here, not seen in a source" },
	["Brackenwall Village"] = { "Mur-de-Fougères", "CONFIRMED Polestar flight node name" },
	["Theramore"] = { "Theramore", "CONFIRMED Polestar flight node name" },
	["Splintertree Post"] = { "Poste de Bois-brisé", "CONFIRMED Polestar flight node name" },
	["Sun Rock Retreat"] = { "Retraite de Roche-Soleil", "CONFIRMED Polestar flight node name" },
	["Shadowprey Village"] = { "Proie-de-l'Ombre", "CONFIRMED Polestar flight node name" },
	["Freewind Post"] = { "Poste de Librevent", "CONFIRMED Polestar flight node name" },
	["Marshal's Refuge"] = { "Refuge des Marshal", "CONFIRMED Polestar flight node name" },
	["Nighthaven"] = { "Havrenuit", "CONFIRMED Polestar flight node name" },
	["Valormok"] = { "Valormok", "UNCONFIRMED Era client keeps the English name here, not seen in a source" },
	["Auberdine"] = { "Auberdine", "CONFIRMED Polestar flight node name" },
	["Booty Bay"] = { "Baie-du-Butin", "CONFIRMED Polestar flight node name" },
	["Grom'gol"] = { "Grom'gol", "CONFIRMED Polestar flight node name" },
	["Tarren Mill"] = { "Moulin-de-Tarren", "CONFIRMED Polestar flight node name" },
	["Southshore"] = { "Southshore", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Light's Hope Chapel"] = { "Chapelle de l'Espoir de Lumière", "CONFIRMED Polestar flight node name" },
	["Kargath"] = { "Kargath", "CONFIRMED Polestar flight node name" },
	["Stonard"] = { "Pierrêche", "CONFIRMED Polestar flight node name" },
	["Hammerfall"] = { "Trépas-d'Orgrim", "CONFIRMED Polestar flight node name" },
	["Revantusk Village"] = { "Village des Revantusk", "CONFIRMED Polestar flight node name" },
	["Thorium Point"] = { "Halte du Thorium", "CONFIRMED Polestar flight node name" },
	["Menethil Harbor"] = { "Port de Menethil", "CONFIRMED Polestar flight node name" },
	["Blackrock Mountain"] = { "Mont Rochenoire", "CONFIRMED Questie zone translations" },
	["Zul'Farrak"] = { "Zul'Farrak", "CONFIRMED Questie zone translations" },
	["Dire Maul"] = { "Hache-tripes", "CONFIRMED Polestar instance map 429" },
	["Maraudon"] = { "Maraudon", "CONFIRMED Questie zone translations" },
	["Scarlet Monastery"] = { "Monastère écarlate", "CONFIRMED Polestar instance map 189" },
	["Razorfen Kraul"] = { "Kraal de Tranchebauge", "CONFIRMED Polestar instance map 47" },
	["Razorfen Downs"] = { "Souilles de Tranchebauge", "CONFIRMED Polestar instance map 129" },
	["Wailing Caverns"] = { "Cavernes des Lamentations", "CONFIRMED Polestar instance map 43" },
	["Stratholme"] = { "Stratholme", "CONFIRMED Questie zone translations" },
	["Scholomance"] = { "Scholomance", "CONFIRMED Questie zone translations" },
	["Uldaman"] = { "Uldaman", "CONFIRMED Questie zone translations" },
	["Sunken Temple"] = { "Temple englouti", "CONFIRMED Polestar instance map 109" },
	["Shadowfang Keep"] = { "Donjon d'Ombrecroc", "CONFIRMED Polestar instance map 33" },
	["Gnomeregan"] = { "Gnomeregan", "CONFIRMED Questie zone translations" },
	["Blackfathom Deeps"] = { "Profondeurs de Brassenoire", "CONFIRMED Polestar instance map 48" },
	["Zul'Gurub"] = { "Zul'Gurub", "CONFIRMED Questie zone translations" },
	["Onyxia's Lair"] = { "Repaire d'Onyxia", "CONFIRMED Polestar instance map 249" },
	["Ahn'Qiraj"] = { "Ahn'Qiraj", "CONFIRMED Questie zone translations" },
	["The Barrens"] = { "Les Tarides", "CONFIRMED Questie zone translations" },
	["Tanaris"] = { "Tanaris", "CONFIRMED Questie zone translations" },
	["Winterspring"] = { "Berceau-de-l'Hiver", "CONFIRMED Questie zone translations" },
	["Silithus"] = { "Silithus", "CONFIRMED Questie zone translations" },
	["Feralas"] = { "Féralas", "CONFIRMED Questie zone translations" },
	["Desolace"] = { "Désolace", "CONFIRMED Questie zone translations" },
	["Dustwallow Marsh"] = { "Marécage d'Âprefange", "CONFIRMED Questie zone translations" },
	["Thousand Needles"] = { "Mille pointes", "CONFIRMED Questie zone translations" },
	["Stonetalon Mountains"] = { "Les Serres-Rocheuses", "CONFIRMED Questie zone translations" },
	["Ashenvale"] = { "Orneval", "CONFIRMED Questie zone translations" },
	["Un'Goro Crater"] = { "Cratère d'Un'Goro", "CONFIRMED Questie zone translations" },
	["Felwood"] = { "Gangrebois", "CONFIRMED Questie zone translations" },
	["Azshara"] = { "Azshara", "CONFIRMED Questie zone translations" },
	["Stranglethorn Vale"] = { "Vallée de Strangleronce", "CONFIRMED Questie zone translations" },
	["Hillsbrad Foothills"] = { "Contreforts de Hautebrande", "CONFIRMED Questie zone translations" },
	["Eastern Plaguelands"] = { "Maleterres de l'est", "CONFIRMED Questie zone translations" },
	["Western Plaguelands"] = { "Maleterres de l'ouest", "CONFIRMED Questie zone translations" },
	["Burning Steppes"] = { "Steppes ardentes", "CONFIRMED Questie zone translations" },
	["Searing Gorge"] = { "Gorge des Vents brûlants", "CONFIRMED Questie zone translations" },
	["Badlands"] = { "Terres ingrates", "CONFIRMED Questie zone translations" },
	["Swamp of Sorrows"] = { "Marais des Chagrins", "CONFIRMED Questie zone translations" },
	["Blasted Lands"] = { "Terres foudroyées", "CONFIRMED Questie zone translations" },
	["Arathi Highlands"] = { "Hautes-terres d'Arathi", "CONFIRMED Questie zone translations" },
	["The Hinterlands"] = { "Les Hinterlands", "CONFIRMED Questie zone translations" },
	["Tirisfal Glades"] = { "Clairières de Tirisfal", "CONFIRMED Questie zone translations" },
	["Silverpine Forest"] = { "Forêt des Pins argentés", "CONFIRMED Questie zone translations" },
	["Aerie Peak"] = { "Nid-de-l'Aigle", "CONFIRMED Polestar flight node name" },
	["Alcaz Prison"] = { "Alcaz Prison", "UNCONFIRMED no source found: English" },
	["Alterac Mountains"] = { "Montagnes d'Alterac", "CONFIRMED Questie zone translations" },
	["Astranaar"] = { "Astranaar", "UNCONFIRMED no source found: English" },
	["Blackmaw Hold"] = { "Blackmaw Hold", "UNCONFIRMED no source found: English" },
	["Bloodvenom Post"] = { "Poste de la Vénéneuse", "CONFIRMED Polestar flight node name" },
	["Camp Taurajo"] = { "Camp Taurajo", "CONFIRMED Polestar flight node name" },
	["Chillwind Camp"] = { "Camp du Noroît", "CONFIRMED Polestar flight node name" },
	["City of Dalaran"] = { "Cité de Dalaran", "CONFIRMED Questie zone translations" },
	["Darkshire"] = { "Darkshire", "CONFIRMED Polestar flight node name" },
	["Darkshore"] = { "Sombrivage", "CONFIRMED Questie zone translations" },
	["Deadwind Pass"] = { "Défilé de Deuillevent", "CONFIRMED Questie zone translations" },
	["Dun Morogh"] = { "Dun Morogh", "CONFIRMED Questie zone translations" },
	["Durotar"] = { "Durotar", "CONFIRMED Questie zone translations" },
	["Duskwood"] = { "Bois de la Pénombre", "CONFIRMED Questie zone translations" },
	["Elwynn Forest"] = { "Forêt d'Elwynn", "CONFIRMED Questie zone translations" },
	["Excavation Site: Wetlands"] = { "Excavations : les Paluns", "CONFIRMED Questie zone translations" },
	["Farholde Keep"] = { "Donjon de Fort-Lointain", "CONFIRMED Polestar flight node name" },
	["Flame Crest"] = { "Corniches des flammes", "CONFIRMED Polestar flight node name" },
	["Krol'dok Stronghold"] = { "Krol'dok Stronghold", "UNCONFIRMED no source found: English" },
	["Lakeshire"] = { "Comté-du-Lac", "CONFIRMED Polestar flight node name" },
	["Loch Modan"] = { "Loch Modan", "CONFIRMED Questie zone translations" },
	["Morgan's Vigil"] = { "Veille de Morgan", "CONFIRMED Polestar flight node name" },
	["Mount Hyjal"] = { "Mont Hyjal", "CONFIRMED Questie zone translations" },
	["Mulgore"] = { "Mulgore", "CONFIRMED Questie zone translations" },
	["Nethergarde Keep"] = { "Rempart-du-Néant", "CONFIRMED Polestar flight node name" },
	["Nijel's Point"] = { "Combe de Nijel", "CONFIRMED Polestar flight node name" },
	["Powderfuse Port"] = { "Powderfuse Port", "UNCONFIRMED no source found: English" },
	["Ragefire Chasm"] = { "Gouffre de Ragefeu", "CONFIRMED Questie zone translations" },
	["Redridge Mountains"] = { "Les Carmines", "CONFIRMED Questie zone translations" },
	["Refuge Pointe"] = { "Refuge de l'Ornière", "CONFIRMED Polestar flight node name" },
	["Rog'mar"] = { "Rog’mar", "CONFIRMED Polestar flight node name" },
	["Ruins of Lordaeron"] = { "Ruines de Lordaeron", "CONFIRMED Questie zone translations" },
	["Rut'theran Village"] = { "Rut'theran", "CONFIRMED Polestar flight node name" },
	["Sentinel Hill"] = { "Colline des sentinelles", "CONFIRMED Polestar flight node name" },
	["Shen'dralas"] = { "Shen’dralas", "CONFIRMED Questie zone translations" },
	["Stonetalon Peak"] = { "Pic des Serres-Rocheuses", "CONFIRMED Polestar flight node name" },
	["Stormwind Stockade"] = { "La Prison", "CONFIRMED Questie zone translations" },
	["Summit of Eternity"] = { "Sommet d’Éternité", "CONFIRMED Polestar flight node name" },
	["Tainted Foothills"] = { "Contreforts Souillés", "CONFIRMED Polestar flight node name" },
	["Talonbranch Glade"] = { "Clairière de Griffebranche", "CONFIRMED Polestar flight node name" },
	["Talrendis Point"] = { "Halte de Talrendis", "CONFIRMED Polestar flight node name" },
	["Teldrassil"] = { "Teldrassil", "CONFIRMED Questie zone translations" },
	["Thalanaar"] = { "Thalanaar", "UNCONFIRMED no source found: English" },
	["The Deadmines"] = { "Les Mortemines", "CONFIRMED Questie zone translations" },
	["The Drowned City"] = { "The Drowned City", "UNCONFIRMED no source found: English" },
	["The Hall of Thanes"] = { "La salle des Thanes", "CONFIRMED Questie zone translations" },
	["The Riverglades"] = { "Rives Claires", "CONFIRMED Questie zone translations" },
	["The Sepulcher"] = { "Le Sépulcre", "CONFIRMED Polestar flight node name" },
	["The Shaper's Terrace"] = { "The Shaper's Terrace", "UNCONFIRMED no source found: English" },
	["Thelsamar"] = { "Thelsamar", "UNCONFIRMED no source found: English" },
	["Tidegear Coast"] = { "Tidegear Coast", "UNCONFIRMED no source found: English" },
	["Valanaar"] = { "Valanaar", "UNCONFIRMED no source found: English" },
	["Westfall"] = { "Marche de l'Ouest", "CONFIRMED Questie zone translations" },
	["Wetlands"] = { "Les Paluns", "CONFIRMED Questie zone translations" },
	["Zephras Isle"] = { "Île de Zéphras", "CONFIRMED Questie zone translations" },
	["Zoram'gar Outpost"] = { "Avant-poste de Zoram'gar", "CONFIRMED Polestar flight node name" },
	},
	subzones = {
	["Ratchet"] = { "Ratchet", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["The Crossroads"] = { "La Croisée", "UNCONFIRMED subzone assumed equal to the confirmed Polestar flight node name" },
	["Valley of Strength"] = { "Vallée de la Force", "CONFIRMED Polestar WMOAreaTable subzone names" },
	["Trade District"] = { "Quartier commerçant", "CONFIRMED Polestar WMOAreaTable subzone names" },
	["Booty Bay"] = { "Baie-du-Butin", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["Gadgetzan"] = { "Gadgetzan", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Attune quote text, name used as is in the client text" },
	["Tarren Mill"] = { "Moulin-de-Tarren", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["Everlook"] = { "Long-guet", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["Blackrock Mountain"] = { "Mont Rochenoire", "CONFIRMED Questie zone translations" },
	["Theramore Isle"] = { "Theramore", "UNCONFIRMED taken equal to the place's name" },
	["Grom'gol Base Camp"] = { "Grom'gol", "UNCONFIRMED taken equal to the place's name" },
	["The Stockade"] = { "La Prison", "CONFIRMED Questie zone translations" },
	["Blackrock Depths"] = { "Profondeurs de Blackrock", "CONFIRMED Questie zone translations" },
	["Blackrock Spire"] = { "Pic Blackrock", "CONFIRMED Questie zone translations" },
	["Molten Core"] = { "Cœur du Magma", "CONFIRMED Questie zone translations" },
	["Blackwing Lair"] = { "Repaire de l'Aile noire", "CONFIRMED Questie zone translations" },
	["Ruins of Ahn'Qiraj"] = { "Ruines d'Ahn'Qiraj", "CONFIRMED Questie zone translations" },
	["The Temple of Atal'Hakkar"] = { "Le temple d'Atal'Hakkar", "CONFIRMED Questie zone translations" },
	["Moonglade"] = { "Reflet-de-Lune", "CONFIRMED Questie zone translations" },
	},
	money = {
	GOLD_AMOUNT = { "%d Or", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	SILVER_AMOUNT = { "%d Argent", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	COPPER_AMOUNT = { "%d Cuivre", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	GOLD_AMOUNT_SYMBOL = { "o", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	SILVER_AMOUNT_SYMBOL = { "a", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	COPPER_AMOUNT_SYMBOL = { "c", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	},
	globals = {
		ERR_TRADE_COMPLETE = { "Échange terminé.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_CANCELLED = { "Transaction annulée.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_BAG_FULL = { "Échec de la transaction, vous n'avez pas assez de place.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_TARGET_BAG_FULL = { "Échec de la transaction, la cible n'a pas assez de place.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_TOO_FAR = { "Vous êtes trop loin pour effectuer une transaction.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_TARGET_DEAD = { "Aucune transaction n'est possible avec des joueurs morts.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_SELF = { "Impossible d'échanger avec vous-même.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_WRONG_REALM = { "Vous ne pouvez échanger que des objets invoqués avec les joueurs d'autres royaumes.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		JOINED_PARTY = { "%s rejoint le groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		LEFT_PARTY = { "%s a quitté le groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_UNINVITE_YOU = { "Vous avez été renvoyé du groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_LEFT_GROUP_YOU = { "Vous quittez le groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_GROUP_DISBANDED = { "Le groupe n'existe plus.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_NEW_LEADER_S = { "%s est maintenant responsable du groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_INITIATE_TRADE_S = { "Vous avez demandé à effectuer une transaction avec %s.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_SET_LOOT_GROUP = { "Mode de butin en Butin de groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_DECLINE_GROUP_S = { "%s refuse votre invitation à rejoindre le groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_ALREADY_IN_GROUP_S = { "%s est déjà dans un groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_BAD_PLAYER_NAME_S = { "Impossible de trouver le personnage '%s'.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_IGNORING_YOU_S = { "%s ignore vos messages.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_GROUP_FULL = { "Votre groupe est complet.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_CHAT_PLAYER_NOT_FOUND_S = { "Aucun joueur nommé '%s' ne joue actuellement.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_INVITE_PLAYER_S = { "Vous avez invité %s à rejoindre votre groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_NOT_LEADER = { "Vous n'êtes pas le chef du groupe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		UNKNOWNOBJECT = { "Inconnu", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		UNKNOWN = { "Inconnu", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		CONVERT_TO_RAID = { "Mode Raid", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	},
	spells = { RITUAL_OF_SUMMONING = { "Rituel d'invocation", "CONFIRMED Wowhead frFR classic spell 698" }, HEARTHSTONE = { "Pierre de foyer", "CONFIRMED Wowhead frFR classic spell 8690" } },
}
