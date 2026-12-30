-- The extra shots of the part "messages" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 80, install = function(L, W, X, added)
	local mod = X.mod
	-- (round 46, HUNT-76) the empty Blocked screen with "Block riders who leave without paying" off: its longest note
	if mod(W, "UI.Driver.Messages") then
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "blocked_off", side = "driver", unfold = true,
		title = "Blocked, nobody blocked, the self-block switch off: the longer empty note",
		run = function(w)
			local base -- the Messages scene sets the console up (driver, closed); then this screen goes over it
			for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "messages" then base = s end end
			if not base then return "no Messages scene to start from" end
			local r = base.run(w)
			if r ~= true then return r end
			if w.Drive and w.Drive.SetOpt then w.Drive.SetOpt("autoBlock", false) end
			w.Driver.ShowScreen("blocked")
			if w.Driver.RefreshNow then w.Driver.RefreshNow() end
			return true
		end }
	added[#added + 1] = "blocked_off"
	-- (r50 M, AU24-34) a filled Blocked list: a rider the addon blocked for leaving owing, whose reason wraps to a second line
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "blocked_full", side = "driver", unfold = true,
		title = "Blocked, one rider auto-blocked for not paying: the long reason wraps, the row grows",
		run = function(w)
			local base
			for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "messages" then base = s end end
			if not base then return "no Messages scene to start from" end
			local r = base.run(w)
			if r ~= true then return r end
			w.Drive.SetOpt("autoBlock", true)
			-- (2.9.6) the addon blocks by itself only a driver with nobody about who just clicks the portal; with the demo crew's
			-- clickers it asks the driver instead (the "Left after the summon" row, which waits for an answer and would stay on
			-- every Drive page after this one). So the driver is alone while the rider leaves.
			local keep = w.Drive.Crew
			w.Drive.Crew = function() return {} end
			local okN, why = pcall(w.Drive.NonPayer, { name = "Dan Rider", key = "dan rider", state = "arrived", price = 5000, paid = 0, at = 0, tries = 1, caster = w.myKey })
			w.Drive.Crew = keep
			if not okN then return "the rider who left owing: " .. tostring(why) end
			if not w.Drive.BlockEntry("dan rider") then return "the rider who left owing is not blocked" end
			w.Driver.ShowScreen("blocked")
			if w.Driver.RefreshNow then w.Driver.RefreshNow() end
			return true
		end }
	added[#added + 1] = "blocked_full"
	end
end }

return TOUR
