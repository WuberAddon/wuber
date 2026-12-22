-- Tests of W.PlaceFromWords (the matcher behind "/wuber <place>" and the "Where to?" box), and of that command.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local ANA = T.ANA

-- A character of the game's faction "Horde", "Alliance" or "Neutral" (no side yet). W.Faction is not stubbed: the addon
-- reads UnitFactionGroup itself and makes "H", "A" or "" of it.
local function sided(faction)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = faction })
	T.settle(w)
	eq(r.W.Faction(), ({ Horde = "H", Alliance = "A", Neutral = "" })[faction], faction .. ": the addon's own faction")
	return w, r, r.W
end

-- what a line gives: a place's name, "ask" (two or more fit), or "none"
local function gives(W, line)
	local p, choices = W.PlaceFromWords(line)
	if p then return p.name end
	return #choices > 0 and "ask" or "none"
end

local function table_(W, rows)
	for _, row in ipairs(rows) do eq(gives(W, row[1]), row[2], ("%q"):format(row[1])) end
end

test("place words: Horde lines, short forms, typos, lead-in words and ties", function()
	local w, _, W = sided("Horde")
	table_(W, {
		{ "tanaris", "Tanaris" }, { "TANARIS", "Tanaris" }, { "gadget", "Gadgetzan" }, { "gadgetzan", "Gadgetzan" },
		{ "gadgetzen", "Gadgetzan" }, { "gadgetzam", "Gadgetzan" }, { "uc", "Undercity" }, { "org", "Orgrimmar" },
		{ "tb", "Thunder Bluff" }, { "thunder", "Thunder Bluff" }, { "booty", "Booty Bay" }, { "bb", "Booty Bay" },
		{ "booty bay", "Booty Bay" }, { "take me to booty bay please", "Booty Bay" },
		{ "hey wuber summon me to uc", "Undercity" }, { "i want a ride to winterspirng", "Winterspring" },
		{ "lights hope", "Light's Hope Chapel" }, { "Light's Hope", "Light's Hope Chapel" }, { "mara", "Maraudon" },
		{ "the barrens", "The Barrens" }, { "crossraods", "Crossroads" },
		{ "zul", "ask" }, { "sil", "ask" }, { "tanaris or feralas", "ask" }, { "tanaris or booty bay", "Booty Bay" },
		{ "sw", "none" }, { "stormwind", "none" }, { "if", "none" }, { "theramore", "none" }, { "southshore", "none" },
		{ "darn", "none" }, { "xyzzy", "none" }, { "take me to", "none" }, { "", "none" }, { "|||", "none" },
		{ "gadgt", "Gadgetzan" }, { "gadg", "Gadgetzan" }, { "gdgt", "none" },
	})
	T.clean(w)
end)

test("place words: Alliance gets its own places and the neutral ones", function()
	local w, _, W = sided("Alliance")
	table_(W, {
		{ "sw", "Stormwind" }, { "if", "Ironforge" }, { "darn", "Darnassus" }, { "theramore", "Theramore" },
		{ "menethil", "Menethil Harbor" }, { "booty", "Booty Bay" }, { "gadget", "Gadgetzan" }, { "tanaris", "Tanaris" },
		{ "uc", "none" }, { "org", "none" }, { "crossroads", "none" }, { "tarren mill", "none" },
	})
	T.clean(w)
end)

test("place words: a character with no side yet is offered every place", function()
	local w, _, W = sided("Neutral")
	table_(W, {
		{ "sw", "Stormwind" }, { "org", "Orgrimmar" }, { "theramore", "Theramore" }, { "crossroads", "Crossroads" },
		{ "booty", "Booty Bay" },
	})
	T.clean(w)
end)

test("place words: every town and city has a side or is named here as neutral", function()
	local w, _, W = sided("Horde")
	local neutral = { ["Ratchet"] = true, ["Gadgetzan"] = true, ["Everlook"] = true, ["Cenarion Hold"] = true,
		["Marshal's Refuge"] = true, ["Nighthaven"] = true, ["Booty Bay"] = true, ["Light's Hope Chapel"] = true,
		["Thorium Point"] = true }
	for _, p in ipairs(W.PLACES) do
		if p.since then -- (a place added later carries its own side)
		elseif p.kind == "town" or p.kind == "city" then
			ok((p.side ~= nil) ~= (neutral[p.name] == true), p.name .. ": a side or neutral, not both")
		else
			eq(p.side, nil, p.name .. ": dungeons and zones are both sides'")
		end
	end
	T.clean(w)
end)

test("place words: every town and city of the first 79 places is offered to its own faction only", function()
	local SIDES = dofile(T.dir .. "/lib/place_sides.lua") -- (typed from the game's facts, not from the addon's list)
	for faction, mine in pairs({ Horde = "H", Alliance = "A" }) do
		local w, _, W = sided(faction)
		local seen = 0
		for i = 1, 79 do
			local p = W.PLACES[i]
			local side = "" -- (dungeons and zones are both factions')
			if p.kind == "town" or p.kind == "city" then
				side = SIDES[p.name]
				ok(side, p.name .. ": not in tests/lib/place_sides.lua")
				seen = seen + 1
			end
			local want = side == "" or side == mine
			eq(W.PlaceForMe(p), want, faction .. ": " .. p.name)
			if W.PlaceUsable then eq(W.PlaceUsable(p), want, faction .. " (PlaceUsable): " .. p.name) end
		end
		local listed = 0
		for _ in pairs(SIDES) do listed = listed + 1 end
		eq(seen, listed, "every town in the table is one of the places")
		T.clean(w)
	end
end)

test("place words: /wuber feathermoon opens its page for an Alliance character, not for a Horde one", function()
	for faction, usable in pairs({ Horde = false, Alliance = true }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { faction = faction })
		T.settle(w)
		local W = r.W
		local sent = W.net.sent
		r:slash("/wuber feathermoon")
		if W.UI.state.splashing then W.UI.EndSplash() end
		w:advance(0.5)
		W.UI.RefreshNow()
		local ui = W.UI.state
		if usable then
			eq(ui.screen, "confirm", faction .. ": the place's page")
			eq(ui.placeName, "Feathermoon Stronghold", faction)
		else
			eq(ui.screen, "home", faction .. ": no place page for an enemy town")
			eq(ui.filter and ui.filter.place, nil, faction .. ": no place picked")
			eq(P.box(r):GetText(), "feathermoon", faction .. ": the words are in the box")
		end
		eq(W.Booking.State().active and true or false, false, faction .. ": nothing booked")
		ok(W.net.sent - sent <= 0, faction .. ": nothing sent")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

-- Every one-word name of length len (a place's own, or one players type) with the letters at the given positions made
-- wrong, where no OTHER name of any place (samePlaceToo), or of another place, comes within two edits of the result:
-- so only the name itself can explain what the matcher answers.
local function misspelt(W, len, positions, samePlaceToo)
	local all = {}
	for _, p in ipairs(W.PLACES) do
		all[#all + 1] = { W.NormPlace(p.name), p }
		for _, n in ipairs(p.names) do all[#all + 1] = { W.NormPlace(n), p } end
	end
	local out = {}
	for _, e in ipairs(all) do
		local name, p = e[1], e[2]
		if #name == len and name:match("^%a+$") then
			local word = name
			for _, i in ipairs(positions) do
				local wrong = word:sub(i, i) == "q" and "j" or "q"
				word = word:sub(1, i - 1) .. wrong .. word:sub(i + 1)
			end
			local clear = true
			for _, o in ipairs(all) do
				local other = o[1] ~= name and (samePlaceToo or o[2] ~= p)
				if other and W.EditDistance(word, o[1], 2) <= 2 then clear = false break end
			end
			if clear then out[#out + 1] = { word = word, name = name, place = p.name } end
		end
	end
	ok(#out > 0, "control: there are names of " .. len .. " letters to misspell")
	return out
end

test("place words: typos start at six letters, and two of them at eight", function()
	local w, _, W = sided("Neutral") -- (every place offered: the limits are under test, not the sides)
	for _, m in ipairs(misspelt(W, 5, { 3 }, true)) do
		eq(gives(W, m.word), "none", "5 letters, one wrong: " .. m.word .. " for " .. m.name)
	end
	for _, m in ipairs(misspelt(W, 6, { 3 })) do
		eq(gives(W, m.word), m.place, "6 letters, one wrong: " .. m.word .. " for " .. m.name)
	end
	for _, m in ipairs(misspelt(W, 7, { 2, 5 }, true)) do
		eq(gives(W, m.word), "none", "7 letters, two wrong: " .. m.word .. " for " .. m.name)
	end
	for _, m in ipairs(misspelt(W, 8, { 2, 5 })) do
		eq(gives(W, m.word), m.place, "8 letters, two wrong: " .. m.word .. " for " .. m.name)
	end
	T.clean(w)
end)

-- A Horde rider on Home with the "Where to?" box ready for typing.
local function atTheBox(w)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(2.5)
	UI.Show("home")
	w:advance(1)
	return r, UI.state, P.box(r)
end

test("place words: the Where to? box keeps every word, unlike the command", function()
	local w = T.newWorld()
	local r, ui, box = atTheBox(w)
	local function picked(text)
		r:type(box, text, false)
		w:advance(0.5)
		return ui.filter and ui.filter.place
	end
	eq(picked("gadget"), "Gadgetzan", "control: the box does read a place")
	eq(picked("to gadget"), nil, "a lead-in word is not dropped: it may be part of a driver's name")
	eq(picked("gadget express"), nil, "one word naming a place does not make the whole line that place")
	eq(picked("dgetz"), nil, "letters from the middle of a name match nothing")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("place words: Enter in the Where to? box with two places fitting opens the first", function()
	local w = T.newWorld()
	local r, ui, box = atTheBox(w)
	eq(gives(r.W, "zul"), "ask", "control: two places fit")
	r:type(box, "zul")
	w:advance(1)
	r.W.UI.RefreshNow()
	w:advance(0.3)
	eq(ui.filter and ui.filter.place, "Zul'Farrak", "the first of them")
	ok(r:findText("^Drivers to Zul'Farrak", true)[1], "its list is headed on Home")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("place words: the game's own names for cities and zones, in any script", function()
	local w, r, W = sided("Horde")
	local names = { [1446] = "Танарис", [1413] = "Das Brachland", [1454] = "奥格瑞玛", [1452] = "Berceau-de-l'Hiver" }
	local CM = r.env.C_Map
	local real = CM.GetMapInfo
	CM.GetMapInfo = function(id)
		if names[id] then return { name = names[id] } end
		return real and real(id)
	end
	W.Locale.Code = function() return "test" end
	table_(W, {
		{ "танарис", "Tanaris" }, { "ТАНАРИС", "Tanaris" }, { "тана", "Tanaris" },
		{ "das brachland", "The Barrens" }, { "brachland", "The Barrens" }, { "奥格瑞玛", "Orgrimmar" },
		{ "奥格", "Orgrimmar" }, { "berceau-de-l'hiver", "Winterspring" }, { "tanaris", "Tanaris" },
	})
	CM.GetMapInfo = real
	T.clean(w)
end)

test("place words: /wuber and /ride open the place's page and send nothing", function()
	local w = T.newWorld()
	local d = T.driver(w, ANA, { spot = "Booty Bay", netOnly = true })
	T.goOnline(d, { price = 10000 })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	for _, line in ipairs({ "/wuber booty", "/ride take me to booty bay" }) do
		W.UI.Toggle(false)
		local sent = W.net.sent
		r:slash(line)
		if W.UI.state.splashing then W.UI.EndSplash() end
		W.UI.RefreshNow()
		eq(W.UI.state.screen, "confirm", line)
		eq(W.UI.state.placeName, "Booty Bay", line)
		eq(W.ride, nil, line .. ": no ride started")
		eq(W.Booking.State().active and true or false, false, line .. ": nothing booked")
		ok(W.net.sent - sent <= 0, line .. ": nothing sent")
	end
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("place words: a zone lists its drivers; unsure words go into Where to?; help stays Settings", function()
	local w = T.newWorld()
	local d = T.driver(w, ANA, { spot = "Gadgetzan", netOnly = true })
	T.goOnline(d, { price = 10000 })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local function typed(line)
		r:slash(line)
		if W.UI.state.splashing then W.UI.EndSplash() end
		w:advance(0.5)
		W.UI.RefreshNow()
		return W.UI.state.filter, P.box(r):GetText()
	end
	local f, text = typed("/wuber tanaris")
	eq(f and f.place, "Tanaris", "the zone's list")
	eq(W.UI.state.screen, "home", "on Home")
	local card = W.UI.state.cards[d.W.myKey]
	ok(card and card:IsShown(), "the Gadgetzan driver is listed for Tanaris")
	f, text = typed("/wuber zul")
	eq(f and f.place, nil, "two places fit: none picked")
	eq(text, "zul", "the words are in the box")
	f, text = typed("/wuber take me to nowhereville")
	eq(f and f.place, nil, "nothing fits")
	eq(text, "nowhereville", "the words are in the box")
	for _, line in ipairs({ "/wuber help", "/wuber settings", "/wuber options", "/wuber please help" }) do
		W.UI.Toggle(false)
		r:slash(line)
		w:advance(0.5)
		eq(W.UI.state.settingsOpen, true, line)
	end
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("place words: W.PLACES and Stow.POOL have one side per place, no cross-faction duplicates, and W.PlaceUsable honours B", function()
	local w, _, W = sided("Horde")
	local seenPlace = {}
	for _, p in ipairs(W.PLACES) do
		ok(not seenPlace[p.name], p.name .. ": no duplicate in W.PLACES")
		seenPlace[p.name] = true
		ok(p.side == nil or p.side == "H" or p.side == "A", p.name .. ": valid side in W.PLACES")
	end
	local Stow = W.Mod("Stow.Core")
	local seenPool = {}
	for _, spot in ipairs(Stow.POOL) do
		ok(not seenPool[spot.name], spot.name .. ": no duplicate in Stow.POOL")
		seenPool[spot.name] = true
		ok(spot.side == "H" or spot.side == "A" or spot.side == "B", spot.name .. ": valid side in Stow.POOL")
		eq(spot.side, W.PlaceSide(spot.name) or "B", spot.name .. ": Stow.POOL side matches W.PLACES")
		eq(W.PlaceUsable(spot, "H"), spot.side == "B" or spot.side == "H", spot.name .. ": PlaceUsable for H")
		eq(W.PlaceUsable(spot, "A"), spot.side == "B" or spot.side == "A", spot.name .. ": PlaceUsable for A")
		eq(W.PlaceSide(spot), (spot.side == "H" or spot.side == "A") and spot.side or nil, spot.name .. ": PlaceSide normalises B")
	end
	for _, side in ipairs({ "H", "A" }) do
		local other = side == "H" and "A" or "H"
		for _, p in ipairs(W.PLACES) do
			local hits = W.SearchPlaces(p.name, 50, side)
			local seenHit = {}
			for _, h in ipairs(hits) do
				ok(not seenHit[h.name], side .. " SearchPlaces(" .. p.name .. "): no duplicate " .. h.name)
				seenHit[h.name] = true
				ok(h.side ~= other, side .. " SearchPlaces(" .. p.name .. "): no enemy place " .. h.name)
			end
		end
	end
	T.clean(w)
end)
