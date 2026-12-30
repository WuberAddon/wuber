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
	-- (3.0.0: the alert itself, with its own switch)
	rings = function(g)
		return g.UI.Toast(g.W.Lf("A driver to %s is online · %s %s", g.W.PlaceLabel(PLACE), "Mia", price(g)), "watch", function() end, nil,
			{ label = g.W.L["Turn alert off"], quiet = true, fn = function() end })
	end,
	blocked = function(g) return g.UI.Toast(g.W.Lf("%s left without paying: blocked. Click to undo.", "Mia"), "nonpayer", function() end) end,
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
	-- (3.0.0: all a driver sees of a tip that lifts them: the tier, the payment, the way to the next)
	glow = function(g)
		g.W.Drive.GlowInfo = function() return { tier = 2, bars = 3, toNext = 3 } end
		g.W.FX.OnGlow({ side = "driver", tier = 2, wasTier = 1, up = true, from = "Mia Runner-Stitches", sum = 12000 })
		return g.UI.ToastFrames()[1]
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
state("glow", "a tip that lifts the driver a tier, three lines", { "GLOW UP: you're %s", part = true }, { "%s from %s", part = true },
	{ "%d more tipped rides to %s", part = true })
state("fav", "a favourite", "%s is a favourite. We'll tell you when they're online.")
state("favonline", "a favourite drives now, one button", "%s now drives to %s for %s", "Ride")
state("watch", "a place to watch", "We'll tell you when a driver to %s comes online")
state("rings", "the alert rings, its switch on it", "A driver to %s is online · %s %s", "Turn alert off")
state("blocked", "a blocked rider", "%s left without paying: blocked. Click to undo.")
state("away", "paused", "Paused: no new invites")
state("ask", "a clicker is needed, one button", "%s needs a clicker.", "Click to help")
-- (a sentence with a number is not named: Russian has other words for 2 than for 5)
state("offer", "riders are looking, two buttons", "Open up", "Not now")
state("stay", "stay for the next portal, two buttons", "Stay a minute for the next portal?", "Stay", "Leave")
state("autosummon", "another addon accepts summons", "%s accepts summons for you. To check the fare first, switch that off: %s")
state("undo", "after a reset", "Undo")
state("both", "the portal call with an Undo under it", "Undo")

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
