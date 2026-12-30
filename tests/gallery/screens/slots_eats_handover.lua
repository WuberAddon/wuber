-- Wuber Eats: the handover, both sides (UI/Eats/Handover.lua), one scene for each state of the inventory. The states and their made-up data are in
-- tests/v3_slots_eats/states.lua; what Ride home's card itself shows is in the screen "eats".
local Made = assert(loadfile("tests/v3_slots_eats/states.lua"))()

-- (3.0.0) the stars are gone: a delivery ends with its words and Order again. The list of states still has them (its tests are kept as they are)
local GONE = { stars = true, tags = true, thanks = true, unseen = true }
local states = { { id = "delivered", title = "delivered", after = Made.press("Delivered"), shows = { "Delivered", { "Order again", part = true } } } }
for _, s in ipairs(Made.handover) do if not GONE[s.id] then states[#states + 1] = s elseif s.id == "stars" then states[1].data = s.data end end

return {
	id = "slots_eats_handover",
	title = "Wuber Eats: the handover, both sides",
	side = "rider",
	name = "Pip Rider",
	class = "PRIEST",
	views = { "folded" }, -- (as every tab but Ride's list: the window is 360 wide here)
	files = { "UI/Eats/Handover.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = Made.frame,
	data = function(g)
		g.W.SetAdvanced(true)
		Made.install(g.W, g.data, g.env)
	end,
	states = states,
	allow = {
		{ kind = "words", state = "others", key = "^words$", reason = "three buyers at once: each has a block of their own, and the page scrolls" },
		{ kind = "clipped", state = "others", words = { { "Conjured Crystal Water", part = true }, { "Pip Rider", part = true } }, reason = "three buyers at once: the page scrolls, and a line stands at its edge" },
		{ kind = "clipped", state = "others", locale = "zhCN", words = { { "50s", part = true }, "Position not shared by the game here" }, reason = "three buyers at once, in Chinese: the page scrolls, and a line stands at its edge" },
		{ kind = "clipped", state = "others", locale = "ptBR", words = { { "50s", part = true }, "Position not shared by the game here" }, reason = "three buyers at once, in Portuguese: the page scrolls, and a line stands at its edge" },
		{ kind = "clipped", state = "others", locale = "koKR,zhTW", words = { { "50s", part = true } }, reason = "three buyers at once: the page scrolls, and a line stands at its edge" },
		{ kind = "clipped", state = "pay_most,toohigh", locale = "koKR", words = { { "Conjured Cinnamon Roll", part = true } }, reason = "Korean: the last line of the goods at the lower edge of the page, which scrolls; the sum and the warning stand over it" },
		{ kind = "clipped", state = "live_buyer", locale = "koKR", words = { { "Conjured Crystal Water", part = true }, { "%s accepted. Your Mage is on the way.", part = true } }, reason = "Korean: the last lines of the order's card at the lower edge of the page, which scrolls" },
		{ kind = "clipped", state = "toohigh", locale = "zhCN", words = { { "Conjured Crystal Water", part = true } }, reason = "Chinese: the last line at the lower edge of the page, which scrolls" },
	},
}
