-- Tests of 2.6.3 step 05a: For you row on Ride home (full list / Advanced),
-- Simple mode "Where to?" suggestion tiles (263-D21), per-character server-day x dismissal (263-D10),
-- Suggestions switch in Settings > Riding, and combat hiding.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openAdvHome(w, r)
	local W = r.W
	W.db.coach = true
	W.db.advanced = true
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	return W.UI.state.screens.home
end

local function openSimpleHome(w, r)
	local W = r.W
	W.db.coach = true
	W.db.advanced = false
	W.UI.state.homeList = false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	return W.UI.state.screens.home
end

local function visibleChips(home)
	local out = {}
	if not (home and home.forYou and home.forYou:IsShown()) then return out end
	for _, row in ipairs(home.forYou.chips or {}) do
		if row:IsShown() and not row.off then out[#out + 1] = row end
	end
	return out
end

test("ui.rider.for_you_row: defaults, 0/1/3 suggestions, plurals (1/2/5/21), and Next stop chip", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	eq(W.DEFAULTS.suggestions, true, "W.DEFAULTS.suggestions is true by default")
	eq(type(W.CHAR_DEFAULTS.forYouDismissed), "table", "W.CHAR_DEFAULTS.forYouDismissed is a table")

	local fake = {}
	W.ForYou = function() return fake end

	-- 0 suggestions: row hidden
	local home = openAdvHome(w, r)
	ok(home.forYou ~= nil, "home.forYou frame exists")
	ok(not home.forYou:IsShown(), "For you row is hidden with 0 suggestions")

	-- 1 suggestion: home with driver
	fake = {
		{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000 } },
	}
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "For you row shows with 1 suggestion")
	local chips = visibleChips(home)
	eq(#chips, 1, "1 chip visible")
	ok(chips[1].title:GetText():find("Home", 1, true) ~= nil, "home chip says Home")
	ok(chips[1].title:GetText():find("Orgrimmar", 1, true) ~= nil, "home chip names Orgrimmar")
	ok(chips[1].title:GetText():find("Bob", 1, true) ~= nil, "home chip names driver")

	-- 3 suggestions: handin, next, quests (with plural counts 1, 2, 5, 21)
	for _, n in ipairs({ 1, 2, 5, 21 }) do
		fake = {
			{ kind = "handin", place = "Orgrimmar", count = n, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000 } },
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000 } },
			{ kind = "quests", place = "Tanaris", count = n, driver = nil },
		}
		W.UI.RefreshNow()
		chips = visibleChips(home)
		eq(#chips, 3, "3 chips visible for n=" .. n)
		local t1 = chips[1].title:GetText()
		local t2 = chips[2].title:GetText()
		local t3 = chips[3].title:GetText()
		if n == 1 then
			ok(t1:find("1 quest ready to hand in", 1, true) ~= nil, "singular handin for n=1: " .. t1)
			ok(t3:find("1 quest", 1, true) ~= nil and t3:find("nobody yet", 1, true) ~= nil, "singular quests nobody yet for n=1: " .. t3)
		else
			ok(t1:find(n .. " quests ready to hand in", 1, true) ~= nil, "plural handin for n=" .. n .. ": " .. t1)
			ok(t3:find(n .. " quests", 1, true) ~= nil and t3:find("nobody yet", 1, true) ~= nil, "plural quests nobody yet for n=" .. n .. ": " .. t3)
		end
		ok(t2:find("Next stop", 1, true) ~= nil and t2:find("Booty Bay", 1, true) ~= nil and t2:find("Vex", 1, true) ~= nil, "Next stop chip shows place and driver: " .. t2)
	end
	T.clean(w)
end)

test("ui.rider.for_you_row: click with driver opens place page; click nobody yet toggles bell", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000 } },
			{ kind = "quests", place = "Tanaris", count = 3, driver = nil },
		}
	end

	local home = openAdvHome(w, r)
	local chips = visibleChips(home)
	eq(#chips, 2, "2 chips shown")

	-- Click chip with no driver -> toggles watch bell on, then off
	ok(not W.UI.IsWatching("Tanaris"), "not watching Tanaris before click")
	r:clickOn(chips[2])
	ok(W.UI.IsWatching("Tanaris"), "clicking nobody-yet chip sets watch bell for Tanaris")
	r:clickOn(chips[2])
	ok(not W.UI.IsWatching("Tanaris"), "clicking again clears watch bell")

	-- Click chip with driver -> opens place page
	r:clickOn(chips[1])
	eq(W.UI.state.placeName, "Orgrimmar", "clicking chip with driver opens place page for Orgrimmar")
	T.clean(w)
end)

test("ui.rider.for_you_row: x hides until next server day, persists across reload, per character", function()
	local w = T.newWorld()
	local day1 = 1796800000
	local serverNow = day1
	local r = T.rider(w, "Rida")
	local W = r.W
	r.env.GetServerTime = function() return serverNow end
	T.settle(w)

	local function makeSuggestions()
		return {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000 } },
			{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
		}
	end
	W.ForYou = makeSuggestions

	local home = openAdvHome(w, r)
	local chips = visibleChips(home)
	eq(#chips, 2, "2 chips before dismiss")

	-- Click x on first chip (home:orgrimmar)
	r:clickOn(chips[1].close)
	W.UI.RefreshNow()
	chips = visibleChips(home)
	eq(#chips, 1, "1 chip left after clicking x")
	ok(chips[1].title:GetText():find("Tanaris", 1, true) ~= nil, "remaining chip is Tanaris")

	-- Reload same character on same server day: still hidden
	local saved = W.db
	local r2 = T.rider(w, "Rida", { prepare = function(env) env.WuberDB = saved end })
	r2.env.GetServerTime = function() return serverNow end
	T.settle(w)
	r2.W.ForYou = makeSuggestions
	local home2 = openAdvHome(w, r2)
	local chips2 = visibleChips(home2)
	eq(#chips2, 1, "dismissed chip stays hidden after reload on same server day")

	-- Different character with same SavedVariables: NOT dismissed (per-character)
	local rAlt = T.rider(w, "Altchar", { prepare = function(env) env.WuberDB = saved end })
	rAlt.env.GetServerTime = function() return serverNow end
	T.settle(w)
	rAlt.W.ForYou = makeSuggestions
	local homeAlt = openAdvHome(w, rAlt)
	local chipsAlt = visibleChips(homeAlt)
	eq(#chipsAlt, 2, "another character still sees both suggestions")

	-- Next server day (+86400s): dismissed chip reappears on Rida
	serverNow = day1 + 86400
	r2.W.UI.RefreshNow()
	chips2 = visibleChips(home2)
	eq(#chips2, 2, "dismissed chip reappears on next server day")
	T.clean(w)
end)

test("ui.rider.for_you_row: Suggestions switch off hides row; combat hides row", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000 } },
		}
	end

	local home = openAdvHome(w, r)
	ok(home.forYou:IsShown(), "For you row shown when switch on and out of combat")

	-- Combat hides row; leaving combat restores it
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "For you row hidden in combat")
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "For you row restored after combat")

	-- Settings > Riding switch exists in Simple mode too and toggles W.db.suggestions
	W.SetAdvanced(false)
	W.UI.OpenSettings("riding")
	w:advance(1)
	local sw = W.UI.settings.controls.suggestions
	ok(sw ~= nil, "Settings > Riding has suggestions switch")
	eq(W.db.suggestions, true, "suggestions starts true")
	r:clickOn(sw)
	eq(W.db.suggestions, false, "clicking Suggestions switch turns it off")
	W.UI.CloseSettings()
	w:advance(1)
	W.SetAdvanced(true)
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "For you row hidden when Suggestions switch is off")

	-- Toggle back on
	W.UI.OpenSettings("riding")
	w:advance(1)
	r:clickOn(sw)
	eq(W.db.suggestions, true, "clicking Suggestions switch again turns it on")
	W.UI.CloseSettings()
	w:advance(1)
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "For you row shown again when switch turned back on")
	T.clean(w)
end)

test("ui.rider.for_you_row: Simple mode Where to? tiles use suggestions (263-D21) and fall back when off", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = nil },
			{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
		}
	end

	local home = openSimpleHome(w, r)
	ok(home.where and home.where:IsShown(), "Simple mode shows Where to?")
	ok(home.where.tiles[1].title:GetText() == "Home · Orgrimmar", "tile 1 labeled Home · Orgrimmar: " .. tostring(home.where.tiles[1].title:GetText()))
	ok(home.where.tiles[2].title:GetText() == "4 quests · Tanaris", "tile 2 labeled 4 quests · Tanaris: " .. tostring(home.where.tiles[2].title:GetText()))

	-- Switch off -> plain place labels
	W.db.suggestions = false
	W.UI.RefreshNow()
	ok(not home.where.tiles[1].title:GetText():find("Home ·", 1, true), "plain tile 1 when suggestions off")
	T.clean(w)
end)

test("ui.rider.for_you_row: hovering a chip opens its tooltip with place title and action body", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000 } },
			{ kind = "quests", place = "Tanaris", count = 3, driver = nil },
		}
	end

	local home = openAdvHome(w, r)
	local chips = visibleChips(home)
	eq(#chips, 2, "2 chips shown")

	local enter1 = chips[1]:GetScript("OnEnter")
	ok(type(enter1) == "function", "chip 1 has OnEnter")
	enter1(chips[1])
	local card = r.env.WuberTip
	ok(card and card:IsShown() and W.Theme.TipOwner() == chips[1], "driver chip tooltip opens")
	eq(card and card.title and card.title:GetText(), "Orgrimmar", "driver chip tooltip title is place label")
	eq(card and card.lines and card.lines[1] and card.lines[1]:GetText(),
		W.L["Click to open this place and request a summon."], "driver chip tooltip body")
	local leave1 = chips[1]:GetScript("OnLeave")
	if leave1 then leave1(chips[1]) end

	local enter2 = chips[2]:GetScript("OnEnter")
	ok(type(enter2) == "function", "chip 2 has OnEnter")
	enter2(chips[2])
	ok(card and card:IsShown() and W.Theme.TipOwner() == chips[2], "nobody-yet chip tooltip opens")
	eq(card and card.title and card.title:GetText(), "Tanaris", "nobody-yet chip tooltip title is place label")
	eq(card and card.lines and card.lines[1] and card.lines[1]:GetText(),
		W.L["Click to be notified when a driver opens here."], "nobody-yet chip tooltip body")
	local leave2 = chips[2]:GetScript("OnLeave")
	if leave2 then leave2(chips[2]) end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("ui.rider.for_you_row: W.Heading.OnChange is armed lazily only when Ride home suggestions are active", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	local onChangeCalls = 0
	local origOnChange = W.Heading.OnChange
	W.Heading.OnChange = function(fn)
		onChangeCalls = onChangeCalls + 1
		return origOnChange(fn)
	end

	-- Opening Ride home with suggestions off must not arm Heading.OnChange
	W.db.suggestions = false
	openAdvHome(w, r)
	eq(onChangeCalls, 0, "Heading.OnChange not armed when suggestions is off")

	-- Turning suggestions on and refreshing Ride home arms Heading.OnChange once
	W.db.suggestions = true
	W.UI.RefreshNow()
	eq(onChangeCalls, 1, "Heading.OnChange armed lazily when suggestions become active")

	-- Subsequent refreshes do not re-arm
	W.UI.RefreshNow()
	eq(onChangeCalls, 1, "Heading.OnChange armed only once")

	T.clean(w)
end)
