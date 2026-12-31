-- Settings: Driving, what everybody who drives sees (UI.Settings.Pages, Mod.Data "driving"); with adv, its rows that wait for Advanced mode too.
local function to(id, act)
	return function(g)
		local st, Rows = g.UI.settings, g.W.Mod("UI.Settings.Rows")
		local r = Rows.Shown("driving", g.W.Mod("UI.Settings.Pages")).rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(1)
		if act then act(st, g) end
		g.wait(1)
	end
end
return {
	id = "setdriving", title = "Settings: Driving", side = "settings", class = "WARLOCK",
	words = { folded = 130, unfolded = 150 }, -- (a page of settings says what each of them does)
	views = { "folded" }, -- (wide shows more than the simple list: setdriving_advanced)
	files = { "UI/Settings/Pages.lua" },
	open = function(g) g.UI.OpenSettings("driving") end,
	frame = function(g) return g.UI.settings.drive end,
	data = function(g)
		local d = g.data or {}
		g.W.SetAdvanced(d.adv == true)
		g.W.Char().badge = d.badge or ""
		if d.key then g.W.Drive.SetKey(d.key) end
	end,
	states = {
		{ id = "first", title = "a new driver", shows = { "Key for the big button", "None set", "You Drive, You Decide", "Run the setup again", "Invite riders who whisper me", "Post an advert when I go online" } },
		{ id = "advanced", title = "in Advanced mode, the big button has a key", data = { adv = true, key = "SHIFT-F8" }, shows = { "Key for the big button", { "On %s", context = "key" }, "Clear", "Invite riders who whisper me", "Guild rides on the house" } },
		{ id = "alerts", after = to("ridersWaiting"), shows = { "Alerts", "Tell me when riders are waiting", "Thank-you alerts", "When a rider only says thank you." } },
		{ id = "badge", title = "Advanced: a badge is picked", data = { adv = true, badge = "star" }, after = to("badge"),
			shows = { "Your badge", "Star", "Reset my earnings" } },
		{ id = "key", title = "Set was pressed: it waits for the key", after = to("drive.key", function(st, g) g.click(st.controls["drive.key"]) end),
			shows = { "Press...", "Clear" } },
		{ id = "reset", title = "the question before the earnings go back to 0", after = to("drive.resetEarnings", function(st) st.resetEarningsOpen() end),
			shows = { "Set your Wuber earnings back to 0? Your settings, badges, titles and trip count stay.", "Reset", "Cancel" } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "first,advanced", words = { "Alerts", "Alerts in battlegrounds" }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
