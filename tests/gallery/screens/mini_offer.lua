-- Any player: the card that asks them into a Warlock's crew (UI/Driver/Mini.lua, UI.CrewOffer).
local function ask(name, service)
	return function(g) g.UI.CrewOffer(name, service) g.wait(1) end
end
-- the card of the week was there first: the offer stands beside it
local WEEK = { week = { rides = 12, saved = 5400, spent = 20000, topDriver = "Nia Walker", topCount = 3, medals = { "first" }, summons = 0, riders = 0, earned = 0, about = true }, rank = {} }
local function beside(g)
	g.W.Mod("UI.Weekly").Show("last", WEEK, false)
	g.wait(1)
	ask("Mia Runner", "Mia's Magic Taxi")(g)
end
return {
	id = "mini_offer",
	title = "The crew offer",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Driver/Mini.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 60 },
	open = function(g) g.UI.Toggle(false) g.wait(1) end,
	frame = function(g) return g.env.WuberCrewOffer end,
	states = {
		{ id = "crew", title = "a crew, with its service's name", after = ask("Mia Runner", "Mia's Magic Taxi"), shows = { "Yes", "No thanks", "Hide them", "Wuber · crew offer" } },
		{ id = "plain", title = "a crew without one", after = ask("Mia Runner"), shows = { "Yes", "No thanks", "Hide them" } },
		{ id = "raid", title = "summons for the player's own raid", after = ask("Mia Runner", "raid"), shows = { "Yes", "No thanks", "Hide them", "Wuber · raid summons" } },
		{ id = "long", title = "long names", after = ask("Wolfeschlegelst Hausenberg", "The Grand Undercity Summoning Company"), shows = { "Yes", "No thanks", "Hide them" } },
		{ id = "week", title = "beside the card of the week", after = beside, shows = { "Yes", "No thanks", "Hide them" } },
	},
}
