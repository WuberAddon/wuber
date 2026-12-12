-- Layout scenes for 2.6.5 step 02: Tonight's goal on Earnings, Driver console (progress & reached beside streak line), and Shift complete card.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table" and type(D.GoalCopper) == "function") then return added end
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

	local earnBase = screen("earnings")
	if earnBase and type(earnBase.run) == "function" then
		addAfter("earnings", {
			id = "earnings_goal",
			side = "driver",
			title = "Earnings: Tonight's goal set to 5g",
			run = function(w)
				local d = w.Driver
				if shotStub(w, "Advanced", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(d, "GoalCopper", function() return 50000 end)
				local r = earnBase.run(w)
				if r ~= true then return r end
				local e = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.earnings
				if e and e.update then e.update() end
				return true
			end,
		})
	end

	local conBase = screen("console_open")
	if conBase and type(conBase.run) == "function" then
		addAfter("console_open", {
			id = "console_goal_progress",
			side = "driver",
			title = "Driver console: Tonight's goal bar in progress beside day streak line",
			run = function(w)
				local r = conBase.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "IsPaused", function() return false end)
				shotStub(w, "Advanced", function() return false end)
				shotStub(d, "GoalCopper", function() return 50000 end)
				shotStub(dr, "ShiftSummary", function()
					return { start = 100, open = 1800, rides = 4, copper = 22000, crewRides = 2, crewCopper = 10000, tips = 0, bestCopper = 22000 }
				end)
				shotStub(d, "StreakLine", function() return w.Lf("Day %d of your streak.", 4), "gold" end)
				shotStub(d, "PraiseLine", function() return nil end)
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				return true
			end,
		})

		addAfter("console_goal_progress", {
			id = "console_goal_reached",
			side = "driver",
			title = "Driver console: Tonight's goal bar reached beside day streak line",
			run = function(w)
				local r = conBase.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "IsPaused", function() return false end)
				shotStub(w, "Advanced", function() return false end)
				shotStub(d, "GoalCopper", function() return 50000 end)
				shotStub(dr, "ShiftSummary", function()
					return { start = 100, open = 2400, rides = 6, copper = 34000, crewRides = 4, crewCopper = 20000, tips = 0, bestCopper = 34000 }
				end)
				shotStub(d, "StreakLine", function() return w.Lf("Day %d of your streak.", 4), "gold" end)
				shotStub(d, "PraiseLine", function() return nil end)
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				return true
			end,
		})
	end

	local shiftBase = screen("shift")
	if shiftBase and type(shiftBase.run) == "function" then
		addAfter("shift", {
			id = "shift_goal_progress",
			side = "driver",
			title = "Shift complete card: Tonight's goal progress line",
			run = function(w)
				local d = w.Driver
				if shotStub(d, "GoalCopper", function() return 500000 end) == false then return "no shot stub (L.PhotoKit)" end
				local r = shiftBase.run(w)
				if r ~= true then return r end
				return true
			end,
		})

		addAfter("shift_goal_progress", {
			id = "shift_goal_reached",
			side = "driver",
			title = "Shift complete card: Goal reached line",
			run = function(w)
				local d = w.Driver
				if shotStub(d, "GoalCopper", function() return 10000 end) == false then return "no shot stub (L.PhotoKit)" end
				local r = shiftBase.run(w)
				if r ~= true then return r end
				return true
			end,
		})
	end

	return added
end

return X
