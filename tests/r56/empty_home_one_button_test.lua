-- 2.6.3 step 10c: Empty Home one button ("Tell me when a driver opens"), "More" menu
-- (Pin a bounty, Ping drivers, Why can't I see anyone?), and the wanted block
-- ("Wuber is looking for drivers. Got a Warlock, or a friend with one?" + Drive with Wuber + Tell a Warlock).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TESTCHAR = T.TESTCHAR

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
	local e = s.empty
	ok(H.visible(e), "empty state is visible")

	local ps = primaries(s)
	eq(#ps, 1, "exactly one main button on empty Home")
	eq(ps[1], e.watch, "the main button is e.watch")
	eq(e.watch.label:GetText(), "Tell me when a driver opens", "main button reads Tell me when a driver opens")

	-- More link is visible, its menu items are hidden until clicked
	ok(e.more and H.visible(e.more), "More link is visible")
	eq(e.more.label:GetText(), "More", "More link reads More")
	ok(not H.visible(e.bountyGo), "Pin a bounty hidden while More is closed")
	ok(not H.visible(e.ping), "Ping drivers hidden while More is closed")
	ok(not H.visible(e.why), "Why can't I see anyone? hidden while More is closed")

	-- Clicking Tell me when a driver opens toggles W.IsWatched for the target place
	local place = e.watch.place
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

test("10c empty home: More opens and holds Pin a bounty, Ping drivers, and Why can't I see anyone?", function()
	local w = T.newWorld()
	local r = rider(w)
	r.W.Usual = function() return { dest = "Ratchet" } end
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = s.empty

	-- Open More
	r:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo), "Pin a bounty visible inside More")
	eq(e.bountyGo.label:GetText(), "Pin a bounty", "Pin a bounty label")
	ok(H.visible(e.ping), "Ping drivers visible inside More")
	eq(e.ping.label:GetText(), "Ping drivers", "Ping drivers label")
	ok(H.visible(e.why), "Why can't I see anyone? visible inside More")
	eq(e.why.label:GetText(), "Why can't I see anyone?", "Why label uses rank 9 words")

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

	-- Action 3: Pin a bounty
	r:clickOn(e.bountyGo)
	w:advance(0.5)
	ok(H.visible(e.bounty), "Pin a bounty opens the bounty card")

	T.clean(w)
end)

test("10c empty home: Simple mode See all drivers shows one button, More with all 3 actions, and Pin a bounty works", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = false })
	r.W.AlreadyAt = function() return nil end
	showHome(w, r, true)

	local s = r.W.UI.state.screens.home
	local e = s.empty
	ok(H.visible(e.watch), "Tell me when a driver opens shows in Simple See all drivers")
	eq(e.watch.label:GetText(), "Tell me when a driver opens", "Simple empty button label")
	ok(H.visible(e.more), "More shows in Simple See all drivers")

	r:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo), "Pin a bounty shows in More in Simple mode")
	ok(H.visible(e.ping), "Ping drivers shows in More in Simple mode")
	ok(H.visible(e.why), "Why can't I see anyone? shows in More in Simple mode")

	r:clickOn(e.bountyGo)
	w:advance(0.5)
	ok(H.visible(e.bounty), "Pin a bounty opens the bounty card in Simple mode")

	T.clean(w)
end)

test("10c empty home: visibility in three cases (empty, filter misses while driver open elsewhere, driver listed)", function()
	local w = T.newWorld()
	local r = rider(w)
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local s = r.W.UI.state.screens.home
	local e = s.empty

	-- Case 1: completely empty list
	ok(H.visible(e.watch) and H.visible(e.more), "case 1 (empty): button and More show")

	-- Case 2: driver open elsewhere, text filter matches nobody
	beacon(w, "Org Driver", { dest = "Orgrimmar" })
	r.W.UI.SetSearch("zzzznotaplace")
	w:advance(1)
	ok(H.visible(e.watch) and H.visible(e.more), "case 2 (filter misses while driver open elsewhere): button and More show")

	-- Case 3: clear filter -> driver is in the list
	r.W.UI.SetSearch("")
	w:advance(1)
	ok(not H.visible(e.watch) and not H.visible(e.more), "case 3 (driver in list): neither button nor More shows")

	T.clean(w)
end)

test("10c empty home: wanted block shows only with no driver open at all; Drive with Wuber opens Drive tab; Tell a Warlock shares only on real secure click", function()
	local w = T.newWorld()
	-- Non-Warlock in Simple mode, in a guild so Tell a Warlock is available
	local r = rider(w, { advanced = false, class = "MAGE" })
	w:player(TESTCHAR).guild = "Moon Guild"
	r.W.AlreadyAt = function() return nil end
	showHome(w, r, true)

	local s = r.W.UI.state.screens.home
	local e = s.empty
	ok(e.wanted and H.visible(e.wanted), "wanted block visible when #all == 0 and no filter")
	eq(e.wanted.text:GetText(), "Wuber is looking for drivers. Got a Warlock, or a friend with one?", "wanted block text")
	ok(e.wanted.drive and H.visible(e.wanted.drive), "Drive with Wuber pill visible")
	eq(e.wanted.drive.label:GetText(), "Drive with Wuber", "Drive with Wuber label")
	ok(e.wanted.tell and H.visible(e.wanted.tell), "Tell a Warlock pill visible when in guild")
	eq(e.wanted.tell.label:GetText(), "Tell a Warlock", "Tell a Warlock label")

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

	-- Clear driver and test Drive with Wuber opens Drive tab even for a non-Warlock in Simple mode
	r.W.drivers = {}
	r.W.UI.SetSearch("")
	r.W.Fire("DRIVERS")
	w:advance(1)
	ok(H.visible(e.wanted.drive), "Drive with Wuber visible again")
	r:scrollIntoView(e.wanted.drive)
	w:advance(0.5)
	r:clickOn(e.wanted.drive)
	w:advance(1)
	eq(r.W.UI.state.tab, "Drive", "Drive with Wuber opens the Drive tab")

	T.clean(w)
end)

test("10c empty home: Tell a Warlock is hidden when solo (neither in group nor in guild)", function()
	local w = T.newWorld()
	local r = rider(w, { advanced = true, guild = false })
	r.W.AlreadyAt = function() return nil end
	showHome(w, r)

	local e = r.W.UI.state.screens.home.empty
	ok(e.wanted and H.visible(e.wanted), "wanted block shows when solo")
	ok(e.wanted.drive and H.visible(e.wanted.drive), "Drive with Wuber shows when solo")
	ok(not H.visible(e.wanted.tell), "Tell a Warlock hidden when solo")

	T.clean(w)
end)
