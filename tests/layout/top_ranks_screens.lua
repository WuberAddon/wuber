-- Layout scenes for 2.9.2 New Top Driver Ranks V2 (rungs 6..16, 2,000..99,999 verified summons; gold at 5,000+):
--   home_top_ranks           Rider home: top-rank driver rows (gold name, top-tier badge, gold rank chip)
--   home_top_ranks_arcane    Same under Arcane Plasma living skin
--   home_top_ranks_gold      Same under Liquid Gold living skin
--   home_top_ranks_daylight  Same under Daylight Deluxe skin
--   confirm_top_ranks        Confirm: driver card with gold name, top-tier badge and gold rank chip
--   confirm_top_ranks_arcane Same under Arcane Plasma living skin
--   confirm_top_ranks_daylight Same under Daylight Deluxe skin
--   plate_top_ranks          Over-head nameplate while selling: 26 px top-tier badge + gold driver name
-- Installed by tests/layout/extra_screens.lua (X.install).
local X = {}

local function find(L, id)
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	return nil
end

local function screens(w) return w.UI and w.UI.state and w.UI.state.screens or {} end

function X.install(L, W)
	local added = {}
	if not (type(W.UI) == "table" and type(W.IsTopRank) == "function") then return added end

	local savedTheme, savedPlate
	local function restoreTheme(w)
		if savedTheme == nil then return end
		local prev = savedTheme
		savedTheme = nil
		if type(w) == "table" and type(w.Theme) == "table" and type(w.Theme.SetTheme) == "function" then
			pcall(w.Theme.SetTheme, prev)
		end
	end
	local function applySkin(w, skinId)
		if not skinId then return end
		if type(w.Theme) == "table" and type(w.Theme.SetTheme) == "function" then
			if savedTheme == nil then
				savedTheme = type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or "classic"
			end
			w.Theme.SetTheme(skinId)
		end
	end

	local function restorePlate(w)
		if not savedPlate then return end
		local sp = savedPlate
		savedPlate = nil
		if sp.plate then sp.plate:Hide() end
		if type(w.Plates) == "table" and type(w.Plates.OnPlateRemoved) == "function" then
			pcall(w.Plates.OnPlateRemoved, "nameplate1")
		end
		if sp.env then
			if sp.env.C_NamePlate then sp.env.C_NamePlate.GetNamePlateForUnit = sp.getPlate end
			sp.env.UnitIsPlayer = sp.isPlayer
			sp.env.UnitExists = sp.exists
			sp.env.UnitName = sp.unitName
		end
		if type(w.drivers) == "table" and sp.prevBob ~= nil then
			w.drivers["bob stone"] = sp.prevBob
		elseif type(w.drivers) == "table" and sp.addedBob then
			w.drivers["bob stone"] = nil
		end
	end
	if type(L.PhotoReset) == "function" then
		local prevReset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			restorePlate(w or W)
			restoreTheme(w or W)
			return prevReset(w, ...)
		end
	end

	local function derive(baseId, id, title, skinId, tweak, post)
		local base = find(L, baseId)
		if not (base and type(base.run) == "function") then return end
		local s = { id = id, side = base.side or "rider", title = title, unfold = base.unfold, only = base.only, declares = base.declares }
		s.run = function(w)
			applySkin(w, skinId)
			local r = base.run(w)
			if r ~= true then return r end
			local why = tweak(w)
			if why ~= nil and why ~= true then return why end
			if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() else w.UI.Refresh(true) end
			return true
		end
		s.post = function(w)
			if type(base.post) == "function" then
				local r = base.post(w)
				if r ~= true and r ~= nil then return r end
			end
			return post(w)
		end
		s.afterShot = function() restoreTheme(W) end
		s.hide = function() restoreTheme(W) end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = s
		added[#added + 1] = id
	end

	local function tweakHome(w)
		local ds = w.drivers
		if type(ds) ~= "table" or type(ds["mia runner"]) ~= "table" then return end
		ds["mia runner"].rank = 99999
		ds["mia runner"].price = 10000 -- (3.0.0: a fare under 1g is drawn quietly, a high rank or not)
		if type(ds["bob stone"]) == "table" then ds["bob stone"].rank = 10000 end
		if type(ds["ivy moss"]) == "table" then ds["ivy moss"].rank, ds["ivy moss"].price = 4000, 12000 end
	end
	local function postHome(w)
		local cards = w.UI.state and w.UI.state.cards or {}
		local c = cards["mia runner"]
		if not (c and c:IsVisible()) then return "mia runner row does not show" end
		if c.title.wuberColor ~= "gold" then return "top-rank driver name is not gold" end
		if not (c.medal and c.medal:IsVisible() and c.medal.titleId == "owns_fleet") then return "owns_fleet badge does not show on row" end
		local ivy = cards["ivy moss"]
		if ivy and ivy:IsVisible() then
			if ivy.title.wuberColor ~= "white" then return "rung 8 (4,000) driver name should stay white, not gold" end
		end
		return true
	end

	local function tweakConfirm(w)
		if type(w.drivers) == "table" and type(w.drivers["mia runner"]) == "table" then
			w.drivers["mia runner"].rank = 99999
		end
	end
	local function postConfirm(w)
		local s = screens(w).confirm
		local card = s and s.card
		local r, g, b = 0, 0, 0
		if card and card.name then r, g, b = card.name:GetTextColor() end
		local gr, gg, gb = w.Theme.RGB("fare")
		if math.abs(r - gr) + math.abs(g - gg) + math.abs(b - gb) > 0.02 then return "Confirm driver name is not gold" end
		local m = s.medal and s.medal.art
		-- (3.0.0: where the rank, its medal and Block driver have no room beside each other the medal steps aside: the page's own answer. It is
		-- this rank's medal all the same, in English there is room, and the rank's title stands there in every language)
		if not (m and m.titleId == "owns_fleet") then return "Confirm has another medal than the top tier's" end
		if (s.medal:IsShown() or not w.Locale.Active()) and not m:IsVisible() then return "Confirm top-tier badge does not show" end
		if not (s.rank and s.rank:IsVisible() and s.rank.colour == "fare") then return "Confirm gold rank chip does not show" end
		local _, words = w.RankOf(99999)
		local said = s.rank.label and s.rank.label:GetText() or ""
		if not (words and said:find(w.L[words], 1, true)) then return "Confirm rank does not say its title: " .. said end
		return true
	end

	derive("home", "home_top_ranks", "Rider home: top-rank driver rows with gold names, top-tier badges and gold rank chips", nil, tweakHome, postHome)
	derive("home", "home_top_ranks_arcane", "Rider home: top-rank driver rows under Arcane Plasma living skin", "arcane_plasma", tweakHome, postHome)
	derive("home", "home_top_ranks_gold", "Rider home: top-rank driver rows under Liquid Gold living skin", "liquid_gold", tweakHome, postHome)
	derive("home", "home_top_ranks_daylight", "Rider home: top-rank driver rows under Daylight Deluxe skin", "daylight_deluxe", tweakHome, postHome)

	derive("confirm", "confirm_top_ranks", "Confirm: top-rank driver card with gold name, Literally Uber badge and gold rank chip", nil, tweakConfirm, postConfirm)
	derive("confirm", "confirm_top_ranks_arcane", "Confirm: top-rank driver card under Arcane Plasma living skin", "arcane_plasma", tweakConfirm, postConfirm)
	derive("confirm", "confirm_top_ranks_daylight", "Confirm: top-rank driver card under Daylight Deluxe skin", "daylight_deluxe", tweakConfirm, postConfirm)

	if type(W.Plates) == "table" and type(W.Plates.TopRankHolder) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "plate_top_ranks",
			side = "rider",
			noWin = true,
			wait = 0.2,
			title = "Over-head nameplate while selling: top-tier badge and gold driver name over friendly nameplate",
			run = function(w)
				if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
				local env = (type(getfenv) == "function" and getfenv(w.Plates.OnPlateAdded)) or _G
				local plate = env.CreateFrame("Frame", nil, env.UIParent)
				plate:SetSize(110, 22)
				plate:SetPoint("CENTER", env.UIParent, "CENTER", 0, 40)
				plate:SetFrameStrata("BACKGROUND") -- a plate stands in the world, behind every window, and what is parented to it goes along
				plate.IsForbidden = function() return false end
				plate:Show()
				local prevBob = type(w.drivers) == "table" and w.drivers["bob stone"] or nil
				savedPlate = {
					plate = plate, env = env,
					getPlate = env.C_NamePlate and env.C_NamePlate.GetNamePlateForUnit,
					isPlayer = env.UnitIsPlayer, exists = env.UnitExists, unitName = env.UnitName,
					prevBob = prevBob, addedBob = prevBob == nil,
				}
				if env.C_NamePlate then
					env.C_NamePlate.GetNamePlateForUnit = function(u) return u == "nameplate1" and plate or (savedPlate.getPlate and savedPlate.getPlate(u)) end
				end
				env.UnitIsPlayer = function(u) return u == "nameplate1" or (savedPlate.isPlayer and savedPlate.isPlayer(u)) end
				env.UnitExists = function(u) return u == "nameplate1" or (savedPlate.exists and savedPlate.exists(u)) end
				env.UnitName = function(u) if u == "nameplate1" then return "Bob Stone" end return savedPlate.unitName and savedPlate.unitName(u) end
				w.drivers = w.drivers or {}
				w.drivers["bob stone"] = { name = "Bob Stone", key = "bob stone", dest = "Undercity", price = 5000, state = "open", team = 3, badge = "star", rank = 99999, heard = w.Now and w.Now() or 0 }
				w.Plates.OnPlateAdded("nameplate1")
				return true
			end,
			post = function(w)
				local h = w.Plates.TopRankHolder("nameplate1")
				if not (h and h:IsVisible()) then return "top-rank nameplate holder does not show" end
				local r, g, b = h.name:GetTextColor()
				if not (r > 0.9 and g > 0.7 and b < 0.3) then return "nameplate driver name is not gold" end
				if not (h.emblem and h.emblem:IsVisible()) then return "nameplate top-tier badge does not show" end
				return true
			end,
			afterShot = function() restorePlate(W) end,
			hide = function() restorePlate(W) end,
		}
		added[#added + 1] = "plate_top_ranks"
	end

	return added
end

return X
