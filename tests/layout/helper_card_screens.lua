-- Layout scene for 2.6.4 step 05c: Helper's end-of-shift card.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table") then return added end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local function addAfter(base, s)
		local _, at = screen(base)
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, s)
		added[#added + 1] = s.id
	end
	local base = screen("console_closed")
	if base and type(base.run) == "function" then
		addAfter("shift_best_night", {
			id = "helper_shift",
			side = "driver",
			title = "Helper's end-of-shift card",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local d = w.Driver
				if type(d) ~= "table" or type(d.ShowSheet) ~= "function" then return "Driver.ShowSheet is missing" end
				d.lastHelperShift = { clicks = 4, share = 12000, at = 100 }
				if not d.ShowSheet("helpershift") then return "helpershift sheet did not open" end
				return true
			end,
		})
	end
	return added
end

return X
