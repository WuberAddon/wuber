-- Pictures for the website's Wuber Eats pages (made-up names and orders).
local Made = assert(loadfile("tests/v3_slots_eats/states.lua"))()
local ORG, UC = 1454, 1458
local function mg(key, name, map, near, water, food, fee, rank, rw, rf)
	return { key = key, name = name, map = map, sameZone = near, water = water, food = food, fee = fee, rank = rank, maxWater = 7, maxFood = 7, readyWater = rw, readyFood = rf, age = 2 }
end
Made.MAGES = {
	mg("a-demo", "Miarosalind", ORG, true, 60, 40, 5000, 3, 96, 32), mg("b-demo", "Bramwell", ORG, true, 20, 40, 3500, 2, 32, 32),
	mg("c-demo", "Talvenorith", UC, false, 60, 0, 4000, 1, 64, 0), mg("d-demo", "Parsnip", UC, false, 40, 40, 6000, 4, 64, 64),
}
local function offer(n, name, level, map, rows, more)
	local o = { id = "w" .. n, role = "mage", state = "waiting", buyer = "w" .. n, buyerName = name, level = level, map = map, rows = rows, fee = 5000, at = n }
	for k, v in pairs(more or {}) do o[k] = v end
	return o
end
local function r(item, stacks) return { item = item, stacks = stacks } end
local function open(g) g.W.Eats.OpenOrder(nil) g.wait(1) end
local function sheet(g)
	open(g)
	g.click(g.W.Mod("UI.Eats.Card").page.frame.shop.rows[1])
	g.wait(1)
end
local function console(...)
	local more = Made.press(...)
	return function(g) g.W.Eats.OpenMage() g.wait(1) more(g) g.wait(1) end
end
local BAGS = { { id = 8077, kind = "water", count = 20 }, { id = 8079, kind = "water", count = 80 }, { id = 22895, kind = "food", count = 40 } }
local TITLE = { TitleRank = 2, TitleName = function(W) return W.L["Crumb Courier"] end, InviteOn = true, CanMake = function() return 7 end }
return {
	id = "web_eats", title = "web", side = "rider", name = "Pip Rider", class = "PRIEST", views = { "folded" }, files = { "UI/Eats/Shop.lua" }, parent = "window",
	open = function(g) g.UI.SelectTab("Eats") end, frame = Made.frame,
	data = function(g)
		local W = g.W
		W.SetAdvanced(true)
		Made.install(W, g.data, g.env)
		W.Eats.ItemIcon = function() return nil end -- (the game's own pictures are not here: the rows without them)
		W.HelperStatus = function() return "mac" end
		W.drivers["ola reed"] = { key = "ola reed", name = "Ola Reed", dest = "Undercity", price = 15000, state = "open", queue = 0, team = 3, crew = 3, heard = g.env.GetTime() }
	end,
	states = {
		{ id = "card", data = { mages = { 1, 2, 3 } }, after = function(g) open(g) g.wait(3) end, shows = { { "Miarosalind", part = true } } },
		{ id = "card3", data = { mages = { 1, 2, 4 } }, after = open, shows = { { "Miarosalind", part = true } } },
		{ id = "order", data = { mages = { 1 } }, after = sheet, shows = { { "Order", part = true } } },
		{ id = "first", data = { mage = true, first = true, bags = BAGS }, shows = { "Start delivering" } },
		{ id = "mage", data = { mage = true, off = true, bags = BAGS, says = TITLE }, after = console("More"), shows = { "Start delivering" } },
		{ id = "console", data = { mage = true, bags = BAGS, says = TITLE }, after = console("More"), shows = { "Advertise deliveries" } },
		{ id = "asked", data = { mage = true, bags = BAGS, offers = { offer(1, "Eve", 37, ORG, { r(8077, 2) }), offer(2, "Dan", 60, ORG, { r(8079, 2), r(22895, 1) }), offer(3, "Gus", 58, UC, { r(8079, 3) }) } },
			after = function(g) g.wait(3) end, shows = { "Accept" } },
	},
}
