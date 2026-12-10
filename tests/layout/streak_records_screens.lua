-- Layout scenes for 2.6.3 step 08b: day streak, keep-streak nudge, 10th rider praise, and New best night! on shift card.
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
		addAfter("console_open", {
			id = "console_streak_praise",
			side = "driver",
			title = "Driver console: day streak and 10th rider praise line",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "IsPaused", function() return false end)
				shotStub(w, "Advanced", function() return false end)
				shotStub(d, "StreakLine", function() return w.Lf("Day %d of your streak.", 4), "gold" end)
				shotStub(d, "PraiseLine", function() return w.L["That's your 10th rider tonight."] end)
				shotStub(d, "ConsoleHasCard", function() return false end)
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				return true
			end,
		})

		addAfter("console_streak_praise", {
			id = "console_streak_nudge",
			side = "driver",
			title = "Driver console: keep-streak nudge while open",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "IsPaused", function() return false end)
				shotStub(w, "Advanced", function() return false end)
				shotStub(d, "StreakLine", function() return w.Lf("One fare today keeps your %d-day streak.", 4), "amber" end)
				shotStub(d, "PraiseLine", function() return nil end)
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				return true
			end,
		})
	end

	local shiftBase = screen("shift")
	if shiftBase and type(shiftBase.run) == "function" then
		addAfter("shift", {
			id = "shift_best_night",
			side = "driver",
			title = "Shift complete card: New best night!",
			run = function(w)
				local d = w.Driver
				if shotStub(d, "ShiftBestNight", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				local r = shiftBase.run(w)
				if r ~= true then return r end
				return true
			end,
		})
	end

	return added
end

return X
