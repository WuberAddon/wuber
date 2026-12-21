-- Wuber Eats faster delivery at an Inn (GOOGLE-EATS-INN-FAST):
--   Wire: optional trailing `rest` field on `o` and `w`, empty middle optional fields preserved, length < 80, legacy compat
--   Rule 1: buyer accepted order card shows resting vs non-resting Inn line (hidden when not accepted; updates on PLAYER_UPDATE_RESTING)
--   Rule 2: Mage accepted offer shows buyer Inn state (hidden when nil) and Scroll of Liminal Passage line when resting + in group
--   Rule 3: "Ask to meet at an Inn" button when accepted and buyerResting ~= true and not sheet (combat-guarded, opens chat box / falls back to W.Print, never SendChatMessage)
--   Rule 4: Warlock driver with an accepted Eats order never penalizes that order's Mage for Scroll of Liminal Passage or arrival without summon; non-Eats Mages still trigger
--   Rule 5: zero mention of portals in the 7 new strings; both buyer strings registered in Eats.BUYER_WORDS
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local SCROLL_SPELL = 434752

local INN_KEYS = {
	"Faster delivery: wait at an Inn or in a city.",
	"You're at an Inn: your Mage can reach you fast.",
	"Buyer is at an Inn.",
	"Buyer is not at an Inn.",
	"Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast.",
	"Ask to meet at an Inn",
	"To get your order faster, wait at an Inn or in a city and I'll come to you.",
}

local function setupPair(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, opts.mage or MAGE)
	local b = T.rider(w, opts.buyer or BUYER, { class = opts.buyerClass or "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	return w, m, b
end

local function hasWord(frame, text)
	for _, s in ipairs(E.words(frame)) do
		if s == text then return true end
	end
	return false
end

test("eats inn fast: wire rest field, trailing trim, empty middle preserved, legacy compat, size < 80", function()
	local w, m, b = setupPair()
	local Eats = m.W.Eats
	eq(Eats.SUBS.o[#Eats.SUBS.o], "rest", "SUBS.o ends with rest")
	eq(Eats.SUBS.w[#Eats.SUBS.w], "rest", "SUBS.w ends with rest")

	-- o with empty level and rest=1 must keep level slot empty (never shift rest into level)
	local oNoLv = Eats.Encode("o", { id = "AbCdEf", map = 1454, rows = { { item = 8077, stacks = 2 } }, rest = 1 })
	ok(type(oNoLv) == "string" and #oNoLv < Eats.EATS.MAX_BYTES, "o without level + rest=1 encodes < 80")
	local _, _, of1 = b.W.Decode(oNoLv or "")
	local dec1 = Eats.Decode(of1)
	ok(dec1 ~= nil, "o without level + rest=1 decodes")
	eq(dec1 and dec1.level, nil, "level stays nil when empty before rest")
	eq(dec1 and dec1.rest, 1, "rest stays 1 in its own field")

	-- o with rest=0 and no level decodes to rest=0 (not nil)
	local oRest0 = Eats.Encode("o", { id = "AbCdEf", map = 1454, rows = { { item = 8077, stacks = 1 } }, rest = 0 })
	local _, _, of0 = b.W.Decode(oRest0 or "")
	local dec0 = Eats.Decode(of0)
	eq(dec0 and dec0.level, nil, "rest=0: level is nil")
	eq(dec0 and dec0.rest, 0, "rest=0 preserved")

	-- o with neither level nor rest trims both trailing empty optionals
	local oTrim = Eats.Encode("o", { id = "AbCdEf", map = 1454, rows = { { item = "w", stacks = 1 } } })
	eq(oTrim, "O~1~o~e1~AbCdEf~1454~wx1", "trailing empty optional fields trimmed on o")

	-- w with empty cap and rest=1 keeps cap slot empty
	local wNoCap = Eats.Encode("w", { id = "AbCdEf", map = 1454, x = 500, y = 400, rest = 1 })
	ok(type(wNoCap) == "string" and #wNoCap < Eats.EATS.MAX_BYTES, "w without cap + rest=1 encodes < 80")
	local _, _, wf1 = b.W.Decode(wNoCap or "")
	local wdec1 = Eats.Decode(wf1)
	eq(wdec1 and wdec1.cap, nil, "cap stays nil when empty before rest")
	eq(wdec1 and wdec1.rest, 1, "w rest=1 preserved")

	-- w with neither cap nor rest trims both trailing empty optionals
	local wTrim = Eats.Encode("w", { id = "AbCdEf", map = 1454, x = 500, y = 400 })
	eq(wTrim, "O~1~w~e1~AbCdEf~1454~500~400", "trailing empty optional fields trimmed on w")

	-- worst-case lengths stay under 80 bytes
	local sixRows = {
		{ item = 22895, stacks = 1 }, { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 },
		{ item = 22895, stacks = 1 }, { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 },
	}
	local oMax = Eats.Encode("o", { id = "AbCdEf", map = 99999, rows = sixRows, level = 99, rest = 1 })
	ok(type(oMax) == "string" and #oMax < Eats.EATS.MAX_BYTES, "worst-case o + level + rest < 80: " .. tostring(oMax and #oMax))
	local wMax = Eats.Encode("w", { id = "AbCdEf", map = 99999, x = 1000, y = 1000, cap = 1, rest = 1 })
	ok(type(wMax) == "string" and #wMax < Eats.EATS.MAX_BYTES, "worst-case w + cap + rest < 80: " .. tostring(wMax and #wMax))

	-- legacy messages without rest decode with rest == nil; invalid rest values dropped
	local _, _, oldO = b.W.Decode("O~1~o~e1~AbCdEf~1454~wx1")
	eq((Eats.Decode(oldO) or {}).rest, nil, "legacy o has rest == nil")
	local _, _, oldW = b.W.Decode("O~1~w~e1~AbCdEf~1454~500~400")
	eq((Eats.Decode(oldW) or {}).rest, nil, "legacy w has rest == nil")
	for _, bad in ipairs({ "2", "-1", "yes", "true", "01" }) do
		local _, _, badO = b.W.Decode("O~1~o~e1~AbCdEf~1454~wx1~37~" .. bad)
		eq(Eats.Decode(badO), nil, "bad o rest dropped: " .. bad)
		local _, _, badW = b.W.Decode("O~1~w~e1~AbCdEf~1454~500~400~1~" .. bad)
		eq(Eats.Decode(badW), nil, "bad w rest dropped: " .. bad)
	end
	T.clean(w)
end)

test("eats inn fast: Order resting helpers, SetBuyerResting, BuyerInGroup, and Track updates", function()
	local w, m, b = setupPair()
	-- safe IsResting wrapper
	b.env.IsResting = nil
	eq(b.W.Eats.IsResting(), false, "missing IsResting -> false")
	b.env.IsResting = function() error("boom") end
	eq(b.W.Eats.IsResting(), false, "erroring IsResting -> false")
	b.env.IsResting = function() return "yes" end
	eq(b.W.Eats.IsResting(), false, "non-boolean IsResting -> false")
	b.env.IsResting = function() return H.SECRET end
	eq(b.W.Eats.IsResting(), false, "secret IsResting -> false")
	b.env.IsResting = function() return false end
	eq(b.W.Eats.IsResting(), false, "IsResting false -> false")

	-- place order while NOT resting -> Mage receives buyerResting == false (not nil!)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id ~= nil, "order placed")
	w:advance(1)
	local mo = m.W.Eats.Order(id)
	eq(mo and mo.buyerResting, false, "Mage sees buyerResting == false (not nil) when buyer not resting")

	-- SetBuyerResting fires EATS "order" only on change
	local orderEvents = 0
	m.W.Listen("EATS", function(what) if what == "order" then orderEvents = orderEvents + 1 end end)
	eq(m.W.Eats.SetBuyerResting(id, false), false, "no-op SetBuyerResting returns false")
	eq(orderEvents, 0, "no EATS order event on no-op")
	eq(m.W.Eats.SetBuyerResting(id, 1), true, "SetBuyerResting(1) returns true")
	eq(m.W.Eats.Order(id).buyerResting, true, "buyerResting updated to true")
	eq(orderEvents, 1, "EATS order fired once on change")
	eq(m.W.Eats.SetBuyerResting(id, true), false, "repeated true is no-op")
	eq(orderEvents, 1, "no second EATS order event")
	eq(m.W.Eats.SetBuyerResting(id, 0), true, "SetBuyerResting(0) resets to false")
	eq(m.W.Eats.Order(id).buyerResting, false, "buyerResting updated to false")
	eq(orderEvents, 2, "EATS order fired on second change")

	-- BuyerInGroup: solo -> false, party -> true, raid -> true
	eq(m.W.Eats.BuyerInGroup(mo), false, "solo: BuyerInGroup false")
	w:group({ m.player.name, b.player.name })
	w:advance(0.5)
	eq(m.W.Eats.BuyerInGroup(mo), true, "party: BuyerInGroup true")
	w:leave(b.player.name)
	w:advance(0.5)
	eq(m.W.Eats.BuyerInGroup(mo), false, "left party: BuyerInGroup false")
	local origUnitName = m.env.UnitName
	m.env.UnitName = function(u)
		if u == "raid17" then return b.player.name end
		return origUnitName(u)
	end
	eq(m.W.Eats.BuyerInGroup(mo), true, "raid17: BuyerInGroup true")
	m.env.UnitName = origUnitName

	-- Accept order, then buyer enters Inn and fires PLAYER_UPDATE_RESTING after POSITION_EVERY
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	local wMsgsBefore = #E.sent(w, BUYER, "w")
	ok(wMsgsBefore >= 1, "initial w sent on accept")
	eq(E.sent(w, BUYER, "w")[wMsgsBefore][10], "0", "initial w carries rest=0")

	-- Advance past POSITION_EVERY, switch buyer to resting, fire PLAYER_UPDATE_RESTING
	w:advance(m.W.Eats.EATS.POSITION_EVERY + 1)
	b.env.IsResting = function() return true end
	b:fire("PLAYER_UPDATE_RESTING")
	w:advance(1)
	local wMsgs = E.sent(w, BUYER, "w")
	ok(#wMsgs > wMsgsBefore, "PLAYER_UPDATE_RESTING sends updated w when due")
	eq(wMsgs[#wMsgs][10], "1", "updated w carries rest=1")
	eq(m.W.Eats.Order(id).buyerResting, true, "Mage order buyerResting updated from w")

	-- Legacy w without rest field leaves existing buyerResting untouched
	w:inject(BUYER, "O~1~w~e1~" .. id .. "~1454~500~500", "WHISPER", m)
	w:advance(0.5)
	eq(m.W.Eats.Order(id).buyerResting, true, "legacy w without rest preserves buyerResting")

	-- Second order placed while resting carries rest=1 -> buyerResting == true
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(1)
	b.env.IsResting = function() return true end
	local id2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m.W.Eats.Order(id2) and m.W.Eats.Order(id2).buyerResting, true, "PlaceOrder while resting sets buyerResting == true")
	T.clean(w)
end)

test("eats inn fast: Rule 1 buyer card lines on accepted order and live PLAYER_UPDATE_RESTING refresh", function()
	if not T.HAVE_UI then return end
	local w, m, b = setupPair()
	local L = b.W.L
	local waitLine = L["Faster delivery: wait at an Inn or in a city."]
	local atLine = L["You're at an Inn: your Mage can reach you fast."]

	b.env.IsResting = function() return false end
	local card = E.card(b, 320)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	-- waiting state: neither line shown
	ok(not hasWord(card, waitLine), "waiting order hides wait line")
	ok(not hasWord(card, atLine), "waiting order hides at-Inn line")

	-- accept while NOT resting
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	ok(hasWord(card, waitLine), "accepted non-resting shows wait line")
	ok(not hasWord(card, atLine), "accepted non-resting hides at-Inn line")

	-- enter Inn: PLAYER_UPDATE_RESTING refreshes card immediately (even before POSITION_EVERY)
	local sentBefore = #T.msgs(w, "O", BUYER)
	b.env.IsResting = function() return true end
	b:fire("PLAYER_UPDATE_RESTING")
	ok(hasWord(card, atLine), "PLAYER_UPDATE_RESTING refreshes buyer card to at-Inn line immediately")
	ok(not hasWord(card, waitLine), "wait line hidden once resting")
	eq(#T.msgs(w, "O", BUYER), sentBefore, "no extra message forced before POSITION_EVERY")

	-- leave Inn
	b.env.IsResting = function() return false end
	b:fire("PLAYER_UPDATE_RESTING")
	ok(hasWord(card, waitLine), "leaving Inn switches back to wait line")
	ok(not hasWord(card, atLine), "at-Inn line hidden after leaving Inn")

	-- cancelled: both lines hidden again
	b.W.Eats.CancelOrder(id)
	w:advance(1)
	ok(not hasWord(card, waitLine), "cancelled order hides wait line")
	ok(not hasWord(card, atLine), "cancelled order hides at-Inn line")
	T.clean(w)
end)

test("eats inn fast: Rule 2 & 3 Mage console lines, GROUP_ROSTER_UPDATE, Ask button combat guard & OpenChat/Print fallbacks", function()
	if not T.HAVE_UI then return end
	local w, m, b = setupPair()
	local L = m.W.L
	local lineAt = L["Buyer is at an Inn."]
	local lineNot = L["Buyer is not at an Inn."]
	local lineScroll = L["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."]
	local askLabel = L["Ask to meet at an Inn"]
	local wantWhisper = "/w " .. m.W.Tell(BUYER) .. " " .. L["To get your order faster, wait at an Inn or in a city and I'll come to you."]

	-- Track SendChatMessage calls to guarantee it is never called
	local chatSent = 0
	local origSend = m.env.SendChatMessage
	m.env.SendChatMessage = function(...) chatSent = chatSent + 1 if origSend then return origSend(...) end end

	-- Capture ChatFrameUtil.OpenChat
	local opened = {}
	m.env.ChatFrameUtil = { OpenChat = function(text) opened[#opened + 1] = text end }

	-- Buyer places order while NOT resting (rest = 0); waiting offer hides Inn lines & Ask button
	b.env.IsResting = function() return false end
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local con = E.console(m, 340)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", m.env.UIParent, "TOPLEFT", 10, -10)
	ok(not hasWord(con, lineAt) and not hasWord(con, lineNot), "waiting offer hides Inn lines")
	ok(not hasWord(con, askLabel), "waiting offer hides Ask button")
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	-- Leave any auto-invite group so we control group state deterministically
	w:leave(b.player.name)
	w:advance(0.5)

	m.W.Eats.RefreshConsole()
	local slot = con.offer and con.offer.wuberOffers and con.offer.wuberOffers[1]
	ok(slot ~= nil, "Mage offer slot built")
	ok(hasWord(con, lineNot), "buyerResting == false shows not-at-Inn line")
	ok(not hasWord(con, lineAt), "at-Inn line hidden")
	ok(not hasWord(con, lineScroll), "scroll line hidden")
	ok(slot.askInn and H.visible(slot.askInn), "Ask button visible when buyerResting == false")
	eq(E.text(slot.askInn.label), askLabel, "Ask button uses WORDS.askInn")

	-- Combat guard
	w:enterCombat(m)
	m:clickOn(slot.askInn)
	eq(#opened, 0, "combat: Ask button does not open chat")
	ok(hasWord(con, L["After combat"]), "combat: shows After combat")
	w:leaveCombat(m)
	w:advance(0.2)

	-- Out of combat: ChatFrameUtil.OpenChat called with exact whisper text
	m:clickOn(slot.askInn)
	eq(#opened, 1, "ChatFrameUtil.OpenChat called once")
	eq(opened[1], wantWhisper, "exact whisper text pre-filled")
	eq(chatSent, 0, "SendChatMessage never called")

	-- Fallback to ChatFrame_OpenChat when ChatFrameUtil is absent (false overrides harness api proxy)
	local legacyOpened = {}
	m.env.ChatFrameUtil = false
	m.env.ChatFrame_OpenChat = function(text) legacyOpened[#legacyOpened + 1] = text end
	m:clickOn(slot.askInn)
	eq(#legacyOpened, 1, "ChatFrame_OpenChat fallback called")
	eq(legacyOpened[1], wantWhisper, "legacy OpenChat gets exact whisper text")

	-- Fallback to W.Print when neither OpenChat function exists
	local printed = {}
	local origPrint = m.W.Print
	m.W.Print = function(msg) printed[#printed + 1] = msg end
	m.env.ChatFrame_OpenChat = false
	m:clickOn(slot.askInn)
	eq(#printed, 1, "W.Print fallback called when no OpenChat")
	eq(printed[1], wantWhisper, "W.Print fallback prints exact whisper text")
	eq(chatSent, 0, "SendChatMessage still never called")
	m.W.Print = origPrint

	-- Can't reach sheet hides Ask button
	m:clickOn(slot.reach)
	ok(not H.visible(slot.askInn), "Ask button hidden when Can't reach sheet is open")
	m:clickOn(slot.again)
	ok(H.visible(slot.askInn), "Ask button returns after Try again")

	-- Buyer enters Inn, NOT in group: at-Inn line shown, scroll line hidden, Ask button hidden
	m.W.Eats.SetBuyerResting(id, true)
	w:advance(0.2)
	ok(hasWord(con, lineAt), "buyerResting == true shows at-Inn line")
	ok(not hasWord(con, lineNot), "not-at-Inn line hidden")
	ok(not hasWord(con, lineScroll), "scroll line hidden while solo")
	ok(not H.visible(slot.askInn), "Ask button hidden when buyerResting == true")

	-- Buyer joins Mage's group -> GROUP_ROSTER_UPDATE refreshes console -> scroll line appears
	w:group({ m.player.name, b.player.name })
	m:fire("GROUP_ROSTER_UPDATE")
	ok(hasWord(con, lineScroll), "scroll line appears when resting buyer joins group")

	-- Buyer leaves group -> GROUP_ROSTER_UPDATE hides scroll line
	w:leave(b.player.name)
	m:fire("GROUP_ROSTER_UPDATE")
	ok(not hasWord(con, lineScroll), "scroll line hides when buyer leaves group")

	-- Legacy nil buyerResting hides both status lines and shows Ask button
	local origOffers = m.W.Eats.Offers
	local nilOrder = m.W.Eats.Order(id)
	nilOrder.buyerResting = nil
	m.W.Eats.Offers = function() return { nilOrder } end
	m.W.Eats.RefreshConsole()
	ok(not hasWord(con, lineAt) and not hasWord(con, lineNot), "nil buyerResting hides both Inn lines")
	ok(not hasWord(con, lineScroll), "nil buyerResting hides scroll line")
	ok(H.visible(slot.askInn), "nil buyerResting shows Ask button")
	m.W.Eats.Offers = origOffers
	T.clean(w)
end)

test("eats inn fast: Rule 4 Warlock-driver buyer + accepted Eats order vs non-Eats Mage", function()
	local w = T.newWorld()
	local d = w:addClient("Warlockdrv", { spot = "Orgrimmar", class = "WARLOCK" })
	local mEats = E.mage(w, "Eatsmage", { spot = "Stormwind" })
	local mOther = E.mage(w, "Othermage", { spot = "Stormwind" })
	T.settle(w)

	local DR = d.W.Drive
	DR.SetOpen(true)
	mEats:setBag(5350, 40)
	mEats.W.Eats.SignUp()
	mEats.W.Eats.SetDelivering(true)
	w:advance(3)

	-- Warlock driver places Eats order from mEats (still "waiting": NOT yet exempt)
	local id = d.W.Eats.PlaceOrder(d.W.Key("Eatsmage"), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(id ~= nil, "Warlock driver placed Eats order")

	-- Both Mages also have unpaid summon bookings
	local cWait = DR.Request("Eatsmage", "Orgrimmar", 10000, "whisper")
	local cOther = DR.Request("Othermage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, mEats.player.name, mOther.player.name })
	w:advance(1)

	-- Waiting (not accepted) Eats order does NOT exempt mEats from arrival warning
	eq(DR.OnArrivalWithoutSummon(cWait), true, "waiting Eats order is not yet exempt")
	cWait.arrivedWithoutSummon, cWait.arrivedWarn, cWait.arrivedWarnSent = nil, nil, nil

	-- Now mEats ACCEPTS the Eats order -> exempt from both Scroll abuse & arrival warning
	mEats.W.Eats.AcceptOrder(id)
	w:advance(1)
	local uEats = DR.units[d.W.Key("Eatsmage")] or "party1"
	local uOther = DR.units[d.W.Key("Othermage")] or "party2"
	local warns = {}
	d.W.Listen("DRIVE_SCROLL_WARN", function(who) warns[#warns + 1] = who end)

	eq(DR.OnPartySpellcast("UNIT_SPELLCAST_START", uEats, "Cast-e1", SCROLL_SPELL), false, "accepted Eats Mage START ignored")
	eq(DR.OnPartySpellcast("UNIT_SPELLCAST_SUCCEEDED", uEats, "Cast-e1", SCROLL_SPELL), false, "accepted Eats Mage SUCCEEDED ignored")
	eq(DR.BlockEntry(d.W.Key("Eatsmage")), nil, "accepted Eats Mage never blacklisted")
	eq(DR.scrollAbuse[d.W.Key("Eatsmage")], nil, "no scrollAbuse entry for accepted Eats Mage")
	eq(DR.OnArrivalWithoutSummon(cWait), false, "accepted Eats Mage arrival warning skipped")
	eq(cWait.arrivedWithoutSummon, nil, "no arrivedWithoutSummon on accepted Eats Mage")
	eq(#warns, 0, "no DRIVE_SCROLL_WARN for accepted Eats Mage")

	-- Non-Eats Mage STILL triggers protection normally (check arrival warning before spellcast sets scrollCastSeen)
	eq(DR.OnArrivalWithoutSummon(cOther), true, "non-Eats Mage arrival warning still triggers")
	eq(#warns, 1, "DRIVE_SCROLL_WARN fired for non-Eats Mage")
	eq(DR.OnPartySpellcast("UNIT_SPELLCAST_START", uOther, "Cast-o1", SCROLL_SPELL), true, "non-Eats Mage START still caught")
	ok(DR.BlockEntry(d.W.Key("Othermage")) ~= nil, "non-Eats Mage blacklisted")
	T.clean(w)
end)

test("eats inn fast: Rule 5 zero portal wording and buyer lines registered in BUYER_WORDS", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	for _, s in ipairs(INN_KEYS) do
		ok(not s:lower():find("portal", 1, true), "no portal mention: " .. s)
	end
	local set = {}
	for _, k in ipairs(b.W.Eats.BUYER_WORDS or {}) do set[k] = true end
	ok(set[INN_KEYS[1]], "wait line in BUYER_WORDS")
	ok(set[INN_KEYS[2]], "at-Inn line in BUYER_WORDS")
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local f = assert(io.open(H.root .. "/Wuber/Locales/" .. loc .. ".lua", "r"))
		local text = f:read("*a")
		f:close()
		local cut = text:find("-- No longer in the code", 1, true)
		local active = cut and text:sub(1, cut - 1) or text
		for _, k in ipairs(INN_KEYS) do
			local pat = 'L%["' .. k:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1") .. '"%]%s*=%s*"([^"]+)"'
			local tr = active:match(pat)
			ok(tr ~= nil and tr ~= "", loc .. " translates above retired marker: " .. k)
			if tr then
				local low = tr:lower()
				ok(not low:find("portal", 1, true) and not low:find("portail", 1, true)
					and not low:find("портал", 1, true) and not low:find("포탈", 1, true)
					and not low:find("포털", 1, true) and not low:find("传送门", 1, true)
					and not low:find("傳送門", 1, true), loc .. " zero portal wording: " .. tr)
			end
		end
	end
	T.clean(w)
end)
