local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- (24 Dec: beside a summon the header names no crossing any more: "zeppelin" read as what the player gets. The words that do speak of the
-- way without a summon still name the right one)
test("r47 l3: AUD-174 Undercity to Booty Bay takes the Undercity zeppelin, not a boat; the route header beside a summon names neither", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity" })
	T.settle(w)
	local B = r.W.Mod("UI.Rider.Booking")
	local route = r.W.FlightRoute(nil, "Booty Bay")
	eq(table.concat(route, ","), "11,20,18", "route: Undercity tower, Grom'gol tower, Booty Bay")
	local h = B.RouteHeader(r.env.UIParent, 324)
	h:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	eq(B.Via("Orgrimmar"), "zeppelin", "control: Orgrimmar")
	eq(B.Via("Booty Bay"), "zeppelin", "the first hop (11 to 20) is the Undercity-Grom'gol zeppelin")
	h:Update("Orgrimmar")
	eq(h.viaText, nil, "Orgrimmar: no crossing beside the summon")
	h:Update("Booty Bay")
	w:advance(0.1)
	eq(h.viaText, nil, "nor for Booty Bay")
	ok(not h.via:IsShown() and not (h.data and h.data.tip or ""):find("zeppelin", 1, true), "no tag, and none in the tooltip")
	T.clean(w)
end)
