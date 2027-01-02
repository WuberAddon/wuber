-- Version 3, the riding screen: what only the drawn page can hold. The portal is the page: it gives its height to words, never the words,
-- and never gets too small to be seen. The one big button never moves. The portal lights the glass and the dark layer steps back there,
-- but never behind a word, and the words beside it still read. BALLER MODE turns the portal gold; with "Reduce motion" on nothing moves.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local words = S.words

local function pageOf(c)
	local screens = c.W.UI.state.screens
	return screens.found and screens.found.frame:IsVisible() and screens.found or screens.finding
end

-- where a frame stands, in the window's own units
local function rectOf(c, f)
	local r, one = H.rect(f), c.W.UI.state.win:GetEffectiveScale()
	return { l = r.l / one, b = r.b / one, w = r.w / one, h = r.h / one }
end

-- every word on the screen that belongs to frame f -> { { text, top, bottom, left, right } }, down from the window's top left corner
local function wordsOf(c, f)
	local win, out = rectOf(c, c.W.UI.state.win), {}
	local top = win.b + win.h
	for _, fs in ipairs(c.widgets) do
		local at = fs:GetObjectType() == "FontString" and (fs:GetText() or "") ~= "" and H.visible(fs) and fs or nil
		while at and at ~= f do at = at:GetParent() end
		if at then
			local r = rectOf(c, fs)
			out[#out + 1] = { text = fs:GetText(), top = top - r.b - r.h, bottom = top - r.b, left = r.l - win.l, right = r.l + r.w - win.l }
		end
	end
	return out
end

-- Light: how much of the portal's light may lie behind a word. tests/v3_foundation/glass_table_test.lua measures 4.5 to 1 for every word
-- at 100 units from the middle of a full light, which gets weaker in a straight line and ends at 220.
local MOST = 1 - 100 / 220
local function checkLight(c, s, at, what)
	local n = 0
	for _, word in ipairs(wordsOf(c, s.frame)) do
		n = n + 1
		if at.from then
			ok(word.bottom <= at.from + 0.5 or word.top >= at.to - 0.5, ("%s: \"%s\" (%d to %d) lies where the dark layer is gone (%d to %d)")
				:format(what, word.text, word.top, word.bottom, at.from, at.to))
		end
		local dy = math.max(0, word.top - at.y, at.y - word.bottom)
		local dx = math.max(0, word.left - at.x, at.x - word.right)
		local light = at.k * math.max(0, 1 - (dx * dx + dy * dy) ^ 0.5 / 220)
		ok(light <= MOST + 0.005, ("%s: \"%s\" has %.2f of the portal's light behind it, it reads on %.2f"):format(what, word.text, light, MOST))
	end
	ok(n >= 3, what .. ": control: its words were looked at (" .. n .. ")")
end

local function watchLight(c)
	local at, UI = {}, c.W.UI
	local real = UI.Halo
	UI.Halo = function(x, y, k, from, to)
		at.x, at.y, at.k, at.from, at.to, at.n = x, y, k, from, to, (at.n or 0) + 1
		return real(x, y, k, from, to)
	end
	return at
end

for _, id in ipairs({ "asked", "finding_long", "third", "casting", "portal", "riding_long", "arrived", "custom_open", "pay_max" }) do
	test("v3 riding light: the glass is lit round the portal and every word beside it reads: " .. id, function()
		local w, c = S.scene(id)
		local s, at = pageOf(c), watchLight(c)
		c.W.UI.Refresh(true)
		w:advance(0.2)
		local win, spot = rectOf(c, c.W.UI.state.win), rectOf(c, s.spot)
		ok(at.n, id .. ": the page says where its portal stands")
		local age = s.portal.age
		w:advance(0.5)
		ok(s.portal.age > age, id .. ": the portal moves")
		ok(math.abs(at.x - (spot.l + spot.w / 2 - win.l)) < 1, "in the middle of it, across")
		ok(math.abs(at.y - (win.b + win.h - spot.b - spot.h / 2)) < 1, "and down")
		ok(at.to - at.from >= 60, "and the dark layer steps back there")
		checkLight(c, s, at, id)
		-- scrolled: the light goes with the portal, but not behind the words of the header, which stay
		local scroll = s.column.scroll
		if scroll.max > 0 then
			for _, share in ipairs({ 0.25, 0.5, 0.75, 1 }) do
				scroll:ScrollTo(scroll.max * share, true)
				w:advance(0.1)
				if at.x then checkLight(c, s, at, id .. ", scrolled " .. share) end
			end
		end
		eq(#w.errors, 0, tostring(w.errors[1]))
		-- another page: the glass is as on every page without a portal
		c.W.UI.Show("home")
		w:advance(0.5)
		ok(not s.frame:IsVisible(), "control: the page is gone")
		eq(at.x, nil, "and its light with it")
	end)
end

test("v3 riding page: a scrolled portal takes its light along, and none of it lies behind the header's words", function()
	local w, c = S.scene("pay_max")
	local s, at = pageOf(c), watchLight(c)
	-- a window too low for all of it
	s.column.scroll:SetContentHeight(s.column.scroll:GetHeight() + 300)
	for y = 0, 300, 20 do
		s.column.scroll:ScrollTo(y, true)
		s.light()
		if at.x then checkLight(c, s, at, "scrolled by " .. y) end
	end
	eq(at.x, nil, "all of it scrolled away: no light")
	local age = s.portal.age
	w:advance(0.5)
	eq(s.portal.age, age, "nobody sees it: it does not work")
	s.column.scroll:ScrollTo(0, true)
	w:advance(0.5)
	ok(at.x and s.portal.age > age, "back in view it moves again")
	T.H.release()
end)

test("v3 riding page: words take the portal's room, the portal never gets too small, and the big button never moves", function()
	-- (3.0.0: after the landing BALLER MODE stands under it, so it stands one row higher there, and stays)
	local first, least, most = {}, nil, nil
	for _, id in ipairs({ "accepted", "casting", "portal", "riding_long", "arrived", "part_paid", "custom_open", "pay_max" }) do
		local _, c = S.scene(id)
		local s = pageOf(c)
		local win, b, high = rectOf(c, c.W.UI.state.win), rectOf(c, s.action), s.spot:GetHeight()
		local low = b.b - win.b
		local part = s.data.pay and "pay" or "riding"
		first[part] = first[part] or low
		ok(math.abs(low - first[part]) < 0.6, ("%s: the big button stands %.1f over the window's lower edge, %.1f before"):format(id, low, first[part]))
		ok(high >= 78 and high <= 220, id .. ": the portal is " .. high .. " high")
		if s.column.full > s.column:GetHeight() + 1 then eq(high, 78, id .. ": the page only scrolls when the portal has given all it can") end
		least, most = math.min(least or high, high), math.max(most or high, high)
		H.release()
	end
	ok(most > 200, "a page with few words has the big portal (" .. most .. ")")
	ok(least < most - 40, "control: a full page has a smaller one (" .. least .. ")")
end)

test("v3 riding page: BALLER MODE turns the portal gold for a moment, and a golden ride keeps its gold", function()
	for _, id in ipairs({ "arrived", "creator_portal" }) do
		local w, c = S.scene(id)
		local s = pageOf(c)
		local colours, real = {}, s.portal.Set
		s.portal.Set = function(p, o)
			if o and o.colour ~= nil then colours[#colours + 1] = o.colour end
			return real(p, o)
		end
		if id == "arrived" then
			local x, y = S.spot(c, words.baller)
			c:clickAt(x, y)
			w:advance(0.8)
			c:clickAt(x, y) -- (the question)
			w:advance(0.2)
			ok(colours[#colours] == "founder" or colours[1] == "founder", "BALLER MODE: gold")
			w:advance(2)
			eq(colours[#colours], false, "then as before")
		else
			c.W.UI.Refresh(true)
			w:advance(2)
			eq(colours[#colours], "founder", "a golden ride: gold, and it stays")
		end
		H.release()
	end
end)

test("v3 riding page: the arrow beside the GLOW UP stars is as dark as the words in a light theme, also when the theme changes under it", function()
	local w, c = S.scene("pay_max")
	local T = c.W.Theme
	local arrow = pageOf(c).glowSign.arrow
	ok(H.visible(arrow), "control: the arrow shows")
	for _, id in ipairs({ "classic", "daylight", "classic" }) do
		T.SetTheme(id)
		w:advance(1)
		local r, g, b = arrow:GetVertexColor()
		local x, y, z = T.RGB("white")
		ok(math.abs(r - x) + math.abs(g - y) + math.abs(b - z) < 0.01, ("%s: the arrow is %.2f %.2f %.2f, the words are %.2f %.2f %.2f"):format(id, r, g, b, x, y, z))
	end
end)

test("v3 riding page: with \"Reduce motion\" on, no part of the page moves", function()
	local w, c = S.scene("casting")
	local W = c.W
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	w:advance(1.5)
	local s = pageOf(c)
	local function still()
		local out = {}
		for _, part in ipairs({ s.spot, s.portal, s.title, s.sub, s.card, s.action }) do
			local r = H.rect(part)
			out[#out + 1] = ("%.2f %.2f %.2f %.2f %.3f"):format(r.l, r.b, r.w, r.h, part:GetAlpha())
		end
		return table.concat(out, " | ")
	end
	local at = still()
	for _ = 1, 20 do
		w:advance(0.1)
		eq(still(), at, "nothing moves")
	end
	ok(not s.portal:IsVisible() or W.Theme.MayMove(s.portal) == "off", "and the portal knows it")
	S.goOn(w, c, "arrived")
	w:advance(1.5)
	local y = s.portal:GetAlpha()
	w:advance(0.7)
	eq(s.portal:GetAlpha(), y, "after the landing neither")
end)

-- The parts of the page, whatever shows: none lies over another, none is cut, all of them are inside. A page that is too tall scrolls.
local COLUMN = { "spot", "title", "sub", "steps", "alert", "card", "payLine", "flight", "queue", "taps", "pass", "tips", "pick", "ballerRow", "tierRow" }
local FOOT = { "cancel", "endRide", "action" }
local function checkParts(c, s, what)
	local win, n = rectOf(c, c.W.UI.state.win), 0
	for _, names in ipairs({ COLUMN, FOOT }) do
		local before, over
		for _, name in ipairs(names) do
			local f = s[name]
			-- (a line with no words has no place)
			if f and H.visible(f) and f:GetHeight() > 1.5 and not (f:GetObjectType() == "FontString" and (f:GetText() or "") == "") then
				local r = rectOf(c, f)
				n = n + 1
				ok(r.l >= win.l - 0.5 and r.l + r.w <= win.l + win.w + 0.5, what .. ": " .. name .. " is inside the window")
				if before then ok(r.b + r.h <= before + 0.5, ("%s: %s lies over %s by %.1f"):format(what, name, over, r.b + r.h - before)) end
				before, over = r.b, name
			end
		end
	end
	ok(n >= 6, what .. ": control: its parts were looked at (" .. n .. ")")
	for _, fs in ipairs(c.widgets) do
		if fs:GetObjectType() == "FontString" and H.visible(fs) then
			local at = fs:GetParent()
			while at and at ~= s.frame do at = at:GetParent() end
			local cut = at and H.truncation(fs, true)
			ok(not cut, ("%s: \"%s\" is cut"):format(what, tostring(fs:GetText())))
		end
	end
end

test("v3 riding page: a warning, a place in the line and the passphrase together: nothing lies over anything, nothing is cut, and what stood under the warning moves up when it goes", function()
	for _, wide in ipairs({ false, true }) do
		local w, c = S.scene("passphrase")
		if wide then
			c.W.UI.Fold.Toggle()
			w:advance(2)
		end
		local s, r, what = pageOf(c), c.W.ride, wide and "wide" or "narrow"
		local function show(danger)
			r.ritual.danger = danger
			c.W.Fire("RIDE")
			w:advance(1.5)
		end
		show(2)
		for _, part in ipairs({ "alert", "queue", "pass", "card" }) do ok(H.visible(s[part]), what .. ": control: " .. part .. " shows") end
		checkParts(c, s, what .. ", all of it")
		local high, full = s.spot:GetHeight(), s.column.full
		show(nil)
		ok(not H.visible(s.alert), what .. ": control: the warning is gone")
		checkParts(c, s, what .. ", without the warning")
		ok(s.spot:GetHeight() > high + 10 or s.column.full < full - 10, what .. ": its room is given back")
		H.release()
	end
end)

local function clockRuns()
	local w, c = S.scene("passphrase") -- (its words stand under the line)
	w:advance(2)
	local s, laid, drawn = pageOf(c), 0, 0
	local lay, update = s.Lay, s.update
	s.Lay = function(...) laid = laid + 1 return lay(...) end
	s.update = function(...) drawn = drawn + 1 return update(...) end
	local seen, n = nil, 0
	for _ = 1, 100 do
		w:advance(0.1)
		local clock = s.queueClock:GetText()
		if clock ~= seen then seen, n = clock, n + 1 end
		ok(not H.truncation(s.queueClock, true) and not H.truncation(s.queueText, true), "the line is not cut at " .. tostring(clock))
	end
	ok(n >= 9, "control: the clock runs (" .. n .. " times in 10 s)")
	ok(laid <= drawn, ("laid out %d times, redrawn %d times"):format(laid, drawn))
	-- words that need a second line, between two redraws
	s.update = function() end
	local high = s.queue:GetHeight()
	ok(H.visible(s.pass), "control: the passphrase stands under the line")
	rawset(c.W.L, "You're %s in line", "You're %s in line, says the driver who has looked at the clock on the wall")
	c.W.ride.etaAt = c.env.GetTime() + 30
	w:advance(1)
	ok(s.queue:GetHeight() > high + 5, ("control: the line is taller (%.1f, before %.1f): %s"):format(s.queue:GetHeight(), high, s.queueText:GetText()))
	checkParts(c, s, "a taller line")
	-- and the line that goes
	c.W.ride.position, c.W.ride.ritual = nil, nil
	w:advance(1)
	ok(not H.visible(s.queue), "control: the line is gone")
	local gap = H.rect(s.hair).b - H.rect(s.pass).b - H.rect(s.pass).h
	ok(gap > 0 and gap < 30, ("the passphrase stands where the line was, %.0f under the hair line"):format(gap))
end
test("v3 riding page: with a place in the line the clock runs and the page is laid out only when it is redrawn or a line is taller", function()
	local before = H.textMetrics
	H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua") -- (words wrap as in the game)
	local fine, why = pcall(clockRuns)
	H.textMetrics = before
	H.release()
	if not fine then error(why, 0) end
end)

-- Share stands in the header row, and is as wide as its longest words: "Share after combat"
for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "long words" }) do
	local long = loc == "long words" and "Share it with the group when the fight is over" -- (wider than any of the ten, as a wide letter shape makes them)
	if long then loc = "enUS" end
	local function shareStands()
		local w = T.newWorld()
		local c = w:addClient("Pat Rider", { spot = "Orgrimmar", class = "WARRIOR", money = 10000000, screenW = 1365, screenH = 768,
			locale = loc ~= "enUS" and loc or nil, languageOn = loc ~= "enUS" or nil })
		w:advance(12)
		c.W.db.coach, c.W.db.sizeAsked, c.W.Char().wizard = true, true, true
		if long then rawset(c.W.L, "Share after combat", long) end
		c.W.UI.Toggle(true)
		w:advance(2)
		S.put(w, c, "pay_max")
		local s = pageOf(c)
		ok(S.visible(s.share) and S.visible(s.back), "control: both are there")
		local a, b = H.rect(s.share), H.rect(s.back)
		ok(a.l >= b.l + b.w + 4, ("Share begins at %.0f, the arrow ends at %.0f"):format(a.l, b.l + b.w))
		for _, words in ipairs(long and {} or { "Share", "Share after combat" }) do
			s.share.label:SetText(c.W.L[words])
			ok(s.share.label:GetText():find("...", 1, true) == nil, "whole: " .. s.share.label:GetText())
			ok(not s.share.label.wuberFail, "it fits: " .. s.share.label:GetText())
		end
		T.clean(w)
	end
	test("v3 riding page: Share never reaches the back arrow and its words are whole: " .. (long and "long words" or loc), function()
		local before = H.textMetrics
		H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua") -- (words as wide as in the game)
		local fine, why = pcall(shareStands)
		H.textMetrics = before
		H.release()
		if not fine then error(why, 0) end
	end)
end

for _, id in ipairs({ "riding_long", "arrived", "pay_max", "custom_open", "stranger", "guild_baller" }) do
	test("v3 riding page: nothing lies over anything, nothing is cut, in the narrow and the wide window: " .. id, function()
		for _, wide in ipairs({ false, true }) do
			local w, c = S.scene(id)
			if wide then
				c.W.UI.Fold.Toggle()
				w:advance(2)
			end
			checkParts(c, pageOf(c), id .. (wide and ", wide" or ", narrow"))
			eq(#w.errors, 0, tostring(w.errors[1]))
			H.release()
		end
	end)
end

-- the note of a button is read while the page is still used: the sum to type, who Wuber waits for and the other buttons stay free
test("v3 riding page: landed, no button's note lies over the page, in English, German and Russian", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, c = S.scene("pay_max", { locale = loc ~= "enUS" and loc or nil })
		local s = pageOf(c)
		local win, n = rectOf(c, c.W.UI.state.win), 0
		for _, b in ipairs({ s.tipKeys[1], s.tipKeys[2], s.tipKeys[3], s.tipKeys[4], s.ballerBtn, s.glowSign, s.card, s.endRide }) do
			if H.visible(b) then
				c:hoverOn(b)
				w:advance(1)
				local card = c.env.WuberTip
				ok(card and H.visible(card), loc .. ": its note shows")
				local r = rectOf(c, card)
				ok(r.l >= win.l + win.w or r.l + r.w <= win.l, ("%s: the note of %q stands beside the window, not over it"):format(loc, tostring(card.title:GetText())))
				local own = rectOf(c, b)
				ok(r.b < own.b + own.h and r.b + r.h > own.b, ("%s: and the note of %q is level with its button %d (%.0f to %.0f, %.0f to %.0f)"):format(loc, tostring(card.title:GetText()), n + 1, r.b, r.b + r.h, own.b, own.b + own.h))
				n = n + 1
			end
		end
		ok(n >= 6, loc .. ": the notes that were read: " .. n)
		T.clean(w)
	end
end)

-- a page whose rows come and go to make room must settle on one of them: a key that moves by itself is not under the mouse when it is clicked
test("v3 riding page: landed, nothing on the page moves by itself, in English, German and Russian", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		for _, id in ipairs({ "arrived", "tip20", "flight", "pay_max" }) do
			local w, c = S.scene(id, { locale = loc ~= "enUS" and loc or nil })
			local s = pageOf(c)
			w:advance(2)
			local was
			for sec = 1, 8 do
				if sec == 5 then c:hoverOn(s.tipKeys[1]) end
				c.W.UI.Refresh(true)
				w:advance(1)
				local at = ("keys at %.0f, portal %.0f high, BALLER MODE at %.0f, steps %s"):format(rectOf(c, s.tipKeys[1]).b, rectOf(c, s.portal).h, rectOf(c, s.ballerBtn).b, tostring(s.steps:IsShown()))
				ok(was == nil or was == at, ("%s %s, second %d: %s; before: %s"):format(loc, id, sec, at, tostring(was)))
				was = at
			end
			T.clean(w)
		end
	end
end)
