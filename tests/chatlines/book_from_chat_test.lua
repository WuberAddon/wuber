-- 2.6.3 step 07: Book from chat — violet [Book] link on [Wuber] adverts from confirmed open drivers,
-- click opens that driver's confirm page (or "Driver gone" if closed), refused with a toast in combat.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function runFilters(c, event, text, sender, ...)
	local list = c.chatFilters[event] or {}
	local cur = text
	local extra = { n = select("#", ...), ... }
	for _, fn in ipairs(list) do
		local res = { fn(c.env.ChatFrame1, event, cur, sender, unpack(extra, 1, extra.n)) }
		if res[1] then return true, cur end
		if res[2] ~= nil then cur = res[2] end
	end
	return false, cur
end

local function hasText(r, needle)
	for _, t in ipairs(r:visibleTexts()) do
		if t:find(needle, 1, true) then return t end
	end
	return nil
end

test("book from chat: confirmed open driver [Wuber] advert gets violet [Book] link in channel, say, and yell", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(3)

	local key = r.W.Key(T.ANITA)
	ok(r.W.drivers[key] ~= nil and r.W.drivers[key].state == "open", "driver is confirmed open")

	local line = "[Wuber] Selling summons to Undercity, 50s."
	local expectedLink = "|cffa974f5|Haddon:wuber:book:" .. key .. "|h[" .. r.W.L["Book"] .. "]|h|r"

	-- CHAT_MSG_CHANNEL (Trade)
	local hidden, out = runFilters(r, "CHAT_MSG_CHANNEL", line, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade", 99, "guid-1")
	eq(hidden, false, "channel advert is not hidden")
	eq(out, line .. " " .. expectedLink, "channel advert gets violet [Book] link")

	-- Case-insensitive [wuber] tag in CHAT_MSG_SAY
	local sayLine = "[wuber] Selling summons to Undercity, 50s."
	local hiddenSay, outSay = runFilters(r, "CHAT_MSG_SAY", sayLine, T.ANITA)
	eq(hiddenSay, false, "say advert is not hidden")
	eq(outSay, sayLine .. " " .. expectedLink, "say advert gets violet [Book] link")

	-- CHAT_MSG_YELL
	local hiddenYell, outYell = runFilters(r, "CHAT_MSG_YELL", line, T.ANITA)
	eq(hiddenYell, false, "yell advert is not hidden")
	eq(outYell, line .. " " .. expectedLink, "yell advert gets violet [Book] link")

	-- Does not double-append if run again on already-linked text
	local _, outTwice = runFilters(r, "CHAT_MSG_CHANNEL", out, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outTwice, out, "already-linked advert is not linked twice")

	-- Preserves trailing arguments through filter return
	local filterFn = r.W.BookChatFilter
	ok(type(filterFn) == "function", "W.BookChatFilter is exposed")
	local fHide, fText, fSender, fLang, fChan, fTgt, fFlags, fZone, fIdx, fBase, fLineId, fGuid =
		filterFn(r.env.ChatFrame1, "CHAT_MSG_CHANNEL", line, T.ANITA, "Orcish", "2. Trade - City", "", "", 0, 2, "Trade", 42, "Player-1")
	eq(fHide, false, "direct filter returns false")
	eq(fText, line .. " " .. expectedLink, "direct filter appends link")
	eq(fSender, T.ANITA, "direct filter preserves sender")
	eq(fLang, "Orcish", "direct filter preserves language")
	eq(fChan, "2. Trade - City", "direct filter preserves channel string")
	eq(fIdx, 2, "direct filter preserves channel index")
	eq(fBase, "Trade", "direct filter preserves channel base")
	eq(fLineId, 42, "direct filter preserves lineID")
	eq(fGuid, "Player-1", "direct filter preserves guid")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("book from chat: unconfirmed, heard seller, Wuber Eats, paused, hidden, self, our channel, and other events get no link", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(3)

	local key = r.W.Key(T.ANITA)
	local line = "[Wuber] Selling summons to Undercity, 50s."

	-- Unconfirmed name (heard advert, no beacon)
	local unconfLine = "[Wuber] Selling summons to Orgrimmar, 50s."
	r.W.HeardChatLine(unconfLine, "Stranger", "2. Trade - City", "Trade")
	local _, outUnconf = runFilters(r, "CHAT_MSG_CHANNEL", unconfLine, "Stranger", "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outUnconf, unconfLine, "unconfirmed sender gets no link")

	-- Heard seller (no [Wuber] tag)
	local sellerLine = "WTS summons to Undercity 50s"
	local _, outSeller = runFilters(r, "CHAT_MSG_CHANNEL", sellerLine, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outSeller, sellerLine, "line without [Wuber] tag gets no link even from open driver")

	-- [Wuber Eats] advert
	local eatsLine = "[Wuber Eats] Conjured water in Orgrimmar!"
	local _, outEats = runFilters(r, "CHAT_MSG_CHANNEL", eatsLine, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outEats, eatsLine, "[Wuber Eats] line gets no link")

	-- Our own advert (sender == self)
	local _, outSelf = runFilters(r, "CHAT_MSG_CHANNEL", line, T.TESTCHAR, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outSelf, line, "own advert gets no link")

	-- Other chat event kind (whisper, guild, party): filter not registered and direct call leaves untouched
	eq(#(r.chatFilters.CHAT_MSG_WHISPER or {}), 0, "no whisper filter added")
	local _, outWhisper = r.W.BookChatFilter(nil, "CHAT_MSG_WHISPER", line, T.ANITA)
	eq(outWhisper, nil, "whisper event: nothing given back, the game keeps its line")
	local _, outGuild = r.W.BookChatFilter(nil, "CHAT_MSG_GUILD", line, T.ANITA)
	eq(outGuild, nil, "guild event: nothing given back, the game keeps its line")

	-- Our own hidden Wuber channel
	local _, outOwnChan = r.W.BookChatFilter(nil, "CHAT_MSG_CHANNEL", line, T.ANITA, "", "4. " .. r.W.CHANNEL, "", "", 0, 4, r.W.CHANNEL)
	eq(outOwnChan, nil, "our own Wuber channel: nothing given back, the game keeps its line")

	-- Paused driver
	r.W.drivers[key].state = "paused"
	local _, outPaused = runFilters(r, "CHAT_MSG_CHANNEL", line, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outPaused, line, "paused driver gets no link")

	-- Hidden/blocked driver (restore open first)
	r.W.drivers[key].state = "open"
	r.W.HideDriver(key, T.ANITA)
	local _, outHidden = runFilters(r, "CHAT_MSG_CHANNEL", line, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(outHidden, line, "hidden driver gets no link")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("book from chat: secret values pass through untouched with no string calls and no errors", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(3)

	local filterFn = r.W.BookChatFilter
	ok(type(filterFn) == "function", "W.BookChatFilter exists")

	-- Secret message text
	local h1, t1, s1 = filterFn(nil, "CHAT_MSG_CHANNEL", H.SECRET, T.ANITA, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(h1, false, "secret text not hidden")
	eq(t1, nil, "secret text: nothing given back, the game keeps its line")
	eq(s1, nil, "... nor the sender")

	-- Secret sender
	local line = "[Wuber] Selling summons to Undercity, 50s."
	local h2, t2, s2 = filterFn(nil, "CHAT_MSG_CHANNEL", line, H.SECRET, "", "2. Trade - City", "", "", 0, 2, "Trade")
	eq(h2, false, "secret sender not hidden")
	eq(t2, nil, "secret sender: nothing given back, the game keeps its line")
	eq(s2, nil, "... nor the sender")

	-- Secret channel name/base with confirmed open driver
	local h3, t3 = filterFn(nil, "CHAT_MSG_CHANNEL", line, T.ANITA, "", H.SECRET, "", "", 0, 2, H.SECRET)
	eq(h3, false, "secret channel not hidden")
	ok(type(t3) == "string" and t3:find("|Haddon:wuber:book:", 1, true) ~= nil, "secret channel name does not error")

	-- Secret link clicked
	r.env.EventRegistry:TriggerEvent("SetItemRef", H.SECRET, H.SECRET, "LeftButton")
	eq(r.W.UI.IsShown(), false, "secret link click does not open Wuber")

	eq(#w.errors, 0, "no Lua errors on secret values")
	T.clean(w)
end)

test("book from chat: clicking [Book] opens confirm page from closed window, handles gone driver, and refuses in combat", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(3)

	local key = r.W.Key(T.ANITA)
	local dest = r.W.drivers[key].dest
	local link = "addon:wuber:book:" .. key
	local full = "|cffa974f5|H" .. link .. "|h[Book]|h|r"

	-- Unrelated links do nothing
	eq(r.W.UI.IsShown(), false, "window starts closed")
	r.env.EventRegistry:TriggerEvent("SetItemRef", "item:6948", "|Hitem:6948|h[Hearthstone]|h", "LeftButton")
	r.env.EventRegistry:TriggerEvent("SetItemRef", "addon:other:book:" .. key, "|Haddon:other:book:" .. key .. "|h[Book]|h", "LeftButton")
	eq(r.W.UI.IsShown(), false, "unrelated links do not open Wuber")

	-- Direct edge cases on W.BookLinkClick
	eq(r.W.BookLinkClick(nil), false, "nil link returns false")
	eq(r.W.BookLinkClick("addon:wuber:book:"), false, "empty key returns false")
	eq(r.W.BookLinkClick("addon:wuber:book:?"), false, "question-mark key returns false")
	eq(r.W.BookLinkClick("item:6948"), false, "non-book link returns false")

	-- Click during combat: refused with toast, window stays closed
	w:enterCombat(r)
	r.env.EventRegistry:TriggerEvent("SetItemRef", link, full, "LeftButton")
	eq(r.W.UI.IsShown(), false, "window stays closed in combat")
	ok(r.W.UI.ToastShowing(), "combat refusal shows toast")
	ok(hasText(r, r.W.L["Leave combat first"]) ~= nil, "toast says Leave combat first")

	-- Leave combat and click: opens confirm page for that driver
	w:leaveCombat(r)
	r.env.EventRegistry:TriggerEvent("SetItemRef", link, full, "LeftButton")
	w:advance(2.5)
	eq(r.W.UI.IsShown(), true, "click opens Wuber from closed window")
	eq(r.W.UI.state.screen, "confirm", "opens confirm screen")
	eq(r.W.UI.state.confirmKey, key, "confirmKey matches driver")
	ok(hasText(r, dest) ~= nil, "confirm page shows driver's destination")

	-- Close window, driver goes offline, click again: opens confirm page showing "Driver gone"
	r.W.UI.Toggle(false)
	w:advance(1)
	eq(r.W.UI.IsShown(), false, "window closed")
	T.goOffline(d)
	w:advance(3)
	eq(r.W.drivers[key], nil, "driver is gone from W.drivers")

	r.env.EventRegistry:TriggerEvent("SetItemRef", link, full, "LeftButton")
	w:advance(0.5)
	eq(r.W.UI.IsShown(), true, "click opens Wuber for gone driver")
	eq(r.W.UI.state.screen, "confirm", "opens confirm screen for gone driver")
	ok(hasText(r, r.W.L["This driver went offline"]) ~= nil, "confirm page shows driver went offline")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
