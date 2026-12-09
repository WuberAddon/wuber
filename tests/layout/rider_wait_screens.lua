-- Layout scene for the 2.5.2 rider wait line ("Keep driving with clickers offline": the driver holds the summon while
-- they log in a clicker, Drive.Kitchen's G phase w). Installed by tests/layout/extra_screens.lua (X.install calls this
-- file's install), so the scene works alone (--screen found_crew_wait) and inside a whole sweep; its words are then
-- drawn in the sweep (tests/locale/fit_coverage.txt).
--   found_crew_wait  the rider's ride screen in the driver's group, first in line, the summon held: under the title
--                    "<driver> is relogging a clicker, so there is a short wait. Your summon starts when they're ready."
-- It builds on the lab's tracker screen (a demo ride from Mia); the ride is the tour's own stub (W.ride), which the tour
-- puts back before the next screen.
-- Returns install(L, W): adds the screen, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do if s.id == "tracker" then base = s end end
	if not (base and type(base.run) == "function") then return added end
	local at = #L.PHOTO_SCREENS
	for i, s in ipairs(L.PHOTO_SCREENS) do if s == base then at = i end end
	table.insert(L.PHOTO_SCREENS, at + 1, { id = "found_crew_wait", side = "rider",
		title = "Driver found, in the group: the summon waits while the driver relogs a clicker (2.5.2)",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local ride = w.ride
			if type(ride) ~= "table" then return "no demo ride" end
			local t = type(GetTime) == "function" and GetTime() or 0
			ride.state, ride.position, ride.eta, ride.etaAt = "ingroup", 1, 0, t
			ride.ritual = { phase = "w", tapped = 0, need = 2, at = t }
			w.Fire("RIDE")
			if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
			local s = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.found
			-- (the screen redraws on the next frame: drawn now, as the shot sees it)
			if type(s) == "table" and type(s.update) == "function" then s.update() end
			if type(s) == "table" and type(s.queueTick) == "function" then s.queueTick() end
			-- the scene checks itself: the line is up with the right words (a shot without it would prove nothing)
			local sub = type(s) == "table" and s.sub
			local want = w.Lf("%s is relogging a clicker, so there is a short wait. Your summon starts when they're ready.", "Mia")
			if not (sub and sub:IsShown()) then return "the ride screen shows no line under the title" end
			if sub:GetText() ~= want then return "the line under the title reads: " .. tostring(sub:GetText()) end
			return true
		end })
	added[#added + 1] = "found_crew_wait"

	-- 2.6.3 03a: Place page (under limit, nobody under limit) and multi-driver Finding screen
	local function withPlaceBooking(w, fn)
		local prevBook = w.Booking
		local prevON = prevBook and prevBook.ON
		local prevRide = w.ride
		local prevMax = w.db and w.db.bookMaxGold
		local drivers = {
			{ key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 },
			{ key = "mia", name = "Mia", dest = "Orgrimmar", price = 20000, state = "open", team = 3 },
		}
		if not w.Booking then
			w.NETK = w.NETK or {}
			w.NETK.BOOK_STEP = w.NETK.BOOK_STEP or 20
			w.Booking = {
				ON = true,
				Plan = function(place, maxC)
					local picks, all = {}, {}
					for _, d in ipairs(drivers) do
						if d.dest == place and d.state == "open" and (not maxC or d.price <= maxC) then
							all[#all + 1] = d
							if #picks < 3 then picks[#picks + 1] = { key = d.key, name = d.name, price = d.price, driver = d } end
						end
					end
					return { place = place, maxCopper = maxC, drivers = picks, count = #all }
				end,
				State = function() return w._tourBookState or { active = false } end,
				Start = function() return nil end,
				Cancel = function() return false end,
			}
		else
			w.Booking.ON = true
		end
		local ok, err = pcall(fn, drivers)
		w.ride = prevRide
		w._tourBookState = nil
		if w.db and prevMax ~= nil then w.db.bookMaxGold = prevMax end
		if prevBook then
			w.Booking = prevBook
			w.Booking.ON = prevON
		else
			w.Booking = nil
		end
		if not ok then return tostring(err) end
		return err
	end

	table.insert(L.PHOTO_SCREENS, at + 2, { id = "confirm_place", side = "rider",
		title = "Place page with open drivers under the price limit (2.6.3 03a)",
		run = function(w)
			return withPlaceBooking(w, function()
				w.db.bookMaxGold = 10
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.request and s.request:IsShown()) then return "place page request button not shown" end
				return true
			end)
		end })
	added[#added + 1] = "confirm_place"

	table.insert(L.PHOTO_SCREENS, at + 3, { id = "confirm_place_nobody", side = "rider",
		title = "Place page when no open driver is under the price limit (2.6.3 03a)",
		run = function(w)
			return withPlaceBooking(w, function(drivers)
				w.db.bookMaxGold = 1
				drivers[1].price, drivers[2].price = 120000, 150000
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.limitLink and s.limitLink:IsShown()) then return "limit link not shown" end
				return true
			end)
		end })
	added[#added + 1] = "confirm_place_nobody"

	table.insert(L.PHOTO_SCREENS, at + 4, { id = "finding_booking", side = "rider",
		title = "Finding screen during multi-driver booking with late invite note (2.6.3 03a)",
		run = function(w)
			return withPlaceBooking(w, function(drivers)
				local t = type(GetTime) == "function" and GetTime() or 15
				w._tourBookState = {
					active = true, place = "Orgrimmar", maxCopper = 100000,
					list = drivers, asking = drivers[2],
					declined = { { key = "vex", name = "Vex", reason = "timeout" } },
					accepted = nil, lateInvite = true, status = "asking",
				}
				w.ride = { id = "book-1", state = "requesting", dest = "Orgrimmar", driver = "Mia", short = "Mia", driverKey = "mia", at = t }
				w.Fire("RIDE")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.finding
				if not (s and s.lateInvite and s.lateInvite:IsShown()) then return "late invite line not shown" end
				return true
			end)
		end })
	added[#added + 1] = "finding_booking"

	return added
end

return X
