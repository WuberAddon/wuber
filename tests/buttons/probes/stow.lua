-- Probe rows for the Stowaways screens' own controls (stow_shelf, stow_stage_lift, stow_stage_address, stow_payoff,
-- stow_list) and for the Stowaways at the bottom of "Where to?" (where_to_empty, where_chip_*), run by tests/buttons/stow_probes_test.lua.
local function screen(ctx) return ctx.W.UI.state.screen end
-- the game page a control sits on
local function stage(ctx)
	local f = ctx.ctl.f
	while f and not f.wuberStage do f = f:GetParent() end
	return f and f.wuberStage
end

return {
	{
		id = "[back] <Button> @Window.lua",
		on = "stow_shelf",
		does = "The shelf's back button returns to Ride home.",
		check = function(ctx) assert(screen(ctx) == "home", "not home: " .. tostring(screen(ctx))) end,
	},
	{
		id = "Hitch <Button> @Card.lua",
		on = "stow_shelf",
		does = "A Stowaway's row opens that spot's place page (the confirm page when a driver there can be booked at once).",
		check = function(ctx) assert(screen(ctx) == "place" or screen(ctx) == "confirm", "not the place: " .. tostring(screen(ctx))) end,
	},
	{
		id = "Passenger list <Button> @Card.lua",
		on = "stow_shelf",
		does = "Passenger list opens the list of every Stowaway picked up and the shadows still to find.",
		check = function(ctx) assert(screen(ctx) == "stowList", "not the list: " .. tostring(screen(ctx))) end,
	},
	{
		id = "[back] <Button> @Window.lua",
		on = "stow_stage_lift",
		does = "The game page's back button leaves the (demo) game.",
		check = function(ctx) assert(screen(ctx) == "home", "not home: " .. tostring(screen(ctx))) end,
	},
	{
		id = "[glow] <Button> @Stage.lua",
		on = "stow_stage_lift",
		does = "A click on the play area raises the pad and lets it go again.",
		check = function(ctx)
			local s = stage(ctx)
			assert(s and s.game and not s.game.held, "the pad is still held")
		end,
	},
	{
		id = "[circle] <Button> @Stage.lua",
		on = "stow_stage_address",
		does = "A rune clicked when the game listens counts as a hit or a miss.",
		setup = function(ctx)
			local s
			for _, ctl in ipairs(ctx.Lib.controls(ctx)) do
				if ctl.id == "[circle] <Button> @Stage.lua" then
					local f = ctl.f
					while f and not f.wuberStage do f = f:GetParent() end
					s = f and f.wuberStage
					break
				end
			end
			assert(s, "no game page")
			for _ = 1, 400 do
				if s.game.phase == "listen" then break end
				ctx.w:advance(0.05)
			end
			ctx.game = s.game
		end,
		check = function(ctx)
			local g = ctx.game
			assert(g.pos == 1 or g.misses == 1, "the click did not count: pos " .. tostring(g.pos))
		end,
	},
	{
		id = "[back] <Button> @Window.lua",
		on = "stow_payoff",
		does = "The payoff's back button leaves the (demo) game.",
		check = function(ctx) assert(screen(ctx) == "home", "not home: " .. tostring(screen(ctx))) end,
	},
	{
		id = "[glow] <Button> @Stage.lua",
		on = "stow_payoff",
		does = "A click on the finished card changes nothing.",
		check = function(ctx) assert(screen(ctx) == "stowGame", "left the card: " .. tostring(screen(ctx))) end,
	},
	{
		id = "Passenger list <Button> @Stage.lua",
		on = "stow_payoff",
		does = "Passenger list opens the list.",
		check = function(ctx) assert(screen(ctx) == "stowList", "not the list: " .. tostring(screen(ctx))) end,
	},
	{
		id = "[back] <Button> @Window.lua",
		on = "stow_list",
		does = "The list's back button returns to the shelf.",
		check = function(ctx) assert(screen(ctx) == "stow", "not the shelf: " .. tostring(screen(ctx))) end,
	},
	{
		id = "[ring] <Button> @List.lua",
		on = "stow_list",
		does = "A click on a place of the album shows that Stowaway in the portal.",
		check = function(ctx)
			local p = ctx.W.UI.state.screens.stowList
			assert(screen(ctx) == "stowList" and p.chosen == ctx.ctl.f.id, "not chosen: " .. tostring(p.chosen))
		end,
	},
	-- (3.0.0) at the bottom of Where to?: Explore's row says the day's count or "here" and opens Explore, which begins with the Stowaways; with
	-- all of them picked up the chip stands there and opens their page. (2.7.0: a chip beside the page's name, "1", "3" or a dot alone.)
	{
		id = "STOWAWAYS <Button> @FlightMap.lua",
		on = "where_to_empty",
		does = "The row at the bottom of Where to? (one out today) opens Explore.",
		check = function(ctx) assert(screen(ctx) == "flightmap", "not Explore: " .. tostring(screen(ctx))) end,
	},
	{
		id = "STOWAWAYS <Button> @FlightMap.lua",
		on = "where_chip_count",
		does = "The row at the bottom of Where to? (the count) opens Explore.",
		check = function(ctx) assert(screen(ctx) == "flightmap", "not Explore: " .. tostring(screen(ctx))) end,
	},
	{
		id = "STOWAWAYS <Button> @FlightMap.lua",
		on = "where_chip_here",
		does = "The row at the bottom of Where to? (one is where you stand) opens Explore.",
		check = function(ctx) assert(screen(ctx) == "flightmap", "not Explore: " .. tostring(screen(ctx))) end,
	},
	{
		id = "All of today's Stowaways picked up. <Button> @FlightMap.lua",
		on = "where_chip_done",
		does = "The line at the bottom of Where to? (all picked up) opens the Stowaways page.",
		check = function(ctx) assert(screen(ctx) == "stow", "not the Stowaways page: " .. tostring(screen(ctx))) end,
	},
}
