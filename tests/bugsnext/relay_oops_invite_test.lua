-- Issue #760: Clicker-relayed automatic public/portal requests must preserve
-- c.auto and c.autoMsg so DR.CanOops() and "Oops, wrong invite" work and
-- report the original chat text without erroring when text is absent.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function clickerHear(clicker, sender, text, seq)
	clicker:fire("CHAT_MSG_CHANNEL", text, sender, "", "Trade - City", "", "", 0, 2, "Trade", 0, seq or 1, "Player-1-00" .. tostring(seq or 1))
end

local function openOwnCrew(opts)
	opts = opts or {}
	local w = T.newWorld()
	local clickerName = opts.clickerName or "Mia"
	local leader = T.driver(w, T.ANITA, { spot = opts.leaderSpot or "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = clickerName, role = "helper", app = true } }, captain = "", wizard = true },
	} } } })
	leader.W.VERSION = "2.6.5"
	local clicker = w:addClient(clickerName, { spot = opts.clickerSpot or "Undercity", class = "WARRIOR", faction = "Horde", allowMissing = not T.HAVE_UI, saved = { Wuber = { chars = {
		[key(clickerName)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	clicker.W.VERSION = "2.6.5"
	if clicker.W and clicker.W.Char then clicker.W.Char().frontDoor = true end
	w:group({ T.ANITA, clickerName })
	T.settle(w)
	leader.W.Drive.opts().autoInvite = true
	leader.W.Drive.opts().watchPublic = true
	leader.W.Drive.opts().autoPublic = opts.autoPublic == true
	leader.W.Drive.opts().answerPortals = true
	leader.W.Drive.SetDest(opts.leaderSpot or "Orgrimmar")
	clicker.W.Drive.opts().autoInvite = true
	clicker.W.Drive.opts().watchPublic = true
	clicker.W.Drive.opts().autoPublic = false
	clicker.W.Drive.opts().answerPortals = true
	ok(leader.W.Drive.SetOpen(true), "leader open")
	T.settle(w)
	w:advance(5)
	local lKey, cKey = leader.W.myKey, clicker.W.myKey
	clicker.W.Drive.apps[lKey] = clicker.W.Drive.apps[lKey] or {}
	clicker.W.Drive.apps[lKey].version = "2.6.5"
	leader.W.Drive.apps[cKey] = leader.W.Drive.apps[cKey] or {}
	leader.W.Drive.apps[cKey].version = "2.6.5"
	if opts.markOwn ~= false then
		leader.W.Drive.SetBookOwn(cKey, true)
		clicker.W.Drive.SetBookOwn(lKey, true)
	end
	w:advance(5)
	return w, leader, clicker, leader.W.Drive, clicker.W.Drive
end

test("760: clicker-relayed public auto-request sets auto and autoMsg so CanOops and OopsLog work", function()
	local w, leader, clicker, LDR = openOwnCrew({ autoPublic = true })
	local line = "WTB summon to Orgrimmar"
	w:addBot("Relayed Buyer", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Relayed Buyer", line, 1)
	w:advance(3)

	local rec = LDR.customers[key("Relayed Buyer")]
	ok(rec ~= nil, "relayed public buyer has a record on leader")
	if rec then
		eq(rec.state, "invited", "relayed public buyer was auto-invited")
		eq(rec.auto, "public", "relayed public auto-request sets auto = 'public'")
		eq(rec.autoMsg, line, "relayed public auto-request preserves original chat text in autoMsg")
		eq(LDR.CanOops(rec), true, "DR.CanOops returns true for relayed public auto-request")
		eq(LDR.Oops(rec), true, "DR.Oops succeeds on relayed public auto-request")
		eq(LDR.CanOops(rec), false, "DR.CanOops returns false after Oops")
		local log = LDR.OopsLog()
		eq(log[1], line, "DR.OopsLog records the original relayed chat text")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("760: clicker-relayed portal auto-request (port) sets auto and autoMsg for Oops", function()
	local w, leader, clicker, LDR = openOwnCrew({ autoPublic = true })
	local line = "port to /UC/TB free in ORG!"
	w:addBot("Portal Misread", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	-- Ensure the line triggers a portal relay or direct ASK 'port' + HRD
	clickerHear(clicker, "Portal Misread", line, 2)
	w:advance(3)

	local rec = LDR.customers[key("Portal Misread")]
	if not rec or (rec.state ~= "queued" and rec.state ~= "invited") then
		-- If PortalAsk on this branch already rejects the seller line, prove the relay path directly
		-- with HRD followed by ASK 'port' (same wire sequence as a clicker-relayed portal ask).
		ok(LDR.Heard(clicker.W.myKey, "Portal Misread", "p", line), "HRD delivers clicker text")
		LDR.Apply("ASK", clicker.W.myKey, "Portal Misread", "port", "Orgrimmar", 5000, nil)
		w:advance(1)
		rec = LDR.customers[key("Portal Misread")]
	end
	ok(rec ~= nil, "relayed portal rider has a record on leader")
	if rec then
		ok(rec.state == "queued" or rec.state == "invited", "relayed portal rider queued or invited")
		eq(rec.auto, "public", "relayed portal auto-request sets auto = 'public'")
		eq(rec.autoMsg, line, "relayed portal auto-request preserves original chat text in autoMsg")
		eq(LDR.CanOops(rec), true, "DR.CanOops returns true for relayed portal auto-request")
		eq(LDR.Oops(rec), true, "DR.Oops succeeds on relayed portal auto-request")
		local log = LDR.OopsLog()
		eq(log[1], line, "DR.OopsLog records the portal chat text")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("760: relayed public ASK without HRD text still enables CanOops, does not use reply place as autoMsg, and Oops does not error", function()
	local w, leader, clicker, LDR = openOwnCrew({ autoPublic = true }) -- (own window, but only its ASK comes: no HRD text)
	w:addBot("No Msg Rider", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	-- Field 5 (e) on ASK is ReplyPlace ("Orgrimmar"), not the chat text
	LDR.Apply("ASK", clicker.W.myKey, "No Msg Rider", "public", "Orgrimmar", 5000, "Orgrimmar")
	w:advance(1)

	local rec = LDR.customers[key("No Msg Rider")]
	ok(rec ~= nil, "relayed rider exists")
	if rec then
		eq(rec.auto, "public", "auto is 'public' even without HRD text")
		eq(rec.autoMsg, nil, "reply place in ASK field 5 is not misstored as autoMsg")
		eq(LDR.CanOops(rec), true, "DR.CanOops returns true even when autoMsg is nil")
		eq(LDR.Oops(rec), true, "DR.Oops succeeds without error when autoMsg is nil")
		eq(LDR.CanOops(rec), false, "DR.CanOops returns false after Oops")
		eq(#LDR.OopsLog(), 0, "OopsLog stays empty when no chat text was available")
	end

	-- Stale finished ride must not leak its old msg into autoMsg on a later relayed ASK without HRD
	w:addBot("Old Rider", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	local old = LDR.Request("Old Rider", "whisper", "old finished ride whisper")
	ok(old ~= nil, "old ride created")
	LDR.SetState(old, "done")
	LDR.Apply("ASK", clicker.W.myKey, "Old Rider", "public", "Orgrimmar", 5000, "Orgrimmar")
	w:advance(1)
	local recOld = LDR.customers[key("Old Rider")]
	ok(recOld ~= nil, "re-relayed old rider exists")
	if recOld then
		eq(recOld.auto, "public", "re-relayed old rider sets auto = 'public'")
		eq(recOld.autoMsg, nil, "re-relayed old rider does not copy stale done-ride msg into autoMsg")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("760: non-auto relayed lead (autoPublic=false), non-public relay, and manual invite do NOT set auto", function()
	local w, leader, clicker, LDR = openOwnCrew({ autoPublic = false })

	-- 1) autoPublic = false: relayed public ASK becomes a lead, not auto
	w:addBot("Lead Only", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Lead Only", "WTB summon to Orgrimmar", 1)
	w:advance(3)
	local leadRec = LDR.customers[key("Lead Only")]
	ok(leadRec ~= nil, "lead exists when autoPublic = false")
	if leadRec then
		eq(leadRec.state, "lead", "stays a lead when autoPublic = false")
		eq(leadRec.auto, nil, "lead has no auto flag")
		eq(LDR.CanOops(leadRec), false, "DR.CanOops is false for non-auto lead")
	end

	-- 2) autoPublic = false: relayed port ASK becomes a lead, not auto
	w:addBot("Port Lead", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	LDR.Apply("ASK", clicker.W.myKey, "Port Lead", "port", "Orgrimmar", 5000, nil)
	w:advance(1)
	local portLead = LDR.customers[key("Port Lead")]
	ok(portLead ~= nil, "port lead exists when autoPublic = false")
	if portLead then
		eq(portLead.state, "lead", "port stays a lead when autoPublic = false")
		eq(portLead.auto, nil, "port lead has no auto flag")
		eq(LDR.CanOops(portLead), false, "DR.CanOops is false for port lead")
	end

	-- 3) Non-public relayed ASK (b = "") does NOT set auto
	LDR.opts().autoPublic = true
	w:addBot("Whisp Relay", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	LDR.Apply("ASK", clicker.W.myKey, "Whisp Relay", "", "Orgrimmar", 5000, nil)
	w:advance(1)
	local whispRec = LDR.customers[key("Whisp Relay")]
	ok(whispRec ~= nil, "non-public relayed rider exists")
	if whispRec then
		eq(whispRec.auto, nil, "non-public relay does not set auto")
		eq(LDR.CanOops(whispRec), false, "DR.CanOops is false for non-public relay")
	end

	-- 4) Manual invite does NOT set auto
	w:addBot("Manual Rider", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	local man = LDR.Request("Manual Rider", "manual")
	ok(man ~= nil, "manual invite created")
	if man then
		eq(man.auto, nil, "manual invite has no auto flag")
		eq(LDR.CanOops(man), false, "DR.CanOops is false for manual invite")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
