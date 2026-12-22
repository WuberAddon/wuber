-- The extra shots of the part "consolebody" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 40, install = function(L, W, X, added)
	-- (round 46, FEAT-01 a) the Drive console's "Today's takings" card with its "Your summons: about N" line: the tour's
	-- console_open shot with three counted summons seeded (W.db.drive.summons); 900 s is the longest text, "about 15 min"
	local consoleBase = X.shot(L, "console_open")
	if consoleBase and type(consoleBase.run) == "function" then
		for _, secs in ipairs({ 45, 900 }) do
			local id = "console_summons" .. secs
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "driver", unfold = true,
				title = "Driver console: the takings card with the average summon line (" .. secs .. " s)",
				run = function(w)
					w.db.drive = w.db.drive or {}
					local keep = w.db.drive.summons
					w.db.drive.summons = { { total = secs, cast = 20 }, { total = secs, cast = 20 }, { total = secs, cast = 20 } }
					local r = consoleBase.run(w)
					if r ~= true then w.db.drive.summons = keep return r end
					if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
					return true
				end }
			added[#added + 1] = id
		end
	end
end }

TOUR[#TOUR + 1] = { at = 110, install = function(L, W, X, added)
	local shotStub = X.shotStub(L)
	-- (round 47 M, AUD-163) the Drive console with the "Join the Wuber community" card showing: a driver who holds a
	-- founder invitation (the community calls are stubbed for this shot only)
	local openBase = X.shot(L, "console_open")
	if openBase and type(openBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "console_join", side = "driver", unfold = true,
			title = "Driver console: the Join the Wuber community card (a club invitation held)",
			run = function(w)
				local r = openBase.run(w)
				if r ~= true then return r end
				if shotStub(w, "CommunityAvailable", function() return true end) == false then return "no shot stub" end
				shotStub(w, "CommunityMember", function() return false end)
				shotStub(w, "CommunityInvite", function() return 12345 end)
				if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
				-- the card is the foot of the scroll: show the bottom, or the sweep would not see it
				local ui = w.Driver and w.Driver.ui
				local sc = ui and ui.console and ui.console.scroll
				if not (sc and sc.ScrollTo) then return "no console scroll" end
				sc:ScrollTo(sc.max or 9999, true)
				return true
			end }
		added[#added + 1] = "console_join"
	end
end }

TOUR[#TOUR + 1] = { at = 240, install = function(L, W, X, added)
	local shotStub = X.shotStub(L)
	-- "Last ride": how many are still to go
	local base = X.shot(L, "console_open")
	if base and type(base.run) == "function" then
		for _, count in ipairs({ 1, 2 }) do
			local id = count == 1 and "console_last_ride_one" or "console_last_ride"
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "driver", unfold = true,
				title = "Driver console: Last ride status strip (" .. count .. " to go)",
				run = function(w)
					local dr = w.Drive
					if type(dr) ~= "table" then return "no W.Drive" end
					shotStub(dr, "LastRide", function() return true end)
					shotStub(dr, "UnfinishedCount", function() return count end)
					local r = base.run(w)
					if r ~= true then return r end
					if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
					return true
				end }
			added[#added + 1] = id
		end
	end
end }

-- (2.5.1) the Drive console's close-window line, the parked and the relog wait lines: scenes in their own file
TOUR[#TOUR + 1] = { at = 320, file = "clickers_offline_screens.lua" }

TOUR[#TOUR + 1] = { at = 370, file = "left_early_screens.lua" }

-- (2.6.0 look) "Taking turns" on the console's Crew names line, on the lab's "console_closed" shot
TOUR[#TOUR + 1] = { at = 490, file = "crew_turns_screens.lua" }

-- (2.6.3 step 08a) quiet stay card, Close busy-hour line, and [Just 10 more minutes]
TOUR[#TOUR + 1] = { at = 560, file = "stay_card_screens.lua" }

-- (2.6.3 step 08b) day streak, keep-streak nudge, 10th rider praise, and shift best night
TOUR[#TOUR + 1] = { at = 570, file = "streak_records_screens.lua" }

-- (2.9.0) GLOW UP: the rider's screens (part C, tests/layout/glow_up_rider_screens.lua) and the driver's own screens and the
-- settings (; its console_glow comes last in that file). A file not there yet adds nothing.
TOUR[#TOUR + 1] = { at = 630, file = "glow_up_screens.lua" }

-- (2.6.4 step 04a) Pioneer Driver race line on the Drive tab
TOUR[#TOUR + 1] = { at = 730, file = "pioneer_race_screens.lua" }

-- (2.9.2 A1) Choose set to a place the driver does not stand in
TOUR[#TOUR + 1] = { at = 970, file = "one_place_a1_screens.lua" }

return TOUR
