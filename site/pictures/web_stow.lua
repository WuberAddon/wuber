local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")
return {
	id = "web_stow", title = "web", side = "rider", files = { "UI/Stow/Card.lua" }, views = { "folded" },
	open = function(g) if g.data.list then g.W.Stow.OpenList() else g.W.Stow.OpenShelf() end g.wait(2) end,
	frame = function(g) return g.UI.state.screens[g.data.list and "stowList" or "stow"].frame end,
	data = function(g)
		g.W.HelperStatus = function() return "mac" end
		M.spots(g.W, M.day({ [2] = { here = M.HERE }, [3] = { creature = "s4", place = "Thunder Bluff", kind = "city", here = { here = false, bars = 2 } } }))
		local T = 1798000000 -- December 2026
		local function e(n, where, best, clean, ago) return { n = n, where = where, best = best, clean = clean, first = T + 86400 * (9 - ago) } end
		M.album(g.W, { s1 = e(12, "Ratchet", 24, true, 20), s2 = e(7, "The Barrens", 31, false, 14), s4 = e(5, "Orgrimmar", 33, true, 12), s5 = e(2, "Everlook", 48, true, 8),
			s6 = e(4, "Stranglethorn Vale", 39, false, 9), s7 = e(3, "Mulgore", 27, true, 5) })
		M.drivers(g.W, { { "Gadgetzan", 25000 }, { "Orgrimmar", 15000 }, { "Thunder Bluff", 20000 }, { "Ratchet", 12000 } })
	end,
	states = {
		{ id = "here", data = {}, shows = { "Pick it up" } },
		{ id = "list", data = { list = true }, after = function(g) g.click(g.UI.state.screens.stowList.cells[2]) g.wait(1) end, shows = { "Passenger list" } },
	},
}
