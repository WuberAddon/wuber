-- The driver gave the ride away (UI/Gift.lua): the rider's surprise, in its three takes and small, for a window that is shut.
local function G(g) return g.W.Mod("UI.Gift") end
local LONG = "Bartholomewx Strongarm-Stitches"

local function play(g)
	local d = g.data
	g.W.db.reduceMotion = d.still == true
	g.W.db.giftSaved = { id = "g1", saved = d.saved or 30000 }
	if d.unknown then g.W.db.giftSaved.saved = nil end
	G(g).Play({ id = "g1", driver = d.driver or "Mia Runner", gifted = true, price = 0 }, d.take)
	g.wait(d.at or 2)
end
local WORDS = { "%s gave you this ride", "FREE", "You saved %s" }
local function state(id, title, data, shows) return { id = id, title = title, data = data, shows = shows or WORDS } end

return {
	id = "moments_gift",
	title = "The gift: the ride is free",
	side = "rider",
	files = { "UI/Gift.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 15 }, -- (German and French say "you saved" in one word more, beside a fare of gold, silver and copper)
	allow = {
		{ kind = "art", state = "long_wrap", locale = "frFR,esES,esMX,ptBR,ruRU,koKR", words = { "123g 45s 67c", "FREE", "%s gave you this ride" }, detail = "over the picture wrap",
			reason = "a fare of 123g with the words drawn 8 to 15% wider than they are: they reach the see-through room between the paper's teeth, not the paper" },
	},
	open = function(g)
		g.wait(3)
		play(g)
	end,
	frame = function(g)
		if not G(g).Up() then play(g) end -- (one that has had its seconds plays again for the next look)
		return G(g).Card()
	end,
	states = {
		-- (the one that plays: Mod.TAKE)
		state("portal", "it comes out of the portal", { take = "portal" }),
		state("portal_burst", "the same, as it bursts", { take = "portal", at = 1.05 }, { "%s gave you this ride" }),
		state("box", "the present bursts open", { take = "box" }),
		state("wrap", "the card is the present", { take = "wrap" }),
		state("small", "the window is shut", { take = "small" }),
		state("still", "Reduce motion: a still card", { take = "portal", still = true, at = 0.2 }),
		state("unknown", "the fare is not known", { take = "portal", unknown = true }, { "%s gave you this ride", "FREE" }),
		state("long_portal", "the longest name and fare", { take = "portal", driver = LONG, saved = 1234567 }),
		state("long", "the same, the present bursts open", { take = "box", driver = LONG, saved = 1234567 }),
		state("long_wrap", "the same, wrapped", { take = "wrap", driver = LONG, saved = 1234567 }),
		state("long_small", "the same, small", { take = "small", driver = LONG, saved = 1234567 }),
	},
}
