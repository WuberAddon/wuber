-- Driver: "I can click", the page behind the quiet button on the Drive tab of who drives for nobody (UI/Driver/ICanClick.lua), and that
-- first page with the button (UI/Driver/Wizard.lua).
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local NEAR = { { "Bea Jones", "Undercity" }, { "Constantinex Winterbottom", "Feathermoon Stronghold", true }, { "Cal Brown", "Stratholme" } }
local MANY = {}
for i, n in ipairs({ "Bea Jones", "Cal Brown", "Dan Pike", "Eve Moss", "Finn Oakley", "Hal Birch", "Ida Reed", "Wolfgangbert", "Mia Runner", "Gus Hill" }) do
	MANY[i] = { n, i % 3 == 0 and "Light's Hope Chapel" or i % 2 == 0 and "Orgrimmar" or "Thunder Bluff" }
end
local CAN, ON, HEAD = "I can click", "You're on the list. Warlocks nearby can invite you.", "Looking for clickers"
return {
	id = "i_can_click",
	title = "I can click",
	side = "driver",
	class = "MAGE",
	files = { "UI/Driver/ICanClick.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 90 },
	-- d: rows = { { name, place, offered } }, off (not on the list), first (the Drive tab's own page), ask (a driver wants this player)
	data = function(g)
		local d, W = g.data or {}, g.W
		local cl, ch = W.Clickers, W.Char()
		ch.wizard, ch.welcomed, ch.drive, ch.driveTab = nil, nil, false, true
		W.SetAdvanced(false)
		if d.lock then
			W.IsWarlock = function() return true end
			W.Drive.IsWarlock = W.IsWarlock
			W.Drive.CantSummon = function() return true end
		end
		cl.IsAvailable = function() return not (d.off or d.first) end
		cl.CanAvail = function() return true end
		cl.AvailLeft = function() return not (d.off or d.first) and 25 or nil end
		cl.List = function()
			local out = {}
			for i, r in ipairs(d.rows or {}) do out[i] = { key = key(r[1]), name = r[1], place = W.PlaceLabel(r[2]), mapID = 0, need = 1, age = i, offered = r[3] == true } end
			return out
		end
		if d.ask then W.Drive.pendingOffers[key(d.ask)] = { name = d.ask, key = key(d.ask), at = g.env.GetTime() } end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive(g.data and g.data.first and "wizard" or "canclick")
	end,
	frame = function(g)
		local subs = g.W.Driver.ui.subs
		return (g.data and g.data.first and subs.wizard or subs.canclick).frame
	end,
	states = {
		{ id = "first", title = "the Drive tab of another class: the quiet button under the big one", data = { first = true }, shows = { "You need a Warlock", "Invite a friend", CAN } },
		{ id = "first_lock", title = "the same for a Warlock who has not learned the summoning spell", data = { first = true, lock = true }, shows = { "No summoning spell on this Warlock", "Invite a friend", CAN } },
		{ id = "empty", title = "on the list, nobody is looking", shows = { ON, "Stop", HEAD, "Nobody is looking right now." } },
		{ id = "some", title = "on the list, three are looking, one was offered to", data = { rows = NEAR }, shows = { ON, "Stop", HEAD, "Bea Jones", "Offer to click", "Offered" } },
		{ id = "many", title = "ten are looking", data = { rows = MANY }, shows = { ON, HEAD, "Bea Jones" } },
		{ id = "off", title = "stopped, or it has ended", data = { off = true, rows = { NEAR[1] } }, shows = { "Click portals for a Warlock. Agree on your share first.", CAN, HEAD, "Bea Jones" } },
	},
	allow = {
		{ kind = "clipped", state = "many", words = { "Hal Birch", "Gus Hill", "Orgrimmar", "Offer to click" }, reason = "the row at the edge of the page, which scrolls" },
	},
}
