-- Real Trade / General lines (17 Dec 2026), anonymised: no names, no realm. Each row is a line the public-chat
-- reader (DR.PublicWant) read wrongly before, with the answer it gives now, for a driver at the place named.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function reader(dest)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	DR.SetDest(dest)
	return w, DR
end

local function rows(w, DR, list)
	for _, r in ipairs(list) do
		eq(DR.PublicWant(r[2]), r[1], "line: " .. r[2])
	end
	T.clean(w)
end

test("real chat lines: 'port' after a place name asks for a ride", function()
	local w, DR = reader("Orgrimmar")
	rows(w, DR, {
		{ "match", "org port pls" },
		{ "match", "wtb org port" },
		{ "match", "WTB og port" },
		{ "match", "lf orgimmar port" },
		{ "elsewhere", "WTB OG to TB port" },
	})
end)

test("real chat lines: 'port' after a place name names the right place", function()
	local w, DR = reader("Undercity")
	rows(w, DR, {
		{ "match", "wtb UC port :)" },
		{ "match", "LF UC Port 50s" },
		{ "match", "WTB port for UC" },
		{ "match", "lf mage for UC port + water" },
		{ "elsewhere", "WTB UC > TB port" },
		{ "elsewhere", "WTB TB PORT 1G" },
		{ "elsewhere", "wtb EPL port" },
		{ "elsewhere", "wtb loch modan port for sleeping bag" },
	})
end)

test("real chat lines: a dash between two places reads as 'to'", function()
	local w, DR = reader("Undercity")
	rows(w, DR, {
		{ "match", "lf portal OG-UC" },
		{ "match", "WTB portal OG - UC 1g" },
		{ "match", "need tp og- uc" },
		{ "elsewhere", "LF PORTAL UC-OG" },
		{ "elsewhere", "WTB portal UC - ORG" },
		{ "elsewhere", "WTB portal undercity-ogr" },
		{ "match", "Portal von ORg nach UC - 50s?" },
		{ "match", "WTB UC portal form ORg" },
	})
end)

test("real chat lines: short Orgrimmar names riders type", function()
	local w, DR = reader("Orgrimmar")
	rows(w, DR, {
		{ "match", "WTB portal to ogri" },
		{ "match", "MAGE PORTAL TO OGRI PLEASE I PAY" },
		{ "match", "evening any mage who can port me to oggri?" },
		{ "match", "LF PORT UC -> OGR" },
		{ "match", "WTB OGRI PORTAL from UC" },
	})
end)

test("real chat lines: group finders, lock boxes and sellers are no ride request", function()
	local w, DR = reader("Thunder Bluff")
	rows(w, DR, {
		{ nil, "LF Tank ZF Full Run Summon ready" },
		{ nil, "LF Tank ZF full run have Summ" },
		{ nil, "LF Healer DME last boss only (can sum)" },
		{ nil, "LF healer for the prison can summon" },
		{ nil, "onyxia test of skill need all winterspring can summ" },
		{ nil, "LF tank & heal for City of Dalaran. 3 DPS (priest lock pala) ready." },
		{ nil, "anyone in UC doing lock boxes? Need some doing :)" },
		{ nil, "LF Rogue lock pick 175 and 125" },
		{ nil, "Portals to TB UC OG come to me" },
		{ nil, "portals from UC. 80 silvers. Water on demand with every tp thx" },
		{ nil, "Free portal UC > OG mp" },
		{ nil, "TP for UC in OG dispo" },
		{ nil, "long way to THUNDER BLUFF? summons for tips /w me" },
	})
end)

-- made up, not real lines: a "please" beside a role or "have summon" is doubtful, so the driver still sees the line as a
-- lead (Careful never invites on it); without the "please" it is a group finder's line
test("real chat lines: a 'please' keeps a doubtful group line as a lead, never an invite", function()
	local w, DR = reader("Orgrimmar")
	for _, line in ipairs({ "LF1M tank Org, have summon pls", "LF1M healer Org, have summon please" }) do
		eq(DR.PublicWant(line), "match", "line: " .. line)
		eq(DR.Careful(line, "public"), "lead", "careful: " .. line)
	end
	eq(DR.PublicWant("LF1M tank Org, have summon"), nil, "no please: a group finder's line")
	T.clean(w)
end)

test("real chat lines: controls that still ask", function()
	local w, DR = reader("Orgrimmar")
	rows(w, DR, {
		{ "match", "wtb summon to org w me" },
		{ "match", "can you summon me to org?" },
		{ "match", "anyone can summon me to org" },
		{ "match", "LF summon to org, tank here" },
		{ "match", "any lock can summ me to org?" },
		{ "match", "LF free portal to og" },
		{ "match", "Any portal from UC to org?" },
		{ "elsewhere", "WTB SUM - Gadget" },
	})
end)

-- Every line below is made up, not a real line. A rider who names a role, a class or the group is still a rider: what
-- counts is what the line asks for. Release 2.7.4 gave the same answers for all of these.
local RIDERS = {
	match = {
		"need summon org, healer here",
		"need summ org tank",
		"wtb summon org (healer)",
		"WTB summ org tank 60",
		"anyone summon org? healer waiting",
		"need summon to org, healer here",
		"tank here need summ org",
		"healer LF summon org",
		"60 tank wtb summon org",
		"need org summ dps",
		"need a summ org healer",
		"can someone summon org? im the tank",
		"can anyone port me org, healer",
		"can you summon org healer here",
		"looking for summon org, dps warrior",
		"looking for a summ to org, im heals",
		"any lock summon org? tank waiting on group",
		"any summons org? healer",
		"need port org healer",
		"wtb port org dps 50s",
		"wtb portal org, tank here",
		"need 2 summons org, tank and healer",
		"need lock org, healer here",
		"LF warlock org, tank waiting",
		"wtb org summ holy priest healer",
		"mage dps need summon org",
		"LFG healer, need summon org",
		"group is waiting, need summ org, dps",
		"dps lfg, wtb summ org",
		"need summ org for raid, resto healer",
		"paying 1g summon org tank",
		"need summ org, can summ back after",
		"need summon org, have gold",
		"can summon pls org",
		"have summoner? need org",
		"wtb summon org, we have healer waiting",
		"anyone can summon org? tank here",
		"someone summon org im heals",
		"org summon? healer here",
		"summon org healer here",
		"LF summ org rogue dps 60",
		"need taxi org, healer",
		"lfsumm org tank",
		"pls summ org healer",
		"org can summon?",
		"summon to org? w me",
		"need sumon org tank",
		"any lock pick me up org",
		"need tp org healer",
		"LF tank and summon org",
		"need healer and summon to org",
		"tank looking for summon org",
		"any healer or lock that can summon me org",
		"group needs summ org healer and tank",
		"tank + healer need summon org",
		"we need summon org, tank dps healer",
		"we need a summ to org have healer",
		"wtb 5 summons org full group tank healer 3 dps",
		"LF1 summon org, tank",
		"lf sum org (tank) have gold",
		"wtb summon for healer to org",
		"wtb summon for tank org",
		"LF summon for our healer org",
		"need summon for 1 dps org",
		"my healer needs summon org",
		"our tank needs a summ org",
		"need someone to summon tank org",
		"anyone able to summon a healer org",
		"LF lock to summon healer org",
		"LF warlock summon 3 dps org",
		"dps need org summon can pay",
		"healer need summ org have mats",
		"if anyone can summon org healer here",
		"heal lf tp org",
		"mage dispo pour tp org?",
		"wtb org summ we can summon rest",
		"anyone going org? healer need summon",
		"LF tank, also need summ org",
		"healer org summon?",
		"tank wtb summ org asap",
		"want summon org dps",
		"healer wants summ org",
	},
	unclear = { -- two places named: heard, never listed as a rider for one of them
		"LF summon org, dps for ony",
		"wtb summ org, im healer for mc",
		"LF org summon, tank for brd",
		"LF portal org healer for rfc",
		"wtb summ org now tank for ubrs",
	},
	elsewhere = {
		"LF port org 2 dps",
		"healer waiting in org need summ",
		"2 dps need port org",
		"have 2 healers need summon org",
	},
}
local GROUP_FINDERS = {
	"LF tank ZF, summon ready",
	"LF healer ZF summon ready",
	"LF1M healer org summon ready",
	"LF tank org, have summon",
	"LF healer org can summon",
	"LF1M tank Org, have summon",
	"LF2M dps ZF, can summ",
	"LF 2 dps ZF summ ready",
	"need tank for brd, can summon",
	"need healer ubrs have summ",
	"LF dps strat summon ready",
	"LF strat tank, summons ready",
	"LF tank and healer ZF, summon rdy",
	"looking for healer for sunken temple, have summon",
	"need 1 dps org, summ ready",
	"LF3M tank healer dps, can port org",
	"LF healer to finish ZF, summon ready",
	"any healer for ZF? summon ready",
	"LF lock and healer for org",
	"LF tank, healer, lock for org",
	"LF healer mara have lock can summ",
	"need heals org, lock can be summoned",
	"LF1M dps rfc org, got healer, have summon",
	"LF tank last boss, can summon",
	"need all org can summ",
	"LF healer UC, have summons",
	"anyone need summ org? tank here can summon",
	"LF healer, summon at stone org",
	"LF tank for RFC org, summons up",
	"LF1 healer ZF have lock for summon",
	"tank needed ZF, can summon",
	"healer needed for brd, summon ready",
	"ZF LF healer/tank summ rdy",
	"LF dps and healer Mara, can summon from org",
	"need one more dps zul farrak, have summoner",
	"Uldaman group need heals and dps, can summ",
	"LF any dps strat live, got summons",
}

test("real chat lines: (made up) a rider who names a role, a class or the group is heard, never invited unasked", function()
	local w, DR = reader("Orgrimmar")
	for want, list in pairs(RIDERS) do
		for _, line in ipairs(list) do
			eq(DR.PublicWant(line), want, "line: " .. line)
			ok(DR.Careful(line, "public") ~= "invite", "no automatic invite: " .. line)
		end
	end
	T.clean(w)
end)

test("real chat lines: (made up) a group finder that offers a summon is no rider", function()
	local w, DR = reader("Orgrimmar")
	for _, line in ipairs(GROUP_FINDERS) do
		eq(DR.PublicWant(line), nil, "line: " .. line)
		eq(DR.Careful(line, "public"), "ignore", "careful: " .. line)
	end
	T.clean(w)
end)

test("real chat lines: (made up) words a seller and a rider both use leave the rider heard", function()
	local w, DR = reader("Orgrimmar")
	for _, line in ipairs({ "wtb summ org mp me", "mage dispo pour tp org?", "can someone come to me and port org" }) do
		eq(DR.PublicWant(line), "match", "line: " .. line)
		eq(DR.Careful(line, "public"), "lead", "careful: " .. line)
	end
	T.clean(w)
end)

test("real chat lines: a dash before a misspelt long place name reads as 'to'", function()
	local w, DR = reader("Thunder Bluff")
	eq(DR.PublicWant("WTB portal ogr-tunderbluff"), "match")
	eq(DR.Careful("WTB portal ogr-tunderbluff", "public"), "lead")
	T.clean(w)
end)
