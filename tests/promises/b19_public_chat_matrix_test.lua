-- Promise matrix for the public chat rule, written from the rule (Careful.lua "the maintainer, 1 Dec 2026"):
-- a public line becomes a rider (invite, or "lead" = held for the driver's click, the ask) only when it asks
-- for a place the driver serves. A line with no place ("no place named"), two places with nothing to tell
-- them apart ("unclear destination"), only another place ("another place"), or a mage's portal with no
-- place ("asks for a mage's portal") is ignored; sellers, [Wuber] adverts and game links are ignored too.
-- The demand log still counts a buyer for another place, no place or an unclear place, never a mage's
-- ask, a seller or a non-buyer. The driver here sells at Orgrimmar ("org"); other places are not served.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local MAGE, NOPLACE, UNCLEAR, ELSE = "asks for a mage's portal", "no place named", "unclear destination", "another place"
local DEMAND = { [NOPLACE] = true, [UNCLEAR] = true, [ELSE] = true }

-- { line, answer, reason (ignored lines only) }
local GROUPS = {
	["a request for my place is invited"] = {
		{ "LF summon to org", "invite" }, { "LF summon org", "invite" }, { "need summon to orgrimmar", "invite" },
		{ "WTB summon org", "invite" }, { "wtb summon to org pls", "invite" }, { "can someone summon me to org", "invite" },
		{ "LF summ org", "invite" }, { "LF sum org", "invite" }, { "lf summon to orgrimmar 5g", "invite" },
		{ "LF summon to org paying 1g", "invite" }, { "LF summon to org, paying 10g", "invite" },
		{ "LF summon uc to org", "invite" }, { "LF summon to org?", "invite" }, { "LF summon to org asap", "invite" },
		{ "LF summon to org now", "invite" }, { "LF summon to org ty", "invite" }, { "LF summon to org thanks", "invite" },
		{ "lf someone to summon me org", "invite" }, { "LF summon to org and uc", "invite" },
		{ "LF summon to org then uc", "invite" },
	},
	["capitals, typos of the ask word and arrows do not change a request"] = {
		{ "lf sumon to org", "invite" }, { "lf summmon to org", "invite" }, { "LF SUMMON TO ORG", "invite" },
		{ "lf summon to ORG", "invite" }, { "Lf SuMmOn To OrG", "invite" },
		{ ">> LF summon to org <<", "invite" }, { "** LF summon to org **", "invite" }, { "!!! LF summon org !!!", "invite" },
		{ "~ LF summon to org ~", "invite" }, { "LF summon >> org", "invite" }, { "LF summon > org", "invite" },
		{ "LF summon -> org", "invite" }, { "LF summon 2 org", "invite" },
		{ "LF SUMMON", "ignore", NOPLACE }, { "LF MAGE PORTAL", "ignore", MAGE }, { "LF PORTAL UC", "ignore", ELSE },
		{ "LF SUMMON TO UC", "ignore", ELSE }, { "-- LF summon to uc --", "ignore", ELSE },
	},
	["a line for my place that is not clear enough is held for a click"] = {
		{ "LF warlock summon org", "lead" }, { "LF lock to org", "lead" }, { "anyone summon to org?", "lead" },
		{ "summon to org?", "lead" }, { "LF summon to org or uc", "lead" }, { "LF summon to orgrimmar or undercity", "lead" },
		{ "summon org?", "lead" }, { "org summon?", "lead" }, { "anyone summon org?", "lead" },
		{ "any lock summon to org?", "lead" }, { "LF summon to org pst", "lead" }, { "LF summon to org whisper me", "lead" },
		{ "lf a lock to summon me to org", "lead" }, { "LF summon to org pls not uc", "lead" },
		{ "LF summon to org or tb or uc", "lead" }, { "LF mage or lock to org", "lead" },
		{ "{rt1} LF summon to org {rt1}", "lead" }, { "{star} LF summon org", "lead" },
	},
	["a portal ask for my place is a rider"] = {
		{ "LF mage port org", "lead" }, { "LF mage portal to org", "lead" }, { "LF portal to org", "lead" },
		{ "LF portal org", "lead" }, { "wtb portal to org", "lead" }, { "need portal to orgrimmar", "lead" },
		{ "LF port to org", "lead" }, { "any mage portal to org?", "lead" }, { "WTB portal and summon org", "lead" },
		{ "LF portal or summon to org", "lead" },
	},
	["a line for another place is ignored and counted"] = {
		{ "LF portal UC", "ignore", ELSE }, { "LF summon to UC", "ignore", ELSE }, { "LF summon to Undercity", "ignore", ELSE },
		{ "LF summon to Thunder Bluff", "ignore", ELSE }, { "LF summon to tb", "ignore", ELSE }, { "wtb summon uc", "ignore", ELSE },
		{ "need summon to stormwind", "ignore", ELSE }, { "LF summon to sw", "ignore", ELSE },
		{ "LF summon to dalaran", "ignore", ELSE }, { "LF summon to shatt", "ignore", ELSE },
		{ "LF summon to booty bay", "ignore", ELSE }, { "LF summon from org to uc", "ignore", ELSE },
		{ "LF portal to uc", "ignore", ELSE }, { "LF portal to dalaran", "ignore", ELSE }, { "wtb port uc", "ignore", ELSE },
		{ "LF portal to tb", "ignore", ELSE }, { "need summon 2 uc", "ignore", ELSE }, { "any warlock summon uc?", "ignore", ELSE },
		{ "lf warlock to summon me to uc", "ignore", ELSE }, { "LF summon to gadgetzan", "ignore", ELSE },
		{ "LF summon to tanaris", "ignore", ELSE }, { "LF summon to stranglethorn", "ignore", ELSE },
		{ "LF summon to blackrock", "ignore", ELSE }, { "LF summon to brd", "ignore", ELSE },
		{ "LF summon to the barrens", "ignore", ELSE }, { "LF summon to crossroads", "ignore", ELSE },
		{ "LF summon to xroads", "ignore", ELSE }, { "LF summon to ratchet", "ignore", ELSE },
		{ "LF summon to ashenvale", "ignore", ELSE }, { "LF summon to uc then org", "ignore", ELSE },
		{ "LF summon to uc or tb", "ignore", ELSE }, { "LF summon dala or shatt", "ignore", ELSE },
		{ "LF summon or portal uc", "ignore", ELSE }, { "LF lock or mage to uc", "ignore", ELSE },
		{ "{rt8} LF summon to uc", "ignore", ELSE }, { "LF port to uc", "ignore", ELSE }, { "LF port to dalaran", "ignore", ELSE },
	},
	["two places with nothing to tell them apart are unclear"] = {
		{ "LF summon org uc", "ignore", UNCLEAR }, { "summon org or tb?", "ignore", UNCLEAR },
		{ "LF summon org/uc", "ignore", UNCLEAR }, { "LF summon org, uc", "ignore", UNCLEAR },
		{ "LF summon org not uc", "ignore", UNCLEAR },
	},
	["a request with no place is ignored and counted"] = {
		{ "anyone summon stones?", "ignore", NOPLACE }, { "LF summon", "ignore", NOPLACE }, { "summon plz", "ignore", NOPLACE },
		{ "LF summon pls", "ignore", NOPLACE }, { "need a summon?", "ignore", NOPLACE }, { "anyone summoning?", "ignore", NOPLACE },
		{ "LF warlock", "ignore", NOPLACE }, { "LF lock summon", "ignore", NOPLACE }, { "WTB summon", "ignore", NOPLACE },
		{ "WTB summ", "ignore", NOPLACE }, { "lf summ", "ignore", NOPLACE }, { "lf summon to orgg", "ignore", NOPLACE },
		{ "{rt2}{rt2} summon plz", "ignore", NOPLACE }, { "[Hearthstone] LF summon", "ignore", NOPLACE },
		{ "any summons?", "ignore", NOPLACE }, { "LF lock or mage", "ignore", NOPLACE },
		{ "summon or portal plz", "ignore", NOPLACE }, { "LF summon portal", "ignore", NOPLACE },
		{ "LF summon tp", "ignore", NOPLACE },
	},
	["a mage's portal ask with no place is ignored and not counted"] = {
		{ "LF MAGE portal", "ignore", MAGE }, { "LF mage port", "ignore", MAGE }, { "LF mage for portal", "ignore", MAGE },
		{ "lf mages portal pls", "ignore", MAGE }, { "LF portal", "ignore", MAGE }, { "WTB portal", "ignore", MAGE },
		{ "need portal", "ignore", MAGE }, { "LF teleport", "ignore", MAGE }, { "LF tele", "ignore", MAGE },
		{ "lf poral", "ignore", MAGE }, { "{skull} LF MAGE portal", "ignore", MAGE }, { "any mage portal?", "ignore", MAGE },
		{ "LF mage or warlock", "ignore", MAGE },
	},
	["sellers, adverts and game links are ignored and not counted"] = {
		{ "wts portal to org", "ignore", "seller word: wts" }, { "LFM summon Orgrimmar", "ignore", "seller word: lfm" },
		{ "WTS summons", "ignore", "seller word: wts" }, { "WTS summon to org", "ignore", "seller word: wts" },
		{ "WTS portals", "ignore", "seller word: wts" }, { "wts portal to uc", "ignore", "seller word: wts" },
		{ "selling summons org", "ignore", "seller word: selling" },
		{ "WTS warlock summons any city", "ignore", "seller word: wts" },
		{ "Summoning to org, whisper me", "ignore", "seller word: whisper" },
		{ "LF summon to org /w me", "ignore", "advert phrase: w me" },
		{ "WTS linen cloth", "ignore", "seller word: wts" }, { "LF guild", "ignore", "seller word: guild" },
		{ "[Wuber] summons to Orgrimmar", "ignore", "wuber advert" },
		{ "LF summon to org |cffffd000|Hitem:6948::::::::::|h[Hearthstone]|h|r", "ignore", "game link" },
		{ "WTB |cffffd000|Hitem:6948::::::::::|h[Hearthstone]|h|r", "ignore", "game link" },
		{ "LF summon |cff71d5ff|Hspell:698|h[Ritual of Summoning]|h|r", "ignore", "game link" },
		{ "LF summon to org |cffffffff|Hitem:2589::::::::::|h[Linen Cloth]|h|r", "ignore", "game link" },
	},
	["a line that is not a buyer is ignored and not counted"] = {
		{ "LF MAGE", "ignore", "not a buyer" }, { "LF port", "ignore", "not a buyer" }, { "LF tp", "ignore", "not a buyer" },
		{ "LF dungeon", "ignore", "not a buyer" }, { "LFG RFC", "ignore", "not a buyer" }, { "LF tank", "ignore", "not a buyer" },
		{ "anyone in org?", "ignore", "not a buyer" }, { "going to org", "ignore", "not a buyer" },
		{ "in org now", "ignore", "not a buyer" }, { "org", "ignore", "not a buyer" }, { "uc", "ignore", "not a buyer" },
		{ "Orgrimmar", "ignore", "not a buyer" }, { "anyone to org?", "ignore", "not a buyer" },
		{ "Port Orgrimmar", "ignore", "no asking word" },
	},
}

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Kel Dorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = a.W.Drive
	DR.opts().watchPublic = true
	DR.opts().autoPublic = true
	DR.SetOpen(true)
	w:advance(3)
	return w, a, DR
end

-- One row, three ways: the rule's answer and reason, the line tester's action, and what the public
-- reader does with it in Trade (a rider or not, a demand-log line or not).
local function check(DR, row, n)
	local line, answer, reason = row[1], row[2], row[3]
	local v, why = DR.Careful(line, "public", "Dan Miller")
	eq(v, answer, line)
	if answer == "ignore" then eq(why, reason, "reason: " .. line) end
	local action = DR.WouldDo(line, "public").action
	ok((action == "ignore") == (answer == "ignore"), "line tester agrees: " .. line .. " " .. tostring(action))
	local who = "Zed Pyx" .. string.rep("x", n)
	local before = #DR.Log().asks
	DR.PublicLine(line, who, true)
	local rider = DR.customers[key(who)] ~= nil
	eq(rider, answer ~= "ignore", "rider only for my place: " .. line)
	local counted = #DR.Log().asks - before
	eq(counted, (answer ~= "ignore" or DEMAND[reason]) and 1 or 0, "demand log: " .. line)
end

local names, total = {}, 0
for name, rows in pairs(GROUPS) do names[#names + 1] = name total = total + #rows end
table.sort(names)

test("promise b19 publicchat the matrix holds at least 150 lines", function()
	ok(total >= 150, "matrix size " .. total)
end)

for _, name in ipairs(names) do
	test("promise b19 publicchat " .. name, function()
		local w, a, DR = driver()
		for i, row in ipairs(GROUPS[name]) do check(DR, row, i) end
		T.clean(w)
	end)
end

-- A "tp" ask is read by the portal reader (a rider for my place) but not by the request rule, so it is
-- never counted as demand: "LF tp to uc" is not counted while "LF port to uc" is. Reported as a
-- separate issue (#337); the rule's answer is kept here until the code agrees.
T.pending("promise b19 publicchat a tp ask is counted as demand like a port ask",
	"issue #337: a tp ask is a rider but never counted as demand", function()
		local w, a, DR = driver()
		check(DR, { "LF tp to uc", "ignore", ELSE }, 1)
		check(DR, { "LF tp to org", "lead" }, 2)
		T.clean(w)
	end)
