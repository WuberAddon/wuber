-- Tests of W.PlaceFromWords (the matcher behind "/wuber <place>" and the "Where to?" box), and of that command.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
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
		return W.UI.state.filter, W.UI.state.screens.home.search.edit:GetText()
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
