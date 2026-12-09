-- Layout scenes for 2.6.3 step 06a (Can't fly there? Summon):
--   cant_fly_card  the Bird card beside TaxiFrame for an undiscovered place ("Can't fly to %s? %s summons there · %s.")
--   taxi_cant_fly  the FlightPins price tag with " · no flight" on an undiscovered flight node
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
		id = "taxi_cant_fly",
		side = "rider",
		noWin = true,
		title = "Flight map price tag with 'no flight' mark on an undiscovered node",
		run = function(w)
			if shotStub(w, "FlightUnreachable", function() return false end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			shotStub(w.db, "flightOffers", true)
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			shotStub(w.UI, "Drivers", function()
				return { {
					key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
					dest = "Thunder Bluff", price = 1234567, state = "open", team = 3, heard = now,
				} }
			end)
			local origType = env.TaxiNodeGetType
			shotStub(env, "TaxiNodeGetType", function(i)
				if i == 3 then return "NONE" end
				return origType and origType(i) or "REACHABLE"
			end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			FP.Hide()
			Bd.Hide()
			local tf = env.TaxiFrame
			if tf and tf.Show then tf:Show() end
			local n = FP.Refresh()
			if not n or n < 1 then return "FlightPins.Refresh() showed 0 tags" end
			return true
		end,
	})

	return added
end

return X
