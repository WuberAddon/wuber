-- The extra shots of the part "slots" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 30, install = function(L, W, X, added)
	local mod, shotStub = X.mod, X.shotStub(L)
	-- (round 37, FEAT-01) the Confirm screen's dial with a driver's own average as the wait: the tour's confirm
	-- shot, then Bob's beacon (to Ratchet) carries 900 s (and 59 s) and he is ready (queue 0), so the dial shows it
	local base = X.shot(L, "confirm")
	local Booking = mod(W, "UI.Rider.Booking")
	if base and type(base.run) == "function" and Booking then
		for _, secs in ipairs({ 900, 59 }) do
			local id = "confirm_avg" .. secs
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "rider", unfold = true,
				title = "Confirm: the Fly or summon dial with the driver's average summon of " .. secs .. " s",
				run = function(w)
					local r = base.run(w)
					if r ~= true then return r end
					local d = type(w.drivers) == "table" and w.drivers["bob stone"]
					if not d then return "the tour has no Bob Stone" end
					shotStub(d, "avgSummon", secs) -- this shot only: Bob is as before for the screens after it
					shotStub(d, "queue", 0)
					shotStub(d, "state", "open")
					-- the tour's spot has no flight time there (the dial stays hidden): 25 min, as a long flight
					if shotStub(w, "TravelSaved", function() return 1500, "same continent", true end) == false then
						return "no shot stub (L.PhotoKit)"
					end
					w.UI.Show("confirm", "bob stone")
					if w.UI.RefreshNow then w.UI.RefreshNow() end
					local info = Booking.DialInfo(w.UI.Driver("bob stone"), d.price)
					if not (info and info.wait == secs) then return "the dial's wait is " .. tostring(info and info.wait) .. ", not " .. secs .. "" end
					return true
				end }
			added[#added + 1] = id
		end
	end
end }

TOUR[#TOUR + 1] = { at = 60, install = function(L, W, X, added)
	local mod, shotStub = X.mod, X.shotStub(L)
	local base = X.shot(L, "confirm")
	-- the longest place (Feathermoon Stronghold), with two friends to bring, or with a 12-letter Warlock who summons
	if base and type(base.run) == "function" and mod(W, "UI.Rider.Confirm") then
		for _, v in ipairs({ { "confirm_usual_long", 1, nil }, { "confirm_usual_summoner", 2, "Bartholomewx" } }) do
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = v[1], side = "rider", unfold = true,
				title = "Confirm: the longest place and usually about 59 sec at the end of the grey line" .. (v[3] and ", a Warlock who summons" or ""),
				run = function(w)
					local r = base.run(w)
					if r ~= true then return r end
					local d = type(w.drivers) == "table" and w.drivers["bob stone"]
					if not d then return "the tour has no Bob Stone" end
					shotStub(d, "avgSummon", 59)
					shotStub(d, "queue", 0)
					shotStub(d, "state", "open")
					shotStub(d, "team", v[2])
					shotStub(d, "summoner", v[3])
					shotStub(d, "dest", "Feathermoon Stronghold")
					w.UI.Show("confirm", "bob stone")
					if w.UI.RefreshNow then w.UI.RefreshNow() end
					return true
				end }
			added[#added + 1] = v[1]
		end
	end
	-- (round 37, REV-r37-1) the tour's own Confirm shot (Mia Runner, to Undercity) with a flight time there known, the
	-- usual case in the game: the dial shows, the sheet moves up and the route header sits on the map strip by the pin
	local ConfirmMod = mod(W, "UI.Rider.Confirm")
	if base and type(base.run) == "function" and ConfirmMod then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "confirm_dial", side = "rider", unfold = true,
			title = "Confirm: the booking card with the Fly or summon dial showing",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				if shotStub(w, "TravelSaved", function() return 1500, "same continent", true end) == false then
					return "no shot stub (L.PhotoKit)"
				end
				w.UI.Show("confirm", "mia runner")
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				local s = type(ConfirmMod.side) == "table" and ConfirmMod.side.conf
				if not (s and s.dial and s.dial:IsShown()) then return "the Fly or summon dial is not showing" end
				return true
			end,
			-- (REV-r37-2) once the page has settled, folded: the strip's route above the sheet and out of the header
			post = function(w) return X.stripCheck(w, ConfirmMod.side.conf, "confirm_dial") end }
		added[#added + 1] = "confirm_dial"
		-- (round 37, REV-r37-2) the same with the destination low on the strip (x 0.5, y 0.99 of the rider's map): the
		-- sheet is lifted for the dial, and the pin, the route and the you dot keep above it and out of the route header
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "confirm_dial_low", side = "rider", unfold = true,
			title = "Confirm: the dial showing and the destination low on the map strip",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				if shotStub(w, "TravelSaved", function() return 1500, "same continent", true end) == false then
					return "no shot stub (L.PhotoKit)"
				end
				w.UI.Show("confirm", "mia runner")
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				local s = type(ConfirmMod.side) == "table" and ConfirmMod.side.conf
				local mapID = s and s.map and s.map.artFor
				if not mapID then return "the map strip has no map" end
				shotStub(w, "ExactPlace", function(name)
					if name == "Undercity" then return { name = "Undercity", mapID = mapID, x = 0.5, y = 0.99 } end
				end)
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				if not (s.dial and s.dial:IsShown()) then return "the Fly or summon dial is not showing" end
				return true
			end,
			post = function(w) return X.stripCheck(w, ConfirmMod.side.conf, "confirm_dial_low") end }
		added[#added + 1] = "confirm_dial_low"
	end
end }

TOUR[#TOUR + 1] = { at = 70, install = function(L, W, X, added)
	local mod, homeWith = X.mod, X.homeWith
	-- (round 32, k4) the Waiting-for-the-driver screen with a rider in another group: the "You're in a group. Leave it
	-- so <driver> can invite you." line and its Leave button, which showed for nobody before. Added last: it
	-- stubs W.InGroup and W.ride for the rest of the tour.
	if mod(W, "UI.Rider.Confirm") then
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "finding_grouped", side = "rider", unfold = true,
		title = "Waiting for the driver, the rider in another group: the Leave your group line and button",
		run = function(w)
			homeWith(w)
			w.ride = { id = "k4finding", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000,
				state = "requesting", at = (type(GetTime) == "function" and GetTime() or 0), service = "Mia's Rides" }
			w.InGroup = function() return true end
			w.InGroupWith = function() return false end
			w.UI.Show("finding")
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end }
	added[#added + 1] = "finding_grouped"
	end
end }

TOUR[#TOUR + 1] = { at = 100, install = function(L, W, X, added)
	local mod, shotStub = X.mod, X.shotStub(L)
	local base = X.shot(L, "confirm")
	local ConfirmMod = mod(W, "UI.Rider.Confirm")
	-- (round 47 H, AUD-155) the Confirm screen's dial for a free zeppelin trip: "The zeppelin is free, about 25 min
	-- slower" takes two lines at the unfolded verdict's 15 px, and the dial makes room for the second
	if base and type(base.run) == "function" and ConfirmMod then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "confirm_dial_zeppelin", side = "rider", unfold = true,
			title = "Confirm: the Fly or summon dial, a free zeppelin trip with a two-line verdict",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				-- worked out from the flight paths (about), free, and time worth little: the zeppelin wins
				if shotStub(w, "TravelSaved", function() return 1500, "by zeppelin", false end) == false then
					return "no shot stub (L.PhotoKit)"
				end
				shotStub(w.UI, "FlightCostTo", function() return 0 end)
				shotStub(w.db, "timeValue", 1)
				w.UI.Show("confirm", "mia runner")
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				local s = type(ConfirmMod.side) == "table" and ConfirmMod.side.conf
				local dial = s and s.dial
				if not (dial and dial:IsShown()) then return "the Fly or summon dial is not showing" end
				return true
			end,
			-- once the page has settled (unfolded: the dial 96 high, the verdict at 15 px, two lines where the card is
			-- narrow enough): the room under the verdict is the lines it is drawn on
			post = function()
				local s = type(ConfirmMod.side) == "table" and ConfirmMod.side.conf
				local dial = s and s.dial
				if not (dial and dial:IsShown()) then return "the Fly or summon dial is not showing" end
				local fs = dial.verdict
				local said = fs.wuberText or ""
				-- (the client's own words: the zeppelin verdict with any time in it)
				local want = W.Lf("The zeppelin costs nothing, about %s slower", "\1")
				local pre, post = want:match("^(.-)\1(.*)$")
				if not (pre and said:sub(1, #pre) == pre and (post == "" or said:sub(-#post) == post)) then return "the verdict is: " .. said end
				-- (text fit) dial.drop: the verdict moved under the side lines, room that is not a verdict line
				if ((dial.extra or 0) - (dial.drop or 0) > 0) ~= (fs.wuberWrapped == true) then
					return "the verdict at " .. tostring(fs.wuberPx) .. " px has room for the wrong number of lines (extra "
						.. tostring(dial.extra) .. "): " .. said
				end
				return true
			end }
		added[#added + 1] = "confirm_dial_zeppelin"
	end
end }

-- (design 4, C) the tab bar that hides during a ride, and Home during a ride: scenes in their own file
TOUR[#TOUR + 1] = { at = 230, file = "d4_c_screens.lua" }

TOUR[#TOUR + 1] = { at = 260, install = function(L, W, X, added)
	-- (its place matters: this shot leaves a ride under way, and a shot after it that needs none would be skipped)
	-- (round 46, REV-r30-1) the pay card after a part payment, the longest realistic small line: 12g 34s 56c fare,
	-- 6g 17s 28c paid, a tip, a 12-letter payee ("12g 34s 56c" = 123456 copper)
	local payBase = X.shot(L, "pay")
	if payBase and type(payBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "pay_part", side = "rider", unfold = true,
			title = "Pay card after a part payment: fare in g/s/c, part paid, a tip, a long payee",
			run = function(w)
				local r = payBase.run(w)
				if r ~= true then return r end
				local ride = w.ride
				if type(ride) ~= "table" then return "the pay shot has no ride" end
				ride.price, ride.payto, ride.paidSoFar = 123456, "Wolfgangbert", 61728
				w.db.tipPct = 20
				w.UI.Show("found")
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end }
		added[#added + 1] = "pay_part"
	end
end }

-- (2.5.2) the rider's wait line while the driver relogs a clicker: a scene in its own file
TOUR[#TOUR + 1] = { at = 330, file = "rider_wait_screens.lua" }

TOUR[#TOUR + 1] = { at = 380, file = "raid_card_screens.lua" }

-- (Heard in chat) the block under the drivers and above the empty state: the scenes' own file
TOUR[#TOUR + 1] = { at = 500, file = "heard_screens.lua" }

-- (2.6.2 step 07) automatic-pause title at heading size
TOUR[#TOUR + 1] = { at = 510, file = "pause_title_screens.lua" }

-- (2.9.0) GLOW UP: the rider's screens (part C, ) and the driver's own screens and the
-- settings (tests/layout/glow_up_screens.lua; its console_glow comes last in that file). A file not there yet adds nothing.
TOUR[#TOUR + 1] = { at = 620, file = "glow_up_rider_screens.lua" }

TOUR[#TOUR + 1] = { at = 830, file = "timegold_screens.lua" }

TOUR[#TOUR + 1] = { at = 850, file = "guild_house_screens.lua" }

return TOUR
