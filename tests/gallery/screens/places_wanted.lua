-- Driver: "What riders want", the sheet the bounty line opens (UI/Driver/Demand.lua).
local function bounty(place, riders, low, high, newest) return { place = place, riders = riders, low = low, high = high, newest = newest } end
local WORDS = { "What riders want", "Places nobody summons to right now", "A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold." }
local function with(...)
	local out = { unpack(WORDS) }
	for _, s in ipairs({ ... }) do out[#out + 1] = s end
	return out
end

return {
	id = "places_wanted",
	title = "What riders want",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Demand.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 85 }, -- (full rows of today; the new drawing should need fewer)
	data = function(g)
		g.W.Bounty.Demand = function() return g.data or {} end
		g.W.DestHere = function() return "Undercity" end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.W.Driver.ShowSheet("demand")
	end,
	frame = function(g) return g.UI.drive.screens.demand.frame end,
	states = {
		{ id = "empty", title = "nobody asks", shows = with("Nobody is asking for a place right now.") },
		{ id = "elsewhere", title = "one place, not here", data = { bounty("Gadgetzan", 1, 7500, 7500, 30) }, shows = with("Gadgetzan", "Serve it") },
		{ id = "here", title = "one place, here", data = { bounty("Undercity", 2, 5000, 10000, 600) }, shows = with("Undercity", "Serve it") },
		{ id = "five", title = "five places", data = { bounty("Undercity", 5, 5000, 20000, 60), bounty("Light's Hope Chapel", 4, 10000, 10000, 120),
			bounty("Ratchet", 3), bounty("Booty Bay", 2, 10000, 15000, 3600), bounty("Gadgetzan", 1, 500, 900, 90) },
			shows = with("Undercity", "Gadgetzan", "Serve it") },
	},
	allow = {
		{ kind = "cut", state = "here,five", locale = "esES,ptBR", words = { { "newest %s", part = true } }, known = "today's drawing, goes with the new one: riders, prices and age do not fit on one line" },
		{ kind = "cut", state = "elsewhere", locale = "ptBR", words = { { "newest %s", part = true } }, known = "today's drawing, goes with the new one: riders, prices and age do not fit on one line" },
		{ kind = "words", state = "five", locale = "frFR", key = "^words$", known = "today's drawing, goes with the new one: 95 words in French where 85 are allowed" },
	},
}
