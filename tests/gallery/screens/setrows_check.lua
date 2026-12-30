-- Settings: Check my game and its results, at the end of This window (UI.Settings.Rows, Mod.Data "check", Mod.CheckData).
local GOOD = { { name = "Drawing", ok = true }, { name = "World map", ok = true }, { name = "Hidden channel", ok = true }, { name = "Group invites", ok = true }, { name = "Sounds", ok = true } }
local BAD = { { name = "Drawing", ok = true }, { name = "World map", ok = false, detail = "the game's map did not answer in time, so pins may be missing until the next login" },
	{ name = "Hidden channel", ok = false, detail = "no free channel" }, { name = "Sounds", ok = true } }
local function toEnd(g)
	local st = g.UI.settings
	st.scrollTarget = st.scrollMax
	g.wait(2)
end
local function check(g)
	toEnd(g)
	g.click(g.UI.settings.controls.check)
	g.wait(2)
end
return {
	id = "setrows_check", title = "Settings: Check my game", side = "settings",
	views = { "folded" },
	words = { folded = 90, unfolded = 120 }, -- (what failed is said in full)
	files = { "UI/Settings/Rows.lua" },
	open = function(g) g.UI.OpenSettings("window") end,
	frame = function(g) return g.UI.settings.winChk end,
	data = function(g)
		local d = g.data or {}
		g.W.SetAdvanced(false)
		g.W.SelfTest = function() return d.list or GOOD end
		if d.driver then
			g.W.Drive.Role = function() return "driver" end
			g.W.Drive.Readiness = function() return { { text = "3 Soul Shards", ok = true }, { text = "Choose who summons", ok = false } } end
			g.W.Drive.comm = { sent = 12, failed = 0, heard = 9 }
		end
	end,
	states = {
		{ id = "row", title = "before the check", after = toEnd, shows = { "Check my game", "Check" } },
		{ id = "passed", after = check, shows = { "All %d checks passed. Your game runs Wuber fully." } },
		{ id = "failed", data = { list = BAD }, after = check, shows = { "%d passed, %d not working (Wuber works around them)" } },
		{ id = "driver", data = { driver = true }, after = check, shows = { "All %2$d game checks passed. %1$d driver line needs a look: see your Drive tab." } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "driver", words = { "Choose", "Not known", "Unknown", "Realm type" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "failed,passed", words = { "Colourblind colours", "Stronger contrast and clear colour pairs.", "Test living effects", "Show Wuber in English" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "row", words = { "Daylight Deluxe", "Reset" }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
