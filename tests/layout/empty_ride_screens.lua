-- Layout scenes for the empty Ride screen "Seen earlier today" block (2.6.3 10a): 0, 1 and 3 rows.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W.DriverList) ~= "table" or type(W.DriverList.SeenToday) ~= "function" then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local base, at
	for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home_empty" then base, at = s, i end end
	if not (base and type(base.run) == "function") then return added end

	local HOURS = {}
	for h = 0, 23 do
		HOURS[h] = { drivers = (h >= 18 and h <= 22) and (h - 17) or 0, asks = 0, nobody = 0, empty = 0 }
	end

	local function addScene(id, title, rows, endedPlace)
		at = at + 1
		table.insert(L.PHOTO_SCREENS, at, {
			id = id, side = "rider", unfold = true, title = title,
			run = function(w, view)
				local r = base.run(w, view)
				if r ~= true then return r end
				if shotStub(w.DriverList, "SeenToday", function() return rows end) == false then
					return "no shot stub (L.PhotoKit)"
				end
				shotStub(w, "Usual", function() return nil end)
				if w.HourLog then shotStub(w.HourLog, "Hours", function() return HOURS end) end
				if endedPlace then
					shotStub(w, "WatchEnded", function(p) return p == endedPlace end)
				end
				if w.UI.RefreshNow then w.UI.RefreshNow() else w.UI.Refresh(true) end
				return true
			end,
		})
		added[#added + 1] = id
	end

	addScene("home_empty_seen0", "Rider home, nobody online: 0 places seen earlier today (2.6.3 10a)", {})
	addScene("home_empty_seen1", "Rider home, nobody online: 1 place seen earlier today with Watch again (2.6.3 10a)", {
		{ place = "Orgrimmar", count = 2, ago = 2400 },
	}, "Orgrimmar")
	addScene("home_empty_seen3", "Rider home, nobody online: 3 places seen earlier today and 24-hour strip (2.6.3 10a)", {
		{ place = "Feathermoon Stronghold", count = 2, ago = 2400 },
		{ place = "Orgrimmar", count = 3, ago = 3600 },
		{ place = "Booty Bay", count = 1, ago = 7200 },
	}, "Orgrimmar")

	return added
end

return X
