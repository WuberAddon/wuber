-- Version 3, the Clickers tab as a player uses it: what stands where, what one click does, and that a double click never does a second thing
-- (not to the next player, who moves under the mouse as a row goes). Every click is a click at a place of the screen. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local K = assert(loadfile(T.dir .. "/v3_clickers/setup.lua"))(T)
local C = K.C
local BEA = { "Bea Jones", "helper", true }
local GAPS = { 0.05, 0.15, 0.3, 0.44 } -- (UI.Still holds a click for 0.45 s)

local function top(f) local r = H.rect(f) return r.b + r.h end
local function mid(f) local r = H.rect(f) return r.l + r.w / 2, r.b + r.h / 2 end
local function double(w, a, f, gap)
	if not H.visible(f) or a:scrollIntoView(f) then w:advance(0.6) end
	local x, y = mid(f)
	a:clickAt(x, y) w:advance(gap)
	pcall(a.clickAt, a, x, y) w:advance(1)
	return x, y
end
local function clicker(o) return C.driver({ class = "MAGE", chr = o }) end
local function warlock(asks)
	local w, a, W, DR = C.driver({ crew = { BEA }, group = { "Bea Jones" } })
	a.crewRule = true w:advance(2)
	if asks then
		W.Mod("UI.Clickers").Acts.need()
		eq(W.Clickers.Asking(), true, "asking")
		w:advance(2)
	end
	return w, a, W, DR
end
local function whispers(w) return #T.msgs(w, "H", T.ANITA, "WHISPER") end

test("v3 clickers page: nothing is built before the tab is opened; saved clicks of 2.9 show, and the board switched off stays off", function()
	local w, a = clicker()
	eq(a.W.UI.ClickersBoard.Board(), nil, "no board at login")
	a.W.db.clicker = { n = 12, via = { ["bea jones"] = 1 }, all = 40 }
	local b = K.open(w, a)
	eq(b.clickCount:GetText(), "You have clicked 40 portals.") ok(b.clickCount:IsVisible())
	eq(a.W.db.clicker.n, 12) eq(a.W.db.clicker.via["bea jones"], 1)
	a.W.db.clickersBoard = false
	a.W.Fire("SETTINGS", "clickersBoard") w:advance(1)
	ok(not b.body:IsVisible(), "Show the Clickers board off: no tab")
	K.done(w)
end)

test("v3 clickers page: with Warlocks asking they come first, then I can click; listed, the switch stands over them", function()
	local w, a = clicker()
	K.hear(a, "ask", "Bea Jones", "Undercity", 1, "c40") w:advance(2) K.hear(a, "ask", "Cal Brown", "Stratholme", 2)
	local b = K.open(w, a)
	ok(top(b.hero) > top(b.intro) and top(b.intro) > top(b.rows[1]) and top(b.rows[1]) > top(b.rows[2]), "portal, words, rows")
	ok(top(b.rows[2]) > top(b.can.title), "then I can click") ok(not b.empty:IsShown() and not b.need:IsShown())
	eq(#b.rows, 2) eq(b.rows[1].title:GetText(), "Cal Brown", "the newest first")
	eq(b.rows[2].below.lines[2]:GetText(), "suggested split: clickers share 60%") ok(b.rows[2].below.lines[2]:IsVisible())
	ok(not b.rows[1].below.lines[2]:IsShown(), "no split said, none shown")
	ok(b.main:IsVisible()) eq(b.can.btn, b.main)
	a:clickOn(b.can.btn) w:advance(1)
	eq(a.W.Clickers.IsAvailable(), true)
	ok(not b.main:IsVisible(), "the big button is gone") ok(b.can.toggle:IsVisible() and b.can.toggle.on)
	ok(top(b.can) > top(b.rows[1]), "the switch over the rows")
	a:clickOn(b.can.toggle) w:advance(1)
	eq(a.W.Clickers.IsAvailable(), false) ok(b.main:IsVisible())
	K.done(w)
end)

test("v3 clickers page: twenty Warlocks at most, the last one can be scrolled to and offered to; the portal sleeps out of sight", function()
	local w, a = clicker()
	for i = 1, 23 do K.hear(a, "ask", "Lock " .. string.char(64 + i) .. "x", "Undercity", 1) end
	local b = K.open(w, a)
	eq(#b.rows, 20)
	local stops, plays, portal = 0, 0, b.hero.portal
	local stop, play = portal.Stop, portal.Play
	portal.Stop = function(...) stops = stops + 1 return stop(...) end
	portal.Play = function(...) plays = plays + 1 return play(...) end
	a:scrollIntoView(b.rows[20].button) w:advance(1)
	ok(stops > 0 and plays == 0, "scrolled away: it sleeps")
	a:clickOn(b.rows[20].button) w:advance(1)
	eq(whispers(w), 1) eq(b.rows[20].button.label:GetText(), "Offered")
	a:scrollIntoView(b.title) b.scroll:ScrollTo(0, true) w:advance(1)
	ok(plays > 0, "and wakes")
	K.done(w)
end)

test("v3 clickers page: a double click on Offer to click whispers once, and never to the next Warlock", function()
	for _, gap in ipairs(GAPS) do
		local w, a = clicker()
		K.hear(a, "ask", "Bea Jones") K.hear(a, "ask", "Cal Brown")
		local b = K.open(w, a)
		-- the first Warlock stops asking between the two clicks
		local real, first = a.W.Clickers.Offer, nil
		a.W.Clickers.Offer = function(k)
			local yes, why = real(k)
			if not first then
				first = k
				a.W.Mod("Net.Clickers").heard("x-Realm", "x", k, { "E", "H" }, "CHANNEL")
			end
			return yes, why
		end
		double(w, a, b.rows[1].button, gap)
		eq(whispers(w), 1, "one whisper at " .. gap)
		eq(#b.rows, 1, "the next one moved up")
		K.done(w)
	end
end)

test("v3 clickers page: a double click on Add to crew asks one, for an offer and for a clicker available", function()
	for _, gap in ipairs(GAPS) do
		local w, a = warlock(true)
		K.hear(a, "offer", "Dan Pike") K.hear(a, "offer", "Finn Oakley")
		local b = K.open(w, a)
		local sent = K.asked(a)
		eq(#b.need.rows, 2)
		double(w, a, b.need.rows[1].btn, gap)
		eq(#sent, 1, "one crew offer at " .. gap) eq(#b.need.rows, 1)
		K.hear(a, "avail", "Hal Birch") w:advance(1)
		double(w, a, b.avail.rows[1].button, gap)
		eq(#sent, 2, "one more") eq(sent[2], "Hal Birch") eq(b.avail.rows[1].button.label:GetText(), "Offered")
		K.done(w)
	end
end)

test("v3 clickers page: a double click on the big button asks, or lists, once and undoes nothing", function()
	for _, gap in ipairs(GAPS) do
		local w, a, W, DR = warlock()
		local b = K.open(w, a)
		eq(b.main.label:GetText(), "I need clickers")
		double(w, a, b.need.ask, gap)
		eq(W.Clickers.Asking(), true, "asking at " .. gap) eq(DR.IsOpen(), true) ok(b.need.toggle:IsVisible() and b.need.toggle.on)
		K.done(w)
		w, a = clicker()
		b = K.open(w, a)
		double(w, a, b.can.btn, gap)
		eq(a.W.Clickers.IsAvailable(), true, "listed at " .. gap)
		K.done(w)
	end
end)

test("v3 clickers page: shift and a click copy the name and offer nothing, on the row, its button and one already offered to", function()
	local w, a = clicker()
	K.hear(a, "ask", "Bea Jones")
	local b = K.open(w, a)
	local named, down, D = {}, false, a.W.Driver
	D.CopyName = function(rec) named[#named + 1] = rec.name return true end
	a.env.IsShiftKeyDown = function() return down end
	down = true
	a:clickOn(b.rows[1].button) w:advance(1)
	eq(#named, 1) eq(named[1], "Bea Jones") eq(whispers(w), 0, "no offer")
	b.rows[1]:GetScript("OnMouseUp")(b.rows[1], "LeftButton")
	eq(#named, 2, "the row itself")
	down = false
	a:clickOn(b.rows[1].button) w:advance(1)
	eq(whispers(w), 1) eq(#named, 2)
	down = true
	a:clickOn(b.rows[1].button) w:advance(1)
	eq(#named, 3, "Offered: still copied") eq(whispers(w), 1)
	K.done(w)
end)

test("v3 clickers page: the dots follow the crew by themselves while the tab shows", function()
	local w, a, W, DR = warlock(true)
	local b = K.open(w, a)
	eq(b.data.portal.dots, 1) eq(b.need.head1:GetText(), "1 clicker to go")
	DR.CrewHere = function() return 1 end
	DR.Changed() w:advance(1)
	eq(b.data.portal.dots, 0) eq(b.need.head1:GetText(), "2 clickers to go")
	a.W.UI.SelectTab("Ride") w:advance(1)
	DR.CrewHere = function() return 2 end
	DR.Changed() w:advance(1)
	eq(b.data.portal.dots, 0, "a hidden tab is left alone")
	a.W.UI.SelectTab("Clickers") w:advance(1)
	eq(b.data.portal.dots, 1, "and right when it opens")
	K.done(w)
end)

test("v3 clickers page: where the button is too wide to stand beside the words, place, age and split stand over it", function()
	local w, a = clicker()
	K.hear(a, "ask", "Bea Jones", "Undercity", 1, "c40")
	local b = K.open(w, a)
	local row = b.rows[1]
	local x = H.rect(row.button)
	ok(row.below:IsShown() and H.rect(row.below.lines[1]).l < x.l and top(row.button) > top(row.below.lines[1]), "beside them: the facts under both")
	local WORDS = a.W.UI.ClickersBoard.WORDS
	WORDS.offer = "Offer to click for this Warlock"
	a.W.UI.ClickersBoard.Update() w:advance(1)
	ok(not row.below:IsShown() and row.sub:GetText():find("\nUndercity", 1, true) and row.sub:GetText():find("60%", 1, true), "all the words together")
	ok(top(row.button) < H.rect(row.sub).b + 1, "and the button under them")
	local high = row:GetHeight()
	w:advance(72)
	ok(row.sub:GetText():find("1 min ago", 1, true), "the age goes on") ok(math.abs(row:GetHeight() - high) < 1, "at the same height")
	a:clickOn(row.button) w:advance(1)
	ok(row.below:IsShown() and row.sub:GetText() == "needs 1 clicker", "Offered is short: beside the words again")
	K.done(w)
end)
