-- The home page's pictures of Wuber (tools/site-pictures.py): screens of the gallery with a good evening's made-up data.
-- Each one opens and fills its screen with the gallery's own declaration, so it is drawn as the game draws it.
local function screen(name) return dofile("tests/gallery/screens/" .. name .. ".lua") end
local Console, Earnings = screen("consolebody"), screen("earnings")
local S = dofile("tests/v3_consolebody/scene.lua")
local GOOD = { open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 4, canInvite = true, age = 600, live = "WuberRideH",
	speaking = "WuberRideH", joinedLive = true, joinedAny = true, echoLive = true, echoAge = 100, echoOn = "WuberRideH", othersLive = 60 }
local RIDERS = { S.rider("Dan Hill", "joined", { app = true }), S.rider("Eve Night", "arrived"), S.rider("Gus Hill", "queued", { app = true }) }

return {
	id = "home_drive",
	title = "The Drive tab on a good evening",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Draw.lua" },
	parent = "window",
	data = function(g)
		Console.data(g)
		g.W.Driver.ReachFacts = function() return GOOD end
		local plan = { marks = {}, title = g.W.Lf("Summon %s", "Dan"), sub = "", color = "go" }
		g.W.Drive.Plan = function() return plan end
	end,
	open = Console.open,
	frame = Console.frame,
	states = {
		{ id = "evening", data = { riders = RIDERS, turns = true, today = { 9, 185000 }, rank = { 4, 640 }, avg = 45, helped = { 214, 9 } }, shows = { "Riders" } },
	},
}
