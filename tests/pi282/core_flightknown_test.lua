local T = ...
local test = T.test

test("pi282 idsByName ignores opposite-faction node with same localized name", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Thunder Bluff", class = "WARLOCK", faction = "Horde" })
	w:advance(1)
	c.env.NumTaxiNodes = function() return 2 end
	c.env.GetTaxiMapID = function() return 1414 end
	c.env.TaxiNodeName = function(i)
		return i == 1 and "Donnerfels, Mulgore" or "Nachthafen, Mondlichtung"
	end
	c.env.TaxiNodeGetType = function(i)
		return i == 1 and "CURRENT" or "REACHABLE"
	end
	c.env.C_TaxiMap = {
		GetAllTaxiNodes = function(mapID)
			if mapID ~= 1414 then return {} end
			return {
				{ nodeID = 22, name = "Donnerfels, Mulgore" },
				{ nodeID = 49, name = "Nachthafen, Mondlichtung" },
				{ nodeID = 69, name = "Nachthafen, Mondlichtung" },
			}
		end,
	}
	local added = c.W.FlightKnown.MapOpened()
	T.eq(added, 2, "both Horde flight paths should be recorded")
	T.eq(c.W.FlightKnown.Is(22), true, "Thunder Bluff")
	T.eq(c.W.FlightKnown.Is(69), true, "Horde Moonglade not shadowed by Alliance node 49")
	T.eq(c.W.FlightKnown.Is(49), false, "Alliance Moonglade stays unknown")
	T.clean(w)
end)
