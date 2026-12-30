-- The line at the top of the open window (UI/Moments.lua): what the player earned, one thing at a time. A milestone, a level, the driver's
-- new title, first fare and Pioneer Driver claim, a Mage's new delivery title.
local function driver(g, n, more)
	local ch = g.W.Char()
	ch.rank = { n = n, seen = {} }
	ch.pioneerClaimSeen, ch.firstFareSeen, ch.firstFare = true, true, nil
	for k, v in pairs(more or {}) do ch[k] = v end
end

local function data(g)
	local W, d = g.W, g.data
	if d.ids then W.db.milestoneNews = { { id = d.ids[1], ids = d.ids } } end
	if d.mage then W.db.milestoneNews = { { mage = d.mage } } end
	if d.gold then W.VigGold = function() return true end end
	if d.title then driver(g, d.title) W.Char().rank.cardRung = 2 end
	if d.fare then driver(g, 1, { firstFare = { copper = 5000, who = "Dan Miller" } }) W.Char().firstFareSeen = nil end
	if d.claim then
		W.PIONEER_LEFT = 50
		driver(g, 420)
		W.Char().rank.cardSeen, W.Char().pioneerClaimSeen = 99, nil
	end
end

return {
	id = "news_line",
	title = "What you earned: the line at the top of the window",
	side = "rider",
	files = { "UI/Moments.lua" },
	parent = "window",
	data = data,
	open = function(g)
		g.UI.Toggle(true)
		g.wait(3)
	end,
	frame = function(g)
		local line = g.UI.state.pop
		if not (line and line:IsVisible()) then -- (one that has had its seconds: the window opens again for the next look)
			data(g)
			g.UI.Toggle(false)
			g.wait(1)
			g.UI.Toggle(true)
			g.wait(3)
		end
		return g.UI.state.pop
	end,
	allow = {
		{ kind = "outside", state = "milestone,several,level,gold,title,fare,claim,mage", key = "outside WuberFrame$", reason = "the line stands over the phone's status line, which is on the phone's body round the window (Phone.lua's own is allowed too)" },
	},
	words = { folded = 85, unfolded = 110 }, -- (Ride home under it)
	states = {
		{ id = "milestone", title = "a milestone", data = { ids = { "rides10" } }, shows = { "%s unlocked!" } },
		{ id = "several", title = "three at once", data = { ids = { "explorer", "weekend", "nightowl" } }, shows = { "%s unlocked!" } },
		{ id = "level", title = "a new level", data = { ids = { "tier3" } }, shows = { "You're a %s rider!" } },
		{ id = "gold", title = "gold", data = { ids = { "loyal" }, gold = true }, shows = { "%s unlocked!" } },
		{ id = "title", title = "a driver's new title", data = { title = 10 }, shows = { { "New title", part = true } } },
		{ id = "fare", title = "the first fare", data = { fare = true }, shows = { { "First fare!", part = true } } },
		{ id = "claim", title = "a Pioneer Driver place", data = { claim = true }, shows = { "You can claim a Pioneer Driver place." } },
		{ id = "mage", title = "a Mage's new title, two lines", data = { mage = 6 }, shows = { "Employee of the Month. The plaque is conjured; it vanishes in 15 minutes." } },
	},
}
