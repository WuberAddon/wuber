-- Rider: a place's page: any open driver to it, up to a price.
-- The states are made up in tests/v3_slots_request/states.lua, which the tests of these pages read too.
local tests = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):gsub("gallery/screens/[^/]*$", "")
local World = assert(loadfile(tests .. "v3_slots_request/states.lua"))()

return {
	id = "slots_request_place",
	title = "A place",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/Confirm.lua" },
	parent = "window",
	data = World.setUp,
	open = function(g) World.open(g, "place") end,
	frame = function(g) return g.UI.state.screens.confirm.frame end,
	states = World.gallery("place"),
}
