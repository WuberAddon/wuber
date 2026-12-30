-- Driver: "You Drive, You Decide" (UI/Driver/Decide.lua), one page; the answers changed by the clicks a driver makes.
local function card(g) return g.W.Mod("UI.Driver.Decide").card() end
-- data: { pick = the answer clicked in each row, open = as when an Open waits for it }
local function pick(g)
	for i, r in ipairs(card(g).rows) do
		local b = r.seg.buttons[g.data and g.data.pick and g.data.pick[i] or 0]
		if b then
			g.click(b)
			g.wait(0.5)
		end
	end
	g.wait(0.5)
end
local function page(id, title, button, o)
	return { id = id, title = title, data = o or {}, after = pick, shows = { "You Drive, You Decide", button,
		"Click what you want Wuber to do.",
		"Someone in chat yells for a summon.", "Whisper them", "Let them yell",
		"Someone whispers you for a ride.", "Invite them", "I'll do it",
		"They offer less than your price, plus a smile.", "Skip them", "Tell them my price",
		"They land and run. No gold, no goodbye.", "Block", { "Block and tell them", context = "setup" }, "Let it go",
		"Your clickers log off for dinner.", "Wait for them", "Stay open" } }
end

return {
	id = "decide_setup",
	title = "You Drive, You Decide",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Decide.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 85 },
	data = function(g)
		local o = g.W.Drive.opts()
		o.autoReply, o.autoInvite, o.skipLowOffers = nil, nil, nil
		o.autoBlock, o.tellBlocked, o.clickersOffline = true, false, nil
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.wait(0.5)
		if g.data and g.data.open then
			g.W.Char().youDecide = nil
			g.W.Mod("UI.Driver.Decide").tourShow(0, true) -- (as when an Open waits for it, without opening the made-up driver)
		else
			g.W.Driver.ShowSetup("again")
		end
		g.wait(1)
	end,
	frame = card,
	states = {
		page("first", "a new driver: the defaults are lit", "Done"),
		page("changed", "every answer the other way", "Done", { pick = { 2, 2, 2, 3, 2 } }),
		page("driving", "while an Open waits for it", "Start driving", { pick = { [4] = 2 }, open = true }),
	},
}
