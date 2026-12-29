-- The names of places in the language of the game (Core/PlaceNames.lua: the Spanish of Spain and of Latin America). Wuber
-- follows the game's language: there is nothing to pick but "Show Wuber in English". Names are shown only: what is sent,
-- saved or compared stays the English name. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client whose game is in `locale` (nil: English) with these saved settings
local function client(locale, saved, o)
	local w = T.newWorld()
	if locale then w:setLocale(locale) end
	local opts = { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = locale, allowMissing = not T.HAVE_UI,
		saved = saved and { Wuber = saved } or nil }
	for k, v in pairs(o or {}) do opts[k] = v end
	local c = w:addClient("Lockale", opts)
	T.settle(w)
	return c.W, w, c
end

-- the places whose official name is not the same in Spain and in Latin America: { English, esES, esMX }
local DIFFER = {
	{ "The Riverglades", "Clarofluvial", "Claros del Río" },
	{ "Zephras Isle", "Isla de Zephras", "Isla Zephras" },
	{ "Tidegear Coast", "Costa Mareanaje", "Costa Acoplamarea" },
	{ "Powderfuse Port", "Puerto Polvofusil", "Puerto Polvomecha" },
	{ "Farholde Keep", "Castillo de Farholde", "Fortaleza de Farholde" },
	{ "Tainted Foothills", "Laderas Máculas", "Laderas Maculadas" },
	{ "Excavation Site: Wetlands", "Excavación: Los Humedales", "Sitio de Excavación: Los Humedales" },
	{ "Krol'dok Stronghold", "Bastión Krol'dok", "Bastión de Krol'dok" },
	{ "The Drowned City", "La Ciudad Sumergida", "La Ciudad Anegada" },
	{ "The Hall of Thanes", "El Salón de los Feudales", "El Salón de Señores Feudales" },
}
-- one of each kind that reads the same in both
local SAME = {
	{ "Undercity", "Entrañas" }, { "Stormwind", "Ventormenta" }, { "Booty Bay", "Bahía del Botín" }, { "Crossroads", "El Cruce" },
	{ "Ashenvale", "Vallefresno" }, { "Winterspring", "Cuna del Invierno" }, { "Dire Maul", "La Masacre" },
	{ "The Deadmines", "Las Minas de la Muerte" }, { "Orgrimmar", "Orgrimmar" },
}

test("map language: every place has its name in the Spanish of Spain and of Latin America, and only ten differ", function()
	local W, w = client(nil)
	local want, differ = {}, 0
	for _, d in ipairs(DIFFER) do want[d[1]] = d end
	for _, p in ipairs(W.PLACES) do
		local es, mx = W.PlaceNames.Of(p.name, "esES"), W.PlaceNames.Of(p.name, "esMX")
		ok(type(es) == "string" and es ~= "", p.name .. " in esES")
		ok(type(mx) == "string" and mx ~= "", p.name .. " in esMX")
		if es ~= mx then
			differ = differ + 1
			ok(want[p.name], p.name .. " is one of the ten that differ")
		end
	end
	eq(differ, #DIFFER, "how many differ")
	for _, d in ipairs(DIFFER) do
		eq(W.PlaceNames.Of(d[1], "esES"), d[2], d[1] .. " in esES")
		eq(W.PlaceNames.Of(d[1], "esMX"), d[3], d[1] .. " in esMX")
	end
	eq(W.PlaceNames.Of("Undercity", "deDE"), nil, "no table for another language")
	eq(W.PlaceNames.Of("Nowhere At All", "esES"), nil, "no name for an unknown place")
	T.clean(w)
end)

test("map language: every zone of a place, every flight master and every map of the game has its Spanish name", function()
	local any, aw = client(nil)
	T.clean(aw)
	for _, loc in ipairs(any.PlaceNames.LANGUAGES) do
		local W, w = client(loc)
		local function named(name, what)
			local own = W.PlaceNames.Of(name, loc)
			ok(own, loc .. ", " .. what .. ": " .. tostring(name))
			eq(W.PlaceLabel(name), own, loc .. ", shown: " .. name)
		end
		for _, p in ipairs(W.PLACES) do if p.zone then named(p.zone, "zone") end end
		for _, n in pairs(W.TAXI.nodes) do named(n[1], "flight master") end
		for _, n in pairs(W.PlaceNames.MAPS) do named(n, "map") end
		if loc:sub(1, 2) == "es" then eq(W.PlaceLabel("Feathermoon"), "Plumaluna", "the flight master's own short name") end
		T.clean(w)
	end
end)

test("map language: a Spanish client reads place names in its own Spanish, without choosing anything", function()
	for i, loc in ipairs({ "esES", "esMX" }) do
		local W, w = client(loc)
		eq(W.Locale.Code(), loc, loc .. ": Wuber follows the game")
		for _, d in ipairs(DIFFER) do eq(W.PlaceLabel(d[1]), d[1 + i], loc .. ": " .. d[1]) end
		for _, d in ipairs(SAME) do eq(W.PlaceLabel(d[1]), d[2], loc .. ": " .. d[1]) end
		eq(W.PlaceLabel("Eastern Kingdoms"), "Reinos del Este", loc .. ": a continent")
		eq(W.PlaceLabel("Nowhere At All"), "Nowhere At All", loc .. ": an unknown name as given")
		eq(W.PlaceLabel(nil), nil, loc .. ": nil stays nil")
		eq(W.DestHere(), "Orgrimmar", loc .. ": where the player stands keeps its English identity")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

test("map language: Wuber follows the game's language, and the only choice is Show Wuber in English", function()
	local W, w = client(nil)
	eq(W.Locale.Code(), "enUS", "an English game")
	eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "English names")
	T.clean(w)
	W, w = client(nil, { language = "esES", mapLanguage = "esES" })
	eq(W.Locale.Code(), "enUS", "no saved value makes an English game Spanish")
	eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "nor its names")
	T.clean(w)
	for _, loc in ipairs({ "esES", "esMX" }) do
		W, w = client(loc, { showEnglish = true })
		eq(W.Locale.Code(), "enUS", loc .. " with Show Wuber in English: the text")
		eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "a town")
		eq(W.PlaceLabel("Ashenvale"), "Ashenvale", "a zone")
		eq(W.PlaceLabel("Vallefresno"), "Ashenvale", "a zone's text as this client says it")
		eq(W.PlaceFromWords("booty bay", true).name, "Booty Bay", "and the search is in English")
		T.clean(w)
	end
	if T.HAVE_UI then
		W, w = client("esES")
		W.UI.Toggle(true)
		w:advance(2)
		W.UI.Show("settings")
		w:advance(2)
		local controls = W.Mod("UI.Settings.Panel").st and W.Mod("UI.Settings.Panel").st.controls or W.UI.settings and W.UI.settings.controls
		ok(controls and controls.showEnglish, "Settings has the switch")
		eq(controls.language, nil, "and no list of languages")
		eq(controls.mapLanguage, nil, "nor one for the names of places")
		T.clean(w)
	end
end)

test("map language: a client in another language keeps its own names", function()
	local W, w = client("deDE")
	eq(W.PlaceLabel("The Barrens"), "Brachland", "the client's name")
	eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "a town as before")
	T.clean(w)
end)

test("map language: a Spanish reader finds a place by its Spanish name, with or without accents, and is offered nothing in English", function()
	local W, w = client("esMX")
	local function first(text) local p = W.PlaceFromWords(text, true) return p and p.name end
	for _, c in ipairs({ { "Bahía del Botín", "Booty Bay" }, { "bahia del botin", "Booty Bay" }, { "BAHÍA", "Booty Bay" }, { "bb", "Booty Bay" }, { "Clarofluvial", "The Riverglades" },
		{ "claros del rio", "The Riverglades" }, { "entranas", "Undercity" }, { "Las Mil Agujas", "Thousand Needles" }, { "uc", "Undercity" } }) do
		eq(first(c[1]), c[2], "typed: " .. c[1])
	end
	local list = W.SearchPlaces("bahia", 3)
	eq(list[1] and list[1].name, "Booty Bay", "the driver's place search, without the accent")
	list = W.SearchPlaces("Bahía", 3)
	eq(list[1] and list[1].name, "Booty Bay", "and with it")
	for _, text in ipairs({ "Booty Bay", "booty", "Undercity", "under", "crossr", "The Barrens", "Winterspring" }) do
		eq(first(text), nil, "an English name is no place in this search: " .. text)
		eq(#W.SearchPlaces(text, 3), 0, "and suggests nothing: " .. text)
	end
	eq(W.PlaceBox("Booty Bay"), "Bahía del Botín", "a chosen place fills the box in Spanish")
	T.clean(w)
end)

-- Every language names can be read in: a new one in W.PlaceNames.LANGUAGES is tested here without a change to this file.
local function languages(W)
	local out = { "enUS" }
	for _, code in ipairs(W.PlaceNames.LANGUAGES) do out[#out + 1] = code end
	return out
end
local function nameIn(W, p, code) return code == "enUS" and p.name or W.PlaceNames.Of(p.name, code) end

test("map language: a place written in any language is saved and heard as the one place, and each reader finds it in the reader's own language", function()
	local first, fw = client(nil)
	local readers = languages(first)
	T.clean(fw)
	for _, reader in ipairs(readers) do
		local W, w = client(reader)
		eq(W.Locale.Code(), reader, "the names are shown in it")
		for _, writer in ipairs(languages(W)) do
			for _, p in ipairs(W.PLACES) do
				local name = nameIn(W, p, writer)
				local plain = W.Mod("Core.Places").plainWords(name)
				for _, text in ipairs({ name, plain, plain:upper() }) do
					local what = writer .. ": " .. text
					local saved = W.ExactPlace(W.PlaceTyped(text))
					ok(saved == p, "typed by a driver, " .. what)
					if W.PlaceUsable(p) and writer:sub(1, 2) == reader:sub(1, 2) then
						ok(W.PlaceFromWords(text, true) == p, "typed by a rider, " .. what)
						ok(W.PlaceFromWords("take me to " .. text) == p, "in a sentence, " .. what)
						ok(W.SearchPlaces(text, 1)[1] == p, "in the search box, " .. what)
					end
				end
				eq(W.ValidDest(name), p.name, "heard from another copy, " .. writer)
				eq(W.ValidDest(W.CleanDest(name)), p.name, "heard without its accented letters, " .. writer)
				ok(W.SamePlace(name, p.name), "the same place, " .. writer .. ": " .. name)
			end
		end
		T.clean(w)
	end
end)

test("map language: no name is two places, and every accent in a Latin name may be left out", function()
	local W, w = client(nil)
	local plain, taken = W.Mod("Core.Places").plainWords, {}
	for _, code in ipairs(languages(W)) do
		for _, p in ipairs(W.PLACES) do
			local name = plain(nameIn(W, p, code))
			ok(taken[name] == nil or taken[name] == p, name .. " (" .. code .. ") is one place")
			taken[name] = p
			-- (a name with no plain letter at all is in another script: nothing to leave out)
			for _, other in ipairs(p.others) do
				local other = plain(other)
				ok(taken[other] == nil or taken[other] == p, other .. " (" .. code .. ") is one place")
				taken[other] = p
			end
			ok(not name:find("%a") or not name:find("[\128-\255]"), name .. " (" .. code .. "): a letter Core/Places.lua cannot fold")
		end
	end
	T.clean(w)
end)

test("map language: an English reader is offered English names only, as before", function()
	local W, w = client(nil)
	local function first(text) local p = W.PlaceFromWords(text, true) return p and p.name end
	for _, text in ipairs({ "bahia", "Bahía del Botín", "Entrañas", "entranas", "cruce", "vallefresno", "puerto" }) do
		eq(first(text), nil, "a Spanish name is no place in this search: " .. text)
		eq(#W.SearchPlaces(text, 3), 0, "and suggests nothing: " .. text)
	end
	eq(first("boot"), "Booty Bay", "English as before")
	eq(W.SearchPlaces("gad", 3)[1].name, "Gadgetzan", "in the suggestions too")
	eq(W.PlaceBox("Booty Bay"), "Booty Bay", "a chosen place fills the box in English")
	T.clean(w)
	W, w = client(nil, nil, { spot = "Stormwind", faction = "Alliance" })
	for _, text in ipairs({ "camp mojache", "camp taura", "zoram gar" }) do
		eq(W.PlaceFromWords("take me to " .. text), nil, text .. ": the Horde's town is no Alliance place with a Spanish name that starts alike")
	end
	T.clean(w)
end)

test("map language: a language added to the names file alone is shown, found and heard", function()
	-- French, as a later version may add it: its code in LANGUAGES and its name in a row
	local function french(_, path, src)
		if not path:find("PlaceNames.lua", 1, true) then return src end
		local n, m
		src, n = src:gsub('local LANGUAGES = {', 'local LANGUAGES = { "frFR",')
		src, m = src:gsub('%["Booty Bay"%] = {', '["Booty Bay"] = { frFR = "Baie-du-Butin",')
		ok(n == 1 and m == 1, "the file still has the form the document describes")
		return src
	end
	local W, w = client("frFR", nil, { rewrite = french })
	eq(W.PlaceLabel("Booty Bay"), "Baie-du-Butin", "shown")
	eq(W.PlaceLabel("Ratchet"), "Ratchet", "a name it does not have yet is the English one, never the Spanish")
	eq(W.PlaceFromWords("baie du butin", true).name, "Booty Bay", "a French reader finds it in French")
	eq(W.PlaceFromWords("bahía del botín", true), nil, "and not in Spanish")
	eq(W.PlaceFromWords("ratchet", true).name, "Ratchet", "a place without a French name yet: by its English one")
	eq(W.ValidDest("Bahía del Botín"), "Booty Bay", "what a Spanish copy sent is heard")
	T.clean(w)
	W, w = client("esMX", nil, { rewrite = french })
	eq(W.PlaceFromWords("baie du butin", true), nil, "a Spanish reader is not offered French names")
	eq(W.PlaceTyped("Baie-du-Butin"), "Booty Bay", "saved in English")
	eq(W.ValidDest("Baie-du-Butin"), "Booty Bay", "heard as Booty Bay")
	eq(W.Drive.AskedPlaces("summon to baie du butin pls")[1].name, "Booty Bay", "read in a chat line")
	T.clean(w)
end)

test("map language: a rider's chat line names a place in any language, whatever the driver reads", function()
	for _, reader in ipairs({ "enUS", "esES", "esMX" }) do
		local W, w = client(reader, nil, { class = "WARLOCK" })
		for _, c in ipairs({ { "summon to booty bay pls", "Booty Bay" }, { "summon to bahía del botín pls", "Booty Bay" },
			{ "summon to bahia del botin pls", "Booty Bay" }, { "summon to Clarofluvial", "The Riverglades" }, { "summon to claros del rio", "The Riverglades" } }) do
			local asked = W.Drive.AskedPlaces(c[1])
			eq(asked[1] and asked[1].name, c[2], reader .. ": " .. c[1])
		end
		local asked = W.Drive.AskedPlaces("lf summon to zulfarrak entrance pls")
		eq(#asked, 1, reader .. ": an English word near a Spanish name is no second place")
		eq(asked[1].name, "Zul'Farrak", reader .. ": the place asked for")
		T.clean(w)
	end
end)

test("map language: a /reload before the game knows the names file: places keep their English names and nothing breaks", function()
	local W, w = client("esES", nil, { rewrite = function(_, path, src)
		return path:find("PlaceNames.lua", 1, true) and "" or src
	end })
	eq(W.PlaceNames, nil, "the file did not load")
	eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "the English name")
	eq(W.PlaceFromWords("booty bay", true).name, "Booty Bay", "found")
	eq(W.PlaceTyped("Bahía del Botín"), "Bahía del Botín", "a name nobody knows here is any other text")
	ok(table.concat(W.MissingParts(), " "):find("Core_PlaceNames", 1, true), "and the player is told to restart the game")
	T.clean(w)
end)

test("map language: /wuber drive answers with the shown name, and the advert it writes keeps the English one", function()
	local W, w, c = client("esES", nil, { class = "WARLOCK" })
	local function said(text)
		for _, l in ipairs(c.chatLines) do if l:find(text, 1, true) then return true end end
		return false
	end
	W.SlashCommand("drive dest Booty Bay")
	eq(W.Char().dest, "Booty Bay", "the saved place is the English name")
	ok(said("Bahía del Botín"), "the answer names it in Spanish")
	local sent
	-- stub: the real one returns the advert line, or nil and why; only the place it is asked for matters here
	W.AdvertPlan = function(place) sent = place return nil, "none" end
	W.SlashCommand("drive ad")
	eq(sent, "Booty Bay", "what other players read")
	T.clean(w)
end)

test("map language: a shown name typed by a driver is saved and sent as the English one", function()
	local W, w = client("esES", nil, { class = "WARLOCK" })
	for _, typed in ipairs({ "Entrañas", "entranas", "ENTRANAS", "Undercity" }) do
		W.Drive.SetDest(typed)
		eq(W.Char().dest, "Undercity", "typed: " .. typed)
	end
	W.Drive.SetDest("My guild hall")
	eq(W.Char().dest, "My guild hall", "any other text is left alone")
	W.SlashCommand("drive dest Bahía del Botín")
	eq(W.Char().dest, "Booty Bay", "the slash command too")
	W.Drive.SetStation("entranas", false)
	eq(W.Char().stations.Undercity, false, "a station's switch is kept under the English name")
	eq(W.Char().stations.entranas, nil, "and only there")
	T.clean(w)
	W, w = client(nil)
	W.Drive.SetDest("Entrañas")
	eq(W.Char().dest, "Undercity", "names in English: a Spanish name is the place too")
	T.clean(w)
end)

test("map language: 'for' in a typed line is not the start of Forjaz", function()
	for _, loc in ipairs({ "esES", "esMX" }) do
		local W, w = client(loc, nil, { spot = "Ironforge", faction = "Alliance" })
		local p = W.PlaceFromWords("trinquete for 5g")
		eq(p and p.name, "Ratchet", loc)
		p = W.PlaceFromWords("forj", true)
		eq(p and p.name, "Ironforge", loc .. ": four letters are")
		T.clean(w)
	end
end)

if T.HAVE_UI then
	test("map language: a rider finds an English driver by the Spanish name, however its accents are typed", function()
		for _, loc in ipairs({ "esES", "esMX" }) do
			local w = T.newWorld()
			local d = T.driver(w, nil, { spot = "Booty Bay" })
			local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = loc })
			T.settle(w)
			T.goOnline(d, { price = 5000 })
			eq(d.W.Locale.Code(), "enUS", "the driver plays in English")
			c.W.UI.Toggle(true)
			w:advance(3)
			c.W.UI.Show("home")
			w:advance(3)
			local ui = c.W.Mod("UI.Kit").ui
			for _, typed in ipairs({ "Bahía del Botín", "bahia del botin", "Bahia del Botín", "bahía del botin", "BAHÍA DEL BOTÍN", "BAHIA", "bahia del b",
				"bahia del boton", "botin", "botín" }) do
				c:type(ui.screens.home.search.edit, typed, false)
				w:advance(1)
				ok(#c:findText("Anita", false, true) > 0, loc .. ": the driver is listed for " .. typed)
			end
			for _, typed in ipairs({ "Forjaz", "Booty Bay", "booty" }) do
				c:type(ui.screens.home.search.edit, typed, false)
				w:advance(1)
				eq(#c:findText("Anita", false, true), 0, "not for another place, nor for the name in another language: " .. typed)
			end
			T.clean(w)
		end
	end)

	-- every pair of game languages, both ways: the driver types the place in its own, the rider searches in its own
	for _, dl in ipairs({ "enUS", "esES", "esMX" }) do
		test("map language: a driver who plays in " .. dl .. " and types the place in it is found by riders of every language in theirs", function()
			local w = T.newWorld()
			local function locale(code) return code ~= "enUS" and code or nil end
			local d = T.driver(w, nil, { spot = "Booty Bay", locale = locale(dl) })
			local riders = {}
			for i, rl in ipairs({ "enUS", "esES", "esMX" }) do
				riders[rl] = w:addClient(({ "Lockale", "Lockbee", "Lockcee" })[i], { spot = "Orgrimmar", class = "MAGE", money = 100000,
					locale = locale(rl) })
			end
			T.settle(w)
			local typed = dl == "enUS" and "Booty Bay" or d.W.PlaceNames.Of("Booty Bay", dl)
			d.W.Drive.SetDest(typed)
			eq(d.W.Char().dest, "Booty Bay", "saved in English: " .. typed)
			T.goOnline(d, { price = 5000 })
			for rl, c in pairs(riders) do
				c.W.UI.Toggle(true)
				w:advance(3)
				c.W.UI.Show("home")
				w:advance(3)
				local _, heard = next(c.W.drivers)
				eq(heard and heard.dest, "Booty Bay", rl .. " hears the one place")
				eq(c.W.PlaceLabel(heard.dest), rl == "enUS" and "Booty Bay" or c.W.PlaceNames.Of("Booty Bay", rl), rl .. " reads it in its own language")
				local edit = c.W.Mod("UI.Kit").ui.screens.home.search.edit
				for _, text in ipairs(rl == "enUS" and { "Booty Bay", "booty" } or { "Bahía del Botín", "bahia del botin", "botin" }) do
					c:type(edit, text, false)
					w:advance(1)
					ok(#c:findText("Anita", false, true) > 0, dl .. " driver, " .. rl .. " rider: listed for " .. text)
				end
				c:type(edit, rl == "enUS" and "Ironforge" or "Forjaz", false)
				w:advance(1)
				eq(#c:findText("Anita", false, true), 0, rl .. ": not for another place")
			end
			T.clean(w)
		end)
	end

	test("map language: the world map's flight masters are named in Spanish on a Spanish client", function()
		for loc, want in pairs({ esES = "Costa Mareanaje", esMX = "Costa Acoplamarea" }) do
			local W, w, c = client(loc)
			eq(W.PlaceLabel("Tidegear Coast"), want, loc)
			local Map = W.Mod("UI.Rider.WorldMap")
			-- stub: the real one returns whether the wide window is open; the map stands in a bare frame here, with no window to unfold
			W.UI.Fold.IsUnfolded = function() return true end
			local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
			holder:SetSize(360, 544)
			holder:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 400, -100)
			Map.Build(holder, { mode = "world" })
			w:advance(1)
			local found
			for _, b in ipairs(Map.cache.maps[holder].nodes or {}) do
				if b:IsShown() then
					b:GetScript("OnEnter")(b)
					for _, line in ipairs(T.H.state[c.env.GameTooltip].tipLines or {}) do if line == "Trinquete" then found = true end end
					b:GetScript("OnLeave")(b)
				end
			end
			ok(found, loc .. ": Ratchet's flight master says Trinquete")
			T.clean(w)
		end
	end)
end

-- The rules for whoever adds a place or a language are in one document: it is linked where work starts, and what it
-- names is still there.
test("map language: AGENTS.md links the rules for names of places, and they name only files and functions that exist", function()
	local function readAll(path)
		local f = io.open(T.dir .. "/../" .. path, "rb")
		local text = f and f:read("*a")
		if f then f:close() end
		return text
	end
	local agents, doc = readAll("AGENTS.md"), readAll("docs/localisation/PLACE-NAMES.md")
	ok(agents and agents:find("docs/localisation/PLACE-NAMES.md", 1, true), "AGENTS.md points to the document")
	ok(doc, "the document is there")
	local W, w = client(nil)
	local files, names = 0, 0
	for code in doc:gmatch("`([^`\n]+)`") do
		local path = code:match("^%a[%w_/%-]*/[%w_%-]+%.%a+$")
		if path then
			files = files + 1
			ok(readAll(path), "a file the document names: " .. path)
		end
		local root, rest = code:match("^(%u+)%.([%w_%.]+)")
		if root == "W" or root == "DR" then
			local at = root == "W" and W or W.Drive
			for key in rest:gmatch("[%w_]+") do at = type(at) == "table" and at[key] or nil end
			names = names + 1
			ok(at ~= nil, "a name the document uses: " .. root .. "." .. rest)
		end
	end
	ok(files >= 8 and names >= 12, "the document names files and functions (" .. files .. ", " .. names .. ")")
	T.clean(w)
end)
