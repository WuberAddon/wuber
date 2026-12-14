-- Layout scenes for Stowaways (2.7.0: UI.Stow.Card, Stage, List). The day's spots, what is picked up and the open
-- drivers are stubs for the shot only (L.PhotoReset puts them back), and the game pages show the demo creature, which is
-- never saved. Installed by tests/layout/extra_screens.lua at its end.
--   stow_shelf          the shelf: one here (Pick it up), the rare one and one across the sea (Find a summon, a driver)
--   stow_stage_lift     Give it a lift
--   stow_stage_address  Repeat the address
--   stow_payoff         the end of the payoff: picked up, the count, the joke
--   stow_list           the Passenger list: two picked up, six still shadows
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

local SPOTS = {
	{ id = "c1", creature = "s2", rarity = "common", place = "The Barrens", kind = "zone" },
	{ id = "r", creature = "s8", rarity = "rare", place = "Gadgetzan", kind = "town" },
	{ id = "c2", creature = "s1", rarity = "common", place = "Booty Bay", kind = "town" },
}

function X.install(L, W)
	local added = {}
	local okS, Stowaways = pcall(W.Mod, "Stow.Core")
	if not (okS and type(Stowaways) == "table" and type(Stowaways.OpenShelf) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function stage(w)
		w.db.coach = true
		local okc, Coach = pcall(w.Mod, "UI.Coach")
		if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
		for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly" }) do
			local okm, M = pcall(w.Mod, name)
			if okm and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
		end
		if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, true) end
		local S = w.Stow
		if type(S.HideDemo) == "function" then pcall(S.HideDemo) end
		shotStub(S, "IsOn", function() return true end)
		shotStub(S, "Spots", function(day, side)
			local out = {}
			for i, s in ipairs(SPOTS) do
				out[i] = { id = s.id, creature = s.creature, rarity = s.rarity, place = s.place, kind = s.kind,
					from = day * 86400, to = (day + 1) * 86400 }
			end
			return { day = day, side = side, slots = out }
		end)
		shotStub(S, "Got", function() return false end)
		shotStub(S, "Here", function(spot)
			if spot.place == "The Barrens" then return { here = true, bars = 5 } end
			if spot.place == "Gadgetzan" then return { here = false, bars = 3, yards = 2400 } end
			return { here = false, bars = 0, reason = "continent" }
		end)
		if type(w.DriverList) == "table" then
			shotStub(w.DriverList, "OpenFor", function() return { { name = "Zarandilel", price = 50000 } } end)
		end
	end
	local function scene(id, title, run)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "rider", title = title,
			run = function(w)
				local S = w.Stow
				if type(S) ~= "table" or type(S.OpenShelf) ~= "function" then return "Stowaways' screens are not there" end
				stage(w)
				return run(w, S)
			end,
			hide = function(w)
				local S = w and w.Stow
				if type(S) == "table" and type(S.HideDemo) == "function" then pcall(S.HideDemo) end
				if w and w.UI and type(w.UI.Show) == "function" then pcall(w.UI.Show, "home") end
			end }
		added[#added + 1] = id
	end
	scene("stow_shelf", "Stowaways: the shelf, one here and two elsewhere", function(_, S)
		if not S.OpenShelf() then return "the shelf did not open" end
		S.RefreshShelf()
		return true
	end)
	scene("stow_stage_lift", "Stowaways: Give it a lift", function(_, S)
		return S.ShowDemo("lift") and true or "the stage did not open"
	end)
	scene("stow_stage_address", "Stowaways: Repeat the address", function(_, S)
		return S.ShowDemo("address") and true or "the stage did not open"
	end)
	scene("stow_payoff", "Stowaways: picked up, the count and the joke", function(_, S)
		return S.ShowDemo("done") and true or "the stage did not open"
	end)
	scene("stow_list", "Stowaways: the Passenger list, two picked up", function(w, S)
		local got = {
			s1 = { n = 2, first = 1, where = "Ratchet", best = 75, clean = true },
			s2 = { n = 1, first = 1, where = "The Barrens", best = 90 },
		}
		shotStub(S, "Entry", function(id) return got[id] end)
		shotStub(S, "Count", function() return 2, 8 end)
		if not S.OpenList() then return "the list did not open" end
		return true
	end)
	return added
end

return X
