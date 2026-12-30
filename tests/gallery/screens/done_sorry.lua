-- Rider: the page after a no: declined, no answer, cancelled, failed, and nobody could take it.
local NARROW = { "folded" } -- (a page of the ride never unfolds)
local MIA = "Mia Runner"

-- g.data: state, reason, dest; next (a driver to the same place: name, price); paid (something was paid); nobody ("asked" or "open"),
-- pinned, watched; unreached (the game knew no player of that name); refused (the rider said no to the summon); group (the rider is in one now), back (the driver who said no is open still)
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(true)
	local dest = d.dest or "Undercity"
	W.db.rides, W.db.watch, W.db.selfPinAt = {}, {}, {}
	W.ride = { id = "g2", driver = d.driver or MIA, driverKey = (d.driver or MIA):lower(), dest = dest, price = 5000, state = d.state or "declined",
		reason = d.reason, unreached = d.unreached, otherDeclined = d.addon, refused = d.refused, paid = d.paid and 5000 or nil, at = g.env.GetTime(), service = "Mia's Rides" }
	W.InGroup = function() return d.group == true end
	W.drivers = {}
	if d.back then
		W.drivers[MIA:lower()] = { name = MIA, key = MIA:lower(), dest = dest, price = 5000, state = "open", team = 3, service = "Mia's Rides", heard = g.env.GetTime() }
	end
	if d.next then
		local name = d.next[1]
		W.drivers[name:lower()] = { name = name, key = name:lower(), dest = dest, price = d.next[2], state = "open", team = 3,
			service = d.next[3] or name:match("^%S+") .. "'s Rides", heard = g.env.GetTime() }
	end
	if d.nobody then
		local bs = { active = false, status = "nobody", place = dest, declined = {}, list = d.nobody == "asked" and { { key = "mia runner" } } or {} }
		W.Booking.ON, W.Booking.State = true, function() return bs end
		if d.watched then W.ToggleWatch(dest) end
		W.InInstance = function() return d.pinned ~= true end -- (nothing is pinned in an instance)
	else
		W.Booking.ON = false
	end
	W.Fire("RIDE")
end

local function no(id, title, data, words)
	return { id = id, title = title, data = data, shows = { words, data.nobody and ((data.watched or data.pinned) and "We'll tell you when one's online" or "Tell me when a driver opens") or data.said or "Try another driver", data.nobody and (data.nobody == "asked" and "Ask again" or "See all drivers") or nil } }
end

return {
	id = "done_sorry",
	title = "Sorry: the page after a no",
	side = "rider",
	files = { "UI/Rider/Done.lua" },
	parent = "window",
	views = NARROW,
	words = { folded = 45 }, -- (a shop's long name counts too)
	data = data,
	open = function(g)
		g.UI.Toggle(true)
		g.wait(1)
		g.UI.Show("sorry")
		g.wait(3)
	end,
	frame = function(g) return g.UI.state.screens.sorry.frame end,
	states = {
		no("busy", "busy, and the next driver", { reason = "busy", next = { "Bea Jones", 12000 } }, "%s can't take this one"),
		no("full", "their group is full", { reason = "full" }, "Their group is full right now."),
		no("closed", "just closed", { reason = "closed" }, "They've just closed for now."),
		no("unreached", "no whisper gets to them", { reason = "closed", unreached = true, next = { "Bea Jones", 12000 } }, "They can't be reached from here right now."),
		no("blocked", "blocked", { reason = "blocked" }, "They can't take your request."),
		no("price", "another price now", { reason = "price", next = { "Bea Jones", 12000 } }, "Their price has just changed."),
		no("helper", "the rider is in their group as a helper", { reason = "helper", group = true, back = true }, "You're helping %s right now"),
		no("crew", "the rider is on their crew", { reason = "crew" }, "You're on their crew, so they can't take you as a rider."),
		no("hold", "a little later", { reason = "hold" }, "Try again a little later."),
		no("invite", "their invite was not accepted", { reason = "invite", back = true }, "Their group invite wasn't accepted. Ask again, then accept the invite."),
		no("addon", "another addon turned their invite down", { reason = "invite", addon = true, back = true }, "Another addon turned the invite down. Switch off its invite blocking, then ask again."),
		no("group", "the rider is in another group", { reason = "group", group = true, back = true }, "You're in a group. Leave it so %s can invite you."),
		no("left", "the rider has left that group", { reason = "group", back = true, next = { "Bea Jones", 12000 } }, "You left your group"),
		no("why", "no reason given", {}, "They can't take your ride right now."),
		no("timeout", "no answer", { state = "timeout", next = { "Bea Jones", 12000 } }, "No answer from %s"),
		no("timeout_alone", "no answer, and nobody else goes there", { state = "timeout", said = "Ask again" }, "Try again a little later."),
		no("cancelled", "cancelled", { state = "cancelled" }, "Ride cancelled"),
		no("cancelled_paid", "cancelled after paying", { state = "cancelled", paid = true, next = { "Bea Jones", 12000 } }, "Ride cancelled"),
		{ id = "walked", title = "the rider left the driver's group before the summon", data = { reason = "left", back = true }, shows = { "You left the group", "Ask again" } },
		{ id = "broke", title = "the group broke up", data = { reason = "disbanded", back = true }, shows = { "The group broke up", "Ask again" } },
		{ id = "refused", title = "the rider said no to the summon", data = { state = "cancelled", refused = true, back = true, next = { "Bea Jones", 12000 } },
			shows = { "You said no to the summon", "Ask again" } },
		no("failed", "it did not work out", { state = "failed" }, "This ride didn't work out"),
		no("long", "the longest names", { reason = "crew", dest = "Light's Hope Chapel", driver = "Bartholomewx Strongarm",
			next = { "Maximilianus Goldenleaf", 1234567, "The Undercity Express Company" } }, "Next best to the same place"),
		no("long_group", "the same, and a group to leave", { reason = "group", group = true, dest = "Light's Hope Chapel", driver = "Bartholomewx Strongarm",
			next = { "Maximilianus Goldenleaf", 1234567, "The Undercity Express Company" } }, "Next best to the same place"),
		no("nobody", "nobody could take it; the wish is pinned", { nobody = "asked", pinned = true }, "Drivers see you want it."),
		no("nobody_open", "no driver is open to the place", { nobody = "open", dest = "Booty Bay" }, "No driver is open to %s right now."),
		no("nobody_watched", "the same, and the bell is on", { nobody = "open", pinned = true, watched = true, dest = "Light's Hope Chapel" }, "We'll tell you when one's online"),
	},
}
