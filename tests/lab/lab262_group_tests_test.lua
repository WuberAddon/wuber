-- Tests for 2.6.2 step 01d Group facts in lab/WuberLab/GameFacts6.lua:
--   1. Panel rows ("Leave test", "Crew invite test", "Group summon facts") before "Show the answers"
--      and LEAVE, INVITE, CREWINVITE, GROUP123, GROUPCAST, DUNGEONCAST in G.IDS as "moment"
--   2. Nothing is made at load (no frames, events, or timers)
--   3. "Leave test": reads WuberDB.blockedBuild[build].leave (both ways), calls DeclineGroup from code (INVITE),
--      never calls LeaveParty inside the click, calls C_PartyInfo.LeaveParty (else LeaveParty) from 5 s timer,
--      checks IsInGroup before and 2 s after, logs blocked actions
--   4. "Crew invite test": reads name from Lab bar EditBox (never chat), sends exactly one invite from the click
--      (never from a timer), stores no player name, asks "Did the invite arrive?" with Yes / No buttons
--   5. "Group summon facts": 10-minute window, records GROUP123 (event + matched text only, never player name),
--      GROUPCAST (open world) and DUNGEONCAST (instance type "party") for spell 698, never casts or sends
--   6. Missing, erroring, and secret values handled safely
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
H.ADDONS.WuberLab = LAB_DIR
H.ADDONS.WuberLabBar = BAR_DIR

local function setup(extraAddons)
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local addons = { "Wuber", "WuberLab" }
	if extraAddons then
		for _, a in ipairs(extraAddons) do addons[#addons + 1] = a end
	end
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, addons = addons })
	settle(w)
	return w, c, function() clean(w) end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function dumpStrings(tbl, out)
	out = out or {}
	if type(tbl) == "string" then
		out[#out + 1] = tbl
	elseif type(tbl) == "table" then
		for k, v in pairs(tbl) do
			if type(k) == "string" then out[#out + 1] = k end
			dumpStrings(v, out)
		end
	end
	return out
end

local function hasSubstr(list, needle)
	for _, s in ipairs(list) do
		if s:find(needle, 1, true) then return true end
	end
	return false
end

test("lab 262 group: panel rows before Show the answers, ids in G.IDS, nothing at load", function()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, addons = { "Wuber", "WuberLab" } })
	-- Before settle: check nothing in Group facts was created at load
	local G = c.ns.WuberLab.GameFacts
	ok(type(G) == "table", "GameFacts loaded")
	ok(c.env.WuberLabCrewInvitePrompt == nil, "no CrewInvitePrompt at load")
	ok(type(G.GroupFacts) == "table", "G.GroupFacts state table exists")
	eq(G.GroupFacts.wired, false, "events not wired at load")

	settle(w)
	eq(G.GroupFacts.wired, false, "events still not wired after login settle")

	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Leave test"], "Leave test button in panel")
	ok(names["Crew invite test"], "Crew invite test button in panel")
	ok(names["Group summon facts"], "Group summon facts button in panel")
	ok(names["Leave test"] < names["Show the answers"], "Leave test before Show the answers")
	ok(names["Crew invite test"] < names["Show the answers"], "Crew invite test before Show the answers")
	ok(names["Group summon facts"] < names["Show the answers"], "Group summon facts before Show the answers")

	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	for _, id in ipairs({ "LEAVE", "INVITE", "CREWINVITE", "GROUP123", "GROUPCAST", "DUNGEONCAST" }) do
		eq(ids[id], "moment", id .. " is moment")
	end
	clean(w)
end)

test("lab 262 group: Leave test declines pending invite, leaves ONLY from 5s timer, checks blockedBuild", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.LeaveTestPress) == "function", "G.LeaveTestPress exists")

	local declineCalls = 0
	local leaveCalls = 0
	local inGroup = true
	c.env.DeclineGroup = function()
		declineCalls = declineCalls + 1
	end
	c.env.IsInGroup = function()
		return inGroup
	end
	c.env.C_PartyInfo = c.env.C_PartyInfo or {}
	c.env.C_PartyInfo.LeaveParty = function()
		leaveCalls = leaveCalls + 1
		inGroup = false
	end
	c.env.GetBuildInfo = function() return "1.60.1", "71037" end

	-- Case 1: blockedBuild.leave is true
	c.env.WuberDB = c.env.WuberDB or {}
	c.env.WuberDB.blockedBuild = { ["71037"] = { leave = true } }

	local rec1 = G.LeaveTestPress()
	eq(declineCalls, 1, "DeclineGroup called once on press")
	eq(leaveCalls, 0, "LeaveParty NEVER called inside click")
	eq(rec1.blockedLeave, true, "reads WuberDB.blockedBuild[build].leave = true")

	local inv = facts(c, "INVITE")
	ok(#inv >= 1, "INVITE fact recorded")
	eq(inv[#inv].a.result, "ok", "DeclineGroup succeeded")

	-- Advance 4 s: LeaveParty must still not have fired
	settle(w, 4)
	eq(leaveCalls, 0, "LeaveParty not called before 5 s")

	-- Advance 1.5 s (past 5 s): LeaveParty fires from timer
	settle(w, 1.5)
	eq(leaveCalls, 1, "LeaveParty called once from 5 s timer")

	-- Advance 2.5 s (past 5 + 2 s): IsInGroup after check recorded
	settle(w, 2.5)
	local lv = facts(c, "LEAVE")
	ok(#lv >= 1, "LEAVE fact recorded")
	eq(lv[#lv].a.inGroupBefore, true, "inGroupBefore = true")
	eq(lv[#lv].a.inGroupAfter, false, "inGroupAfter = false")
	eq(lv[#lv].a.callUsed, "C_PartyInfo.LeaveParty")
	eq(lv[#lv].a.result, "ok")
	eq(lv[#lv].a.blockedLeave, true)

	-- Case 2: blockedBuild.leave is false/nil, fallback to global LeaveParty when C_PartyInfo.LeaveParty missing
	inGroup = true
	c.env.WuberDB.blockedBuild = { ["71037"] = {} }
	c.env.C_PartyInfo.LeaveParty = nil
	local globalLeaveCalls = 0
	c.env.LeaveParty = function()
		globalLeaveCalls = globalLeaveCalls + 1
		inGroup = false
	end

	local rec2 = G.LeaveTestPress()
	eq(rec2.blockedLeave, false, "reads WuberDB.blockedBuild[build].leave = false")
	eq(globalLeaveCalls, 0, "global LeaveParty not called in click")
	settle(w, 8)
	eq(globalLeaveCalls, 1, "global LeaveParty called from timer")
	lv = facts(c, "LEAVE")
	eq(lv[#lv].a.callUsed, "LeaveParty")
	eq(lv[#lv].a.blockedLeave, false)

	done()
end)

test("lab 262 group: Crew invite test reads Lab bar box, sends 1 invite from click, asks Yes/No", function()
	local w, c, done = setup({ "WuberLabBar" })
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.CrewInvitePress) == "function", "G.CrewInvitePress exists")

	local invited = {}
	c.env.C_PartyInfo = c.env.C_PartyInfo or {}
	c.env.C_PartyInfo.InviteUnit = function(name)
		invited[#invited + 1] = name
	end

	-- Empty box: sends nothing
	G.CrewInvitePress()
	eq(#invited, 0, "empty box sends no invite")

	-- Find the Lab bar's EditBox child and type second account name
	local bar = c.env.WuberLabBarFrame
	ok(bar ~= nil, "WuberLabBarFrame exists")
	local editBox
	for _, child in ipairs({ bar:GetChildren() }) do
		if child.GetObjectType and child:GetObjectType() == "EditBox" then
			editBox = child
			break
		end
	end
	ok(editBox ~= nil, "Lab bar EditBox found")
	local secretTarget = "FarraWayTarget"
	editBox:SetText(secretTarget)

	-- Simulate chat with a different name to prove chat is never used
	c:fire("CHAT_MSG_SAY", "invite me", "ChatStranger")

	G.CrewInvitePress()
	eq(#invited, 1, "exactly one invite sent on click")
	eq(invited[1], secretTarget, "invited the name from the bar box")

	-- Advancing time must NOT send another invite from a timer
	settle(w, 10)
	eq(#invited, 1, "never sends invite from a timer")

	-- Yes / No prompt created and clicked with c:clickOn
	local prompt = c.env.WuberLabCrewInvitePrompt
	local yesBtn = c.env.WuberLabCrewInviteYes
	local noBtn = c.env.WuberLabCrewInviteNo
	ok(prompt ~= nil, "WuberLabCrewInvitePrompt created")
	eq(prompt:GetFrameStrata(), "DIALOG", "prompt strata DIALOG")
	ok(yesBtn ~= nil and noBtn ~= nil, "Yes and No buttons created")

	c:clickOn(yesBtn)
	local ci = facts(c, "CREWINVITE")
	ok(#ci >= 1, "CREWINVITE recorded")
	eq(ci[#ci].a.arrived, "yes")
	eq(ci[#ci].a.callUsed, "C_PartyInfo.InviteUnit")
	eq(ci[#ci].a.result, "ok")

	-- Player name must NOT be stored in facts
	local allStr = dumpStrings(ci[#ci])
	ok(not hasSubstr(allStr, secretTarget), "target player name never stored in CREWINVITE")
	ok(not hasSubstr(allStr, "ChatStranger"), "chat sender never stored")

	-- Test No branch + fallback InviteUnit
	c.env.C_PartyInfo.InviteUnit = nil
	local fallbackInvited = {}
	c.env.InviteUnit = function(name) fallbackInvited[#fallbackInvited + 1] = name end
	editBox:SetText(secretTarget)
	G.CrewInvitePress()
	eq(#fallbackInvited, 1, "fallback InviteUnit called once")
	c:clickOn(noBtn)
	ci = facts(c, "CREWINVITE")
	eq(ci[#ci].a.arrived, "no")
	eq(ci[#ci].a.callUsed, "InviteUnit")

	done()
end)

test("lab 262 group: Group summon facts records GROUP123, GROUPCAST, DUNGEONCAST, never casts or stores names", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.GroupSummonPress) == "function", "G.GroupSummonPress exists")
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	local castCalls = 0
	c.env.CastSpellByName = function() castCalls = castCalls + 1 end
	c.env.CastSpell = function() castCalls = castCalls + 1 end

	local inInst, instType = false, "none"
	local isRaid, isGroup, numMembers = false, true, 5
	c.env.IsInInstance = function() return inInst, instType end
	c.env.IsInRaid = function() return isRaid end
	c.env.IsInGroup = function() return isGroup end
	c.env.GetNumGroupMembers = function() return numMembers end

	G.GroupSummonPress()
	eq(castCalls, 0, "never casts on press")

	-- Party chat without 123: ignored
	local secretSender = "SecretPartyMember"
	c:fire("CHAT_MSG_PARTY", "hello everyone", secretSender)
	eq(#facts(c, "GROUP123"), 0, "ignores party chat without 123")

	-- Party chat with 123 on CHAT_MSG_PARTY and CHAT_MSG_PARTY_LEADER
	c:fire("CHAT_MSG_PARTY", "123 please", secretSender)
	c:fire("CHAT_MSG_PARTY_LEADER", "123", secretSender)
	local g123 = facts(c, "GROUP123")
	eq(#g123, 2, "recorded both 123 messages")
	eq(g123[1].a.event, "CHAT_MSG_PARTY")
	eq(g123[2].a.event, "CHAT_MSG_PARTY_LEADER")
	ok(not hasSubstr(dumpStrings(g123), secretSender), "never stores player name in GROUP123")

	-- Other unit / other spell ignored
	c:fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast-1", 698)
	c:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 688)
	eq(#facts(c, "GROUPCAST"), 0, "ignores other unit and other spell")

	-- Open world spell 698 succeed
	c:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 698)
	local gc = facts(c, "GROUPCAST")
	eq(#gc, 1, "GROUPCAST recorded in open world")
	eq(gc[1].a.outcome, "succeeded")
	eq(gc[1].a.groupType, "party")
	eq(gc[1].a.groupSize, 5)
	eq(gc[1].a.instanceType, "none")

	-- Open world spell 698 fail with UI_ERROR_MESSAGE
	c:fire("UI_ERROR_MESSAGE", 1, "You must be in a raid group")
	c:fire("UNIT_SPELLCAST_FAILED", "player", "cast-4", 698)
	gc = facts(c, "GROUPCAST")
	eq(#gc, 2, "GROUPCAST failure recorded")
	eq(gc[2].a.outcome, "failed")
	eq(gc[2].a.failText, "You must be in a raid group")

	-- Inside dungeon (IsInInstance() type "party")
	inInst, instType = true, "party"
	G.GroupSummonPress()
	c:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-5", 698)
	local dc = facts(c, "DUNGEONCAST")
	eq(#dc, 1, "DUNGEONCAST recorded inside dungeon")
	eq(dc[1].a.outcome, "succeeded")
	eq(dc[1].a.instanceType, "party")
	eq(c.sent or 0, sent0, "never sends during active window")

	-- After 10 minutes (600 s), window closes and stops recording
	settle(w, 601)
	local sentAfter = c.sent or 0
	c:fire("CHAT_MSG_PARTY", "123 late", secretSender)
	c:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-6", 698)
	eq(#facts(c, "GROUP123"), 2, "stops recording GROUP123 after 10 min")
	eq(#facts(c, "DUNGEONCAST"), 1, "stops recording DUNGEONCAST after 10 min")

	eq(castCalls, 0, "never casts")
	eq(c.sent or 0, sentAfter)
	eq(#(w.whispers or {}), wh0)
	eq(#(w.macros or {}), mac0)
	eq(#(w.invites or {}), inv0)
	done()
end)

test("lab 262 group: missing, erroring, and secret values handled safely", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts

	c.env.DeclineGroup = false
	c.env.IsInGroup = function() return H.SECRET end
	c.env.C_PartyInfo = { LeaveParty = function() error("leave boom") end, InviteUnit = function() error("invite boom") end }
	c.env.LeaveParty = nil
	c.env.InviteUnit = nil
	c.env.IsInInstance = function() return H.SECRET, H.SECRET end
	c.env.GetNumGroupMembers = function() error("group boom") end

	G.LeaveTestPress()
	settle(w, 8)
	local inv = facts(c, "INVITE")
	eq(inv[#inv].a.result, "no such call")
	local lv = facts(c, "LEAVE")
	eq(lv[#lv].a.inGroupBefore, "secret")
	ok(type(lv[#lv].a.result) == "string" and lv[#lv].a.result:find("error:", 1, true))

	G.CrewInvitePress("TestTarget")
	local ci = facts(c, "CREWINVITE")
	ok(type(ci[#ci].a.result) == "string" and ci[#ci].a.result:find("error:", 1, true))
	c:clickOn(c.env.WuberLabCrewInviteNo)

	G.GroupSummonPress()
	c:fire("CHAT_MSG_PARTY", H.SECRET, H.SECRET)
	c:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 698)
	eq(#facts(c, "GROUP123"), 0, "secret chat line ignored safely")
	local gc = facts(c, "GROUPCAST")
	eq(#gc, 1, "spell 698 still recorded when IsInInstance/GetNumGroupMembers secret/erroring")
	eq(gc[1].a.instanceType, "secret")

	done()
end)

test("lab 262 group: synchronous ADDON_ACTION_BLOCKED/FORBIDDEN and LeaveParty non-attribution", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	c.env.IsInGroup = function() return true end
	c.env.GetBuildInfo = function() return "1.60.1", "71037" end

	-- 1. Synchronous ADDON_ACTION_BLOCKED + UI_ERROR_MESSAGE inside DeclineGroup()
	c.env.DeclineGroup = function()
		c:fire("ADDON_ACTION_BLOCKED", "WuberLab", "DeclineGroup()")
		c:fire("UI_ERROR_MESSAGE", 1, "Decline blocked")
	end
	c.env.C_PartyInfo = { LeaveParty = function() end }
	G.LeaveTestPress()
	local inv = facts(c, "INVITE")
	eq(#inv[#inv].a.blocked, 1, "INVITE records synchronous ADDON_ACTION_BLOCKED from DeclineGroup")
	ok(inv[#inv].line:find("blocked=1", 1, true), "INVITE text reflects blocked=1")
	eq(#inv[#inv].a.errors, 1, "INVITE records synchronous UI_ERROR_MESSAGE from DeclineGroup")
	settle(w, 8)

	-- 2. ADDON_ACTION_FORBIDDEN inside LeaveParty() must record in LEAVE, NOT in INVITE
	c.env.DeclineGroup = function() end
	c.env.C_PartyInfo.LeaveParty = function()
		c:fire("ADDON_ACTION_FORBIDDEN", "WuberLab", "LeaveParty()")
	end
	G.LeaveTestPress()
	settle(w, 8)
	inv = facts(c, "INVITE")
	local lv = facts(c, "LEAVE")
	eq(#inv[#inv].a.blocked, 0, "LeaveParty block must NOT be attributed to INVITE")
	eq(#lv[#lv].a.blocked, 1, "LEAVE records ADDON_ACTION_FORBIDDEN from LeaveParty")
	ok(lv[#lv].line:find("blocked=1", 1, true), "LEAVE text reflects blocked=1")

	-- 3. Synchronous ADDON_ACTION_BLOCKED + UI_ERROR_MESSAGE inside InviteUnit()
	c.env.C_PartyInfo.InviteUnit = function()
		c:fire("ADDON_ACTION_BLOCKED", "WuberLab", "InviteUnit()")
		c:fire("UI_ERROR_MESSAGE", 2, "Invite blocked")
	end
	G.CrewInvitePress("TestTarget")
	local ci = facts(c, "CREWINVITE")
	eq(#ci[#ci].a.blocked, 1, "CREWINVITE records synchronous ADDON_ACTION_BLOCKED from InviteUnit")
	ok(ci[#ci].line:find("blocked=1", 1, true), "CREWINVITE text reflects blocked=1")
	eq(#ci[#ci].a.errors, 1, "CREWINVITE records synchronous UI_ERROR_MESSAGE from InviteUnit")
	c:clickOn(c.env.WuberLabCrewInviteNo)
	ci = facts(c, "CREWINVITE")
	eq(ci[#ci].a.arrived, "no")
	eq(#ci[#ci].a.blocked, 1, "CREWINVITE preserves blocked count after No click")

	done()
end)
