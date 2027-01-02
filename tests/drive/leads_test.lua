-- Tests of Drive.Leads (2.6.3 step 14a: told or not, and why; clicker gap; side note).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function dumpVal(v)
	local tp = type(v)
	if tp ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = tostring(k) .. "=" .. dumpVal(v[k])
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openDriver(spot, name)
	local w = T.newWorld()
	local a = T.driver(w, name or T.ANITA, { spot = spot or "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function openCrew(leaderSpot, clickerSpot, clickerClass)
	local w = T.newWorld()
	local clickerName = "Clicker One"
	local clickerRole = (clickerClass == "WARLOCK") and "lock" or "clicker"
	local leader = T.driver(w, T.ANITA, { spot = leaderSpot or "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = clickerName, role = clickerRole, app = true } }, captain = "", wizard = true },
	} } } })
	local clicker = w:addClient(clickerName, { spot = clickerSpot or "Undercity", class = clickerClass or "WARRIOR", faction = "Horde", allowMissing = not T.HAVE_UI, saved = { Wuber = { chars = {
		[key(clickerName)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	if clicker.W and clicker.W.Char then clicker.W.Char().frontDoor = true end
	w:group({ T.ANITA, clickerName })
	T.settle(w)
	leader.W.Drive.opts().autoInvite = true
	leader.W.Drive.opts().watchPublic = true
	leader.W.Drive.opts().autoPublic = false
	leader.W.Drive.SetDest(leaderSpot or "Orgrimmar")
	clicker.W.Drive.opts().autoInvite = true
	clicker.W.Drive.opts().watchPublic = true
	clicker.W.Drive.opts().autoPublic = false
	ok(leader.W.Drive.SetOpen(true), "leader open")
	T.settle(w)
	w:advance(5)
	ok(clicker.W.Drive.Selling(), "clicker selling")
	leader.W.Drive.SetBookOwn(clicker.W.myKey, true) -- (2.9.6: both windows are the player's, marked on the Crew page)
	return w, leader, clicker, leader.W.Drive
end

local function clickerHear(clicker, sender, text, seq)
	clicker:fire("CHAT_MSG_CHANNEL", text, sender, "", "Trade - City", "", "", 0, 2, "Trade", 0, seq or 1, "Player-1-00" .. tostring(seq or 1))
end

local function makeRow(a)
	local D = a.W.Driver
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(340, 120)
	parent:SetPoint("CENTER")
	parent:Show()
	return D.Row(parent, 340)
end

local function sayInTrade(w, faction, name, text, wait)
	if wait then w:advance(8) end
	if not w:player(name) then
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
end

local function readAutoReplyLiterals()
	local f = assert(io.open("Wuber/Drive/AutoReply.lua", "r"))
	local src = f:read("*a")
	f:close()
	local out, seen = {}, {}
	for kind, lit in src:gmatch('return%s+(%w+)%s*,%s*"([^"]+)"') do
		if (kind == "nil" or kind == "false") and not seen[lit] then
			seen[lit] = true
			out[#out + 1] = lit
		end
	end
	for lit in src:gmatch('return%s+false%s*,[^;\n]*"([^"]+)"%s+or%s+"([^"]+)"') do
		if not seen[lit] then
			seen[lit] = true
			out[#out + 1] = lit
		end
	end
	for lit in src:gmatch('return%s+false%s*,[^;\n]*"[^"]+"%s+or%s+"([^"]+)"') do
		if not seen[lit] then
			seen[lit] = true
			out[#out + 1] = lit
		end
	end
	return out
end

test("drive.leads: every AutoReply reason literal is mapped in DR.REPLY_CODES", function()
	local w, a, DR = openDriver()
	ok(type(DR.REPLY_CODES) == "table", "DR.REPLY_CODES exists")
	local lits = readAutoReplyLiterals()
	ok(#lits >= 20, "collected AutoReply reason literals")
	for _, lit in ipairs(lits) do
		local code = DR.REPLY_CODES[lit]
		ok(type(code) == "string" and code ~= "", "reason mapped: " .. lit)
	end
	T.clean(w)
end)

test("drive.leads: whispered vs no whisper, five simpler sentences, sent sticky, painting writes nothing", function()
	local w, a, DR, faction = openDriver()
	local D = a.W.Driver
	local r = makeRow(a)

	-- S1: whispered
	sayInTrade(w, faction, "Dan Miller", "WTB summon to Orgrimmar")
	eq(#w:whispersTo("Dan Miller", "reply"), 1, "whispered once")
	local c1 = DR.customers[key("Dan Miller")]
	local st1, code1 = DR.ReplyStatus(c1)
	eq(st1, "sent", "ReplyStatus state is sent")
	eq(code1, "S1", "ReplyStatus code is S1")

	local before = dumpVal(a.env.WuberDB)
	D.PaintRow(r, c1, a.env.GetTime())
	ok(r.reply ~= nil and r.reply:IsShown(), "whispered chip is shown")
	eq(r.reply.label:GetText(), "whispered", "chip text is whispered")
	local tip1 = D.RowTip(c1)
	ok(not tip1:find("Already whispered", 1, true) and not tip1:find("You were busy", 1, true)
		and not tip1:find("Not a clear request", 1, true) and not tip1:find("Hourly limit", 1, true)
		and not tip1:find("Another Wuber driver", 1, true), "no extra reply sentence on whispered lead")
	eq(dumpVal(a.env.WuberDB), before, "painting whispered row writes nothing to WuberDB")

	-- S1 is sticky: subsequent non-sent notes within the hour do not overwrite sent
	DR.ReplyHeard(key("Dan Miller"))
	local st1b, code1b = DR.ReplyStatus(c1)
	eq(st1b, "sent", "sent note is not replaced by ReplyHeard")
	eq(code1b, "S1", "code stays S1")
	DR.ReplyNote("Dan Miller", false, "in combat", "auto")
	local st1c, code1c = DR.ReplyStatus(c1)
	eq(st1c, "sent", "sent note is not replaced by busy/in-combat note within the hour")
	eq(code1c, "S1", "code stays S1 after in combat")
	DR.ReplyNote("Dan Miller", false, "older clicker", "auto")
	local st1d, code1d = DR.ReplyStatus(c1)
	eq(st1d, "sent", "sent note is not replaced by older clicker relay note within the hour")
	eq(code1d, "S1", "code stays S1 after older clicker")

	-- N3: mid-ride (You were busy: mid-ride, paused or in combat)
	w:advance(8)
	DR.Request("Busy Rider", "whisper", "summon Orgrimmar")
	sayInTrade(w, faction, "Eve Stone", "WTB summon to Orgrimmar")
	eq(#w:whispersTo("Eve Stone", "reply"), 0, "mid-ride: no whisper")
	local c2 = DR.customers[key("Eve Stone")]
	local st2, code2 = DR.ReplyStatus(c2)
	eq(st2, "not", "mid-ride: state not")
	eq(code2, "N3", "mid-ride: code N3")
	local before2 = dumpVal(a.env.WuberDB)
	D.PaintRow(r, c2, a.env.GetTime())
	ok(not (r.reply and r.reply:IsShown()), "no chip when not whispered")
	local tip2 = D.RowTip(c2)
	ok(tip2:find('"WTB summon to Orgrimmar"\nYou were busy: mid-ride, paused or in combat', 1, true) ~= nil,
		"tooltip shows N3 sentence right under quoted chat line")
	eq(dumpVal(a.env.WuberDB), before2, "db unchanged")

	-- N1: not a clear request
	local cN1 = { name = "Fay Wood", key = key("Fay Wood"), state = "lead", source = "public", msg = "summon Ironforge", at = a.env.GetTime() }
	DR.ReplyNote("Fay Wood", false, "place not served", "auto")
	eq(DR.ReplyStatus(cN1), "not", "N1 state not")
	ok(D.RowTip(cN1):find("Not a clear request for a place you serve", 1, true) ~= nil, "N1 sentence")

	-- S2: already whispered by another window
	local cS2 = { name = "Gil Moss", key = key("Gil Moss"), state = "lead", source = "public", msg = "WTB summon to Orgrimmar", at = a.env.GetTime() }
	DR.ReplyNote("Gil Moss", false, "already whispered within the hour", "auto")
	local stS2, codeS2 = DR.ReplyStatus(cS2)
	eq(stS2, "not", "S2 state not")
	eq(codeS2, "S2", "S2 code")
	ok(D.RowTip(cS2):find("Already whispered them this hour", 1, true) ~= nil, "S2 sentence")

	-- N10: hourly limit
	local cN10 = { name = "Hal Reed", key = key("Hal Reed"), state = "lead", source = "public", msg = "WTB summon to Orgrimmar", at = a.env.GetTime() }
	DR.ReplyNote("Hal Reed", false, "whisper back limit for the hour reached", "auto")
	ok(D.RowTip(cN10):find("Hourly limit reached", 1, true) ~= nil, "N10 sentence")

	-- N13: whose turn it was; N11("another driver"): the asker drives themselves. (4.2.1) Protects the driver from a wrong word: until 4.2.0 both said
	-- "Another Wuber driver answered them", which no Wuber can know (it hears nobody else's whisper).
	local cN13 = { name = "Ivy Lake", key = key("Ivy Lake"), state = "lead", source = "public", msg = "WTB summon to Orgrimmar", at = a.env.GetTime() }
	DR.ReplyNote("Ivy Lake", false, "another driver's turn", "auto")
	ok(D.RowTip(cN13):find("Another driver's turn", 1, true) ~= nil, "N13 sentence")
	local cN11d = { name = "Jay Pine", key = key("Jay Pine"), state = "lead", source = "public", msg = "WTB summon to Orgrimmar", at = a.env.GetTime() }
	DR.ReplyNote("Jay Pine", false, "another driver", "auto")
	ok(D.RowTip(cN11d):find("Another driver", 1, true) ~= nil and not D.RowTip(cN11d):find("Another driver's turn", 1, true), "N11 another driver sentence")
	for _, c in ipairs({ cN13, cN11d }) do ok(not D.RowTip(c):find("answered", 1, true), c.name .. ": no word of an answer nobody heard") end

	-- Silent codes (N7, N8, N11 other, N12, N14, A2, A1): no sentence in tooltip, code still recorded
	local silent = {
		{ "Kay Vale", "Whisper back to public requests is off", "N7" },
		{ "Leo Frost", "whispers are not set to go by themselves", "N8" },
		{ "Mia Snow", "in your group", "N11" },
		{ "Ned Thorn", "blocked", "N12" },
		{ "Ona Swift", "could not send", "N14" },
		{ "Pat Dawn", "not a driver", "A2" },
	}
	for _, s in ipairs(silent) do
		DR.ReplyNote(s[1], false, s[2], "auto")
		local cs = { name = s[1], key = key(s[1]), state = "lead", source = "public", msg = "WTB summon to Orgrimmar", at = a.env.GetTime() }
		local st, cd = DR.ReplyStatus(cs)
		eq(st, "not", s[3] .. " state")
		eq(cd, s[3], s[3] .. " code")
		eq(DR.ReplyTip(cs), nil, s[3] .. " has no tooltip sentence")
	end

	-- A1: whisper lead with no note
	local cWhisp = { name = "Ray Cloud", key = key("Ray Cloud"), state = "lead", source = "whisper", msg = "summon", at = a.env.GetTime() }
	local stW, codeW = DR.ReplyStatus(cWhisp)
	eq(stW, "none", "whisper lead state none")
	eq(codeW, "A1", "whisper lead code A1")
	eq(DR.ReplyTip(cWhisp), nil, "A1 has no tooltip sentence")

	-- Suppressed rows: helperOf, cameWith, busy, wantsPrice, elsewhere, askWhere, non-lead
	for _, field in ipairs({ "helperOf", "cameWith", "busy", "wantsPrice", "elsewhere", "askWhere" }) do
		local cSup = { name = "Dan Miller", key = key("Dan Miller"), state = "lead", source = "public" }
		cSup[field] = true
		eq(DR.ReplyStatus(cSup), nil, "suppressed when " .. field)
	end
	eq(DR.ReplyStatus({ name = "Dan Miller", key = key("Dan Miller"), state = "queued", source = "public" }), nil, "nil when not lead")

	T.clean(w)
end)

test("drive.leads: clicker gap closed — Warlock whispers for a summon request only its clicker heard", function()
	local w, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity", "WARRIOR")

	w:addBot("Stray Asker", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Stray Asker", "WTB summon to Orgrimmar", 1)
	w:advance(2)

	local replies = w:whispersTo("Stray Asker", "reply")
	eq(#replies, 1, "exactly one whisper sent")
	eq(replies[1] and replies[1].from, T.ANITA, "whisper came from the Warlock leader")
	eq(replies[1] and replies[1].text, LDR.ReplyText("Orgrimmar", LDR.EffectivePrice()), "matches DR.ReplyText")
	local lead = LDR.customers[key("Stray Asker")]
	ok(lead ~= nil and lead.state == "lead", "leader has lead")
	local st, code = LDR.ReplyStatus(lead)
	eq(st, "sent", "lead marked sent")
	eq(code, "S1", "lead code S1")

	-- 1) 2.6.3+ clicker sends ASK with no fifth field -> N1
	w:advance(8)
	local cKey = clicker.W.myKey
	LDR.apps[cKey] = LDR.apps[cKey] or {}
	local savedVer = LDR.apps[cKey].version
	LDR.apps[cKey].version = "2.6.3"
	LDR.Apply("ASK", cKey, "No Place", "public", nil, nil, nil)
	local l2 = LDR.customers[key("No Place")]
	local st2, code2 = LDR.ReplyStatus(l2)
	eq(st2, "not", "no place: not sent")
	eq(code2, "N1", "no place: N1")
	LDR.apps[cKey].version = savedVer

	-- 2) place Warlock does not serve -> N1
	w:advance(8)
	w:addBot("Wrong Place", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Wrong Place", "WTB summon to Ironforge", 3)
	w:advance(2)
	eq(#w:whispersTo("Wrong Place", "reply"), 0, "unserved place: no whisper")

	-- 3) older clicker (below 2.6.3) sends ASK with no fifth field -> A4
	w:advance(8)
	LDR.apps[cKey].version = "2.6.2"
	LDR.Apply("ASK", cKey, "Old Clicker", "public", nil, nil, nil)
	local lOld = LDR.customers[key("Old Clicker")]
	local stOld, codeOld = LDR.ReplyStatus(lOld)
	eq(stOld, "not", "old clicker: not sent")
	eq(codeOld, "A4", "old clicker: A4")
	LDR.apps[cKey].version = savedVer

	-- 4) mid-ride -> N3
	w:advance(8)
	LDR.Request("Rider Now", "whisper", "summon Orgrimmar")
	w:addBot("Mid Ride", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Mid Ride", "WTB summon to Orgrimmar", 4)
	w:advance(2)
	eq(#w:whispersTo("Mid Ride", "reply"), 0, "mid-ride relay: no whisper")
	local _, codeMid = LDR.ReplyStatus(LDR.customers[key("Mid Ride")])
	eq(codeMid, "N3", "mid-ride relay: N3")

	T.clean(w)
end)

test("drive.leads: fifth field stays fifth with nil station/price and space/apostrophe place", function()
	local w, leader, clicker, LDR = openCrew("Booty Bay", "Orgrimmar", "WARRIOR")

	w:addBot("Bay Asker", { spot = "Orgrimmar", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Bay Asker", "WTB summon to Booty Bay", 1)
	w:advance(2)
	eq(#w:whispersTo("Bay Asker", "reply"), 1, "Booty Bay (with space) arrived in field 5 and triggered whisper")
	T.clean(w)
end)

test("drive.leads: two Warlocks in crew — hearing Warlock whispers first, leader does not double-whisper", function()
	local w, leader, lock2, LDR = openCrew("Orgrimmar", "Undercity", "WARLOCK")

	w:addBot("Double Check", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(lock2, "Double Check", "WTB summon to Orgrimmar", 1)
	w:advance(2)
	eq(#w:whispersTo("Double Check", "reply"), 1, "only one whisper total across both Warlocks")
	T.clean(w)
end)

test("drive.leads: side note — relayed public invite gets offer mark, relayed whisper does not", function()
	local w, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity", "WARRIOR")
	LDR.opts().autoPublic = true

	w:addBot("Pub Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Pub Relay", "WTB summon to Orgrimmar", 1)
	w:advance(2)
	local pubRec = LDR.customers[key("Pub Relay")]
	ok(pubRec ~= nil, "Pub Relay record exists")
	eq(pubRec.state, "invited", "Pub Relay is invited")
	ok(pubRec.offer == true, "relayed public invite has offer = true")

	w:addBot("Whisp Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	LDR.Apply("ASK", clicker.W.myKey, "Whisp Relay", "", nil, nil, nil)
	w:advance(2)
	local whispRec = LDR.customers[key("Whisp Relay")]
	ok(whispRec ~= nil, "Whisp Relay record exists")
	ok(whispRec.offer == nil, "relayed whisper invite has no offer")
	T.clean(w)
end)
