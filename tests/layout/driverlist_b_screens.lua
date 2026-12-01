-- Layout scenes for the rider's driver list bar on Home (driver list, Build B). Installed by tests/layout/extra_screens.lua at
-- its end (X.install calls this file's install) ONLY while WUBER_LAYOUT_DRIVERLIST=1 is set (the Lab's Auto check and the
-- button probe gate list every extra scene, so these stay out of the standing sweep):
--   WUBER_LAYOUT_DRIVERLIST=1 lua5.1 tools/layout-check.lua --screen home_list
--   home_list_notes    every driver's second line carries a note of 32 bytes; the list is sorted Ready now
--   home_list_free     Free only is on and some drivers are busy: "N busy drivers hidden · Show" under the list
--   home_list_stale    one driver was last heard 131 s ago: "heard 2 min ago" ends its second line
--   home_list_recent   nobody online: the recent places (three, the longest names) stand above the empty state
--   home_list_short    one driver and the recent places under the short list
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W.DriverList) ~= "table" then return added end
	local K = L.PhotoKit
	local function base(id)
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	end
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function scene(id, baseId, title, prepare)
		local b = base(baseId)
		if not (b and type(b.run) == "function") then return end
		local e = {}
		for k, v in pairs(b) do e[k] = v end
		e.id, e.title = id, title
		e.run = function(w, view)
			local r = b.run(w, view)
			if r ~= true then return r end
			prepare(w)
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end
	local function keys(w)
		local out = {}
		for k in pairs(w.drivers) do out[#out + 1] = k end
		table.sort(out)
		return out
	end
	local PLACES = {
		{ place = "Orgrimmar", count = 4 },
		{ place = "Undercity", count = 3 },
	}
	scene("home_list_notes", "home", "Rider home: a 32-byte note on every row, sorted Ready now", function(w)
		for _, k in ipairs(keys(w)) do w.drivers[k].note = "Free summons for guild and pals!" end
		shotStub(w.db, "ui", { driverSort = "ready" })
	end)
	scene("home_list_free", "home", "Rider home: Free only on, busy drivers hidden", function(w)
		local ks = keys(w)
		for i, k in ipairs(ks) do
			if i % 2 == 0 then w.drivers[k].state = "busy" w.drivers[k].queue = 2 end
		end
		shotStub(w.Mod("UI.Rider.ListBar"), "freeOnly", true)
	end)
	scene("home_list_stale", "home", "Rider home: a driver last heard 131 s ago", function(w)
		local ks = keys(w)
		if ks[1] then w.drivers[ks[1]].heard = (w.drivers[ks[1]].heard or 0) - 131 end
	end)
	scene("home_list_recent", "home_empty", "Rider home, nobody online: the recent places above the empty state", function(w)
		shotStub(w, "Usual", function() return nil end) -- no usual place: the short empty stack (the places show only above it)
		shotStub(w.DriverList, "RecentPlaces", function() return PLACES end)
	end)
	scene("home_list_short", "home", "Rider home: a short list with the recent places under it", function(w)
		local ks = keys(w)
		for i = 2, #ks do w.drivers[ks[i]] = nil end
		shotStub(w.DriverList, "RecentPlaces", function() return PLACES end)
	end)
	return added
end

return X
