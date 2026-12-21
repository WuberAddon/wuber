-- Tests of clean Ride home next-stop row (replaces old multi-row quest/guide clutter):
--   - No quest, hand-in, Hearthstone, or "nobody yet" rows appear anywhere on Ride home or Where to?.
--   - When an open driver under price limit serves a Heading next step and all guard rules pass, at most
--     one small "Summon me to <place>" button appears (clicking opens normal booking screen, never auto-books).
--   - Per-character server-day x dismissal, combat/instance/driving/riding/summon guards, and Suggestions/Next stop switches.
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

test("ui.rider.for_you_row: removes quest/handin/home/nobody-yet clutter and shows at most one Summon me button", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	eq(W.DEFAULTS.suggestions, true, "W.DEFAULTS.suggestions is true by default")
	eq(W.DEFAULTS.nextStop, true, "W.DEFAULTS.nextStop is true by default")
	eq(type(W.CHAR_DEFAULTS.forYouDismissed), "table", "W.CHAR_DEFAULTS.forYouDismissed is a table")

	local fake = {}
	W.ForYou = function() return fake end

	-- 0 suggestions: row hidden
	local home = openAdvHome(w, r)
	ok(home.forYou ~= nil, "home.forYou frame exists")
	ok(not home.forYou:IsShown(), "row hidden with 0 suggestions")

	-- Quest/handin/home rows (even with drivers) and next with no driver: ALL hidden
	fake = {
		{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
		{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
		{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
		{ kind = "next", place = "Everlook", driver = nil },
	}
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "no quest/handin/home/nobody-yet clutter shown")
	eq(#visibleChips(home), 0, "0 rows visible when no open driver serves a next step")

	-- Next step with open driver under price cap -> exactly 1 clean button "Summon me to Booty Bay"
	fake = {
		{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
		{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
		{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
	}
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "row shown for open-driver next step")
	local chips = visibleChips(home)
	eq(#chips, 1, "at most 1 button shown")
	local txt = chips[1].title:GetText()
	eq(txt, "Summon me to Booty Bay", "clean button text with zero quest clutter")
	eq(txt:find("quest", 1, true), nil, "no quest text")
	eq(txt:find("nobody yet", 1, true), nil, "no nobody yet text")
	eq(txt:find("Polestar", 1, true), nil, "never names Polestar")

	-- Driver over max gold price cap -> hidden
	W.db.bookMaxGold = 1
	fake = {
		{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 50000, state = "open" } },
	}
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "hidden when driver exceeds bookMaxGold")
	T.clean(w)
end)

test("ui.rider.for_you_row: clicking Summon me button opens normal place booking screen without auto-booking", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 5000, state = "open" } },
		}
	end

	local home = openAdvHome(w, r)
	local chips = visibleChips(home)
	eq(#chips, 1, "1 button shown")
	local sentBefore = #w.addonLog
	r:clickOn(chips[1])
	eq(W.UI.state.placeName, "Booty Bay", "clicking button opens place booking screen for Booty Bay")
	eq(W.UI.state.screen, "confirm", "opens confirm/booking screen")
	eq(W.Booking.State().active, false, "nothing booked automatically")
	eq(#w.addonLog, sentBefore, "nothing sent automatically")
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
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 5000, state = "open" } },
		}
	end
	W.ForYou = makeSuggestions

	local home = openAdvHome(w, r)
	local chips = visibleChips(home)
	eq(#chips, 1, "1 button before dismiss")

	r:clickOn(chips[1].close)
	W.UI.RefreshNow()
	eq(#visibleChips(home), 0, "hidden after clicking x")

	local saved = W.db
	local r2 = T.rider(w, "Rida", { prepare = function(env) env.WuberDB = saved end })
	r2.env.GetServerTime = function() return serverNow end
	T.settle(w)
	r2.W.ForYou = makeSuggestions
	local home2 = openAdvHome(w, r2)
	eq(#visibleChips(home2), 0, "dismissed button stays hidden after reload on same server day")

	local rAlt = T.rider(w, "Altchar", { prepare = function(env) env.WuberDB = saved end })
	rAlt.env.GetServerTime = function() return serverNow end
	T.settle(w)
	rAlt.W.ForYou = makeSuggestions
	local homeAlt = openAdvHome(w, rAlt)
	eq(#visibleChips(homeAlt), 1, "another character still sees the button")

	serverNow = day1 + 86400
	r2.W.UI.RefreshNow()
	eq(#visibleChips(home2), 1, "dismissed button reappears on next server day")
	T.clean(w)
end)

test("ui.rider.for_you_row: switches and safety guards hide the Ride home next-stop button", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 5000, state = "open" } },
		}
	end

	local home = openAdvHome(w, r)
	ok(home.forYou:IsShown(), "shown when switches on and safe")

	-- Combat
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "hidden in combat")
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "restored after combat")

	-- Instance / battleground
	r.env.IsInInstance = function() return true, "pvp" end
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "hidden in battleground")
	r.env.IsInInstance = function() return false, "none" end
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "restored outside battleground")

	-- nextStop switch off hides it
	W.db.nextStop = false
	W.Fire("SETTINGS", "nextStop")
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "hidden when nextStop switch is off")
	W.db.nextStop = true
	W.Fire("SETTINGS", "nextStop")
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "restored when nextStop switch is back on")

	-- Suggestions switch in Settings > Riding toggles it too
	W.SetAdvanced(false)
	W.UI.OpenSettings("riding")
	w:advance(1)
	local sw = W.UI.settings.controls.suggestions
	ok(sw ~= nil, "Settings > Riding has suggestions switch")
	eq(W.db.suggestions, true, "suggestions starts true")
	r:scrollIntoView(sw)
	w:advance(0.2)
	r:clickOn(sw)
	eq(W.db.suggestions, false, "clicking Suggestions switch turns it off")
	W.UI.CloseSettings()
	w:advance(1)
	W.SetAdvanced(true)
	W.UI.RefreshNow()
	ok(not home.forYou:IsShown(), "hidden when Suggestions switch is off")

	W.UI.OpenSettings("riding")
	w:advance(1)
	r:scrollIntoView(sw)
	w:advance(0.2)
	r:clickOn(sw)
	eq(W.db.suggestions, true, "clicking Suggestions switch again turns it on")
	W.UI.CloseSettings()
	w:advance(1)
	W.UI.RefreshNow()
	ok(home.forYou:IsShown(), "shown again when switch turned back on")
	T.clean(w)
end)

test("ui.rider.for_you_row: Simple mode Where to? tiles never show quest/handin/home text", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = nil },
			{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
			{ kind = "handin", place = "Everlook", count = 2, driver = nil },
			{ kind = "next", place = "Booty Bay", driver = nil },
		}
	end

	local home = openSimpleHome(w, r)
	ok(home.where and home.where:IsShown(), "Simple mode shows Where to?")
	for i = 1, 3 do
		local t = home.where.tiles[i].title:GetText() or ""
		eq(t:find("quest", 1, true), nil, "tile " .. i .. " has no quest text: " .. t)
		eq(t:find("Home ·", 1, true), nil, "tile " .. i .. " has no Home · text: " .. t)
		eq(t:find("Next stop", 1, true), nil, "tile " .. i .. " has no Next stop text: " .. t)
		ok(home.where.tiles[i].place ~= "Tanaris", "unserved quest zone Tanaris not forced into Where to?")
	end
	T.clean(w)
end)

test("ui.rider.for_you_row: hovering the button opens its tooltip with place title and action body", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	T.settle(w)

	W.ForYou = function()
		return {
			{ kind = "next", place = "Orgrimmar", driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
		}
	end

	local home = openAdvHome(w, r)
	local chips = visibleChips(home)
	eq(#chips, 1, "1 button shown")

	local enter1 = chips[1]:GetScript("OnEnter")
	ok(type(enter1) == "function", "button has OnEnter")
	enter1(chips[1])
	local card = r.env.WuberTip
	ok(card and card:IsShown() and W.Theme.TipOwner() == chips[1], "button tooltip opens")
	eq(card and card.title and card.title:GetText(), "Orgrimmar", "tooltip title is place label")
	eq(card and card.lines and card.lines[1] and card.lines[1]:GetText(),
		W.L["Click to open this place and request a summon."], "tooltip body")
	local leave1 = chips[1]:GetScript("OnLeave")
	if leave1 then leave1(chips[1]) end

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

	W.db.suggestions = false
	openAdvHome(w, r)
	eq(onChangeCalls, 0, "Heading.OnChange not armed when suggestions is off")

	W.db.suggestions = true
	W.UI.RefreshNow()
	eq(onChangeCalls, 1, "Heading.OnChange armed lazily when suggestions become active")

	W.UI.RefreshNow()
	eq(onChangeCalls, 1, "Heading.OnChange armed only once")

	T.clean(w)
end)
