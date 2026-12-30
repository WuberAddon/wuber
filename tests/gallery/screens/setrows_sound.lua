-- Settings: Sound and effects (UI.Settings.Rows, Mod.Data "sound").
local function to(id)
	return function(g)
		local st = g.UI.settings
		local r = g.W.Mod("UI.Settings.Rows").Shown("sound").rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(2)
	end
end
return {
	id = "setrows_sound", title = "Settings: Sound and effects", side = "settings",
	words = { folded = 110, unfolded = 130 }, -- (a page of settings says what each of them does)
	files = { "UI/Settings/Rows.lua" },
	open = function(g) g.UI.OpenSettings("sound") end,
	frame = function(g) return g.UI.settings.sound end,
	data = function(g)
		local d = g.data or {}
		g.W.db.driverSounds, g.W.db.fx = d.sounds, d.fx
		g.env.C_CVar = setmetatable({ GetCVar = function(name) if name == "nameplateShowFriends" then return d.plates and "1" or "0" end end }, { __index = g.env.C_CVar })
		if d.december then -- (the hat has its row in that month)
			local was = g.env.date
			g.env.date = function(how, ...) return how == "%m" and "12" or was(how, ...) end
		end
		if d.pioneer then g.W.PIONEERS = { riders = { [g.W.Ruleset() or "here"] = { g.W.Me() } }, drivers = {} } end
	end,
	states = {
		{ id = "sounds", shows = { "Sounds", "Driver sounds", "Fares only", "Zensunim ping" } },
		{ id = "effects", title = "friendly nameplates are off", after = to("fx"), shows = { "Effects", "Calm", "Reduce motion", "Badges over heads", "Turn on friendly nameplates" } },
		{ id = "effects_on", title = "friendly nameplates are on, light effects, emblems, December", data = { plates = true, fx = "light", sounds = "fares", pioneer = true, december = true }, after = to("fx"),
			shows = { "Badges over heads", "Crowns, badges and Pioneer emblems over nameplates.", "Christmas hat" } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "effects", words = { "Driver sounds", "All", "Fares only", "Off" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "effects,effects_on", words = { "Coin chime and rising notes on every fare." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "effects,effects_on", words = { "Sounds", "Heard with the game's Sound Effects off.", "Play Wuber sounds on the Master channel" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "sounds", words = { "Badges over heads", "Crowns and badges over nameplates.", "Full", "Reduce motion" }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
