-- Wave 4, coreui group: W.PlaceLabel, the text to show for a place name in the client's language.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- on = the saved test switch; a German taken off the gate (languageOff) is the "gate shut" case
local function german(w, on)
	w:setLocale("deDE")
	return w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE",
		languageOff = not on and "deDE" or nil,
		allowMissing = not T.HAVE_UI,
		saved = on and { Wuber = { languageTest = true } } or nil,
		prepare = function(env) env.GetLocale = function() return "deDE" end end })
end

test("locale k4 coreui: PlaceLabel on an English client returns its argument untouched", function()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI })
	T.settle(w)
	local W = c.W
	for _, p in ipairs(W.PLACES) do eq(W.PlaceLabel(p.name), p.name, "English " .. p.name) end
	eq(W.PlaceLabel("Nowhere At All"), "Nowhere At All", "unknown name")
	eq(W.PlaceLabel(nil), nil, "nil stays nil")
	T.clean(w)
end)

test("locale k4 coreui: PlaceLabel in German gives the client's map name for a city or zone, English for a town", function()
	local w = T.newWorld()
	local c = german(w, true)
	T.settle(w)
	local W = c.W
	eq(W.Locale.Code(), "deDE", "German shown")
	local info = c.env.C_Map.GetMapInfo(1453)
	ok(info and info.name, "the fake client knows the map")
	eq(W.PlaceLabel("Stormwind"), info.name, "a city shows the client's name")
	local zone
	for _, p in ipairs(W.PLACES) do
		local i = p.kind == "zone" and p.mapID and c.env.C_Map.GetMapInfo(p.mapID)
		if i and i.name ~= p.name then zone = p break end
	end
	ok(zone, "a zone whose German name differs")
	eq(W.PlaceLabel(zone.name), c.env.C_Map.GetMapInfo(zone.mapID).name, "a zone shows the client's name")
	eq(W.PlaceLabel(zone), c.env.C_Map.GetMapInfo(zone.mapID).name, "an entry works too")
	eq(W.PlaceLabel("Ratchet"), "Ratchet", "a town stays English")
	eq(W.PlaceLabel("Nowhere At All"), "Nowhere At All", "unknown name")
	eq(W.PlaceLabel(nil), nil, "nil stays nil")
	T.clean(w)
end)

test("locale k4 coreui: PlaceLabel with the gate shut returns English", function()
	local w = T.newWorld()
	local c = german(w, false)
	T.settle(w)
	local W = c.W
	eq(W.Locale.Code(), "enUS", "gate shut")
	for _, p in ipairs(W.PLACES) do eq(W.PlaceLabel(p.name), p.name, "gate shut " .. p.name) end
	T.clean(w)
end)

local function chatHas(c, text)
	for _, line in ipairs(c.chatLines or {}) do
		if tostring(line):find(text, 1, true) then return true end
	end
	return false
end

local function statusWith(locale)
	local w = T.newWorld()
	if locale then w:setLocale(locale) end
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = locale,
		languageOn = locale ~= nil, allowMissing = not T.HAVE_UI })
	T.settle(w)
	return w, c
end

test("locale k4 coreui: the /wuber status ride line shows the client's zone name, the ride keeps the English one", function()
	local w, c = statusWith("deDE")
	local W = c.W
	W.ride = { state = "summoning", dest = "Thousand Needles", driver = "Dan" }
	c:slash("/wuber status")
	ok(chatHas(c, "Tausend Nadeln"), "German zone name on the line: " .. table.concat(c.chatLines or {}, " | "))
	ok(not chatHas(c, "Thousand Needles"), "no English zone name on the line")
	eq(W.ride.dest, "Thousand Needles", "the ride still holds the English name (what is sent and saved)")
	T.clean(w)
	local w2, c2 = statusWith(nil)
	c2.W.ride = { state = "summoning", dest = "Thousand Needles", driver = "Dan" }
	c2:slash("/wuber status")
	ok(chatHas(c2, "Thousand Needles"), "English client: the English name")
	T.clean(w2)
end)

test("locale k4 coreui: T.GrowPill widens a pill for a long word in German, an English pill keeps its width", function()
	local w, c = statusWith("deDE")
	local T1 = c.W.Theme
	local long = T1.Pill(UIParent or c.env.UIParent, "Rückgängig", "dark", 66, 28)
	T1.GrowPill(long)
	ok(long:GetWidth() > 66, "the German word holds: " .. tostring(long:GetWidth()))
	local short = T1.Pill(c.env.UIParent, "Undo", "dark", 66, 28)
	T1.GrowPill(short)
	eq(short:GetWidth(), 66, "a short English word: the width it was given")
	T.clean(w)
end)

-- (k5) the count by characters is only for a client that shows a language: on an English client a text typed in Chinese is
-- counted as it always was (one word, one line), so no paragraph there changes its height
test("locale k4 coreui: a Chinese paragraph is counted in lines by its characters where a language is shown, as before in English", function()
	local chinese = string.rep("复制这些内容", 12)
	local w, c = statusWith("zhCN")
	local T1 = c.W.Theme
	eq(c.W.Locale.Active(), true, "a language is shown")
	ok(T1.ParaLines(chinese, "sub", "regular", 120) > 1, "Chinese text without spaces wraps")
	T.clean(w)
	local w2, c2 = statusWith(nil)
	local T2 = c2.W.Theme
	eq(T2.ParaLines(chinese, "sub", "regular", 120), 1, "English client: the same text is one line, as before")
	eq(T2.ParaLines("a short line", "sub", "regular", 300), 1, "English one line")
	T.clean(w2)
end)
