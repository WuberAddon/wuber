-- Help, "How Wuber finds drivers" (UI.Settings.Panel).
return {
	id = "setshell_help", title = "Help: how Wuber finds drivers", side = "settings",
	files = { "UI/Settings/Panel.lua" },
	data = function(g) g.W.SetAdvanced(g.view == "unfolded") end, -- (the simple window is never wide)
	open = function(g)
		if g.data == "settings" then g.UI.OpenSettings() g.wait(1) end
		g.UI.OpenHelp(g.data or "home", g.data)
	end,
	frame = function(g) return g.UI.settings.help.panel end,
	words = { folded = 130, unfolded = 260 }, -- (a page to read)
	states = {
		{ id = "first", shows = { "How Wuber finds drivers" } },
		{ id = "settings", title = "opened from Settings", data = "settings", shows = { "How Wuber finds drivers" } },
		{ id = "address", title = "at the address", data = "address", shows = { "Where to get Wuber" } },
		{ id = "end", title = "its end", after = function(g) g.UI.ScrollHelp(-99) g.wait(2) end, shows = { "Report a bug", "Send feedback" } },
	},
	allow = {
		-- (it scrolls: whatever stands at its edge is cut there, in one language or another)
		{ kind = "clipped", state = "first,settings,address,end", reason = "it crosses an edge of the page, which scrolls", words = {
			"Wuber is a radio network. Drivers call out; every Wuber on your realm hears them.",
			"It reaches every Wuber on your realm.",
			"Whispers are the backup, so a driver may show a few seconds late. A driver's price comes only from that driver's own character.",
			"More users, more drivers. Your list grows with every ride and favourite.",
			"Drivers: Wuber adds the [Wuber] tag to your advert for you. Other players' Wuber reads it.",
			"Each ruleset is its own world. You only see your own.",
			"World map: best with the free OpenMap addon.",
			"Nobody there? Wait a minute. Tap Ping drivers. Tap Tell me.",
			"Nothing here is shared outside the game, and Wuber never sends anything in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off).",
			"/wuber netreport: a network report to copy and share (counts only, no names)",
			"Where to get Wuber",
			"To stop the note that says a newer Wuber is out, type /wuber updates off.",
			"Tips",
			"A short hint on the Ride tab.",
			"Something not working?",
			"Make a report to copy. Nothing is sent.",
			"Got an idea?",
			"Tell us what would make Wuber better.",
		} },
	},
}
