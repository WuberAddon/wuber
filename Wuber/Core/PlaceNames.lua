-- Module: Core.PlaceNames
-- Purpose: the game's own names of places, in every language Wuber has them in. Data only, and the one list of those
--   languages: the names shown, search, and what is typed, heard or read in chat (Core/Places.lua, Drive/Places.lua) all
--   read it here.
-- API: W.PlaceNames (LANGUAGES, MAPS, Of, Every)
-- Internals: NAMES
-- Uses: Core.Locale (W.Locale.FALLBACK, with a nil check)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/locale/map_language_test.lua
-- From: new
--
-- To add a language: its code in LANGUAGES and its name in every row of NAMES. Nothing else in the addon lists the languages
-- of places. The rules and the steps for a new place, map or language: docs/localisation/PLACE-NAMES.md.
--
-- The names are Blizzard's own, not translations made here: read from the WoW Forever client tables (build 1.60.1.71619,
-- each row's table and id behind it). The key is the place's English name as Core/Places.lua writes it, and that English name
-- is what is saved, sent and compared. A language that is left out of a row reads the one W.Locale.FALLBACK names (Latin
-- American Spanish: the Spanish of Spain): esMX stands only where the two differ. A flight master's node ("Town, Zone")
-- gives its town.

local _, W = ...
local Mod = W.Module("Core.PlaceNames", {})

local LANGUAGES = { "esES", "esMX" }
local FALLBACK = W.Locale and W.Locale.FALLBACK or {}

local NAMES = {
	-- capital cities
	["Undercity"] = { esES = "Entrañas" }, -- UiMap 1458
	["Orgrimmar"] = { esES = "Orgrimmar" }, -- UiMap 1454
	["Thunder Bluff"] = { esES = "Cima del Trueno" }, -- UiMap 1456
	["Stormwind"] = { esES = "Ventormenta" }, -- TaxiNodes 2
	["Ironforge"] = { esES = "Forjaz" }, -- UiMap 1455
	["Darnassus"] = { esES = "Darnassus" }, -- UiMap 1457
	-- towns and hubs
	["Ratchet"] = { esES = "Trinquete" }, -- AreaTable 392
	["Crossroads"] = { esES = "El Cruce" }, -- TaxiNodes 25
	["Gadgetzan"] = { esES = "Gadgetzan" }, -- AreaTable 976
	["Everlook"] = { esES = "Vista Eterna" }, -- AreaTable 2255
	["Cenarion Hold"] = { esES = "Fuerte Cenarion" }, -- AreaTable 3425
	["Camp Mojache"] = { esES = "Campamento Mojache" }, -- AreaTable 1099
	["Feathermoon Stronghold"] = { esES = "Bastión Plumaluna" }, -- AreaTable 1116
	["Brackenwall Village"] = { esES = "Poblado Murohelecho" }, -- AreaTable 496
	["Theramore"] = { esES = "Theramore" }, -- TaxiNodes 32
	["Splintertree Post"] = { esES = "Puesto del Hachazo" }, -- AreaTable 431
	["Sun Rock Retreat"] = { esES = "Refugio Roca del Sol" }, -- AreaTable 460
	["Shadowprey Village"] = { esES = "Aldea Cazasombras" }, -- AreaTable 2408
	["Freewind Post"] = { esES = "Poblado Viento Libre" }, -- AreaTable 484
	["Marshal's Refuge"] = { esES = "Refugio de Marshal" }, -- AreaTable 541
	["Nighthaven"] = { esES = "Amparo de la Noche" }, -- AreaTable 2361
	["Valormok"] = { esES = "Valormok" }, -- AreaTable 1237
	["Auberdine"] = { esES = "Auberdine" }, -- AreaTable 442
	["Booty Bay"] = { esES = "Bahía del Botín" }, -- AreaTable 35
	["Grom'gol"] = { esES = "Grom'gol" }, -- TaxiNodes 20
	["Tarren Mill"] = { esES = "Molino Tarren" }, -- AreaTable 272
	["Southshore"] = { esES = "Costasur" }, -- AreaTable 271
	["Light's Hope Chapel"] = { esES = "Capilla de la Esperanza de la Luz" }, -- AreaTable 2268
	["Kargath"] = { esES = "Kargath" }, -- AreaTable 340
	["Stonard"] = { esES = "Rocal" }, -- AreaTable 75
	["Hammerfall"] = { esES = "Sentencia" }, -- AreaTable 321
	["Revantusk Village"] = { esES = "Poblado Sañadiente" }, -- AreaTable 3317
	["Thorium Point"] = { esES = "Puesto del Torio" }, -- AreaTable 1446
	["Menethil Harbor"] = { esES = "Puerto de Menethil" }, -- AreaTable 150
	["Sentinel Hill"] = { esES = "Colina del Centinela" }, -- AreaTable 108
	["Lakeshire"] = { esES = "Villa del Lago" }, -- AreaTable 69
	["Thelsamar"] = { esES = "Thelsamar" }, -- AreaTable 144
	["The Sepulcher"] = { esES = "El Sepulcro" }, -- AreaTable 228
	["Darkshire"] = { esES = "Villa Oscura" }, -- AreaTable 42
	["Refuge Pointe"] = { esES = "Refugio de la Zaga" }, -- AreaTable 320
	["Aerie Peak"] = { esES = "Pico Nidal" }, -- AreaTable 348
	["Nethergarde Keep"] = { esES = "Castillo de Nethergarde" }, -- AreaTable 1438
	["Chillwind Camp"] = { esES = "Campamento del Orvallo" }, -- AreaTable 3197
	["Flame Crest"] = { esES = "Peñasco Llamarada" }, -- AreaTable 251
	["Morgan's Vigil"] = { esES = "Vigilia de Morgan" }, -- AreaTable 2418
	["Rog'mar"] = { esES = "Rog'mar" }, -- AreaTable 16743
	["Tidegear Coast"] = { esES = "Costa Mareanaje", esMX = "Costa Acoplamarea" }, -- TaxiNodes 3205
	["Powderfuse Port"] = { esES = "Puerto Polvofusil", esMX = "Puerto Polvomecha" }, -- AreaTable 16727
	["Farholde Keep"] = { esES = "Castillo de Farholde", esMX = "Fortaleza de Farholde" }, -- AreaTable 16724
	["Rut'theran Village"] = { esES = "Aldea Rut'theran" }, -- AreaTable 702
	["Astranaar"] = { esES = "Astranaar" }, -- AreaTable 415
	["Thalanaar"] = { esES = "Thalanaar" }, -- AreaTable 489
	["Stonetalon Peak"] = { esES = "Cima del Espolón" }, -- AreaTable 467
	["Nijel's Point"] = { esES = "Punta de Nijel" }, -- AreaTable 608
	["Bloodvenom Post"] = { esES = "Puesto del Veneno" }, -- TaxiNodes 48
	["Zoram'gar Outpost"] = { esES = "Avanzada de Zoram'gar" }, -- AreaTable 2897
	["Talrendis Point"] = { esES = "Punta Talrendis" }, -- AreaTable 3137
	["Talonbranch Glade"] = { esES = "Claro Ramaespolón" }, -- TaxiNodes 65
	["Camp Taurajo"] = { esES = "Campamento Taurajo" }, -- AreaTable 378
	["Summit of Eternity"] = { esES = "Cima de la Eternidad" }, -- AreaTable 16849
	["Tainted Foothills"] = { esES = "Laderas Máculas", esMX = "Laderas Maculadas" }, -- AreaTable 16853
	["Valanaar"] = { esES = "Valanaar" }, -- AreaTable 16638
	-- dungeons and raids
	["Blackrock Mountain"] = { esES = "Montaña Roca Negra" }, -- AreaTable 25
	["Zul'Farrak"] = { esES = "Zul'Farrak" }, -- AreaTable 978
	["Dire Maul"] = { esES = "La Masacre" }, -- AreaTable 2557
	["Maraudon"] = { esES = "Maraudon" }, -- AreaTable 2100
	["Scarlet Monastery"] = { esES = "Monasterio Escarlata" }, -- AreaTable 796
	["Razorfen Kraul"] = { esES = "Horado Rajacieno" }, -- AreaTable 491
	["Razorfen Downs"] = { esES = "Zahúrda Rajacieno" }, -- AreaTable 722
	["Wailing Caverns"] = { esES = "Cuevas de los Lamentos" }, -- AreaTable 718
	["Stratholme"] = { esES = "Stratholme" }, -- AreaTable 2017
	["Scholomance"] = { esES = "Scholomance" }, -- AreaTable 2057
	["Uldaman"] = { esES = "Uldaman" }, -- AreaTable 1337
	["Sunken Temple"] = { esES = "Templo Sumergido" }, -- AreaTable 1417
	["Shadowfang Keep"] = { esES = "Castillo de Colmillo Oscuro" }, -- AreaTable 209
	["Gnomeregan"] = { esES = "Gnomeregan" }, -- AreaTable 133
	["Blackfathom Deeps"] = { esES = "Cavernas de Brazanegra" }, -- AreaTable 719
	["Zul'Gurub"] = { esES = "Zul'Gurub" }, -- AreaTable 19
	["Onyxia's Lair"] = { esES = "Guarida de Onyxia" }, -- AreaTable 2159
	["Ahn'Qiraj"] = { esES = "Ahn'Qiraj" }, -- AreaTable 3428
	["City of Dalaran"] = { esES = "Ciudad de Dalaran" }, -- AreaTable 16544
	["Alcaz Prison"] = { esES = "Prisión de Alcaz" }, -- AreaTable 16620
	["Blackmaw Hold"] = { esES = "Bastión Faucenegra" }, -- AreaTable 1216
	["Excavation Site: Wetlands"] = { esES = "Excavación: Los Humedales", esMX = "Sitio de Excavación: Los Humedales" }, -- AreaTable 16732
	["Krol'dok Stronghold"] = { esES = "Bastión Krol'dok", esMX = "Bastión de Krol'dok" }, -- AreaTable 16842
	["Ruins of Lordaeron"] = { esES = "Ruinas de Lordaeron" }, -- AreaTable 153
	["The Drowned City"] = { esES = "La Ciudad Sumergida", esMX = "La Ciudad Anegada" }, -- AreaTable 16550
	["The Hall of Thanes"] = { esES = "El Salón de los Feudales", esMX = "El Salón de Señores Feudales" }, -- AreaTable 16919
	["The Shaper's Terrace"] = { esES = "El Bancal del Creador" }, -- AreaTable 16667
	["Ragefire Chasm"] = { esES = "Sima Ígnea" }, -- AreaTable 2437
	["Stormwind Stockade"] = { esES = "Mazmorras de Ventormenta" }, -- Map 34
	["The Deadmines"] = { esES = "Las Minas de la Muerte" }, -- AreaTable 1581
	-- zones
	["The Barrens"] = { esES = "Los Baldíos" }, -- UiMap 1413
	["Tanaris"] = { esES = "Tanaris" }, -- UiMap 1446
	["Winterspring"] = { esES = "Cuna del Invierno" }, -- UiMap 1452
	["Silithus"] = { esES = "Silithus" }, -- UiMap 1451
	["Feralas"] = { esES = "Feralas" }, -- UiMap 1444
	["Desolace"] = { esES = "Desolace" }, -- UiMap 1443
	["Dustwallow Marsh"] = { esES = "Marjal Revolcafango" }, -- UiMap 1445
	["Thousand Needles"] = { esES = "Las Mil Agujas" }, -- UiMap 1441
	["Stonetalon Mountains"] = { esES = "Sierra Espolón" }, -- UiMap 1442
	["Ashenvale"] = { esES = "Vallefresno" }, -- UiMap 1440
	["Un'Goro Crater"] = { esES = "Cráter de Un'Goro" }, -- UiMap 1449
	["Felwood"] = { esES = "Frondavil" }, -- UiMap 1448
	["Azshara"] = { esES = "Azshara" }, -- UiMap 1447
	["Stranglethorn Vale"] = { esES = "Vega de Tuercespina" }, -- UiMap 1434
	["Hillsbrad Foothills"] = { esES = "Laderas de Trabalomas" }, -- UiMap 1424
	["Eastern Plaguelands"] = { esES = "Tierras de la Peste del Este" }, -- UiMap 1423
	["Western Plaguelands"] = { esES = "Tierras de la Peste del Oeste" }, -- UiMap 1422
	["Burning Steppes"] = { esES = "Las Estepas Ardientes" }, -- UiMap 1428
	["Searing Gorge"] = { esES = "La Garganta de Fuego" }, -- UiMap 1427
	["Badlands"] = { esES = "Tierras Inhóspitas" }, -- UiMap 1418
	["Swamp of Sorrows"] = { esES = "Pantano de las Penas" }, -- UiMap 1435
	["Blasted Lands"] = { esES = "Las Tierras Devastadas" }, -- UiMap 1419
	["Arathi Highlands"] = { esES = "Tierras Altas de Arathi" }, -- UiMap 1417
	["The Hinterlands"] = { esES = "Tierras del Interior" }, -- UiMap 1425
	["Tirisfal Glades"] = { esES = "Claros de Tirisfal" }, -- UiMap 1420
	["Silverpine Forest"] = { esES = "Bosque de Argénteos" }, -- UiMap 1421
	["Mount Hyjal"] = { esES = "Monte Hyjal" }, -- UiMap 2482
	["Alterac Mountains"] = { esES = "Montañas de Alterac" }, -- UiMap 1416
	["Loch Modan"] = { esES = "Loch Modan" }, -- UiMap 1432
	["Duskwood"] = { esES = "Bosque del Ocaso" }, -- UiMap 1431
	["Westfall"] = { esES = "Páramos de Poniente" }, -- UiMap 1436
	["Redridge Mountains"] = { esES = "Montañas Crestagrana" }, -- UiMap 1433
	["Wetlands"] = { esES = "Los Humedales" }, -- UiMap 1437
	["Deadwind Pass"] = { esES = "Paso de la Muerte" }, -- UiMap 1430
	["The Riverglades"] = { esES = "Clarofluvial", esMX = "Claros del Río" }, -- UiMap 2548
	["Shen'dralas"] = { esES = "Shen'dralas" }, -- UiMap 2652
	["Durotar"] = { esES = "Durotar" }, -- UiMap 1411
	["Mulgore"] = { esES = "Mulgore" }, -- UiMap 1412
	["Dun Morogh"] = { esES = "Dun Morogh" }, -- UiMap 1426
	["Elwynn Forest"] = { esES = "Bosque de Elwynn" }, -- UiMap 1429
	["Teldrassil"] = { esES = "Teldrassil" }, -- UiMap 1438
	["Darkshore"] = { esES = "Costa Oscura" }, -- UiMap 1439
	["Zephras Isle"] = { esES = "Isla de Zephras", esMX = "Isla Zephras" }, -- UiMap 2521
	-- a flight master's node (W.TAXI) whose name is not its place's
	["Feathermoon"] = { esES = "Plumaluna" }, -- TaxiNodes 41
	-- the game's other maps: no places of Wuber's, but a screen may show their name
	["Kalimdor"] = { esES = "Kalimdor" }, -- UiMap 1414
	["Eastern Kingdoms"] = { esES = "Reinos del Este" }, -- UiMap 1415
	["Moonglade"] = { esES = "Claro de la Luna" }, -- UiMap 1450
	["Alterac Valley"] = { esES = "Valle de Alterac" }, -- UiMap 1459
	["Warsong Gulch"] = { esES = "Garganta Grito de Guerra" }, -- UiMap 1460
	["Arathi Basin"] = { esES = "Cuenca de Arathi" }, -- UiMap 1461
	["Darkspear Islands"] = { esES = "Islas Lanza Negra" }, -- UiMap 2524
}

W.PlaceNames = {
	-- the languages other than English that every place has a name in
	LANGUAGES = LANGUAGES,
	-- the game's maps that are no place of Wuber's: uiMapID -> the English name above
	MAPS = { [1414] = "Kalimdor", [1415] = "Eastern Kingdoms", [1450] = "Moonglade", [1459] = "Alterac Valley",
		[1460] = "Warsong Gulch", [1461] = "Arathi Basin", [2524] = "Darkspear Islands" },
}

-- The name of a place (its English name) in a language, or nil: no such place, or a language without names here.
function W.PlaceNames.Of(name, code)
	local row = NAMES[name]
	if not row then return nil end
	return row[code] or row[FALLBACK[code]]
end

-- Every name a place (its English name) has in the languages above, each once. code: only in that language, all its kinds
-- (esES: the Spanish of Spain and of Latin America); none for a language without names here.
function W.PlaceNames.Every(name, code)
	local out, seen = {}, {}
	for _, loc in ipairs(LANGUAGES) do
		local own = (not code or loc:sub(1, 2) == code:sub(1, 2)) and W.PlaceNames.Of(name, loc)
		if own and not seen[own] then
			seen[own] = true
			out[#out + 1] = own
		end
	end
	return out
end

Mod.NAMES = NAMES
