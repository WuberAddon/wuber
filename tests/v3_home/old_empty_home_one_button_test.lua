-- Cases taken out of tests/r56/empty_home_one_button_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TESTCHAR = T.TESTCHAR
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H)

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function rider(w, opts)
	opts = opts or {}
	local saved = opts.saved or { Wuber = { coach = false, advanced = opts.advanced ~= false } }
	local r = T.rider(w, TESTCHAR, { screenW = 1365, screenH = 768, saved = saved, guild = opts.guild, class = opts.class })
	w:advance(15)
	if opts.advanced == false then
		r.W.SetAdvanced(false)
	else
		r.W.SetAdvanced(true)
	end
	return r
end

local function showHome(w, r, listView)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	w:advance(1)
	if listView then r.W.UI.state.homeList = true end
	r.W.UI.Show("home")
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(2)
end

local function primaries(home)
	local out, seen = {}, {}
	local function walk(f)
		if not f or seen[f] then return end
		seen[f] = true
		if f.style == "primary" and type(f.SetLabel) == "function" and H.visible(f) then out[#out + 1] = f end
		if f.GetChildren then for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end end
	end
	walk(home.frame)
	return out
end

test("10c empty home: one main button 'Tell me when a driver opens' toggles W.ToggleWatch; More starts closed", function()
	local w = T.newWorld()
	local r = rider(w)
	r.W.Usual = function() return { dest = "Ratchet" } end
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	ok(H.visible(e.page), "empty state is visible")

	local ps = primaries(s)
	eq(#ps, 1, "exactly one main button on empty Home")
	eq(ps[1], e.watch, "the main button is the bell's")
	eq(e.watch.label:GetText(), "Tell me when a driver opens", "main button reads Tell me when a driver opens")

	-- More link is visible, its menu items are hidden until clicked
	ok(e.more and H.visible(e.more), "More link is visible")
	eq(e.more.label:GetText(), "More", "More link reads More")
	ok(not H.visible(e.bountyGo), "Ask for a summon hidden while More is closed")
	ok(not H.visible(e.ping), "Ping drivers hidden while More is closed")
	ok(not H.visible(e.why), "Why can't I see anyone? hidden while More is closed")

	-- Clicking Tell me when a driver opens toggles W.IsWatched for the target place
	local place = s.data.main.arg
	ok(type(place) == "string" and place ~= "", "watch button has a place")
	eq(r.W.IsWatched(place), false, "not watching before click")
	r:clickOn(e.watch)
	w:advance(0.5)
	eq(r.W.IsWatched(place), true, "watching after click")
	eq(e.watch.label:GetText(), "We'll tell you when one's online", "label updates when watching")

	-- Clicking again turns it off
	r:clickOn(e.watch)
	w:advance(0.5)
	eq(r.W.IsWatched(place), false, "watch turned off on second click")
	eq(e.watch.label:GetText(), "Tell me when a driver opens", "label returns to Tell me when a driver opens")

	T.clean(w)
end)

test("10c empty home: More opens and holds Ask for a summon, Ping drivers, and Why can't I see anyone?", function()
	local w = T.newWorld()
	local r = rider(w)
	r.W.Usual = function() return { dest = "Ratchet" } end
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)

	-- Open More
	r:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo), "Ask for a summon visible inside More")
	eq(e.bountyGo.title:GetText(), "Ask for a summon", "Ask for a summon label")
	ok(H.visible(e.ping), "Ping drivers visible inside More")
	eq(e.ping.title:GetText(), "Ping drivers", "Ping drivers label")
	ok(H.visible(e.why), "Why can't I see anyone? visible inside More")
	eq(e.why.title:GetText(), "Why can't I see anyone?", "Why label uses rank 9 words")

	-- Action 1: Ping drivers
	local pinged = 0
	r.W.Ping = function() pinged = pinged + 1 return true end
	r:clickOn(e.ping)
	w:advance(0.5)
	eq(pinged, 1, "Ping drivers runs W.Ping")

	-- Action 2: Why can't I see anyone?
	local helpTopic = nil
	local origHelp = r.W.UI.OpenHelp
	r.W.UI.OpenHelp = function(topic) helpTopic = topic end
	r:clickOn(e.why)
	w:advance(0.5)
	r.W.UI.OpenHelp = origHelp
	eq(helpTopic, "home", "Why can't I see anyone? opens home help")

	-- Action 3: Ask for a summon
	r:clickOn(e.bountyGo)
	w:advance(0.5)
	ok(r:button("Ask for a summon · 1g") and r:button("1g 50s"), "Ask for a summon opens the bounty card")

	T.clean(w)
end)

test("10c empty home: Simple mode See all drivers shows one button, More with all 3 actions, and Ask for a summon works", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = false })
	r.W.AlreadyAt = function() return nil end
	showHome(w, r, true)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	ok(H.visible(e.watch), "Tell me when a driver opens shows in Simple See all drivers")
	eq(e.watch.label:GetText(), "Tell me when a driver opens", "Simple empty button label")
	ok(H.visible(e.more), "More shows in Simple See all drivers")

	r:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo), "Ask for a summon shows in More in Simple mode")
	ok(H.visible(e.ping), "Ping drivers shows in More in Simple mode")
	ok(H.visible(e.why), "Why can't I see anyone? shows in More in Simple mode")

	r:clickOn(e.bountyGo)
	w:advance(0.5)
	ok(r:button("Ask for a summon · 1g") and r:button("1g 50s"), "Ask for a summon opens the bounty card in Simple mode")

	T.clean(w)
end)

test("10c empty home: visibility in three cases (empty, filter misses while driver open elsewhere, driver listed)", function()
	local w = T.newWorld()
	local r = rider(w)
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)

	-- Case 1: completely empty list
	ok(H.visible(e.watch) and H.visible(e.more), "case 1 (empty): button and More show")

	-- Case 2: driver open elsewhere, text filter matches nobody
	beacon(w, "Org Driver", { dest = "Orgrimmar" })
	r.W.UI.SetSearch("zzzznotaplace")
	w:advance(1)
	-- (3.0.0: a driver is online, so it is no bell: the button takes the words away)
	ok(not H.visible(e.watch) and H.visible(e.more), "case 2 (filter misses while driver open elsewhere): no bell, More shows")
	ok(H.visible(s.main) and s.main.label:GetText() == "See all drivers", "and the way to the drivers there are")

	-- Case 3: clear filter -> driver is in the list
	r:clickOn(s.main)
	w:advance(1)
	ok(not H.visible(e.watch) and not H.visible(e.more), "case 3 (driver in list): neither button nor More shows")

	T.clean(w)
end)

test("10c empty home: with nobody to tell, neither guild nor group, no question stands there without a button", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = false, class = "MAGE" })
	r.W.AlreadyAt = function() return nil end
	showHome(w, r, true)
	local s = r.W.UI.state.screens.home
	ok(not H.visible(parts(r.env)(s).wanted), "(3.0.0) no line that nothing on the page goes with")
	ok(not H.visible(s.tell), "no button")
	w:player(TESTCHAR).guild = "Moon Guild"
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(parts(r.env)(s).wanted.text:GetText(), "Wuber is looking for drivers. Got a Warlock, or a friend with one?", "in a guild")
	ok(H.visible(s.tell), "with the button that asks it")
	T.clean(w)
end)

test("10c empty home: wanted block shows only with no driver open at all; no Drive with Wuber (3.0.0: the Drive tab is always there); Tell a Warlock shares only on real secure click", function()
	local w = T.newWorld()
	-- Non-Warlock in Simple mode, in a guild so Tell a Warlock is available
	local r = rider(w, { advanced = false, class = "MAGE" })
	w:player(TESTCHAR).guild = "Moon Guild"
	r.W.AlreadyAt = function() return nil end
	showHome(w, r, true)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	ok(e.wanted and H.visible(e.wanted), "wanted block visible when #all == 0 and no filter")
	eq(e.wanted.text:GetText(), "Wuber is looking for drivers. Got a Warlock, or a friend with one?", "wanted block text")
	eq(#r:findText("Drive with Wuber"), 0, "no second way to the Drive tab")
	ok(s.tell and H.visible(s.tell), "Tell a Warlock pill visible when in guild")
	eq(s.tell.label:GetText(), "Tell a Warlock", "Tell a Warlock label")

	-- Nothing sent in chat by itself
	eq(#(w.guildPosts or {}), 0, "no guild post sent before click")

	-- Scroll Tell a Warlock fully into clip view so the real secure WuberShareButton docks over it
	r.W.UI.state.scrollTarget = r.W.UI.state.scrollMax or 0
	w:advance(1)
	r.W.UI.SyncSecure()
	w:advance(0.2)

	local shareBtn = r.env.WuberShareButton
	ok(shareBtn and H.visible(shareBtn), "real named WuberShareButton is docked over Tell a Warlock")
	-- Click the real named secure button through the topmost-frame click helper
	r:clickOn(shareBtn)
	w:advance(0.5)
	eq(#(w.guildPosts or {}), 1, "one line posted to guild chat on real secure click")

	ok(not H.visible(e.wanted) and not H.visible(s.tell), "(3.0.0) told a moment ago: the question and its button are gone together")
	s.tell.sharedAt = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(e.wanted), "control: back when it may be told again")

	-- Hidden when a filter is active
	r.W.UI.SetSearch("zzzz")
	w:advance(1)
	ok(not H.visible(e.wanted), "wanted block hidden when a filter is active")
	r.W.UI.SetSearch("")
	w:advance(1)
	ok(H.visible(e.wanted), "wanted block returns when filter is cleared")

	-- Hidden when any driver is online (even if filtered out)
	beacon(w, "Org Driver", { dest = "Orgrimmar" })
	r.W.UI.SetSearch("zzzz")
	w:advance(1)
	ok(not H.visible(e.wanted), "wanted block hidden when a driver is open elsewhere")

	r.W.drivers = {}
	r.W.UI.SetSearch("")
	r.W.Fire("DRIVERS")
	w:advance(1)
	ok(H.visible(e.wanted), "wanted block back with the last driver gone")

	T.clean(w)
end)

test("10c empty home: Tell a Warlock is hidden when solo (neither in group nor in guild)", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = true, guild = false })
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	ok(not H.visible(e.wanted), "(3.0.0) and the line about it, when solo")
	ok(not H.visible(s.tell), "Tell a Warlock hidden when solo")
	-- (3.0.0) the question stands only where the button that goes with it does
	local LONG = "Wuber is looking for drivers. Got a Warlock, or a friend with one?"
	r.env.IsInGuild = function() return true end
	r.W.UI.RefreshNow()
	ok(H.visible(s.tell), "in a guild: the button")
	eq(e.wanted.text:GetText(), LONG, "and the question over it")
	s.tell.sharedAt = r.env.GetTime()
	r.W.UI.RefreshNow()
	ok(not H.visible(s.tell), "told: the button rests")
	ok(not H.visible(e.wanted), "and the question with it")
	w:advance(601)
	r.W.UI.RefreshNow()
	ok(H.visible(s.tell), "ten minutes later: the button again")
	eq(e.wanted.text:GetText(), LONG, "and the question")

	T.clean(w)
end)

test("10c fix-r1: the first refresh into an empty list shows Tell a Warlock whole, with the secure button's place free", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = true, class = "MAGE" })
	w:player(TESTCHAR).guild = "Moon Guild"
	r.W.AlreadyAt = function() return nil end
	-- Start with a driver online, so nothing of the empty page shows
	beacon(w, "Org Driver", { dest = "Orgrimmar" })
	showHome(w, r)
	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	ok(not e.page:IsShown() and not H.visible(s.tell), "nothing of the empty page while a driver is listed")

	-- Now drop all drivers and run a SINGLE refresh (s.update directly, no second refresh!)
	r.W.drivers = {}
	s.update()
	ok(e.page:IsShown(), "the empty page is shown on the first refresh")
	ok(e.wanted:IsShown() and s.tell:IsVisible(), "the words and Tell a Warlock are shown on the first refresh")
	-- (3.0.0) the button lies in the page's pinned foot: the list's end never cuts it, wherever the list stands
	eq(s.tell.dockHold, nil, "nothing holds the secure button back")
	for _, to in ipairs({ 0, r.W.UI.state.scrollMax or 0 }) do
		r.W.UI.state.scrollTarget = to
		w:advance(1)
		ok(s.tell:GetBottom() >= s.view:GetBottom() - 0.5 and s.tell:GetTop() <= s.clip:GetBottom() + 0.5, "whole, under the list, at scroll " .. to)
	end
	T.clean(w)
end)

test("10c fix-r1: Ask for a summon with nil bountyGo.place does not set bountyRequested or overwrite search", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = true })
	-- Stand in Orgrimmar and search Orgrimmar -> atHere is true -> bountyGo.place is nil
	r.W.AlreadyAt = function(p) return p and p:lower() == "orgrimmar" and "Orgrimmar" or nil end
	showHome(w, r)
	r.W.UI.SetSearch("Orgrimmar")
	w:advance(0.5)
	local s = r.W.UI.state.screens.home
	local e = parts(r.env)(s)
	r:clickOn(e.more)
	w:advance(0.5)
	eq(e.bountyGo.wuberShown.arg, nil, "bountyGo.place is nil when searching current city")
	r:clickOn(e.bountyGo)
	w:advance(0.5)
	eq(r.W.UI.state.bountyRequested, nil, "clicking Ask for a summon with nil place does not set bountyRequested")
	ok(not H.visible(e.bounty), "no bounty card shown for current city")

	-- Non-canonical text search (f.place == nil): must not silently overwrite search with defaultWatchPlace
	r.W.UI.SetSearch("zzzznotaplace")
	w:advance(0.5)
	if not H.visible(e.bountyGo) then r:clickOn(e.more); w:advance(0.5) end
	eq(e.bountyGo.wuberShown.arg, nil, "bountyGo.place is nil on non-canonical text search")
	r:clickOn(e.bountyGo)
	w:advance(0.5)
	eq(r.W.UI.state.bountyRequested, nil, "clicking Ask for a summon on non-canonical search does not set bountyRequested")
	eq(r.W.UI.state.filter and r.W.UI.state.filter.text, "zzzznotaplace", "non-canonical search text is preserved")
	T.clean(w)
end)

test("10c fix-r1: WuberShareButton lies on Tell a Warlock while it shows, at every size of the list, and goes with it", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = true, class = "MAGE" })
	w:player(TESTCHAR).guild = "Moon Guild"
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)
	local s = r.W.UI.state.screens.home
	r.W.UI.SyncSecure()
	w:advance(0.2)
	local shareBtn = r.env.WuberShareButton
	local function on(at)
		ok(shareBtn and H.visible(shareBtn) and H.visible(s.tell), at .. ": both show")
		local x, y = (shareBtn:GetLeft() + shareBtn:GetRight()) / 2, (shareBtn:GetTop() + shareBtn:GetBottom()) / 2
		ok(x > s.tell:GetLeft() and x < s.tell:GetRight() and y < s.tell:GetTop() and y > s.tell:GetBottom(), at .. ": the secure button lies on the pill")
		ok(s.tell:GetTop() <= s.clip:GetBottom() + 0.5, at .. ": under the list, which never cuts it")
	end
	on("the page as it opens")
	-- More opens: the list needs more room than there is, and shrinks to what the foot leaves it
	r:clickOn(s.parts.more.link)
	w:advance(1)
	on("with More open")
	-- a driver opens: the pill goes, and the secure button with it at once
	beacon(w, "Org Driver", { dest = "Orgrimmar" })
	r.W.UI.Refresh(true)
	w:advance(0.5)
	ok(not H.visible(s.tell) and not H.visible(shareBtn), "a driver is listed: both are gone")
	T.clean(w)
end)
