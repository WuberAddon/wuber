-- Driver: the riders in the small console over the game (UI/Driver/Rows.lua draws its rows; the frame belongs to UI/Driver/Mini.lua).
local base = assert(loadfile("tests/gallery/screens/queue.lua"))()
local from = {}
for _, s in ipairs(base.states) do from[s.id] = s end
local states = {}
-- (while people have the summon window the big button and this console are away in the fake game: "summon" is in queue.lua)
for _, id in ipairs({ "asking", "coming", "landed", "friend", "long" }) do
	states[#states + 1] = { id = id, title = from[id].title, data = from[id].data, shows = { { "Options", part = true } } }
end
-- (two places served, and riders worth a gift: the place is there first, the gift where there is room beside it)
states[#states + 1] = { id = "gift", title = "two places, and riders to give a ride", shows = { { "Light's Hope Chapel", part = true } }, data = {
	engine = { stations = true },
	riders = {
		{ source = "wuber", glows = 12, rides = 12, station = "Undercity" },
		{ source = "wuber", glows = 12, rides = 12, station = "Light's Hope Chapel" },
		{ state = "arrived", price = 125000, station = "Light's Hope Chapel" },
		{ state = "arrived", gifted = true, giftHeld = {}, price = 125000, station = "Undercity" },
	},
} }

return {
	id = "queue_mini",
	title = "The small console: the riders",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Rows.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 110 },
	data = base.data,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		g.UI.Toggle()
		g.wait(2)
		g.W.Driver.SyncMini()
		g.wait(2)
	end,
	frame = function(g) return g.env.WuberDriveMini end,
	states = states,
}
