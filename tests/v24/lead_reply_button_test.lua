-- Tests of 2.6.3 step 14b: Reply button on a chat lead (one click, one whisper back, inside the limits).
-- Loaded automatically by tests/run.lua (tests/v24/ is auto-discovered).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openDriver(spot, name)
	local w = T.newWorld()
	local a = T.driver(w, name or T.ANITA, { spot = spot or "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	DR.opts().autoReply = true
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function makeRow(a, yOff)
	local D = a.W.Driver
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(340, 120)
	parent:SetPoint("CENTER", -500, yOff or 0) -- (beside the small console, which stands in the middle and would take the click)
	parent:Show()
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	r:Show()
	return r
end

local function paintLead(a, r, c)
	a.W.Driver.PaintRow(r, c, a.W.Now())
	r.newAt = nil -- (3.0.0: a row takes no click for half a second after another rider came into it; this one has been read)
	return r.replyBtn
end

local function tipOf(a, btn)
	if not btn then return "", "" end
	local onEnter = btn:GetScript("OnEnter")
	if onEnter then onEnter(btn) end
	local lines = a.env.GameTooltip:IsShown() and T.S[a.env.GameTooltip].tipLines or {}
	local title = lines[1] or ""
	local body = lines[2] or ""
	local onLeave = btn:GetScript("OnLeave")
	if onLeave then onLeave(btn) end
	return title, body
end

local function sayInTrade(w, faction, name, text, wait)
	if wait then w:advance(wait) end
	if not w:player(name) then
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
end

test("14b reply button: mid-ride click sends one whisper, marks hand, shows whispered chip, turns grey", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	-- Put a rider in the group so DR.Busy() is true (mid-ride)
	local rider = T.rider(w, T.BOB, { spot = "Ratchet", faction = fac })
	w:group({ T.ANITA, T.BOB })
	T.settle(w, 1)
	local rc = DR.Request(T.BOB, "wuber", "summon org")
	ok(rc ~= nil, "rider in queue")
	ok(DR.Busy(), "driver is mid-ride")

	sayInTrade(w, fac, "Dan Miller", "wtb summon to Orgrimmar")
	eq(#w:whispersTo("Dan Miller"), 0, "no automatic whisper mid-ride")
	local c = DR.Find("Dan Miller")
	ok(c and c.state == "lead", "lead exists")

	local r = makeRow(a)
	local btn = paintLead(a, r, c)
	ok(btn and btn:IsShown(), "Reply pill shown mid-ride")
	eq(not btn.inactive, true, "Reply pill is live mid-ride")
	local title, body = tipOf(a, btn)
	eq(title, "Reply", "tooltip title is Reply")
	ok(body:find("Whispers them Wuber's reply, once.", 1, true), "live tooltip has approved sentence: " .. body)
	ok(body:find(DR.ReplyText("Orgrimmar", DR.EffectivePrice()), 1, true), "live tooltip includes exact whisper line")

	a:clickOn(btn)
	local ws = w:whispersTo("Dan Miller")
	eq(#ws, 1, "one whisper sent on Reply click")
	eq(ws[1].text, DR.ReplyText("Orgrimmar", DR.EffectivePrice()), "whisper matches DR.ReplyText")
	local st, code = DR.ReplyStatus(c)
	eq(st, "sent", "ReplyStatus is sent")
	eq(code, "S1", "code is S1")
	eq(DR.ReplyTip(c), nil, "no extra row tooltip sentence after manual reply (whispered chip shows it)")

	paintLead(a, r, c)
	ok(r.reply and r.reply:IsShown(), "whispered chip is shown")
	ok(btn:IsShown(), "Reply pill still shown")
	eq(not btn.inactive, false, "Reply pill turned grey after sending")
	local _, gbody = tipOf(a, btn)
	eq(gbody, "Already whispered them this hour", "grey tooltip reuses 14a S2 sentence")
	ok(rider ~= nil, "rider present")
	T.clean(w)
end)

test("14b reply button: three clock cases (hour grey, re-ask at 9s grey no tip, re-ask at 10s sends)", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	DR.opts().autoReply = false
	sayInTrade(w, fac, "Dan Miller", "wtb summon to Orgrimmar")
	local c = DR.Find("Dan Miller")
	local r = makeRow(a)
	local btn = paintLead(a, r, c)
	eq(not btn.inactive, true, "live before first whisper")
	a:clickOn(btn)
	eq(#w:whispersTo("Dan Miller"), 1, "first manual whisper sent")

	-- (a) no new request: grey for the whole hour; clicking sends nothing
	w:advance(60)
	paintLead(a, r, c)
	eq(not btn.inactive, false, "grey at 1 minute with no re-ask")
	local _, body1 = tipOf(a, btn)
	eq(body1, "Already whispered them this hour", "grey tip at 1 minute")
	a:clickOn(btn)
	eq(#w:whispersTo("Dan Miller"), 1, "click on grey button sends nothing")

	-- Fresh person for 9s / 10s check
	w:advance(10)
	sayInTrade(w, fac, "Eva Stone", "wtb summon to Orgrimmar")
	local c2 = DR.Find("Eva Stone")
	local btn2 = paintLead(a, r, c2)
	eq(not btn2.inactive, true, "live for Eva")
	a:clickOn(btn2)
	eq(#w:whispersTo("Eva Stone"), 1, "first whisper to Eva")

	-- (b) Eva asks again 3s later; at 9s after our last whisper -> grey, no sentence, sends nothing
	w:advance(3)
	sayInTrade(w, fac, "Eva Stone", "still need summon to Orgrimmar")
	w:advance(5.5) -- total 9s (3 + 0.5 + 5.5)
	paintLead(a, r, c2)
	eq(not btn2.inactive, false, "grey at 9 seconds after last whisper")
	local _, body9 = tipOf(a, btn2)
	eq(body9, "", "10s cooldown has no tooltip sentence")
	a:clickOn(btn2)
	eq(#w:whispersTo("Eva Stone"), 1, "click at 9s sends nothing")

	-- (c) at 10 seconds -> live, click sends one whisper, then hour starts again
	w:advance(1) -- total 10s
	paintLead(a, r, c2)
	eq(not btn2.inactive, true, "live at 10 seconds after re-ask")
	a:clickOn(btn2)
	eq(#w:whispersTo("Eva Stone"), 2, "second whisper sent at 10s")
	paintLead(a, r, c2)
	eq(not btn2.inactive, false, "grey again right after second whisper")
	a:clickOn(btn2)
	eq(#w:whispersTo("Eva Stone"), 2, "hour restarted: no third whisper without new ask")
	T.clean(w)
end)

test("14b reply button: automatic whisper stays once per hour even after re-ask, and non-click second whisper is a violation", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	sayInTrade(w, fac, "Dan Miller", "wtb summon to Orgrimmar")
	eq(#w:whispersTo("Dan Miller"), 1, "first auto-reply sent")
	w:advance(20)
	sayInTrade(w, fac, "Dan Miller", "wtb summon to Orgrimmar")
	eq(#w:whispersTo("Dan Miller"), 1, "automatic path still refuses after re-ask")
	-- Direct call without a click (w.hardware == nil) violates H.replyRule
	local c = DR.Find("Dan Miller")
	local okDirect = DR.ManualReply(c)
	eq(okDirect, false, "direct ManualReply without click is blocked by fake game")
	eq(#w:whispersTo("Dan Miller"), 1, "nothing sent without click")
	ok(#w.violations >= 1, "fake game recorded a violation for non-click second whisper")
	w.violations = {}
	T.clean(w)
end)

test("14b reply button: skips the four auto-reply settings, strict reader, and ReplyTurn", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	local r = makeRow(a)

	-- 1. autoReply off
	DR.opts().autoReply = false
	sayInTrade(w, fac, "Skip One", "wtb summon to Orgrimmar", 9)
	eq(#w:whispersTo("Skip One"), 0, "auto off: no auto whisper")
	local btn = paintLead(a, r, DR.Find("Skip One"))
	eq(not btn.inactive, true, "auto off: Reply live")
	a:clickOn(btn)
	eq(#w:whispersTo("Skip One"), 1, "auto off: Reply sends")
	DR.opts().autoReply = true

	-- 2. autoInvite off
	DR.opts().autoInvite = false
	sayInTrade(w, fac, "Skip Two", "wtb summon to Orgrimmar", 9)
	eq(#w:whispersTo("Skip Two"), 0, "autoInvite off: no auto whisper")
	btn = paintLead(a, r, DR.Find("Skip Two"))
	eq(not btn.inactive, true, "autoInvite off: Reply live")
	a:clickOn(btn)
	eq(#w:whispersTo("Skip Two"), 1, "autoInvite off: Reply sends")
	DR.opts().autoInvite = true

	-- 3. watchPublic off (lead already on list)
	sayInTrade(w, fac, "Skip Three", "any lock around?", 9)
	DR.opts().watchPublic = false
	local c3 = DR.Find("Skip Three") or DR.Lead("Skip Three", "any lock around?", "public")
	eq(#w:whispersTo("Skip Three"), 0, "watchPublic off: no auto whisper")
	btn = paintLead(a, r, c3)
	eq(not btn.inactive, true, "watchPublic off: Reply live")
	a:clickOn(btn)
	eq(#w:whispersTo("Skip Three"), 1, "watchPublic off: Reply sends")
	DR.opts().watchPublic = true

	-- 4. ChatMode = box (chat box) and off
	DR.opts().whisperMode = "box"
	sayInTrade(w, fac, "Skip Four", "wtb summon to Orgrimmar", 9)
	eq(#w:whispersTo("Skip Four"), 0, "whisperMode=box: no auto whisper")
	btn = paintLead(a, r, DR.Find("Skip Four"))
	eq(not btn.inactive, true, "whisperMode=box: Reply live")
	a:clickOn(btn)
	eq(#w:whispersTo("Skip Four"), 1, "whisperMode=box: Reply sends")

	DR.opts().whisperMode = "off"
	sayInTrade(w, fac, "Skip Five", "wtb summon to Orgrimmar", 9)
	eq(#w:whispersTo("Skip Five"), 0, "whisperMode=off: no auto whisper")
	btn = paintLead(a, r, DR.Find("Skip Five"))
	eq(not btn.inactive, true, "whisperMode=off: Reply live")
	a:clickOn(btn)
	eq(#w:whispersTo("Skip Five"), 1, "whisperMode=off: Reply sends")
	DR.opts().whisperMode = "macro"

	-- 5. Strict reader refuses (no place named, single-station driver)
	sayInTrade(w, fac, "Skip Six", "need a summon please", 9)
	local c6 = DR.Find("Skip Six") or DR.Lead("Skip Six", "need a summon please", "public")
	eq(#w:whispersTo("Skip Six"), 0, "strict reader refuses: no auto whisper")
	btn = paintLead(a, r, c6)
	eq(not btn.inactive, true, "single-station driver: Reply live without named place")
	a:clickOn(btn)
	eq(#w:whispersTo("Skip Six"), 1, "strict reader skipped: Reply sends")

	-- 6. Another driver's turn
	a.W.drivers = a.W.drivers or {}
	local targetName
	for i = 1, 50 do
		local cand = "Turn" .. i .. " Miller"
		a.W.drivers[key("Other Lock")] = { state = "open", dest = "Orgrimmar", ver = "2.6.3", seen = a.W.Now() + 60 }
		local myTurn = DR.ReplyTurn(key(cand), "Orgrimmar")
		if not myTurn then
			targetName = cand
			break
		end
	end
	ok(targetName ~= nil, "found name where another driver holds the turn")
	w:advance(9)
	a.W.drivers[key("Other Lock")] = { state = "open", dest = "Orgrimmar", ver = "2.6.3", seen = a.W.Now() + 60 }
	sayInTrade(w, fac, targetName, "wtb summon to Orgrimmar")
	eq(#w:whispersTo(targetName), 0, "other driver's turn: no auto whisper")
	btn = paintLead(a, r, DR.Find(targetName))
	eq(not btn.inactive, true, "other driver's turn: Reply live")
	a:clickOn(btn)
	eq(#w:whispersTo(targetName), 1, "other driver's turn skipped: Reply sends")

	T.clean(w)
end)

test("14b reply button: kept limits grey with right tooltip or hide per override", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	DR.opts().autoReply = false
	sayInTrade(w, fac, "Dan Miller", "wtb summon to Orgrimmar")
	local c = DR.Find("Dan Miller")
	local r = makeRow(a)

	local BUSY_TIP = "You were busy: mid-ride, paused or in combat"
	local LIMIT_TIP = "Hourly limit reached"

	local function expectGrey(label, expectedTip)
		local btn = paintLead(a, r, c)
		ok(btn and btn:IsShown(), label .. ": button shown")
		eq(not btn.inactive, false, label .. ": button grey")
		local _, body = tipOf(a, btn)
		eq(body, expectedTip, label .. ": tooltip")
		local before = #w:whispersTo("Dan Miller")
		a:clickOn(btn)
		eq(#w:whispersTo("Dan Miller"), before, label .. ": click sends nothing")
	end

	local function expectHidden(label)
		local btn = paintLead(a, r, c)
		ok(not btn or not btn:IsShown(), label .. ": button hidden")
	end

	-- in combat
	w:enterCombat(a)
	expectGrey("in combat", BUSY_TIP)
	w:leaveCombat(a)

	-- (2.9.15) in a raid group in the open: live, as in a party
	w:addBot(T.BOB, { spot = "Orgrimmar", faction = fac })
	w:group({ T.ANITA, T.BOB })
	a.player.group.raid = true
	eq(not paintLead(a, r, c).inactive, true, "in a raid group: button live")
	a.player.group.raid = false
	a.player.group = nil
	w:player(T.BOB).group = nil
	T.settle(w, 1)

	-- in an instance
	a.player.instance = true
	expectGrey("in an instance", BUSY_TIP)
	a.player.instance = nil

	-- closed (not open)
	DR.SetOpen(false)
	expectGrey("closed", BUSY_TIP)
	DR.SetOpen(true)

	-- paused
	DR.SetPaused(true)
	expectGrey("paused", BUSY_TIP)
	DR.SetPaused(false)

	-- auto-paused (away)
	local origAuto = DR.AutoPauseReason
	DR.AutoPauseReason = function() return "away" end
	expectGrey("auto-paused", BUSY_TIP)
	DR.AutoPauseReason = origAuto

	-- last ride
	local origLast = DR.LastRide
	DR.LastRide = function() return true end
	expectGrey("last ride", BUSY_TIP)
	DR.LastRide = origLast

	-- between places (travelling)
	local origTrav = DR.Travelling
	DR.Travelling = function() return true end
	expectGrey("travelling", BUSY_TIP)
	DR.Travelling = origTrav

	-- group full
	local origFree = DR.FreeSeats
	DR.FreeSeats = function() return 0 end
	expectGrey("group full", BUSY_TIP)
	DR.FreeSeats = origFree

	-- invites on hold
	DR.inviteHold = a.W.Now() + 60
	expectGrey("invites on hold", BUSY_TIP)
	DR.inviteHold = nil

	-- clickers offline
	local origParked = DR.CrewParked
	DR.CrewParked = function() return true end
	expectGrey("clickers offline", BUSY_TIP)
	DR.CrewParked = origParked

	-- game refuses addon chat
	local origBlocked = a.W.IsBlocked
	a.W.IsBlocked = function(kind) return kind == "chat" end
	expectGrey("addon chat blocked", "")
	a.W.IsBlocked = origBlocked

	-- HIDDEN cases per 8 Dec 23:55 override:
	-- in your group
	w:group({ T.ANITA, "Dan Miller" })
	expectHidden("in group")
	a.player.group = nil
	w:player("Dan Miller").group = nil

	-- blocked
	DR.db.blocklist = DR.db.blocklist or {}
	DR.db.blocklist[key("Dan Miller")] = true
	expectHidden("blocked")
	DR.db.blocklist[key("Dan Miller")] = nil

	-- never a rider
	local origNever = DR.NeverRider
	DR.NeverRider = function(k) return k == key("Dan Miller") end
	expectHidden("never a rider")
	DR.NeverRider = origNever

	-- held (ServeHold)
	local origHold = DR.ServeHold
	DR.ServeHold = function(k) return k == key("Dan Miller") end
	expectHidden("held")
	DR.ServeHold = origHold

	-- another Wuber driver
	a.W.drivers = a.W.drivers or {}
	a.W.drivers[key("Dan Miller")] = { state = "open", dest = "Orgrimmar" }
	expectHidden("another driver")
	a.W.drivers[key("Dan Miller")] = nil

	-- already a rider
	c.state = "queued"
	expectHidden("already a rider")
	c.state = "lead"

	-- 8-second gap after any whisper back
	sayInTrade(w, fac, "Other Guy", "wtb summon to Orgrimmar")
	local cOther = DR.Find("Other Guy")
	local bOther = paintLead(a, r, cOther)
	a:clickOn(bOther)
	eq(#w:whispersTo("Other Guy"), 1, "whispered Other Guy")
	expectGrey("8-second gap", LIMIT_TIP)
	w:advance(9)
	local btnOk = paintLead(a, r, c)
	eq(not btnOk.inactive, true, "live again after 8-second gap")

	T.clean(w)
end)

test("14b reply button: 30/hr shared cap and 10/hr portal cap", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	local r = makeRow(a)
	-- 29 automatic whispers
	for i = 1, 29 do
		sayInTrade(w, fac, "Auto" .. i .. " User", "wtb summon to Orgrimmar", 9)
	end
	-- 30th via manual Reply (with autoReply off)
	DR.opts().autoReply = false
	sayInTrade(w, fac, "Manual Thirty", "wtb summon to Orgrimmar", 9)
	local btn30 = paintLead(a, r, DR.Find("Manual Thirty"))
	eq(not btn30.inactive, true, "30th whisper allowed via Reply")
	a:clickOn(btn30)
	eq(#w:whispersTo("Manual Thirty"), 1, "30th whisper sent")

	-- 31st refused both manually and automatically
	sayInTrade(w, fac, "Over Cap", "wtb summon to Orgrimmar", 9)
	local btn31 = paintLead(a, r, DR.Find("Over Cap"))
	eq(not btn31.inactive, false, "31st manual Reply is grey")
	local _, body = tipOf(a, btn31)
	eq(body, "Hourly limit reached", "31st grey tooltip is Hourly limit reached")
	a:clickOn(btn31)
	eq(#w:whispersTo("Over Cap"), 0, "31st not sent")
	DR.opts().autoReply = true
	sayInTrade(w, fac, "Over Auto", "wtb summon to Orgrimmar", 9)
	eq(#w:whispersTo("Over Auto"), 0, "31st auto also refused")
	T.clean(w)

	-- Portal 10/hr cap
	local w2, a2, DR2, fac2 = openDriver("Orgrimmar")
	local r2 = makeRow(a2)
	DR2.opts().autoReply = false
	for i = 1, 10 do
		local nm = "Port" .. i .. " User"
		sayInTrade(w2, fac2, nm, "wtb portal to Orgrimmar", 9)
		local pc = DR2.Find(nm) or DR2.Lead(nm, "wtb portal to Orgrimmar", "public")
		pc.portalAsk = "Orgrimmar"
		local pb = paintLead(a2, r2, pc)
		eq(not pb.inactive, true, "portal " .. i .. " live")
		a2:clickOn(pb)
		eq(#w2:whispersTo(nm), 1, "portal " .. i .. " sent")
	end
	sayInTrade(w2, fac2, "Port11 User", "wtb portal to Orgrimmar", 9)
	local pc11 = DR2.Find("Port11 User") or DR2.Lead("Port11 User", "wtb portal to Orgrimmar", "public")
	pc11.portalAsk = "Orgrimmar"
	local pb11 = paintLead(a2, r2, pc11)
	eq(not pb11.inactive, false, "11th portal lead is grey")
	local _, pbody = tipOf(a2, pb11)
	eq(pbody, "Hourly limit reached", "11th portal grey tooltip")
	a2:clickOn(pb11)
	eq(#w2:whispersTo("Port11 User"), 0, "11th portal not sent")
	T.clean(w2)
end)

test("14b reply button: two windows share hour via RPL, re-ask allows Reply and updates sister", function()
	local w = T.newWorld()
	local lock1 = T.driver(w, T.ANITA, { spot = "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = T.ANA, role = "lock", app = true } }, captain = "", wizard = true },
	} } } })
	local lock2 = T.driver(w, T.ANA, { spot = "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANA)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	w:group({ T.ANITA, T.ANA })
	T.settle(w)
	lock1.W.Drive.opts().autoReply = false
	lock1.W.Drive.opts().autoPublic = false
	lock2.W.Drive.opts().autoReply = false
	lock2.W.Drive.opts().autoPublic = false
	lock2.W.Drive.opts().autoInvite = false
	ok(lock1.W.Drive.SetOpen(true), "lock1 open")
	T.settle(w)
	w:advance(5)

	-- lock2 whispers Dan via RPL / ReplyHeard on lock1
	lock1.W.Drive.ReplyHeard(key("Dan Miller"))
	local c1 = lock1.W.Drive.Lead("Dan Miller", "wtb summon to Orgrimmar", "public")
	local r1 = makeRow(lock1)
	local b1 = paintLead(lock1, r1, c1)
	eq(not b1.inactive, false, "lock1 Reply is grey after sister whispered Dan")

	-- Dan asks again; after 10s lock1 can Reply and notifies lock2 via RPL
	w:advance(11)
	sayInTrade(w, "Horde", "Dan Miller", "wtb summon to Orgrimmar")
	paintLead(lock1, r1, c1)
	eq(not b1.inactive, true, "lock1 Reply live after re-ask and 10s")
	lock1:clickOn(b1)
	eq(#w:whispersTo("Dan Miller"), 1, "lock1 sent whisper")
	T.settle(w, 2)
	lock2.W.Drive.opts().autoInvite = true
	lock2.W.Drive.opts().autoReply = true
	if lock2.W.Drive.customers then lock2.W.Drive.customers[key("Dan Miller")] = nil end
	local can2, why2 = lock2.W.Drive.CanReply("Dan Miller")
	eq(can2, false, "lock2 now holds the new hour from RPL")
	eq(why2, "already whispered within the hour", "lock2 reason is already whispered within the hour")
	T.clean(w)
end)

test("14b reply button: one lead per click, multi-station no place hides pill, clicker hides pill, game refusal rolls back", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	DR.opts().autoReply = false
	sayInTrade(w, fac, "First Lead", "wtb summon to Orgrimmar")
	sayInTrade(w, fac, "Second Lead", "wtb summon to Orgrimmar")
	local r1, r2 = makeRow(a, 80), makeRow(a, -80)
	local b1 = paintLead(a, r1, DR.Find("First Lead"))
	local b2 = paintLead(a, r2, DR.Find("Second Lead"))
	eq(not b1.inactive, true, "first live")
	eq(not b2.inactive, true, "second live")
	a:clickOn(b1)
	eq(#w:whispersTo("First Lead"), 1, "clicked lead got whisper")
	eq(#w:whispersTo("Second Lead"), 0, "other lead got nothing")

	-- Multi-station, no place named: pill hidden
	local origServed = DR.ServedPlaces
	DR.ServedPlaces = function() return { "Orgrimmar", "Undercity" } end
	local cNoPlace = DR.Lead("No Place", "need summon please", "public")
	cNoPlace.station = nil
	cNoPlace.askedFor = nil
	local bNone = paintLead(a, r1, cNoPlace)
	ok(not bNone or not bNone:IsShown(), "several stations + no place named: no pill")
	DR.ServedPlaces = origServed

	-- Clicker window: no pill
	local origRole = DR.Role
	DR.Role = function() return "clicker" end
	local bClick = paintLead(a, r1, DR.Find("Second Lead"))
	ok(not bClick or not bClick:IsShown(), "clicker window: no pill")
	DR.Role = origRole

	-- Game refuses whisper: nothing remembered, pill stays live
	w:advance(10)
	local origCI = a.env.C_ChatInfo
	a.env.C_ChatInfo = { SendChatMessage = function() error("blocked") end }
	local c2 = DR.Find("Second Lead")
	paintLead(a, r2, c2)
	eq(not b2.inactive, true, "live before refusal")
	a:clickOn(b2)
	eq(#w:whispersTo("Second Lead"), 0, "nothing sent on refusal")
	a.env.C_ChatInfo = origCI
	paintLead(a, r2, c2)
	eq(not b2.inactive, true, "pill stays live after refusal (rolled back)")
	a:clickOn(b2)
	eq(#w:whispersTo("Second Lead"), 1, "next click succeeds after rollback")
	T.clean(w)
end)

test("14b reply button: no key binding and only Rows.lua pill calls DR.ManualReply", function()
	local files = H.tocFiles("Wuber")
	local callers = {}
	for _, rel in ipairs(files) do
		if rel:match("%.lua$") then
			local f = assert(io.open(H.ADDONS.Wuber .. "/" .. rel, "rb"))
			local src = f:read("*a")
			f:close()
			for line in src:gmatch("[^\r\n]+") do
				local code = line:gsub("%-%-.*$", "")
				if code:find("ManualReply%s*%(") and not code:find("function%s+DR%.ManualReply") and not code:find("CanManualReply%s*%(") then
					callers[#callers + 1] = rel .. ": " .. code
				end
			end
		end
	end
	eq(#callers, 1, "only one caller of DR.ManualReply in Wuber/: " .. table.concat(callers, " | "))
	ok(callers[1]:find("UI/Driver/Rows.lua", 1, true), "that caller is UI/Driver/Rows.lua")
	local bpath = H.ADDONS.Wuber .. "/Bindings.xml"
	local bf = io.open(bpath, "rb")
	if bf then
		local bsrc = bf:read("*a")
		bf:close()
		ok(not bsrc:find("ManualReply", 1, true), "no key binding for ManualReply")
	end
end)

test("14b reply button: target-hide states stay hidden while paused, closed, or in combat", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	DR.opts().autoReply = false
	sayInTrade(w, fac, "Dan Miller", "wtb summon to Orgrimmar")
	local c = DR.Find("Dan Miller")
	local r = makeRow(a)

	local function checkHiddenUnderBusy(targetLabel)
		-- paused
		DR.SetPaused(true)
		local btn = paintLead(a, r, c)
		ok(not btn or not btn:IsShown(), targetLabel .. " while paused: hidden")
		eq(DR.ManualReplyState(c), nil, targetLabel .. " while paused: ManualReplyState nil")
		DR.SetPaused(false)
		-- closed
		DR.SetOpen(false)
		btn = paintLead(a, r, c)
		ok(not btn or not btn:IsShown(), targetLabel .. " while closed: hidden")
		eq(DR.ManualReplyState(c), nil, targetLabel .. " while closed: ManualReplyState nil")
		DR.SetOpen(true)
		-- in combat
		w:enterCombat(a)
		btn = paintLead(a, r, c)
		ok(not btn or not btn:IsShown(), targetLabel .. " while in combat: hidden")
		eq(DR.ManualReplyState(c), nil, targetLabel .. " while in combat: ManualReplyState nil")
		w:leaveCombat(a)
	end

	-- blocked
	DR.db.blocklist = DR.db.blocklist or {}
	DR.db.blocklist[key("Dan Miller")] = true
	checkHiddenUnderBusy("blocked")
	DR.db.blocklist[key("Dan Miller")] = nil

	-- in your group
	w:group({ T.ANITA, "Dan Miller" })
	checkHiddenUnderBusy("in group")
	a.player.group = nil
	w:player("Dan Miller").group = nil

	-- another driver
	a.W.drivers = a.W.drivers or {}
	a.W.drivers[key("Dan Miller")] = { state = "open", dest = "Orgrimmar" }
	checkHiddenUnderBusy("another driver")
	a.W.drivers[key("Dan Miller")] = nil

	-- never a rider
	local origNever = DR.NeverRider
	DR.NeverRider = function(k) return k == key("Dan Miller") end
	checkHiddenUnderBusy("never a rider")
	DR.NeverRider = origNever

	-- held (ServeHold)
	local origHold = DR.ServeHold
	DR.ServeHold = function(k) return k == key("Dan Miller") end
	checkHiddenUnderBusy("held")
	DR.ServeHold = origHold

	T.clean(w)
end)

test("14b reply button: stale portalAsk after station change does not burn portal cap in ManualReply", function()
	local w, a, DR, fac = openDriver("Orgrimmar")
	DR.opts().autoReply = false
	local r = makeRow(a)

	-- Use 9 of the 10 hourly portal replies at Orgrimmar
	for i = 1, 9 do
		local nm = "Port" .. i .. " User"
		sayInTrade(w, fac, nm, "wtb portal to Orgrimmar", 9)
		local pc = DR.Find(nm) or DR.Lead(nm, "wtb portal to Orgrimmar", "public")
		pc.portalAsk = "Orgrimmar"
		local pb = paintLead(a, r, pc)
		eq(not pb.inactive, true, "portal " .. i .. " live")
		a:clickOn(pb)
		eq(#w:whispersTo(nm), 1, "portal " .. i .. " sent")
	end

	-- Lead with stale portalAsk for another city (Undercity) while driver serves only Orgrimmar:
	-- manualPlace resolves to Orgrimmar with isPortal=false, so ManualReply must not charge portalSentAt.
	sayInTrade(w, fac, "Stale Portal", "wtb summon to Orgrimmar", 9)
	local stale = DR.Find("Stale Portal")
	stale.portalAsk = "Undercity"
	local bStale = paintLead(a, r, stale)
	eq(not bStale.inactive, true, "stale portalAsk lead is live")
	a:clickOn(bStale)
	eq(#w:whispersTo("Stale Portal"), 1, "stale portalAsk lead whispered")

	-- The 10th real Orgrimmar portal reply must still be allowed (live)
	sayInTrade(w, fac, "Port10 User", "wtb portal to Orgrimmar", 9)
	local pc10 = DR.Find("Port10 User") or DR.Lead("Port10 User", "wtb portal to Orgrimmar", "public")
	pc10.portalAsk = "Orgrimmar"
	local pb10 = paintLead(a, r, pc10)
	eq(not pb10.inactive, true, "10th portal reply still live after non-portal stale-portalAsk reply")
	a:clickOn(pb10)
	eq(#w:whispersTo("Port10 User"), 1, "10th portal reply sent")
	T.clean(w)
end)
