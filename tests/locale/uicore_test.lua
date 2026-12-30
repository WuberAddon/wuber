-- Localisation of the top-level UI, Core, Theme and FX texts: a German client (fake game opts.locale = "deDE")
-- with a German language file reads them in German, at load (data tables) and on screen (chat lines, toasts);
-- an English client reads the same English as before. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a German language file in place of Wuber/Locales/deDE.lua (the shipped one is not translated yet)
local PACK = table.concat({
	"local _, W = ...",
	"W.LocalePacks = W.LocalePacks or {}",
	"W.LocalePacks.deDE = function(L)",
	'L["First Ride"] = "Erste Fahrt"',
	'L["Take your first ride."] = "Mach deine erste Fahrt."',
	'L["Bronze"] = "Bronzen"',
	'L["New rider"] = "Neuer Fahrgast"',
	'L["Classic"] = "Klassisch"',
	'L["just now"] = "gerade eben"',
	'L["January"] = "Januar"',
	'L["No tip now: try again out of combat."] = "Jetzt kein Tipp: versuch es nach dem Kampf."',
	'L["Pioneer"] = "Pionier"',
	'L["Wide"] = "Breit"',
	'L["What\'s new in Wuber 2.4"] = "Neu in Wuber 2.4"',
	'L["Reduce motion now stops the arcane effects at once."] = "Weniger Bewegung stoppt die Arkan-Effekte sofort."',
	'L["Ride"] = "Fahrt"',
	'L["Trips"] = "Fahrten"',
	'L["Drive"] = "Fahren"',
	'L["Clickers"] = "Klicker"',
	"end",
}, "\n")

local function client(locale)
	local w = T.newWorld()
	local c = w:addClient("Lingo", { spot = "Orgrimmar", class = "MAGE", locale = locale, languageOn = locale ~= nil,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return PACK end
			return text
		end })
	return c.W, w, c
end

local function said(c, text)
	for _, line in ipairs(c.chatLines) do if line:find(text, 1, true) then return true end end
	return false
end

test("locale ui-core: a German client reads milestones, levels, themes, months and times in German", function()
	local W, w = client("deDE")
	eq(W.Locale.Code(), "deDE", "the German pack is in")
	eq(W.MILESTONES[1].name, "Erste Fahrt", "milestone name (Core/Stats.lua)")
	eq(W.MILESTONES[1].desc, "Mach deine erste Fahrt.", "milestone text")
	eq(W.TierName(1), "Bronzen", "rider level name")
	eq(W.TierName(0), "Neuer Fahrgast", "no level yet")
	eq(W.Theme.THEMES.classic.name, "Klassisch", "theme name (Theme/Tokens.lua)")
	eq(W.Ago(5), "gerade eben", "a moment ago (Core/Runtime.lua)")
	eq(W.Mod("Core.Wrapped").MonthName(1), "Januar", "month name (Core/Wrapped.lua)")
	eq(W.Theme.PIONEER.rider.word, "Pionier", "pioneer word (Theme/Widgets.lua)")
	T.clean(w)
end)

test("locale ui-core: a German client's /wuber tips answers in German (UI/Commands.lua)", function()
	local W, w, c = client("deDE")
	w:enterCombat(c) -- (3.0.0: it brings a tip, and says in the chat why none comes)
	c:slash("/wuber tips")
	ok(said(c, "Jetzt kein Tipp: versuch es nach dem Kampf."), "German chat line: " .. table.concat(c.chatLines, " | "))
	ok(not said(c, "No tip now"), "no English line")
	T.clean(w)
end)

test("locale ui-core: an English client reads the same English as before", function()
	local W, w, c = client(nil)
	eq(W.Locale.Code(), "enUS", "English")
	eq(W.MILESTONES[1].name, "First Ride", "milestone name")
	eq(W.TierName(1), "Bronze", "rider level name")
	eq(W.TierName(0), "New rider", "no level yet")
	eq(W.Theme.THEMES.classic.name, "Classic", "theme name")
	eq(W.Ago(5), "just now", "a moment ago")
	w:enterCombat(c)
	c:slash("/wuber tips")
	ok(said(c, "No tip now: try again out of combat."), "English chat line: " .. table.concat(c.chatLines, " | "))
	T.clean(w)
end)

-- UI/Window.lua tabButton: the label drawn on each tab (and its tip's title) reads W.L[name]; the tab's name stays its
-- English id (UI.SelectTab, TAB_TIPS, the saved tab)
local function tabLabels(W, w)
	W.UI.Toggle(true)
	w:advance(3)
	local out = {}
	for _, tab in ipairs(W.UI.state.tabs) do out[tab.name] = tab.button.label:GetText() end
	return out
end

test("locale ui-core: a German client's tab bar reads Fahrt, Fahrten, Fahren and Eats; the tabs keep their English ids (UI/Window.lua)", function()
	local W, w = client("deDE")
	local labels = tabLabels(W, w)
	eq(labels.Ride, "Fahrt", "Ride tab label")
	eq(labels.Trips, "Fahrten", "Trips tab label")
	eq(labels.Drive, "Fahren", "Drive tab label")
	eq(labels.Eats, "Eats", "the Eats tab: of Wuber Eats, a name")
	eq(labels.Clickers, nil, "no Clickers tab")
	W.UI.SelectTab("Trips")
	eq(W.UI.state.tab, "Trips", "the tab is still chosen by its English id")
	T.clean(w)
end)

test("locale ui-core: an English client's tab bar reads Ride, Trips, Drive and Eats (UI/Window.lua)", function()
	local W, w = client(nil)
	local labels = tabLabels(W, w)
	eq(labels.Ride, "Ride", "Ride tab label")
	eq(labels.Trips, "Trips", "Trips tab label")
	eq(labels.Drive, "Drive", "Drive tab label")
	eq(labels.Eats, "Eats", "Eats tab label")
	T.clean(w)
end)
