-- Rider: one driver's page (UI/Rider/Confirm.lua): who, where to, the price, and Request.
-- The states are made up in tests/v3_slots_request/states.lua, which the tests of these pages read too.
local tests = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):gsub("gallery/screens/[^/]*$", "")
local World = assert(loadfile(tests .. "v3_slots_request/states.lua"))()

return {
	id = "slots_request_driver",
	title = "One driver",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/Confirm.lua" },
	parent = "window",
	data = World.setUp,
	open = function(g) World.open(g, "driver") end,
	frame = function(g) return g.UI.state.screens.confirm.frame end,
	states = World.gallery("driver"),
	allow = {
		{ kind = "words", state = "all", locale = "enUS,esES,esMX", key = "^words$", reason = "everything a driver's page can say at once, which no player meets (danger, the driver's note, a flight to compare with, a group to leave): up to 81 words, budget 70" },
		{ kind = "cut", state = "long", locale = "zhCN,zhTW", words = { "Mia and Friends Overland Summoning Company" }, reason = "42 letters, more than the 32 a driver can type as a name for the service: in Chinese letters it needs a third line" },
	},
}
