-- Settings: Riding, the rows of Advanced mode (UI.Settings.Rows, Mod.Data "ridingAdv").
local function to(id)
	return function(g)
		local st, Rows = g.UI.settings, g.W.Mod("UI.Settings.Rows")
		local r = Rows.Shown("ridingAdv").rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		if g.data then g.UI.Act(Rows, "set", { id = "thankText", value = "x" }) Rows.Shown("ridingAdv"):Do("thankText", "value", g.data) end
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(5) -- (the toast is gone again)
	end
end
return {
	id = "setrows_riding_advanced", title = "Settings: Riding, Advanced", side = "settings",
	files = { "UI/Settings/Rows.lua" },
	open = function(g) g.UI.OpenSettings("riding") end,
	frame = function(g) return g.UI.settings.ridingAdv end,
	data = function(g) g.W.SetAdvanced(true) end,
	words = { folded = 120, unfolded = 140 }, -- (what Wuber sends is said in full, on purpose)
	states = {
		{ id = "network", after = to("groupShare"), shows = { "Share drivers with my guild and group" } },
		{ id = "driver", after = to("autoAccept"), shows = { "Your driver", "Auto-accept my driver's invite", "Leave the driver's group after I pay" } },
		{ id = "refused", title = "a thank-you that reads as a request", data = "can I get a summon to Booty Bay please", after = to("thankWhisper"), shows = { "Thank-you message", "Reset" } },
		{ id = "worth", after = to("timeValue"), shows = { "My time is worth", "What Wuber sends" } },
	},
}
