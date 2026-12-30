-- Layout scene for the 2.5.2 rider wait line ("Keep driving with clickers offline": the driver holds the summon while
-- they log in a clicker, Drive.Kitchen's G phase w). Installed by tests/layout/extra_screens.lua (X.install calls this
-- file's install), so the scene works alone (--screen found_crew_wait) and inside a whole sweep; its words are then
-- drawn in the sweep (tests/locale/fit_coverage.txt).
--   found_crew_wait  the rider's ride screen in the driver's group, first in line, the summon held: under the title
--                    "<driver> needs a moment. Your summon starts when they're ready."
--   found_other_invite  (2.9.6) the ride accepted, somebody else's group invite open: the red card "Bob isn't your driver"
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
			local want = w.Lf("%s needs a moment. Your summon starts when they're ready.", "Mia")
			if not (sub and sub:IsShown()) then return "the ride screen shows no line under the title" end
			if (sub:GetText() or ""):gsub("%s", "") ~= want:gsub("%s", "") then return "the line under the title reads: " .. tostring(sub:GetText()) end
			return true
		end })
	added[#added + 1] = "found_crew_wait"

	-- (2.9.6) somebody else's group invite is open while the rider waits for the driver's: the warning card
	-- (W.InviteBox is a shot stub: the demo ride's box is Bob's)
	table.insert(L.PHOTO_SCREENS, at + 2, { id = "found_other_invite", side = "rider",
		title = "Driver found: somebody else's group invite is open, the driver's comes after it (2.9.6)",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local K, ride = L.PhotoKit, w.ride
			if type(ride) ~= "table" then return "no demo ride" end
			if not (K and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
			K.stub(w, "InviteBox", function() return "other", "Bob Friend" end)
			ride.state, ride.ritual, ride.otherInvite, ride.otherTold = "accepted", nil, "Bob Friend", "Bob Friend"
			ride.eta, ride.etaAt = 5, (type(GetTime) == "function" and GetTime() or 0) + 5
			w.Fire("RIDE")
			if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
			local s = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.found
			if type(s) == "table" and type(s.update) == "function" then s.update() end
			local al = type(s) == "table" and s.alert
			if not (al and al:IsShown()) then return "the ride screen shows no warning card" end
			local want = w.Lf("Answer the open group invite first. Then %s can invite you.", "Mia")
			if al.body:GetText() ~= want then return "the card reads: " .. tostring(al.body:GetText()) end
			return true
		end })
	added[#added + 1] = "found_other_invite"

	-- 2.6.3 03a: Place page (drivers at a usual fare, all of them dear) and multi-driver Finding screen
	local haveScene = {}
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do haveScene[s.id] = true end
	if haveScene.confirm_place and haveScene.confirm_place_one and haveScene.confirm_place_nobody and haveScene.finding_booking then
		return added
	end
	local savedBook
	local function restorePlaceBooking(w)
		if not savedBook then return end
		local s = savedBook
		savedBook = nil
		w.ride = s.ride
		w._tourBookState = nil
		if w.db and s.max ~= nil then w.db.bookMaxGold = s.max end
		if w.db and s.rm ~= nil then w.db.reduceMotion = s.rm end
		if w.db and s.adv ~= nil then w.db.advanced = s.adv end
		if w.Booking then
			w.Booking.Plan = s.plan
			w.Booking.State = s.state
			w.Booking.ON = s.on
		end
		if s.drivers then w.UI.Drivers = s.drivers end
		if s.openFor then w.DriverList.OpenFor = s.openFor end
		if w.UI and w.UI.state and (w.UI.state.screen == "confirm" or w.UI.state.screen == "finding") and type(w.UI.Show) == "function" then
			pcall(w.UI.Show, "home")
		end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		if w.Theme and w.Theme.Animate and type(w.Theme.Animate.StopPage) == "function" then pcall(w.Theme.Animate.StopPage) end
		if w.UI and w.UI.state and w.UI.state.screens then
			if w.UI.state.screens.finding and w.UI.state.screens.finding.frame then w.UI.state.screens.finding.frame:Hide() end
			if w.UI.state.screens.confirm and w.UI.state.screens.confirm.frame then w.UI.state.screens.confirm.frame:Hide() end
		end
	end
	do
		local prevReset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if prevReset then pcall(prevReset, w, ...) end
			restorePlaceBooking(w)
		end
	end
	local function startPlaceBooking(w, fn)
		restorePlaceBooking(w)
		savedBook = {
			on = w.Booking.ON,
			plan = w.Booking.Plan,
			state = w.Booking.State,
			ride = w.ride,
			max = w.db and w.db.bookMaxGold,
			rm = w.db and w.db.reduceMotion,
			adv = w.db and w.db.advanced,
		}
		w.ride = nil
		if w.UI and w.UI.state then w.UI.state.confirmKey = nil end
		local drivers = {
			{ key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 },
			{ key = "mia", name = "Mia", dest = "Orgrimmar", price = 20000, state = "open", team = 3 },
		}
		w.Booking.ON = true
		w.Booking.Plan = function(place, maxC)
			local picks, all = {}, {}
			for _, d in ipairs(drivers) do
				if d.dest == place and d.state == "open" and (not maxC or d.price <= maxC) then
					all[#all + 1] = d
					if #picks < 3 then picks[#picks + 1] = { key = d.key, name = d.name, price = d.price, driver = d } end
				end
			end
			return { place = place, maxCopper = maxC, drivers = picks, count = #all }
		end
		w.Booking.State = function() return w._tourBookState or { active = false } end
		local ok, err = pcall(fn, drivers)
		if not ok then
			restorePlaceBooking(w)
			return tostring(err)
		end
		if err ~= true then restorePlaceBooking(w) end
		return err
	end

	table.insert(L.PHOTO_SCREENS, { id = "confirm_place", side = "rider",
		title = "Place page with open drivers (2.6.3 03a)",
		run = function(w)
			return startPlaceBooking(w, function()
				w.db.bookMaxGold = 10
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.request and s.request:IsShown()) then return "place page request button not shown" end
				return true
			end)
		end,
		afterShot = restorePlaceBooking,
		hide = restorePlaceBooking })
	added[#added + 1] = "confirm_place"

	table.insert(L.PHOTO_SCREENS, { id = "confirm_place_one", side = "rider",
		title = "Place page with one open driver at a usual fare (2.6.3 03a)",
		run = function(w)
			return startPlaceBooking(w, function(drivers)
				w.db.bookMaxGold = 1
				drivers[2].price = 120000
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.request and s.request:IsShown()) then return "place page request button not shown" end
				return true
			end)
		end,
		afterShot = restorePlaceBooking,
		hide = restorePlaceBooking })
	added[#added + 1] = "confirm_place_one"

	table.insert(L.PHOTO_SCREENS, { id = "confirm_place_nobody", side = "rider",
		title = "Place page where every open driver asks more than 10g (2.6.3 03a)",
		run = function(w)
			return startPlaceBooking(w, function(drivers)
				w.db.bookMaxGold = 1
				drivers[1].price, drivers[2].price = 120000, 150000
				savedBook.drivers = w.UI.Drivers
				w.UI.Drivers = function() return drivers end
				savedBook.openFor = w.DriverList.OpenFor -- (the cheapest open fare there is the most the button may come to)
				w.DriverList.OpenFor = function(place) return place == "Orgrimmar" and drivers or {} end
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.request and s.request:IsShown()) then return "place page request button not shown" end
				if not s.request.label:GetText():find("12g", 1, true) then return "the button does not say the cheapest fare" end
				return true
			end)
		end,
		afterShot = restorePlaceBooking,
		hide = restorePlaceBooking })
	added[#added + 1] = "confirm_place_nobody"

	table.insert(L.PHOTO_SCREENS, { id = "finding_booking", side = "rider",
		title = "Finding screen during multi-driver booking with late invite note (2.6.3 03a)",
		run = function(w)
			return startPlaceBooking(w, function(drivers)
				local t = (w.GetTime and w.GetTime()) or (type(GetTime) == "function" and GetTime()) or 15
				local drivers3 = {
					drivers[1],
					{ key = "lux", name = "Lux", dest = "Ratchet", price = 15000, state = "open", team = 3 },
					drivers[2],
				}
				w._tourBookState = {
					active = true, place = "Ratchet", maxCopper = 100000,
					list = drivers3, asking = nil,
					declined = { { key = "lux", name = "Lux" } },
					accepted = drivers[2], lateInvite = true, status = "accepted",
				}
				w.ride = { id = "book-1", state = "requesting", dest = "Ratchet", driver = "Mia", short = "Mia", driverKey = "mia", at = t }
				if w.db then w.db.reduceMotion = true; w.db.advanced = false end
				w.Fire("RIDE")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
				if type(w.UI.UpdateStatusBar) == "function" then w.UI.UpdateStatusBar() end
				local ph = w.UI.state and w.UI.state.phone
				if ph and ph.island and ph.island.anim and type(ph.island.anim.Stop) == "function" then ph.island.anim:Stop() end
				if type(w.UI.UpdateStatusBar) == "function" then w.UI.UpdateStatusBar() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.finding
				if not (s and s.lateInvite and s.lateInvite:IsShown()) then return "late invite line not shown" end
				return true
			end)
		end,
		afterShot = restorePlaceBooking,
		hide = restorePlaceBooking })
	added[#added + 1] = "finding_booking"

	-- 2.6.3 03b: Simple Home "Where to?" tiles + Summon me
	local function whereScene(id, title, setup)
		table.insert(L.PHOTO_SCREENS, { id = id, side = "rider", unfold = false, title = title,
			run = function(w)
				if w._chipRestore then pcall(w._chipRestore) end -- (the Stowaways chip's stubs of the screen before)
				return startPlaceBooking(w, function()
					if w.db then w.db.advanced = false; w.db.coach = true end
					local Coach = w.Mod and w.Mod("UI.Coach")
					if type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
					local origDrivers = w.UI.Drivers
					local origUsual = w.Usual
					local origPlan = w.Booking and w.Booking.Plan
					w._whereRestore = function()
						if w.UI then w.UI.Drivers = origDrivers end
						w.Usual = origUsual
						if w.Booking then w.Booking.Plan = origPlan end
					end
					setup(w)
					if w.Booking then
						local listFn = w.UI.Drivers
						w.Booking.Plan = function(place, maxCopper)
							local cap = tonumber(maxCopper) or 100000
							local out = {}
							for _, d in ipairs(listFn and listFn() or {}) do
								if d.state == "open" and d.dest == place and (tonumber(d.price) or 0) <= cap then
									out[#out + 1] = { key = d.key, name = d.name, price = d.price, driver = d }
								end
							end
							return { place = place, maxCopper = cap, drivers = out, count = #out }
						end
					end
					if w.UI.state then w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil; w.UI.state.frontDoorTried = true end
					if type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
					if type(w.UI.EndCoach) == "function" and type(w.UI.state) == "table" and w.UI.state.coaching then pcall(w.UI.EndCoach) end
					if type(w.UI.SelectTab) == "function" and type(w.UI.state) == "table" and w.UI.state.tab ~= "Ride" then
						w.UI.SelectTab("Ride")
					end
					w.UI.Show("home")
					if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
					if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
					local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.home
					if not (s and s.where and s.where:IsVisible()) then return "Where to? view not visible" end
					return true
				end)
			end,
			afterShot = function(w)
				if w._whereRestore then pcall(w._whereRestore); w._whereRestore = nil end
				restorePlaceBooking(w)
			end,
			hide = function(w)
				if w._whereRestore then pcall(w._whereRestore); w._whereRestore = nil end
				restorePlaceBooking(w)
			end })
		added[#added + 1] = id
	end
	whereScene("where_to_empty", "Simple Home Where to? with nobody open (three grey capitals, 2.6.3 03b)", function(w)
		w.UI.Drivers = function() return {} end
		w.Usual = function() return nil end
	end)
	whereScene("where_to_one", "Simple Home Where to? with one served place and two grey capitals (2.6.3 03b)", function(w)
		w.UI.Drivers = function() return { { key = "vex", name = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3 } } end
		w.Usual = function() return nil end
	end)
	whereScene("where_to_three", "Simple Home Where to? with three served places, usual place, and up to button (2.6.3 03b)", function(w)
		w.UI.Drivers = function()
			return {
				{ key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 },
				{ key = "mia", name = "Mia", dest = "Orgrimmar", price = 30000, state = "open", team = 3 },
				{ key = "lux", name = "Lux", dest = "Booty Bay", price = 20000, state = "open", team = 3 },
				{ key = "cal", name = "Cal", dest = "Ratchet", price = 15000, state = "open", team = 3 },
			}
		end
		w.Usual = function() return { dest = "Orgrimmar", driverKey = "vex", count = 3 } end
	end)
	-- (2.7.0) the Stowaways on "Where to?" (3.0.0: at the bottom, no chip beside the name): the day's spots, what is picked up and where the rider stands are stubbed
	-- for the shot (the walk shows a screen without the tour's own stubs, so these are put back by the scene's own restore,
	-- and by the next Where to? screen when no restore ran): the three things the chip says besides one out
	local function chipScene(id, title, slots, here)
		whereScene(id, title, function(w)
			w.UI.Drivers = function() return { { key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 } } end
			w.Usual = function() return nil end
			local S = w.Stow
			if type(S) ~= "table" or type(S.Spots) ~= "function" then return end
			local orig = { IsOn = S.IsOn, Spots = S.Spots, Got = S.Got, Here = S.Here }
			local back = w._whereRestore
			local function restore()
				for k, v in pairs(orig) do S[k] = v end
				w._chipRestore = nil
			end
			w._chipRestore = restore
			w._whereRestore = function() restore() if back then back() end end
			S.IsOn = function() return true end
			S.Spots = function(day, side)
				local out = {}
				for i, s in ipairs(slots) do
					out[i] = { id = "c" .. i, creature = "s2", rarity = "common", place = s.place, kind = s.kind or "zone",
						from = day * 86400, to = (day + 1) * 86400 }
				end
				return { day = day, side = side, slots = out }
			end
			S.Got = function(_, sid) for i, s in ipairs(slots) do if sid == "c" .. i then return s.got == true end end return false end
			S.Here = function(spot) return { here = here and spot.id == "c1", bars = 5 } end
		end)
	end
	chipScene("where_chip_count", "Simple Home Where to? with the Stowaways chip: three out today", { { place = "Feralas" }, { place = "Durotar" }, { place = "Orgrimmar", kind = "city" } })
	chipScene("where_chip_here", "Simple Home Where to? with the Stowaways chip: one is here", { { place = "Orgrimmar", kind = "city" }, { place = "Feralas" } }, true)
	chipScene("where_chip_done", "Simple Home Where to? with the Stowaways chip: all picked up", { { place = "Feralas", got = true }, { place = "Durotar", got = true } })
	whereScene("where_to_long", "Simple Home Where to? with long place name and up to button (2.6.3 03b)", function(w)
		w.UI.Drivers = function()
			return {
				{ key = "vex", name = "Vex", dest = "Feathermoon Stronghold", price = 10000, state = "open", team = 3 },
				{ key = "mia", name = "Mia", dest = "Feathermoon Stronghold", price = 40000, state = "open", team = 3 },
				{ key = "lux", name = "Lux", dest = "Booty Bay", price = 20000, state = "open", team = 3 },
			}
		end
		w.Usual = function() return { dest = "Feathermoon Stronghold", driverKey = "vex", count = 3 } end
	end)

	return added
end

return X
