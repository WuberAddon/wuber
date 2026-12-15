-- The flight master side of the fake game (tests/lib/fakes8.lua, World:openTaxi) against the 1.60.1 client.
-- Paths are under Blizzard's Interface/AddOns. What the calls answer away from a flight master is not
-- recorded yet: the fake takes "nothing to name".
local T = ...
local H = T.H
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld()
	return w, T.rider(w, nil, { spot = "Orgrimmar" })
end

test("fake taxi: TaxiFrame and TaxiRouteMap are there from login, hidden [Blizzard_UIPanels_Game TaxiFrame.xml]", function()
	local _, r = rider()
	local env = r.env
	ok(env.TaxiFrame and env.TaxiRouteMap, "both frames")
	eq(env.TaxiFrame:IsShown(), false)
	eq(env.FlightMapFrame, nil, "FlightMapFrame loads on demand")
end)

test("fake taxi: the slot reads are callable with no flight map [Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:54]", function()
	local _, r = rider()
	local env = r.env
	eq(env.NumTaxiNodes(), 0)
	eq(env.TaxiNodeName(1), nil)
	eq(env.TaxiNodeGetType(1), "NONE")
	eq(env.TaxiNodeCost(1), 0)
end)

test("fake taxi: a flight map runs TaxiFrame's OnShow with the nodes readable, event or not [TaxiFrame.xml]", function()
	for _, silent in ipairs({ false, true }) do
		local w, r = rider()
		local env = r.env
		w.noTaxiOpened = silent
		local seen, hidden, closed = {}, 0, 0
		env.TaxiFrame:HookScript("OnShow", function() seen[#seen + 1] = env.NumTaxiNodes() end)
		env.TaxiFrame:HookScript("OnHide", function() hidden = hidden + 1 end)
		local f = env.CreateFrame("Frame")
		f:RegisterEvent("TAXIMAP_CLOSED")
		f:SetScript("OnEvent", function() closed = closed + 1 end)
		w:openTaxiMap(r, H.realTaxi("Kalimdor", "Orgrimmar"))
		eq(#seen, 1, "OnShow ran once")
		eq(seen[1], 22, "with the nodes")
		w:closeTaxiMap(r)
		eq(hidden, 1, "OnHide ran")
		eq(closed, 1, "one TAXIMAP_CLOSED")
	end
end)

test("fake taxi: hiding TaxiFrame closes the flight map [TaxiFrame.xml OnHide: CloseTaxiMap]", function()
	local w, r = rider()
	local env = r.env
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Orgrimmar"))
	env.TaxiFrame:Hide()
	eq(r.taxi.open, false)
	eq(#env.C_TaxiMap.GetAllTaxiNodes(1414), 0)
end)

test("fake taxi: GetAllTaxiNodes rows carry every TaxiNodeInfo field [Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua]", function()
	local w, r = rider()
	local env = r.env
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Orgrimmar", { known = { "Crossroads" } }))
	local by = {}
	for _, n in ipairs(env.C_TaxiMap.GetAllTaxiNodes(1414)) do by[n.nodeID] = n end
	local org, xr, far = by[23], by[25], by[40]
	eq(org.state, env.Enum.FlightPathState.Current)
	eq(xr.state, env.Enum.FlightPathState.Reachable)
	eq(far.state, env.Enum.FlightPathState.Unreachable)
	local x, y = org.position:GetXY()
	eq(x, 0.62801)
	eq(y, 0.4434)
	eq(org.textureKit, "")
	eq(org.useSpecialIcon, false)
	eq(org.isMapLayerTransition, false)
	eq(org.specialIconCostString, nil)
	eq(env.TaxiNodeName(org.slotIndex), org.name)
end)

test("fake taxi: Enum.FlightPathState and Enum.FlightPathFaction [TaxiMapDocumentation.lua]", function()
	local _, r = rider()
	local E = r.env.Enum
	eq(E.FlightPathState.Current, 0)
	eq(E.FlightPathState.Reachable, 1)
	eq(E.FlightPathState.Unreachable, 2)
	eq(E.FlightPathFaction.Neutral, 0)
	eq(E.FlightPathFaction.Horde, 1)
	eq(E.FlightPathFaction.Alliance, 2)
end)
