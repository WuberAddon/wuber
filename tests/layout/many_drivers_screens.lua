-- Layout scenes for Many Drivers (Design 2):
--   many_drivers_1   1 driver online (flat list)
--   many_drivers_5   5 drivers online (flat list)
--   many_drivers_40  40 drivers online (place-first summary rows, WUBER HOUR sample driver)
--   many_drivers_80  80 drivers online (place-first summary rows, WUBER HOUR sample driver)
-- Installed by tests/layout/extra_screens.lua (X.install).
local X = {}

local function buildDrivers(n, now, compactMeta)
	local map = {}
	local others = { "Undercity", "Thunder Bluff", "Ratchet" }
	local otherN = (n <= 5 or compactMeta) and 0 or 3
	local orgCount = math.max(1, n - otherN)
	for i = 1, orgCount do
		local key = string.format("org%02d", i)
		local isWH = (n > 5 and not compactMeta and i == 1)
		map[key] = {
			name = string.format("Orgdrv%02d", i),
			key = key,
			dest = "Orgrimmar",
			price = isWH and 100000 or (5000 + (i % 10) * 500),
			wuberHour = isWH,
			state = "open",
			team = (n > 5 and not compactMeta) and 3 or nil,
			service = string.format("Org%02d", i),
			heard = now,
			avgSummon = (n > 5 and not compactMeta) and (35 + (i % 20)) or nil,
			queue = 0,
			seats = 4,
		}
	end
	for j = 1, math.min(otherN, n - orgCount) do
		local key = string.format("oth%02d", j)
		map[key] = {
			name = string.format("Othdrv%02d", j),
			key = key,
			dest = others[j],
			price = 7000 + j * 500,
			state = "open",
			team = 3,
			service = "Ride",
			heard = now,
			avgSummon = (n > 5) and (50 + j * 5) or nil,
			queue = 0,
			seats = 4,
		}
	end
	return map
end

function X.install(L, W)
	local added = {}
	if not (type(W) == "table" and type(W.DriverList) == "table" and type(W.DriverList.PlaceGroups) == "function") then
		return added
	end
	local hb
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do if s.id == "home" then hb = s end end
	if not (hb and type(hb.run) == "function") then return added end

	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end

	local specs = {
		{ id = "many_drivers_1", count = 1, title = "Rider home: 1 driver online (compact row)" },
		{ id = "many_drivers_5", count = 5, title = "Rider home: 5 drivers online (compact rows)" },
		{ id = "many_drivers_5_more", count = 5, showMore = true, title = "Rider home: 5 drivers online (show more)" },
		{ id = "many_drivers_40", count = 40, title = "Rider home: 40 drivers online (place summary rows, WUBER HOUR)" },
		{ id = "many_drivers_40_open", count = 40, openPlace = "Orgrimmar", expand = false, title = "Rider home: 40 drivers in Orgrimmar (compact virtualized rows)" },
		{ id = "many_drivers_80", count = 80, title = "Rider home: 80 drivers online (place summary rows, WUBER HOUR)" },
	}

	for _, sp in ipairs(specs) do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = sp.id,
			side = "rider",
			unfold = true,
			title = sp.title,
			run = function(w)
				local r = hb.run(w)
				if r ~= true then return r end
				shotStub(w, "MANY_DRIVERS_ON", true)
				shotStub(w, "Usual", function() return nil end)
				shotStub(w, "ForYou", function() return {} end)
				shotStub(w.db, "suggestions", false)
				shotStub(w.db, "groupFinder", false)
				shotStub(w.db, "flightMapCard", false)
				shotStub(w.db, "stowOff", true)
				if sp.count == 5 then shotStub(w.db, "advanced", false) end
				shotStub(w.db, "openMapHint", true)
				local now = (type(GetTime) == "function" and GetTime()) or 0
				if shotStub(w, "drivers", buildDrivers(sp.count, now, sp.openPlace ~= nil)) == false then
					return "no shot stub (L.PhotoKit)"
				end
				local kmod = w.Mod and w.Mod("UI.Kit")
				if kmod and kmod.ui then
					kmod.ui.listShowMore = sp.showMore == true
				end
				w.UI.Show("home")
				if sp.openPlace and w.UI.SetSearch then
					if kmod and kmod.ui then kmod.ui.placeExpanded = sp.expand == true; kmod.ui.fromPlaceRow = true end
					w.UI.SetSearch(sp.openPlace, true)
				elseif w.UI.SetSearch then
					w.UI.SetSearch("")
				end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end,
		}
		added[#added + 1] = sp.id
	end
	return added
end

return X
