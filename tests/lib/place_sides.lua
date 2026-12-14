-- tests/lib/place_sides.lua: which faction each town and city among the first 79 places belongs to, typed from the
-- game's own facts (whose flight master and guards are there), NOT read from the addon's lists: a wrong entry in the
-- code must disagree with this. "H" Horde, "A" Alliance, "" both (a neutral town). Dungeons and zones are not listed:
-- both factions may go there.
return {
	-- capital cities
	["Undercity"] = "H", ["Orgrimmar"] = "H", ["Thunder Bluff"] = "H",
	["Stormwind"] = "A", ["Ironforge"] = "A", ["Darnassus"] = "A",

	-- Kalimdor
	["Ratchet"] = "", ["Gadgetzan"] = "", ["Everlook"] = "", ["Cenarion Hold"] = "", ["Marshal's Refuge"] = "",
	["Nighthaven"] = "",
	["Crossroads"] = "H", ["Camp Mojache"] = "H", ["Brackenwall Village"] = "H", ["Splintertree Post"] = "H",
	["Sun Rock Retreat"] = "H", ["Shadowprey Village"] = "H", ["Freewind Post"] = "H", ["Valormok"] = "H",
	["Feathermoon Stronghold"] = "A", ["Theramore"] = "A", ["Auberdine"] = "A",

	-- Eastern Kingdoms
	["Booty Bay"] = "", ["Light's Hope Chapel"] = "", ["Thorium Point"] = "",
	["Grom'gol"] = "H", ["Tarren Mill"] = "H", ["Kargath"] = "H", ["Stonard"] = "H", ["Hammerfall"] = "H",
	["Revantusk Village"] = "H",
	["Southshore"] = "A", ["Menethil Harbor"] = "A",
}
