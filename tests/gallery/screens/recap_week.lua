-- Rider and driver: the week on Wuber, the card outside the window, on made-up weeks.
local WEEK = "UI.Weekly"
local RANK = { n = 41, nextAt = 50, gained = 9 }

-- g.data: week (its numbers), medals (ids), rank, pop (the small card that comes by itself), window (Wuber's window is open)
local function names(W, ids)
	local out = {}
	for i, id in ipairs(ids or {}) do out[i] = W.MilestoneInfo(id).name end
	return out
end
local function open(g)
	local W, d = g.W, g.data
	local week, rank = { medals = names(W, d.medals), from = g.env.time({ year = 2026, month = 11, day = 9, hour = 0 }), to = g.env.time({ year = 2026, month = 11, day = 16, hour = 0 }) }, nil
	for k, v in pairs(d.week or {}) do week[k] = v end
	if d.rank then
		rank = { label = W.RANKS[2].label, nextLabel = W.RANKS[3].label }
		for k, v in pairs(RANK) do rank[k] = v end
	end
	if not d.window then g.UI.Toggle(false) end
	W.Mod(WEEK).Show(d.this and "this" or "last", { week = week, rank = rank }, not d.pop)
end

local RIDER = { rides = 5, saved = 4200, topDriver = "Mia", summons = 0, riders = 0, gold = 0 }
local DRIVER = { rides = 0, saved = 0, summons = 23, riders = 17, gold = 247500 }
local BOTH = { rides = 12, saved = 5400, about = true, topDriver = "Mia", summons = 23, riders = 17, gold = 247500 }
local LONG = { rides = 148, saved = 98400, about = true, topDriver = "Abcdefghijkl", summons = 1204, riders = 987, gold = 24755067 }
return {
	id = "recap_week",
	title = "Your week on Wuber",
	side = "rider",
	files = { "UI/Weekly.lua", "UI/Rider/Wrapped.lua" },
	parent = "screen",
	views = { "folded" },
	open = open,
	frame = function(g) return g.W.Mod(WEEK).Card() end,
	states = {
		{ id = "pop", title = "as it comes by itself", data = { week = BOTH, pop = true }, shows = { "Your week on Wuber", "See my week", "Not now" } },
		{ id = "rider", title = "a rider's week with a medal", data = { week = RIDER, medals = { "rides5" } },
			shows = { "Your week on Wuber", "As a rider", "Time saved", "Got it" } },
		{ id = "driver", title = "a driver's week", data = { week = DRIVER, rank = true }, shows = { "Your week on Wuber", "As a driver", "Got it" } },
		{ id = "both", title = "a rider's and a driver's week, three medals", data = { week = BOTH, medals = { "rides5", "explorer", "weekend" }, rank = true },
			shows = { "Your week on Wuber", "As a rider", "As a driver", "Got it" } },
		{ id = "long", title = "the longest words and numbers, six medals", data = { week = LONG, medals = { "rides5", "wuberhour_driver", "weekend", "tier2", "explorer", "first" }, rank = true },
			shows = { "Your week on Wuber", "As a rider", "As a driver", "+%d more" } },
		{ id = "medals", title = "only medals", data = { medals = { "explorer", "loyal" } }, shows = { "Your week on Wuber", "Got it" } },
		{ id = "this", title = "this week so far", data = { week = RIDER, this = true }, shows = { "This week so far", "Got it" } },
		{ id = "empty", title = "nothing yet", data = { this = true }, shows = { "This week so far", "Nothing yet this week. Your rides, summons and medals show up here.", "Got it" } },
	},
}
