-- Wuber Eats: ordering food and water (UI/Eats/Shop.lua), one scene for each state of the inventory. The states and their made-up data are in
-- tests/v3_slots_eats/states.lua; what Ride home's card itself shows is in the screen "eats".
local Made = assert(loadfile("tests/v3_slots_eats/states.lua"))()

return {
	id = "slots_eats_order",
	title = "Wuber Eats: ordering food and water",
	side = "rider",
	name = "Pip Rider",
	class = "PRIEST",
	views = { "folded" }, -- (as every tab but Ride's list: the window is 360 wide here)
	files = { "UI/Eats/Shop.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = Made.frame,
	data = function(g)
		g.W.SetAdvanced(true)
		Made.install(g.W, g.data, g.env)
	end,
	states = Made.order,
	allow = {
		{ kind = "clipped", state = "eight", locale = "enUS", words = { "Talvenorith", "2g 50s" }, reason = "eight Mages, more than the page holds: the row at its lower edge is cut, as in any scrolled list" },
		{ kind = "clipped", state = "eight", locale = "deDE,frFR,esES,esMX,ptBR", words = { { "Undercity", part = true } }, reason = "eight Mages, more than the page holds: the row at its lower edge is cut, as in any scrolled list" },
		{ kind = "clipped", state = "more", locale = "enUS", words = { { "Miarosalind", part = true }, "50s" }, reason = "the page is scrolled down to Weaker, and its first line stands at the edge" },
		{ kind = "clipped", state = "more", locale = "ruRU", words = { "Food" }, reason = "the page is scrolled down to the first Weaker, and the heading of the food stands at the lower edge" },
	},
}
