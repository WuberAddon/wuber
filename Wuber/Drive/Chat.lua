-- Module: Drive.Chat
-- Purpose: What riders are told and how it leaves (was Drive_Chat.lua).
-- API: W.Drive, DR.TEXT_MAX, DR.ADVERT_MAX, DR.MACRO_MAX, DR.TEMPLATES, DR.PAYTO_TEMPLATES, DR.FREE_TEMPLATES,
--   DR.TEMPLATE_ORDER, DR.PLACEHOLDERS, DR.RAID_TEMPLATES, DR.chat, DR.attempts, DR.Keyword,
--   DR.ServiceName, DR.Guild, DR.Template, DR.PayeeKey, DR.GreetAgain, DR.KeyHasApp, DR.IsPlainSummoner,
--   DR.PayeeBlind, DR.PayeeHasApp, DR.ShortOf, DR.PlacesText, DR.Text, DR.TemplateSpam, DR.SetTemplate,
--   DR.ChatMode, DR.Speaks, DR.RunnerWindow, DR.ModeNow, DR.WhisperChoice, DR.WhisperAllowed, DR.Pending, DR.MarkSent, DR.PriceAsked,
--   DR.PumpChat, DR.WatchEcho, DR.ResetChat, DR.ChatBox, DR.OpenBox, DR.WritesEnglish, DR.SaidLf
--   (localisation: the language other players are written to, and a sentence in it)
-- Internals: (none)
-- Uses: (none)
-- Later: Drive.Net (DR.TakesFare), Drive.Trade (DR.JustTraded) (Drive.Book's DR.GetAppOwed / DR.GetAppSent, Drive.AutoLines' DR.GiftByClick and Drive.Mail's DR.MailOwed / DR.MailSent are
--   reached through DR at run time, from DR.Pending and DR.MarkSent)
-- Events: listens On CHAT_MSG_WHISPER_INFORM, CHAT_MSG_WHISPER, CHAT_MSG_PARTY, CHAT_MSG_PARTY_LEADER,
--   CHAT_MSG_RAID, CHAT_MSG_RAID_LEADER; fires DRIVE_ALERT
-- Standalone: no
-- Test: tests/winners/drive_chat_test.lua
-- From: Drive_Chat.lua 1-563 (Wuber 2.2.1)
--
-- Wuber Drive: what riders are told, and how it leaves this client (agent B).
-- Ported from Ritual Rides 1.4.1's Chat.lua.
--
-- Three ways a whisper can go out (DR.ChatMode):
--
--   macro   it rides as a "/w" line in the big button's macro: your click sends it.
--   box     it is put into the chat box: your Enter sends it.
--   off     nothing is whispered (and "paid" is the end of the ride).
--
-- "auto" (the default) is macro. A macro whisper is checked by its echo (the "To X: ..."
-- line the game shows you); when three in a row show none, auto falls back to the chat box.
-- The client forbids addons to post chat by themselves, so there is no "direct" mode.

local ADDON, W = ...
local Mod = W.Module("Drive.Chat", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str = W.Plain, W.Str

DR.TEXT_MAX = 190   -- what one whisper may hold, so that its macro line still fits
DR.ADVERT_MAX = 200 -- the advert line (W.AdvertPlan adds the [Wuber] tag)
DR.MACRO_MAX = 255  -- what one macro may hold

-- {service} {guild} {dest} {price} {keyword} {name} {paid} {due} {reason} {payto} {places}
-- {summoner} {caster}
DR.TEMPLATES = {
	advert = "{service} - instant summons to {dest} for {price}! Whisper me \"{keyword}\" for an invite.",
	greet = "{service}: summoning you to {dest} now - please accept the summon! The ride is {price}; just open trade with any of us when you land.",
	price = "{service}: a summon to {dest} is {price}. Whisper me \"{keyword}\" and your invite is on its way.",
	pay = "Welcome to {dest}, {name}! Your ride was {price} - please open trade with any of us. Thank you!",
	thanks = "Thank you, {name}! Enjoy {dest} - {service} is here whenever you need a lift.",
	tip = "Thank you for the tip, {name}! Enjoy {dest} - {service} is here whenever you need a lift.",
	short = "Thanks {name}! That was {paid} of {price} - could you trade the remaining {due}? Much appreciated.",
	busy = "{service}: you are already in a group - leave it and whisper me \"{keyword}\" again for your invite.",
	offer = "{service}: saw you need a summon to {dest} - it's {price}. Accept the invite and we'll bring you right over!",
	refuse = "Sorry {name}, {service} won't be summoning you: {reason}.",
	oops = "Sorry {name}, that invite was my mistake. Have a good one!",
	-- 2.1
	where = "{service}: we summon to {places}. Where would you like to go? Whisper me the place.",
	callsum = "{summoner}: please summon {name}",
	raidsum = "Summon coming from {caster} - accept it when it pops",
	raidclick = "Summoning {name} - click the portal please",
	-- round 9 (Y1): only when the driver picks "Get Wuber" for a rider who came without the app (Drive.Book)
	getapp = "Thanks for riding with me! You can also book me with the Wuber addon.",
	-- to a rider we told something, dropped because the driver left the place they asked for
	-- (not in TEMPLATE_ORDER: not edited in Messages; {from} is the place they asked for)
	moved = "Sorry {name}, I've moved to {dest} - no summon to {from} right now.",
	-- decisions round (payment by mail, Drive.Mail): to a rider who left owing; the driver's click sends it.
	-- Not in TEMPLATE_ORDER: not edited in Messages. {due} is what they owe, {payto} the whole name to mail
	mailpay = "You can still pay by mail, {name}: send {due} to {payto} by mail, subject Wuber.",
	-- 2.4 (the decisions round): sent only by itself (Drive.AutoLines, its switch in Messages, off by default), to a
	-- rider without the app who is first in the line and waits for room. The big button never offers it.
	next = "You're next, {name}. I'll invite you as soon as there is room.",
}
-- The defaults when the rider pays somebody else than the one speaking (a Warlock friend
-- summons for a runner, or a crew mate casts): "trade Bea" instead of "any of us". A message
-- the driver wrote is used as written ({payto} works in it either way).
DR.PAYTO_TEMPLATES = {
	greet = "{service}: summoning you to {dest} now - please accept the summon! The ride is {price}; please open a trade with {payto} when you land.",
	pay = "Thanks for riding {service}! Please open a trade with {payto} and type {price}.",
	offer = "{service}: saw you need a summon to {dest} - it's {price}, paid to {payto} by trade. Accept the invite and we'll bring you right over!",
	thanks = "Thank you, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift.",
	tip = "Thank you for the tip, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift.",
}
DR.TEMPLATE_ORDER = { "advert", "greet", "price", "offer", "pay", "thanks", "tip", "short", "busy", "refuse", "oops", "where", "callsum",
	"raidsum", "raidclick", "getapp", "next" }
DR.PLACEHOLDERS = { "name", "price", "dest", "service", "guild", "keyword", "paid", "due", "reason", "payto", "places", "summoner",
	"caster" }
-- kinds only a raid (or the summoner call) uses: no price, no {payto}
DR.RAID_TEMPLATES = { raidsum = true, raidclick = true, callsum = true }

DR.chat = DR.chat or { confirms = 0, misses = 0, failed = false }
DR.attempts = DR.attempts or {} -- [customer key] = { at, confirmed }: whispers waiting for their echo

local function now() return W.Now() end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
end

local function opts()
	local o = call("opts")
	return type(o) == "table" and o or {}
end

local function driveDB()
	local db = W.db
	local d = type(db) == "table" and db.drive or nil
	return type(d) == "table" and d or nil
end

local function templates()
	local d = driveDB()
	if not d then return {} end
	if type(d.templates) ~= "table" then d.templates = {} end
	return d.templates
end

local function changed() call("Changed") end

---------------------------------------------------------------------------
-- The language other players are written to (localisation)
---------------------------------------------------------------------------

-- Lines Wuber writes to OTHER players for the driver (the whispers to riders, the calls in the group, the whisper
-- back) go out in the driver's client language, unless the driver's switch "Write to other players in English"
-- (opts.writeEnglish, off until switched on; read every time a line is made) is on. An English client, and a client
-- whose language is not shown (the language gate, W.Locale.Active), writes the English as before: byte for byte.
-- Only Wuber's own wording is translated, when the line is made: a message the driver wrote and saved goes out as
-- saved, and nothing translated is ever saved, so changing the language or the switch changes no saved data.
-- The "[Wuber]" tag, the request word ("summon") and the advert line stay as they are in every language.
local inEnglish = false -- true while a line is made again in English (its translation did not fit)

function DR.WritesEnglish()
	if inEnglish then return true end
	local loc = W.Locale
	if type(loc) ~= "table" or type(loc.Active) ~= "function" or not loc.Active() then return true end
	return opts().writeEnglish == true
end

-- The words of a line written to other players: out().L["any of us"] is W.L's translation when the line goes out in
-- the driver's language and the English itself when it goes out in English (W.L would give the client's language).
local PLAIN = {
	L = setmetatable({}, { __index = function(_, key) return key end }),
	LC = function(_, text) return text end,
}
local function out()
	if DR.WritesEnglish() then return PLAIN end
	return W
end

-- A sentence written to other players, filled in: the translation of the format key when the line goes out in the
-- driver's language, else the English. A translation that is missing, does not fit its places or is longer than a
-- chat line holds (255 bytes: Cyrillic is 2 bytes a letter, Chinese and Korean 3) gives the English.
-- Returns the line, and the English line (to compare what must stay, like the request word).
function DR.SaidLf(key, ...)
	local english = W.Format(key, ...)
	if DR.WritesEnglish() then return english, english end
	local own = rawget(W.L, key)
	if type(own) ~= "string" or own == "" then return english, english end
	local ok, text = pcall(W.Format, own, ...)
	if not ok or type(text) ~= "string" or text == "" or #text > 255 then return english, english end
	return text, english
end

---------------------------------------------------------------------------
-- The text of a message
---------------------------------------------------------------------------

-- The first request word ("summon"): opts.keywords is a space separated text or a list.
function DR.Keyword()
	local k = opts().keywords
	if type(k) == "table" then
		if type(k[1]) == "string" and k[1] ~= "" then return k[1] end
	elseif type(k) == "string" then
		local first = k:match("([%w]+)")
		if first then return first end
	end
	return "summon"
end

-- The service name riders are told: the character's (spam-checked), else their name.
function DR.ServiceName()
	local s = W.Char().service
	if W.CleanService then
		return (W.CleanService(s, W.Me()))
	end
	if type(s) == "string" and s ~= "" then return s end
	return W.Me()
end

-- {guild}: the guild's name in brackets ("<Moo>"), as 2.0 wrote it; "" without a guild. A
-- message that writes the brackets itself ("<{guild}>") gets them once, not "<<Moo>>". The one
-- DR.Guild (2.2, review #25: two copies disagreed about the brackets).
local function guildName()
	if type(GetGuildInfo) ~= "function" then return "" end
	local ok, g = pcall(GetGuildInfo, "player")
	g = ok and str(g) or nil
	g = g and g:gsub("^<(.*)>$", "%1") or ""
	return g ~= "" and ("<" .. g .. ">") or ""
end
DR.Guild = guildName

local function fill(template, vars)
	template = template:gsub("<{guild}>", "{guild}")
	return (template:gsub("{(%a+)}", function(k)
		local v = vars[k]
		if v == nil then return nil end
		return tostring(v)
	end))
end

local function money(c) return W.Money(c) end

-- The {places} of a message, as a set.
local function placesOf(text)
	local set = {}
	for k in text:gmatch("{(%a+)}") do set[k] = true end
	return set
end

-- Wuber's own wording of a message in the language it is written to other players, or nil: when the line goes out in
-- English, when the template is not Wuber's own wording (the driver's saved words go out as saved), for the advert
-- line, and when the translation is missing or does not keep the English's {places}.
local function spoken(kind, template)
	if kind == "advert" or DR.WritesEnglish() then return nil end
	if template ~= DR.TEMPLATES[kind] and template ~= DR.PAYTO_TEMPLATES[kind] and template ~= DR.FREE_TEMPLATES[kind] then return nil end
	-- (not a literal: the key is the default's English, written out in the tables of defaults in this file, which
	-- stay the identity that is saved, compared and shared with the crew)
	local own = W.L[template]
	if type(own) ~= "string" or own == "" or own == template then return nil end
	local a, b = placesOf(template), placesOf(own)
	for k in pairs(a) do if not b[k] then return nil end end
	for k in pairs(b) do if not a[k] then return nil end end
	return own
end

-- The text a template kind uses now: the driver's own, else the default.
function DR.Template(kind)
	local t = templates()[kind]
	if type(t) ~= "string" or t == "" then t = DR.TEMPLATES[kind] or "" end
	return t
end

---------------------------------------------------------------------------
-- Who a rider pays (2.1: the summoner who cast them)
---------------------------------------------------------------------------

local function str1(v) return type(v) == "string" and v ~= "" and v or nil end

-- Said before anybody casts the rider: who gets the gold may still be open then.
local BEFORE = { price = true, offer = true, next = true }
local function landed(c) return c.state == "arrived" or c.state == "paid" or c.state == "done" end

-- The key of the crew member a rider pays: the one who cast them (c.caster), else the engine's
-- DR.Payee / DR.NextCaster (the one the queue expects to cast them). nil when nobody is known.
-- (3.0.0) While every Warlock may summon, nobody is known before the cast (DR.FareOpen). kind: the message it is for; the greeting
-- goes with the cast itself, so its window names who casts. A rider who landed and nobody saw who cast them: the captain.
function DR.PayeeKey(c, kind)
	if type(c) ~= "table" then return nil end
	local k = str1(c.payee) or str1(call("CastBy", c))
	if not k and kind ~= "greet" and call("FareOpen", c) == true then
		return not BEFORE[kind] and landed(c) and str1(call("CaptainKey")) or nil
	end
	k = k or str1(call("Payee", c.name))
	if not k then k = str1(call("NextCaster", c.name)) end
	return k and (W.Key(k) or k) or nil
end

-- Whether the crew member `key` runs Wuber (a summoner added with "Add anyway", or a raid
-- Warlock without the app, does not: nobody can watch their trades or casts).
function DR.KeyHasApp(key)
	if type(key) ~= "string" or key == "" or key == W.myKey then return true end
	local v = call("SummonerHasApp", key)
	if v ~= nil then return v == true end
	local m = call("CrewEntry", key)
	if type(m) == "table" then return m.app ~= false end
	local raid = call("RaidWarlocks")
	if type(raid) == "table" then
		for _, r in ipairs(raid) do
			if type(r) == "table" and r.key == key then return r.app ~= false end
		end
	end
	return true
end

-- A crew summoner without Wuber (role lock, app false): the runner's button calls them.
function DR.IsPlainSummoner(key)
	if type(key) ~= "string" or key == "" or key == W.myKey then return false end
	if DR.KeyHasApp(key) then return false end
	local m = call("CrewEntry", key)
	if type(m) == "table" then return m.role == "lock" or m.role == "L" end
	local list = call("Summoners")
	for _, k in ipairs(type(list) == "table" and list or {}) do
		if k == key then return true end
	end
	return false
end

-- The rider pays somebody whose trades no Wuber window can see.
function DR.PayeeBlind(c)
	if type(c) == "table" and not c.payee and landed(c) then
		-- (nobody saw who cast them: it may have been the one without Wuber)
		local open, order = call("FareOpen", c)
		for _, k in ipairs(open and order or {}) do if not DR.KeyHasApp(k) then return true end end
	end
	local k = DR.PayeeKey(c)
	return k ~= nil and k ~= W.myKey and not DR.KeyHasApp(k)
end

-- Spec 1.2: false when the rider's payee has no Wuber (no auto-block for them).
function DR.PayeeHasApp(name)
	local c = call("Find", name)
	if type(c) ~= "table" then return true end
	return not DR.PayeeBlind(c)
end

-- The name of a crew key ("Bea Jones").
function DR.ShortOf(key)
	if type(key) ~= "string" or key == "" then return nil end
	local n = call("WhoIs", key)
	if type(n) == "string" and n ~= "" and n ~= "?" then return n end
	return (key:match("^(%S+)") or key):gsub("^%l", string.upper)
end

-- (2.7.1) DR.ShortOf for a screen, a line or a toast (W.ShowName: "Streaming: hide names"). Whispers and net text keep DR.ShortOf.
function DR.ShortShown(key)
	local real = DR.ShortOf(key)
	if type(key) ~= "string" or key == "" or key == W.myKey or not W.StreamOn() then return real end
	return W.ShowName(key, "driver")
end

-- Who a thanks names: the crew member the gold reached (a rider may trade the wrong one), or
-- the payee when this window marked it paid for them (a payee without Wuber).
local function thankedKey(c)
	local cash, p = str1(c.cashier), DR.PayeeKey(c)
	if cash and cash ~= W.myKey then return cash end
	if cash == W.myKey and p and p ~= W.myKey and DR.KeyHasApp(p) then return cash end
	return p or cash
end

-- (2.9.6) "any of us" is right while everybody of the crew takes fares (Warlocks, the driver's own windows, the captain:
-- DR.TakesFare). As soon as somebody only clicks the portal, a rider is told who is paid: "me" when the speaker is, else the
-- summoner's name, or the driver's when no summoner is known.
local function someOnlyClick()
	local list = call("Crew")
	for _, m in ipairs(type(list) == "table" and list or {}) do
		if type(m) == "table" and m.key and call("TakesFare", m.key, m.warlock) == false then return true end
	end
	return false
end

local function fareKey(c, kind)
	local k = DR.PayeeKey(c, kind)
	if k and call("TakesFare", k, true) ~= false then return k end
	return call("CaptainKey") or W.myKey
end

-- (3.0.0) The default for a rider who owes nothing (a gift; a guild ride has its own, below): no word about a trade.
DR.FREE_TEMPLATES = {
	greet = "{service}: summoning you to {dest} now - please accept the summon! The ride is free.",
}
local function isFree(c) return type(c) == "table" and (c.gifted or (call("HeldForPrice", c) or tonumber(c.price) or 1) <= 0) and true or false end

-- The language the words for a rider are in now, and "me" in it. Spanish and Russian say "with me" in one word of its own
-- ("conmigo"), which "a trade with {payto}" cannot make: there it is the speaker's name.
local function saidIn() return DR.WritesEnglish() and "enUS" or W.Locale.Code() end
local NAME_FOR_ME = { esES = true, esMX = true, ruRU = true }
local function paidWord(k)
	if k == W.myKey and not NAME_FOR_ME[saidIn()] then return out().LC("pay to", "me") end
	return DR.ShortOf(k) or W.Me()
end

-- "any of us" as Wuber's own messages say it in every language (Wuber/Locales; esMX as esES), for a text the driver wrote
-- from them: { words, language, what follows the name }. "me" only fits words of the language it is in: else the name.
local OLD_WORDS = {
	{ "any of us", "enUS" },
	{ "einem von uns", "deDE" },
	{ "cualquiera de nosotros", "esES" },
	{ "n'importe lequel d'entre nous", "frFR" },
	{ "l'un de nous", "frFR" },
	{ "\236\160\128\237\157\172 \236\164\145 \236\149\132\235\172\180\236\151\144\234\178\140\235\130\152", "koKR", "\236\151\144\234\178\140" }, -- (matched, never drawn)
	{ "\236\160\128\237\157\172 \236\164\145 \236\149\132\235\172\180\235\130\152", "koKR" }, -- (matched, never drawn)
	{ "qualquer um de n\195\179s", "ptBR" },
	{ "\208\187\209\142\208\177\209\139\208\188 \208\184\208\183 \208\189\208\176\209\129", "ruRU" }, -- (matched, never drawn)
	{ "\230\136\145\228\187\172\228\184\173\231\154\132\228\187\187\228\189\149\228\184\128\228\189\141", "zhCN" }, -- (matched, never drawn)
	{ "\230\136\145\229\128\145\228\187\187\228\189\149\228\184\128\228\186\186", "zhTW" }, -- (matched, never drawn)
}
local PAY_KINDS = { greet = true, price = true, offer = true, next = true, pay = true, short = true }
local function namePaid(text, k, word)
	local lang = saidIn()
	if lang == "esMX" then lang = "esES" end
	for _, w in ipairs(OLD_WORDS) do
		local name = (k ~= W.myKey or w[2] == lang) and word or DR.ShortOf(k) or W.Me()
		-- (a capital first letter too; never inside another word: "many of us")
		local first, rest = w[1]:sub(1, 1), w[1]:sub(2)
		local pattern = first:find("%a") and ("%f[%a][" .. first:upper() .. first .. "]" .. rest .. "%f[%A]") or w[1]
		text = text:gsub(pattern, function() return name .. (w[3] or "") end)
	end
	return text
end

-- {payto}: "me" when the speaker is paid, the payee's short name, or "any of us". Third: the key of who is paid, when the
-- words must name them (someOnlyClick). preview: the Messages editor's draft, which names nobody of the crew by this.
local function payto(c, kind, preview)
	if type(c) ~= "table" then return out().L["any of us"], false end
	if str1(c.payto) then return c.payto, true end
	local thanks = kind == "thanks" or kind == "tip"
	if PAY_KINDS[kind] and not preview and someOnlyClick() then
		local k = fareKey(c, kind)
		return paidWord(k), k ~= W.myKey or kind == "greet" or kind == "pay", k
	end
	local k
	if thanks then k = thankedKey(c) else k = DR.PayeeKey(c, kind) end
	if not k then return out().L["any of us"], false end
	if k == W.myKey then
		-- the speaker ("trade me"); the thanks names them only in a service whose summoners are chosen ("Bea got your 50s")
		if not thanks then return paidWord(k), true end
		local list = call("Summoners")
		if type(list) == "table" and #list > 0 then return DR.ShortOf(k) or out().LC("pay to", "me"), true end
		return paidWord(k), false
	end
	return DR.ShortOf(k) or out().L["any of us"], true
end

-- {places}: where this crew summons to ("Undercity and Orgrimmar").
function DR.PlacesText()
	local list = call("Stations")
	local names = {}
	for _, s in ipairs(type(list) == "table" and list or {}) do
		if type(s) == "table" and s.open ~= false and str1(s.place) then names[#names + 1] = s.place end
	end
	if #names == 0 then
		local d = call("Dest")
		return str1(d) or ""
	end
	if #names == 1 then return names[1] end
	return (DR.SaidLf("%s and %s", table.concat(names, ", ", 1, #names - 1), names[#names]))
end

-- Wuber's own words of a message for this rider: without the trade when nothing is to be paid, else the ones that name who is paid, when that
-- is known. other: payto's second result.
local function ownTemplate(kind, other, c)
	return DR.FREE_TEMPLATES[kind] and isFree(c) and DR.FREE_TEMPLATES[kind] or other and DR.PAYTO_TEMPLATES[kind] or DR.TEMPLATES[kind]
end
function DR.OwnTemplate(kind, c)
	local _, other = payto(c, kind)
	return ownTemplate(kind, other, c)
end

-- (3.0.0) A guild ride on the house. Only a booking through Wuber is one: who has asked in any other way is named the fare.
local function onHouse(c) return type(c) == "table" and c.guildHouse == true end

-- The message filled in, not yet cut: Wuber's own wording in the driver's language comes back cleaned with true when
-- it fits limit bytes, and as nil when it does not (DR.Text then makes the whole line in English).
local function filledAs(service, kind, c, draft, limit)
	local template = DR.Template(kind)
	local to, other, paidKey = payto(c, kind, type(draft) == "string" and draft ~= "")
	local house = onHouse(c) -- (its greeting is made below, out of the usual one)
	if template == DR.TEMPLATES[kind] then template = ownTemplate(kind, other and not house, not house and c or nil) end
	if type(draft) == "string" and draft ~= "" then template = draft end
	local written = template
	if paidKey then template = namePaid(written, paidKey, to) end
	local price = house and 0 or (c and (call("HeldForPrice", c) or tonumber(c.price))) or tonumber(W.Char().price) or W.MIN_PRICE
	local paid = (c and tonumber(c.paid)) or 0
	-- marked paid by hand (no amount seen): the thanks says the fare
	if paid <= 0 and (kind == "thanks" or kind == "tip") then paid = price end
	local dest = call("Dest")
	if type(dest) ~= "string" or dest == "" then dest = (W.DestHere and W.DestHere()) or "" end
	local function who(v)
		if not str1(v) then return "" end
		return DR.ShortOf(W.Key(v) or v) or W.Short(v)
	end
	-- (3.0.0: a greeting goes with the cast, so {caster} is who casts now, not the one whose summon broke off before)
	local by = c and (kind == "greet" and DR.PayeeKey(c, kind) or c.caster)
	local vars = {
		service = service,
		guild = guildName(),
		dest = str1(c and c.movedTo) or (call("MultiStation") == true and str1(c and c.station)) or dest,
		from = c and str1(c.from) or nil,
		price = money(price),
		keyword = DR.Keyword(),
		name = c and c.name and W.Short(c.name) or "",
		-- (a blocked player without a saved reason, DR.Refuse: Wuber's own words, in the language this line is written in)
		reason = c and ((c.noReason and out().L["you are on our blocked list"]) or c.reason) or "",
		paid = money(paid),
		due = money(math.max(0, price - paid)),
		payto = to,
		places = DR.PlacesText(),
		summoner = who(c and c.summoner),
		caster = who(by) ~= "" and who(by) or W.Full(W.Me()),
	}
	if house and kind == "greet" and written == DR.TEMPLATES.greet then
		-- Wuber's own greeting asks for a trade: here two sentences that say there is none. A greeting the driver wrote stays as it is.
		local L = out().L
		local line = W.Clean(L["On the house (guild): nothing to pay, no trade."] .. " " .. fill(L[DR.TEMPLATES.raidsum], vars), 4000)
		if #line <= limit or DR.WritesEnglish() then return line, true end
		return nil
	end
	local own = spoken(kind, template)
	if own then
		-- measured as it is sent: in bytes, names and prices filled in
		local line = W.Clean(fill(own, vars), 4000)
		if #line > limit and to == paidWord(W.myKey) and to ~= W.Short(to) then
			-- the speaker's whole name where a language has no "me" for it: the first name, before the line turns English
			vars.payto = W.Short(to)
			line = W.Clean(fill(own, vars), 4000)
		end
		if #line <= limit then return line, true end
		return nil
	end
	local text = fill(template, vars)
	if paidKey and to ~= W.Short(to) and #W.Clean(text, 4000) > limit then
		-- the whole name does not fit: the first name, before anything of the message is cut off
		vars.payto = W.Short(to)
		text = fill(namePaid(written, paidKey, vars.payto), vars)
	end
	return text
end

-- (3.0.0) Other letters take two or three bytes each: where a line has no room for it, a character's name gives
-- way to the first name, then to what stood there before 3.0.0, a typed one to its first 24 bytes, so that no line is cut that was not.
local function filled(kind, c, draft, limit)
	local service = DR.ServiceName()
	local text, own = filledAs(service, kind, c, draft, limit)
	if not service:find("[\128-\255]") then return text, own end
	for _, short in ipairs(service == W.Me() and { W.Short(service), W.PlainName(service) } or { (W.Clean(service, 24):gsub(" $", "")) }) do
		if own or text and #W.Clean(text, 4000) <= limit then break end
		text, own = filledAs(short, kind, c, draft, limit)
	end
	return text, own
end

-- The filled-in text of one message. `c` is the customer (none for the advert), or for the
-- raid kinds { name, caster, summoner } (keys or names). A blocked player's refusal
-- (DR.refusals) carries name and reason. `draft` (optional): unsaved text to fill instead of
-- the template (the Messages editor's live preview).
-- (4.2.1) "gift": the driver gave them the ride, and no booking in Wuber tells them that there is nothing to pay (Drive.AutoLines, DR.TellGift). No
-- template: it is not edited in Messages. It says "trip", as a rider may drive too, and "ride" or "summon" in so short a whisper is a request
-- (DR.Classify).
function DR.Text(kind, c, draft)
	if kind == "gift" then return (DR.SaidLf("This trip is on me, %s - nothing to pay. Enjoy!", W.Short(c.name))) end
	local limit = kind == "advert" and DR.ADVERT_MAX or DR.TEXT_MAX
	local text, own = filled(kind, c, draft, limit)
	if own then return text end
	if text == nil then
		-- the translation is longer than a whisper holds: the whole line in English, as an English client writes it
		inEnglish = true
		local ok, english = pcall(filled, kind, c, draft, limit)
		inEnglish = false
		if not ok then error(english, 0) end
		text = english
	end
	-- (HUNT-74) an unsaved draft keeps its real length (up to what a message can carry) so the editor's
	-- counter shows it over the limit; Save refuses it. Saved wording is cut at DR.TEXT_MAX as before.
	local max = kind == "advert" and DR.ADVERT_MAX or DR.TEXT_MAX
	if type(draft) == "string" and draft ~= "" and kind ~= "advert" then max = 255 end
	return W.Clean(text, max)
end

-- (3.0.0) Another Warlock's greeting told this rider to pay them, their summon broke off, and now I cast: my greeting goes with my
-- cast, so the last word the rider reads names the one who gets the gold. Not for one who owes nothing, nor for words that name nobody.
function DR.GreetAgain(c)
	local by = type(c) == "table" and c.greeted and str1(c.greetBy)
	if not by or by == W.myKey or (tonumber(call("Due", c)) or 0) <= 0 then return false end
	return DR.Text("greet", c) ~= DR.Text("greet", setmetatable({ payee = by }, { __index = c }))
end

-- Why a message text is refused, or nil: the anti-spam filter on the words the driver wrote
-- (placeholders left out). Short words like "a" and "I" are fine in a sentence (only
-- W.SpamReason's "letters" rule, made for service names, is not applied).
function DR.TemplateSpam(text)
	text = str(text)
	if not text then return nil end
	local words = text:gsub("{%a+}", " ")
	local why = W.SentenceSpam and W.SentenceSpam(words, true) -- (no "letters" rule; a place nickname like Org passes)
	if why == "letters" then why = nil end
	return why
end

local SPAM_WHY = W.LWords(function() return {
	word = W.L["it has a word Wuber doesn't allow (gold selling, links)"],
	digits = W.L["it has a long number in it"],
	link = W.L["it has a web address in it"],
} end)

-- (3.0.0) Whose words a message holds. templateAt[kind]: when this player last wrote it in this window (server seconds; also when they
-- went back to Wuber's words). templateHeard[kind]: the words came from a crew window. TakeTemplate (a crew window's TPL): the
-- player's own words stay, whatever a crew mate's window says when somebody reloads; only a window marked as their own replaces
-- them, and only with words written later. A text saved before 3.0.0 has neither mark: it counts as the player's own until the same
-- words are heard from the crew. Returns true when the words are taken.
function DR.TemplateTime(kind)
	local at = DR.db and type(DR.db.templateAt) == "table" and tonumber(DR.db.templateAt[kind]) or 0
	return at == at and at or 0
end
local function wrote(kind)
	local d = DR.db
	if type(d) ~= "table" then return 0 end
	if type(d.templateAt) ~= "table" then d.templateAt = {} end
	if type(d.templateHeard) == "table" then d.templateHeard[kind] = nil end
	local ok, at = pcall(GetServerTime)
	at = ok and tonumber(at) or 0
	d.templateAt[kind] = at
	return at
end
function DR.TakeTemplate(kind, text, from, at)
	local d = DR.db
	if type(d.templateHeard) ~= "table" then d.templateHeard = {} end
	if type(d.templateAt) ~= "table" then d.templateAt = {} end
	local mine, my, heard = d.templates[kind], DR.TemplateTime(kind), d.templateHeard[kind] == true
	at = type(at) == "string" and at:match("^%d+$") and #at <= 11 and tonumber(at) or 0 -- (ten digits: more than W.Int takes)
	if mine == text and my == 0 then d.templateHeard[kind] = true return true end
	local own = not heard and (mine ~= nil or my > 0)
	if own and not (call("BookOwn", from) == true and at > my) then return false end
	if text == DR.TEMPLATES[kind] then d.templates[kind] = nil else d.templates[kind] = text end
	d.templateHeard[kind], d.templateAt[kind] = true, at > 0 and at or nil
	return true
end

-- Changes one message; nil or "" puts the default back. Shared with the crew (TPL).
-- Returns true, or false and why in plain words.
function DR.SetTemplate(kind, text)
	if type(kind) ~= "string" or not DR.TEMPLATES[kind] then return false, W.L["no such message"] end
	local list = templates()
	text = plain(text)
	if text == nil or (type(text) == "string" and text:gsub("%s", "") == "") then
		list[kind] = nil
		call("Send", "TPL", kind, DR.TEMPLATES[kind], wrote(kind))
		changed()
		return true
	end
	if type(text) ~= "string" then return false, W.L["not a text"] end
	local clean = W.Clean(text, kind == "advert" and DR.ADVERT_MAX or 255)
	-- whispers are cut at DR.TEXT_MAX (and the crew stores that much): a longer one is refused,
	-- so what is saved is what riders read
	-- (ING-06) counted as the rider reads it (names and prices filled in, as the editor's counter does)
	if kind ~= "advert" then
		local price = tonumber(W.Char().price) or W.MIN_PRICE or 5000
		local paid = kind == "tip" and math.floor(price * 1.2) or (kind == "short" and math.floor(price * 0.6)) or price
		local okT, read = pcall(DR.Text, kind, { name = "Dan Rider", key = "dan rider", price = price, paid = paid,
			state = "arrived", reason = W.L["you left without paying last time"], summoner = W.Me() }, clean)
		local n = (okT and type(read) == "string") and #read or #clean
		if n > DR.TEXT_MAX then
			return false, W.Lf("it is %s letters long: whispers are %s at most", n, DR.TEXT_MAX)
		end
	end
	local why = DR.TemplateSpam(clean)
	if why then return false, SPAM_WHY[why] or W.L["the spam filter refused it"] end
	if kind == "advert" and W.AdvertOwnText then
		local line, bad = W.AdvertOwnText(clean)
		if not line then return false, bad == "spam" and W.L["the spam filter refused it"] or W.L["it is empty"] end
	end
	-- (3045 answer 4) the editor opens with Wuber's own advert line (place and fare filled in): saving it
	-- unchanged keeps the default, so the place and fare still follow the driver
	local isDefault = clean == DR.TEMPLATES[kind]
	if kind == "advert" and not isDefault and DR.DefaultAdvertLine and clean == DR.DefaultAdvertLine() then
		isDefault = true
		clean = DR.TEMPLATES[kind]
	end
	if isDefault then list[kind] = nil else list[kind] = clean end
	call("Send", "TPL", kind, clean, wrote(kind))
	changed()
	return true
end

---------------------------------------------------------------------------
-- Who speaks, and what is owed
---------------------------------------------------------------------------

function DR.ChatMode()
	local mode = opts().whisperMode
	if mode == "off" or mode == "macro" or mode == "box" then return mode end
	if DR.chat.failed then return "box" end
	return "macro"
end

local function isLeader()
	local v = call("IsLeader")
	if v == nil then return true end
	return v == true
end

-- Is it this window that speaks for a customer? `who` is the crew member the customer dealt
-- with (the caster, the one who was paid); when that one is not around, the leader does.
-- A crew summoner without Wuber can't whisper for us: the runner's window speaks for them
-- (the leader's, when the runner is not in the group).
function DR.Speaks(who)
	if who ~= nil and who == W.myKey then return true end
	if who and DR.units and DR.units[who] and call("IsCrewKey", who) and DR.KeyHasApp(who) then return false end
	if who and not DR.KeyHasApp(who) then return DR.RunnerWindow() end
	return isLeader()
end

-- This window speaks and calls for the runner: the runner's own (A's DR.IsRunner), or the
-- leader's while the runner is not in the group.
function DR.RunnerWindow()
	if call("IsRunner") == true then return true end
	local k = call("CaptainKey")
	if type(k) == "string" and k ~= W.myKey and DR.units and DR.units[k] then return false end
	return isLeader()
end

local function mode()
	local m = call("Mode")
	return m == "raid" and "raid" or "sell"
end
DR.ModeNow = mode

local function sorted()
	local list = call("Sorted")
	return type(list) == "table" and list or {}
end

local function due(c)
	return tonumber(call("Due", c)) or 0
end

-- Only direct askers (whisper, app booking, or crew relay of a direct whisper) get the "already in a group" whisper.
function DR.BusyTells(c)
	if type(c) ~= "table" then return false end
	local src = c.source
	if src == "whisper" or src == "wuber" or c.auto == "whisper" then return true end
	if src == "relay" and not c.offer then
		if c.relayFrom then return c.relayFrom == "whisper" end
		return not c.portalAsk and not c.heardVia
	end
	return false
end

-- (2.8.2) Who gets an optional whisper: the saved choice for key ("busyWhisper": the "already in a group"
-- whisper; "mailWhisper": "you can still pay by mail"), "all" (everyone: the default), "wuber" or "none".
function DR.WhisperChoice(key)
	local v = call("Opt", key)
	return (v == "wuber" or v == "none") and v or "all"
end

-- May rider c (a queue customer or a mail offer) get that whisper? "wuber": only when Wuber knows they run
-- Wuber (Drive.Book's DR.HasWuber). Only the whisper is asked: the ride and the payment never are.
function DR.WhisperAllowed(key, c)
	local v = DR.WhisperChoice(key)
	if v == "all" then return true end
	if v == "none" then return false end
	return call("HasWuber", c) ~= nil
end

-- (2.8.2 review) DR.Pending runs on every button refresh: under "wuber" a busy lead's answer is kept on its row
-- (c.busyWuber: a yes, for the ride; c.busyWuberAt: when a no was found, asked again after BUSY_RECHECK seconds,
-- so a rider Wuber learns about later is still told). "all" and "none" ask nothing.
local BUSY_RECHECK = 5
local function busyAllowed(c)
	local v = DR.WhisperChoice("busyWhisper")
	if v ~= "wuber" then return v == "all" end
	if c.busyWuber then return true end
	local t = now()
	if c.busyWuberAt and t - c.busyWuberAt < BUSY_RECHECK and t >= c.busyWuberAt then return false end
	if DR.WhisperAllowed("busyWhisper", c) then
		c.busyWuber, c.busyWuberAt = true, nil
		return true
	end
	c.busyWuberAt = t
	return false
end

-- The whispers this window owes right now, most pressing first: { {c, kind} }.
function DR.Pending()
	local out, t, o = {}, now(), opts()
	if mode() == "raid" then return out end -- a raid hears only raidsum (the button's own step)
	for _, c in ipairs(sorted()) do
		local kind
		if c.oops then
			-- oops step handles this player (whisper + uninvite in Drive.Plan)
		elseif call("PlaceStale", c) == true then
			-- a rider for a place we left: nothing until DR.PlaceSweep drops them
		elseif (c.askWhere or c.noStation or c.elsewhere) and not c.whereTold and not c.elsewhereTold
			and c.state ~= "paid" and c.state ~= "done"
			and (c.heardBy == W.myKey or (c.heardBy == nil and isLeader())) then
			-- a place we don't know, or no station for it: "We summon to Undercity and Orgrimmar"
			kind = "where"
		elseif c.state == "paid" then
			if not c.thanked and DR.Speaks(c.cashier) then kind = (c.paid or 0) > (c.price or 0) and "tip" or "thanks" end
		elseif c.state == "arrived" and call("JustTraded", c.key) then
			kind = nil -- (they may just have paid: nothing is asked of them until that is known)
		elseif c.state == "arrived" then
			local chase = o.remindPay ~= false -- off: the driver is never asked to tell a rider they owe the rest
			if c.wantsPrice and not c.priceTold and not c.walked and due(c) > 0 then
				if c.short then
					if chase and DR.Speaks(c.cashier) then kind = "short" end
				elseif DR.Speaks(c.caster) then
					kind = "pay"
				end
			elseif c.short and not c.shortTold and not c.gifted then
				if chase and DR.Speaks(c.cashier) then kind = "short" end
			elseif chase and (c.tries or 0) > 0 and not c.reminded and not c.shortTold and not c.crewSays and due(c) > 0
				and not c.walked and t - (c.arrivedAt or t) >= 25 and DR.Speaks(c.caster) then
				kind = "pay"
			end
		elseif c.state == "invited" and c.offer and not c.offerTold and isLeader() then
			-- invited from Trade or LookingForGroup: why, and what it costs
			kind = "offer"
		elseif c.state == "lead" and c.heardBy == W.myKey then
			if c.wantsPrice and not c.priceTold then
				kind = "price"
			elseif c.busy and not c.busyTold and DR.BusyTells(c) and busyAllowed(c) then
				kind = "busy"
			end
		end
		-- (4.2.1) the word that their ride is a gift, where that line can't go by itself (Drive.AutoLines): the big button offers it
		if not kind and c.giftTell and not c.oops and call("GiftByClick", c) == true then kind = "gift" end
		if kind then out[#out + 1] = { c = c, kind = kind } end
	end
	-- riders dropped because we left the place they asked for, who were told something
	local moved = DR.moved
	if type(moved) == "table" then
		local list = {}
		for _, m in pairs(moved) do
			if type(m) == "table" and not m.told and m.name then list[#list + 1] = m end
		end
		table.sort(list, function(a, b) return (a.at or 0) < (b.at or 0) end)
		for _, m in ipairs(list) do out[#out + 1] = { c = m, kind = "moved" } end
	end
	-- round 9 (Y1): "Get Wuber", only where the driver asked for it in the row menu (Drive.Book)
	if DR.GetAppOwed then DR.GetAppOwed(out) end
	-- blocked players who asked again: told why not
	local refusals = DR.refusals
	if type(refusals) == "table" then
		local list = {}
		for _, r in pairs(refusals) do
			if type(r) == "table" and not r.told and r.name then list[#list + 1] = r end
		end
		table.sort(list, function(a, b) return (a.at or 0) < (b.at or 0) end)
		for _, r in ipairs(list) do out[#out + 1] = { c = r, kind = "refuse" } end
	end
	-- decisions round (payment by mail): riders who left owing a moment ago, "you can still pay by mail" (Drive.Mail)
	if DR.MailOwed then DR.MailOwed(out) end
	return out
end

-- (4.2.1) Whether what this whisper says now is Wuber's own greeting of a free ride. Then the rider has read that it is free, and needs no second
-- whisper about their gift.
local function saysFree(c, kind) return kind == "greet" and isFree(c) and DR.Template("greet") == DR.TEMPLATES.greet end

-- The whisper went out (or was handed to you to send).
-- unsent (4.2.1): it was given up, so nobody has read it.
-- free (4.2.1): whether the words that went were the greeting of a free ride; nil when they were written in this moment (saysFree)
function DR.MarkSent(c, kind, unsent, free)
	if type(c) ~= "table" then return end
	W.Log("whisper.out", kind, c.key, DR.ChatMode())
	if kind == "thanks" or kind == "tip" then
		call("Do", "THX", c.name)
	elseif kind == "greet" then
		-- (4.2.1) Wuber's own greeting said that the ride is free; the driver's own words may not have. Only then the rider counts as told
		if free == nil then free = saysFree(c, kind) end
		local said = not unsent and free
		if said then c.giftTell = nil end
		call("GiftSettle", c, said and "heard" or nil)
		call("Do", "GR", c.name)
	elseif kind == "pay" then
		c.reminded = true
		c.priceTold = true
		c.priceAskAt = now()
	elseif kind == "price" then
		c.priceTold = true
		call("FareHeard", c) -- (3.0.0) a lead who offered less knows the price now
	elseif kind == "offer" then
		c.offerTold = true
	elseif kind == "refuse" or kind == "moved" then
		c.told = true
	elseif kind == "short" then
		c.shortTold = true
		c.priceTold = true
		c.priceAskAt = now()
	elseif kind == "busy" then
		c.busyTold = true
	elseif kind == "getapp" then
		if DR.GetAppSent then DR.GetAppSent(c) end
	elseif kind == "gift" then -- (4.2.1: they have been told of their gift)
		c.giftTell = nil
	elseif kind == "mailpay" then
		if DR.MailSent then DR.MailSent(c) end
	elseif kind == "where" then
		c.whereTold = true
		if c.elsewhere then c.elsewhereTold = true end
	end
	changed()
end

-- Once a second. Without whispers ("off") nobody is thanked, so "paid" ends the ride.
-- Everything else waits for a click (the button) or an Enter (the chat box).
function DR.PumpChat()
	if DR.ChatMode() ~= "off" then return end
	for _, w in ipairs(DR.Pending()) do
		if w.kind == "thanks" or w.kind == "tip" then DR.MarkSent(w.c, w.kind) end
	end
end

---------------------------------------------------------------------------
-- macro: the echo tells whether a whisper really left
---------------------------------------------------------------------------

function DR.WatchEcho(list)
	if type(list) ~= "table" then return end
	local entry, any = { at = now() }, false
	for _, c in ipairs(list) do
		if type(c) == "table" and c.key then
			DR.attempts[c.key] = entry
			any = true
		end
	end
	if not any then return end
	W.After(6, function()
		if entry.confirmed then return end
		local chat = DR.chat
		chat.misses = chat.misses + 1
		for _, c in ipairs(list) do if type(c) == "table" and c.key then W.Log("whisper.failed", "own-line-never-showed-up", c.key) end end
		local mode = opts().whisperMode
		if chat.confirms == 0 and chat.misses >= 3 and not chat.failed and (mode == nil or mode == "auto") then
			chat.failed = true
			W.Log("whisper.failed", "from-now-on-through-the-chat-box")
			W.Fire("DRIVE_ALERT", W.L["No whisper sent by the button showed up in your chat. From now on a whisper goes into the chat box and your Enter sends it."], "info")
			changed()
		end
	end)
end

-- "Send whispers by the button again" (Settings, /wuber drive mode).
function DR.ResetChat()
	DR.chat.failed = false
	DR.chat.confirms, DR.chat.misses = 0, 0
	changed()
end

local function resolve(name)
	local k = call("ResolveKey", name)
	if type(k) == "string" then return k end
	return W.Key(name)
end

W.On("CHAT_MSG_WHISPER_INFORM", function(text, target)
	target = str(target)
	if not target then return end
	local key = resolve(target)
	if not key then return end
	-- (3.0.0) the driver told them the price in their own words
	local lead = call("Find", target)
	local costs = lead and call("HeldForPrice", lead)
	local named = costs and call("OfferedPrice", str(text))
	if named and named >= costs then call("FareHeard", lead) end
	local entry = DR.attempts[key]
	if entry and now() - entry.at < 10 and not entry.confirmed then
		entry.confirmed = true
		DR.chat.confirms = DR.chat.confirms + 1
		DR.chat.misses = 0
	end
	-- the reminder counts as sent only when the whisper IS its line (same words), however
	-- long the line waited in the box; a different whisper to the same rider is not it
	local b = DR.boxed
	if b and b.key == key and b.text and str(text) == b.text then
		DR.boxed = nil
		DR.MarkSent(b.c, b.kind, nil, b.free) -- (4.2.1: free, as it was when these words were written)
	end
end)

-- A landed rider asked the price in a whisper, party or raid chat: queue the reminder for the
-- next big-button click (never sends chat itself).
function DR.PriceAsked(text, sender)
	if not DR.on or call("Role") ~= "driver" or call("Selling") ~= true then return false end
	text, sender = str(text), str(sender)
	if not text or not sender then return false end
	local c = call("Find", sender)
	if type(c) ~= "table" or c.state ~= "arrived" or c.walked then return false end
	if due(c) <= 0 then return false end
	if call("Classify", text) ~= "price" then return false end
	if c.wantsPrice and not c.priceTold then return false end
	if c.priceAskAt and now() - c.priceAskAt < 20 then return false end
	c.wantsPrice = true
	c.priceTold = nil
	changed()
	return true
end

local function onPriceAsk(text, sender) DR.PriceAsked(text, sender) end
for _, ev in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" }) do
	W.On(ev, onPriceAsk)
end
W.On("CHAT_MSG_WHISPER", function(text, sender) call("HearThank", text, sender) end)

---------------------------------------------------------------------------
-- box: the line waits in the chat box for your Enter
---------------------------------------------------------------------------

-- Puts a line into the chat box, one frame later (a slash command runs inside the box's
-- own send, which empties the box right after). Returns whether a chat box was there.
function DR.ChatBox(text)
	local open = (type(ChatFrameUtil) == "table" and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
	if type(open) ~= "function" then
		W.Print(W.Lf("type this in chat: %s", tostring(text)))
		return false
	end
	W.After(0, function() pcall(open, text, DEFAULT_CHAT_FRAME) end)
	return true
end

-- The whisper `kind` for customer c, into the chat box (twice at most, then given up).
function DR.OpenBox(c, kind)
	if type(c) ~= "table" then return false end
	c.boxed = c.boxed or {}
	if (c.boxed[kind] or 0) >= 2 then
		-- offered twice and not sent: not asked a third time
		DR.boxed = nil
		DR.MarkSent(c, kind, true) -- (4.2.1: true, nobody has read it)
		return false
	end
	c.boxed[kind] = (c.boxed[kind] or 0) + 1
	local line = DR.Text(kind, c)
	DR.boxed = { c = c, kind = kind, key = c.key or W.Key(c.name), at = now(), text = str(line),
		free = saysFree(c, kind) } -- (4.2.1: the ride may become a gift while the words with the fare still stand in the box)
	return DR.ChatBox("/w " .. W.Tell(c.name) .. " " .. line)
end
