-- Version 3: the window opens by itself once, at the very first login of a player who never had Wuber, and never again (UI.Moments).
-- Every other rule of "nothing opens by itself" stays: tests/v3_fin_shell/no_popups_test.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local up = assert(loadfile(T.dir .. "/lib/by_itself.lua"))(T)
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

local ME, ALT = "Mia Runner", "Bob Stone"

-- simple: the game's real start, nothing saved; frontDoor = false: the character is as new as the account
local function login(w, name, saved, class)
	return T.rider(w, name or ME, { simple = true, saved = saved, class = class or "WARRIOR", frontDoor = false })
end
-- time goes by and the window is looked at every half second: the second it was first seen, or nil
local function opensIn(w, c, secs)
	for i = 1, secs * 2 do
		w:advance(0.5)
		if c.W.UI.IsShown() then return i / 2 end
	end
end
local function again(w, c, name, class)
	local saved = w:logout(c)
	w:advance(3)
	return login(w, name, name == nil and saved or { Wuber = saved.Wuber }, class)
end
local function finish(w)
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end

for _, class in ipairs({ "WARRIOR", "MAGE", "WARLOCK" }) do
	test("first open: a new account, " .. class .. ": Ride home a few seconds after the login, nothing on top, Escape closes it; never again", function()
		local done = up.begin()
		local w = T.newWorld()
		local c = login(w, nil, nil, class)
		local UI = c.W.UI
		local seen = up.watch(c)
		eq(opensIn(w, c, 4), nil, "the game's own windows come first")
		ok(opensIn(w, c, 6), "then it opens")
		eq(c.W.db.firstOpen, nil, "marked as done")
		w:advance(4)
		eq(UI.state.tab, "Ride", "the Ride tab")
		eq(UI.state.screen, "home", "its home")
		ok(not UI.state.coaching and not UI.state.settingsOpen and not UI.state.splashing, "no guide, no Settings, no start picture left")
		ok(not UI.QuickSetup.IsShown(), "no look to choose")
		eq(UI.OtherCardUp(), nil, "no card")
		seen.advance(w, 30)
		eq(seen.new(), "WuberFrame", "the window and nothing else")
		c:pressEscape()
		w:advance(1)
		eq(UI.IsShown(), false, "Escape closes it")
		eq(opensIn(w, c, 60), nil, "it stays closed")
		c = w:reload(c, { simple = true })
		eq(opensIn(w, c, 60), nil, "after a /reload")
		c = again(w, c)
		eq(opensIn(w, c, 60), nil, "at the next login")
		c = again(w, c, ALT)
		eq(opensIn(w, c, 60), nil, "a second character")
		done()
		finish(w)
	end)
end

test("first open: closed at once and logged in again", function()
	local w = T.newWorld()
	local c = login(w)
	ok(opensIn(w, c, 10), "it opens")
	c.W.UI.Toggle(false)
	w:advance(0.5)
	c = again(w, c)
	eq(opensIn(w, c, 60), nil, "and does not come back")
	finish(w)
end)

test("first open: marked as done before it opens, so an error in the opening does not repeat it", function()
	local w = T.newWorld()
	local c = login(w)
	local asked, due = 0, nil
	c.W.UI.Show = function()
		asked, due = asked + 1, c.W.db.firstOpen
		error("made up")
	end
	w:advance(30)
	eq(asked, 1, "asked for once")
	eq(due, nil, "done by then")
	w.errors = {}
	c = again(w, c)
	eq(opensIn(w, c, 60), nil, "not at the next login")
	finish(w)
end)

-- (a release that had saved its data, as the game keeps it; the same steps without it are the new account above)
for _, tag in ipairs({ "v2.5.0", "v2.9.12" }) do
	test("first open: a player who updates from " .. tag .. " never sees it", function()
		local dir, why = dofile(T.dir .. "/lib/release_dir.lua")(T)(tag)
		if not dir then print("SKIP the release: " .. tostring(why)) return end
		local w = T.newWorld()
		local old = T.rider(w, ME, { simple = true, class = "WARRIOR", frontDoor = false, addonDirs = { Wuber = dir } })
		w:advance(20)
		local c = again(w, old)
		eq(c.W.freshInstall, false, "their data is there")
		eq(opensIn(w, c, 60), nil, "first login with the new version")
		c = again(w, c, ALT)
		eq(opensIn(w, c, 60), nil, "their second character")
		T.clean(w)
	end)
end

-- what holds it: how the player gets into it and out again
local MAP = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 }, { name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 } }
local function game(name) return function(_, c) c.env[name] = { IsShown = function() return true end, IsVisible = function() return true end } end, function(_, c) c.env[name] = nil end end
local HOLDS = {
	{ "a fight", function(w, c) w:enterCombat(c) end, function(w, c) w:leaveCombat(c) end },
	{ "a dungeon", function(_, c) c.player.instance = "party" end, function(_, c) c.player.instance = nil end },
	{ "a battleground with alerts on", function(_, c) c.W.db.bgAlerts, c.player.instance = true, "pvp" end, function(_, c) c.player.instance = nil end },
	{ "a flight", function(_, c) c.env.UnitOnTaxi = function() return true end end, function(_, c) c.env.UnitOnTaxi = function() return false end end },
	{ "a cinematic", function(_, c) L.cinematic(c, true) end, function(_, c) L.cinematic(c, false) end },
	{ "a loading screen", function(_, c) c:fire("PLAYER_LEAVING_WORLD") end, function(_, c) c:fire("PLAYER_ENTERING_WORLD", false, false) end },
	{ "the world map", function(w, c) L.playerMap(w, c, true) end, function(w, c) L.playerMap(w, c, false) end },
	{ "the game's menu", game("GameMenuFrame") },
	{ "a merchant", game("MerchantFrame") },
	{ "a question of the game's", game("StaticPopup1") },
	{ "a window in the game's own place", function(_, c) c.env.GetUIPanel = function(place) return place == "left" and {} or nil end end, function(_, c) c.env.GetUIPanel = nil end },
}
for _, h in ipairs(HOLDS) do
	test("first open: waits for the first quiet moment: " .. h[1], function()
		local w = T.newWorld()
		local c = login(w)
		h[2](w, c)
		eq(opensIn(w, c, 40), nil, "not in it")
		h[3](w, c)
		eq(opensIn(w, c, 4), nil, "nor right after it")
		ok(opensIn(w, c, 12), "a few quiet seconds later it opens")
		eq(c.W.db.firstOpen, nil, "done")
		finish(w)
	end)
	test("first open: no quiet moment in the whole session, the character's next login has it, once: " .. h[1], function()
		local w = T.newWorld()
		local c = login(w)
		h[2](w, c)
		eq(opensIn(w, c, 20), nil, "not in it")
		h[3](w, c)
		w:advance(1)
		local saved = w:logout(c)
		w:advance(3)
		c = login(w, ALT, { Wuber = saved.Wuber })
		eq(opensIn(w, c, 30), nil, "never for a second character")
		c = again(w, c, ME)
		c = w:reload(c, { simple = true })
		eq(opensIn(w, c, 30), nil, "never after a /reload")
		c = again(w, c)
		ok(opensIn(w, c, 10), "the first character's next login")
		c = again(w, c)
		eq(opensIn(w, c, 30), nil, "and that was the one time")
		finish(w)
	end)
end

test("first open: in the air at the flight master's own flight", function()
	local w = T.newWorld()
	local c = login(w)
	w:openTaxiMap(c, MAP)
	w:advance(1)
	w:fly(c, 2, 60, "Tarren Mill")
	eq(opensIn(w, c, 50), nil, "not in the air")
	ok(opensIn(w, c, 30), "landed")
	finish(w)
end)

test("first open: a player who opened Wuber first needs no opening, nor does one who switched No pop-ups on", function()
	local w = T.newWorld()
	local c = login(w)
	w:advance(1)
	c.W.UI.Toggle(true)
	w:advance(1)
	c.W.UI.Toggle(false)
	w:advance(1)
	eq(opensIn(w, c, 30), nil, "closed by the player")
	eq(c.W.db.firstOpen, nil, "done")
	local d = login(w, ALT)
	d.W.db.onlyWhenOpened = true
	eq(opensIn(w, d, 30), nil, "No pop-ups")
	finish(w)
end)

-- (3.0.0) and in the window that opened stands the way to drive: every class has the Drive tab, from the first open
for _, class in ipairs({ "WARRIOR", "WARLOCK" }) do
	test("first open: the Drive tab is in the bar for a new " .. class .. ", one click opens its page, and it is there at the next login", function()
		local w = T.newWorld()
		local c = login(w, nil, nil, class)
		for _, when in ipairs({ "first open", "next login" }) do
			if when == "first open" then ok(opensIn(w, c, 10), "it opens") else c.W.UI.Toggle(true) end
			w:advance(4)
			local ui, names = c.W.UI.state, {}
			for _, tab in ipairs(ui.tabs) do if H.visible(tab.button) then names[#names + 1] = tab.name end end
			eq(#names, 4, when .. ": " .. table.concat(names, " "))
			eq(c.W.Char().driveTab, nil, "no mark is needed for it")
			for _, tab in ipairs(ui.tabs) do if tab.name == "Drive" then c:clickOn(tab.button) end end
			w:advance(1)
			eq(ui.tab, "Drive", when .. ": it opens")
			ok(c.W.Driver.ui.root:IsVisible(), "with a page on it")
			if when == "first open" then
				c = again(w, c, nil, class)
				w:advance(5)
			end
		end
		finish(w)
	end)
end
