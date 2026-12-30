-- The cards of UI/Moments.lua: the driver's new title and the first fare, each opened by a click on its line in the
-- window (news_line.lua). In the narrow form and the wide one they are the same.
-- the driver's saved count, and what the engine tells of it
local function driver(g, n, more)
	local ch = g.W.Char()
	ch.rank = { n = n, seen = {} }
	ch.pioneerClaimSeen, ch.firstFareSeen, ch.firstFare = true, true, nil
	for k, v in pairs(more or {}) do ch[k] = v end
	g.env.IsInGuild = function() return g.data.guild ~= false end
end

local function press(g) -- (the line in the open window, and a click on it)
	g.UI.Toggle(true)
	g.wait(3)
	g.click(g.UI.state.pop)
	if g.data.joins then -- (a group or the guild comes while the card is open)
		g.wait(1)
		g.env.IsInGuild = function() return true end
		g.UI.Refresh(true)
	end
end

local SHOW = {
	title = function(g)
		driver(g, g.data.n)
		g.W.Fire("DRIVE_RANK", g.data.n, g.data.rung, g.W.RANKS[g.data.rung].title, true)
		press(g)
	end,
	fare = function(g)
		driver(g, g.data.n or 1, { firstFareSeen = false, firstFare = { copper = g.data.copper or 5000, who = g.data.who or "Dan Miller" } })
		g.W.Char().firstFareSeen = nil
		press(g)
	end,
}
local CARD = { title = "rankCard", fare = "rankCard" }

return {
	id = "moments",
	title = "Moments: the driver's news",
	side = "rider",
	files = { "UI/Moments.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 100 }, -- (the open window is beside the card)
	open = function(g)
		SHOW[g.data.show](g)
		g.wait(1.5)
	end,
	frame = function(g)
		return g.UI.state[CARD[g.data.show]]
	end,
	states = {
		{ id = "title", title = "a new title", data = { show = "title", n = 10, rung = 2 }, shows = { "New title", "Tell the guild" } },
		{ id = "title_top", title = "a top title, gold", data = { show = "title", n = 20000, rung = 11 }, shows = { "New title", "Tell the guild" } },
		{ id = "title_alone", title = "no guild: nobody to tell", data = { show = "title", n = 10000, rung = 10, guild = false }, shows = { "New title" } },
		{ id = "first_fare", title = "the first fare", data = { show = "fare" }, shows = { "First fare!", "Tell the guild" } },
		{ id = "fare_long", title = "the first fare, a long name and a big fare", data = { show = "fare", who = "Wolfgangbert Runner", copper = 1234567, n = 9 }, shows = { "First fare!", "Tell the guild" } },
		{ id = "fare_joins", title = "the button comes while the card is open", data = { show = "fare", who = "Wolfgangbert Runner", guild = false, joins = true }, shows = { "First fare!", "Tell the guild" } },
		{ id = "title_joins", title = "a new title, the same", data = { show = "title", n = 10, rung = 2, guild = false, joins = true }, shows = { "New title", "Tell the guild" } },
	},
}
