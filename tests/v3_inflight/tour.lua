-- The extra shots of the part "inflight" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 180, install = function(L, W, X, added)
	local mod, homeWith, shotStub = X.mod, X.homeWith, X.shotStub(L)
	-- (the lead, 2.4) a scene "flightpins" (five price tags on the flight map) worked alone but not inside a whole sweep and was
	-- taken out; the flight map's tag is in the sweep's own bird shot. Its text is kept in the review folder for a later try.
	-- Wuber 2.4, part 6: mid-flight offer card with 6 min left to the longest flight point and 123g 45s 67c
	local IF = mod(W, "UI.InFlight")
	if IF and type(IF.Check) == "function" and type(IF.Hide) == "function" then
		local saved = {}
		local function stub(tbl, key, val)
			if saved[tbl] == nil then saved[tbl] = {} end
			if saved[tbl][key] == nil then saved[tbl][key] = { had = tbl[key] ~= nil, val = tbl[key] } end
			return shotStub(tbl, key, val)
		end
		local function restoreAll()
			for tbl, keys in pairs(saved) do
				for key, rec in pairs(keys) do
					tbl[key] = rec.had and rec.val or nil
				end
			end
			saved = {}
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "inflight", side = "rider", unfold = true,
			title = "Mid-flight offer: card with longest place name and longest price text",
			run = function(w)
				saved = {}
				homeWith(w)
				local env = (type(getfenv) == "function" and getfenv(IF.Check)) or _G
				local numNodes = env and type(env.NumTaxiNodes) == "function" and env.NumTaxiNodes() or 0
				if numNodes <= 0 then return "no flight points on the map" end
				local bestPlace
				for i = 1, numNodes do
					local raw = type(env.TaxiNodeName) == "function" and env.TaxiNodeName(i) or nil
					if type(raw) == "string" and raw ~= "" then
						local place = (type(w.FLY) == "table" and type(w.FLY.NodePlace) == "function" and w.FLY.NodePlace(raw))
							or raw:match("^([^,]+)") or raw
						place = place:match("^%s*(.-)%s*$")
						-- (2.7.0, the one side rule) a place of this rider's own side or a neutral one: the harness rider is Horde, and a
						-- Horde rider is never flown to an Alliance town (Feathermoon Stronghold, the longest name on the map)
						local mine = type(w.PlaceUsable) ~= "function" or w.PlaceUsable(place) ~= false
						if mine and place ~= "" and (not bestPlace or #place > #bestPlace) then
							bestPlace = place
						end
					end
				end
				if not bestPlace then return "no flight point names on the map" end
				-- (2.7.0) the "home_search_long" shot before this one leaves its search for Feathermoon Stronghold on Home, a search a
				-- Horde rider can no longer make: start from a Home with no search, as the other shots that follow it do
				if w.UI.state then w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil end
				local origOnTaxi = w.OnTaxi
				w.OnTaxi = function() return false end
				IF.Hide()
				IF.Check()
				w.OnTaxi = origOnTaxi
				if stub(w, "OnTaxi", function() return true end) == false then
					restoreAll()
					return "no shot stub (L.PhotoKit)"
				end
				stub(w, "FlightLeft", function() return 372, bestPlace end)
				local now = (env and type(env.GetTime) == "function" and env.GetTime()) or 0
				stub(w.UI, "Drivers", function()
					return {
						{
							name = "Wolfgangbert",
							short = "Wolfgangbert",
							key = "inflight demo",
							dest = bestPlace,
							price = 1234567,
							state = "open",
							queue = 0,
							team = 3,
							service = "Wolfgangbert's Rides",
							heard = now,
						},
					}
				end)
				if w.ride ~= nil then stub(w, "ride", nil) end
				if type(w.db) == "table" then
					if w.db.flightOffers == false then stub(w.db, "flightOffers", true) end
					if w.db.midFlight == false then stub(w.db, "midFlight", true) end
				end
				local shown = IF.Check()
				if not shown then
					local why = type(IF.Why) == "function" and IF.Why() or "unknown"
					restoreAll()
					local curOnTaxi = w.OnTaxi
					w.OnTaxi = function() return false end
					IF.Hide()
					IF.Check()
					w.OnTaxi = curOnTaxi
					-- (lead) with no room beside Wuber's window the card rightly waits: the shot is the phone alone
					if tostring(why):find("no room beside", 1, true) or why == w.L["Mid-flight offer: no room beside Wuber's window."] then return true end
					return "the mid-flight offer card did not show: " .. tostring(why)
				end
				return true
			end,
			hide = function()
				restoreAll()
				local curOnTaxi = W.OnTaxi
				W.OnTaxi = function() return false end
				IF.Hide()
				IF.Check()
				W.OnTaxi = curOnTaxi
			end }
		added[#added + 1] = "inflight"
	end
end }

-- Get Wuber Helper card
TOUR[#TOUR + 1] = { at = 980, file = "get_helper_card_screens.lua" }

return TOUR
