-- Driver: what the Drive tab says about places (UI/Driver/Demand.lua): the bounty line, riders looking or where to drive now,
-- the places pill under the riders, and the card beside them in the wide window. The page itself belongs to other files.
local GADGETZAN = { place = "Gadgetzan", riders = 2, low = 5000, high = 10000, newest = 240 }
local function board(status, o)
	local e = { place = "Thunder Bluff", status = status, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 0 }
	for k, v in pairs(o) do e[k] = v end
	return e
end
local BUSY = board("busy", { drivers = 2, waiting = 5, lo = 20000, hi = 30000 })
local HERE = { place = "Undercity", status = "open", drivers = 1, waiting = 0, askedHour = 4, bountyRiders = 0 }
local MINE = { place = "Undercity", status = "open", mine = true, drivers = 1, waiting = 0, askedHour = 4, bountyRiders = 0 }
local ASKED = { riders = 5, asking = 3, checking = 2, capped = false, zones = { { zone = "Orgrimmar", riders = 2 } } }
local CHECKED = { riders = 2, asking = 0, checking = 2, capped = false, zones = {} }
local FOLDED, UNFOLDED = { "folded" }, { "unfolded" }
-- the card stands in the side pane, beside the Drive tab's own frame
local function CARD(...)
	local out = {}
	for _, s in ipairs({ "Places right now", "See all", ... }) do out[#out + 1] = { s, anywhere = true } end
	return out
end

return {
	id = "places_console",
	title = "Drive tab: places and riders looking",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Demand.lua" },
	parent = "window",
	words = { folded = 130, unfolded = 190 }, -- (the whole Drive tab stands round these lines)
	data = function(g)
		local d, W = g.data or {}, g.W
		W.SetAdvanced(d.advanced == true)
		-- (the Simple view shows this page to a Warlock with a crew, else "Sell summons with Wuber")
		W.Char().crew = { { name = "Mia Runner", role = "helper", app = false }, { name = "Nia Walker", role = "helper", app = false } }
		W.Bounty.Demand = function() return d.demand or {} end
		W.BusyZones.Summary = function() return d.asked end
		W.DriverList.PlaceSummary = function() return d.places or {} end
		W.DestHere = function() return "Undercity" end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		-- (on a longer page these lines start below the edge: the player scrolls to them)
		local v = g.W.Driver.ui.console
		for _, part in ipairs({ "where", "busy", "placesPill" }) do
			if v[part] and v[part]:IsShown() then g.c:scrollIntoView(v[part]) break end
		end
	end,
	frame = function(g) return g.W.Driver.ui.console end,
	states = {
		{ id = "line", title = "one bounty, only its age under it", views = FOLDED, data = { advanced = true, demand = { GADGETZAN } }, shows = { "No driver heard there right now" } },
		{ id = "more", title = "bounties for more places", views = FOLDED, data = { advanced = true, demand = { GADGETZAN, { place = "Light's Hope Chapel", riders = 1 }, { place = "Ratchet", riders = 1 } } }, shows = { "No driver heard there right now" } },
		{ id = "looking", title = "riders looking, a zone and players checking", data = { advanced = true, asked = ASKED }, shows = { { "Drive", anywhere = true } } },
		{ id = "checking", title = "players checking only", data = { advanced = true, asked = CHECKED }, shows = { { "Drive", anywhere = true } } },
		{ id = "where", title = "where to drive now, Simple", views = FOLDED, data = { demand = { GADGETZAN }, asked = ASKED }, shows = { "No driver heard there right now" } },
		{ id = "pill", title = "the pill, waiting riders", views = FOLDED, data = { advanced = true, places = { BUSY, HERE } }, shows = { { "Drive", anywhere = true } } },
		{ id = "card", title = "the card, one place here", views = UNFOLDED, data = { advanced = true, places = { BUSY, HERE } }, shows = CARD("Serve it", "Busy") },
		{ id = "card_mine", title = "the card, a place I summon at already", views = UNFOLDED, data = { advanced = true, places = { BUSY, MINE } }, shows = CARD("Open", "Busy") },
	},
	allow = {
		{ kind = "clipped", state = "card,card_mine", words = { "00", "06", "12", "18", "23" }, reason = "the best hours under the card run on below the edge of the side pane, which scrolls" },
		{ kind = "cut", state = "more", locale = "frFR,ptBR,koKR", words = { { "%d riders want %s", part = true } }, known = "today's drawing, goes with the new one: the line of what riders want is cut when more places follow" },
		{ kind = "cut", state = "looking,checking", locale = "koKR", words = { "Open a few hours to find your best ones" }, known = "today's drawing, goes with the new one: the line over the best hours is wider than the side pane" },
	},
}
