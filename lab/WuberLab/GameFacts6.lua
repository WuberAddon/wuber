-- Wuber Lab (developer only, never ship): GameFacts6.lua - "Layer check" and "Who probe", two Game facts MOMENT checks.
-- Load order: after GameFacts5.lua (WuberLab.toc). New file: close the game fully and start it again once.
--
-- Why: another addon author reports two things we have not proven on our side (docs/FIELD-NOTES-WOW-FOREVER.md 14.1, 14.2):
-- that UnitPhaseReason on a party member tells "on another layer" from "same layer", and how SendWho behaves on Forever
-- (a click is needed, the filter can be a table, a 2 second limit, at most 50 rows). These two buttons let the game answer.
--
-- Both are rows of the Game facts panel (the Lab bar's "Game facts", /lab facts): a press of a panel button is a real click.
-- Answers go to WuberLabDB.facts["PHASE"] and WuberLabDB.facts["WHO"], one Lab log line each (kind "facts"), and the Lab
-- report reads them like every Game facts answer (the ids are added to G.IDS below and to FACT_IDS in lab/tools/labreport.js).
--
-- LAYER CHECK ("Layer check" button). Read only: it calls UnitPhaseReason on every other group member now, then again on
-- UNIT_PHASE, GROUP_ROSTER_UPDATE and ZONE_CHANGED_NEW_AREA (at most once a second) and every 15 s, for 5 minutes, at most
-- 40 readings. Each reading: the clock time, my zone, and per member the unit token (party1, never a name), the value
-- (a number with its Enum.PhaseReason name, "nil", "secret", or "error: text"), the member's zone and whether it is mine,
-- and UnitIsVisible. Sends nothing.
--
-- WHO PROBE ("Who probe" button, pressed three times, at least 3 s apart; the button says the step in the log):
--   step 1 (click): SendWho with the class and level filter written into the query text (c-"Warlock" 55-60);
--          6 s later, ONCE, the same call from a C_Timer (no click: expected to be blocked; the block is logged, never retried)
--   step 2 (click): SendWho with the level in the text and the class as a filter table (third argument, class id 9)
--   step 3 (click): two calls in the same click, "58-60" then "1-10": which one's rows come back says whether a second
--          call within 2 s is refused
-- After each call it waits 4 s and logs: the call's result or error, every WHO_LIST_UPDATE, C_FriendList.GetNumWhoResults
-- (rows shown and total), the rows' classes, levels and how many zones (never a name or a guild), ADDON_ACTION_BLOCKED /
-- _FORBIDDEN and UI_ERROR_MESSAGE text, how many system lines came (only a "N players total" kind of line verbatim), the
-- C_FriendList.GetWhoToUi value, and whether the game's Who window (FriendsFrame) opened by itself. The probe never opens
-- the Who window and never changes the Who setting; if the game opens it, that is logged. /who asks the server only:
-- nothing is sent to any other player.
-- No frame, event or timer at load (Wuber's own tests load the Lab on every branch): events are wired at the first press.

local _, L = ...

local G = L.GameFacts
if type(G) ~= "table" or type(G.Put) ~= "function" or type(G.IDS) ~= "table" then return end

local secret = L.IsSecret
local NOCALL = "no such call"
local S = { wired = false, phase = nil, who = { step = 0, last = nil, calls = {} }, gen = 0 }
G.LayerWho = S -- (for the offline test of the Lab)

local function gfn(name) return rawget(_G, name) end
local function tfn(tname, name)
	local t = rawget(_G, tname)
	return type(t) == "table" and t[name] or nil
end
local function say(text) if L.Say then L.Say(text) else print(text) end end
local function short(s, n) return tostring(s or ""):sub(1, n or 60) end
local function round(x) return math.floor((tonumber(x) or 0) * 10 + 0.5) / 10 end
local function pack(...) return { n = select("#", ...), ... } end

-- call(fn, ...): { n, [1..n] } or nil plus "no such call" / "error: text"
local function call(fn, ...)
	if type(fn) ~= "function" then return nil, NOCALL end
	local r = pack(pcall(fn, ...))
	if not r[1] then
		local okS, s = pcall(tostring, r[2])
		return nil, "error: " .. short(okS and s or "?", 100)
	end
	local out = { n = r.n - 1 }
	for i = 2, r.n do out[i - 1] = r[i] end
	return out
end

-- a value as it may be written down: number, boolean, short string, "nil" or "secret"
local function plainv(v)
	if secret(v) then return "secret" end
	if v == nil then return "nil" end
	local t = type(v)
	if t == "number" or t == "boolean" then return v end
	if t == "string" then return short(v, 40) end
	return t
end
local function first(fn, ...)
	local r, why = call(fn, ...)
	if not r then return why end
	return plainv(r[1])
end

local function clock()
	local d = gfn("date")
	local r = type(d) == "function" and call(d, "%H:%M:%S")
	return r and type(r[1]) == "string" and r[1] or tostring(round(L.Now()))
end

-- a map id and its name (zone names are the game's, never a player's)
local function mapOf(unit)
	local id = first(tfn("C_Map", "GetBestMapForUnit"), unit)
	if type(id) ~= "number" then return id, nil end
	local r = call(tfn("C_Map", "GetMapInfo"), id)
	local info = r and r[1]
	local name = type(info) == "table" and not secret(info.name) and type(info.name) == "string" and short(info.name, 40) or nil
	return id, name
end

local function onEvent(ev, fn) L.On(ev, function(...) if S.wired then fn(ev, ...) end end) end

---------------------------------------------------------------------------
-- Layer check: UnitPhaseReason on every other group member
---------------------------------------------------------------------------

local PHASE_CAP, PHASE_FOR, PHASE_EVERY = 40, 300, 15

local function reasonName(v)
	local en = rawget(_G, "Enum")
	local pr = type(en) == "table" and type(en.PhaseReason) == "table" and en.PhaseReason or nil
	if not pr or type(v) ~= "number" then return nil end
	for k, n in pairs(pr) do if n == v then return tostring(k) end end
	return nil
end

-- the unit tokens of the other group members (party1.. or raid1.. without me)
local function members()
	local out = {}
	local n = first(gfn("GetNumGroupMembers"))
	n = type(n) == "number" and n or 0
	if first(gfn("IsInRaid")) == true then
		for i = 1, math.min(n, 40) do
			local u = "raid" .. i
			if first(gfn("UnitIsUnit"), u, "player") ~= true then out[#out + 1] = u end
		end
	else
		for i = 1, math.min(math.max(n - 1, 0), 4) do out[#out + 1] = "party" .. i end
	end
	return out
end

local function phaseOne(unit, myMap)
	local m = { unit = unit, exists = first(gfn("UnitExists"), unit) }
	local f = gfn("UnitPhaseReason")
	if type(f) ~= "function" then
		m.reason = NOCALL
	else
		local r = pack(pcall(f, unit))
		if not r[1] then m.reason = "error: " .. short(r[2], 100)
		else
			m.reason = plainv(r[2])
			m.reasonName = reasonName(r[2])
			m.returns = r.n - 1
		end
	end
	m.visible = first(gfn("UnitIsVisible"), unit)
	m.connected = first(gfn("UnitIsConnected"), unit)
	m.map, m.zone = mapOf(unit)
	m.sameZone = type(m.map) == "number" and m.map == myMap or false
	return m
end

local function phaseLine(rec)
	local parts = {}
	for _, m in ipairs(rec.members) do
		parts[#parts + 1] = ("%s reason=%s%s zone=%s%s visible=%s"):format(m.unit, tostring(m.reason),
			m.reasonName and ("(" .. m.reasonName .. ")") or "", tostring(m.zone or m.map),
			m.sameZone and " (mine)" or "", tostring(m.visible))
	end
	if #parts == 0 then parts[1] = "no other group member" end
	return ("%s %s, me in %s: %s"):format(rec.at, rec.why, tostring(rec.myZone or rec.myMap), table.concat(parts, "; "))
end

local function phaseSample(why)
	local P = S.phase
	if not P or P.n >= PHASE_CAP or L.Now() - P.t0 > PHASE_FOR then return nil end
	if why ~= "press" and why ~= "timer" and P.lastAt and L.Now() - P.lastAt < 1 then return nil end
	P.lastAt = L.Now()
	P.n = P.n + 1
	local myMap, myZone = mapOf("player")
	local rec = { at = clock(), dt = round(L.Now() - P.t0), why = why, myMap = myMap, myZone = myZone, members = {} }
	for _, u in ipairs(members()) do rec.members[#rec.members + 1] = phaseOne(u, myMap) end
	G.Put("PHASE", phaseLine(rec), rec)
	return rec
end
G.PhaseSample = phaseSample

local function phaseTick(gen)
	if S.phase == nil or S.phase.gen ~= gen then return end
	if L.Now() - S.phase.t0 > PHASE_FOR or S.phase.n >= PHASE_CAP then
		L.Log("facts", ("PHASE: watch ended (%d readings)"):format(S.phase.n))
		S.phase = nil
		return
	end
	phaseSample("timer")
	L.After(PHASE_EVERY, function() phaseTick(gen) end)
end

---------------------------------------------------------------------------
-- Who probe
---------------------------------------------------------------------------

local WATCH, GAP, TIMER_AFTER = 4, 3, 6

local function whoShown()
	local f = rawget(_G, "FriendsFrame")
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return "no FriendsFrame" end
	local ok, v = pcall(f.IsShown, f)
	return ok and v == true
end

local function classText()
	local names = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE")
	local n = type(names) == "table" and names.WARLOCK or nil
	return (type(n) == "string" and not secret(n) and n ~= "") and n or "Warlock"
end

-- the rows that came back: counts only (never a name or a guild)
local function readRows(call1)
	local r = call(tfn("C_FriendList", "GetNumWhoResults"))
	call1.shown = r and plainv(r[1]) or "?"
	call1.total = r and plainv(r[2]) or "?"
	local classes, areas, nAreas, lo, hi = {}, {}, 0, nil, nil
	local n = type(call1.shown) == "number" and math.min(call1.shown, 60) or 0
	for i = 1, n do
		local ri = call(tfn("C_FriendList", "GetWhoInfo"), i)
		local info = ri and ri[1]
		if type(info) == "table" then
			local cls = not secret(info.filename) and type(info.filename) == "string" and info.filename or "?"
			classes[cls] = (classes[cls] or 0) + 1
			local lv = not secret(info.level) and tonumber(info.level) or nil
			if lv then lo = math.min(lo or lv, lv); hi = math.max(hi or lv, lv) end
			local a = not secret(info.area) and type(info.area) == "string" and info.area or nil
			if a and not areas[a] then areas[a] = true; nAreas = nAreas + 1 end
		end
	end
	call1.classes, call1.levels, call1.zones = classes, lo and (lo .. "-" .. hi) or "none", nAreas
end

local function callLine(c)
	local cls = {}
	for k, v in pairs(c.classes or {}) do cls[#cls + 1] = k .. " " .. v end
	table.sort(cls)
	local evs = {}
	for _, e in ipairs(c.events) do evs[#evs + 1] = e.ev .. (e.text and (" \"" .. e.text .. "\"") or "") end
	return ("step %d %s (%s, %s): %s%s; %d WHO_LIST_UPDATE; rows %s of %s; levels %s; classes %s; %s zones; who window %s->%s%s"):format(
		c.step, c.label, c.origin, c.form, c.result, #evs > 0 and ("; events: " .. table.concat(evs, "; ")) or "", c.updates,
		tostring(c.shown), tostring(c.total), tostring(c.levels), #cls > 0 and table.concat(cls, ", ") or "none", tostring(c.zones),
		tostring(c.windowBefore), tostring(c.windowAfter), c.popped and " (OPENED BY ITSELF)" or "")
end

local function finishCall(c)
	if c.updates > 0 then readRows(c)
	else c.shown, c.total, c.levels, c.classes, c.zones = "no new list", "-", "-", {}, 0 end
	c.windowAfter = whoShown()
	c.popped = c.windowBefore == false and c.windowAfter == true
	if c.pairSecond then
		-- step 3: whose rows are on the list after both calls says whether the second call (within 2 s) was taken
		local lo, hi = tostring(c.levels):match("^(%d+)%-(%d+)$")
		lo, hi = tonumber(lo), tonumber(hi)
		if lo and hi and hi <= 10 then c.verdict = "second call within 2 s ACCEPTED (the list is 1-10)"
		elseif lo and lo >= 58 then c.verdict = "second call within 2 s REFUSED (the list is still 58-60)"
		else c.verdict = "unclear (no rows, or rows of neither range)" end
		c.result = c.result .. "; " .. c.verdict
	end
	if S.who.watching == c then S.who.watching = nil end
	G.Put("WHO", callLine(c), c)
end

-- one SendWho. form "text": (query); "table": (query, origin, filter table)
local function sendWho(step, label, origin, form, query, filter)
	local W = S.who
	local c = { step = step, label = label, origin = origin, form = form, query = query, at = clock(), t = L.Now(),
		events = {}, updates = 0, windowBefore = whoShown(), whoToUi = first(tfn("C_FriendList", "GetWhoToUi")),
		sinceLast = W.last and round(L.Now() - W.last) or nil }
	W.calls[#W.calls + 1] = c
	W.watching = c -- before the call: a blocked or error event can fire inside it
	local fn = tfn("C_FriendList", "SendWho") or gfn("SendWho")
	if type(fn) ~= "function" then
		c.result = NOCALL
	else
		local r
		if form == "table" then
			local en = rawget(_G, "Enum")
			local o = type(en) == "table" and type(en.SocialWhoOrigin) == "table" and en.SocialWhoOrigin.Social or 1
			r = pack(pcall(fn, query, o, filter))
		else
			r = pack(pcall(fn, query))
		end
		if r[1] then c.result = ("returned %d values%s"):format(r.n - 1, r.n > 1 and (" (first " .. tostring(plainv(r[2])) .. ")") or "")
		else c.result = "error: " .. short(tostring(r[2]):gsub("^[^\n]-:%d+: ", ""), 100) end
	end
	W.last = L.Now()
	L.After(WATCH, function() pcall(finishCall, c) end)
	return c
end
G.SendWhoProbe = sendWho

local function onWhoEvent(ev, ...)
	local c = S.who.watching
	if not c then return end
	local e = { ev = ev, dt = round(L.Now() - c.t) }
	if ev == "WHO_LIST_UPDATE" then
		c.updates = c.updates + 1
	elseif ev == "CHAT_MSG_SYSTEM" then
		local text = ...
		c.system = (c.system or 0) + 1
		-- only a count line ("N players total") verbatim: other system lines can hold names
		if not secret(text) and type(text) == "string" and not text:find("|H", 1, true) and text:find("%d") and #text < 60
			and not text:find(":", 1, true) then e.text = short(text, 60) else return end
	else
		local a, b = ...
		local parts = {}
		for _, v in ipairs({ a, b }) do if not secret(v) and v ~= nil then parts[#parts + 1] = short(v, 60) end end
		e.text = table.concat(parts, " ")
	end
	if #c.events < 12 then c.events[#c.events + 1] = e end
end

local function wire()
	if S.wired then return end
	S.wired = true
	for _, ev in ipairs({ "UNIT_PHASE", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do
		onEvent(ev, function(e) if S.phase then phaseSample(e) end end)
	end
	for _, ev in ipairs({ "WHO_LIST_UPDATE", "CHAT_MSG_SYSTEM", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "UI_ERROR_MESSAGE" }) do
		onEvent(ev, onWhoEvent)
	end
end

---------------------------------------------------------------------------
-- The two buttons
---------------------------------------------------------------------------

function G.PhasePress()
	wire()
	if first(gfn("IsInGroup")) ~= true then
		say("Layer check: you are not in a group. Invite your second account, then press again.")
		G.Put("PHASE", clock() .. " press: not in a group", { notInGroup = true })
		return false
	end
	S.gen = S.gen + 1
	S.phase = { t0 = L.Now(), n = 0, gen = S.gen }
	local rec = phaseSample("press")
	local gen = S.gen
	L.After(PHASE_EVERY, function() phaseTick(gen) end)
	say("Layer check: reading now and for 5 minutes (move the second account across a layer and back).")
	return rec
end

function G.WhoPress()
	wire()
	local W = S.who
	if L.InCombat() then say("Who probe: leave combat first. Nothing was asked."); return false end
	if W.watching then say("Who probe: the last step is still listening; press again in a few seconds."); return false end
	if W.last and L.Now() - W.last < GAP then
		say(("Who probe: wait %d more seconds (the server's own limit would spoil the step)."):format(math.ceil(GAP - (L.Now() - W.last))))
		return false
	end
	W.step = W.step % 3 + 1
	local step = W.step
	if step == 1 then
		local q = ('c-"%s" 55-60'):format(classText())
		sendWho(1, "filter in the text", "click", "text", q)
		local token = #W.calls
		L.After(TIMER_AFTER, function()
			if #W.calls ~= token or W.watching then return end -- another press came first: no timer call, never a retry
			sendWho(1, "same text, from a timer", "timer", "text", q)
		end)
		say("Who probe step 1 of 3: class and level in the text; the same call from a timer follows in 6 s. Press again after about 12 s.")
	elseif step == 2 then
		sendWho(2, "class as a filter table", "click", "table", "55-60", { classIDs = { 9 } })
		say("Who probe step 2 of 3: level in the text, class as a table. Press again after about 5 s.")
	else
		sendWho(3, "first of two in one click", "click", "text", "58-60")
		local second = sendWho(3, "second of two in one click", "click", "text", "1-10")
		second.pairSecond = true
		say("Who probe step 3 of 3: two calls in one click. Done after 4 s; the answers are in the Lab report (WHO).")
	end
	return step
end

---------------------------------------------------------------------------
-- Eats facts: item ids (GetItemInfo), spell ids (C_Spell.GetSpellName / IsPlayerSpell / IsSpellKnown), UnitLevel, trade calls
---------------------------------------------------------------------------

local EATS_ITEMS = {
	{ kind = "water", rank = 1, id = 5350 },
	{ kind = "water", rank = 2, id = 2288 },
	{ kind = "water", rank = 3, id = 2136 },
	{ kind = "water", rank = 4, id = 3772 },
	{ kind = "water", rank = 5, id = 8077 },
	{ kind = "water", rank = 6, id = 8078 },
	{ kind = "water", rank = 7, id = 8079 },
	{ kind = "food", rank = 1, id = 5349 },
	{ kind = "food", rank = 2, id = 1113 },
	{ kind = "food", rank = 3, id = 1114 },
	{ kind = "food", rank = 4, id = 1487 },
	{ kind = "food", rank = 5, id = 8075 },
	{ kind = "food", rank = 6, id = 8076 },
	{ kind = "food", rank = 7, id = 22895 },
}

local EATS_SPELLS = {
	{ kind = "water", rank = 1, id = 5504 },
	{ kind = "water", rank = 2, id = 5505 },
	{ kind = "water", rank = 3, id = 5506 },
	{ kind = "water", rank = 4, id = 6127 },
	{ kind = "water", rank = 5, id = 10138 },
	{ kind = "water", rank = 6, id = 10139 },
	{ kind = "water", rank = 7, id = 10140 },
	{ kind = "food", rank = 1, id = 587 },
	{ kind = "food", rank = 2, id = 597 },
	{ kind = "food", rank = 3, id = 990 },
	{ kind = "food", rank = 4, id = 6129 },
	{ kind = "food", rank = 5, id = 10144 },
	{ kind = "food", rank = 6, id = 10145 },
	{ kind = "food", rank = 7, id = 28612 },
}

local function itemInfoFn()
	return tfn("C_Item", "GetItemInfo") or gfn("GetItemInfo")
end

local function playerIsMage()
	local r = call(gfn("UnitClass"), "player")
	if not r then return false end
	return plainv(r[2]) == "MAGE"
end

function G.EatsPress()
	local itemFn = itemInfoFn()
	local spellNameFn = tfn("C_Spell", "GetSpellName")
	local playerSpellFn = gfn("IsPlayerSpell")
	local spellKnownFn = gfn("IsSpellKnown")
	local isMage = playerIsMage()

	local items, gotItems, missingItems = {}, 0, 0
	for _, spec in ipairs(EATS_ITEMS) do
		local row = { id = spec.id, kind = spec.kind, rank = spec.rank }
		local r, why = call(itemFn, spec.id)
		if not r then
			row.name = why
			missingItems = missingItems + 1
		elseif r[1] == nil then
			row.name = "nil"
			missingItems = missingItems + 1
		else
			row.name = plainv(r[1])
			row.level = plainv(r[5])
			row.stack = plainv(r[8])
			gotItems = gotItems + 1
		end
		items[#items + 1] = row
	end

	local spells, gotSpells = {}, 0
	for _, spec in ipairs(EATS_SPELLS) do
		local name = first(spellNameFn, spec.id)
		local row = { id = spec.id, kind = spec.kind, rank = spec.rank, name = name }
		if type(name) == "string" and name ~= "nil" and name ~= NOCALL and not name:find("^error: ") then
			gotSpells = gotSpells + 1
		end
		if isMage then
			row.playerSpell = first(playerSpellFn, spec.id)
			row.spellKnown = first(spellKnownFn, spec.id)
		end
		spells[#spells + 1] = row
	end

	local level = first(gfn("UnitLevel"), "player")
	local tradeInfo = type(gfn("GetTradeTargetItemInfo")) == "function"
	local tradeLink = type(gfn("GetTradeTargetItemLink")) == "function"
	local pressAgain = missingItems > 0

	local rec = {
		at = clock(),
		items = items,
		spells = spells,
		level = level,
		isMage = isMage,
		tradeTargetItemInfo = tradeInfo,
		tradeTargetItemLink = tradeLink,
		pressAgain = pressAgain,
	}

	local line = string.format(
		"%sitems=%d/14 spells=%d/14 level=%s mage=%s tradeInfo=%s tradeLink=%s",
		pressAgain and "press again: " or "",
		gotItems, gotSpells, tostring(level), isMage and "yes" or "no",
		tradeInfo and "yes" or "no", tradeLink and "yes" or "no"
	)
	G.Put("EATS", line, rec)
	say("Eats facts: " .. line)
	return rec
end

---------------------------------------------------------------------------
-- Scroll facts: Scroll of Liminal Passage (item 213548), tooltip scan, IsResting, UninviteUnit
---------------------------------------------------------------------------

local SCROLL_ITEM_ID = 213548

local function scanScrollTooltip(itemId)
	if not S.scanTip then
		local cf = gfn("CreateFrame")
		if type(cf) ~= "function" then return {}, nil, nil, {} end
		local ok, tip = pcall(cf, "GameTooltip", "WuberLabScrollScanTip", nil, "GameTooltipTemplate")
		if not ok or type(tip) ~= "table" then
			ok, tip = pcall(cf, "GameTooltip", "WuberLabScrollScanTip", nil)
		end
		if not ok or type(tip) ~= "table" then return {}, nil, nil, {} end
		S.scanTip = tip
	end
	local tip = S.scanTip
	local owner = gfn("WorldFrame") or gfn("UIParent")
	if owner and type(tip.SetOwner) == "function" then pcall(tip.SetOwner, tip, owner, "ANCHOR_NONE") end
	if type(tip.ClearLines) == "function" then pcall(tip.ClearLines, tip) end
	if type(tip.SetItemByID) == "function" then
		pcall(tip.SetItemByID, tip, itemId)
	elseif type(tip.SetHyperlink) == "function" then
		pcall(tip.SetHyperlink, tip, "item:" .. tostring(itemId))
	end

	local lines = {}
	local nr = type(tip.NumLines) == "function" and call(tip.NumLines, tip)
	local count = nr and type(nr[1]) == "number" and math.min(nr[1], 20) or 0
	for i = 1, count do
		local fs = gfn("WuberLabScrollScanTipTextLeft" .. i)
		local txt = type(fs) == "table" and type(fs.GetText) == "function" and first(fs.GetText, fs) or nil
		if type(txt) == "string" and txt ~= "" and txt ~= "nil" and txt ~= NOCALL then
			lines[#lines + 1] = short(txt, 120)
		end
	end
	if #lines == 0 and type(tip.GetLines) == "function" then
		local gr = call(tip.GetLines, tip)
		if gr and type(gr[1]) == "table" then
			for _, raw in ipairs(gr[1]) do
				local txt = plainv(raw)
				if type(txt) == "string" and txt ~= "" and txt ~= "nil" and #lines < 20 then
					lines[#lines + 1] = short(txt, 120)
				end
			end
		end
	end
	if #lines == 0 then
		local info = call(tfn("C_TooltipInfo", "GetItemByID"), itemId)
		if info and type(info[1]) == "table" and type(info[1].lines) == "table" then
			for _, row in ipairs(info[1].lines) do
				local txt = type(row) == "table" and plainv(row.leftText) or nil
				if type(txt) == "string" and txt ~= "" and txt ~= "nil" and #lines < 20 then
					lines[#lines + 1] = short(txt, 120)
				end
			end
		end
	end
	if type(tip.Hide) == "function" then pcall(tip.Hide, tip) end

	local castTime, cooldownText, requires = nil, nil, {}
	for _, txt in ipairs(lines) do
		local lo = txt:lower()
		if not castTime and (lo:find("cast", 1, true) or lo:find("instant", 1, true)) then
			castTime = txt
		end
		if not cooldownText and lo:find("cooldown", 1, true) then
			cooldownText = txt
		end
		if txt:find("[Rr]equires") then
			requires[#requires + 1] = txt
		end
	end
	return lines, castTime, cooldownText, requires
end

function G.ScrollPress()
	local ir, iwhy = call(itemInfoFn(), SCROLL_ITEM_ID)
	local pressAgain = (not ir) or (ir[1] == nil)
	local name = ir and plainv(ir[1]) or iwhy
	local level = ir and plainv(ir[5]) or "nil"
	local stack = ir and plainv(ir[8]) or "nil"

	local spFn = tfn("C_Item", "GetItemSpell") or gfn("GetItemSpell")
	local sr, swhy = call(spFn, SCROLL_ITEM_ID)
	local spellName = sr and plainv(sr[1]) or swhy
	local spellId = sr and plainv(sr[2]) or "nil"

	local count = first(tfn("C_Item", "GetItemCount") or gfn("GetItemCount"), SCROLL_ITEM_ID)
	local cdFn = tfn("C_Item", "GetItemCooldown") or gfn("GetItemCooldown")
	local cdr, cdwhy = call(cdFn, SCROLL_ITEM_ID)
	local cdStart = cdr and plainv(cdr[1]) or cdwhy
	local cdDur = cdr and plainv(cdr[2]) or "nil"
	local cdEnable = cdr and plainv(cdr[3]) or "nil"

	local tipLines, castTime, cooldownText, requires = scanScrollTooltip(SCROLL_ITEM_ID)
	local resting = first(gfn("IsResting"))
	local uninviteUnit = type(gfn("UninviteUnit")) == "function"
	local partyInfoUninvite = type(tfn("C_PartyInfo", "UninviteUnit")) == "function"
	local secFn = gfn("issecurevariable")
	local uninviteSecure = type(secFn) == "function" and first(secFn, _G, "UninviteUnit") or nil

	local rec = {
		at = clock(),
		itemId = SCROLL_ITEM_ID,
		name = name,
		level = level,
		stack = stack,
		spellName = spellName,
		spellId = spellId,
		count = count,
		cooldownStart = cdStart,
		cooldownDuration = cdDur,
		cooldownEnable = cdEnable,
		tooltipLines = tipLines,
		castTime = castTime,
		cooldownText = cooldownText,
		requires = requires,
		resting = resting,
		uninviteUnit = uninviteUnit,
		partyInfoUninvite = partyInfoUninvite,
		uninviteSecure = uninviteSecure,
		pressAgain = pressAgain,
	}

	local line = string.format(
		"%sname=%s spell=%s(%s) count=%s resting=%s uninvite=%s/%s",
		pressAgain and "press again: " or "",
		tostring(name), tostring(spellName), tostring(spellId),
		tostring(count), tostring(resting),
		uninviteUnit and "yes" or "no", partyInfoUninvite and "yes" or "no"
	)
	G.Put("SCROLL", line, rec)
	say("Scroll facts: " .. line)
	return rec
end

-- four rows in the Game facts panel, before "Show the answers"
if type(G.PANEL) == "table" then
	local rows = {
		{ "Layer check", "In a group with your second account. Reads UnitPhaseReason on every group member now and for 5 minutes, with the time and each member's zone. Sends nothing.", function() G.PhasePress() end },
		{ "Who probe", "Out of combat. Press three times, about 12 s and 5 s apart: /who with the filter in the text, as a table, and twice in one click (plus once from a timer). Never opens the Who window; sends nothing to anyone.", function() G.WhoPress() end },
		{ "Eats facts", "Any character (and on a Mage too). Reads the 14 conjured food/water item ids, the 14 Mage spell ids, UnitLevel, and trade target calls. Press twice if it says press again. Sends nothing.", function() G.EatsPress() end },
		{ "Scroll facts", "Any character (and on a Mage holding a Scroll of Liminal Passage if you have one). Reads item 213548 info, spell, count, cooldown, tooltip lines, IsResting, and UninviteUnit availability. Press twice if it says press again. Sends nothing.", function() G.ScrollPress() end },
	}
	local at = #G.PANEL + 1
	for i, row in ipairs(G.PANEL) do if row[1] == "Show the answers" then at = i break end end
	for i, row in ipairs(rows) do table.insert(G.PANEL, at + i - 1, row) end
end

for _, row in ipairs({
	{ "PHASE", "Layer check (UnitPhaseReason)", "moment", "not pressed yet (group with your second account)" },
	{ "WHO", "Who probe (SendWho)", "moment", "not pressed yet (press Who probe three times)" },
	{ "EATS", "Eats facts (food, water, spells)", "moment", "not pressed yet (press twice on any character; once on a Mage too)" },
	{ "SCROLL", "Scroll facts (Scroll of Liminal Passage)", "moment", "not pressed yet (press once on any character; once on a Mage holding a scroll too)" },
}) do G.IDS[#G.IDS + 1] = row end
