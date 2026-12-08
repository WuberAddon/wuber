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

-- eight rows in the Game facts panel, before "Show the answers"
if type(G.PANEL) == "table" then
	local rows = {
		{ "Layer check", "In a group with your second account. Reads UnitPhaseReason on every group member now and for 5 minutes, with the time and each member's zone. Sends nothing.", function() G.PhasePress() end },
		{ "Who probe", "Out of combat. Press three times, about 12 s and 5 s apart: /who with the filter in the text, as a table, and twice in one click (plus once from a timer). Never opens the Who window; sends nothing to anyone.", function() G.WhoPress() end },
		{ "Eats facts", "Any character (and on a Mage too). Reads the 14 conjured food/water item ids, the 14 Mage spell ids, UnitLevel, and trade target calls. Press twice if it says press again. Sends nothing.", function() G.EatsPress() end },
		{ "Scroll facts", "Any character (and on a Mage holding a Scroll of Liminal Passage if you have one). Reads item 213548 info, spell, count, cooldown, tooltip lines, IsResting, and UninviteUnit availability. Press twice if it says press again. Sends nothing.", function() G.ScrollPress() end },
		{ "2.6.2 facts", "Any character. Reads quest log entries/headers/complete both ways, Hearthstone bind/cooldown, and hooks item tooltips for 30 s (hover your Hearthstone). Sends nothing.", function() G.Facts262Press() end },
		{ "Flight facts", "At a flight master with the map open (and optionally on a dock/tower). Reads every taxi node type and your map position. Never flies or clicks a node.", function() G.Flight262Press() end },
		{ "Sound test", "Any character, sound on. Checks pitch calls, plays a coin sound then 8 built-in sounds 1 s apart, and asks Rising or Not rising. Sends nothing.", function() G.SoundTestPress() end },
		{ "Link test", "Needs a [Wuber] advert in chat. Prints a local [Book] link, checks click hooks, and for 5 min adds [Book] to [Wuber] channel lines while watching for blocks. Sends nothing.", function() G.LinkTestPress() end },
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
	{ "LINK", "Link test (clickable chat link and filter)", "moment", "not pressed yet (press Link test, click [Book], fight within 5 min)" },
}) do G.IDS[#G.IDS + 1] = row end
