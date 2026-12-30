-- Rider: the two games that pick a Stowaway up, and the finished card.
local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")

local SPOT = { s1 = { id = "c1", creature = "s1", rarity = "common", place = "The Barrens", kind = "zone" },
	snow = { id = "c1", creature = "s1", rarity = "common", place = "Winterspring", kind = "zone" }, ash = { id = "c1", creature = "s7", rarity = "common", place = "Desolace", kind = "zone" },
	s3 = { id = "c1", creature = "s3", rarity = "uncommon", place = "Winterspring", kind = "zone" },
	s5 = { id = "c1", creature = "s5", rarity = "uncommon", place = "Stranglethorn Vale", kind = "zone" } }

-- plays the game until it is over: the pad kept under the creature, or the runes in their order (after some misses)
local function stage(g) return g.UI.state.screens.stowGame end
local function finish(g)
	local s = stage(g)
	local game = s.game
	for _ = 1, 4000 do
		if game.done then break end
		if game.h < game.y - 44 then game:press() else game:release() end
		g.wait(0.05)
	end
	g.wait(3)
end

return {
	id = "explore_game",
	title = "Stowaways: the games",
	side = "rider",
	files = { "UI/Stow/Stage.lua", "UI/Stow/Card.lua" },
	open = function(g)
		local d = g.data or {}
		g.W.Stow.OpenStage(SPOT[d.who or "s1"], g.W.Stow.Day(g.W.Stow.Now()))
		g.wait(d.wait or 1)
	end,
	frame = function(g) return stage(g).frame end,
	data = function(g)
		local d = g.data or {}
		M.spots(g.W, d.spots or M.day())
		M.album(g.W, M.albumCopy())
		local make = g.W.Stow.NewGame
		g.W.Stow.NewGame = function(kind, rarity, _, o) return make(kind, rarity, 7, o) end -- (the same game each time)
	end,
	views = { "folded" },
	words = { folded = 60 },
	states = {
		{ id = "lift", title = "Give it a lift", shows = { "Give it a lift", "Hold the mouse button to raise the pad. Keep it under %s." } },
		{ id = "lift_going", title = "the ring fills", data = { who = "s5" }, after = function(g)
			local game = stage(g).game
			for _ = 1, 60 do
				if game.progress > 0.55 then break end
				if game.h < game.y - 44 then game:press() else game:release() end
				g.wait(0.05)
			end
		end, shows = { "Give it a lift" } },
		{ id = "address", title = "Repeat the address", data = { who = "s3", wait = 1.6 }, shows = { "Repeat the address", "Watch the runes, then click them in the same order." } },
		{ id = "done", title = "picked up", after = finish, shows = { "Picked up!", "%s joined your Passenger list", "Passenger list" } },
		{ id = "done_snow", title = "picked up where the light is the brightest", data = { who = "snow" }, after = finish, shows = { "Picked up!" } },
		{ id = "done_ash", title = "picked up where the light is red", data = { who = "ash" }, after = finish, shows = { "Picked up!" } },
		{ id = "another", title = "picked up, and there is a second one", data = { spots = { { creature = "s1", place = "The Barrens", kind = "zone", here = M.HERE },
			{ creature = "s6", place = "The Barrens", kind = "zone", here = M.HERE, surprise = true, after = "c1" } } }, after = finish,
			shows = { "Picked up!", "Wait. There is another one.", "Pick it up", "Passenger list" } },
	},
	allow = {
		{ kind = "boxes", state = "lift,lift_going", key = "Card%.lua:%d+ Frame", reason = "the game itself: the pad rises to the creature and touches it" },
	},
}
