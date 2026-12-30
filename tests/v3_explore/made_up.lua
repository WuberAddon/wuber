-- Made-up data for the pictures and the tests of Explore and Stowaways (tests/gallery/screens/explore*.lua, tests/v3_explore/*_test.lua).
-- g: what a gallery declaration gets ({ W, env, data }).
local M = {}

local CREW = { "Ana Smith", "Bea Runner", "Cleo Walker", "Maximilian Stormbringer" }

-- today's timetable, and what the game says of each spot. slots: { creature, place, kind, rarity, from, to (hours from now), here = { ... },
-- got, surprise, after }
function M.spots(W, slots)
	local S = W.Stow
	local now, got, here, saved = S.Now(), {}, {}, S.Got
	S.Spots = function(day, side)
		local out = {}
		for i, s in ipairs(slots) do
			local id = s.id or "c" .. i
			got[id], here[id] = s.got, s.here
			out[i] = { id = id, creature = s.creature, rarity = s.rarity or "common", place = s.place, kind = s.kind or "town", surprise = s.surprise, after = s.after,
				from = s.from and now + s.from * 3600 or day * 86400, to = s.to and now + s.to * 3600 or (day + 1) * 86400 }
		end
		return { day = day, side = side, slots = out }
	end
	S.Spots(S.Day(now), S.Side())
	S.Got = function(day, id) return got[id] == true or saved(day, id) end
	S.Here = function(spot) return here[spot.id] or { here = false, bars = 0, reason = "continent" } end
end

M.HERE = { here = true, bars = 5 }
function M.away(bars) return { here = false, bars = bars, yards = 400 } end

-- the flight paths: known names of nodes, the continents counted
function M.flights(W, known, seen)
	local side, map = W.Faction() == "A" and "A" or "H", {}
	for id, n in pairs(W.TAXI.nodes) do
		if known == "all" or type(known) == "number" and id % known == 0 then map[id] = n[5]:find(side, 1, true) and true or nil end
	end
	W.Char().fly = { side = side, known = map, seen = seen or { [0] = 1, [1] = 1 } }
	W.db.explore = { opened = true }
end

-- open drivers to these places: { place, price }
function M.drivers(W, list)
	for i, d in ipairs(list) do
		local name = d[3] or CREW[(i - 1) % #CREW + 1]
		local key = name:gsub(" ", ""):lower() .. i
		W.drivers[key] = { key = key, name = name, short = name:match("^%S+"), addr = name, dest = d[1], state = "open", price = d[2], heard = W.Now() }
	end
end

-- the album: { s1 = { n =, where =, best =, clean = } }
function M.album(W, list)
	local n = 0
	for _, e in pairs(list) do
		n = n + 1
		e.first = e.first or W.Stow.Now() - n * 86400
	end
	W.db.stow = { list = list, toast = true }
end

M.ALBUM = {
	s1 = { n = 12, where = "Ratchet", best = 24, clean = true, first = 1766000000 }, s2 = { n = 3, where = "The Barrens", best = 41, first = 1765800000 },
	s4 = { n = 1, where = "Light's Hope Chapel", best = 63, clean = true, first = 1765600000 },
}
function M.albumCopy()
	local out = {}
	for id, e in pairs(M.ALBUM) do
		out[id] = {}
		for k, v in pairs(e) do out[id][k] = v end
	end
	return out
end

-- a usual day: nobody here, one here, all of them picked up
M.DAY = {
	{ creature = "s8", rarity = "rare", place = "Gadgetzan", from = -0.5, to = 0.5, here = { here = false, bars = 3 } },
	{ creature = "s2", place = "The Barrens", kind = "zone", here = { here = false, bars = 4 } },
	{ creature = "s6", place = "Stranglethorn Vale", kind = "zone" },
	{ creature = "s3", rarity = "uncommon", place = "Orgrimmar", kind = "city", from = -1, to = 3, here = { here = false, bars = 5 } },
	{ creature = "s1", place = "Desolace", kind = "zone", got = true },
}
function M.day(change)
	local out = {}
	for i, s in ipairs(M.DAY) do
		local t = {}
		for k, v in pairs(s) do t[k] = v end
		for k, v in pairs(change and change[i] or {}) do t[k] = v end
		out[i] = t
	end
	return out
end

M.PRICES = { { "Gadgetzan", 50000 }, { "Orgrimmar", 15000 }, { "Booty Bay", 125000 }, { "Light's Hope Chapel", 30000 }, { "Ratchet", 20000 } }

return M
