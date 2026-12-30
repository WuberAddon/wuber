-- Settings: Riding, as a Mage sees it: they deliver (UI.Settings.Rows, Mod.Data "riding").
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(false)
	for _, name in ipairs(d.hidden or {}) do W.HideDriver(name) end
	W.db.onlyWhenOpened = d.quiet
	if d.off then
		for _, id in ipairs({ "flightMapCard", "suggestions", "favOnline", "showDriverNotes", "ballerShades", "glowMine" }) do W.db[id] = false end
		W.db.birdTip, W.db.flightOffers, W.db.stowOff = false, false, true
	end
end
local function to(id) -- the row at the top of the view
	return function(g)
		local st = g.UI.settings
		local r = g.W.Mod("UI.Settings.Rows").Shown("riding").rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(2)
	end
end
return {
	id = "setrows_riding_mage", title = "Settings: Riding, a Mage", side = "settings",
	words = { folded = 110, unfolded = 130 }, -- (a page of settings says what each of them does)
	views = { "folded" }, -- (wide shows more than the simple list: setrows_riding_advanced)
	files = { "UI/Settings/Rows.lua" },
	class = "MAGE",
	open = function(g) g.UI.OpenSettings("riding") end,
	frame = function(g) return g.UI.settings.riding end,
	data = data,
	states = {
		{ id = "eats", title = "Eats for a Mage", after = to("eatsOff"), shows = { "Wuber Eats: on/off", "Deliver as a Mage" } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "eats", words = { "Gold Aviator Shades over other players' heads.", "Gold Aviator Shades: %s left", "Show my GLOW UP", "Over your head and on your row, while open as a driver.", "heading: Suggestions" }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
