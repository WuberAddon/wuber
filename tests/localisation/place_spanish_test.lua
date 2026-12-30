-- Spanish clients (esES and esMX): towns and dungeons are shown by the name the game itself has for them, as cities and zones are, and
-- the names may be typed without their accents ("bahia del botin"). What is saved and sent stays the English name.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a name without the accents of Spanish
local PLAIN = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
	["Á"] = "A", ["É"] = "E", ["Í"] = "I", ["Ó"] = "O", ["Ú"] = "U", ["Ñ"] = "N" }
local function plain(name, max) return (name:gsub("\195[\128-\191]", PLAIN, max)) end

local function client(locale, saved, o)
	local w = T.newWorld()
	w:setLocale(locale)
	local opts = { spot = "Orgrimmar", class = "WARLOCK", money = 100000, locale = locale, saved = saved and { Wuber = saved } or nil }
	for k, v in pairs(o or {}) do opts[k] = v end
	local c = w:addClient("Lockale", opts)
	T.settle(w)
	return c.W, w, c
end

-- { English, esES, esMX }: towns by their area, dungeons by their inside; the last two are not the same in Spain and in Latin America
local SHOWN = {
	{ "Booty Bay", "Bahía del Botín", "Bahía del Botín" }, { "Ratchet", "Trinquete", "Trinquete" },
	{ "Crossroads", "El Cruce", "El Cruce" }, { "The Deadmines", "Las Minas de la Muerte", "Las Minas de la Muerte" },
	{ "Undercity", "Entrañas", "Entrañas" }, { "Ashenvale", "Vallefresno", "Vallefresno" },
	{ "Farholde Keep", "Castillo de Farholde", "Fortaleza de Farholde" },
}

test("spanish places: towns and dungeons are shown by the game's own name, in the Spanish of each client", function()
	for i, loc in ipairs({ "esES", "esMX" }) do
		local W, w = client(loc)
		for _, s in ipairs(SHOWN) do eq(W.PlaceLabel(s[1]), s[1 + i], loc .. ": " .. s[1]) end
		local taken = {}
		for _, p in ipairs(W.PLACES) do
			local label = W.PlaceLabel(p.name)
			ok(not taken[label], loc .. ": " .. label .. " is shown for " .. p.name .. " and " .. tostring(taken[label]))
			taken[label] = p.name
			eq(W.ExactPlace(label), p, loc .. ": the name shown is read as the same place: " .. label)
		end
		eq(W.PlaceLabel("My guild hall"), "My guild hall", loc .. ": any other text as it is")
		eq(W.PlaceLabel(nil), nil, loc .. ": nil stays nil")
		T.clean(w)
	end
end)

test("spanish places: Show Wuber in English, an English game and another language keep the names they had", function()
	local W, w = client("esES", { showEnglish = true })
	eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "a town")
	eq(W.PlaceLabel("Ashenvale"), "Ashenvale", "a zone")
	T.clean(w)
	for _, loc in ipairs({ "enUS", "deDE" }) do
		W, w = client(loc)
		eq(W.PlaceLabel("Booty Bay"), "Booty Bay", loc)
		T.clean(w)
	end
end)

test("spanish places: a game that does not answer leaves the English name", function()
	local W, w, c = client("esES", nil, { rewrite = function(_, path, src)
		return path:find("Core/Places.lua", 1, true) and src:gsub("CM%.GetAreaInfo", "nil") or src
	end })
	eq(W.PlaceLabel("Booty Bay"), "Booty Bay", "no name for the area")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("spanish places: every name is found with all, some or none of its accents and capitals", function()
	for _, loc in ipairs({ "esES", "esMX" }) do
		local W, w = client(loc)
		local accents = 0
		for _, p in ipairs(W.PLACES) do
			local name = W.PlaceLabel(p.name)
			local bare = plain(name)
			ok(not bare:find("[\128-\255]"), loc .. ": a letter that is not folded in " .. bare)
			if bare ~= name then accents = accents + 1 end
			-- (some: the first accent gone, the others kept)
			local some = plain(name, 1)
			for _, text in ipairs({ name, bare, bare:upper(), some }) do
				eq(W.FindPlace(text), p, loc .. ": looked up, " .. text)
				if W.PlaceUsable(p) then
					eq(W.PlaceFromWords(text, true), p, loc .. ": Where to?, " .. text)
					eq(W.SearchPlaces(text, 3)[1], p, loc .. ": the driver's search, " .. text)
				end
			end
		end
		ok(accents > 15, loc .. ": names with accents were among them: " .. accents)
		eq((W.SearchPlaces("botin", 3)[1] or {}).name, "Booty Bay", loc .. ": a part of a name")
		eq((W.PlaceFromWords("bahia", true) or {}).name, "Booty Bay", loc .. ": its first letters")
		eq((W.PlaceFromWords("llevame a bahia del botin") or {}).name, "Booty Bay", loc .. ": in a line")
		eq((W.PlaceFromWords("booty bay", true) or {}).name, "Booty Bay", loc .. ": the English name is still read")
		T.clean(w)
	end
end)

test("spanish places: /wuber drive answers with the Spanish name, and the advert it writes is asked for with the English one", function()
	local W, w, c = client("esES")
	local function said(text)
		for _, l in ipairs(c.chatLines) do if l:find(text, 1, true) then return true end end
		return false
	end
	W.SlashCommand("drive dest Booty Bay")
	ok(said("Bahía del Botín"), "the answer names it in Spanish")
	ok(not said("Booty Bay"), "and not in English")
	local sent
	-- stub: the real one returns the advert line, or nil and why; only the place it is asked for matters here
	W.AdvertPlan = function(place) sent = place return nil, "none" end
	W.SlashCommand("drive ad")
	eq(sent, "Booty Bay", "what other players read")
	T.clean(w)
end)

if T.HAVE_UI then
	test("spanish places: the month's slides name the places in Spanish", function()
		local W, w = client("esMX")
		local words = {}
		for _, s in ipairs(W.Mod("UI.Rider.Wrapped").Slides({ rides = 4, places = 2, topPlace = "Booty Bay", longestHop = { from = "Ratchet", to = "Crossroads" },
			newPlaces = { "The Deadmines", "Undercity" } })) do words[#words + 1] = table.concat(s.lines, " / ") end
		words = table.concat(words, " / ")
		for _, name in ipairs({ "Bahía del Botín", "Trinquete", "El Cruce", "Las Minas de la Muerte, Entrañas" }) do ok(words:find(name, 1, true), name .. " in: " .. words) end
		T.clean(w)
	end)

	test("spanish places: a rider types bahia del botin, finds the driver who plays in English, and reads the place in Spanish", function()
		for _, loc in ipairs({ "esES", "esMX" }) do
			local w = T.newWorld()
			local d = T.driver(w, nil, { spot = "Booty Bay" })
			w:setLocale(loc) -- (for the clients that come after it)
			local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = loc })
			T.settle(w)
			T.goOnline(d, { price = 5000 })
			c.W.UI.Toggle(true)
			w:advance(3)
			c.W.UI.Show("home")
			w:advance(3)
			local edit = c.W.Mod("UI.Kit").ui.screens.home.search.edit
			for _, text in ipairs({ "bahia del botin", "Bahía del Botín", "Bahia del Botín", "BAHIA" }) do
				c:type(edit, text, false)
				w:advance(1)
				ok(#c:findText("Anita", false, true) > 0, loc .. ": the driver is listed for " .. text)
				ok(#c:findText("Bahía del Botín", false, true) > 0, loc .. ": in Spanish, for " .. text)
				eq(#c:findText("Booty Bay", false, true), 0, loc .. ": and nowhere in English, for " .. text)
			end
			c:type(edit, "forjaz", false)
			w:advance(1)
			eq(#c:findText("Anita", false, true), 0, loc .. ": not for another place")
			T.clean(w)
		end
	end)

	test("spanish places: a Spanish driver who types the place without accents is heard at it by an English rider", function()
		for _, loc in ipairs({ "esES", "esMX" }) do
			local w = T.newWorld()
			w:setLocale(loc)
			local d = T.driver(w, nil, { spot = "Booty Bay", locale = loc })
			w:setLocale("enUS")
			local r = w:addClient("Riderella", { spot = "Orgrimmar", class = "MAGE", money = 100000 })
			T.settle(w)
			d.W.Drive.SetDest("bahia del botin")
			T.goOnline(d, { price = 5000 })
			w:advance(5)
			local _, heard = next(r.W.drivers)
			eq(heard and r.W.PlaceLabel(heard.dest), "Booty Bay", loc)
			T.clean(w)
		end
	end)
end
