-- Cases taken out of tests/mutation/b15_drive_theme_guards_test.lua when version 3 was split up: they look at the screens of the part "plates" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/FX/Nameplates.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Nameplates.lua:75 (cmp ==-> ~=: db.plates=false fails to disable nameplate overlays)
test("mutation b15 nameplates db.plates false disables nameplate overlays", function()
	local w = T.newWorld()
	local r = T.rider(w, "Dan Miller", { zone = "Undercity" })
	local W = r.W
	local P = W.Plates
	local plate = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	r.env.C_NamePlate = { GetNamePlateForUnit = function() return plate end }
	r.env.UnitIsPlayer = function() return true end
	r.env.UnitIsUnit = function() return false end
	W.UnitName = function() return "Anita Lift" end
	W.IsCreator = function() return true end

	W.db.plates = false
	P.OnPlateAdded("nameplate1")
	eq(P.Count(), 0, "no overlay when db.plates is false")

	W.db.plates = true
	P.OnPlateAdded("nameplate1")
	eq(P.Count(), 1, "overlay attached when db.plates is true")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:223 (cmp >=-> <: Plates exceeds MAX_FRAMES cap of 10)
test("mutation b15 nameplates caps active overlays at MAX_FRAMES", function()
	local w = T.newWorld()
	local r = T.rider(w, "Dan Miller", { zone = "Undercity" })
	local W = r.W
	local P = W.Plates
	r.env.C_NamePlate = {
		GetNamePlateForUnit = function()
			return r.env.CreateFrame("Frame", nil, r.env.UIParent)
		end,
	}
	r.env.UnitIsPlayer = function() return true end
	r.env.UnitIsUnit = function() return false end
	W.UnitName = function(u) return "Creator " .. tostring(u) end
	W.IsCreator = function() return true end
	W.db.plates = true

	for i = 1, 12 do
		P.OnPlateAdded("nameplate" .. i)
	end
	eq(P.Count(), 10, "active overlays capped at 10")
	T.clean(w)
end)
