-- Layout scenes for Many Drivers (Design 2):
--   many_drivers_1   1 driver online (flat list)
--   many_drivers_5   5 drivers online (flat list)
--   many_drivers_40  40 drivers online (place-first summary rows, WUBER HOUR sample driver)
--   many_drivers_80  80 drivers online (place-first summary rows, WUBER HOUR sample driver)
-- Installed by tests/layout/extra_screens.lua (X.install).
local X = {}

local function buildDrivers(n, now)
	local map = {}
	local orgCount = math.max(1, n - 4)
	for i = 1, orgCount do
		local key = string.format("org%02d", i)
		local isWH = (i == 1)
		map[key] = {
			name = string.format("Orgdrv%02d", i),
			key = key,
			dest = "Orgrimmar",
			price = isWH and 100000 or (5000 + (i % 10) * 500),
			wuberHour = isWH,
			state = "open",
			team = 3,
			service = "Orgrimmar Express",
			heard = now,
			avgSummon = 35 + (i % 20),
			queue = 0,
			seats = 4,
		}
	end
	local others = { "Undercity", "Thunder Bluff", "Ratchet", "Booty Bay" }
	for j = 1, math.min(4, n - orgCount) do
		local key = string.format("oth%02d", j)
		map[key] = {
			name = string.format("Othdrv%02d", j),
			key = key,
			dest = others[j],
			price = 7000 + j * 500,
			state = "open",
			team = 3,
			service = others[j] .. " Ride",
			heard = now,
			avgSummon = 50 + j * 5,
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
		{ id = "many_drivers_1", count = 1, title = "Rider home: 1 driver online (flat list)" },
		{ id = "many_drivers_5", count = 5, title = "Rider home: 5 drivers online (flat list)" },
		{ id = "many_drivers_40", count = 40, title = "Rider home: 40 drivers online (place summary rows, WUBER HOUR)" },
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
				shotStub(w.db, "flightMapCard", false)
				shotStub(w.db, "stowOff", true)
				local now = (type(GetTime) == "function" and GetTime()) or 0
				if shotStub(w, "drivers", buildDrivers(sp.count, now)) == false then
					return "no shot stub (L.PhotoKit)"
				end
				w.UI.Show("home")
				if w.UI.SetSearch then w.UI.SetSearch("") end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end,
		}
		added[#added + 1] = sp.id
	end
	return added
end

return X
