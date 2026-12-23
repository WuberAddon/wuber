-- The cards that come by themselves with the window shut (UI/Moments.lua): a milestone, a level, the driver's new title, the first fare, the
-- Pioneer Driver claim, a raincheck offered. In the narrow form and the wide one they are the same: they stand on the game's own screen.
-- the driver's saved count, and what the engine tells of it
local function driver(g, n, more)
	local ch = g.W.Char()
	ch.rank = { n = n, seen = {} }
	ch.pioneerClaimSeen, ch.firstFareSeen, ch.firstFare = true, true, nil
	for k, v in pairs(more or {}) do ch[k] = v end
	g.env.IsInGuild = function() return g.data.guild ~= false end
end

local SHOW = {
	medal = function(g)
		if g.data.vig then g.W.VigGold = function() return true end end
		g.UI.Celebrate(g.data.ids[1], g.data.ids)
	end,
	title = function(g)
		driver(g, g.data.n)
		g.W.Fire("DRIVE_RANK", g.data.n, g.data.rung, g.W.RANKS[g.data.rung].title, true)
	end,
	fare = function(g)
		driver(g, g.data.n or 1, { firstFareSeen = false, firstFare = { copper = g.data.copper or 5000, who = g.data.who or "Dan Miller" } })
		g.W.Char().firstFareSeen = nil
		g.UI.RankCard()
	end,
	claim = function(g)
		g.W.PIONEER_LEFT = 50
		driver(g, 420, { firstFareSeen = true })
		local ch = g.W.Char()
		ch.rank.cardSeen, ch.pioneerClaimSeen = 99, nil
		g.W.Ruleset = function() return g.data.realm end
		g.UI.RankCard()
		if g.data.open then
			g.wait(0.5)
			g.UI.state.rankCard:showDetails()
		end
	end,
	raincheck = function(g)
		local rc = { id = "g1", state = "offered", driver = g.data.driver or "Anita Lift", cover = g.data.cover, expires = g.data.day and g.env.time() + 6 * 86400 or nil }
		g.W.Raincheck.Mine = function() return { rc } end
		g.UI.RaincheckOffer()
	end,
}
local CARD = { medal = "pop", title = "rankCard", fare = "rankCard", claim = "rankCard", raincheck = "rcOffer" }

return {
	id = "moments",
	title = "Moments: the cards that come by themselves",
	side = "rider",
	files = { "UI/Moments.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 32 },
	open = function(g)
		g.wait(3)
		SHOW[g.data.show](g)
		g.wait(1.5)
	end,
	frame = function(g)
		local card = g.UI.state[CARD[g.data.show]]
		if g.data.show == "medal" and not (card and card:IsVisible()) then -- (one that has had its seconds comes again for the next look)
			g.UI.Celebrate(g.data.ids[1], g.data.ids)
			g.wait(1.5)
			card = g.UI.state.pop
		end
		return card
	end,
	states = {
		{ id = "milestone", title = "a milestone", data = { show = "medal", ids = { "rides10" } }, shows = { "Milestone" } },
		{ id = "several", title = "three at once: the others are counted", data = { show = "medal", ids = { "explorer", "weekend", "nightowl" } }, shows = { "Milestone" } },
		{ id = "level", title = "a new level", data = { show = "medal", ids = { "tier3" } }, shows = { "Level up" } },
		{ id = "vig", title = "gold", data = { show = "medal", ids = { "loyal" }, vig = true }, shows = { "Milestone" } },
		{ id = "title", title = "a new title", data = { show = "title", n = 10, rung = 2 }, shows = { "New title", "Tell the guild" } },
		{ id = "title_top", title = "a top title, gold", data = { show = "title", n = 20000, rung = 11 }, shows = { "New title", "Tell the guild" } },
		{ id = "title_alone", title = "no guild: nobody to tell", data = { show = "title", n = 10000, rung = 10, guild = false }, shows = { "New title" } },
		{ id = "first_fare", title = "the first fare", data = { show = "fare" }, shows = { "First fare!", "Tell the guild" } },
		{ id = "claim", title = "420 summons", data = { show = "claim" }, shows = { "Pioneer Driver", "Show my claim" } },
		{ id = "claim_open", title = "what the driver takes a picture of", data = { show = "claim", open = true, realm = "EU-PvE" }, shows = { "Pioneer Driver" } },
		{ id = "claim_unknown", title = "a realm nobody knows", data = { show = "claim", open = true }, shows = { "Realm type: not known. Please write it in your post." } },
		{ id = "raincheck", title = "a raincheck offered", data = { show = "raincheck", cover = 5000, day = true }, shows = { "Raincheck", "Accept", "No thanks" } },
		{ id = "raincheck_long", title = "a long name, no date", data = { show = "raincheck", driver = "Wolfgangbert Runner", cover = 125000 }, shows = { "Raincheck", "Accept", "No thanks" } },
	},
}
