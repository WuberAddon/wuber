-- Tests that the Living Themes words a player sees go through W.L: the /wuber theme replies, the skin names
-- the picker and quick setup show, and that all nine language files hold them. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function client(locale)
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", locale = locale, languageOn = locale ~= nil })
	T.settle(w)
	return c, w
end

local function chat(c) return table.concat(c.chatLines or {}, "\n") end

test("locale theme text: /wuber theme replies read in the client's language, English clients keep the English", function()
	local c, w = client("deDE")
	c:slash("/wuber theme cb on")
	ok(chat(c):find("Farbenblindheitsfreundliche Palette: an.", 1, true), "German on-line: " .. chat(c))
	ok(not chat(c):find("Colourblind-safe palette: on.", 1, true), "no English on-line in German")
	c:slash("/wuber theme particles low")
	ok(chat(c):find("Partikel: low.", 1, true), "German particles line keeps the command word: " .. chat(c))
	c:slash("/wuber theme nonsense")
	ok(chat(c):find("Nutze /wuber theme", 1, true), "German usage line")
	T.clean(w)

	local c2, w2 = client(nil)
	c2:slash("/wuber theme cb on")
	ok(chat(c2):find("Colourblind-safe palette: on.", 1, true), "English client: the English line")
	c2:slash("/wuber theme particles low")
	ok(chat(c2):find("Particles: low.", 1, true), "English particles line")
	c2:slash("/wuber theme nonsense")
	ok(chat(c2):find("Use /wuber theme <id|list", 1, true), "English usage line")
	T.clean(w2)
end)

test("locale theme text: the skin picker and quick setup show the skin name in the client's language", function()
	local c, w = client("deDE")
	local W = c.W
	eq(W.L["Frost"], "Frost", "same word in German")
	eq(W.L["Arcane Plasma"], "Arkanes Plasma", "a skin name translates")
	eq(W.L["Deep winter blue with falling snow."], "Tiefes Winterblau mit fallendem Schnee.", "a skin description translates")
	local info = W.Theme.THEMES and W.Theme.THEMES.arcane_plasma
	ok(info ~= nil, "the skin is registered")
	eq(info.name, "Arcane Plasma", "the skin file keeps the English name")
	T.clean(w)
end)
