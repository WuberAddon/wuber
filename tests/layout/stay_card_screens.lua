-- Layout scenes for 2.6.3 step 08a: quiet stay card, Close busy-hour line, [Just 10 more minutes], and end summary.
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
	if not (base and type(base.run) == "function") then return added end

	addAfter("console_open", {
		id = "console_stay_busy",
		side = "driver",
		unfold = true,
		title = "Driver console: quiet stay card (busy soon), Close second line, and Just 10 more minutes",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsPaused", function() return false end)
			shotStub(dr, "Sorted", function() return {} end)
			shotStub(dr, "BusySoon", function() return 12 end)
			shotStub(d, "StayLine", function()
				return w.Plural(12, "Don't leave now: it usually gets busy in %d minute.", "Don't leave now: it usually gets busy in %d minutes.")
			end)
			shotStub(d, "TenMoreInfo", function() return { mode = "offer", mins = 12 } end)
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			return true
		end,
	})

	addAfter("console_stay_busy", {
		id = "console_stay_done",
		side = "driver",
		unfold = true,
		title = "Driver console: quiet stay card fallback and ten-minute end summary",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsPaused", function() return false end)
			shotStub(dr, "Sorted", function() return {} end)
			shotStub(d, "StayLine", function() return w.L["It can take a while. That is normal."] end)
			shotStub(d, "TenMoreInfo", function() return { mode = "done", rides = 2, copper = 16000 } end)
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			return true
		end,
	})

	addAfter("console_stay_done", {
		id = "console_waiting_room",
		side = "driver",
		unfold = false,
		title = "Driver console (Simple): waiting room with live rider count and Advertise pointer",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			if shotStub(w.db, "advanced", false) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsOpen", function() return true end)
			shotStub(dr, "IsPaused", function() return false end)
			shotStub(dr, "Sorted", function() return {} end)
			shotStub(dr, "Crew", function() return {} end)
			if type(w.Bounty) == "table" then
				shotStub(w.Bounty, "Demand", function() return nil end)
			end
			if type(w.BusyZones) == "table" then
				shotStub(w.BusyZones, "Summary", function() return { riders = 4, asking = 4, checking = 0, zones = {} } end)
			end
			shotStub(d, "AdvertPlan", function() return { text = "[Wuber] Summoning!" } end)
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			return true
		end,
	})

	addAfter("console_waiting_room", {
		id = "console_waiting_room_one",
		side = "driver",
		unfold = false,
		title = "Driver console (Simple): waiting room with one rider looking",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			if shotStub(w.db, "advanced", false) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsOpen", function() return true end)
			shotStub(dr, "IsPaused", function() return false end)
			shotStub(dr, "Sorted", function() return {} end)
			shotStub(dr, "Crew", function() return {} end)
			if type(w.Bounty) == "table" then
				shotStub(w.Bounty, "Demand", function() return nil end)
			end
			if type(w.BusyZones) == "table" then
				shotStub(w.BusyZones, "Summary", function() return { riders = 1, asking = 1, checking = 0, zones = {} } end)
			end
			shotStub(d, "AdvertPlan", function() return { text = "[Wuber] Summoning!" } end)
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			return true
		end,
	})

	return added
end

return X
