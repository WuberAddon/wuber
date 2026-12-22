-- Driver: the riders in the small console over the game (UI/Driver/Rows.lua draws its rows; the frame belongs to UI/Driver/Mini.lua).
local base = assert(loadfile("tests/gallery/screens/queue.lua"))()
local from = {}
for _, s in ipairs(base.states) do from[s.id] = s end
local states = {}
for _, id in ipairs({ "asking", "coming", "summon", "landed", "friend", "long" }) do
	local data = from[id].data
	if id == "summon" then -- (while you summon somebody yourself the big button is all there is over the game)
		data = { riders = { data.riders[2], data.riders[3], data.riders[4] }, engine = data.engine }
	end
	states[#states + 1] = { id = id, title = from[id].title, data = data, shows = { { "Options", part = true } } }
end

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
