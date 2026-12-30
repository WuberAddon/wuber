-- Version 3: every /wuber command answers as in 2.9: the words it prints, what it switches, the page it opens. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function start(make, who)
	local w = T.newWorld()
	local c = make(w, who)
	T.settle(w)
	local W = c.W
	local said, real = {}, W.Print
	W.Print = function(text, ...) said[#said + 1] = tostring(text) return real(text, ...) end
	-- what one command prints (joined by " / "), the colour codes taken out
	local function run(line)
		for i = #said, 1, -1 do said[i] = nil end
		c:slash(line)
		return (table.concat(said, " / "):gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", ""))
	end
	return w, c, W, W.UI, run
end

local function answers(run, list)
	for _, e in ipairs(list) do
		local got = run(e[1])
		if e.part then ok(got:find(e[2], 1, true), e[1] .. ": " .. got) else eq(got, e[2], e[1]) end
	end
end

test("v3 commands: the switches say what they are now, and change nothing else", function()
	local w, _, W, _, run = start(T.rider)
	answers(run, {
		{ "/wuber map", "Drivers on the world map: off." }, { "/wuber map", "Drivers on the world map: on." },
		{ "/wuber minimap", "Minimap button: off." }, { "/wuber minimap", "Minimap button: on." },
		{ "/wuber updates", "Update notes: on." }, { "/wuber updates off", "Update notes: off." }, { "/wuber updates on", "Update notes: on." },
		{ "/wuber fx off", "Effects: off." }, { "/wuber fx light", "Effects: light." }, { "/wuber fx", "Effects: light." },
		{ "/wuber fx on", "Effects: full." }, { "/wuber fx full", "Effects: full." }, { "/wuber fx much", "Use /wuber fx off, light or on." },
		{ "/wuber advanced", "Advanced mode: off." }, { "/wuber advanced", "Advanced mode: on." },
		{ "/wuber theme cb on", "Colourblind colours: on." }, { "/wuber theme cb off", "Colourblind colours: off." },
		{ "/wuber theme particles low", "Particles: low." }, { "/wuber theme particles", "Particles: low (use off, low, medium, or high)." },
		{ "/wuber theme list", "Theme: ", part = true }, { "/wuber theme list", "Skins: ", part = true },
		{ "/wuber theme nothing", "Use /wuber theme <id|list|test|setup|cb on|off|particles off|low|medium|high>." },
		{ "/wuber xmas on", "Christmas hat preview: on." }, { "/wuber xmas off", "Christmas hat preview: off." },
	})
	eq(W.db.fx, "full") eq(W.db.mapPins, true)
	W.UI.Toggle(true)
	w:advance(3)
	eq(run("/wuber tips"), "", "a tip shows: nothing to say") -- (3.0.0: a tip comes only when it is asked for: there is nothing to turn off)
	eq(H.visible(W.Mod("UI.Tips").Card()), true, "it is there")
	T.clean(w)
end)

test("v3 commands: price, ping, status, mem, test and why", function()
	local w, _, W, _, run = start(T.rider)
	W.Char().price = 10000
	w:advance(60) -- (the login's own question to the drivers is over)
	answers(run, {
		{ "/wuber price", "Your price is " .. W.Money(10000) .. ". Change it with /wuber price 2g." },
		{ "/wuber price abc", "That isn't a price. Try /wuber price 1g or /wuber price 1g 50s." },
		{ "/wuber price 1c", "The lowest fare on Wuber is " .. W.Money(W.MIN_PRICE) .. ". A driver's time is worth it." },
		{ "/wuber price 99999g", "The highest fare on Wuber is " .. W.Money(99999999) .. "." },
		{ "/wuber price 1g 60s", "Your price is now " .. W.Money(16000) .. "." },
		{ "/wuber ping", "Drivers have been asked to check in." },
		{ "/wuber ping", " s before asking again.", part = true },
		{ "/wuber status", "version " .. W.VERSION .. ".", part = true }, { "/wuber status", "Driving: offline.", part = true },
		{ "/wuber status", "Messages: ", part = true },
		{ "/wuber mem", "emory", part = true },
		{ "/wuber test", "checks", part = true },
	})
	eq(W.Char().price, 16000)
	local why = run("/wuber why")
	ok(why == "Nothing is hidden right now." or why:find("^Hidden right now, and why: / "), "why: " .. why)
	T.clean(w)
end)

test("v3 commands: the sheets, the pages, a place, and words that are none", function()
	local w, _, W, UI, run = start(T.rider)
	local shown, real = {}, UI.Show
	UI.Show = function(screen, what, ...) shown[#shown + 1] = screen .. " " .. tostring(what) return real(screen, what, ...) end
	eq(run("/wuber"), "") ok(UI.IsShown(), "/wuber opens it")
	eq(run("/ride"), "") w:advance(2) ok(not UI.IsShown(), "/ride closes it")
	for _, line in ipairs({ "/wuber help", "/wuber settings", "/wuber options" }) do
		shown = {}
		run(line)
		eq(shown[1], "settings nil", line)
	end
	shown = {}
	run("/wuber ratchet") eq(shown[1], "place Ratchet")
	shown = {}
	run("/ride take me to booty bay") eq(shown[1], "place Booty Bay")
	shown = {}
	run("/wuber tanaris") eq(shown[1], "book nil", "a zone: Where to?")
	shown = {}
	run("/wuber blah blah") eq(shown[1], "book nil", "no place: Where to? with the words in it")
	eq(W.ride, nil, "nothing was asked for")
	run("/wuber bug") ok(UI.Bug.Shown(), "bug")
	run("/wuber improve") ok(UI.Bug.ImproveShown(), "improve")
	eq(run("/wuber improve clear"), "Cleared the unsure-requests list.")
	run("/wuber netreport") ok(UI.Bug.NetReportShown(), "netreport")
	run("/wuber theme setup") ok(UI.QuickSetup.IsShown(), "theme setup")
	eq(#w.errors, 0, tostring(w.errors[1])) eq(W.lastError, nil)
	T.clean(w)
end)

test("v3 commands: driving: on, off and the words that go to the driver's own commands", function()
	local w, _, W, UI, run = start(T.driver, T.ANITA)
	run("/wuber drive on") w:advance(1)
	ok(W.DriverBeacon(), "on: riders can see her")
	run("/wuber drive off") w:advance(1)
	ok(not W.DriverBeacon(), "off")
	local got, real = nil, W.Drive.Command
	W.Drive.Command = function(rest) got = rest return real(rest) end
	run("/wuber drive list") eq(got, "list")
	run("/wuber drive") w:advance(1)
	ok(UI.IsShown() and UI.state.tab == "Drive", "alone it opens Drive")
	T.clean(w)
end)

test("v3 commands: a part that did not load is told, never an error", function()
	local w, _, W, UI, run = start(T.rider)
	local bug, setup, picker = UI.Bug, UI.QuickSetup, UI.ThemePicker
	UI.Bug, UI.QuickSetup, UI.ThemePicker = nil, nil, nil
	answers(run, {
		{ "/wuber bug", "The bug report isn't loaded. Restart the game to finish updating Wuber." },
		{ "/wuber improve", "The bug report isn't loaded. Restart the game to finish updating Wuber." },
		{ "/wuber netreport", "The bug report isn't loaded. Restart the game to finish updating Wuber." },
		{ "/wuber theme setup", "Quick setup isn't loaded. Restart the game to finish updating Wuber." },
		{ "/wuber theme test", "Theme preview isn't loaded. Restart the game to finish updating Wuber." },
	})
	UI.Bug, UI.QuickSetup, UI.ThemePicker = bug, setup, picker
	eq(#w.errors, 0, tostring(w.errors[1])) eq(W.lastError, nil)
	T.clean(w)
end)
