-- Stowaways is fair to both factions. The pool is rows: a shared place, or a Horde capital and its Alliance twin, so the
-- date picks rows and both sides get the same creatures, rarity, hours and kind of place. Checked: the counts the pool must
-- hold per side, every place against the place table (or the flight masters), a year walked day by day, the first stops'
-- shares over ten years, and that the two number streams are not one another shifted. (Cut again on 15 Dec: capitals and
-- served places only; tests/stow/city_spots_test.lua holds the half-in-capitals rule and the served list.)
-- Positions: Stow.PINS, else a flight master of that name (the game's own table), else the approximate ones below.
-- lua tests/run.lua "stow fairness"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FIRST, DAYS = 20850, 365
-- how often each creature comes in 365 days, on each side
local OFTEN = { s1 = 365, s2 = 365, s3 = 2190, s4 = 365, s5 = 2190, s6 = 365, s7 = 365, s8 = 730 }
local RARE_TOWNS = { "Booty Bay", "Cenarion Hold", "Everlook", "Gadgetzan", "Light's Hope Chapel", "Nighthaven" }

local HAND = { -- approximate world positions (continent, x north, y west) for places with no flight master of their own
	["The Barrens"] = { 1, -1000, -3000 }, ["Tanaris"] = { 1, -7600, -3900 }, ["Winterspring"] = { 1, 6500, -4400 }, ["Silithus"] = { 1, -7200, 800 },
	["Feralas"] = { 1, -4600, 1500 }, ["Desolace"] = { 1, -900, 1800 }, ["Dustwallow Marsh"] = { 1, -3500, -3700 }, ["Thousand Needles"] = { 1, -5300, -2000 },
	["Stonetalon Mountains"] = { 1, 1300, 700 }, ["Ashenvale"] = { 1, 2500, -900 }, ["Un'Goro Crater"] = { 1, -6900, -1500 }, ["Felwood"] = { 1, 5200, -700 },
	["Azshara"] = { 1, 3500, -5200 }, ["Stranglethorn Vale"] = { 0, -12500, -100 }, ["Hillsbrad Foothills"] = { 0, -700, -500 }, ["Eastern Plaguelands"] = { 0, 2200, -4300 },
	["Western Plaguelands"] = { 0, 1500, -1900 }, ["Burning Steppes"] = { 0, -8100, -2000 }, ["Searing Gorge"] = { 0, -6800, -1200 }, ["Badlands"] = { 0, -6700, -3300 },
	["Swamp of Sorrows"] = { 0, -10300, -3300 }, ["Blasted Lands"] = { 0, -11400, -3000 }, ["Arathi Highlands"] = { 0, -1300, -2600 }, ["The Hinterlands"] = { 0, 100, -3300 },
	["Tirisfal Glades"] = { 0, 2300, 600 }, ["Silverpine Forest"] = { 0, 500, 1200 },
	["Blackrock Mountain"] = { 0, -7520, -1220 }, ["Zul'Farrak"] = { 1, -6800, -2890 }, ["Dire Maul"] = { 1, -4030, 1280 }, ["Maraudon"] = { 1, -1430, 2960 },
	["Scarlet Monastery"] = { 0, 2870, -820 }, ["Razorfen Kraul"] = { 1, -4470, -1680 }, ["Razorfen Downs"] = { 1, -4660, -2520 }, ["Wailing Caverns"] = { 1, -740, -2210 },
	["Stratholme"] = { 0, 3360, -3380 }, ["Scholomance"] = { 0, 1270, -2560 }, ["Uldaman"] = { 0, -6070, -2955 }, ["Sunken Temple"] = { 0, -10170, -3990 },
	["Shadowfang Keep"] = { 0, -230, 1570 }, ["Gnomeregan"] = { 0, -5160, 930 }, ["Blackfathom Deeps"] = { 1, 4250, 740 }, ["Zul'Gurub"] = { 0, -11920, -1200 },
	["Onyxia's Lair"] = { 1, -4710, -3730 }, ["Ahn'Qiraj"] = { 1, -8095, 1500 },
}

local CAPITALS = { H = { "Orgrimmar", "Undercity", "Thunder Bluff" }, A = { "Stormwind", "Ironforge", "Darnassus" } }

local function positions(W)
	local nodes = {}
	for _, n in pairs(W.TAXI.nodes) do nodes[n[1]] = nodes[n[1]] or { n[2], n[3], n[4] } end
	nodes["Darnassus"] = nodes["Rut'theran Village"]
	nodes["Feathermoon Stronghold"] = nodes["Feathermoon"]
	nodes["Nighthaven"] = nodes["Moonglade"]
	return function(name) return W.Stow.PINS[name] or nodes[name] or HAND[name] end
end

local function nearest(at, name, side)
	local p, best = at(name), math.huge
	for _, cap in ipairs(CAPITALS[side]) do
		local c = at(cap)
		if p and c and c[1] == p[1] then best = math.min(best, math.sqrt((p[2] - c[2]) ^ 2 + (p[3] - c[3]) ^ 2)) end
	end
	return best
end

test("stow fairness: the pool is equal for both sides in every count", function()
	local w = T.newWorld()
	local S = T.rider(w).W.Stow
	local rows, order = {}, {}
	for _, p in ipairs(S.POOL) do
		if not rows[p.row] then rows[p.row], order[#order + 1] = {}, p.row end
		local r = rows[p.row]
		r[#r + 1] = p
	end
	eq(#S.POOL, 32, "32 spots")
	eq(#order, 29, "29 rows")
	local shared, twins = 0, 0
	for _, id in ipairs(order) do
		local r = rows[id]
		if #r == 1 then
			shared = shared + 1
			eq(r[1].side, "B", "a single spot is shared: " .. id)
		else
			twins = twins + 1
			eq(r[1].side .. r[2].side, "HA", "a Horde place and an Alliance one: " .. id)
			eq(r[1].kind, r[2].kind, "kind: " .. id)
			eq(table.concat(r[1].creatures, " "), table.concat(r[2].creatures, " "), "creatures: " .. id)
			eq(r[1].guards, r[2].guards, "guards: " .. id)
		end
	end
	eq(shared, 26) eq(twins, 3)

	-- per side: every count, written out
	for _, side in ipairs({ "H", "A" }) do
		local n = { total = 0, own = 0, city = 0, zone = 0, town = 0, dungeon = 0, low = 0, mid = 0, high = 0,
			common = 0, uncommon = 0, rare = 0, unguarded = 0 }
		local by, seen = {}, {}
		for _, p in ipairs(S.POOL) do
			if p.side == side or p.side == "B" then
				n.total, n[p.kind], n[p.band] = n.total + 1, n[p.kind] + 1, n[p.band] + 1
				if p.side == side then n.own = n.own + 1 end
				if not p.guards then n.unguarded = n.unguarded + 1 end
				ok(not seen[p.name], "once: " .. p.name)
				seen[p.name] = true
				local r = {}
				for _, c in ipairs(p.creatures) do
					by[c] = (by[c] or 0) + 1
					r[S.BY_ID[c].rarity] = true
				end
				for k in pairs(r) do n[k] = n[k] + 1 end
			end
		end
		eq(n.total, 29, side .. " spots") eq(n.own, 3, side .. " its own") eq(n.city, 3, side .. " capitals")
		eq(n.zone, 10, side .. " zones") eq(n.town, 7, side .. " towns") eq(n.dungeon, 9, side .. " doors")
		eq(n.common, 13, side .. " common spots") eq(n.uncommon, 19, side .. " uncommon spots")
		eq(n.rare, 6, side .. " rare spots") eq(n.unguarded, 0, side .. " without guards")
		eq(n.low + n.mid + n.high, 29, side .. " bands")
		eq(("%d %d %d"):format(n.low, n.mid, n.high), "4 13 12", side .. " bands, as written")
		local per = {}
		for i = 1, 8 do per[i] = by["s" .. i] or 0 end
		eq(table.concat(per, " "), "9 9 18 9 12 9 10 6", side .. " spots per creature")
	end
	local rare = {}
	for _, p in ipairs(S.POOL) do
		for _, c in ipairs(p.creatures) do
			if c == "s8" then
				rare[#rare + 1] = p.name
				ok(p.side == "B" and p.kind == "town" and p.guards, "the rare one only in a neutral town with guards: " .. p.name)
			end
		end
	end
	table.sort(rare)
	eq(table.concat(rare, "; "), table.concat(RARE_TOWNS, "; "), "the six rare towns")
	eq(#S.CREATURES, 8, "eight creatures")
	local rarity = {}
	for _, c in ipairs(S.CREATURES) do rarity[c.rarity] = (rarity[c.rarity] or 0) + 1 end
	eq(rarity.common, 5) eq(rarity.uncommon, 2) eq(rarity.rare, 1)
	local zones = 0
	for _ in pairs(S.ZONE_COLOR) do zones = zones + 1 end
	eq(zones, 32, "32 zone colours: the 27 zones and the five a capital stands in")
	T.clean(w)
end)

test("stow fairness: every place is in the place table, or is a flight master's town with its own position", function()
	local w = T.newWorld()
	local W = T.rider(w).W
	local S, at = W.Stow, positions(W)
	for _, p in ipairs(S.POOL) do
		local place = W.ExactPlace(p.name)
		if place then
			ok(place.name == p.name, "the table's name: " .. p.name)
			eq(place.kind, p.kind, "kind: " .. p.name)
		else
			eq(p.kind, "town", "only a town may be missing from the table: " .. p.name)
			ok(S.PINS[p.name], "it has a position: " .. p.name)
		end
		ok(at(p.name), "a position: " .. p.name)
		if p.kind == "town" then
			local node = p.name == "Feathermoon Stronghold" and "Feathermoon" or p.name == "Nighthaven" and "Moonglade" or p.name
			local sides = ""
			for _, n in pairs(W.TAXI.nodes) do
				if n[1] == node then
					sides = sides .. n[5]
					-- a written position is the flight master's (two of them: the middle)
					local pin = S.PINS[p.name]
					if pin and p.name ~= "Nighthaven" then
						ok(pin[1] == n[2] and math.abs(pin[2] - n[3]) < 60 and math.abs(pin[3] - n[4]) < 60, "at the flight master: " .. p.name)
					end
				end
			end
			if S.PINS[p.name] and not S.ALWAYS[p.name] then ok(sides ~= "", "a flight master: " .. p.name) end
			if sides ~= "" then
				local h, a = sides:find("H") ~= nil, sides:find("A") ~= nil
				eq(p.side, h and a and "B" or h and "H" or "A", "the flight masters' side: " .. p.name)
			end
		end
		for _, side in ipairs({ "H", "A" }) do
			if p.kind ~= "zone" and (p.side == side or p.side == "B") and #p.creatures > 0 then
				for _, c in ipairs(p.creatures) do
					if c == "s8" then ok(nearest(at, p.name, side) > 3000, "the rare one is a trip for " .. side .. ": " .. p.name) end
				end
			end
		end
	end
	T.clean(w)
end)

test("stow fairness: a year, day by day, is full and the same for both sides", function()
	local w = T.newWorld()
	local W = T.rider(w).W
	local S, at = W.Stow, positions(W)
	local spot = {}
	for _, p in ipairs(S.POOL) do spot[p.side .. p.row] = p end
	local often, far, total, problems = { H = {}, A = {} }, { H = 0, A = 0 }, { H = 0, A = 0 }, {}
	local function bad(text) if #problems < 10 then problems[#problems + 1] = text end end
	for day = FIRST, FIRST + DAYS - 1 do
		local lists = {}
		for _, side in ipairs({ "H", "A" }) do
			local t = S.Spots(day, side)
			local used, list, byId = {}, {}, {}
			if #t.slots ~= 19 then bad(day .. " " .. side .. ": " .. #t.slots .. " slots") end
			for _, s in ipairs(t.slots) do
				local p = spot[side .. s.row] or spot["B" .. s.row]
				if not p or p.name ~= s.place then bad(day .. " " .. side .. ": " .. s.place .. " is not their spot of " .. s.row) end
				if s.surprise then
					if not byId[s.after] or byId[s.after].row ~= s.row then bad(day .. " " .. side .. ": the surprise is not at its first") end
				elseif used[s.row] and used[s.row] ~= s.id and not (p and p.kind == "city") then -- (a capital may come again)
					bad(day .. " " .. side .. ": " .. s.row .. " twice")
				end
				if not s.surprise then used[s.row] = s.id end
				byId[s.id] = s
				if s.id == "c1" and not (p and p.kind == "city") then bad(day .. ": no first stop in a capital, " .. s.place) end
				if s.id:match("^u%d%-1$") and not (p and p.kind == "city") then bad(day .. ": no capital, " .. s.place) end
				if p then
					local fits = false
					for _, c in ipairs(p.creatures) do fits = fits or c == s.creature end
					if not fits and not s.surprise then bad(day .. ": " .. s.creature .. " does not go to " .. s.place) end
				end
				often[side][s.creature] = (often[side][s.creature] or 0) + 1
				total[side] = total[side] + 1
				if nearest(at, s.place, side) > 3000 then far[side] = far[side] + 1 end
				list[#list + 1] = table.concat({ s.id, s.creature, s.rarity, s.from, s.to, s.row, s.kind }, " ")
			end
			lists[side] = table.concat(list, ";")
		end
		if lists.H ~= lists.A then bad(day .. ": the two sides differ in creatures, hours or rows") end
	end
	eq(table.concat(problems, "; "), "", "no problem in " .. DAYS .. " days")
	for _, side in ipairs({ "H", "A" }) do
		for id, n in pairs(OFTEN) do eq(often[side][id], n, side .. " " .. id) end
	end
	local h, a = far.H * 100 / total.H, far.A * 100 / total.A
	ok(math.abs(h - a) <= 10, ("far spots: Horde %.1f%%, Alliance %.1f%%"):format(h, a))
	T.clean(w)
end)

test("stow fairness: ten years: each capital is the first stop on about a third of the days; the streams are independent", function()
	local w = T.newWorld()
	local S = T.rider(w).W.Stow
	local days = 3650
	for _, side in ipairs({ "H", "A" }) do
		local seen = {}
		for day = FIRST, FIRST + days - 1 do
			for _, s in ipairs(S.Spots(day, side).slots) do
				if s.id == "c1" then seen[s.place] = (seen[s.place] or 0) + 1 end
			end
		end
		for _, name in ipairs(CAPITALS[side]) do
			local n = seen[name] or 0
			ok(math.abs(n - days / 3) <= days / 3 / 4, ("%s %s: %d days of %.0f"):format(side, name, n, days / 3))
		end
	end
	-- the first numbers of the two streams differ by another amount nearly every day
	local gaps, distinct = {}, 0
	for day = FIRST, FIRST + 399 do
		local gap = math.floor(((S.Rng(S.Seed(day, 1))() - S.Rng(S.Seed(day, 2))()) % 1) * 10000)
		if not gaps[gap] then gaps[gap], distinct = true, distinct + 1 end
	end
	ok(distinct > 350, "different gaps in 400 days: " .. distinct)
	T.clean(w)
end)
