-- Tests of 2.6.4 step 09d: hold relayed lead pings 2 s, never un-dim a sniped lead.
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

local function setupHeard(leader, clicker)
	leader.W.VERSION = "2.6.3"
	clicker.W.VERSION = "2.6.3"
	local lKey, cKey = leader.W.myKey, clicker.W.myKey
	clicker.W.Drive.apps[lKey] = clicker.W.Drive.apps[lKey] or {}
	clicker.W.Drive.apps[lKey].version = "2.6.3"
	leader.W.Drive.apps[cKey] = leader.W.Drive.apps[cKey] or {}
	leader.W.Drive.apps[cKey].version = "2.6.3"
	leader.W.Drive.SetBookOwn(cKey, true)
	clicker.W.Drive.SetBookOwn(lKey, true)
end

local function sayInTrade(w, faction, name, text)
	if not w:player(name) then
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
end

test("drive.lead_ping_race: relayed lead marked busy within 2s plays no lead sound", function()
	local w, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity")
	setupHeard(leader, clicker)
	w:addBot("Sniped Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	local ls0 = leadSoundCount(leader)

	clicker:fire("CHAT_MSG_CHANNEL", "WTB summon to Orgrimmar", "Sniped Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, "Player-1-0001")
	w:advance(0.5)
	local c = LDR.customers[key("Sniped Relay")]
	ok(c ~= nil and c.state == "lead", "relayed lead created")
	eq(leadSoundCount(leader), ls0, "no immediate lead sound on relayed lead")

	c.busy = true
	w:advance(2.5)
	eq(leadSoundCount(leader), ls0, "no lead sound after hold when marked busy within 2s")
	T.clean(w)
end)

test("drive.lead_ping_race: clean relayed lead plays exactly one lead sound after 2s hold, not before", function()
	local w, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity")
	setupHeard(leader, clicker)
	w:addBot("Clean Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	local ls0 = leadSoundCount(leader)

	clicker:fire("CHAT_MSG_CHANNEL", "WTB summon to Orgrimmar", "Clean Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 2, "Player-1-0002")
	w:advance(1.5)
	local c = LDR.customers[key("Clean Relay")]
	ok(c ~= nil and c.state == "lead", "clean relayed lead created")
	eq(leadSoundCount(leader), ls0, "no lead sound before 2s hold expires")

	w:advance(1.0)
	eq(leadSoundCount(leader), ls0 + 1, "exactly one lead sound after 2s hold")
	T.clean(w)
end)

test("drive.lead_ping_race: relayed lead removed within 2s plays no sound and throws no error", function()
	local w, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity")
	setupHeard(leader, clicker)
	w:addBot("Gone Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	local ls0 = leadSoundCount(leader)

	clicker:fire("CHAT_MSG_CHANNEL", "WTB summon to Orgrimmar", "Gone Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 3, "Player-1-0003")
	w:advance(0.5)
	local c = LDR.customers[key("Gone Relay")]
	ok(c ~= nil and c.state == "lead", "relayed lead created before removal")
	eq(leadSoundCount(leader), ls0, "no immediate lead sound")

	LDR.Remove(c, "removed")
	eq(LDR.customers[key("Gone Relay")], nil, "relayed lead removed")
	w:advance(2.5)
	eq(leadSoundCount(leader), ls0, "no lead sound after removal within 2s")
	T.clean(w)
end)

test("drive.lead_ping_race: busy lead receiving relayed copy after 20s stays busy and plays no sound", function()
	local w, leader, clicker, LDR = openCrew("Orgrimmar", "Undercity")
	setupHeard(leader, clicker)
	w:addBot("Busy Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })

	clicker:fire("CHAT_MSG_CHANNEL", "WTB summon to Orgrimmar", "Busy Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 4, "Player-1-0004")
	w:advance(2.5)
	local c = LDR.customers[key("Busy Relay")]
	ok(c ~= nil and c.state == "lead", "initial relayed lead exists")

	c.busy = true
	c.busyTold = true
	local ls0 = leadSoundCount(leader)

	w:advance(25)
	clicker:fire("CHAT_MSG_CHANNEL", "still WTB summon to Orgrimmar", "Busy Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 5, "Player-1-0004")
	w:advance(2.5)
	ok(c.busy == true, "c.busy stays set after relayed copy")
	ok(c.busyTold == true, "c.busyTold stays set after relayed copy")
	eq(leadSoundCount(leader), ls0, "no lead sound when busy lead gets relayed copy")
	T.clean(w)
end)

test("drive.lead_ping_race: public lead heard by driver rings at once", function()
	local w, a, DR, faction = openDriver()
	local s0 = leadSoundCount(a)

	sayInTrade(w, faction, "Direct Public", "WTB summon to Orgrimmar")
	local c = DR.customers[key("Direct Public")]
	ok(c ~= nil and c.state == "lead", "public lead created")
	eq(leadSoundCount(a), s0 + 1, "public lead rings at once")
	T.clean(w)
end)

test("drive.lead_ping_race: public re-ask on busy lead after 20s clears busy and rings", function()
	local w, a, DR, faction = openDriver()
	sayInTrade(w, faction, "Sniped Public", "WTB summon to Orgrimmar")
	local c = DR.customers[key("Sniped Public")]
	ok(c ~= nil and c.state == "lead", "public lead created")

	c.busy = true
	c.busyTold = true
	local s0 = leadSoundCount(a)

	w:advance(25)
	sayInTrade(w, faction, "Sniped Public", "WTB summon to Orgrimmar pls")
	ok(not c.busy, "public re-ask clears c.busy")
	ok(not c.busyTold, "public re-ask clears c.busyTold")
	eq(leadSoundCount(a), s0 + 1, "public re-ask on busy lead rings at once")
	T.clean(w)
end)
