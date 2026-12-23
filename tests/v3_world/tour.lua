-- The extra shots of the part "world" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 20, install = function(L, W, X, added)
	local mod, homeWith, shotStub = X.mod, X.homeWith, X.shotStub(L)
	-- the World view with both continents and a sea route
	local Sea, WM = mod(W, "UI.Rider.SeaRoute"), mod(W, "UI.Rider.WorldMap")
	if WM and type(WM.Show) == "function" and Sea then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "worldmap_sea", side = "rider", only = "unfolded",
			title = "World view: both continents, price-tag pins, a sea route with the zeppelin arrow",
			run = function(w)
				-- (the big button and the small console of the driver shots before it step aside: they are no part of this one)
				local Cast, DR, D = mod(w, "Drive.Cast"), w.Drive, w.Driver
				local kept = Cast and type(Cast.btnDB) == "function" and Cast.btnDB()
				if type(kept) == "table" then shotStub(kept, "shown", false) end
				local ok = homeWith(w) -- (first: in the Drive tab's own place the button always shows)
				if type(DR) == "table" and type(DR.Button) == "table" then DR.Button.Refresh() end
				if type(D) == "table" and type(D.SyncMini) == "function" then D.SyncMini() end
				return ok
			end,
			post = function(w)
				-- a Horde crossing (Orgrimmar to Undercity: flight, then the zeppelin) so the cut-edge arrow is drawn
				if not WM.Show("world", { route = { from = "Orgrimmar", to = "Undercity" } }) then return "the World view isn't built" end
				-- the shot must really show the arrow, or the sweep says so (a silent miss would cover nothing)
				local last = WM.cache and WM.cache.last
				if not (last and last.seaArrow) then return "the sea route drew no zeppelin arrow" end
				return true
			end }
		added[#added + 1] = "worldmap_sea"
	end
end }

return TOUR
