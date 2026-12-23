-- Wuber 2.8.0: the small update card (UI.WhatsNew). Once per new version, in place of the old pop-up: the version's title,
-- the time Wuber has saved this player (W.Stats().saved, in a friendly unit), one news line, [Read more] (the whole list,
-- then Got it) and the x. Settings, Riding, "Update card" turns it off. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local SRC = dofile(T.dir .. "/lib/srctext.lua")
local VER = SRC.release()

-- an updated player (guide done, an older newsSeen); secs: lifetime travel time saved (nil: none yet)
local function saved(secs, extra)
	local db = { coach = true, newsSeen = "2.3.4" }
	if secs then
		db.totals = { paidOnly = true, rides = 9, spent = 0, saved = secs, savedValue = 0, places = {}, placeCount = 3, drivers = {} }
	end
	for k, v in pairs(extra or {}) do db[k] = v end
	return { Wuber = db }
end

local function login(w, sv, opts)
	opts = opts or {}
	opts.saved = sv
	local c = T.rider(w, T.TESTCHAR, opts)
	return c, c.W, c.W.Mod("UI.WhatsNew")
end

local function up(Mod)
	local c = Mod.Card()
	return c and H.visible(c) and c or nil
end

test("v280 time card: the small card shows the time saved, one news line, Read more and the x, and no Not now", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, saved(3 * 3600 + 1240))
	w:advance(5)
	local card = up(Mod)
	ok(card, "the card shows a few seconds after login: " .. tostring(Mod.Why()))
	if not card then T.clean(w) return end
	eq(card.saved:GetText(), "Wuber has saved you about 3 hours of travel", "the time saved, in hours")
	ok(H.visible(card.saved), "the time line shows")
	local e = Mod.NOTES[VER]
	eq(card.news:GetText(), e.short or e[1], "one news line: the entry's short line, else its first line")
	ok(H.visible(card.news), "the news line shows")
	ok(not (card.rows[1] and H.visible(card.rows[1])), "not the whole list")
	eq(card.got.label:GetText(), "Read more", "the one button is Read more")
	ok(not (card.notNow and H.visible(card.notNow)), "no Not now: the x is the one way to close")
	ok(H.visible(card.close), "the x")
	ok(card.news:GetBottom() >= card.got:GetTop() - 0.01, "the words end above the button")
	ok(card.saved:GetBottom() >= card.news:GetTop() - 0.01, "the time line stands above the news line")
	eq(card:GetParent(), c.env.UIParent, "a card of its own, not inside the phone")
	eq(W.db.newsSeen, "2.3.4", "showing is not seeing")
	T.clean(w)
end)

test("v280 time card: Read more opens the whole list in the same card, and Got it counts as seen", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, saved(600))
	w:advance(5)
	local card = up(Mod)
	ok(card, "the card shows")
	if not card then T.clean(w) return end
	c:clickOn(card.got)
	w:advance(0.5)
	ok(up(Mod), "still the same card")
	eq(card.expanded, true, "the whole list")
	for i, line in ipairs(Mod.NOTES[VER]) do
		ok(H.visible(card.rows[i]), "line " .. i .. " shows")
		eq(card.rows[i].text:GetText(), line, "line " .. i)
	end
	eq(card.saved:GetText() .. card.news:GetText(), "", "the small card's lines go")
	eq(card.got.label:GetText(), "Got it", "one button, Got it")
	eq(W.db.newsSeen, "2.3.4", "reading is not closing")
	c:clickOn(card.got)
	w:advance(1)
	ok(not up(Mod), "closed")
	eq(W.db.newsSeen, VER, "seen")
	T.clean(w)
end)

test("v280 time card: the x closes the small card and counts as seen", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, saved(600))
	w:advance(5)
	local card = up(Mod)
	ok(card, "the card shows")
	if not card then T.clean(w) return end
	c:clickOn(card.close)
	w:advance(1)
	ok(not up(Mod), "closed")
	eq(W.db.newsSeen, VER, "seen")
	T.clean(w)
end)

test("v280 time card: a player with no time saved yet gets the line for none, not 0 minutes", function()
	local w = T.newWorld()
	local _, _, Mod = login(w, saved(nil))
	w:advance(5)
	local card = up(Mod)
	ok(card, "an updated player with no rides still gets the card")
	if not card then T.clean(w) return end
	eq(card.saved:GetText(), "Your rides will count the time you save.", "the line for none")
	T.clean(w)
end)

test("v280 time card: the friendly unit (minutes, then hours, then days), none under a minute", function()
	local w = T.newWorld()
	local _, _, Mod = login(w, saved(nil))
	local function line(t) return "Wuber has saved you about " .. t .. " of travel" end
	eq(Mod.SavedLine(0), nil, "nothing")
	eq(Mod.SavedLine(59), nil, "under a minute counts as none")
	eq(Mod.SavedLine(60), line("1 minute"), "one minute")
	eq(Mod.SavedLine(42 * 60 + 10), line("42 minutes"), "minutes")
	eq(Mod.SavedLine(59 * 60 + 40), line("1 hour"), "60 minutes reads as an hour")
	eq(Mod.SavedLine(5400), line("2 hours"), "an hour and a half rounds to 2 hours")
	eq(Mod.SavedLine(47 * 3600), line("47 hours"), "hours up to two days")
	eq(Mod.SavedLine(49 * 3600), line("2 days"), "then days")
	eq(Mod.SavedLine(10 * 86400), line("10 days"), "days")
	eq(Mod.SavedLine("x"), nil, "not a number")
	eq(Mod.SavedLine(), nil, "no rides: none (W.Stats().saved)")
	T.clean(w)
end)

test("v280 time card: Update card off means no card, and the version counts as seen", function()
	local w = T.newWorld()
	local _, W, Mod = login(w, saved(3600, { newsCard = false }))
	w:advance(30)
	ok(not up(Mod), "no card")
	eq(W.db.newsSeen, VER, "the version is saved as seen")
	eq(Mod.Pending(), nil, "nothing pending")
	T.clean(w)
end)

test("v280 time card: Settings, Riding has Update card after Weekly recap, on by default, search finds it, a click turns it off", function()
	local w = T.newWorld()
	local r, W = login(w, saved(nil, { newsSeen = "9.9.9" }))
	ok(W.db.newsCard ~= false, "on by default")
	w:advance(8)
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.OpenSettings("riding")
	w:advance(1)
	local st = W.UI.settings
	local sw = st.controls.newsCard
	ok(sw ~= nil, "the switch is in Settings")
	if not sw then T.clean(w) return end
	local row = sw.row or sw:GetParent()
	eq(row.label and row.label:GetText(), "Update card", "the row's words")
	eq(sw.on, true, "the switch shows on")
	local atI, wk
	for i, rec in ipairs(st.index) do
		if rec.label == "Update card" then atI = i end
		if rec.label == "Weekly recap" then wk = i end
	end
	ok(atI and wk and atI == wk + 1, "after Weekly recap: " .. tostring(wk) .. " / " .. tostring(atI))
	local Find = W.Mod("UI.Settings.Find")
	for _, words in ipairs({ "update", "news", "saved" }) do
		local hit = false
		for _, m in ipairs(Find.match(words)) do if m.label == "Update card" then hit = true end end
		ok(hit, "search finds it by " .. words)
	end
	r:scrollIntoView(sw)
	r:clickOn(sw)
	w:advance(0.6)
	eq(W.db.newsCard, false, "the click turned it off (saved)")
	r:clickOn(sw)
	w:advance(0.6)
	eq(W.db.newsCard, true, "a second click turns it on")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("v280 time card: a German client reads the card in German", function()
	local w = T.newWorld()
	local _, _, Mod = login(w, saved(3 * 3600), { locale = "deDE", languageOn = true })
	w:advance(5)
	local card = up(Mod)
	ok(card, "the card shows")
	if not card then T.clean(w) return end
	eq(card.saved:GetText(), "Wuber hat dir etwa 3 Stunden Reisezeit gespart", "the time line in German")
	eq(card.got.label:GetText(), "Mehr lesen", "the button in German")
	T.clean(w)
end)
