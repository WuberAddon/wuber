-- Layout scenes for 2.6.4 step 04a: Pioneer Driver race line on the Drive tab.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local function addAfter(base, s)
		local _, at = screen(base)
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, s)
		added[#added + 1] = s.id
	end
	local base = screen("console_open")
	if base and type(base.run) == "function" then
		local function makeRun(left)
			return function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "IsPaused", function() return false end)
				shotStub(w, "Advanced", function() return false end)
				shotStub(w, "PIONEER_PLACES", 1000)
				shotStub(w, "PIONEER_LEFT", left)
				shotStub(w, "IsPioneer", function() return false end)
				shotStub(dr, "Stats", function() return { rides = 1, copper = 5000, tips = 0 }, { rides = 0, copper = 0, tips = 0 } end)
				shotStub(dr, "RankInfo", function() return { n = 317 } end)
				local ch = type(w.Char) == "function" and w.Char()
				if type(ch) == "table" then shotStub(ch, "pioneerRaceHidden", false) end
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				return true
			end
		end
		addAfter("console_open", {
			id = "console_pioneer_race",
			side = "driver",
			title = "Driver console: Pioneer Driver race line (982 of 1000 places left)",
			run = makeRun(982),
		})
		addAfter("console_pioneer_race", {
			id = "console_pioneer_race_one",
			side = "driver",
			title = "Driver console: Pioneer Driver race line (1 of 1000 place left)",
			run = makeRun(1),
		})
	end
	return added
end

return X
