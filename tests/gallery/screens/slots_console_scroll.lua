-- Driver: the warnings about a Scroll of Liminal Passage (UI/Driver/Console.lua): somebody's Mage casts one while they are booked for a
-- summon, came by it, was kicked for it, or arrived before the summon (a warning only). Inventory drive 3.6.
local S = assert(loadfile("tests/v3_slots_console/scene.lua"))()
local warn = S.warning

return {
	id = "slots_console_scroll",
	title = "Drive tab: warnings about a scroll",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Console.lua" },
	parent = "window",
	words = { folded = 150, unfolded = 210 },
	data = S.data,
	open = S.open,
	frame = S.frame,
	states = {
		{ id = "casting", title = "a Mage casts one now: Kick & Block", data = { warn = { warn("casting", "Cora Frost") } },
			shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Scroll cast detected", "%s · Mage is casting Scroll of Liminal Passage", "Kick & Block", "Dismiss" } },
		{ id = "two", title = "two cast at once", data = { warn = { warn("casting", "Cora Frost"), warn("casting", "Dora Vale") } }, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Scroll cast detected", "Kick & Block" } },
		{ id = "hopped", title = "came by the scroll: ask the hop fee", data = { warn = { warn("hopped", "Cora Frost", 5000) } },
			shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Hopped with a scroll", "Ask hop fee (%s)", "Block", "Dismiss" } },
		{ id = "autokick", title = "Wuber kicked and blocked them", data = { warn = { warn("autokick", "Cora Frost") } }, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Scroll abuse blocked", "Unblock", "Dismiss" } },
		{ id = "early", title = "arrived before the summon: a warning only", data = { warn = { warn("early", "Cora Frost") } },
			shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Arrived early (warn only)", "Block", "Dismiss" } },
		{ id = "mixed", title = "a cast, a hop and an early one", views = { "folded" }, data = { warn = { warn("casting", "Cora Frost"), warn("hopped", "Dora Vale"), warn("early", "Edda Snow") } },
			shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Scroll cast detected", "Kick & Block" } },
		{ id = "fight", title = "in a fight: nobody can be kicked", views = { "folded" }, data = { advert = "combat", warn = { warn("casting", "Cora Frost") } }, after = S.fight,
			shows = { "In combat", "Scroll cast detected", "Dismiss" } },
	},
}
