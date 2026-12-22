-- The extra shots of the part "driveparts" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 140, install = function(L, W, X, added)
	-- the Ready card with one and with two clickers to go
	local wizBase = X.shot(L, "wizard_summoner")
	if wizBase and type(wizBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "console_crew_short", side = "driver", video = true,
			title = "Ready card: 1 clicker to go",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				if w.Drive and w.Drive.Readiness then
					local orig = w.Drive.CrewHere
					w.Drive.CrewHere = function() return 2 end
					w.UI.ShowDrive("console")
					if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
					w.Drive.CrewHere = orig
				end
				return true
			end }
		added[#added + 1] = "console_crew_short"
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "console_crew_empty", side = "driver", video = true,
			title = "Ready card: 2 clickers to go",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				if w.Drive and w.Drive.Readiness then
					local orig = w.Drive.CrewHere
					w.Drive.CrewHere = function() return 1 end
					w.UI.ShowDrive("console")
					if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
					w.Drive.CrewHere = orig
				end
				return true
			end }
		added[#added + 1] = "console_crew_empty"
	end
end }

-- (2.6.4 step 02a) Your first shift (five ticks on Ready card and console)
TOUR[#TOUR + 1] = { at = 660, file = "first_shift_screens.lua" }

-- (2.6.4 step 05e) 25-click Warlock nudge on Drive welcome card
TOUR[#TOUR + 1] = { at = 740, file = "own_service_nudge_screens.lua" }

-- (2.8.2) Drive welcome for a character who is not a Warlock
TOUR[#TOUR + 1] = { at = 750, file = "welcome_notlock_screens.lua" }

return TOUR
