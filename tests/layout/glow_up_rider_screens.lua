-- Layout scenes for 2.9.0 GLOW UP, the rider's screens (part C; brief section 9). Each is the shipped tour scene of the
-- same page (lab/WuberLab/PhotoShots.lua) drawn in its real parent window, with the demo driver rows a 2.9.0 driver sends:
--   pay_glow         the pay card, 10 % chosen: the five-star sign lit, with the up arrow (2 bars + 1 = GLOWING)
--   pay_glow_baller  the pay card with BALLER MODE on: the sign white-gold, with the up arrow (3 bars + 3 = BLAZING)
--   done_glow        the Done screen: the GLOW UP row under the thank-you card ("Your tip took Mia to GLOWING")
--   home_glow_rows   the driver list: one row of each tier (LIT, GLOWING, BLAZING, SUPERNOVA) and two without
--   confirm_glow     the request card with the BLAZING badge after the name
-- Daylight UI: run them with WUBER_LAYOUT_DAYLIGHT=1 (the maintainer always plays with it on).
-- Installed by tests/layout/extra_screens.lua (X.install).
local X = {}

local function find(L, id)
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	return nil
end

-- a 2.9.0 driver row: version and field 30 as heardBeacon keeps them
local function lit(w, row, wire)
	if type(row) ~= "table" then return end
	row.ver = "2.9.0"
	row.glow = wire
	row.glowTier = wire and w.GlowTier(wire) or nil
end

local function screens(w) return w.UI and w.UI.state and w.UI.state.screens or {} end

function X.install(L, W)
	local added = {}
	if not (type(W.UI) == "table" and type(W.GlowForecast) == "function" and type(W.UI.GlowSignFrame) == "function") then
		return added
	end
	local function derive(baseId, id, title, tweak, post)
		local base = find(L, baseId)
		if not (base and type(base.run) == "function") then return end
		local s = { id = id, side = base.side or "rider", title = title, unfold = base.unfold, only = base.only, declares = base.declares }
		s.run = function(w)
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
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = s
		added[#added + 1] = id
	end

	derive("pay", "pay_glow", "Time to pay, 10 % chosen: the GLOW UP sign at the BALLER row's end is lit, with the up arrow", function(w)
		w.db.tipPct = 10
		lit(w, w.drivers and w.drivers["mia runner"], "2")
	end, function(w)
		local s = screens(w).found
		local sign = s and s.glowSign
		if not (sign and sign:IsVisible()) then return "the GLOW UP sign does not show" end
		if sign.state ~= "lit" then return "the sign is " .. tostring(sign.state) .. ", not lit" end
		if not sign.arrow:IsShown() then return "no up arrow" end
		return true
	end)

	derive("pay_baller", "pay_glow_baller", "Time to pay, BALLER MODE on: the GLOW UP sign white-gold, the tip a tier up", function(w)
		lit(w, w.drivers and w.drivers["mia runner"], "3")
	end, function(w)
		local s = screens(w).found
		local sign = s and s.glowSign
		if not (sign and sign:IsVisible()) then return "the GLOW UP sign does not show" end
		if sign.state ~= "baller" then return "the sign is " .. tostring(sign.state) .. ", not white-gold" end
		if not sign.arrow:IsShown() then return "no up arrow" end
		return true
	end)

	derive("done_paid", "done_glow", "Done: the GLOW UP row under the thank-you card (the badge and the line)", function(w)
		-- (outside a tour, as tests/buttons walks it, the demo ride is not stubbed in: nothing to light; post checks the tour's)
		if type(w.ride) == "table" then w.ride.glow = { tier = 2, up = true } end
	end, function(w)
		local s = screens(w).done
		local gp = s and s.glowPill
		if not (gp and gp:IsVisible()) then return "the GLOW UP row does not show" end
		if not (gp.badge and gp.badge:IsVisible()) then return "the badge does not show" end
		return true
	end)

	derive("home", "home_glow_rows", "Rider home: a GLOW UP badge on one row of each tier, two rows without", function(w)
		local ds = w.drivers
		if type(ds) ~= "table" or type(ds["mia runner"]) ~= "table" then return end -- (outside a tour: no demo rows; post checks the tour's)
		local heard = ds["mia runner"].heard
		ds["zoe quill"] = { name = "Zoe Quill", key = "zoe quill", dest = "Undercity", price = 5500, state = "open", team = 3,
			service = "Zoe's Lights", heard = heard, badge = "star" }
		ds["kip fern"] = { name = "Kip Fern", key = "kip fern", dest = "Ratchet", price = 4500, state = "open", team = 3,
			service = "Kip's Rides", heard = heard, badge = "bolt" }
		lit(w, ds["mia runner"], "1")
		lit(w, ds["bob stone"], "4")
		lit(w, ds["ivy moss"], "7")
		lit(w, ds["zoe quill"], "X")
		lit(w, ds["kip fern"], nil) -- (2.9.0, never lit: no badge; the founder's row is an older driver: no badge)
	end, function(w)
		local cards = w.UI.state and w.UI.state.cards or {}
		local want = { ["mia runner"] = 1, ["bob stone"] = 2, ["ivy moss"] = 3, ["zoe quill"] = 4 }
		for key, tier in pairs(want) do
			local c = cards[key]
			if c and c:IsVisible() then
				if not (c.glow and c.glow:IsVisible() and c.glow.tier == tier) then return key .. ": no tier " .. tier .. " badge" end
			end
		end
		local k = cards["kip fern"]
		if k and k.glow and k.glow:IsShown() then return "kip fern has a badge" end
		return true
	end)

	derive("confirm", "confirm_glow", "Confirm: the request card with the BLAZING GLOW UP badge after the name", function(w)
		lit(w, w.drivers and w.drivers["mia runner"], "7")
	end, function(w)
		local s = screens(w).confirm
		local g = s and s.card and s.card.glow
		if not (g and g:IsVisible()) then return "the badge does not show on the request card" end
		return true
	end)
	return added
end

return X
