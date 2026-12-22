-- tests/v3_foundation/kit_calls_test.lua: the kit's small shared calls (UI/Kit.lua): UI.Act (a click runs a named act), UI.Gate
-- (a new name for UI.MayOpen) and UI.HomeView (which half of Ride home shows).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- a rider that long after login (15 s: settled); the What's new card of a first login is put away
local function wait(w, c, seconds)
	w:advance(seconds)
	local news = rawget(c.env, "WuberNewsCard")
	if news and news:IsShown() then news:Hide() end
	w:advance(1)
end
local function player(seconds)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	wait(w, c, seconds or 15)
	return w, c, c.W, c.W.UI
end

local function reported(W, text)
	local e = tostring(W.lastError)
	W.lastError = nil
	ok(e:find(text, 1, true), "the error is seen: " .. e)
end

test("v3 kit act: runs the named act with its argument and hands on its answer", function()
	local w, _, W, UI = player(1)
	local got
	local Mod = { Acts = {
		open = function(arg) got = arg return true end,
		full = function() return false, "price" end,
		quiet = function() end,
	} }
	eq(UI.Act(Mod, "open", "Mia Runner"), true, "an act that worked") eq(got, "Mia Runner", "got its argument")
	local done, why = UI.Act(Mod, "full")
	eq(done, false, "an act that refused") eq(why, "price", "says why")
	eq(UI.Act(Mod, "quiet"), nil, "an act without an answer has not refused")
	T.clean(w)
end)

test("v3 kit act: an act that breaks and a name nobody made are reported, and the click goes on", function()
	local w, _, W, UI = player(1)
	local done, why = UI.Act({ Acts = { bad = function() error("broken act") end } }, "bad")
	eq(done, false, "a broken act did nothing") eq(why, "error", "and says so")
	reported(W, "broken act")
	for _, mod in ipairs({ { Acts = {} }, {}, false }) do
		done, why = UI.Act(mod or nil, "nope")
		eq(done, false, "no such act") eq(why, "unknown", "and says so")
		reported(W, "nope")
	end
	T.clean(w)
end)

test("v3 kit gate: a new name waits for what stands before it, holds back what stands behind it, and today's order is as it was", function()
	local w, c, W, UI = player()
	local up = false
	ok(UI.Gate("newcard", { rank = 6.5, up = function() return up end }), "the name is taken")
	ok(UI.MayOpen("newcard"), "nothing else is up")
	ok(UI.MayOpen("news"), "control: news may open")
	up = true
	ok(UI.MayOpen("newcard"), "a thing never waits for itself")
	local may, why, who = UI.MayOpen("news")
	eq(may, false, "news (7) waits for it") eq(why, "other", "for another card") eq(who, "newcard", "this one")
	ok(UI.MayOpen("milestone"), "a milestone (6) does not")
	ok(UI.MayOpen("bird"), "nor the flight card (1)")
	up = false
	ok(UI.MayOpen("news"), "gone again")
	-- something that stands before it
	local tip = c.env.CreateFrame("Frame", "WuberTipCard", c.env.UIParent)
	tip:Show()
	may, why, who = UI.MayOpen("newcard")
	eq(may, false, "it waits for a tip (4)") eq(who, "tip", "by name")
	tip:Hide()
	T.clean(w)
end)

test("v3 kit gate: without a rank it is last in line; the rules it skips, the quiet rules and 'Only when I open it' are its own", function()
	local w, c, W, UI = player(0.5)
	local function never() return false end
	ok(UI.Gate("lastcard", { up = never }))
	ok(UI.Gate("early", { up = never, skip = { login = true } }))
	ok(UI.Gate("offercard", { up = never, offer = true, skip = { login = true } }))
	ok(UI.Gate("calmcard", { up = never, calm = true, skip = { login = true } }))
	eq(select(2, UI.MayOpen("lastcard")), "login", "just logged in")
	ok(UI.MayOpen("early"), "one that skips this rule")
	wait(w, c, 15)
	local size = c.env.CreateFrame("Frame", "WuberSizeCard", c.env.UIParent)
	size:Show()
	eq(select(3, UI.MayOpen("lastcard")), "size", "last in line: it waits for the last of today's names")
	size:Hide()
	W.db.onlyWhenOpened = true
	eq(select(2, UI.MayOpen("offercard")), "quiet", "an offer stays away")
	ok(UI.MayOpen("early"), "what is no offer does not")
	W.db.onlyWhenOpened = nil
	local real = W.QuietWhy
	W.QuietWhy = function() return "instance" end
	eq(select(2, UI.MayOpen("calmcard")), "instance", "a calm one stays out of a dungeon")
	ok(UI.MayOpen("early"), "another does not ask")
	W.QuietWhy = real
	T.clean(w)
end)

test("v3 kit gate: today's names keep their rank and rules; only how to ask for one can be told anew", function()
	local w, c, W, UI = player()
	local shown = true
	ok(UI.Gate("milestone", { up = function() return shown end }), "the milestone card says itself whether it is up")
	eq(select(3, UI.MayOpen("news")), "milestone", "news waits for it, as before")
	ok(UI.MayOpen("tip"), "a tip does not, as before")
	shown = false
	ok(UI.MayOpen("news"), "and not when it is gone")
	eq(UI.Gate("milestone", { rank = 1, up = function() return true end }), false, "its rank stays")
	reported(W, "milestone")
	ok(UI.MayOpen("news"), "nothing changed by the refused one")
	eq(UI.Gate("toast", { up = function() return true end }), false, "what nothing waits for stays so")
	reported(W, "toast")
	T.clean(w)
end)

test("v3 kit gate: a wrong declaration and a broken question are reported and block nothing", function()
	local w, _, W, UI = player()
	eq(UI.Gate("half", {}), false, "no way to ask whether it is up") reported(W, "half")
	eq(UI.Gate("odd", { up = function() end, skip = { nonsense = true } }), false, "a rule nobody knows") reported(W, "nonsense")
	eq(UI.Gate("odd", { up = function() end, rank = "first" }), false, "a rank that is no number") reported(W, "rank")
	ok(UI.Gate("broken", { rank = 1, up = function() error("cannot say") end }))
	ok(UI.MayOpen("news"), "a broken question counts as not up")
	reported(W, "cannot say")
	T.clean(w)
end)

test("v3 kit home view: Where to? or the list, opened and left by a call; the old field stays true to it", function()
	local w, c, W, UI = player()
	W.SetAdvanced(false)
	UI.Show("home")
	if UI.state.splashing then UI.EndSplash() end
	UI.RefreshNow()
	local home = UI.state.screens.home
	eq(UI.HomeView(), "where", "a new window starts on Where to?")
	ok(H.visible(home.where), "control: it does")
	eq(UI.HomeView("list"), "list", "the list")
	eq(UI.state.homeList, true, "the old field says so")
	w:advance(1)
	ok(not H.visible(home.where) and H.visible(home.search), "it is drawn without another word")
	UI.SetSearch("Ratchet")
	w:advance(1)
	eq(UI.HomeView("where"), "where", "back")
	eq(UI.state.homeList, false, "the old field says so") eq(UI.state.filter, nil, "the search is cleared")
	w:advance(1)
	ok(H.visible(home.where), "drawn")
	T.clean(w)
end)

test("v3 kit home view: the answer is what shows: the list in Advanced, in a search, with booking off and in a raid that summons", function()
	local w, c, W, UI = player()
	W.SetAdvanced(false)
	UI.Show("home")
	if UI.state.splashing then UI.EndSplash() end
	local home = UI.state.screens.home
	local function same(want, why)
		eq(UI.HomeView(), want, why)
		UI.RefreshNow()
		eq(H.visible(home.where), want == "where", why .. ": the page agrees")
	end
	UI.RefreshNow()
	same("where", "Where to?")
	W.SetAdvanced(true) same("list", "Advanced") W.SetAdvanced(false)
	UI.SetSearch("Ratchet") same("list", "a search") UI.SetSearch("")
	W.Booking.ON = false same("list", "booking off") W.Booking.ON = true
	local real = W.Drive.RaidHere
	W.Drive.RaidHere = function() return { runner = "Mia Runner" } end
	same("list", "a raid with a summoner")
	eq(UI.HomeView("where"), "list", "asking for Where to? there still answers what shows")
	W.Drive.RaidHere = real
	same("where", "and back")
	UI.HomeView("nowhere")
	reported(W, "nowhere")
	T.clean(w)
end)

test("v3 kit home view: going back to Where to? leaves the page exactly as a click on Back does", function()
	local w, c, W, UI = player()
	W.SetAdvanced(false)
	W.db.tipsOn = false -- (a tip card would lie over Back)
	UI.Show("home")
	if UI.state.splashing then UI.EndSplash() end
	UI.RefreshNow()
	local ui = UI.state
	local home = ui.screens.home
	local edit = home.search.edit
	-- the list as a player leaves it: the cursor in the box (with or without words), the menu of the empty list open, scrolled
	local function leave(words, how)
		UI.HomeView("list")
		w:advance(1)
		if words then UI.SetSearch(words) w:advance(1) end
		edit:SetFocus()
		home.empty.moreOpen, ui.scrollTarget = true, 40
		ok(edit:HasFocus(), "control: the cursor is in the box")
		how()
		local got = { edit:HasFocus(), home.empty.moreOpen, ui.scrollTarget, edit:GetText(), ui.filter, ui.homeList }
		w:advance(1)
		ok(H.visible(home.where), "Where to? shows")
		return got
	end
	for _, words in ipairs({ false, "Ratchet" }) do
		local back = leave(words, function() c:clickOn(home.back) end)
		local call = leave(words, function() UI.HomeView("where") end)
		for i, what in ipairs({ "the cursor", "the menu", "the scroll place", "the words", "the search", "the choice" }) do
			eq(call[i], back[i], (words or "no search") .. ": " .. what)
		end
		eq(back[1], false, "control: Back takes the cursor out")
	end
	T.clean(w)
end)

test("v3 kit list: filled again by id every thing keeps its table wherever it stands, what is gone goes, and nothing new is made", function()
	local w, c, W, UI = player()
	local list = {}
	local function fill(ids)
		for i, id in ipairs(ids) do UI.ItemAt(list, i, id).n = i end
		eq(UI.CutAfter(list, #ids), list, "the same list") eq(#list, #ids)
		for i, id in ipairs(ids) do eq(list[i].id, id, "place " .. i) eq(list[i].n, i) end
	end
	fill({ "a", "b", "c", "d" })
	local a, b, d = list[1], list[2], list[4]
	fill({ "d", "a", "e", "b" })
	eq(list[1], d) eq(list[2], a) eq(list[4], b)
	local e = list[3]
	fill({ "e" }) eq(list[1], e)
	fill({ "b", "e" }) eq(list[2], e, "one that stays keeps its table") ok(list[1] ~= b, "one that was gone is new")
	fill({}) eq(#list, 0)
	T.clean(w)
end)
