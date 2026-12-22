-- Driver: "You Drive, You Decide" (UI/Driver/Decide.lua), every page, reached by the buttons a driver presses.
local function card(g) return g.W.Mod("UI.Driver.Decide").card() end
-- data: { n = how many pages after the first, no = the pages answered with their second answer, open = the Open button brought it }
local function walk(g)
	local c = card(g)
	local want = g.data or {}
	if not want.n then return end
	g.click(c.start)
	g.wait(0.5)
	for _ = 2, want.n do
		local pick = c.answers[want.no and want.no[g.W.Driver.SetupPage()] or 1]
		g.click(pick:IsShown() and pick or c.finish)
		g.wait(0.5)
	end
	g.wait(0.5)
end
local HEAD = "You Drive, You Decide"
local function page(id, title, n, shows, o)
	o = o or {}
	o.n = n
	table.insert(shows, 1, HEAD)
	if n then table.insert(shows, "Back") end
	return { id = id, title = title, data = o, after = walk, shows = shows }
end
local SETTINGS, ADVANCED = "Change this any time in Settings: %s", "Change this any time in Settings (Advanced): %s"
local TAB = "Find this in the %s tab."

return {
	id = "decide_setup",
	title = "You Drive, You Decide",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Decide.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 75 },
	data = function(g)
		local o = g.W.Drive.opts()
		o.autoReply, o.answerPortals, o.autoInvite, o.skipLowOffers = nil, nil, nil, nil
		o.autoBlock, o.tellBlocked, o.clickersOffline = true, false, nil
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.wait(0.5)
		if g.data and g.data.open then
			g.W.Char().youDecide = nil
			g.W.Mod("UI.Driver.Decide").tourShow(0, true) -- (as the Open button brings it, without opening the made-up driver)
		else
			g.W.Driver.ShowSetup("again")
		end
		g.wait(1)
	end,
	frame = card,
	states = {
		page("start", "the first page", nil, { "Start", "Skip: I'm happy with the defaults" }),
		page("reply", "whisper back", 1, { { "Yes, whisper Bramble", part = true }, "No, I'll answer myself", "%d of %d", ADVANCED }),
		page("portals", "portal requests", 2, { { "Yes, offer a summon", part = true }, "No, only summon requests", ADVANCED }),
		page("invite", "invite riders", 3, { { "Yes, invite Grimble", part = true }, "No, I'll invite myself", SETTINGS }),
		page("price", "offers below my price", 4, { { "Yes, skip offers below my price", part = true }, "No, answer anyway at my price", ADVANCED }),
		page("leavers", "riders who leave", 5, { { "Block quietly", part = true }, "Block and tell them", "Do nothing", ADVANCED }),
		page("clickers", "what a summon needs", 6, { "Got it", TAB }),
		page("where", "where clickers come from", 7, { "Got it", TAB }),
		page("offline", "clickers offline", 8, { { "Wait until two clickers are back", part = true }, "Keep driving with clickers offline", ADVANCED }),
		page("window", "the window's grip", 9, { "Next", ADVANCED }),
		page("ready", "the last page", 10, { "You're ready to drive!", "Done", "Whisper back: %s", "Clickers offline: %s" }),
		page("driving", "the last page while an Open waits", 10, { "Start driving", "Riders who leave: %s" }, { open = true }),
		page("changed", "nine pages: no whispers, so no portal page; answers changed", 9, { "Done", "Whisper back: %s", "Offers below my price: %s" },
			{ no = { reply = 2, invite = 2, price = 2, leavers = 3, ["clickers-none"] = 2 } }),
	},
}
