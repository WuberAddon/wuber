-- 2.6.2 step 09c: The "First fare!" card on a driver's first paid ride ever.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local S = H.state

local function textRegion(c, text, prefix)
	for _, obj in ipairs(c.widgets) do
		local s = S[obj]
		if s.otype == "FontString" and s.text and H.visible(obj) then
			local t = s.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if t == text or (prefix and t:sub(1, #text) == text) then return obj, t end
		end
	end
end

local function cardTexts(d)
	return table.concat(d:visibleTexts(), " | ")
end

local function shownTexts(d, ...)
	for _, t in ipairs({ ... }) do
		ok(textRegion(d, t), "the text " .. t .. " shows (seen: " .. cardTexts(d) .. ")")
	end
end

local function driver(n, guild)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	d.W.Char().rank = { n = n or 0, seen = {} }
	if guild then w:player(T.ANITA).guild = guild end
	w:advance(1)
	return w, d
end

local function pillOf(d)
	return textRegion(d, "Tell the guild")
end

test("first fare card: first paid ride ever shows the card once with real RankInfo count, sends nothing without click, click posts to guild, reload stays silent", function()
	local w, d = driver(1, "Night Watch")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	shownTexts(d, "First fare!", "50s from Dan", "Learner \194\183 1 of 10 to Cabbie", "Tell the guild")
	eq(d.W.Char().firstFareSeen, true, "firstFareSeen saved")
	eq(#(w.guildPosts or {}), 0, "no guild post without clicking Tell the guild")
	local b = d.env.WuberShareButton
	ok(b and b:IsVisible(), "real WuberShareButton overlay is visible over Tell the guild")
	d:clickOn(b)
	eq(#(w.guildPosts or {}), 1, "one guild post after clicking Tell the guild")
	ok(w.guildPosts[1].text:find("%[Wuber%] Anita"), "guild post names Anita")
	local d2 = w:reload(d) or d
	w:advance(5)
	ok(not textRegion(d2, "First fare!"), "after a reload the card does not show again")
	T.clean(w)
end)

test("first fare card: reads real DR.RankInfo() count when not 1 (e.g. 3 of 10 to Cabbie)", function()
	local w, d = driver(3, "Night Watch")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	shownTexts(d, "First fare!", "50s from Dan", "Learner \194\183 3 of 10 to Cabbie")
	T.clean(w)
end)

local function cardOf(pill)
	local f = pill
	while f and type(f.Close) ~= "function" do
		f = f.GetParent and f:GetParent() or nil
	end
	return f
end

test("first fare card: account-wide paid rides from another character do not block a new character, and a second paid ride on the same character does not show the card", function()
	local w, d = driver(1, "Night Watch")
	d.W.db.drive.stats = { rides = 5, copper = 25000, tips = 0 }
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	shownTexts(d, "First fare!", "50s from Dan", "Learner \194\183 1 of 10 to Cabbie")
	eq(d.W.Char().firstFareSeen, true, "firstFareSeen saved")
	local rankCard = cardOf(pillOf(d):GetParent())
	ok(rankCard ~= nil, "found rankCard")
	rankCard:Close(true)
	w:advance(0.5)
	ok(not textRegion(d, "First fare!"), "card closed before second paid ride")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	ok(not textRegion(d, "First fare!"), "second paid ride on same character does not show the card")
	T.clean(w)
end)

test("first fare card: Tell the guild pill tooltip describes the first fare and RankCard restores the title tooltip", function()
	local w, d = driver(1, "Night Watch")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	local pill = pillOf(d):GetParent()
	local firstTip = pill.wuberTip and pill.wuberTip.text or ""
	ok(not firstTip:find("new title", 1, true), "first fare pill tooltip must not say new title (got: " .. firstTip .. ")")
	ok(firstTip:find("first Wuber fare", 1, true) ~= nil, "first fare pill tooltip describes first Wuber fare (got: " .. firstTip .. ")")
	local rankCard = cardOf(pill)
	ok(rankCard ~= nil, "found rankCard")
	rankCard:Close(true)
	w:advance(0.5)
	d.W.Char().rank = { n = 10, seen = {} }
	d.W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	w:advance(1)
	shownTexts(d, "New title", "Cabbie")
	local rankPill = pillOf(d):GetParent()
	local rankTip = rankPill.wuberTip and rankPill.wuberTip.text or ""
	ok(rankTip:find("your new title and your verified summons", 1, true) ~= nil, "rank card restores title tooltip (got: " .. rankTip .. ")")
	T.clean(w)
end)

test("first fare card: driver who already has a title never sees the card", function()
	local w, d = driver(10, "Night Watch")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	ok(not textRegion(d, "First fare!"), "no card when driver already has Cabbie title")
	T.clean(w)
end)

test("first fare card: non-mine, zero copper, or hand-marked DRIVE_PAID does not show the card", function()
	local w, d = driver(0, "Night Watch")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, false, "t", 5000)
	w:advance(0.5)
	ok(not textRegion(d, "First fare!"), "no card when mine is false")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 0, 0, nil, true, "t", 5000)
	w:advance(0.5)
	ok(not textRegion(d, "First fare!"), "no card when copper is 0")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "m", 5000)
	w:advance(0.5)
	ok(not textRegion(d, "First fare!"), "no card when marked by hand")
	T.clean(w)
end)

test("first fare card: deferred during combat and shown when combat ends", function()
	local w, d = driver(1, "Night Watch")
	w:enterCombat(d)
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(2)
	ok(not textRegion(d, "First fare!"), "no card during combat")
	w:leaveCombat(d)
	w:advance(2)
	shownTexts(d, "First fare!", "50s from Dan", "Learner \194\183 1 of 10 to Cabbie")
	T.clean(w)
end)

test("first fare card: cinematic closes the card and restores unseen state so it shows again after", function()
	local w, d = driver(1, "Night Watch")
	d.W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	w:advance(1)
	shownTexts(d, "First fare!")
	d.W.Fire("MAYOPEN_CLOSED", "cinematic")
	eq(d.W.Char().firstFareSeen, nil, "firstFareSeen cleared on cinematic")
	w:advance(0.5)
	shownTexts(d, "First fare!")
	T.clean(w)
end)

