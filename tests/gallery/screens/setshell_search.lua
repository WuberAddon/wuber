-- Settings: the search (UI.Settings.Find).
return {
	id = "setshell_search", title = "Settings: the search", side = "settings",
	files = { "UI/Settings/Find.lua" },
	open = function(g)
		g.UI.OpenSettings()
		g.wait(1)
		-- a setting's own name, one of its other words, or plain words: in the language shown
		local d, L = g.data, g.W.L
		local words = d.words or d.name and L[d.name]
		if d.other then words = g.W.Mod("UI.Settings.Rows").KEYWORDS[L[d.other]]:match("^%S+%s+(%S+)") end
		if d.last then words = g.W.Mod("UI.Settings.Rows").KEYWORDS[L[d.last]]:match("(%S+)$") end
		g.W.Mod("UI.Settings.Panel").search(words)
	end,
	frame = function(g) return g.UI.settings.panel end,
	data = function(g) g.W.SetAdvanced(g.view == "unfolded") end, -- (the simple window is never wide)
	words = { folded = 110, unfolded = 130 },
	states = {
		{ id = "one", title = "found by its name", data = { name = "Minimap button" }, shows = { "Minimap button" } },
		{ id = "why", title = "found by another word", data = { other = "Sounds" }, shows = { "Sounds" } },
		{ id = "help", title = "replay: the way to Help", data = { last = "Help: how Wuber finds drivers" }, shows = { "Help: how Wuber finds drivers" } },
		{ id = "many", title = "more than fit", data = { words = "wuber" }, shows = { "Settings" } },
		{ id = "advanced", title = "a setting of Advanced mode", views = { "folded" }, data = { name = "Auto-accept my driver's invite" }, shows = { "Auto-accept my driver's invite" } },
		{ id = "none", title = "nothing", data = { words = "zzqx" }, shows = { "No settings match", "Clear" } },
	},
	allow = {
		-- (it scrolls: whatever stands at its edge is cut there, in one language or another)
		{ kind = "clipped", state = "many", reason = "it crosses an edge of the page, which scrolls", words = {
			"Riding",
			"Suggestions",
			"matches: wuber",
			"matches: %s",
			"No pop-ups", "Look and size", "%s · Advanced",
			"Accept the invite of a seller I whispered",
			"Auto-accept my driver's invite",
			"Sound and effects",
		} },
	},
}
