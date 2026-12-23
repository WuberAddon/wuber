-- Driver: the riders in the small console over the game (UI/Driver/Rows.lua draws its rows; the frame belongs to UI/Driver/Mini.lua).
local base = assert(loadfile("tests/gallery/screens/queue.lua"))()
local from = {}
for _, s in ipairs(base.states) do from[s.id] = s end
local states = {}
-- (while people have the summon window the big button and this console are away in the fake game: "summon" is in queue.lua)
for _, id in ipairs({ "asking", "coming", "landed", "friend", "long" }) do
	states[#states + 1] = { id = id, title = from[id].title, data = from[id].data, shows = { { "Options", part = true } } }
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
	allow = {
		{ kind = "tofu", state = "long", locale = "zhCN", key = "^tofu .* É[^ ]* Fonts", reason = "a name as European realms have them, for its length: no character on a Chinese realm is called so" },
	},
}
