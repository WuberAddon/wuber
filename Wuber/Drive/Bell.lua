-- Module: Drive.Bell
-- Purpose: The alert character (was Drive_Bell.lua).
-- API: W.Drive, DR.bell, DR.BellCanSend, DR.BellActive, DR.BellHello, DR.Ring, DR.BellAlert,
--   DR.BellDismiss, DR.BellClear, DR.BellSet, DR.BellTest, DR.BellForget,
--   DR.AlertWindow, DR.SetAlertWindow, DR.ALERT_POPUP (2.9.9), DR.GlowBellLine (2.9.0 GLOW UP: quiet chat lines, never rung),
--   DR.ThanksOnly (4.2.1)
-- Saved: WuberDB.drive.bell = { name, team, lead, service, count, mine (2.9.9: the windows the player calls theirs),
--   old (2.9.9: the team a version up to 2.9.8 saved, not asked about yet) }
-- Internals: (none)
-- Uses: (none)
-- Later: UI.Kit (UI.WhenMayOpen at run time), Net.Beacons (W.HiddenByMe at run time)
-- Events: listens On CHAT_MSG_WHISPER, Listen DRIVE_STATE, Listen DRIVE_PAID, Listen DRIVE_ALERT,
--   Listen DRIVE, Listen BLOCKED, Listen DRIVE_CREW, On CHAT_MSG_SYSTEM, On CHAT_MSG_ADDON, login, Listen DRIVE_GLOW;
--   fires SETTINGS
-- Standalone: no
-- Test: tests/v2961/alert_character_test.lua, tests/v2961/alert_question_test.lua
-- From: Drive_Bell.lua 1-717 (Wuber 2.2.1)
--
-- Wuber 2.0 · Drive_Bell.lua (agent D): the alert character.
--
-- A character on another account (W.db.drive.bell.name; Settings > Driving "Alert
-- character") is told the moment anything summon-related happens, so you can swap to the
-- crew's window. Messages are addon whispers on the crew prefix WUBERT:
--
--   BH~1~service~key,key,key~lead~version   who the crew is (on set, at login, every 10 min)
--   BE~1~lead~text                          one alert: "Anita: whisper from Dan Miller: summon pls"
--
-- Crew side (any crew window while open or with anybody on the list) - what rings: a
-- rider's whisper (the window it reached), a public buyer invited (the leader's), a Wuber
-- request (the window on the network), the big button having a click for you (that window;
-- a summon only from the first Warlock by name who can cast, unless a main caster is set),
-- the portal call (the first helper by name only), a payment (the window that took it),
-- every other DRIVE_ALERT, a call the game refused. The same text twice within 5 s goes
-- once; one alert whisper a second at most. Nothing goes when no alert character is set,
-- when this window is it, or for 30 s after the game says it is not online (that "No
-- player named ..." line is kept out of chat).
--
-- Alert side: only from windows the player calls theirs (2.9.9: drive.bell.mine) and the crew windows
-- those name in a BH (all of them in drive.bell.team, so a /reload keeps them). A new sender, while this
-- window knows nobody or when they name a key it knows, is asked about once, with the game's own Yes / No.
-- Then a banner across the top of the screen (alpha flashes only: no Scale animation on text), the alert
-- sound, the taskbar icon flashing, and a counter that stays until clicked. Nothing here is protected: no
-- secure frames, no hardware events.

local ADDON, W = ...
local Mod = W.Module("Drive.Bell", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local PREFIX = "WUBERT"
local SAME = 5 -- seconds: the same text again goes (or shows) only once
local GAP = 1 -- seconds between two alert whispers, at least
local HELLO_EVERY = 600 -- seconds: the crew is told again this often, with the next alert
local AWAY = 30 -- seconds of quiet after the game says the alert character is not online
local QUEUE_MAX = 8
local FLASH = 6 -- seconds the banner flashes
local SHOWN = 60 -- seconds it then stays, unless clicked
local MAX_TEAM = 8 -- keys an alert window remembers
local ASK_MAX = 3 -- new senders the player is asked about, at most, until the next login (or Forget)
local WORDS_GAP = 10 -- seconds between two rings for whispers of the same player
local LEADS_MAX = 4 -- rings a minute, at most, for whispers of players who are no riders (yet)

local VIOLET = { 0x88 / 255, 0x3F / 255, 0xDA / 255 }
local GOLD = { 0xF9 / 255, 0xC5 / 255, 0x3E / 255 }

DR.bell = DR.bell or { sent = 0, failed = 0, heard = 0, ignored = 0 }
local stat = DR.bell

local function myKey() return W.Key(W.Me()) end
local function me() return W.Full(W.Me()) end

local function clean(text, max)
	text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return W.Clean(text, max or 200)
end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return a, b
end

local function locked() return call(DR.Lock) ~= nil end

-- drive.bell, with every field there
local function cfg()
	local db = W.db
	if type(db) ~= "table" then return nil end
	if type(db.drive) ~= "table" then
		if DR.InitDB then call(DR.InitDB) end
		if type(db.drive) ~= "table" then return nil end
	end
	local b = db.drive.bell
	if type(b) ~= "table" then
		b = {}
		db.drive.bell = b
	end
	if type(b.name) ~= "string" then b.name = "" end
	if type(b.team) ~= "table" then b.team = {} end
	if type(b.lead) ~= "string" then b.lead = "" end
	if type(b.service) ~= "string" then b.service = "" end
	b.count = tonumber(b.count) or 0
	if type(b.mine) ~= "table" then
		-- a team saved before 2.9.9: the player is asked about its windows, once each
		b.mine = {}
		if #b.team > 0 then b.old, b.team, b.lead, b.service = b.team, {}, "", "" end
	end
	return b
end

local function bellName()
	local b = cfg()
	if b and b.name ~= "" then return b.name end
	return nil
end

local function isCrewKey(k) return k ~= nil and call(DR.IsCrewKey, k) == true end

---------------------------------------------------------------------------
-- Crew side: sending
---------------------------------------------------------------------------

local queue, recent = {}, {}
local lastSentAt, helloAt, awayAt
local pumpDue, inError = false, false

-- May this window whisper the alert character at all?
local function canSend()
	if locked() then return false end
	if type(DR.Active) == "function" and call(DR.Active) ~= true then return false end -- not a driver or crew
	local name = bellName()
	local mk = myKey()
	if not name or not mk then return false end
	local key = W.Key(name)
	if not key or key == mk then return false end -- this window is the alert character
	if W.LabStranger(name) then return false end -- (test builds only: a private test driver)
	if W.IsBlocked and W.IsBlocked("bell") then return false end
	-- DR.Whisper (the paced outbox) drops everything while the game refuses addon messages
	if type(DR.Whisper) == "function" and W.IsBlocked and W.IsBlocked("comm") then return false end
	if awayAt and GetTime() - awayAt < AWAY then return false end
	return C_ChatInfo ~= nil and type(C_ChatInfo.SendAddonMessage) == "function"
end
DR.BellCanSend = canSend

-- (3.0.0) An alert that goes nowhere, for the log: only where an alert character is set.
local function dropped(n)
	if not bellName() then return end
	W.LogState("bell.dropped", W.IsBlocked("bell") and "game-refuses-its-whispers" or W.IsBlocked("comm") and "game-refuses-crew-messages"
		or awayAt and GetTime() - awayAt < AWAY and "alert-character-is-offline" or "nobody-to-ring", nil, n)
end

-- On duty: open, or anybody on the list.
function DR.BellActive()
	if locked() then return false end
	if call(DR.IsOpen) == true then return true end
	return type(DR.customers) == "table" and next(DR.customers) ~= nil
end

local pump

local function schedule(delay)
	if pumpDue then return end
	pumpDue = true
	W.After(delay, function()
		pumpDue = false
		pump()
	end)
end

pump = function()
	if #queue == 0 then return end
	if not canSend() then
		dropped(#queue)
		queue = {}
		return
	end
	local t = GetTime()
	if lastSentAt and t - lastSentAt < GAP then
		schedule(GAP - (t - lastSentAt) + 0.01)
		return
	end
	local text = table.remove(queue, 1)
	local ok, result
	if type(DR.Whisper) == "function" then
		-- A's paced WUBERT outbox (fields after "KIND~1~")
		local parts = W.Split(text)
		ok, result = pcall(DR.Whisper, bellName(), parts[1], unpack(parts, 3))
		if ok and result == false then ok = false end
		if ok then result = 0 end
	else
		ok, result = W.Try("bell", C_ChatInfo.SendAddonMessage, PREFIX, text, "WHISPER", bellName())
	end
	if ok and W.Plain(result) == 3 then
		table.insert(queue, 1, text) -- "too fast": again in a moment
		schedule(GAP + 0.01)
		return
	end
	lastSentAt = t
	if ok and (W.Plain(result) == 0 or W.Plain(result) == nil or W.Plain(result) == true) then
		stat.sent = stat.sent + 1
	else
		stat.failed = stat.failed + 1
	end
	if #queue > 0 then schedule(GAP + 0.01) end
end

local function push(text, front)
	if #text > 250 then text = text:sub(1, 250) end
	if #queue >= QUEUE_MAX then table.remove(queue, front and #queue or 1) end
	if front then table.insert(queue, 1, text) else queue[#queue + 1] = text end
	pump()
end

-- The crew window the alert character should swap to: the group's leader, else this one.
local function leadName()
	if call(DR.IsLeader) == true then return me() end
	local roster = call(DR.Roster)
	if type(roster) == "table" and type(UnitIsGroupLeader) == "function" then
		for _, m in ipairs(roster) do
			if type(m) == "table" and m.unit and isCrewKey(m.key or W.Key(m.name)) then
				local ok, is = pcall(UnitIsGroupLeader, m.unit)
				if ok and W.Plain(is) == true then return W.Full(m.name) end
			end
		end
	end
	return me()
end

-- the crew's keys: me first, then the crew by name (6 at most)
local function crewKeys()
	local mk = myKey()
	local keys, seen = { mk }, { [mk] = true }
	local others = {}
	local crew = call(DR.Crew)
	if type(crew) == "table" then
		for _, m in ipairs(crew) do
			local k = type(m) == "table" and (m.key or W.Key(m.name))
			if k and not seen[k] then
				seen[k] = true
				others[#others + 1] = k
			end
		end
	end
	local cap = call(DR.Captain)
	if type(cap) == "string" and cap ~= "" and not seen[cap] then others[#others + 1] = cap end
	table.sort(others)
	for _, k in ipairs(others) do if #keys < 6 then keys[#keys + 1] = k end end
	return keys
end

-- the crew's service name: this character's own, else the captain's name (the same answer
-- in every crew window, so the alert window shows one name)
local function service()
	local c = W.Char and W.Char()
	local s = c and type(c.service) == "string" and c.service or ""
	if s == "" then
		local crew = call(DR.Crew)
		if type(crew) == "table" then
			for _, m in ipairs(crew) do
				if type(m) == "table" and m.captain and m.name then s = m.name end
			end
		end
	end
	if s == "" then s = W.Me() end
	return clean(s, 30)
end

local function sendHello()
	if not canSend() then return false end
	helloAt = GetTime()
	-- (3.0.0) as many of the crew as fit: the leader's name and the version stand behind them
	local head, tail, keys = "BH~1~" .. service() .. "~", "~" .. clean(leadName(), 24) .. "~" .. clean(W.WireVersion(), 12), crewKeys()
	local crew = table.concat(keys, ",")
	while #keys > 1 and #head + #crew + #tail > 250 do
		keys[#keys] = nil
		crew = table.concat(keys, ",")
	end
	push(head .. crew .. tail, true)
	return true
end
DR.BellHello = sendHello

-- One alert to the alert character. `force`: even while closed with nobody listed (Test).
function DR.Ring(text, force)
	if not canSend() then dropped(1) return false end
	if not force and not DR.BellActive() then return false end
	text = clean(text, 200)
	if text == "" then return false end
	local t = GetTime()
	if recent[text] and t - recent[text] < SAME then return false end
	recent[text] = t
	local n = 0
	for k, at in pairs(recent) do
		n = n + 1
		if t - at >= SAME and n > 20 then recent[k] = nil end
	end
	if not helloAt or t - helloAt > HELLO_EVERY then sendHello() end
	push("BE~1~" .. clean(leadName(), 24) .. "~" .. text)
	return true
end

local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not inError then
		inError = true
		W.Error("alert character", err)
		inError = false
	end
end

local function first(keys)
	table.sort(keys)
	return keys[1]
end

-- (r32 AUD-108) with `station` (several open stations), crew standing somewhere else do not count
local function atStation(key, station)
	if not station then return true end
	local place = call(DR.PlaceOf, key == myKey() and "player" or key)
	return place == nil or W.SamePlace(place, station) == true
end

-- crew in this group who would click the portal for `caster` (me included)
local function helpers(caster, station)
	local mk = myKey()
	local keys = {}
	if mk ~= caster and call(DR.CasterBusy, mk) ~= true and atStation(mk, station) then keys[1] = mk end
	local crew = call(DR.Crew)
	if type(crew) == "table" then
		for _, m in ipairs(crew) do
			local k = type(m) == "table" and (m.key or W.Key(m.name))
			if k and k ~= caster and k ~= mk and call(DR.CasterBusy, k) ~= true and m.here ~= false and m.app ~= false and atStation(k, station) then
				keys[#keys + 1] = k
			end
		end
	end
	return keys
end

-- With anyone allowed to cast, every Warlock's button offers the cast: only the first by
-- name who can cast rings for it.
local function ringsForCast()
	if call(DR.MainCaster) then return true end
	local order = call(DR.CastOrder)
	if type(order) ~= "table" then return true end
	local can = {}
	for _, key in ipairs(order) do
		if call(DR.CanCast, key) == true and call(DR.IsPlainSummoner, key) ~= true then can[#can + 1] = key end
	end
	if #can == 0 then return true end
	return first(can) == myKey()
end

---------------------------------------------------------------------------
-- Crew side: what rings, in this window's language (3.0.0; the alert character shows the line as it comes)
---------------------------------------------------------------------------

-- (4.2.1) The switch "Thank-you alerts" (Settings, Driving; on by default). Riders often end a ride with a thank-you, and an alert should mean that
-- there is something to do. Switched off, a whisper that only says thank you (DR.OnlyThanks) rings nobody, nor does a big button that has nothing but a
-- thank-you to send.
local function thanksQuiet() return call(DR.Opt, "thanksAlerts") == false end
-- (4.2.1) Is a thank-you all that this plan of the big button does? It may take the same rider out of the group with it, unless somebody waits
-- for a seat.
function DR.ThanksOnly(plan)
	if type(plan) ~= "table" or plan.summon or plan.acceptTrade or plan.turnOn then return false end
	local thanked, kicks = {}, false
	local function thanks(m)
		if type(m) ~= "table" or m.kind ~= "thanks" and m.kind ~= "tip" or type(m.c) ~= "table" then return false end
		thanked[m.c] = true
		return true
	end
	if plan.box and not thanks(plan.box) then return false end
	for _, m in ipairs(type(plan.marks) == "table" and plan.marks or {}) do
		if not thanks(m) then
			if type(m) ~= "table" or m.kind ~= "kick" or not thanked[m.c] then return false end
			kicks = true
		end
	end
	return next(thanked) ~= nil and not (kicks and call(DR.NextWaiting))
end

-- A rider's whisper, in the window it reached (looked at after the queue listed them). (2.9.9) The banner is up for a minute, so
-- the same player rings once in WORDS_GAP seconds; players who are no riders yet share LEADS_MAX a minute (they never use up a
-- rider's ring), and what they say is passed on when it is about a summon or its price: else only that they whispered.
local wordsAt, leadsAt = {}, {}
local function wordsMayRing(key, isLead)
	local t = GetTime()
	for k, at in pairs(wordsAt) do if t - at >= WORDS_GAP then wordsAt[k] = nil end end
	while leadsAt[1] and t - leadsAt[1] >= 60 do table.remove(leadsAt, 1) end
	return not wordsAt[key] and not (isLead and #leadsAt >= LEADS_MAX)
end
W.On("CHAT_MSG_WHISPER", function(text, sender)
	if locked() or not bellName() then return end -- (no alert character: nothing could ring, so no timer)
	text, sender = W.Str(text), W.Str(sender)
	if not text or not sender then return end
	W.After(0, function()
		local key = W.Key(sender)
		if not key or isCrewKey(key) or call(DR.IsBellKey, key) == true then return end
		local c = call(DR.Find, sender)
		if type(c) ~= "table" then return end -- not on the list: closed, or not about a summon
		if call(DR.BlockEntry, key) then return end
		if thanksQuiet() and call(DR.OnlyThanks, text) == true then return end -- (4.2.1: only thanks, and the driver wants no alert for that)
		local isLead = c.state == "lead"
		if not wordsMayRing(key, isLead) then return end
		local line = me() .. ": " .. W.Lf("whisper from %s", c.name or sender)
		if not isLead or call(DR.Classify, text) ~= "other" then line = line .. ": " .. clean(text, 40) end
		if not DR.Ring(line) then return end
		wordsAt[key] = GetTime()
		if isLead then leadsAt[#leadsAt + 1] = wordsAt[key] end
	end)
end)

local rungWuber = setmetatable({}, { __mode = "k" })
W.Listen("DRIVE_STATE", function(c, was)
	if type(c) ~= "table" or locked() then return end
	safe(function()
		if c.state == "invited" and was ~= "invited" and c.source == "public" and call(DR.IsLeader) == true then
			DR.Ring(me() .. ": " .. W.Lf("Invited %s", tostring(c.name)) .. ": " .. clean(c.msg or "", 40))
		end
		if c.source == "wuber" and not rungWuber[c] and (was == nil or was == "lead") then
			rungWuber[c] = true
			local netDriver = DR.NetDriver and call(DR.NetDriver)
			if netDriver == nil then netDriver = call(DR.IsLeader) ~= false end
			if netDriver then DR.Ring(me() .. ": " .. W.Lf("%s asked for a summon", tostring(c.name))) end
		end
	end)
end)

-- DRIVE_PAID: name, copper, tip, cashierKey, mine, how ("t" traded | "m" by hand), price
W.Listen("DRIVE_PAID", function(name, copper, tip, cashierKey, mine, how)
	if not mine or how == "m" or locked() then return end
	safe(function() DR.Ring(me() .. ": " .. W.Lf("%s paid %s.", tostring(name), W.Money(tonumber(copper) or 0))) end)
end)

W.Listen("DRIVE_BALLER", function(name, tip, c, line)
	if locked() then return end
	safe(function() DR.Ring(me() .. ": " .. (W.Str(line) or W.Lf("%s went BALLER: +5g", tostring(name)))) end)
end)

-- (2.9.0) GLOW UP: a quiet line on this window's chat for what the moment (FX.OnGlow's kicker and toast) does not say:
-- a tipped ride that keeps the tier (the progress line), a SUPERNOVA burn-out (bars never fade below it). No toast, no
-- sound, no warning colour, and never rung to the alert character (its banner plays the alert sound). Nothing while
-- "Show my GLOW UP" is off. DR.GlowBellLine(tier, wasTier, why) -> the line or nil (a tier-up is the moment's).
function DR.GlowBellLine(tier, wasTier, why)
	if type(W.db) ~= "table" or W.db.glowMine == false then return nil end
	tier, wasTier = tonumber(tier) or 0, tonumber(wasTier) or 0
	if why == "tip" or why == "baller" then
		if tier ~= wasTier or tier < 1 or type(DR.GlowInfo) ~= "function" then return nil end
		local info = call(DR.GlowInfo)
		return type(info) == "table" and type(DR.GlowProgress) == "function" and W.Str((call(DR.GlowProgress, info))) or nil
	elseif why == "burnout" then
		local G = W.GLOW
		return W.Lf("SUPERNOVA burned out. You're BLAZING: %d more tipped rides to light it again.", G.TIERS[4] - G.NOVA_BACK)
	end
	return nil
end
W.Listen("DRIVE_GLOW", function(tier, wasTier, why)
	if type(W.db) ~= "table" or W.db.glowMine == false then return end
	safe(function()
		local line = DR.GlowBellLine(tier, wasTier, why)
		if line then W.Print(line) end
	end)
end)

W.Listen("DRIVE_ALERT", function(text, kind)
	if locked() then return end
	safe(function()
		if kind == "portal" then
			-- every crew window hears the portal call: the first helper by name rings it (with
			-- several stations, the first at the station the summon is cast at)
			local station = call(DR.MultiStation) == true and W.Str((call(DR.MyStation))) or nil
			local _, casterKey = call(DR.RitualBusy, station and station:lower()) -- Drive.Cast: lower case
			if first(helpers(casterKey, station)) ~= myKey() then return end
		end
		local t = clean(text, 200)
		local mine = me()
		if t:sub(1, #mine + 1) ~= mine .. ":" then t = mine .. ": " .. t end
		DR.Ring(t)
	end)
end)

-- The big button has a click for you: what it says, once per new action.
local lastPlan
local function planRing()
	local b = DR.button
	local plan = type(b) == "table" and b.plan or nil
	if type(plan) ~= "table" or (W.InCombat and W.InCombat()) then return end
	if plan.type ~= "macro" and plan.type ~= "click" then
		lastPlan = nil
		return
	end
	for _, m in ipairs(type(plan.marks) == "table" and plan.marks or {}) do
		if type(m) == "table" and m.kind == "cast" and not ringsForCast() then return end
	end
	-- not remembered while the bell cannot ring: the same action rings once it can (and no line is built for nothing)
	if not canSend() or not DR.BellActive() then return end
	local text = me() .. ": " .. clean(plan.title, 120)
	if text == lastPlan then return end
	-- (4.2.1) a button with only a thank-you left to send rings nobody when the driver has switched that off. It is remembered all the same:
	-- what the button does after it is new again, and rings
	lastPlan = text
	if thanksQuiet() and DR.ThanksOnly(plan) then return end
	DR.Ring(text)
end
W.Listen("DRIVE", function() if not locked() then safe(planRing) end end)

-- A call the game refused (not the bell's own).
W.Listen("BLOCKED", function(cap)
	if not cap or cap == "bell" or locked() then return end
	safe(function() DR.Ring(me() .. ": " .. W.Lf("the game blocked %s.", tostring(cap)), true) end)
end)

-- The crew changed: the alert character hears it with the next alert (or at once).
local helloDue = false
W.Listen("DRIVE_CREW", function()
	helloAt = nil
	if bellName() and not helloDue and not locked() then
		helloDue = true
		W.After(1, function()
			helloDue = false
			sendHello()
		end)
	end
end)

---------------------------------------------------------------------------
-- The alert character is not online: quiet for a while, its "No player named" line hidden
---------------------------------------------------------------------------

local notFoundPattern
local function bellNotFound(text)
	text = W.Str(text)
	if not text or not lastSentAt or GetTime() - lastSentAt > 5 or not bellName() then return false end
	if not notFoundPattern then
		local fmt = ERR_CHAT_PLAYER_NOT_FOUND_S
		if type(fmt) ~= "string" or fmt == "" then fmt = "No player named '%s' is currently playing." end
		local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
		p = p:gsub("%%%d+%%%$s", "(.+)"):gsub("%%s", "(.+)")
		notFoundPattern = "^" .. p .. "$"
	end
	local who = text:match(notFoundPattern)
	return who ~= nil and W.Key(who) == W.Key(bellName())
end

W.On("CHAT_MSG_SYSTEM", function(text)
	if not bellNotFound(text) then return end
	if not awayAt or GetTime() - awayAt >= AWAY then
		local bn = bellName()
		W.Print(W.Lf("alert character: %s is not online - quiet for %s s.", bn and W.ShowName(bn, "driver", "full") or "?", AWAY))
	end
	awayAt, helloAt, queue = GetTime(), nil, {}
end)

---------------------------------------------------------------------------
-- Alert side: hearing
---------------------------------------------------------------------------

local function known(key)
	local b = cfg()
	if not b then return false end
	for _, k in ipairs(b.team) do if key == k then return true end end
	return false
end

local STRANGER_MAX = 64 -- senders whose hint is remembered as shown
local strangerHint, strangerOrder = {}, {}
local function ignore(sender, why)
	stat.ignored = stat.ignored + 1
	if why and not strangerHint[sender] then
		strangerHint[sender] = true
		strangerOrder[#strangerOrder + 1] = sender
		if #strangerOrder > STRANGER_MAX then strangerHint[table.remove(strangerOrder, 1)] = nil end
		W.Print(W.Lf("alert character: ignored %s (%s).", W.ShowName(sender, "driver", "as"), why))
	end
end

-- (2.9.9) A hello says who its sender is, not that they are the player's own driver on the other account: only the player
-- knows. These the player has named already: a window marked "My own window", the character this account itself alerts, and
-- the captain of a window switched to "This is my alert window".
local function isOwnDriver(k)
	return call(DR.BookOwn, k) == true or call(DR.IsBellKey, k) == true
		or (DR.AlertWindow() and k ~= myKey() and call(DR.CaptainKey) == k)
end

-- In the team a version up to 2.9.8 saved, and not asked about yet?
local function isOld(key, drop)
	local old = cfg().old
	for i, k in ipairs(type(old) == "table" and old or {}) do
		if k == key then
			if drop then table.remove(old, i) end
			return true
		end
	end
	return false
end

-- What a hello says: { svc, keys, lead }, or nil when it does not name its own sender.
local function readHello(key, p)
	local svc = clean(p[3] or "", 30)
	local keys, seen, matches = {}, {}, false
	for part in tostring(p[4] or ""):gmatch("[^,]+") do
		local k = W.Key(part)
		if k and not seen[k] and #keys < 6 then
			keys[#keys + 1], seen[k] = k, true
			if key == k then matches = true end
		end
	end
	if svc == "" or not matches then return nil end
	return { svc = svc, keys = keys, lead = clean(p[5] or "", 24) }
end

-- The hello of a known window: the crew's names, and the windows it names when the player calls that one theirs.
local function learn(key, hello)
	local b = cfg()
	local added = {}
	if b.mine[key] then
		for _, k in ipairs(hello.keys) do if not known(k) then added[#added + 1] = k end end
	end
	if #b.team + #added > MAX_TEAM then
		-- too many: the windows of this hello, and of the others the ones the player named
		local kept, here = {}, {}
		for _, k in ipairs(hello.keys) do here[k] = true end
		for i = #b.team, 1, -1 do
			local k = b.team[i]
			if b.mine[k] and not here[k] then
				if #kept + #hello.keys < MAX_TEAM then table.insert(kept, 1, k) else b.mine[k] = nil end
			end
		end
		b.team, added = kept, hello.keys
	end
	for _, k in ipairs(added) do b.team[#b.team + 1] = k end
	b.service = hello.svc
	if hello.lead ~= "" then b.lead = hello.lead end
	if #added > 0 then
		local names, svc = {}, hello.svc
		for _, k in ipairs(b.team) do
			local pretty = (k:gsub("([^%s%-])([^%s%-]*)", function(x, y) return x:upper() .. y end))
			names[#names + 1] = W.ShowName(pretty, "driver", "full")
			svc = W.ShowService(svc, pretty, "driver") -- (a crew without a service name says a character's name here)
		end
		W.Print(W.Lf("alert character: this window flashes for %s (%s).", svc, table.concat(names, ", ")))
	end
end

-- The player's own window (their word, or a mark they set before): known from now on.
local function trust(key, sender, hello)
	cfg().mine[key] = true
	isOld(key, true)
	learn(key, hello or { svc = clean(W.Full(sender), 30), keys = { key }, lead = "" })
end

DR.ALERT_POPUP = "WUBER_ALERT_WINDOW"
local question -- the one being asked: { key, sender, old, up, hello, text, lead, at }
local refused, asked = {}, 0
local function notCrew()
	return W.L["not one of your crew - Settings > Driving > Alert character > Forget, then Test from a crew window, trusts a new crew"]
end

local function answer(q, yes)
	if question ~= q then return end
	question = nil
	if yes == nil then return end -- put away by something else: asked again at their next message
	if not yes then
		refused[q.key] = true
		isOld(q.key, true)
		ignore(q.sender, notCrew())
		return
	end
	trust(q.key, q.sender, q.hello)
	if q.lead and q.lead ~= "" then cfg().lead = q.lead end
	if q.text and GetTime() - q.at < SHOWN then
		stat.heard = stat.heard + 1
		DR.BellAlert(q.text)
	end
end

-- The player counts on a saved pair's alerts: its question is noticed like an alert, and so is what they send while it waits.
local function noise(q)
	if not q.old or (q.noiseAt and GetTime() - q.noiseAt < WORDS_GAP) then return end
	q.noiseAt = GetTime()
	if W.Sound and not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then W.Sound("alert") end
	if type(FlashClientIcon) == "function" then pcall(FlashClientIcon) end
end

local function showQuestion(q)
	if question ~= q or q.up then return end
	local dialogs, show = rawget(_G, "StaticPopupDialogs"), rawget(_G, "StaticPopup_Show")
	local ok, dlg
	if type(dialogs) == "table" and type(show) == "function" then
		-- (their name as the game gives it, and none of their own words)
		dialogs[DR.ALERT_POPUP] = {
			text = W.L["Alert character"] .. ": " .. W.ShowName(q.sender, "driver", "full") .. "\n\n" .. W.L["This is my alert window"],
			button1 = W.L["Yes"], button2 = W.L["No"],
			OnAccept = function() W.Safe("alert character", answer, q, true) end,
			OnCancel = function(_, _, why)
				-- (the game also comes here when it cannot show the question: in a cinematic, or with all its popups in use)
				if why == "clicked" then W.Safe("alert character", answer, q, false) else W.Safe("alert character", answer, q) end
			end,
			timeout = 0, whileDead = 1, noCancelOnReuse = 1, preferredIndex = 3, -- (no hideOnEscape: the game would count Escape as No)
		}
		ok, dlg = pcall(show, DR.ALERT_POPUP)
	end
	if not ok or dlg == nil then -- (nil: all the game's popups are in use) asked again at their next message
		question = nil
		if not q.old then asked = asked - 1 end
		return
	end
	q.up = true
	noise(q)
end

-- The question goes without an answer.
local function putAway()
	local hide = question and question.up and rawget(_G, "StaticPopup_Hide")
	question = nil
	if type(hide) == "function" then pcall(hide, DR.ALERT_POPUP) end
end

-- Asks the player whether this sender is their own driver: one question at a time, once for each sender, and what they last
-- said is kept for a Yes. Never about somebody the player hid or blocked.
local function askAbout(key, sender, hello, text, lead)
	local find = rawget(_G, "StaticPopup_FindVisible")
	if question and question.up and type(find) == "function" and not find(DR.ALERT_POPUP) then question = nil end
	if question and question.key ~= key and not question.old and isOld(key) then putAway() end -- (a saved pair goes before a new sender)
	local q = question
	if refused[key] or (q and q.key ~= key) or (W.HiddenByMe and W.HiddenByMe(key)) or call(DR.BlockEntry, key) then
		ignore(sender)
		return
	end
	local new = not q
	if new then
		q = { key = key, sender = sender, old = isOld(key) }
		if not q.old then
			if asked >= ASK_MAX then
				ignore(sender, notCrew())
				return
			end
			asked = asked + 1
		end
		question = q
	end
	q.hello = hello or q.hello
	if text then q.text, q.lead, q.at = text, lead, GetTime() end
	if not new then
		if q.up and text then noise(q) end
		return
	end
	local UI = W.UI
	if type(UI) == "table" and type(UI.WhenMayOpen) == "function" then
		UI.WhenMayOpen("alertAsk", function() showQuestion(q) end, { key = "bell", every = 1 })
	else
		showQuestion(q)
	end
end

local function heardHello(key, sender, p)
	local b = cfg()
	if not b then return end
	local hello = readHello(key, p)
	if not hello then
		ignore(sender)
		return
	end
	if isOwnDriver(key) then
		trust(key, sender, hello)
	elseif known(key) then
		learn(key, hello)
	else
		local ask = isOld(key) or isCrewKey(key)
		for _, k in ipairs(hello.keys) do if known(k) then ask = true end end
		if ask or (#b.team == 0 and not DR.AlertWindow()) then
			askAbout(key, sender, hello)
		elseif #b.team == 0 then
			ignore(sender)
		else
			ignore(sender, notCrew())
		end
	end
end

W.On("CHAT_MSG_ADDON", function(prefix, text, ch, sender)
	prefix, text, ch, sender = W.Plain(prefix), W.Plain(text), W.Plain(ch), W.Plain(sender)
	if prefix ~= PREFIX or ch ~= "WHISPER" or type(text) ~= "string" or type(sender) ~= "string" then return end
	if locked() or not cfg() then return end
	local kind = text:match("^(%u%u)~")
	if kind ~= "BH" and kind ~= "BE" then return end
	local key = W.Key(sender)
	if not key or key == myKey() then return end
	local p = W.Split(text)
	if p[2] ~= "1" then return end
	if kind == "BH" then
		heardHello(key, sender, p)
	else
		local lead = clean(p[3] or "", 24)
		if not known(key) then
			if isOld(key) and isOwnDriver(key) then
				trust(key, sender)
			else
				if isOld(key) or (question and question.key == key) then askAbout(key, sender, nil, p[4] or "", lead) else ignore(sender) end
				return
			end
		end
		stat.heard = stat.heard + 1
		if lead ~= "" then cfg().lead = lead end
		DR.BellAlert(p[4] or "")
	end
end)

---------------------------------------------------------------------------
-- Alert side: the banner and the counter
---------------------------------------------------------------------------

local banner, counter
local gen = 0
local shownAt = {}

local function edge(f, point)
	local t = f:CreateTexture(nil, "BORDER")
	t:SetColorTexture(VIOLET[1], VIOLET[2], VIOLET[3], 1)
	t:SetPoint(point .. "LEFT", f, point .. "LEFT", 0, 0)
	t:SetPoint(point .. "RIGHT", f, point .. "RIGHT", 0, 0)
	t:SetHeight(4)
	return t
end

local function font(fs, size)
	if fs.SetFont then pcall(fs.SetFont, fs, "Fonts\\FRIZQT__.TTF", size, "OUTLINE") end
end
-- (design round 1) the alert's words in Wuber's own font (T.SetFont) at the size they had, with the soft shadow of
-- text over the game world (T.WorldText). Without the theme: the game's font, as before.
-- no theme: the game's own fonts need the numbers the alert always had
local FALLBACK_PX = { display = 30, title = 20, heading = 16, caption = 10 }
local function label(f, size, weight, template, big)
	local T = W.Theme
	if T and T.SetFont and T.WorldText then
		local fs = f:CreateFontString(nil, "OVERLAY")
		if pcall(T.SetFont, fs, size, weight) then return T.WorldText(fs) end
	end
	local fs = f:CreateFontString(nil, "OVERLAY", template)
	if big then font(fs, FALLBACK_PX[size] or size) end
	return fs
end

-- A long alert wraps inside side margins; the banner grows 36 for each extra line (the text stays
-- 16 above its middle, the "Swap to" line moves down with the growth) and the counter sits under it.
local MARGIN = 24
local LINE = 28 -- the banner text's size (T.SIZE.display): a further line adds this and the line spacing (8), 36 in all
local bannerExtra = 0
-- (2.6.5) Small game windows: the banner (120 tall, more for a long alert) and the counter under it take a smaller share
-- of a short screen: at most 13% of its height there, up to their usual size on a tall screen (T.ScreenShare); never under
-- 0.8 (the text stays readable). Both at the same scale, so the counter still sits right under the banner.
local function bannerScale()
	local T = W.Theme
	local s = T and T.ScreenShare and T.ScreenShare(1, 120, { 1, 0.13 }, { 1, 0.2 })
	if not s then return 1 end
	return math.max(0.8, math.min(1, s))
end
local function fitBanner(f)
	local scale = bannerScale()
	f:SetScale(scale)
	if counter then counter:SetScale(scale) end
	local uw = UIParent and UIParent.GetWidth and W.Num(UIParent:GetWidth(), 0) or 0
	uw = uw / scale -- the banner's own units
	local fs = f.text
	-- the width the text would take on one line; a client without that call gets an estimate from the
	-- letter count (GetStringWidth is no help here: between two side points it never exceeds the room)
	local need = W.Num(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or 0
	if need <= 0 then need = #(W.Str(fs:GetText()) or "") * 15 end
	local lines = 1
	if uw > 2 * MARGIN and need and need > 0 then lines = math.max(1, math.ceil(need * 1.08 / (uw - 2 * MARGIN))) end
	-- each further line adds the text's own step: its size and line spacing (36 where it has no spacing)
	local gap = W.Num(fs.GetSpacing and fs:GetSpacing(), 0) or 0
	local extra = (gap > 0 and LINE + gap or 36) * (lines - 1)
	bannerExtra = extra
	f:SetHeight(120 + extra)
	f.sub:ClearAllPoints()
	f.sub:SetPoint("CENTER", f, "CENTER", 0, -24 - extra / 2)
end

-- The counter sits under the banner while a tall one is up, and back in its usual place once it is gone.
local function placeCounter()
	if not counter then return end
	local extra = (banner and banner:IsShown()) and bannerExtra or 0
	counter:ClearAllPoints()
	counter:SetPoint("TOP", UIParent, "TOP", 0, -126 - extra)
end

local function buildBanner()
	if banner then return banner end
	local f = CreateFrame("Button", "WuberBell", UIParent)
	banner = f
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetFrameLevel(100)
	f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
	f:SetHeight(120)
	f:EnableMouse(true)
	f:RegisterForClicks("AnyUp")
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(f)
	bg:SetColorTexture(0.05, 0.04, 0.09, 0.95)
	edge(f, "TOP")
	edge(f, "BOTTOM")
	f.text = label(f, "display", "bold", "GameFontNormalHuge", true)
	f.text:SetPoint("LEFT", f, "LEFT", MARGIN, 16)
	f.text:SetPoint("RIGHT", f, "RIGHT", -MARGIN, 16)
	f.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	f.text:SetJustifyH("CENTER")
	f.text:SetWordWrap(true)
	f.sub = label(f, "title", "medium", "GameFontHighlightLarge", true)
	f.sub:SetPoint("CENTER", f, "CENTER", 0, -24)
	f.sub:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	f.sub:SetJustifyH("CENTER")
	f.hint = label(f, "caption", "regular", "GameFontDisableSmall")
	f.hint:SetTextColor(0.5, 0.5, 0.5) -- the grey the game's small disabled font gave it
	f.hint:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)
	f.hint:SetText(W.L["Wuber - click to dismiss"])
	f:SetScript("OnClick", function() W.Safe("alert character", DR.BellDismiss) end)
	if W.Theme and W.Theme.Tip then W.Theme.Tip(f, W.L["Alert"], W.L["Click to hide this banner. The alert count stays until you click it."]) end
	f:Hide()
	return f
end

local function buildCounter()
	if counter then return counter end
	local f = CreateFrame("Button", "WuberBellCount", UIParent)
	counter = f
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetFrameLevel(99)
	f:SetSize(150, 32)
	f:SetPoint("TOP", UIParent, "TOP", 0, -126)
	f:EnableMouse(true)
	f:RegisterForClicks("AnyUp")
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(f)
	bg:SetColorTexture(0.05, 0.04, 0.09, 0.95)
	edge(f, "TOP")
	edge(f, "BOTTOM")
	f.text = label(f, "heading", "medium", "GameFontNormalLarge")
	f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	f:SetScript("OnClick", function() W.Safe("alert character", DR.BellClear) end)
	if W.Theme and W.Theme.Tip then W.Theme.Tip(f, W.L["Alerts"], W.L["Click to clear the alert count and close this box."]) end
	f:Hide()
	return f
end

local function showCount()
	local b = cfg()
	local n = b and b.count or 0
	if n <= 0 then
		if counter then counter:Hide() end
		return
	end
	local f = buildCounter()
	f:SetScale(bannerScale())
	f.text:SetText(n .. (n == 1 and " alert" or " alerts"))
	f:Show()
end

local function flash(g, step)
	if g ~= gen or not banner or not banner:IsShown() then return end
	if step >= FLASH * 4 then
		banner:SetAlpha(1)
		return
	end
	banner:SetAlpha(step % 2 == 0 and 1 or 0.35)
	W.After(0.25, function() flash(g, step + 1) end)
end

-- An alert on this (the alert character's) window.
function DR.BellAlert(text)
	local b = cfg()
	text = clean(text, 200)
	if text == "" or not b then return false end
	local t = GetTime()
	if shownAt[text] and t - shownAt[text] < SAME then return false end -- two windows, one event
	for k, at in pairs(shownAt) do if t - at >= SAME then shownAt[k] = nil end end
	shownAt[text] = t
	b.count = b.count + 1
	local f = buildBanner()
	f.text:SetText(text)
	fitBanner(f)
	f.sub:SetText(b.lead ~= "" and W.Lf("Swap to %s", b.lead) or W.L["Swap to your crew"])
	f.lastText = text
	f:SetAlpha(1)
	f:Show()
	gen = gen + 1
	local g = gen
	flash(g, 0)
	W.After(SHOWN, function() if g == gen and banner then banner:Hide() placeCounter() end end)
	showCount()
	placeCounter()
	if W.Sound and not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then W.Sound("alert") end
	if type(FlashClientIcon) == "function" then pcall(FlashClientIcon) end
	W.Print("|cfff9c53e" .. W.L["alert"] .. "|r: " .. text)
	return true
end

function DR.BellDismiss()
	gen = gen + 1
	if banner then banner:Hide() end
	placeCounter()
end

function DR.BellClear()
	local b = cfg()
	if b then b.count = 0 end
	showCount()
end

---------------------------------------------------------------------------
-- Settings: set, test, forget
---------------------------------------------------------------------------

-- Names the alert character ("" or nil: off). Returns ok, why.
function DR.BellSet(name)
	local b = cfg()
	if not b then return false, W.L["not ready"] end
	name = clean(name or "", 40)
	if name == "" or name:lower() == "off" or name:lower() == "none" then
		b.name = ""
		queue = {}
		W.Fire("SETTINGS", "bell")
		return true
	end
	local key = W.Key(name)
	if not key then return false, W.L["no such name"] end
	if key ~= myKey() and isCrewKey(key) then
		return false, W.Lf("%s is in your crew - the alert character is a character on another account", W.ShowName(name, "driver", "full"))
	end
	b.name = name
	queue, helloAt, awayAt = {}, nil, nil
	if key ~= myKey() then sendHello() end
	W.Fire("SETTINGS", "bell")
	return true
end

-- Test: from a crew window a test alert goes out; on the alert character's own window the
-- banner shows here. Returns ok, what happened.
function DR.BellTest()
	local name = bellName()
	if not name then return false, W.L["no alert character set"] end
	if W.Key(name) == myKey() then
		DR.BellAlert(W.L["Test - the alert works"])
		return true, "here"
	end
	if not canSend() then return false, W.Lf("can't reach %s right now (offline, or the game refused it)", name) end
	sendHello()
	DR.Ring("Test from " .. me() .. " - the alert works", true)
	if not canSend() then return false, W.Lf("can't reach %s right now (offline, or the game refused it)", name) end -- (2.9.15: refused just now)
	return true, "sent"
end

function DR.BellForget()
	local b = cfg()
	if not b then return false end
	b.team, b.mine, b.old, b.service, b.lead = {}, {}, nil, "", ""
	stat.ignored = 0
	strangerHint, strangerOrder = {}, {}
	refused, asked = {}, 0
	putAway()
	return true
end

function DR.AlertWindow()
	local c = call(DR.char) or (W.Char and call(W.Char))
	return type(c) == "table" and c.alertWindow == true
end

function DR.SetAlertWindow(on)
	local c = call(DR.char) or (W.Char and call(W.Char))
	if type(c) ~= "table" then return false end
	c.alertWindow = on and true or false
	W.Fire("SETTINGS", "alertWindow")
	return true
end

---------------------------------------------------------------------------
-- Login
---------------------------------------------------------------------------

W.OnLogin(function()
	if locked() then return end
	if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
	end
	local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	if type(addFilter) == "function" then
		pcall(addFilter, "CHAT_MSG_SYSTEM", function(_, _, msg)
			local ok, hide = pcall(bellNotFound, msg)
			return ok and hide == true
		end)
	end
	local setAtLogin = bellName() ~= nil
	W.After(4, function()
		if setAtLogin and bellName() and not helloAt then sendHello() end
	end)
	showCount()
end)
