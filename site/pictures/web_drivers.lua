-- The driver list for the guides: a lively evening (drivers), and the same with Sort and Open now (open_now)
local D = dofile("tests/gallery/screens/drivers.lua")
local function s(name, place, price, more)
	local m = { rank = nil }
	for k, v in pairs(more or {}) do m[k] = v end
	return { name, place, price, m }
end
local LIST = {
	s("Mia Runner", "Undercity", 10000, { rank = 640, avgSummon = 45 }), s("Nia Walker", "Ratchet", 11000, { rank = 120 }), s("Bob Stone", "Thunder Bluff", 12500),
	s("Ola Reed", "Gadgetzan", 12500, { rank = 120 }), s("Ivy Dusk", "Feathermoon Stronghold", 15000), s("Sam Oak", "Stranglethorn Vale", 15000, { rank = 310 }),
	s("Vex Hollow", "Booty Bay", 17500), s("Una Fell", "Everlook", 20000), s("Rex Barrow", "Kargath", 20000), s("Ada Finch", "Light's Hope Chapel", 25000, { rank = 120 }),
	s("Kip Fern", "Orgrimmar", 25000), s("Zoe Quill", "Undercity", 27500), s("Tom Reed", "Ratchet", 30000), s("Lou Vale", "Gadgetzan", 30000, { state = "busy", queue = 2 }),
}
local OPEN = { LIST[1], LIST[2], LIST[3], LIST[5], LIST[7], LIST[8], LIST[10], s("Kip Fern", "Orgrimmar", 27500),
	s("Ola Reed", "Gadgetzan", 12500, { state = "busy", queue = 2 }), s("Sam Oak", "Stranglethorn Vale", 15000, { state = "busy", queue = 1 }), s("Rex Barrow", "Kargath", 20000, { seats = 0 }) }
D.id, D.allow = "web_drivers", nil
D.states = {
	{ id = "drivers", data = { drivers = LIST }, shows = { "Ride" } },
	{ id = "open_now", data = { drivers = OPEN, bar = true, free = true, order = "price" }, shows = { "Ride", "Open now" } },
}
return D
