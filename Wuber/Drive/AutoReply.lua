-- Module: Drive.AutoReply
-- Purpose: Auto-reply whisper for clear public summon requests (Wuber 2.4).
-- API: W.Drive, DR.REPLY_EVERY, DR.REPLY_MAX, DR.REPLY_AGAIN, DR.PORTAL_REPLY_HOURLY, DR.ReplyText, DR.DealText,
--   DR.ReplyPlace, DR.PortalAsk, DR.PortalSeller, DR.CanReply, DR.ReplyTurn, DR.NoteAsk (2.9.9), DR.TryReply, DR.LastReply, DR.ReplyHeard,
--   DR.ReplyAsked, DR.CanManualReply, DR.ManualReply, DR.ReplyLine, DR.ToldFare (2.9.15), DR.ReplyTurnAmong (2.9.6, for tests)
-- Saved: WuberDB.drive.replied (whom this window whispered, by the hour), .replyTurns (2.9.9: whose askers are whose)
-- Internals: NeedsMageSupplies, supplyWords, NOT_SUPPLY
-- Uses: Drive.Places, Drive.Careful (nothing bound at load: DR.AskedPlaces, DR.PlaceEntry, DR.Norm, DR.DestIn,
--   DR.MultiStation and DR.Careful are called at run time; the list keeps this file after them in the TOC)
-- Later: Drive.Core and Drive.Team (DR.char, DR.units, DR.KeyHasApp, DR.UnitClassKey, DR.Send at run time), Drive.Queue (DR.FareFor, DR.finished, DR.SamePlace, DR.DEAL_KEEP, DR.Busy, DR.NeverRider, DR.ServedPlaces, DR.AskedFor, DR.CanInvite, DR.Travelling, DR.Classify,
--   DR.Count, DR.FreeSeats, DR.customers, DR.units, DR.leftEarly, DR.LEFT_EARLY_KEEP at run time), Drive.Service (DR.Selling at run time), Drive.Book (DR.ServeHold at run time),
--   Net.Beacons (Mod.Riding, Mod.LastSaid, Mod.RidesHere, Mod.HeardHere, Mod.SpeakOn at run time), Net.DriverList (FreeOnly at run time)
-- Events: (none)
-- Standalone: no
-- Test: tests/v24/autoreply_test.lua
-- From: (new, Wuber 2.4)
--
-- Drive.AutoReply: sends at most one whisper per player per hour when a clear public request
-- names one place this driver serves. Strict on purpose: when in doubt, no whisper.
--
-- THE ONE EXCEPTION TO "no chat from addon code" (the author's rule of 21 Nov 2026; CLAUDE.md, "Secure and
-- hardware-click rules"). sendWhisper below is the only call in Wuber that sends a chat line by itself.
-- tools/check.lua (check 8) and the fake game (tests/harness.lua, H.replyRule) fail any other. The limits are
-- hard rules: one whisper, to one player whose public line the careful gate called a clear request for one
-- place this driver serves, to their full two-part name, at most once per person per hour (remembered in the
-- saved table), never in combat, in an instance or while a ride is in progress, never to anyone in
-- the group. (2.9.15) In a raid group outside an instance it goes out as in a party: drivers
-- use one to fit more riders. Never add a second call and never loosen a limit without the author's yes.
--
-- THE REPLY BUTTON (the author's yes of 8 Dec 2026): DR.ManualReply sends one whisper through the same
-- sendWhisper on a driver's click of the row's Reply button. It skips ONLY (1) the strict reading of the
-- public line, (2) DR.ReplyTurn, (3) DR.Busy (mid-ride), and (4) the automatic-whisper settings
-- (autoInvite, watchPublic, autoReply, ChatMode). Every other limit stays: once per person per hour
-- (re-allowed after a newer public request from that person, with a DR.REPLY_AGAIN = 10 s floor), 30/hr
-- and 8 s gap (10/hr portals) shared with automatic whispers, never in combat/instance, never to
-- group/blocked/held/riders/drivers/self, only while open and able to invite, one lead per click.

local _, W = ...
local Mod = W.Module("Drive.AutoReply", { "Drive.Places", "Drive.Careful" })

W.Drive = W.Drive or {}
local DR = W.Drive

DR.REPLY_EVERY = 3600
DR.REPLY_MAX = 200
-- (r51 SEC-M2) An overall limit on top of "once an hour per asker": Wuber's own whisper-backs leave at least
-- 8 s apart and at most 30 an hour in all, so a busy channel can never trip the game's spam limit on the driver.
-- 8 s x 30 = 4 minutes of whispering at the full rate; 30 an hour is one stranger every two minutes on average.
DR.REPLY_GAP = 8
DR.REPLY_HOURLY = 30
DR.PORTAL_REPLY_HOURLY = 10
DR.REPLY_AGAIN = 10

local sentAt = {} -- W.Now() of each whisper-back sent, oldest first (this session only)
local portalSentAt = {} -- W.Now() of each portal whisper-back sent in the last hour

local sessionReplied = {}
local askedAt = {} -- key -> wallNow() of newest public request heard this session (at most DR.REPLY_MAX entries)
local lastReply = nil

local function wallNow()
	local t = type(time) == "function" and time() or 0
	return W.Num(t) or 0
end

local function validRecent(stamp, now)
	local s = W.Num(stamp)
	if not s then return false end
	return math.abs(now - s) < DR.REPLY_EVERY
end

local function repliedDB(create)
	local db = type(DR.db) == "table" and DR.db
		or (type(W.db) == "table" and type(W.db.drive) == "table" and W.db.drive) or nil
	if not db then return nil end
	local r = db.replied
	if type(r) ~= "table" then
		if not create then return nil end
		r = {}
		db.replied = r
	end
	return r
end

local function alreadyReplied(key, now)
	local r = repliedDB(false)
	local stamp = r and r[key]
	if stamp == nil then return false end
	if validRecent(stamp, now) then return true end
	local sess = sessionReplied[key]
	if sess and sess.wall == stamp and W.Now and W.Now() - sess.mono < DR.REPLY_EVERY then
		return true
	end
	return false
end

-- Remembers that key was whispered at now. False when there is nowhere to remember it (then nothing is sent).
local function recordReply(key, now)
	local r = repliedDB(true)
	if not r then return false end
	local count = 0
	for k, v in pairs(r) do
		if not validRecent(v, now) then
			r[k] = nil
		else
			count = count + 1
		end
	end
	if r[key] == nil then
		while count >= DR.REPLY_MAX do
			local oldK, oldT
			for k, v in pairs(r) do
				local tv = W.Num(v) or 0
				if not oldK or tv < oldT or (tv == oldT and tostring(k) < tostring(oldK)) then
					oldK, oldT = k, tv
				end
			end
			if not oldK then break end
			r[oldK] = nil
			count = count - 1
		end
	end
	r[key] = now
	sessionReplied[key] = { wall = now, mono = (W.Now and W.Now()) or 0 }
	return true
end

-- Records that this person made a public request now (session only, capped at DR.REPLY_MAX).
-- Used by the manual Reply button to allow one re-reply after a newer public request (>= DR.REPLY_AGAIN s).
local function recordAsked(nameOrKey)
	local clean = W.SplitName and W.SplitName(nameOrKey) or W.Str(nameOrKey)
	local key = clean and clean ~= "" and (W.Key and W.Key(clean) or clean) or nil
	if not key or key == "" or #key > 80 then return false end
	local now = wallNow()
	if askedAt[key] == nil then
		local count = 0
		for _ in pairs(askedAt) do count = count + 1 end
		while count >= DR.REPLY_MAX do
			local oldK, oldT
			for k, v in pairs(askedAt) do
				local tv = W.Num(v) or 0
				if not oldK or tv < oldT or (tv == oldT and tostring(k) < tostring(oldK)) then
					oldK, oldT = k, tv
				end
			end
			if not oldK then break end
			askedAt[oldK] = nil
			count = count - 1
		end
	end
	askedAt[key] = now
	return true
end

function DR.ReplyAsked(nameOrKey)
	return recordAsked(nameOrKey)
end

-- (#72, multibox) A crew window told us it whispered this asker: the same hour holds here, so a sister window never
-- answers the same stranger again, whatever happens to the first one. Nothing is sent. Only the crew's own windows
-- reach this (Drive.Team believes a group fact from a crew member alone).
function DR.ReplyHeard(askerKey)
	local key = W.Str(askerKey)
	if not key or key == "" or #key > 80 then return false end
	local ok = recordReply(key, wallNow())
	if ok and DR.ReplyNote then DR.ReplyNote(key, false, "already whispered within the hour", "auto") end
	return ok
end

-- Tells the crew's windows that key was whispered, so none of them whispers it again within the hour. Not sent
-- without a crew (a window on its own, or a party of strangers, hears nothing).
local function tellCrew(key)
	if not (DR.Send and DR.char and DR.char().captain ~= nil) then return end
	local ch = DR.char()
	if ch.captain == "" and #(ch.crew or {}) == 0 then return end
	DR.Send("RPL", key)
end

local function replyTarget(sender)
	local clean = W.SplitName and W.SplitName(sender) or W.Str(sender)
	if not clean or clean == "" then return nil, nil end
	local target = W.Tell and W.Tell(clean) or nil
	if type(target) ~= "string" or not target:match("^[^%s%-]+%-[^%s%-]+$") then
		return nil, nil
	end
	return target, clean
end

local function sameKnown(a, b)
	if W.SamePlace and W.SamePlace(a, b) then return true end
	local ea = DR.PlaceEntry and DR.PlaceEntry(a)
	local eb = DR.PlaceEntry and DR.PlaceEntry(b)
	if ea and eb then return ea == eb end
	if DR.Norm then return DR.Norm(a) == DR.Norm(b) end
	return a == b
end

local function servedList()
	if type(DR.ServedPlaces) == "function" then
		local list = DR.ServedPlaces()
		if type(list) == "table" and #list > 0 then return list end
	end
	local d = W.Str(DR.Dest and DR.Dest())
	if d and d ~= "" and d ~= "Unknown" and (not W.ExactPlace or W.ExactPlace(d)) then
		return { d }
	end
	return nil
end

local function sendWhisper(line, target)
	local ci = rawget(_G, "C_ChatInfo")
	if type(ci) ~= "table" or W.LabStranger(target) then return false end
	ci.SendChatMessage(line, "WHISPER", nil, target)
	return true
end

local function shortPlace(place)
	local p = W.ExactPlace and W.ExactPlace(place)
	return (p and p.short) or place
end

-- (localisation) A sentence of the whisper back, in the language other players are written to (Drive.Chat's
-- DR.SaidLf: the driver's client language unless "Write to other players in English" is on; English when the
-- translation is missing, broken or over 255 bytes). The asker whispers back the request word and the place, which
-- the whisper reader takes only in these words: a translation that lost "summon <short>" gives the English too.
local function saidLf(key, short, ...)
	if type(DR.SaidLf) ~= "function" then return W.Format(key, ...) end
	local line, english = DR.SaidLf(key, ...)
	if line ~= english and not line:find('"summon ' .. short .. '"', 1, true) then return english end
	return line
end

-- copper (2.9.15): the fare it names; without one the line names no price.
function DR.ReplyText(place, copper)
	place = W.Str(place)
	copper = tonumber(copper)
	if not place or place == "" then return nil end
	local short = shortPlace(place)
	if copper and copper > 0 then
		return saidLf('I\'m in %s and can summon you here for %s. Whisper me "summon %s".', short, place, W.Money(copper), short)
	end
	return saidLf('I\'m in %s and can summon you here. Whisper me "summon %s".', short, place, short)
end

-- (accept lower price) The same one whisper for an asker whose own price the driver accepts: it names THEIR price
-- (never the driver's own) and how to go on, in the same words as the normal one.
function DR.DealText(place, copper)
	place = W.Str(place)
	copper = tonumber(copper)
	if not place or place == "" or not copper or copper <= 0 then return nil end
	local short = shortPlace(place)
	return saidLf('Deal: I\'m in %s and can summon you here for %s. Whisper me "summon %s".', short, place, W.Money(copper), short)
end

-- (2.9.15) What each whisper back named, [asker] = { fare, place, at } (memory only): for DR.DEAL_KEEP seconds they are asked
-- for no more than that (Drive.Queue, keepTold), also after WUBER HOUR ended, the driver raised the price or their row expired.
local told = {}
local function noteTold(key, place, fare)
	local t = W.Now()
	for k, e in pairs(told) do if t - e.at > DR.DEAL_KEEP then told[k] = nil end end
	if fare then told[key] = { fare = fare, place = place, at = t } end
end

-- The fare this player was told for a ride to place (nil: any) and its place, or nil. It is for one ride: none once they have ridden.
function DR.ToldFare(key, place)
	local e = key and told[key]
	if not e or W.Now() - e.at > DR.DEAL_KEEP or (DR.finished[key] or -1) >= e.at then return nil end
	if place and not DR.SamePlace(place, e.place) then return nil end
	return e.fare, e.place
end

local PORTAL_WORDS = { portal = true, portals = true, poral = true, porals = true, protal = true, portl = true, tele = true, teleport = true }
local PORTAL_WANT = {
	wtb = true, lf = true, lfs = true, lfg = true, looking = true, lookin = true,
	need = true, needs = true, needing = true, any = true, anyone = true, anybody = true,
	someone = true, somebody = true, buying = true, buy = true, paying = true, pay = true,
	want = true, wanting = true, wanted = true, pls = true, plz = true, please = true, iso = true,
}
local PORTAL_SOFT_SELL = { whisper = true, whisp = true, wisp = true, ready = true }

local function edit1(a, b)
	local la, lb = #a, #b
	if math.abs(la - lb) > 1 then return false end
	if la == lb then
		local d = 0
		for i = 1, la do
			if a:byte(i) ~= b:byte(i) then
				d = d + 1
				if d > 1 then return false end
			end
		end
		return d == 1
	end
	if la > lb then a, b, la, lb = b, a, lb, la end
	local i, j, d = 1, 1, 0
	while i <= la and j <= lb do
		if a:byte(i) ~= b:byte(j) then
			d = d + 1
			if d > 1 then return false end
			j = j + 1
		else
			i, j = i + 1, j + 1
		end
	end
	return true
end

local function isPortalTypo(w)
	if PORTAL_WORDS[w] then return true end
	if #w >= 5 and #w <= 9 then
		return edit1(w, "portal") or edit1(w, "teleport")
	end
	return false
end

local function hasPhrase(norm, p)
	return (" " .. norm .. " "):find(" " .. p .. " ", 1, true) ~= nil
end

-- (2.8.2 sweep) an arrow, or a dash between two place names ("OG-UC"), reads as "to": Drive.Places's own reading
local function arrowText(text)
	local places = W.Mod and W.Mod("Drive.Places") or nil
	if places and places.Arrows then return places.Arrows(text) end
	return (text:gsub(">+", " to "))
end

-- (#862) A Mage selling portals, in a line that asks for nothing: "tips", "portals up", or the advert shape plural
-- "Ports"/"Portals" + "to <place>" + "from <place>" in either order (the maintainer, 14 Dec). "WTS", "selling",
-- "port service" and a price are refused elsewhere in DR.PortalAsk. One "port from X to Y" is a buyer.
function DR.PortalSeller(text)
	text = W.Str(text)
	if not text or text:find("?", 1, true) then return false end
	local norm = DR.Norm and DR.Norm(arrowText(text)) or text:lower()
	local words = {}
	for w in norm:gmatch("%S+") do
		if PORTAL_WANT[w] or w == "lfm" then return false end
		words[#words + 1] = w
	end
	for _, p in ipairs({ "port me", "ports me", "tp me", "can i", "can you", "can u", "could i", "could you" }) do
		if hasPhrase(norm, p) then return false end
	end
	-- "me" keeps these words from deciding ("portal me to X, tips"); the advert shape below is still asked ("ask me")
	if (hasPhrase(norm, "tips") or hasPhrase(norm, "portals up") or hasPhrase(norm, "ports up")) and not hasPhrase(norm, "me") then
		return true
	end
	if not (hasPhrase(norm, "ports") or hasPhrase(norm, "portals")) then return false end
	local to, from = false, false
	for i, w in ipairs(words) do
		local nxt = words[i + 1]
		-- ("if" is Ironforge after "to" or "from"; the place reader skips it as an English word)
		if nxt and DR.PlaceEntry and (nxt == "if" or DR.PlaceEntry(nxt) or (words[i + 2] and DR.PlaceEntry(nxt .. " " .. words[i + 2]))) then
			if w == "to" or w == "2" then to = true elseif w == "from" then from = true end
		end
	end
	return to and from
end

function DR.PortalAsk(text)
	text = W.Str(text)
	if not text or text == "" or #text > 160 then return nil, "no text" end
	if DR.HasGameLink and DR.HasGameLink(text) then return nil, "game link" end
	if text:lower():find("[wuber]", 1, true) then return nil, "wuber tag" end
	local norm = DR.Norm and DR.Norm(arrowText(text)) or text:lower()
	local words = {}
	for w in norm:gmatch("%S+") do words[#words + 1] = w end
	local carefulMod = W.Mod and W.Mod("Drive.Careful") or nil
	if carefulMod and carefulMod.PublicFalsePositive and carefulMod.PublicFalsePositive(words) then
		return nil, "no asking shape"
	end
	local buyer, want, sellish = false, text:find("?", 1, true) ~= nil, false
	for _, w in ipairs(words) do
		if w == "wtb" or w == "lf" or w == "lfs" or w == "lfg" then buyer = true end
		if PORTAL_WANT[w] then want = true end
	end
	-- (#1131; 2.8.2 sweep: a buyer's "do you also carry water?" sells nothing)
	if carefulMod and carefulMod.SellerPhrase and carefulMod.SellerPhrase(norm, buyer) then return nil, "seller word" end
	local placesMod = W.Mod and W.Mod("Drive.Places") or {}
	local sellTbl = type(placesMod.SELL) == "table" and placesMod.SELL or {}
	local sellishTbl = type(placesMod.SELLISH) == "table" and placesMod.SELLISH or {}
	local advPhrases = type(placesMod.ADVERT_PHRASES) == "table" and placesMod.ADVERT_PHRASES or {}
	local hasPortal, startsPortal = false, false
	for i, w in ipairs(words) do
		if sellTbl[w] and not (buyer and PORTAL_SOFT_SELL[w]) then return nil, "seller word" end
		if sellishTbl[w] then sellish = true end
		if isPortalTypo(w) then
			hasPortal = true
			if i == 1 then startsPortal = true end
		elseif w == "port" or w == "ports" then
			local nxt, prv = words[i + 1], words[i - 1]
			local nxt2 = nxt and words[i + 2] and (nxt .. " " .. words[i + 2]) or nil
			if nxt == "to" or nxt == "2" or nxt == "me" or prv == "mage"
				or (buyer and nxt == "from")
				or (nxt == "sum" or nxt == "summ" or nxt == "summon" or nxt == "summons")
				or (nxt and DR.PlaceEntry and (DR.PlaceEntry(nxt) ~= nil or (nxt2 and DR.PlaceEntry(nxt2) ~= nil))) then
				hasPortal = true
				if i == 1 and (nxt == "to" or nxt == "2" or nxt == "from" or nxt == "me") then startsPortal = true end
			end
		elseif w == "tp" then
			local nxt = words[i + 1]
			if nxt == "to" or nxt == "2" or nxt == "me" then
				hasPortal = true
			end
		end
	end
	if not hasPortal then return nil, "no portal word" end
	local padded = " " .. norm .. " "
	if padded:find(" %d+ ?[gsc] ") or padded:find(" %d+ ?gold ") or padded:find(" %d+ ?silver ") or padded:find(" %d+ ?copper ") then
		return nil, "price"
	end
	if DR.PortalSeller(text) then return nil, "seller word" end
	if hasPhrase(norm, "port me") or hasPhrase(norm, "tp me") or startsPortal then want = true end
	if not want then return nil, "no asking shape" end
	for _, p in ipairs(advPhrases) do
		if hasPhrase(norm, p) then return nil, "advert phrase" end
	end
	if sellish and not buyer and not text:find("?", 1, true) then return nil, "seller word" end
	if DR.PublicWant and DR.PublicWant(text) == "elsewhere" then return nil, "elsewhere" end
	local served = servedList()
	if not served then return nil, "no served place" end
	local asked = DR.AskedPlaces and DR.AskedPlaces(text) or {}
	if #asked == 0 then return nil, "no place named" end
	local toOnly = {}
	for _, p in ipairs(asked) do
		if p.to then toOnly[#toOnly + 1] = p end
	end
	if #toOnly > 0 then
		if #asked > #toOnly then
			local inTo = false
			for _, w in ipairs(words) do
				if w == "to" or w == "2" then inTo = true
				elseif w == "from" or w == "in" or w == "at" then inTo = false
				elseif inTo and (w == "and" or w == "or") then
					return nil, "more than one place"
				end
			end
		end
		asked = toOnly
	end
	local distinct = {}
	for _, p in ipairs(asked) do
		local name = W.Str(p and p.name)
		if name and name ~= "" then
			local seen = false
			for _, d in ipairs(distinct) do
				if sameKnown(d, name) then seen = true break end
			end
			if not seen then distinct[#distinct + 1] = name end
		end
	end
	if #distinct ~= 1 then return nil, #distinct == 0 and "no place named" or "more than one place" end
	local wantPlace, match = distinct[1], nil
	for _, s in ipairs(served) do
		local name = W.Str(s)
		if name and name ~= "" and sameKnown(wantPlace, name) then
			if match and not sameKnown(match, name) then return nil, "more than one place" end
			match = match or name
		end
	end
	if not match then return nil, "place not served" end
	local t1 = DR.ReplyText(match)
	if not t1 or #t1 > 255 then return nil, "reply too long" end
	return match
end

local function replyBackChecks(match)
	local back = "summon " .. shortPlace(match)
	if not (DR.Careful and DR.Careful(back, "whisper") == "invite") then
		return nil, "whisper back would not invite"
	end
	if DR.Classify and DR.Classify(back) ~= "request" then
		return nil, "whisper back is not a request"
	end
	if DR.AskedFor and DR.AskedFor(back) ~= "match" then
		return nil, "whisper back place check failed"
	end
	if DR.MultiStation and DR.MultiStation() then
		local routed = DR.DestIn and DR.DestIn(back)
		if not (routed and sameKnown(routed, match)) then
			return nil, "whisper back would not route here"
		end
	end
	local line = DR.ReplyText(match)
	if not line or #line > 255 then
		return nil, "reply too long"
	end
	return match
end

function DR.ReplyPlace(text)
	text = W.Str(text)
	if not text or text == "" then return nil, "no text" end
	local served = servedList()
	if not served then return nil, "no served place" end
	local asked = DR.AskedPlaces and DR.AskedPlaces(text) or {}
	if #asked == 0 then return nil, "no place named" end
	local distinct = {}
	for _, p in ipairs(asked) do
		local name = W.Str(p and p.name)
		if name and name ~= "" then
			local seen = false
			for _, d in ipairs(distinct) do
				if sameKnown(d, name) then
					seen = true
					break
				end
			end
			if not seen then distinct[#distinct + 1] = name end
		end
	end
	if #distinct == 0 then return nil, "no place named" end
	if #distinct > 1 then return nil, "more than one place" end
	local want, match = distinct[1], nil
	for _, s in ipairs(served) do
		local name = W.Str(s)
		if name and name ~= "" and sameKnown(want, name) then
			if match and not sameKnown(match, name) then
				return nil, "more than one place"
			end
			match = match or name
		end
	end
	if not match then return nil, "place not served" end
	return replyBackChecks(match)
end

-- Is there room under the overall limit right now? (Not recorded against any asker.)
local function underCap(isPortal)
	local now = W.Now and W.Now() or 0
	local fresh = {}
	for _, t in ipairs(sentAt) do
		if now - t < 3600 then fresh[#fresh + 1] = t end
	end
	sentAt = fresh
	local last = sentAt[#sentAt]
	if last and now - last < DR.REPLY_GAP then
		return false, "too soon after the last whisper back"
	end
	if #sentAt >= DR.REPLY_HOURLY then
		return false, "whisper back limit for the hour reached"
	end
	if isPortal then
		local pFresh = {}
		for _, t in ipairs(portalSentAt) do
			if now - t < 3600 then pFresh[#pFresh + 1] = t end
		end
		portalSentAt = pFresh
		if #portalSentAt >= DR.PORTAL_REPLY_HOURLY then
			return false, "portal whisper back limit for the hour reached"
		end
	end
	return true
end

local function isLeftEarly(key)
	local tbl = type(DR.leftEarly) == "table" and DR.leftEarly or nil
	local e = key and tbl and tbl[key]
	if type(e) ~= "table" or e.asked == false then return false end
	local now = W.Now and W.Now() or (type(GetTime) == "function" and GetTime() or 0)
	local keep = DR.LEFT_EARLY_KEEP or 1800
	if now - (e.at or 0) <= keep then return true end
	tbl[key] = nil
	return false
end

local function canReply(sender, isPortal, justRequested, manual)
	if not DR.on or not DR.Role or DR.Role() ~= "driver" then
		return false, "not a driver"
	end
	local target, clean = replyTarget(sender)
	if not target then
		return false, "not a full name"
	end
	local key = W.Key(clean)
	if not key then
		return false, "not a full name"
	end
	if W.myKey and key == W.myKey then
		return false, "yourself"
	end
	if (type(W.InGroupWith) == "function" and W.InGroupWith(key))
		or (type(DR.units) == "table" and DR.units[key] ~= nil) then
		return false, "in your group"
	end
	if W.HeardDriver and W.HeardDriver(key) then
		return false, "another driver"
	end
	local db = DR.db
	if type(db) == "table" and type(db.blocklist) == "table" and db.blocklist[key] then
		return false, "blocked"
	end
	if type(DR.NeverRider) == "function" and DR.NeverRider(key) then
		return false, "never a rider"
	end
	if type(DR.ServeHold) == "function" and DR.ServeHold(key) then
		return false, "not served again yet" -- the driver's own "don't serve again until" (Drive.Book)
	end
	if not manual and (isLeftEarly(key) or DR.InviteHeld and DR.InviteHeld(key)) then
		return false, "not served again yet"
	end
	local c = type(DR.customers) == "table" and DR.customers[key] or nil
	if c and c.state ~= "lead" and c.state ~= "done" and not justRequested then
		return false, "already a rider"
	end
	if not (DR.Selling and DR.Selling()) then
		return false, "not open"
	end
	if DR.LastRide and DR.LastRide() then
		return false, "last ride"
	end
	if not manual then
		local opts = DR.opts and DR.opts() or {}
		if opts.autoInvite ~= true then
			return false, "Inviting riders who whisper you or ask in the app is off"
		end
		if opts.watchPublic ~= true then
			return false, "Listing people who ask for a summon in public chat is off"
		end
		if opts.autoReply == false then
			return false, "Whisper back to public requests is off"
		end
		-- "How whispers leave": only the mode that whispers (macro, which "auto" is) replies by itself. Off sends
		-- nothing; Chat box needs the player's own Enter, so an auto-reply sends nothing there.
		if DR.ChatMode and DR.ChatMode() ~= "macro" then
			return false, "whispers are not set to go by themselves"
		end
	end
	if W.IsBlocked and W.IsBlocked("chat") then
		return false, "the game refuses addon chat"
	end
	if W.IsBlocked and W.IsBlocked("invite") then
		return false, "the game refuses addon invites"
	end
	if DR.IsPaused and DR.IsPaused() then
		return false, "paused"
	end
	if DR.Travelling and DR.Travelling() then
		return false, "travelling"
	end
	if DR.CanInvite and not DR.CanInvite() then
		return false, "cannot invite"
	end
	if W.InCombat and W.InCombat() then
		return false, "in combat"
	end
	if W.InInstance and W.InInstance() then
		return false, "in an instance"
	end
	-- (driver auto pause) away or on a flight (an instance is named above)
	if DR.AutoPauseReason and DR.AutoPauseReason() then
		return false, "paused (away or on a flight)"
	end
	-- (2.5.1) "Keep driving with clickers offline": the reply's words promise a summon right away, so none goes out
	if DR.CrewParked and DR.CrewParked() then
		return false, "clickers offline"
	end
	if not manual and not justRequested and DR.Busy and DR.Busy() then
		return false, "a ride is in progress"
	end
	if DR.inviteHold and W.Now and W.Now() < DR.inviteHold then
		return false, "invites paused"
	end
	if DR.GroupSize and DR.MaxGroup and DR.Count and DR.FreeSeats then
		if DR.FreeSeats() <= 0 then
			return false, "group is full"
		end
	end
	local now = wallNow()
	if alreadyReplied(key, now) then
		if not manual then
			return false, "already whispered within the hour"
		end
		local r = repliedDB(false)
		local stamp = W.Num(r and r[key])
		local asked = W.Num(askedAt[key])
		if not stamp or stamp > now then
			return false, "already whispered within the hour"
		end
		if not asked or asked <= stamp then
			local mins = math.max(1, math.floor((now - stamp) / 60))
			return false, "already whispered within the hour", mins
		end
		local elapsed = now - stamp
		local sess = sessionReplied[key]
		if sess and sess.wall == stamp and W.Now then
			local monoElapsed = W.Now() - sess.mono
			if monoElapsed < elapsed then elapsed = monoElapsed end
		end
		if elapsed < DR.REPLY_AGAIN then
			return false, "asked again: wait a few seconds"
		end
	end
	local room, roomWhy = underCap(isPortal)
	if not room then
		return false, roomWhy
	end
	return true
end

function DR.CanReply(sender, isPortal, justRequested)
	return canReply(sender, isPortal, justRequested, false)
end

-- (the lead's review) One whisper per asker, however many Wuber drivers hear the line: five drivers open in one
-- city would otherwise each whisper the same person. Every driver works out the same answer by itself from the
-- beacons it already has (no new message): among the open Wuber drivers for this place on 2.4.0 or newer (older
-- ones have no auto-reply and would never answer), the lowest number made from the asker's and the driver's keys
-- has the turn, so askers are spread over the drivers. A driver of the other faction is never in W.drivers. If
-- the driver whose turn it is cannot answer (in combat, switched off, a limit used up), nobody whispers and the asker is a
-- lead for everyone, as before 2.4: when in doubt, no whisper. (2.9.9) Only a ride on the way is no doubt: see "the second
-- in line" below.
-- (2.9.6) W.EvenNumber makes that number: it spreads the turns evenly over names that look alike too, which the sum used up
-- to 2.9.5 does not. Both versions are about for a while, so exactly one still has to answer: if the old sum's lowest is a
-- window older than 2.9.6, that window answers, as it believes too (unless its name is next door to mine and only that puts
-- it before me: then I answer as well). Else no old window answers, and the windows from 2.9.6 on settle it among themselves.
-- (4.2.1) A row before 2.9.6 has no turn.
local EVEN_VER = "2.9.6"
-- (2.9.9) THE SECOND IN LINE. A driver who takes the next rider while one is on the way says "open" all through a ride, so
-- turns fall to them, but no whisper ever goes out during one (canReply). Their beacon tells it (Net.Beacons, Mod.Riding), so
-- the driver with the next lowest number, among those whose beacon tells of no ride, answers in their place. The limits of
-- that one are all as ever, and an asker who asks again within the hour still hears from ONE driver:
--  * Only a driver on 2.9.9 or newer is stood in for. An older one answers again as soon as the ride is over, before the
--    others read it. A newer one waits until their own beacon (as it came back: Mod.LastSaid) tells of no ride.
--  * Only a driver on 2.9.9 or newer with a beacon of their own stands in: the others would not count on anybody else. Each
--    window reads itself as the others do, version and all, so everybody comes to the same name.
--  * Whoever hears an ask remembers it for the hour (DR.db.replyTurns), the driver whose turn it is too. First asked with no
--    ride on the way: they may have whispered that asker, so nobody stands in, and they answer when asked after the ride.
--    First asked during a ride: the asker stays with whoever stood in, who answers when asked again if a limit was in the way.
--  * The ride must have been told on the name of the channel I speak on, where all who speak there hear the same words at the
--    same moment (Mod.RidesHere). Drivers can speak on different names, so only those on the riding driver's name stand in.
--  * I stand in only with the lowest number of all who may: also of those I know by whisper alone. Whoever opened lately
--    is heard by the others at once, but hears them on the channel only at their next beacon, five minutes on. Until then
--    their whisper tells of a ride (Mod.RidesHere): the others count on the newcomer from the start.
--  * Whoever speaks on another name than the riding driver leaves the asker to that driver's name for the hour, if somebody
--    there may stand in: they would never know.
-- Nobody hears another driver's whisper, so ONE holds while the same drivers are there. An asker can hear from two, in any
-- version, when they ask again after the drivers changed: the first one closed, is off the list or says busy, or somebody
-- opened. From 2.9.9 on also when the one who stands in did not hear the first ask (they opened after it, or were away).
local SECOND_VER = "2.9.9"
-- (4.2.1) Only who is free now has a turn.
local FREE_VER = "4.2.1"
local function oldTurnScore(askerKey, driverKey)
	local s = askerKey .. "|" .. driverKey
	local h = 7
	for i = 1, #s do
		h = (h * 31 + s:byte(i)) % 2147483647
	end
	return h
end

-- names of one length that differ in the last six letters only: their old sums lie side by side
local function nextDoor(a, b)
	return #a == #b and a:sub(1, -7) == b:sub(1, -7)
end

-- The key with the lowest number; nil for an empty list.
local function lowest(keys, score)
	local best, bestScore
	for _, k in ipairs(keys) do
		local s = score(k)
		if not best or s < bestScore or (s == bestScore and k < best) then best, bestScore = k, s end
	end
	return best
end

-- Whether it is my turn, and whose it is: older = the other keys before 2.9.6, newer = from it on (mine is added).
local function myTurn(ask, myKey, older, newer)
	newer[#newer + 1] = myKey
	local all, isOld = {}, {}
	for _, k in ipairs(newer) do all[#all + 1] = k end
	for _, k in ipairs(older) do all[#all + 1], isOld[k] = k, true end
	local function old(k) return oldTurnScore(ask, k) end
	local first = lowest(all, old)
	if isOld[first] then
		if not nextDoor(first, myKey) then return false, first end
		local rest = {}
		for _, k in ipairs(all) do
			if not (isOld[k] and nextDoor(k, myKey)) then rest[#rest + 1] = k end
		end
		return lowest(rest, old) == myKey, first
	end
	first = lowest(newer, function(k) return W.EvenNumber(ask .. "|" .. k) end)
	return first == myKey, first
end
DR.ReplyTurnAmong = myTurn -- (tests)

-- Keys of the player's own crew Warlocks who run Wuber and stand in my group (Drive.Team and Drive.Core, at run time).
-- Like the beacon drivers above they must be on 2.4.0 or newer (older ones never answer). A crew follows its captain's
-- one place, so no place is compared. A window whose hello has not arrived (DR.apps) is not counted, so it can never
-- hold the turn without being known. Returns the keys, and which of them run a Wuber before 2.9.6.
local function crewDrivers()
	local out, isOld = {}, {}
	local ch = type(DR.char) == "function" and DR.char() or nil
	if type(ch) ~= "table" or type(DR.units) ~= "table" or type(DR.KeyHasApp) ~= "function" then return out, isOld end
	local names = {}
	if type(ch.captain) == "string" and ch.captain ~= "" then names[#names + 1] = ch.captain end
	for _, m in ipairs(type(ch.crew) == "table" and ch.crew or {}) do
		if type(m) == "table" and m.app ~= false and m.name then names[#names + 1] = m.name end
	end
	for _, n in ipairs(names) do
		local k = W.Key(n)
		local app = type(DR.apps) == "table" and k and DR.apps[k] or nil
		if app and k ~= W.myKey and DR.units[k] ~= nil and DR.KeyHasApp(k) and app.role == "L"
			and type(DR.UnitClassKey) == "function" and DR.UnitClassKey(k) == "WARLOCK" then
			-- (a "2.4.2-dev" build counts as 2.4.2)
			local v = tostring(app.version or ""):match("^%d+%.%d+%.%d+")
			local cmp = v and W.CompareVersions and W.CompareVersions(v, "2.4.0")
			if cmp == 0 or cmp == 1 then
				out[#out + 1] = k
				isOld[k] = not W.VerAtLeast(v, EVEN_VER) or nil
			end
		end
	end
	return out, isOld
end

-- (2.9.9) Whose an asker is: DR.db.replyTurns[asker] = when I last heard them ask the driver whose turn it was (me too), or,
-- negative, when I first heard them ask somebody else who stood in for that driver. An hour long and at most DR.REPLY_MAX, as
-- DR.db.replied, and saved like it, so a /reload whispers nobody a second time.
local function turnsDB(create)
	local db = type(DR.db) == "table" and DR.db or nil
	if db and type(db.replyTurns) ~= "table" then db.replyTurns = create and {} or nil end
	return db and db.replyTurns or nil
end

-- "first", "second" (somebody else stood in), or nil: not heard within the hour.
local function askedBefore(ask)
	local t = turnsDB(false)
	local v = t and W.Num(t[ask])
	if not v or not validRecent(math.abs(v), wallNow()) then return nil end
	return v < 0 and "second" or "first"
end

local function noteTurn(ask, second)
	local t = turnsDB(true)
	if not t or askedBefore(ask) == "second" then return end
	local now, n, oldK, oldAt = wallNow(), 0, nil, nil
	for k, v in pairs(t) do
		local at = math.abs(W.Num(v) or 0)
		if not validRecent(at, now) then
			t[k] = nil
		else
			n = n + 1
			if not oldK or at < oldAt or (at == oldAt and k < oldK) then oldK, oldAt = k, at end
		end
	end
	if n >= DR.REPLY_MAX and t[ask] == nil then t[oldK] = nil end
	t[ask] = second and -now or now
end

-- Whom I stood in for, and when (this session): all the others leave them to me for the hour.
local stoodIn = {}
local function noteStoodIn(ask)
	local now, n = wallNow(), 0
	for k, at in pairs(stoodIn) do
		if validRecent(at, now) then n = n + 1 else stoodIn[k] = nil end
	end
	if n < DR.REPLY_MAX then stoodIn[ask] = stoodIn[ask] or now end
end

-- (2.9.9) Who may stand in for driver whose (their key), besides me: the drivers on 2.9.9 who tell of no ride and speak on
-- the same name of the channel, or may do so. known[key] = row, rides[key] = their ride as told on my name. None when whose ride
-- cannot have been told.
local function inLine(whose, known, rides, BeaconsMod)
	local out, mine = {}, BeaconsMod.SpeakOn()
	local on, away = mine, false
	if rides[whose] == nil then
		local told
		told, away = BeaconsMod.RidesElsewhere(known[whose])
		if not told then return out end
		on = known[whose].speaksOn or nil
		if away and on == mine then on = nil end -- (gone on from my name: I do not know where to)
	end
	for dk, o in pairs(known) do
		local at = o.speaksOn
		if dk ~= whose and not rides[dk] and (mine == nil or at ~= false) and (not (on and at) or on == at) then
			local here = rides[dk] ~= nil or BeaconsMod.MayBeHere(o)
			if away and rides[dk] == nil or not away and here then out[#out + 1] = dk end
		end
	end
	return out
end

-- Whether it is my turn to answer this asker; else false and why. Then whose turn it is, and whether they stand in.
function DR.ReplyTurn(askerKey, place, isRelay)
	local myKey = W.Str(W.myKey)
	if not myKey or myKey == "" then
		return true
	end
	local targetPlace = W.Str(place)
	if not targetPlace or targetPlace == "" then
		return true
	end
	if type(W.drivers) ~= "table" then
		return true
	end
	local drivers = {} -- (a driver who is not offered to me takes their turn all the same)
	for k, d in pairs(W.hiddenDrivers or {}) do drivers[k] = d end
	for k, d in pairs(W.drivers) do drivers[k] = d end
	local ask = W.Str(askerKey) or ""
	if stoodIn[ask] and validRecent(stoodIn[ask], wallNow()) then return true end
	local older, newer, taken = {}, {}, {}
	local BeaconsMod = W.Mod("Net.Beacons")
	local known, rides = {}, {} -- (2.9.9: the second in line: the rows on 2.9.9, and what they told of a ride on my name)
	local noTurn, ready = {}, {}
	local function add(dk, old)
		if taken[dk] then return end
		taken[dk] = true
		local to = old and older or newer
		to[#to + 1] = dk
	end
	-- (4.2.1) A row before 2.9.6 has no turn, but for my own crew's windows. A window of an older version does as that version did.
	local said = BeaconsMod.LastSaid()
	local evenOnly = W.VerAtLeast(W.VERSION, FREE_VER)
	local mates, isOld = crewDrivers()
	local mate = {}
	for _, dk in ipairs(mates) do mate[dk] = true end
	for k, d in pairs(drivers) do
		local dk = W.Str(k)
		if dk and dk ~= "" and dk ~= myKey and type(d) == "table" and d.state == "open" then
			local dest = W.Str(d.dest)
			local cmp = W.CompareVersions and W.CompareVersions(d.ver, "2.4.0")
			if dest and dest ~= "" and sameKnown(dest, targetPlace) and (cmp == 0 or cmp == 1) and (not evenOnly or mate[dk] or W.VerAtLeast(d.ver, EVEN_VER)) then
				add(dk, not W.VerAtLeast(d.ver, EVEN_VER))
				if W.VerAtLeast(d.ver, SECOND_VER) then known[dk], rides[dk] = d, BeaconsMod.RidesHere(d) end
				if not W.DriverList.FreeOnly(d) then
					noTurn[dk] = true
				elseif not d.told and W.VerAtLeast(d.ver, FREE_VER) then -- (told: known only from another driver's list, so they may have closed: nobody is left waiting for them)
					ready[#ready + 1] = dk
				end
			end
		end
	end
	-- (#72, multibox) the player's own crew windows in my group are drivers too, whether or not their beacons reached me
	-- (a crew's windows follow the captain's one beacon): the same turn for all of them, so exactly one answers
	local crew, silent = isRelay and {} or mates, {} -- (silent: crew windows with no beacon of their own)
	for _, dk in ipairs(crew) do
		if not taken[dk] then silent[#silent + 1] = dk end
		add(dk, isOld[dk])
	end
	local mine, whose = myTurn(ask, myKey, older, newer)
	local free = false
	if said and said.state == "open" and W.VerAtLeast(said.ver, SECOND_VER) and W.Str(said.dest) and sameKnown(said.dest, targetPlace) then
		rides[myKey] = BeaconsMod.Riding(said)
		free = not rides[myKey] and BeaconsMod.HeardHere()
		if W.VerAtLeast(said.ver, FREE_VER) then -- (4.2.1: my own row as the others read it)
			if not W.DriverList.FreeOnly(said) then noTurn[myKey] = true elseif free then ready[#ready + 1] = myKey end
		end
	elseif not said then
		silent[#silent + 1] = myKey
	end
	-- (they ride with the crew's one beacon, the only one the others hear)
	local crewRides = rides[myKey]
	for _, dk in ipairs(crew) do crewRides = crewRides or rides[dk] end
	for _, dk in ipairs(silent) do rides[dk] = crewRides end
	local had, second = askedBefore(ask), false
	if had ~= "first" and (rides[whose] or rides[whose] == nil and known[whose]) then
		local line = inLine(whose, known, rides, BeaconsMod)
		if rides[whose] and free then line[#line + 1] = myKey end
		if #line > 0 then
			second = true
			whose = lowest(line, function(k) return W.EvenNumber(ask .. "|" .. k) end)
			mine = whose == myKey
		end
	end
	-- (4.2.1) Only who is free now has a turn. A window that names an older version to the others does as that version did.
	if had ~= "first" and noTurn[whose] and (not said or W.VerAtLeast(said.ver, FREE_VER)) then
		if #ready > 0 then
			second = true
			whose = lowest(ready, function(k) return W.EvenNumber(ask .. "|" .. k) end)
			mine = whose == myKey
		elseif not mine then
			whose = nil -- (nobody is free: nothing to remember)
		end
	end
	if not mine or had == "second" then
		return false, "another driver's turn", not mine and whose or nil, second
	end
	return true, nil, whose, second
end

local function deliverReply(key, clean, target, place, line, isPortal, fare)
	local now = wallNow()
	-- (lead review) remembered BEFORE the call, so an error can never whisper the same player twice; a whisper
	-- that cannot be remembered is not sent
	local rdb = repliedDB(false)
	local beforeStamp, beforeSess = rdb and rdb[key], sessionReplied[key]
	if not recordReply(key, now) then
		return false, "nowhere to remember the whisper"
	end
	local ok, sent = W.Try("chat", sendWhisper, line, target)
	if not (ok and sent) then
		-- (prep-242 AU24-11) the game refused: forget it, so the asker is answered next time
		local r = repliedDB(false)
		if r then r[key] = beforeStamp end
		sessionReplied[key] = beforeSess
		return false, (W.IsBlocked and W.IsBlocked("chat")) and "the game refuses addon chat" or "could not send"
	end
	local monoNow = W.Now and W.Now() or 0
	sentAt[#sentAt + 1] = monoNow
	if isPortal then portalSentAt[#portalSentAt + 1] = monoNow end
	tellCrew(key)
	noteTold(key, place, fare)
	lastReply = { to = clean, place = place, at = now }
	return true
end

-- The one whisper back. dealPrice (accept lower price): the asker's own price the driver accepts, and the whisper names it
-- (DR.DealText). (3.0.0) A lead who offered less than the ride costs (DR.HeldForPrice) is told the price: the driver's own
-- "price" whisper when it names it, else the same words as a deal. Second result: whether it was that.
-- (2.9.15) Third result: the fare it names. Everybody else reads what they are charged when they ask now (DR.FareFor), so nobody
-- joins and hears the price only as the summon starts; a deal keeps its words while it is what they pay, and a ride that costs
-- them nothing names no price. name: the asker, when they have no row.
local function replyLine(place, dealPrice, c, name)
	local held = not dealPrice and DR.HeldForPrice and DR.HeldForPrice(c)
	if held then
		local line = DR.Text and DR.Text("price", c)
		if not (line and line:find(W.Money(held), 1, true)) then line = DR.DealText(place, held) end
		return line, true, held
	end
	local fare = dealPrice
	if DR.FareFor then fare = DR.FareFor(c and c.name or name, place) end
	if dealPrice and fare == dealPrice then return DR.DealText(place, dealPrice), false, dealPrice end
	return DR.ReplyText(place, fare), false, fare
end

-- (2.9.9) Whose turn this asker is, remembered for the hour (before anything else is asked: a driver on a ride remembers it too).
-- Returns their key (nil: no name to whisper), the whisper's target, the clean name, whether it is mine, else why not.
local function hearAsk(sender, place, isRelay)
	local target, clean = replyTarget(sender)
	local key = target and W.Key(clean) or nil
	if not key then return nil end
	local turn, turnWhy, whose, second = DR.ReplyTurn(key, place, isRelay)
	if turn and second then noteStoodIn(key) elseif whose then noteTurn(key, second) end
	return key, target, clean, turn, turnWhy
end

-- (2.9.9) A clear ask I leave alone myself (its price is too low for me, Drive.Queue): another driver may whisper them.
function DR.NoteAsk(sender, text)
	local place = DR.ReplyPlace(text) or DR.PortalAsk(text)
	if place then hearAsk(sender, place) end
end

local function tryReply(sender, text, verdict, justRequested, relayPlace, dealPrice)
	local isPortal = (verdict == "portal")
	if verdict ~= "invite" and not isPortal then
		return false, "not a clear request"
	end
	if isPortal and DR.opts and DR.opts().answerPortals == false then
		return false, "Also answer portal requests is off"
	end
	if text and DR.HasGameLink and DR.HasGameLink(text) then
		return false, "game link"
	end
	local isRelay = (not text and relayPlace ~= nil)
	local place, why
	if isRelay then
		local served = servedList()
		if served then
			for _, s in ipairs(served) do
				if sameKnown(relayPlace, s) then place = s break end
			end
		end
		if not place then
			why = "place not served"
		elseif not isPortal then
			place, why = replyBackChecks(place)
		end
	elseif isPortal then
		place, why = DR.PortalAsk(text)
	else
		place, why = DR.ReplyPlace(text)
	end
	if not place then
		return false, why
	end
	local key, target, clean, turn, turnWhy = hearAsk(sender, place, isPortal and isRelay)
	local can, canWhy = DR.CanReply(sender, isPortal, justRequested)
	if not can then
		return false, canWhy
	end
	if not key then
		return false, "not a full name"
	end
	if not turn then
		return false, turnWhy
	end
	local lead = DR.Find and DR.Find(sender) or nil
	local line, named, fare = replyLine(place, dealPrice, lead, sender)
	if not line or #line > 255 then
		return false, "reply too long"
	end
	local ok, whyNot = deliverReply(key, clean, target, place, line, isPortal, fare)
	if ok and named then DR.FareHeard(lead) end
	return ok, whyNot
end

local function manualPlace(c)
	local served = servedList()
	if not served or #served == 0 then
		return nil, "no single place"
	end
	local place, isPortal = nil, false
	local pa = W.Str(c.portalAsk)
	if pa and pa ~= "" then
		for _, s in ipairs(served) do
			if sameKnown(pa, s) then
				place = s
				isPortal = true
				break
			end
		end
	end
	if not place then
		if #served == 1 then
			place = W.Str(served[1])
		else
			local cand = W.Str(c.station) or W.Str(c.askedFor)
			if cand and cand ~= "" then
				for _, s in ipairs(served) do
					if sameKnown(cand, s) then
						place = s
						break
					end
				end
			end
		end
	end
	if not place or place == "" then
		return nil, "no single place"
	end
	local checked, why = replyBackChecks(place)
	if not checked then
		return nil, why
	end
	return checked, nil, isPortal
end

function DR.CanManualReply(c)
	if type(c) ~= "table" then
		return false, "not a lead"
	end
	if c.state ~= "lead" then
		if c.state ~= "done" then
			return false, "already a rider"
		end
		return false, "not a lead"
	end
	if c.source == "whisper" or c.helperOf or c.cameWith or c.busy or c.wantsPrice or c.elsewhere or c.askWhere then
		return false, "not a chat lead"
	end
	if not DR.on or not DR.Role or DR.Role() ~= "driver" then
		return false, "not a driver"
	end
	local place, pWhy, isPortal = manualPlace(c)
	if not place then
		return false, pWhy
	end
	local can, why, mins = canReply(c.name, isPortal, false, true)
	if not can then
		return false, why, mins
	end
	local line = replyLine(place, DR.AgreedPrice and DR.AgreedPrice(c) or nil, c)
	if not line or #line > 255 then
		return false, "reply too long"
	end
	return true, place, isPortal
end

DR.ReplyLine = replyLine

function DR.ManualReply(c)
	local can, placeOrWhy, isPortal = DR.CanManualReply(c)
	if not can then
		return false, placeOrWhy
	end
	local place = placeOrWhy
	isPortal = isPortal == true
	local target, clean = replyTarget(c.name)
	if not target then
		return false, "not a full name"
	end
	local key = W.Key(clean)
	if not key then
		return false, "not a full name"
	end
	local line, named, fare = replyLine(place, DR.AgreedPrice and DR.AgreedPrice(c) or nil, c)
	if not line or #line > 255 then
		return false, "reply too long"
	end
	local ok, why = deliverReply(key, clean, target, place, line, isPortal, fare)
	if ok and named then DR.FareHeard(c) end
	if DR.ReplyNote then DR.ReplyNote(key, ok, why, "hand") end
	return ok, why
end

function DR.TryReply(sender, text, verdict, invited, justRequested, relayPlace, dealPrice)
	recordAsked(sender)
	local ok, why = tryReply(sender, text, verdict, justRequested, relayPlace, dealPrice)
	if DR.ReplyNote then DR.ReplyNote(sender, ok, why, "auto") end
	return ok, why
end

-- A supply word counts only as a whole word, alone or run together with these joiners ("magewater",
-- "foodandwater", "waterpls"), so "fodder" and "pewter" ask for nothing. A longer piece comes before its start.
local SUPPLY_PIECES = {
	water = { "watter", "waetr", "watre", "water", "watr", "wter" },
	food = { "foood", "food", "fodo", "fod", "bread" },
	other = { "conjured", "conj", "mage", "and", "n", "stacks", "stack", "please", "pls", "plz" },
}

-- (2.8.2, Pi's idea 8) words that name water or food but ask for no Mage's: "water breathing", "water walking",
-- "water elemental" (one word or two); "underwater" and "waterfall" never match (no piece is "under" or "fall")
local NOT_SUPPLY = { "water breathing", "waterbreathing", "water walking", "waterwalking", "water elemental", "water elementals",
	"water totem", "water shield" }

-- what one word asks for: water, food (nothing when any part of it is something else)
local function supplyWord(word)
	local water, food = false, false
	local at = 1
	while at <= #word do
		local hit
		for kind, pieces in pairs(SUPPLY_PIECES) do
			for _, piece in ipairs(pieces) do
				if word:sub(at, at + #piece - 1) == piece then
					hit = piece
					water, food = water or kind == "water", food or kind == "food"
					break
				end
			end
			if hit then break end
		end
		if not hit then
			if at == #word and word:sub(at) == "s" then break end -- "waters"
			return false, false
		end
		at = at + #hit
	end
	return water, food
end

-- the water and food a line names ("magewater", "watter", "lvl 55 foodwater"), past the NOT_SUPPLY phrases
local function supplyWords(text)
	local lower = " " .. text:lower():gsub("[^%a%d]+", " ") .. " "
	-- (2.8.2 sweep) again until none is left: one match takes the space a phrase said twice in a row needs
	for _, p in ipairs(NOT_SUPPLY) do
		local n
		repeat lower, n = lower:gsub(" " .. p .. " ", " ") until n == 0
	end
	local water, food = false, false
	for word in lower:gmatch("%a+") do
		local w, f = supplyWord(word)
		water, food = water or w, food or f
	end
	return water, food
end

function Mod.NeedsMageSupplies(text)
	if type(text) ~= "string" then return false end
	local water, food = supplyWords(text)
	if not water and not food then return false end
	local E = type(W.Eats) == "table" and W.Eats or nil
	if not E then return true end
	if E.Delivering and E.Delivering() and E.CanMake then
		if (not water or (tonumber(E.CanMake("water")) or 0) > 0)
			and (not food or (tonumber(E.CanMake("food")) or 0) > 0) then
			return false
		end
	end
	if E.Couriers then
		for _, mage in ipairs(E.Couriers()) do
			local unit = mage.key and DR.units[mage.key]
			if unit and DR.UnitClassKey and DR.UnitClassKey(mage.key) == "MAGE"
				and (not DR.Online or DR.Online(unit))
				and (not water or (tonumber(mage.maxWater) or 0) > 0)
				and (not food or (tonumber(mage.maxFood) or 0) > 0) then
				return false
			end
		end
	end
	return true
end

function DR.LastReply()
	if not lastReply then return nil end
	return { to = lastReply.to, place = lastReply.place, at = lastReply.at }
end
