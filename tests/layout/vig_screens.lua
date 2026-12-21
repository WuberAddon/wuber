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

	-- (2.9.1 Part G) VIG driver rows stand out in gold: VIG row, VIG + WUBER HOUR (Favourite) row,
	-- and a normal row beside them, across 2 living skins + Daylight Deluxe + Colorblind Safe, plus Confirm header.
	local savedTheme, savedGlass, savedCB
	local function restoreLook(w)
		if savedTheme == nil or type(w) ~= "table" or type(w.Theme) ~= "table" then return end
		if type(w.Theme.Skins) == "table" and type(w.Theme.Skins.SetColorblind) == "function" and savedCB ~= nil then
			pcall(w.Theme.Skins.SetColorblind, savedCB)
		end
		if type(w.Theme.SetTheme) == "function" then pcall(w.Theme.SetTheme, savedTheme) end
		if type(w.Theme.SetGlass) == "function" and savedGlass ~= nil then pcall(w.Theme.SetGlass, savedGlass) end
		savedTheme, savedGlass, savedCB = nil, nil, nil
	end
	local prevReset = L.PhotoReset
	L.PhotoReset = function(w, ...)
		restoreLook(w)
		if type(prevReset) == "function" then return prevReset(w, ...) end
	end

	local function applyLook(w, themeId, glass, cb)
		if savedTheme == nil and type(w.Theme) == "table" then
			savedTheme = type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or "classic"
			savedGlass = type(w.Theme.GlassSetting) == "function" and w.Theme.GlassSetting() or 20
			savedCB = type(w.Theme.Skins) == "table" and type(w.Theme.Skins.IsColorblind) == "function" and w.Theme.Skins.IsColorblind() or false
		end
		if type(w.Theme) == "table" then
			if type(w.Theme.Skins) == "table" and type(w.Theme.Skins.SetColorblind) == "function" then
				w.Theme.Skins.SetColorblind(cb and true or false)
			end
			if type(w.Theme.SetTheme) == "function" then w.Theme.SetTheme(themeId) end
			if type(w.Theme.SetGlass) == "function" then w.Theme.SetGlass(glass or 20) end
		end
	end

	local function vigTriplet(now)
		return {
			{
				key = "vig gold", name = "Vig Gold", short = "Vig Gold",
				service = "Gold Express", dest = "Undercity", price = 5000,
				state = "open", team = 3, queue = 0, avgSummon = 45, heard = now,
				badge = "star", rank = 35, vig = true,
			},
			{
				key = "vig rush", name = "Vig Rush", short = "Vig Rush",
				service = "Golden Hour", dest = "Booty Bay", price = 6700,
				state = "open", team = 3, queue = 0, avgSummon = 40, heard = now,
				badge = "flame", vig = true, wuberHour = true,
			},
			{
				key = "mia runner", name = "Mia Runner", short = "Mia Runner",
				service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
				state = "open", team = 3, queue = 0, avgSummon = 50, heard = now,
				badge = "bolt",
			},
		}
	end

	local function runVigHome(w, themeId, cb)
		local okBd, Bd = pcall(w.Mod, "UI.Bird")
		if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then pcall(Bd.Hide) end
		if w.db then
			shotStub(w.db, "coach", true)
			shotStub(w.db, "openMapHint", true)
			shotStub(w.db, "advanced", true)
			shotStub(w.db, "groupFinder", false)
			shotStub(w.db, "favs", { ["vig rush"] = true })
		end
		local okC, Coach = pcall(w.Mod, "UI.Coach")
		if okC and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then pcall(Coach.stopCoachForNow) end
		local now = type(env.GetTime) == "function" and env.GetTime() or 0
		local list = vigTriplet(now)
		if shotStub(w.UI, "Drivers", function() return list end) == false then
			return "no shot stub (L.PhotoKit)"
		end
		shotStub(w.UI, "Driver", function(k) for _, d in ipairs(list) do if d.key == k then return d end end end)
		shotStub(w, "IsVig", function(k) return k == "vig gold" or k == "vig rush" end)
		shotStub(w, "Usual", function() return nil end)
		applyLook(w, themeId, 20, cb)
		if w.UI and w.UI.state then
			shotStub(w.UI.state, "frontDoorTried", true)
			w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil
		end
		w.UI.Show("home")
		if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
		if w.UI.RefreshNow then w.UI.RefreshNow() end
		return true
	end

	local SKIN_SCENES = {
		{ id = "home_vig_arcane", theme = "arcane_plasma", cb = false, title = "Rider home (Arcane Plasma): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "home_vig_liquidgold", theme = "liquid_gold", cb = false, title = "Rider home (Liquid Gold): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "home_vig_daylight", theme = "daylight_deluxe", cb = false, title = "Rider home (Daylight Deluxe): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "home_vig_colorblind", theme = "colorblind_safe", cb = true, title = "Rider home (Colourblind-Safe): VIG gold row, VIG + WUBER HOUR row, and normal row" },
	}
	for _, sc in ipairs(SKIN_SCENES) do
		addScreen({
			id = sc.id,
			side = "rider",
			title = sc.title,
			run = function(w) return runVigHome(w, sc.theme, sc.cb) end,
			afterShot = function() restoreLook(W) end,
			hide = function() restoreLook(W) end,
		})
	end

	addScreen({
		id = "confirm_vig_wh",
		side = "rider",
		title = "Confirm card (Arcane Plasma): VIG gold driver header with WUBER HOUR banner and Favourite heart",
		run = function(w)
			local r = runVigHome(w, "arcane_plasma", false)
			if r ~= true then return r end
			if w.db then shotStub(w.db, "advanced", false) end
			local now = type(env.GetTime) == "function" and env.GetTime() or 0
			local confDrv = {
				key = "vig rush", name = "Goldrun", short = "Goldrun",
				service = "Goldrun", dest = "Orgrimmar", price = 6700,
				state = "open", queue = 0, avgSummon = 40, heard = now,
				badge = "flame", vig = true, wuberHour = true,
			}
			shotStub(w.UI, "Driver", function(k) if k == "vig rush" then return confDrv end end)
			w.UI.Show("confirm", "vig rush")
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end,
		afterShot = function() restoreLook(W) end,
		hide = function() restoreLook(W) end,
	})

	return added
end

return X
