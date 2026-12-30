-- Rider: "Where to?", the first page of the plain Wuber: three places, somewhere else, and Summon me.
-- The states are made up in tests/v3_slots_request/states.lua, which the tests of these pages read too.
local tests = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):gsub("gallery/screens/[^/]*$", "")
local World = assert(loadfile(tests .. "v3_slots_request/states.lua"))()

return {
	id = "slots_request_where",
	title = "Where to?",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/Confirm.lua" },
	parent = "window",
	views = { "folded" },
	data = World.setUp,
	open = function(g) World.open(g, "where") end,
	frame = function(g) return g.UI.state.screens.home.frame end,
	states = World.gallery("where"),
}
