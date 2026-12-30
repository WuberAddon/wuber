-- Rider: the row "Which server type are you on?" on Ride home (UI/InFlight.lua), for a server whose type nobody has told Wuber.
-- g.data: drivers (one is listed), claims (what others here said), mine (the type the player picked), doubt (the other type enough of them
-- say), region (the one tapped)
local function setUp(g)
	local W, d = g.W, g.data
	W.SetAdvanced(true)
	W.db.suggestions, W.db.groupFinder, W.db.heardSellers, W.db.eatsOff = false, false, false, true
	W.HelperStatus = function() return "none" end
	W.Ruleset = function() return d.mine end
	W.RulesetDoubt = function() return d.doubt end
	W.RealmClaims = function() return d.claims or {} end
	W.drivers = {}
	if d.drivers then
		W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 10000, state = "open", queue = 0, team = 3, crew = 3,
			service = "Mia's Rides", heard = g.env.GetTime() }
	end
end

local function look(g)
	g.UI.Show("home")
	g.wait(62) -- (others get a minute to say it first)
	setUp(g)
	g.UI.Refresh(true)
	g.wait(2)
end
local function open(g)
	look(g)
	g.click(g.W.Mod("UI.Bird").RealmAskCard().row)
	g.wait(1)
	if g.data.region then
		g.W.Mod("UI.InFlight").Acts.region(g.data.region)
		g.UI.Refresh(true)
		g.wait(1)
	end
end

local ASK = "Which server type are you on?"
return {
	id = "home_realm",
	title = "Ride home: which server type",
	side = "rider",
	files = { "UI/InFlight.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = function(g) return g.UI.state.screens.home.frame end,
	data = setUp,
	words = { folded = 125, unfolded = 150 },
	states = {
		{ id = "row", title = "the row, nobody online", data = {}, after = look, shows = { ASK } },
		{ id = "open", title = "a click: the choices", data = {}, after = open, shows = { ASK, "PvP", "Not now" } },
		{ id = "guess", title = "others here say PvP", data = { claims = { A = "EU-PvP", B = "EU-PvP" } }, after = open, shows = { ASK, "PvP", "Not now" } },
		{ id = "doubt", title = "drivers listed, and others say another type than the player picked", data = { drivers = true, mine = "US-PvP", doubt = "US-PvE" }, after = open,
			shows = { "Drivers online", "PvE", "Not now" } },
	},
}
