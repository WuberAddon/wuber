-- Locale data for the fake game: English (enUS), the client the fake has always played. With
-- w:setLocale("enUS") the fake gives the same SHAPE as the other locales (channel names with their
-- " - Zone" / " - City" part, zoneChannelID, UnitRace / UnitSex), so a check that passes here and fails
-- in another language fails because of the language, not because of the shape. Maps, places and
-- subzones are the fake's own English names (no table needed).
-- Sources: warcraft.wiki.gg (GlobalStrings, chat channels); the fake's recorded system lines
-- (tests/harness.lua H.SYSTEM_LINES, recorded in the real client 17-21 Nov 2026).
-- Names and texts of the game belong to Blizzard Entertainment.
return {
	locale = "enUS", language = "English",
	credits = "warcraft.wiki.gg; the fake's recorded system lines",
	channels = {
		general = { "General", "CONFIRMED warcraft.wiki.gg ChatTypeInfo / recorded chat" },
		trade = { "Trade", "CONFIRMED recorded chat" },
		localdefense = { "LocalDefense", "CONFIRMED warcraft.wiki.gg" },
		lookingforgroup = { "LookingForGroup", "CONFIRMED warcraft.wiki.gg" },
		worlddefense = { "WorldDefense", "CONFIRMED warcraft.wiki.gg" },
		services = { "Services", "CONFIRMED wago.tools ChatChannels (build 1.15.9) row 45, as read by the zhCN and esES data; Wuber's older tests also use the spelling Trade (Services)" },
	},
	cityWord = { "City", "CONFIRMED recorded chat (Trade - City)" },
	classes = {
		WARRIOR = { male = "Warrior", female = "Warrior" }, PALADIN = { male = "Paladin", female = "Paladin" },
		HUNTER = { male = "Hunter", female = "Hunter" }, ROGUE = { male = "Rogue", female = "Rogue" },
		PRIEST = { male = "Priest", female = "Priest" }, SHAMAN = { male = "Shaman", female = "Shaman" },
		MAGE = { male = "Mage", female = "Mage" }, WARLOCK = { male = "Warlock", female = "Warlock" },
		DRUID = { male = "Druid", female = "Druid" },
	},
	races = {
		Human = { male = "Human", female = "Human" }, Orc = { male = "Orc", female = "Orc" },
		Dwarf = { male = "Dwarf", female = "Dwarf" }, NightElf = { male = "Night Elf", female = "Night Elf" },
		Scourge = { male = "Undead", female = "Undead" }, Tauren = { male = "Tauren", female = "Tauren" },
		Gnome = { male = "Gnome", female = "Gnome" }, Troll = { male = "Troll", female = "Troll" },
	},
	maps = {}, places = {}, subzones = {},
	money = {
		GOLD_AMOUNT = { "%d Gold", "CONFIRMED GlobalStrings" }, SILVER_AMOUNT = { "%d Silver", "CONFIRMED GlobalStrings" },
		COPPER_AMOUNT = { "%d Copper", "CONFIRMED GlobalStrings" }, GOLD_AMOUNT_SYMBOL = { "g", "CONFIRMED GlobalStrings" },
		SILVER_AMOUNT_SYMBOL = { "s", "CONFIRMED GlobalStrings" }, COPPER_AMOUNT_SYMBOL = { "c", "CONFIRMED GlobalStrings" },
	},
	globals = {},
	spells = { RITUAL_OF_SUMMONING = { "Ritual of Summoning", "CONFIRMED the fake's spell 698" }, HEARTHSTONE = { "Hearthstone", "CONFIRMED" } },
}
