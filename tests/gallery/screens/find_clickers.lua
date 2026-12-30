-- Driver: "Find clickers" (UI/Driver/FindClickers.lua), reached by its button in the setup, one state for each thing it can say.
local Made = assert(loadfile("tests/v3_crew/scene.lua"))()
local SPOT = "Orgrimmar"
local function net(g) return g.W.Mod("Net.Clickers") end
-- who says that they can click, and who offered (what their windows send)
local function hear(g, d)
	for _, p in ipairs(d.can or {}) do net(g).heard(p[1], p[1], Made.key(p[1]), { "V", p[2], "0", g.W.Faction() }, "CHANNEL") end
	for _, n in ipairs(d.offered or {}) do net(g).heard(n, n, Made.key(n), { "O", g.W.Faction() }, "WHISPER") end
	g.wait(1)
end
local THREE = { { "Bea Jones", SPOT }, { "Cal Reed", SPOT }, { "Dan Moor", "Undercity" } }
local HEAD = "Find clickers"

return {
	id = "find_clickers",
	title = "Find clickers",
	side = "driver",
	class = "WARLOCK",
	files = { "UI/Driver/FindClickers.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 60 },
	data = function(g)
		local d = g.data or {}
		g.c.crewRule = true -- (the real count of who is missing)
		local ch = g.W.Char()
		ch.wizard, ch.welcomed, ch.drive, ch.driveTab = nil, nil, false, true
		g.W.SetAdvanced(false)
		if d.friend then
			g.w:addBot(d.friend, { spot = SPOT, class = "MAGE" })
			g.wait(1)
			g.w:group({ g.W.Me(), d.friend })
			g.wait(2)
		end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		assert(g.UI.Act(g.W.Mod("UI.Driver.Wizard"), "find"))
		g.wait(1)
		hear(g, g.data or {})
	end,
	frame = function(g) return g.W.Mod("UI.Driver.FindClickers").view.frame end,
	states = {
		{ id = "asking", title = "asking, and nobody has answered", shows = { HEAD, "Asking for %d clickers", { "Ends by itself in %d min", part = true }, "Stop", "Nobody yet. Wuber keeps asking." } },
		{ id = "people", title = "three can click, two of them near", data = { can = THREE },
			shows = { HEAD, "Asking for %d clickers", "Can click for you", "Bea Jones", "Cal Reed", "Dan Moor", "Invite" } },
		{ id = "invited", title = "one is missing; one offered, one is invited", data = { friend = "Eve Moss", can = { THREE[1], THREE[3] }, offered = { "Wolfgangbert" } },
			after = function(g) g.click(g.W.Mod("UI.Driver.FindClickers").view.people.order[2].btn) g.wait(1) end,
			shows = { HEAD, "Asking for %d clicker", "Wolfgangbert", "Clicks the portal", "Bea Jones", "Invited", "Invite" } },
		{ id = "many", title = "more than the page holds", data = { can = { THREE[1], THREE[2], { "Gus Hill", SPOT }, { "Hal Birch", SPOT }, { "Ida Reed", "Light's Hope Chapel" },
			{ "Finn Oakley", "Booty Bay" }, { "Dan Moor", "Undercity" }, { "Wolfgangbert", "Everlook" } } }, words = { folded = 80 },
			after = function(g) local v = g.W.Mod("UI.Driver.FindClickers").view Made.reveal(g, v.column, v.ask) end, shows = { HEAD, "Can click for you", "Bea Jones", "Invite" } },
		{ id = "ready", title = "the crew is complete: the asking has ended", data = { friend = "Eve Moss" }, after = function(g)
			g.w:addBot("Bea Jones", { spot = SPOT, class = "MAGE" })
			g.wait(1)
			g.w:group({ g.W.Me(), "Eve Moss", "Bea Jones" })
			g.wait(3)
		end, shows = { HEAD, "Crew ready", "Done" } },
		{ id = "over", title = "the half hour is over", after = function(g)
			g.W.Clickers.Ask(false)
			g.W.Driver.Refresh(true)
			g.wait(1)
		end, shows = { HEAD } },
	},
}
