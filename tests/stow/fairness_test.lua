-- Stowaways is fair to both factions: a whole year walked, day by day, for both sides. Every slot is filled, every place is in
-- that side's pool, no place twice a day, both sides get the same creatures at the same times, every creature appears the
-- written number of times, the rare one is never within 1,500 yards of the side's own capitals, and the share of far spots
-- differs by at most 10 points. Positions: a flight master of that name (the game's own table), else the approximate ones below.
-- lua tests/run.lua "stow fairness"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FIRST, DAYS = 20850, 365
-- how often each creature comes in 365 days, on each side (frozen from the first run)
local OFTEN = { s1 = 365, s2 = 365, s3 = 2190, s4 = 365, s5 = 2190, s6 = 365, s7 = 365, s8 = 730 }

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
	["Onyxia's Lair"] = { 1, -4710, -3730 }, ["Ahn'Qiraj"] = { 1, -8400, 1500 },
}

local CAPITALS = { H = { "Orgrimmar", "Undercity", "Thunder Bluff" }, A = { "Stormwind", "Ironforge", "Darnassus" } }

local function positions(W)
	local nodes = {}
	for _, n in pairs(W.TAXI.nodes) do nodes[n[1]] = nodes[n[1]] or { n[2], n[3], n[4] } end
	nodes["Darnassus"] = nodes["Rut'theran Village"]
	nodes["Feathermoon Stronghold"] = nodes["Feathermoon"]
	nodes["Nighthaven"] = nodes["Moonglade"]
	return function(name) return nodes[name] or HAND[name] end
end

local function nearest(at, name, side)
	local p, best = at(name), math.huge
	for _, cap in ipairs(CAPITALS[side]) do
		local c = at(cap)
		if p and c and c[1] == p[1] then best = math.min(best, math.sqrt((p[2] - c[2]) ^ 2 + (p[3] - c[3]) ^ 2)) end
	end
	return best
end

test("stow fairness: the pool is hand-checked against the place table and the flight masters", function()
	local w = T.newWorld()
	local W = T.rider(w).W
	local S, at = W.Stow, positions(W)
	local seen, kinds = {}, { zone = 0, town = 0, dungeon = 0 }
	for _, p in ipairs(S.POOL) do
		local place = W.ExactPlace(p.name)
		ok(place and place.name == p.name, "in W.PLACES: " .. p.name)
		eq(place.kind, p.kind, "kind: " .. p.name)
		ok(p.side == "H" or p.side == "A" or p.side == "B", "side: " .. p.name)
		ok(type(p.why) == "string" and p.why ~= "", "a reason: " .. p.name)
		ok(not seen[p.name], "once: " .. p.name)
		seen[p.name], kinds[p.kind] = true, kinds[p.kind] + 1
		ok(at(p.name), "a position: " .. p.name)
		-- a town with flight masters carries their sides
		if p.kind == "town" then
			local sides = ""
			local node = p.name == "Feathermoon Stronghold" and "Feathermoon" or p.name == "Nighthaven" and "Moonglade" or p.name
			for _, n in pairs(W.TAXI.nodes) do if n[1] == node then sides = sides .. n[5] end end
			if sides ~= "" then
				local h, a = sides:find("H") ~= nil, sides:find("A") ~= nil
				eq(p.side, h and a and "B" or h and "H" or "A", "the flight masters' side: " .. p.name)
			end
		end
		for _, side in ipairs({ "H", "A" }) do
			local close = nearest(at, p.name, side) <= 1500
			if p.kind ~= "zone" and (p.side == side or p.side == "B") then
				eq(p.near:find(side, 1, true) ~= nil, close, "within 1,500 yards of a " .. side .. " capital: " .. p.name)
			end
		end
	end
	eq(kinds.zone, 26, "26 zones (Mount Hyjal out)")
	eq(kinds.town, 28, "28 towns")
	eq(kinds.dungeon, 18, "18 doors")
	ok(not seen["Mount Hyjal"], "no Hyjal")
	for _, p in ipairs(W.PLACES) do if p.kind == "city" then ok(not seen[p.name], "no capital: " .. p.name) end end
	eq(#S.CREATURES, 8, "eight creatures")
	local rarity = {}
	for _, c in ipairs(S.CREATURES) do rarity[c.rarity] = (rarity[c.rarity] or 0) + 1 end
	eq(rarity.common, 5) eq(rarity.uncommon, 2) eq(rarity.rare, 1)
	local zones = 0
	for _ in pairs(S.ZONE_COLOR) do zones = zones + 1 end
	eq(zones, 27, "27 zone colours")
	T.clean(w)
end)

test("stow fairness: a year, day by day, is full and fair for both sides", function()
	local w = T.newWorld()
	local W = T.rider(w).W
	local S, at = W.Stow, positions(W)
	local side_of = {}
	for _, p in ipairs(S.POOL) do side_of[p.name] = p.side end
	local often, far, total, problems = { H = {}, A = {} }, { H = 0, A = 0 }, { H = 0, A = 0 }, {}
	local function bad(text) if #problems < 10 then problems[#problems + 1] = text end end
	for day = FIRST, FIRST + DAYS - 1 do
		local lists = {}
		for _, side in ipairs({ "H", "A" }) do
			local t = S.Spots(day, side)
			local used, list, byId = {}, {}, {}
			if #t.slots ~= 19 then bad(day .. " " .. side .. ": " .. #t.slots .. " slots") end
			for _, s in ipairs(t.slots) do
				if side_of[s.place] ~= "B" and side_of[s.place] ~= side then bad(day .. " " .. side .. ": " .. s.place .. " is not theirs") end
				if s.surprise then
					if not byId[s.after] or byId[s.after].place ~= s.place then bad(day .. " " .. side .. ": the surprise is not at its first") end
				elseif used[s.place] and used[s.place] ~= s.id then
					bad(day .. " " .. side .. ": " .. s.place .. " twice")
				end
				if not s.surprise then used[s.place] = s.id end
				byId[s.id] = s
				if s.id == "r" and nearest(at, s.place, side) <= 1500 then bad(day .. " " .. side .. ": the rare one at " .. s.place) end
				often[side][s.creature] = (often[side][s.creature] or 0) + 1
				total[side] = total[side] + 1
				if nearest(at, s.place, side) > 3000 then far[side] = far[side] + 1 end
				list[#list + 1] = s.id .. " " .. s.creature .. " " .. s.rarity .. " " .. s.from .. " " .. s.to
			end
			lists[side] = table.concat(list, ";")
		end
		if lists.H ~= lists.A then bad(day .. ": the two sides differ in creatures or hours") end
	end
	eq(table.concat(problems, "; "), "", "no problem in " .. DAYS .. " days")
	for _, side in ipairs({ "H", "A" }) do
		for id, n in pairs(OFTEN) do eq(often[side][id], n, side .. " " .. id) end
	end
	local h, a = far.H * 100 / total.H, far.A * 100 / total.A
	ok(math.abs(h - a) <= 10, ("far spots: Horde %.1f%%, Alliance %.1f%%"):format(h, a))
	T.clean(w)
end)
