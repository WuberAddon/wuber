-- Rider: the Stowaways page of its own (from the Settings, the toast, the chip on "Where to?" and back from a game).
local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")

local GOT = { got = true }
local function all(here) return M.day({ { here = here }, { here = here }, { here = here }, { here = here } }) end

return {
	id = "explore_stow",
	title = "Stowaways",
	side = "rider",
	files = { "UI/Stow/Card.lua" },
	open = function(g) g.W.Stow.OpenShelf() g.wait(2) end,
	frame = function(g) return g.UI.state.screens.stow.frame end,
	data = function(g)
		local d = g.data or {}
		M.spots(g.W, d.spots or M.day())
		M.album(g.W, d.album or M.albumCopy())
		M.drivers(g.W, d.drivers or M.PRICES)
		if d.noside then g.W.Stow.Side = function() return nil end end
		if d.guild then g.W.GuildRideWith = function(driver) return driver ~= nil end end
	end,
	views = { "folded" },
	words = { folded = 110 },
	states = {
		{ id = "out", title = "a usual day", shows = { "Stowaways", "Rare: %s, %s to %s", "Jetlag" } },
		{ id = "guild", title = "the drivers there are guild mates", data = { guild = true }, shows = { "Stowaways", "On the house" } },
		{ id = "here", title = "one is where you stand", data = { spots = M.day({ [2] = { here = M.HERE } }) },
			shows = { "Stowaways", "A Stowaway is here!", "Pick it up" } },
		{ id = "two", title = "two at one place: the second has its own button", data = { spots = M.day({ { got = true }, { here = M.HERE },
			{ here = M.HERE, place = "The Barrens" } }) }, shows = { "A Stowaway is here!", "Pick it up", "Detour" } },
		{ id = "another", title = "the second one where the first was picked up", data = { spots = M.day({ [2] = { got = true },
			[3] = { here = M.HERE, place = "The Barrens", surprise = true, after = "c2" } }) }, shows = { "Wait. There is another one.", "Pick it up" } },
		{ id = "dungeon", title = "inside a dungeon", data = { spots = all({ here = false, bars = 0, reason = "instance" }) },
			shows = { "Step outside to look" } },
		{ id = "finding", title = "no position yet", data = { spots = all({ here = false, bars = 0, reason = "finding" }) }, shows = { "Finding you..." } },
		{ id = "done", title = "all of today's picked up", data = { spots = M.day({ GOT, GOT, GOT, GOT }) },
			shows = { "All of today's Stowaways picked up.", "Next spot at %s." } },
		{ id = "one", title = "a single one, nobody drives there, nobody on board", data = { spots = { M.DAY[3] }, album = {}, drivers = {} },
			shows = { "Detour", "Passenger list" } },
		{ id = "noside", title = "the game has not said which side you are on", data = { noside = true }, shows = { "Stowaways", "Finding you...", "Passenger list" } },
	},
}
