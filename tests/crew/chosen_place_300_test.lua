-- 3.0.0: a driver who chose a place and stands in its zone, where the game's own words name only the zone ("Feralas" at Dire Maul),
-- is at that place for riders: alone, and in a crew whose Warlocks read one the zone and one the place, whoever leads. A town the
-- game does name, another zone and a rider in the zone stay what they are. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana is the captain; both are Warlocks
local function crew(lang, spots, lead)
	local w, c = H.NewWorld({}), {}
	w:addBot(CAL, { spot = spots[ANA], class = "MAGE" })
	for _, me in ipairs({ ANA, BEA }) do
		if lang then w:setLocale(lang) end
		c[me] = w:addClient(me, { spot = spots[me], class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(me)] = { wizard = true,
			price = 50000, captain = me == BEA and ANA or "",
			crew = { { name = me == ANA and BEA or ANA, role = "lock", app = true }, { name = CAL, role = "helper", app = false } } } } } } })
	end
	w:group(lead == BEA and { BEA, ANA, CAL } or { ANA, BEA, CAL })
	w:advance(10)
	return w, c, c[ANA].W.Drive, c[BEA].W.Drive
end
local function spot(p, x, y) return { mapID = p.mapID, x = x or p.x, y = y or p.y, zone = p.zone, sub = "" } end
-- moves `who` out into the zone, where the window reads nothing but the zone; the spot, or nil when there is none
local function field(w, c, who, p)
	for _, at in ipairs({ { 0.02, 0.98 }, { 0.98, 0.98 }, { 0.98, 0.02 }, { 0.02, 0.02 }, { 0.5, 0.98 }, { 0.5, 0.5 } }) do
		local out = spot(p, at[1], at[2])
		w:move(who, out)
		local _, at2 = c[who].W.DestHere()
		if not at2 or at2.kind == "zone" then return out end
	end
end

test("chosen place 300: Dire Maul chosen in Feralas: riders see Dire Maul whoever leads, and the crew is one station", function()
	for _, lead in ipairs({ ANA, BEA }) do
		for _, how in ipairs({ "both read Feralas", "the captain reads Feralas", "the mate reads Feralas" }) do
			local tag = how .. ", " .. lead .. " leads"
			local pin, out = { mapID = 1444, x = 0.59, y = 0.45, zone = "Feralas", sub = "" }, { mapID = 1444, x = 0.45, y = 0.45, zone = "Feralas", sub = "" }
			local w, c, A, B = crew(nil, { [ANA] = how:find("mate") and pin or out, [BEA] = how:find("captain") and pin or out }, lead)
			A.SetDest("Dire Maul") ok(A.SetOpen(true), "setup: open")
			local r = w:addClient("Eve Moss", { spot = "Orgrimmar", class = "ROGUE" })
			r.W.Char().frontDoor = true
			w:advance(20) r.W.UI.Toggle(true) w:advance(10)
			local d = r.W.drivers[key(lead)]
			ok(d, tag .. ": the rider hears the driver")
			eq(d.dest, "Dire Maul", tag .. ": what the rider reads")
			for n, D in pairs({ [ANA] = A, [BEA] = B }) do
				eq(#D.Stations(), 1, tag .. ": one station at " .. n) eq(D.ServedPlaces()[1], "Dire Maul", tag .. ": served by " .. n)
				eq(D.ChosenMismatch(), nil, tag .. ": nothing to warn of at " .. n)
			end
			T.clean(w)
		end
	end
end)

test("chosen place 300: a town the game names, another zone, and no choice: riders are told where they would land", function()
	local w, c, A = crew(nil, { [ANA] = "Orgrimmar", [BEA] = "Orgrimmar" }, ANA)
	ok(A.SetOpen(true), "setup: open")
	for _, o in ipairs({
		{ { mapID = 1444, x = 0.745, y = 0.43, zone = "Feralas", sub = "Camp Mojache" }, "Dire Maul", "Camp Mojache" },
		{ { mapID = 1446, x = 0.6, y = 0.6, zone = "Tanaris", sub = "" }, "Dire Maul", "Tanaris" },
		{ { mapID = 1444, x = 0.45, y = 0.45, zone = "Feralas", sub = "" }, "", "Feralas" },
	}) do
		w:move(ANA, o[1]) w:move(BEA, o[1]) w:move(CAL, o[1])
		A.SetDest(o[2]) w:advance(8)
		eq(A.NetBeacon().dest, o[3], o[1].zone .. ' "' .. o[1].sub .. '", chosen "' .. o[2] .. '"')
	end
	-- a place asked about before it is saved (the price and place sheet), and what the game itself reads
	eq((A.PlaceOf("player", "Dire Maul")), "Dire Maul", "Dire Maul, if it were chosen") eq((A.PlaceOf("player")), "Feralas", "and nothing is saved by asking")
	A.SetDest("Dire Maul") w:advance(1)
	for _, k in ipairs({ key(ANA), key(BEA) }) do
		eq((A.PlaceOf(k)), "Dire Maul", k .. ": the saved one") eq((A.PlaceOf(k, "Tanaris")), "Feralas", k .. ": another zone does not count")
		eq((A.PlaceOf(k, "Camp Mojache")), "Camp Mojache", k .. ": the one asked about, not the saved one") eq((A.PlaceOf(k, "")), "Feralas", k .. ": as the game reads it")
	end
	-- a rider out in the zone is only in the zone
	A.SetDest("Dire Maul")
	w:addBot("Dan Miller", { spot = { mapID = 1444, x = 0.45, y = 0.45, zone = "Feralas", sub = "" }, class = "ROGUE" })
	w:group({ ANA, BEA, CAL, "Dan Miller" }) w:advance(5)
	eq((A.PlaceOf(key("Dan Miller"))), "Feralas", "a rider in Feralas")
	T.clean(w)
end)

test("chosen place 300: every dungeon and town whose zone Wuber knows, in every language", function()
	G.with(function()
		for _, lang in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
			local w, c, A, B = crew(lang, { [ANA] = "Orgrimmar", [BEA] = "Orgrimmar" }, BEA)
			ok(A.SetOpen(true), "setup: open")
			local n, all = 0, 0
			for _, p in ipairs(c[ANA].W.PLACES) do
				local out = (p.kind == "dungeon" or lang == "enUS" and p.kind == "town") and p.mapID and p.zone and not p.r and field(w, c, BEA, p)
				local dungeon = p.kind == "dungeon" and p.mapID and p.zone and not p.r and 1 or 0
				all = all + dungeon
				if out then
					n = n + dungeon
					w:move(ANA, spot(p)) w:move(CAL, out)
					A.SetDest(p.name)
					A.Hello() B.Hello()
					w:advance(4)
					local tag = lang .. " " .. p.name
					eq(#B.Stations(), 1, tag .. ": one station, not " .. B.StationList())
					eq(B.NetBeacon() and B.NetBeacon().dest, p.name, tag .. ": what riders are told")
				end
			end
			ok(n > 0) eq(n, all, lang .. ": every dungeon was asked")
			T.clean(w)
		end
	end)
end)
