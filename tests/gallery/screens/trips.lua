-- Rider: the Trips tab. (Also the example tests/gallery/README.md points at: a screen of today, on made-up data.)
local DAY = 86400

local function rides(now, n)
	local places, crew = { "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff" }, { "Mia Runner", "Nia Walker" }
	local out = {}
	for i = 1, n do
		out[i] = { dest = places[(i - 1) % #places + 1], driver = crew[(i - 1) % #crew + 1], at = now - (n - i) * DAY / 2,
			saved = 600, price = 5000, stars = i % 3 == 0 and 5 or nil }
	end
	return out
end

return {
	id = "trips",
	title = "Trips",
	side = "rider",
	files = { "UI/Rider/Trips.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Trips") end,
	frame = function(g) return g.UI.GetTab("Trips") end,
	data = function(g)
		g.W.db.rides = {}
		for i, r in ipairs(rides(g.env.GetServerTime(), g.data or 0)) do g.W.db.rides[i] = r end
		g.W.RebuildTotals() -- the rider's stats are counted from the trips
	end,
	-- the words stand in the screen's own frame, each a whole text of its own (tests/gallery/words.lua)
	states = {
		{ id = "empty", title = "no trip yet", shows = { "Trips", "Time saved", "New rider" } },
		{ id = "first", title = "one trip", data = 1, shows = { "Trips", "Time saved", "New rider" } },
		{ id = "many", title = "forty trips", data = 40, shows = { "Trips", "Time saved", "%s Rider" } },
	},
	-- the screen as it is today, found when this declaration was written; its rebuild takes them all out
	allow = {
		{ kind = "cut", state = "many", locale = "deDE,frFR,esES,esMX,ptBR,ruRU", words = { { "the top level. Legend.", part = true } }, known = "the level card's grey line is cut short in translations" },
		{ kind = "cut", state = "empty,first", locale = "koKR", words = { { "%s more to %s", part = true } }, known = "the level card's grey line is cut short in Korean" },
		{ kind = "cut", state = "empty", locale = "frFR,ptBR,koKR", words = { "No trips yet. Your first ride shows up here." }, known = "wide: the line of an empty list is cut short in translations" },
		{ kind = "under", state = "many", locale = "deDE,frFR,esES,esMX,ptBR", words = { "Your trips" }, known = "wide: \"Scroll for more\" lies over the heading \"Your trips\" when the chips take a third row" },
		{ kind = "under", state = "many", locale = "esES", words = { "%d trips" }, known = "wide: \"Scroll for more\" lies over the count beside \"Your trips\" when the chips take a third row" },
		{ kind = "overlap", state = "many", locale = "deDE,frFR,esES,esMX,ptBR", words = { "Your trips", "Scroll for more" }, known = "wide: \"Scroll for more\" lies over the heading \"Your trips\" when the chips take a third row" },
	},
}
