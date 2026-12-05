-- The fake game's conjured items and probe switch for Wuber Eats (tests/harness.lua): GetItemInfo knows the 14 conjured
-- ids (design section 1, UNVERIFIED in the real game), answers nil first and the name after GET_ITEM_INFO_RECEIVED (U1);
-- GetItemCount counts from the player's fake bag (Client:setBag, which sends BAG_UPDATE_DELAYED); Client:probeFail makes
-- a probe call missing, nil, erroring or secret, and puts it back (U12). lua tests/run.lua "eats fake"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("eats fake: the 14 conjured ids; GetItemInfo nil first, the name after GET_ITEM_INFO_RECEIVED", function()
	local n = 0
	for _ in pairs(H.CONJURED or {}) do n = n + 1 end
	eq(n, 14, "14 conjured items")
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	local env = c.env
	ok(type(env.GetItemInfo) == "function", "GetItemInfo is there")
	if type(env.GetItemInfo) ~= "function" then return end
	local heard = {}
	local f = env.CreateFrame("Frame")
	f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	f:SetScript("OnEvent", function(_, _, id, okInfo) heard[#heard + 1] = { id, okInfo } end)
	eq(env.GetItemInfo(5350), nil, "first ask: not cached yet")
	eq(env.GetItemInfo(5350), nil, "still nil before the event")
	w:advance(0.5)
	eq(#heard, 1, "one GET_ITEM_INFO_RECEIVED")
	eq(heard[1] and heard[1][1], 5350, "for 5350")
	eq((env.GetItemInfo(5350)), "Conjured Water", "the name now")
	eq((env.C_Item.GetItemInfo(22895)), nil, "another id: nil first")
	w:advance(0.5)
	eq((env.C_Item.GetItemInfo(22895)), "Conjured Cinnamon Roll", "then its name")
	eq(env.GetItemInfo(12345), nil, "an unknown id: nil")
	w:advance(0.5)
	eq(#heard, 2, "no event for an unknown id")
	T.clean(w)
end)

test("eats fake: GetItemCount counts the fake bag; a bag change sends BAG_UPDATE_DELAYED", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	local env = c.env
	local delayed = 0
	local f = env.CreateFrame("Frame")
	f:RegisterEvent("BAG_UPDATE_DELAYED")
	f:SetScript("OnEvent", function() delayed = delayed + 1 end)
	eq(env.GetItemCount(5350), 0, "empty bag")
	ok(type(c.setBag) == "function", "Client:setBag is there")
	if type(c.setBag) ~= "function" then return end
	c:setBag(5350, 40)
	eq(env.GetItemCount(5350), 40, "40 water")
	eq(env.C_Item.GetItemCount(5350), 40, "C_Item too")
	eq(delayed, 1, "BAG_UPDATE_DELAYED")
	c:setBag(5350, 0)
	eq(env.GetItemCount(5350), 0, "empty again")
	eq(delayed, 2, "BAG_UPDATE_DELAYED again")
	T.clean(w)
end)

test("eats fake: probeFail makes a call missing, nil, erroring or secret and puts it back", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	local env = c.env
	ok(type(c.probeFail) == "function", "Client:probeFail is there")
	if type(c.probeFail) ~= "function" then return end
	c:probeFail("GetItemCount", "missing")
	eq(env.GetItemCount, nil, "missing")
	eq(env.C_Item.GetItemCount, nil, "missing in C_Item too")
	c:probeFail("GetItemCount", "nil")
	eq(env.GetItemCount(5350), nil, "nil")
	c:probeFail("GetItemCount", "error")
	ok(not pcall(env.GetItemCount, 5350), "error")
	c:probeFail("GetItemCount", "secret")
	eq(env.issecretvalue(env.GetItemCount(5350)), true, "secret")
	c:probeFail("GetItemCount", nil)
	eq(env.GetItemCount(5350), 0, "put back")
	c:probeFail("C_Map.GetBestMapForUnit", "missing")
	eq(env.C_Map.GetBestMapForUnit, nil, "a C_Map call missing")
	c:probeFail("C_Map.GetBestMapForUnit", nil)
	ok(type(env.C_Map.GetBestMapForUnit) == "function", "put back")
	for _, name in ipairs(H.PROBE_CALLS) do
		c:probeFail(name, "missing")
		c:probeFail(name, nil)
	end
	ok(type(env.UnitClass) == "function" and type(env.C_ChatInfo.SendAddonMessage) == "function", "every call put back")
	T.clean(w)
end)
