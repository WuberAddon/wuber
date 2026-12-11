-- Layout scene for 2.6.4 step 06b: Riders helped singular ("You have brought 1 rider where they needed to be. +1 tonight.") on Shift complete card.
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
	local shiftBase = screen("shift")
	if shiftBase and type(shiftBase.run) == "function" then
		addAfter("shift", {
			id = "shift_one_rider",
			side = "driver",
			title = "Shift complete card: 1 rider helped (+1 tonight)",
			run = function(w)
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "RidersHelped", function() return 1, 1 end) == false then return "no shot stub (L.PhotoKit)" end
				local r = shiftBase.run(w)
				if r ~= true then return r end
				if type(d.lastShift) == "table" then
					shotStub(d.lastShift, "rides", 1)
					shotStub(d.lastShift, "cut", nil)
					if type(d.ShowSheet) == "function" then d.ShowSheet("shift") end
					if type(d.RefreshNow) == "function" then d.RefreshNow() end
				end
				return true
			end,
		})
	end
	return added
end

return X
