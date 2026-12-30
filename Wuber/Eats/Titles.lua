-- Module: Eats.Titles
-- Purpose: Wuber Eats (2.6.0): the Mage's lowly delivery titles (the maintainer's ladder, Q7 B) and what is said
--   at a promotion. The count is VERIFIED deliveries (EATS "delivered" on the Mage's side: E4's delivery proof or the buyer's
--   "I got it"), in Drive.Rank's verified-count pattern with its own counter, and the crew rule's twin: a delivery
--   counts only for a buyer who ordered through Wuber (an order this client accepted), once per order, once per buyer
--   per day, never for the Mage's own group (a buyer invited by Wuber for this order still counts), guild or known alts (DR.IsCrewKey / DR.BookOwn, as Net.Outreach's ownKey;
--   the characters of the Mage's own saved data). The beacon carries only the rank number (Eats.Mage reads
--   Eats.TitleRank); each client shows the title in its own language (Eats.TitleName). A promotion is said once,
--   ever: a line at the top of Wuber's window the next time it is open (UI.Moments, on EATS "title"; a toast until 3.0). Titles are labels: they wrap. "Counted by the Mage's own Wuber." (Eats.TitleTip) says the rank is
--   self-reported.
-- API: Eats.TITLE_STEPS, Eats.TitleCount, Eats.TitleRank, Eats.TitleName, Eats.TitleToast, Eats.TitleTip
-- Internals: NAMES, TOASTS, counted, store, today, rosterHas, ownCharacter, notCounted, delivered
-- Uses: Eats.Core, Eats.Switch, Eats.Order
-- Later: Eats.Mage (the beacon's rank), UI.Eats.Shop (the Mage row), UI.Eats.Tracker (the courier tag),
--   UI.Eats.Console (console.title)
-- Events: listens Listen EATS; fires EATS ("title", rank: a promotion)
-- Standalone: no
-- Test: tests/eats/titles_test.lua
-- From: new in Wuber 2.6.0
--
-- Saved (this character, W.Char()): eatsTitle = { n (verified deliveries), seen (buyer key -> the day it last counted),
-- toasted (the highest rank that was said) }. Never a position, never an order.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Titles", { "Eats.Core", "Eats.Switch", "Eats.Order" })
if not Eats.ENABLED then return end

-- verified deliveries for ranks 0-6 (the maintainer's ladder, 4 Dec)
Eats.TITLE_STEPS = { 0, 1, 5, 15, 30, 60, 120 }

local NAMES = W.LWords(function() return {
	r0 = W.L["Unpaid Intern"], -- a label: drawn by a T.Para line (wraps; the console or card grows)
	r1 = W.L["Water Boy"], -- a label: drawn by a T.Para line (wraps)
	r2 = W.L["Crumb Courier"], -- a label: drawn by a T.Para line (wraps)
	r3 = W.L["Muffin Mule"], -- a label: drawn by a T.Para line (wraps)
	r4 = W.L["Senior Water Boy"], -- a label: drawn by a T.Para line (wraps)
	r5 = W.L["Assistant to the Regional Baker"], -- a label: drawn by a T.Para line (wraps); the fit test's case
	r6 = W.L["Employee of the Month (Unpaid)"], -- a label: drawn by a T.Para line (wraps)
} end)
local TOASTS = W.LWords(function() return {
	r1 = W.L["Promoted to Water Boy. No raise."], -- the line at the top of the window (it grows)
	r2 = W.L["Crumb Courier. Your bag smells of bread now."], -- the line at the top of the window (it grows)
	r3 = W.L["Muffin Mule. Carry on."], -- the line at the top of the window (it grows)
	r4 = W.L["Senior Water Boy. Same job, longer name."], -- the line at the top of the window (it grows)
	r5 = W.L["Assistant to the Regional Baker. Not 'Assistant Regional Baker'."], -- the line at the top of the window (it grows)
	r6 = W.L["Employee of the Month. The plaque is conjured; it vanishes in 15 minutes."], -- the line at the top of the window (it grows)
	tip = W.L["Counted by the Mage's own Wuber."], -- drawn in a tip card (T.Tip wraps)
} end)

local counted, countedN = {}, 0 -- order ids counted this session (at most 100)

-- the saved tally, created on first use (nil when there is no character yet)
local function store(create)
	local ok, ch = pcall(W.Char)
	if not ok or type(ch) ~= "table" then return nil end
	local s = ch.eatsTitle
	if type(s) ~= "table" then
		if not create then return nil end
		s = { n = 0, seen = {} }
		ch.eatsTitle = s
	end
	if type(s.seen) ~= "table" then s.seen = {} end
	local n = tonumber(W.Plain(s.n))
	s.n = (n and n >= 0) and math.floor(n) or 0
	return s
end

local function today()
	local stamp = 0
	if type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then stamp = v end
	end
	if type(W.DayInfo) == "function" then
		local ok, d = pcall(W.DayInfo, stamp)
		if ok and type(d) == "number" then return d end
	end
	return math.floor(stamp / 86400)
end

function Eats.TitleCount()
	local s = store(false)
	return s and s.n or 0
end

-- Eats.TitleRank([n]) -> 0-6 for n verified deliveries (default: this Mage's own count)
function Eats.TitleRank(n)
	n = tonumber(n) or Eats.TitleCount()
	local rank = 0
	for i, at in ipairs(Eats.TITLE_STEPS) do
		if n >= at then rank = i - 1 end
	end
	return rank
end

-- Eats.TitleName(rank) -> the title in the shown language, or nil outside 0-6
function Eats.TitleName(rank)
	rank = tonumber(W.Plain(rank))
	if not rank or rank ~= math.floor(rank) then return nil end
	return NAMES["r" .. rank]
end

-- Eats.TitleToast(rank) -> what is said at the promotion to ranks 1-6, else nil
function Eats.TitleToast(rank)
	rank = tonumber(W.Plain(rank))
	if not rank or rank < 1 or rank ~= math.floor(rank) then return nil end
	return TOASTS["r" .. rank]
end

function Eats.TitleTip() return TOASTS.tip end

-- the guild roster names this key (guarded; no roster: no)
local function rosterHas(key)
	if type(IsInGuild) ~= "function" or type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then return false end
	local okG, inG = pcall(IsInGuild)
	if not okG or W.Plain(inG) ~= true then return false end
	local okN, n = pcall(GetNumGuildMembers)
	n = okN and tonumber(W.Plain(n)) or 0
	for i = 1, math.min(n, 1000) do
		local ok, name = pcall(GetGuildRosterInfo, i)
		name = ok and W.Str(name) or nil
		if name and (W.Key(name) == key or W.Key((name:gsub("%-[^%-]*$", ""))) == key) then return true end
	end
	return false
end

-- one of the Mage's own characters: in the saved data, the crew, or the own-characters book
local function ownCharacter(key)
	local db = W.db
	if type(db) == "table" and type(db.chars) == "table" and db.chars[key] ~= nil then return true end
	local DR = W.Drive
	if type(DR) ~= "table" then return false end
	for _, name in ipairs({ "IsCrewKey", "BookOwn" }) do
		if type(DR[name]) == "function" then
			local ok, yes = pcall(DR[name], key)
			if ok and yes then return true end
		end
	end
	return false
end

-- why a delivery does not count (the crew rule's twin), or nil
local function notCounted(o)
	local key = o.buyer
	if type(key) ~= "string" or key == "" or key == W.Key(W.Me()) then return "self" end
	local eatsInvited = type(Eats.InvitedForOrder) == "function" and Eats.InvitedForOrder(o.id)
	if type(W.InGroupWith) == "function" and not eatsInvited then
		local ok, yes = pcall(W.InGroupWith, key)
		if ok and yes then return "group" end
	end
	if W.InMyGuild(key) or rosterHas(key) then return "guild" end -- (the first also knows a group member while the game has no list yet)
	if ownCharacter(key) then return "alt" end
	return nil
end

-- EATS "delivered" on the Mage's side: one verified delivery, maybe a promotion
local function delivered(id)
	local o = Eats.Order(id)
	if not (o and o.role == "mage" and o.state == "delivered") or counted[o.id] then return end
	counted[o.id] = true
	countedN = countedN + 1
	if countedN > 100 then counted, countedN = { [o.id] = true }, 1 end
	if notCounted(o) then return end
	local s = store(true)
	if not s then return end
	local day = today()
	if s.seen[o.buyer] == day then return end
	for k, d in pairs(s.seen) do
		if type(d) ~= "number" or d < day then s.seen[k] = nil end
	end
	s.seen[o.buyer] = day
	local was = Eats.TitleRank(s.n)
	s.n = s.n + 1
	local rank = Eats.TitleRank(s.n)
	if rank > was and rank > (tonumber(s.toasted) or 0) then
		s.toasted = rank
		W.Fire("EATS", "title", rank)
	end
end
Mod.delivered = delivered

W.Listen("EATS", function(what, id)
	if what == "delivered" then Eats.Safe("title", delivered, id) end
	-- (the game has no guild list until it is asked for one: asked now, it is there when the food is handed over)
	if what == "accepted" then
		Eats.Safe("title", function()
			local o = Eats.Order(id)
			if o and o.role == "mage" then W.InMyGuild(o.buyer) end
		end)
	end
end)
