-- Rider: the Wuber Eats offers over the world (UI/Eats/Offer.lua), the window shut. The Mages are made up.
local BOTH = { water = 20, food = 20 }
local function open(g)
	g.UI.SelectTab("Ride")
	g.wait(0.5)
	g.UI.Toggle(false)
	g.wait(1)
	local E, d = g.W.Eats, g.data
	local heard = {}
	for i = 1, d.mages or 1 do
		heard[i] = { key = "mage" .. i, name = "Miarosalind", map = 1454, sameZone = true, water = d.brings.water, food = d.brings.food, fee = 1500, rank = 12, age = 2 }
	end
	E.Couriers = function() return heard end
	E.IsMage = function() return false end
	E.AskMages = function() return false end
	g.W.Char().eatsOffer = nil
	if not g.W.Mod("UI.Eats.Offer").Try(d.moment, true) then error("the offer did not come: " .. tostring(g.W.Mod("UI.Eats.Offer").Why(d.moment, true))) end
	g.wait(1)
end

return {
	id = "eats_offer",
	title = "Wuber Eats offers",
	side = "rider",
	name = "Pip Rider",
	class = "PRIEST",
	files = { "UI/Eats/Offer.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 28 },
	open = open,
	frame = function(g) return g.W.Mod("UI.Eats.Offer").Card() end,
	states = {
		{ id = "hungry", title = "sat down with bought food", data = { moment = "eat", brings = { food = 20, water = 0 } },
			shows = { "Hungry? A Mage can bring you food.", { "%d Mage delivering" }, "Order food", "Not now" } },
		{ id = "thirsty", title = "little mana after a fight", data = { moment = "eat", mages = 3, brings = { food = 0, water = 20 } },
			shows = { "Thirsty? A Mage can bring you water.", "Order water", "Not now" } },
		{ id = "both", title = "food and water", data = { moment = "eat", mages = 2, brings = BOTH }, shows = { "A Mage can bring you food and water.", "Order", "Not now" } },
		{ id = "here", title = "the first Mage on this character", data = { moment = "hello", brings = BOTH },
			shows = { "A Mage can bring you food and water.", "Order from Wuber, and a Mage brings it wherever you are.", "Order", "Not now" } },
	},
}
