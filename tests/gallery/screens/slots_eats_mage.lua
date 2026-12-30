-- Wuber Eats: the Mage's console and the orders to answer (UI/Eats/Console.lua), one scene for each state of the inventory. The states and their made-up data are in
-- tests/v3_slots_eats/states.lua; what Ride home's card itself shows is in the screen "eats".
local Made = assert(loadfile("tests/v3_slots_eats/states.lua"))()

return {
	id = "slots_eats_mage",
	title = "Wuber Eats: the Mage's console and the orders to answer",
	side = "driver",
	name = "Pip Rider",
	class = "MAGE",
	views = { "folded" }, -- (as every tab but Ride's list: the window is 360 wide here)
	files = { "UI/Eats/Console.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = Made.frame,
	data = function(g)
		g.W.SetAdvanced(true)
		Made.install(g.W, g.data, g.env)
	end,
	states = Made.mage,
	allow = {
		{ kind = "clipped", state = "five", locale = "zhCN", words = { { "Conjured Crystal Water", part = true } }, reason = "five orders, in Chinese: the page scrolls, and a line stands at its edge" },
		{ kind = "clipped", state = "five", locale = "koKR,zhTW", words = { { "Conjured Crystal Water", part = true } }, reason = "five orders, in Korean and in Chinese: the page scrolls, and a line stands at its edge" },
	},
}
