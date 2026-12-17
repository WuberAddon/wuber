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
