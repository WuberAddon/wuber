-- Driver: the raid's list of people to summon (UI/Driver/Rows.lua draws its rows; the page belongs to UI/Driver/Raid.lua).
local RAIDERS = {
	{ name = "Ivy Moss", state = "summoning", claimedBy = "me" },
	{ name = "Gus Hill", state = "summoning", claimedBy = "nia walker" },
	{ name = "Zep Ash", state = "waiting" },
	{ name = "Cal Brown", tries = 1 },
	{ name = "Kit Vale" },
}
return {
	id = "queue_raid",
	title = "Drive tab: the raid list",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Rows.lua" },
	parent = "window",
	words = { folded = 170, unfolded = 230 },
	data = function(g)
		local W, DR, t = g.W, g.W.Drive, g.env.GetTime()
		W.SetAdvanced(true)
		W.db.holdTip = true
		W.Char().crew = { { name = "Mia Runner", role = "helper", app = false }, { name = "Nia Walker", role = "helper", app = false } }
		local list = {}
		for i, o in ipairs(g.data) do
			local r = { state = "queued", tries = 0, asked = t - 35 * i }
			for k, v in pairs(o) do r[k] = v end
			if r.claimedBy == "me" then r.claimedBy = W.myKey end
			r.key = r.name:lower()
			list[i] = r
		end
		DR.RaidQueue = function() return list end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		g.W.Driver.SetMode("raid")
		g.wait(1)
		local v = g.W.Driver.ui.console
		for i = 5, 1, -1 do -- (the player scrolls to the last of them)
			if v.rows[i] and v.rows[i]:IsShown() then g.c:scrollIntoView(v.rows[i]) break end
		end
		g.c:moveMouse(0, 0) -- (no tooltip over the picture)
		g.wait(1)
	end,
	frame = function(g) return g.W.Driver.ui.console end,
	states = {
		{ id = "list", title = "asked, being summoned, once more", data = RAIDERS, views = { "folded" }, shows = { { "asked for a summon", part = true } } },
		-- (unfolded the list stands in the side pane, which belongs to another frame)
		{ id = "wide", title = "the same beside the page", data = RAIDERS, views = { "unfolded" }, shows = { { "Ready to summon?", part = true } } },
	},
	allow = {
		{ kind = "cut", state = "list,wide", locale = "deDE", words = { "Raid summons stopped" }, known = "the big button's own title (Drive/Button.lua) is one line in German" },
	},
}
