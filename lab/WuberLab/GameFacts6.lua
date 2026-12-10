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

	local function tipText(raw)
		if secret(raw) then return "secret" end
		if type(raw) == "string" and raw ~= "" then return short(raw, 120) end
		return nil
	end

	local lines = {}
	local nr = type(tip.NumLines) == "function" and call(tip.NumLines, tip)
	local count = nr and type(nr[1]) == "number" and math.min(nr[1], 20) or 0
	for i = 1, count do
		local fs = gfn("WuberLabScrollScanTipTextLeft" .. i)
		local r = type(fs) == "table" and type(fs.GetText) == "function" and call(fs.GetText, fs)
		local txt = r and tipText(r[1]) or nil
		if txt then lines[#lines + 1] = txt end
	end
	if #lines == 0 and type(tip.GetLines) == "function" then
		local gr = call(tip.GetLines, tip)
		if gr and type(gr[1]) == "table" then
			for _, raw in ipairs(gr[1]) do
				local txt = tipText(raw)
				if txt and #lines < 20 then lines[#lines + 1] = txt end
			end
		end
	end
	if #lines == 0 then
		local info = call(tfn("C_TooltipInfo", "GetItemByID"), itemId)
		if info and type(info[1]) == "table" and type(info[1].lines) == "table" then
			for _, row in ipairs(info[1].lines) do
				local txt = type(row) == "table" and tipText(row.leftText) or nil
				if txt and #lines < 20 then lines[#lines + 1] = txt end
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

---------------------------------------------------------------------------
-- 2.6.2 facts: QUEST, HEARTH, TAXI, DOCK, PITCH
---------------------------------------------------------------------------

do
	local HEARTH_ID = 6948
	local COIN_SOUND_ID = 120
	local LADDER_SOUND_IDS = { 856, 841, 850, 851, 3175, 5274, 8960, 8959 }

	local function wuberPlaceSet()
		local W = rawget(_G, "Wuber")
		local set = {}
		local loaded = type(W) == "table" and type(W.PLACES) == "table"
		if loaded then
			for _, p in ipairs(W.PLACES) do
				if type(p) == "table" then
					if type(p.name) == "string" then set[p.name] = true end
					if type(p.zone) == "string" then set[p.zone] = true end
				end
			end
		end
		return set, W, loaded
	end

	local function wuberFlightPlaceSet(W)
		local set = {}
		if type(W) == "table" and type(W.TAXI) == "table" and type(W.TAXI.nodes) == "table" then
			for _, node in pairs(W.TAXI.nodes) do
				if type(node) == "table" and type(node[1]) == "string" then
					local head = (node[1]:match("^([^,]+)") or node[1]):gsub("%s+$", "")
					if head ~= "" then set[head] = true end
				end
			end
		end
		return set
	end

	local function readQuestCQL(places)
		local nfn = tfn("C_QuestLog", "GetNumQuestLogEntries")
		local ifn = tfn("C_QuestLog", "GetInfo")
		if type(nfn) ~= "function" or type(ifn) ~= "function" then return { error = NOCALL } end
		local nr, nwhy = call(nfn)
		if not nr then return { error = nwhy } end
		local entries, numQuests = plainv(nr[1]), plainv(nr[2])
		local headers, quests, complete, headerList = 0, 0, 0, {}
		if type(entries) == "number" then
			for i = 1, math.min(entries, 200) do
				local ir = call(ifn, i)
				local info = ir and ir[1]
				if not secret(info) and type(info) == "table" then
					if plainv(info.isHeader) == true then
						headers = headers + 1
						local hname = plainv(info.title)
						local matched = type(hname) == "string" and places[hname] == true or false
						headerList[#headerList + 1] = { name = hname, matchesPlace = matched }
					else
						quests = quests + 1
						local comp = plainv(info.isComplete)
						if comp == true or comp == 1 then complete = complete + 1 end
					end
				end
			end
		end
		return {
			entries = entries,
			numQuests = numQuests,
			headers = headers,
			quests = quests,
			complete = complete,
			headerList = headerList,
		}
	end

	local function readQuestClassic(places)
		local nfn = gfn("GetNumQuestLogEntries")
		local qfn = gfn("GetQuestLogTitle")
		if type(nfn) ~= "function" or type(qfn) ~= "function" then return { error = NOCALL } end
		local nr, nwhy = call(nfn)
		if not nr then return { error = nwhy } end
		local entries, numQuests = plainv(nr[1]), plainv(nr[2])
		local headers, quests, complete, headerList = 0, 0, 0, {}
		if type(entries) == "number" then
			for i = 1, math.min(entries, 200) do
				local qr = call(qfn, i)
				if qr then
					if plainv(qr[4]) == true then
						headers = headers + 1
						local hname = plainv(qr[1])
						local matched = type(hname) == "string" and places[hname] == true or false
						headerList[#headerList + 1] = { name = hname, matchesPlace = matched }
					else
						quests = quests + 1
						local comp = plainv(qr[6])
						if comp == 1 or comp == true then complete = complete + 1 end
					end
				end
			end
		end
		return {
			entries = entries,
			numQuests = numQuests,
			headers = headers,
			quests = quests,
			complete = complete,
			headerList = headerList,
		}
	end

	local function readCooldown(fn, itemId)
		local r, why = call(fn, itemId)
		if not r then return { error = why } end
		return { start = plainv(r[1]), duration = plainv(r[2]), enable = plainv(r[3]) }
	end

	local function readLastTooltipLine(tip)
		local last = nil
		local nr = type(tip.NumLines) == "function" and call(tip.NumLines, tip)
		local count = nr and type(nr[1]) == "number" and math.min(nr[1], 30) or 0
		local nameR = type(tip.GetName) == "function" and call(tip.GetName, tip)
		local tipName = nameR and type(nameR[1]) == "string" and nameR[1] or nil
		if count > 0 and tipName then
			local fs = gfn(tipName .. "TextLeft" .. count)
			local tr = type(fs) == "table" and type(fs.GetText) == "function" and call(fs.GetText, fs)
			if tr and not secret(tr[1]) and type(tr[1]) == "string" then last = short(tr[1], 120) end
		end
		if not last and type(tip.GetLines) == "function" then
			local gr = call(tip.GetLines, tip)
			if gr and type(gr[1]) == "table" and #gr[1] > 0 then
				local raw = gr[1][#gr[1]]
				if secret(raw) then last = "secret" elseif type(raw) == "string" then last = short(raw, 120) end
			end
		end
		return last
	end

	local function extractTooltipItemId(tip, data)
		if type(data) == "table" and not secret(data.id) and data.id ~= nil then
			return plainv(data.id)
		end
		if type(tip) == "table" and type(tip.GetItem) == "function" then
			local ir = call(tip.GetItem, tip)
			if ir and not secret(ir[2]) and type(ir[2]) == "string" then
				local id = ir[2]:match("item:(%d+)")
				if id then return tonumber(id) end
			end
		end
		return nil
	end

	local function onItemTooltip(tip, data)
		if not S.hearthUntil or L.Now() > S.hearthUntil then return end
		if type(tip) ~= "table" then return end
		local itemId = extractTooltipItemId(tip, data)
		if type(tip.AddLine) == "function" then
			pcall(tip.AddLine, tip, "Wuber Lab: tooltip line")
		end
		local lastLine = readLastTooltipLine(tip)
		local added = (lastLine == "Wuber Lab: tooltip line")
		if type(S.hearthLast) == "table" then
			S.hearthLast.tooltipLineAdded = added
			S.hearthLast.tooltipLastLine = lastLine
			S.hearthLast.tooltipItemId = itemId
			local line = string.format(
				"bind=%s count=%s path=%s tipAdded=%s item=%s",
				tostring(S.hearthLast.bindLocation), tostring(S.hearthLast.count),
				tostring(S.hearthLast.tooltipPath), added and "yes" or "no",
				tostring(itemId)
			)
			G.Put("HEARTH", line, S.hearthLast)
			say("Hearth tooltip: " .. line)
		end
	end

	local function ensureItemTooltipHook()
		local tdp = gfn("TooltipDataProcessor")
		local enumTdp = tfn("Enum", "TooltipDataType")
		local itemType = type(enumTdp) == "table" and enumTdp.Item or nil
		local path = "none"
		if type(tdp) == "table" and type(tdp.AddTooltipPostCall) == "function" and itemType ~= nil then
			path = "TooltipDataProcessor"
			if S.hearthHooked ~= path then
				if pcall(tdp.AddTooltipPostCall, itemType, onItemTooltip) then
					S.hearthHooked = path
				end
			end
		else
			local gt = gfn("GameTooltip")
			if type(gt) == "table" and type(gt.HookScript) == "function" then
				path = "GameTooltip.OnTooltipSetItem"
				if S.hearthHooked ~= path then
					if pcall(gt.HookScript, gt, "OnTooltipSetItem", onItemTooltip) then
						S.hearthHooked = path
					end
				end
			end
		end
		return path
	end

	local function fmtQuestSide(q)
		if q.error then return q.error end
		return string.format("%s/%s/%s/%s", tostring(q.entries), tostring(q.headers), tostring(q.quests), tostring(q.complete))
	end

	function G.Facts262Press()
		local places, _, wuberLoaded = wuberPlaceSet()
		local cql = readQuestCQL(places)
		local classic = readQuestClassic(places)
		local qrec = {
			at = clock(),
			wuberLoaded = wuberLoaded,
			cql = cql,
			classic = classic,
		}
		local qline = string.format("cql=%s classic=%s wuber=%s", fmtQuestSide(cql), fmtQuestSide(classic), wuberLoaded and "yes" or "no")
		G.Put("QUEST", qline, qrec)

		local bindLocation = first(gfn("GetBindLocation"))
		local ir, iwhy = call(itemInfoFn(), HEARTH_ID)
		local pressAgain = (not ir) or (ir[1] == nil)
		local hname = ir and plainv(ir[1]) or iwhy
		local count = first(tfn("C_Item", "GetItemCount") or gfn("GetItemCount"), HEARTH_ID)
		local cItemCd = readCooldown(tfn("C_Item", "GetItemCooldown"), HEARTH_ID)
		local globalCd = readCooldown(gfn("GetItemCooldown"), HEARTH_ID)
		local tooltipPath = ensureItemTooltipHook()
		S.hearthUntil = L.Now() + 30

		local hrec = {
			at = clock(),
			itemId = HEARTH_ID,
			name = hname,
			count = count,
			bindLocation = bindLocation,
			cItemCd = cItemCd,
			globalCd = globalCd,
			tooltipPath = tooltipPath,
			tooltipLineAdded = false,
			pressAgain = pressAgain,
		}
		S.hearthLast = hrec
		local hline = string.format(
			"%sbind=%s name=%s count=%s path=%s",
			pressAgain and "press again: " or "",
			tostring(bindLocation), tostring(hname), tostring(count), tostring(tooltipPath)
		)
		G.Put("HEARTH", hline, hrec)
		say("2.6.2 facts: Hover your Hearthstone now (30s)" .. (pressAgain and " (press again in 5s)" or ""))
		return { quest = qrec, hearth = hrec }
	end

	function G.Flight262Press()
		local places, W = wuberPlaceSet()
		local flightPlaces = wuberFlightPlaceSet(W)
		local n = first(gfn("NumTaxiNodes"))
		local nodes, seen = {}, {}
		if type(n) == "number" and n > 0 then
			for i = 1, math.min(n, 200) do
				local rawName = first(gfn("TaxiNodeName"), i)
				local nodeType = first(gfn("TaxiNodeGetType"), i)
				local placeName = type(rawName) == "string" and (rawName:match("^([^,]+)") or rawName):gsub("%s+$", "") or nil
				local isWuber = (placeName ~= nil and places[placeName] == true) or false
				if placeName then seen[placeName] = true end
				nodes[#nodes + 1] = {
					index = i,
					name = rawName,
					type = nodeType,
					placeName = placeName,
					isWuberPlace = isWuber,
				}
			end
		end
		local missingFlightPlaces = 0
		for pname in pairs(flightPlaces) do
			if not seen[pname] then missingFlightPlaces = missingFlightPlaces + 1 end
		end
		local trec = {
			at = clock(),
			numNodes = n,
			nodes = nodes,
			missingFlightPlaces = missingFlightPlaces,
		}
		local tline = string.format("nodes=%s missing=%d", tostring(n), missingFlightPlaces)
		G.Put("TAXI", tline, trec)

		local mapId, mapName = mapOf("player")
		local x, y = "nil", "nil"
		if type(mapId) == "number" then
			local pr = call(tfn("C_Map", "GetPlayerMapPosition"), mapId, "player")
			local pos = pr and pr[1]
			if not secret(pos) and type(pos) == "table" then
				if type(pos.GetXY) == "function" then
					local xyr = call(pos.GetXY, pos)
					if xyr then x, y = plainv(xyr[1]), plainv(xyr[2]) end
				else
					x, y = plainv(pos.x), plainv(pos.y)
				end
			elseif secret(pos) then
				x, y = "secret", "secret"
			end
		end
		local zone = first(gfn("GetZoneText"))
		local subzone = first(gfn("GetSubZoneText"))
		local drec = {
			at = clock(),
			mapId = mapId,
			mapName = mapName,
			x = x,
			y = y,
			zone = zone,
			subzone = subzone,
		}
		local dline = string.format("map=%s(%s) xy=%s,%s zone=%s/%s", tostring(mapId), tostring(mapName), tostring(x), tostring(y), tostring(zone), tostring(subzone))
		G.Put("DOCK", dline, drec)
		say("Flight facts: " .. tline .. " | " .. dline)
		return { taxi = trec, dock = drec }
	end

	local function ensureSoundPrompt()
		if S.soundPrompt then return S.soundPrompt end
		local cf = gfn("CreateFrame")
		if type(cf) ~= "function" then return nil end
		local ok, f = pcall(cf, "Frame", "WuberLabSoundPrompt", gfn("UIParent"))
		if not ok or type(f) ~= "table" then return nil end
		pcall(f.SetSize, f, 260, 76)
		pcall(f.SetPoint, f, "CENTER", gfn("UIParent"), "CENTER", 0, 120)
		pcall(f.SetFrameStrata, f, "DIALOG")
		local function makeBtn(gname, label, xOff, rising)
			local bOk, b = pcall(cf, "Button", gname, f, "UIPanelButtonTemplate")
			if not bOk or type(b) ~= "table" then
				bOk, b = pcall(cf, "Button", gname, f)
			end
			if not bOk or type(b) ~= "table" then return end
			pcall(b.SetSize, b, 110, 26)
			pcall(b.SetPoint, b, "BOTTOMLEFT", f, "BOTTOMLEFT", xOff, 12)
			if type(b.SetText) == "function" then pcall(b.SetText, b, label) end
			if type(b.SetScript) == "function" then
				pcall(b.SetScript, b, "OnClick", function() G.SoundTestPick(rising) end)
			end
		end
		makeBtn("WuberLabSoundRising", "Rising", 14, true)
		makeBtn("WuberLabSoundNotRising", "Not rising", 136, false)
		S.soundPrompt = f
		return f
	end

	local function detectPitchCalls()
		local calls = {}
		for _, spec in ipairs({
			{ "SetSoundPitch", gfn("SetSoundPitch") },
			{ "C_Sound.SetSoundPitch", tfn("C_Sound", "SetSoundPitch") },
			{ "C_Sound.GetSoundScaledVolume", tfn("C_Sound", "GetSoundScaledVolume") },
			{ "C_Sound.PlaySound", tfn("C_Sound", "PlaySound") },
		}) do
			if type(spec[2]) == "function" then calls[#calls + 1] = spec[1] end
		end
		return calls
	end

	function G.SoundTestPick(rising)
		local pick = rising and "rising" or "not rising"
		local rec = type(S.soundLast) == "table" and S.soundLast or {
			at = clock(),
			pitchCalls = detectPitchCalls(),
			ladder = LADDER_SOUND_IDS,
		}
		rec.at = clock()
		rec.pick = pick
		S.soundLast = rec
		local line = string.format("pitchCalls=%d pick=%s", #rec.pitchCalls, pick)
		G.Put("PITCH", line, rec)
		if S.soundPrompt and type(S.soundPrompt.Hide) == "function" then pcall(S.soundPrompt.Hide, S.soundPrompt) end
		say("Sound test: saved \"" .. pick .. "\".")
		return rec
	end

	function G.SoundTestPress()
		S.soundGen = (S.soundGen or 0) + 1
		local gen = S.soundGen
		local pitchCalls = detectPitchCalls()
		local pitchFn = tfn("C_Sound", "SetSoundPitch") or gfn("SetSoundPitch")
		local pitchTry
		if type(pitchFn) == "function" then
			local _, why = call(pitchFn, 1.2)
			pitchTry = why or "ok"
		else
			pitchTry = NOCALL
		end
		local playFn = gfn("PlaySound")
		local coinRes = call(playFn, COIN_SOUND_ID)
		for i, sid in ipairs(LADDER_SOUND_IDS) do
			L.After(i, function()
				if S.soundGen ~= gen then return end
				local pfn = gfn("PlaySound")
				if type(pfn) == "function" then pcall(pfn, sid) end
			end)
		end
		local f = ensureSoundPrompt()
		if f and type(f.Show) == "function" then pcall(f.Show, f) end
		local rec = {
			at = clock(),
			pitchCalls = pitchCalls,
			pitchTry = pitchTry or "ok",
			coinSound = COIN_SOUND_ID,
			coinOk = coinRes ~= nil,
			ladder = LADDER_SOUND_IDS,
			pick = "pending",
		}
		S.soundLast = rec
		local line = string.format("pitchCalls=%d pick=pending", #pitchCalls)
		G.Put("PITCH", line, rec)
		say("Sound test: listening to 8 sounds; press Rising or Not rising.")
		return rec
	end

	local LEAD_SOUND_ID = 278769
	function G.LeadSoundPress()
		local res = call(gfn("PlaySound"), LEAD_SOUND_ID, "Master")
		local will, handle
		if not res then
			will, handle = "error", "none"
		else
			will = res[1] and "yes" or "no"
			handle = (type(res[2]) == "number") and tostring(res[2]) or "none"
		end
		local rec = {
			at = clock(),
			id = LEAD_SOUND_ID,
			channel = "Master",
			will = will,
			handle = handle,
		}
		local line = string.format("id=%d will=%s handle=%s", LEAD_SOUND_ID, will, handle)
		G.Put("LEADSOUND", line, rec)
		say("Lead sound: " .. line)
		return rec
	end
end

---------------------------------------------------------------------------
-- 2.6.2 Link test: LINK (local [Book] link, click hooks, 5-min channel filter)
---------------------------------------------------------------------------

do
	local LINK_DURATION = 300
	local LT = {
		wired = false,
		eventsWired = false,
		hookSetItemRef = false,
		hookHyperlink = false,
		hookEventReg = false,
		gen = 0,
		active = false,
		last = nil,
		filterFn = nil,
	}
	G.LinkTest = LT

	local function isBookLink(v)
		if secret(v) or type(v) ~= "string" then return false end
		return v == "wuberlab:book" or v == "addon:wuberlab:book" or v:find("wuberlab:book", 1, true) ~= nil
	end

	local function updateLinkRec(rec)
		local blockedN = #rec.blocked
		local errN = #rec.linkErrors
		if rec.clicked == true and rec.firedCombat >= 1 and blockedN == 0 and errN == 0 then
			rec.proven = true
			rec.status = "PROVEN"
		elseif blockedN > 0 or errN > 0 then
			rec.proven = false
			rec.status = "REFUSED"
		else
			rec.proven = false
			rec.status = "NOT RUN"
		end
	end

	local function linkLine(rec)
		local hooks = {}
		if rec.hooks.setItemRef then hooks[#hooks + 1] = "SetItemRef" end
		if rec.hooks.eventRegistry then hooks[#hooks + 1] = "EventRegistry" end
		if rec.hooks.onHyperlinkShow then hooks[#hooks + 1] = "OnHyperlinkShow" end
		local hookStr = #hooks > 0 and table.concat(hooks, ",") or "none"
		return string.format(
			"status=%s clicked=%s fired=%d/%d blocked=%d err=%d hooks=%s",
			rec.status,
			rec.clicked and "yes" or "no",
			rec.firedTotal,
			rec.firedCombat,
			#rec.blocked,
			#rec.linkErrors,
			hookStr
		)
	end

	local function onLinkClick(hookName, ...)
		local rec = LT.last
		if not rec or not LT.active then return end
		for i = 1, select("#", ...) do
			local a = select(i, ...)
			if isBookLink(a) then
				rec.clicked = true
				rec.hooks[hookName] = true
				updateLinkRec(rec)
				G.Put("LINK", linkLine(rec), rec)
				say("Link test: click received via " .. hookName)
				break
			end
		end
	end

	local function onLinkBlocked(ev, ...)
		local rec = LT.last
		if not rec or not LT.active then return end
		local a, b = ...
		local parts = {}
		if not secret(ev) and ev ~= nil then parts[#parts + 1] = short(ev, 40) end
		if not secret(a) and a ~= nil then parts[#parts + 1] = short(a, 40) end
		if not secret(b) and b ~= nil then parts[#parts + 1] = short(b, 40) end
		if #rec.blocked < 20 then rec.blocked[#rec.blocked + 1] = table.concat(parts, " ") end
		updateLinkRec(rec)
		G.Put("LINK", linkLine(rec), rec)
	end

	local function wireLink()
		LT.wired = true
		if not LT.eventsWired then
			LT.eventsWired = true
			L.On("ADDON_ACTION_BLOCKED", function(...) onLinkBlocked("ADDON_ACTION_BLOCKED", ...) end)
			L.On("ADDON_ACTION_FORBIDDEN", function(...) onLinkBlocked("ADDON_ACTION_FORBIDDEN", ...) end)
			if type(L.signalFns) == "table" then
				L.signalFns[#L.signalFns + 1] = function(name, info)
					local rec = LT.last
					if not rec or not LT.active then return end
					if name == "lua_error" then
						local msg = (not secret(info) and info ~= nil) and short(info, 100) or "secret"
						if #rec.linkErrors < 20 then rec.linkErrors[#rec.linkErrors + 1] = msg end
						updateLinkRec(rec)
						G.Put("LINK", linkLine(rec), rec)
					end
				end
			end
		end
		local hsf = gfn("hooksecurefunc")
		if type(hsf) == "function" then
			if not LT.hookSetItemRef then
				if pcall(hsf, "SetItemRef", function(link, text) onLinkClick("setItemRef", link, text) end) then
					LT.hookSetItemRef = true
				end
			end
			if not LT.hookHyperlink then
				if pcall(hsf, "ChatFrame_OnHyperlinkShow", function(_, link, text) onLinkClick("onHyperlinkShow", link, text) end) then
					LT.hookHyperlink = true
				end
			end
		end
		local er = gfn("EventRegistry")
		if not LT.hookEventReg and type(er) == "table" and type(er.RegisterCallback) == "function" then
			if pcall(er.RegisterCallback, er, "SetItemRef", function(_, link, text) onLinkClick("eventRegistry", link, text) end, LT) then
				LT.hookEventReg = true
			end
		end
	end

	local function removeChannelFilter(fn)
		if type(fn) ~= "function" then return end
		local rm = gfn("ChatFrame_RemoveMessageEventFilter") or tfn("ChatFrameUtil", "RemoveMessageEventFilter")
		if type(rm) == "function" then pcall(rm, "CHAT_MSG_CHANNEL", fn) end
	end

	function G.LinkTestPress()
		wireLink()
		if LT.filterFn then
			removeChannelFilter(LT.filterFn)
			LT.filterFn = nil
		end
		LT.gen = LT.gen + 1
		local gen = LT.gen

		local rec = {
			at = clock(),
			status = "NOT RUN",
			proven = false,
			printed = false,
			addonLinkPrinted = false,
			printError = nil,
			clicked = false,
			hooks = { setItemRef = false, eventRegistry = false, onHyperlinkShow = false },
			linkErrors = {},
			blocked = {},
			filterRegistered = false,
			filterRemoved = false,
			filterError = nil,
			firedTotal = 0,
			firedCombat = 0,
		}
		LT.last = rec
		LT.active = true

		local dcf = gfn("DEFAULT_CHAT_FRAME")
		local addMsg = type(dcf) == "table" and dcf.AddMessage or nil
		if type(addMsg) == "function" then
			local r1, why1 = call(addMsg, dcf, "Wuber Lab link test: click |Hwuberlab:book|h[Book]|h")
			if r1 then
				rec.printed = true
				if type(gfn("EventRegistry")) == "table" then
					local r2 = call(addMsg, dcf, "Wuber Lab addon link test: click |Haddon:wuberlab:book|h[Book]|h")
					if r2 then rec.addonLinkPrinted = true end
				end
			else
				rec.printError = why1
			end
		else
			rec.printError = NOCALL
		end

		local function filterFn(_, _, text, ...)
			if LT.gen ~= gen then return false, text, ... end
			if not secret(text) and type(text) == "string" and text:find("[Wuber]", 1, true) then
				rec.firedTotal = rec.firedTotal + 1
				if L.InCombat() then rec.firedCombat = rec.firedCombat + 1 end
				updateLinkRec(rec)
				G.Put("LINK", linkLine(rec), rec)
				return false, text .. " [Book]", ...
			end
			return false, text, ...
		end

		local addFilter = gfn("ChatFrame_AddMessageEventFilter") or tfn("ChatFrameUtil", "AddMessageEventFilter")
		local fr, fwhy = call(addFilter, "CHAT_MSG_CHANNEL", filterFn)
		if fr then
			rec.filterRegistered = true
			LT.filterFn = filterFn
		else
			rec.filterError = fwhy
		end
		L.After(LINK_DURATION, function()
			if LT.gen ~= gen then return end
			if fr then
				removeChannelFilter(filterFn)
				LT.filterFn = nil
				rec.filterRemoved = true
			end
			LT.active = false
			updateLinkRec(rec)
			G.Put("LINK", linkLine(rec), rec)
			say("Link test: 5 min finished (" .. linkLine(rec) .. ")")
		end)

		updateLinkRec(rec)
		G.Put("LINK", linkLine(rec), rec)
		say("Link test: click [Book] in chat, wait for a [Wuber] advert, and fight a monster within 5 min.")
		return rec
	end
end

---------------------------------------------------------------------------
-- 2.6.2 facts: POLESTAR ("Polestar check")
---------------------------------------------------------------------------

do
	local MAX_LOG_QUESTS = 25
	local MAX_READY_QUESTS = 10
	local MAX_ENDS = 3
	local MAX_SPAWNS = 8

	local PT = {
		wired = false,
		active = false,
		blocked = 0,
	}
	G.PolestarTest = PT

	local function onPolestarBlocked()
		if PT.active then
			PT.blocked = PT.blocked + 1
		end
	end

	local function wirePolestar()
		if not PT.wired then
			PT.wired = true
			L.On("ADDON_ACTION_BLOCKED", onPolestarBlocked)
			L.On("ADDON_ACTION_FORBIDDEN", onPolestarBlocked)
		end
	end

	local function addonLoaded(name)
		local fn = tfn("C_AddOns", "IsAddOnLoaded") or gfn("IsAddOnLoaded")
		local r, why = call(fn, name)
		if not r then return false, why end
		local v = r[2]
		if v == nil then v = r[1] end
		return plainv(v) == true, nil
	end

	local function finiteNum(v, lo, hi)
		if secret(v) or type(v) ~= "number" or v ~= v or v < lo or v > hi then return nil end
		return v
	end

	local function playerSide()
		local r = call(gfn("UnitFactionGroup"), "player")
		local fac = r and plainv(r[1])
		if fac == "Alliance" then return "A" end
		if fac == "Horde" then return "H" end
		return nil
	end

	local function readQuestIds()
		local out = {}
		local nfn = tfn("C_QuestLog", "GetNumQuestLogEntries")
		local ifn = tfn("C_QuestLog", "GetInfo")
		if type(nfn) == "function" and type(ifn) == "function" then
			local nr = call(nfn)
			local entries = nr and plainv(nr[1])
			if type(entries) == "number" then
				for i = 1, math.min(entries, 200) do
					if #out >= MAX_LOG_QUESTS then break end
					local ir = call(ifn, i)
					local info = ir and ir[1]
					if not secret(info) and type(info) == "table" and plainv(info.isHeader) ~= true then
						local qid = plainv(info.questID)
						if type(qid) == "number" then
							local comp = plainv(info.isComplete)
							out[#out + 1] = { id = qid, wuberReady = (comp == true or comp == 1) }
						end
					end
				end
				return out
			end
		end

		local cn = gfn("GetNumQuestLogEntries")
		local cq = gfn("GetQuestLogTitle")
		if type(cn) == "function" and type(cq) == "function" then
			local nr = call(cn)
			local entries = nr and plainv(nr[1])
			if type(entries) == "number" then
				for i = 1, math.min(entries, 200) do
					if #out >= MAX_LOG_QUESTS then break end
					local qr = call(cq, i)
					if qr and plainv(qr[4]) ~= true then
						local qid = plainv(qr[8])
						if type(qid) == "number" then
							local comp = plainv(qr[6])
							out[#out + 1] = { id = qid, wuberReady = (comp == true or comp == 1) }
						end
					end
				end
			end
		end
		return out
	end

	local function mapNameOf(mapID)
		local r = call(tfn("C_Map", "GetMapInfo"), mapID)
		local info = r and r[1]
		if not secret(info) and type(info) == "table" and not secret(info.name) and type(info.name) == "string" then
			return short(info.name, 40)
		end
		return nil
	end

	local function inspectEndList(codexFn, idList, side, hereMap, W, errState)
		if type(idList) ~= "table" then return nil, nil end
		local sawWrongSide, sawEra, sawBadCoords, sawNoSpawns = false, false, false, false
		local best = nil
		for i = 1, math.min(#idList, MAX_ENDS) do
			local eid = idList[i]
			if type(eid) == "number" then
				local er, ewhy = call(codexFn, eid)
				if not er then
					errState.count = errState.count + 1
					if not errState.first then errState.first = ewhy end
				else
					local rec = er[1]
					if not secret(rec) and type(rec) == "table" then
						local fac = nil
						if rec.faction ~= nil and not secret(rec.faction) then
							fac = plainv(rec.faction)
						end
						local facOk = true
						if type(fac) == "string" and fac ~= "AH" and side and not fac:find(side, 1, true) then
							facOk = false
							sawWrongSide = true
						end
						if facOk then
							if type(rec.spawns) ~= "table" or #rec.spawns == 0 then
								sawNoSpawns = true
							else
								for j = 1, math.min(#rec.spawns, MAX_SPAWNS) do
									local s = rec.spawns[j]
									if not secret(s) and type(s) == "table" then
										local rawF = plainv(s.f)
										if rawF == "e" then
											sawEra = true
										else
											local map = finiteNum(s.map, 1, 1e6)
											local x = finiteNum(s.x, 0, 100)
											local y = finiteNum(s.y, 0, 100)
											if map and x and y then
												local x01, y01 = x / 100, y / 100
												local placeObj = type(W) == "table" and type(W.PlaceAt) == "function" and W.PlaceAt(map, x01, y01) or nil
												local cand = {
													faction = fac,
													spawnCount = #rec.spawns,
													rawMap = plainv(s.map),
													rawMapType = type(s.map),
													rawX = plainv(s.x),
													rawXType = type(s.x),
													rawY = plainv(s.y),
													rawYType = type(s.y),
													rawF = rawF,
													rawFType = type(s.f),
													rawZ = plainv(s.z),
													rawZType = type(s.z),
													x01 = x01,
													y01 = y01,
													place = placeObj and placeObj.name or nil,
													placeKind = placeObj and placeObj.kind or nil,
													mapName = not placeObj and mapNameOf(map) or nil,
												}
												if not best or (hereMap and map == hereMap and best.rawMap ~= hereMap) then
													best = cand
												end
											else
												sawBadCoords = true
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
		if best then return best, nil end
		if sawEra then return nil, "era" end
		if sawWrongSide then return nil, "wrong-side" end
		if sawBadCoords then return nil, "bad-coords" end
		if sawNoSpawns then return nil, "no-spawns" end
		return nil, "none"
	end

	local function probeNavTarget(P, addonVersion, errState)
		local nav = P.Nav
		local navType = type(nav)
		local navApi = (not secret(nav) and navType == "table") and nav.API or nil
		local navApiType = type(navApi)
		local navVer = (not secret(navApi) and navApiType == "table") and plainv(navApi.version) or nil
		local navMinor = (not secret(navApi) and navApiType == "table") and plainv(navApi.minor) or nil
		local targetFn = (not secret(navApi) and navApiType == "table") and navApi.Target or nil
		local targetType = type(targetFn)

		local refuseReason = nil
		if navType ~= "table" then
			refuseReason = "nav=" .. navType
		elseif navApiType ~= "table" then
			refuseReason = "nav.API=" .. navApiType
		elseif navVer ~= 1 then
			refuseReason = "version=" .. tostring(navVer)
		elseif type(navMinor) ~= "number" or navMinor < 1 then
			refuseReason = "minor=" .. tostring(navMinor)
		elseif targetType ~= "function" then
			refuseReason = "Target=" .. targetType
		end

		if refuseReason then
			local line = string.format(
				"status=REFUSED reason=%s nav=%s v=%s minor=%s target=%s",
				refuseReason, navType, tostring(navVer), tostring(navMinor), targetType
			)
			local rec = {
				at = clock(),
				inCombat = false,
				polestarLoaded = true,
				addonVersion = addonVersion,
				status = "REFUSED",
				reason = refuseReason,
				navType = navType,
				navApiType = navApiType,
				navVersion = navVer,
				navMinor = navMinor,
				targetType = targetType,
				errors = 0,
				blocked = 0,
			}
			G.Put("NAVTARGET", line, rec)
			say("Nav target: " .. line)
			return
		end

		local cgFn = gfn("collectgarbage")
		local memBefore = type(cgFn) == "function" and cgFn("count") or 0
		local profFn = gfn("debugprofilestop")
		local t0 = type(profFn) == "function" and profFn() or 0
		local codexBefore = addonLoaded("Polestar_Codex")
		local blockedBefore = PT.blocked

		local tr, twhy = call(targetFn)

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round(math.max(0, t1 - t0))
		local memAfter = type(cgFn) == "function" and cgFn("count") or 0
		local memDeltaKB = round(memAfter - memBefore)
		local codexAfter = addonLoaded("Polestar_Codex")
		local blockedDelta = PT.blocked - blockedBefore

		local navErrors, navFirstErr = 0, nil
		if not tr then
			navErrors = 1
			navFirstErr = twhy
			errState.count = errState.count + 1
			if not errState.first then errState.first = twhy end
		end

		local tgt = tr and tr[1] or nil
		local hasTarget = (tgt ~= nil)
		local tgtType = type(tgt)
		local mapVal, mapType, xVal, xType, yVal, yType
		local kindVal, kindType, questVal, questType
		local titleVal, titleType, nextType, hasNext, nextKind, nextKindType
		local placeName = "none"

		if not secret(tgt) and tgtType == "table" then
			mapVal = plainv(tgt.map)
			mapType = type(tgt.map)
			xVal = plainv(tgt.x)
			xType = type(tgt.x)
			yVal = plainv(tgt.y)
			yType = type(tgt.y)
			kindVal = plainv(tgt.kind)
			kindType = type(tgt.kind)
			questVal = plainv(tgt.quest)
			questType = type(tgt.quest)
			titleType = type(tgt.title)
			if not secret(tgt.title) and titleType == "string" then
				titleVal = string.sub(tgt.title, 1, 30)
			end
			nextType = type(tgt.next)
			hasNext = (not secret(tgt.next) and nextType == "table")
			if hasNext then
				nextKind = plainv(tgt.next.kind)
				nextKindType = type(tgt.next.kind)
			end
			local fMap = finiteNum(tgt.map, 1, 1e6)
			local fX = finiteNum(tgt.x, 0, 1)
			local fY = finiteNum(tgt.y, 0, 1)
			if fMap and fX and fY then
				local W = rawget(_G, "Wuber")
				local pObj = type(W) == "table" and type(W.PlaceAt) == "function" and W.PlaceAt(fMap, fX, fY) or nil
				if type(pObj) == "table" and type(pObj.name) == "string" then
					placeName = pObj.name
				end
			end
		end

		local loadedDuringRead = (not codexBefore and codexAfter)
		local status, reason
		if navErrors > 0 then
			status = "REFUSED"
			reason = navFirstErr or "target error"
		elseif loadedDuringRead then
			status = "REFUSED"
			reason = "Polestar_Codex loaded"
		elseif blockedDelta > 0 then
			status = "REFUSED"
			reason = "blocked=" .. tostring(blockedDelta)
		else
			status = "PROVEN"
			reason = nil
		end

		local line = string.format(
			"status=%s%s v=%s.%s target=%s place=%s kind=%s next=%s ms=%.1f kb=%d loaded=%s errors=%d blocked=%d",
			status,
			reason and (" reason=" .. reason) or "",
			tostring(navVer),
			tostring(navMinor),
			hasTarget and tgtType or "nil",
			placeName,
			tostring(kindVal or "nil"),
			hasNext and tostring(nextKind or "yes") or "no",
			ms,
			memDeltaKB,
			loadedDuringRead and "yes" or "no",
			navErrors,
			blockedDelta
		)

		local rec = {
			at = clock(),
			inCombat = false,
			polestarLoaded = true,
			addonVersion = addonVersion,
			status = status,
			reason = reason,
			navType = navType,
			navApiType = navApiType,
			navVersion = navVer,
			navMinor = navMinor,
			targetType = targetType,
			hasTarget = hasTarget,
			targetResultType = tgtType,
			map = mapVal,
			mapType = mapType,
			x = xVal,
			xType = xType,
			y = yVal,
			yType = yType,
			kind = kindVal,
			kindType = kindType,
			quest = questVal,
			questType = questType,
			title = titleVal,
			titleType = titleType,
			nextType = nextType,
			hasNext = hasNext,
			nextKind = nextKind,
			nextKindType = nextKindType,
			place = placeName,
			ms = ms,
			memDeltaKB = memDeltaKB,
			codexAddonLoadedBefore = codexBefore,
			codexAddonLoadedAfter = codexAfter,
			errors = navErrors,
			firstError = navFirstErr,
			blocked = blockedDelta,
		}
		G.Put("NAVTARGET", line, rec)
		say("Nav target: " .. line)
	end

	function G.PolestarPress()
		wirePolestar()
		if L.InCombat() then
			local rec = { at = clock(), inCombat = true, status = "skipped, in combat" }
			G.Put("POLESTAR", "skipped, in combat", rec)
			G.Put("NAVTARGET", "skipped, in combat", { at = clock(), inCombat = true, status = "skipped, in combat" })
			say("Polestar check: skipped, in combat")
			return rec
		end

		PT.blocked = 0
		PT.active = true
		local errState = { count = 0, first = nil }

		local function finish(line, rec)
			PT.active = false
			rec.errors = errState.count
			rec.firstError = errState.first
			rec.blocked = PT.blocked
			G.Put("POLESTAR", line, rec)
			say("Polestar check: " .. line)
			return rec
		end

		local polestarLoaded = addonLoaded("Polestar")
		if not polestarLoaded then
			G.Put("NAVTARGET", "status=REFUSED reason=Polestar not loaded", {
				at = clock(),
				inCombat = false,
				polestarLoaded = false,
				status = "REFUSED",
				reason = "Polestar not loaded",
				errors = errState.count,
				blocked = PT.blocked,
			})
			return finish("Polestar not loaded", { at = clock(), inCombat = false, polestarLoaded = false })
		end

		local verR = call(tfn("C_AddOns", "GetAddOnMetadata"), "Polestar", "Version")
		local addonVersion = verR and plainv(verR[1]) or nil
		local P = rawget(_G, "Polestar")
		local pType = type(P)
		if pType ~= "table" then
			G.Put("NAVTARGET", "status=REFUSED reason=polestar=" .. pType, {
				at = clock(),
				inCombat = false,
				polestarLoaded = true,
				addonVersion = addonVersion,
				polestarType = pType,
				status = "REFUSED",
				reason = "polestar=" .. pType,
				errors = errState.count,
				blocked = PT.blocked,
			})
			return finish("polestar=bad type=" .. pType, {
				at = clock(),
				inCombat = false,
				polestarLoaded = true,
				addonVersion = addonVersion,
				polestarType = pType,
				usable = false,
			})
		end

		local api = P.API
		local apiVer = type(api) == "table" and plainv(api.version) or nil
		local apiVerType = type(api) == "table" and type(api.version) or "nil"
		local compat = P.Compat
		local isReadyFn = type(compat) == "table" and compat.IsQuestReadyForTurnIn or nil
		local isOnFn = type(compat) == "table" and compat.IsOnQuest or nil
		local compatType = type(isReadyFn)
		local codexAddonBefore = addonLoaded("Polestar_Codex")
		local codex = P.Codex
		local codexIsLoadedFn = type(codex) == "table" and codex.IsLoaded or nil
		local codexLoadedBefore = false
		if type(codexIsLoadedFn) == "function" then
			local lr, lwhy = call(codexIsLoadedFn)
			if lr then
				codexLoadedBefore = (plainv(lr[1]) == true)
			else
				errState.count = errState.count + 1
				if not errState.first then errState.first = lwhy end
			end
		end

		if apiVer ~= 1 or compatType ~= "function" then
			probeNavTarget(P, addonVersion, errState)
			local line = string.format(
				"polestar=yes v=%s api=%s(%s) compat=%s usable=no",
				tostring(addonVersion or "?"), tostring(apiVer), apiVerType, compatType
			)
			return finish(line, {
				at = clock(),
				inCombat = false,
				polestarLoaded = true,
				addonVersion = addonVersion,
				polestarType = pType,
				apiVersion = apiVer,
				apiVersionType = apiVerType,
				compatType = compatType,
				codexAddonLoadedBefore = codexAddonBefore,
				codexIsLoadedBefore = codexLoadedBefore,
				usable = false,
			})
		end

		-- Step 2: Quest state by public calls only
		local quests = readQuestIds()
		local readyIds, disagreeIds, stateRows = {}, {}, {}
		for _, q in ipairs(quests) do
			local onVal, onType = nil, "nil"
			if type(isOnFn) == "function" then
				local r, why = call(isOnFn, q.id)
				if r then
					onVal = plainv(r[1])
					onType = type(r[1])
				else
					errState.count = errState.count + 1
					if not errState.first then errState.first = why end
				end
			end
			local rr, rwhy = call(isReadyFn, q.id)
			local rVal, rType = nil, "nil"
			if rr then
				rVal = plainv(rr[1])
				rType = type(rr[1])
			else
				errState.count = errState.count + 1
				if not errState.first then errState.first = rwhy end
			end
			local pReady = (rVal == true)
			if pReady then readyIds[#readyIds + 1] = q.id end
			if pReady ~= q.wuberReady then disagreeIds[#disagreeIds + 1] = q.id end
			stateRows[#stateRows + 1] = {
				id = q.id,
				isOnQuest = onVal,
				isOnType = onType,
				isReady = rVal,
				isReadyType = rType,
				wuberReady = q.wuberReady,
			}
		end

		-- Steps 3, 4, 5: Hand-in places ONLY when Codex is already loaded, timed and measured
		local cgFn = gfn("collectgarbage")
		local memBefore = type(cgFn) == "function" and cgFn("count") or 0
		local profFn = gfn("debugprofilestop")
		local t0 = type(profFn) == "function" and profFn() or 0
		local places = {}
		local placed, unplaced = 0, 0

		if codexLoadedBefore and type(codex) == "table" and type(codex.Quest) == "function" then
			local W = rawget(_G, "Wuber")
			local hereMap = type(W) == "table" and type(W.MyPosition) == "function" and select(1, W.MyPosition()) or nil
			local side = playerSide()
			for i = 1, math.min(#readyIds, MAX_READY_QUESTS) do
				local qid = readyIds[i]
				local qr, qwhy = call(codex.Quest, qid)
				if not qr then
					errState.count = errState.count + 1
					if not errState.first then errState.first = qwhy end
					unplaced = unplaced + 1
					places[#places + 1] = { id = qid, shape = "error" }
				else
					local qrec = qr[1]
					local qType = type(qrec)
					local ends = (not secret(qrec) and qType == "table") and qrec["end"] or nil
					local npcIds = type(ends) == "table" and ends.npc or nil
					local objIds = type(ends) == "table" and ends.object or nil
					local npcCount = type(npcIds) == "table" and #npcIds or 0
					local objCount = type(objIds) == "table" and #objIds or 0

					local hit, reason = nil, nil
					if npcCount > 0 and type(codex.Npc) == "function" then
						hit, reason = inspectEndList(codex.Npc, npcIds, side, hereMap, W, errState)
					end
					local viaObject = false
					if not hit and objCount > 0 and type(codex.Object) == "function" then
						local ohit, oreason = inspectEndList(codex.Object, objIds, side, hereMap, W, errState)
						if ohit then
							hit = ohit
							viaObject = true
						elseif not reason or reason == "none" then
							reason = oreason
						end
					end

					if hit then
						local shape = hit.placeKind or (hit.place and "placed") or "unplaced"
						if viaObject and shape == "unplaced" then shape = "object" end
						if hit.place then placed = placed + 1 else unplaced = unplaced + 1 end
						places[#places + 1] = {
							id = qid,
							questRecordType = qType,
							npcCount = npcCount,
							objectCount = objCount,
							faction = hit.faction,
							spawnCount = hit.spawnCount,
							rawMap = hit.rawMap,
							rawMapType = hit.rawMapType,
							rawX = hit.rawX,
							rawXType = hit.rawXType,
							rawY = hit.rawY,
							rawYType = hit.rawYType,
							rawF = hit.rawF,
							rawFType = hit.rawFType,
							rawZ = hit.rawZ,
							rawZType = hit.rawZType,
							x01 = hit.x01,
							y01 = hit.y01,
							place = hit.place or "none",
							mapName = hit.mapName,
							shape = shape,
						}
					else
						unplaced = unplaced + 1
						places[#places + 1] = {
							id = qid,
							questRecordType = qType,
							npcCount = npcCount,
							objectCount = objCount,
							place = "none",
							shape = reason or "no-end",
						}
					end
				end
			end
		end

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round(math.max(0, t1 - t0))
		local memAfter = type(cgFn) == "function" and cgFn("count") or 0
		local memDeltaKB = round(memAfter - memBefore)
		local codexAddonAfter = addonLoaded("Polestar_Codex")
		local codexLoadedAfter = false
		if type(codexIsLoadedFn) == "function" then
			local lr = call(codexIsLoadedFn)
			if lr then codexLoadedAfter = (plainv(lr[1]) == true) end
		end

		local rec = {
			at = clock(),
			inCombat = false,
			polestarLoaded = true,
			usable = true,
			addonVersion = addonVersion,
			polestarType = pType,
			apiVersion = apiVer,
			apiVersionType = apiVerType,
			compatType = compatType,
			codexAddonLoadedBefore = codexAddonBefore,
			codexIsLoadedBefore = codexLoadedBefore,
			codexAddonLoadedAfter = codexAddonAfter,
			codexIsLoadedAfter = codexLoadedAfter,
			questsChecked = #quests,
			readyCount = #readyIds,
			readyIds = readyIds,
			disagreeCount = #disagreeIds,
			disagreeIds = disagreeIds,
			stateRows = stateRows,
			placed = placed,
			unplaced = unplaced,
			places = places,
			ms = ms,
			slow = ms > 16,
			memDeltaKB = memDeltaKB,
		}

		probeNavTarget(P, addonVersion, errState)
		local line = string.format(
			"polestar=yes v=%s api=%s codex=%s ready=%d placed=%d unplaced=%d ms=%.1f errors=%d blocked=%d",
			tostring(addonVersion or "?"),
			tostring(apiVer or "?"),
			codexLoadedBefore and "loaded" or "not loaded",
			#readyIds,
			placed,
			unplaced,
			ms,
			errState.count,
			PT.blocked
		)
		return finish(line, rec)
	end
end

---------------------------------------------------------------------------
-- 2.6.2 Group facts (step 01d): LEAVE, INVITE, CREWINVITE, GROUP123, GROUPCAST, DUNGEONCAST
---------------------------------------------------------------------------

do
	local GROUP_DURATION = 600
	local GF = {
		wired = false,
		leaveGen = 0,
		leaveRec = nil,
		inviteRec = nil,
		crewGen = 0,
		crewLast = nil,
		crewPrompt = nil,
		groupGen = 0,
		groupActive = false,
		lastUiError = nil,
	}
	G.GroupFacts = GF

	local function buildKey()
		local fn = gfn("GetBuildInfo")
		if type(fn) ~= "function" then return "?" end
		local r = call(fn)
		if not r then return "?" end
		local b = plainv(r[2])
		if b == "nil" or b == "secret" then return "?" end
		return tostring(b)
	end

	local function blockedLeaveFlag(build)
		local db = gfn("WuberDB")
		if type(db) ~= "table" then return false end
		local bb = db.blockedBuild
		if type(bb) ~= "table" then return false end
		local entry = bb[build]
		if type(entry) ~= "table" then return false end
		return entry.leave == true
	end

	local function eventText(ev, ...)
		local a, b = ...
		local parts = {}
		if not secret(ev) and ev ~= nil then parts[#parts + 1] = short(ev, 40) end
		if not secret(a) and a ~= nil then parts[#parts + 1] = short(a, 40) end
		if not secret(b) and b ~= nil then parts[#parts + 1] = short(b, 40) end
		return table.concat(parts, " ")
	end

	local function isGroupActive()
		return GF.groupActive == true
	end

	local function currentGroupInfo()
		local rRaid = first(gfn("IsInRaid"))
		local rGroup = first(gfn("IsInGroup"))
		local gType = "solo"
		if rRaid == true then
			gType = "raid"
		elseif rGroup == true then
			gType = "party"
		elseif type(rGroup) == "string" then
			gType = rGroup
		end
		local gSize = first(gfn("GetNumGroupMembers"))
		return gType, gSize
	end

	local function currentInstanceInfo()
		local r = call(gfn("IsInInstance"))
		if not r then return "unknown", "unknown" end
		return plainv(r[1]), plainv(r[2])
	end

	local function onGroupBlocked(ev, ...)
		local txt = eventText(ev, ...)
		if GF.inviteRec and GF.inviteRec.watching then
			if #GF.inviteRec.blocked < 10 then GF.inviteRec.blocked[#GF.inviteRec.blocked + 1] = txt end
			local line = string.format("result=%s blocked=%d", tostring(GF.inviteRec.result), #GF.inviteRec.blocked)
			G.Put("INVITE", line, GF.inviteRec)
		end
		if GF.leaveRec and GF.leaveRec.watching then
			if #GF.leaveRec.blocked < 10 then GF.leaveRec.blocked[#GF.leaveRec.blocked + 1] = txt end
			local line = string.format(
				"call=%s result=%s before=%s after=%s blockedLeave=%s blocked=%d",
				tostring(GF.leaveRec.callUsed),
				tostring(GF.leaveRec.result),
				tostring(GF.leaveRec.inGroupBefore),
				tostring(GF.leaveRec.inGroupAfter),
				tostring(GF.leaveRec.blockedLeave),
				#GF.leaveRec.blocked
			)
			G.Put("LEAVE", line, GF.leaveRec)
		end
		if GF.crewLast and GF.crewLast.watching then
			if #GF.crewLast.blocked < 10 then GF.crewLast.blocked[#GF.crewLast.blocked + 1] = txt end
			local line = string.format(
				"call=%s result=%s arrived=%s blocked=%d",
				tostring(GF.crewLast.callUsed),
				tostring(GF.crewLast.result),
				tostring(GF.crewLast.arrived),
				#GF.crewLast.blocked
			)
			G.Put("CREWINVITE", line, GF.crewLast)
		end
	end

	local function onUiError(ev, ...)
		local a, b = ...
		local msg = plainv(b ~= nil and b or a)
		if isGroupActive() then
			GF.lastUiError = { at = L.Now(), msg = msg }
		end
		if GF.inviteRec and GF.inviteRec.watching then
			if #GF.inviteRec.errors < 10 then GF.inviteRec.errors[#GF.inviteRec.errors + 1] = msg end
			local line = string.format("result=%s blocked=%d", tostring(GF.inviteRec.result), #GF.inviteRec.blocked)
			G.Put("INVITE", line, GF.inviteRec)
		end
		if GF.crewLast and GF.crewLast.watching then
			if #GF.crewLast.errors < 10 then GF.crewLast.errors[#GF.crewLast.errors + 1] = msg end
			local line = string.format(
				"call=%s result=%s arrived=%s blocked=%d",
				tostring(GF.crewLast.callUsed),
				tostring(GF.crewLast.result),
				tostring(GF.crewLast.arrived),
				#GF.crewLast.blocked
			)
			G.Put("CREWINVITE", line, GF.crewLast)
		end
	end

	local function onPartyChat(ev, ...)
		if not isGroupActive() then return end
		local msg = ...
		if secret(msg) or type(msg) ~= "string" then return end
		if not msg:find("123", 1, true) then return end
		local rec = {
			at = clock(),
			event = ev,
			matched = short(msg, 40),
		}
		local line = string.format("event=%s matched=%s", tostring(ev), rec.matched)
		G.Put("GROUP123", line, rec)
		say("Group summon facts: recorded 123 via " .. tostring(ev) .. ".")
	end

	local function onSpellCast(ev, unit, _, spellID)
		if not isGroupActive() then return end
		if secret(unit) or unit ~= "player" then return end
		if secret(spellID) or tonumber(spellID) ~= 698 then return end

		local inInst, instType = currentInstanceInfo()
		local gType, gSize = currentGroupInfo()
		local outcome = "failed"
		local failText = nil
		if ev == "UNIT_SPELLCAST_SUCCEEDED" then
			outcome = "succeeded"
		else
			if GF.lastUiError and (L.Now() - GF.lastUiError.at) <= 2 then
				failText = GF.lastUiError.msg
			else
				failText = ev
			end
		end

		local rec = {
			at = clock(),
			event = ev,
			spellId = 698,
			outcome = outcome,
			failText = failText,
			groupType = gType,
			groupSize = gSize,
			inInstance = inInst,
			instanceType = instType,
		}
		local id = "GROUPCAST"
		if instType == "party" then id = "DUNGEONCAST" end
		local line = string.format(
			"outcome=%s group=%s(%s) inst=%s fail=%s",
			outcome,
			tostring(gType),
			tostring(gSize),
			tostring(instType),
			tostring(failText or "none")
		)
		G.Put(id, line, rec)
		say("Group summon facts: " .. id .. " " .. line)
	end

	local function onGroupEvent(ev, fn)
		L.On(ev, function(...) fn(ev, ...) end)
	end

	local function wireGroupEvents()
		if GF.wired then return end
		GF.wired = true
		onGroupEvent("ADDON_ACTION_BLOCKED", onGroupBlocked)
		onGroupEvent("ADDON_ACTION_FORBIDDEN", onGroupBlocked)
		onGroupEvent("UI_ERROR_MESSAGE", onUiError)
		onGroupEvent("CHAT_MSG_PARTY", onPartyChat)
		onGroupEvent("CHAT_MSG_PARTY_LEADER", onPartyChat)
		onGroupEvent("UNIT_SPELLCAST_SUCCEEDED", onSpellCast)
		onGroupEvent("UNIT_SPELLCAST_FAILED", onSpellCast)
		onGroupEvent("UNIT_SPELLCAST_FAILED_QUIET", onSpellCast)
		onGroupEvent("UNIT_SPELLCAST_INTERRUPTED", onSpellCast)
	end

	function G.LeaveTestPress()
		wireGroupEvents()
		GF.leaveGen = GF.leaveGen + 1
		local gen = GF.leaveGen

		local build = buildKey()
		local blockedLeave = blockedLeaveFlag(build)
		local inBefore = first(gfn("IsInGroup"))

		-- Step 1: INVITE — try DeclineGroup from code on any pending invite
		local invRec = {
			at = clock(),
			result = "pending",
			blocked = {},
			errors = {},
			watching = true,
		}
		GF.inviteRec = invRec
		local declineFn = gfn("DeclineGroup")
		local declineRes = NOCALL
		if type(declineFn) == "function" then
			local r, why = call(declineFn)
			if r then declineRes = "ok" else declineRes = why or "error" end
		end
		invRec.result = declineRes
		G.Put("INVITE", string.format("result=%s blocked=%d", tostring(declineRes), #invRec.blocked), invRec)

		-- Step 2: LEAVE — arm 5 s timer; NEVER call LeaveParty inside the click
		local leaveRec = {
			at = clock(),
			build = build,
			blockedLeave = blockedLeave,
			inGroupBefore = inBefore,
			inGroupAfter = "pending",
			callUsed = "pending",
			result = "pending",
			blocked = {},
			watching = true,
		}
		GF.leaveRec = leaveRec
		say("Leaving the group in 5 seconds")

		L.After(5, function()
			if GF.leaveGen ~= gen then return end
			invRec.watching = false
			local cpiLeave = tfn("C_PartyInfo", "LeaveParty")
			local gLeave = gfn("LeaveParty")
			local fn, callUsed = nil, "none"
			if type(cpiLeave) == "function" then
				fn, callUsed = cpiLeave, "C_PartyInfo.LeaveParty"
			elseif type(gLeave) == "function" then
				fn, callUsed = gLeave, "LeaveParty"
			end
			leaveRec.callUsed = callUsed
			if type(fn) == "function" then
				local r, why = call(fn)
				if r then leaveRec.result = "ok" else leaveRec.result = why or "error" end
			else
				leaveRec.result = NOCALL
			end
			local lineNow = string.format(
				"call=%s result=%s before=%s after=%s blockedLeave=%s blocked=%d",
				tostring(leaveRec.callUsed),
				tostring(leaveRec.result),
				tostring(leaveRec.inGroupBefore),
				tostring(leaveRec.inGroupAfter),
				tostring(leaveRec.blockedLeave),
				#leaveRec.blocked
			)
			G.Put("LEAVE", lineNow, leaveRec)

			L.After(2, function()
				if GF.leaveGen ~= gen then return end
				leaveRec.inGroupAfter = first(gfn("IsInGroup"))
				leaveRec.watching = false
				invRec.watching = false
				local lineAfter = string.format(
					"call=%s result=%s before=%s after=%s blockedLeave=%s blocked=%d",
					tostring(leaveRec.callUsed),
					tostring(leaveRec.result),
					tostring(leaveRec.inGroupBefore),
					tostring(leaveRec.inGroupAfter),
					tostring(leaveRec.blockedLeave),
					#leaveRec.blocked
				)
				G.Put("LEAVE", lineAfter, leaveRec)
				say("Leave test: " .. lineAfter)
			end)
		end)

		return leaveRec
	end

	local function readLabBarBox()
		local bar = gfn("WuberLabBarFrame")
		if type(bar) ~= "table" or type(bar.GetChildren) ~= "function" then return nil end
		local okC, children = pcall(function() return { bar:GetChildren() } end)
		if not okC or type(children) ~= "table" then return nil end
		for _, child in ipairs(children) do
			if type(child) == "table" and type(child.GetObjectType) == "function" then
				local okT, ot = pcall(child.GetObjectType, child)
				if okT and ot == "EditBox" and type(child.GetText) == "function" then
					local okG, txt = pcall(child.GetText, child)
					if okG and not secret(txt) and type(txt) == "string" then
						return txt
					end
				end
			end
		end
		return nil
	end

	local function ensureCrewInvitePrompt()
		if GF.crewPrompt then return GF.crewPrompt end
		local cf = gfn("CreateFrame")
		if type(cf) ~= "function" then return nil end
		local ok, f = pcall(cf, "Frame", "WuberLabCrewInvitePrompt", gfn("UIParent"))
		if not ok or type(f) ~= "table" then return nil end
		pcall(f.SetSize, f, 260, 76)
		pcall(f.SetPoint, f, "CENTER", gfn("UIParent"), "CENTER", 0, 120)
		pcall(f.SetFrameStrata, f, "DIALOG")
		local function makeBtn(gname, label, xOff, arrived)
			local bOk, b = pcall(cf, "Button", gname, f, "UIPanelButtonTemplate")
			if not bOk or type(b) ~= "table" then
				bOk, b = pcall(cf, "Button", gname, f)
			end
			if not bOk or type(b) ~= "table" then return end
			pcall(b.SetSize, b, 110, 26)
			pcall(b.SetPoint, b, "BOTTOMLEFT", f, "BOTTOMLEFT", xOff, 12)
			if type(b.SetText) == "function" then pcall(b.SetText, b, label) end
			if type(b.SetScript) == "function" then
				pcall(b.SetScript, b, "OnClick", function() G.CrewInvitePick(arrived) end)
			end
		end
		makeBtn("WuberLabCrewInviteYes", "Yes", 14, true)
		makeBtn("WuberLabCrewInviteNo", "No", 136, false)
		GF.crewPrompt = f
		return f
	end

	function G.CrewInvitePick(arrived)
		local pick = "no"
		if arrived then pick = "yes" end
		local rec = type(GF.crewLast) == "table" and GF.crewLast or {
			at = clock(),
			callUsed = "unknown",
			result = "unknown",
			blocked = {},
			errors = {},
		}
		rec.at = clock()
		rec.arrived = pick
		rec.watching = false
		GF.crewLast = rec
		local line = string.format(
			"call=%s result=%s arrived=%s blocked=%d",
			tostring(rec.callUsed),
			tostring(rec.result),
			pick,
			#rec.blocked
		)
		G.Put("CREWINVITE", line, rec)
		if GF.crewPrompt and type(GF.crewPrompt.Hide) == "function" then
			pcall(GF.crewPrompt.Hide, GF.crewPrompt)
		end
		say("Crew invite test: saved arrived=" .. pick .. ".")
		return rec
	end

	function G.CrewInvitePress(nameArg)
		wireGroupEvents()
		GF.crewGen = GF.crewGen + 1
		local raw = nil
		if type(nameArg) == "string" and nameArg ~= "" then
			raw = nameArg
		else
			raw = readLabBarBox()
		end
		local target = type(raw) == "string" and raw:match("^%s*(.-)%s*$") or ""
		if target == "" then
			say("Crew invite test: type your second account's name in the Lab bar box first. Nothing was sent.")
			return nil
		end

		local cpiInvite = tfn("C_PartyInfo", "InviteUnit")
		local gInvite = gfn("InviteUnit")
		local fn, callUsed = nil, "none"
		if type(cpiInvite) == "function" then
			fn, callUsed = cpiInvite, "C_PartyInfo.InviteUnit"
		elseif type(gInvite) == "function" then
			fn, callUsed = gInvite, "InviteUnit"
		end

		local rec = {
			at = clock(),
			callUsed = callUsed,
			result = "pending",
			arrived = "pending",
			blocked = {},
			errors = {},
			watching = true,
		}
		GF.crewLast = rec

		local res = NOCALL
		if type(fn) == "function" then
			local r, why = call(fn, target)
			if r then res = "ok" else res = why or "error" end
		end
		rec.result = res
		local line = string.format(
			"call=%s result=%s arrived=pending blocked=%d",
			tostring(callUsed),
			tostring(res),
			#rec.blocked
		)
		G.Put("CREWINVITE", line, rec)

		local f = ensureCrewInvitePrompt()
		if f and type(f.Show) == "function" then pcall(f.Show, f) end
		say("Crew invite test: Did the invite arrive? Press Yes or No.")
		return rec
	end

	function G.GroupSummonPress()
		wireGroupEvents()
		GF.groupGen = GF.groupGen + 1
		local gen = GF.groupGen
		GF.groupActive = true
		L.After(GROUP_DURATION, function()
			if GF.groupGen == gen then GF.groupActive = false end
		end)
		say("Group summon facts: watching party '123' and spell 698 for 10 minutes.")
		return true
	end
end

---------------------------------------------------------------------------
-- 2.6.2 Helper file test (step 13a): RELOADDATA
---------------------------------------------------------------------------

do
	local function safeCount(tbl)
		if secret(tbl) or type(tbl) ~= "table" then return nil end
		local ok, n = pcall(function() return #tbl end)
		if not ok or secret(n) or type(n) ~= "number" then return nil end
		return n
	end

	function G.HelperFilePress()
		local data = rawget(_G, "WuberHelperData")
		if secret(data) or type(data) ~= "table" then
			local rec = {
				at = clock(),
				present = false,
				v = "nil",
				made = "nil",
				total = 0,
				counts = {},
			}
			local line = "missing (WuberHelperData not loaded)"
			G.Put("RELOADDATA", line, rec)
			say("Helper file test: " .. line)
			return rec
		end

		local okV, rawV = pcall(function() return data.v end)
		local okM, rawM = pcall(function() return data.made end)
		local v = okV and plainv(rawV) or "error"
		local made = okM and plainv(rawM) or "error"

		local counts, realms, total = {}, {}, 0
		local okIter = pcall(function()
			for k, val in pairs(data) do
				if not secret(k) and type(k) == "string" and k ~= "v" and k ~= "made" and not secret(val) and type(val) == "table" then
					local hCount = safeCount(val.H)
					local aCount = safeCount(val.A)
					if hCount ~= nil or aCount ~= nil then
						local rName = short(k, 20)
						counts[rName] = { H = hCount, A = aCount }
						realms[#realms + 1] = rName
						total = total + (hCount or 0) + (aCount or 0)
					end
				end
			end
		end)

		table.sort(realms)
		local parts = {}
		for _, rName in ipairs(realms) do
			local c = counts[rName]
			local fParts = {}
			if c.H ~= nil then fParts[#fParts + 1] = "H=" .. tostring(c.H) end
			if c.A ~= nil then fParts[#fParts + 1] = "A=" .. tostring(c.A) end
			parts[#parts + 1] = rName .. "(" .. table.concat(fParts, ",") .. ")"
		end

		local rec = {
			at = clock(),
			present = true,
			v = v,
			made = made,
			total = total,
			counts = counts,
			iterOk = okIter,
		}
		local realmSummary = #parts > 0 and table.concat(parts, " ") or "realms=none"
		local line = string.format("v=%s made=%s total=%d %s", tostring(v), tostring(made), total, realmSummary)
		G.Put("RELOADDATA", line, rec)
		say("Helper file test: " .. line)
		return rec
	end
end

-- rows in the Game facts panel, before "Show the answers"
if type(G.PANEL) == "table" then
	local rows = {
		{ "Layer check", "In a group with your second account. Reads UnitPhaseReason on every group member now and for 5 minutes, with the time and each member's zone. Sends nothing.", function() G.PhasePress() end },
		{ "Who probe", "Out of combat. Press three times, about 12 s and 5 s apart: /who with the filter in the text, as a table, and twice in one click (plus once from a timer). Never opens the Who window; sends nothing to anyone.", function() G.WhoPress() end },
		{ "Eats facts", "Any character (and on a Mage too). Reads the 14 conjured food/water item ids, the 14 Mage spell ids, UnitLevel, and trade target calls. Press twice if it says press again. Sends nothing.", function() G.EatsPress() end },
		{ "Scroll facts", "Any character (and on a Mage holding a Scroll of Liminal Passage if you have one). Reads item 213548 info, spell, count, cooldown, tooltip lines, IsResting, and UninviteUnit availability. Press twice if it says press again. Sends nothing.", function() G.ScrollPress() end },
		{ "2.6.2 facts", "Any character. Reads quest log entries/headers/complete both ways, Hearthstone bind/cooldown, and hooks item tooltips for 30 s (hover your Hearthstone). Sends nothing.", function() G.Facts262Press() end },
		{ "Flight facts", "At a flight master with the map open (and optionally on a dock/tower). Reads every taxi node type and your map position. Never flies or clicks a node.", function() G.Flight262Press() end },
		{ "Sound test", "Any character, sound on. Checks pitch calls, plays a coin sound then 8 built-in sounds 1 s apart, and asks Rising or Not rising. Sends nothing.", function() G.SoundTestPress() end },
		{ "Lead sound", "Any character. Plays sound 278769 on the Master channel and records whether the client will play it and its handle. Sends nothing.", function() G.LeadSoundPress() end },
		{ "Link test", "Needs a [Wuber] advert in chat. Prints a local [Book] link, checks click hooks, and for 5 min adds [Book] to [Wuber] channel lines while watching for blocks. Sends nothing.", function() G.LinkTestPress() end },
		{ "Polestar check", "Out of combat (and once in combat). Checks Polestar presence, API.version, quest turn-in agreement, and Codex hand-in places only when already loaded. Never loads Polestar data.", function() G.PolestarPress() end },
		{ "Leave test", "In a group with a second account or friend (ask them to invite you once more before pressing). Checks WuberDB.blockedBuild, calls DeclineGroup from code, then leaves after 5 s from a timer.", function() G.LeaveTestPress() end },
		{ "Crew invite test", "Second account online and NOT in your group: type its name in the Lab bar box, press once to send ONE invite from the click, then answer Yes or No.", function() G.CrewInvitePress() end },
		{ "Group summon facts", "In a party of 3+ with a Warlock, 2 clickers, and someone outside: for 10 min records party '123' lines and spell 698 casts (open world and dungeon). Never casts or sends.", function() G.GroupSummonPress() end },
		{ "Helper file test", "Needs the Wuber Helper installed. Reads WuberHelperData.v, .made, and name counts per realm type and faction (counts only). Press once, let the Helper fetch a newer list, /reload, and press again. Sends nothing.", function() return G.HelperFilePress() end },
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
	{ "QUEST", "Quest log facts (C_QuestLog and classic)", "moment", "not pressed yet (press 2.6.2 facts)" },
	{ "HEARTH", "Hearthstone facts (bind, cooldown, item tooltip)", "moment", "not pressed yet (press 2.6.2 facts, then hover Hearthstone)" },
	{ "TAXI", "Flight map facts (TaxiNodeGetType)", "moment", "not pressed yet (press Flight facts at a flight master)" },
	{ "DOCK", "Dock position (map, coords, zone)", "moment", "not pressed yet (press Flight facts on a dock or tower)" },
	{ "PITCH", "Sound test (pitch calls and ladder)", "moment", "not pressed yet (press Sound test and pick Rising or Not rising)" },
	{ "LEADSOUND", "Lead sound (278769 on Master)", "moment", "not pressed yet (press Lead sound with Sound Effects unticked)" },
	{ "LINK", "Link test (clickable chat link and filter)", "moment", "not pressed yet (press Link test, click [Book], fight within 5 min)" },
	{ "POLESTAR", "Polestar check (quest hand-ins)", "moment", "not pressed yet (press Polestar check twice, then once in combat)" },
	{ "NAVTARGET", "Polestar nav target (Nav.API.Target)", "moment", "not pressed yet (press Polestar check twice, then once in combat)" },
	{ "LEAVE", "Leave test (timer LeaveParty and blockedBuild)", "moment", "not pressed yet (group with a friend or second account, press Leave test)" },
	{ "INVITE", "DeclineGroup from code (pending invite)", "moment", "not pressed yet (ask inviter to invite once more, then press Leave test)" },
	{ "CREWINVITE", "Crew invite test (InviteUnit from click)", "moment", "not pressed yet (type name in Lab bar box, press Crew invite test)" },
	{ "GROUP123", "Group summon 123 (party chat events)", "moment", "not pressed yet (press Group summon facts, have a member type 123)" },
	{ "GROUPCAST", "Group summon cast (spell 698 open world)", "moment", "not pressed yet (press Group summon facts, cast spell 698 in open world)" },
	{ "DUNGEONCAST", "Group summon cast (spell 698 in dungeon)", "moment", "not pressed yet (press Group summon facts inside a dungeon, cast 698)" },
	{ "RELOADDATA", "Helper file test (WuberHelperData reload)", "moment", "not pressed yet (press Helper file test before and after /reload)" },
	{ "MAPPIN", "Map pin (C_Map.GetUserWaypoint)", "moment", "not pressed yet (put a pin on a zone map, press Heading check)" },
	{ "TOMTOM", "TomTom arrow (RegisterCallback / SetCrazyArrow)", "moment", "not pressed yet (Ctrl-click a Questie pin, press Heading check)" },
	{ "SPFJOURNEY", "Shortest Path Forever (API.Journey)", "moment", "not pressed yet (Shift-click a distant town, press Heading check)" },
	{ "RXPARROW", "RestedXP arrow (RXPG_ARROW.element)", "moment", "not pressed yet (with RestedXP on a guide step, press Guide check)" },
	{ "GUIDELIME", "Guidelime arrow (GuidelimeArrow.element)", "moment", "not pressed yet (with Guidelime on a guide step, press Guide check)" },
	{ "QUESTWAY", "Quest waypoint (C_QuestLog.GetNextWaypoint)", "moment", "not pressed yet (with finished quests in the log, press Guide check)" },
}) do G.IDS[#G.IDS + 1] = row end
