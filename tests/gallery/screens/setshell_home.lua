-- Settings: the way in (UI.Settings.Find, UI.Settings.Panel): folded its first page, wide the list beside a section.
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(d.adv == true) -- (the simple window is never wide)
	if d.off then W.db.sound, W.db.mapPins, W.db.minimapHidden, W.db.plates, W.db.fx = false, false, true, false, "off" end
end
local function to(share) -- the first page scrolled so far down
	return function(g)
		local home = g.UI.settings.find.home
		if home:IsVisible() then home:ScrollTo(home.max * share, true) end
		g.wait(1)
	end
end
local function pick(key) -- a section of the wide list
	return function(g)
		g.UI.Act(g.W.Mod("UI.Settings.Panel"), "pick", key)
		g.wait(1)
	end
end
return {
	id = "setshell_home", title = "Settings: the first page", side = "settings",
	files = { "UI/Settings/Panel.lua", "UI/Settings/Find.lua" },
	open = function(g) g.UI.OpenSettings() end,
	-- (wide, the list is what is judged: the pages of the sections that are not open lie outside the pane's range)
	frame = function(g) return g.view == "unfolded" and g.UI.settings.nav or g.UI.settings.panel end,
	data = data,
	class = "WARLOCK",
	words = { folded = 110, unfolded = 190 },
	states = {
		{ id = "first", title = "a new player", views = { "folded" }, shows = { "Settings", "Riding", "Map", "Sound and effects" } },
		{ id = "end", title = "scrolled to its end", views = { "folded" }, after = to(1), shows = { "Report a bug" } },
		{ id = "driver", title = "a driver, Advanced mode", data = { adv = true }, shows = { "Riding", "Driving", "Map" } },
		{ id = "wide_sound", title = "wide, a page that fills its pane", views = { "unfolded" }, data = { adv = true }, after = pick("sound"), shows = { "Sound and effects" } },
		{ id = "wide_window", title = "wide, a page of its old width", views = { "unfolded" }, data = { adv = true }, after = pick("window"), shows = { "This window" } },
		{ id = "driver_end", title = "a driver, scrolled to its end", views = { "folded" }, data = { adv = true }, after = to(1), shows = { "Report a bug" } },
		{ id = "off", title = "nearly everything off", views = { "folded" }, data = { off = true }, shows = { "Settings", "Sound and effects" } },
	},
	allow = {
		-- (it scrolls: whatever stands at its edge is cut there, in one language or another)
		{ kind = "clipped", state = "end,driver,driver_end,wide_sound,wide_window", reason = "it crosses an edge of the page, which scrolls", words = {
			"Auto-accept my driver's invite",
			"Drivers on the world map",
			"Sounds",
			"Sound and effects",
			"Sound on · effects full · badges on",
			"Badges over heads",
			"Crowns and badges over nameplates.",
			"Reduce motion",
			"Theme",
			"Streaming: login cover marker",
			"A tiny mark the Wuber Streamer Kit looks for.",
			"Streaming: hide names",
			"Other players show as Rider 1 or Driver 2 in Wuber.",
		} },
	},
}
