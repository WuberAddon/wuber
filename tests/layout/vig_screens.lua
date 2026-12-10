-- Layout scenes for 2.6.3 step 17h (VIG gold rank look and celebration):
--   vig_celebration  the full-screen VIG celebration card (calm mode: crown, "VIG", "Very Important Geezer")
--   home_vig         rider Home with a VIG driver card (gold look + "VIG" badge + rank chip)
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if not (type(W.FX) == "table" and type(W.FX.OnVig) == "function") then return added end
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
	local env = getfenv and getfenv(W.FX.OnVig) or _G
	local function stopVig(w)
		local okM, M = pcall(w.Mod, "FX.Moments")
		if okM and type(M) == "table" and type(M.StopVig) == "function" then pcall(M.StopVig) end
		if w._vigRestoreMinimap then
			local mm = w._vigRestoreMinimap
			w._vigRestoreMinimap = nil
			if mm.Show then mm:Show() end
		end
	end

	addScreen({
		id = "vig_celebration",
		side = "rider",
		noWin = true,
		wait = 0.5,
		title = "VIG celebration: gold crown, VIG kicker, and Very Important Geezer title",
		run = function(w)
			if shotStub(w.FX, "Mode", function() return "off" end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			shotStub(w, "Print", function() end)
			shotStub(w, "Sound", function() end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
			local mm = w.UI and w.UI.state and w.UI.state.minimap
			if mm and mm:IsShown() then
				mm:Hide()
				w._vigRestoreMinimap = mm
			end
			for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
				local f = env[name]
				if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
			end
			local okBd, Bd = pcall(w.Mod, "UI.Bird")
			if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then pcall(Bd.Hide) end
			local okFP, FP = pcall(w.Mod, "UI.FlightPins")
			if okFP and type(FP) == "table" and type(FP.Hide) == "function" then pcall(FP.Hide) end
			w.FX.OnVig(true)
			return true
		end,
		afterShot = function() stopVig(W) end,
		hide = function() stopVig(W) end,
	})

	addScreen({
		id = "home_vig",
		side = "rider",
		title = "Rider home: VIG driver card with gold look, VIG badge, and rank chip",
		run = function(w)
			local okBd, Bd = pcall(w.Mod, "UI.Bird")
			if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then pcall(Bd.Hide) end
			if w.db then
				shotStub(w.db, "coach", true)
				shotStub(w.db, "openMapHint", true)
				shotStub(w.db, "advanced", true)
				shotStub(w.db, "groupFinder", false)
			end
			local okC, Coach = pcall(w.Mod, "UI.Coach")
			if okC and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then pcall(Coach.stopCoachForNow) end
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			if shotStub(w.UI, "Drivers", function()
				return {
					{
						key = "bob stone", name = "Bob Stone", short = "Bob Stone",
						service = "Bob's Rides", dest = "Undercity", price = 6000,
						state = "open", team = 3, heard = now, badge = "star", rank = 35, vig = true,
					},
					{
						key = "mia runner", name = "Mia Runner", short = "Mia Runner",
						service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
						state = "open", team = 3, heard = now, badge = "bolt",
					},
				}
			end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			shotStub(w, "IsVig", function(k) return k == "bob stone" end)
			shotStub(w, "Usual", function() return nil end)
			if w.UI and w.UI.state then
				shotStub(w.UI.state, "frontDoorTried", true)
				w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil
			end
			w.UI.Show("home")
			if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end,
	})

	return added
end

return X
