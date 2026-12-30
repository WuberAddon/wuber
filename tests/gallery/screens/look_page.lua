-- Settings: Look and size (UI.Settings.ThemePicker, Mod.Data "window"): the looks, the themes, the effects, the size.
local function mod(g) return g.W.Mod("UI.Settings.ThemePicker") end
local function page(g) return g.W.Mod("UI.Settings.Rows").Shown("window", mod(g)) end
local function to(id, act, up)
	return function(g)
		if act then act(g, page(g)) g.wait(1) end
		local st, r = g.UI.settings, page(g).rows[id]
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8 - (up or 0)))
		g.wait(2)
	end
end
local function open(g, p) p:Do("mix") end
local function changed(g, p)
	p:Do("mix")
	p:Do("corner", "value", 2)
end
local function kept(g, p)
	changed(g, p)
	p:Do("saveLook", "value", "Night bus")
end
-- (the pictures and the layout check put a look on after this, so the name over the pictures is that one's)
return {
	id = "look_page", title = "Settings: Look and size", side = "settings",
	words = { folded = 140, unfolded = 190 }, -- (a page of settings says what each of them does; every theme has its name)
	files = { "UI/Settings/ThemePicker.lua" },
	open = function(g) g.UI.OpenSettings("window") end,
	frame = function(g) return g.UI.settings.rest end,
	data = function(g) if g.data and g.data.adv then g.W.SetAdvanced(true) end end,
	states = {
		{ id = "looks", title = "the four looks", shows = { "Choose your look", "Phone", "One Piece" } },
		{ id = "mixing", title = "a look being mixed", after = to("mix", open), shows = { "Frame", "Round corners", "The island" } },
		{ id = "changed", title = "changed: it can be kept, undone or reset", after = to("saveLook", changed), shows = { "Reset", "Undo" } },
		{ id = "kept", title = "a look of the player's own", after = to("glass", kept, 300), shows = { "Night bus" } },
		{ id = "themes", title = "the themes", after = to("theme"), shows = { "Theme", "Daylight", "Parchment" } },
		{ id = "picked", title = "a theme just picked", after = to("theme", function(_, p) p:Do("theme", "value", "ocean") end), shows = { "Ocean", "Undo" } },
		{ id = "skins", title = "the living skins", after = to("skins"), shows = { "Moving looks", "Frost" } },
		{ id = "size", title = "the size", after = to("sizeChoice"), shows = { "Size", "Fit my screen" } },
		{ id = "end", title = "streaming and the server type", after = to("streamHide", function(g) mod(g).SetRealmTypePickerOpen(true) end), shows = { "Server type", "Hardcore" } },
		{ id = "wide", title = "wide pages", views = { "unfolded" }, data = { adv = true }, after = to("winHeight"), shows = { "Window height" } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "looks,mixing,changed,kept,themes,picked,skins,size,end,wide", words = { "Choose your look", "Undo", "Reset", "Moving looks" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "skins", locale = "zhCN,zhTW", words = { "Size" }, reason = "the heading under the skins crosses the lower edge of the page, which scrolls" },
		{ kind = "clipped", state = "size", words = { "Advanced mode", "Server type", "Choose", "Wuber's own text in English instead of your game's language; a change takes effect after a /reload.", "Other players show as Rider 1 or Driver 2 in Wuber.", "A tiny mark the Wuber Streamer Kit looks for." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "end,wide", words = { "Wide pages", "Some pages open out to two panes.", "Auto", "Advanced mode", "Every setting, and Wuber's extra tools." }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
