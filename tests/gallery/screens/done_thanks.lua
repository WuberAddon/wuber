-- Rider: after a summon from a seller heard in chat, who isn't on Wuber.
local function data(g)
	local card = { key = "seller", name = g.data[1], place = g.data[2] }
	g.W.Heard.Card = function() return card end
end

return {
	id = "done_thanks",
	title = "Say thanks: after a summon from a seller heard in chat",
	side = "rider",
	files = { "UI/Rider/Done.lua" },
	parent = "window",
	views = { "folded" }, -- (a page of the ride never unfolds)
	words = { folded = 50 }, -- (its question, and what the button does before it is pressed)
	data = data,
	open = function(g)
		g.UI.Toggle(true)
		g.wait(4)
	end,
	frame = function(g) return g.UI.state.screens.thanks.frame end,
	states = {
		{ id = "short", title = "a short name", data = { "Bea Jones", "Undercity" }, shows = { "Undercity", "You're here", "Say thanks", "Done" } },
		{ id = "long", title = "the longest names", data = { "Bartholomewx Strongarm", "Light's Hope Chapel" },
			shows = { "Light's Hope Chapel", "You're here", "Say thanks", "Done" } },
	},
}
