-- The moments that play over the game's own screen (FX/Moments.lua), window open or shut: the rider's GLOW UP, BALLER MODE,
-- the crown. (3.0.0: after a ride nothing comes, and the driver's own GLOW UP is a toast: the toasts' pictures have it.) They take no click and never move with Reduce motion. In the narrow form and the wide one they are the same.
local function M(g) return g.W.Mod("FX.Moments") end

-- how to start each one, and the frame it is drawn in
local PLAY = {
	glow = function(g) return g.W.FX.OnGlow({ side = "rider", tier = g.data.tier, wasTier = g.data.tier - 1, up = true, baller = g.data.baller }, g.W.ShowName("Mia Runner", "driver")) end,
	baller = function(g) return g.W.FX.OnBaller() end,
	crown = function(g) return g.W.FX.OnVig(true) end,
}
local CARD = { glow = "GlowCard", baller = "BallerCard", crown = "VigCard" }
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
		{ id = "glow_rider", title = "the rider's tip did it", data = { play = "glow", tier = 3 }, shows = { "GLOW UP" } },
		{ id = "glow_baller", title = "BALLER GLOW UP, the top tier", data = { play = "glow", tier = 4, baller = true }, shows = { "BALLER GLOW UP" } },
		{ id = "baller", title = "BALLER MODE pressed", data = { play = "baller", at = 1.2 }, shows = { "BALLER MODE", "+5g" } },
		{ id = "crown", title = "the crown", data = { play = "crown", at = 1.8 }, shows = { "VIG", "Very Important Geezer" } },
	},
}
