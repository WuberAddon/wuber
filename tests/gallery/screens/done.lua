-- Rider: the page after a ride. Paid, a crew ride, not paid.
local NARROW = { "folded" } -- (a page of the ride never unfolds)
local MIA = "Mia Runner"

-- g.data: ride (its fields), simple, rides (trips before this one with the same driver), group and leave (still in the driver's group;
-- the game wants a click to leave it), fight
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(d.simple ~= true)
	W.db.rides, W.db.rainchecks, W.db.tipPct = {}, nil, 0
	for i = 1, d.rides or 0 do
		W.db.rides[i] = { dest = "Undercity", driver = MIA, at = g.env.GetServerTime() - (d.rides - i) * 86400, saved = 600, price = 5000 }
	end
	W.RebuildTotals()
	local ride = { id = "g1", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, paid = 6000, state = "done",
		at = g.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides", saved = 840 }
	for k, v in pairs(d.ride or {}) do ride[k] = v end
	if d.unpaid then ride.unpaid, ride.paid = true, nil end
	if d.unknown then ride.saved = nil end
	W.ride = ride
	if d.group then
		g.env.IsInGroup = function() return true end
		W.InGroupWith, W.GroupKeys = function() return d.leave == true end, function() return {} end
	end
	W.IsBlocked = function(what) return d.leave == true and what == "leave" end
	W.Raincheck.CanAsk = function() return d.ask == true end
	W.Sound = function() end
	W.Fire("RIDE")
end

local function fight(g)
	g.W.InCombat = function() return true end
	g.env.InCombatLockdown = function() return true end
	g.UI.RefreshNow()
	g.wait(2)
end
local function rate(g)
	g.click(g.UI.state.screens.done.stars[5])
	g.wait(3)
end

local ENDED = { "Ride ended", "Done" }
local LONG = { dest = "Light's Hope Chapel", driver = "Bartholomewx Strongarm", driverKey = "bartholomewx strongarm", payto = "Bartholomewx",
	payee = "Bartholomewx Strongarm", paid = 1234567, price = 1230000, savedHow = "own", saved = 5400, flightCost = 8730, flightExact = 1, glow = { tier = 4, up = true } }

return {
	id = "done",
	title = "Done: the page after a ride",
	side = "rider",
	files = { "UI/Rider/Done.lua" },
	parent = "window",
	views = NARROW,
	words = { folded = 60 }, -- (each line of what the ride was worth is there only when there is something to say)
	data = data,
	open = function(g)
		g.UI.Toggle(true)
		g.wait(1)
		g.UI.Show("done")
		g.wait(4)
	end,
	frame = function(g) return g.UI.state.screens.done.frame end,
	states = {
		{ id = "paid", title = "paid, with a tip", data = {}, shows = { "Undercity", "Paid %s to %s", "Tap a star", "Done" } },
		{ id = "unknown", title = "no time saved is known", data = { unknown = true }, shows = { "Undercity", "Saved to your trips", "Tap a star", "Done" } },
		{ id = "glow", title = "the tip counted for GLOW UP; five rides with this driver", data = { rides = 5, ride = { glow = { tier = 3, up = true } } },
			shows = { "Undercity", "Paid %s to %s", "Your tip took %s to %s", "Done" } },
		{ id = "flight", title = "against flying", data = { rides = 5, ride = { flightCost = 8730, flightExact = 1, glow = { tier = 1 } } }, shows = { "Undercity", "Paid %s to %s", "Done" } },
		{ id = "rated", title = "five stars given", data = {}, after = rate, shows = { "Undercity", "Thanks! You gave %d stars.", "Done" } },
		{ id = "simple", title = "the simple view", data = { simple = true, rides = 5 }, shows = { "Undercity", "Tap a star", "Done" } },
		{ id = "share", title = "in a group: the arrival can be shared", data = { group = true, rides = 3 }, shows = { "Undercity", "Share", "Done" } },
		{ id = "share_fight", title = "the same in a fight", data = { group = true }, after = fight, shows = { "Undercity", "Share after combat", "Done" } },
		{ id = "leave", title = "still in the driver's group", data = { group = true, leave = true }, shows = { "Undercity", "Leave group", "Done" } },
		{ id = "ask", title = "a raincheck can be asked for", data = { ask = true }, shows = { "Undercity", "Ask for a raincheck", "Done" } },
		{ id = "full", title = "in a group, with every line there is", data = { group = true, rides = 5, ride = { flightCost = 8730, flightExact = 1, glow = { tier = 2, up = true } } },
			shows = { "Undercity", "Paid %s to %s", "Share", "Done" } },
		{ id = "long", title = "the longest names, and everything at once", data = { group = true, rides = 3, ride = LONG },
			shows = { "Light's Hope Chapel", { "Share", anywhere = true }, "Done" } },
		{ id = "crew", title = "a crew ride", data = { ride = { crewRide = true, price = 0, paid = 0 } }, shows = { "Undercity", "Crew ride", "Done" } },
		{ id = "unpaid", title = "not paid", data = { unpaid = true }, shows = ENDED },
		{ id = "unpaid_mail", title = "not paid after the summon: how to pay by mail", data = { unpaid = true, ride = { arrivedAt = 1 } }, shows = ENDED },
		{ id = "unpaid_self", title = "ended by the rider", data = { unpaid = true, ride = { arrivedAt = 1, endedBy = "rider" } }, shows = ENDED },
		{ id = "unpaid_late", title = "not paid, and the fare traded after all", data = { unpaid = true, ride = { arrivedAt = 1, endedBy = "rider", paidSoFar = 5000 } },
			shows = { "Ride ended", "Paid %s to %s", "Done" } },
		{ id = "removed", title = "taken out of the group before the summon", data = { unpaid = true, ride = { removed = true } }, shows = ENDED },
	},
}
