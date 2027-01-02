-- Module: Drive.Careful
-- Purpose: Strict auto-invite gate DR.Careful(text, channel, sender) and oops learning for whispers and public chat.
-- API: W.Drive, DR.Careful, DR.CanOops, DR.Oops, DR.CanFalseLead, DR.MarkFalseLead, DR.FalseLead, DR.FalseLeadLog, DR.FalseLeadNames, DR.OopsPortal, DR.OopsForget, DR.OopsLog, DR.RecordUnsure, DR.UnsureLog, DR.ClearUnsure,
--   DR.OfferedPrice, DR.AskAtFare (2.9.15), DR.PriceFor, DR.OfferBelowPrice, DR.LowestPrice, DR.SetLowestPrice, DR.OfferDeal, DR.OfferVerdict, DR.SellerLine, DR.WhisperAsks, DR.BareAsk, DR.PlaceIsChat, DR.OnlyTalk, DR.WantsNow (3.0.0), DR.OnlyThanks (4.2.1)
-- Internals: IsWhisperIf
-- Uses: Drive.Places
-- Later: Drive.Queue, Drive.Log (DR.AskedFor, DR.Remove, DR.Changed, DR.CountWrong at run time), Drive.Chat (DR.Keyword),
--   Drive.Team (DR.KnownFriend), Net.Beacons (W.InMyGuild)
-- Events: (none)
-- Standalone: no
-- Test: tests/v24/careful_test.lua
-- From: (new, Wuber 2.4)
--
-- Drive.Careful: decides whether a chat line clearly asks for a summon for the sender ("invite"),
-- should wait as a clickable lead ("lead"), or should be ignored in public chat ("ignore").
-- Strict on purpose: a wrong invite costs trust; a messy honest request costs one click.

local _, W = ...
local Mod = W.Module("Drive.Careful", { "Drive.Places" })
local PlacesMod = W.Mod("Drive.Places")
local SELL, SELLISH, ADVERT_PHRASES = PlacesMod.SELL, PlacesMod.SELLISH, PlacesMod.ADVERT_PHRASES

W.Drive = W.Drive or {}
local DR = W.Drive

local DEFAULT_KEYWORDS = { "summon", "summ", "sum", "inv", "invite", "ride", "taxi" }
local PRICE_WORDS = { "how much", "price", "cost", "fee", "charge" }
local EXTRA_SELL = { sellin = true, offers = true }
-- (#1131) "pay what you feel" and "also carry" are a seller's words (a Mage's portal and water advert): never a lead,
-- and never a portal ask (Drive.AutoReply's DR.PortalAsk reads Mod.SellerPhrase)
local OFFER_PHRASES = { "pay what you feel", "pwyw", "also carry" }
-- (2.8.2 sweep) a buyer (lf/wtb) may say this one: "LF port to UC, do you also carry water?" asks, it sells nothing
local BUYER_MAY_SAY = { ["also carry"] = true }
local EXTRA_ADVERT_PHRASES = { "whisper me", "dm me", "dm for", "pm for", "msg for", "w for", "hmu", "pay what you feel", "pwyw",
	"also carry" }
local PRICE_UNITS = { g = true, s = true, c = true, gold = true, silver = true, copper = true }
local FROM_WORDS = { from = true, frm = true, fron = true, ["in"] = true, at = true, leaving = true, outside = true, near = true }
local THANKS = { ty = true, thx = true, thanks = true }
local POLITE = { pls = true, plz = true, please = true }
local BUYER_WORDS = { wtb = true, lf = true, lfs = true, lfg = true, looking = true, buy = true, buying = true, pay = true, paying = true, tip = true }
local NEED_WANT = { need = true, want = true }
local FIRST_PERSON_ASK = { "can i", "could i", "i need", "i want" }
local CAN_YOU_ASK = { "can u", "can you", "could you", "can someone" }
local PUBLIC_ASK_WORDS = {
	wtb = true, lf = true, lfs = true, lfg = true, need = true, want = true,
	buy = true, buying = true, pay = true, paying = true,
	pls = true, plz = true, please = true,
	anyone = true, anybody = true, someone = true, somebody = true,
}
local PUBLIC_ASK_PHRASES = {
	"looking for", "looking to", "can i", "could i", "can u", "can you", "could you",
	"summon me", "sum me", "summ me", "inv me", "invite me",
}
local FILLER = {
	hi = true, hey = true, hello = true,
	pls = true, plz = true, please = true,
	can = true, could = true, i = true, get = true, have = true,
	a = true, an = true, the = true, to = true, ["for"] = true,
	me = true, my = true, u = true, you = true,
	need = true, want = true, wtb = true, lf = true, lfs = true, lfg = true,
	looking = true, buy = true, buying = true, paying = true, pay = true, tip = true,
	will = true, ill = true, now = true, asap = true, ["if"] = true, possible = true,
	mate = true, bro = true, ["and"] = true, at = true, ["in"] = true, from = true,
	im = true, am = true, ok = true, ["then"] = true, someone = true, again = true,
	-- (lead, from the larger gauntlet's missed requests: each was tried against all its never-invite and unclear lines)
	fast = true, quick = true, quickly = true, yo = true, sir = true, plss = true, plzz = true,
}

local function hasPhrase(norm, phrase)
	return norm:find(" " .. phrase .. " ", 1, true) ~= nil
end

local function hasAnyPhrase(norm, list)
	for _, p in ipairs(list) do
		if hasPhrase(norm, p) then return true end
	end
	return false
end

local function driverKeywords()
	local opts = DR.opts and DR.opts()
	local list = (opts and type(opts.keywords) == "table" and opts.keywords) or DR.KEYWORDS or DEFAULT_KEYWORDS
	local set = {}
	for _, kw in ipairs(list) do
		kw = tostring(kw):lower()
		if kw ~= "" then set[kw] = true end
	end
	return set
end

-- (AU24-03) "whisper"/"ready" and "whisper me" are advert words only when the line does not ask to buy
local SOFT_SELL = { whisper = true, whisp = true, wisp = true, ready = true }
local function asksToBuy(words)
	for _, w in ipairs(words) do
		if w == "wtb" or w == "lf" or w == "lfs" or w == "lfg" then return true end
		local rest = w:match("^lf(s?u?m+o?n?s?)$") or w:match("^wtb(s?u?m+o?n?s?)$")
		if rest and rest ~= "" and rest:find("^s?um") then return true end
	end
	return false
end

-- (DS24-02) soft: the line clearly asks for a summon (wtb/lf/buying/paying, or anyone/someone with a "?") and names
-- no price, so the weak advert words (service, dm, pst ...) and "dm me" do not make it an advert
local SOFT_PHRASES = { ["dm me"] = true, ["dm for"] = true }
local function findSeller(norm, words, soft)
	local buyer = asksToBuy(words)
	for _, w in ipairs(words) do
		if buyer and SOFT_SELL[w] then
			-- a buyer line: not a seller word
		elseif (SELL and SELL[w]) or EXTRA_SELL[w] or (not soft and SELLISH and SELLISH[w]) then
			return "seller word: " .. w
		end
	end
	if ADVERT_PHRASES then
		for _, p in ipairs(ADVERT_PHRASES) do
			if hasPhrase(norm, p) then return "advert phrase: " .. p end
		end
	end
	for _, p in ipairs(EXTRA_ADVERT_PHRASES) do
		if not (soft and SOFT_PHRASES[p]) and not (buyer and (p == "whisper me" or BUYER_MAY_SAY[p])) and hasPhrase(norm, p) then return "advert phrase: " .. p end
	end
	return nil
end

local SOFT_ASK = { wtb = true, lf = true, lfs = true, lfg = true, looking = true, buy = true, buying = true, pay = true, paying = true }
local SOFT_MAYBE = { anyone = true, anybody = true, someone = true, somebody = true }
-- "need ... summon" with no question mark, and "pls/plz/please", are a buyer's wording (a seller asks "need a summon?")
local SOFT_PLEASE = { pls = true, plz = true, please = true }
local function clearBuyerAsk(text, words)
	local maybe = false
	local asked = text:find("?", 1, true) ~= nil
	local need, summon = false, false
	for i, w in ipairs(words) do
		if SOFT_ASK[w] or SOFT_PLEASE[w] then maybe = true end
		if w == "need" or w == "needs" then need = true end
		if w:match("^summon") then summon = true end
		if SOFT_MAYBE[w] and text:find("?", 1, true) then maybe = true end
		if w:match("^%d+[gsc]$") or w:match("^%d+g%d+s$") or w:match("^%d+s%d+c$")
			or (PRICE_UNITS[w] and i > 1 and words[i - 1]:match("^%d+$")) then return false end
	end
	return maybe or (need and summon and not asked)
end

local function isNumberOrPrice(words, i)
	local w = words[i]
	if w:match("^%d+$") or w:match("^%d+[gsc]$") then return true end
	if w:match("^%d+g%d+s$") or w:match("^%d+s%d+c$") then return true end
	if PRICE_UNITS[w] and i > 1 and words[i - 1]:match("^%d+$") then return true end
	return false
end

local function hasPrice(words)
	for i, w in ipairs(words) do
		if w:match("^%d+[gsc]$") or w:match("^%d+g%d+s$") or w:match("^%d+s%d+c$") then return true end
		if PRICE_UNITS[w] and i > 1 and words[i - 1]:match("^%d+$") then return true end
	end
	return false
end

local function hasPublicAsk(norm, words)
	for _, w in ipairs(words) do
		if PUBLIC_ASK_WORDS[w] then return true end
	end
	return hasAnyPhrase(norm, PUBLIC_ASK_PHRASES)
end

-- Position where a location tail ("I'm at ...", "I'm in ...", "at the ...", "in the ...") starts after a request.
local function findTail(words)
	for i = 2, #words - 1 do
		local w, nxt = words[i], words[i + 1]
		if w == "im" and (nxt == "at" or nxt == "in") then return i end
		if (w == "at" or w == "in") and nxt == "the" then return i end
		if w == "i" and nxt == "am" and (words[i + 2] == "at" or words[i + 2] == "in") then return i end
	end
	return nil
end

-- Mark word indices covered by places found by DR.Mentions, and report whether any is a destination (not from/in/at).
local function markPlaces(words)
	local mine, others = DR.Mentions(words)
	local placePos, hasDest = {}, false
	local function scan(list)
		for _, m in ipairs(list) do
			local before = words[m.at - 1]
			if before == "the" then before = words[m.at - 2] end
			if not (before and FROM_WORDS[before]) then hasDest = true end
			local name = tostring(m.name or "")
			local nw = 1
			for _ in name:gmatch(" ") do nw = nw + 1 end
			if nw == 1 then
				placePos[m.at] = true
			elseif m.at + nw - 1 <= #words then
				local chunk = table.concat(words, " ", m.at, m.at + nw - 1)
				local limit = #name < 6 and 0 or (#name < 8 and 1 or 2)
				if chunk == name or (limit > 0 and #chunk >= 4 and DR.Distance(chunk, name, limit) <= limit) then
					for k = m.at, m.at + nw - 1 do placePos[k] = true end
				else
					placePos[m.at] = true
				end
			else
				placePos[m.at] = true
			end
		end
	end
	scan(mine)
	scan(others)
	return placePos, hasDest
end

local function whisperIfPos(words, reqPos)
	for i = 1, #words - 1 do
		if reqPos[i] and words[i + 1] == "if"
			and (i + 1 == #words or (i + 2 == #words and THANKS[words[i + 2]])) then
			return i + 1
		end
	end
	return nil
end

function Mod.IsWhisperIf(text)
	if type(text) ~= "string" or text == "" then return false end
	local norm = DR.Norm((text:gsub(">+", " to ")))
	local allWords = {}
	for w in norm:gmatch("%S+") do allWords[#allWords + 1] = w end
	if #allWords == 0 then return false end
	local words = allWords
	local tailAt = findTail(allWords)
	if tailAt then
		words = {}
		for i = 1, tailAt - 1 do words[i] = allWords[i] end
	end
	local kw = driverKeywords()
	local reqPos = {}
	for i, w in ipairs(words) do
		if kw[w] or (DR.Summonish and DR.Summonish(w)) then reqPos[i] = true end
	end
	return whisperIfPos(words, reqPos) ~= nil
end

local function checkWhisper(text, norm, allWords, isWhisper)
	if text:lower():find("[wuber]", 1, true) then return false, "wuber advert" end
	if #text > 80 then return false, "too long" end
	local lower = text:lower()
	for _, p in ipairs(PRICE_WORDS) do
		if lower:find(p, 1, true) then return false, "price question" end
	end
	local seller = findSeller(norm, allWords, clearBuyerAsk(text, allWords))
	if seller then return false, seller end
	local stripped = text:gsub("\226\128\153", "")
	if stripped:find("[\128-\255]") then return false, "word not understood" end
	for i, w in ipairs(allWords) do
		if THANKS[w] and (i < #allWords or #allWords < 2 or allWords[i - 1] == "for") then
			return false, "thanks about the past"
		end
	end
	local words = allWords
	local tailAt = findTail(allWords)
	if tailAt then
		words = {}
		for i = 1, tailAt - 1 do words[i] = allWords[i] end
	end
	local kw = driverKeywords()
	local reqPos, hasReq, hasActionReq = {}, false, false
	for i, w in ipairs(words) do
		if kw[w] or (DR.Summonish and DR.Summonish(w)) then
			reqPos[i] = true
			hasReq = true
			if w ~= "summoner" and w ~= "summoning" then hasActionReq = true end
		end
	end
	if not hasReq then return false, "no request word" end
	local placePos, hasDest = markPlaces(words)
	if isWhisper then
		local ifPos = whisperIfPos(words, reqPos)
		if ifPos then
			placePos[ifPos] = true
			hasDest = true
		end
	end
	if isWhisper then -- (3.0.0) "another summon", "one more summon": only right before the word that asks ("one more for summon" is a clicker)
		for i, w in ipairs(words) do
			if reqPos[i + 1] and (w == "another" or w == "more" and (words[i - 1] == "one" or words[i - 1] == "1")) then
				placePos[i] = true
				if w == "more" then placePos[i - 1] = true end
			end
		end
	end
	for i, w in ipairs(words) do
		local understood = reqPos[i] or placePos[i] or FILLER[w] or isNumberOrPrice(words, i)
			or (THANKS[w] and i == #words)
		if not understood then return false, "word not understood: " .. w end
	end
	for i, w in ipairs(words) do
		if reqPos[i] then
			local nxt, prv = words[i + 1], words[i - 1]
			if nxt == "u" or nxt == "you" then return false, "an offer, not a request" end
			if prv == "i" or prv == "ill" then return false, "an offer, not a request" end
			if (prv == "can" or prv == "could" or prv == "will")
				and not ((words[i - 2] == "u" or words[i - 2] == "you") and nxt == "me") then
				return false, "an offer, not a request"
			end
		end
		if w == "for" and (words[i + 1] == "u" or words[i + 1] == "you") then
			return false, "an offer, not a request"
		end
	end
	local hasMe, hasPolite, hasBuyer, hasNeedWant = false, false, false, false
	for _, w in ipairs(words) do
		if w == "me" then hasMe = true end
		if POLITE[w] then hasPolite = true end
		if BUYER_WORDS[w] then hasBuyer = true end
		if NEED_WANT[w] then hasNeedWant = true end
	end
	local prefixNorm = " " .. table.concat(words, " ") .. " "
	local hasFirstAsk = hasAnyPhrase(prefixNorm, FIRST_PERSON_ASK)
	local hasCanYou = hasAnyPhrase(prefixNorm, CAN_YOU_ASK)
	if not hasActionReq and not (hasPolite or hasBuyer or hasNeedWant) then
		return false, "an offer, not a request"
	end
	if text:find("?", 1, true) and not (hasPolite or hasBuyer or hasFirstAsk or hasMe) then
		return false, "a question"
	end
	if hasPrice(words) and not (hasPolite or hasBuyer or hasNeedWant or hasFirstAsk or hasMe) then
		return false, "no asking word"
	end
	-- a request word with nothing that asks or names a place is not clear enough (alone in a whisper it is: DR.BareAsk)
	if not (hasPolite or hasBuyer or hasNeedWant or hasFirstAsk or hasCanYou or hasMe or hasDest) then
		return false, "no asking word"
	end
	return true, "clear request"
end

local OOPS_MAX = 200
local lastOopsAt = 0

local function oopsStamp()
	local t = (W.Now and W.Now()) or 0
	if t <= lastOopsAt then t = lastOopsAt + 0.0001 end
	lastOopsAt = t
	return t
end

local function oopsDB(create)
	local db = type(DR.db) == "table" and DR.db
		or (type(W.db) == "table" and type(W.db.drive) == "table" and W.db.drive) or nil
	if not db then return nil end
	local o = db.oops
	if type(o) ~= "table" then
		if not create then return nil end
		o = { players = {}, lines = {}, log = {} }
		db.oops = o
	end
	if create then
		if type(o.players) ~= "table" then o.players = {} end
		if type(o.lines) ~= "table" then o.lines = {} end
		if type(o.log) ~= "table" then o.log = {} end
	end
	return o
end

-- How a line's words are kept: DR.Norm, or (3.0.0) for a line without a Latin letter its own words. Nothing to keep: "".
local function lineKey(text)
	local norm = DR.Norm and DR.Norm(text) or ""
	return norm:find("%S") and norm or W.PlaceWords(text)
end

local function putCapped(map, key, at, max)
	if map[key] ~= nil then
		map[key] = at
		return
	end
	local count = 0
	for _ in pairs(map) do count = count + 1 end
	while count >= max do
		local oldK, oldT
		for k, v in pairs(map) do
			local tv = tonumber(v) or 0
			if not oldK or tv < oldT or (tv == oldT and tostring(k) < tostring(oldK)) then
				oldK, oldT = k, tv
			end
		end
		if not oldK then break end
		map[oldK] = nil
		count = count - 1
	end
	map[key] = at
end

-- clear (2.9.9): the careful rule reads the line as a clear request. When it asks for a place we serve ("summon org", what Wuber
-- itself tells people to whisper; "wtb summon to org"), its words are right whoever says them: the Oops was about that player.
local function oopsReason(text, sender, clear)
	local o = oopsDB(false)
	if not o then return nil end
	local key = type(sender) == "string" and sender ~= "" and W.Key(sender) or nil
	-- a hold that has run out takes the player's mark with it (Drive.Book's ServeHold tidies both)
	if key and DR.ServeHold then DR.ServeHold(sender) end
	if key and type(o.players) == "table" and o.players[key] then
		return "you marked this player's invite as wrong"
	end
	local norm = lineKey(text)
	if norm ~= "" and type(o.lines) == "table" and o.lines[norm]
		and not (clear and DR.AskedFor and DR.AskedFor(text) == "match") then
		return "you marked these words as a wrong invite"
	end
	return nil
end

-- The player's hold has ended (lifted or run out, Drive.Book): the player is no longer marked. The words stay.
function DR.OopsForget(key)
	local o = oopsDB(false)
	if o and type(o.players) == "table" and key then o.players[key] = nil end
end

-- A portal line (Drive.AutoReply's DR.PortalAsk) skips DR.Careful's verdict, so the driver's Oops is asked here:
-- marked wrong (the player or the words), it is a lead and no portal request.
function DR.OopsPortal(text, sender, verdict, why, portalPlace)
	local marked = portalPlace and oopsReason(text, sender)
	if marked then return "lead", marked, nil end
	return verdict, why, portalPlace
end

-- (#1131) "Oops, false lead": the driver says a lead's line was no ride request (a seller's advert). DR.CanOops and
-- DR.Oops stay for wrong automatic invites only (a lead never offers them). Session only, never
-- saved: that player's same words (DR.Norm) are no lead again until a reload; their other words still are. No hold, no
-- sorry whisper, nobody taken out of a group and no wrong-invite count: a lead was never invited.
local FALSE_MAX = 200
local falseLeads, falseOrder, falseLog, falseNames = {}, {}, {}, {}

local function falseKey(name, text)
	local key = type(name) == "string" and name ~= "" and W.Key(name) or nil
	local norm = type(text) == "string" and lineKey(text) or nil
	if type(key) ~= "string" or key == "" or type(norm) ~= "string" or not norm:match("%S") then return nil end
	return key .. "|" .. norm
end

-- Did the driver mark these words from this player as a false lead in this session?
function DR.FalseLead(name, text)
	-- every public chat line comes here: nothing marked this session, no string work at all (no garbage per chat event)
	if next(falseLeads) == nil then return false end
	local k = falseKey(name, text)
	return k ~= nil and falseLeads[k] == true
end

-- The words marked as false leads in this session, newest first (at most n, default 10); no names.
function DR.FalseLeadLog(n)
	local limit = tonumber(n) or 10
	local out = {}
	for i = #falseLog, 1, -1 do
		if #out >= limit then break end
		out[#out + 1] = falseLog[i]
	end
	return out
end

-- The players whose lines were marked false leads in this session (UI.Bug takes their names out of the report).
function DR.FalseLeadNames()
	local out = {}
	for i, n in ipairs(falseNames) do out[i] = n end
	return out
end

-- Can the driver mark this row "Oops, false lead"? Only a lead (never invited) heard with words.
function DR.CanFalseLead(c)
	return type(c) == "table" and c.state == "lead" and not c.oops and not c.cameWith and type(c.msg) == "string" and c.msg:match("%S") ~= nil
		and falseKey(c.name or c.key, c.msg) ~= nil
end

-- "Oops, false lead": the lead goes and these words from this player are no lead again in this session.
function DR.MarkFalseLead(c)
	if not DR.CanFalseLead(c) then return false end
	local k = falseKey(c.name or c.key, c.msg)
	if not falseLeads[k] then
		falseLeads[k] = true
		falseOrder[#falseOrder + 1] = k
		while #falseOrder > FALSE_MAX do falseLeads[table.remove(falseOrder, 1)] = nil end
		falseLog[#falseLog + 1] = c.msg
		while #falseLog > FALSE_MAX do table.remove(falseLog, 1) end
		falseNames[#falseNames + 1] = c.name or c.key
		while #falseNames > FALSE_MAX do table.remove(falseNames, 1) end
	end
	c.oops = true
	if type(DR.Remove) == "function" then DR.Remove(c, "falselead") end
	return true
end

function DR.CanOops(c)
	if type(c) ~= "table" then return false end
	if not c.auto or c.auto == "" then return false end
	if c.state == "lead" or c.state == "paid" or c.state == "done" then return false end
	if c.oops then return false end
	-- (lead review) only the group's leader can take somebody out: in a crew, the oops lives in the leader's window
	if W.InGroup and W.InGroup() and DR.IsLeader and not DR.IsLeader() then return false end
	return true
end

function DR.Oops(c)
	if not DR.CanOops(c) then return false end
	local key = c.key or (type(c.name) == "string" and W.Key(c.name)) or nil
	-- (#862) and no more by itself: held like "don't serve again until" (Drive.Book) until the driver invites them.
	-- Before the mark below: tidying an old, run-out hold forgets the player
	if type(DR.OopsHold) == "function" then DR.OopsHold(c.name or key) end
	local o = oopsDB(true)
	if o then
		local at = oopsStamp()
		if type(key) == "string" and key ~= "" then
			putCapped(o.players, key, at, OOPS_MAX)
		end
		local raw = type(c.autoMsg) == "string" and c.autoMsg or ""
		local norm = lineKey(raw)
		if norm ~= "" then
			putCapped(o.lines, norm, at, OOPS_MAX)
			o.log[#o.log + 1] = { text = raw, at = at }
			while #o.log > OOPS_MAX do table.remove(o.log, 1) end
		end
	end
	if type(DR.CountWrong) == "function" then DR.CountWrong(c) end
	c.oops = true
	-- (R50-03) the player said this invite was wrong: the row is no automatic invite any more (no Oops again, no
	-- self-sent lines in Drive.AutoLines); what it was is kept in c.wrongAuto
	c.wrongAuto, c.auto = c.auto, nil
	local inGroup = type(DR.units) == "table" and key ~= nil and DR.units[key] ~= nil
	if c.state == "queued" and not inGroup then
		if type(DR.Remove) == "function" then DR.Remove(c, "oops") end
	else
		if type(DR.Changed) == "function" then DR.Changed() end
	end
	return true
end

function DR.OopsLog(n)
	local limit = tonumber(n)
	if not limit then limit = 10 end
	local out = {}
	if limit <= 0 then return out end
	local o = oopsDB(false)
	local log = o and type(o.log) == "table" and o.log or nil
	if not log then return out end
	for i = #log, 1, -1 do
		local entry = log[i]
		local text = type(entry) == "table" and entry.text or (type(entry) == "string" and entry or nil)
		if type(text) == "string" and text ~= "" then
			out[#out + 1] = text
			if #out >= limit then break end
		end
	end
	return out
end

local UNSURE_SEEN_MAX, unsureSeen, unsureSeenList, lastUnsureAt = 400, {}, {}, 0

local function rememberSeenSender(sender)
	if type(sender) ~= "string" or sender == "" then return end
	local short = (type(W.Short) == "function" and W.Short(sender)) or sender:match("^([^%-]+)") or sender
	short = tostring(short):gsub("^%s+", ""):gsub("%s+$", "")
	if #short < 2 or #short > 60 or unsureSeen[short] then return end
	while #unsureSeenList >= UNSURE_SEEN_MAX do
		local old = table.remove(unsureSeenList, 1)
		if old then unsureSeen[old] = nil end
	end
	unsureSeen[short], unsureSeenList[#unsureSeenList + 1] = true, short
end

local function unsureStamp(map)
	if type(map) == "table" then
		for _, v in pairs(map) do
			local tv = tonumber(v) or 0
			if tv > lastUnsureAt then lastUnsureAt = tv end
		end
	end
	local t = (W.Now and W.Now()) or 0
	if t <= lastUnsureAt then t = lastUnsureAt + 0.0001 end
	lastUnsureAt = t
	return t
end

local function cleanUnsureLine(raw)
	local s = W.NoCodes(raw):gsub("|n", " "):gsub("|", ""):gsub("[%s\r\n\t]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return #s > 200 and (s:sub(1, 197) .. "...") or s
end

function DR.RecordUnsure(text, why, sender)
	if type(text) ~= "string" or why == "you marked this player's invite as wrong" or why == "you marked these words as a wrong invite" then
		return false
	end
	if DR.PortalAsk then
		local pPlace, pWhy = DR.PortalAsk(text)
		if pPlace or pWhy == "price" then return false end
	end
	rememberSeenSender(sender)
	local clean = cleanUnsureLine(text)
	local scrubbed = clean ~= "" and cleanUnsureLine(W.ScrubNames(clean, sender, unsureSeen)) or ""
	local o = scrubbed ~= "" and oopsDB(true) or nil
	if not o then return false end
	if type(o.unsure) ~= "table" then o.unsure = {} end
	local low = scrubbed:lower()
	for k in pairs(o.unsure) do if type(k) == "string" and k:lower() == low then return true end end
	putCapped(o.unsure, scrubbed, unsureStamp(o.unsure), OOPS_MAX)
	return true
end

function DR.UnsureLog()
	local out, rows, seen = {}, {}, {}
	local o = oopsDB(false)
	local map = o and type(o.unsure) == "table" and o.unsure or nil
	if not map then return out, true end
	for k, v in pairs(map) do
		if type(k) == "string" and k ~= "" then rows[#rows + 1] = { text = k, at = tonumber(v) or 0 } end
	end
	if #rows == 0 then return out, true end
	table.sort(rows, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.text < b.text end)
	local scrub = W.NameScrubber(nil, unsureSeen)
	for _, r in ipairs(rows) do
		local line = cleanUnsureLine(scrub(r.text))
		local low = line:lower()
		if line ~= "" and not seen[low] then seen[low] = true out[#out + 1] = line end
	end
	return out, true -- (true: the names are out)
end

function DR.ClearUnsure()
	local o = oopsDB(false)
	if o and o.unsure ~= nil then o.unsure = nil end
	return true
end

-- True when the line names a mage, or its only topic words are portal / port / tp words (no summon or Warlock word).
local PORTAL_WORD = { portal = true, portals = true, port = true, ports = true, tp = true, tele = true, teleport = true,
	poral = true, porals = true, protal = true, portl = true }
local MAGE_WORD = { mage = true, mages = true }
local LOCK_WORD = { warlock = true, warlocks = true, lock = true, locks = true, lfs = true }
local function mageAsk(words)
	local portal = false
	for _, w in ipairs(words) do
		if MAGE_WORD[w] then return true end
		if PORTAL_WORD[w] then portal = true
		elseif LOCK_WORD[w] or (DR.Summonish and DR.Summonish(w)) then return false end
	end
	return portal
end

local LAYER_WORD = { layer = true, layers = true }
local function publicFalsePositive(words)
	local kw
	for i, w in ipairs(words) do
		if w:match("^lf%d+m$") then return "group finder line" end
		if LAYER_WORD[w] then return "layer invite" end
		local nxt = words[i + 1]
		if w == "we" and (nxt == "have" or nxt == "got") then return "already has summon" end
		if w == "have" or w == "got" then
			local prv = words[i - 1]
			if prv ~= "i" and prv ~= "u" and prv ~= "you" then
				local target = (nxt == "a") and words[i + 2] or nxt
				if target then
					kw = kw or driverKeywords()
					if kw[target] or PORTAL_WORD[target] or (DR.Summonish and DR.Summonish(target)) then
						return "already has summon"
					end
				end
			end
		end
	end
	return nil
end
Mod.PublicFalsePositive = publicFalsePositive

-- (#1131) a seller's own words in a DR.Norm'd line
function Mod.SellerPhrase(norm, buyer)
	if type(norm) ~= "string" then return false end
	for _, p in ipairs(OFFER_PHRASES) do
		if not (buyer and BUYER_MAY_SAY[p]) and hasPhrase(norm, p) then return true end
	end
	return false
end

-- (3.0.0) A whisper to a driver that is nothing but one word that asks (these, or the driver's own whisper word) or the place we
-- summon to, by any of its names: a clear request. Capitals, punctuation and the same said twice make no difference. Returns that
-- word or name, else nil; then true for a place; then true when they also said please ("uc pls", in every language of the game).
-- For whispers alone: in public chat such a line says nothing about who is asked.
local BARE_ASK = { inv = true, invite = true, summon = true, summ = true, sum = true }
local INVITE_WORD = { inv = true, invite = true }
local OTHER_SENSE = { gz = true, dm = true, bb = "please" } -- (alone: "congratulations", "message me", "bye bye": no request; "bb pls" is one)
-- Asking nicely, in the languages of the game. The second list needs no space before or behind it.
local NICELY = { "pls", "plz", "plss", "please", "pl0x", "bitte", "svp", "stp", "sil vous plait", "sil vous pla\195\174t", "sil te plait",
	"sil te pla\195\174t", "por favor", "porfa", "porfavor", "plis", "pfv", "pf", "\208\191\208\182", "\208\191\208\182\208\187", -- (matched, never drawn)
	"\208\191\208\182\208\187\209\129\209\130", "\208\191\208\187\208\183", "\208\191\208\187\208\184\208\183", -- (matched, never drawn)
	"\208\191\208\190\208\182\208\176\208\187\209\131\208\185\209\129\209\130\208\176" } -- (matched, never drawn)
local NICELY_JOINED = { "\235\182\128\237\131\129\237\149\169\235\139\136\235\139\164", "\235\182\128\237\131\129\235\147\156\235\160\164\236\154\148", -- (matched, never drawn)
	"\235\182\128\237\131\129\237\149\180\236\154\148", "\235\182\128\237\131\129", "\236\163\188\236\132\184\236\154\148", "\236\162\128", "\236\154\148", -- (matched, never drawn)
	"\233\186\187\231\131\166\228\186\134", "\233\186\187\231\131\166", "\233\186\187\231\133\169\228\186\134", "\233\186\187\231\133\169", -- (matched, never drawn)
	"\230\139\156\230\137\152", "\230\139\156\232\168\151", "\232\175\183", "\232\171\139" } -- (matched, never drawn)
-- "to", where a place's name follows
local TOWARDS = { "to", "2", "nach", "\195\160", "a", "au", "para", "pra", "\208\178", "\208\178\208\190", "\208\189\208\176" } -- (matched, never drawn)
local TOWARDS_JOINED = { "\229\136\176", "\229\142\187", "\229\190\128" } -- (matched, never drawn)
-- (Korean writes it behind the name)
local TOWARDS_BEHIND = { "\236\156\188\235\161\156", "\235\161\156" } -- (matched, never drawn)
-- (the marks of the Chinese and Korean keyboards, and "...": no part of a word)
local MARKS = { "\239\188\129", "\239\188\159", "\239\188\140", "\227\128\130", "\239\189\158", "\226\128\166", "\227\128\128" } -- (matched, never drawn)
local function sayWords(text)
	local s = W.PlaceWords(text)
	if s:find("[\128-\255]") then
		for _, m in ipairs(MARKS) do s = s:gsub(m, " ") end
		s = s:gsub("^ +", ""):gsub(" +$", ""):gsub("  +", " ")
	end
	return s
end
-- One of the words taken off the start, or (atEnd) the end of a line; nil: none stands there.
local function without(s, list, joined, atEnd)
	for pass = 1, 2 do
		local gap = pass == 1 and " " or ""
		for _, w in ipairs(pass == 1 and list or joined) do
			local n = #w + #gap
			if #s > n then
				if not atEnd and s:sub(1, n) == w .. gap then return (s:sub(n + 1):gsub("^ +", "")) end
				if atEnd and s:sub(-n) == gap .. w then return (s:sub(1, -n - 1):gsub(" +$", "")) end
			end
		end
	end
	return nil
end
-- The line without what only asks nicely, and whether there was any.
local function nicely(s)
	local nice = false
	for _ = 1, 4 do
		local less = without(s, NICELY, NICELY_JOINED, true) or without(s, NICELY, NICELY_JOINED)
		if not less then break end
		s, nice = less, true
	end
	return s, nice
end
-- The line without a "to", or nil when it has none.
local function towards(s)
	return without(s, TOWARDS, TOWARDS_JOINED) or without(s, {}, TOWARDS_BEHIND, true)
end
local function servedName(name, nice)
	-- (a name that is a place only beside other words, "dc" or "live", is not one alone: W.NICKS)
	local nick = W.NICKS[name]
	if OTHER_SENSE[name] and not (nice and OTHER_SENSE[name] == "please") or nick and nick.nick ~= "any" then return false end
	local exact, entry = W.ExactPlace(name), DR.PlaceEntry(name)
	for _, p in ipairs(DR.ServedPlaces and DR.ServedPlaces() or {}) do
		if W.PlaceWords(name) == W.PlaceWords(p) or exact and exact == W.ExactPlace(p) or entry and entry == DR.PlaceEntry(p) then return true end
	end
	if DR.MultiStation and DR.MultiStation() then return false end
	for w in tostring(DR.char().destWords or ""):gmatch("[^,]+") do -- ("Also called")
		if sayWords(w) == name then return true end
	end
	return false
end
local function bareAsk(text)
	if type(text) ~= "string" or #text > 80 or text:find("|", 1, true) then return nil end
	local line, words = sayWords(text), {}
	local rest, nice = nicely(line) -- (first: a long name is known by its start, whatever stands behind it)
	local to = nice and towards(rest)
	if nice and servedName(rest, true) then return rest, true, true end
	if to and servedName(to, true) then return to, true, true end
	for w in line:gmatch("%S+") do words[#words + 1] = w end
	local n = #words
	for size = 1, n do -- the shortest run of words that, said again and again, is the whole line
		local same = n % size == 0
		for i = size + 1, n do same = same and words[i] == words[i - size] end
		if same then
			local said = table.concat(words, " ", 1, size)
			if BARE_ASK[said] or DR.Keyword and said == sayWords(DR.Keyword()) then return said end
			if servedName(said) then return said, true, false end
			return nil
		end
	end
	return nil
end
function DR.BareAsk(text) return DR.CharOnce(bareAsk, text) end -- (it only reads the settings, for each place we serve)

-- (3.0.0) A place's name alone is no request from a friend, from somebody of our guild, or from somebody who has been talking
-- about something else (c.chats, their row): they may only say where they are. It makes a quiet row. With a please it asks.
local function knowsUs(name)
	return name ~= nil and (DR.KnownFriend and DR.KnownFriend(name) or W.InMyGuild and W.InMyGuild(name)) and true or false
end
function DR.PlaceIsChat(text, name, c)
	if not (c and c.chats or knowsUs(name)) then return false end
	local _, place, nice = DR.BareAsk(text)
	return place == true and not nice
end

-- (3.0.0) A rider on the list writes again: where do they want to go? "match" (a place we serve), or "elsewhere" and the place;
-- nil when the words do not say. Stricter than DR.AskedFor, which reads a request: "just left org", "org bank" and "omw to org" tell
-- where somebody is, so every word must be the place or one of these, unless it is a request with "to" before the place.
local WISH = {}
for w in ("to 2 go i id ill like want wanna need me us actually instead sorry sry no oh wait mean meant rather can could do for a the "
	.. "then now ok okay k hey hi hello if possible thx ty thanks tyvm nah yes ye yeah it is its thats was my bad oops"):gmatch("%S+") do WISH[w] = true end
local ON_THE_WAY = {}
for w in ("way omw going heading headed flying fly running run walking riding back left leaving just from until till"):gmatch("%S+") do ON_THE_WAY[w] = true end
function DR.WantsNow(text)
	if type(text) ~= "string" or #text > 80 or text:find("|", 1, true) or text:lower():find("[wuber]", 1, true) then return nil end
	-- the place alone, in any language
	local rest, nice = nicely(sayWords(text))
	local led = towards(rest)
	for i = 1, 2 do
		local name = i == 1 and rest or led
		local p = name and W.ExactPlace(name)
		if name and servedName(name, nice or i == 2) then return "match" end
		if p then
			local nick = W.NICKS[name]
			local plain = not OTHER_SENSE[name] and not (nick and nick.nick ~= "any")
			if plain or i == 2 or OTHER_SENSE[name] == "please" and nice then return "elsewhere", p.name end
			return nil
		end
	end
	local want, place = DR.AskedFor(text)
	if want ~= "elsewhere" and want ~= "match" then return nil end
	local words, isPlace, asksTo, you, can = {}, {}, false, false, false
	for w in DR.Norm((text:gsub(">+", " to "))):gmatch("%S+") do words[#words + 1] = w end
	local mine, others = DR.Mentions(words)
	for _, list in ipairs({ mine, others }) do
		for _, m in ipairs(list) do
			local n = 1
			for _ in m.name:gmatch(" ") do n = n + 1 end
			if table.concat(words, " ", m.at, math.min(#words, m.at + n - 1)) ~= m.name then n = 1 end -- ("bootybay")
			for i = m.at, m.at + n - 1 do isPlace[i] = true end
			if OTHER_SENSE[m.name] and words[m.at - 1] ~= "to" then return nil end -- ("dm me")
		end
	end
	if want == "match" then -- (3.0.0) ("just left uc", "not uc": they do not ask for ours. "summon to uc from org" does)
		if DR.Classify(text) == "request" then return "match" end
		for i, w in ipairs(words) do
			if not isPlace[i] and (ON_THE_WAY[w] or w == "not") then return nil end
		end
		return "match"
	end
	if not DR.PlaceEntry(place) then return nil end -- (never a word of theirs that is no place)
	for _, p in ipairs(DR.AskedPlaces(text)) do asksTo = asksTo or p.to end
	local only = true
	for i, w in ipairs(words) do
		if not isPlace[i] then
			if ON_THE_WAY[w] then return nil end
			local ride = BARE_ASK[w] or DR.Summonish(w) or w == "port" or w == "portal"
			you, can = you or w == "u" or w == "you", can or ride or w == "can" or w == "could" or w == "do"
			only = only and (ride or w == "u" or w == "you" or WISH[w] or POLITE[w] or w:find("^%d+[gsc]?$")) and true or false
		end
	end
	if only and (can or not you) or asksTo and DR.Classify(text) == "request" then return "elsewhere", place end
	return nil
end

-- Whether a whisper that asks for nothing is talk about something else, not a greeting or a word about our service ("hey, you
-- there?", "still open?", "port"): three words or more, none of these.
local ABOUT_US = {}
for w in ("open online on there around available free working busy port ports portal portals ride rides taxi tp tele help pls plz please "
	.. "need lf wtb can could would drive driver driving wuber lock warlock"):gmatch("%S+") do ABOUT_US[w] = true end
local GREETING = { hi = true, hey = true, hello = true, yo = true, sup = true, heya = true, hiya = true, hallo = true, hola = true, salut = true,
	bonjour = true, ola = true, moin = true, bro = true, man = true, mate = true, dude = true }
function DR.OnlyTalk(text)
	local n = 0
	for w in sayWords(text):gmatch("%S+") do
		if ABOUT_US[w] then return false end
		if not GREETING[w] then n = n + (w:find("^[\227-\237]") and math.ceil(#w / 6) or 1) end -- (Chinese writes no spaces)
	end
	return n >= 3
end

-- (3.0.0) What somebody who has just paid whispers to ride once more, in the addon's nine languages. A word of up to three letters of
-- ours stands alone; a longer one may be the beginning of a word ("invoc").
local ONE_MORE = { "another", "one more", "1 more", "noch ein", "otro", "otra", "encore un", "un autre", "outro", "outra", "mais um",
	"еще", "ещё", "Еще", "Ещё", "한번 더", "한 번 더", "再来", "再來" } -- (matched, never drawn)
local ONCE_MORE = { "again", "once more", "noch mal", "nochmal", "de nuevo", "encore", "de nouveau", "de novo", "снова", "Снова", "다시", "再" } -- (matched, never drawn)
local RIDE_WORD = { "port", "tp", "beschw", "invoc", "invoqu", "convoc", "evoc", "сумм", "Сумм", "призыв", "призов", "портал", "소환", "召唤", "召喚", -- (matched, never drawn)
	"拉我", "传送", "傳送" } -- (matched, never drawn)
local PLEASE = { "pls", "plz", "please", "can u", "can you", "could you", "can i", "could i", "need", "wtb", "me", "bitte", "por favor", "svp",
	"пж", "пожалуйста", "можно", "부탁", "주세요", "请", "請" } -- (matched, never drawn)
local THANKED = { "ty", "thx", "tysm", "tyvm", "thank", "danke", "gracias", "merci", "obrigad", "valeu", "спасибо", "Спасибо", "спс", "감사", "고마", "谢", "謝" } -- (matched, never drawn)
local REFUSED = { "no", "not", "dont", "nein", "kein", "non", "não", "не ", "Не ", "不" } -- (matched, never drawn)
local function says(s, list)
	for _, p in ipairs(list) do
		local latin = p:find("^%a")
		if s:find((latin and "%f[%w]" or "") .. p .. (latin and #p <= 3 and "%f[%W]" or "")) then return true end
	end
	return false
end

-- Somebody who has paid (or was just brought) asks for another summon: "invite" (a clear request), "lead" (a row for the driver to
-- decide on) or nil (no request: "thanks again for the summon", "great summon, will use you again").
function DR.AsksAgain(text, sender)
	if type(text) ~= "string" or #text > 80 then return nil end
	local kind = DR.Classify(text)
	if kind == "request" and (DR.WuberLine(text) or not DR.BareAsk(text) and DR.Careful(text, "whisper", sender) == "invite") then return "invite" end
	local s = text:lower():gsub("['`]", ""):gsub("%f[%w](t[hy]%a*)%s+again", "%1"):gsub("(thank%s+you)%s+again", "%1")
	if not (kind == "request" or says(s, RIDE_WORD)) or says(s, REFUSED) then return nil end
	local please = says(s, PLEASE)
	if says(s, ONE_MORE) and (please or not says(s, THANKED)) or please and says(s, ONCE_MORE) then return "lead" end
	return nil
end

-- (4.2.1) Does a whisper say thank you and nothing else ("Thank you, Ana! o/", "ty for the summon")? For the driver who has switched "Thank-you alerts"
-- off (Drive.Bell): only such a whisper makes no sound. Every word must be one of these, a word of my own name, or stand behind "for": a question,
-- a number, a "please" or any word that is not here makes it more than thanks, and the driver is alerted as ever.
-- The lists are made when the first whisper is asked about, not at login: with those alerts on nobody needs them.
local ONLY
local function onlyWords()
	ONLY = { thanks = {}, polite = {}, back = {}, small = {}, ride = {} }
	for list, words in pairs({
		thanks = "ty thx thnx tnx tks thank thanks thankyou tysm tyvm tyty cheers danke dank dankesch\195\182n dankeschoen gracias merci obrigado obrigada obg valeu vlw "
			.. "спасибо спс пасиб пасибо благодарю сенкс", -- (matched, never drawn)
		polite = "so much very a lot alot you u kindly really man mate bro dude sir friend buddy boss have nice good great day night evening bye cya gl hf "
			.. "fast quick service awesome amazing perfect best appreciate appreciated xd sch\195\182n schoen sehr vielen vielmals herzlichen dir euch tag abend muchas "
			.. "muy amable amigo buen d\195\173a beaucoup bonne journ\195\169e soir\195\169e toi muito cara mano "
			.. "большое огромное тебе вам друг бро удачи", -- (matched, never drawn)
		back = "for f\195\188r por pelo pela pour за", -- (matched, never drawn)
		small = "the a that your ur my den die das el la le o un une",
		ride = "summon summons sum ride port portal lift taxi tp trip help inv invite beschw\195\182rung fahrt hilfe invocaci\195\179n viaje ayuda invocation trajet aide "
			.. "invoca\195\167\195\163o viagem carona ajuda призыв суммон саммон портал помощь", -- (matched, never drawn)
	}) do
		for w in words:gmatch("%S+") do ONLY[list][w] = true end
	end
end
-- (4.2.1) The same for the languages that are written without spaces: thanks, and the words that go with them.
local THANKS_JOINED = { "감사합니다", "감사해요", "감사", "고맙습니다", "고마워요", "고마워", "땡큐", "ㄱㅅ", "ㄳ", "谢谢", "谢啦", "谢了", "多谢", "感谢", "謝謝", "謝啦", "謝了", "多謝", "感謝" } -- (matched, never drawn)
local POLITE_JOINED = { "수고하셨습니다", "수고하세요", "님", "老板", "老闆", "大佬", "辛苦了", "非常", "你", "您", "啦", "了" } -- (matched, never drawn)
-- (4.2.1) The check itself: smileys and waves are taken out, then it goes word by word. The first word that is no part of a thank-you ends it with "no".
function DR.OnlyThanks(text)
	if type(text) ~= "string" or #text > 120 or text:find("[|?]") or text:find("\194\191", 1, true) or text:find("\239\188\159", 1, true) or DR.WuberLine(text) then return false end -- (matched, never drawn)
	if not ONLY then onlyWords() end
	local s = text:gsub("<3", " "):gsub("%f[%w]o/", " "):gsub("[:;=]%-?[dDpP]%f[%W]", " "):gsub("\194[\160\161]", " ")
	s = sayWords(s)
	local thanks, n = false, 0
	for _, p in ipairs(THANKS_JOINED) do
		s, n = s:gsub(p, " ")
		thanks = thanks or n > 0
	end
	if thanks then for _, p in ipairs(POLITE_JOINED) do s = s:gsub(p, " ") end end
	local mine, words = {}, {}
	for w in W.PlaceWords(W.Me()):gmatch("%S+") do mine[w] = not ONLY.ride[w] end
	for w in s:gmatch("%S+") do words[#words + 1] = w end
	local i = 1
	while words[i] do
		local w = words[i]
		if ONLY.thanks[w] then thanks = true
		elseif ONLY.back[w] and thanks then -- ("ty for the summon")
			if ONLY.small[words[i + 1] or ""] then i = i + 1 end
			i = i + 1
			if not ONLY.ride[words[i] or ""] then return false end
		elseif not (ONLY.polite[w] or mine[w]) then return false end
		i = i + 1
	end
	return thanks
end

-- Decides whether a chat line clearly asks for a summon for the sender.
-- channel: "whisper" or "public". sender: optional player name. Returns verdict ("invite", "lead", "ignore") and a plain reason.
-- bare: what DR.BareAsk says of this text (false: nothing), when the caller has asked it already.
function DR.Careful(text, channel, sender, bare)
	local isPublic = channel == "public"
	if type(text) ~= "string" or text:match("^%s*$") then
		return isPublic and "ignore" or "lead", "empty"
	end
	local norm = DR.Norm((text:gsub(">+", " to ")))
	local allWords = {}
	for w in norm:gmatch("%S+") do allWords[#allWords + 1] = w end
	local place, nice
	if not isPublic and bare == nil then bare, place, nice = DR.BareAsk(text) end
	if #allWords == 0 and not bare then -- (a line in other letters holds no word the rules below know)
		return isPublic and "ignore" or "lead", "empty"
	end
	if not isPublic then
		if bare then
			-- (words the driver marked as a wrong invite are held for everyone here, a place's name too)
			local oopsWhy = oopsReason(text, sender)
			if oopsWhy then return "lead", oopsWhy end
			-- a friend or guild member who says only "inv" may want the group, not a ride, and only a place may say where they are
			if (INVITE_WORD[bare] or place and not nice) and knowsUs(sender) then
				return "lead", "no asking word"
			end
			return "invite", "clear request"
		end
		local okW, reason = checkWhisper(text, norm, allWords, true)
		if okW then
			if not (DR.WuberLine and DR.WuberLine(text)) then
				local oopsWhy = oopsReason(text, sender, true)
				if oopsWhy then return "lead", oopsWhy end
			end
			return "invite", reason
		end
		return "lead", reason
	end
	if text:lower():find("[wuber]", 1, true) then return "ignore", "wuber advert" end
	if DR.HasGameLink and DR.HasGameLink(text) then return "ignore", "game link" end
	local seller = findSeller(norm, allWords, clearBuyerAsk(text, allWords))
	if seller then return "ignore", seller end
	local want = DR.PublicWant and DR.PublicWant(text)
	-- (lead review) the third value is what DR.PublicWant said, so the caller does not ask it twice
	if not want or want == "elsewhere" then
		return "ignore", want == "elsewhere" and "another place" or "not a buyer", want
	end
	local hasAsk = hasPublicAsk(norm, allWords)
	local hasQ = text:find("?", 1, true) ~= nil
	if not hasAsk and not hasQ then return "ignore", "no asking word", nil end
	if want == "match" and hasAsk then
		local fp = publicFalsePositive(allWords)
		if fp then return "lead", fp, want end
		local okW, reason = checkWhisper(text, norm, allWords)
		if okW then
			local oopsWhy = oopsReason(text, sender, true)
			if oopsWhy then return "lead", oopsWhy, want end
			return "invite", reason, want
		end
		return "lead", reason, want
	end
	-- (the maintainer, 1 Dec 2026) a public line becomes a rider only when it asks for a place we serve: a line with
	-- no place or an unclear one ("LF MAGE portal", "summon plz") is ignored; whispers are not read here
	if want ~= "match" then
		return "ignore", mageAsk(allWords) and "asks for a mage's portal" or (want == "noplace" and "no place named" or "unclear destination"), want
	end
	return "lead", "no asking word", want
end

---------------------------------------------------------------------------
-- A price named in a public request (the driver's "Skip requests that offer less than my price")
---------------------------------------------------------------------------

local COIN = { g = 10000, gp = 10000, gold = 10000, s = 100, sil = 100, silver = 100, c = 1, cu = 1, copper = 1 }
local PAY_MARK = { pay = true, paying = true, ["for"] = true, offer = true, offering = true, give = true, giving = true, tip = true, tipping = true }
local TIP_MARK = { tip = true, tipping = true }
local TIME_MARK = { ["in"] = true, within = true, after = true }
-- "free" is a price of nothing only where it asks for a free summon ("free summon", "for free", the last word),
-- not where the rider says they are free (available): "im free now", "free to go", "got a free slot", "will be free soon"
local FREE_NOT_BEFORE = { im = true, m = true, am = true, are = true, be = true, is = true, got = true }
local FREE_NOT_AFTER = { to = true, now = true, after = true, soon = true, slot = true, later = true, atm = true, rn = true, ["in"] = true }

local function readNumber(str)
	str = str:gsub("[%.,]+$", "")
	if str:match("^%d+,%d%d%d$") then str = str:gsub(",", "")
	elseif str:match("^%d+,%d%d?$") then str = str:gsub(",", ".") end
	return tonumber(str)
end

-- The words just before position i of s (at most two, lower case).
local function wordsBefore(s, i)
	local a, b
	for w in s:sub(math.max(1, i - 24), i - 1):gmatch("%a+") do a, b = b, w end
	return a, b
end

-- The amounts a line names: { v = copper, mark, tip, from, to = where it stands in s }, and s, the line in lower case.
local function amounts(text)
	local s = (text:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	local found, i, n = {}, 1, #s
	while i <= n do
		local numStr = s:match("^%d[%d%.,]*", i)
		if numStr and (i == 1 or not s:sub(i - 1, i - 1):match("%w")) then
			local cur, total, last, any = i, 0, math.huge, false
			while true do
				local ns = s:match("^%d[%d%.,]*", cur)
				if not ns then break end
				local ne = cur + #ns
				local us = s:match("^ ?(%a+)", ne)
				local mult = us and COIN[us]
				if not mult or mult >= last then
					-- "1g50": two digits tight after gold are silver
					local tight = (any and last == 10000 and ns:match("^%d%d?$") and s:sub(cur - 1, cur - 1):match("%a")) and ns or nil
					if tight then total = total + tonumber(tight) * 100 cur = ne end
					break
				end
				local v = readNumber(ns)
				if not v then any = false break end
				total, last, any = total + v * mult, mult, true
				cur = ne + (s:sub(ne, ne) == " " and 1 or 0) + #us
				local after = s:sub(cur, cur)
				if after:match("%a") then any = false break end -- "70sec", "5 coins": a word, not a unit
				if s:sub(cur, cur) == " " then
					local nxt = s:match("^ (%d[%d%.,]*)", cur)
					if nxt then cur = cur + 1 end
				end
			end
			if any then
				local a, b = wordsBefore(s, i)
				if not (TIME_MARK[b or ""] and total < 10000) then
					found[#found + 1] = { v = math.floor(total + 0.5), mark = (PAY_MARK[a or ""] or PAY_MARK[b or ""]) and true or false,
						tip = (TIP_MARK[a or ""] or TIP_MARK[b or ""]) and true or false, from = i, to = cur - 1 }
				end
			end
			i = math.max(cur, i + #numStr)
		else
			i = i + 1
		end
	end
	return found, s
end

-- The price a public line offers, in copper: "70s", "70 silver", "1g", "1.5g", "1g50s", "50c", "free". A tip is extra money, so the word tip alone is no price.
-- nil when it names none (a bare number is no price), or names several and none stands next to a word like
-- pay / for / paying / offering.
function DR.OfferedPrice(text)
	if type(text) ~= "string" then return nil end
	local found, s = amounts(text)
	if #found == 0 then
		local words = {}
		for w in s:gmatch("%a+") do words[#words + 1] = w end
		for k, w in ipairs(words) do
			if w == "free" then
				local before, after = words[k - 1], words[k + 1]
				if before == "for" or not (FREE_NOT_BEFORE[before or ""] or FREE_NOT_AFTER[after or ""]) then return 0 end
			end
		end
		return nil
	end
	-- an amount after the word tip is extra money on top of a price named elsewhere in the line, never the price itself
	local rest = {}
	for _, f in ipairs(found) do if not f.tip then rest[#rest + 1] = f end end
	if #rest > 0 then found = rest end
	local only, marked = nil, nil
	for _, f in ipairs(found) do
		if only == nil then only = f.v elseif only ~= f.v then only = false end
		if f.mark then
			if marked == nil then marked = f.v elseif marked ~= f.v then marked = false end
		end
	end
	if only then return only end
	return marked or nil
end

-- (2.9.15) The whisper back names the price, so many say it too: "summon UC 60s", "summon UC for 60s", "inv 60s". The gate above
-- reads a price without an asking word as an advert, and from somebody we told no price it stays one ("summon 5g"). The answer of
-- somebody we did tell (Drive.Queue, fareNamed) that names one amount, which covers what they pay (fare), is read without it:
-- returns those words when they are a clear request (DR.Careful's own answer to them), else nil.
function DR.AskAtFare(text, sender, fare)
	if type(text) ~= "string" then return nil end
	local found, s = amounts(text)
	if #found ~= 1 or found[1].v <= 0 or found[1].v < (tonumber(fare) or 0) then return nil end
	local plain = s:sub(1, found[1].from - 1):gsub("%f[%a]for%s*$", "") .. " " .. s:sub(found[1].to + 1)
	if DR.Careful(plain, "whisper", sender) ~= "invite" or oopsReason(text, sender, true) then return nil end
	return plain
end

-- What the driver asks for a ride to this place (copper). One price for every place today.
function DR.PriceFor(place)
	local ch = DR.char and DR.char()
	return tonumber(ch and ch.price) or W.MIN_PRICE or 5000
end

-- What a rider pays here now, which is what an offer is held against: the driver's price, in WUBER HOUR the hour's.
local function asks(place)
	local mine = DR.PriceFor(place)
	if DR.WuberHourActive and DR.WuberHourActive() then mine = math.min(mine, W.WUBER_HOUR_PRICE or 6700) end
	return mine
end

-- true, offered, mine when the line names a price below the driver's own (and the switch is on).
function DR.OfferBelowPrice(text, place)
	if DR.opts and DR.opts().skipLowOffers == false then return false end
	local offered = DR.OfferedPrice(text)
	if offered == nil then return false end
	local mine = asks(place)
	if mine > 0 and offered < mine then return true, offered, mine end
	return false
end

---------------------------------------------------------------------------
-- The lowest price the driver accepts (accept lower price): with "Skip requests that offer less than my price"
-- off, a public line naming a price under the driver's own but at least this is taken at the asker's price.
---------------------------------------------------------------------------

-- The lowest price in force (copper), or nil when it does nothing: unset, or the skip switch on. Never under Wuber's lowest
-- fare; and never above what a rider pays here now: (3.0.0) with both at 1g every lower offer is skipped, none is taken at 1g.
function DR.LowestPrice(place)
	if not (DR.opts and DR.opts().skipLowOffers == false) then return nil end
	local ch = DR.char and DR.char()
	local low = tonumber(ch and ch.lowestPrice)
	if not low or low ~= low or low <= 0 then return nil end
	return math.min(math.max(W.MIN_PRICE or 5000, math.floor(low)), asks(place))
end

-- Sets the lowest price (copper); nil or 0 switches it off. Kept on the character, next to the price.
function DR.SetLowestPrice(copper)
	local ch = DR.char and DR.char()
	if type(ch) ~= "table" then return nil end
	copper = tonumber(copper)
	if not copper or copper ~= copper or copper <= 0 then
		ch.lowestPrice = nil
	else
		ch.lowestPrice = math.max(W.MIN_PRICE or 5000, math.min(99999999, math.floor(copper + 0.5)))
		if copper < W.MIN_PRICE and DR.Alert then DR.Alert(W.Lf("The lowest fare on Wuber is %s. A driver's time is worth it.", W.Money(W.MIN_PRICE)), "info") end
	end
	if DR.Changed then DR.Changed() end
	return ch.lowestPrice
end

-- What a public line's price means for the driver: "skip", offered, limit (below the price with the skip switch on,
-- or below the lowest price with it off); "deal", offered, mine (taken at the asker's price); "tell", offered, mine
-- (3.0.0: below the price, the switch off and no lowest price: they hear the price before any invite); or nil (no price,
-- a price that cannot be read, or at or above the driver's own: the normal price).
function DR.OfferDeal(text, place)
	return DR.OfferVerdict(DR.OfferedPrice(text), place)
end

-- The same rule on a number (copper) instead of a line of text: an offer made in the app. Gives what OfferDeal
-- gives: "skip", offered, limit / "deal" or "tell", offered, mine / nil. nil also for no number.
function DR.OfferVerdict(offered, place)
	offered = tonumber(offered)
	if offered == nil or offered ~= offered then return nil end
	local mine = asks(place)
	if offered >= mine then return nil end
	if not (DR.opts and DR.opts().skipLowOffers == false) then return "skip", offered, mine end
	local lowest = DR.LowestPrice(place)
	if not lowest then return "tell", math.floor(offered), mine end
	if offered < lowest then return "skip", offered, lowest end
	return "deal", math.floor(offered), mine
end

---------------------------------------------------------------------------
-- A seller's advert in public chat ("Heard in chat", reader only: it lists nothing, sends nothing, saves nothing)
---------------------------------------------------------------------------

local SELLER_LINE_MAX = 160
local PORT_WORDS = { port = true, portal = true, ports = true, portals = true }
-- Words of a line that asks, recruits or looks for a group: never a seller of a summon.
local NOT_SELLER = { lfm = true, lfg = true, lf = true, lfs = true, wtb = true, iso = true, looking = true, lookin = true,
	recruiting = true, guild = true, anyone = true, anybody = true, someone = true, somebody = true,
	need = true, needs = true, needed = true, want = true, wanted = true, wanting = true,
	buy = true, buying = true, pay = true, paying = true, can = true, could = true, any = true,
	stone = true, stones = true, mail = true,
	-- a carry, a farm, a boost or a dungeon run is what is sold; the summon only comes with it
	carry = true, carries = true, carrying = true, farm = true, farms = true, farming = true,
	boost = true, boosts = true, boosting = true, run = true, runs = true }
-- A seller marker that cannot be read as the asker's own words ("ready", "open", "whisper" alone are not enough).
local STRONG_SELL = { wts = true, sell = true, sells = true, sellin = true, offering = true, offer = true,
	offers = true, available = true, avail = true, cheapest = true }
-- (#337) "tp" sells a summon too: "wts tp uc" is a seller like "wts summon uc"
local SHORT_SUMMON = { sum = true, summ = true, sums = true, summs = true, tp = true }

-- The one place a line names (its entry in the place table), counted over the whole line whatever word stands
-- before it, or nil for none or for two or more different places.
local function onePlace(words)
	if not (DR.Mentions and DR.PlaceEntry) then return nil end
	local mine, others = DR.Mentions(words)
	local seen, count, first = {}, 0, nil
	local function add(entry)
		if entry and not seen[entry] then
			seen[entry] = true
			count = count + 1
			first = first or entry
		end
	end
	for _, m in ipairs(mine) do add(DR.PlaceEntry(m.name)) end
	for _, m in ipairs(others) do add(m.entry) end
	if count == 1 then return first end
	return nil
end

-- The plain advert: a line with "selling", "cheap", "gold", "dm me" or "pls" is a seller's only when ALL of it reads as
--   [lock] selling [cheap] [lock] summon(s) [to] <one place>, then a price and / or "w me [pls]" in any order ("pls" may also end a line with a price)
-- (or "cheap summons to <place> <price>", with no seller word: more than one summon and a price, as a buyer may say
-- "cheap summon"). Every word has its turn; one that has none (an item, "boost", "guild", "portal", "who") ends it.
local PLAIN_OFFER = { wts = true, selling = true, sellin = true, offering = true }
local PLAIN_LOCK = { lock = true, warlock = true }
local PLAIN_CHEAP = { cheap = true, cheapest = true, fast = true, quick = true }
local PLAIN_CONTACT = { w = true, whisper = true, pm = true, dm = true, msg = true, message = true, pst = true }
local PLAIN_ALONE = { whisper = true, pm = true, pst = true } -- a contact word that needs no "me"
local PLAIN_EACH = { each = true, ea = true, pp = true }

-- "summon" or "summons" (one letter wrong at most), never "summoner" or "summoning".
local function oneSummon(w)
	return SHORT_SUMMON[w] or w == "sums" or (#w >= 4 and (DR.Distance(w, "summon", 1) <= 1 or DR.Distance(w, "summons", 1) <= 1))
end

-- The price that starts at word i: the word after it, or nil ("1g", "1g50s", "1g 50s", "50 silver"; three digits at most).
local function plainPrice(words, i)
	local w, unit = words[i] or "", words[i + 1] or ""
	if w:match("^%d%d?%d?g%d%d?s?$") then return i + 1 end
	local tight = w:match("^%d%d?%d?([gs])$")
	local apart = not tight and w:match("^%d%d?%d?$") and (unit == "gold" or unit == "silver" or unit == "g" or unit == "s") and unit:sub(1, 1)
	if not (tight or apart) then return nil end
	local after = i + (tight and 1 or 2)
	if (tight or apart) == "g" and (words[after] or ""):match("^%d%d?s$") then return after + 1 end
	if (tight or apart) == "g" and (words[after] or ""):match("^%d%d?$") and words[after + 1] == "silver" then return after + 2 end
	return after
end

-- The place such a line sells a summon to (its entry) and the price (copper or nil); nil when any word is out of turn.
local function plainAdvert(text)
	if text:find("[^%w%s%.,!:'>%-]") then return nil end
	-- "1.5g" is one price, not "1" and "5g"
	local words = {}
	for w in DR.Norm((text:gsub("(%d)[%.,](%d)", "%1%2"):gsub(">+", " to "))):gmatch("%S+") do words[#words + 1] = w end
	local i = PLAIN_LOCK[words[1] or ""] and 2 or 1
	local offer = PLAIN_OFFER[words[i] or ""]
	if offer then i = i + 1 end
	local cheap = false
	while PLAIN_CHEAP[words[i] or ""] or PLAIN_LOCK[words[i] or ""] do
		cheap = cheap or words[i] == "cheap" or words[i] == "cheapest"
		i = i + 1
	end
	local summon = words[i]
	if not (summon and oneSummon(summon)) then return nil end
	if not offer and not (cheap and summon:sub(-1) == "s") then return nil end
	i = i + 1
	if words[i] == "to" or words[i] == "2" then i = i + 1 end
	-- the place, spelled as the table has it, the longest name first; "dm" alone is two dungeons and "dm me"
	local entry
	for n = 4, 1, -1 do
		if i + n - 1 <= #words then
			local name = table.concat(words, " ", i, i + n - 1)
			entry = name ~= "dm" and DR.PlaceEntry(name) or nil
			if entry then i = i + n break end
		end
	end
	if not entry then return nil end
	local priced, contact = false, false
	while words[i] do
		local w = words[i]
		local after = not priced and plainPrice(words, w == "for" and i + 1 or i)
		if after then
			priced, i = true, after
			if PLAIN_EACH[words[i] or ""] then i = i + 1 end
		elseif not contact and PLAIN_CONTACT[w] and (words[i + 1] == "me" or PLAIN_ALONE[w]) then
			contact, i = true, i + (words[i + 1] == "me" and 2 or 1)
			if words[i] == "for" and (words[i + 1] == "inv" or words[i + 1] == "invite") then i = i + 2 end
			if POLITE[words[i] or ""] then i = i + 1 end
		elseif PLAIN_CHEAP[w] then
			i = i + 1
		elseif offer and priced and POLITE[w] and i == #words then -- "selling summon to <place> 1g pls"
			i = i + 1
		else
			return nil
		end
	end
	-- no price and no "whisper me": it may be somebody asking who sells
	if not (priced or (offer and contact)) then return nil end
	local price = DR.OfferedPrice(text)
	if priced and not price then return nil end
	return entry, price
end

-- What a public line sells: the place (the place table's own spelling) and the price in copper (nil when it names
-- none), or nil when the line is not clearly one seller's advert for one summon to one known place. Strict on
-- purpose: a missed seller costs nothing, a wrong one costs trust. The careful gate's reading in reverse; it uses
-- the same word lists. Pure: no state, nothing logged.
function DR.SellerLine(text)
	if type(text) ~= "string" or #text == 0 or #text > SELLER_LINE_MAX then return nil end
	if text:lower():find("[wuber]", 1, true) then return nil end
	if DR.HasGameLink and DR.HasGameLink(text) then return nil end
	if text:find("\n", 1, true) or text:find("\r", 1, true) or text:find("|", 1, true) then return nil end
	if text:gsub("\226\128\153", "'"):find("[\128-\255]") then return nil end
	if text:find("?", 1, true) or text:find("[", 1, true) or text:find("]", 1, true)
		or text:find("/", 1, true) then return nil end
	if not W.SentenceSpam then return nil end
	-- a link or a long number is never a seller's; a blocked word ("selling", "cheap", "gold") only in a plain advert
	local spam = W.SentenceSpam(text, true)
	if spam and spam ~= "word" then return nil end
	local plain, plainCost = plainAdvert(text)
	if plain then return plain[1], plainCost end
	if spam then return nil end
	local norm = DR.Norm((text:gsub(">+", " to ")))
	local words = {}
	for w in norm:gmatch("%S+") do words[#words + 1] = w end
	if #words == 0 then return nil end
	local sells = findSeller(norm, words, false)
	if not sells then return nil end
	local strong = sells:find("^advert phrase") ~= nil
	for _, w in ipairs(words) do
		if STRONG_SELL[w] then strong = true end
	end
	if not strong then return nil end
	if asksToBuy(words) or clearBuyerAsk(text, words) or hasPublicAsk(norm, words) then return nil end
	local about = false
	for _, w in ipairs(words) do
		if PORT_WORDS[w] or NOT_SELLER[w] then return nil end
		if SHORT_SUMMON[w] or DR.Summonish(w) then about = true end
	end
	if not about and (hasPhrase(norm, "lock taxi") or hasPhrase(norm, "locks taxi") or hasPhrase(norm, "warlock taxi")) then about = true end
	if not about then return nil end
	local entry = onePlace(words)
	if not entry then return nil end
	return entry[1], DR.OfferedPrice(text)
end

-- (3.0.0) Does a whisper ask for a summon, or what one costs? For the driver's sound alone (Drive.Leads), so wider than DR.Careful's
-- "invite": in doubt it does, since a missed asker is worse than one sound too many. Not a thank-you, "nvm", a seller, a guild's
-- invite or Wuber's own advert. The second value is true for a clear request.
local THANK_FIRST = { thank = true, thankyou = true, tyvm = true, tysm = true, cheers = true }
local NO_MORE = { "nvm", "nevermind", "never mind", "no need", "dont need", "no longer", "already got", "already have", "got one", "found one" }
local SELLS = { wts = true, sell = true, sells = true, selling = true, sellin = true, offering = true, offers = true }
local YOU = { u = true, you = true, still = true }
local GUILD = { guild = true, recruiting = true, lfm = true }
local function whisperAsks(text)
	local kind = DR.Classify(text)
	if DR.WuberLine(text) then return true, true end
	if DR.BareAsk(text) then return true, kind == "request" end -- (a place's name alone may be chat after a ride)
	if kind ~= "request" and kind ~= "price" then return false end
	local verdict, why = DR.Careful(text, "whisper", nil, false) -- (DR.BareAsk said nothing above)
	if verdict == "invite" then return true, true end
	if why == "thanks about the past" or why == "wuber advert" then return false end
	local norm = DR.Norm(text)
	if hasAnyPhrase(norm, NO_MORE) then return false end
	local words, summon = {}, false
	for w in norm:gmatch("%S+") do
		words[#words + 1] = w
		summon = summon or (DR.Summonish and DR.Summonish(w)) and true or false
	end
	if THANK_FIRST[words[1]] then return false end
	local asks = text:find("%?%s*$") ~= nil or hasPhrase(norm, "how much")
	for i, w in ipairs(words) do
		if SELLS[w] and not asks and not YOU[words[i - 1]] then return false end
		if GUILD[w] and not summon then return false end
	end
	return true, false
end
function DR.WhisperAsks(text) return DR.CharOnce(whisperAsks, text) end -- (it only reads the settings)
