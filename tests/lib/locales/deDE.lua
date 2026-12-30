-- deDE (German) locale data for Wuber's offline fake game: what a Classic-era WoW client in this language shows.
-- Sources: Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) flight node names, subzone names, instance map names and NPC names;
-- Questie zone translations (Era entries) for zone and dungeon names; Attune quote texts; Tukui locale files for chat channel names;
-- the wow-globalstrings GlobalStrings dump for money words and system messages; Wowhead de.classic for class, race and spell names.
-- Ding by Yendi (GPL-3.0) fixtures were checked and hold no names used here.
-- Every entry is { text, status }; status is "CONFIRMED <source>" when the exact string was seen in a source, else "UNCONFIRMED <why>".
-- Names and texts of the game belong to Blizzard Entertainment.
return {
	locale = "deDE", language = "German",
	credits = "Polestar (GPL-3.0, Copyright (c) 2026 The Polestar authors) flight node, subzone, instance and NPC names; Questie zone translations; Attune quote texts; Tukui locale files; wow-globalstrings dump; Wowhead deDE classic; Names and texts of the game belong to Blizzard Entertainment.",
	channels = {
		general = { "Allgemein", "CONFIRMED Tukui German locale" }, trade = { "Handel", "CONFIRMED Tukui German locale" }, localdefense = { "LokaleVerteidigung", "CONFIRMED Tukui German locale" },
		lookingforgroup = { "SucheNachGruppe", "CONFIRMED Tukui German locale" }, worlddefense = { "WeltVerteidigung", "UNCONFIRMED pattern of the other channel names" },
		services = { "Handel (Dienstleistungen)", "UNCONFIRMED spec example, not seen in a source" },
	},
	cityWord = { "Stadt", "UNCONFIRMED spec example, not seen in a source" },
	classes = {
		WARRIOR = { male = "Krieger", female = "Kriegerin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		PALADIN = { male = "Paladin", female = "Paladin", src = "CONFIRMED Wowhead deDE classic (female form same as male)" },
		HUNTER = { male = "Jäger", female = "Jägerin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		ROGUE = { male = "Schurke", female = "Schurkin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		PRIEST = { male = "Priester", female = "Priesterin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		SHAMAN = { male = "Schamane", female = "Schamanin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		MAGE = { male = "Magier", female = "Magierin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		WARLOCK = { male = "Hexenmeister", female = "Hexenmeisterin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		DRUID = { male = "Druide", female = "Druidin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
	},
	races = {
		Human = { male = "Mensch", female = "Menschin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		Orc = { male = "Orc", female = "Orc", src = "CONFIRMED Wowhead deDE classic (female form same as male)" },
		Dwarf = { male = "Zwerg", female = "Zwergin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		NightElf = { male = "Nachtelf", female = "Nachtelfe", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		Scourge = { male = "Untoter", female = "Untote", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		Tauren = { male = "Tauren", female = "Taurin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		Gnome = { male = "Gnom", female = "Gnomin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
		Troll = { male = "Troll", female = "Trollin", src = "male CONFIRMED Wowhead deDE classic; female UNCONFIRMED from language knowledge" },
	},
	maps = {
	[1414] = { "Kalimdor", "CONFIRMED Questie zone translations (Era client)" },  -- Kalimdor
	[1415] = { "Östliche Königreiche", "CONFIRMED Questie zone translations (Era client)" },  -- Eastern Kingdoms
	[1413] = { "Brachland", "CONFIRMED Questie zone translations (Era client)" },  -- The Barrens
	[1411] = { "Durotar", "CONFIRMED Questie zone translations (Era client)" },  -- Durotar
	[1454] = { "Orgrimmar", "CONFIRMED Questie zone translations (Era client)" },  -- Orgrimmar
	[1412] = { "Mulgore", "CONFIRMED Questie zone translations (Era client)" },  -- Mulgore
	[1456] = { "Thunder Bluff", "CONFIRMED Questie zone translations (Era client)" },  -- Thunder Bluff
	[1446] = { "Tanaris", "CONFIRMED Questie zone translations (Era client)" },  -- Tanaris
	[1444] = { "Feralas", "CONFIRMED Questie zone translations (Era client)" },  -- Feralas
	[1445] = { "Marschen von Dustwallow", "CONFIRMED Questie zone translations (Era client)" },  -- Dustwallow Marsh
	[1443] = { "Desolace", "CONFIRMED Questie zone translations (Era client)" },  -- Desolace
	[1442] = { "Steinkrallengebirge", "CONFIRMED Questie zone translations (Era client)" },  -- Stonetalon Mountains
	[1440] = { "Ashenvale", "CONFIRMED Questie zone translations (Era client)" },  -- Ashenvale
	[1441] = { "Tausend Nadeln", "CONFIRMED Questie zone translations (Era client)" },  -- Thousand Needles
	[1451] = { "Silithus", "CONFIRMED Questie zone translations (Era client)" },  -- Silithus
	[1452] = { "Winterspring", "CONFIRMED Questie zone translations (Era client)" },  -- Winterspring
	[1438] = { "Teldrassil", "CONFIRMED Questie zone translations (Era client)" },  -- Teldrassil
	[1457] = { "Darnassus", "CONFIRMED Questie zone translations (Era client)" },  -- Darnassus
	[1420] = { "Tirisfal", "CONFIRMED Questie zone translations (Era client)" },  -- Tirisfal Glades
	[1458] = { "Undercity", "CONFIRMED Questie zone translations (Era client)" },  -- Undercity
	[1429] = { "Wald von Elwynn", "CONFIRMED Questie zone translations (Era client)" },  -- Elwynn Forest
	[1453] = { "Stormwind", "CONFIRMED Questie zone translations (Era client)" },  -- Stormwind City
	[1426] = { "Dun Morogh", "CONFIRMED Questie zone translations (Era client)" },  -- Dun Morogh
	[1455] = { "Ironforge", "CONFIRMED Questie zone translations (Era client)" },  -- Ironforge
	[1434] = { "Schlingendorntal", "CONFIRMED Questie zone translations (Era client)" },  -- Stranglethorn Vale
	[1424] = { "Vorgebirge von Hillsbrad", "CONFIRMED Questie zone translations (Era client)" },  -- Hillsbrad Foothills
	[1423] = { "Östliche Pestländer", "CONFIRMED Questie zone translations (Era client)" },  -- Eastern Plaguelands
	[1428] = { "Brennende Steppe", "CONFIRMED Questie zone translations (Era client)" },  -- Burning Steppes
	[1418] = { "Ödland", "CONFIRMED Questie zone translations (Era client)" },  -- Badlands
	[1435] = { "Sümpfe des Elends", "CONFIRMED Questie zone translations (Era client)" },  -- Swamp of Sorrows
	[1417] = { "Arathihochland", "CONFIRMED Questie zone translations (Era client)" },  -- Arathi Highlands
	[1425] = { "Hinterland", "CONFIRMED Questie zone translations (Era client)" },  -- The Hinterlands
	[1416] = { "Alteracgebirge", "CONFIRMED Questie zone translations (Era client)" },  -- Alterac Mountains
	[1419] = { "Verwüstete Lande", "CONFIRMED Questie zone translations (Era client)" },  -- Blasted Lands
	[1421] = { "Silberwald", "CONFIRMED Questie zone translations (Era client)" },  -- Silverpine Forest
	[1449] = { "Un'Goro-Krater", "CONFIRMED Questie zone translations (Era client)" },  -- Un'Goro Crater
	[1450] = { "Moonglade", "CONFIRMED Questie zone translations (Era client)" },  -- Moonglade
	[1447] = { "Azshara", "CONFIRMED Questie zone translations (Era client)" },  -- Azshara
	[1439] = { "Dunkelküste", "CONFIRMED Questie zone translations (Era client)" },  -- Darkshore
	[1427] = { "Sengende Schlucht", "CONFIRMED Questie zone translations (Era client)" },  -- Searing Gorge
	[1437] = { "Sumpfland", "CONFIRMED Questie zone translations (Era client)" },  -- Wetlands
	[1422] = { "Westliche Pestländer", "CONFIRMED Questie zone translations (Era client)" },  -- Western Plaguelands
	[1448] = { "Teufelswald", "CONFIRMED Questie zone translations (Era client)" },  -- Felwood
	[1430] = { "Gebirgspass der Totenwinde", "CONFIRMED Questie zone translations" },  -- Deadwind Pass
	[1431] = { "Dämmerwald", "CONFIRMED Questie zone translations" },  -- Duskwood
	[1432] = { "Loch Modan", "CONFIRMED Questie zone translations" },  -- Loch Modan
	[1433] = { "Rotkammgebirge", "CONFIRMED Questie zone translations" },  -- Redridge Mountains
	[1436] = { "Westfall", "CONFIRMED Questie zone translations" },  -- Westfall
	[2482] = { "Hyjal", "CONFIRMED Questie zone translations" },  -- Mount Hyjal
	[2521] = { "Die Insel Zephras", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	[2548] = { "Flusslande", "CONFIRMED Questie zone translations" },  -- Riverglades
	[2652] = { "Shen'dralas", "CONFIRMED Questie zone translations" },  -- Shen'dralas
	[2665] = { "Die Insel Zephras", "CONFIRMED Questie zone translations" },  -- Zephras Isle
	},
	places = {
	["Undercity"] = { "Undercity", "CONFIRMED Questie zone translations (Era client)" },
	["Orgrimmar"] = { "Orgrimmar", "CONFIRMED Questie zone translations (Era client)" },
	["Thunder Bluff"] = { "Thunder Bluff", "CONFIRMED Questie zone translations (Era client)" },
	["Stormwind"] = { "Stormwind", "CONFIRMED Questie zone translations (Era client)" },
	["Ironforge"] = { "Ironforge", "CONFIRMED Questie zone translations (Era client)" },
	["Darnassus"] = { "Darnassus", "CONFIRMED Questie zone translations (Era client)" },
	["Ratchet"] = { "Ratchet", "CONFIRMED Polestar flight node name" },
	["Crossroads"] = { "Crossroads", "CONFIRMED Polestar flight node name" },
	["Gadgetzan"] = { "Gadgetzan", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Everlook"] = { "Everlook", "UNCONFIRMED Era client keeps the English name here, not seen in a source" },
	["Cenarion Hold"] = { "Burg Cenarius", "CONFIRMED Polestar flight node name" },
	["Camp Mojache"] = { "Camp Mojache", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Feathermoon Stronghold"] = { "Festung Feathermoon", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Brackenwall Village"] = { "Brackenwall", "CONFIRMED Polestar flight node name" },
	["Theramore"] = { "Theramore", "CONFIRMED Polestar flight node name" },
	["Splintertree Post"] = { "Splintertreeposten", "CONFIRMED Polestar flight node name" },
	["Sun Rock Retreat"] = { "Sonnenfels", "CONFIRMED Polestar flight node name" },
	["Shadowprey Village"] = { "Shadowprey", "CONFIRMED Polestar flight node name" },
	["Freewind Post"] = { "Freiwindposten", "CONFIRMED Polestar flight node name" },
	["Marshal's Refuge"] = { "Marshals Zuflucht", "CONFIRMED Polestar flight node name" },
	["Nighthaven"] = { "Nighthaven", "UNCONFIRMED Era client keeps the English name here, not seen in a source" },
	["Valormok"] = { "Valormok", "UNCONFIRMED Era client keeps the English name here, not seen in a source" },
	["Auberdine"] = { "Auberdine", "CONFIRMED Polestar flight node name" },
	["Booty Bay"] = { "Booty Bay", "CONFIRMED Polestar flight node name" },
	["Grom'gol"] = { "Grom'gol", "CONFIRMED Polestar flight node name" },
	["Tarren Mill"] = { "Tarrens Mühle", "CONFIRMED Polestar flight node name" },
	["Southshore"] = { "Southshore", "CONFIRMED Attune quote text, name used as is in the client text" },
	["Light's Hope Chapel"] = { "Kapelle des hoffnungsvollen Lichts", "CONFIRMED Polestar flight node name" },
	["Kargath"] = { "Kargath", "CONFIRMED Polestar flight node name" },
	["Stonard"] = { "Stonard", "CONFIRMED Polestar flight node name" },
	["Hammerfall"] = { "Hammerfall", "CONFIRMED Polestar NPC names (Peon von Hammerfall)" },
	["Revantusk Village"] = { "Revantusk", "CONFIRMED Polestar flight node name" },
	["Thorium Point"] = { "Thoriumspitze", "CONFIRMED Polestar flight node name" },
	["Menethil Harbor"] = { "Hafen von Menethil", "CONFIRMED Polestar flight node name" },
	["Blackrock Mountain"] = { "Der Blackrock", "CONFIRMED Questie zone translations (Era client)" },
	["Zul'Farrak"] = { "Zul'Farrak", "CONFIRMED Questie zone translations (Era client)" },
	["Dire Maul"] = { "Düsterbruch", "CONFIRMED Polestar instance map 429" },
	["Maraudon"] = { "Maraudon", "CONFIRMED Questie zone translations (Era client)" },
	["Scarlet Monastery"] = { "Scharlachrotes Kloster", "CONFIRMED Polestar instance map 189" },
	["Razorfen Kraul"] = { "Kral von Razorfen", "CONFIRMED Polestar instance map 47" },
	["Razorfen Downs"] = { "Hügel von Razorfen", "CONFIRMED Polestar instance map 129" },
	["Wailing Caverns"] = { "Höhlen des Wehklagens", "CONFIRMED Polestar instance map 43" },
	["Stratholme"] = { "Stratholme", "CONFIRMED Questie zone translations (Era client)" },
	["Scholomance"] = { "Scholomance", "CONFIRMED Questie zone translations (Era client)" },
	["Uldaman"] = { "Uldaman", "CONFIRMED Questie zone translations (Era client)" },
	["Sunken Temple"] = { "Versunkener Tempel", "CONFIRMED Polestar instance map 109" },
	["Shadowfang Keep"] = { "Burg Shadowfang", "CONFIRMED Polestar instance map 33" },
	["Gnomeregan"] = { "Gnomeregan", "CONFIRMED Questie zone translations (Era client)" },
	["Blackfathom Deeps"] = { "Blackfathom-Tiefe", "CONFIRMED Polestar instance map 48" },
	["Zul'Gurub"] = { "Zul'Gurub", "CONFIRMED Questie zone translations (Era client)" },
	["Onyxia's Lair"] = { "Onyxias Hort", "CONFIRMED Polestar instance map 249" },
	["Ahn'Qiraj"] = { "Ahn'Qiraj", "CONFIRMED Questie zone translations (Era client)" },
	["The Barrens"] = { "Brachland", "CONFIRMED Questie zone translations (Era client)" },
	["Tanaris"] = { "Tanaris", "CONFIRMED Questie zone translations (Era client)" },
	["Winterspring"] = { "Winterspring", "CONFIRMED Questie zone translations (Era client)" },
	["Silithus"] = { "Silithus", "CONFIRMED Questie zone translations (Era client)" },
	["Feralas"] = { "Feralas", "CONFIRMED Questie zone translations (Era client)" },
	["Desolace"] = { "Desolace", "CONFIRMED Questie zone translations (Era client)" },
	["Dustwallow Marsh"] = { "Marschen von Dustwallow", "CONFIRMED Questie zone translations (Era client)" },
	["Thousand Needles"] = { "Tausend Nadeln", "CONFIRMED Questie zone translations (Era client)" },
	["Stonetalon Mountains"] = { "Steinkrallengebirge", "CONFIRMED Questie zone translations (Era client)" },
	["Ashenvale"] = { "Ashenvale", "CONFIRMED Questie zone translations (Era client)" },
	["Un'Goro Crater"] = { "Un'Goro-Krater", "CONFIRMED Questie zone translations (Era client)" },
	["Felwood"] = { "Teufelswald", "CONFIRMED Questie zone translations (Era client)" },
	["Azshara"] = { "Azshara", "CONFIRMED Questie zone translations (Era client)" },
	["Stranglethorn Vale"] = { "Schlingendorntal", "CONFIRMED Questie zone translations (Era client)" },
	["Hillsbrad Foothills"] = { "Vorgebirge von Hillsbrad", "CONFIRMED Questie zone translations (Era client)" },
	["Eastern Plaguelands"] = { "Östliche Pestländer", "CONFIRMED Questie zone translations (Era client)" },
	["Western Plaguelands"] = { "Westliche Pestländer", "CONFIRMED Questie zone translations (Era client)" },
	["Burning Steppes"] = { "Brennende Steppe", "CONFIRMED Questie zone translations (Era client)" },
	["Searing Gorge"] = { "Sengende Schlucht", "CONFIRMED Questie zone translations (Era client)" },
	["Badlands"] = { "Ödland", "CONFIRMED Questie zone translations (Era client)" },
	["Swamp of Sorrows"] = { "Sümpfe des Elends", "CONFIRMED Questie zone translations (Era client)" },
	["Blasted Lands"] = { "Verwüstete Lande", "CONFIRMED Questie zone translations (Era client)" },
	["Arathi Highlands"] = { "Arathihochland", "CONFIRMED Questie zone translations (Era client)" },
	["The Hinterlands"] = { "Hinterland", "CONFIRMED Questie zone translations (Era client)" },
	["Tirisfal Glades"] = { "Tirisfal", "CONFIRMED Questie zone translations (Era client)" },
	["Silverpine Forest"] = { "Silberwald", "CONFIRMED Questie zone translations (Era client)" },
	["Aerie Peak"] = { "Aerie Peak", "CONFIRMED Polestar flight node name" },
	["Alcaz Prison"] = { "Alcaz Prison", "UNCONFIRMED no source found: English" },
	["Alterac Mountains"] = { "Alteracgebirge", "CONFIRMED Questie zone translations" },
	["Astranaar"] = { "Astranaar", "UNCONFIRMED no source found: English" },
	["Blackmaw Hold"] = { "Blackmaw Hold", "UNCONFIRMED no source found: English" },
	["Bloodvenom Post"] = { "Blutgiftposten", "CONFIRMED Polestar flight node name" },
	["Camp Taurajo"] = { "Camp Taurajo", "CONFIRMED Polestar flight node name" },
	["Chillwind Camp"] = { "Chillwind-Lager", "CONFIRMED Polestar flight node name" },
	["City of Dalaran"] = { "Dalaran", "CONFIRMED Questie zone translations" },
	["Darkshire"] = { "Dunkelhain", "CONFIRMED Polestar flight node name" },
	["Darkshore"] = { "Dunkelküste", "CONFIRMED Questie zone translations" },
	["Deadwind Pass"] = { "Gebirgspass der Totenwinde", "CONFIRMED Questie zone translations" },
	["Dun Morogh"] = { "Dun Morogh", "CONFIRMED Questie zone translations" },
	["Durotar"] = { "Durotar", "CONFIRMED Questie zone translations" },
	["Duskwood"] = { "Dämmerwald", "CONFIRMED Questie zone translations" },
	["Elwynn Forest"] = { "Wald von Elwynn", "CONFIRMED Questie zone translations" },
	["Excavation Site: Wetlands"] = { "Ausgrabungsstätte: Sumpfland", "CONFIRMED Questie zone translations" },
	["Farholde Keep"] = { "Burg Farholde", "CONFIRMED Polestar flight node name" },
	["Flame Crest"] = { "Flammenkamm", "CONFIRMED Polestar flight node name" },
	["Krol'dok Stronghold"] = { "Krol'dok Stronghold", "UNCONFIRMED no source found: English" },
	["Lakeshire"] = { "Seenhain", "CONFIRMED Polestar flight node name" },
	["Loch Modan"] = { "Loch Modan", "CONFIRMED Questie zone translations" },
	["Morgan's Vigil"] = { "Morgans Wacht", "CONFIRMED Polestar flight node name" },
	["Mount Hyjal"] = { "Hyjal", "CONFIRMED Questie zone translations" },
	["Mulgore"] = { "Mulgore", "CONFIRMED Questie zone translations" },
	["Nethergarde Keep"] = { "Burg Nethergarde", "CONFIRMED Polestar flight node name" },
	["Nijel's Point"] = { "Die Nijelspitze", "CONFIRMED Polestar flight node name" },
	["Powderfuse Port"] = { "Powderfuse Port", "UNCONFIRMED no source found: English" },
	["Ragefire Chasm"] = { "Ragefireabgrund", "CONFIRMED Questie zone translations" },
	["Redridge Mountains"] = { "Rotkammgebirge", "CONFIRMED Questie zone translations" },
	["Refuge Pointe"] = { "Die Zuflucht", "CONFIRMED Polestar flight node name" },
	["Rog'mar"] = { "Rog'mar", "CONFIRMED Polestar flight node name" },
	["Ruins of Lordaeron"] = { "Die Ruinen von Lordaeron", "CONFIRMED Questie zone translations" },
	["Rut'theran Village"] = { "Rut'theran", "CONFIRMED Polestar flight node name" },
	["Sentinel Hill"] = { "Späherkuppe", "CONFIRMED Polestar flight node name" },
	["Shen'dralas"] = { "Shen'dralas", "CONFIRMED Questie zone translations" },
	["Stonetalon Peak"] = { "Steinkrallengipfel", "CONFIRMED Polestar flight node name" },
	["Stormwind Stockade"] = { "Das Verlies", "CONFIRMED Questie zone translations" },
	["Summit of Eternity"] = { "Gipfel der Ewigkeit", "CONFIRMED Polestar flight node name" },
	["Tainted Foothills"] = { "Besudeltes Vorgebirge", "CONFIRMED Polestar flight node name" },
	["Talonbranch Glade"] = { "Nachtlaublichtung", "CONFIRMED Polestar flight node name" },
	["Talrendis Point"] = { "Talrendisspitze", "CONFIRMED Polestar flight node name" },
	["Teldrassil"] = { "Teldrassil", "CONFIRMED Questie zone translations" },
	["Thalanaar"] = { "Thalanaar", "UNCONFIRMED no source found: English" },
	["The Deadmines"] = { "Die Todesminen", "CONFIRMED Questie zone translations" },
	["The Drowned City"] = { "The Drowned City", "UNCONFIRMED no source found: English" },
	["The Hall of Thanes"] = { "Die Halle der Thanen", "CONFIRMED Questie zone translations" },
	["The Riverglades"] = { "Flusslande", "CONFIRMED Questie zone translations" },
	["The Sepulcher"] = { "Das Grabmal", "CONFIRMED Polestar flight node name" },
	["The Shaper's Terrace"] = { "The Shaper's Terrace", "UNCONFIRMED no source found: English" },
	["Thelsamar"] = { "Thelsamar", "UNCONFIRMED no source found: English" },
	["Tidegear Coast"] = { "Tidegear Coast", "UNCONFIRMED no source found: English" },
	["Valanaar"] = { "Valanaar", "UNCONFIRMED no source found: English" },
	["Westfall"] = { "Westfall", "CONFIRMED Questie zone translations" },
	["Wetlands"] = { "Sumpfland", "CONFIRMED Questie zone translations" },
	["Zephras Isle"] = { "Die Insel Zephras", "CONFIRMED Questie zone translations" },
	["Zoram'gar Outpost"] = { "Zoram'gar-Außenposten", "CONFIRMED Polestar flight node name" },
	},
	subzones = {
	["Ratchet"] = { "Ratchet", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["The Crossroads"] = { "Crossroads", "UNCONFIRMED subzone assumed equal to the confirmed Polestar flight node name" },
	["Valley of Strength"] = { "Das Tal der Stärke", "CONFIRMED Polestar WMOAreaTable subzone names" },
	["Trade District"] = { "Der Handelsdistrikt", "CONFIRMED Polestar WMOAreaTable subzone names" },
	["Booty Bay"] = { "Booty Bay", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["Gadgetzan"] = { "Gadgetzan", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Attune quote text, name used as is in the client text" },
	["Tarren Mill"] = { "Tarrens Mühle", "UNCONFIRMED subzone assumed equal to the town name; CONFIRMED Polestar flight node name" },
	["Everlook"] = { "Everlook", "UNCONFIRMED Era client keeps the English name here, not seen in a source" },
	["Blackrock Mountain"] = { "Der Blackrock", "CONFIRMED Questie zone translations (Era client)" },
	["Theramore Isle"] = { "Theramore", "UNCONFIRMED taken equal to the place's name" },
	["Grom'gol Base Camp"] = { "Grom'gol", "UNCONFIRMED taken equal to the place's name" },
	["The Stockade"] = { "Das Verlies", "CONFIRMED Questie zone translations" },
	["Blackrock Depths"] = { "Blackrocktiefen", "CONFIRMED Questie zone translations" },
	["Blackrock Spire"] = { "Blackrockspitze", "CONFIRMED Questie zone translations" },
	["Molten Core"] = { "Geschmolzener Kern", "CONFIRMED Questie zone translations" },
	["Blackwing Lair"] = { "Pechschwingenhort", "CONFIRMED Questie zone translations" },
	["Ruins of Ahn'Qiraj"] = { "Ruinen von Ahn'Qiraj", "CONFIRMED Questie zone translations" },
	["The Temple of Atal'Hakkar"] = { "Der Tempel von Atal'Hakkar", "CONFIRMED Questie zone translations" },
	["Moonglade"] = { "Moonglade", "CONFIRMED Questie zone translations" },
	},
	money = {
	GOLD_AMOUNT = { "%d Gold", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	SILVER_AMOUNT = { "%d Silber", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	COPPER_AMOUNT = { "%d Kupfer", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	GOLD_AMOUNT_SYMBOL = { "G", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	SILVER_AMOUNT_SYMBOL = { "S", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	COPPER_AMOUNT_SYMBOL = { "K", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	},
	globals = {
		ERR_TRADE_COMPLETE = { "Handel abgeschlossen.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_CANCELLED = { "Handel abgebrochen.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_BAG_FULL = { "Handel fehlgeschlagen, Ihr habt nicht genug Platz.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_TARGET_BAG_FULL = { "Handel fehlgeschlagen, Ziel hat nicht genug Platz.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_TOO_FAR = { "Handelsziel ist zu weit entfernt.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_TARGET_DEAD = { "Ihr könnt mit toten Spielern keinen Handel treiben.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_SELF = { "Ihr könnt nicht mit Euch selbst handeln.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_TRADE_WRONG_REALM = { "Mit den Spielern anderer Realms können nur herbeigezauberte Gegenstände gehandelt werden.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		JOINED_PARTY = { "%s schließt sich der Gruppe an.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		LEFT_PARTY = { "%s verlässt die Gruppe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_UNINVITE_YOU = { "Ihr wurdet aus der Gruppe entfernt.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_LEFT_GROUP_YOU = { "Ihr verlasst die Gruppe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_GROUP_DISBANDED = { "Eure Gruppe wurde aufgelöst.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_NEW_LEADER_S = { "%s ist jetzt der Gruppenanführer.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_INITIATE_TRADE_S = { "Ihr wollt mit %s handeln.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_SET_LOOT_GROUP = { "Plündern in \"Plündern als Gruppe\" geändert.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_DECLINE_GROUP_S = { "%s lehnt Eure Einladung in die Gruppe ab.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_ALREADY_IN_GROUP_S = { "%s gehört bereits zu einer Gruppe.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_BAD_PLAYER_NAME_S = { "Spieler '%s' ist nicht auffindbar.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_IGNORING_YOU_S = { "%s ignoriert Euch.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_GROUP_FULL = { "Eure Gruppe ist voll.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_CHAT_PLAYER_NOT_FOUND_S = { "Momentan ist kein Spieler mit dem Namen '%s' online.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_INVITE_PLAYER_S = { "Ihr habt %s eingeladen, sich Eurer Gruppe anzuschließen.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		ERR_NOT_LEADER = { "Ihr seid nicht der Gruppenanführer.", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		UNKNOWNOBJECT = { "Unbekannt", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		UNKNOWN = { "Unbekannt", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
		CONVERT_TO_RAID = { "Schlachtzug", "CONFIRMED GlobalStrings dump (wow-globalstrings)" },
	},
	spells = { RITUAL_OF_SUMMONING = { "Ritual der Beschwörung", "CONFIRMED Wowhead deDE classic spell 698" }, HEARTHSTONE = { "Ruhestein", "CONFIRMED Wowhead deDE classic spell 8690" } },
}
