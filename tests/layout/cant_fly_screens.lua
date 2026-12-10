-- Layout scenes for 2.6.3 step 06a (Can't fly there? Summon):
--   cant_fly_card  the Bird card beside TaxiFrame for an undiscovered place ("Can't fly to %s? %s summons there · %s.")
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local Bd = W.Mod("UI.Bird")
	local FP = W.Mod("UI.FlightPins")
	if not (type(Bd) == "table" and type(FP) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function addScreen(s)
		table.insert(L.PHOTO_SCREENS, s)
		added[#added + 1] = s.id
	end

	local env = getfenv and getfenv(Bd.Show) or _G
	addScreen({
		id = "cant_fly_card",
		side = "rider",
		noWin = true,
		title = "Can't fly there? Bird card beside the flight map (12-word budget)",
		run = function(w)
			if shotStub(w, "FlightUnreachable", function(dest) return dest == "Gadgetzan" end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			shotStub(w.UI, "Drivers", function()
				return { {
					key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
					dest = "Gadgetzan", price = 10000, state = "open", team = 3, heard = now,
				} }
			end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
			for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
				local f = env[name]
				if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
			end
			FP.Hide()
			Bd.Hide()
			local tf = env.TaxiFrame
			if tf and tf.Show then tf:Show() end
			w.Fire("TAXIMAP_CLOSED")
			local ok = Bd.Show()
			if not ok then return "UI.Bird.Show() returned false" end
			local c = Bd.Card()
			if not (c and c:IsShown()) then return "Bird card not shown" end
			return true
		end,
	})

	addScreen({
		id = "skip_boat_card",
		side = "rider",
		noWin = true,
		title = "Skip the boat/zeppelin Bird card on a dock or tower (12-word budget)",
		run = function(w)
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			shotStub(w.UI, "Drivers", function()
				return { {
					key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
					dest = "Undercity", price = 10000, state = "open", team = 3, heard = now,
				} }
			end)
			shotStub(w, "Faction", function() return "H" end)
			shotStub(w, "MyPosition", function() return 1411, 0.5082, 0.1354 end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
			for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
				local f = env[name]
				if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
			end
			FP.Hide()
			Bd.Hide()
			local tf = env.TaxiFrame
			if tf and tf.Hide then tf:Hide() end
			w.Fire("ZONE_CHANGED_NEW_AREA")
			local ok = Bd.ShowDock(true)
			if not ok then return "UI.Bird.ShowDock() returned false" end
			local c = Bd.Card()
			if not (c and c:IsShown()) then return "Skip the boat card not shown" end
			return true
		end,
	})

	addScreen({
		id = "skip_boat_card_boat",
		side = "rider",
		noWin = true,
		title = "Skip the boat Bird card on a boat dock (12-word budget)",
		run = function(w)
			w.Fire("ZONE_CHANGED_NEW_AREA")
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			shotStub(w.UI, "Drivers", function()
				return { {
					key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
					dest = "Ratchet", price = 10000, state = "open", team = 3, heard = now,
				} }
			end)
			shotStub(w, "Faction", function() return "A" end)
			shotStub(w, "MyPosition", function() return 1434, 0.2567, 0.7308 end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
			for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
				local f = env[name]
				if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
			end
			FP.Hide()
			local prev = Bd.Card()
			if prev and prev.Hide then prev:Hide() end
			Bd.Hide()
			local tf = env.TaxiFrame
			if tf and tf.Hide then tf:Hide() end
			local ok = Bd.ShowDock(true)
			if not ok then return "UI.Bird.ShowDock() returned false" end
			local c = Bd.Card()
			if not (c and c:IsShown()) then return "Skip the boat card not shown" end
			return true
		end,
	})

	addScreen({
		id = "next_stop_card",
		side = "rider",
		noWin = true,
		title = "Next stop self-appearing card (12-word budget)",
		run = function(w)
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			shotStub(w, "ride", nil)
			if w.net then shotStub(w.net, "cantSend", false) end
			if w.db then
				shotStub(w.db, "suggestions", true)
				shotStub(w.db, "birdTip", true)
			end
			shotStub(w.Booking, "ON", true)
			shotStub(w.Booking, "State", function() return { active = false } end)
			shotStub(w.Booking, "Plan", function(place, cap)
				return {
					place = place,
					maxCopper = cap,
					count = 1,
					drivers = { {
						key = "mia runner",
						name = "Mia Runner",
						price = 10000,
						addr = "Mia Runner",
						driver = {
							key = "mia runner",
							name = "Mia Runner",
							short = "Wolfgangbert",
							dest = place,
							price = 10000,
							state = "open",
							team = 3,
							heard = now,
						},
					} },
				}
			end)
			shotStub(w.Heading, "Best", function()
				return { source = "polestar", place = "Gadgetzan", handin = false, mark = false, since = now }
			end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
			for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
				local f = env[name]
				if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
			end
			FP.Hide()
			local prev = Bd.Card()
			if prev and prev.Hide then prev:Hide() end
			Bd.Hide()
			if Bd.HideNextStop then Bd.HideNextStop(true) end
			local ok = Bd.TryNextStop and Bd.TryNextStop(true)
			if not ok then return "UI.Bird.TryNextStop() returned false" end
			local c = Bd.NextStopCard and Bd.NextStopCard()
			if not (c and c:IsShown()) then return "Next stop card not shown" end
			return true
		end,
	})

	return added
end

return X
