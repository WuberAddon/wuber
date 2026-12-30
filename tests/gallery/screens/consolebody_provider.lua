-- Driver: the Drive tab while another addon answers the ride requests (UI/Driver/Draw.lua): what it was asked, read only.
local FOLDED = { "folded" }
local NAMES = { "Dan Hill", "Eve Night", "Gus Hill", "Hana Moss", "Ike Stone", "Jo Reed", "Kit Vale" }
local DEST = { "Undercity", "Orgrimmar", "Light's Hope Chapel" }
local STAGE = { "asked", "invited", "arrived" }

local function data(g)
	local d, W = g.data or {}, g.W
	W.incoming = {}
	for i = 1, d.requests or 0 do
		W.incoming[i] = { id = "r" .. i, at = 100 - i, buyer = NAMES[i], dest = DEST[(i - 1) % 3 + 1], price = 5000 * i, state = STAGE[(i - 1) % 3 + 1] }
	end
	if d.guild then W.Drive.GuildHouseLabel = function(who) return who == NAMES[1] and W.L["Guildie: on the house"] or nil end end
	if d.old then W.Drive.Lock = function() return "rr" end end
	if d.card then -- (its own data is copied in: the card that offers to switch it off)
		W.Drive.db.imported = 1
		g.env.C_AddOns = g.env.C_AddOns or {}
		g.env.C_AddOns.DisableAddOn = function() end
	end
	W.Driver.Mode = function() return "provider" end
	W.provider = { name = "Rift Cab" }
end
local function open(g)
	g.UI.SelectTab("Drive")
	g.wait(1)
	g.W.Driver.RefreshNow()
	g.wait(0.5)
end

return {
	id = "consolebody_provider",
	title = "Drive tab: another addon drives",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Draw.lua" },
	parent = "window",
	views = FOLDED,
	words = { folded = 120 },
	data = data,
	open = open,
	frame = function(g) return g.W.Driver.ui.provider end,
	states = {
		{ id = "empty", title = "nobody asked yet", data = {}, shows = { "Driving with %s", "No Wuber requests yet" } },
		{ id = "one", title = "one request", data = { requests = 1 }, shows = { "Driving with %s", "to %s" } },
		{ id = "many", title = "more requests than fit, one from the guild", data = { requests = 7, guild = true }, shows = { "Wuber requests", "Guildie: on the house" } },
		{ id = "old", title = "the old addon still drives", data = { requests = 2, old = true }, shows = { "Your old addon is driving" } },
		{ id = "old_card", title = "the old addon's card, nobody asked yet", data = { old = true, card = true }, shows = { "Your old addon is driving", "Switch it off and reload", "No Wuber requests yet" } },
	},
}
