-- What players call the places, for tests/localisation/place_words_old_test.lua and place_chat_test.lua, and the two Wubers those hold
-- side by side: today's and the last release's.
--   local S = dofile(T.dir .. "/lib/place_said.lua")(T, G)   S.TAG, S.SAID, S.each(list, fn), S.pair(side, lang), S.lacks(why)
return function(T, G)
local S, ok = { TAG = "v2.9.9" }, T.ok
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

-- { place, words that are it wherever they stand, words that are it only beside "summon" or "to" (many are everyday words) }
S.SAID = {
	{ "Ragefire Chasm", "rfc;ragefire" }, { "The Hall of Thanes", "thanes;hall of thanes", nil, "hot" },
	{ "Ruins of Lordaeron", "lordaeron;lorda", "rol" }, { "Wailing Caverns", "wc;wailing;wailing caverns" },
	{ "The Deadmines", "van cleef;deadmines;todesminen;mortemines", "mines" }, { "Shadowfang Keep", "sfk;shadowfang;bsf" },
	{ "Blackfathom Deeps", "bfd;blackfathom;bft" }, { "Stormwind Stockade", "stocks;stockade;stockades" },
	{ "Excavation Site: Wetlands", "excavation;excavation site", "es" }, { "City of Dalaran", "dalaran;dala", "dal" },
	{ "Gnomeregan", "gnomer", "gno" }, { "Razorfen Kraul", "rfk;kraul" }, { "Razorfen Downs", "rfd", "downs" },
	{ "Scarlet Monastery", "sm;scarlet;monastery;smgy;smlib;sma;smg;sml;smc;smcath;sm cath;sm library;scarlet cathedral", "cath;library;lib;armory;armoury" },
	{ "The Drowned City", "drowned city;tdc", "drowned;dc" }, { "Krol'dok Stronghold", "krol;kroldok", "ks" },
	{ "Uldaman", "uld;ulda" }, { "Zul'Farrak", "zf;farrak;zulfa;zulfarrak" }, { "Maraudon", "mara;princess run" },
	{ "Alcaz Prison", "alcaz;alcaz prison", "ap" }, { "Sunken Temple", "st;sunken temple;sunken;atal", "temple" },
	{ "Blackrock Mountain", "brm;brd;lbrs;ubrs;brs;blackrock;mc;molten;molten core;bwl;jed;arena run", "rend" },
	{ "Dire Maul", "dire maul;dme;dmw;dmn;dmt;dm east;dm west;dm north", "tribute" }, { "Blackmaw Hold", "blackmaw;bmh" },
	{ "The Shaper's Terrace", "shapers terrace;shapers", nil, "terrace" },
	{ "Stratholme", "strat;strath;stratholme;strat live;strat ud;strat undead;service entrance;service gate;baron run", "ud;baron", "live;undead" },
	{ "Scholomance", "scholo;sholo" }, { "Onyxia's Lair", "ony;onyxia" }, { "Zul'Gurub", "zg;gurub" }, { "Ahn'Qiraj", "aq;aq20;aq40" },
	{ "The Barrow Deeps", "barrow deeps;the barrow deeps", "barrow;bd" }, { "Hyjal Summit", "hyjal summit", "hs" }, { "Mount Hyjal", "hyjal;mount hyjal" },
	{ "Eastern Plaguelands", "epl;naxx;naxxramas" }, { "Durotar", "razor hill;razorhill" }, { "Mulgore", "bloodhoof;bloodhoof village" },
	{ "Dun Morogh", "kharanos" }, { "Elwynn Forest", "goldshire" }, { "Tirisfal Glades", "tirisfal", "brill" }, { "Blasted Lands", "dark portal;the dark portal" },
	{ "Orgrimmar", "org;og" }, { "Undercity", "uc" }, { "Thunder Bluff", "tb" }, { "Booty Bay", "bb;booty" }, { "Gadgetzan", "gadget;gz" },
	{ "Tarren Mill", "tm" }, { "Light's Hope Chapel", "lights hope;lhc", "lh" }, { "Nighthaven", "moonglade", "mg" }, { "Hillsbrad Foothills", "hillsbrad", "hb" },
	{ "Winterspring", "ws;winterspring;wspring" }, { "Tanaris", "tana" }, { "Silithus", "sili" }, { "Desolace", "deso" },
}

function S.each(list, fn) for w in (list or ""):gmatch("[^;]+") do fn(w) end end
-- two clients in one world, the same side: today's and the release
function S.pair(side, lang)
	local dir, why = release(S.TAG)
	if not dir then return nil, why end
	local new, old = G.world({ lang or "enUS" }, { side = side }), G.world({ lang or "enUS" }, { side = side, dir = dir })
	return new[side][lang or "enUS"].W, old[side][lang or "enUS"].W
end
function S.lacks(why) return T.pending and T.pending(why) or ok(false, why) end
return S
end
