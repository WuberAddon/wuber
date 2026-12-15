-- Stowaways go where summons go: at least half of every day's spots are in the player's own capitals, never the other side's,
-- and every other spot is a place drivers really offer. Walks a year of days for both sides. The served list below is the
-- evidence, written out here and not read from the pool: a place is on it only when the place table has it from before 2.7.0
-- (a 2.6.5 copy knows it by name, it travels as a place code in the drivers' lists, no flight master's town that came with
-- 2.7.0), it is neutral, and the Ritual Rides name list in Drive/Places.lua (real drivers' destinations) knows it.
-- Also: saved pickups from before this pool still work.
-- lua tests/run.lua "stow city"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FIRST, DAYS = 20850, 365

local OWN = { H = { "Orgrimmar", "Undercity", "Thunder Bluff" }, A = { "Stormwind", "Ironforge", "Darnassus" } }
local CAPITALS = { "Orgrimmar", "Undercity", "Thunder Bluff", "Stormwind", "Ironforge", "Darnassus" }

-- the served places that are not capitals: name -> kind. Each is named by at least one buyer line of the repository's demand
-- data (docs/corpus-270, the chat gauntlet), except Cenarion Hold and Nighthaven, kept as two of the rare creature's six guarded towns.
local SERVED = {}
for _, n in ipairs({ "Desolace", "Stranglethorn Vale", "Badlands", "Swamp of Sorrows", "Tanaris", "Searing Gorge", "Felwood",
	"Eastern Plaguelands", "Winterspring", "Silithus" }) do SERVED[n] = "zone" end
for _, n in ipairs({ "Ratchet", "Booty Bay", "Gadgetzan", "Everlook", "Cenarion Hold", "Light's Hope Chapel", "Nighthaven" }) do SERVED[n] = "town" end
for _, n in ipairs({ "Uldaman", "Zul'Farrak", "Zul'Gurub", "Dire Maul", "Maraudon", "Onyxia's Lair", "Blackrock Mountain", "Stratholme",
	"Ahn'Qiraj" }) do SERVED[n] = "dungeon" end

local function set(list)
	local s = {}
	for _, n in ipairs(list) do s[n] = true end
	return s
end

test("stow city: every day of a year, both sides: at least half in the side's own capitals, never the other side's, the rest served", function()
	local w = T.newWorld()
	local S = T.rider(w).W.Stow
	local worst = { H = 1, A = 1 }
	local capitalDays, problems = { H = {}, A = {} }, {}
	local function bad(text) if #problems < 10 then problems[#problems + 1] = text end end
	for _, side in ipairs({ "H", "A" }) do
		local own, other = set(OWN[side]), set(OWN[side == "H" and "A" or "H"])
		for day = FIRST, FIRST + DAYS - 1 do
			local slots = S.Spots(day, side).slots
			local mine, rare, perCity = 0, 0, {}
			for _, s in ipairs(slots) do
				if own[s.place] then
					mine = mine + 1
					perCity[s.place] = (perCity[s.place] or 0) + 1
					capitalDays[side][s.place] = (capitalDays[side][s.place] or 0) + 1
				elseif other[s.place] then
					bad(day .. " " .. side .. ": the other side's capital, " .. s.place)
				elseif not SERVED[s.place] then
					bad(day .. " " .. side .. ": " .. s.place .. " is not a served place")
				end
				if s.rarity == "rare" then rare = rare + 1 end
			end
			if #slots ~= 19 then bad(day .. " " .. side .. ": " .. #slots .. " spots") end
			local byId = {}
			for _, s in ipairs(slots) do byId[s.id] = s end
			for b = 1, 6 do -- a block's two uncommon spots, when both are in a capital, are in two capitals
				local x, y = byId["u" .. b .. "-1"], byId["u" .. b .. "-2"]
				if x and y and own[y.place] and x.place == y.place then bad(day .. " " .. side .. ": block " .. b .. " twice in " .. x.place) end
			end
			-- the whole day's draw (commons, every block's uncommons, the surprise, the rare windows), and the same without the rare
			if mine * 2 < #slots then bad(day .. " " .. side .. ": only " .. mine .. " of " .. #slots .. " in its capitals") end
			if mine * 2 < #slots - rare then bad(day .. " " .. side .. ": only " .. mine .. " of " .. (#slots - rare) .. " without the rare one") end
			worst[side] = math.min(worst[side], mine / #slots)
			for _, name in ipairs(OWN[side]) do
				if (perCity[name] or 0) < 2 then bad(day .. " " .. side .. ": " .. name .. " has only " .. (perCity[name] or 0)) end
			end
		end
		for _, name in ipairs(OWN[side]) do ok((capitalDays[side][name] or 0) > 0, side .. " reaches " .. name) end
	end
	eq(table.concat(problems, "; "), "", "no problem in " .. DAYS .. " days")
	ok(worst.H >= 0.5 and worst.A >= 0.5, ("the thinnest day: Horde %.3f, Alliance %.3f"):format(worst.H, worst.A))
	T.clean(w)
end)

test("stow city: the pool holds only the side's capitals and served places, each checked against the place table", function()
	local w = T.newWorld()
	local W = T.rider(w).W
	local S = W.Stow
	local rows = {}
	for _, p in ipairs(S.POOL) do
		rows[p.row] = rows[p.row] or {}
		table.insert(rows[p.row], p)
	end
	local capRows, shared = 0, 0
	for id, r in pairs(rows) do
		if #r == 2 then
			capRows = capRows + 1
			eq(r[1].side .. r[2].side, "HA", "a Horde capital and an Alliance one: " .. id)
			eq(r[1].kind, "city") eq(r[2].kind, "city")
			eq(table.concat(r[1].creatures, " "), table.concat(r[2].creatures, " "), "the same creatures: " .. id)
		else
			shared = shared + 1
			eq(r[1].side, "B", "a shared row: " .. id)
		end
	end
	eq(capRows, 3, "three capital rows") eq(shared, 26, "26 shared rows") eq(#S.POOL, 32, "32 spots")
	for _, p in ipairs(S.POOL) do
		local place = W.ExactPlace(p.name)
		ok(place, "in the place table: " .. p.name)
		ok(not place.since, "not a town that came with 2.7.0: " .. p.name)
		eq(place.kind, p.kind, "kind: " .. p.name)
		if p.kind == "city" then
			ok(set(OWN[p.side])[p.name], "a capital of its own side: " .. p.name)
			eq(place.side, p.side, "the table says the same side: " .. p.name)
			ok(W.PlaceUsable(place, p.side) and not W.PlaceUsable(place, p.side == "H" and "A" or "H"), "usable by its own side only: " .. p.name)
		else
			eq(SERVED[p.name], p.kind, "a served " .. p.kind .. ": " .. p.name)
			eq(place.side, nil, "neutral: " .. p.name)
			ok(place.aliases ~= nil, "a destination real drivers' lists name: " .. p.name)
			ok(not set(CAPITALS)[p.name], "no capital among the shared: " .. p.name)
		end
	end
	T.clean(w)
end)

test("stow city: the rare one still goes only to a neutral town with guards, and the draw is the same for everyone on a side", function()
	local w = T.newWorld()
	local a = T.rider(w, T.TESTCHAR, { faction = "Horde", realm = "Stitches" }).W.Stow
	local b = T.rider(w, T.ANA, { faction = "Horde", realm = "Living Flame", locale = "deDE", languageOn = true }).W.Stow
	local towns = set({ "Booty Bay", "Cenarion Hold", "Everlook", "Gadgetzan", "Light's Hope Chapel", "Nighthaven" })
	for day = FIRST, FIRST + 59 do
		for _, side in ipairs({ "H", "A" }) do
			local x, y = a.Spots(day, side), b.Spots(day, side)
			for i, s in ipairs(x.slots) do
				eq(s.place, y.slots[i].place, "the same place for everyone on a side: " .. day)
				eq(s.id, y.slots[i].id)
				if s.rarity == "rare" then ok(towns[s.place], "the rare one: " .. s.place) end
			end
		end
	end
	T.clean(w)
end)

test("stow city: a saved pickup and a Passenger list from before the new pool still work", function()
	local saved = { Wuber = {
		stow = { list = { s1 = { n = 3, first = 1700000000, where = "Crossroads", best = 6.5, clean = true },
			s3 = { n = 1, first = 1700000100, where = "Thalanaar" } } },
	} }
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = saved })
	T.settle(w)
	local S = c.W.Stow
	c.W.Char().stow = { got = { [FIRST .. ":c1"] = true, [(FIRST - 1) .. ":u3-1"] = true, [(FIRST - 5) .. ":c2"] = true } }
	eq(S.Got(FIRST, "c1"), true, "today's saved pickup is still a pickup")
	S.Prune(FIRST)
	eq(S.Got(FIRST, "c1"), true, "kept")
	eq(S.Got(FIRST - 1, "u3-1"), true, "yesterday's kept")
	eq(S.Got(FIRST - 5, "c2"), false, "older days are dropped as before")
	eq(S.Entry("s1").where, "Crossroads", "a place the pool no longer uses is still shown as it was saved")
	eq(S.Entry("s3").where, "Thalanaar")
	local n, of = S.Count()
	eq(n, 2) eq(of, 8)
	-- a new pickup of today's draw sits beside the old entries
	local spots = S.Spots(FIRST, "H")
	local c2
	for _, s in ipairs(spots.slots) do if s.id == "c2" then c2 = s end end
	eq(S.PickUp(c2, FIRST, { seconds = 5 }) ~= nil, true, "a pickup of today's new draw")
	eq(S.Entry("s1").n, 3, "the old entry is not touched by another creature's pickup")
	local before = S.Entry(c2.creature)
	ok(before and before.where == c2.place, "the new one is saved with the new place")
	T.clean(w)
end)

test("stow city: standing in a capital counts as being at its spot", function()
	for _, case in ipairs({ { "Orgrimmar", "Horde" }, { "Stormwind", "Alliance" } }) do
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { spot = case[1], faction = case[2] })
		T.settle(w)
		local S = c.W.Stow
		local h = S.Here({ place = case[1], kind = "city" })
		eq(h.here, true, "in " .. case[1])
		eq(h.bars, 5)
		eq(S.Here({ place = case[1] == "Orgrimmar" and "Undercity" or "Ironforge", kind = "city" }).here, false, "not in another capital")
		T.clean(w)
	end
end)
