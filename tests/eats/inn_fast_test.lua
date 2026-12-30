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
	"Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready.",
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
	ok(id2 ~= nil, "case 2 order placed")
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
	m:setBag(213548, 1)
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
	m:setBag(213548, 1)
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
	w:advance(0.6) -- (the second half of a double click presses none of its three choices)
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
	ok(set[INN_KEYS[8]], "flight line in BUYER_WORDS")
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

test("eats inn fast: accept wire scroll field, HasScrollReady fail-closed API checks", function()
	local w, m, b = setupPair()
	local Eats = m.W.Eats
	eq(Eats.SCROLL_ITEM_ID, 213548, "SCROLL_ITEM_ID is 213548")
	eq(Eats.SUBS.a[1], "id", "SUBS.a[1] is id")
	eq(Eats.SUBS.a[2], "scroll", "SUBS.a[2] is scroll")

	-- Encode / decode round-trips and trailing optional trim
	eq(Eats.Encode("a", { id = "AbCdEf" }), "O~1~a~e1~AbCdEf", "empty scroll trimmed")
	eq(Eats.Encode("a", { id = "AbCdEf", scroll = 1 }), "O~1~a~e1~AbCdEf~1", "scroll=1 encoded")
	eq(Eats.Encode("a", { id = "AbCdEf", scroll = 2 }), "O~1~a~e1~AbCdEf~2", "scroll=2 encoded")
	eq(Eats.Encode("a", { id = "AbCdEf", scroll = 0 }), "O~1~a~e1~AbCdEf~0", "scroll=0 encoded")
	local _, _, fNil = b.W.Decode("O~1~a~e1~AbCdEf")
	eq((Eats.Decode(fNil) or {}).scroll, nil, "legacy a without scroll decodes nil")
	local _, _, f1 = b.W.Decode("O~1~a~e1~AbCdEf~1")
	eq((Eats.Decode(f1) or {}).scroll, 1, "scroll=1 decodes 1")
	local _, _, f2 = b.W.Decode("O~1~a~e1~AbCdEf~2")
	eq((Eats.Decode(f2) or {}).scroll, 2, "scroll=2 decodes 2")
	local _, _, f0 = b.W.Decode("O~1~a~e1~AbCdEf~0")
	eq((Eats.Decode(f0) or {}).scroll, 0, "scroll=0 decodes 0")
	for _, bad in ipairs({ "3", "-1", "yes", "true", "01" }) do
		local _, _, fb = b.W.Decode("O~1~a~e1~AbCdEf~" .. bad)
		eq(Eats.Decode(fb), nil, "bad scroll rejected: " .. bad)
		local _, _, fm = b.W.Decode("O~1~m~e1~AbCdEf~r~1454~500~400~1~" .. bad)
		eq(Eats.Decode(fm), nil, "bad m scroll rejected: " .. bad)
	end
	-- m optional scroll field (with and without cap, with and without pos, worst-case length)
	eq(Eats.SUBS.m[#Eats.SUBS.m], "scroll", "SUBS.m ends with scroll")
	local mNoCap = Eats.Encode("m", { id = "AbCdEf", stage = "r", map = 1454, x = 500, y = 400, scroll = 2 })
	eq(mNoCap, "O~1~m~e1~AbCdEf~r~1454~500~400~~2", "m without cap keeps empty cap before scroll=2")
	local _, _, mfNoCap = b.W.Decode(mNoCap or "")
	local mdec = Eats.Decode(mfNoCap)
	eq(mdec and mdec.cap, nil, "m cap stays nil before scroll=2")
	eq(mdec and mdec.scroll, 2, "m scroll=2 decoded")
	local mNoPos = Eats.Encode("m", { id = "AbCdEf", stage = "a", scroll = 2 })
	local _, _, mfNoPos = b.W.Decode(mNoPos or "")
	local mdecNoPos = Eats.Decode(mfNoPos)
	eq(mdecNoPos and mdecNoPos.map, nil, "m without pos keeps map nil")
	eq(mdecNoPos and mdecNoPos.scroll, 2, "m without pos keeps scroll=2")
	local mMax = Eats.Encode("m", { id = "AbCdEf", stage = "h", map = 99999, x = 1000, y = 1000, cap = 1, scroll = 2 })
	ok(type(mMax) == "string" and #mMax < Eats.EATS.MAX_BYTES, "worst-case m with cap=1, scroll=2 < 80: " .. tostring(mMax and #mMax))
	local mTrim = Eats.Encode("m", { id = "AbCdEf", stage = "r", map = 1454, x = 500, y = 400 })
	eq(mTrim, "O~1~m~e1~AbCdEf~r~1454~500~400", "trailing empty cap and scroll trimmed on m")

	-- Save originals for strict API checks (false shadows harness __index proxy)
	local origCI = m.env.C_Item
	local origCC = m.env.C_Container
	local origGC = m.env.GetItemCount
	local origGCd = m.env.GetItemCooldown
	local origTime = m.env.GetTime
	local function restore()
		m.env.C_Item = origCI
		m.env.C_Container = origCC
		m.env.GetItemCount = origGC
		m.env.GetItemCooldown = origGCd
		m.env.GetTime = origTime
	end

	-- No scroll in bags -> false
	m:setBag(213548, 0)
	eq(Eats.HasScrollReady(), false, "0 scrolls -> false")

	-- Count API missing / throwing / secret / non-number -> false
	m.env.C_Item = { GetItemCount = false, GetItemCooldown = false }
	m.env.GetItemCount = false
	eq(Eats.HasScrollReady(), false, "missing GetItemCount -> false")
	m.env.GetItemCount = function() error("boom") end
	eq(Eats.HasScrollReady(), false, "throwing GetItemCount -> false")
	m.env.GetItemCount = function() return H.SECRET end
	eq(Eats.HasScrollReady(), false, "secret GetItemCount -> false")
	m.env.GetItemCount = function() return "1" end
	eq(Eats.HasScrollReady(), false, "non-number GetItemCount -> false")
	restore()

	-- Scroll in bags and off cooldown -> true
	m:setBag(213548, 1)
	eq(Eats.HasScrollReady(), true, "1 scroll off cooldown -> true")

	-- Cooldown fallback priority: C_Container -> C_Item -> global
	local now = m.env.GetTime()
	m.env.C_Container = { GetItemCooldown = function() return now, 300, 1 end }
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return 0, 0, true end }
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	eq(Eats.HasScrollReady(), false, "C_Container cooldown takes priority")

	m.env.C_Container = false
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return now, 300, true end }
	eq(Eats.HasScrollReady(), false, "C_Item cooldown fallback used when C_Container missing")

	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = false }
	m.env.GetItemCooldown = function() return now, 300, 1 end
	eq(Eats.HasScrollReady(), false, "global GetItemCooldown fallback used when C_Item missing")

	-- GCD (<= 1.5s) and expired cooldown allow true
	m.env.GetItemCooldown = function() return now, 1.5, 1 end
	eq(Eats.HasScrollReady(), true, "GCD <= 1.5s -> true")
	m.env.GetItemCooldown = function() return now - 301, 300, 1 end
	eq(Eats.HasScrollReady(), true, "expired cooldown -> true")

	-- Strictly fail-closed unreliable cooldown APIs
	m.env.GetItemCooldown = false
	eq(Eats.HasScrollReady(), false, "missing cooldown API -> false")
	m.env.GetItemCooldown = function() error("cd boom") end
	eq(Eats.HasScrollReady(), false, "throwing cooldown API -> false")
	m.env.GetItemCooldown = function() return nil, 0, 1 end
	eq(Eats.HasScrollReady(), false, "nil start -> false")
	m.env.GetItemCooldown = function() return 0, nil, 1 end
	eq(Eats.HasScrollReady(), false, "nil dur -> false")
	m.env.GetItemCooldown = function() return H.SECRET, 0, 1 end
	eq(Eats.HasScrollReady(), false, "secret start -> false")
	m.env.GetItemCooldown = function() return 0, H.SECRET, 1 end
	eq(Eats.HasScrollReady(), false, "secret dur -> false")
	m.env.GetItemCooldown = function() return "0", 0, 1 end
	eq(Eats.HasScrollReady(), false, "non-number start -> false")
	m.env.GetItemCooldown = function() return 0, "0", 1 end
	eq(Eats.HasScrollReady(), false, "non-number dur -> false")
	m.env.GetItemCooldown = function() return 0, 0, 0 end
	eq(Eats.HasScrollReady(), false, "enable == 0 -> false")
	m.env.GetItemCooldown = function() return 0, 0, false end
	eq(Eats.HasScrollReady(), false, "enable == false -> false")
	m.env.GetItemCooldown = function() return 0, 0, H.SECRET end
	eq(Eats.HasScrollReady(), false, "secret enable -> false")
	m.env.GetItemCooldown = function() return 0, 0, nil end
	eq(Eats.HasScrollReady(), true, "enable == nil with 0,0 -> true")
	m.env.GetItemCooldown = false
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return 0, 0, false end }
	eq(Eats.HasScrollReady(), false, "C_Item.GetItemCooldown enable == false -> false")
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return 0, 0, true end }
	eq(Eats.HasScrollReady(), true, "C_Item.GetItemCooldown enable == true -> true")
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = false }
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	m.env.GetTime = function() return nil end
	eq(Eats.HasScrollReady(), false, "nil GetTime -> false")
	m.env.GetTime = function() return H.SECRET end
	eq(Eats.HasScrollReady(), false, "secret GetTime -> false")
	m.env.GetTime = false
	eq(Eats.HasScrollReady(), false, "missing GetTime -> false")
	m.env.GetTime = function() error("time boom") end
	eq(Eats.HasScrollReady(), false, "throwing GetTime -> false")
	restore()
	T.clean(w)
end)

test("eats inn fast: scroll gating for ready, missing, and cooldown+refresh", function()
	if not T.HAVE_UI then return end
	local w, m, b = setupPair()
	local bL, mL = b.W.L, m.W.L
	local bWait = bL["Faster delivery: wait at an Inn or in a city."]
	local bAt = bL["You're at an Inn: your Mage can reach you fast."]
	local mAt = mL["Buyer is at an Inn."]
	local mNot = mL["Buyer is not at an Inn."]
	local mScroll = mL["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."]
	local mAsk = mL["Ask to meet at an Inn"]

	local card = E.card(b, 320)
	local con = E.console(m, 340)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", m.env.UIParent, "TOPLEFT", 10, -10)

	local function resetOrder(id)
		if id then
			m.W.Eats.MarkDelivered(id, "trade")
			b.W.Eats.MarkDelivered(id, "trade")
			w:advance(1)
		end
		w:leave(b.player.name)
		w:advance(0.5)
	end

	-- Case 1: scroll ready -> wire scroll=1, buyer & Mage both show Inn/scroll promises
	m:setBag(213548, 1)
	b.env.IsResting = function() return false end
	local id1 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id1 ~= nil, "case 1 order placed")
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(id1), true, "case 1 accept")
	w:advance(1)
	local a1 = E.sent(w, MAGE, "a")
	eq(a1[#a1][6], "1", "case 1 sends scroll=1")
	eq((b.W.Eats.Order(id1) or {}).mageScroll, true, "case 1 buyer mageScroll=true")
	eq((m.W.Eats.Order(id1) or {}).mageScroll, true, "case 1 mage mageScroll=true")
	ok(hasWord(card, bWait), "case 1 buyer shows wait hint")
	b.env.IsResting = function() return true end
	b:fire("PLAYER_UPDATE_RESTING")
	ok(hasWord(card, bAt), "case 1 buyer shows at-Inn confirmation")
	local slot1 = con.offer.wuberOffers[1]
	ok(hasWord(con, mNot) and H.visible(slot1.askInn), "case 1 mage shows not-at-Inn + Ask")
	eq(E.text(slot1.askInn.label), mAsk, "case 1 Ask label matches")
	m.W.Eats.SetBuyerResting(id1, true)
	w:group({ m.player.name, b.player.name })
	m:fire("GROUP_ROSTER_UPDATE")
	ok(hasWord(con, mAt) and hasWord(con, mScroll), "case 1 mage shows at-Inn + scroll line")
	resetOrder(id1)

	-- Case 2: no scroll -> wire scroll=0, buyer hides innTip, Mage hides Ask & scroll line (keeps innState)
	m:setBag(213548, 0)
	b.env.IsResting = function() return false end
	local id2 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id2 ~= nil, "case 2 order placed")
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(id2), true, "case 2 accept")
	w:advance(1)
	local a2 = E.sent(w, MAGE, "a")
	eq(a2[#a2][6], "0", "case 2 sends scroll=0")
	eq((b.W.Eats.Order(id2) or {}).mageScroll, false, "case 2 buyer mageScroll=false")
	eq((m.W.Eats.Order(id2) or {}).mageScroll, false, "case 2 mage mageScroll=false")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "case 2 buyer hides innTip when not resting")
	b.env.IsResting = function() return true end
	b:fire("PLAYER_UPDATE_RESTING")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "case 2 buyer hides innTip when resting")
	local slot2 = con.offer.wuberOffers[1]
	ok(hasWord(con, mNot) and not H.visible(slot2.askInn), "case 2 mage keeps innState, hides Ask")
	m.W.Eats.SetBuyerResting(id2, true)
	w:group({ m.player.name, b.player.name })
	m:fire("GROUP_ROSTER_UPDATE")
	ok(hasWord(con, mAt) and not hasWord(con, mScroll), "case 2 mage keeps innState, hides scroll line")
	resetOrder(id2)

	-- Case 3: scroll on cooldown at accept + live BAG_UPDATE_COOLDOWN refresh when cooldown expires
	m:setBag(213548, 1)
	local cdStart = m.env.GetTime()
	m.player.itemCooldowns = { [213548] = { start = cdStart, duration = 60, enable = 1 } }
	b.env.IsResting = function() return false end
	local id3 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id3 ~= nil, "case 3 order placed")
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(id3), true, "case 3 accept on cooldown")
	w:advance(1)
	local a3 = E.sent(w, MAGE, "a")
	eq(a3[#a3][6], "0", "case 3 sends scroll=0 while on cooldown")
	eq((b.W.Eats.Order(id3) or {}).mageScroll, false, "case 3 buyer mageScroll=false")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "case 3 buyer hides innTip while scroll was on cooldown")
	local slot3 = con.offer.wuberOffers[1]
	ok(hasWord(con, mNot) and not H.visible(slot3.askInn), "case 3 mage hides Ask while on cooldown")
	-- Advance past cooldown and fire BAG_UPDATE_COOLDOWN -> Ask appears live
	w:advance(61)
	m:fire("BAG_UPDATE_COOLDOWN")
	ok(H.visible(slot3.askInn), "case 3 BAG_UPDATE_COOLDOWN shows Ask when cooldown expires")
	-- Buyer rests + groups -> scroll line shows live, then re-cooldown hides it live
	m.W.Eats.SetBuyerResting(id3, true)
	w:group({ m.player.name, b.player.name })
	m:fire("GROUP_ROSTER_UPDATE")
	ok(hasWord(con, mScroll), "case 3 scroll line shows after cooldown expired")
	m.player.itemCooldowns[213548] = { start = m.env.GetTime(), duration = 60, enable = 1 }
	m:fire("BAG_UPDATE_COOLDOWN")
	ok(not hasWord(con, mScroll), "case 3 BAG_UPDATE_COOLDOWN hides scroll line when back on cooldown")
	-- Clear cooldown and fire BAG_UPDATE_COOLDOWN -> scroll line returns, remove scroll (BAG_UPDATE_DELAYED) -> hides
	m.player.itemCooldowns[213548] = nil
	m:fire("BAG_UPDATE_COOLDOWN")
	ok(hasWord(con, mScroll), "case 3 scroll line returns when cooldown clears")
	-- Every global cooldown fires BAG_UPDATE_COOLDOWN: with no change to the scroll, the console is not redrawn
	local redraws, realRefresh = 0, m.W.Eats.RefreshConsole
	m.W.Eats.RefreshConsole = function(...) redraws = redraws + 1 return realRefresh(...) end
	for _ = 1, 5 do m:fire("BAG_UPDATE_COOLDOWN") end
	m.W.Eats.RefreshConsole = realRefresh
	eq(redraws, 0, "case 3 BAG_UPDATE_COOLDOWN with the scroll unchanged does not redraw the console")
	m:setBag(213548, 0) -- fires BAG_UPDATE_DELAYED
	ok(not hasWord(con, mScroll), "case 3 BAG_UPDATE_DELAYED hides scroll line when scroll removed")
	-- Buyer card updated to mageScroll=true when cooldown expired during advance(61) and tick sent m with scroll=1
	eq((b.W.Eats.Order(id3) or {}).mageScroll, true, "case 3 buyer mageScroll updated via m after cooldown expired")
	ok(hasWord(card, bWait), "case 3 buyer shows wait hint after Mage scroll came off cooldown")
	resetOrder(id3)
	T.clean(w)
end)

test("eats inn fast: legacy accept without scroll field and unreliable cooldown API fail-closed", function()
	if not T.HAVE_UI then return end
	local w, m, b = setupPair()
	local bL, mL = b.W.L, m.W.L
	local bWait = bL["Faster delivery: wait at an Inn or in a city."]
	local bAt = bL["You're at an Inn: your Mage can reach you fast."]
	local mAt = mL["Buyer is at an Inn."]
	local mNot = mL["Buyer is not at an Inn."]
	local mScroll = mL["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."]

	local card = E.card(b, 320)
	local con = E.console(m, 340)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", m.env.UIParent, "TOPLEFT", 10, -10)

	-- Case 4: old client sends O~1~a~e1~<id> with no scroll field -> treated as false
	m:setBag(213548, 1)
	b.env.IsResting = function() return false end
	local id4 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id4 ~= nil, "case 4 order placed")
	w:advance(1)
	w:inject(MAGE, "O~1~a~e1~" .. id4, "WHISPER", b)
	w:advance(0.5)
	eq((b.W.Eats.Order(id4) or {}).state, "accepted", "case 4 legacy accept accepted")
	eq((b.W.Eats.Order(id4) or {}).mageScroll, false, "case 4 legacy accept mageScroll=false")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "case 4 buyer hides innTip when not resting")
	b.env.IsResting = function() return true end
	b:fire("PLAYER_UPDATE_RESTING")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "case 4 buyer hides innTip when resting")
	m.W.Eats.DeclineOrder(id4)
	b.W.Eats.CancelOrder(id4)
	w:advance(m.W.Eats.EATS.CANCEL_WAIT + 1)
	w:leave(b.player.name)
	w:advance(0.5)

	-- Case 5: unreliable cooldown API at accept & draw time -> fail-closed false on both sides
	local origCC, origCI, origGCd = m.env.C_Container, m.env.C_Item, m.env.GetItemCooldown
	local origCICd = origCI.GetItemCooldown
	m.env.C_Container = false
	origCI.GetItemCooldown = false
	m.env.GetItemCooldown = function() return H.SECRET, 0, 1 end
	b.env.IsResting = function() return true end
	local id5 = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	ok(id5 ~= nil, "case 5 order placed")
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(id5), true, "case 5 accept with secret cooldown")
	w:advance(1)
	local a5 = E.sent(w, MAGE, "a")
	eq(a5[#a5][6], "0", "case 5 sends scroll=0 on secret cooldown")
	eq((b.W.Eats.Order(id5) or {}).mageScroll, false, "case 5 buyer mageScroll=false")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "case 5 buyer hides innTip")
	w:group({ m.player.name, b.player.name })
	m:fire("GROUP_ROSTER_UPDATE")
	ok(hasWord(con, mAt) and not hasWord(con, mScroll), "case 5 mage hides scroll line")
	m.W.Eats.SetBuyerResting(id5, false)
	local slot5 = con.offer.wuberOffers[1]
	ok(hasWord(con, mNot) and not H.visible(slot5.askInn), "case 5 mage hides Ask button")
	origCI.GetItemCooldown = origCICd
	m.env.C_Container, m.env.C_Item, m.env.GetItemCooldown = origCC, origCI, origGCd
	T.clean(w)
end)

test("eats inn fast: flight path scroll helpers, taxi fail-closed checks, and landing window", function()
	local w, m = setupPair()
	local Eats = m.W.Eats
	eq(Eats.TUNE.scrollLandingWindow, 120, "scrollLandingWindow defaults to 120")

	local origTaxi = m.env.UnitOnTaxi
	local origCC, origCI, origGCd, origTime = m.env.C_Container, m.env.C_Item, m.env.GetItemCooldown, m.env.GetTime
	local function restore()
		m.env.UnitOnTaxi = origTaxi
		m.env.C_Container, m.env.C_Item, m.env.GetItemCooldown, m.env.GetTime = origCC, origCI, origGCd, origTime
		m.player.itemCooldowns = {}
	end

	m:setBag(213548, 1)
	local now = m.env.GetTime()

	-- UnitOnTaxi missing or returning nil -> treated as not flying (HasScrollReady true, HasScrollAfterLanding false)
	m.env.UnitOnTaxi = false
	eq(Eats.HasScrollReady(), true, "missing UnitOnTaxi: ready true")
	eq(Eats.HasScrollAfterLanding(), false, "missing UnitOnTaxi: landing false")
	m.env.UnitOnTaxi = function() return nil end
	eq(Eats.HasScrollReady(), true, "nil UnitOnTaxi: ready true")
	eq(Eats.HasScrollAfterLanding(), false, "nil UnitOnTaxi: landing false")

	-- UnitOnTaxi error / secret / non-boolean -> both fail closed false (ScrollState 0, false)
	m.env.UnitOnTaxi = function() error("taxi boom") end
	eq(Eats.HasScrollReady(), false, "erroring UnitOnTaxi: ready false")
	eq(Eats.HasScrollAfterLanding(), false, "erroring UnitOnTaxi: landing false")
	local sw, ss = Eats.ScrollState()
	eq(sw, 0, "erroring UnitOnTaxi: wire 0")
	eq(ss, false, "erroring UnitOnTaxi: state false")

	m.env.UnitOnTaxi = function() return H.SECRET end
	eq(Eats.HasScrollReady(), false, "secret UnitOnTaxi: ready false")
	eq(Eats.HasScrollAfterLanding(), false, "secret UnitOnTaxi: landing false")

	m.env.UnitOnTaxi = function() return "yes" end
	eq(Eats.HasScrollReady(), false, "non-boolean UnitOnTaxi: ready false")
	eq(Eats.HasScrollAfterLanding(), false, "non-boolean UnitOnTaxi: landing false")

	-- (a) Flying with scroll off cooldown -> ready false, afterLanding true, ScrollState 2/"landing"
	m.env.UnitOnTaxi = function(u) return u == "player" end
	eq(Eats.HasScrollReady(), false, "flying + off cooldown: ready false")
	eq(Eats.HasScrollAfterLanding(), true, "flying + off cooldown: landing true")
	sw, ss = Eats.ScrollState()
	eq(sw, 2, "flying + off cooldown: wire 2")
	eq(ss, "landing", "flying + off cooldown: state landing")

	-- (a) Flying with GCD (<= 1.5s), expired cooldown, and exact 120s remaining -> landing true
	m.player.itemCooldowns = { [213548] = { start = now, duration = 1.5, enable = 1 } }
	eq(Eats.HasScrollAfterLanding(), true, "flying + GCD <= 1.5s: landing true")
	m.player.itemCooldowns = { [213548] = { start = now - 200, duration = 150, enable = 1 } }
	eq(Eats.HasScrollAfterLanding(), true, "flying + expired cd: landing true")
	m.player.itemCooldowns = { [213548] = { start = now, duration = 120, enable = 1 } }
	eq(Eats.HasScrollAfterLanding(), true, "flying + exact 120s cd: landing true")

	-- (c) Flying with long cooldown (> 120s) -> both false
	m.player.itemCooldowns = { [213548] = { start = now, duration = 121, enable = 1 } }
	eq(Eats.HasScrollReady(), false, "flying + 121s cd: ready false")
	eq(Eats.HasScrollAfterLanding(), false, "flying + 121s cd: landing false")
	sw, ss = Eats.ScrollState()
	eq(sw, 0, "flying + 121s cd: wire 0")
	eq(ss, false, "flying + 121s cd: state false")

	-- Flying with enable == 0 / false / secret / throwing GetTime -> fail closed false
	m.player.itemCooldowns = nil
	m.env.C_Container = false
	m.env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = false }
	m.env.GetItemCooldown = function() return 0, 0, 0 end
	eq(Eats.HasScrollAfterLanding(), false, "flying + enable 0: landing false")
	m.env.GetItemCooldown = function() return 0, 0, false end
	eq(Eats.HasScrollAfterLanding(), false, "flying + enable false: landing false")
	m.env.GetItemCooldown = function() return 0, 0, H.SECRET end
	eq(Eats.HasScrollAfterLanding(), false, "flying + secret enable: landing false")
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	m.env.GetTime = function() error("time boom") end
	eq(Eats.HasScrollAfterLanding(), false, "flying + erroring GetTime: landing false")
	m.env.GetTime = function() return H.SECRET end
	eq(Eats.HasScrollAfterLanding(), false, "flying + secret GetTime: landing false")
	restore()

	-- (b) Flying without scroll -> both false
	m.env.UnitOnTaxi = function(u) return u == "player" end
	m:setBag(213548, 0)
	eq(Eats.HasScrollReady(), false, "flying + 0 scrolls: ready false")
	eq(Eats.HasScrollAfterLanding(), false, "flying + 0 scrolls: landing false")
	restore()
	T.clean(w)
end)

test("eats inn fast: flight scenarios (a)-(e), landing m push, fallback tick, cap, and old client", function()
	if not T.HAVE_UI then return end
	local w, m, b = setupPair()
	local bL, mL = b.W.L, m.W.L
	local bWait = bL["Faster delivery: wait at an Inn or in a city."]
	local bAt = bL["You're at an Inn: your Mage can reach you fast."]
	local bFlight = bL["Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready."]
	local mScroll = mL["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."]
	local mAsk = mL["Ask to meet at an Inn"]
	ok(not bFlight:find("%d"), "flight line has no countdown or landing time digits")

	local card = E.card(b, 320)
	local con = E.console(m, 340)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", m.env.UIParent, "TOPLEFT", 10, -10)

	local flying = false
	m.env.UnitOnTaxi = function(u) return u == "player" and flying end

	local function resetOrder(id)
		if id then
			m.W.Eats.MarkDelivered(id, "trade")
			b.W.Eats.MarkDelivered(id, "trade")
			w:advance(1)
		end
		w:leave(b.player.name)
		w:advance(0.5)
	end

	-- (a) Flying with scroll off cooldown: accepts with scroll=2, buyer shows flight line, Mage hides scroll line & Ask
	flying = true
	m:setBag(213548, 1)
	b.env.IsResting = function() return false end
	local idA = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(idA), true, "(a) accept while flying")
	w:advance(1)
	local aA = E.sent(w, MAGE, "a")
	eq(aA[#aA][6], "2", "(a) sends a with scroll=2")
	local mA = E.sent(w, MAGE, "m")
	eq(mA[#mA][11], "2", "(a) initial m carries scroll=2")
	eq((m.W.Eats.Order(idA) or {}).mageScroll, "landing", "(a) Mage mageScroll=landing")
	eq((b.W.Eats.Order(idA) or {}).mageScroll, "landing", "(a) buyer mageScroll=landing")
	ok(hasWord(card, bFlight), "(a) buyer shows flight line")
	ok(not hasWord(card, bWait) and not hasWord(card, bAt), "(a) buyer hides ready Inn lines")
	local slotA = con.offer.wuberOffers[1]
	ok(not H.visible(slotA.askInn), "(a) Mage hides Ask while flying")
	m.W.Eats.SetBuyerResting(idA, true)
	w:group({ m.player.name, b.player.name })
	m:fire("GROUP_ROSTER_UPDATE")
	ok(not hasWord(con, mScroll), "(a) Mage hides scroll line while flying")

	-- SetMageScroll fires EATS "order" only on change and ignores bad/ended values
	local orderEv = 0
	b.W.Listen("EATS", function(ev) if ev == "order" then orderEv = orderEv + 1 end end)
	eq(b.W.Eats.SetMageScroll(idA, "landing"), false, "SetMageScroll no-op on same landing")
	eq(b.W.Eats.SetMageScroll(idA, 2), false, "SetMageScroll(2) no-op on same landing")
	eq(b.W.Eats.SetMageScroll(idA, 99), false, "SetMageScroll ignores invalid value")
	eq(orderEv, 0, "no EATS order event on no-op/invalid")

	-- (e) Legacy m without scroll field preserves existing mageScroll ("landing")
	w:inject(MAGE, "O~1~m~e1~" .. idA .. "~r~1454~500~500", "WHISPER", b)
	w:advance(0.5)
	eq((b.W.Eats.Order(idA) or {}).mageScroll, "landing", "(e) legacy m without scroll preserves mageScroll")

	-- (d) Landing within POSITION_EVERY (PLAYER_CONTROL_GAINED) bypasses 15s throttle and pushes m with scroll=1
	local mCountBefore = #E.sent(w, MAGE, "m")
	w:advance(3)
	flying = false
	m:fire("PLAYER_CONTROL_GAINED")
	w:advance(0.5)
	local mAfterLand = E.sent(w, MAGE, "m")
	eq(#mAfterLand, mCountBefore + 1, "(d) PLAYER_CONTROL_GAINED sends m immediately inside POSITION_EVERY")
	eq(mAfterLand[#mAfterLand][11], "1", "(d) landing m carries scroll=1")
	eq((m.W.Eats.Order(idA) or {}).mageScroll, true, "(d) Mage mageScroll updated to true")
	eq((b.W.Eats.Order(idA) or {}).mageScroll, true, "(d) buyer mageScroll updated to true")
	ok(orderEv >= 1, "(d) buyer EATS order fired on scroll change")
	ok(hasWord(card, bWait), "(d) buyer card switched from flight line to wait hint")
	ok(not hasWord(card, bFlight), "(d) flight line hidden after landing")
	ok(hasWord(con, mScroll), "(d) Mage console shows scroll line after landing")

	-- PLAYER_CONTROL_GAINED with scroll unchanged does not redraw console (lastScrollReady guard)
	local redraws, realRefresh = 0, m.W.Eats.RefreshConsole
	m.W.Eats.RefreshConsole = function(...) redraws = redraws + 1 return realRefresh(...) end
	m:fire("PLAYER_CONTROL_GAINED")
	m.W.Eats.RefreshConsole = realRefresh
	eq(redraws, 0, "(d) PLAYER_CONTROL_GAINED with scroll unchanged does not redraw console")

	-- Taking off again (PLAYER_CONTROL_LOST) switches back to landing inside POSITION_EVERY and hides scroll/Ask
	mCountBefore = #E.sent(w, MAGE, "m")
	w:advance(2)
	flying = true
	m:fire("PLAYER_CONTROL_LOST")
	w:advance(0.5)
	local mTakeoff = E.sent(w, MAGE, "m")
	eq(#mTakeoff, mCountBefore + 1, "(d) PLAYER_CONTROL_LOST sends m immediately")
	eq(mTakeoff[#mTakeoff][11], "2", "(d) takeoff m carries scroll=2")
	eq((b.W.Eats.Order(idA) or {}).mageScroll, "landing", "(d) buyer switched back to landing")
	ok(hasWord(card, bFlight), "(d) buyer shows flight line after takeoff")
	ok(not hasWord(con, mScroll), "(d) Mage hides scroll line after takeoff")

	-- Fallback when PLAYER_CONTROL_GAINED is missed: tick() detects flight end and sends m with scroll=1
	mCountBefore = #E.sent(w, MAGE, "m")
	flying = false
	w:advance(1.5)
	local mFallback = E.sent(w, MAGE, "m")
	eq(#mFallback, mCountBefore + 1, "(d) tick fallback sends m when PLAYER_CONTROL_GAINED missed")
	eq(mFallback[#mFallback][11], "1", "(d) tick fallback m carries scroll=1")
	eq((b.W.Eats.Order(idA) or {}).mageScroll, true, "(d) buyer updated to true by tick fallback")
	ok(hasWord(card, bWait), "(d) buyer shows wait hint after tick fallback")

	-- (d) Respects POSITIONS_PER_ORDER cap (40) even when PLAYER_CONTROL_GAINED fires with force=true
	local y = 0.5
	while #E.sent(w, MAGE, "m") < m.W.Eats.EATS.POSITIONS_PER_ORDER do
		y = y + 0.002
		w:move(MAGE, { mapID = 1454, x = 0.5, y = y, zone = "Orgrimmar", sub = "" })
		w:advance(m.W.Eats.EATS.POSITION_EVERY + 1)
	end
	eq(#E.sent(w, MAGE, "m"), m.W.Eats.EATS.POSITIONS_PER_ORDER, "reached POSITIONS_PER_ORDER cap")
	flying = true
	m:fire("PLAYER_CONTROL_LOST")
	w:advance(1)
	eq(#E.sent(w, MAGE, "m"), m.W.Eats.EATS.POSITIONS_PER_ORDER, "(d) force send still respects POSITIONS_PER_ORDER cap")
	resetOrder(idA)
	eq(b.W.Eats.SetMageScroll(idA, 1), false, "SetMageScroll returns false on ended order")

	-- (b) Flying without scroll -> sends scroll=0, buyer hides innTip, Mage hides scroll & Ask
	flying = true
	m:setBag(213548, 0)
	b.env.IsResting = function() return false end
	local idB = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(idB), true, "(b) accept flying without scroll")
	w:advance(1)
	local aB = E.sent(w, MAGE, "a")
	eq(aB[#aB][6], "0", "(b) sends scroll=0")
	eq((b.W.Eats.Order(idB) or {}).mageScroll, false, "(b) buyer mageScroll=false")
	ok(not hasWord(card, bFlight) and not hasWord(card, bWait) and not hasWord(card, bAt), "(b) buyer hides innTip")
	ok(not H.visible(con.offer.wuberOffers[1].askInn), "(b) Mage hides Ask")
	resetOrder(idB)

	-- (c) Flying on long cooldown (> 120s) -> sends scroll=0, buyer hides innTip
	flying = true
	m:setBag(213548, 1)
	m.player.itemCooldowns = { [213548] = { start = m.env.GetTime(), duration = 300, enable = 1 } }
	local idC = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(m.W.Eats.AcceptOrder(idC), true, "(c) accept flying on long cd")
	w:advance(1)
	local aC = E.sent(w, MAGE, "a")
	eq(aC[#aC][6], "0", "(c) sends scroll=0 on long cd")
	eq((b.W.Eats.Order(idC) or {}).mageScroll, false, "(c) buyer mageScroll=false on long cd")
	ok(not hasWord(card, bFlight) and not hasWord(card, bWait) and not hasWord(card, bAt), "(c) buyer hides innTip on long cd")
	resetOrder(idC)

	-- (d) Early m with scroll=2 arriving before a carries scroll to buyer on accept
	m.player.itemCooldowns = {}
	flying = false
	local idEarly = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	w:inject(MAGE, "O~1~m~e1~" .. idEarly .. "~r~1454~500~500~~2", "WHISPER", b)
	w:advance(0.2)
	-- Inject legacy a without scroll; heardA sets false, then start() applies early.scroll=2
	w:inject(MAGE, "O~1~a~e1~" .. idEarly, "WHISPER", b)
	w:advance(0.5)
	eq((b.W.Eats.Order(idEarly) or {}).mageScroll, "landing", "early m scroll=2 applied when order starts")
	ok(hasWord(card, bFlight), "buyer shows flight line from early m scroll=2")
	resetOrder(idEarly)
	T.clean(w)
end)
