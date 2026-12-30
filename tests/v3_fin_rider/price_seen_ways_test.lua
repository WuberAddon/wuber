-- The cards and notes that open a driver's page say a fare, as a row of the driver list does: "Skip the bird" beside the flight map,
-- the note that a favourite drives, and a pin of the world map in Wuber's window. A fare that changed since is said
-- first, and no quick click on Request asks at it (UI.Rider.Cards, Acts.open). The map beside Ride home and Explore: price_seen_test.lua.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local KEY, OLD, HIGH = "mia runner", 5000, 99900
local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function rider()
	local w = T.newWorld()
	w:addBot("Mia Runner", { spot = "Tarren Mill", class = "WARLOCK" })
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	W.db.coach = true
	W.drivers[KEY] = { name = "Mia Runner", key = KEY, addr = "Mia Runner", dest = "Tarren Mill", price = OLD, state = "open", team = 3, service = "Mia's Rides",
		heard = r.env.GetTime() }
	local told, real = {}, W.UI.Toast
	W.UI.Toast = function(text, ...) told[#told + 1] = tostring(text) return real(text, ...) end
	return { w = w, r = r, W = W, UI = W.UI, told = told }
end

-- open(S) -> what a click takes; the click is the player's own
local WAYS = {
	["the Skip the bird card"] = function(S)
		S.W.FlightCost, S.W.FlightTime = function() return 2300, 1 end, function() return 540, "est" end
		S.w:openTaxiMap(S.r, NODES)
		S.w:advance(1.5)
		return S.W.Mod("UI.Bird").Card().book
	end,
	["the note about a favourite"] = function(S)
		S.w:advance(30)
		S.W.Fire("FAV_ONLINE", S.W.drivers[KEY], 1)
		S.w:advance(1.5)
		for _, fs in ipairs(S.r:findText("Ride", false, true)) do
			local b = fs:GetParent()
			if H.state[b].otype == "Button" and H.visible(b) then return b end
		end
	end,
	["a pin of the world map"] = function(S)
		local WM, UIParent = S.W.Mod("UI.Rider.WorldMap"), S.r.env.UIParent
		S.UI.Fold.IsUnfolded = function() return true end
		local holder = S.r.env.CreateFrame("Frame", nil, UIParent)
		holder:SetSize(360, 544)
		holder:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -60)
		WM.Build(holder)
		WM.Show("world", {})
		S.w:advance(1)
		for _, f in ipairs(S.r.widgets) do
			local it = H.state[f].otype == "Button" and f.wuberShown
			if type(it) == "table" and it.key == KEY and it.offer and it.offer.act == "driver" and H.visible(f) then return f end
		end
	end,
}
for name, way in pairs(WAYS) do
	for _, price in ipairs({ HIGH, OLD }) do
		test("v3 fare seen: " .. name .. (price == OLD and ": unchanged: no word of it" or ": dearer than it said: the page says so, and no quick press on Request asks"), function()
			local S = rider()
			local b = way(S) or error("control: there is something to click", 0)
			local row = S.W.drivers[KEY] or error("control: she still drives", 0)
			row.price = price
			for i = #S.told, 1, -1 do S.told[i] = nil end
			S.r:clickOn(b)
			S.w:advance(0.05)
			eq(S.UI.state.confirmKey, KEY, "her page opens")
			local said = table.concat(S.told, " / "):find("Their price has just changed.", 1, true) ~= nil
			eq(said, price == HIGH, "what the player is told: " .. table.concat(S.told, " / "))
			if price == HIGH then
				S.w:advance(0.35)
				local q = S.UI.SlotButtons().request
				if q then
					local at = H.rect(q)
					S.r:clickAt(at.l + at.w / 2, at.b + at.h / 2)
					S.w:advance(0.2)
				end
				ok(not S.W.ride, "nobody is asked at a fare that was not read")
			end
			T.clean(S.w)
		end)
	end
end
