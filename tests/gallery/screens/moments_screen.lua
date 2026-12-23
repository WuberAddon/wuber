-- The moments that play over the game's own screen (FX/Moments.lua), window open or shut: the thanks after a ride, GLOW UP, BALLER MODE,
-- the crown. They take no click and never move with Reduce motion. In the narrow form and the wide one they are the same.
local function M(g) return g.W.Mod("FX.Moments") end
local function ride(g, price) return { id = "g1", driver = "Mia Runner-Stitches", dest = "Tarren Mill", price = price } end

-- how to start each one, and the frame it is drawn in
local PLAY = {
	thanks = function(g) return g.W.FX.PlayThanks(ride(g, 5000), 1) end,
	coupon = function(g) return g.W.FX.PlayThanks(ride(g, 0), 1) end,
	glow = function(g) return g.W.FX.OnGlow({ side = g.data.side, tier = g.data.tier, wasTier = g.data.tier - 1, up = true, baller = g.data.baller }, "Mia Runner") end,
	baller = function(g) return g.W.FX.OnBaller() end,
	crown = function(g) return g.W.FX.OnVig(true) end,
}
local CARD = { thanks = "ThanksCard", coupon = "ThanksCard", glow = "GlowCard", baller = "BallerCard", crown = "VigCard" }
local function play(g)
	PLAY[g.data.play](g)
	g.wait(g.data.at or 0.9)
end

return {
	id = "moments_screen",
	title = "Moments over the game's screen",
	side = "rider",
	files = { "FX/Moments.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 14 },
	open = function(g)
		g.wait(3)
		play(g)
	end,
	frame = function(g)
		local card = M(g)[CARD[g.data.play]]()
		if not (card and card:IsVisible()) then -- (one that has had its seconds plays again for the next look)
			play(g)
			card = M(g)[CARD[g.data.play]]()
		end
		return card
	end,
	states = {
		{ id = "thanks", title = "the ride is over and paid", data = { play = "thanks" }, shows = { "Thanks for riding with Wuber" } },
		{ id = "coupon", title = "a ride at no charge: smaller", data = { play = "coupon" }, shows = { "Thanks for riding with Wuber" } },
		{ id = "glow_driver", title = "the driver's own GLOW UP", data = { play = "glow", side = "driver", tier = 2 }, shows = { "GLOW UP" } },
		{ id = "glow_rider", title = "the rider's tip did it", data = { play = "glow", side = "rider", tier = 3 }, shows = { "GLOW UP" } },
		{ id = "glow_baller", title = "BALLER GLOW UP, the top tier", data = { play = "glow", side = "rider", tier = 4, baller = true }, shows = { "BALLER GLOW UP" } },
		{ id = "baller", title = "BALLER MODE pressed", data = { play = "baller", at = 1.2 }, shows = { "BALLER MODE", "+5g" } },
		{ id = "crown", title = "the crown", data = { play = "crown", at = 1.8 }, shows = { "VIG", "Very Important Geezer" } },
	},
}
