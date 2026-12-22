-- Toasts (UI/Toasts.lua) with the window shut: every kind, one to two buttons, Undo, two at once, long words. In the narrow form and the
-- wide one they are the same: they stand on the game's own screen.
local PLACE = "Gadgetzan"
local function price(g) return g.W.Money(5000) end

-- text, kind, onClick, direct, button, still, as UI.Toast takes them; undo: UI.UndoToast
local SHOW = {
	info = function(g) return g.UI.Toast(g.W.L["You left your group"], "info") end,
	found = function(g) return g.UI.Toast(g.W.Lf("%s accepted - %s to %s", "Mia", price(g), g.W.PlaceLabel(PLACE)), "found") end,
	summon = function(g) return g.UI.Toast(g.W.Lf("Accept the summon to %s!", g.W.PlaceLabel(PLACE)), "summon") end,
	portal = function(g) return g.UI.Toast(g.W.L["CLICK THE PORTAL"], "portal") end,
	warn = function(g) return g.UI.Toast(g.W.L["Put the fare in the trade window and click Trade"], "warn") end,
	paid = function(g) return g.UI.Toast(g.W.Lf("%s gifted you this ride!", "Mia"), "paid") end,
	fav = function(g) return g.UI.Toast(g.W.Lf("%s is a favourite. We'll tell you when they're online.", "Mia"), "fav", nil, true) end,
	favonline = function(g)
		return g.UI.Toast(g.W.Lf("%s now drives to %s for %s", "Mia", g.W.PlaceLabel(PLACE), price(g)), "favonline", function() end, true,
			{ label = g.W.L["Ride"], tip = g.W.L["Click to see this driver and book a ride."], fn = function() end })
	end,
	watch = function(g) return g.UI.Toast(g.W.Lf("We'll tell you when a driver to %s comes online", g.W.PlaceLabel(PLACE)), "watch", nil, true) end,
	blocked = function(g) return g.UI.Toast(g.W.Lf("%s left without paying: blocked. Click to undo.", "Mia"), "nonpayer", function() end) end,
	raincheck = function(g) return g.UI.Toast(g.W.Lf("Asked %s for a raincheck", "Mia"), "raincheck") end,
	away = function(g) return g.UI.Toast(g.W.L["Paused: no new invites"], "away") end,
	ask = function(g) return g.UI.Toast(g.W.Lf("%s needs a clicker.", "Mia"), "ask", function() end, true, { label = g.W.L["Click to help"], fn = function() end }) end,
	offer = function(g)
		return g.UI.Toast(g.W.Plural(2, "%d riders are looking for a ride. Nobody is open.", "%d riders are looking for a ride. Nobody is open."), "offer",
			function() end, true, { { label = g.W.L["Open up"], fn = function() end }, { label = g.W.L["Not now"], fn = function() end } })
	end,
	stay = function(g)
		return g.UI.Toast(g.W.L["Stay a minute for the next portal?"], "stay", nil, true,
			{ { label = g.W.L["Stay"], fn = function() end }, { label = g.W.L["Leave"], fn = function() end } })
	end,
	autosummon = function(g)
		return g.UI.Toast(g.W.Lf("%s accepts summons for you. To check the fare first, switch that off: %s", "Naowh Forever",
			"/naowh > Dungeons & Groups > Group Tools > Accept Summons"), "autosummon")
	end,
	undo = function(g) return g.UI.UndoToast(g.W.Plural(3, "%d setting reset.", "%d settings reset."), function() end) end,
	both = function(g)
		g.UI.Toast(g.W.L["CLICK THE PORTAL"], "portal")
		return g.UI.UndoToast(g.W.Plural(3, "%d setting reset.", "%d settings reset."), function() end)
	end,
}

local up
local function show(g)
	up = SHOW[g.state](g)
	g.wait(0.6)
end

local states = {}
local function state(id, title, ...) states[#states + 1] = { id = id, title = title, after = show, shows = { ... } } end
state("info", "an answer", "You left your group")
state("found", "the driver said yes", "%s accepted - %s to %s")
state("summon", "accept the summon", "Accept the summon to %s!")
state("portal", "the driver's portal", "CLICK THE PORTAL")
state("warn", "something is in the way, two lines", "Put the fare in the trade window and click Trade")
state("paid", "gold", "%s gifted you this ride!")
state("fav", "a favourite", "%s is a favourite. We'll tell you when they're online.")
state("favonline", "a favourite drives now, one button", "%s now drives to %s for %s", "Ride")
state("watch", "a place to watch", "We'll tell you when a driver to %s comes online")
state("blocked", "a blocked rider", "%s left without paying: blocked. Click to undo.")
state("raincheck", "a raincheck", "Asked %s for a raincheck")
state("away", "paused", "Paused: no new invites")
state("ask", "a clicker is needed, one button", "%s needs a clicker.", "Click to help")
state("offer", "riders are looking, two buttons", "%d riders are looking for a ride. Nobody is open.", "Open up", "Not now")
state("stay", "stay for the next portal, two buttons", "Stay a minute for the next portal?", "Stay", "Leave")
state("autosummon", "another addon accepts summons", "%s accepts summons for you. To check the fare first, switch that off: %s")
state("undo", "after a reset", "%d settings reset.", "Undo")
state("both", "the portal call with an Undo under it", "%d settings reset.", "Undo")

return {
	id = "toasts",
	title = "Toasts",
	side = "rider",
	files = { "UI/Toasts.lua" },
	parent = "screen",
	views = { "folded" },
	open = function(g) g.wait(1) end,
	frame = function(g)
		-- (one that has had its seconds comes again for the next look)
		if not up or not up:IsVisible() then show(g) end
		return up
	end,
	states = states,
}
