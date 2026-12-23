-- Layout scenes for the flight map (2.7.0, UI.Rider.FlightMap). Installed by tests/layout/extra_screens.lua.
--   flightmap_page   the page: both continents counted, a driver at one flight master, the rest with nobody
--   flightmap_one    the page with one continent counted and no driver open
--   flightmap_row    the Ride page's driver list with the row under the drivers
--   flightmap_card   the card beside the flight map (once per account)
-- The flight paths and the drivers are shot stubs or the character's own saved table, put back at the next reset.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if not (W.UI and W.UI.FlightMap) then return added end
	local K = L.PhotoKit
	local function base(id)
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	end
	local saved -- { char, fly, explore, hints, coach }
	local stand
	local function restore(w)
		if not saved then return end
		saved.char.fly, w.db.explore, w.db.hints, w.db.coach = saved.fly, saved.explore, saved.hints, saved.coach
		saved = nil
		if w.UI.FlightMap then w.UI.FlightMap.HideCard() end
	end
	if not L.flightResetWrapped then
		L.flightResetWrapped = true
		local reset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if reset then pcall(reset, w, ...) end
			restore(w)
		end
	end
	local function counted(w, both)
		local char = w.Char()
		if not saved then saved = { char = char, fly = char.fly, explore = w.db.explore, hints = w.db.hints, coach = w.db.coach } end
		local side = w.Faction() == "A" and "A" or "H"
		local known = side == "H" and { [22] = true, [23] = true, [25] = true } or { [2] = true, [6] = true }
		char.fly = { side = side, known = known, seen = { [1] = 1, [0] = both and 1 or nil } }
		w.db.explore = { opened = true }
	end
	local function scene(id, baseId, title, prepare)
		local b = base(baseId)
		if not (b and type(b.run) == "function") then return end
		local e = {}
		for k, v in pairs(b) do e[k] = v end
		e.id, e.title = id, title
		-- (the page has no wide form: the tour notes it "doesn't unfold here")
		if id == "flightmap_page" or id == "flightmap_one" then e.unfold = nil end
		e.run = function(w, view)
			local r = b.run(w, view)
			if r ~= true then return r end
			return prepare(w)
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end
	local function page(both, drivers)
		return function(w)
			counted(w, both)
			if not drivers then
				local t = K and type(K.tour) == "function" and K.tour()
				if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
				t.shotStubs = t.shotStubs or {}
				for _, key in ipairs({ "OpenFor", "Sorted" }) do
					t.shotStubs[#t.shotStubs + 1] = { w.DriverList, key, w.DriverList[key] }
					K.stub(w.DriverList, key, function() return {} end)
				end
			end
			-- one spot in a zone with a flight path still lacked, so the "flight path and ..." line is in the picture
			local S, tour = w.Stow, K and type(K.tour) == "function" and K.tour()
			if type(S) == "table" and tour and type(K.stub) == "function" then
				tour.shotStubs = tour.shotStubs or {}
				tour.shotStubs[#tour.shotStubs + 1] = { S, "Spots", S.Spots }
				K.stub(S, "Spots", function(day, side)
					return { day = day, side = side, slots = { { id = "c1", creature = "s2", rarity = "common", place = "Feralas",
						kind = "zone", from = day * 86400, to = (day + 1) * 86400 } } }
				end)
			end
			w.UI.Show("flightmap")
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end
	end
	scene("flightmap_page", "home", "Flight map page: both continents counted", page(true, true))
	scene("flightmap_one", "home", "Flight map page: one continent counted, nobody driving", page(false, false))
	scene("flightmap_row", "home", "Rider home: the flight map row", function(w)
		counted(w, false)
		w.db.explore = { fresh = false } -- (still "New": the row stands above the list, in the picture)
		w.UI.state.homeList = true
		if w.UI.RefreshNow then w.UI.RefreshNow() else w.UI.Refresh(true) end
		return true
	end)
	scene("flightmap_card", "home", "The card beside the flight map", function(w)
		counted(w, false)
		w.db.coach, w.db.hints = true, nil
		w.db.tipsOn, w.db.birdTip, w.db.flightOffers = nil, nil, nil -- (the card is a tip: another scene's "Don't show again" is not this one's)
		w.UI.Toggle(false)
		if not stand then
			stand = w.UI.FlightMap.StandIn()
		end
		local ok = w.UI.FlightMap.TryCard(stand)
		if not ok then return "the card did not show" end
		return true
	end)
	return added
end

return X
