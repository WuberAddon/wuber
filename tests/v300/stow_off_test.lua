-- Stowaways goes off while one of its pages is there: Settings stays open, a shut window stays shut, and Home stands in the page's place.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

local PAGES = {
	stow = function(S) return S.OpenShelf() end,
	stowList = function(S) return S.OpenList("s1") end,
	stowGame = function(S) return S.OpenStage({ id = "c1", creature = "s1", rarity = "common", place = "The Barrens", kind = "zone" }, S.Day(S.Now())) end,
}
for _, id in ipairs({ "stow", "stowList", "stowGame" }) do
	test("v300 stow off: " .. id .. " behind Settings, in a shut window, and in sight", function()
		local w, c, S = L.load()
		local UI = c.W.UI
		ok(PAGES[id](S), "opened") w:advance(1)
		eq(UI.state.screen, id, "control")
		UI.OpenSettings() w:advance(1)
		S.SetOn(false) w:advance(1)
		ok(UI.SettingsShown(), "Settings stays")
		UI.CloseSettings() w:advance(1.5)
		eq(UI.state.screen, "home") ok(c.W.UI.state.screens.home.frame:IsVisible(), "Home is there")
		S.SetOn(true) ok(PAGES[id](S), "opened again") w:advance(1)
		UI.Toggle(false) w:advance(1)
		S.SetOn(false) w:advance(1)
		ok(not UI.IsShown(), "a shut window stays shut")
		UI.Toggle(true) w:advance(1.5)
		eq(UI.state.screen, "home")
		S.SetOn(true) ok(PAGES[id](S), "once more") w:advance(1)
		S.SetOn(false) w:advance(1)
		eq(UI.state.screen, "home", "in sight: Home at once") ok(UI.IsShown(), "and the window stays")
		T.clean(w)
	end)
end

test("v300 stow off: after three errors its page makes room for Home too", function()
	local w, c, S = L.load()
	ok(S.OpenShelf(), "the page") w:advance(1)
	local log = c.W.Error
	c.W.Error = function() end
	for _ = 1, 3 do S.Safe("test", function() error("x") end) end
	c.W.Error = log
	eq(S.State(), "broken", "control: off for this session")
	w:advance(1)
	eq(c.W.UI.state.screen, "home")
	c.W.lastError = nil
	T.clean(w)
end)

test("v300 stow off: the Passenger list, open already, shows another one that is asked for", function()
	local w, c, S = L.load()
	ok(S.OpenList("s1"), "the list") w:advance(1)
	ok(S.OpenList("s2"), "another") w:advance(1)
	local d = c.W.Mod("UI.Stow.List").Data("s2", {})
	eq(d.hero.id, "s2", "control")
	ok(L.sees(c, d.hero.text), "what is known of it is on the page: " .. d.hero.text)
	T.clean(w)
end)

test("v300 stow off: a wrong rune sounds once", function()
	local w, c, S = L.load()
	local s = L.stage(w, c, S, "s4")
	for _ = 1, 400 do if s.game.phase == "listen" then break end w:advance(0.05) end
	eq(s.game.phase, "listen", "control")
	local heard, real = {}, c.W.Sound
	c.W.Sound = function(name, ...) heard[#heard + 1] = tostring(name) return real(name, ...) end
	L.click(c, s.runes[s.game.sequence[1] % 4 + 1])
	c.W.Sound = real
	eq(s.game.phase, "wait", "control: the wrong one")
	ok(heard[1], "control: a sound")
	for i = 2, #heard do ok(heard[i] ~= heard[1], "twice in one moment: " .. table.concat(heard, " ")) end
	T.clean(w)
end)
