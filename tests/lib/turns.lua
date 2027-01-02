-- tests/lib/turns.lua: a rider whose own order among drivers at equal or close fares is one the test knows.
-- (4.2.1) Each rider has an order of their own there (W.TieRank), and another one after each ride. A test that goes by who is asked or listed first
-- says here whose turn it is, or it is green by luck.
--
-- local turns = dofile(T.dir .. "/lib/turns.lua")(T)
-- turns(r, "Ana Smith", "Bea Jones", "Cal Brown") -- among close fares Ana comes first for this rider, then Bea, then Cal. Before the page is opened
--
-- It gives the rider such an order, saved as the game saves it: so it is the same after a /reload. Nothing else is touched, the order
-- is still worked out by the addon: who is cheaper outright, a favourite, a driver with a line stand where they stand.
return function(T)
	return function(r, ...)
		local W, keys = r.W, {}
		for i, name in ipairs({ ... }) do keys[i] = W.Key(name) end
		if #keys < 2 then error("lib/turns.lua: an order has two drivers at least", 2) end
		for n = 1, 50000 do
			W.db.ownTurns = { n = n, at = r.env.time() }
			local fits = true
			for i = 2, #keys do
				if W.TieRank(keys[i - 1]) >= W.TieRank(keys[i]) then fits = false break end
			end
			if fits then return n end
		end
		error("lib/turns.lua: no number puts them in this order. Is it still a part of W.TieRank?", 2)
	end
end
