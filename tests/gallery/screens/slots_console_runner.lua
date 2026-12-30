-- Driver: the same row for somebody who is no Warlock and runs a service (their Warlock casts). See slots_console.lua.
local S = assert(loadfile("tests/v3_slots_console/scene.lua"))()

return {
	id = "slots_console_runner",
	title = "Drive tab: the row of a runner who is no Warlock",
	side = "driver",
	class = "MAGE",
	spot = "Undercity",
	files = { "UI/Driver/State.lua", "UI/Driver/Console.lua" },
	parent = "window",
	words = { folded = 130, unfolded = 190 },
	data = S.data,
	open = S.open,
	frame = S.frame,
	states = {
		{ id = "closed", title = "closed", data = { closed = true }, shows = { { "Closed", anywhere = true }, "Pause", "Advertise" } },
		{ id = "open", title = "open: the Warlock summons the next rider", data = { next = S.rider("Dan Miller", "joined"),
			plan = { title = "%s summons %s", who = { "Mia", "Dan" }, sub = "", color = "wait" } }, shows = { "Open", { "%s summons %s", anywhere = true }, "Skip", "Stop driving", "Pause" } },
	},
}
