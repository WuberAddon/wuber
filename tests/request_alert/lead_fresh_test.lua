-- Tests of 2.6.3 step 17c: a lead's life (sound, re-ask refresh, 60s/180s/30s TTL, sniped dim).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function leadSoundCount(client)
	local n = 0
	local leadId = client.W and client.W.SOUND and client.W.SOUND.lead
	for _, id in ipairs(client.sounds or {}) do
		if id == leadId then n = n + 1 end
	end
	return n
end

local function openDriver(spot, name)
	local w = T.newWorld()
	local a = T.driver(w, name or T.ANITA, { spot = spot or "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	DR.opts().autoPublic = false
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function openCrew(leaderSpot, clickerSpot)
	local w = T.newWorld()
	local clickerName = "Clicker One"
	local leader = T.driver(w, T.ANITA, { spot = leaderSpot or "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = clickerName, role = "clicker", app = true } }, captain = "", wizard = true },
	} } } })
	local clicker = w:addClient(clickerName, { spot = clickerSpot or "Undercity", class = "WARRIOR", faction = "Horde", allowMissing = not T.HAVE_UI, saved = { Wuber = { chars = {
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
	return w, leader, clicker, leader.W.Drive
end

local function sayInTrade(w, faction, name, text)
	if not w:player(name) then
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
end

local function makeRow(a)
	local D = a.W.Driver
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(340, 120)
	parent:SetPoint("CENTER")
	parent:SetFrameStrata("DIALOG") -- (over the window, whose own rows stand here too)
	parent:Show()
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	return r
end

test("drive.lead_fresh: sound plays on new public lead in driver window, respects guards and 3s gap", function()
	local w, a, DR, faction = openDriver()
	local s0 = leadSoundCount(a)

	-- 1) Public line -> lead -> one lead sound
	sayInTrade(w, faction, "Dan Miller", "WTB summon to Orgrimmar")
	ok(DR.customers[key("Dan Miller")] ~= nil and DR.customers[key("Dan Miller")].state == "lead", "Dan is a lead")
	eq(leadSoundCount(a), s0 + 1, "one lead sound for new public lead")

	-- 2) Two leads 1s apart -> still one sound (3s gap)
	w:advance(0.5) -- total 1.0s since first lead (0.5 in sayInTrade + 0.5)
	sayInTrade(w, faction, "Eve Stone", "WTB summon to Orgrimmar")
	ok(DR.customers[key("Eve Stone")] ~= nil, "Eve is a lead")
	eq(leadSoundCount(a), s0 + 1, "second lead 1s later suppressed by gap")

	-- 3) 4s later -> second sound plays
	w:advance(4)
	sayInTrade(w, faction, "Fay Wood", "WTB summon to Orgrimmar")
	eq(leadSoundCount(a), s0 + 2, "lead 4s later plays second sound")

	-- 4) W.db.leadSound == false -> no sound
	w:advance(4)
	a.W.db.leadSound = false
	sayInTrade(w, faction, "Gil Moss", "WTB summon to Orgrimmar")
	eq(leadSoundCount(a), s0 + 2, "no sound when leadSound is false")
	a.W.db.leadSound = true

	-- 5) Driver sounds "fares" and "off" -> no sound
	w:advance(4)
	a.W.db.driverSounds = "fares"
	sayInTrade(w, faction, "Hal Reed", "WTB summon to Orgrimmar")
	eq(leadSoundCount(a), s0 + 2, "no sound when driverSounds is fares")
	w:advance(4)
	a.W.db.driverSounds = "off"
	sayInTrade(w, faction, "Ivy Lake", "WTB summon to Orgrimmar")
	eq(leadSoundCount(a), s0 + 2, "no sound when driverSounds is off")
	a.W.db.driverSounds = "all"

	-- 6) (3.0.0) Whisper lead that asks -> the same sound (request_alert/whisper_sound_test.lua)
	w:advance(4)
	w:addBot("Jay Whisper", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:chatFrom("Jay Whisper", "how much for summon?", "WHISPER", T.ANITA, faction)
	w:advance(0.5)
	ok(DR.customers[key("Jay Whisper")] ~= nil and DR.customers[key("Jay Whisper")].state == "lead", "whisper lead created")
	eq(leadSoundCount(a), s0 + 3, "one lead sound for a whisper that asks")

	-- 7) Queued by other code than the whisper itself -> no lead sound
	w:advance(4)
	DR.Request("Kay Queued", "whisper", "summon Orgrimmar")
	w:advance(0.5)
	eq(leadSoundCount(a), s0 + 3, "no lead sound for queued rider")

	T.clean(w)

	-- 8) Clicker window never plays lead sound
	local w2, leader, clicker = openCrew("Orgrimmar", "Undercity")
	local cs0 = leadSoundCount(clicker)
	local ls0 = leadSoundCount(leader)
	w2:addBot("Clicker Asker", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clicker:fire("CHAT_MSG_CHANNEL", "WTB summon to Orgrimmar", "Clicker Asker", "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, "Player-1-0091")
	w2:advance(2)
	eq(leadSoundCount(clicker), cs0, "clicker window plays no lead sound")
	eq(leadSoundCount(leader), ls0 + 1, "driver leader plays lead sound for relayed lead")
	T.clean(w2)
end)

test("drive.lead_fresh: re-ask at 45s refreshes age, words, sound without second whisper; 10s ignored; whisper rings too; relay refreshes", function()
	local w, a, DR, faction = openDriver()
	local D = a.W.Driver
	local s0 = leadSoundCount(a)

	sayInTrade(w, faction, "Dan Miller", "WTB summon to Orgrimmar")
	local c = DR.customers[key("Dan Miller")]
	ok(c ~= nil and c.state == "lead", "initial lead created")
	local t0 = c.at
	eq(leadSoundCount(a), s0 + 1, "initial lead sound")
	eq(#w:whispersTo("Dan Miller", "reply"), 1, "one whisper sent initially")

	-- Re-ask at 10s: inside 20s window -> age unchanged, no second sound
	w:advance(10)
	sayInTrade(w, faction, "Dan Miller", "WTB summon to Orgrimmar pls")
	eq(c.at, t0, "at 10s: c.at unchanged")
	eq(leadSoundCount(a), s0 + 1, "at 10s: no second sound")
	eq(#w:whispersTo("Dan Miller", "reply"), 1, "at 10s: still one whisper")

	-- Re-ask at 45s from initial (35s more): age resets to 0, words updated, sound plays, NO second whisper
	w:advance(35)
	sayInTrade(w, faction, "Dan Miller", "need summon Orgrimmar fast")
	local now = a.env.GetTime()
	ok(now - c.at <= 1, "at 45s: age reset to ~0")
	local what, ageStr = D.Describe(c, c.at)
	eq(ageStr, "0:00", "row age is 0:00")
	ok(what:find("need summon Orgrimmar fast", 1, true) ~= nil, "row shows new chat line")
	eq(leadSoundCount(a), s0 + 2, "at 45s: one more lead sound")
	eq(#w:whispersTo("Dan Miller", "reply"), 1, "at 45s: NO second whisper back")

	-- (3.0.0) Whisper re-ask at 45s: age resets to 0, one more sound
	w:addBot("Whisp Person", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:chatFrom("Whisp Person", "hello summon?", "WHISPER", T.ANITA, faction)
	w:advance(0.5)
	local cw = DR.customers[key("Whisp Person")]
	ok(cw ~= nil and cw.state == "lead", "whisper lead created")
	local sw0 = leadSoundCount(a)
	local tw0 = cw.at
	w:advance(45)
	w:chatFrom("Whisp Person", "still summoning?", "WHISPER", T.ANITA, faction)
	w:advance(0.5)
	ok(cw.at > tw0 and a.env.GetTime() - cw.at <= 1, "whisper re-ask at 45s resets age to ~0")
	eq(leadSoundCount(a), sw0 + 1, "whisper re-ask plays the lead sound")

	T.clean(w)

	-- Relayed re-ask from clicker window: fresh in driver window + sound (both ASK/RelayReply and 14c HRD/Heard)
	local w2, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity")
	w2:addBot("Relay Asker", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	local ls0 = leadSoundCount(leader)
	-- Path 1: 14a ASK -> DR.RelayReply
	LDR.Apply("ASK", clicker.W.myKey, "Relay Asker", "public", nil, nil, "Orgrimmar")
	w2:advance(2)
	local cr = LDR.customers[key("Relay Asker")]
	ok(cr ~= nil and cr.state == "lead", "relayed lead created")
	local tr0 = cr.at
	eq(leadSoundCount(leader), ls0 + 1, "initial relayed lead sound")

	w2:advance(45)
	LDR.Apply("ASK", clicker.W.myKey, "Relay Asker", "public", nil, nil, "Orgrimmar")
	w2:advance(2)
	ok(cr.at > tr0 and leader.env.GetTime() - cr.at <= 3, "relayed ASK re-ask at 45s refreshes lead age")
	eq(leadSoundCount(leader), ls0 + 2, "relayed ASK re-ask plays lead sound in driver window")

	-- Path 2: 14c clicker Trade -> HRD -> DR.Heard
	leader.W.VERSION = "2.6.3"
	clicker.W.VERSION = "2.6.3"
	local lKey, cKey = leader.W.myKey, clicker.W.myKey
	clicker.W.Drive.apps[lKey] = clicker.W.Drive.apps[lKey] or {}
	clicker.W.Drive.apps[lKey].version = "2.6.3"
	leader.W.Drive.apps[cKey] = leader.W.Drive.apps[cKey] or {}
	leader.W.Drive.apps[cKey].version = "2.6.3"
	leader.W.Drive.SetBookOwn(cKey, true)
	clicker.W.Drive.SetBookOwn(lKey, true)
	w2:addBot("Clicker Reask", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	w2:advance(5)
	local ls1 = leadSoundCount(leader)
	clicker:fire("CHAT_MSG_CHANNEL", "anyone doing summons to Orgrimmar soon?", "Clicker Reask", "", "Trade - City", "", "", 0, 2, "Trade", 0, 10, "Player-1-0093")
	w2:advance(2.5)
	local ch = LDR.customers[key("Clicker Reask")]
	ok(ch ~= nil and ch.state == "lead", "14c forwarded lead created")
	local th0 = ch.at
	eq(leadSoundCount(leader), ls1 + 1, "14c initial forwarded lead sound")

	w2:advance(45)
	clicker:fire("CHAT_MSG_CHANNEL", "still need summon to Orgrimmar pls", "Clicker Reask", "", "Trade - City", "", "", 0, 2, "Trade", 0, 11, "Player-1-0093")
	w2:advance(2.5)
	ok(ch.at > th0 and leader.env.GetTime() - ch.at <= 3,
		("14c forwarded re-ask at 45s refreshes lead age (th0=%s ch.at=%s now=%s msg=%s)"):format(tostring(th0), tostring(ch.at), tostring(leader.env.GetTime()), tostring(ch.msg)))
	eq(ch.msg, "still need summon to Orgrimmar pls", "14c forwarded re-ask updates lead msg")
	eq(leadSoundCount(leader), ls1 + 2, "14c forwarded re-ask plays lead sound in driver window")
	T.clean(w2)
end)

test("drive.lead_fresh: life — public 60s, whisper 180s, re-ask at 45s extends public lead to 105s", function()
	local w, a, DR, faction = openDriver()

	-- Public lead: there at 59s, gone at 61s
	sayInTrade(w, faction, "Pub Short", "WTB summon to Orgrimmar")
	local cp = DR.customers[key("Pub Short")]
	ok(cp ~= nil, "public lead exists")
	local tp0 = cp.at
	DR.QueueTick(tp0 + 59)
	ok(DR.customers[key("Pub Short")] ~= nil, "public lead still there at 59s")
	DR.QueueTick(tp0 + 61)
	eq(DR.customers[key("Pub Short")], nil, "public lead gone at 61s")

	-- Whisper lead: there at 179s, gone at 181s
	w:addBot("Whisp Long", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:chatFrom("Whisp Long", "how much?", "WHISPER", T.ANITA, faction)
	w:advance(0.5)
	local cw = DR.customers[key("Whisp Long")]
	ok(cw ~= nil and cw.source == "whisper", "whisper lead exists")
	local tw0 = cw.at
	DR.QueueTick(tw0 + 179)
	ok(DR.customers[key("Whisp Long")] ~= nil, "whisper lead still there at 179s")
	DR.QueueTick(tw0 + 181)
	eq(DR.customers[key("Whisp Long")], nil, "whisper lead gone at 181s")

	-- Public lead re-asked at 45s stays until 105s (there at 104s, gone at 106s)
	sayInTrade(w, faction, "Pub Refresh", "WTB summon to Orgrimmar")
	local cr = DR.customers[key("Pub Refresh")]
	local tr0 = cr.at
	w:advance(45)
	sayInTrade(w, faction, "Pub Refresh", "WTB summon to Orgrimmar pls")
	ok(cr.at >= tr0 + 44, "re-ask updated c.at around +45s")
	DR.QueueTick(tr0 + 104)
	ok(DR.customers[key("Pub Refresh")] ~= nil, "re-asked public lead still there at 104s")
	DR.QueueTick(tr0 + 107)
	eq(DR.customers[key("Pub Refresh")], nil, "re-asked public lead gone after 60s from re-ask")

	T.clean(w)
end)

test("drive.lead_fresh: sniped lead dimmed to alpha 0.5, no sound, right-click removes, gone at 31s, re-ask clears dim", function()
	local w, a, DR, faction = openDriver()
	local D = a.W.Driver
	local r = makeRow(a)

	-- Fresh lead: alpha 1
	sayInTrade(w, faction, "Fresh Lead", "WTB summon to Orgrimmar")
	local cf = DR.customers[key("Fresh Lead")]
	D.PaintRow(r, cf, a.env.GetTime())
	eq(r:GetAlpha(), 1, "fresh lead row alpha is 1")

	-- Sniped lead: invite then ERR_ALREADY_IN_GROUP_S
	w:advance(4)
	sayInTrade(w, faction, "Sniped One", "WTB summon to Orgrimmar")
	local cs = DR.customers[key("Sniped One")]
	DR.Invite(cs)
	w:advance(0.5)
	eq(cs.state, "invited", "Sniped One invited")
	local sBefore = leadSoundCount(a)
	local sysMsg = a.env.ERR_ALREADY_IN_GROUP_S:format("Sniped One")
	a:fire("CHAT_MSG_SYSTEM", sysMsg)
	eq(cs.state, "lead", "sniped goes back to lead")
	ok(cs.busy == true, "sniped sets c.busy")
	eq(leadSoundCount(a), sBefore, "sniped plays no lead sound")

	-- Painted dimmed at 0.5; reusing same row for fresh lead restores alpha 1
	D.PaintRow(r, cs, a.env.GetTime())
	eq(r:GetAlpha(), 0.5, "sniped lead row alpha is 0.5")
	local whatSniped = D.Describe(cs, a.env.GetTime())
	eq(whatSniped, a.W.L["already in a group"], "sniped row still says already in a group")
	D.PaintRow(r, cf, a.env.GetTime())
	eq(r:GetAlpha(), 1, "reused row painted for fresh lead restores alpha 1")

	-- Right-click through real row removes sniped lead
	D.PaintRow(r, cs, a.env.GetTime())
	r.newAt = nil -- (3.0.0: a row takes no click for half a second after another rider came into it; this one has been read)
	a:clickOn(r, "RightButton")
	eq(DR.customers[key("Sniped One")], nil, "right-click on real row removes sniped lead")

	-- Untouched sniped lead expires after 30s (there at 29s, gone at 31s)
	w:advance(4)
	sayInTrade(w, faction, "Sniped Expire", "WTB summon to Orgrimmar")
	local ce = DR.customers[key("Sniped Expire")]
	DR.Invite(ce)
	w:advance(0.5)
	a:fire("CHAT_MSG_SYSTEM", a.env.ERR_ALREADY_IN_GROUP_S:format("Sniped Expire"))
	ok(ce.busy == true, "Sniped Expire is busy")
	local te0 = ce.at
	DR.QueueTick(te0 + 29)
	ok(DR.customers[key("Sniped Expire")] ~= nil, "sniped lead still there at 29s")
	DR.QueueTick(te0 + 31)
	eq(DR.customers[key("Sniped Expire")], nil, "sniped lead gone at 31s")

	-- Re-ask after 20s clears dimming (c.busy nil, alpha 1)
	w:advance(4)
	sayInTrade(w, faction, "Sniped Reask", "WTB summon to Orgrimmar")
	local ca = DR.customers[key("Sniped Reask")]
	DR.Invite(ca)
	w:advance(0.5)
	a:fire("CHAT_MSG_SYSTEM", a.env.ERR_ALREADY_IN_GROUP_S:format("Sniped Reask"))
	ok(ca.busy == true, "Sniped Reask is busy")
	D.PaintRow(r, ca, a.env.GetTime())
	eq(r:GetAlpha(), 0.5, "Sniped Reask dimmed before re-ask")
	w:advance(25)
	sayInTrade(w, faction, "Sniped Reask", "WTB summon to Orgrimmar now")
	ok(not ca.busy, "re-ask after 20s clears c.busy")
	D.PaintRow(r, ca, a.env.GetTime())
	eq(r:GetAlpha(), 1, "re-ask after 20s restores row alpha to 1")

	T.clean(w)
end)

test("drive.lead_fresh: re-ask from someone already a rider changes nothing about their ride", function()
	local w, a, DR, faction = openDriver()
	DR.opts().autoInvite = false

	for _, state in ipairs({ "queued", "joined", "arrived" }) do
		local name = "Rider " .. state
		w:addBot(name, { spot = (state == "arrived") and "Orgrimmar" or "Ratchet", acceptsInvites = true, faction = faction })
		local c = DR.Request(name, "whisper", "summon Orgrimmar")
		ok(c ~= nil, name .. " created")
		if state ~= "queued" then
			w:group({ T.ANITA, name })
			T.settle(w)
			DR.SetState(c, state)
		end
		local origAt = c.at
		local origMsg = c.msg
		local origState = c.state
		local sBefore = leadSoundCount(a)

		w:advance(45)
		sayInTrade(w, faction, name, "WTB summon to Orgrimmar again")
		eq(DR.customers[key(name)], c, state .. ": same customer record")
		eq(c.state, origState, state .. ": state unchanged")
		eq(c.at, origAt, state .. ": c.at unchanged")
		eq(c.msg, origMsg, state .. ": c.msg unchanged")
		eq(leadSoundCount(a), sBefore, state .. ": no lead sound")
	end

	T.clean(w)
end)
