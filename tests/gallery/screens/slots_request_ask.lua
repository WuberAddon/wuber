-- Rider: "Ask for a summon": a place is typed that nobody goes to (today's bounty, on the empty driver list).
-- The states are made up in tests/v3_slots_request/states.lua, which the tests of these pages read too.
local tests = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):gsub("gallery/screens/[^/]*$", "")
local World = assert(loadfile(tests .. "v3_slots_request/states.lua"))()

return {
	id = "slots_request_ask",
	title = "Ask for a summon",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/Confirm.lua" },
	parent = "window",
	data = World.setUp,
	open = function(g) World.open(g, "ask") end,
	frame = function(g) return g.UI.state.screens.home.frame end,
	states = World.gallery("ask"),
	allow = {
		{ kind = "clipped", state = "elsewhere", locale = "koKR", words = { "Nothing is paid now. You pay when you land." }, reason = "Korean: the last line at the lower edge of the page, which scrolls" },
	},
}
